--!strict

-- Minimal 3-Layer Harbor HUD & On-Demand Side-Panel Menus (design.md §3, §4, §9, §10):
-- • Layer 10 (HarborHudGui, DeviceSafeInsets):
--     Top: compact Money pill (10Hz throttled), Pearls pill (shown once unlocked), Day/Night chip, and ONE [☰ MENU] button
--     Bottom: compact Bag Bar (pulses once when >=80% full; tap opens Bag) + collapsible Next Goal line (glows once when affordable)
--     Top-left stays 100% clear for Roblox CoreUI; lower-right holds the single Context Action button (ContextActionController)
-- • Layer 25 (HarborMenusGui, DeviceSafeInsets):
--     Right-side slide-in panels for Bag, Fish Index, Quests/Bounty/Demand, Settings, Fusion, and Physical Harbor Shop!
-- • Locked-In User Rules:
--     NO remote Shop button in Menu dock — only "🧭 Shop Path" ("Where's the Shop?") which shows a glowing 3D arrow (NO teleport!).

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
local NetsConfig = require(Shared.Config.Nets)
local BoatsConfig = require(Shared.Config.Boats)
local BaitConfig = require(Shared.Config.Bait)
local MonetizationConfig = require(Shared.Config.Monetization)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local QuestConfig = require(Shared.Config.Quest)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local BagController = require(script.Parent.BagController)
local IndexController = require(script.Parent.IndexController)
local FusionController = require(script.Parent.FusionController)
local QuestController = require(script.Parent.QuestController)
local EffectsController = require(script.Parent.EffectsController)

local HudController = {}

local hudGui: ScreenGui
local menusGui: ScreenGui
local hudRoot: Frame

local moneyLabel: TextLabel
local pearlsPill: Frame
local pearlsLabel: TextLabel
local tideChipBtn: TextButton
local menuBtn: TextButton
local menuBadge: TextLabel
local menuDock: Frame
local dockIndexBadge: TextLabel

local bagBarBtn: TextButton
local bagFill: Frame
local bagLabel: TextLabel
local bagScale: UIScale
local nextGoalBtn: TextButton
local goalCollapsed = false
local lastBagWarnFull = false
local lastGoalAffordable = false

-- Right-side Shop Panel (physical Harbor Shop ONLY!)
local shopPanel: SidePanel.SidePanelHandle
local shopScroll: ScrollingFrame
local shopConfirmBox: Frame
local shopConfirmLabel: TextLabel
local activeShopTab = "Rods"
local pendingShopBuy: { category: string, itemId: string }? = nil

-- Right-side Quests/Bounty/In-Demand Panel
local questsPanel: SidePanel.SidePanelHandle
local questDetailLabel: TextLabel
local bountyDetailLabel: TextLabel
local demandDetailLabel: TextLabel

-- Right-side Settings Panel
local settingsPanel: SidePanel.SidePanelHandle
local sfxToggleBtn: TextButton
local musicToggleBtn: TextButton
local shakeToggleBtn: TextButton

-- Big Offline Reward Overlay (DisplayOrder = 35)
local offlineGui: ScreenGui
local offlineModal: Frame
local offlineInfoLabel: TextLabel

-- 10Hz throttled money counter (design.md §10)
local displayedMoney = 0
local targetMoney = 0
local moneyAccum = 0

local function countDiscoveredFish(state: any): number
	local n = 0
	if type(state.index) == "table" then
		for _, e in pairs(state.index) do
			if type(e) == "table" and (e.caught or 0) > 0 then
				n += 1
			end
		end
	end
	return n
end

local function isNextGoalAffordable(state: any): boolean
	local m = tonumber(state.money) or 0
	local p = tonumber(state.pearls) or 0
	if state.bag == "PocketBucket" then
		return m >= BagsConfig.ById.CanvasSack.price
	end
	if (tonumber(state.autoRods) or 0) < 1 then
		return m >= HarborConfig.AutoRod.spotPrices[1]
	end
	if not (state.boats and state.boats.Rowboat) then
		local rb = BoatsConfig.ById.Rowboat
		return m >= rb.price and p >= rb.pearlCost
	end
	if not (state.boats and state.boats.Motorboat) then
		local mb = BoatsConfig.ById.Motorboat
		return m >= mb.price and p >= mb.pearlCost
	end
	if not (state.boats and state.boats.Trawler) then
		local tr = BoatsConfig.ById.Trawler
		return m >= tr.price and p >= tr.pearlCost and countDiscoveredFish(state) >= tr.indexRequired
	end
	return false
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
		size = UDim2.new(1, -6, 0, 74),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.NeutralWhite,
		parent = parent,
		zIndex = 27,
	})
	row.LayoutOrder = layoutOrder

	local tLbl = ChunkyUI.createLabel({
		name = "Title",
		text = title,
		size = UDim2.new(1, -134, 0, 26),
		position = UDim2.new(0, 10, 0, 8),
		textColor = Palette.Colors.OutlineDark,
		textSize = 16,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local sLbl = ChunkyUI.createLabel({
		name = "Sub",
		text = subtitle,
		size = UDim2.new(1, -134, 0, 32),
		position = UDim2.new(0, 10, 0, 35),
		textColor = Palette.Colors.PanelDark,
		textSize = 12,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	sLbl.TextWrapped = true

	ChunkyUI.createGlossyButton({
		name = "Action",
		text = buttonText,
		size = UDim2.fromOffset(116, 48),
		position = UDim2.new(1, -8, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = buttonColor,
		textSize = 14,
		parent = row,
		zIndex = 28,
		onClick = onClick,
	})
end

local function requestShopBuy(category: string, itemId: string, label: string, price: number)
	-- Confirm step ONLY for expensive purchases (>= $2,000, design.md §9)
	if price >= 2000 then
		pendingShopBuy = { category = category, itemId = itemId }
		shopConfirmLabel.Text = string.format("Buy %s for %s?", label, Format.money(price))
		shopConfirmBox.Visible = true
	else
		Net.get("BuyItem"):FireServer(category, itemId)
	end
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
			local sub = string.format("Luck x%.2f • %s", rod.luck, rod.description)

			if equipped then
				createShopRow(shopScroll, order, rod.displayName, sub, "EQUIPPED", Palette.Colors.PanelDark, nil)
			elseif owned then
				createShopRow(shopScroll, order, rod.displayName, sub, "EQUIP", Palette.Colors.Water, function()
					Net.get("EquipRod"):FireServer(rod.id)
				end)
			elseif (rod :: any).indexRewardOnly then
				local idx = countDiscoveredFish(state)
				createShopRow(
					shopScroll,
					order,
					"★ " .. rod.displayName,
					string.format("Exclusive reward! Needs %d/20 Index fish.", idx),
					"20 INDEX",
					Color3.fromRGB(148, 72, 232),
					nil
				)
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
						requestShopBuy("Rod", rod.id, rod.displayName, rod.price)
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
			local sub = string.format("Capacity: %d fish • %s", bag.capacity, bag.description)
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
						requestShopBuy("Bag", bag.id, bag.displayName, bag.price)
					end
				)
			end
		end
	elseif activeShopTab == "Boats" then
		local pearls = tonumber(state.pearls) or 0
		local idxCount = countDiscoveredFish(state)
		for _, boat in ipairs(BoatsConfig.List) do
			order += 1
			local owned = state.boats and state.boats[boat.id]
			local equipped = state.equippedBoat == boat.id

			-- Show exact missing requirements on locked boats (design.md §9!)
			local missing = {}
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
			local sub = if owned or canAfford then boat.description else table.concat(missing, " • ")

			if equipped then
				createShopRow(shopScroll, order, boat.displayName, boat.description, "DOCKED", Palette.Colors.PanelDark, nil)
			elseif owned then
				createShopRow(shopScroll, order, boat.displayName, boat.description, "EQUIP", Palette.Colors.Water, function()
					Net.get("EquipBoat"):FireServer(boat.id)
				end)
			else
				local btnTxt = Format.money(boat.price) .. (if boat.pearlCost > 0 then ("\n+" .. tostring(boat.pearlCost) .. "🦪") else "")
				createShopRow(
					shopScroll,
					order,
					boat.displayName,
					sub,
					btnTxt,
					if canAfford then Palette.Colors.Success else Palette.Colors.NeutralLight,
					function()
						requestShopBuy("Boat", boat.id, boat.displayName, boat.price)
					end
				)
			end
		end
	elseif activeShopTab == "Bait" then
		local ownedBait = state.bait or {}
		for _, bait in ipairs(BaitConfig.List) do
			order += 1
			local qty = tonumber(ownedBait[bait.id]) or 0
			local isEq = state.equippedBait == bait.id
			local title = string.format("%s [x%d]%s", bait.displayName, qty, if isEq then " ★" else "")
			local canAfford = money >= bait.packPrice
			createShopRow(
				shopScroll,
				order,
				title,
				bait.description,
				Format.money(bait.packPrice),
				if canAfford then Palette.Colors.Highlight else Palette.Colors.NeutralLight,
				function()
					requestShopBuy("Bait", bait.id, bait.displayName, bait.packPrice)
				end
			)
		end
	elseif activeShopTab == "Nets" then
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
						requestShopBuy("Net", netInfo.id, netInfo.displayName, netInfo.price)
					end
				)
			end
		end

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
				string.format("Raise max offline fishing cap to %dh!", nextCap.hours),
				Format.money(nextCap.price),
				if money >= nextCap.price then Palette.Colors.Water else Palette.Colors.NeutralLight,
				function()
					requestShopBuy("OfflineCap", tostring(nextCap.hours), "Offline Cap " .. nextCap.label, nextCap.price)
				end
			)
		else
			createShopRow(shopScroll, order, "Offline Cap (MAX 4h)", "Your offline cap is maxed out!", "MAXED", Palette.Colors.PanelDark, nil)
		end
	elseif activeShopTab == "VIP" then
		local cdRem = math.max(0, MonetizationConfig.CallVipCooldownSeconds - (os.time() - (tonumber(state.lastVipCall) or 0)))
		local cdTxt = if cdRem > 0 then string.format(" (Cooldown: %ds)", cdRem) else ""

		-- 1. High-Premium In-Game Cash option for calling a VIP Buyer ($1,500)
		order += 1
		local vipPrice = MonetizationConfig.CallVipCashPrice
		local canVipCash = money >= vipPrice and cdRem == 0
		createShopRow(
			shopScroll,
			order,
			"⭐ Call VIP Buyer (Cash)",
			"Guaranteed VIP (+25% tip on best stocked fish!)" .. cdTxt,
			if cdRem > 0 then (tostring(cdRem) .. "s") else Format.money(vipPrice),
			if canVipCash then Palette.Colors.Highlight else Palette.Colors.NeutralLight,
			function()
				Net.get("CallVipCash"):FireServer()
			end
		)

		-- 2. Robux Dev Product option (identical +25% best-fish VIP, ProcessReceipt validated!)
		order += 1
		createShopRow(
			shopScroll,
			order,
			"⭐ Call VIP Buyer (Robux)",
			"Summon 1 guaranteed VIP (+25% best-fish tip, shared cooldown)" .. cdTxt,
			if cdRem > 0 then (tostring(cdRem) .. "s") else "ROBUX",
			if cdRem == 0 then Palette.Colors.Success else Palette.Colors.NeutralLight,
			function()
				Net.get("RequestCallVipRobux"):FireServer()
			end
		)

		-- 3. Robux Game Pass: Extra Counter Slot (adds 4th non-overlapping customer spot!)
		order += 1
		local ownsPass = state.hasExtraCounterSlot == true
		createShopRow(
			shopScroll,
			order,
			"👥 Extra Counter Slot",
			"Adds a 4th non-overlapping customer spot at your Market Stall!",
			if ownsPass then "OWNED" else "GAME PASS",
			if ownsPass then Palette.Colors.PanelDark else Palette.Colors.Water,
			if ownsPass then nil else function()
				Net.get("RequestExtraCounterPass"):FireServer()
			end
		)
	end
end

local function buildShopSidePanel()
	shopPanel = SidePanel.create({
		menuId = "Shop",
		title = "HARBOR SHOP",
		headerColor = Palette.Colors.DockWood,
		parent = menusGui,
		widthScale = 0.48,
		maxWidth = 540,
	})

	-- LEFT-SIDE Vertical Category Tab Rail inside Harbor Shop!
	local tabCol = Instance.new("Frame")
	tabCol.Name = "LeftShopTabs"
	tabCol.Size = UDim2.new(0, 86, 1, 0)
	tabCol.Position = UDim2.new(0, 0, 0, 0)
	tabCol.BackgroundTransparency = 1
	tabCol.ZIndex = 26
	tabCol.Parent = shopPanel.body

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Vertical
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = tabCol

	local tabs = {
		{ id = "Rods", label = "Rods", color = Palette.Colors.Water },
		{ id = "Bags", label = "Bags", color = Palette.Colors.DockWood },
		{ id = "Boats", label = "Boats", color = Palette.Colors.Success },
		{ id = "Bait", label = "Bait", color = Color3.fromRGB(238, 118, 168) },
		{ id = "Nets", label = "Nets", color = Palette.Colors.Highlight },
		{ id = "VIP", label = "⭐ VIP", color = Color3.fromRGB(168, 86, 255) },
	}
	for _, tab in ipairs(tabs) do
		ChunkyUI.createGlossyButton({
			name = "Tab_" .. tab.id,
			text = tab.label,
			size = UDim2.new(1, 0, 0, 44),
			color = tab.color,
			textSize = 13,
			parent = tabCol,
			zIndex = 27,
			onClick = function()
				activeShopTab = tab.id
				shopConfirmBox.Visible = false
				rebuildShopItems()
			end,
		})
	end

	shopScroll = Instance.new("ScrollingFrame")
	shopScroll.Size = UDim2.new(1, -94, 1, 0)
	shopScroll.Position = UDim2.new(0, 94, 0, 0)
	shopScroll.BackgroundTransparency = 1
	shopScroll.BorderSizePixel = 0
	shopScroll.ScrollBarThickness = 5
	shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	shopScroll.ZIndex = 26
	shopScroll.Parent = shopPanel.body

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = shopScroll

	-- Expensive-purchase Confirm overlay (>= $2,000)
	shopConfirmBox = ChunkyUI.createPanel({
		name = "ShopConfirmOverlay",
		size = UDim2.new(1, -12, 0, 164),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Color3.fromRGB(255, 248, 232),
		parent = shopPanel.body,
		zIndex = 32,
	})
	shopConfirmBox.Visible = false

	shopConfirmLabel = ChunkyUI.createLabel({
		name = "ConfirmText",
		text = "Confirm purchase?",
		size = UDim2.new(1, -20, 0, 74),
		position = UDim2.new(0, 10, 0, 16),
		textColor = Palette.Colors.OutlineDark,
		textSize = 18,
		parent = shopConfirmBox,
		zIndex = 33,
	})

	ChunkyUI.createGlossyButton({
		name = "CancelBtn",
		text = "CANCEL",
		size = UDim2.fromOffset(112, 48),
		position = UDim2.new(0, 14, 1, -14),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.PanelDark,
		textSize = 16,
		parent = shopConfirmBox,
		zIndex = 33,
		onClick = function()
			shopConfirmBox.Visible = false
			pendingShopBuy = nil
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "ConfirmBtn",
		text = "BUY NOW",
		size = UDim2.new(1, -146, 0, 48),
		position = UDim2.new(1, -14, 1, -14),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = shopConfirmBox,
		zIndex = 33,
		onClick = function()
			if pendingShopBuy then
				Net.get("BuyItem"):FireServer(pendingShopBuy.category, pendingShopBuy.itemId)
			end
			shopConfirmBox.Visible = false
			pendingShopBuy = nil
		end,
	})

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Shop" then
			shopConfirmBox.Visible = false
			rebuildShopItems()
		end
	end)
end

local function buildQuestsSidePanel()
	questsPanel = SidePanel.create({
		menuId = "Quests",
		title = "QUESTS & MARKET",
		headerColor = Palette.Colors.Highlight,
		parent = menusGui,
	})

	local function makeCard(name: string, y: number, h: number, accent: Color3): TextLabel
		local card = ChunkyUI.createPanel({
			name = name,
			size = UDim2.new(1, 0, 0, h),
			position = UDim2.new(0, 0, 0, y),
			bgColor = Palette.Colors.NeutralWhite,
			parent = questsPanel.body,
			zIndex = 27,
		})
		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(0, 8, 1, -12)
		bar.Position = UDim2.new(0, 6, 0, 6)
		bar.BackgroundColor3 = accent
		bar.BorderSizePixel = 0
		bar.ZIndex = 28
		bar.Parent = card
		ChunkyUI.addCorner(bar, UDim.new(0, 4))

		local lbl = ChunkyUI.createLabel({
			name = "Text",
			text = "",
			size = UDim2.new(1, -28, 1, -12),
			position = UDim2.new(0, 20, 0, 6),
			textColor = Palette.Colors.OutlineDark,
			textSize = 15,
			xAlign = Enum.TextXAlignment.Left,
			parent = card,
			zIndex = 28,
		})
		lbl.TextWrapped = true
		return lbl
	end

	questDetailLabel = makeCard("QuestCard", 0, 104, Palette.Colors.Highlight)
	bountyDetailLabel = makeCard("BountyCard", 114, 114, Color3.fromRGB(168, 86, 255))
	demandDetailLabel = makeCard("DemandCard", 238, 92, Palette.Colors.DangerAlert)
end

local function buildSettingsSidePanel()
	settingsPanel = SidePanel.create({
		menuId = "Settings",
		title = "SETTINGS",
		headerColor = Palette.Colors.PanelDark,
		parent = menusGui,
		widthScale = 0.36,
		maxWidth = 380,
	})

	sfxToggleBtn = ChunkyUI.createGlossyButton({
		name = "SfxToggle",
		text = "SOUND EFFECTS: ON",
		size = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 0, 4),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = settingsPanel.body,
		zIndex = 27,
		onClick = function()
			local s = State.get().settings or { sfx = true }
			Net.get("UpdateSettings"):FireServer({ sfx = not (s.sfx ~= false) })
		end,
	})

	musicToggleBtn = ChunkyUI.createGlossyButton({
		name = "MusicToggle",
		text = "MUSIC: ON",
		size = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 0, 66),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = settingsPanel.body,
		zIndex = 27,
		onClick = function()
			local s = State.get().settings or { music = true }
			Net.get("UpdateSettings"):FireServer({ music = not (s.music ~= false) })
		end,
	})

	shakeToggleBtn = ChunkyUI.createGlossyButton({
		name = "ShakeToggle",
		text = "SCREEN SHAKE: ON",
		size = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 0, 128),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = settingsPanel.body,
		zIndex = 27,
		onClick = function()
			local s = State.get().settings or { shake = true }
			Net.get("UpdateSettings"):FireServer({ shake = not (s.shake ~= false) })
		end,
	})

	-- Re-openable one-time tutorial hints (design.md §6!)
	ChunkyUI.createGlossyButton({
		name = "ResetTutorialsBtn",
		text = "REPLAY TUTORIAL HINTS",
		size = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 0, 198),
		color = Palette.Colors.Water,
		textSize = 15,
		parent = settingsPanel.body,
		zIndex = 27,
		onClick = function()
			Net.get("ResetHints"):FireServer()
			ToastQueue.push({
				text = "Tutorial hints re-enabled!",
				color = Palette.Colors.Water,
				duration = 2.2,
			})
		end,
	})
end

local function buildOfflineOverlay()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	offlineGui = Instance.new("ScreenGui")
	offlineGui.Name = "HarborOfflineGui"
	offlineGui.ResetOnSpawn = false
	offlineGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	offlineGui.DisplayOrder = 35
	offlineGui.Parent = playerGui

	offlineModal = ChunkyUI.createPanel({
		name = "OfflineModal",
		size = UDim2.fromOffset(350, 215),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = offlineGui,
		zIndex = 36,
	})
	offlineModal.Visible = false

	ChunkyUI.createLabel({
		name = "Title",
		text = "WHILE YOU WERE AWAY!",
		size = UDim2.new(1, -20, 0, 34),
		position = UDim2.new(0, 10, 0, 14),
		textColor = Palette.Colors.Highlight,
		textSize = 22,
		font = Palette.Fonts.Banner,
		parent = offlineModal,
		zIndex = 37,
		stroke = true,
	})

	offlineInfoLabel = ChunkyUI.createLabel({
		name = "Info",
		text = "",
		size = UDim2.new(1, -28, 0, 76),
		position = UDim2.new(0, 14, 0, 56),
		textColor = Palette.Colors.OutlineDark,
		textSize = 16,
		parent = offlineModal,
		zIndex = 37,
	})

	ChunkyUI.createGlossyButton({
		name = "ClaimBtn",
		text = "PUT IN BUCKET!",
		size = UDim2.fromOffset(210, 50),
		position = UDim2.new(0.5, 0, 1, -16),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.Water,
		textSize = 19,
		parent = offlineModal,
		zIndex = 37,
		onClick = function()
			offlineModal.Visible = false
			Net.get("ClaimOffline"):FireServer()
		end,
	})
end

local function updateDemandDisplays()
	local fid = tostring(workspace:GetAttribute("InDemandFishId") or "")
	local fInfo = FishConfig.ById[fid]
	if fInfo then
		if demandDetailLabel then
			demandDetailLabel.Text = string.format(
				"🔥 HOT MARKET DEMAND (+50%%):\n%s (%s)\nStock at your Market Stall for +50%% value!",
				fInfo.displayName,
				fInfo.rarity
			)
		end
		local board = workspace:FindFirstChild("MarketDemandBoard", true)
		if board then
			for _, desc in ipairs(board:GetDescendants()) do
				if desc.Name == "DemandBoardText" and desc:IsA("TextLabel") then
					desc.Text = string.format("MARKET DEMAND (+50%%)\n%s", string.upper(fInfo.displayName))
				end
			end
		end
	end
end

local function updateHud(state: any)
	targetMoney = tonumber(state.money) or 0

	local pearls = tonumber(state.pearls) or 0
	local showPearls = pearls > 0 or (tonumber(state.autoRods) or 0) >= 1 or (state.boats and state.boats.Rowboat == true)
	if pearlsPill then
		pearlsPill.Visible = showPearls
		pearlsLabel.Text = "🦪 " .. tostring(pearls)
	end

	-- Bag Bar + one-shot pulse when >= 80% full (design.md §6!)
	local bagCount = tonumber(state.bagCount) or 0
	local bagCap = math.max(1, tonumber(state.bagCapacity) or 5)
	local fillRatio = math.clamp(bagCount / bagCap, 0, 1)
	bagFill.Size = UDim2.fromScale(fillRatio, 1)
	bagFill.BackgroundColor3 = if bagCount >= bagCap then Palette.Colors.DangerAlert else Palette.Colors.Success
	bagLabel.Text = string.format("BAG %d / %d", bagCount, bagCap)

	local nearlyFull = (fillRatio >= 0.8)
	if nearlyFull and not lastBagWarnFull then
		bagScale.Scale = 1.12
		TweenService:Create(bagScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end
	lastBagWarnFull = nearlyFull

	-- Collapsible Next Goal line + one-shot highlight glow when affordable
	local goalText = tostring(state.nextGoal or "Next: Canvas Sack ($120)")
	local affordNow = isNextGoalAffordable(state)
	if nextGoalBtn then
		if goalCollapsed then
			nextGoalBtn.Text = "🎯 Goal"
			nextGoalBtn.Size = UDim2.fromOffset(88, 36)
		else
			nextGoalBtn.Text = goalText
			nextGoalBtn.Size = UDim2.fromOffset(252, 36)
		end
		nextGoalBtn.BackgroundColor3 = if affordNow then Palette.Colors.Success else Palette.Colors.PanelDark
		if affordNow and not lastGoalAffordable then
			ToastQueue.push({
				text = "★ Upgrade ready! " .. goalText,
				color = Palette.Colors.Success,
				duration = 2.6,
				mergeKey = "GoalReady",
			})
		end
	end
	lastGoalAffordable = affordNow

	-- Unified Menu Badge (Index claimables OR full bucket indicator)
	local claimable = IndexController.getClaimableCount(state)
	local bucketFull = (tonumber(state.bucketCount) or 0) >= math.max(1, tonumber(state.bucketCapacity) or 10)
	if menuBadge then
		menuBadge.Visible = (claimable > 0) or bucketFull
		menuBadge.Text = if claimable > 0 then tostring(claimable) .. "!" else "•"
	end
	if dockIndexBadge then
		dockIndexBadge.Visible = claimable > 0
		dockIndexBadge.Text = tostring(claimable) .. "!"
	end

	-- Sync comfort settings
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

	-- Quests & Bounty side panel text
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
		questDetailLabel.Text = "GUIDED QUEST:\nStarter harbor complete! Upgrade Auto Rods, unlock Boats & chase Night Glow Fish!"
	end

	if state.bounty and FishConfig.ById[state.bounty.fishId] then
		local f = FishConfig.ById[state.bounty.fishId]
		bountyDetailLabel.Text = string.format(
			"RARE FISH BOUNTY:\nCatch %s (%s)\nReward: %s + 1 Pearl",
			f.displayName,
			f.rarity,
			Format.money(state.bounty.reward or 150)
		)
	else
		bountyDetailLabel.Text = "RARE FISH BOUNTY:\nLoading active bounty..."
	end

	if UIState.isMenuOpen("Shop") then
		rebuildShopItems()
	end
end

function HudController.openShop()
	UIState.openMenu("Shop")
end

local function wirePrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_HarborWired") then
		return
	end
	prompt:SetAttribute("_HarborWired", true)

	if prompt.Name == "OpenShopPrompt" then
		prompt.Triggered:Connect(function()
			UIState.openMenu("Shop")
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

	-- LAYER 10: Always-On Minimal HUD (DeviceSafeInsets)
	hudGui = Instance.new("ScreenGui")
	hudGui.Name = "HarborHudGui"
	hudGui.ResetOnSpawn = false
	hudGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	hudGui.DisplayOrder = 10
	hudGui.Parent = playerGui

	hudRoot = Instance.new("Frame")
	hudRoot.Name = "HudRoot"
	hudRoot.Size = UDim2.fromScale(1, 1)
	hudRoot.BackgroundTransparency = 1
	hudRoot.Parent = hudGui

	-- TOP BAR: Centered compact Money + Pearls + Day/Night chip (top-left stays 100% clear for Roblox CoreUI!)
	local topRow = Instance.new("Frame")
	topRow.Name = "TopBar"
	topRow.Size = UDim2.fromOffset(360, 46)
	topRow.Position = UDim2.new(0.5, 0, 0, 8)
	topRow.AnchorPoint = Vector2.new(0.5, 0)
	topRow.BackgroundTransparency = 1
	topRow.Parent = hudRoot

	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 8)
	topLayout.Parent = topRow

	local moneyPill = ChunkyUI.createPanel({
		name = "MoneyPill",
		size = UDim2.fromOffset(146, 44),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.Highlight,
		parent = topRow,
		zIndex = 10,
	})
	moneyPill.LayoutOrder = 1

	moneyLabel = ChunkyUI.createLabel({
		name = "MoneyText",
		text = "$0",
		size = UDim2.new(1, -12, 1, 0),
		position = UDim2.new(0, 6, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 22,
		font = Palette.Fonts.Banner,
		parent = moneyPill,
		zIndex = 11,
		stroke = true,
	})

	pearlsPill = ChunkyUI.createPanel({
		name = "PearlsPill",
		size = UDim2.fromOffset(92, 44),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Color3.fromRGB(168, 92, 248),
		parent = topRow,
		zIndex = 10,
	})
	pearlsPill.LayoutOrder = 2
	pearlsPill.Visible = false

	pearlsLabel = ChunkyUI.createLabel({
		name = "PearlsText",
		text = "🦪 0",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 19,
		font = Palette.Fonts.Banner,
		parent = pearlsPill,
		zIndex = 11,
		stroke = true,
	})

	tideChipBtn = ChunkyUI.createGlossyButton({
		name = "TideChip",
		text = "☀ 7:00",
		size = UDim2.fromOffset(88, 44),
		color = Palette.Colors.Water,
		textSize = 14,
		parent = topRow,
		zIndex = 10,
		onClick = function()
			local isNight = workspace:GetAttribute("IsNightTide") == true
			ToastQueue.push({
				text = if isNight then "🌙 Night Tide! 3 Glow Fish active & Nets haul 1.5x faster!" else "☀ Sunny Day — Night Tide brings 3 Glow Fish + 1.5x faster Nets!",
				color = if isNight then Color3.fromRGB(84, 62, 196) else Palette.Colors.Water,
				duration = 2.6,
				mergeKey = "TideTip",
			})
		end,
	})
	tideChipBtn.LayoutOrder = 3

	-- LEFT-SIDE Touch [☰ MENU] Button & Dock (clear of top-left Roblox CoreUI & hidden in PC mode!)
	menuBtn = ChunkyUI.createGlossyButton({
		name = "MenuBtn",
		text = "☰ MENU",
		size = UDim2.fromOffset(98, 48),
		position = UDim2.new(0, 12, 0.5, -148),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.PanelDark,
		textSize = 16,
		parent = hudRoot,
		zIndex = 12,
		onClick = function()
			UIState.toggleMenuDock()
		end,
	})

	menuBadge = ChunkyUI.createLabel({
		name = "MenuBadge",
		text = "1!",
		size = UDim2.fromOffset(24, 22),
		position = UDim2.new(1, -6, 0, -6),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 13,
		parent = menuBtn,
		zIndex = 14,
		stroke = true,
	})
	menuBadge.BackgroundTransparency = 0
	menuBadge.BackgroundColor3 = Palette.Colors.DangerAlert
	menuBadge.Visible = false
	ChunkyUI.addCorner(menuBadge, UDim.new(1, 0))
	ChunkyUI.addStroke(menuBadge, 2, Palette.Colors.OutlineDark)

	-- Left-Side Menu Icon Dock (slides open beside [☰ MENU]; NO remote Shop button & NO teleport to Shop!)
	menuDock = ChunkyUI.createPanel({
		name = "MenuDock",
		size = UDim2.fromOffset(176, 344),
		position = UDim2.new(0, 12, 0.5, 42),
		anchorPoint = Vector2.new(0, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = hudRoot,
		zIndex = 14,
	})
	menuDock.Visible = false

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.Padding = UDim.new(0, 6)
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockLayout.Parent = menuDock
	local dockPad = Instance.new("UIPadding")
	dockPad.PaddingTop = UDim.new(0, 8)
	dockPad.PaddingBottom = UDim.new(0, 8)
	dockPad.Parent = menuDock

	local function addDockBtn(name: string, label: string, color: Color3, onClick: () -> ()): TextButton
		return ChunkyUI.createGlossyButton({
			name = name,
			text = label,
			size = UDim2.new(1, -16, 0, 48),
			color = color,
			textSize = 15,
			parent = menuDock,
			zIndex = 15,
			onClick = function()
				UIState.toggleMenuDock(false)
				onClick()
			end,
		})
	end

	addDockBtn("DockMyPlot", "🏠 My Plot", Palette.Colors.Success, function()
		Net.get("TeleportHome"):FireServer()
	end)
	addDockBtn("DockShopPath", "🧭 Where's Shop?", Color3.fromRGB(64, 178, 96), function()
		-- Strictly shows glowing 3D path/arrow to physical Harbor Shop — NEVER teleports!
		QuestController.showShopGuide()
	end)
	addDockBtn("DockBag", "🎒 Bag", Palette.Colors.DockWood, function()
		UIState.openMenu("Bag")
	end)
	local idxDockBtn = addDockBtn("DockIndex", "📖 Index", Palette.Colors.Water, function()
		UIState.openMenu("Index")
	end)
	dockIndexBadge = ChunkyUI.createLabel({
		name = "IdxBadge",
		text = "1!",
		size = UDim2.fromOffset(24, 22),
		position = UDim2.new(1, -6, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 12,
		parent = idxDockBtn,
		zIndex = 16,
		stroke = true,
	})
	dockIndexBadge.BackgroundTransparency = 0
	dockIndexBadge.BackgroundColor3 = Palette.Colors.DangerAlert
	dockIndexBadge.Visible = false
	ChunkyUI.addCorner(dockIndexBadge, UDim.new(1, 0))

	addDockBtn("DockQuests", "⭐ Quests", Palette.Colors.Highlight, function()
		UIState.openMenu("Quests")
	end)
	addDockBtn("DockSettings", "⚙ Settings", Palette.Colors.PanelDark, function()
		UIState.openMenu("Settings")
	end)

	-- BOTTOM ROW: Compact Bag Bar (lower-left) + Collapsible Next Goal line (bottom-center/right)
	bagBarBtn = Instance.new("TextButton")
	bagBarBtn.Name = "BagBarBtn"
	bagBarBtn.Size = UDim2.fromOffset(172, 36)
	bagBarBtn.Position = UDim2.new(0, 14, 1, -14)
	bagBarBtn.AnchorPoint = Vector2.new(0, 1)
	bagBarBtn.BackgroundColor3 = Palette.Colors.PanelDark
	bagBarBtn.BorderSizePixel = 0
	bagBarBtn.Text = ""
	bagBarBtn.AutoButtonColor = true
	bagBarBtn.ZIndex = 10
	bagBarBtn.Parent = hudRoot
	ChunkyUI.addCorner(bagBarBtn, Palette.UI.SmallCornerRadius)
	ChunkyUI.addStroke(bagBarBtn, 3, Palette.Colors.OutlineDark)

	bagScale = Instance.new("UIScale")
	bagScale.Scale = 1
	bagScale.Parent = bagBarBtn

	bagFill = Instance.new("Frame")
	bagFill.Size = UDim2.fromScale(0, 1)
	bagFill.BackgroundColor3 = Palette.Colors.Success
	bagFill.BorderSizePixel = 0
	bagFill.ZIndex = 11
	bagFill.Parent = bagBarBtn
	ChunkyUI.addCorner(bagFill, Palette.UI.SmallCornerRadius)

	bagLabel = ChunkyUI.createLabel({
		name = "BagLabel",
		text = "BAG 0 / 5",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		parent = bagBarBtn,
		zIndex = 12,
		stroke = true,
	})
	bagBarBtn.MouseButton1Click:Connect(function()
		UIState.openMenu("Bag")
	end)

	nextGoalBtn = ChunkyUI.createGlossyButton({
		name = "NextGoalChip",
		text = "Next: Canvas Sack ($120)",
		size = UDim2.fromOffset(252, 36),
		position = UDim2.new(0, 196, 1, -14),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.PanelDark,
		textSize = 13,
		parent = hudRoot,
		zIndex = 10,
		onClick = function()
			goalCollapsed = not goalCollapsed
			updateHud(State.get())
		end,
	})

	-- LAYER 25: Shared Right-Side Slide-In Menus ScreenGui (DeviceSafeInsets)
	menusGui = Instance.new("ScreenGui")
	menusGui.Name = "HarborMenusGui"
	menusGui.ResetOnSpawn = false
	menusGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	menusGui.DisplayOrder = 25
	menusGui.Parent = playerGui

	buildShopSidePanel()
	buildQuestsSidePanel()
	buildSettingsSidePanel()
	buildOfflineOverlay()
	BagController.mount(menusGui)
	IndexController.mount(menusGui)
	FusionController.mount(menusGui)
	QuestController.mount(hudGui)

	-- Sync HUD layout cleanly between PC Keyboard-First Mode and Touch Mode!
	local function applyInputLayout()
		local snap = UIState.get()
		local isPC = InputMode.isPC()
		hudRoot.Visible = not snap.hudDimmed
		menuBtn.Visible = (not isPC) and not snap.hudDimmed
		menuDock.Visible = (not isPC) and snap.menuDockOpen and not snap.hudDimmed
		bagBarBtn.Visible = (not isPC) and not snap.hudDimmed
		if isPC then
			-- On PC, Next Goal sits cleanly top-right so bottom-center belongs to the PC Keyboard Strip
			nextGoalBtn.Position = UDim2.new(1, -12, 0, 12)
			nextGoalBtn.AnchorPoint = Vector2.new(1, 0)
		else
			nextGoalBtn.Position = UDim2.new(0, 196, 1, -14)
			nextGoalBtn.AnchorPoint = Vector2.new(0, 1)
		end
	end

	UIState.onChanged(applyInputLayout)
	InputMode.onChanged(applyInputLayout)
	applyInputLayout()

	-- Offline reward popup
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

	-- 10Hz throttled money count-up (design.md §10 performance rule!)
	RunService.Heartbeat:Connect(function(dt)
		moneyAccum += dt
		if moneyAccum < 0.1 then
			return
		end
		moneyAccum = 0
		if math.abs(displayedMoney - targetMoney) > 0.5 then
			local step = (targetMoney - displayedMoney) * 0.45
			displayedMoney += step
			if math.abs(displayedMoney - targetMoney) < 1 then
				displayedMoney = targetMoney
			end
			moneyLabel.Text = Format.money(math.floor(displayedMoney + 0.5))
		else
			moneyLabel.Text = Format.money(targetMoney)
		end
	end)

	-- Wire world ProximityPrompts
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			wirePrompt(desc)
		end
	end
	workspace.DescendantAdded:Connect(function(desc)
		if desc:IsA("ProximityPrompt") then
			wirePrompt(desc)
		elseif desc.Name == "DemandBoardText" and desc:IsA("TextLabel") then
			updateDemandDisplays()
		end
	end)

	-- Auto-close physical Shop panel if player walks away from ShopStall
	task.spawn(function()
		while true do
			task.wait(0.4)
			if UIState.isMenuOpen("Shop") then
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
					UIState.closeMenu()
				end
			end
		end
	end)

	-- Sync In-Demand Fish + Day/Night Tide pill
	updateDemandDisplays()
	workspace:GetAttributeChangedSignal("InDemandFishId"):Connect(updateDemandDisplays)

	local function updateTideChip()
		if not tideChipBtn then
			return
		end
		local isNight = workspace:GetAttribute("IsNightTide") == true
		local rem = math.max(0, tonumber(workspace:GetAttribute("NightTideRemaining")) or 0)
		local clockStr = string.format("%d:%02d", math.floor(rem / 60), rem % 60)
		if isNight then
			tideChipBtn.BackgroundColor3 = Color3.fromRGB(84, 62, 196)
			tideChipBtn.Text = "🌙 " .. clockStr
		else
			tideChipBtn.BackgroundColor3 = Palette.Colors.Water
			tideChipBtn.Text = "☀ " .. clockStr
		end
	end
	updateTideChip()
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(updateTideChip)
	workspace:GetAttributeChangedSignal("NightTideRemaining"):Connect(updateTideChip)

	State.onChanged(updateHud)
end

return HudController
