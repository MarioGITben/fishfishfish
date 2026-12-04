--!strict

-- Player-to-Player Trade Stall Management & Shopping Panel:
-- • Opened via [E] / TAP at any occupied plot's Royal Purple & Gold Trade Stall (right near the Aquarium!)
-- • Owner Mode:
--     - Manage active listings (up to 6 persistent slots, Edit Price, Unlist) + Recent Sales log
--     - List Caught Fish directly from Bag OR Aquarium!
--     - List stored Luck Potions & Mega Luck Potions
--     - Inline thumb-friendly Price Setter with NPC value reference + quick multiplier/nudge chips
--     - Preset safe stall tagline cycler
-- • Visitor / Buyer Mode:
--     - Live browsing of seller's listed items with 3D Viewports, NPC reference value, Deal Indicator (BARGAIN / FAIR / Nx NPC)
--     - Two-tap inline confirmation ("BUY $X" -> "CONFIRM $X?") to prevent misclicks
-- • Active Stalls Finder ("🔍 All Stalls" tab):
--     - Lists every player in the server with active listings + 3D glowing Waypoint Beam to guide you right to their stall!

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local TradeConfig = require(Shared.Config.Trade)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

type OwnerTab = "Listed" | "ListFish" | "ListPotions" | "AllStalls"
type BuyerTab = "Browse" | "AllStalls"

type PriceDraft = {
	mode: "ListFish" | "ListPotion" | "EditPrice",
	itemKey: string, -- fishUid, potionId, or listingId
	source: ("Bag" | "Aquarium")?,
	displayName: string,
	referenceValue: number,
	currentPrice: number,
}

type SaleRecord = {
	counterparty: string,
	itemName: string,
	price: number,
	timestamp: number,
}

local localPlayer = Players.LocalPlayer

local TradeStallController = {}

local panelHandle: SidePanel.SidePanelHandle
local heroCard: Frame
local heroStroke: UIStroke
local heroTitleLbl: TextLabel
local heroBadgeLbl: TextLabel
local slotTrack: Frame
local slotFill: Frame
local slotText: TextLabel
local taglineBtn: TextButton
local buyerWalletLbl: TextLabel

local tabBar: Frame
local tabButtons: { TextButton } = {}
local fishSourceBar: Frame
local srcBagBtn: TextButton
local srcAqBtn: TextButton

-- Inline Price Setter Strip (zero stacked modals!)
local priceBar: Frame
local priceTitleLbl: TextLabel
local priceRefLbl: TextLabel
local priceInput: TextBox
local priceConfirmBtn: TextButton

local scroll: ScrollingFrame
local recentSalesBar: Frame
local recentSalesLbl: TextLabel

local activePlotId: number = 0
local activePlotConn: RBXScriptConnection? = nil
local ownerTab: OwnerTab = "Listed"
local buyerTab: BuyerTab = "Browse"
local fishListSource: "Bag" | "Aquarium" = "Bag"
local activeDraft: PriceDraft? = nil
local pendingBuyListingId: string? = nil
local pendingBuyExpiresAt: number = 0
local recentSales: { SaleRecord } = {}

-- 3D Waypoint Beam guiding shopper from their character to a chosen player's Trade Stall!
local waypointFolder: Folder? = nil
local waypointTargetPlotId: number = 0

local function clearWaypoint()
	waypointTargetPlotId = 0
	if waypointFolder then
		waypointFolder:Destroy()
		waypointFolder = nil
	end
end

local function getPlotModelById(plotId: number): Model?
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	local m = plots:FindFirstChild("Plot" .. tostring(plotId))
	if m and m:IsA("Model") then
		return m
	end
	return nil
end

local function getPlotTradeStallPos(plotModel: Model?): Vector3?
	if not plotModel then
		return nil
	end
	local mc = plotModel:FindFirstChild("MarketCounter", true)
	if mc and mc:IsA("BasePart") then
		return (mc.CFrame * TradeConfig.StallOffsetFromCounter).Position
	end
	return nil
end

local function showWaypointToPlot(plotId: number, ownerName: string)
	clearWaypoint()
	local plotModel = getPlotModelById(plotId)
	local targetPos = getPlotTradeStallPos(plotModel)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not targetPos or not hrp then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "TradeStallWaypoint"
	folder.Parent = workspace
	waypointFolder = folder
	waypointTargetPlotId = plotId

	local startAtt = Instance.new("Attachment")
	startAtt.Name = "WaypointStart"
	startAtt.Parent = hrp

	local targetAnchor = Instance.new("Part")
	targetAnchor.Name = "WaypointBeacon"
	targetAnchor.Size = Vector3.new(2.2, 2.2, 2.2)
	targetAnchor.CFrame = CFrame.new(targetPos + Vector3.new(0, 10.5, 0))
	targetAnchor.Anchored = true
	targetAnchor.CanCollide = false
	targetAnchor.CanQuery = false
	targetAnchor.CanTouch = false
	targetAnchor.Color = Color3.fromRGB(255, 206, 48)
	targetAnchor.Material = Enum.Material.Neon
	targetAnchor.Shape = Enum.PartType.Ball
	targetAnchor.Transparency = 0.25
	targetAnchor.Parent = folder

	local endAtt = Instance.new("Attachment")
	endAtt.Name = "WaypointEnd"
	endAtt.Parent = targetAnchor

	local beam = Instance.new("Beam")
	beam.Attachment0 = startAtt
	beam.Attachment1 = endAtt
	beam.Color = ColorSequence.new(Color3.fromRGB(168, 102, 255), Color3.fromRGB(255, 214, 62))
	beam.Width0 = 0.65
	beam.Width1 = 1.1
	beam.FaceCamera = true
	beam.LightEmission = 0.9
	beam.Transparency = NumberSequence.new(0.15)
	beam.Parent = folder

	-- Ensure startAtt cleans up when folder is destroyed
	folder.Destroying:Connect(function()
		if startAtt.Parent then
			startAtt:Destroy()
		end
	end)

	UIState.closeMenu()
	ToastQueue.push({
		text = string.format("🧭 Guiding you to %s's Trade Stall (Plot #%d)!", ownerName, plotId),
		color = Palette.Colors.HeaderPurple,
		duration = 3.0,
		channel = "Center",
	})
end

local function isLocalOwnerOfActivePlot(): boolean
	local plot = getPlotModelById(activePlotId)
	if not plot then
		return false
	end
	local ownerId = tonumber(plot:GetAttribute("OwnerUserId")) or 0
	return ownerId ~= 0 and ownerId == localPlayer.UserId
end

local function decodePlotListings(plotModel: Model?): { any }
	if not plotModel then
		return {}
	end
	local raw = tostring(plotModel:GetAttribute("TradeListingsJson") or "[]")
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if ok and type(decoded) == "table" then
		return decoded
	end
	return {}
end

local function formatMutTag(fish: any): string
	local names = {}
	if type(fish.mutations) == "table" and #fish.mutations > 0 then
		for _, m in ipairs(fish.mutations) do
			local info = MutationsConfig.ById[m]
			if info then
				table.insert(names, info.displayName)
			end
		end
	elseif type(fish.mutation) == "string" and MutationsConfig.ById[fish.mutation] then
		table.insert(names, MutationsConfig.ById[fish.mutation].displayName)
	end
	if #names == 0 then
		return ""
	end
	return " • ✨" .. table.concat(names, "+")
end

local function clearScroll()
	if not scroll then
		return
	end
	for _, ch in ipairs(scroll:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function updatePriceDraftVisuals()
	if not activeDraft then
		priceBar.Visible = false
		return
	end
	priceBar.Visible = true
	local d = activeDraft
	local actionVerb = if d.mode == "EditPrice" then "SAVE" else "LIST"
	priceTitleLbl.Text = string.format("🏷 %s: %s", if d.mode == "EditPrice" then "Edit Price" else "Set Price", d.displayName)
	priceRefLbl.Text = string.format("NPC Ref: %s", Format.money(d.referenceValue))
	local okP, intP = TradeConfig.validatePrice(d.currentPrice)
	if okP then
		priceConfirmBtn.Text = string.format("%s %s", actionVerb, Format.money(intP))
		priceConfirmBtn.BackgroundColor3 = Palette.Colors.Success
	else
		priceConfirmBtn.Text = "INVALID"
		priceConfirmBtn.BackgroundColor3 = Color3.fromRGB(82, 88, 104)
	end
end

local function openPriceDraft(draft: PriceDraft)
	activeDraft = draft
	priceInput.Text = tostring(math.floor(draft.currentPrice))
	updatePriceDraftVisuals()
end

local function closePriceDraft()
	activeDraft = nil
	priceBar.Visible = false
end

local function makeEmptyCard(msg: string, borderCol: Color3?)
	local card = ChunkyUI.createPanel({
		name = "EmptyCard",
		size = UDim2.new(1, -8, 0, 98),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Color3.fromRGB(22, 26, 42),
		parent = scroll,
		zIndex = 27,
	})
	ChunkyUI.addStroke(card, 2.0, borderCol or Palette.Colors.HeaderPurple)
	local lbl = ChunkyUI.createLabel({
		name = "EmptyTxt",
		text = msg,
		size = UDim2.new(1, -24, 1, -16),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Color3.fromRGB(204, 214, 236),
		textSize = 13,
		parent = card,
		zIndex = 28,
	})
	lbl.TextWrapped = true
end

local function createItemThumb(parent: Instance, itemType: string, fishId: string?, rarity: string?, potionId: string?)
	local borderCol = Palette.Colors.HeaderPurple
	if itemType == "Fish" and rarity then
		local t = RarityConfig.Tiers[rarity]
		if t then
			borderCol = t.color
		end
	elseif itemType == "Potion" and potionId then
		local p = DailyRewardsConfig.PotionById[potionId]
		if p then
			borderCol = p.color
		end
	end

	local vpFrame = Instance.new("Frame")
	vpFrame.Size = UDim2.fromOffset(56, 56)
	vpFrame.Position = UDim2.new(0, 14, 0.5, 0)
	vpFrame.AnchorPoint = Vector2.new(0, 0.5)
	vpFrame.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
	vpFrame.BorderSizePixel = 0
	vpFrame.ZIndex = 28
	vpFrame.Parent = parent
	ChunkyUI.addCorner(vpFrame, UDim.new(0, 10))
	ChunkyUI.addStroke(vpFrame, 2.0, borderCol)

	if itemType == "Fish" and fishId then
		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.ZIndex = 29
		vp.Parent = vpFrame
		ChunkyUI.setViewportFish(vp, fishId, false)
	else
		local pDef = if potionId then DailyRewardsConfig.PotionById[potionId] else nil
		ChunkyUI.createLabel({
			name = "PotionIcon",
			text = if pDef then pDef.icon else "🧪",
			size = UDim2.fromScale(1, 1),
			textColor = borderCol,
			textSize = 28,
			parent = vpFrame,
			zIndex = 29,
			stroke = true,
		})
	end
end

local refresh: () -> ()

local function renderAllStallsTab()
	local plotsFolder = workspace:FindFirstChild("Plots")
	local stalls = {}
	if plotsFolder then
		for _, child in ipairs(plotsFolder:GetChildren()) do
			if child:IsA("Model") then
				local pId = tonumber(child:GetAttribute("PlotId")) or tonumber(string.match(child.Name, "^Plot(%d+)$")) or 0
				local ownerId = tonumber(child:GetAttribute("OwnerUserId")) or 0
				local count = tonumber(child:GetAttribute("TradeListingCount")) or 0
				if pId > 0 and ownerId ~= 0 and count > 0 then
					local ownerName = tostring(child:GetAttribute("OwnerName") or ("Plot " .. tostring(pId)))
					local tagline = tostring(child:GetAttribute("TradeTagline") or "")
					local topRarity = tostring(child:GetAttribute("TradeTopRarity") or "")
					local listings = decodePlotListings(child)
					local minPrice: number? = nil
					for _, l in ipairs(listings) do
						local pr = tonumber(l.price)
						if pr and (not minPrice or pr < minPrice) then
							minPrice = pr
						end
					end
					table.insert(stalls, {
						plotId = pId,
						ownerId = ownerId,
						ownerName = ownerName,
						count = count,
						minPrice = minPrice or 0,
						tagline = tagline,
						topRarity = topRarity,
						isMine = ownerId == localPlayer.UserId,
					})
				end
			end
		end
	end

	if #stalls == 0 then
		makeEmptyCard("🔍 No active player Trade Stalls right now!\nBe the first to list Rare fish or Luck Potions on your Trade Stall beside your Aquarium!", Palette.Colors.HeaderPurple)
		return
	end

	table.sort(stalls, function(a, b)
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.plotId < b.plotId
	end)

	for i, s in ipairs(stalls) do
		local accent = Palette.Colors.HeaderPurple
		if s.topRarity == "Mythic" then
			accent = RarityConfig.Tiers.Mythic.color
		elseif s.topRarity == "Legendary" then
			accent = RarityConfig.Tiers.Legendary.color
		elseif s.topRarity == "Mutated" then
			accent = Color3.fromRGB(192, 98, 255)
		end

		local row = Instance.new("Frame")
		row.Name = "StallDir_" .. tostring(s.plotId)
		row.Size = UDim2.new(1, -6, 0, 74)
		row.BackgroundColor3 = Palette.Colors.DarkCardBg
		row.BorderSizePixel = 0
		row.ClipsDescendants = true
		row.LayoutOrder = i
		row.ZIndex = 27
		row.Parent = scroll
		ChunkyUI.addCorner(row, UDim.new(0, 12))
		ChunkyUI.addStroke(row, 2.2, accent)

		local stripe = Instance.new("Frame")
		stripe.Size = UDim2.new(0, 6, 1, 0)
		stripe.BackgroundColor3 = accent
		stripe.BorderSizePixel = 0
		stripe.ZIndex = 28
		stripe.Parent = row

		local rarityBadge = if s.topRarity == "Mythic" then " • ★MYTHIC" elseif s.topRarity == "Legendary" then " • ★LEGENDARY" elseif s.topRarity == "Mutated" then " • ✨MUTATED" else ""
		local title = ChunkyUI.createLabel({
			name = "Title",
			text = string.format("Plot #%d • %s%s%s", s.plotId, s.ownerName, if s.isMine then " (You)" else "", rarityBadge),
			size = UDim2.new(1, -148, 0, 24),
			position = UDim2.new(0, 16, 0, 10),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 15,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 28,
			stroke = true,
		})
		title.TextTruncate = Enum.TextTruncate.AtEnd

		local subStr = string.format("%d/%d Items  •  From %s%s", s.count, TradeConfig.MaxListings, Format.money(s.minPrice), if s.tagline ~= "" then ("  •  " .. s.tagline) else "")
		local sub = ChunkyUI.createLabel({
			name = "Sub",
			text = subStr,
			size = UDim2.new(1, -148, 0, 26),
			position = UDim2.new(0, 16, 0, 38),
			textColor = Palette.Colors.DarkMutedText,
			textSize = 12,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 28,
		})
		sub.TextTruncate = Enum.TextTruncate.AtEnd

		ChunkyUI.createGlossyButton({
			name = "GuideBtn",
			text = if waypointTargetPlotId == s.plotId then "🧭 GUIDING" else "🧭 GUIDE ME",
			size = UDim2.fromOffset(118, 44),
			position = UDim2.new(1, -12, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = if s.isMine then Palette.Colors.HeaderSky else Palette.Colors.HeaderPurple,
			textSize = 12,
			parent = row,
			zIndex = 28,
			onClick = function()
				showWaypointToPlot(s.plotId, s.ownerName)
			end,
		})
	end
end

local function rebuildTabs(isOwner: boolean, listedCount: number, bagFishCount: number, aqFishCount: number, potionTotal: number)
	for _, b in ipairs(tabButtons) do
		b:Destroy()
	end
	table.clear(tabButtons)

	local specs: { { id: string, label: string, color: Color3, active: boolean, onClick: () -> () } }
	if isOwner then
		specs = {
			{
				id = "Listed",
				label = string.format("🏪 Listed (%d/%d)", listedCount, TradeConfig.MaxListings),
				color = Palette.Colors.HeaderPurple,
				active = ownerTab == "Listed",
				onClick = function()
					ownerTab = "Listed"
					closePriceDraft()
					refresh()
				end,
			},
			{
				id = "ListFish",
				label = string.format("🐟 Fish (%d)", bagFishCount + aqFishCount),
				color = Palette.Colors.HeaderSky,
				active = ownerTab == "ListFish",
				onClick = function()
					ownerTab = "ListFish"
					closePriceDraft()
					refresh()
				end,
			},
			{
				id = "ListPotions",
				label = string.format("🧪 Potions (%d)", potionTotal),
				color = Palette.Colors.Success,
				active = ownerTab == "ListPotions",
				onClick = function()
					ownerTab = "ListPotions"
					closePriceDraft()
					refresh()
				end,
			},
			{
				id = "AllStalls",
				label = "🔍 All Stalls",
				color = Palette.Colors.HeaderGold,
				active = ownerTab == "AllStalls",
				onClick = function()
					ownerTab = "AllStalls"
					closePriceDraft()
					refresh()
				end,
			},
		}
	else
		specs = {
			{
				id = "Browse",
				label = string.format("🛍 For Sale (%d)", listedCount),
				color = Palette.Colors.HeaderPurple,
				active = buyerTab == "Browse",
				onClick = function()
					buyerTab = "Browse"
					refresh()
				end,
			},
			{
				id = "AllStalls",
				label = "🔍 All Active Stalls",
				color = Palette.Colors.HeaderGold,
				active = buyerTab == "AllStalls",
				onClick = function()
					buyerTab = "AllStalls"
					refresh()
				end,
			},
		}
	end

	local n = #specs
	local gap = 6
	for idx, sp in ipairs(specs) do
		local wScale = 1 / n
		local btn = ChunkyUI.createGlossyButton({
			name = "TradeTab_" .. sp.id,
			text = sp.label,
			size = UDim2.new(wScale, -gap, 1, 0),
			position = UDim2.new((idx - 1) * wScale, gap * 0.5, 0, 0),
			color = if sp.active then sp.color else Palette.Colors.DarkCardBg,
			textSize = 12,
			parent = tabBar,
			zIndex = 27,
			onClick = sp.onClick,
		})
		ChunkyUI.styleTabButton(btn, sp.active, sp.color, "Bottom")
		table.insert(tabButtons, btn)
	end
end

refresh = function()
	if not scroll or not UIState.isMenuOpen("TradeStall") then
		return
	end

	local plot = getPlotModelById(activePlotId)
	if not plot or (tonumber(plot:GetAttribute("OwnerUserId")) or 0) == 0 then
		UIState.closeMenu()
		return
	end

	local isOwner = isLocalOwnerOfActivePlot()
	local ownerName = tostring(plot:GetAttribute("OwnerName") or ("Plot " .. tostring(activePlotId)))
	local st = State.get()
	local myMoney = tonumber(st.money) or 0
	local bagList = if type(st.bagContents) == "table" then st.bagContents else {}
	local aqList = if type(st.aquariumContents) == "table" then st.aquariumContents else {}
	local bagCap = math.max(1, tonumber(st.bagCapacity) or 5)
	local potions = if type(st.potions) == "table" then st.potions else {}
	local potionTotal = 0
	for _, pDef in ipairs(DailyRewardsConfig.Potions) do
		potionTotal += math.max(0, math.floor(tonumber(potions[pDef.id]) or 0))
	end

	local listings = if isOwner and type(st.tradeListings) == "table" then st.tradeListings else decodePlotListings(plot)
	local listedCount = #listings

	-- Panel Title & Hero Banner
	if isOwner then
		panelHandle.titleLabel.Text = "🤝 Your Trade Stall"
		panelHandle.setHeaderColor(Palette.Colors.HeaderPurple)
		heroTitleLbl.Text = "🤝 Player Trade Stall (Near Aquarium)"
		heroBadgeLbl.Text = "0% TAX • INSTANT PAYOUT"
		heroBadgeLbl.BackgroundColor3 = Color3.fromRGB(24, 68, 44)
		heroStroke.Color = Palette.Colors.HeaderPurple

		slotTrack.Visible = true
		local ratio = math.clamp(listedCount / TradeConfig.MaxListings, 0, 1)
		TweenService:Create(slotFill, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(ratio, 1),
		}):Play()
		slotFill.BackgroundColor3 = if listedCount >= TradeConfig.MaxListings then Palette.Colors.HeaderGold else Palette.Colors.HeaderPurple
		slotText.Text = string.format("%d / %d Slots Listed  •  Saved automatically across sessions!", listedCount, TradeConfig.MaxListings)

		taglineBtn.Visible = true
		buyerWalletLbl.Visible = false
		local curTagId = tostring(st.tradeStallTagline or "Default")
		local curTagDef = TradeConfig.TaglinesById[curTagId] or TradeConfig.Taglines[1]
		taglineBtn.Text = "🏷 Sign: " .. curTagDef.label
	else
		panelHandle.titleLabel.Text = string.format("🤝 %s's Trade Stall", ownerName)
		panelHandle.setHeaderColor(Palette.Colors.HeaderGold)
		heroTitleLbl.Text = string.format("🛍 Shopping at %s's Stall (Plot #%d)", ownerName, activePlotId)
		local tagline = tostring(plot:GetAttribute("TradeTagline") or "")
		heroBadgeLbl.Text = if tagline ~= "" then tagline else "PLAYER MARKET"
		heroBadgeLbl.BackgroundColor3 = Color3.fromRGB(58, 34, 96)
		heroStroke.Color = Palette.Colors.HeaderGold

		slotTrack.Visible = false
		taglineBtn.Visible = false
		buyerWalletLbl.Visible = true
		buyerWalletLbl.Text = string.format("💰 Your Coins: %s   •   🎒 Bag Space: %d / %d", Format.money(myMoney), #bagList, bagCap)
		closePriceDraft()
	end

	rebuildTabs(isOwner, listedCount, #bagList, #aqList, potionTotal)

	local showSourceBar = isOwner and (ownerTab == "ListFish")
	fishSourceBar.Visible = showSourceBar
	if showSourceBar then
		srcBagBtn.Text = string.format("🎒 From Bag (%d)", #bagList)
		srcAqBtn.Text = string.format("🐠 From Aquarium (%d)", #aqList)
		ChunkyUI.styleTabButton(srcBagBtn, fishListSource == "Bag", Palette.Colors.HeaderSky, "Bottom")
		ChunkyUI.styleTabButton(srcAqBtn, fishListSource == "Aquarium", Palette.Colors.Success, "Bottom")
	end

	local showSalesBar = isOwner and (ownerTab == "Listed") and (#recentSales > 0)
	recentSalesBar.Visible = showSalesBar
	if showSalesBar then
		local latest = recentSales[1]
		recentSalesLbl.Text = string.format("💰 Latest Sale: %s bought %s for %s (%d sales this session)", latest.counterparty, latest.itemName, Format.money(latest.price), #recentSales)
	end

	-- Compute dynamic top/bottom offsets for ScrollingFrame
	local topY = 152
	if showSourceBar then
		topY += 38
	end
	if activeDraft and priceBar.Visible then
		priceBar.Position = UDim2.new(0, 0, 0, topY)
		topY += 96
	end
	local bottomReserve = if showSalesBar then 38 else 0
	scroll.Position = UDim2.new(0, 0, 0, topY)
	scroll.Size = UDim2.new(1, 0, 1, -(topY + bottomReserve))

	clearScroll()

	-- ALL STALLS DIRECTORY TAB
	if (isOwner and ownerTab == "AllStalls") or (not isOwner and buyerTab == "AllStalls") then
		renderAllStallsTab()
		return
	end

	-- OWNER MODE TABS
	if isOwner then
		if ownerTab == "Listed" then
			if #listings == 0 then
				makeEmptyCard("🏪 Your Trade Stall is empty!\nSwitch to '🐟 Fish' (from Bag or your nearby Aquarium!) or '🧪 Potions' to list items at your own Coin price.", Palette.Colors.HeaderPurple)
				return
			end

			for i, l in ipairs(listings) do
				local listingId = tostring(l.listingId or "")
				local price = math.floor(tonumber(l.price) or 1)
				local displayName = "Item"
				local subText = ""
				local refVal = 100
				local accentCol = Palette.Colors.HeaderPurple
				local fId: string? = nil
				local rarity: string? = nil
				local pId: string? = nil

				if l.itemType == "Fish" and type(l.fish) == "table" then
					fId = l.fish.fishId
					rarity = l.fish.rarity
					local fInfo = FishConfig.ById[l.fish.fishId]
					local tier = RarityConfig.Tiers[l.fish.rarity] or RarityConfig.Tiers.Common
					accentCol = tier.color
					displayName = (if fInfo then fInfo.displayName else tostring(l.fish.fishId)) .. formatMutTag(l.fish)
					refVal = math.max(1, tonumber(l.fish.value) or 1)
					subText = string.format("%s • ⚖ %s • NPC Ref %s", tier.displayName, Format.weight(l.fish.weight or 1), Format.money(refVal))
				elseif l.itemType == "Potion" and type(l.potionId) == "string" then
					pId = l.potionId
					local pInfo = DailyRewardsConfig.PotionById[l.potionId]
					accentCol = if pInfo then pInfo.color else Palette.Colors.Success
					displayName = if pInfo then pInfo.displayName else l.potionId
					refVal = TradeConfig.getSuggestedPotionPrice(l.potionId)
					subText = if pInfo then pInfo.shortLabel else "Luck Potion"
				end

				local row = Instance.new("Frame")
				row.Name = "ListedCard_" .. tostring(i)
				row.Size = UDim2.new(1, -6, 0, 74)
				row.BackgroundColor3 = Palette.Colors.DarkCardBg
				row.BorderSizePixel = 0
				row.ClipsDescendants = true
				row.LayoutOrder = i
				row.ZIndex = 27
				row.Parent = scroll
				ChunkyUI.addCorner(row, UDim.new(0, 12))
				ChunkyUI.addStroke(row, 2.0, Color3.fromRGB(64, 58, 92))

				local stripe = Instance.new("Frame")
				stripe.Size = UDim2.new(0, 6, 1, 0)
				stripe.BackgroundColor3 = accentCol
				stripe.BorderSizePixel = 0
				stripe.ZIndex = 28
				stripe.Parent = row

				createItemThumb(row, tostring(l.itemType), fId, rarity, pId)

				local tLbl = ChunkyUI.createLabel({
					name = "Title",
					text = displayName,
					size = UDim2.new(1, -264, 0, 22),
					position = UDim2.new(0, 80, 0, 8),
					textColor = Color3.fromRGB(255, 255, 255),
					textSize = 14,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
					stroke = true,
				})
				tLbl.TextTruncate = Enum.TextTruncate.AtEnd

				ChunkyUI.createLabel({
					name = "Price",
					text = "🏷 Asking: " .. Format.money(price),
					size = UDim2.new(1, -264, 0, 20),
					position = UDim2.new(0, 80, 0, 30),
					textColor = Color3.fromRGB(142, 255, 178),
					textSize = 13,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
					stroke = true,
				})

				local sLbl = ChunkyUI.createLabel({
					name = "Sub",
					text = subText,
					size = UDim2.new(1, -264, 0, 16),
					position = UDim2.new(0, 80, 0, 52),
					textColor = Palette.Colors.DarkMutedText,
					textSize = 11,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
				})
				sLbl.TextTruncate = Enum.TextTruncate.AtEnd

				ChunkyUI.createGlossyButton({
					name = "EditPriceBtn",
					text = "✏ PRICE",
					size = UDim2.fromOffset(82, 42),
					position = UDim2.new(1, -100, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = Palette.Colors.HeaderSky,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = function()
						openPriceDraft({
							mode = "EditPrice",
							itemKey = listingId,
							displayName = displayName,
							referenceValue = refVal,
							currentPrice = price,
						})
						refresh()
					end,
				})

				ChunkyUI.createGlossyButton({
					name = "UnlistBtn",
					text = "UNLIST",
					size = UDim2.fromOffset(82, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = Palette.Colors.DangerAlert,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = function()
						closePriceDraft()
						Net.get("TradeUnlistItem"):FireServer(listingId)
					end,
				})
			end
		elseif ownerTab == "ListFish" then
			local sourceArr = if fishListSource == "Aquarium" then aqList else bagList
			if #sourceArr == 0 then
				local locMsg = if fishListSource == "Aquarium"
					then "🐠 No fish swimming in your Aquarium right now!\nSwitch to '🎒 From Bag' or catch fish at your pier."
					else "🎒 No fish in your Bag right now!\nCatch fish at your pier or switch to '🐠 From Aquarium'."
				makeEmptyCard(locMsg, Palette.Colors.HeaderSky)
				return
			end

			local sorted = {}
			for _, f in ipairs(sourceArr) do
				if type(f) == "table" and type(f.uid) == "string" then
					table.insert(sorted, f)
				end
			end
			table.sort(sorted, function(a, b)
				local ta = (RarityConfig.Tiers[a.rarity] and RarityConfig.Tiers[a.rarity].tierIndex) or 0
				local tb = (RarityConfig.Tiers[b.rarity] and RarityConfig.Tiers[b.rarity].tierIndex) or 0
				if ta ~= tb then
					return ta > tb
				end
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			end)

			local stallFull = listedCount >= TradeConfig.MaxListings
			for i, fish in ipairs(sorted) do
				local fInfo = FishConfig.ById[fish.fishId]
				local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
				local displayName = (if fInfo then fInfo.displayName else tostring(fish.fishId)) .. formatMutTag(fish)
				local isLocked = (fishListSource == "Bag") and (fish.locked == true)
				local refVal = math.max(1, tonumber(fish.value) or 1)

				local row = Instance.new("Frame")
				row.Name = "FishListCard_" .. tostring(i)
				row.Size = UDim2.new(1, -6, 0, 74)
				row.BackgroundColor3 = Palette.Colors.DarkCardBg
				row.BorderSizePixel = 0
				row.ClipsDescendants = true
				row.LayoutOrder = i
				row.ZIndex = 27
				row.Parent = scroll
				ChunkyUI.addCorner(row, UDim.new(0, 12))
				ChunkyUI.addStroke(row, 2.0, if isLocked then Palette.Colors.Highlight else Color3.fromRGB(54, 62, 82))

				local stripe = Instance.new("Frame")
				stripe.Size = UDim2.new(0, 6, 1, 0)
				stripe.BackgroundColor3 = tier.color
				stripe.BorderSizePixel = 0
				stripe.ZIndex = 28
				stripe.Parent = row

				createItemThumb(row, "Fish", fish.fishId, fish.rarity, nil)

				local title = ChunkyUI.createLabel({
					name = "Title",
					text = (if isLocked then "🔒 " else "") .. displayName,
					size = UDim2.new(1, -214, 0, 22),
					position = UDim2.new(0, 80, 0, 10),
					textColor = Color3.fromRGB(255, 255, 255),
					textSize = 14,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
					stroke = true,
				})
				title.TextTruncate = Enum.TextTruncate.AtEnd

				ChunkyUI.createLabel({
					name = "Sub",
					text = string.format("%s • ⚖ %s • NPC Value %s", tier.displayName, Format.weight(fish.weight or 1), Format.money(refVal)),
					size = UDim2.new(1, -214, 0, 24),
					position = UDim2.new(0, 80, 0, 38),
					textColor = Palette.Colors.DarkMutedText,
					textSize = 11,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
				})

				local btnLabel = if stallFull then "STALL FULL" elseif isLocked then "🔒 LOCKED" else "SET PRICE"
				local btnColor = if stallFull or isLocked then Color3.fromRGB(74, 82, 98) else Palette.Colors.Success
				local uid = fish.uid
				local srcNow = fishListSource
				ChunkyUI.createGlossyButton({
					name = "ListBtn",
					text = btnLabel,
					size = UDim2.fromOffset(118, 44),
					position = UDim2.new(1, -12, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = btnColor,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = function()
						if stallFull then
							ToastQueue.push({ text = "Trade Stall is full (6/6)! Unlist an item first.", color = Palette.Colors.DangerAlert, duration = 2.5, channel = "Center" })
							return
						end
						if isLocked then
							ToastQueue.push({ text = "Unlock this fish in your Inventory first before listing!", color = Palette.Colors.Highlight, duration = 2.8, channel = "Center" })
							return
						end
						openPriceDraft({
							mode = "ListFish",
							itemKey = uid,
							source = srcNow,
							displayName = displayName,
							referenceValue = refVal,
							currentPrice = TradeConfig.getSuggestedFishPrice(refVal),
						})
						refresh()
					end,
				})
			end
		elseif ownerTab == "ListPotions" then
			local stallFull = listedCount >= TradeConfig.MaxListings
			for i, pDef in ipairs(DailyRewardsConfig.Potions) do
				local cnt = math.max(0, math.floor(tonumber(potions[pDef.id]) or 0))
				local row = Instance.new("Frame")
				row.Name = "PotionListCard_" .. pDef.id
				row.Size = UDim2.new(1, -6, 0, 74)
				row.BackgroundColor3 = Palette.Colors.DarkCardBg
				row.BorderSizePixel = 0
				row.ClipsDescendants = true
				row.LayoutOrder = i
				row.ZIndex = 27
				row.Parent = scroll
				ChunkyUI.addCorner(row, UDim.new(0, 12))
				ChunkyUI.addStroke(row, 2.0, if cnt > 0 then pDef.color else Color3.fromRGB(54, 62, 82))

				local stripe = Instance.new("Frame")
				stripe.Size = UDim2.new(0, 6, 1, 0)
				stripe.BackgroundColor3 = pDef.color
				stripe.BorderSizePixel = 0
				stripe.ZIndex = 28
				stripe.Parent = row

				createItemThumb(row, "Potion", nil, nil, pDef.id)

				ChunkyUI.createLabel({
					name = "Title",
					text = string.format("%s %s  (Owned: ×%d)", pDef.icon, pDef.displayName, cnt),
					size = UDim2.new(1, -214, 0, 22),
					position = UDim2.new(0, 80, 0, 10),
					textColor = Color3.fromRGB(255, 255, 255),
					textSize = 14,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
					stroke = true,
				})

				ChunkyUI.createLabel({
					name = "Sub",
					text = pDef.description,
					size = UDim2.new(1, -214, 0, 28),
					position = UDim2.new(0, 80, 0, 36),
					textColor = Palette.Colors.DarkMutedText,
					textSize = 11,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
				})

				local disabled = (cnt <= 0) or stallFull
				local pId = pDef.id
				local pName = pDef.displayName
				ChunkyUI.createGlossyButton({
					name = "ListPotBtn",
					text = if stallFull then "STALL FULL" elseif cnt <= 0 then "NONE OWNED" else "SET PRICE",
					size = UDim2.fromOffset(118, 44),
					position = UDim2.new(1, -12, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = if disabled then Color3.fromRGB(74, 82, 98) else Palette.Colors.Success,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = function()
						if disabled then
							return
						end
						local sug = TradeConfig.getSuggestedPotionPrice(pId)
						openPriceDraft({
							mode = "ListPotion",
							itemKey = pId,
							displayName = pName,
							referenceValue = sug,
							currentPrice = sug,
						})
						refresh()
					end,
				})
			end
		end
	else
		-- VISITOR / BUYER VIEW
		if #listings == 0 then
			makeEmptyCard(string.format("🛍 %s hasn't listed any items yet!\nCheck the '🔍 All Active Stalls' tab to find other players selling Rare fish & Potions!", ownerName), Palette.Colors.HeaderGold)
			return
		end

		local nowClock = os.clock()
		if pendingBuyListingId and nowClock > pendingBuyExpiresAt then
			pendingBuyListingId = nil
		end

		for i, l in ipairs(listings) do
			local listingId = tostring(l.listingId or "")
			local price = math.floor(tonumber(l.price) or 1)
			local displayName = "Item"
			local subText = ""
			local refVal = 100
			local accentCol = Palette.Colors.HeaderPurple
			local fId: string? = nil
			local rarity: string? = nil
			local pId: string? = nil

			if l.itemType == "Fish" and type(l.fish) == "table" then
				fId = l.fish.fishId
				rarity = l.fish.rarity
				local fInfo = FishConfig.ById[l.fish.fishId]
				local tier = RarityConfig.Tiers[l.fish.rarity] or RarityConfig.Tiers.Common
				accentCol = tier.color
				displayName = (if fInfo then fInfo.displayName else tostring(l.fish.fishId)) .. formatMutTag(l.fish)
				refVal = math.max(1, tonumber(l.fish.value) or 1)
				subText = string.format("%s • ⚖ %s • NPC Value %s", tier.displayName, Format.weight(l.fish.weight or 1), Format.money(refVal))
			elseif l.itemType == "Potion" and type(l.potionId) == "string" then
				pId = l.potionId
				local pInfo = DailyRewardsConfig.PotionById[l.potionId]
				accentCol = if pInfo then pInfo.color else Palette.Colors.Success
				displayName = if pInfo then pInfo.displayName else l.potionId
				refVal = TradeConfig.getSuggestedPotionPrice(l.potionId)
				subText = if pInfo then (pInfo.shortLabel .. " • Suggested " .. Format.money(refVal)) else "Luck Potion"
			end

			local deal = TradeConfig.getDealTag(price, refVal)
			local canAfford = myMoney >= price
			local isConfirming = (pendingBuyListingId == listingId) and (os.clock() <= pendingBuyExpiresAt)

			local row = Instance.new("Frame")
			row.Name = "BuyCard_" .. tostring(i)
			row.Size = UDim2.new(1, -6, 0, 76)
			row.BackgroundColor3 = Palette.Colors.DarkCardBg
			row.BorderSizePixel = 0
			row.ClipsDescendants = true
			row.LayoutOrder = i
			row.ZIndex = 27
			row.Parent = scroll
			ChunkyUI.addCorner(row, UDim.new(0, 12))
			ChunkyUI.addStroke(row, 2.2, if isConfirming then Palette.Colors.HeaderGold else Color3.fromRGB(64, 58, 92))

			local stripe = Instance.new("Frame")
			stripe.Size = UDim2.new(0, 6, 1, 0)
			stripe.BackgroundColor3 = accentCol
			stripe.BorderSizePixel = 0
			stripe.ZIndex = 28
			stripe.Parent = row

			createItemThumb(row, tostring(l.itemType), fId, rarity, pId)

			local tLbl = ChunkyUI.createLabel({
				name = "Title",
				text = displayName,
				size = UDim2.new(1, -230, 0, 22),
				position = UDim2.new(0, 80, 0, 8),
				textColor = Color3.fromRGB(255, 255, 255),
				textSize = 14,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
				stroke = true,
			})
			tLbl.TextTruncate = Enum.TextTruncate.AtEnd

			-- Deal Indicator Pill (BARGAIN! / FAIR / Nx NPC)
			local dealPill = ChunkyUI.createLabel({
				name = "DealPill",
				text = deal.label,
				size = UDim2.fromOffset(82, 18),
				position = UDim2.new(0, 80, 0, 32),
				textColor = Color3.fromRGB(255, 255, 255),
				textSize = 10,
				parent = row,
				zIndex = 29,
				stroke = true,
			})
			dealPill.BackgroundTransparency = 0.12
			dealPill.BackgroundColor3 = deal.color
			ChunkyUI.addCorner(dealPill, UDim.new(1, 0))

			local sLbl = ChunkyUI.createLabel({
				name = "Sub",
				text = subText,
				size = UDim2.new(1, -230, 0, 18),
				position = UDim2.new(0, 80, 0, 53),
				textColor = Palette.Colors.DarkMutedText,
				textSize = 11,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
			})
			sLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local buyBtnText = if isConfirming then ("CONFIRM\n" .. Format.money(price)) elseif canAfford then ("BUY\n" .. Format.money(price)) else ("NEED\n" .. Format.money(price))
			local buyBtnColor = if isConfirming then Palette.Colors.HeaderGold elseif canAfford then Palette.Colors.Success else Color3.fromRGB(74, 82, 98)
			local targetPlotId = activePlotId
			ChunkyUI.createGlossyButton({
				name = "BuyBtn",
				text = buyBtnText,
				size = UDim2.fromOffset(124, 48),
				position = UDim2.new(1, -12, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				color = buyBtnColor,
				textSize = 13,
				parent = row,
				zIndex = 28,
				onClick = function()
					if not canAfford then
						local short = math.max(1, price - myMoney)
						ToastQueue.push({
							text = string.format("Need %s more Coins to buy %s!", Format.money(short), displayName),
							color = Palette.Colors.DangerAlert,
							duration = 2.6,
							channel = "Center",
						})
						return
					end
					if pendingBuyListingId == listingId and os.clock() <= pendingBuyExpiresAt then
						pendingBuyListingId = nil
						Net.get("TradeBuyListing"):FireServer(targetPlotId, listingId, price)
					else
						pendingBuyListingId = listingId
						pendingBuyExpiresAt = os.clock() + 3.5
						refresh()
					end
				end,
			})
		end
	end
end

function TradeStallController.openForPlot(plotId: number)
	local plot = getPlotModelById(plotId)
	if not plot or (tonumber(plot:GetAttribute("OwnerUserId")) or 0) == 0 then
		return
	end

	if activePlotConn then
		activePlotConn:Disconnect()
		activePlotConn = nil
	end

	activePlotId = plotId
	closePriceDraft()
	pendingBuyListingId = nil
	if waypointTargetPlotId == plotId then
		clearWaypoint()
	end

	local isOwner = isLocalOwnerOfActivePlot()
	if isOwner then
		local st = State.get()
		local listed = if type(st.tradeListings) == "table" then #st.tradeListings else 0
		local bagCnt = tonumber(st.bagCount) or 0
		local aqCnt = tonumber(st.aquariumCount) or 0
		if listed == 0 and (bagCnt > 0 or aqCnt > 0) then
			ownerTab = "ListFish"
			fishListSource = if bagCnt > 0 then "Bag" else "Aquarium"
		else
			ownerTab = "Listed"
		end
	else
		buyerTab = "Browse"
	end

	activePlotConn = plot.AttributeChanged:Connect(function(attrName)
		if attrName == "TradeListingsJson" or attrName == "OwnerUserId" or attrName == "TradeTagline" then
			if UIState.isMenuOpen("TradeStall") then
				if (tonumber(plot:GetAttribute("OwnerUserId")) or 0) == 0 then
					ToastQueue.push({
						text = "That player left the harbor.",
						color = Palette.Colors.DangerAlert,
						duration = 2.5,
						channel = "Center",
					})
					UIState.closeMenu()
				else
					pendingBuyListingId = nil
					refresh()
				end
			end
		end
	end)

	if UIState.isMenuOpen("TradeStall") then
		refresh()
	else
		UIState.openMenu("TradeStall")
	end
end

function TradeStallController.Init()
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborTradeStallGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 26
	gui.Parent = playerGui

	panelHandle = SidePanel.create({
		menuId = "TradeStall",
		title = "🤝 Player Trade Stall",
		headerColor = Palette.Colors.HeaderPurple,
		parent = gui,
		layout = "Center",
		widthScale = 0.72,
		heightScale = 0.88,
		maxWidth = 700,
		maxHeight = 560,
	})

	-- 1. HERO SUMMARY BANNER
	heroCard = Instance.new("Frame")
	heroCard.Name = "TradeHeroCard"
	heroCard.Size = UDim2.new(1, 0, 0, 96)
	heroCard.Position = UDim2.new(0, 0, 0, 0)
	heroCard.BackgroundColor3 = Color3.fromRGB(28, 22, 48)
	heroCard.BorderSizePixel = 0
	heroCard.ZIndex = 26
	heroCard.Parent = panelHandle.body
	ChunkyUI.addCorner(heroCard, UDim.new(0, 14))
	heroStroke = ChunkyUI.addStroke(heroCard, 2.4, Palette.Colors.HeaderPurple)

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(54, 34, 94)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 18, 36)),
	})
	grad.Rotation = 90
	grad.Parent = heroCard

	heroTitleLbl = ChunkyUI.createLabel({
		name = "HeroTitle",
		text = "🤝 Player Trade Stall",
		size = UDim2.new(0.62, -12, 0, 24),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 16,
		font = Palette.Fonts.Banner,
		xAlign = Enum.TextXAlignment.Left,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})
	heroTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	heroBadgeLbl = ChunkyUI.createLabel({
		name = "HeroBadge",
		text = "0% TAX • INSTANT PAYOUT",
		size = UDim2.new(0.36, -10, 0, 22),
		position = UDim2.new(1, -12, 0, 9),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(186, 255, 198),
		textSize = 10,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})
	heroBadgeLbl.BackgroundTransparency = 0.12
	heroBadgeLbl.BackgroundColor3 = Color3.fromRGB(24, 68, 44)
	ChunkyUI.addCorner(heroBadgeLbl, UDim.new(1, 0))

	-- Owner Slot Progress Bar
	slotTrack = Instance.new("Frame")
	slotTrack.Name = "SlotTrack"
	slotTrack.Size = UDim2.new(0.64, -14, 0, 24)
	slotTrack.Position = UDim2.new(0, 12, 0, 40)
	slotTrack.BackgroundColor3 = Color3.fromRGB(14, 16, 28)
	slotTrack.BorderSizePixel = 0
	slotTrack.ClipsDescendants = true
	slotTrack.ZIndex = 27
	slotTrack.Parent = heroCard
	ChunkyUI.addCorner(slotTrack, UDim.new(1, 0))
	ChunkyUI.addStroke(slotTrack, 1.6, Color3.fromRGB(82, 62, 132))

	slotFill = Instance.new("Frame")
	slotFill.Size = UDim2.fromScale(0, 1)
	slotFill.BackgroundColor3 = Palette.Colors.HeaderPurple
	slotFill.BorderSizePixel = 0
	slotFill.ZIndex = 28
	slotFill.Parent = slotTrack
	ChunkyUI.addCorner(slotFill, UDim.new(1, 0))

	slotText = ChunkyUI.createLabel({
		name = "SlotText",
		text = "0 / 6 Slots Listed",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		parent = slotTrack,
		zIndex = 29,
		stroke = true,
	})

	-- Preset Safe Tagline Cycler Button (Owner only)
	taglineBtn = ChunkyUI.createGlossyButton({
		name = "TaglineCycleBtn",
		text = "🏷 Sign: None",
		size = UDim2.new(0.34, -12, 0, 32),
		position = UDim2.new(1, -12, 0, 36),
		anchorPoint = Vector2.new(1, 0),
		color = Color3.fromRGB(64, 48, 108),
		textSize = 11,
		parent = heroCard,
		zIndex = 28,
		onClick = function()
			local st = State.get()
			local curId = tostring(st.tradeStallTagline or "Default")
			local curIdx = 1
			for idx, def in ipairs(TradeConfig.Taglines) do
				if def.id == curId then
					curIdx = idx
					break
				end
			end
			local nextDef = TradeConfig.Taglines[(curIdx % #TradeConfig.Taglines) + 1]
			Net.get("TradeSetTagline"):FireServer(nextDef.id)
		end,
	})

	-- Buyer Wallet Strip (Visitor only)
	buyerWalletLbl = ChunkyUI.createLabel({
		name = "BuyerWallet",
		text = "💰 Your Coins: $0   •   🎒 Bag Space: 0 / 5",
		size = UDim2.new(1, -24, 0, 26),
		position = UDim2.new(0, 12, 0, 44),
		textColor = Color3.fromRGB(255, 232, 128),
		textSize = 14,
		xAlign = Enum.TextXAlignment.Left,
		parent = heroCard,
		zIndex = 28,
		stroke = true,
	})
	buyerWalletLbl.Visible = false

	-- Helpful footer tip inside HeroCard
	ChunkyUI.createLabel({
		name = "HeroHint",
		text = "Set your own Coin price ($1 – $10M) • Other players walk up & buy straight from your stall!",
		size = UDim2.new(1, -24, 0, 16),
		position = UDim2.new(0, 12, 1, -20),
		textColor = Color3.fromRGB(186, 182, 218),
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = heroCard,
		zIndex = 27,
	})

	-- 2. SEGMENTED TAB BAR
	tabBar = Instance.new("Frame")
	tabBar.Name = "TradeTabs"
	tabBar.Size = UDim2.new(1, 0, 0, 40)
	tabBar.Position = UDim2.new(0, 0, 0, 104)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 26
	tabBar.Parent = panelHandle.body

	-- 2B. FISH SOURCE SUB-TOGGLE (Bag vs Aquarium!)
	fishSourceBar = Instance.new("Frame")
	fishSourceBar.Name = "FishSourceBar"
	fishSourceBar.Size = UDim2.new(1, 0, 0, 32)
	fishSourceBar.Position = UDim2.new(0, 0, 0, 150)
	fishSourceBar.BackgroundTransparency = 1
	fishSourceBar.Visible = false
	fishSourceBar.ZIndex = 26
	fishSourceBar.Parent = panelHandle.body

	srcBagBtn = ChunkyUI.createGlossyButton({
		name = "SourceBagBtn",
		text = "🎒 From Bag (0)",
		size = UDim2.new(0.5, -4, 1, 0),
		position = UDim2.new(0, 0, 0, 0),
		color = Palette.Colors.HeaderSky,
		textSize = 12,
		parent = fishSourceBar,
		zIndex = 27,
		onClick = function()
			fishListSource = "Bag"
			closePriceDraft()
			refresh()
		end,
	})

	srcAqBtn = ChunkyUI.createGlossyButton({
		name = "SourceAquariumBtn",
		text = "🐠 From Aquarium (0)",
		size = UDim2.new(0.5, -4, 1, 0),
		position = UDim2.new(0.5, 4, 0, 0),
		color = Palette.Colors.DarkCardBg,
		textSize = 12,
		parent = fishSourceBar,
		zIndex = 27,
		onClick = function()
			fishListSource = "Aquarium"
			closePriceDraft()
			refresh()
		end,
	})

	-- 3. INLINE PRICE SETTER CARD (appears cleanly inside panel, never stacks modals!)
	priceBar = Instance.new("Frame")
	priceBar.Name = "InlinePriceSetter"
	priceBar.Size = UDim2.new(1, 0, 0, 88)
	priceBar.Position = UDim2.new(0, 0, 0, 152)
	priceBar.BackgroundColor3 = Color3.fromRGB(24, 34, 54)
	priceBar.BorderSizePixel = 0
	priceBar.Visible = false
	priceBar.ZIndex = 28
	priceBar.Parent = panelHandle.body
	ChunkyUI.addCorner(priceBar, UDim.new(0, 12))
	ChunkyUI.addStroke(priceBar, 2.2, Palette.Colors.HeaderGold)

	priceTitleLbl = ChunkyUI.createLabel({
		name = "DraftTitle",
		text = "🏷 Set Price",
		size = UDim2.new(0.68, -12, 0, 20),
		position = UDim2.new(0, 10, 0, 6),
		textColor = Color3.fromRGB(255, 240, 168),
		textSize = 13,
		xAlign = Enum.TextXAlignment.Left,
		parent = priceBar,
		zIndex = 29,
		stroke = true,
	})
	priceTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	priceRefLbl = ChunkyUI.createLabel({
		name = "DraftRef",
		text = "NPC Ref: $100",
		size = UDim2.new(0.30, -10, 0, 20),
		position = UDim2.new(1, -10, 0, 6),
		anchorPoint = Vector2.new(1, 0),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Right,
		parent = priceBar,
		zIndex = 29,
	})

	-- Coin Price TextBox
	priceInput = Instance.new("TextBox")
	priceInput.Name = "PriceTextBox"
	priceInput.Size = UDim2.fromOffset(132, 34)
	priceInput.Position = UDim2.new(0, 10, 0, 30)
	priceInput.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	priceInput.BorderSizePixel = 0
	priceInput.FontFace = Palette.Fonts.Heading
	priceInput.PlaceholderText = "Price ($)"
	priceInput.Text = "100"
	priceInput.TextColor3 = Color3.fromRGB(154, 255, 182)
	priceInput.TextSize = 16
	priceInput.ClearTextOnFocus = false
	priceInput.ZIndex = 29
	priceInput.Parent = priceBar
	ChunkyUI.addCorner(priceInput, UDim.new(0, 8))
	ChunkyUI.addStroke(priceInput, 2.0, Palette.Colors.HeaderSky)

	priceInput:GetPropertyChangedSignal("Text"):Connect(function()
		if not activeDraft then
			return
		end
		local digits = string.gsub(priceInput.Text, "[^%d]", "")
		if digits ~= priceInput.Text then
			priceInput.Text = digits
			return
		end
		activeDraft.currentPrice = tonumber(digits) or 0
		updatePriceDraftVisuals()
	end)

	-- Quick Multiplier / Nudge Chips for effortless mobile & PC pricing
	local chips = {
		{ label = "1×", fn = function(d: PriceDraft) return d.referenceValue end },
		{ label = "2×", fn = function(d: PriceDraft) return d.referenceValue * 2 end },
		{ label = "5×", fn = function(d: PriceDraft) return d.referenceValue * 5 end },
		{ label = "+100", fn = function(d: PriceDraft) return d.currentPrice + 100 end },
		{ label = "+1k", fn = function(d: PriceDraft) return d.currentPrice + 1000 end },
	}
	for cIdx, chip in ipairs(chips) do
		ChunkyUI.createGlossyButton({
			name = "Chip_" .. chip.label,
			text = chip.label,
			size = UDim2.fromOffset(48, 24),
			position = UDim2.new(0, 150 + (cIdx - 1) * 52, 0, 35),
			color = Color3.fromRGB(52, 62, 88),
			textSize = 11,
			parent = priceBar,
			zIndex = 29,
			onClick = function()
				if not activeDraft then
					return
				end
				local nextVal = math.clamp(math.floor(chip.fn(activeDraft) + 0.5), TradeConfig.MinPrice, TradeConfig.MaxPrice)
				activeDraft.currentPrice = nextVal
				priceInput.Text = tostring(nextVal)
				updatePriceDraftVisuals()
			end,
		})
	end

	priceConfirmBtn = ChunkyUI.createGlossyButton({
		name = "ConfirmPriceBtn",
		text = "LIST $100",
		size = UDim2.fromOffset(124, 38),
		position = UDim2.new(1, -60, 0, 28),
		anchorPoint = Vector2.new(1, 0),
		color = Palette.Colors.Success,
		textSize = 12,
		parent = priceBar,
		zIndex = 29,
		onClick = function()
			if not activeDraft then
				return
			end
			local okP, intP, errMsg = TradeConfig.validatePrice(activeDraft.currentPrice)
			if not okP then
				ToastQueue.push({ text = errMsg or "Enter a valid price!", color = Palette.Colors.DangerAlert, duration = 2.4, channel = "Center" })
				return
			end
			local d = activeDraft
			closePriceDraft()
			if d.mode == "ListFish" then
				Net.get("TradeListItem"):FireServer("Fish", d.itemKey, intP, d.source or "Bag")
			elseif d.mode == "ListPotion" then
				Net.get("TradeListItem"):FireServer("Potion", d.itemKey, intP, nil)
			elseif d.mode == "EditPrice" then
				Net.get("TradeUpdatePrice"):FireServer(d.itemKey, intP)
			end
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "CancelPriceBtn",
		text = "✕",
		size = UDim2.fromOffset(42, 38),
		position = UDim2.new(1, -10, 0, 28),
		anchorPoint = Vector2.new(1, 0),
		color = Palette.Colors.DangerAlert,
		textSize = 14,
		parent = priceBar,
		zIndex = 29,
		onClick = function()
			closePriceDraft()
			refresh()
		end,
	})

	-- 4. SCROLLING LIST
	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "TradeScroll"
	scroll.Size = UDim2.new(1, 0, 1, -152)
	scroll.Position = UDim2.new(0, 0, 0, 152)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = panelHandle.body
	ChunkyUI.styleScrollFrame(scroll)

	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 8)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.Parent = scroll

	-- 5. RECENT SALES FOOTER BAR (Owner only when sales occurred this session)
	recentSalesBar = Instance.new("Frame")
	recentSalesBar.Name = "RecentSalesBar"
	recentSalesBar.Size = UDim2.new(1, 0, 0, 32)
	recentSalesBar.Position = UDim2.new(0, 0, 1, -32)
	recentSalesBar.BackgroundColor3 = Color3.fromRGB(20, 44, 34)
	recentSalesBar.BorderSizePixel = 0
	recentSalesBar.Visible = false
	recentSalesBar.ZIndex = 27
	recentSalesBar.Parent = panelHandle.body
	ChunkyUI.addCorner(recentSalesBar, UDim.new(0, 8))
	ChunkyUI.addStroke(recentSalesBar, 1.6, Palette.Colors.Success)

	recentSalesLbl = ChunkyUI.createLabel({
		name = "RecentSalesText",
		text = "",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.new(0, 8, 0, 0),
		textColor = Color3.fromRGB(178, 255, 198),
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = recentSalesBar,
		zIndex = 28,
	})
	recentSalesLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- Reactive Listeners
	State.onChanged(function()
		if UIState.isMenuOpen("TradeStall") then
			refresh()
		end
	end)

	UIState.onChanged(function(snap)
		if snap.activeMenu == "TradeStall" then
			refresh()
		else
			closePriceDraft()
			pendingBuyListingId = nil
		end
	end)

	-- Trade Sale / Purchase Notifications (works even when Seller is fishing far away!)
	Net.get("TradeNotification").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		local role = tostring(payload.role or "")
		local msg = tostring(payload.message or "")
		if role == "Seller" then
			table.insert(recentSales, 1, {
				counterparty = tostring(payload.counterparty or "Player"),
				itemName = tostring(payload.itemName or "Item"),
				price = tonumber(payload.price) or 0,
				timestamp = tonumber(payload.timestamp) or os.time(),
			})
			while #recentSales > 10 do
				table.remove(recentSales)
			end
			if UIState.isMenuOpen("TradeStall") then
				refresh()
			end
		end
		if msg ~= "" then
			ToastQueue.push({
				text = msg,
				color = if role == "Seller" then Palette.Colors.HeaderGold else Palette.Colors.Success,
				duration = 3.6,
				channel = "Center",
				priority = "High",
			})
		end
	end)

	-- Auto-close when walking far away from the opened Trade Stall + clear waypoint on arrival
	task.spawn(function()
		while true do
			task.wait(0.45)
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				if UIState.isMenuOpen("TradeStall") and activePlotId > 0 then
					local stallPos = getPlotTradeStallPos(getPlotModelById(activePlotId))
					if stallPos and (hrp.Position - stallPos).Magnitude > TradeConfig.AutoCloseDistance then
						UIState.closeMenu()
					end
				end
				if waypointTargetPlotId > 0 then
					local wpPos = getPlotTradeStallPos(getPlotModelById(waypointTargetPlotId))
					if not wpPos or (hrp.Position - wpPos).Magnitude <= 14 then
						clearWaypoint()
					end
				end
			end
		end
	end)
end

return TradeStallController
