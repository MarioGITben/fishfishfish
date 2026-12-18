--!strict

-- Wood-and-Brass Stepped-Pixel Admin Panel (No DBRBAC Yet — gated via server `_IsAdmin` attribute):
-- • Accessible to ALL Buyables, Upgrades, Consumables, Passes & Titles
-- • Accessible to ALL 3D Models (53 Fish + Mutations, 5 Sharks, 7 Rods, 5 Boats, 10 Stalls, Items, Props, 60+ HUD Icons)
--   with live 360° interactive turntable preview & server-spawned world flexing (`workspace._AdminSpawnedModels`)
-- • Full Admin Utilities: Target Player picker, Currency/Level/Speed, Fish Spawner, Plot Builder,
--   Quest/Story/Company Jumps, Time & Weather overrides, Market In-Demand, Universal Teleports,
--   Max Sandbox Preset & Confirmed Profile Reset.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local AdminConfig = require(Shared.Config.Admin)
local AdminCatalog = require(Shared.Util.AdminCatalog)
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local QuestConfig = require(Shared.Config.Quest)
local Format = require(Shared.Util.Format)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local Client = script.Parent.Parent
local State = require(Client.State)
local ChunkyUI = require(Client.UI.ChunkyUI)
local SidePanel = require(Client.UI.SidePanel)
local UIState = require(Client.UI.UIState)
local ToastQueue = require(Client.UI.ToastQueue)

local M = Palette.HarborModal

type AdminTabId = "Player" | "Buyables" | "Plot" | "Fish" | "Models" | "Quests" | "World"

local AdminController = {}

local panelHandle: SidePanel.SidePanelHandle? = nil
local mountedGui: ScreenGui? = nil
local activeTab: AdminTabId = "Player"
local searchQuery = ""
local targetUserId: number? = nil

-- Per-tab state
local activeBuyableSubTab: AdminCatalog.BuyableSubTab = "Rods"
local selectedBuyableId: string? = nil
local buyableRodLevel = 5

local activeModelCategory: AdminCatalog.ModelCategory = "Fish"
local selectedModelId: string? = nil
local modelMutationId = "None"
local modelRodLevel = 5

local selectedFishId: string = FishConfig.List[1].id
local fishRarityFilter = "All"
local fishMutationId = "None"
local fishWeightMode = "Normal"
local fishQty = 1
local fishDest = "Bag"

local selectedPlotPreviewKind: "Stall" | "Chest" | "Aquarium" | "Bucket" = "Stall"
local selectedAutoRodSpot = 1
local activeTeleportGroup = "All"

-- UI refs
local tabHandles: { [AdminTabId]: { btn: TextButton, setActive: (boolean) -> () } } = {}
local targetBtnLabel: TextLabel? = nil
local summaryLabel: TextLabel? = nil
local contentArea: Frame? = nil
local resetConfirmBackdrop: Frame? = nil

local function isLocalAdmin(): boolean
	local lp = Players.LocalPlayer
	return lp ~= nil and lp:GetAttribute("_IsAdmin") == true
end

local function sendAdminAction(action: string, args: { [string]: any }?)
	if not isLocalAdmin() then
		return
	end
	Net.get("AdminAction"):FireServer({
		action = action,
		targetUserId = targetUserId,
		args = args or {},
	})
end

local function getTargetPlayer(): Player
	local lp = Players.LocalPlayer
	if targetUserId then
		for _, p in ipairs(Players:GetPlayers()) do
			if p.UserId == targetUserId then
				return p
			end
		end
	end
	targetUserId = lp.UserId
	return lp
end

local function cycleTargetPlayer()
	local list = Players:GetPlayers()
	if #list <= 1 then
		targetUserId = Players.LocalPlayer.UserId
		return
	end
	table.sort(list, function(a, b)
		if a == Players.LocalPlayer then
			return true
		elseif b == Players.LocalPlayer then
			return false
		end
		return a.Name < b.Name
	end)
	local curIdx = 1
	for i, p in ipairs(list) do
		if p.UserId == targetUserId then
			curIdx = i
			break
		end
	end
	local nextIdx = (curIdx % #list) + 1
	targetUserId = list[nextIdx].UserId
end

local function updateTopStrip()
	local target = getTargetPlayer()
	if targetBtnLabel then
		local tag = if target == Players.LocalPlayer then "TARGET: SELF (" .. target.Name .. ")" else ("TARGET: " .. target.Name)
		targetBtnLabel.Text = tag
	end
	if summaryLabel then
		local st = State.get()
		summaryLabel.Text = string.format(
			"Lv.%d  •  %s  •  %d Pearls",
			tonumber(st.level) or 1,
			Format.money(tonumber(st.money) or 0),
			tonumber(st.pearls) or 0
		)
	end
end

local function makeSectionCard(parent: Instance, title: string, height: number, layoutOrder: number): Frame
	local card = Instance.new("Frame")
	card.Name = "Card_" .. title
	card.Size = UDim2.new(1, -4, 0, height)
	card.BackgroundColor3 = M.CardDark
	card.BorderSizePixel = 0
	card.LayoutOrder = layoutOrder
	card.ZIndex = 28
	card.Parent = parent
	ChunkyUI.applyPixelChrome(card, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.CardBorder,
		borderTransparency = 0.20,
		topInnerHighlight = true,
	})
	ChunkyUI.createLabel({
		name = "CardTitle",
		text = string.upper(title),
		size = UDim2.new(1, -16, 0, 20),
		position = UDim2.fromOffset(10, 6),
		textColor = M.BrassGold,
		textSize = 12,
		font = Palette.Fonts.Title,
		xAlign = Enum.TextXAlignment.Left,
		parent = card,
		zIndex = 29,
		stroke = true,
	})
	return card
end

local function makePillRow(
	parent: Instance,
	yOffset: number,
	items: { { id: string, label: string } },
	activeId: string,
	onPick: (string) -> (),
	height: number?
): ScrollingFrame
	local h = height or 30
	local row = Instance.new("ScrollingFrame")
	row.Name = "PillRow"
	row.Size = UDim2.new(1, 0, 0, h)
	row.Position = UDim2.fromOffset(0, yOffset)
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.AutomaticCanvasSize = Enum.AutomaticSize.X
	row.CanvasSize = UDim2.fromOffset(0, 0)
	row.ScrollBarThickness = 2
	row.ScrollBarImageColor3 = M.BrassGold
	row.ZIndex = 28
	row.Parent = parent

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 5)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = row

	for idx, it in ipairs(items) do
		local isAct = it.id == activeId
		local w = math.max(66, #it.label * 8 + 18)
		local btn = ChunkyUI.createActionButton({
			name = "Pill_" .. it.id,
			text = it.label,
			variant = if isAct then "Gold" else "Secondary",
			size = UDim2.fromOffset(w, h - 4),
			textSize = 11,
			parent = row,
			zIndex = 29,
			layoutOrder = idx,
			onClick = function()
				onPick(it.id)
			end,
		})
		btn.AutoButtonColor = false
	end
	return row
end

local function makeInputBox(parent: Instance, placeholder: string, defaultText: string, pos: UDim2, size: UDim2): TextBox
	local wrap = Instance.new("Frame")
	wrap.Size = size
	wrap.Position = pos
	wrap.BackgroundColor3 = Color3.fromRGB(14, 22, 36)
	wrap.BorderSizePixel = 0
	wrap.ZIndex = 29
	wrap.Parent = parent
	ChunkyUI.applyPixelChrome(wrap, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(14, 22, 36),
		borderColor = M.BrassDark,
	})
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -10, 1, -4)
	box.Position = UDim2.fromOffset(5, 2)
	box.BackgroundTransparency = 1
	box.Text = defaultText
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = Color3.fromRGB(130, 148, 174)
	box.TextColor3 = Color3.fromRGB(246, 248, 255)
	box.TextSize = 13
	box.FontFace = Palette.Fonts.Body
	box.ClearTextOnFocus = false
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.ZIndex = 30
	box.Parent = wrap
	return box
end

local function makeSplitLayout(parent: Instance, topOffset: number): (ScrollingFrame, Frame)
	local leftBox = Instance.new("Frame")
	leftBox.Name = "LeftListBox"
	leftBox.Size = UDim2.new(0.54, -6, 1, -topOffset)
	leftBox.Position = UDim2.fromOffset(0, topOffset)
	leftBox.BackgroundColor3 = Color3.fromRGB(14, 22, 36)
	leftBox.BorderSizePixel = 0
	leftBox.ZIndex = 28
	leftBox.Parent = parent
	ChunkyUI.applyPixelChrome(leftBox, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(14, 22, 36),
		borderColor = M.CardBorder,
		borderTransparency = 0.25,
	})

	local leftScroll = Instance.new("ScrollingFrame")
	leftScroll.Name = "LeftList"
	leftScroll.Size = UDim2.new(1, -6, 1, -6)
	leftScroll.Position = UDim2.fromOffset(3, 3)
	leftScroll.BackgroundTransparency = 1
	leftScroll.BorderSizePixel = 0
	leftScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	leftScroll.CanvasSize = UDim2.fromOffset(0, 0)
	leftScroll.ScrollBarThickness = 5
	leftScroll.ZIndex = 29
	leftScroll.Parent = leftBox
	ChunkyUI.styleScrollFrame(leftScroll)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = leftScroll

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Vertical
	lay.Padding = UDim.new(0, 5)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = leftScroll

	local rightPane = Instance.new("Frame")
	rightPane.Name = "RightInspector"
	rightPane.Size = UDim2.new(0.46, -4, 1, -topOffset)
	rightPane.Position = UDim2.new(0.54, 4, 0, topOffset)
	rightPane.BackgroundColor3 = M.CardDark
	rightPane.BorderSizePixel = 0
	rightPane.ZIndex = 28
	rightPane.Parent = parent
	ChunkyUI.applyPixelChrome(rightPane, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassDark,
		topInnerHighlight = true,
	})
	ChunkyUI.addMiniBrassCorners(rightPane, 31)

	return leftScroll, rightPane
end

local function makeListRow(
	parent: Instance,
	title: string,
	subtitle: string,
	accentColor: Color3,
	isSelected: boolean,
	layoutOrder: number,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = "Row_" .. tostring(layoutOrder)
	btn.Size = UDim2.new(1, -2, 0, 46)
	btn.BackgroundColor3 = if isSelected then M.ActiveTabBg else M.CardBg
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.LayoutOrder = layoutOrder
	btn.ZIndex = 29
	btn.Parent = parent
	ChunkyUI.applyPixelChrome(btn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = if isSelected then M.ActiveTabBg else M.CardBg,
		borderColor = if isSelected then M.ActiveTabBorder else M.CardBorder,
		borderTransparency = if isSelected then 0 else 0.25,
	})

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 5, 1, -8)
	bar.Position = UDim2.fromOffset(4, 4)
	bar.BackgroundColor3 = accentColor
	bar.BorderSizePixel = 0
	bar.ZIndex = 30
	bar.Parent = btn

	ChunkyUI.createLabel({
		name = "RowTitle",
		text = title,
		size = UDim2.new(1, -20, 0, 20),
		position = UDim2.fromOffset(14, 5),
		textColor = Color3.fromRGB(246, 249, 255),
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = btn,
		zIndex = 30,
		stroke = true,
	})

	ChunkyUI.createLabel({
		name = "RowSub",
		text = subtitle,
		size = UDim2.new(1, -20, 0, 16),
		position = UDim2.fromOffset(14, 25),
		textColor = Color3.fromRGB(168, 192, 222),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = btn,
		zIndex = 30,
	})

	btn.Activated:Connect(onClick)
	return btn
end

local function createTurntableViewport(parent: Instance, height: number): ViewportFrame
	local stage = Instance.new("Frame")
	stage.Name = "PreviewStage"
	stage.Size = UDim2.new(1, -16, 0, height)
	stage.Position = UDim2.fromOffset(8, 8)
	stage.BackgroundColor3 = Color3.fromRGB(12, 20, 34)
	stage.BorderSizePixel = 0
	stage.ZIndex = 29
	stage.Parent = parent
	ChunkyUI.applyPixelChrome(stage, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(12, 20, 34),
		borderColor = M.BrassDark,
	})

	local vp = Instance.new("ViewportFrame")
	vp.Name = "PreviewVP"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.ZIndex = 30
	vp.Parent = stage

	ChunkyUI.createLabel({
		name = "DragHint",
		text = "DRAG TO ROTATE 360°",
		size = UDim2.new(1, -12, 0, 14),
		position = UDim2.new(0, 6, 1, -17),
		textColor = Color3.fromRGB(142, 174, 210),
		textSize = 10,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = stage,
		zIndex = 31,
	})

	return vp
end

local function matchesQuery(text: string): boolean
	local q = string.lower(string.gsub(searchQuery, "^%s*(.-)%s*$", "%1"))
	if q == "" then
		return true
	end
	return string.find(string.lower(text), q, 1, true) ~= nil
end

-- Forward declaration for rebuild
local rebuildActiveTab: () -> ()

-- =============================================================================
-- TAB 1: PLAYER & ECONOMY
-- =============================================================================
local function buildPlayerTab(container: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 28
	scroll.Parent = container
	ChunkyUI.styleScrollFrame(scroll)

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Vertical
	lay.Padding = UDim.new(0, 8)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = scroll

	-- 1. Money & Pearls
	local curCard = makeSectionCard(scroll, "Currency (Coins & Pearls)", 118, 1)
	local moneyPresets = {
		{ label = "+$10K", amt = 10000 },
		{ label = "+$100K", amt = 100000 },
		{ label = "+$1M", amt = 1000000 },
		{ label = "+$50M", amt = 50000000 },
	}
	for i, mp in ipairs(moneyPresets) do
		ChunkyUI.createActionButton({
			text = mp.label,
			variant = "Primary",
			size = UDim2.fromOffset(92, 30),
			position = UDim2.fromOffset(10 + (i - 1) * 98, 30),
			textSize = 12,
			parent = curCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("AddMoney", { amount = mp.amt })
			end,
		})
	end
	local customCashBox = makeInputBox(curCard, "Custom $", "500000", UDim2.fromOffset(406, 30), UDim2.fromOffset(120, 30))
	ChunkyUI.createActionButton({
		text = "SET $",
		variant = "Gold",
		size = UDim2.fromOffset(76, 30),
		position = UDim2.fromOffset(532, 30),
		textSize = 12,
		parent = curCard,
		zIndex = 29,
		onClick = function()
			local v = tonumber(customCashBox.Text)
			if v then
				sendAdminAction("SetMoney", { amount = v })
			end
		end,
	})

	local pearlPresets = {
		{ label = "+10 P", amt = 10 },
		{ label = "+100 P", amt = 100 },
		{ label = "+1,000 P", amt = 1000 },
	}
	for i, pp in ipairs(pearlPresets) do
		ChunkyUI.createActionButton({
			text = pp.label,
			variant = "Secondary",
			size = UDim2.fromOffset(92, 30),
			position = UDim2.fromOffset(10 + (i - 1) * 98, 72),
			textSize = 12,
			parent = curCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("AddPearls", { amount = pp.amt })
			end,
		})
	end
	local customPearlBox = makeInputBox(curCard, "Custom P", "250", UDim2.fromOffset(308, 72), UDim2.fromOffset(110, 30))
	ChunkyUI.createActionButton({
		text = "SET PEARLS",
		variant = "Gold",
		size = UDim2.fromOffset(104, 30),
		position = UDim2.fromOffset(424, 72),
		textSize = 11,
		parent = curCard,
		zIndex = 29,
		onClick = function()
			local v = tonumber(customPearlBox.Text)
			if v then
				sendAdminAction("SetPearls", { amount = v })
			end
		end,
	})

	-- 2. Level & WalkSpeed
	local progCard = makeSectionCard(scroll, "Level (1-65) & Admin WalkSpeed", 118, 2)
	local lvls = { 1, 12, 25, 40, 65 }
	for i, lv in ipairs(lvls) do
		ChunkyUI.createActionButton({
			text = if lv == 65 then "LV.65 MAX" else ("LV." .. tostring(lv)),
			variant = if lv == 65 then "Gold" else "Secondary",
			size = UDim2.fromOffset(80, 30),
			position = UDim2.fromOffset(10 + (i - 1) * 86, 30),
			textSize = 11,
			parent = progCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetLevel", { level = lv })
			end,
		})
	end
	local customLvlBox = makeInputBox(progCard, "1..65", "30", UDim2.fromOffset(444, 30), UDim2.fromOffset(72, 30))
	ChunkyUI.createActionButton({
		text = "SET LV",
		variant = "Primary",
		size = UDim2.fromOffset(80, 30),
		position = UDim2.fromOffset(522, 30),
		textSize = 11,
		parent = progCard,
		zIndex = 29,
		onClick = function()
			local v = tonumber(customLvlBox.Text)
			if v then
				sendAdminAction("SetLevel", { level = v })
			end
		end,
	})

	for i, spd in ipairs(AdminConfig.SpeedPresets) do
		local label = if spd == 16 then "SPEED: NORMAL" else ("SPEED: " .. tostring(spd))
		ChunkyUI.createActionButton({
			text = label,
			variant = if spd == 16 then "Secondary" else "Primary",
			size = UDim2.fromOffset(116, 30),
			position = UDim2.fromOffset(10 + (i - 1) * 122, 72),
			textSize = 11,
			parent = progCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetWalkSpeed", { speed = spd })
			end,
		})
	end

	-- 3. Unlocks & Container Cleanup
	local utilCard = makeSectionCard(scroll, "Quick Unlocks & Container Wipe", 118, 3)
	ChunkyUI.createActionButton({
		text = "COMPLETE FISH INDEX (53/53)",
		variant = "Gold",
		size = UDim2.fromOffset(204, 30),
		position = UDim2.fromOffset(10, 30),
		textSize = 11,
		parent = utilCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("CompleteFishIndex")
		end,
	})
	ChunkyUI.createActionButton({
		text = "UNLOCK ALL LANDMARKS",
		variant = "Primary",
		size = UDim2.fromOffset(178, 30),
		position = UDim2.fromOffset(220, 30),
		textSize = 11,
		parent = utilCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("UnlockAllLandmarks")
		end,
	})
	ChunkyUI.createActionButton({
		text = "GRANT ALL BADGES",
		variant = "Secondary",
		size = UDim2.fromOffset(152, 30),
		position = UDim2.fromOffset(404, 30),
		textSize = 11,
		parent = utilCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("GrantAllBadges")
		end,
	})

	local containers = { "Bag", "Chest", "Aquarium", "Bucket", "MarketStock" }
	for i, cname in ipairs(containers) do
		ChunkyUI.createActionButton({
			text = "CLEAR " .. string.upper(if cname == "MarketStock" then "STOCK" else cname),
			variant = "Danger",
			size = UDim2.fromOffset(112, 30),
			position = UDim2.fromOffset(10 + (i - 1) * 118, 72),
			textSize = 10,
			parent = utilCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("ClearContainer", { kind = cname })
			end,
		})
	end
end

-- =============================================================================
-- TAB 2: ALL BUYABLES, GEAR, CONSUMABLES, PASSES & TITLES
-- =============================================================================
local function buildBuyablesTab(container: Frame)
	local subItems = {}
	for _, st in ipairs(AdminCatalog.BuyableSubTabs) do
		table.insert(subItems, { id = st, label = st })
	end
	makePillRow(container, 0, subItems, activeBuyableSubTab, function(id)
		activeBuyableSubTab = id :: AdminCatalog.BuyableSubTab
		selectedBuyableId = nil
		rebuildActiveTab()
	end, 30)

	local leftScroll, rightPane = makeSplitLayout(container, 36)

	local entries = AdminCatalog.getBuyables(activeBuyableSubTab)
	local filtered: { AdminCatalog.BuyableEntry } = {}
	for _, e in ipairs(entries) do
		if matchesQuery(e.searchText) then
			table.insert(filtered, e)
		end
	end

	local selectedEntry: AdminCatalog.BuyableEntry? = nil
	for _, e in ipairs(filtered) do
		if e.id == selectedBuyableId then
			selectedEntry = e
			break
		end
	end
	if not selectedEntry and #filtered > 0 then
		selectedEntry = filtered[1]
		selectedBuyableId = selectedEntry.id
	end

	for idx, entry in ipairs(filtered) do
		makeListRow(leftScroll, entry.displayName, entry.subtitle, entry.accentColor, selectedEntry ~= nil and entry.id == selectedEntry.id, idx, function()
			selectedBuyableId = entry.id
			rebuildActiveTab()
		end)
	end

	-- Right 360° Inspector
	local vp = createTurntableViewport(rightPane, 152)
	if not selectedEntry then
		ChunkyUI.createLabel({
			name = "EmptyBuyablesMsg",
			text = "No buyables match search",
			size = UDim2.new(1, -16, 0, 24),
			position = UDim2.fromOffset(8, 170),
			textColor = Color3.fromRGB(168, 188, 214),
			textSize = 13,
			font = Palette.Fonts.Body,
			parent = rightPane,
			zIndex = 29,
		})
		return
	end

	local spec: ShopPreviewBuilder.PreviewSpec = table.clone(selectedEntry.previewSpec)
	if spec.kind == "Rod" then
		spec.level = buyableRodLevel
	end
	local okPrev, mdl, dir, dist = pcall(ShopPreviewBuilder.buildWithPedestal, spec, selectedEntry.pedestalStyle)
	if okPrev and mdl then
		local center, fDist, bDir = ChunkyUI.setViewportModel(vp, mdl, dir, dist)
		ChunkyUI.bindViewportDragSpin(vp, center, fDist, bDir)
	end

	ChunkyUI.createLabel({
		name = "BuyableTitle",
		text = selectedEntry.displayName,
		size = UDim2.new(1, -16, 0, 22),
		position = UDim2.fromOffset(8, 166),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		font = Palette.Fonts.Title,
		xAlign = Enum.TextXAlignment.Left,
		parent = rightPane,
		zIndex = 29,
		stroke = true,
	})

	local descLbl = ChunkyUI.createLabel({
		name = "BuyableDesc",
		text = selectedEntry.description,
		size = UDim2.new(1, -16, 0, 42),
		position = UDim2.fromOffset(8, 190),
		textColor = Color3.fromRGB(186, 206, 232),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		yAlign = Enum.TextYAlignment.Top,
		parent = rightPane,
		zIndex = 29,
	})
	descLbl.TextWrapped = true

	local cur = selectedEntry
	local yBtn = 240
	if cur.subTab == "Rods" then
		-- Rod upgrade level selector 1..5
		for lv = 1, 5 do
			ChunkyUI.createActionButton({
				text = "Lv." .. tostring(lv),
				variant = if buyableRodLevel == lv then "Gold" else "Secondary",
				size = UDim2.fromOffset(48, 26),
				position = UDim2.fromOffset(8 + (lv - 1) * 52, yBtn),
				textSize = 11,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					buyableRodLevel = lv
					rebuildActiveTab()
				end,
			})
		end
		ChunkyUI.createActionButton({
			text = string.format("GRANT & EQUIP (LV.%d)", buyableRodLevel),
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yBtn + 34),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantRod", { rodId = cur.id, level = buyableRodLevel, equip = true })
			end,
		})
		ChunkyUI.createActionButton({
			text = "UNLOCK ALL RODS (LV.5)",
			variant = "Gold",
			size = UDim2.new(1, -16, 0, 30),
			position = UDim2.fromOffset(8, yBtn + 74),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantAllRods", { level = 5 })
			end,
		})

	elseif cur.subTab == "Boats" then
		ChunkyUI.createActionButton({
			text = "GRANT & EQUIP BOAT",
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yBtn),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantBoat", { boatId = cur.id, equip = true })
			end,
		})
		ChunkyUI.createActionButton({
			text = "UNLOCK ALL BOATS",
			variant = "Gold",
			size = UDim2.new(0.5, -12, 0, 30),
			position = UDim2.fromOffset(8, yBtn + 42),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantAllBoats")
			end,
		})
		ChunkyUI.createActionButton({
			text = "DESPAWN BOAT",
			variant = "Danger",
			size = UDim2.new(0.5, -12, 0, 30),
			position = UDim2.new(0.5, 4, 0, yBtn + 42),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("DespawnBoat")
			end,
		})

	elseif cur.subTab == "Bags" then
		ChunkyUI.createActionButton({
			text = "EQUIP BAG: " .. string.upper(cur.displayName),
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 36),
			position = UDim2.fromOffset(8, yBtn),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetBag", { bagId = cur.id })
			end,
		})

	elseif cur.subTab == "Nets" then
		local meta = cur.meta or {}
		if meta.isOfflineCap then
			ChunkyUI.createActionButton({
				text = string.format("SET OFFLINE CAP -> %dH", tonumber(meta.hours) or 4),
				variant = "Gold",
				size = UDim2.new(1, -16, 0, 36),
				position = UDim2.fromOffset(8, yBtn),
				textSize = 12,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					sendAdminAction("SetOfflineCap", { hours = meta.hours })
				end,
			})
		else
			for lv = 1, 5 do
				ChunkyUI.createActionButton({
					text = "Sc." .. tostring(lv),
					variant = if lv == 5 then "Gold" else "Secondary",
					size = UDim2.fromOffset(48, 28),
					position = UDim2.fromOffset(8 + (lv - 1) * 52, yBtn),
					textSize = 11,
					parent = rightPane,
					zIndex = 29,
					onClick = function()
						sendAdminAction("GrantNet", { netId = cur.id, scoopLevel = lv })
					end,
				})
			end
		end

	elseif cur.subTab == "Items" then
		ChunkyUI.createActionButton({
			text = "GRANT & EQUIP ITEM",
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yBtn),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantItem", { itemId = cur.id, equip = true })
			end,
		})
		ChunkyUI.createActionButton({
			text = "GRANT ALL ITEMS",
			variant = "Gold",
			size = UDim2.new(1, -16, 0, 30),
			position = UDim2.fromOffset(8, yBtn + 42),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantAllItems")
			end,
		})

	elseif cur.subTab == "Bait" then
		ChunkyUI.createActionButton({
			text = "+25 & EQUIP",
			variant = "Primary",
			size = UDim2.new(0.5, -12, 0, 34),
			position = UDim2.fromOffset(8, yBtn),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantBait", { baitId = cur.id, amount = 25, equip = true })
			end,
		})
		ChunkyUI.createActionButton({
			text = "+200 STACK",
			variant = "Gold",
			size = UDim2.new(0.5, -12, 0, 34),
			position = UDim2.new(0.5, 4, 0, yBtn),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantBait", { baitId = cur.id, amount = 200, equip = true })
			end,
		})
		ChunkyUI.createActionButton({
			text = "GRANT +99 OF ALL BAITS",
			variant = "Secondary",
			size = UDim2.new(1, -16, 0, 30),
			position = UDim2.fromOffset(8, yBtn + 42),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantAllBait", { amount = 99 })
			end,
		})

	elseif cur.subTab == "Potions" then
		ChunkyUI.createActionButton({
			text = "DRINK / ACTIVATE NOW",
			variant = "Gold",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yBtn),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("ActivatePotion", { potionId = cur.id })
			end,
		})
		ChunkyUI.createActionButton({
			text = "+10 TO BAG",
			variant = "Primary",
			size = UDim2.new(0.5, -12, 0, 30),
			position = UDim2.fromOffset(8, yBtn + 42),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantPotion", { potionId = cur.id, amount = 10 })
			end,
		})
		ChunkyUI.createActionButton({
			text = "CLEAR BOOST",
			variant = "Danger",
			size = UDim2.new(0.5, -12, 0, 30),
			position = UDim2.new(0.5, 4, 0, yBtn + 42),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("ClearLuckBoost")
			end,
		})

	elseif cur.subTab == "Passes" then
		local meta = cur.meta or {}
		if meta.passKind == "Toggle" then
			ChunkyUI.createActionButton({
				text = "ENABLE PASS (ON)",
				variant = "Primary",
				size = UDim2.new(0.5, -12, 0, 34),
				position = UDim2.fromOffset(8, yBtn),
				textSize = 11,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					sendAdminAction("TogglePass", { pass = meta.passKey, enabled = true })
				end,
			})
			ChunkyUI.createActionButton({
				text = "DISABLE (OFF)",
				variant = "Danger",
				size = UDim2.new(0.5, -12, 0, 34),
				position = UDim2.new(0.5, 4, 0, yBtn),
				textSize = 11,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					sendAdminAction("TogglePass", { pass = meta.passKey, enabled = false })
				end,
			})
		elseif meta.passKind == "Boost" then
			ChunkyUI.createActionButton({
				text = "GRANT BOOST NOW",
				variant = "Gold",
				size = UDim2.new(1, -16, 0, 36),
				position = UDim2.fromOffset(8, yBtn),
				textSize = 12,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					sendAdminAction("GrantBoostDuration", { kind = meta.boostKey, hours = meta.hours })
				end,
			})
		elseif meta.passKind == "Vip" then
			ChunkyUI.createActionButton({
				text = "SUMMON VIP BUYER",
				variant = "Gold",
				size = UDim2.new(1, -16, 0, 36),
				position = UDim2.fromOffset(8, yBtn),
				textSize = 12,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					sendAdminAction("SpawnVipBuyer")
				end,
			})
		elseif meta.passKind == "ResetCaps" then
			ChunkyUI.createActionButton({
				text = "RESET DAILY CAPS",
				variant = "Primary",
				size = UDim2.new(1, -16, 0, 36),
				position = UDim2.fromOffset(8, yBtn),
				textSize = 12,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					sendAdminAction("ResetDailyBoostCaps")
				end,
			})
		end

	elseif cur.subTab == "Titles" then
		ChunkyUI.createActionButton({
			text = "EQUIP OVERHEAD TITLE",
			variant = "Gold",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yBtn),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("EquipTitle", { titleId = cur.id })
			end,
		})
		ChunkyUI.createActionButton({
			text = "UNEQUIP TITLE",
			variant = "Secondary",
			size = UDim2.new(1, -16, 0, 30),
			position = UDim2.fromOffset(8, yBtn + 42),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("EquipTitle", { titleId = "" })
			end,
		})
	end
end

-- =============================================================================
-- TAB 3: PLOT STATIONS & AUTO-RODS
-- =============================================================================
local function buildPlotTab(container: Frame)
	local leftScroll, rightPane = makeSplitLayout(container, 0)
	local st = State.get()

	-- Market Stall 1..10
	local stallCard = makeSectionCard(leftScroll, "Market Stall (Current Lv." .. tostring(st.customerLevel or 1) .. ")", 94, 1)
	for lv = 1, 10 do
		local rowIdx = if lv <= 5 then 0 else 1
		local colIdx = (lv - 1) % 5
		ChunkyUI.createActionButton({
			text = "Lv." .. tostring(lv),
			variant = if (tonumber(st.customerLevel) or 1) == lv then "Gold" else "Secondary",
			size = UDim2.fromOffset(58, 26),
			position = UDim2.fromOffset(8 + colIdx * 62, 28 + rowIdx * 31),
			textSize = 11,
			parent = stallCard,
			zIndex = 29,
			onClick = function()
				selectedPlotPreviewKind = "Stall"
				sendAdminAction("SetPlotUpgrade", { kind = "Stall", level = lv })
			end,
		})
	end

	-- Storage Chest 0..4
	local chestCard = makeSectionCard(leftScroll, "Storage Chest (Current Lv." .. tostring(st.chestLevel or 0) .. ")", 62, 2)
	for lv = 0, 4 do
		ChunkyUI.createActionButton({
			text = if lv == 0 then "Pad" else ("Lv." .. tostring(lv)),
			variant = if (tonumber(st.chestLevel) or 0) == lv then "Gold" else "Secondary",
			size = UDim2.fromOffset(58, 26),
			position = UDim2.fromOffset(8 + lv * 62, 28),
			textSize = 11,
			parent = chestCard,
			zIndex = 29,
			onClick = function()
				selectedPlotPreviewKind = "Chest"
				sendAdminAction("SetPlotUpgrade", { kind = "Chest", level = lv })
			end,
		})
	end

	-- Aquarium 1..4 & Bucket 1..3
	local aqCard = makeSectionCard(leftScroll, "Aquarium (Lv." .. tostring(st.aquariumLevel or 1) .. ") & Bucket (Lv." .. tostring(st.bucketLevel or 1) .. ")", 94, 3)
	for lv = 1, 4 do
		ChunkyUI.createActionButton({
			text = "Aq." .. tostring(lv),
			variant = if (tonumber(st.aquariumLevel) or 1) == lv then "Gold" else "Secondary",
			size = UDim2.fromOffset(72, 26),
			position = UDim2.fromOffset(8 + (lv - 1) * 76, 28),
			textSize = 11,
			parent = aqCard,
			zIndex = 29,
			onClick = function()
				selectedPlotPreviewKind = "Aquarium"
				sendAdminAction("SetPlotUpgrade", { kind = "Aquarium", level = lv })
			end,
		})
	end
	for lv = 1, 3 do
		ChunkyUI.createActionButton({
			text = "Bucket " .. tostring(lv),
			variant = if (tonumber(st.bucketLevel) or 1) == lv then "Gold" else "Secondary",
			size = UDim2.fromOffset(96, 26),
			position = UDim2.fromOffset(8 + (lv - 1) * 102, 60),
			textSize = 11,
			parent = aqCard,
			zIndex = 29,
			onClick = function()
				selectedPlotPreviewKind = "Bucket"
				sendAdminAction("SetPlotUpgrade", { kind = "Bucket", level = lv })
			end,
		})
	end

	-- Auto-Rods 0..3 + Assign Rod
	local arCard = makeSectionCard(leftScroll, "Spring Auto-Rods (Planted: " .. tostring(st.autoRods or 0) .. "/3)", 128, 4)
	for cnt = 0, 3 do
		ChunkyUI.createActionButton({
			text = tostring(cnt) .. " Rods",
			variant = if (tonumber(st.autoRods) or 0) == cnt then "Gold" else "Secondary",
			size = UDim2.fromOffset(72, 26),
			position = UDim2.fromOffset(8 + cnt * 76, 28),
			textSize = 11,
			parent = arCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetPlotUpgrade", { kind = "AutoRods", level = cnt })
			end,
		})
	end
	for sp = 1, 3 do
		ChunkyUI.createActionButton({
			text = "Spot #" .. tostring(sp),
			variant = if selectedAutoRodSpot == sp then "Primary" else "Secondary",
			size = UDim2.fromOffset(66, 24),
			position = UDim2.fromOffset(8 + (sp - 1) * 70, 60),
			textSize = 10,
			parent = arCard,
			zIndex = 29,
			onClick = function()
				selectedAutoRodSpot = sp
				rebuildActiveTab()
			end,
		})
	end
	ChunkyUI.createActionButton({
		text = "ASSIGN POSEIDON ROD TO SPOT #" .. tostring(selectedAutoRodSpot),
		variant = "Gold",
		size = UDim2.new(1, -16, 0, 28),
		position = UDim2.fromOffset(8, 92),
		textSize = 10,
		parent = arCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("AssignAutoRod", { spot = selectedAutoRodSpot, rodId = "PoseidonRod" })
		end,
	})

	-- Right preview & quick plot triggers
	local vp = createTurntableViewport(rightPane, 180)
	local pKind = selectedPlotPreviewKind
	local pId = if pKind == "Stall"
		then tostring(st.customerLevel or 1)
		elseif pKind == "Chest" then tostring(math.max(1, tonumber(st.chestLevel) or 1))
		elseif pKind == "Aquarium" then tostring(st.aquariumLevel or 1)
		else tostring(st.bucketLevel or 1)
	local okPrev, mdl, dir, dist = pcall(ShopPreviewBuilder.buildWithPedestal, { kind = pKind :: any, id = pId }, "Stone")
	if okPrev and mdl then
		local center, fDist, bDir = ChunkyUI.setViewportModel(vp, mdl, dir, dist)
		ChunkyUI.bindViewportDragSpin(vp, center, fDist, bDir)
	end

	ChunkyUI.createActionButton({
		text = "ADD +$25K TO REGISTER",
		variant = "Primary",
		size = UDim2.new(1, -16, 0, 34),
		position = UDim2.fromOffset(8, 200),
		textSize = 12,
		parent = rightPane,
		zIndex = 29,
		onClick = function()
			sendAdminAction("AddRegisterCash", { amount = 25000 })
		end,
	})
	ChunkyUI.createActionButton({
		text = "SUMMON VIP BUYER NOW",
		variant = "Gold",
		size = UDim2.new(1, -16, 0, 34),
		position = UDim2.fromOffset(8, 242),
		textSize = 12,
		parent = rightPane,
		zIndex = 29,
		onClick = function()
			sendAdminAction("SpawnVipBuyer")
		end,
	})
end

-- =============================================================================
-- TAB 4: FISH SPAWNER (ALL 53 SPECIES + MUTATIONS + DESTINATIONS)
-- =============================================================================
local function buildFishTab(container: Frame)
	local rarityPills = {
		{ id = "All", label = "All (53)" },
		{ id = "Common", label = "Common" },
		{ id = "Uncommon", label = "Uncommon" },
		{ id = "Rare", label = "Rare" },
		{ id = "Epic", label = "Epic" },
		{ id = "Legendary", label = "Legendary" },
		{ id = "Mythic", label = "Mythic" },
	}
	makePillRow(container, 0, rarityPills, fishRarityFilter, function(id)
		fishRarityFilter = id
		rebuildActiveTab()
	end, 30)

	local leftScroll, rightPane = makeSplitLayout(container, 36)

	local filtered: { FishConfig.FishInfo } = {}
	for _, f in ipairs(FishConfig.List) do
		if (fishRarityFilter == "All" or f.rarity == fishRarityFilter)
			and matchesQuery(f.id .. " " .. f.displayName .. " " .. f.zone .. " " .. f.rarity)
		then
			table.insert(filtered, f)
		end
	end

	local selectedFish: FishConfig.FishInfo? = FishConfig.ById[selectedFishId]
	if not selectedFish and #filtered > 0 then
		selectedFish = filtered[1]
		selectedFishId = selectedFish.id
	end

	for idx, f in ipairs(filtered) do
		local rInfo = RarityConfig.Tiers[f.rarity]
		local col = if rInfo then rInfo.color else Color3.fromRGB(96, 208, 255)
		makeListRow(leftScroll, f.displayName, string.format("%s • %s • $%d", f.rarity, f.zone, f.baseValue), col, selectedFish ~= nil and f.id == selectedFish.id, idx, function()
			selectedFishId = f.id
			rebuildActiveTab()
		end)
	end

	local vp = createTurntableViewport(rightPane, 136)
	if not selectedFish then
		return
	end

	local mutArg: string? = if fishMutationId ~= "None" then fishMutationId else nil
	local okM, mdl, dir, dist = pcall(AdminCatalog.buildModel, "Fish", selectedFish.id, {
		mutationId = mutArg,
		forPreview = true,
	})
	if okM and mdl then
		local center, fDist, bDir = ChunkyUI.setViewportModel(vp, mdl, dir, dist)
		ChunkyUI.bindViewportDragSpin(vp, center, fDist, bDir)
	end

	ChunkyUI.createLabel({
		name = "FishTitle",
		text = selectedFish.displayName,
		size = UDim2.new(1, -16, 0, 20),
		position = UDim2.fromOffset(8, 148),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 14,
		font = Palette.Fonts.Title,
		xAlign = Enum.TextXAlignment.Left,
		parent = rightPane,
		zIndex = 29,
		stroke = true,
	})

	-- Mutation pills
	local mutPills = { { id = "None", label = "Normal" } }
	for _, m in ipairs(MutationsConfig.List) do
		table.insert(mutPills, { id = m.id, label = m.displayName })
	end
	local mutWrap = Instance.new("Frame")
	mutWrap.Size = UDim2.new(1, -16, 0, 28)
	mutWrap.Position = UDim2.fromOffset(8, 172)
	mutWrap.BackgroundTransparency = 1
	mutWrap.ZIndex = 28
	mutWrap.Parent = rightPane
	makePillRow(mutWrap, 0, mutPills, fishMutationId, function(id)
		fishMutationId = id
		rebuildActiveTab()
	end, 28)

	-- Destination & Qty & Weight pills
	local destPills = {
		{ id = "Bag", label = "Bag" },
		{ id = "Chest", label = "Chest" },
		{ id = "Aquarium", label = "Aquarium" },
		{ id = "MarketStock", label = "Stall" },
	}
	local destWrap = Instance.new("Frame")
	destWrap.Size = UDim2.new(1, -16, 0, 28)
	destWrap.Position = UDim2.fromOffset(8, 204)
	destWrap.BackgroundTransparency = 1
	destWrap.ZIndex = 28
	destWrap.Parent = rightPane
	makePillRow(destWrap, 0, destPills, fishDest, function(id)
		fishDest = id
		rebuildActiveTab()
	end, 28)

	-- Qty & Weight row
	for i, q in ipairs({ 1, 5, 10 }) do
		ChunkyUI.createActionButton({
			text = "x" .. tostring(q),
			variant = if fishQty == q then "Gold" else "Secondary",
			size = UDim2.fromOffset(42, 24),
			position = UDim2.fromOffset(8 + (i - 1) * 46, 238),
			textSize = 11,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				fishQty = q
				rebuildActiveTab()
			end,
		})
	end
	for i, wm in ipairs({ "Normal", "Max", "Giant" }) do
		ChunkyUI.createActionButton({
			text = wm,
			variant = if fishWeightMode == wm then "Gold" else "Secondary",
			size = UDim2.fromOffset(58, 24),
			position = UDim2.fromOffset(154 + (i - 1) * 62, 238),
			textSize = 10,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				fishWeightMode = wm
				rebuildActiveTab()
			end,
		})
	end

	local curFish = selectedFish
	ChunkyUI.createActionButton({
		text = string.format("GIVE %dx TO %s", fishQty, string.upper(fishDest)),
		variant = "Primary",
		size = UDim2.new(1, -16, 0, 36),
		position = UDim2.fromOffset(8, 274),
		textSize = 12,
		parent = rightPane,
		zIndex = 29,
		onClick = function()
			sendAdminAction("GiveFish", {
				fishId = curFish.id,
				mutationId = fishMutationId,
				count = fishQty,
				destination = fishDest,
				weightMode = fishWeightMode,
			})
		end,
	})
end

-- =============================================================================
-- TAB 5: ALL 3D MODELS 360° INSPECTOR & DIRECT ACTIONS
-- =============================================================================
local function buildModelsTab(container: Frame)
	local catPills = {}
	for _, cat in ipairs(AdminCatalog.ModelCategories) do
		table.insert(catPills, { id = cat, label = cat })
	end
	makePillRow(container, 0, catPills, activeModelCategory, function(id)
		activeModelCategory = id :: AdminCatalog.ModelCategory
		selectedModelId = nil
		rebuildActiveTab()
	end, 30)

	local leftScroll, rightPane = makeSplitLayout(container, 36)

	local entries = AdminCatalog.getModels(activeModelCategory)
	local filtered: { AdminCatalog.ModelEntry } = {}
	for _, e in ipairs(entries) do
		if matchesQuery(e.searchText) then
			table.insert(filtered, e)
		end
	end

	local selectedEntry: AdminCatalog.ModelEntry? = nil
	for _, e in ipairs(filtered) do
		if e.id == selectedModelId then
			selectedEntry = e
			break
		end
	end
	if not selectedEntry and #filtered > 0 then
		selectedEntry = filtered[1]
		selectedModelId = selectedEntry.id
	end

	for idx, entry in ipairs(filtered) do
		makeListRow(leftScroll, entry.displayName, entry.subtitle, entry.accentColor, selectedEntry ~= nil and entry.id == selectedEntry.id, idx, function()
			selectedModelId = entry.id
			rebuildActiveTab()
		end)
	end

	local vp = createTurntableViewport(rightPane, 150)
	if not selectedEntry then
		return
	end

	local okM, mdl, dir, dist = pcall(AdminCatalog.buildModel, selectedEntry.category, selectedEntry.id, {
		mutationId = if modelMutationId ~= "None" then modelMutationId else nil,
		rodLevel = modelRodLevel,
		scale = 1.0,
		forPreview = true,
	})
	if okM and mdl then
		local center, fDist, bDir = ChunkyUI.setViewportModel(vp, mdl, dir, dist)
		ChunkyUI.bindViewportDragSpin(vp, center, fDist, bDir)
	end

	ChunkyUI.createLabel({
		name = "ModelTitle",
		text = selectedEntry.displayName,
		size = UDim2.new(1, -16, 0, 20),
		position = UDim2.fromOffset(8, 162),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 14,
		font = Palette.Fonts.Title,
		xAlign = Enum.TextXAlignment.Left,
		parent = rightPane,
		zIndex = 29,
		stroke = true,
	})

	ChunkyUI.createLabel({
		name = "ModelSub",
		text = string.format("[%s] %s", selectedEntry.category, selectedEntry.subtitle),
		size = UDim2.new(1, -16, 0, 16),
		position = UDim2.fromOffset(8, 184),
		textColor = Color3.fromRGB(172, 198, 228),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = rightPane,
		zIndex = 29,
	})

	-- Extra option row for Fish mutation or Rod level
	local yAction = 212
	if selectedEntry.category == "Fish" then
		local mutPills = { { id = "None", label = "Normal" } }
		for _, m in ipairs(MutationsConfig.List) do
			table.insert(mutPills, { id = m.id, label = m.displayName })
		end
		local wrap = Instance.new("Frame")
		wrap.Size = UDim2.new(1, -16, 0, 28)
		wrap.Position = UDim2.fromOffset(8, yAction)
		wrap.BackgroundTransparency = 1
		wrap.ZIndex = 28
		wrap.Parent = rightPane
		makePillRow(wrap, 0, mutPills, modelMutationId, function(id)
			modelMutationId = id
			rebuildActiveTab()
		end, 28)
		yAction += 36
	elseif selectedEntry.category == "Rods" then
		for lv = 1, 5 do
			ChunkyUI.createActionButton({
				text = "Lv." .. tostring(lv),
				variant = if modelRodLevel == lv then "Gold" else "Secondary",
				size = UDim2.fromOffset(48, 26),
				position = UDim2.fromOffset(8 + (lv - 1) * 52, yAction),
				textSize = 11,
				parent = rightPane,
				zIndex = 29,
				onClick = function()
					modelRodLevel = lv
					rebuildActiveTab()
				end,
			})
		end
		yAction += 34
	end

	local cur = selectedEntry
	if cur.category == "Fish" then
		ChunkyUI.createActionButton({
			text = "GIVE FISH TO BAG",
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yAction),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GiveFish", {
					fishId = cur.id,
					mutationId = modelMutationId,
					count = 1,
					destination = "Bag",
					weightMode = "Normal",
				})
			end,
		})
	elseif cur.category == "Boats" then
		ChunkyUI.createActionButton({
			text = "GRANT & EQUIP BOAT",
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yAction),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantBoat", { boatId = cur.id, equip = true })
			end,
		})
	elseif cur.category == "Stalls" then
		ChunkyUI.createActionButton({
			text = "APPLY STALL TO MY PLOT",
			variant = "Gold",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yAction),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetPlotUpgrade", { kind = "Stall", level = tonumber(cur.id) or 1 })
			end,
		})
	elseif cur.category == "Rods" then
		ChunkyUI.createActionButton({
			text = string.format("GRANT & EQUIP ROD (LV.%d)", modelRodLevel),
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yAction),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantRod", { rodId = cur.id, level = modelRodLevel, equip = true })
			end,
		})
	elseif cur.category == "Items" then
		ChunkyUI.createActionButton({
			text = "GRANT & EQUIP ITEM",
			variant = "Primary",
			size = UDim2.new(1, -16, 0, 34),
			position = UDim2.fromOffset(8, yAction),
			textSize = 12,
			parent = rightPane,
			zIndex = 29,
			onClick = function()
				sendAdminAction("GrantItem", { itemId = cur.id, equip = true })
			end,
		})
	else
		local infoLbl = ChunkyUI.createLabel({
			name = "ModelInspectorNote",
			text = "360° Model Inspector — Drag the preview stage above to inspect this 3D asset from any angle.",
			size = UDim2.new(1, -16, 0, 40),
			position = UDim2.fromOffset(8, yAction),
			textColor = Color3.fromRGB(168, 194, 224),
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			yAlign = Enum.TextYAlignment.Top,
			parent = rightPane,
			zIndex = 29,
		})
		infoLbl.TextWrapped = true
	end
end

-- =============================================================================
-- TAB 6: QUESTS, STORYLINES & DAILY RESETS
-- =============================================================================
local function buildQuestsTab(container: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 28
	scroll.Parent = container
	ChunkyUI.styleScrollFrame(scroll)

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Vertical
	lay.Padding = UDim.new(0, 8)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = scroll

	local st = State.get()

	-- Tutorial Steps
	local tutCard = makeSectionCard(scroll, "Harbor Basics Tutorial (Current Step " .. tostring(st.questStep or 1) .. ")", 66, 1)
	for step = 1, 5 do
		ChunkyUI.createActionButton({
			text = "Step " .. tostring(step),
			variant = if (tonumber(st.questStep) or 1) == step then "Gold" else "Secondary",
			size = UDim2.fromOffset(72, 28),
			position = UDim2.fromOffset(10 + (step - 1) * 78, 30),
			textSize = 11,
			parent = tutCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetTutorialStep", { step = step })
			end,
		})
	end
	ChunkyUI.createActionButton({
		text = "SKIP TUTORIAL",
		variant = "Primary",
		size = UDim2.fromOffset(132, 28),
		position = UDim2.fromOffset(400, 30),
		textSize = 11,
		parent = tutCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("SetTutorialStep", { step = QuestConfig.CompletedStepIndex })
		end,
	})

	-- Harbor Island Story (Ch.1..14 + Complete)
	local storyCard = makeSectionCard(scroll, "Harbor Island Story (Current Ch." .. tostring(st.storyQuestIndex or 1) .. ")", 134, 2)
	local totalStory = #QuestConfig.StoryQuests
	for i = 1, totalStory + 1 do
		local r = math.floor((i - 1) / 5)
		local c = (i - 1) % 5
		local isDone = i > totalStory
		ChunkyUI.createActionButton({
			text = if isDone then "ALL DONE" else ("Ch." .. tostring(i)),
			variant = if (tonumber(st.storyQuestIndex) or 1) == i then "Gold" elseif isDone then "Primary" else "Secondary",
			size = UDim2.fromOffset(108, 26),
			position = UDim2.fromOffset(10 + c * 114, 30 + r * 32),
			textSize = 11,
			parent = storyCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetStoryChapter", { chapterIndex = i })
			end,
		})
	end

	-- Messina Trading Co. (Co.1..6 + Complete)
	local coCard = makeSectionCard(scroll, "Messina Trading Co. Contracts (Current Co." .. tostring(st.companyQuestIndex or 1) .. ")", 98, 3)
	local totalCo = #QuestConfig.CompanyQuests
	for i = 1, totalCo + 1 do
		local r = math.floor((i - 1) / 4)
		local c = (i - 1) % 4
		local isDone = i > totalCo
		ChunkyUI.createActionButton({
			text = if isDone then "ALL DONE (+TORCH)" else ("Co." .. tostring(i)),
			variant = if (tonumber(st.companyQuestIndex) or 1) == i then "Gold" elseif isDone then "Primary" else "Secondary",
			size = UDim2.fromOffset(142, 28),
			position = UDim2.fromOffset(10 + c * 148, 30 + r * 34),
			textSize = 11,
			parent = coCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetCompanyContract", { contractIndex = i })
			end,
		})
	end

	-- Daily resets
	local dailyCard = makeSectionCard(scroll, "Daily Missions & Calendar", 66, 4)
	ChunkyUI.createActionButton({
		text = "RESET DAILY MISSIONS",
		variant = "Primary",
		size = UDim2.fromOffset(196, 28),
		position = UDim2.fromOffset(10, 30),
		textSize = 11,
		parent = dailyCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("ResetDailyMissions")
		end,
	})
	ChunkyUI.createActionButton({
		text = "RESET DAILY REWARD TIMER",
		variant = "Gold",
		size = UDim2.fromOffset(214, 28),
		position = UDim2.fromOffset(214, 30),
		textSize = 11,
		parent = dailyCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("ResetDailyReward")
		end,
	})
end

-- =============================================================================
-- TAB 7: WORLD, WEATHER, IN-DEMAND & UNIVERSAL TELEPORT
-- =============================================================================
local function buildWorldTab(container: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 28
	scroll.Parent = container
	ChunkyUI.styleScrollFrame(scroll)

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Vertical
	lay.Padding = UDim.new(0, 8)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = scroll

	-- 1. Time & Weather
	local envCard = makeSectionCard(scroll, "World Cycle & Weather Controls", 104, 1)
	local times = { "Sunrise", "Midday", "Sunset", "NightTide", "Auto" }
	for i, tMode in ipairs(times) do
		ChunkyUI.createActionButton({
			text = if tMode == "Auto" then "TIME: AUTO" else string.upper(tMode),
			variant = if tMode == "NightTide" then "Gold" elseif tMode == "Auto" then "Secondary" else "Primary",
			size = UDim2.fromOffset(112, 28),
			position = UDim2.fromOffset(10 + (i - 1) * 118, 30),
			textSize = 11,
			parent = envCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetWorldTime", { mode = tMode })
			end,
		})
	end
	local weathers = { "Clear", "Windy", "Rain", "Storm", "Auto" }
	for i, wId in ipairs(weathers) do
		ChunkyUI.createActionButton({
			text = if wId == "Auto" then "WEATHER: AUTO" else string.upper(wId),
			variant = if wId == "Storm" then "Danger" elseif wId == "Auto" then "Secondary" else "Primary",
			size = UDim2.fromOffset(112, 28),
			position = UDim2.fromOffset(10 + (i - 1) * 118, 66),
			textSize = 11,
			parent = envCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("SetWeather", { weatherId = wId })
			end,
		})
	end

	-- 2. In-Demand & Player Teleport
	local demandCard = makeSectionCard(scroll, "Market Demand (+50%) & Player Teleports", 68, 2)
	local curDemand = tostring(workspace:GetAttribute("InDemandFishId") or FishConfig.List[1].id)
	ChunkyUI.createActionButton({
		text = "SET IN-DEMAND: " .. string.upper(selectedFishId),
		variant = "Gold",
		size = UDim2.fromOffset(244, 28),
		position = UDim2.fromOffset(10, 30),
		textSize = 10,
		parent = demandCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("SetInDemandFish", { fishId = selectedFishId })
		end,
	})
	ChunkyUI.createActionButton({
		text = "TP TO TARGET",
		variant = "Primary",
		size = UDim2.fromOffset(130, 28),
		position = UDim2.fromOffset(262, 30),
		textSize = 11,
		parent = demandCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("TeleportToPlayer")
		end,
	})
	ChunkyUI.createActionButton({
		text = "BRING TARGET",
		variant = "Secondary",
		size = UDim2.fromOffset(130, 28),
		position = UDim2.fromOffset(398, 30),
		textSize = 11,
		parent = demandCard,
		zIndex = 29,
		onClick = function()
			sendAdminAction("BringPlayer")
		end,
	})
	local _ = curDemand

	-- 3. Universal Teleports (Group filter + Grid)
	local tpGroupWrap = Instance.new("Frame")
	tpGroupWrap.Size = UDim2.new(1, -4, 0, 30)
	tpGroupWrap.BackgroundTransparency = 1
	tpGroupWrap.LayoutOrder = 3
	tpGroupWrap.ZIndex = 28
	tpGroupWrap.Parent = scroll
	makePillRow(tpGroupWrap, 0, {
		{ id = "All", label = "All Locations" },
		{ id = "Harbor", label = "Harbor" },
		{ id = "Islands", label = "Islands" },
		{ id = "Messina", label = "Messina" },
		{ id = "Mazes", label = "Mazes" },
	}, activeTeleportGroup, function(id)
		activeTeleportGroup = id
		rebuildActiveTab()
	end, 30)

	local filteredTps: { AdminConfig.AdminTeleportEntry } = {}
	for _, tp in ipairs(AdminConfig.Teleports) do
		if (activeTeleportGroup == "All" or tp.group == activeTeleportGroup)
			and matchesQuery(tp.id .. " " .. tp.displayName .. " " .. tp.subtitle .. " " .. tp.group)
		then
			table.insert(filteredTps, tp)
		end
	end

	local cols = 2
	local rows = math.max(1, math.ceil(#filteredTps / cols))
	local tpCard = makeSectionCard(scroll, "Universal Teleports (Bypasses Level & Discovery Locks)", 34 + rows * 46, 4)
	for idx, tp in ipairs(filteredTps) do
		local r = math.floor((idx - 1) / cols)
		local c = (idx - 1) % cols
		ChunkyUI.createActionButton({
			text = tp.displayName,
			variant = if tp.group == "Mazes" then "Gold" elseif tp.group == "Islands" then "Primary" else "Secondary",
			size = UDim2.new(0.5, -14, 0, 38),
			position = UDim2.new(c * 0.5, if c == 0 then 10 else 4, 0, 30 + r * 44),
			textSize = 11,
			parent = tpCard,
			zIndex = 29,
			onClick = function()
				sendAdminAction("Teleport", { destinationId = tp.id })
			end,
		})
	end
end

-- =============================================================================
-- REBUILD & CONFIRM RESET POPUP
-- =============================================================================
rebuildActiveTab = function()
	local area = contentArea
	if not area then
		return
	end
	for _, ch in ipairs(area:GetChildren()) do
		ch:Destroy()
	end
	for id, handle in pairs(tabHandles) do
		handle.setActive(id == activeTab)
	end
	updateTopStrip()

	if activeTab == "Player" then
		buildPlayerTab(area)
	elseif activeTab == "Buyables" then
		buildBuyablesTab(area)
	elseif activeTab == "Plot" then
		buildPlotTab(area)
	elseif activeTab == "Fish" then
		buildFishTab(area)
	elseif activeTab == "Models" then
		buildModelsTab(area)
	elseif activeTab == "Quests" then
		buildQuestsTab(area)
	elseif activeTab == "World" then
		buildWorldTab(area)
	end
end

local function showResetConfirmPopup()
	if not mountedGui then
		return
	end
	if resetConfirmBackdrop and resetConfirmBackdrop.Parent then
		resetConfirmBackdrop:Destroy()
	end

	local scrim = Instance.new("Frame")
	scrim.Name = "AdminResetScrim"
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.BackgroundColor3 = Color3.fromRGB(6, 10, 18)
	scrim.BackgroundTransparency = 0.42
	scrim.BorderSizePixel = 0
	scrim.ZIndex = 40
	scrim.Parent = mountedGui
	resetConfirmBackdrop = scrim

	local target = getTargetPlayer()
	local function closePopup()
		if scrim.Parent then
			scrim:Destroy()
		end
		if resetConfirmBackdrop == scrim then
			resetConfirmBackdrop = nil
		end
	end

	local pop = ChunkyUI.createWoodBrassPopup({
		name = "AdminResetConfirm",
		size = UDim2.fromOffset(396, 206),
		title = "RESET PROFILE?",
		icon3D = "WarningTriangle",
		badgeText = "ADMIN DANGER",
		cautionTrim = true,
		showClose = true,
		parent = scrim,
		zIndex = 42,
		onClose = closePopup,
	})

	local msg = ChunkyUI.createLabel({
		name = "ResetConfirmMsg",
		text = string.format("Wipe %s back to a fresh Lv.1 starter profile ($100, Starter Rod, Lv.1 Stall)? This saves immediately.", target.Name),
		size = UDim2.new(1, -24, 0, 56),
		position = UDim2.fromOffset(12, 12),
		textColor = Color3.fromRGB(238, 244, 255),
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = pop.body,
		zIndex = 44,
	})
	msg.TextWrapped = true

	ChunkyUI.createActionButton({
		text = "CANCEL",
		variant = "Secondary",
		size = UDim2.fromOffset(146, 36),
		position = UDim2.new(0, 24, 1, -48),
		textSize = 13,
		parent = pop.body,
		zIndex = 44,
		onClick = closePopup,
	})
	ChunkyUI.createActionButton({
		text = "YES, WIPE SAVE",
		variant = "Danger",
		size = UDim2.fromOffset(172, 36),
		position = UDim2.new(1, -196, 1, -48),
		textSize = 13,
		parent = pop.body,
		zIndex = 44,
		onClick = function()
			closePopup()
			sendAdminAction("ResetProfile")
		end,
	})
	pop.popIn(1)
end

-- =============================================================================
-- LAZY MOUNT (Strictly zero GUI instances created for non-admin players!)
-- =============================================================================
local mountWatcherWired = false

local function buildPanelNow(parentGui: ScreenGui)
	if panelHandle then
		return
	end
	mountedGui = parentGui

	local sp = SidePanel.create({
		menuId = "Admin",
		title = "HARBOR ADMIN PANEL",
		headerColor = Color3.fromRGB(168, 44, 48),
		parent = parentGui,
		layout = "Center",
		theme = "WoodBrass",
		widthScale = 0.88,
		heightScale = 0.84,
		maxWidth = 960,
		maxHeight = 610,
		icon3D = "TitleCrown",
		headerBadgeText = "DEV / ADMIN",
		leftRailWidth = 84,
		searchPlaceholder = "Search rods, fish, models, teleports...",
		onSearchChanged = function(q)
			searchQuery = q
			if UIState.isMenuOpen("Admin") then
				rebuildActiveTab()
			end
		end,
	})
	panelHandle = sp

	-- Scrollable left nav rail so all 7 3D-icon tabs fit cleanly on both Mobile & PC
	if sp.leftRail then
		local railScroll = Instance.new("ScrollingFrame")
		railScroll.Name = "AdminTabRail"
		railScroll.Size = UDim2.fromScale(1, 1)
		railScroll.BackgroundTransparency = 1
		railScroll.BorderSizePixel = 0
		railScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		railScroll.CanvasSize = UDim2.fromOffset(0, 0)
		railScroll.ScrollBarThickness = 2
		railScroll.ScrollBarImageColor3 = M.BrassGold
		railScroll.ZIndex = 27
		railScroll.Parent = sp.leftRail

		local railLayout = Instance.new("UIListLayout")
		railLayout.FillDirection = Enum.FillDirection.Vertical
		railLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		railLayout.Padding = UDim.new(0, 6)
		railLayout.SortOrder = Enum.SortOrder.LayoutOrder
		railLayout.Parent = railScroll

		local tabs: { { id: AdminTabId, label: string, icon: string } } = {
			{ id = "Player", label = "Player", icon = "Setup" },
			{ id = "Buyables", label = "Buyables", icon = "CashStack" },
			{ id = "Plot", label = "Plot", icon = "Plot" },
			{ id = "Fish", label = "Fish", icon = "ZoneAllFish" },
			{ id = "Models", label = "Models", icon = "TitleCrown" },
			{ id = "Quests", label = "Quests", icon = "Quests" },
			{ id = "World", label = "World", icon = "TravelMap" },
		}

		for idx, t in ipairs(tabs) do
			tabHandles[t.id] = ChunkyUI.createLeftNavTab({
				name = "AdminTab_" .. t.id,
				icon3D = t.icon,
				label = t.label,
				parent = railScroll,
				zIndex = 28,
				layoutOrder = idx,
				onClick = function()
					activeTab = t.id
					rebuildActiveTab()
				end,
			})
		end
	end

	-- Top Admin Context Strip inside sp.body
	local topStrip = Instance.new("Frame")
	topStrip.Name = "AdminTopStrip"
	topStrip.Size = UDim2.new(1, 0, 0, 38)
	topStrip.Position = UDim2.fromOffset(0, 0)
	topStrip.BackgroundColor3 = M.CardDark
	topStrip.BorderSizePixel = 0
	topStrip.ZIndex = 27
	topStrip.Parent = sp.body
	ChunkyUI.applyPixelChrome(topStrip, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassDark,
	})

	local _, tLbl = ChunkyUI.createActionButton({
		name = "TargetPlayerBtn",
		text = "TARGET: SELF",
		variant = "Secondary",
		size = UDim2.fromOffset(186, 28),
		position = UDim2.new(0, 6, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textSize = 11,
		parent = topStrip,
		zIndex = 28,
		onClick = function()
			cycleTargetPlayer()
			updateTopStrip()
		end,
	})
	targetBtnLabel = tLbl

	summaryLabel = ChunkyUI.createLabel({
		name = "AdminSummary",
		text = "Lv.1 • $100 • 0 Pearls",
		size = UDim2.new(1, -396, 1, 0),
		position = UDim2.fromOffset(200, 0),
		textColor = Color3.fromRGB(224, 236, 252),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = topStrip,
		zIndex = 28,
		stroke = true,
	})

	ChunkyUI.createActionButton({
		name = "MaxSandboxBtn",
		text = "MAX ALL",
		variant = "Gold",
		size = UDim2.fromOffset(90, 28),
		position = UDim2.new(1, -100, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textSize = 11,
		parent = topStrip,
		zIndex = 28,
		onClick = function()
			sendAdminAction("MaxSandboxPreset")
		end,
	})

	ChunkyUI.createActionButton({
		name = "ResetProfileBtn",
		text = "RESET",
		variant = "Danger",
		size = UDim2.fromOffset(86, 28),
		position = UDim2.new(1, -6, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textSize = 11,
		parent = topStrip,
		zIndex = 28,
		onClick = showResetConfirmPopup,
	})

	-- Main tab content container below topStrip
	local area = Instance.new("Frame")
	area.Name = "AdminContentArea"
	area.Size = UDim2.new(1, 0, 1, -46)
	area.Position = UDim2.fromOffset(0, 46)
	area.BackgroundTransparency = 1
	area.ClipsDescendants = true
	area.ZIndex = 27
	area.Parent = sp.body
	contentArea = area

	-- Server feedback listener -> non-queuing immediate toast!
	Net.get("AdminFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		local ok = payload.ok == true
		local msg = tostring(payload.message or "Done")
		ToastQueue.push({
			text = (if ok then "ADMIN: " else "ADMIN ERR: ") .. msg,
			color = if ok then M.BrassGold else Palette.Colors.DangerAlert,
			channel = "Center",
			duration = 2.6,
		})
		if UIState.isMenuOpen("Admin") then
			updateTopStrip()
			if activeTab == "Plot" or activeTab == "Quests" or activeTab == "Models" then
				rebuildActiveTab()
			end
		end
	end)

	UIState.onChanged(function(snap)
		local isOpen = snap.activeMenu == "Admin"
		if isOpen and not isLocalAdmin() then
			UIState.closeMenu()
			return
		end
		sp.setVisible(isOpen)
		if isOpen then
			rebuildActiveTab()
		elseif resetConfirmBackdrop and resetConfirmBackdrop.Parent then
			resetConfirmBackdrop:Destroy()
			resetConfirmBackdrop = nil
		end
	end)

	State.onChanged(function()
		if UIState.isMenuOpen("Admin") then
			updateTopStrip()
		end
	end)
end

function AdminController.mount(parentGui: ScreenGui)
	if panelHandle then
		return
	end
	if isLocalAdmin() then
		buildPanelNow(parentGui)
		return
	end
	if not mountWatcherWired and Players.LocalPlayer then
		mountWatcherWired = true
		Players.LocalPlayer:GetAttributeChangedSignal("_IsAdmin"):Connect(function()
			if isLocalAdmin() and not panelHandle then
				buildPanelNow(parentGui)
				if UIState.isMenuOpen("Admin") and panelHandle then
					panelHandle.setVisible(true)
					rebuildActiveTab()
				end
			end
		end)
	end
end

return AdminController
