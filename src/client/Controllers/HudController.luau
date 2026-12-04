--!strict

-- Core Chunky HUD (doc Part 2 §7 layout) updated for Harbor Plots, Bucket & NPC Market:
-- Top: animated money count-up + level/XP bar + compact BUCKET & CASH status chips
-- Left: quick buttons (Shop, Index, Bounty)
-- Bottom: bag capacity + STOCK HELD / CAST-REEL / STOCK ALL
-- Center: Shop modal (Rods, Bags, Auto & Market, Zones), Quest/Bounty modal, Offline Bucket Claim popup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local NetsConfig = require(Shared.Config.Nets)
local BoatsConfig = require(Shared.Config.Boats)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local QuestConfig = require(Shared.Config.Quest)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local FishingController = require(script.Parent.FishingController)
local IndexController = require(script.Parent.IndexController)
local QuestController = require(script.Parent.QuestController)
local EffectsController = require(script.Parent.EffectsController)

local HudController = {}

local hudGui: ScreenGui
local moneyLabel: TextLabel
local levelLabel: TextLabel
local xpFill: Frame
local bucketChipBg: Frame
local bucketChipLabel: TextLabel
local cashChipBg: Frame
local cashChipLabel: TextLabel
local bagLabel: TextLabel
local bagFill: Frame
local stockHeldBtn: TextButton
local myHarborBtn: TextButton

local shopModal: Frame
local shopScroll: ScrollingFrame
local activeShopTab = "Rods"

local questModal: Frame
local questDetailLabel: TextLabel
local bountyDetailLabel: TextLabel

local settingsModal: Frame
local sfxToggleBtn: TextButton
local musicToggleBtn: TextButton
local shakeToggleBtn: TextButton

local offlineModal: Frame
local offlineInfoLabel: TextLabel

-- Animated money count-up
local displayedMoney = 0
local targetMoney = 0

local function closeAllModals()
	if shopModal then
		shopModal.Visible = false
	end
	if questModal then
		questModal.Visible = false
	end
	if settingsModal then
		settingsModal.Visible = false
	end
	IndexController.toggle(false)
end

local function createShopRow(
	parent: Instance,
	layoutOrder: number,
	title: string,
	subtitle: string,
	buttonText: string,
	buttonColor: Color3,
	onClick: (() -> ())?
)
	local row = ChunkyUI.createPanel({
		name = "Row_" .. tostring(layoutOrder),
		size = UDim2.new(1, -8, 0, 72),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.NeutralWhite,
		parent = parent,
		zIndex = 22,
	})
	row.LayoutOrder = layoutOrder

	ChunkyUI.createLabel({
		name = "Title",
		text = title,
		size = UDim2.new(1, -155, 0, 28),
		position = UDim2.new(0, 14, 0, 8),
		textColor = Palette.Colors.OutlineDark,
		textSize = 19,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 23,
	})

	ChunkyUI.createLabel({
		name = "Sub",
		text = subtitle,
		size = UDim2.new(1, -155, 0, 28),
		position = UDim2.new(0, 14, 0, 36),
		textColor = Palette.Colors.PanelDark,
		textSize = 13,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 23,
	})

	ChunkyUI.createGlossyButton({
		name = "Action",
		text = buttonText,
		size = UDim2.fromOffset(128, 44),
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = buttonColor,
		textSize = 17,
		parent = row,
		zIndex = 23,
		onClick = onClick,
	})
end

local function rebuildShopItems()
	if not shopScroll then
		return
	end
	for _, child in ipairs(shopScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local state = State.get()
	local money = tonumber(state.money) or 0
	local order = 0

	if activeShopTab == "Rods" then
		for _, rod in ipairs(RodsConfig.List) do
			order += 1
			local owned = state.rods and state.rods[rod.id]
			local equipped = state.equippedRod == rod.id
			local sub = string.format("Luck x%.2f  •  %s", rod.luck, rod.description)

			if equipped then
				createShopRow(shopScroll, order, rod.displayName, sub, "EQUIPPED", Palette.Colors.PanelDark, nil)
			elseif owned then
				createShopRow(shopScroll, order, rod.displayName, sub, "EQUIP", Palette.Colors.Water, function()
					Net.get("EquipRod"):FireServer(rod.id)
				end)
			else
				local canAfford = money >= rod.price
				createShopRow(
					shopScroll,
					order,
					rod.displayName,
					sub,
					Format.money(rod.price),
					if canAfford then Palette.Colors.Success else Palette.Colors.NeutralLight,
					function()
						Net.get("BuyItem"):FireServer("Rod", rod.id)
					end
				)
			end
		end
	elseif activeShopTab == "Bags" then
		local currentBag = BagsConfig.ById[state.bag]
		local currentOrder = if currentBag then currentBag.order else 1
		for _, bag in ipairs(BagsConfig.List) do
			order += 1
			local owned = bag.order <= currentOrder
			local sub = string.format("Capacity: %d fish  •  %s", bag.capacity, bag.description)
			if owned then
				createShopRow(shopScroll, order, bag.displayName, sub, "OWNED", Palette.Colors.PanelDark, nil)
			else
				local canAfford = money >= bag.price
				createShopRow(
					shopScroll,
					order,
					bag.displayName,
					sub,
					Format.money(bag.price),
					if canAfford then Palette.Colors.Success else Palette.Colors.NeutralLight,
					function()
						Net.get("BuyItem"):FireServer("Bag", bag.id)
					end
				)
			end
		end
	elseif activeShopTab == "Nets" then
		-- 2 Common-only Nets (drop into Bucket)
		for _, netInfo in ipairs(NetsConfig.List) do
			order += 1
			local owned = state.nets and state.nets[netInfo.id]
			if owned then
				createShopRow(shopScroll, order, netInfo.displayName, netInfo.description, "ACTIVE", Palette.Colors.PanelDark, nil)
			else
				createShopRow(
					shopScroll,
					order,
					netInfo.displayName,
					netInfo.description,
					Format.money(netInfo.price),
					if money >= netInfo.price then Palette.Colors.Success else Palette.Colors.NeutralLight,
					function()
						Net.get("BuyItem"):FireServer("Net", netInfo.id)
					end
				)
			end
		end

		-- Offline Cap Upgrade (2h -> 3h -> 4h)
		order += 1
		local currentCap = tonumber(state.offlineCapHours) or 2
		local nextCap = nil
		for _, upg in ipairs(NetsConfig.OfflineCapUpgrades) do
			if upg.hours == currentCap + 1 then
				nextCap = upg
				break
			end
		end
		if nextCap then
			createShopRow(
				shopScroll,
				order,
				"Offline Cap: " .. nextCap.label,
				string.format("Raise max offline fishing time from %dh to %dh!", currentCap, nextCap.hours),
				Format.money(nextCap.price),
				if money >= nextCap.price then Palette.Colors.Water else Palette.Colors.NeutralLight,
				function()
					Net.get("BuyItem"):FireServer("OfflineCap", tostring(nextCap.hours))
				end
			)
		else
			createShopRow(
				shopScroll,
				order,
				"Offline Cap (MAX 4 Hours)",
				"Your offline harbor fishing cap is maxed out!",
				"MAXED",
				Palette.Colors.PanelDark,
				nil
			)
		end
	elseif activeShopTab == "Boats" then
		for _, boat in ipairs(BoatsConfig.List) do
			order += 1
			local owned = state.boats and state.boats[boat.id]
			local equipped = state.equippedBoat == boat.id
			if equipped then
				createShopRow(shopScroll, order, boat.displayName, boat.description, "DOCKED", Palette.Colors.PanelDark, nil)
			elseif owned then
				createShopRow(shopScroll, order, boat.displayName, boat.description, "EQUIP", Palette.Colors.Water, function()
					Net.get("EquipBoat"):FireServer(boat.id)
				end)
			else
				createShopRow(
					shopScroll,
					order,
					boat.displayName,
					boat.description,
					Format.money(boat.price),
					if money >= boat.price then Palette.Colors.Success else Palette.Colors.NeutralLight,
					function()
						Net.get("BuyItem"):FireServer("Boat", boat.id)
					end
				)
			end
		end
	end
end

local function buildShopModal()
	shopModal = ChunkyUI.createPanel({
		name = "ShopModal",
		size = UDim2.new(0.84, 0, 0.72, 0),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = hudGui,
		zIndex = 20,
	})
	shopModal.Visible = false

	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(640, 480)
	constraint.MinSize = Vector2.new(300, 280)
	constraint.Parent = shopModal

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = Palette.Colors.DockWood
	header.BorderSizePixel = 0
	header.ZIndex = 21
	header.Parent = shopModal
	ChunkyUI.addCorner(header, Palette.UI.CornerRadius)

	ChunkyUI.createLabel({
		name = "Title",
		text = "HARBOR SHOP",
		size = UDim2.new(1, -70, 1, 0),
		position = UDim2.new(0, 16, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 24,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = 22,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "X",
		size = UDim2.fromOffset(40, 38),
		position = UDim2.new(1, -10, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DangerAlert,
		textSize = 20,
		parent = header,
		zIndex = 22,
		onClick = function()
			shopModal.Visible = false
		end,
	})

	local tabRow = Instance.new("Frame")
	tabRow.Size = UDim2.new(1, -24, 0, 42)
	tabRow.Position = UDim2.new(0, 12, 0, 60)
	tabRow.BackgroundTransparency = 1
	tabRow.ZIndex = 21
	tabRow.Parent = shopModal

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = tabRow

	local tabs = {
		{ id = "Rods", label = "Rods", color = Palette.Colors.Water },
		{ id = "Bags", label = "Bags", color = Palette.Colors.DockWood },
		{ id = "Boats", label = "Boats", color = Palette.Colors.Success },
		{ id = "Nets", label = "Nets & Cap", color = Palette.Colors.Highlight },
	}
	for _, tab in ipairs(tabs) do
		ChunkyUI.createGlossyButton({
			name = "Tab_" .. tab.id,
			text = tab.label,
			size = UDim2.new(0.235, 0, 1, 0),
			color = tab.color,
			textSize = 15,
			parent = tabRow,
			zIndex = 22,
			onClick = function()
				activeShopTab = tab.id
				rebuildShopItems()
			end,
		})
	end

	shopScroll = Instance.new("ScrollingFrame")
	shopScroll.Size = UDim2.new(1, -24, 1, -118)
	shopScroll.Position = UDim2.new(0, 12, 0, 110)
	shopScroll.BackgroundTransparency = 1
	shopScroll.BorderSizePixel = 0
	shopScroll.ScrollBarThickness = 6
	shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	shopScroll.ZIndex = 21
	shopScroll.Parent = shopModal

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 10)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = shopScroll
end

local function buildQuestBountyModal()
	questModal = ChunkyUI.createPanel({
		name = "QuestModal",
		size = UDim2.fromOffset(390, 290),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = hudGui,
		zIndex = 20,
	})
	questModal.Visible = false

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = Palette.Colors.Highlight
	header.BorderSizePixel = 0
	header.ZIndex = 21
	header.Parent = questModal
	ChunkyUI.addCorner(header, Palette.UI.CornerRadius)

	ChunkyUI.createLabel({
		name = "Title",
		text = "QUEST & RARE BOUNTY",
		size = UDim2.new(1, -60, 1, 0),
		position = UDim2.new(0, 14, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 21,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = 22,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "X",
		size = UDim2.fromOffset(36, 36),
		position = UDim2.new(1, -8, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DangerAlert,
		textSize = 18,
		parent = header,
		zIndex = 22,
		onClick = function()
			questModal.Visible = false
		end,
	})

	questDetailLabel = ChunkyUI.createLabel({
		name = "QuestDetail",
		text = "",
		size = UDim2.new(1, -28, 0, 82),
		position = UDim2.new(0, 14, 0, 60),
		textColor = Palette.Colors.OutlineDark,
		textSize = 16,
		xAlign = Enum.TextXAlignment.Left,
		parent = questModal,
		zIndex = 22,
	})

	bountyDetailLabel = ChunkyUI.createLabel({
		name = "BountyDetail",
		text = "",
		size = UDim2.new(1, -28, 0, 122),
		position = UDim2.new(0, 14, 0, 150),
		textColor = Palette.Colors.PanelDark,
		textSize = 16,
		xAlign = Enum.TextXAlignment.Left,
		parent = questModal,
		zIndex = 22,
	})
end

local function buildSettingsModal()
	settingsModal = ChunkyUI.createPanel({
		name = "SettingsModal",
		size = UDim2.fromOffset(320, 260),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = hudGui,
		zIndex = 22,
	})
	settingsModal.Visible = false

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = Palette.Colors.PanelDark
	header.BorderSizePixel = 0
	header.ZIndex = 23
	header.Parent = settingsModal
	ChunkyUI.addCorner(header, Palette.UI.CornerRadius)

	ChunkyUI.createLabel({
		name = "Title",
		text = "SETTINGS",
		size = UDim2.new(1, -60, 1, 0),
		position = UDim2.new(0, 16, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 21,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = 24,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "X",
		size = UDim2.fromOffset(36, 36),
		position = UDim2.new(1, -8, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DangerAlert,
		textSize = 18,
		parent = header,
		zIndex = 24,
		onClick = function()
			settingsModal.Visible = false
		end,
	})

	sfxToggleBtn = ChunkyUI.createGlossyButton({
		name = "SfxToggle",
		text = "SOUND EFFECTS: ON",
		size = UDim2.new(1, -28, 0, 48),
		position = UDim2.new(0, 14, 0, 62),
		color = Palette.Colors.Success,
		textSize = 17,
		parent = settingsModal,
		zIndex = 24,
		onClick = function()
			local s = State.get().settings or { sfx = true }
			Net.get("UpdateSettings"):FireServer({ sfx = not (s.sfx ~= false) })
		end,
	})

	musicToggleBtn = ChunkyUI.createGlossyButton({
		name = "MusicToggle",
		text = "MUSIC: ON",
		size = UDim2.new(1, -28, 0, 48),
		position = UDim2.new(0, 14, 0, 122),
		color = Palette.Colors.Success,
		textSize = 17,
		parent = settingsModal,
		zIndex = 24,
		onClick = function()
			local s = State.get().settings or { music = true }
			Net.get("UpdateSettings"):FireServer({ music = not (s.music ~= false) })
		end,
	})

	shakeToggleBtn = ChunkyUI.createGlossyButton({
		name = "ShakeToggle",
		text = "SCREEN SHAKE: ON",
		size = UDim2.new(1, -28, 0, 48),
		position = UDim2.new(0, 14, 0, 182),
		color = Palette.Colors.Success,
		textSize = 17,
		parent = settingsModal,
		zIndex = 24,
		onClick = function()
			local s = State.get().settings or { shake = true }
			Net.get("UpdateSettings"):FireServer({ shake = not (s.shake ~= false) })
		end,
	})
end

local function buildOfflineModal()
	offlineModal = ChunkyUI.createPanel({
		name = "OfflineModal",
		size = UDim2.fromOffset(350, 215),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = hudGui,
		zIndex = 25,
	})
	offlineModal.Visible = false

	ChunkyUI.createLabel({
		name = "Title",
		text = "WHILE YOU WERE AWAY!",
		size = UDim2.new(1, -20, 0, 34),
		position = UDim2.new(0, 10, 0, 14),
		textColor = Palette.Colors.Highlight,
		textSize = 23,
		font = Palette.Fonts.Banner,
		parent = offlineModal,
		zIndex = 26,
		stroke = true,
	})

	offlineInfoLabel = ChunkyUI.createLabel({
		name = "Info",
		text = "",
		size = UDim2.new(1, -28, 0, 76),
		position = UDim2.new(0, 14, 0, 56),
		textColor = Palette.Colors.OutlineDark,
		textSize = 17,
		parent = offlineModal,
		zIndex = 26,
	})

	ChunkyUI.createGlossyButton({
		name = "ClaimBtn",
		text = "PUT IN BUCKET!",
		size = UDim2.fromOffset(210, 48),
		position = UDim2.new(0.5, 0, 1, -18),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.Water,
		textSize = 20,
		parent = offlineModal,
		zIndex = 26,
		onClick = function()
			offlineModal.Visible = false
			Net.get("ClaimOffline"):FireServer()
		end,
	})
end

local function updateHud(state: any)
	targetMoney = tonumber(state.money) or 0

	local lvl = tonumber(state.level) or 1
	local xp = tonumber(state.xp) or 0
	local xpNeed = math.max(1, tonumber(state.xpNeeded) or 60)
	levelLabel.Text = string.format("LVL %d", lvl)
	xpFill.Size = UDim2.fromScale(math.clamp(xp / xpNeed, 0, 1), 1)

	-- Harbor status chips: Bucket + Register Cashout
	local bCount = tonumber(state.bucketCount) or 0
	local bCap = math.max(1, tonumber(state.bucketCapacity) or 10)
	bucketChipLabel.Text = string.format("BUCKET %d/%d", bCount, bCap)
	bucketChipBg.BackgroundColor3 = if bCount >= bCap then Palette.Colors.DangerAlert else Palette.Colors.Water

	local regCash = tonumber(state.registerCash) or 0
	cashChipLabel.Text = "CASH " .. Format.money(regCash)
	cashChipBg.BackgroundColor3 = if regCash > 0 then Palette.Colors.Success else Palette.Colors.PanelDark

	local bagCount = tonumber(state.bagCount) or 0
	local bagCap = math.max(1, tonumber(state.bagCapacity) or 5)
	if state.onCoralBay then
		local cooler = tonumber(state.boatCoolerBonus) or 0
		bagLabel.Text = string.format("BOAT + BAG: %d / %d (+%d Cooler)", bagCount, bagCap, cooler)
		if myHarborBtn then
			myHarborBtn.Text = "RETURN HOME"
			myHarborBtn.BackgroundColor3 = Palette.Colors.Highlight
		end
	else
		bagLabel.Text = string.format("BAG: %d / %d  •  STALL: %d / %d", bagCount, bagCap, tonumber(state.stockCount) or 0, tonumber(state.stockCapacity) or 20)
		if myHarborBtn then
			myHarborBtn.Text = "MY HARBOR"
			myHarborBtn.BackgroundColor3 = Palette.Colors.Success
		end
	end
	bagFill.Size = UDim2.fromScale(math.clamp(bagCount / bagCap, 0, 1), 1)
	bagFill.BackgroundColor3 = if bagCount >= bagCap then Palette.Colors.DangerAlert else Palette.Colors.Success

	-- Sync comfort settings toggles & EffectsController
	local s = state.settings
	if type(s) == "table" then
		local sfxOn = s.sfx ~= false
		local musicOn = s.music ~= false
		local shakeOn = s.shake ~= false
		EffectsController.setMuted(not sfxOn)
		EffectsController.setShakeEnabled(shakeOn)
		if sfxToggleBtn then
			sfxToggleBtn.Text = if sfxOn then "SOUND EFFECTS: ON" else "SOUND EFFECTS: OFF"
			sfxToggleBtn.BackgroundColor3 = if sfxOn then Palette.Colors.Success else Palette.Colors.PanelDark
		end
		if musicToggleBtn then
			musicToggleBtn.Text = if musicOn then "MUSIC: ON" else "MUSIC: OFF"
			musicToggleBtn.BackgroundColor3 = if musicOn then Palette.Colors.Success else Palette.Colors.PanelDark
		end
		if shakeToggleBtn then
			shakeToggleBtn.Text = if shakeOn then "SCREEN SHAKE: ON" else "SCREEN SHAKE: OFF"
			shakeToggleBtn.BackgroundColor3 = if shakeOn then Palette.Colors.Success else Palette.Colors.PanelDark
		end
	end

	local contents = state.bagContents
	if type(contents) == "table" and #contents > 0 then
		local held = contents[#contents]
		stockHeldBtn.Text = "STOCK 1 (" .. Format.money(held.value or 0) .. ")"
	else
		stockHeldBtn.Text = "STOCK HELD"
	end

	local step = QuestConfig.Steps[state.questStep]
	if step then
		questDetailLabel.Text = string.format(
			"GUIDED QUEST:\n%s (%d/%d)\nReward: %s",
			step.prompt,
			math.min(step.target, state.questProgress or 0),
			step.target,
			Format.money(step.rewardMoney)
		)
	else
		questDetailLabel.Text = "GUIDED QUEST:\nStarter harbor complete! Plant more Spring Auto Rods, collect your Bucket, stock your Market & cash out!"
	end

	if state.bounty and FishConfig.ById[state.bounty.fishId] then
		local f = FishConfig.ById[state.bounty.fishId]
		bountyDetailLabel.Text = string.format(
			"RARE FISH BOUNTY:\nCatch a %s (%s)\nReward: %s\n(Manual & Spring Auto Rods count — Nets catch Common only!)",
			f.displayName,
			f.rarity,
			Format.money(state.bounty.reward or 150)
		)
	else
		bountyDetailLabel.Text = "RARE FISH BOUNTY:\nLoading active bounty..."
	end

	if shopModal.Visible then
		rebuildShopItems()
	end
end

function HudController.openShop()
	closeAllModals()
	rebuildShopItems()
	shopModal.Visible = true
end

local function wirePrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_HarborWired") then
		return
	end
	prompt:SetAttribute("_HarborWired", true)

	if prompt.Name == "OpenShopPrompt" then
		prompt.Triggered:Connect(function()
			HudController.openShop()
		end)
	elseif prompt.Name == "CollectBucketPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("CollectBucket"):FireServer()
		end)
	elseif prompt.Name == "StockMarketPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("StockAll"):FireServer()
		end)
	elseif prompt.Name == "CollectCashPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("CollectCash"):FireServer()
		end)
	end
end

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	hudGui = Instance.new("ScreenGui")
	hudGui.Name = "HarborHudGui"
	hudGui.ResetOnSpawn = false
	hudGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	hudGui.DisplayOrder = 10
	hudGui.Parent = playerGui

	-- TOP BAR: Money counter + Level bar + Harbor Chips (Bucket & Cashout)
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Size = UDim2.fromOffset(340, 86)
	topBar.Position = UDim2.new(0.5, 0, 0, 6)
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.BackgroundTransparency = 1
	topBar.Parent = hudGui

	local moneyPill = ChunkyUI.createPanel({
		name = "MoneyPill",
		size = UDim2.fromOffset(172, 46),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.Highlight,
		parent = topBar,
		zIndex = 5,
	})

	moneyLabel = ChunkyUI.createLabel({
		name = "MoneyText",
		text = "$0",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.new(0, 8, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 26,
		font = Palette.Fonts.Banner,
		parent = moneyPill,
		zIndex = 6,
		stroke = true,
	})

	local levelPill = ChunkyUI.createPanel({
		name = "LevelPill",
		size = UDim2.fromOffset(156, 46),
		position = UDim2.new(1, 0, 0, 0),
		anchorPoint = Vector2.new(1, 0),
		bgColor = Palette.Colors.PanelDark,
		parent = topBar,
		zIndex = 5,
	})

	local xpBg = Instance.new("Frame")
	xpBg.Size = UDim2.new(1, -16, 0, 12)
	xpBg.Position = UDim2.new(0, 8, 1, -16)
	xpBg.BackgroundColor3 = Palette.Colors.OutlineDark
	xpBg.BorderSizePixel = 0
	xpBg.ZIndex = 6
	xpBg.Parent = levelPill
	ChunkyUI.addCorner(xpBg, UDim.new(1, 0))

	xpFill = Instance.new("Frame")
	xpFill.Size = UDim2.fromScale(0, 1)
	xpFill.BackgroundColor3 = Palette.Colors.Water
	xpFill.BorderSizePixel = 0
	xpFill.ZIndex = 7
	xpFill.Parent = xpBg
	ChunkyUI.addCorner(xpFill, UDim.new(1, 0))

	levelLabel = ChunkyUI.createLabel({
		name = "LevelText",
		text = "LVL 1",
		size = UDim2.new(1, -12, 0, 24),
		position = UDim2.new(0, 6, 0, 4),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = levelPill,
		zIndex = 7,
		stroke = true,
	})

	-- Compact Harbor Status Chips directly beneath Money & Level
	bucketChipBg = ChunkyUI.createPanel({
		name = "BucketChip",
		size = UDim2.fromOffset(162, 30),
		position = UDim2.new(0, 0, 0, 52),
		bgColor = Palette.Colors.Water,
		parent = topBar,
		zIndex = 5,
	})
	bucketChipLabel = ChunkyUI.createLabel({
		name = "BucketText",
		text = "BUCKET 0/10",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 14,
		parent = bucketChipBg,
		zIndex = 6,
		stroke = true,
	})

	cashChipBg = ChunkyUI.createPanel({
		name = "CashChip",
		size = UDim2.fromOffset(162, 30),
		position = UDim2.new(1, 0, 0, 52),
		anchorPoint = Vector2.new(1, 0),
		bgColor = Palette.Colors.PanelDark,
		parent = topBar,
		zIndex = 5,
	})
	cashChipLabel = ChunkyUI.createLabel({
		name = "CashText",
		text = "CASH $0",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 14,
		parent = cashChipBg,
		zIndex = 6,
		stroke = true,
	})

	-- LEFT QUICK BUTTONS
	local leftStack = Instance.new("Frame")
	leftStack.Name = "LeftButtons"
	leftStack.Size = UDim2.fromOffset(102, 200)
	leftStack.Position = UDim2.new(0, 10, 0.5, -10)
	leftStack.AnchorPoint = Vector2.new(0, 0.5)
	leftStack.BackgroundTransparency = 1
	leftStack.Parent = hudGui

	local leftLayout = Instance.new("UIListLayout")
	leftLayout.Padding = UDim.new(0, 10)
	leftLayout.Parent = leftStack

	myHarborBtn = ChunkyUI.createGlossyButton({
		name = "MyHarborBtn",
		text = "MY HARBOR",
		size = UDim2.fromOffset(98, 52),
		color = Palette.Colors.Success,
		textSize = 15,
		parent = leftStack,
		zIndex = 6,
		onClick = function()
			closeAllModals()
			Net.get("TeleportHome"):FireServer()
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "IndexBtn",
		text = "INDEX",
		size = UDim2.fromOffset(98, 52),
		color = Palette.Colors.Water,
		textSize = 19,
		parent = leftStack,
		zIndex = 6,
		onClick = function()
			local wasOpen = IndexController.isOpen()
			closeAllModals()
			if not wasOpen then
				IndexController.toggle(true)
			end
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "QuestsBtn",
		text = "BOUNTY",
		size = UDim2.fromOffset(98, 52),
		color = Palette.Colors.Highlight,
		textSize = 18,
		parent = leftStack,
		zIndex = 6,
		onClick = function()
			local wasOpen = questModal.Visible
			closeAllModals()
			if not wasOpen then
				questModal.Visible = true
			end
		end,
	})

	-- BOTTOM BAR: Bag & Stall bar + STOCK HELD | CAST ROD | STOCK ALL
	local bottomWrap = Instance.new("Frame")
	bottomWrap.Name = "BottomBar"
	bottomWrap.Size = UDim2.fromOffset(428, 134)
	bottomWrap.Position = UDim2.new(0.5, 0, 1, -12)
	bottomWrap.AnchorPoint = Vector2.new(0.5, 1)
	bottomWrap.BackgroundTransparency = 1
	bottomWrap.Parent = hudGui

	local statusLbl = ChunkyUI.createLabel({
		name = "FishStatus",
		text = "",
		size = UDim2.new(1, 0, 0, 26),
		position = UDim2.new(0, 0, 0, 0),
		textColor = Palette.Colors.Highlight,
		textSize = 18,
		parent = bottomWrap,
		zIndex = 8,
		stroke = true,
	})
	statusLbl.Visible = false

	local bagBar = ChunkyUI.createPanel({
		name = "BagBar",
		size = UDim2.new(1, -24, 0, 30),
		position = UDim2.new(0.5, 0, 0, 30),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.PanelDark,
		parent = bottomWrap,
		zIndex = 5,
	})

	bagFill = Instance.new("Frame")
	bagFill.Size = UDim2.fromScale(0, 1)
	bagFill.BackgroundColor3 = Palette.Colors.Success
	bagFill.BorderSizePixel = 0
	bagFill.ZIndex = 6
	bagFill.Parent = bagBar
	ChunkyUI.addCorner(bagFill, Palette.UI.SmallCornerRadius)

	bagLabel = ChunkyUI.createLabel({
		name = "BagLabel",
		text = "BAG: 0 / 5  •  STALL: 0 / 20",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		parent = bagBar,
		zIndex = 7,
		stroke = true,
	})

	local btnRow = Instance.new("Frame")
	btnRow.Size = UDim2.new(1, 0, 0, 62)
	btnRow.Position = UDim2.new(0, 0, 1, -62)
	btnRow.BackgroundTransparency = 1
	btnRow.Parent = bottomWrap

	stockHeldBtn = ChunkyUI.createGlossyButton({
		name = "StockHeldBtn",
		text = "STOCK HELD",
		size = UDim2.fromOffset(122, 54),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.DockWood,
		textSize = 14,
		parent = btnRow,
		zIndex = 6,
		onClick = function()
			Net.get("StockHeld"):FireServer()
		end,
	})

	local castBtn = ChunkyUI.createGlossyButton({
		name = "CastBtn",
		text = "CAST ROD",
		size = UDim2.fromOffset(168, 62),
		position = UDim2.new(0.5, 0, 0.5, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		color = Palette.Colors.Water,
		textSize = 21,
		parent = btnRow,
		zIndex = 7,
	})

	ChunkyUI.createGlossyButton({
		name = "StockAllBtn",
		text = "STOCK ALL",
		size = UDim2.fromOffset(122, 54),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = btnRow,
		zIndex = 6,
		onClick = function()
			Net.get("StockAll"):FireServer()
		end,
	})

	FishingController.bindUI(castBtn, statusLbl)

	-- Top-Right Settings Gear button (SFX, Music, Screen Shake comfort settings)
	ChunkyUI.createGlossyButton({
		name = "SettingsBtn",
		text = "⚙",
		size = UDim2.fromOffset(46, 46),
		position = UDim2.new(1, -12, 0, 8),
		anchorPoint = Vector2.new(1, 0),
		color = Palette.Colors.PanelDark,
		textSize = 24,
		parent = hudGui,
		zIndex = 8,
		onClick = function()
			local wasOpen = settingsModal.Visible
			closeAllModals()
			settingsModal.Visible = not wasOpen
		end,
	})

	buildShopModal()
	buildQuestBountyModal()
	buildSettingsModal()
	buildOfflineModal()
	IndexController.mount(hudGui)
	QuestController.mount(hudGui)

	Net.get("OfflineReady").OnClientEvent:Connect(function(summary)
		if type(summary) ~= "table" or (summary.fishCount or 0) <= 0 then
			return
		end
		offlineInfoLabel.Text = string.format(
			"Your rods fished for %s (max %dh cap) and caught %d fish for your Bucket!",
			Format.duration(summary.cappedSeconds or 0),
			summary.capHours or 2,
			summary.fishCount or 0
		)
		offlineModal.Visible = true
	end)

	RunService.RenderStepped:Connect(function(dt)
		if math.abs(displayedMoney - targetMoney) > 0.5 then
			local step = (targetMoney - displayedMoney) * math.min(1, dt * 10)
			displayedMoney += step
			if math.abs(displayedMoney - targetMoney) < 1 then
				displayedMoney = targetMoney
			end
			moneyLabel.Text = Format.money(math.floor(displayedMoney + 0.5))
		else
			moneyLabel.Text = Format.money(targetMoney)
		end
	end)

	-- Wire all world ProximityPrompts (streaming-safe via DescendantAdded)
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			wirePrompt(desc)
		end
	end
	workspace.DescendantAdded:Connect(function(desc)
		if desc:IsA("ProximityPrompt") then
			wirePrompt(desc)
		end
	end)

	-- Auto-close physical Harbor Shop modal if player walks away from ShopStall
	task.spawn(function()
		while true do
			task.wait(0.4)
			if shopModal and shopModal.Visible then
				local char = Players.LocalPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local stall = workspace:FindFirstChild("ShopStall", true)
				local ref: BasePart? = nil
				if stall then
					if stall:IsA("BasePart") then
						ref = stall
					elseif stall:IsA("Model") then
						ref = stall.PrimaryPart or stall:FindFirstChildWhichIsA("BasePart", true)
					end
				end
				if hrp and ref and (hrp.Position - ref.Position).Magnitude > (HarborConfig.Interaction.harborShopRange + 4) then
					shopModal.Visible = false
				end
			end
		end
	end)

	State.onChanged(updateHud)
end

return HudController
