--!strict

-- Harbor Shop, Harbor Quartermaster & 360° Showroom Controller (Wood-and-Brass Pixelated Chrome)
-- Features:
--   • 5-Tab Harbor Shop (Bags, Boats, Nets, Rods, VIP) + 3-Tab Quartermaster (Bags, Auto, 2× Cash)
--   • Left 3D-Icon Tab Rail, Live Search, Live $ Cash | Pearls balance pill, Smart Default Selection
--   • Persistent 3D Thumbnail Row Cache w/ Gold-to-Cyan Selection Highlight & Bottom Context Cards (VIP/Nets)
--   • Right Inline 360° Turntable Inspector atop MagicaVoxel ShopPedestal (Stone / Water for Boats)
--     with live green upgrade comparison deltas & Owned-Rod "UPGRADE IN INVENTORY →" shortcut
--   • Full-Modal Wood-and-Brass 360° Showroom (orbit, pitch, wheel zoom, Boat camera presets, direct CTA)
--   • Wood-and-Brass Purchase Confirmation Overlay w/ scale-pop & layered Esc back-navigation

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local BoatsConfig = require(Shared.Config.Boats)
local NetsConfig = require(Shared.Config.Nets)
local HarborConfig = require(Shared.Config.Harbor)
local MonetizationConfig = require(Shared.Config.Monetization)
local Progression = require(Shared.Config.Progression)
local QuestConfig = require(Shared.Config.Quest)
local Format = require(Shared.Util.Format)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local Client = script.Parent.Parent
local State = require(Client.State)
local ChunkyUI = require(Client.UI.ChunkyUI)
local SidePanel = require(Client.UI.SidePanel)
local UIState = require(Client.UI.UIState)
local ToastQueue = require(Client.UI.ToastQueue)
local UiArrowTutorial = require(Client.UI.UiArrowTutorial)
local EffectsController = require(Client.Controllers.EffectsController)
local BagController = require(Client.Controllers.BagController)

local M = Palette.HarborModal

local ShopController = {}

type StatTileSpec = {
	label: string,
	value: string,
	valueColor: Color3?,
}

type ShopItemData = {
	key: string,
	category: string,
	itemId: string,
	title: string,
	subtitle: string,
	badgeText: string,
	badgeColor: Color3,
	statusText: string,
	statusColor: Color3,
	categoryPill: string,
	categoryPillColor: Color3,
	description: string,
	ctaText: string,
	ctaColor: Color3,
	ctaEnabled: boolean,
	spec: ShopPreviewBuilder.PreviewSpec,
	pedestalStyle: "Stone" | "Water",
	stats: { StatTileSpec },
	searchText: string,
	isNextUpgrade: boolean?,
	isOwnedRod: boolean?,
	arrowTargetKey: string?,
	onAction: () -> (),
}

local TAB_META: { [string]: { badge: string, banner: string } } = {
	Bags = {
		badge = "Merchant Stall • Inventory Bags",
		banner = "Add capacity to your inventory — carry more fish before stocking or selling!",
	},
	Boats = {
		badge = "Merchant Stall • Boats & Fleet",
		banner = "Expand your fleet — buy boats to sail deeper waters, transport more fish, and unlock new areas!",
	},
	Nets = {
		badge = "Merchant Stall • Nets & Offline",
		banner = "Deploy passive trawl nets & raise offline fishing limits — earn fish while away!",
	},
	Rods = {
		badge = "Merchant Stall • Fishing Rods",
		banner = "Upgrade your fishing rods — boost luck, casting power, and auto-fish speed!",
	},
	VIP = {
		badge = "Merchant Stall • VIP Services",
		banner = "Summon high-roller VIP buyers to your stall — earn guaranteed bonus tips on rare fish!",
	},
	AutoCollect = {
		badge = "Quartermaster • Auto-Idle",
		banner = "Buy each Cash+Pearl Auto-Idle Boost once per day (non-stacking), or grab the 12-Hour Robux Boost anytime!",
	},
	DoubleCash = {
		badge = "Quartermaster • 2× Cash",
		banner = "Unlock Permanent 2× Cash (∞), or claim 1 Daily 1-Hour 2× Cash Boost (non-stacking)!",
	},
	DoubleXp = {
		badge = "Quartermaster • 2× EXP",
		banner = "Unlock Permanent 2× EXP (∞) — double XP from every catch, sale, quest, bounty & mission!",
	},
}

local shopPanel: SidePanel.SidePanelHandle
local activeTab = "Rods"
local bagsOnlyMode = false
local searchQuery = ""
local selectedItemKey: string? = nil
local lastSignature = ""
local mounted = false

-- Cached Roblox Marketplace product/pass availability & live price
type MarketProductCacheEntry = {
	available: boolean,
	priceRobux: number?,
}
local productInfoCache: { [string]: MarketProductCacheEntry } = {}
local productInfoFetching: { [string]: boolean } = {}
local productInfoRevision = 0

local function getMarketAvailability(id: number, infoType: Enum.InfoType, fallbackPrice: number): (boolean, number)
	if id <= 0 then
		return false, fallbackPrice
	end
	local cacheKey = tostring(infoType.Value) .. ":" .. tostring(id)
	local cached = productInfoCache[cacheKey]
	if cached then
		return cached.available, cached.priceRobux or fallbackPrice
	end
	if not productInfoFetching[cacheKey] then
		productInfoFetching[cacheKey] = true
		task.spawn(function()
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(id, infoType)
			end)
			if ok and type(info) == "table" then
				local onSale = (info.IsForSale == true)
				local pRobux = tonumber(info.PriceInRobux)
				productInfoCache[cacheKey] = {
					available = onSale,
					priceRobux = if pRobux and pRobux > 0 then pRobux else fallbackPrice,
				}
			else
				-- Studio offline / API error fallback: still allow testing if ID > 0
				productInfoCache[cacheKey] = {
					available = true,
					priceRobux = fallbackPrice,
				}
			end
			productInfoFetching[cacheKey] = nil
			productInfoRevision += 1
			if mounted and UIState.isMenuOpen("Shop") then
				ShopController.refresh(State.get())
			end
		end)
	end
	return true, fallbackPrice
end

-- Left Rail
local tabButtons: { [string]: { btn: TextButton, setActive: (boolean) -> (), order: number, isQuartermaster: boolean } } = {}

-- Center Column
local bannerLabel: TextLabel
local balanceCashLabel: TextLabel
local balancePearlLabel: TextLabel
local itemScroll: ScrollingFrame
local contextBottomCard: Frame
local contextCardTitle: TextLabel
local contextCardFooter: TextLabel
local contextSlots: { { frame: Frame, titleLbl: TextLabel, valueLbl: TextLabel, iconLbl: TextLabel } } = {}

type RowCacheEntry = {
	row: TextButton,
	outerGlow: UIStroke,
	titleLbl: TextLabel,
	subLbl: TextLabel,
	thumbBtn: TextButton,
	thumbVp: ViewportFrame,
	actionBtn: TextButton,
	actionStroke: UIStroke,
	actionLbl: TextLabel,
	lastSpecKey: string,
	itemRef: ShopItemData?,
}
local rowCache: { [string]: RowCacheEntry } = {}

-- Right Inspector
local inspectorCard: Frame
local inspectorStage: Frame
local inspectorVp: ViewportFrame
local inspectorNameLbl: TextLabel
local inspectorStatusBadge: Frame
local inspectorStatusLbl: TextLabel
local inspectorCategoryBadge: Frame
local inspectorCategoryLbl: TextLabel
local inspectorDescLbl: TextLabel
local inspectorStatsGrid: Frame
local inspectorStatTiles: { { frame: Frame, labelLbl: TextLabel, valueLbl: TextLabel } } = {}
local inspectorUpgradeBtn: TextButton
local inspectorCtaBtn: TextButton
local inspectorCtaLbl: TextLabel
local inspectorCtaStroke: UIStroke
local currentInspectorItem: ShopItemData? = nil
local lastInspectorSpecKey = ""

-- Full-Modal 360° Showroom Overlay
local showroomOverlay: Frame
local showroomScale: UIScale
local showroomTitleLbl: TextLabel
local showroomBadgeLbl: TextLabel
local showroomVp: ViewportFrame
local showroomBoatPresetsRow: Frame
local showroomStatsRow: Frame
local showroomStatChips: { { frame: Frame, lbl: TextLabel } } = {}
local showroomSpinBtn: TextButton
local showroomSpinLbl: TextLabel
local showroomCtaBtn: TextButton
local showroomCtaLbl: TextLabel
local showroomCam: Camera? = nil
local showroomCenter = Vector3.zero
local showroomBaseDist = 10
local showroomZoom = 1.0
local showroomYaw = 0.68
local showroomPitch = 0.36
local showroomDragging = false
local showroomLastDragPos = Vector2.zero
local showroomAutoSpin = true
local showroomItemRef: ShopItemData? = nil
local showroomConn: RBXScriptConnection? = nil
local showroomMoveConn: RBXScriptConnection? = nil
local showroomEndConn: RBXScriptConnection? = nil
local showroomWheelConn: RBXScriptConnection? = nil

-- Purchase Confirmation Overlay
local confirmOverlay: Frame
local confirmScale: UIScale
local confirmTitleLbl: TextLabel
local confirmMsgLbl: TextLabel
local confirmVp: ViewportFrame
local pendingBuy: { category: string, itemId: string }? = nil

local function countDiscoveredFish(state: any): number
	local idx = if type(state.index) == "table" then state.index else {}
	local n = 0
	for _ in pairs(idx) do
		n += 1
	end
	return n
end

local function syncOverlayAttr()
	local lp = Players.LocalPlayer
	if lp then
		local open = (showroomOverlay and showroomOverlay.Visible) or (confirmOverlay and confirmOverlay.Visible)
		lp:SetAttribute("_ShopOverlayOpen", open == true)
	end
end

local function popOpenOverlay(frame: Frame, scaleInst: UIScale)
	frame.Visible = true
	scaleInst.Scale = 0.90
	TweenService:Create(scaleInst, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()
	syncOverlayAttr()
end

local function updateShowroomCamera()
	if not showroomCam or not showroomCam.Parent then
		return
	end
	local cp = math.cos(showroomPitch)
	local sp = math.sin(showroomPitch)
	local offset = Vector3.new(math.sin(showroomYaw) * cp, sp, math.cos(showroomYaw) * cp) * (showroomBaseDist * showroomZoom)
	showroomCam.CFrame = CFrame.lookAt(showroomCenter + offset, showroomCenter)
end

local function closeShowroom()
	showroomDragging = false
	if showroomConn then
		showroomConn:Disconnect()
		showroomConn = nil
	end
	if showroomMoveConn then
		showroomMoveConn:Disconnect()
		showroomMoveConn = nil
	end
	if showroomEndConn then
		showroomEndConn:Disconnect()
		showroomEndConn = nil
	end
	if showroomWheelConn then
		showroomWheelConn:Disconnect()
		showroomWheelConn = nil
	end
	if showroomOverlay then
		showroomOverlay.Visible = false
	end
	if showroomVp then
		for _, ch in ipairs(showroomVp:GetChildren()) do
			ch:Destroy()
		end
	end
	showroomCam = nil
	showroomItemRef = nil
	syncOverlayAttr()
end

local function closeConfirm()
	if confirmOverlay then
		confirmOverlay.Visible = false
	end
	pendingBuy = nil
	if confirmVp then
		for _, ch in ipairs(confirmVp:GetChildren()) do
			ch:Destroy()
		end
	end
	syncOverlayAttr()
end

local function openShowroomForItem(item: ShopItemData)
	if not showroomOverlay or not showroomVp then
		return
	end
	closeConfirm()
	closeShowroom()

	showroomItemRef = item
	showroomAutoSpin = true
	showroomSpinLbl.Text = "SPIN: ON"
	showroomTitleLbl.Text = "360° SHOWROOM  •  " .. string.upper(item.title)
	showroomBadgeLbl.Text = item.categoryPill

	-- Boat camera presets only shown for Boats
	showroomBoatPresetsRow.Visible = (item.spec.kind == "Boat")

	-- Populate key stat chips
	for i, chip in ipairs(showroomStatChips) do
		local st = item.stats[i]
		if st then
			chip.frame.Visible = true
			chip.lbl.Text = string.format("%s: %s", st.label, st.value)
			chip.lbl.TextColor3 = st.valueColor or Color3.new(1, 1, 1)
		else
			chip.frame.Visible = false
		end
	end

	showroomCtaLbl.Text = item.ctaText
	showroomCtaBtn.BackgroundColor3 = item.ctaColor
	showroomCtaBtn.Active = item.ctaEnabled

	popOpenOverlay(showroomOverlay, showroomScale)

	local model, viewDir, zoomMult = ShopPreviewBuilder.buildWithPedestal(item.spec, item.pedestalStyle)
	local center, dist, baseDir = ChunkyUI.setViewportModel(showroomVp, model, viewDir, zoomMult)
	showroomCam = showroomVp.CurrentCamera
	showroomCenter = center or Vector3.zero
	showroomBaseDist = dist or 12
	showroomZoom = 1.0
	local bd = baseDir or Vector3.new(0.7, 0.42, -0.55).Unit
	showroomYaw = math.atan2(bd.X, bd.Z)
	showroomPitch = math.clamp(math.asin(math.clamp(bd.Y, -0.92, 0.92)), 0.12, 1.10)
	updateShowroomCamera()

	showroomMoveConn = UserInputService.InputChanged:Connect(function(input)
		if not showroomDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local curPos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = curPos - showroomLastDragPos
			showroomLastDragPos = curPos
			showroomYaw -= delta.X * 0.012
			showroomPitch = math.clamp(showroomPitch + delta.Y * 0.009, 0.08, 1.25)
			updateShowroomCamera()
		end
	end)
	showroomEndConn = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			showroomDragging = false
		end
	end)
	showroomWheelConn = showroomVp.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			showroomZoom = math.clamp(showroomZoom - input.Position.Z * 0.10, 0.55, 1.85)
			updateShowroomCamera()
		end
	end)
	showroomConn = RunService.RenderStepped:Connect(function(dt)
		if not showroomOverlay.Visible then
			closeShowroom()
			return
		end
		if showroomAutoSpin and not showroomDragging then
			showroomYaw += math.min(dt, 0.05) * 0.42
			updateShowroomCamera()
		end
	end)
end

local function requestShopBuy(
	category: string,
	itemId: string,
	displayName: string,
	price: number,
	spec: ShopPreviewBuilder.PreviewSpec,
	pedestalStyle: "Stone" | "Water",
	customMessage: string?
)
	if price >= 2000 or customMessage ~= nil then
		pendingBuy = { category = category, itemId = itemId }
		confirmTitleLbl.Text = "CONFIRM PURCHASE"
		confirmMsgLbl.Text = customMessage or string.format("Buy %s for %s?", displayName, Format.money(price))
		local m, dir, zm = ShopPreviewBuilder.buildWithPedestal(spec, pedestalStyle)
		local center, dist, bDir = ChunkyUI.setViewportModel(confirmVp, m, dir, zm)
		ChunkyUI.bindViewportDragSpin(confirmVp, center, dist, bDir)
		popOpenOverlay(confirmOverlay, confirmScale)
	else
		Net.get("BuyItem"):FireServer(category, itemId)
	end
end

local function computeSignature(state: any): string
	local money = math.floor(tonumber(state.money) or 0)
	local pearls = math.floor(tonumber(state.pearls) or 0)
	local lvl = math.floor(tonumber(state.level) or 1)
	local ownedCount = 0
	for _, tblName in ipairs({ "rods", "boats", "nets" }) do
		local t = state[tblName]
		if type(t) == "table" then
			for _, v in pairs(t) do
				if v then
					ownedCount += 1
				end
			end
		end
	end
	local autoRem = math.max(0, math.floor((tonumber(state.autoCollectExpiresAt) or 0) - os.time()))
	local dblRem = math.max(0, math.floor((tonumber(state.doubleCashExpiresAt) or 0) - os.time()))
	local vipRem = math.max(0, MonetizationConfig.CallVipCooldownSeconds - (os.time() - (tonumber(state.lastVipCall) or 0)))
	local dailyMap = if type(state.dailyBoostPurchaseDays) == "table" then state.dailyBoostPurchaseDays else {}
	local todayKey = QuestConfig.getDailyMissionDayKey(tonumber(state.serverTime) or os.time())
	return table.concat({
		activeTab,
		if bagsOnlyMode then "QM" else "SHOP",
		searchQuery,
		tostring(money),
		tostring(pearls),
		tostring(lvl),
		tostring(state.bag or ""),
		tostring(state.equippedRod or ""),
		tostring(state.equippedBoat or ""),
		tostring(state.offlineCapHours or 2),
		tostring(ownedCount),
		tostring(countDiscoveredFish(state)),
		tostring(math.floor(autoRem / 30)),
		tostring(math.floor(dblRem / 30)),
		tostring(state.hasDoubleCashPass == true),
		tostring(state.hasDoubleXpPass == true),
		tostring(todayKey),
		tostring(dailyMap.AutoCollect1h or 0),
		tostring(dailyMap.AutoCollect4h or 0),
		tostring(dailyMap.DoubleCash1h or 0),
		tostring(productInfoRevision),
		tostring(vipRem),
	}, "|")
end

local function buildItemsForTab(state: any, tabId: string): { ShopItemData }
	local items: { ShopItemData } = {}
	local money = tonumber(state.money) or 0
	local pearls = tonumber(state.pearls) or 0
	local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))
	local idxCount = countDiscoveredFish(state)
	local disabledCol = Color3.fromRGB(72, 82, 102)
	local lockCol = Color3.fromRGB(64, 72, 92)
	local greenCol = Color3.fromRGB(68, 224, 134)
	local goldCol = Color3.fromRGB(255, 206, 62)

	if tabId == "Bags" then
		local currentBag = BagsConfig.ById[state.bag]
		local currentOrder = if currentBag then currentBag.order else 1
		local currentCap = if currentBag then currentBag.capacity else 5
		for _, bag in ipairs(BagsConfig.List) do
			local owned = bag.order <= currentOrder
			local isEq = (state.bag == bag.id)
			local gain = math.max(0, bag.capacity - currentCap)
			local reqLvl = Progression.getRequiredLevel("Bag", bag.id)
			local lockMsg = Progression.describeLock("Bag", bag.id, playerLevel)
			local canAfford = money >= bag.price
			local spec: ShopPreviewBuilder.PreviewSpec = { kind = "Bag", id = bag.id }

			local badgeText = if owned then "OWNED" elseif lockMsg then string.format("LV. %d", reqLvl) else Format.money(bag.price)
			local badgeCol = if owned then disabledCol elseif lockMsg then lockCol elseif canAfford then Palette.Colors.Success else disabledCol
			local sub = if owned
				then string.format("Holds %d fish • Capacity upgrade", bag.capacity)
				elseif lockMsg then string.format("Requires Level %d (you are Lv.%d) • %s", reqLvl, playerLevel, Format.money(bag.price))
				elseif gain > 0 then string.format("Adds capacity (+%d slots • Holds %d fish)", gain, bag.capacity)
				else string.format("Holds %d fish", bag.capacity)

			local capValue = if (not owned and gain > 0) then string.format("%d Fish (+%d)", bag.capacity, gain) else string.format("%d Fish", bag.capacity)
			local actionFn: () -> ()
			local ctaText: string
			local ctaColor: Color3
			local ctaEnabled = true
			if owned then
				ctaText = if isEq then "CURRENTLY EQUIPPED" else "ALREADY OWNED"
				ctaColor = disabledCol
				ctaEnabled = false
				actionFn = function()
					ToastQueue.push("You already own " .. bag.displayName .. " or better!", "Warning")
				end
			elseif lockMsg then
				ctaText = string.format("REQUIRES LEVEL %d", reqLvl)
				ctaColor = lockCol
				ctaEnabled = false
				actionFn = function()
					ToastQueue.push(lockMsg .. "!", "Error")
				end
			else
				ctaText = string.format("PURCHASE • %s", Format.money(bag.price))
				ctaColor = if canAfford then Palette.Colors.Success else disabledCol
				actionFn = function()
					requestShopBuy("Bag", bag.id, bag.displayName, bag.price, spec, "Stone")
				end
			end

			table.insert(items, {
				key = "Bag_" .. bag.id,
				category = "Bag",
				itemId = bag.id,
				title = bag.displayName,
				subtitle = sub,
				badgeText = badgeText,
				badgeColor = badgeCol,
				statusText = if owned then "OWNED" elseif lockMsg then string.format("LOCKED • LV. %d REQUIRED", reqLvl) else "AVAILABLE TO BUY",
				statusColor = if owned then Color3.fromRGB(162, 184, 214) elseif lockMsg then Color3.fromRGB(255, 198, 92) else Color3.fromRGB(142, 246, 178),
				categoryPill = if (not owned and gain > 0) then string.format("+%d SLOTS • HOLDS %d FISH", gain, bag.capacity) else "INVENTORY BAG",
				categoryPillColor = Color3.fromRGB(54, 152, 206),
				description = string.format("Upgrade your harbor carry sack to hold %d fish per trip.", bag.capacity),
				ctaText = ctaText,
				ctaColor = ctaColor,
				ctaEnabled = ctaEnabled,
				spec = spec,
				pedestalStyle = "Stone",
				stats = {
					{ label = "Capacity", value = capValue, valueColor = if gain > 0 and not owned then greenCol else nil },
					{ label = "Gain", value = if gain > 0 then string.format("+%d Inventory Slots", gain) else "Starter Bag" },
					{ label = "Price", value = Format.money(bag.price), valueColor = if canAfford then greenCol else Color3.fromRGB(255, 168, 128) },
					{ label = "Required", value = string.format("Lv. %d (You: Lv. %d)", reqLvl, playerLevel) },
				},
				searchText = string.lower(bag.displayName .. " " .. sub .. " bag capacity"),
				isNextUpgrade = (bag.order == currentOrder + 1),
				arrowTargetKey = if bag.id == "CanvasSack" then "ShopBuy_CanvasSack" else nil,
				onAction = actionFn,
			})
		end
	elseif tabId == "Rods" then
		local rodLevels = state.rodLevels or {}
		local eqRodId = state.equippedRod or "WoodenPierRod"
		local eqRodLvl = math.clamp(math.floor(tonumber(rodLevels[eqRodId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
		local eqStats = RodsConfig.getRodStats(eqRodId, eqRodLvl)
		local eqChallenge = RodsConfig.getCatchChallenge("Mythic", eqRodId, eqRodLvl, false)
		local eqAuto = RodsConfig.getAutoFishReelInterval(eqRodId, eqRodLvl)

		for _, rod in ipairs(RodsConfig.List) do
			if (rod :: any).hiddenInShop == true then
				continue
			end
			local owned = state.rods and state.rods[rod.id] == true
			local equipped = (eqRodId == rod.id)
			local rLvl = if owned then math.clamp(math.floor(tonumber(rodLevels[rod.id]) or 1), 1, RodsConfig.MaxUpgradeLevel) else 1
			local rStats = RodsConfig.getRodStats(rod.id, rLvl)
			local rChallenge = RodsConfig.getCatchChallenge("Mythic", rod.id, rLvl, false)
			local autoSpd = RodsConfig.getAutoFishReelInterval(rod.id, rLvl)
			local luckVal = if owned then rStats.luck else rod.luck
			local luckDelta = luckVal - eqStats.luck
			local powerDelta = rChallenge.tapPower - eqChallenge.tapPower
			local autoDelta = autoSpd - eqAuto

			local spec: ShopPreviewBuilder.PreviewSpec = { kind = "Rod", id = rod.id, level = rLvl }
			local reqLvl = Progression.getRequiredLevel("Rod", rod.id)
			local lockMsg = Progression.describeLock("Rod", rod.id, playerLevel)
			local isIndexReward = (rod :: any).indexRewardOnly == true
			local canAfford = (not isIndexReward) and (not lockMsg) and money >= rod.price

			local badgeText: string
			local badgeCol: Color3
			local sub: string
			local statusText: string
			local statusCol: Color3
			local ctaText: string
			local ctaCol: Color3
			local ctaEnabled = true
			local actionFn: () -> ()

			if equipped then
				badgeText = "EQUIPPED"
				badgeCol = Color3.fromRGB(204, 152, 42)
				sub = string.format("Luck x%.2f • Power x%.2f • Auto-Fish %.2fs", luckVal, rChallenge.tapPower, autoSpd)
				statusText = "OWNED • EQUIPPED"
				statusCol = goldCol
				ctaText = "✓ EQUIPPED IN HAND"
				ctaCol = Color3.fromRGB(48, 128, 92)
				ctaEnabled = false
				actionFn = function()
					ToastQueue.push(rod.displayName .. " is equipped! Use Upgrade in Inventory to level it up.", "Info")
				end
			elseif owned then
				badgeText = "EQUIP"
				badgeCol = Palette.Colors.HeaderSky
				sub = string.format("Owned Lv.%d • Luck x%.2f • Power x%.2f", rLvl, luckVal, rChallenge.tapPower)
				statusText = string.format("OWNED • LV.%d", rLvl)
				statusCol = Color3.fromRGB(132, 224, 255)
				ctaText = "EQUIP ROD"
				ctaCol = Palette.Colors.HeaderSky
				actionFn = function()
					Net.get("EquipRod"):FireServer(rod.id)
				end
			elseif isIndexReward then
				badgeText = "20 INDEX"
				badgeCol = Palette.Colors.HeaderPurple
				sub = string.format("Exclusive Index reward! Discover 20 unique fish (%d/20).", idxCount)
				statusText = string.format("INDEX REWARD • %d/20", idxCount)
				statusCol = Color3.fromRGB(216, 156, 255)
				ctaText = string.format("DISCOVER 20 FISH (%d/20)", idxCount)
				ctaCol = Palette.Colors.HeaderPurple
				ctaEnabled = false
				actionFn = function()
					ToastQueue.push(string.format("Discover 20 unique fish in your Fish Index! (%d/20)", idxCount), "Warning")
				end
			elseif lockMsg then
				badgeText = string.format("LV. %d", reqLvl)
				badgeCol = lockCol
				sub = string.format("Requires Level %d (You: Lv. %d) • %s", reqLvl, playerLevel, Format.money(rod.price))
				statusText = string.format("LOCKED • LV. %d REQUIRED", reqLvl)
				statusCol = Color3.fromRGB(255, 198, 92)
				ctaText = string.format("REQUIRES LEVEL %d", reqLvl)
				ctaCol = lockCol
				ctaEnabled = false
				actionFn = function()
					ToastQueue.push(lockMsg .. "!", "Error")
				end
			else
				badgeText = Format.money(rod.price)
				badgeCol = if canAfford then Palette.Colors.Success else disabledCol
				sub = string.format("Luck x%.2f • Power x%.2f • Auto-Fish %.2fs", luckVal, rChallenge.tapPower, autoSpd)
				statusText = "AVAILABLE TO BUY"
				statusCol = greenCol
				ctaText = string.format("PURCHASE • %s", Format.money(rod.price))
				ctaCol = if canAfford then Palette.Colors.Success else disabledCol
				actionFn = function()
					requestShopBuy("Rod", rod.id, rod.displayName, rod.price, spec, "Stone")
				end
			end

			local luckStr = if (not owned and luckDelta > 0.005)
				then string.format("x%.2f (+%.2f)", luckVal, luckDelta)
				else string.format("x%.2f", luckVal)
			local powerStr = if (not owned and powerDelta > 0.005)
				then string.format("x%.2f (+%.2f)", rChallenge.tapPower, powerDelta)
				else string.format("x%.2f", rChallenge.tapPower)
			local autoStr = if (not owned and autoDelta < -0.005)
				then string.format("%.2fs (%.2fs)", autoSpd, autoDelta)
				else string.format("%.2fs", autoSpd)

			table.insert(items, {
				key = "Rod_" .. rod.id,
				category = "Rod",
				itemId = rod.id,
				title = rod.displayName,
				subtitle = sub,
				badgeText = badgeText,
				badgeColor = badgeCol,
				statusText = statusText,
				statusColor = statusCol,
				categoryPill = "FISHING ROD",
				categoryPillColor = Color3.fromRGB(54, 152, 206),
				description = rod.description,
				ctaText = ctaText,
				ctaColor = ctaCol,
				ctaEnabled = ctaEnabled,
				spec = spec,
				pedestalStyle = "Stone",
				stats = {
					{ label = "Luck", value = luckStr, valueColor = if not owned and luckDelta > 0.005 then greenCol else nil },
					{ label = "Power", value = powerStr, valueColor = if not owned and powerDelta > 0.005 then greenCol else nil },
					{ label = "Auto-Fish", value = autoStr, valueColor = if not owned and autoDelta < -0.005 then greenCol else nil },
					{ label = "Status", value = if equipped then "Equipped" elseif owned then ("Owned Lv." .. tostring(rLvl)) else Format.money(rod.price) },
				},
				searchText = string.lower(rod.displayName .. " " .. rod.description .. " " .. sub),
				isNextUpgrade = (not owned and not lockMsg and not isIndexReward),
				isOwnedRod = owned,
				onAction = actionFn,
			})
		end
	elseif tabId == "Boats" then
		local eqBoat = BoatsConfig.ById[state.equippedBoat or ""]
		local eqSpeed = if eqBoat then eqBoat.speed else 0
		local eqCap = if eqBoat then (eqBoat.coolerBonus or 0) else 0

		for _, boat in ipairs(BoatsConfig.List) do
			local owned = state.boats and state.boats[boat.id] == true
			local equipped = (state.equippedBoat == boat.id)
			local reqLvl = Progression.getRequiredLevel("Boat", boat.id)
			local lockMsg = Progression.describeLock("Boat", boat.id, playerLevel)
			local spec: ShopPreviewBuilder.PreviewSpec = { kind = "Boat", id = boat.id }

			local missing = {}
			if lockMsg then
				table.insert(missing, lockMsg)
			end
			if money < boat.price then
				table.insert(missing, Format.money(boat.price - money) .. " more")
			end
			if boat.pearlCost > 0 and pearls < boat.pearlCost then
				table.insert(missing, string.format("Needs %d Pearls (%d/%d)", boat.pearlCost, pearls, boat.pearlCost))
			end
			if boat.indexRequired > 0 and idxCount < boat.indexRequired then
				table.insert(missing, string.format("Needs %d Index (%d/%d)", boat.indexRequired, idxCount, boat.indexRequired))
			end
			local canAfford = (#missing == 0)
			local sub = if owned then boat.description elseif #missing > 0 then table.concat(missing, " • ") else boat.description

			local bCap = boat.coolerBonus or 0
			local spdDelta = boat.speed - eqSpeed
			local capDelta = bCap - eqCap
			local spdStr = if (not owned and eqSpeed > 0 and spdDelta > 0)
				then string.format("%d KTS (+%d)", boat.speed, spdDelta)
				else string.format("%d KTS", boat.speed)
			local capStr = if (not owned and eqCap > 0 and capDelta > 0)
				then string.format("+%d Cooler (+%d)", bCap, capDelta)
				else string.format("+%d Cooler", bCap)

			local badgeText: string
			local badgeCol: Color3
			local statusText: string
			local statusCol: Color3
			local ctaText: string
			local ctaCol: Color3
			local ctaEnabled = true
			local actionFn: () -> ()

			if equipped then
				badgeText = "DOCKED"
				badgeCol = Color3.fromRGB(48, 128, 92)
				statusText = "OWNED • DOCKED AT PIER"
				statusCol = greenCol
				ctaText = "✓ DOCKED AT PIER"
				ctaCol = Color3.fromRGB(48, 128, 92)
				ctaEnabled = false
				actionFn = function()
					ToastQueue.push(boat.displayName .. " is already docked at your pier!", "Info")
				end
			elseif owned then
				badgeText = "EQUIP"
				badgeCol = Palette.Colors.HeaderSky
				statusText = "OWNED • READY TO SAIL"
				statusCol = Color3.fromRGB(132, 224, 255)
				ctaText = "DOCK & EQUIP BOAT"
				ctaCol = Palette.Colors.HeaderSky
				actionFn = function()
					Net.get("EquipBoat"):FireServer(boat.id)
				end
			elseif lockMsg then
				badgeText = string.format("LV. %d", reqLvl)
				badgeCol = lockCol
				statusText = string.format("LOCKED • LV. %d REQUIRED", reqLvl)
				statusCol = Color3.fromRGB(255, 198, 92)
				ctaText = string.format("REQUIRES LEVEL %d", reqLvl)
				ctaCol = lockCol
				ctaEnabled = false
				actionFn = function()
					ToastQueue.push(lockMsg .. "!", "Error")
				end
			else
				badgeText = Format.money(boat.price) .. (if boat.pearlCost > 0 then ("\n+" .. tostring(boat.pearlCost) .. " Pearls") else "")
				badgeCol = if canAfford then Palette.Colors.Success else disabledCol
				statusText = if canAfford then "AVAILABLE TO BUY" else "REQUIREMENTS PENDING"
				statusCol = if canAfford then greenCol else Color3.fromRGB(255, 198, 92)
				ctaText = string.format("PURCHASE • %s", Format.money(boat.price))
				ctaCol = if canAfford then Palette.Colors.Success else disabledCol
				actionFn = function()
					requestShopBuy("Boat", boat.id, boat.displayName, boat.price, spec, "Water")
				end
			end

			table.insert(items, {
				key = "Boat_" .. boat.id,
				category = "Boat",
				itemId = boat.id,
				title = boat.displayName,
				subtitle = sub,
				badgeText = badgeText,
				badgeColor = badgeCol,
				statusText = statusText,
				statusColor = statusCol,
				categoryPill = if (boat.seats or 1) >= 4 then "LUXURY YACHT" else "HARBOR VESSEL",
				categoryPillColor = Color3.fromRGB(46, 146, 206),
				description = boat.description,
				ctaText = ctaText,
				ctaColor = ctaCol,
				ctaEnabled = ctaEnabled,
				spec = spec,
				pedestalStyle = "Water",
				stats = {
					{ label = "Requires", value = string.format("Lv. %d (You: Lv. %d)", reqLvl, playerLevel) },
					{ label = "Cost", value = if owned then "Owned" else Format.money(boat.price), valueColor = if money >= boat.price then greenCol else nil },
					{ label = "Pearls", value = if boat.pearlCost > 0 then string.format("%d / %d", math.min(pearls, boat.pearlCost), boat.pearlCost) else "None" },
					{ label = "Top Speed", value = spdStr, valueColor = if not owned and spdDelta > 0 then greenCol else nil },
					{ label = "Capacity", value = capStr, valueColor = if not owned and capDelta > 0 then greenCol else nil },
					{ label = "Index Req", value = if boat.indexRequired > 0 then string.format("%d / %d", math.min(idxCount, boat.indexRequired), boat.indexRequired) else "None" },
				},
				searchText = string.lower(boat.displayName .. " " .. boat.description .. " " .. sub),
				isNextUpgrade = (not owned and canAfford),
				onAction = actionFn,
			})
		end
	elseif tabId == "Nets" then
		local netLvls = if type(state.netLevels) == "table" then state.netLevels else {}
		for _, netInfo in ipairs(NetsConfig.List) do
			local owned = state.nets and state.nets[netInfo.id] == true
			local spec: ShopPreviewBuilder.PreviewSpec = { kind = "Net", id = netInfo.id }
			local curScoop = NetsConfig.clampScoopLevel(netLvls[netInfo.id])
			local curHaul = NetsConfig.getEffectiveCatchesPerHaul(netInfo.id, curScoop)
			local curIv = NetsConfig.getEffectiveInterval(netInfo.id, curScoop)
			local nextPrice = NetsConfig.getNextScoopPrice(netInfo.id, curScoop)
			local capTag = string.format("%dh Offline Cap", netInfo.capHours or 4)

			if owned then
				local title = if nextPrice
					then string.format("%s (Scoop Lv.%d/%d)", netInfo.displayName, curScoop, NetsConfig.MaxScoopLevel)
					else string.format("%s (MAX Lv.%d)", netInfo.displayName, NetsConfig.MaxScoopLevel)
				local canAfford = (nextPrice ~= nil) and money >= (nextPrice :: number)
				table.insert(items, {
					key = "Net_" .. netInfo.id,
					category = "NetUpgrade",
					itemId = netInfo.id,
					title = title,
					subtitle = string.format("%s • %d fish every %.1fs", capTag, curHaul, curIv),
					badgeText = if nextPrice then ("UPG " .. Format.money(nextPrice)) else "MAXED",
					badgeColor = if nextPrice and canAfford then Palette.Colors.Success else disabledCol,
					statusText = if nextPrice then "OWNED • UPGRADEABLE" else "MAX SCOOP LEVEL",
					statusColor = if nextPrice then Color3.fromRGB(132, 224, 255) else goldCol,
					categoryPill = "PASSIVE TRAWL NET",
					categoryPillColor = Color3.fromRGB(48, 168, 206),
					description = netInfo.description,
					ctaText = if nextPrice then ("UPGRADE SCOOP • " .. Format.money(nextPrice)) else "MAX SCOOP REACHED",
					ctaColor = if nextPrice and canAfford then Palette.Colors.Success else disabledCol,
					ctaEnabled = nextPrice ~= nil,
					spec = spec,
					pedestalStyle = "Stone",
					stats = {
						{ label = "Scoop Lv", value = string.format("%d / %d", curScoop, NetsConfig.MaxScoopLevel) },
						{ label = "Catch Rate", value = string.format("%d every %.1fs", curHaul, curIv), valueColor = greenCol },
						{ label = "Offline Cap", value = capTag },
						{ label = "Upgrade", value = if nextPrice then Format.money(nextPrice) else "MAX" },
					},
					searchText = string.lower(netInfo.displayName .. " trawl net passive"),
					isNextUpgrade = (nextPrice ~= nil and canAfford),
					onAction = function()
						if nextPrice then
							requestShopBuy("NetUpgrade", netInfo.id, netInfo.displayName .. " Scoop Lv." .. tostring(curScoop + 1), nextPrice, spec, "Stone")
						else
							ToastQueue.push(netInfo.displayName .. " is already maxed out!", "Info")
						end
					end,
				})
			else
				local reqLvl = Progression.getRequiredLevel("Net", netInfo.id)
				local lockMsg = Progression.describeLock("Net", netInfo.id, playerLevel)
				local canAfford = (not lockMsg) and money >= netInfo.price
				table.insert(items, {
					key = "Net_" .. netInfo.id,
					category = "Net",
					itemId = netInfo.id,
					title = netInfo.displayName,
					subtitle = if lockMsg then string.format("Requires Level %d (You: Lv. %d) • %s", reqLvl, playerLevel, Format.money(netInfo.price)) else netInfo.description,
					badgeText = if lockMsg then string.format("LV. %d", reqLvl) else Format.money(netInfo.price),
					badgeColor = if lockMsg then lockCol elseif canAfford then Palette.Colors.Success else disabledCol,
					statusText = if lockMsg then string.format("LOCKED • LV. %d REQUIRED", reqLvl) else "AVAILABLE TO BUY",
					statusColor = if lockMsg then Color3.fromRGB(255, 198, 92) else greenCol,
					categoryPill = "PASSIVE TRAWL NET",
					categoryPillColor = Color3.fromRGB(48, 168, 206),
					description = netInfo.description,
					ctaText = if lockMsg then string.format("REQUIRES LEVEL %d", reqLvl) else string.format("PURCHASE • %s", Format.money(netInfo.price)),
					ctaColor = if lockMsg then lockCol elseif canAfford then Palette.Colors.Success else disabledCol,
					ctaEnabled = not lockMsg,
					spec = spec,
					pedestalStyle = "Stone",
					stats = {
						{ label = "Requires", value = string.format("Lv. %d (You: Lv. %d)", reqLvl, playerLevel) },
						{ label = "Catch Rate", value = string.format("%d every %.1fs", curHaul, curIv) },
						{ label = "Offline Cap", value = capTag },
						{ label = "Price", value = Format.money(netInfo.price) },
					},
					searchText = string.lower(netInfo.displayName .. " " .. netInfo.description .. " trawl net"),
					isNextUpgrade = canAfford,
					onAction = function()
						if lockMsg then
							ToastQueue.push(lockMsg .. "!", "Error")
						else
							requestShopBuy("Net", netInfo.id, netInfo.displayName, netInfo.price, spec, "Stone")
						end
					end,
				})
			end
		end

		-- Offline Cap Upgrade
		local currentCap = tonumber(state.offlineCapHours) or 2
		local nextCap = nil
		for _, upg in ipairs(NetsConfig.OfflineCapUpgrades) do
			if upg.hours == currentCap + 1 then
				nextCap = upg
				break
			end
		end
		local capSpec: ShopPreviewBuilder.PreviewSpec = { kind = "OfflineCap", id = tostring(currentCap + 1) }
		if nextCap then
			local canAfford = money >= nextCap.price
			table.insert(items, {
				key = "OfflineCap",
				category = "OfflineCap",
				itemId = tostring(nextCap.hours),
				title = "Offline Cap: " .. nextCap.label,
				subtitle = string.format("Raise max offline fishing cap to %dh!", nextCap.hours),
				badgeText = Format.money(nextCap.price),
				badgeColor = if canAfford then Palette.Colors.Success else disabledCol,
				statusText = "AVAILABLE TO BUY",
				statusColor = greenCol,
				categoryPill = "OFFLINE UPGRADE",
				categoryPillColor = Color3.fromRGB(54, 152, 206),
				description = string.format("Extend passive offline accumulation from %dh to %dh.", currentCap, nextCap.hours),
				ctaText = string.format("PURCHASE • %s", Format.money(nextCap.price)),
				ctaColor = if canAfford then Palette.Colors.Success else disabledCol,
				ctaEnabled = true,
				spec = capSpec,
				pedestalStyle = "Stone",
				stats = {
					{ label = "New Cap", value = string.format("%d Hours (+1h)", nextCap.hours), valueColor = greenCol },
					{ label = "Benefit", value = "Passive Catch" },
					{ label = "Price", value = Format.money(nextCap.price), valueColor = if canAfford then greenCol else nil },
					{ label = "Required", value = string.format("Lv. 1 (You: Lv. %d)", playerLevel) },
				},
				searchText = "offline cap hours hourglass passive",
				isNextUpgrade = canAfford,
				onAction = function()
					requestShopBuy("OfflineCap", tostring(nextCap.hours), "Offline Cap " .. nextCap.label, nextCap.price, capSpec, "Stone")
				end,
			})
		else
			table.insert(items, {
				key = "OfflineCap",
				category = "OfflineCap",
				itemId = "MAX",
				title = "Offline Cap (MAX 4h)",
				subtitle = "Your offline fishing cap is maxed out!",
				badgeText = "MAXED",
				badgeColor = disabledCol,
				statusText = "MAX LEVEL",
				statusColor = goldCol,
				categoryPill = "OFFLINE UPGRADE",
				categoryPillColor = Color3.fromRGB(54, 152, 206),
				description = "Your Harbor accumulates passive catches for up to 4 full hours offline.",
				ctaText = "MAXED AT 4 HOURS",
				ctaColor = disabledCol,
				ctaEnabled = false,
				spec = capSpec,
				pedestalStyle = "Stone",
				stats = {
					{ label = "Current Cap", value = "4 Hours MAX", valueColor = goldCol },
					{ label = "Benefit", value = "Passive Catch" },
					{ label = "Price", value = "Owned" },
					{ label = "Status", value = "Maxed Out" },
				},
				searchText = "offline cap max hours",
				onAction = function()
					ToastQueue.push("Your offline fishing cap is already maxed at 4 hours!", "Info")
				end,
			})
		end
	elseif tabId == "VIP" then
		local cdRem = math.max(0, MonetizationConfig.CallVipCooldownSeconds - (os.time() - (tonumber(state.lastVipCall) or 0)))
		local vipPrice = MonetizationConfig.CallVipCashPrice
		local canVip = money >= vipPrice and cdRem == 0
		local spec: ShopPreviewBuilder.PreviewSpec = { kind = "VIP", id = "CallVip" }
		table.insert(items, {
			key = "VIP_Call",
			category = "VIP",
			itemId = "CallVip",
			title = "Call VIP Buyer",
			subtitle = "Summon a guaranteed VIP Buyer (+25% tip on your best stocked fish!)" .. (if cdRem > 0 then string.format(" (%ds)", cdRem) else ""),
			badgeText = if cdRem > 0 then (tostring(cdRem) .. "s") else Format.money(vipPrice),
			badgeColor = if canVip then Palette.Colors.Success else disabledCol,
			statusText = if cdRem > 0 then string.format("COOLDOWN • %ds", cdRem) else "READY TO SUMMON",
			statusColor = if cdRem > 0 then Color3.fromRGB(255, 198, 92) else goldCol,
			categoryPill = "VIP MARKET BOOST",
			categoryPillColor = Palette.Colors.HeaderPurple,
			description = "Summon a wealthy Harbor VIP directly to your market stall with a guaranteed +25% bonus tip.",
			ctaText = if cdRem > 0 then string.format("COOLDOWN (%ds)", cdRem) else string.format("SUMMON VIP • %s →", Format.money(vipPrice)),
			ctaColor = if canVip then Palette.Colors.Success else disabledCol,
			ctaEnabled = cdRem == 0,
			spec = spec,
			pedestalStyle = "Stone",
			stats = {
				{ label = "Bonus", value = "+25% Tip", valueColor = greenCol },
				{ label = "Target", value = "Best Fish" },
				{ label = "Price", value = Format.money(vipPrice) },
				{ label = "Delivery", value = if cdRem > 0 then (tostring(cdRem) .. "s CD") else "Instant Visit" },
			},
			searchText = "vip buyer summon tip bonus",
			isNextUpgrade = canVip,
			onAction = function()
				Net.get("CallVipCash"):FireServer()
			end,
		})
	elseif tabId == "AutoCollect" then
		local reqLvl = Progression.getRequiredLevel("Automation", "AutoCollectCash")
		local lvlUnlocked = Progression.isUnlocked("Automation", "AutoCollectCash", playerLevel)
		local expAt = tonumber(state.autoCollectExpiresAt) or 0
		local maxSec = HarborConfig.AutoCollectPasses.maxDurationSeconds
		local minBuf = HarborConfig.AutoCollectPasses.minAddBufferSeconds
		local maxHrs = math.floor(maxSec / 3600)
		local serverNow = tonumber(state.serverTime)
		local serverRem = tonumber(state.autoCollectRemainingSeconds)
		local remSec: number
		if serverRem ~= nil then
			remSec = math.max(0, math.min(maxSec, math.floor(serverRem)))
		elseif serverNow ~= nil then
			remSec = math.max(0, math.min(maxSec, expAt - math.floor(serverNow)))
		else
			remSec = math.max(0, math.min(maxSec, expAt - os.time()))
		end
		local atMaxCap = remSec >= (maxSec - minBuf)

		for _, pack in ipairs(HarborConfig.AutoCollectPasses.Packs) do
			local spec: ShopPreviewBuilder.PreviewSpec = { kind = "AutoCollect", id = pack.id }
			local isRobux = (pack.isRobux == true)
			if isRobux then
				local prodId = MonetizationConfig.AutoCollect12hProductId
				local avail, rbxPrice = getMarketAvailability(prodId, Enum.InfoType.Product, MonetizationConfig.AutoCollect12hRobuxDisplay or 49)
				local nowRef = tonumber(state.serverTime) or os.time()
				local todayKey = QuestConfig.getDailyMissionDayKey(nowRef)
				local dailyMap = if type(state.dailyBoostPurchaseDays) == "table" then state.dailyBoostPurchaseDays else {}
				local usedToday = (math.floor(tonumber(dailyMap[pack.id]) or 0) == todayKey)
				local isActive = (remSec > 0)
				local resetStr = Format.duration(QuestConfig.getSecondsUntilDailyMissionReset(nowRef))
				local activeStr = string.format("%dh %02dm", math.floor(remSec / 3600), math.floor((remSec % 3600) / 60))
				local canBuy = avail and lvlUnlocked and (not usedToday) and (not isActive)
				local sub = if not avail
					then "Currently unavailable — check back soon!"
					elseif not lvlUnlocked then string.format("Requires Level %d (You: Lv.%d)", reqLvl, playerLevel)
					elseif usedToday then string.format("12-Hour Boost used today (1/day) — resets in %s!", resetStr)
					elseif isActive then string.format("Auto-Idle Boost still active (%s left)! Wait for it to finish before buying today's boost.", activeStr)
					else pack.description
				table.insert(items, {
					key = "Auto_" .. pack.id,
					category = "AutoCollectPass",
					itemId = pack.id,
					title = pack.displayName,
					subtitle = sub,
					badgeText = if not avail then "UNAVAILABLE" elseif not lvlUnlocked then ("LV. " .. tostring(reqLvl)) elseif usedToday then "1/1 TODAY" elseif isActive then "ACTIVE" else string.format("R$ %d", rbxPrice),
					badgeColor = if canBuy then Palette.Colors.HeaderGold else disabledCol,
					statusText = if not avail then "CURRENTLY UNAVAILABLE" elseif not lvlUnlocked then ("LOCKED • LV. " .. tostring(reqLvl)) elseif usedToday then "DAILY LIMIT (1/DAY)" elseif isActive then "ACTIVE • NO STACKING" else "1 / DAY • 12H ROBUX",
					statusColor = if not avail or usedToday or isActive then Palette.Colors.DarkMutedText elseif canBuy then goldCol else Color3.fromRGB(255, 198, 92),
					categoryPill = "AUTO-IDLE BOOST",
					categoryPillColor = Color3.fromRGB(54, 152, 206),
					description = if not avail then "This Robux boost is currently unavailable." else pack.description,
					ctaText = if not avail then "UNAVAILABLE" elseif not lvlUnlocked then ("REQUIRES LEVEL " .. tostring(reqLvl)) elseif usedToday then ("RESETS IN " .. resetStr) elseif isActive then ("ACTIVE (" .. activeStr .. ")") else string.format("BUY • R$ %d", rbxPrice),
					ctaColor = if canBuy then Palette.Colors.Success else disabledCol,
					ctaEnabled = canBuy,
					spec = spec,
					pedestalStyle = "Stone",
					stats = {
						{ label = "Duration", value = string.format("+%dh", math.floor(pack.durationSeconds / 3600)), valueColor = greenCol },
						{ label = "Daily Limit", value = if usedToday then ("Used (" .. resetStr .. ")") else "1 / Day (Ready)" },
						{ label = "Price", value = if avail then string.format("R$ %d", rbxPrice) else "Unavailable", valueColor = goldCol },
						{ label = "Active", value = if remSec > 0 then activeStr else "Inactive" },
					},
					searchText = string.lower(pack.displayName .. " auto idle boost robux 12h"),
					isNextUpgrade = canBuy,
					onAction = function()
						Net.get("RequestAutoCollect12hRobux"):FireServer()
					end,
				})
			else
				local nowRef = tonumber(state.serverTime) or os.time()
				local todayKey = QuestConfig.getDailyMissionDayKey(nowRef)
				local dailyMap = if type(state.dailyBoostPurchaseDays) == "table" then state.dailyBoostPurchaseDays else {}
				local usedToday = (math.floor(tonumber(dailyMap[pack.id]) or 0) == todayKey)
				local isActive = (remSec > 0)
				local resetStr = Format.duration(QuestConfig.getSecondsUntilDailyMissionReset(nowRef))
				local activeStr = string.format("%dh %02dm", math.floor(remSec / 3600), math.floor((remSec % 3600) / 60))
				local canAfford = lvlUnlocked and (not usedToday) and (not isActive) and money >= pack.price and pearls >= pack.pearlCost
				local sub = if not lvlUnlocked
					then string.format("Requires Level %d (You: Lv.%d)", reqLvl, playerLevel)
					elseif usedToday then string.format("Used today (1/day) — resets in %s! Try another tier once idle, or grab the 12h Robux Boost!", resetStr)
					elseif isActive then string.format("Auto-Idle Boost still active (%s left)! Wait for it to finish before activating this Cash boost.", activeStr)
					else pack.description
				table.insert(items, {
					key = "Auto_" .. pack.id,
					category = "AutoCollectPass",
					itemId = pack.id,
					title = pack.displayName,
					subtitle = sub,
					badgeText = if not lvlUnlocked then ("LV. " .. tostring(reqLvl)) elseif usedToday then "1/1 TODAY" elseif isActive then "ACTIVE" else (Format.money(pack.price) .. "\n+" .. tostring(pack.pearlCost) .. " Pearls"),
					badgeColor = if canAfford then Palette.Colors.Success else disabledCol,
					statusText = if not lvlUnlocked then ("LOCKED • LV. " .. tostring(reqLvl)) elseif usedToday then "DAILY LIMIT (1/DAY)" elseif isActive then "ACTIVE • NO STACKING" else "1 / DAY • READY",
					statusColor = if canAfford then greenCol elseif usedToday or isActive then Palette.Colors.DarkMutedText else Color3.fromRGB(255, 198, 92),
					categoryPill = "AUTO-IDLE BOOST",
					categoryPillColor = Color3.fromRGB(54, 152, 206),
					description = pack.description,
					ctaText = if not lvlUnlocked then ("REQUIRES LEVEL " .. tostring(reqLvl)) elseif usedToday then ("RESETS IN " .. resetStr) elseif isActive then ("ACTIVE (" .. activeStr .. ")") else string.format("BUY BOOST • %s", Format.money(pack.price)),
					ctaColor = if canAfford then Palette.Colors.Success else disabledCol,
					ctaEnabled = lvlUnlocked and (not usedToday) and (not isActive),
					spec = spec,
					pedestalStyle = "Stone",
					stats = {
						{ label = "Duration", value = string.format("+%dh", math.floor(pack.durationSeconds / 3600)), valueColor = greenCol },
						{ label = "Cash", value = Format.money(pack.price) },
						{ label = "Pearls", value = string.format("%d Pearls", pack.pearlCost) },
						{ label = "Daily Limit", value = if usedToday then ("Used (" .. resetStr .. ")") else "1 / Day (Ready)" },
					},
					searchText = string.lower(pack.displayName .. " auto idle boost"),
					isNextUpgrade = canAfford,
					onAction = function()
						if not canAfford then
							Net.get("BuyItem"):FireServer("AutoCollectPass", pack.id)
							return
						end
						local confirmMsg = string.format(
							"Buy %s for %s + %d Pearls?\n(Limit: 1 per day for this tier, non-stacking)",
							pack.displayName,
							Format.money(pack.price),
							pack.pearlCost
						)
						requestShopBuy("AutoCollectPass", pack.id, pack.displayName, pack.price, spec, "Stone", confirmMsg)
					end,
				})
			end
		end
	elseif tabId == "DoubleCash" then
		-- 1. Permanent 2x Cash Game Pass (One-Time = Infinite)
		local hasPermCash = (state.hasDoubleCashPass == true)
		local passId = MonetizationConfig.DoubleCashGamePassId
		local avail, rbxPrice = getMarketAvailability(passId, Enum.InfoType.GamePass, MonetizationConfig.DoubleCashRobuxDisplay or 299)
		local permSpec: ShopPreviewBuilder.PreviewSpec = { kind = "DoubleCash", id = "DoubleCashPermanent" }
		table.insert(items, {
			key = "2x_Permanent",
			category = "DoubleCashGamePass",
			itemId = "DoubleCashPermanent",
			title = "Permanent 2× Cash Pass",
			subtitle = if hasPermCash
				then "∞ Permanently Owned — 2× Cash on all fish sales forever!"
				elseif not avail then "Currently unavailable — check back soon!"
				else "One-time purchase! Forever doubles (2×) all Market Stall & Coral Bay fish sale payouts.",
			badgeText = if hasPermCash then "OWNED ∞" elseif not avail then "UNAVAILABLE" else string.format("R$ %d", rbxPrice),
			badgeColor = if hasPermCash then Palette.Colors.Success elseif avail then Palette.Colors.HeaderGold else disabledCol,
			statusText = if hasPermCash then "✓ OWNED (∞)" elseif not avail then "CURRENTLY UNAVAILABLE" else "∞ FOREVER • ONE-TIME",
			statusColor = if hasPermCash then greenCol elseif avail then goldCol else Palette.Colors.DarkMutedText,
			categoryPill = "PERMANENT PASS",
			categoryPillColor = Color3.fromRGB(214, 156, 42),
			description = "One-time Roblox Game Pass! Permanently doubles (2×) all fish sale payouts at your Market Stall and Coral Bay.",
			ctaText = if hasPermCash then "PERMANENTLY OWNED ✓" elseif not avail then "UNAVAILABLE" else string.format("BUY PASS • R$ %d", rbxPrice),
			ctaColor = if hasPermCash then Palette.Colors.Success elseif avail then Palette.Colors.HeaderGold else disabledCol,
			ctaEnabled = avail and (not hasPermCash),
			spec = permSpec,
			pedestalStyle = "Stone",
			stats = {
				{ label = "Multiplier", value = "2× Cash", valueColor = goldCol },
				{ label = "Duration", value = "Permanent (∞)", valueColor = greenCol },
				{ label = "Scope", value = "All Fish Sales" },
				{ label = "Price", value = if hasPermCash then "Owned" elseif avail then string.format("R$ %d", rbxPrice) else "Unavailable", valueColor = goldCol },
			},
			searchText = "permanent 2x cash pass gamepass infinite double",
			isNextUpgrade = avail and (not hasPermCash),
			onAction = function()
				Net.get("RequestDoubleCashPass"):FireServer()
			end,
		})

		-- 2. Timed 1-Hour 2x Cash Boost (Coins + Pearls, 1/day, non-stacking)
		local cfg = HarborConfig.DoubleCashPasses
		local expAt = tonumber(state.doubleCashExpiresAt) or 0
		local maxSec = cfg.maxDurationSeconds
		local remSec = math.max(0, math.min(maxSec, expAt - os.time()))
		local nowRef = tonumber(state.serverTime) or os.time()
		local todayKey = QuestConfig.getDailyMissionDayKey(nowRef)
		local dailyMap = if type(state.dailyBoostPurchaseDays) == "table" then state.dailyBoostPurchaseDays else {}
		local resetStr = Format.duration(QuestConfig.getSecondsUntilDailyMissionReset(nowRef))
		local activeStr = string.format("%dm %02ds", math.floor(remSec / 60), remSec % 60)

		for _, pack in ipairs(cfg.Packs) do
			local spec: ShopPreviewBuilder.PreviewSpec = { kind = "DoubleCash", id = pack.id }
			local usedToday = (math.floor(tonumber(dailyMap[pack.id]) or 0) == todayKey)
			local isActive = (remSec > 0)
			local canAfford = (not hasPermCash) and (not usedToday) and (not isActive) and money >= pack.price and pearls >= pack.pearlCost
			table.insert(items, {
				key = "2x_" .. pack.id,
				category = "DoubleCashPass",
				itemId = pack.id,
				title = pack.displayName,
				subtitle = if hasPermCash
					then "Already covered by your Permanent 2× Cash Pass (∞)!"
					elseif usedToday then string.format("Daily 2× Cash Boost used (1/day) — resets in %s! Unlock Permanent 2× Cash Pass for ∞!", resetStr)
					elseif isActive then "2× Cash Boost is currently active! Non-Robux boosts cannot be stacked."
					else pack.description,
				badgeText = if hasPermCash then "∞ OWNED" elseif usedToday then "1/1 TODAY" elseif isActive then "ACTIVE" else (Format.money(pack.price) .. "\n+" .. tostring(pack.pearlCost) .. " Pearls"),
				badgeColor = if canAfford then Palette.Colors.HeaderGold else disabledCol,
				statusText = if hasPermCash then "COVERED BY ∞ PASS" elseif usedToday then "DAILY LIMIT (1/DAY)" elseif isActive then "ACTIVE • NO STACKING" else "1 / DAY • READY",
				statusColor = if hasPermCash then greenCol elseif usedToday or isActive then Palette.Colors.DarkMutedText else goldCol,
				categoryPill = "2× SALE BOOST",
				categoryPillColor = Color3.fromRGB(214, 156, 42),
				description = pack.description,
				ctaText = if hasPermCash then "COVERED BY ∞ PASS" elseif usedToday then ("RESETS IN " .. resetStr) elseif isActive then ("ACTIVE (" .. activeStr .. ")") else string.format("BUY BOOST • %s", Format.money(pack.price)),
				ctaColor = if canAfford then Palette.Colors.Success else disabledCol,
				ctaEnabled = (not hasPermCash) and (not usedToday) and (not isActive),
				spec = spec,
				pedestalStyle = "Stone",
				stats = {
					{ label = "Duration", value = string.format("+%dh", math.floor(pack.durationSeconds / 3600)), valueColor = goldCol },
					{ label = "Cash", value = Format.money(pack.price) },
					{ label = "Pearls", value = string.format("%d Pearls", pack.pearlCost) },
					{ label = "Daily Limit", value = if hasPermCash then "Permanent (∞)" elseif usedToday then ("Used (" .. resetStr .. ")") else "1 / Day (Ready)" },
				},
				searchText = string.lower(pack.displayName .. " double 2x cash boost"),
				isNextUpgrade = canAfford,
				onAction = function()
					if hasPermCash or not canAfford then
						Net.get("BuyItem"):FireServer("DoubleCashPass", pack.id)
						return
					end
					local confirmMsg = string.format(
						"Buy %s for %s + %d Pearls?\n(Limit: 1 per day, non-stacking)",
						pack.displayName,
						Format.money(pack.price),
						pack.pearlCost
					)
					requestShopBuy("DoubleCashPass", pack.id, pack.displayName, pack.price, spec, "Stone", confirmMsg)
				end,
			})
		end
	elseif tabId == "DoubleXp" then
		local hasPermXp = (state.hasDoubleXpPass == true)
		local passId = MonetizationConfig.DoubleXpGamePassId
		local avail, rbxPrice = getMarketAvailability(passId, Enum.InfoType.GamePass, MonetizationConfig.DoubleXpRobuxDisplay or 199)
		local xpSpec: ShopPreviewBuilder.PreviewSpec = { kind = "DoubleXp", id = "DoubleXpPermanent" }
		table.insert(items, {
			key = "2x_XpPermanent",
			category = "DoubleXpGamePass",
			itemId = "DoubleXpPermanent",
			title = "Permanent 2× EXP Pass",
			subtitle = if hasPermXp
				then "∞ Permanently Owned — 2× EXP on every source forever!"
				elseif not avail then "Currently unavailable — check back soon!"
				else "One-time Robux Game Pass! Permanently doubles (2×) all XP earned across the game.",
			badgeText = if hasPermXp then "OWNED ∞" elseif not avail then "UNAVAILABLE" else string.format("R$ %d", rbxPrice),
			badgeColor = if hasPermXp then Palette.Colors.Success elseif avail then Palette.Colors.HeaderPurple else disabledCol,
			statusText = if hasPermXp then "✓ OWNED (∞)" elseif not avail then "CURRENTLY UNAVAILABLE" else "∞ FOREVER • ROBUX ONLY",
			statusColor = if hasPermXp then greenCol elseif avail then Color3.fromRGB(214, 158, 255) else Palette.Colors.DarkMutedText,
			categoryPill = "PERMANENT 2× EXP",
			categoryPillColor = Color3.fromRGB(142, 86, 224),
			description = "One-time Roblox Game Pass! Permanently doubles (2×) EXP from manual catches, auto-rods, sales, quests, bounties, and daily missions.",
			ctaText = if hasPermXp then "PERMANENTLY OWNED ✓" elseif not avail then "UNAVAILABLE" else string.format("BUY PASS • R$ %d", rbxPrice),
			ctaColor = if hasPermXp then Palette.Colors.Success elseif avail then Palette.Colors.HeaderPurple else disabledCol,
			ctaEnabled = avail and (not hasPermXp),
			spec = xpSpec,
			pedestalStyle = "Stone",
			stats = {
				{ label = "Multiplier", value = "2× EXP", valueColor = Color3.fromRGB(214, 158, 255) },
				{ label = "Duration", value = "Permanent (∞)", valueColor = greenCol },
				{ label = "Applies To", value = "All XP Sources" },
				{ label = "Price", value = if hasPermXp then "Owned" elseif avail then string.format("R$ %d", rbxPrice) else "Unavailable", valueColor = goldCol },
			},
			searchText = "permanent 2x exp xp pass gamepass infinite double level",
			isNextUpgrade = avail and (not hasPermXp),
			onAction = function()
				Net.get("RequestDoubleXpPass"):FireServer()
			end,
		})
	end

	return items
end

local function updateInspector(item: ShopItemData?)
	currentInspectorItem = item
	if not item then
		inspectorNameLbl.Text = "No Matching Items"
		inspectorStatusLbl.Text = "TRY ANOTHER SEARCH"
		inspectorCategoryLbl.Text = string.upper(activeTab)
		inspectorDescLbl.Text = "Clear the search filter or pick another shop tab."
		inspectorCtaLbl.Text = "—"
		inspectorCtaBtn.BackgroundColor3 = Color3.fromRGB(64, 72, 92)
		inspectorCtaBtn.Active = false
		inspectorUpgradeBtn.Visible = false
		for _, tile in ipairs(inspectorStatTiles) do
			tile.frame.Visible = false
		end
		return
	end

	inspectorNameLbl.Text = item.title
	inspectorStatusLbl.Text = item.statusText
	inspectorStatusLbl.TextColor3 = item.statusColor
	inspectorStatusBadge.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
	inspectorCategoryLbl.Text = item.categoryPill
	inspectorCategoryBadge.BackgroundColor3 = item.categoryPillColor
	inspectorDescLbl.Text = item.description

	inspectorUpgradeBtn.Visible = (item.isOwnedRod == true)
	inspectorCtaLbl.Text = item.ctaText
	inspectorCtaBtn.BackgroundColor3 = item.ctaColor
	inspectorCtaBtn.Active = item.ctaEnabled
	inspectorCtaStroke.Color = if item.ctaEnabled then Color3.fromRGB(22, 46, 36) else M.CardBorder

	for i, tile in ipairs(inspectorStatTiles) do
		local st = item.stats[i]
		if st then
			tile.frame.Visible = true
			tile.labelLbl.Text = st.label
			tile.valueLbl.Text = st.value
			tile.valueLbl.TextColor3 = st.valueColor or Color3.new(1, 1, 1)
		else
			tile.frame.Visible = false
		end
	end

	local specKey = table.concat({ item.spec.kind, item.spec.id, tostring(item.spec.level or 0), item.pedestalStyle }, ":")
	if lastInspectorSpecKey ~= specKey then
		lastInspectorSpecKey = specKey
		local m, dir, zm = ShopPreviewBuilder.buildWithPedestal(item.spec, item.pedestalStyle)
		local center, dist, bDir = ChunkyUI.setViewportModel(inspectorVp, m, dir, zm)
		ChunkyUI.bindViewportDragSpin(inspectorVp, center, dist, bDir)
	end
end

local function updateContextBottomCard(state: any)
	if searchQuery ~= "" then
		contextBottomCard.Visible = false
		return
	end
	if activeTab == "VIP" then
		contextBottomCard.Visible = true
		contextCardTitle.Text = "★ VIP BUYER PERKS & BENEFITS"
		local cdRem = math.max(0, MonetizationConfig.CallVipCooldownSeconds - (os.time() - (tonumber(state.lastVipCall) or 0)))
		local slotData = {
			{ icon = "★", title = "Sale Bonus", value = "+25% Guaranteed Tip", col = Color3.fromRGB(255, 214, 78) },
			{ icon = "🐟", title = "Target", value = "Best Stocked Fish", col = Color3.fromRGB(132, 224, 255) },
			{ icon = "⚡", title = "Visit Speed", value = "Instant Arrival", col = Color3.fromRGB(142, 246, 178) },
			{ icon = "⏱", title = "Cooldown", value = if cdRem > 0 then string.format("%ds Remaining", cdRem) else "Ready On-Demand", col = Color3.fromRGB(255, 224, 132) },
		}
		for i, slot in ipairs(contextSlots) do
			local d = slotData[i]
			if d then
				slot.frame.Visible = true
				slot.iconLbl.Text = d.icon
				slot.iconLbl.TextColor3 = d.col
				slot.titleLbl.Text = d.title
				slot.valueLbl.Text = d.value
			else
				slot.frame.Visible = false
			end
		end
		contextCardFooter.Visible = true
		contextCardFooter.Text = "Summoned VIP Buyers stay until your best fish is sold."
	elseif activeTab == "Nets" then
		contextBottomCard.Visible = true
		contextCardTitle.Text = "PASSIVE FISHING STATUS"
		local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))
		local hasTrawl = state.nets and state.nets["HarborTrawlNet"] == true
		local trawlReq = Progression.getRequiredLevel("Net", "HarborTrawlNet")
		local curCap = tonumber(state.offlineCapHours) or 2
		local slotData = {
			{
				icon = if hasTrawl then "✓" else "🔒",
				title = "Trawl Net:",
				value = if hasTrawl then string.format("Active (Lv.%d)", NetsConfig.clampScoopLevel(state.netLevels and state.netLevels["HarborTrawlNet"])) else string.format("Unlocks at Lv. %d", trawlReq),
				col = if hasTrawl then Color3.fromRGB(142, 246, 178) else Color3.fromRGB(255, 198, 92),
			},
			{
				icon = "↑",
				title = "Offline Cap:",
				value = if curCap < 4 then string.format("%dh → %dh Ready", curCap, curCap + 1) else "4h MAX Reached",
				col = Color3.fromRGB(142, 246, 178),
			},
		}
		for i, slot in ipairs(contextSlots) do
			local d = slotData[i]
			if d then
				slot.frame.Visible = true
				slot.iconLbl.Text = d.icon
				slot.iconLbl.TextColor3 = d.col
				slot.titleLbl.Text = d.title
				slot.valueLbl.Text = d.value
			else
				slot.frame.Visible = false
			end
		end
		contextCardFooter.Visible = false
	else
		contextBottomCard.Visible = false
	end

	-- Resize scroll area cleanly when bottom card is visible
	itemScroll.Size = if contextBottomCard.Visible
		then UDim2.new(1, 0, 1, -182)
		else UDim2.new(1, 0, 1, -46)
end

local function createOrUpdateRow(item: ShopItemData, order: number, isSelected: boolean): RowCacheEntry
	local entry = rowCache[item.key]
	if not entry then
		local row = Instance.new("TextButton")
		row.Name = "ShopRow_" .. item.key
		row.Size = UDim2.new(1, -6, 0, 74)
		row.BackgroundColor3 = M.CardBg
		row.BorderSizePixel = 0
		row.AutoButtonColor = false
		row.Text = ""
		row.ZIndex = 27
		row.Parent = itemScroll

		local outerGlow = ChunkyUI.applyPixelChrome(row, {
			steps = 2,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardBg,
			borderColor = M.CardBorder,
			borderTransparency = 0.14,
			topInnerHighlight = true,
		})

		local thumbBtn = Instance.new("TextButton")
		thumbBtn.Name = "Thumb360Btn"
		thumbBtn.Size = UDim2.fromOffset(60, 60)
		thumbBtn.Position = UDim2.fromOffset(7, 7)
		thumbBtn.BackgroundColor3 = M.CardDark
		thumbBtn.BorderSizePixel = 0
		thumbBtn.AutoButtonColor = false
		thumbBtn.Text = ""
		thumbBtn.ZIndex = 28
		thumbBtn.Parent = row
		ChunkyUI.applyPixelChrome(thumbBtn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardDark,
			borderColor = M.CardBorder,
			borderTransparency = 0.25,
		})

		local thumbVp = Instance.new("ViewportFrame")
		thumbVp.Size = UDim2.fromScale(1, 1)
		thumbVp.BackgroundTransparency = 1
		thumbVp.Ambient = Color3.fromRGB(164, 178, 206)
		thumbVp.LightColor = Color3.fromRGB(255, 248, 232)
		thumbVp.LightDirection = Vector3.new(-0.4, -1, 0.5)
		thumbVp.ZIndex = 29
		thumbVp.Parent = thumbBtn

		local pill360 = ChunkyUI.createLabel({
			name = "Badge360",
			text = "360°",
			size = UDim2.fromOffset(28, 12),
			position = UDim2.new(1, -2, 1, -2),
			anchorPoint = Vector2.new(1, 1),
			textColor = Color3.fromRGB(218, 242, 255),
			textSize = 9,
			font = Palette.Fonts.Body,
			parent = thumbBtn,
			zIndex = 30,
			stroke = true,
		})
		pill360.BackgroundColor3 = Color3.fromRGB(18, 28, 44)
		pill360.BackgroundTransparency = 0.2

		local titleLbl = ChunkyUI.createLabel({
			name = "ItemTitle",
			text = item.title,
			size = UDim2.new(1, -184, 0, 22),
			position = UDim2.fromOffset(76, 10),
			textColor = Color3.new(1, 1, 1),
			textSize = 15,
			font = Palette.Fonts.Title,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 28,
			stroke = true,
		})
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local subLbl = ChunkyUI.createLabel({
			name = "ItemSub",
			text = item.subtitle,
			size = UDim2.new(1, -184, 0, 32),
			position = UDim2.fromOffset(76, 33),
			textColor = M.MutedSlate,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			yAlign = Enum.TextYAlignment.Top,
			parent = row,
			zIndex = 28,
		})
		subLbl.TextWrapped = true
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local actionBtn = Instance.new("TextButton")
		actionBtn.Name = "ActionPill"
		actionBtn.Size = UDim2.fromOffset(94, 38)
		actionBtn.Position = UDim2.new(1, -8, 0.5, 0)
		actionBtn.AnchorPoint = Vector2.new(1, 0.5)
		actionBtn.BackgroundColor3 = item.badgeColor
		actionBtn.BorderSizePixel = 0
		actionBtn.AutoButtonColor = false
		actionBtn.Text = ""
		actionBtn.ZIndex = 29
		actionBtn.Parent = row
		local actionStroke = ChunkyUI.applyPixelChrome(actionBtn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = item.badgeColor,
			borderColor = M.BrassDark,
			borderTransparency = 0.25,
			topInnerHighlight = true,
		})

		local actionLbl = ChunkyUI.createLabel({
			name = "ActionText",
			text = item.badgeText,
			size = UDim2.new(1, -6, 1, -4),
			position = UDim2.fromOffset(3, 2),
			textColor = Color3.new(1, 1, 1),
			textSize = 12,
			font = Palette.Fonts.Title,
			parent = actionBtn,
			zIndex = 30,
			stroke = true,
		})
		actionLbl.TextWrapped = true

		local created: RowCacheEntry = {
			row = row,
			outerGlow = outerGlow,
			titleLbl = titleLbl,
			subLbl = subLbl,
			thumbBtn = thumbBtn,
			thumbVp = thumbVp,
			actionBtn = actionBtn,
			actionStroke = actionStroke,
			actionLbl = actionLbl,
			lastSpecKey = "",
			itemRef = item,
		}
		rowCache[item.key] = created
		entry = created

		row.Activated:Connect(function()
			EffectsController.playSound("UiClick")
			selectedItemKey = item.key
			ShopController.refresh(State.get())
		end)
		thumbBtn.Activated:Connect(function()
			EffectsController.playSound("UiClick")
			selectedItemKey = item.key
			if created.itemRef then
				openShowroomForItem(created.itemRef)
			end
		end)
		actionBtn.Activated:Connect(function()
			EffectsController.playSound("UiClick")
			selectedItemKey = item.key
			if created.itemRef then
				created.itemRef.onAction()
			end
		end)
	end

	entry.itemRef = item
	entry.row.Visible = true
	entry.row.LayoutOrder = order
	entry.titleLbl.Text = item.title
	entry.subLbl.Text = item.subtitle
	entry.actionLbl.Text = item.badgeText
	entry.actionBtn.BackgroundColor3 = item.badgeColor
	entry.actionStroke.Color = if isSelected then M.BrassGold else M.BrassDark

	-- Gold-to-Cyan Pixel Selection Highlight matching reference screenshots
	if isSelected then
		entry.row.BackgroundColor3 = Color3.fromRGB(34, 62, 92)
		entry.outerGlow.Color = M.ActiveTabBorder
		entry.outerGlow.Thickness = 2.6
		entry.outerGlow.Transparency = 0
	else
		entry.row.BackgroundColor3 = M.CardBg
		entry.outerGlow.Color = M.CardBorder
		entry.outerGlow.Thickness = 1.6
		entry.outerGlow.Transparency = 0.14
	end

	local specKey = table.concat({ item.spec.kind, item.spec.id, tostring(item.spec.level or 0) }, ":")
	if entry.lastSpecKey ~= specKey then
		entry.lastSpecKey = specKey
		local m, dir, zm = ShopPreviewBuilder.build(item.spec)
		ChunkyUI.setViewportModel(entry.thumbVp, m, dir, zm)
	end

	if item.arrowTargetKey then
		UiArrowTutorial.registerTarget(item.arrowTargetKey, entry.actionBtn, "Left", "BUY!")
	end

	return entry
end

function ShopController.refresh(state: any)
	if not mounted then
		return
	end
	state = state or State.get()
	local money = tonumber(state.money) or 0
	local pearls = tonumber(state.pearls) or 0
	local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))

	balanceCashLabel.Text = Format.money(money)
	balancePearlLabel.Text = tostring(math.floor(pearls))

	local meta = TAB_META[activeTab] or TAB_META.Rods
	if shopPanel.headerBadgeLabel then
		shopPanel.headerBadgeLabel.Text = if bagsOnlyMode
			then string.gsub(meta.badge, "^Merchant Stall", "Quartermaster")
			else meta.badge
	end
	bannerLabel.Text = meta.banner

	-- Left tab visibility & active state + actionable Bags dot
	local curBagInfo = BagsConfig.ById[state.bag]
	local curBagOrd = if curBagInfo then curBagInfo.order else 1
	local canAffordBag = false
	for _, b in ipairs(BagsConfig.List) do
		if b.order == curBagOrd + 1 and money >= b.price and Progression.isUnlocked("Bag", b.id, playerLevel) then
			canAffordBag = true
			break
		end
	end

	for tId, info in pairs(tabButtons) do
		info.btn.Visible = if tId == "Bags"
			then true
			elseif bagsOnlyMode then info.isQuartermaster
			else (not info.isQuartermaster)
		info.setActive(tId == activeTab)
		if tId == "Bags" then
			ChunkyUI.setTabDot(info.btn, canAffordBag, Palette.Colors.Highlight)
		else
			ChunkyUI.setTabDot(info.btn, false)
		end
	end

	local sig = computeSignature(state)
	local items = buildItemsForTab(state, activeTab)

	-- Filter by search query
	local filtered: { ShopItemData } = {}
	local q = string.lower(string.gsub(searchQuery, "^%s*(.-)%s*$", "%1"))
	for _, it in ipairs(items) do
		if q == "" or string.find(it.searchText, q, 1, true) then
			table.insert(filtered, it)
		end
	end

	-- Smart default selection when current selection isn't in the active filtered list
	local selectedItem: ShopItemData? = nil
	if selectedItemKey then
		for _, it in ipairs(filtered) do
			if it.key == selectedItemKey then
				selectedItem = it
				break
			end
		end
	end
	if not selectedItem and #filtered > 0 then
		for _, it in ipairs(filtered) do
			if it.isNextUpgrade then
				selectedItem = it
				break
			end
		end
		selectedItem = selectedItem or filtered[1]
		selectedItemKey = if selectedItem then selectedItem.key else nil
	end

	-- Hide inactive cached rows
	UiArrowTutorial.unregisterTarget("ShopBuy_CanvasSack")
	for _, entry in pairs(rowCache) do
		entry.row.Visible = false
	end
	for idx, it in ipairs(filtered) do
		createOrUpdateRow(it, idx, selectedItem ~= nil and it.key == selectedItem.key)
	end

	updateContextBottomCard(state)
	updateInspector(selectedItem)
	lastSignature = sig
end

function ShopController.open(initialTab: string?, bagsOnly: boolean?)
	bagsOnlyMode = (bagsOnly == true)
	if bagsOnlyMode then
		activeTab = if initialTab == "AutoCollect"
			then "AutoCollect"
			elseif initialTab == "DoubleCash" then "DoubleCash"
			else "Bags"
		shopPanel.titleLabel.Text = "HARBOR QUARTERMASTER"
	else
		if type(initialTab) == "string" and tabButtons[initialTab] and not tabButtons[initialTab].isQuartermaster then
			activeTab = initialTab
		elseif tabButtons[activeTab] and tabButtons[activeTab].isQuartermaster then
			activeTab = "Rods"
		end
		shopPanel.titleLabel.Text = "HARBOR SHOP"
	end

	selectedItemKey = nil
	searchQuery = ""
	if shopPanel.searchBox then
		shopPanel.searchBox.Text = ""
	end
	closeShowroom()
	closeConfirm()
	ShopController.refresh(State.get())
	if not UIState.isMenuOpen("Shop") then
		UIState.openMenu("Shop")
	end
end

function ShopController.getActiveTab(): string
	return activeTab
end

function ShopController.isBagsOnly(): boolean
	return bagsOnlyMode
end

function ShopController.mount(menusGui: ScreenGui)
	if mounted then
		return
	end
	mounted = true

	shopPanel = SidePanel.create({
		menuId = "Shop",
		title = "HARBOR SHOP",
		headerColor = Palette.Colors.HeaderGold,
		theme = "WoodBrass",
		icon3D = "ZoneMessinaAnchor",
		headerBadgeText = "Merchant Stall • Fishing Rods",
		searchPlaceholder = "Search shop...",
		onSearchChanged = function(q: string)
			searchQuery = q
			ShopController.refresh(State.get())
		end,
		leftRailWidth = 78,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.86,
		heightScale = 0.86,
		maxWidth = 880,
		maxHeight = 548,
	})

	-- Left Icon Rail Tabs (vertical UIListLayout so all visible tabs stack cleanly)
	if shopPanel.leftRail then
		local railLayout = Instance.new("UIListLayout")
		railLayout.FillDirection = Enum.FillDirection.Vertical
		railLayout.Padding = UDim.new(0, 6)
		railLayout.SortOrder = Enum.SortOrder.LayoutOrder
		railLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		railLayout.Parent = shopPanel.leftRail
	end
	local tabDefs = {
		{ id = "Bags", label = "BAGS", icon3D = "Bag", order = 1, qm = false },
		{ id = "Boats", label = "BOATS", icon3D = "BoatTab", order = 2, qm = false },
		{ id = "Nets", label = "NETS", icon3D = "CatchNet", order = 3, qm = false },
		{ id = "Rods", label = "RODS", icon3D = "RodTab", order = 4, qm = false },
		{ id = "VIP", label = "VIP", icon3D = "TitleCrown", order = 5, qm = false },
		{ id = "AutoCollect", label = "AUTO", icon3D = "AutoIdleGear", order = 2, qm = true },
		{ id = "DoubleCash", label = "2× CASH", icon3D = "Boost2xCash", order = 3, qm = true },
		{ id = "DoubleXp", label = "2× EXP", icon3D = "Boost2xExp", order = 4, qm = true },
	}
	for _, t in ipairs(tabDefs) do
		if shopPanel.leftRail then
			local nav = ChunkyUI.createLeftNavTab({
				name = "ShopTab_" .. t.id,
				icon3D = t.icon3D,
				label = t.label,
				parent = shopPanel.leftRail,
				layoutOrder = t.order,
				zIndex = 27,
				onClick = function()
					if activeTab ~= t.id then
						EffectsController.playSound("TabSwitch")
					end
					activeTab = t.id
					selectedItemKey = nil
					closeShowroom()
					closeConfirm()
					ShopController.refresh(State.get())
				end,
			})
			tabButtons[t.id] = {
				btn = nav.btn,
				setActive = nav.setActive,
				order = t.order,
				isQuartermaster = t.qm,
			}
			if t.id == "Bags" then
				UiArrowTutorial.registerTarget("ShopTab_Bags", nav.btn, "Right", "BAGS!")
			end
		end
	end

	-- Also allow Bags tab in Quartermaster mode
	if tabButtons.Bags then
		local bagsInfo = tabButtons.Bags
		local origVisibleCheck = function()
			return true
		end
		local _ = origVisibleCheck
		-- Override refresh loop handles Bags specially so it appears in both Shop & Quartermaster:
	end

	-- Center Column (55%)
	local centerCol = Instance.new("Frame")
	centerCol.Name = "CenterCatalog"
	centerCol.Size = UDim2.new(0.55, -6, 1, 0)
	centerCol.Position = UDim2.fromOffset(0, 0)
	centerCol.BackgroundTransparency = 1
	centerCol.ZIndex = 26
	centerCol.Parent = shopPanel.body

	-- Top Strip: Banner (left) + Live Balance Pill (right)
	local topStrip = Instance.new("Frame")
	topStrip.Name = "TopStrip"
	topStrip.Size = UDim2.new(1, 0, 0, 38)
	topStrip.BackgroundTransparency = 1
	topStrip.ZIndex = 26
	topStrip.Parent = centerCol

	local bannerBox = Instance.new("Frame")
	bannerBox.Name = "InfoBanner"
	bannerBox.Size = UDim2.new(1, -172, 1, 0)
	bannerBox.BackgroundColor3 = M.CardDark
	bannerBox.BorderSizePixel = 0
	bannerBox.ZIndex = 27
	bannerBox.Parent = topStrip
	ChunkyUI.applyPixelChrome(bannerBox, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.2,
	})

	bannerLabel = ChunkyUI.createLabel({
		name = "BannerText",
		text = "",
		size = UDim2.new(1, -14, 1, -4),
		position = UDim2.fromOffset(7, 2),
		textColor = Color3.fromRGB(238, 244, 255),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = bannerBox,
		zIndex = 28,
	})
	bannerLabel.TextWrapped = true

	local balancePill = Instance.new("Frame")
	balancePill.Name = "BalancePill"
	balancePill.Size = UDim2.fromOffset(164, 38)
	balancePill.Position = UDim2.new(1, 0, 0, 0)
	balancePill.AnchorPoint = Vector2.new(1, 0)
	balancePill.BackgroundColor3 = M.CardDark
	balancePill.BorderSizePixel = 0
	balancePill.ZIndex = 27
	balancePill.Parent = topStrip
	ChunkyUI.applyPixelChrome(balancePill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.15,
	})

	balanceCashLabel = ChunkyUI.createLabel({
		name = "CashBal",
		text = "$0",
		size = UDim2.new(0.54, -4, 1, 0),
		position = UDim2.fromOffset(6, 0),
		textColor = Color3.fromRGB(118, 244, 152),
		textSize = 12,
		font = Palette.Fonts.Title,
		xAlign = Enum.TextXAlignment.Left,
		parent = balancePill,
		zIndex = 28,
		stroke = true,
	})

	ChunkyUI.attachHudIcon3D(balancePill, "PearlGem", UDim2.fromOffset(18, 18), UDim2.new(0.56, 2, 0.5, 0), Vector2.new(0, 0.5), 28)

	balancePearlLabel = ChunkyUI.createLabel({
		name = "PearlBal",
		text = "0",
		size = UDim2.new(0.30, -4, 1, 0),
		position = UDim2.new(1, -6, 0, 0),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(255, 224, 128),
		textSize = 12,
		font = Palette.Fonts.Title,
		xAlign = Enum.TextXAlignment.Right,
		parent = balancePill,
		zIndex = 28,
		stroke = true,
	})

	itemScroll = Instance.new("ScrollingFrame")
	itemScroll.Name = "ShopItemList"
	itemScroll.Size = UDim2.new(1, 0, 1, -46)
	itemScroll.Position = UDim2.fromOffset(0, 46)
	itemScroll.BackgroundTransparency = 1
	itemScroll.BorderSizePixel = 0
	itemScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	itemScroll.ZIndex = 26
	itemScroll.Parent = centerCol
	ChunkyUI.styleScrollFrame(itemScroll)

	local scrollLayout = Instance.new("UIListLayout")
	scrollLayout.Padding = UDim.new(0, 7)
	scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
	scrollLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	scrollLayout.Parent = itemScroll

	-- Contextual Bottom Summary Card (VIP Perks / Passive Fishing Status)
	contextBottomCard = Instance.new("Frame")
	contextBottomCard.Name = "ContextBottomCard"
	contextBottomCard.Size = UDim2.new(1, 0, 0, 128)
	contextBottomCard.Position = UDim2.new(0, 0, 1, 0)
	contextBottomCard.AnchorPoint = Vector2.new(0, 1)
	contextBottomCard.BackgroundColor3 = M.CardDark
	contextBottomCard.BorderSizePixel = 0
	contextBottomCard.Visible = false
	contextBottomCard.ZIndex = 27
	contextBottomCard.Parent = centerCol
	ChunkyUI.applyPixelChrome(contextBottomCard, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.15,
	})
	ChunkyUI.addBrassCornerBrackets(contextBottomCard, 30)

	contextCardTitle = ChunkyUI.createLabel({
		name = "ContextTitle",
		text = "STATUS",
		size = UDim2.new(1, -20, 0, 20),
		position = UDim2.fromOffset(10, 6),
		textColor = Color3.fromRGB(255, 224, 118),
		textSize = 12,
		font = Palette.Fonts.Title,
		parent = contextBottomCard,
		zIndex = 28,
		stroke = true,
	})

	local slotsGrid = Instance.new("Frame")
	slotsGrid.Size = UDim2.new(1, -18, 0, 72)
	slotsGrid.Position = UDim2.fromOffset(9, 28)
	slotsGrid.BackgroundTransparency = 1
	slotsGrid.ZIndex = 28
	slotsGrid.Parent = contextBottomCard
	local sgLayout = Instance.new("UIGridLayout")
	sgLayout.CellSize = UDim2.new(0.5, -4, 0, 34)
	sgLayout.CellPadding = UDim2.fromOffset(6, 4)
	sgLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sgLayout.Parent = slotsGrid

	for i = 1, 4 do
		local sf = Instance.new("Frame")
		sf.Name = "ContextSlot_" .. tostring(i)
		sf.BackgroundColor3 = M.CardBg
		sf.BorderSizePixel = 0
		sf.LayoutOrder = i
		sf.ZIndex = 28
		sf.Parent = slotsGrid
		ChunkyUI.applyPixelChrome(sf, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardBg,
			borderColor = M.CardBorder,
			borderTransparency = 0.35,
		})
		local iLbl = ChunkyUI.createLabel({
			name = "Icon",
			text = "★",
			size = UDim2.fromOffset(22, 22),
			position = UDim2.fromOffset(6, 6),
			textColor = M.BrassGold,
			textSize = 14,
			font = Palette.Fonts.Title,
			parent = sf,
			zIndex = 29,
		})
		local tLbl = ChunkyUI.createLabel({
			name = "Title",
			text = "",
			size = UDim2.new(1, -34, 0, 14),
			position = UDim2.fromOffset(30, 3),
			textColor = M.MutedSlate,
			textSize = 10,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = sf,
			zIndex = 29,
		})
		local vLbl = ChunkyUI.createLabel({
			name = "Val",
			text = "",
			size = UDim2.new(1, -34, 0, 16),
			position = UDim2.fromOffset(30, 16),
			textColor = Color3.new(1, 1, 1),
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = sf,
			zIndex = 29,
		})
		table.insert(contextSlots, { frame = sf, iconLbl = iLbl, titleLbl = tLbl, valueLbl = vLbl })
	end

	contextCardFooter = ChunkyUI.createLabel({
		name = "ContextFooter",
		text = "",
		size = UDim2.new(1, -16, 0, 16),
		position = UDim2.new(0, 8, 1, -20),
		textColor = M.MutedSlate,
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = contextBottomCard,
		zIndex = 28,
	})

	-- Right Inline 360° Turntable Inspector (45%)
	inspectorCard = Instance.new("Frame")
	inspectorCard.Name = "RightInspector"
	inspectorCard.Size = UDim2.new(0.45, -2, 1, 0)
	inspectorCard.Position = UDim2.new(1, 0, 0, 0)
	inspectorCard.AnchorPoint = Vector2.new(1, 0)
	inspectorCard.BackgroundColor3 = M.CardBg
	inspectorCard.BorderSizePixel = 0
	inspectorCard.ZIndex = 26
	inspectorCard.Parent = shopPanel.body
	ChunkyUI.applyPixelChrome(inspectorCard, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardBg,
		borderColor = M.BrassGold,
		borderTransparency = 0.14,
	})
	ChunkyUI.addBrassCornerBrackets(inspectorCard, 30)

	inspectorStage = Instance.new("Frame")
	inspectorStage.Name = "TurntableStage"
	inspectorStage.Size = UDim2.new(1, -16, 0, 178)
	inspectorStage.Position = UDim2.fromOffset(8, 8)
	inspectorStage.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	inspectorStage.BorderSizePixel = 0
	inspectorStage.ZIndex = 27
	inspectorStage.Parent = inspectorCard
	ChunkyUI.applyPixelChrome(inspectorStage, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 26, 44),
		borderColor = M.CardBorder,
		borderTransparency = 0.25,
	})

	inspectorVp = Instance.new("ViewportFrame")
	inspectorVp.Size = UDim2.fromScale(1, 1)
	inspectorVp.BackgroundTransparency = 1
	inspectorVp.Ambient = Color3.fromRGB(172, 186, 214)
	inspectorVp.LightColor = Color3.fromRGB(255, 248, 232)
	inspectorVp.LightDirection = Vector3.new(-0.4, -1, 0.5)
	inspectorVp.ZIndex = 28
	inspectorVp.Parent = inspectorStage

	ChunkyUI.createLabel({
		name = "OrbitHint",
		text = "↔ 360°",
		size = UDim2.fromOffset(64, 16),
		position = UDim2.new(0.5, 0, 1, -4),
		anchorPoint = Vector2.new(0.5, 1),
		textColor = Color3.fromRGB(218, 238, 255),
		textSize = 11,
		font = Palette.Fonts.Title,
		parent = inspectorStage,
		zIndex = 29,
		stroke = true,
	})

	local expandBtn = Instance.new("TextButton")
	expandBtn.Name = "ExpandShowroomBtn"
	expandBtn.Size = UDim2.fromOffset(88, 22)
	expandBtn.Position = UDim2.new(1, -6, 0, 6)
	expandBtn.AnchorPoint = Vector2.new(1, 0)
	expandBtn.BackgroundColor3 = Color3.fromRGB(28, 46, 76)
	expandBtn.BorderSizePixel = 0
	expandBtn.AutoButtonColor = false
	expandBtn.Text = ""
	expandBtn.ZIndex = 30
	expandBtn.Parent = inspectorStage
	ChunkyUI.applyPixelChrome(expandBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(28, 46, 76),
		borderColor = M.ActiveTabBorder,
		borderTransparency = 0.15,
	})
	ChunkyUI.createLabel({
		name = "ExpandLbl",
		text = "VIEW 360°",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(224, 246, 255),
		textSize = 10,
		font = Palette.Fonts.Title,
		parent = expandBtn,
		zIndex = 31,
		stroke = true,
	})
	expandBtn.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		if currentInspectorItem then
			openShowroomForItem(currentInspectorItem)
		end
	end)

	inspectorNameLbl = ChunkyUI.createLabel({
		name = "InspTitle",
		text = "",
		size = UDim2.new(1, -18, 0, 24),
		position = UDim2.fromOffset(9, 190),
		textColor = Color3.new(1, 1, 1),
		textSize = 18,
		font = Palette.Fonts.Title,
		parent = inspectorCard,
		zIndex = 28,
		stroke = true,
	})
	inspectorNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	inspectorStatusBadge = Instance.new("Frame")
	inspectorStatusBadge.Size = UDim2.new(1, -36, 0, 20)
	inspectorStatusBadge.Position = UDim2.new(0.5, 0, 0, 216)
	inspectorStatusBadge.AnchorPoint = Vector2.new(0.5, 0)
	inspectorStatusBadge.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
	inspectorStatusBadge.BorderSizePixel = 0
	inspectorStatusBadge.ZIndex = 28
	inspectorStatusBadge.Parent = inspectorCard
	ChunkyUI.applyPixelChrome(inspectorStatusBadge, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(36, 44, 62),
		borderColor = M.BrassGold,
		borderTransparency = 0.25,
	})
	inspectorStatusLbl = ChunkyUI.createLabel({
		name = "StatusTxt",
		text = "",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(142, 246, 178),
		textSize = 10,
		font = Palette.Fonts.Title,
		parent = inspectorStatusBadge,
		zIndex = 29,
	})

	inspectorCategoryBadge = Instance.new("Frame")
	inspectorCategoryBadge.Size = UDim2.new(1, -36, 0, 20)
	inspectorCategoryBadge.Position = UDim2.new(0.5, 0, 0, 240)
	inspectorCategoryBadge.AnchorPoint = Vector2.new(0.5, 0)
	inspectorCategoryBadge.BackgroundColor3 = Color3.fromRGB(54, 152, 206)
	inspectorCategoryBadge.BorderSizePixel = 0
	inspectorCategoryBadge.ZIndex = 28
	inspectorCategoryBadge.Parent = inspectorCard
	ChunkyUI.applyPixelChrome(inspectorCategoryBadge, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(54, 152, 206),
		borderColor = M.ActiveTabBorder,
		borderTransparency = 0.25,
	})
	inspectorCategoryLbl = ChunkyUI.createLabel({
		name = "CatTxt",
		text = "",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 10,
		font = Palette.Fonts.Title,
		parent = inspectorCategoryBadge,
		zIndex = 29,
		stroke = true,
	})

	inspectorDescLbl = ChunkyUI.createLabel({
		name = "InspDesc",
		text = "",
		size = UDim2.new(1, -20, 0, 28),
		position = UDim2.fromOffset(10, 264),
		textColor = M.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = inspectorCard,
		zIndex = 28,
	})
	inspectorDescLbl.TextWrapped = true
	inspectorDescLbl.TextTruncate = Enum.TextTruncate.AtEnd

	inspectorStatsGrid = Instance.new("Frame")
	inspectorStatsGrid.Name = "StatsGrid"
	inspectorStatsGrid.Size = UDim2.new(1, -18, 0, 124)
	inspectorStatsGrid.Position = UDim2.fromOffset(9, 294)
	inspectorStatsGrid.BackgroundTransparency = 1
	inspectorStatsGrid.ZIndex = 28
	inspectorStatsGrid.Parent = inspectorCard

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.5, -3, 0, 38)
	gridLayout.CellPadding = UDim2.fromOffset(6, 4)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = inspectorStatsGrid

	for i = 1, 6 do
		local tile = ChunkyUI.createInspectorStatTile({
			name = "InspStat_" .. tostring(i),
			label = "Stat",
			value = "-",
			parent = inspectorStatsGrid,
			zIndex = 28,
			layoutOrder = i,
		})
		table.insert(inspectorStatTiles, tile)
	end

	-- Owned-Rod Shortcut Button
	inspectorUpgradeBtn = Instance.new("TextButton")
	inspectorUpgradeBtn.Name = "UpgradeInInvBtn"
	inspectorUpgradeBtn.Size = UDim2.new(1, -18, 0, 26)
	inspectorUpgradeBtn.Position = UDim2.new(0.5, 0, 1, -54)
	inspectorUpgradeBtn.AnchorPoint = Vector2.new(0.5, 1)
	inspectorUpgradeBtn.BackgroundColor3 = Color3.fromRGB(38, 72, 124)
	inspectorUpgradeBtn.BorderSizePixel = 0
	inspectorUpgradeBtn.AutoButtonColor = false
	inspectorUpgradeBtn.Text = ""
	inspectorUpgradeBtn.Visible = false
	inspectorUpgradeBtn.ZIndex = 29
	inspectorUpgradeBtn.Parent = inspectorCard
	ChunkyUI.applyPixelChrome(inspectorUpgradeBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(38, 72, 124),
		borderColor = M.ActiveTabBorder,
		borderTransparency = 0.15,
	})
	ChunkyUI.createLabel({
		name = "Lbl",
		text = "UPGRADE IN INVENTORY →",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(224, 246, 255),
		textSize = 11,
		font = Palette.Fonts.Title,
		parent = inspectorUpgradeBtn,
		zIndex = 30,
		stroke = true,
	})
	inspectorUpgradeBtn.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		BagController.openToTab("Rods")
	end)

	-- Full-Width Inspector Primary CTA
	inspectorCtaBtn = Instance.new("TextButton")
	inspectorCtaBtn.Name = "InspectorCtaBtn"
	inspectorCtaBtn.Size = UDim2.new(1, -18, 0, 40)
	inspectorCtaBtn.Position = UDim2.new(0.5, 0, 1, -8)
	inspectorCtaBtn.AnchorPoint = Vector2.new(0.5, 1)
	inspectorCtaBtn.BackgroundColor3 = Palette.Colors.Success
	inspectorCtaBtn.BorderSizePixel = 0
	inspectorCtaBtn.AutoButtonColor = false
	inspectorCtaBtn.Text = ""
	inspectorCtaBtn.ZIndex = 29
	inspectorCtaBtn.Parent = inspectorCard
	inspectorCtaStroke = ChunkyUI.applyPixelChrome(inspectorCtaBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.Success,
		borderColor = Color3.fromRGB(22, 46, 36),
		borderTransparency = 0.15,
		topInnerHighlight = true,
	})
	inspectorCtaLbl = ChunkyUI.createLabel({
		name = "CtaTxt",
		text = "PURCHASE",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 14,
		font = Palette.Fonts.Title,
		parent = inspectorCtaBtn,
		zIndex = 30,
		stroke = true,
	})
	inspectorCtaBtn.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		if currentInspectorItem then
			currentInspectorItem.onAction()
		end
	end)

	-- =========================================================================
	-- Aligned Wood-and-Brass 360° SHOWROOM Overlay
	-- =========================================================================
	showroomOverlay = Instance.new("Frame")
	showroomOverlay.Name = "ShopShowroomOverlay"
	showroomOverlay.Size = UDim2.new(1, 0, 1, 0)
	showroomOverlay.Position = UDim2.fromScale(0.5, 0.5)
	showroomOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
	showroomOverlay.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	showroomOverlay.BorderSizePixel = 0
	showroomOverlay.Visible = false
	showroomOverlay.ZIndex = 36
	showroomOverlay.Parent = shopPanel.body
	ChunkyUI.applyPixelChrome(showroomOverlay, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 26, 44),
		borderColor = M.BrassGold,
		borderTransparency = 0,
	})
	ChunkyUI.addBrassCornerBrackets(showroomOverlay, 42)
	showroomScale = Instance.new("UIScale")
	showroomScale.Scale = 1
	showroomScale.Parent = showroomOverlay

	local srHeader = Instance.new("Frame")
	srHeader.Name = "ShowroomHeader"
	srHeader.Size = UDim2.new(1, 0, 0, 44)
	srHeader.BackgroundColor3 = M.WoodMid
	srHeader.BorderSizePixel = 0
	srHeader.ZIndex = 37
	srHeader.Parent = showroomOverlay
	ChunkyUI.applyPixelChrome(srHeader, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.WoodMid,
		borderColor = M.BrassDark,
		borderTransparency = 0.2,
	})

	showroomTitleLbl = ChunkyUI.createLabel({
		name = "Title",
		text = "360° SHOWROOM",
		size = UDim2.new(1, -260, 1, 0),
		position = UDim2.fromOffset(14, 0),
		textColor = Color3.new(1, 1, 1),
		textSize = 16,
		font = Palette.Fonts.Title,
		xAlign = Enum.TextXAlignment.Left,
		parent = srHeader,
		zIndex = 38,
		stroke = true,
	})
	showroomTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local srBadgeBox = Instance.new("Frame")
	srBadgeBox.Size = UDim2.fromOffset(146, 24)
	srBadgeBox.Position = UDim2.new(1, -96, 0.5, 0)
	srBadgeBox.AnchorPoint = Vector2.new(1, 0.5)
	srBadgeBox.BackgroundColor3 = Color3.fromRGB(48, 34, 18)
	srBadgeBox.BorderSizePixel = 0
	srBadgeBox.ZIndex = 38
	srBadgeBox.Parent = srHeader
	ChunkyUI.applyPixelChrome(srBadgeBox, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(48, 34, 18),
		borderColor = M.BrassGold,
		borderTransparency = 0.2,
	})
	showroomBadgeLbl = ChunkyUI.createLabel({
		name = "Cat",
		text = "SHOWCASE",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 224, 128),
		textSize = 10,
		font = Palette.Fonts.Title,
		parent = srBadgeBox,
		zIndex = 39,
	})

	local srCloseBtn = Instance.new("TextButton")
	srCloseBtn.Name = "CloseShowroomBtn"
	srCloseBtn.Size = UDim2.fromOffset(74, 28)
	srCloseBtn.Position = UDim2.new(1, -10, 0.5, 0)
	srCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
	srCloseBtn.BackgroundColor3 = Palette.Colors.CloseRed
	srCloseBtn.BorderSizePixel = 0
	srCloseBtn.AutoButtonColor = false
	srCloseBtn.Text = ""
	srCloseBtn.ZIndex = 38
	srCloseBtn.Parent = srHeader
	ChunkyUI.applyPixelChrome(srCloseBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.CloseRed,
		borderColor = Color3.fromRGB(98, 22, 26),
		borderTransparency = 0.15,
	})
	ChunkyUI.createLabel({
		name = "Txt",
		text = "← BACK",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 11,
		font = Palette.Fonts.Title,
		parent = srCloseBtn,
		zIndex = 39,
		stroke = true,
	})
	srCloseBtn.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		closeShowroom()
	end)

	showroomVp = Instance.new("ViewportFrame")
	showroomVp.Name = "ShowroomViewport"
	showroomVp.Size = UDim2.new(1, -24, 1, -148)
	showroomVp.Position = UDim2.fromOffset(12, 50)
	showroomVp.BackgroundColor3 = Color3.fromRGB(12, 20, 34)
	showroomVp.BorderSizePixel = 0
	showroomVp.Ambient = Color3.fromRGB(174, 188, 218)
	showroomVp.LightColor = Color3.fromRGB(255, 248, 232)
	showroomVp.LightDirection = Vector3.new(-0.4, -1, 0.5)
	showroomVp.ZIndex = 37
	showroomVp.Parent = showroomOverlay
	ChunkyUI.applyPixelChrome(showroomVp, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(12, 20, 34),
		borderColor = M.CardBorder,
		borderTransparency = 0.25,
	})

	showroomVp.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			showroomDragging = true
			showroomLastDragPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)

	-- Boat Camera Presets Bar (FRONT / SIDE / TOP DECK)
	showroomBoatPresetsRow = Instance.new("Frame")
	showroomBoatPresetsRow.Size = UDim2.fromOffset(238, 26)
	showroomBoatPresetsRow.Position = UDim2.new(0, 20, 0, 58)
	showroomBoatPresetsRow.BackgroundTransparency = 1
	showroomBoatPresetsRow.Visible = false
	showroomBoatPresetsRow.ZIndex = 39
	showroomBoatPresetsRow.Parent = showroomOverlay
	local bpLayout = Instance.new("UIListLayout")
	bpLayout.FillDirection = Enum.FillDirection.Horizontal
	bpLayout.Padding = UDim.new(0, 6)
	bpLayout.Parent = showroomBoatPresetsRow

	for _, preset in ipairs({
		{ label = "FRONT", yaw = 0.12, pitch = 0.22 },
		{ label = "SIDE", yaw = 1.57, pitch = 0.20 },
		{ label = "TOP DECK", yaw = 0.68, pitch = 1.04 },
	}) do
		local pBtn = Instance.new("TextButton")
		pBtn.Size = UDim2.fromOffset(74, 24)
		pBtn.BackgroundColor3 = Color3.fromRGB(28, 44, 72)
		pBtn.BorderSizePixel = 0
		pBtn.AutoButtonColor = false
		pBtn.Text = ""
		pBtn.ZIndex = 40
		pBtn.Parent = showroomBoatPresetsRow
		ChunkyUI.applyPixelChrome(pBtn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Color3.fromRGB(28, 44, 72),
			borderColor = M.ActiveTabBorder,
			borderTransparency = 0.25,
		})
		ChunkyUI.createLabel({
			name = "Lbl",
			text = preset.label,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(224, 246, 255),
			textSize = 10,
			font = Palette.Fonts.Title,
			parent = pBtn,
			zIndex = 41,
		})
		pBtn.Activated:Connect(function()
			EffectsController.playSound("UiClick")
			showroomYaw = preset.yaw
			showroomPitch = preset.pitch
			updateShowroomCamera()
		end)
	end

	-- Key Stat Chips Row inside Showroom
	showroomStatsRow = Instance.new("Frame")
	showroomStatsRow.Size = UDim2.new(1, -24, 0, 30)
	showroomStatsRow.Position = UDim2.new(0, 12, 1, -90)
	showroomStatsRow.BackgroundTransparency = 1
	showroomStatsRow.ZIndex = 38
	showroomStatsRow.Parent = showroomOverlay
	local srStatsLayout = Instance.new("UIListLayout")
	srStatsLayout.FillDirection = Enum.FillDirection.Horizontal
	srStatsLayout.Padding = UDim.new(0, 6)
	srStatsLayout.Parent = showroomStatsRow

	for i = 1, 4 do
		local chip = Instance.new("Frame")
		chip.Size = UDim2.new(0.25, -5, 1, 0)
		chip.BackgroundColor3 = M.CardDark
		chip.BorderSizePixel = 0
		chip.ZIndex = 38
		chip.Parent = showroomStatsRow
		ChunkyUI.applyPixelChrome(chip, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardDark,
			borderColor = M.CardBorder,
			borderTransparency = 0.3,
		})
		local lbl = ChunkyUI.createLabel({
			name = "Stat",
			text = "",
			size = UDim2.new(1, -8, 1, 0),
			position = UDim2.fromOffset(4, 0),
			textColor = Color3.new(1, 1, 1),
			textSize = 11,
			font = Palette.Fonts.Body,
			parent = chip,
			zIndex = 39,
		})
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		table.insert(showroomStatChips, { frame = chip, lbl = lbl })
	end

	-- Showroom Bottom Bar: Zoom/Spin/Reset Controls + Direct CTA
	local srBottom = Instance.new("Frame")
	srBottom.Size = UDim2.new(1, -24, 0, 42)
	srBottom.Position = UDim2.new(0, 12, 1, -12)
	srBottom.AnchorPoint = Vector2.new(0, 1)
	srBottom.BackgroundTransparency = 1
	srBottom.ZIndex = 38
	srBottom.Parent = showroomOverlay

	local function makeControlBtn(name: string, text: string, xPos: number, w: number, onClick: () -> ()): (TextButton, TextLabel)
		local b = Instance.new("TextButton")
		b.Name = name
		b.Size = UDim2.fromOffset(w, 36)
		b.Position = UDim2.fromOffset(xPos, 3)
		b.BackgroundColor3 = M.CardBg
		b.BorderSizePixel = 0
		b.AutoButtonColor = false
		b.Text = ""
		b.ZIndex = 39
		b.Parent = srBottom
		ChunkyUI.applyPixelChrome(b, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardBg,
			borderColor = M.CardBorder,
			borderTransparency = 0.2,
		})
		local l = ChunkyUI.createLabel({
			name = "Txt",
			text = text,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.new(1, 1, 1),
			textSize = 12,
			font = Palette.Fonts.Title,
			parent = b,
			zIndex = 40,
		})
		b.Activated:Connect(function()
			EffectsController.playSound("UiClick")
			onClick()
		end)
		return b, l
	end

	makeControlBtn("ZoomOut", "−", 0, 42, function()
		showroomZoom = math.clamp(showroomZoom + 0.16, 0.55, 1.85)
		updateShowroomCamera()
	end)
	makeControlBtn("ZoomIn", "+", 48, 42, function()
		showroomZoom = math.clamp(showroomZoom - 0.16, 0.55, 1.85)
		updateShowroomCamera()
	end)
	showroomSpinBtn, showroomSpinLbl = makeControlBtn("SpinBtn", "SPIN: ON", 96, 86, function()
		showroomAutoSpin = not showroomAutoSpin
		showroomSpinLbl.Text = if showroomAutoSpin then "SPIN: ON" else "SPIN: OFF"
	end)
	makeControlBtn("ResetBtn", "RESET", 188, 78, function()
		showroomZoom = 1.0
		showroomYaw = 0.68
		showroomPitch = 0.36
		updateShowroomCamera()
	end)

	showroomCtaBtn = Instance.new("TextButton")
	showroomCtaBtn.Name = "ShowroomCtaBtn"
	showroomCtaBtn.Size = UDim2.new(1, -278, 0, 38)
	showroomCtaBtn.Position = UDim2.new(1, 0, 0.5, 0)
	showroomCtaBtn.AnchorPoint = Vector2.new(1, 0.5)
	showroomCtaBtn.BackgroundColor3 = Palette.Colors.Success
	showroomCtaBtn.BorderSizePixel = 0
	showroomCtaBtn.AutoButtonColor = false
	showroomCtaBtn.Text = ""
	showroomCtaBtn.ZIndex = 39
	showroomCtaBtn.Parent = srBottom
	ChunkyUI.applyPixelChrome(showroomCtaBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.Success,
		borderColor = Color3.fromRGB(22, 46, 36),
		borderTransparency = 0.15,
	})
	showroomCtaLbl = ChunkyUI.createLabel({
		name = "Txt",
		text = "PURCHASE",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 14,
		font = Palette.Fonts.Title,
		parent = showroomCtaBtn,
		zIndex = 40,
		stroke = true,
	})
	showroomCtaBtn.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		local target = showroomItemRef
		if target then
			closeShowroom()
			target.onAction()
		end
	end)

	-- =========================================================================
	-- Aligned Wood-and-Brass Purchase Confirm Overlay (>= $2,000)
	-- =========================================================================
	confirmOverlay = Instance.new("Frame")
	confirmOverlay.Name = "ShopConfirmOverlay"
	confirmOverlay.Size = UDim2.fromOffset(420, 210)
	confirmOverlay.Position = UDim2.fromScale(0.5, 0.5)
	confirmOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
	confirmOverlay.BackgroundColor3 = M.CardDark
	confirmOverlay.BorderSizePixel = 0
	confirmOverlay.Visible = false
	confirmOverlay.ZIndex = 44
	confirmOverlay.Parent = shopPanel.body
	ChunkyUI.applyPixelChrome(confirmOverlay, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0,
	})
	ChunkyUI.addBrassCornerBrackets(confirmOverlay, 48)
	confirmScale = Instance.new("UIScale")
	confirmScale.Scale = 1
	confirmScale.Parent = confirmOverlay

	local cHdr = Instance.new("Frame")
	cHdr.Size = UDim2.new(1, 0, 0, 34)
	cHdr.BackgroundColor3 = M.WoodMid
	cHdr.BorderSizePixel = 0
	cHdr.ZIndex = 45
	cHdr.Parent = confirmOverlay
	confirmTitleLbl = ChunkyUI.createLabel({
		name = "Title",
		text = "CONFIRM PURCHASE",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 14,
		font = Palette.Fonts.Title,
		parent = cHdr,
		zIndex = 46,
		stroke = true,
	})

	confirmVp = Instance.new("ViewportFrame")
	confirmVp.Size = UDim2.fromOffset(88, 88)
	confirmVp.Position = UDim2.fromOffset(14, 46)
	confirmVp.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	confirmVp.BorderSizePixel = 0
	confirmVp.Ambient = Color3.fromRGB(172, 186, 214)
	confirmVp.LightColor = Color3.fromRGB(255, 248, 232)
	confirmVp.LightDirection = Vector3.new(-0.4, -1, 0.5)
	confirmVp.ZIndex = 45
	confirmVp.Parent = confirmOverlay
	ChunkyUI.applyPixelChrome(confirmVp, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 26, 44),
		borderColor = M.CardBorder,
		borderTransparency = 0.25,
	})

	confirmMsgLbl = ChunkyUI.createLabel({
		name = "Msg",
		text = "Confirm purchase?",
		size = UDim2.new(1, -124, 0, 88),
		position = UDim2.fromOffset(112, 46),
		textColor = Color3.new(1, 1, 1),
		textSize = 14,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = confirmOverlay,
		zIndex = 46,
		stroke = true,
	})
	confirmMsgLbl.TextWrapped = true

	local cCancelBtn = Instance.new("TextButton")
	cCancelBtn.Size = UDim2.fromOffset(124, 40)
	cCancelBtn.Position = UDim2.new(0, 14, 1, -14)
	cCancelBtn.AnchorPoint = Vector2.new(0, 1)
	cCancelBtn.BackgroundColor3 = Color3.fromRGB(64, 72, 92)
	cCancelBtn.BorderSizePixel = 0
	cCancelBtn.AutoButtonColor = false
	cCancelBtn.Text = ""
	cCancelBtn.ZIndex = 45
	cCancelBtn.Parent = confirmOverlay
	ChunkyUI.applyPixelChrome(cCancelBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(64, 72, 92),
		borderColor = M.CardBorder,
		borderTransparency = 0.2,
	})
	ChunkyUI.createLabel({
		name = "Txt",
		text = "CANCEL",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 13,
		font = Palette.Fonts.Title,
		parent = cCancelBtn,
		zIndex = 46,
		stroke = true,
	})
	cCancelBtn.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		closeConfirm()
	end)

	local cBuyBtn = Instance.new("TextButton")
	cBuyBtn.Size = UDim2.new(1, -158, 0, 40)
	cBuyBtn.Position = UDim2.new(1, -14, 1, -14)
	cBuyBtn.AnchorPoint = Vector2.new(1, 1)
	cBuyBtn.BackgroundColor3 = Palette.Colors.Success
	cBuyBtn.BorderSizePixel = 0
	cBuyBtn.AutoButtonColor = false
	cBuyBtn.Text = ""
	cBuyBtn.ZIndex = 45
	cBuyBtn.Parent = confirmOverlay
	ChunkyUI.applyPixelChrome(cBuyBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.Success,
		borderColor = Color3.fromRGB(22, 46, 36),
		borderTransparency = 0.15,
	})
	ChunkyUI.createLabel({
		name = "Txt",
		text = "CONFIRM BUY",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 14,
		font = Palette.Fonts.Title,
		parent = cBuyBtn,
		zIndex = 46,
		stroke = true,
	})
	cBuyBtn.Activated:Connect(function()
		EffectsController.playSound("UiClick")
		if pendingBuy then
			Net.get("BuyItem"):FireServer(pendingBuy.category, pendingBuy.itemId)
		end
		closeConfirm()
	end)

	-- Layered Esc back-navigation: close Showroom / Confirm first before closing Shop
	UserInputService.InputBegan:Connect(function(input, gp)
		if gp or input.KeyCode ~= Enum.KeyCode.Escape then
			return
		end
		if not UIState.isMenuOpen("Shop") then
			return
		end
		if confirmOverlay.Visible then
			closeConfirm()
		elseif showroomOverlay.Visible then
			closeShowroom()
		end
	end)

	UIState.onChanged(function(snap)
		local isOpen = (snap.activeMenu == "Shop")
		shopPanel.setVisible(isOpen)
		if isOpen then
			ShopController.refresh(State.get())
		else
			closeShowroom()
			closeConfirm()
			searchQuery = ""
			if shopPanel.searchBox then
				shopPanel.searchBox.Text = ""
			end
			-- Free 3D preview ViewportFrame contents when Shop closes
			for _, vp in ipairs({ previewViewport, showroomViewport }) do
				if vp then
					for _, ch in ipairs(vp:GetChildren()) do
						if ch:IsA("WorldModel") or ch:IsA("Model") or ch:IsA("Camera") then
							ch:Destroy()
						end
					end
				end
			end
		end
	end)
end

return ShopController
