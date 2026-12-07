--!strict

-- Clean Dark Voxel (Flat Retro Pixel-RPG) Multi-Tab Inventory Modal (Fish / Rods / Boats / Gear / Titles):
-- • 0px Miter double-bordered charcoal box with square backpack icon & recessed Header Search Bar
-- • Tab 1 (🐟 Fish): Responsive 3D Pixel Card Grid with animated rotating light rays on Top-4 & Rare+ fish,
--   rarity filter pills, Value/Rarity/Weight sort cycle, per-fish 🔒 Lock button & collapsible Catch Filter!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local BoatsConfig = require(Shared.Config.Boats)
local NetsConfig = require(Shared.Config.Nets)
local HarborConfig = require(Shared.Config.Harbor)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local TitlesConfig = require(Shared.Config.Titles)
local Progression = require(Shared.Config.Progression)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local SizeTiers = require(Shared.Config.SizeTiers)
local CatchFilter = require(Shared.Util.CatchFilter)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)
local EffectsController = require(script.Parent.EffectsController)

type InvTab = "Fish" | "Rods" | "Boats" | "Gear" | "Titles"
type SortMode = "Value" | "Rarity" | "Weight ↓" | "Weight ↑"
type BagWeightFilter = "All" | "5kg+" | "15kg+" | "50kg+" | "Giants"
type StallMode = "None" | "Market" | "Coral"

type FishCardEntry = {
	uid: string,
	fishKey: string,
	card: TextButton,
	stroke: UIStroke,
	rankTag: TextLabel,
	hotbarBadge: TextLabel,
	lockBtn: TextButton,
	nameLbl: TextLabel,
	metaLbl: TextLabel,
	vp: ViewportFrame,
	isLocked: boolean,
	isSelected: boolean,
	hasMut: boolean,
	mutSource: any,
}

type HotbarSlotUI = {
	btn: TextButton,
	stroke: UIStroke,
	innerRimStroke: UIStroke,
	numTag: TextLabel,
	lockOrClearLbl: TextLabel,
	clearBtn: TextButton?,
	vp: ViewportFrame,
	iconLbl: TextLabel,
	subLbl: TextLabel,
	dimOverlay: Frame,
	fishUid: string?,
	lastFishKey: string?,
}

local SORT_CYCLE: { SortMode } = { "Value", "Rarity", "Weight ↓", "Weight ↑" }
local WEIGHT_FILTER_CYCLE: { BagWeightFilter } = { "All", "5kg+", "15kg+", "50kg+", "Giants" }
local RARITY_FILTERS = { "All", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
local HOTBAR_KEY_CODES = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
}

local BagController = {}

local panelHandle: SidePanel.SidePanelHandle
local tabButtons: { [InvTab]: TextButton } = {}
local rarityPillButtons: { [string]: TextButton } = {}
local activeTab: InvTab = "Fish"
local activeRarityFilter = "All"
local activeWeightFilter: BagWeightFilter = "All"
local activeSortMode: SortMode = "Value"
local searchQuery = ""
local catchFilterExpanded = false
local showCatchFilterGuide = false
local selectedAutoSpot = 1
local pendingCoachLockUid: string? = nil

local fishControlsRow: Frame
local fishActionRow: Frame
local weightFilterBtn: TextButton
local sortCycleBtn: TextButton
local catchFilterToggleBtn: TextButton
local catchFilterDrawer: Frame
local fishGridScroll: ScrollingFrame
local listScroll: ScrollingFrame
local recalcFishGrid: (() -> ())? = nil
local emptyLbl: TextLabel
local fishFooterHolder: Frame
local totalValueLbl: TextLabel
local quickLockBtn: TextButton
local lockRareBtn: TextButton
local primaryBtn: TextButton
local secondaryBtn: TextButton
local stallHintLbl: TextLabel
local hotbarTray: Frame
local hotbarHintLbl: TextLabel
local hotbarSlotsUI: { HotbarSlotUI } = {}
local fishCardCache: { [string]: FishCardEntry } = {}
local selectedUid: string? = nil
local selectedHotbarSlot: number? = nil
local selectedRodId: string? = nil
local hotbarErrorFlashUntil = 0
local hotbarErrorMsg = ""
local lastStallMode: StallMode = "None"
local cachedBagTotalValue = 0
local cachedFilteredCount = 0
local cachedAllFishCount = 0
local wasBagOpen = false
local lastBagSignature = ""

local function getPartPos(inst: Instance?): Vector3?
	if not inst then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst.Position
	end
	if inst:IsA("Model") then
		local ok, cf = pcall(inst.GetPivot, inst)
		if ok and typeof(cf) == "CFrame" then
			return cf.Position
		end
	end
	return nil
end

local function computeStallMode(state: any): StallMode
	local char = Players.LocalPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not (hrp and hrp:IsA("BasePart")) then
		return "None"
	end
	local pos = hrp.Position

	-- Coral Bay Island Quick-Sell Stall (strictly when standing near IslandSellStall)
	local island = workspace:FindFirstChild("CoralBayIsland")
	if island then
		local sellPos = getPartPos(island:FindFirstChild("IslandSellStall", true))
		if sellPos and (pos - sellPos).Magnitude <= 16 then
			return "Coral"
		end
	end

	-- Player's own Harbor Plot Market Stall (strictly near MarketCounter, scaled smoothly by Stall Lv.1..10)
	local ownPlot = State.getOwnPlotModel()
	if ownPlot then
		local mcPos = getPartPos(ownPlot:FindFirstChild("MarketCounter", true))
		if mcPos then
			local cLvl = math.clamp(math.floor(tonumber(state and state.customerLevel) or 1), 1, #HarborConfig.Market.customerLevels)
			local nearRadius = HarborConfig.Interaction.marketClientRadius + math.max(0, cLvl - 1) * 0.75 + 2.5
			if (pos - mcPos).Magnitude <= nearRadius then
				return "Market"
			end
		end
	end
	return "None"
end

local function flashHotbarHint(msg: string)
	hotbarErrorMsg = msg
	hotbarErrorFlashUntil = os.clock() + 2.2
	if hotbarHintLbl then
		hotbarHintLbl.Text = msg
		hotbarHintLbl.TextColor3 = Palette.Colors.DangerAlert
	end
	task.delay(2.25, function()
		if os.clock() >= hotbarErrorFlashUntil and UIState.isMenuOpen("Bag") then
			if activeTab == "Fish" or activeTab == "Rods" then
				-- Refresh hint cleanly without touching any 3D cards
				local st = State.get()
				if hotbarHintLbl then
					if activeTab == "Rods" then
						hotbarHintLbl.Text = if selectedRodId and selectedRodId ~= st.equippedRod
							then "Tap Slot [1] (or EQUIP) to place Rod in Slot 1!"
							else "Slot [1] is locked to your Fishing Rod • Equip any Rod above!"
						hotbarHintLbl.TextColor3 = Palette.Colors.SeafoamRim
					elseif selectedUid then
						hotbarHintLbl.Text = "Tap Slot [2–5] (or press 2–5) to assign fish!"
						hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
					elseif selectedHotbarSlot then
						hotbarHintLbl.Text = string.format("Slot [%d] picked — tap another Slot [2–5] to swap, or × to clear!", selectedHotbarSlot)
						hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
					else
						hotbarHintLbl.Text = "Slot [1] Rod 🔒 • Tap a Fish then Slot [2–5] to assign!"
						hotbarHintLbl.TextColor3 = Palette.Colors.DarkMutedText
					end
				end
			end
		end
	end)
end

local function computeBagSignature(state: any): string
	local parts: { string } = {
		activeTab,
		activeRarityFilter,
		activeWeightFilter,
		activeSortMode,
		searchQuery,
		if catchFilterExpanded then "1" else "0",
		if showCatchFilterGuide then "1" else "0",
		tostring(selectedAutoSpot),
		tostring(state.equippedRod or ""),
		tostring(state.equippedBoat or ""),
		tostring(state.equippedTitle or ""),
		tostring(state.bag or ""),
		tostring(state.level or 1),
		tostring(state.autoRods or 0),
		computeStallMode(state),
	}
	if activeTab == "Fish" or activeTab == "Rods" then
		local hb = if type(state.hotbarSlots) == "table" then state.hotbarSlots else {}
		table.insert(parts, "HB:" .. tostring(hb["2"] or "") .. "," .. tostring(hb["3"] or "") .. "," .. tostring(hb["4"] or "") .. "," .. tostring(hb["5"] or ""))
	end
	if activeTab == "Fish" then
		local bag = if type(state.bagContents) == "table" then state.bagContents else {}
		table.insert(parts, "N:" .. tostring(#bag))
		for _, f in ipairs(bag) do
			if type(f) == "table" then
				table.insert(parts, tostring(f.uid) .. ":" .. (if f.locked then "L" else "U"))
			end
		end
		if type(state.catchFilter) == "table" then
			local cf = CatchFilter.normalize(state.catchFilter)
			table.insert(parts, "AF=" .. (if type(state.settings) == "table" and state.settings.autoFish == true then "1" else "0"))
			for _, r in ipairs({ "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }) do
				table.insert(parts, r .. "=" .. (if cf[r] == false then "0" else "1"))
			end
			table.insert(parts, "W=" .. tostring(cf.minWeight))
			table.insert(parts, "KM=" .. (if cf.keepMutated then "1" else "0"))
			table.insert(parts, "KG=" .. (if cf.keepGiants then "1" else "0"))
			table.insert(parts, "KI=" .. (if cf.keepNewIndex then "1" else "0"))
		end
	elseif activeTab == "Rods" then
		local money = tonumber(state.money) or 0
		local pearls = tonumber(state.pearls) or 0
		local rodsMap = if type(state.rods) == "table" then state.rods else {}
		local rodLvls = if type(state.rodLevels) == "table" then state.rodLevels else {}
		for _, r in ipairs(RodsConfig.List) do
			if rodsMap[r.id] then
				local lvl = math.clamp(math.floor(tonumber(rodLvls[r.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
				local upgCost = RodsConfig.getUpgradeCost(r.id, lvl)
				local aff = if upgCost and money >= (upgCost.coins or 0) and pearls >= (upgCost.pearls or 0) then "1" else "0"
				table.insert(parts, r.id .. "@" .. tostring(lvl) .. ":" .. aff)
			end
		end
	elseif activeTab == "Boats" then
		local boatsMap = if type(state.boats) == "table" then state.boats else {}
		for _, b in ipairs(BoatsConfig.List) do
			if boatsMap[b.id] then
				table.insert(parts, b.id)
			end
		end
	elseif activeTab == "Gear" then
		table.insert(parts, "B:" .. tostring(state.bucketLevel or 1) .. ":" .. tostring(state.customerLevel or 1) .. ":" .. tostring(state.aquariumLevel or 1) .. ":" .. tostring(state.offlineCapHours or 2))
		local netsMap = if type(state.nets) == "table" then state.nets else {}
		local netLvls = if type(state.netLevels) == "table" then state.netLevels else {}
		for _, n in ipairs(NetsConfig.List) do
			if netsMap[n.id] then
				table.insert(parts, n.id .. "@" .. tostring(NetsConfig.clampScoopLevel(netLvls[n.id])))
			end
		end
		local pots = if type(state.potions) == "table" then state.potions else {}
		for _, pDef in ipairs(DailyRewardsConfig.Potions) do
			table.insert(parts, pDef.id .. ":" .. tostring(tonumber(pots[pDef.id]) or 0))
		end
	elseif activeTab == "Titles" then
		local unlockedBits = {}
		for _, def in ipairs(TitlesConfig.List) do
			table.insert(unlockedBits, if TitlesConfig.isUnlocked(def, state) then "1" else "0")
		end
		table.insert(parts, "T:" .. table.concat(unlockedBits))
	end
	return table.concat(parts, "|")
end

local function getPrimaryMutationId(item: any): string?
	if type(item.mutations) == "table" and type(item.mutations[1]) == "string" then
		return item.mutations[1]
	elseif type(item.mutation) == "string" and item.mutation ~= "" then
		return item.mutation
	end
	return nil
end

local function formatMutTag(item: any): string
	local names = {}
	if type(item.mutations) == "table" and #item.mutations > 0 then
		for _, m in ipairs(item.mutations) do
			local info = MutationsConfig.ById[m]
			if info then
				table.insert(names, info.displayName)
			end
		end
	elseif type(item.mutation) == "string" and MutationsConfig.ById[item.mutation] then
		table.insert(names, MutationsConfig.ById[item.mutation].displayName)
	end
	if #names == 0 then
		return ""
	end
	return "★ " .. table.concat(names, "+") .. " "
end

local function matchesSearch(text: string): boolean
	if searchQuery == "" then
		return true
	end
	return string.find(string.lower(text), searchQuery, 1, true) ~= nil
end

local function clearContainerChildren(container: Instance)
	for _, ch in ipairs(container:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function makeActionRow(
	order: number,
	title: string,
	subtitle: string,
	btnText: string,
	btnColor: Color3,
	accentColor: Color3?,
	onClick: (() -> ())?
)
	local row = ChunkyUI.createPanel({
		name = "InvRow_" .. tostring(order),
		size = UDim2.new(1, -8, 0, 68),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		cornerRadius = UDim.new(0, 11),
		strokeColor = accentColor or Palette.Colors.OutlineDark,
		strokeThickness = if accentColor then 2.4 else 2.2,
		parent = listScroll,
		zIndex = 27,
	})
	row.LayoutOrder = order

	local tLbl = ChunkyUI.createLabel({
		name = "Title",
		text = title,
		size = UDim2.new(1, -128, 0, 22),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Palette.Colors.SailCream,
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
		stroke = true,
	})
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local sLbl = ChunkyUI.createLabel({
		name = "Sub",
		text = subtitle,
		size = UDim2.new(1, -128, 0, 32),
		position = UDim2.new(0, 12, 0, 31),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	sLbl.TextWrapped = true

	if btnText ~= "" then
		ChunkyUI.createGlossyButton({
			name = "ActBtn",
			text = btnText,
			size = UDim2.fromOffset(104, 42),
			position = UDim2.new(1, -10, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = btnColor,
			textSize = 13,
			parent = row,
			zIndex = 28,
			onClick = onClick,
		})
	end
end

local function rebuildCatchFilterDrawer(state: any)
	clearContainerChildren(catchFilterDrawer)
	local cf = CatchFilter.normalize(state.catchFilter)
	local yCursor = 4

	-- Optional interactive "How to Filter" guide banner when opened from Auto-Fish Filter Info Pill!
	if showCatchFilterGuide then
		local guideBar = ChunkyUI.createPanel({
			name = "FilterGuideBanner",
			size = UDim2.new(1, -12, 0, 34),
			position = UDim2.new(0, 6, 0, yCursor),
			bgColor = Color3.fromRGB(22, 46, 74),
			strokeColor = Palette.Colors.HeaderSky,
			strokeThickness = 1.6,
			parent = catchFilterDrawer,
			zIndex = 28,
		})
		local gLbl = ChunkyUI.createLabel({
			name = "GuideText",
			text = "💡 AUTO-SKIP GUIDE: Uncheck rarities or pick a Min Weight (kg) below — unwanted bites skip automatically while Bounties & Trophies stay safe!",
			size = UDim2.new(1, -68, 1, -4),
			position = UDim2.new(0, 8, 0, 2),
			textColor = Palette.Colors.SailCream,
			textSize = 10,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = guideBar,
			zIndex = 29,
			stroke = true,
		})
		gLbl.TextWrapped = true
		ChunkyUI.createGlossyButton({
			name = "DismissGuideBtn",
			text = "✓ Got it",
			size = UDim2.fromOffset(56, 22),
			position = UDim2.new(1, -6, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = Palette.Colors.Success,
			textSize = 10,
			parent = guideBar,
			zIndex = 30,
			onClick = function()
				showCatchFilterGuide = false
				UiArrowTutorial.pointAt(nil)
				BagController.refresh(State.get())
			end,
		})
		yCursor += 38
	end

	-- Row 1: Header + 1-Tap Rarity Quick Presets (All / Rare+ / Epic+ / Leg+ / Reset)
	local hdrRow = Instance.new("Frame")
	hdrRow.Name = "FilterHeaderRow"
	hdrRow.Size = UDim2.new(1, -12, 0, 22)
	hdrRow.Position = UDim2.new(0, 6, 0, yCursor)
	hdrRow.BackgroundTransparency = 1
	hdrRow.ZIndex = 28
	hdrRow.Parent = catchFilterDrawer

	local autoFishOn = type(state.settings) == "table" and state.settings.autoFish == true
	ChunkyUI.createLabel({
		name = "FilterHdr",
		text = string.format(
			"🎯 Auto-Fish Filter (%s) • %s",
			CatchFilter.summarize(cf),
			if autoFishOn then "ACTIVE!" else "Applies when Auto-Fish [Z] is ON"
		),
		size = UDim2.new(1, -286, 1, 0),
		position = UDim2.new(0, 2, 0, 0),
		textColor = if autoFishOn then Palette.Colors.Success else Palette.Colors.HarborBrass,
		textSize = 10,
		xAlign = Enum.TextXAlignment.Left,
		parent = hdrRow,
		zIndex = 29,
		stroke = true,
	}).TextTruncate = Enum.TextTruncate.AtEnd

	local presetHolder = Instance.new("Frame")
	presetHolder.Name = "PresetHolder"
	presetHolder.Size = UDim2.fromOffset(282, 22)
	presetHolder.Position = UDim2.new(1, 0, 0, 0)
	presetHolder.AnchorPoint = Vector2.new(1, 0)
	presetHolder.BackgroundTransparency = 1
	presetHolder.ZIndex = 29
	presetHolder.Parent = hdrRow

	local preLay = Instance.new("UIListLayout")
	preLay.FillDirection = Enum.FillDirection.Horizontal
	preLay.HorizontalAlignment = Enum.HorizontalAlignment.Right
	preLay.VerticalAlignment = Enum.VerticalAlignment.Center
	preLay.Padding = UDim.new(0, 3)
	preLay.SortOrder = Enum.SortOrder.LayoutOrder
	preLay.Parent = presetHolder

	local presets = {
		{ id = "All", label = "All", col = Palette.Colors.HeaderSky },
		{ id = "Uncommon+", label = "Unc+", col = RarityConfig.Tiers.Uncommon.color },
		{ id = "Rare+", label = "Rare+", col = RarityConfig.Tiers.Rare.color },
		{ id = "Epic+", label = "Epic+", col = RarityConfig.Tiers.Epic.color },
		{ id = "Leg+", label = "Leg+", col = RarityConfig.Tiers.Legendary.color },
		{ id = "Mythic", label = "Myth", col = RarityConfig.Tiers.Mythic.color },
		{ id = "Reset", label = "Reset", col = Color3.fromRGB(78, 86, 102) },
	}
	for idx, pre in ipairs(presets) do
		local b = ChunkyUI.createGlossyButton({
			name = "Preset_" .. pre.id,
			text = pre.label,
			size = UDim2.fromOffset(37, 20),
			color = pre.col,
			textSize = 9,
			parent = presetHolder,
			zIndex = 30,
			onClick = function()
				EffectsController.playSound("TabSwitch")
				UiArrowTutorial.pointAt(nil)
				Net.get("UpdateCatchFilter"):FireServer("Preset", pre.id)
			end,
		})
		b.LayoutOrder = idx
	end
	yCursor += 25

	-- Row 2: Per-Rarity Toggle Chips (✓ Keep / ✗ Auto-Skip)
	local pillRow = Instance.new("Frame")
	pillRow.Name = "FilterPillRow"
	pillRow.Size = UDim2.new(1, -12, 0, 26)
	pillRow.Position = UDim2.new(0, 6, 0, yCursor)
	pillRow.BackgroundTransparency = 1
	pillRow.ZIndex = 28
	pillRow.Parent = catchFilterDrawer

	local pLay = Instance.new("UIListLayout")
	pLay.FillDirection = Enum.FillDirection.Horizontal
	pLay.Padding = UDim.new(0, 4)
	pLay.SortOrder = Enum.SortOrder.LayoutOrder
	pLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	pLay.VerticalAlignment = Enum.VerticalAlignment.Center
	pLay.Parent = pillRow

	for idx, rarityName in ipairs(RarityConfig.Order) do
		local tierDef = RarityConfig.Tiers[rarityName]
		local isOn = cf[rarityName] ~= false
		local pillBtn = ChunkyUI.createGlossyButton({
			name = "FilterToggle_" .. rarityName,
			text = (if isOn then "✓ " else "✗ ") .. rarityName,
			size = UDim2.new(1 / #RarityConfig.Order, -4, 0, 24),
			color = if isOn then tierDef.color else Color3.fromRGB(44, 50, 62),
			textSize = 10,
			parent = pillRow,
			zIndex = 29,
			onClick = function()
				EffectsController.playSound(if isOn then "ToggleOff" else "ToggleOn")
				UiArrowTutorial.pointAt(nil)
				Net.get("UpdateCatchFilter"):FireServer(rarityName, not isOn)
			end,
		})
		pillBtn.LayoutOrder = idx
		if not isOn then
			pillBtn.TextColor3 = Palette.Colors.DarkMutedText
		end
	end
	yCursor += 30

	-- Row 3: Minimum Weight (kg) Auto-Skip Presets + Custom Numeric kg Input
	local weightRow = Instance.new("Frame")
	weightRow.Name = "WeightFilterRow"
	weightRow.Size = UDim2.new(1, -12, 0, 26)
	weightRow.Position = UDim2.new(0, 6, 0, yCursor)
	weightRow.BackgroundTransparency = 1
	weightRow.ZIndex = 28
	weightRow.Parent = catchFilterDrawer

	ChunkyUI.createLabel({
		name = "WeightLbl",
		text = "⚖ Min Weight:",
		size = UDim2.fromOffset(88, 24),
		position = UDim2.new(0, 2, 0, 1),
		textColor = Palette.Colors.SailCream,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = weightRow,
		zIndex = 29,
		stroke = true,
	})

	local wPresetBar = Instance.new("Frame")
	wPresetBar.Name = "WeightPresetBar"
	wPresetBar.Size = UDim2.new(1, -162, 1, 0)
	wPresetBar.Position = UDim2.new(0, 90, 0, 0)
	wPresetBar.BackgroundTransparency = 1
	wPresetBar.ZIndex = 29
	wPresetBar.Parent = weightRow

	local wpLay = Instance.new("UIListLayout")
	wpLay.FillDirection = Enum.FillDirection.Horizontal
	wpLay.VerticalAlignment = Enum.VerticalAlignment.Center
	wpLay.Padding = UDim.new(0, 4)
	wpLay.SortOrder = Enum.SortOrder.LayoutOrder
	wpLay.Parent = wPresetBar

	for idx, kgVal in ipairs(CatchFilter.WEIGHT_PRESETS) do
		local isAct = math.abs(cf.minWeight - kgVal) < 0.05
		local lbl = if kgVal == 0 then "Off" else (tostring(kgVal) .. "kg")
		local wb = ChunkyUI.createGlossyButton({
			name = "WeightPreset_" .. tostring(kgVal),
			text = lbl,
			size = UDim2.new(1 / #CatchFilter.WEIGHT_PRESETS, -4, 0, 22),
			color = if isAct then Palette.Colors.HeaderSky else Color3.fromRGB(44, 50, 62),
			textSize = 10,
			parent = wPresetBar,
			zIndex = 30,
			onClick = function()
				EffectsController.playSound("TabSwitch")
				UiArrowTutorial.pointAt(nil)
				Net.get("UpdateCatchFilter"):FireServer("MinWeight", kgVal)
			end,
		})
		wb.LayoutOrder = idx
		if not isAct then
			wb.TextColor3 = Palette.Colors.DarkMutedText
		end
	end

	-- Custom Weight Input Box (supports typing any exact kg value 0..1000!)
	local customWrap = Instance.new("Frame")
	customWrap.Name = "CustomWeightWrap"
	customWrap.Size = UDim2.fromOffset(66, 22)
	customWrap.Position = UDim2.new(1, 0, 0.5, 0)
	customWrap.AnchorPoint = Vector2.new(1, 0.5)
	customWrap.BackgroundColor3 = Palette.Colors.DarkCardBg
	customWrap.BorderSizePixel = 0
	customWrap.ZIndex = 29
	customWrap.Parent = weightRow
	ChunkyUI.addStroke(customWrap, 1.6, if cf.minWeight > 0 then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark)

	local customBox = Instance.new("TextBox")
	customBox.Name = "CustomWeightInput"
	customBox.Size = UDim2.new(1, -6, 1, 0)
	customBox.Position = UDim2.fromOffset(3, 0)
	customBox.BackgroundTransparency = 1
	customBox.PlaceholderText = "kg..."
	customBox.PlaceholderColor3 = Palette.Colors.DarkMutedText
	customBox.Text = if cf.minWeight > 0 then tostring(cf.minWeight) else ""
	customBox.TextColor3 = Palette.Colors.SailCream
	customBox.FontFace = Palette.Fonts.Body
	customBox.TextSize = 11
	customBox.ClearTextOnFocus = false
	customBox.ZIndex = 30
	customBox.Parent = customWrap
	customBox.FocusLost:Connect(function()
		local parsed = CatchFilter.sanitizeMinWeight(customBox.Text)
		if math.abs(parsed - cf.minWeight) >= 0.05 then
			EffectsController.playSound("TabSwitch")
			Net.get("UpdateCatchFilter"):FireServer("MinWeight", parsed)
		end
	end)
	yCursor += 29

	-- Row 4: Always-Keep Trophy Safety Chips + Smart High-Weight Warning
	local safeRow = Instance.new("Frame")
	safeRow.Name = "SafetyKeepRow"
	safeRow.Size = UDim2.new(1, -12, 0, 24)
	safeRow.Position = UDim2.new(0, 6, 0, yCursor)
	safeRow.BackgroundTransparency = 1
	safeRow.ZIndex = 28
	safeRow.Parent = catchFilterDrawer

	local sfLay = Instance.new("UIListLayout")
	sfLay.FillDirection = Enum.FillDirection.Horizontal
	sfLay.VerticalAlignment = Enum.VerticalAlignment.Center
	sfLay.Padding = UDim.new(0, 5)
	sfLay.SortOrder = Enum.SortOrder.LayoutOrder
	sfLay.Parent = safeRow

	local safetySpecs = {
		{ key = "KeepMutated", label = "✨ Mutated", on = cf.keepMutated, col = Color3.fromRGB(142, 74, 218) },
		{ key = "KeepGiants", label = "🐋 Giants", on = cf.keepGiants, col = Color3.fromRGB(224, 134, 42) },
		{ key = "KeepNewIndex", label = "📖 New Index", on = cf.keepNewIndex, col = Palette.Colors.Success },
	}
	for idx, sp in ipairs(safetySpecs) do
		local sb = ChunkyUI.createGlossyButton({
			name = "Safe_" .. sp.key,
			text = (if sp.on then "✓ " else "✗ ") .. sp.label,
			size = UDim2.fromOffset(98, 22),
			color = if sp.on then sp.col else Color3.fromRGB(44, 50, 62),
			textSize = 10,
			parent = safeRow,
			zIndex = 30,
			onClick = function()
				EffectsController.playSound(if sp.on then "ToggleOff" else "ToggleOn")
				Net.get("UpdateCatchFilter"):FireServer(sp.key, not sp.on)
			end,
		})
		sb.LayoutOrder = idx
		if not sp.on then
			sb.TextColor3 = Palette.Colors.DarkMutedText
		end
	end

	local bountyNote = ChunkyUI.createLabel({
		name = "BountySafeNote",
		text = if cf.minWeight > 15
			then "⚠ High Min kg: Shallow Dock fish rarely exceed 15kg!"
			else "🏆 Character Auto-Fish only (never filters Auto-Rods!)",
		size = UDim2.new(1, -312, 1, 0),
		textColor = if cf.minWeight > 15 then Color3.fromRGB(255, 206, 86) else Color3.fromRGB(162, 232, 186),
		textSize = 10,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = safeRow,
		zIndex = 29,
		stroke = true,
	})
	bountyNote.LayoutOrder = 4
	bountyNote.TextTruncate = Enum.TextTruncate.AtEnd

	yCursor += 28
	catchFilterDrawer.Size = UDim2.new(1, 0, 0, yCursor)
end

local function applyFishCardVisualState(entry: FishCardEntry)
	entry.card.BackgroundColor3 = if entry.isSelected then Palette.Colors.CardHoverBg else Palette.Colors.DarkInnerBg
	entry.lockBtn.Text = if entry.isLocked then "🔒" else "🔓"
	entry.lockBtn.BackgroundColor3 = if entry.isLocked then Palette.Colors.HarborBrassDark else Palette.Colors.DarkCardBg

	if entry.isSelected then
		ChunkyUI.clearMutationGradient(entry.stroke)
		entry.stroke.Color = Palette.Colors.HarborBrass
		entry.stroke.Thickness = 3.0
	elseif entry.hasMut and entry.mutSource ~= nil then
		entry.stroke.Color = Color3.new(1, 1, 1)
		entry.stroke.Thickness = 2.6
		ChunkyUI.applyMutationGradient(entry.stroke, entry.mutSource, { rotation = 25, speed = 1.35 })
	elseif entry.isLocked then
		ChunkyUI.clearMutationGradient(entry.stroke)
		entry.stroke.Color = Palette.Colors.HeaderGold
		entry.stroke.Thickness = 2.4
	else
		ChunkyUI.clearMutationGradient(entry.stroke)
		entry.stroke.Color = Palette.Colors.OutlineDark
		entry.stroke.Thickness = 2.0
	end
end

local function updateFishFooter(state: any)
	if not fishFooterHolder or not totalValueLbl or not primaryBtn or not secondaryBtn or not lockRareBtn then
		return
	end
	local disabledCol = Color3.fromRGB(48, 54, 68)
	local selectedItem: any = nil
	if selectedUid then
		for _, item in ipairs(state.bagContents or {}) do
			if type(item) == "table" and item.uid == selectedUid then
				selectedItem = item
				break
			end
		end
		if not selectedItem then
			selectedUid = nil
		end
	end

	-- Update bottom selection / value summary line
	if selectedItem then
		local selFish = FishConfig.ById[selectedItem.fishId]
		local selName = if selFish then selFish.displayName else tostring(selectedItem.fishId)
		local selMut = formatMutTag(selectedItem)
		totalValueLbl.Text = string.format(
			"Selected: %s%s • %s • %s",
			selMut,
			selName,
			Format.weight(selectedItem.weight or 0),
			Format.money(selectedItem.value or 0)
		)
		totalValueLbl.TextColor3 = Palette.Colors.HarborBrass
		quickLockBtn.Visible = true
		quickLockBtn.Text = if selectedItem.locked then "🔓 Unlock" else "🔒 Lock"
		quickLockBtn.BackgroundColor3 = if selectedItem.locked then Palette.Colors.SlateSilver else Palette.Colors.HeaderGold
	else
		local shownNote = if cachedFilteredCount ~= cachedAllFishCount
			then string.format(" (Showing %d/%d)", cachedFilteredCount, cachedAllFishCount)
			else ""
		totalValueLbl.Text = string.format("Bag Value: %s%s", Format.money(cachedBagTotalValue), shownNote)
		totalValueLbl.TextColor3 = Palette.Colors.Success
		quickLockBtn.Visible = false
	end

	-- Stall-Only Stocking / Quick-Sell Buttons (strictly hidden away from Market Stall / Coral Bay Sell Stall!)
	local stallMode = computeStallMode(state)
	lastStallMode = stallMode
	local hasFish = cachedAllFishCount > 0

	if stallMode == "Coral" then
		lockRareBtn.Size = UDim2.new(0.28, 0, 0, 36)
		primaryBtn.Visible = true
		primaryBtn.Text = "SELL ALL (70%)"
		primaryBtn.BackgroundColor3 = if hasFish then Palette.Colors.HeaderGold else disabledCol
		primaryBtn.Size = UDim2.new(0.69, 0, 0, 36)
		primaryBtn.Position = UDim2.new(0.30, 0, 0.5, 0)
		secondaryBtn.Visible = false
		if stallHintLbl then
			stallHintLbl.Visible = false
		end
	elseif stallMode == "Market" then
		lockRareBtn.Size = UDim2.new(0.28, 0, 0, 36)
		primaryBtn.Visible = true
		primaryBtn.Text = "STOCK ALL"
		primaryBtn.BackgroundColor3 = if hasFish then Palette.Colors.Success else disabledCol
		primaryBtn.Size = UDim2.new(0.36, 0, 0, 36)
		primaryBtn.Position = UDim2.new(0.30, 0, 0.5, 0)
		secondaryBtn.Visible = true
		secondaryBtn.Text = if selectedUid then "STOCK SELECTED" else "STOCK TOP"
		secondaryBtn.BackgroundColor3 = if hasFish then Palette.Colors.DockWood else disabledCol
		if stallHintLbl then
			stallHintLbl.Visible = false
		end
	else
		-- Away from Market Stall: hide stocking buttons cleanly!
		lockRareBtn.Size = UDim2.new(0.34, 0, 0, 36)
		primaryBtn.Visible = false
		secondaryBtn.Visible = false
		if stallHintLbl then
			stallHintLbl.Visible = true
			if selectedUid then
				stallHintLbl.Text = "⚡ Tap Hotbar [2–5] (or press 2–5) to assign fish"
				stallHintLbl.TextColor3 = Palette.Colors.HarborBrass
			else
				stallHintLbl.Text = "🏪 Walk to your Market Stall to stock & sell fish"
				stallHintLbl.TextColor3 = Palette.Colors.DarkMutedText
			end
		end
	end
end

local function refreshHotbarTray(state: any)
	if not hotbarTray or #hotbarSlotsUI < 5 then
		return
	end
	local showTray = (activeTab == "Fish" or activeTab == "Rods")
	hotbarTray.Visible = showTray
	if not showTray then
		return
	end

	local isRodsTab = (activeTab == "Rods")
	hotbarTray.Position = if isRodsTab then UDim2.new(0, 0, 1, -76) else UDim2.new(0, 0, 1, -142)

	-- Contextual header hint (unless an error toast is actively flashing)
	if os.clock() >= hotbarErrorFlashUntil then
		if isRodsTab then
			if selectedRodId and selectedRodId ~= state.equippedRod then
				hotbarHintLbl.Text = "Tap Slot [1] (or EQUIP) to place selected Rod into Slot 1!"
				hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
			else
				hotbarHintLbl.Text = "Slot [1] is locked to your Fishing Rod • Equip any Rod above!"
				hotbarHintLbl.TextColor3 = Palette.Colors.SeafoamRim
			end
		elseif selectedUid then
			hotbarHintLbl.Text = "Tap Slot [2–5] (or press 2–5) to place selected fish!"
			hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
		elseif selectedHotbarSlot then
			hotbarHintLbl.Text = string.format("Slot [%d] selected — tap another Slot [2–5] to swap, or × to clear!", selectedHotbarSlot)
			hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
		else
			hotbarHintLbl.Text = "Slot [1] Rod 🔒 • Tap a Fish then Slot [2–5] to assign!"
			hotbarHintLbl.TextColor3 = Palette.Colors.DarkMutedText
		end
	end

	-- Slot [1]: Permanently locked to Equipped Fishing Rod (real 3D Rod Model cached by rodId + rodLvl!)
	local rodInfo = RodsConfig.ById[state.equippedRod] or RodsConfig.List[1]
	local rodLevels = state.rodLevels or {}
	local rodLvl = math.clamp(math.floor(tonumber(rodLevels[rodInfo.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
	local s1 = hotbarSlotsUI[1]
	s1.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
	s1.iconLbl.Visible = false
	s1.vp.Visible = true
	local rodKey = "Rod::" .. rodInfo.id .. "::" .. tostring(rodLvl)
	if s1.lastFishKey ~= rodKey then
		s1.lastFishKey = rodKey
		local rodModel = RodModelBuilder.buildShowcaseModel(rodInfo.id, rodLvl, false)
		ChunkyUI.setViewportModel(s1.vp, rodModel, Vector3.new(0.86, 0.34, -0.38).Unit, 1.24)
	end
	s1.lockOrClearLbl.Visible = true
	s1.lockOrClearLbl.Text = "🔒"
	s1.dimOverlay.Visible = false
	local rodShort = rodInfo.displayName:match("^%S+") or "Rod"
	if rodLvl >= RodsConfig.MaxUpgradeLevel then
		s1.subLbl.Text = rodShort .. " ★"
		s1.subLbl.TextColor3 = Palette.Colors.HarborBrass
	elseif rodLvl > 1 then
		s1.subLbl.Text = string.format("%s L%d", rodShort, rodLvl)
		s1.subLbl.TextColor3 = Palette.Colors.SeafoamRim
	else
		s1.subLbl.Text = rodShort
		s1.subLbl.TextColor3 = rodInfo.accentColor
	end
	if isRodsTab then
		local rodReady = (selectedRodId ~= nil and selectedRodId ~= state.equippedRod)
		s1.stroke.Color = if rodReady then Palette.Colors.HarborBrass else Palette.Colors.HeaderSky
		s1.stroke.Thickness = if rodReady then 3.0 else 2.4
		s1.innerRimStroke.Color = if rodReady then Palette.Colors.HarborBrass else Palette.Colors.SeafoamRim
		s1.innerRimStroke.Transparency = 0.15
		s1.numTag.TextColor3 = Palette.Colors.HarborBrass
	else
		s1.stroke.Color = Palette.Colors.PixelBorder
		s1.stroke.Thickness = 2.0
		s1.innerRimStroke.Color = Palette.Colors.PixelBorder
		s1.innerRimStroke.Transparency = 0.35
		s1.numTag.TextColor3 = Palette.Colors.DarkMutedText
	end

	-- Slots [2..5]: Player-assigned fish from state.hotbarSlots["2".."5"] (cached 3D ViewportFrames — zero reload!)
	local fishByUid: { [string]: any } = {}
	for _, f in ipairs(state.bagContents or {}) do
		if type(f) == "table" and type(f.uid) == "string" and type(f.fishId) == "string" then
			fishByUid[f.uid] = f
		end
	end
	local assigned = if type(state.hotbarSlots) == "table" then state.hotbarSlots else {}
	local isTargetingFishSlot = (not isRodsTab) and (selectedUid ~= nil)

	for idx = 2, 5 do
		local slot = hotbarSlotsUI[idx]
		local uid = assigned[tostring(idx)]
		local fish = if type(uid) == "string" then fishByUid[uid] else nil
		local isPickedSlot = (not isRodsTab) and (selectedHotbarSlot == idx)

		slot.dimOverlay.Visible = isRodsTab

		if fish then
			local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
			local mutId = getPrimaryMutationId(fish)
			local mutSource: any = if type(fish.mutations) == "table" and #fish.mutations > 0 then fish.mutations else mutId
			local fishKey = fish.fishId .. "::" .. tostring(mutId or "")

			slot.fishUid = fish.uid
			slot.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
			ChunkyUI.clearMutationGradient(slot.innerRimStroke)
			ChunkyUI.clearMutationGradient(slot.subLbl)
			if mutId then
				slot.innerRimStroke.Color = Color3.new(1, 1, 1)
				slot.innerRimStroke.Thickness = 1.8
				slot.innerRimStroke.Transparency = 0.08
				ChunkyUI.applyMutationGradient(slot.innerRimStroke, mutSource, { rotation = 22, speed = 1.4 })
			else
				slot.innerRimStroke.Color = tier.color
				slot.innerRimStroke.Thickness = 1.4
				slot.innerRimStroke.Transparency = 0.25
			end
			slot.iconLbl.Visible = false
			slot.vp.Visible = true
			if slot.lastFishKey ~= fishKey then
				slot.lastFishKey = fishKey
				ChunkyUI.setViewportFish(slot.vp, fish.fishId, false, mutId)
			end
			slot.subLbl.Text = (if SizeTiers.classify(fish.fishId, tonumber(fish.weight)) then "🐋 " else "") .. Format.weight(fish.weight or 1)
			if mutId then
				slot.subLbl.TextColor3 = Color3.new(1, 1, 1)
				ChunkyUI.applyMutationGradient(slot.subLbl, mutSource, { rotation = 10, speed = 1.45 })
			else
				slot.subLbl.TextColor3 = tier.color
			end
			if slot.clearBtn then
				slot.clearBtn.Visible = not isRodsTab
			end
		else
			slot.fishUid = nil
			slot.lastFishKey = nil
			slot.btn.BackgroundColor3 = Palette.Colors.DarkInnerBg
			ChunkyUI.clearMutationGradient(slot.innerRimStroke)
			ChunkyUI.clearMutationGradient(slot.subLbl)
			slot.innerRimStroke.Color = Palette.Colors.PixelBorder
			slot.innerRimStroke.Thickness = 1.4
			slot.innerRimStroke.Transparency = 0.55
			slot.vp.Visible = false
			slot.iconLbl.Visible = true
			slot.iconLbl.Text = if isTargetingFishSlot then "+" else "·"
			slot.iconLbl.TextColor3 = if isTargetingFishSlot then Palette.Colors.SeafoamRim else Palette.Colors.PixelBorder
			slot.subLbl.Text = if isTargetingFishSlot then "PLACE" else ""
			slot.subLbl.TextColor3 = Palette.Colors.SeafoamRim
			if slot.clearBtn then
				slot.clearBtn.Visible = false
			end
		end

		if isPickedSlot then
			slot.stroke.Color = Palette.Colors.HarborBrass
			slot.stroke.Thickness = 3.0
			slot.numTag.TextColor3 = Palette.Colors.HarborBrass
		elseif isTargetingFishSlot then
			slot.stroke.Color = Palette.Colors.SeafoamRim
			slot.stroke.Thickness = 2.6
			slot.numTag.TextColor3 = Palette.Colors.SeafoamRim
		elseif selectedHotbarSlot ~= nil and not isRodsTab then
			slot.stroke.Color = Palette.Colors.HeaderSky
			slot.stroke.Thickness = 2.4
			slot.numTag.TextColor3 = Palette.Colors.HeaderSky
		else
			slot.stroke.Color = Palette.Colors.OutlineDark
			slot.stroke.Thickness = 2.0
			slot.numTag.TextColor3 = Palette.Colors.SailCream
		end
	end
end

local function updateFishSelectionInPlace(state: any)
	for uid, entry in pairs(fishCardCache) do
		local nextSel = (selectedUid ~= nil and uid == selectedUid)
		if entry.isSelected ~= nextSel then
			entry.isSelected = nextSel
			applyFishCardVisualState(entry)
		end
	end
	updateFishFooter(state)
	refreshHotbarTray(state)
end

local function createCachedFishCard(item: any): FishCardEntry
	local uid = tostring(item.uid)
	local fish = FishConfig.ById[item.fishId]
	local tier = RarityConfig.Tiers[item.rarity] or RarityConfig.Tiers.Common
	local isLocked = item.locked == true
	local isHighTier = (item.rarity == "Epic" or item.rarity == "Legendary" or item.rarity == "Mythic")
	local isMythic = (item.rarity == "Mythic")
	local giantInfo = SizeTiers.classify(item.fishId, tonumber(item.weight))
	local mutId = getPrimaryMutationId(item)
	local mutSource: any = if type(item.mutations) == "table" and #item.mutations > 0 then item.mutations else mutId
	local fishKey = tostring(item.fishId) .. "::" .. tostring(mutId or "")

	local card = Instance.new("TextButton")
	card.Name = "FishCard_" .. uid
	card.Size = UDim2.fromOffset(112, 124)
	card.BackgroundColor3 = Palette.Colors.DarkInnerBg
	card.BorderSizePixel = 0
	card.Text = ""
	card.AutoButtonColor = false
	card.ZIndex = 27
	card.Parent = fishGridScroll
	local cardStroke = ChunkyUI.addStroke(card, 2.0, Palette.Colors.OutlineDark)

	ChunkyUI.addCardAura(card, tier.color, {
		sunburst = true,
		slash = isHighTier,
		rainbow = isMythic,
		rarity = item.rarity,
		spinSpeed = if isMythic then 34 elseif isHighTier then 26 else 20,
		zIndex = 27,
	})

	-- Top-left pixel rank chip
	local rankTag = ChunkyUI.createLabel({
		name = "RankTag",
		text = "#1",
		size = UDim2.fromOffset(28, 16),
		position = UDim2.new(0, 5, 0, 5),
		textColor = Palette.Colors.SailCream,
		textSize = 9,
		font = Palette.Fonts.Heading,
		parent = card,
		zIndex = 30,
		stroke = true,
	})
	rankTag.BackgroundTransparency = 0.12
	rankTag.BackgroundColor3 = Palette.Colors.DarkPanelBg
	ChunkyUI.addStroke(rankTag, 1.4, Palette.Colors.OutlineDark)

	-- Hotbar assignment chip ("HB #2".."HB #5") next to rank chip!
	local hotbarBadge = ChunkyUI.createLabel({
		name = "HotbarBadge",
		text = "HB #2",
		size = UDim2.fromOffset(38, 16),
		position = UDim2.new(0, 36, 0, 5),
		textColor = Palette.Colors.DarkPanelBg,
		textSize = 8,
		font = Palette.Fonts.Heading,
		parent = card,
		zIndex = 31,
		stroke = false,
	})
	hotbarBadge.BackgroundTransparency = 0
	hotbarBadge.BackgroundColor3 = Palette.Colors.HarborBrass
	ChunkyUI.addStroke(hotbarBadge, 1.4, Palette.Colors.OutlineDark)
	hotbarBadge.Visible = false

	-- Mutation / Giant mini badge right under rank chip if present
	if giantInfo or mutId then
		local badgeText = (if mutId then "★" else "") .. (if giantInfo then "🐋" else "")
		local tagLbl = ChunkyUI.createLabel({
			name = "SpecialTag",
			text = badgeText,
			size = UDim2.fromOffset(28, 16),
			position = UDim2.new(0, 5, 0, 24),
			textColor = if mutId then Color3.new(1, 1, 1) elseif giantInfo then giantInfo.color else Palette.Colors.HarborBrass,
			textSize = 11,
			parent = card,
			zIndex = 30,
			stroke = true,
		})
		tagLbl.BackgroundTransparency = 0.22
		tagLbl.BackgroundColor3 = Palette.Colors.DarkInnerBg
		ChunkyUI.addCorner(tagLbl, UDim.new(0, 5))
		if mutId then
			ChunkyUI.applyMutationGradient(tagLbl, mutSource, { rotation = 12, speed = 1.45 })
		end
	end

	-- Center 3D MagicaVoxel Fish Viewport (built ONCE per caught fish uid — NEVER reloaded on click or lock!)
	local vp = ChunkyUI.createFishViewport({
		parent = card,
		fishId = item.fishId,
		mutationId = mutId,
		size = UDim2.fromScale(0.95, 0.64),
		position = UDim2.fromScale(0.5, 0.38),
		anchorPoint = Vector2.new(0.5, 0.5),
		silhouette = false,
		zIndex = 29,
		zoomMult = 1.25,
	})

	-- Crisp Flat Pixel Bottom Nameplate Scrim (Fish Name + Rarity & Value)
	local scrim = Instance.new("Frame")
	scrim.Name = "CardScrim"
	scrim.Size = UDim2.new(1, -8, 0, 40)
	scrim.Position = UDim2.new(0, 4, 1, -44)
	scrim.BackgroundColor3 = Palette.Colors.DarkInnerBg
	scrim.BackgroundTransparency = 0.14
	scrim.BorderSizePixel = 0
	scrim.ZIndex = 30
	scrim.Parent = card
	ChunkyUI.addStroke(scrim, 1.4, Palette.Colors.OutlineDark)

	local nameLbl = ChunkyUI.createLabel({
		name = "FishName",
		text = if fish then fish.displayName else tostring(item.fishId),
		size = UDim2.new(1, -6, 0, 20),
		position = UDim2.new(0, 3, 0, 1),
		textColor = if mutId then Color3.new(1, 1, 1) else Palette.Colors.SailCream,
		textSize = 11,
		parent = scrim,
		zIndex = 31,
		stroke = true,
	})
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	if mutId then
		ChunkyUI.applyMutationGradient(nameLbl, mutSource, { rotation = 8, speed = 1.35 })
	end

	local metaLbl = ChunkyUI.createLabel({
		name = "FishMeta",
		text = string.format("%s • %s", tier.displayName, Format.money(item.value or 0)),
		size = UDim2.new(1, -6, 0, 17),
		position = UDim2.new(0, 3, 0, 21),
		textColor = tier.color,
		textSize = 10,
		parent = scrim,
		zIndex = 31,
		stroke = true,
	})
	metaLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local entry: FishCardEntry = {
		uid = uid,
		fishKey = fishKey,
		card = card,
		stroke = cardStroke,
		rankTag = rankTag,
		hotbarBadge = hotbarBadge,
		lockBtn = nil :: any,
		nameLbl = nameLbl,
		metaLbl = metaLbl,
		vp = vp,
		isLocked = isLocked,
		isSelected = false,
		hasMut = mutId ~= nil,
		mutSource = mutSource,
	}

	-- Top-right clickable 🔒 Lock toggle button (reads live entry.isLocked; ZERO card rebuild!)
	local lockBtn = ChunkyUI.createGlossyButton({
		name = "LockBtn",
		text = if isLocked then "🔒" else "🔓",
		size = UDim2.fromOffset(26, 24),
		position = UDim2.new(1, -5, 0, 5),
		anchorPoint = Vector2.new(1, 0),
		color = if isLocked then Palette.Colors.HarborBrassDark else Palette.Colors.DarkCardBg,
		textSize = 12,
		cornerRadius = UDim.new(0, 6),
		parent = card,
		zIndex = 31,
		onClick = function()
			if pendingCoachLockUid == uid then
				pendingCoachLockUid = nil
				UiArrowTutorial.pointAt(nil)
			end
			local nextLocked = not entry.isLocked
			entry.isLocked = nextLocked
			-- Optimistically sync local bag state so RareSaleGuard never sees stale locked=false!
			local stNow = State.get()
			if type(stNow.bagContents) == "table" then
				for _, bf in ipairs(stNow.bagContents) do
					if type(bf) == "table" and bf.uid == uid then
						bf.locked = nextLocked
						break
					end
				end
			end
			applyFishCardVisualState(entry)
			EffectsController.playSound(if nextLocked then "FishLock" else "FishUnlock")
			Net.get("ToggleFishLock"):FireServer(uid)
		end,
	})
	entry.lockBtn = lockBtn
	UiArrowTutorial.registerTarget("FishLockBtn_" .. uid, lockBtn, "Left", "LOCK!")

	-- Crisp hover feedback (reads live entry state so it never goes stale!)
	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = card
	card.MouseEnter:Connect(function()
		TweenService:Create(cardScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.03 }):Play()
		if not entry.isSelected and not entry.hasMut then
			cardStroke.Color = Palette.Colors.PixelCorner
		end
	end)
	card.MouseLeave:Connect(function()
		TweenService:Create(cardScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		applyFishCardVisualState(entry)
	end)

	-- Zero-reload selection click: updates borders, footer & hotbar target glow IN-PLACE!
	card.Activated:Connect(function()
		EffectsController.playSound("TabSwitch")
		selectedHotbarSlot = nil
		selectedUid = if selectedUid == uid then nil else uid
		updateFishSelectionInPlace(State.get())
	end)

	applyFishCardVisualState(entry)
	return entry
end

function BagController.refresh(state: any)
	if not panelHandle or not fishGridScroll or not listScroll then
		return
	end
	lastBagSignature = computeBagSignature(state)

	-- Clean Dark Voxel category tab styling
	local tabAccentById: { [string]: Color3 } = {
		Fish = Palette.Colors.HeaderSky,
		Rods = Palette.Colors.DockWood,
		Boats = Palette.Colors.Success,
		Gear = Palette.Colors.HeaderPurple,
		Titles = Palette.Colors.HeaderGold,
	}
	local hasNewTitle = Players.LocalPlayer:GetAttribute("HasNewTitle") == true
	for tId, btn in pairs(tabButtons) do
		ChunkyUI.styleTabButton(btn, tId == activeTab, tabAccentById[tId] or Palette.Colors.HeaderSky, "Bottom")
		if tId == "Titles" then
			ChunkyUI.setTabDot(btn, hasNewTitle and activeTab ~= "Titles", Palette.Colors.Success)
		end
	end

	local cap = math.max(1, tonumber(state.bagCapacity) or 5)
	local bagCount = tonumber(state.bagCount) or 0
	panelHandle.titleLabel.Text = string.format("Inventory  (%d / %d)", bagCount, cap)

	local isFishTab = (activeTab == "Fish")
	fishControlsRow.Visible = isFishTab
	if fishActionRow then
		fishActionRow.Visible = isFishTab
	end
	fishFooterHolder.Visible = isFishTab
	fishGridScroll.Visible = isFishTab
	listScroll.Visible = not isFishTab

	local drawerH = 0
	if isFishTab and catchFilterExpanded then
		catchFilterDrawer.Visible = true
		rebuildCatchFilterDrawer(state)
		drawerH = catchFilterDrawer.Size.Y.Offset + 6
	else
		catchFilterDrawer.Visible = false
	end

	local isRodsTab = (activeTab == "Rods")
	if isFishTab then
		local topOffset = 42 + 62 + drawerH
		fishGridScroll.Position = UDim2.new(0, 0, 0, topOffset)
		fishGridScroll.Size = UDim2.new(1, 0, 1, -(topOffset + 148))
	elseif isRodsTab then
		listScroll.Position = UDim2.new(0, 0, 0, 42)
		listScroll.Size = UDim2.new(1, 0, 1, -124)
	else
		listScroll.Position = UDim2.new(0, 0, 0, 42)
		listScroll.Size = UDim2.new(1, 0, 1, -44)
	end

	local prevFishScroll = fishGridScroll.CanvasPosition
	local prevListScroll = listScroll.CanvasPosition
	-- Zero-Reload Fish Cache: NEVER destroy fishGridScroll cards here! Only clear listScroll when rendering non-Fish tabs.
	if not isFishTab then
		clearContainerChildren(listScroll)
	end
	local disabledCol = Color3.fromRGB(48, 54, 68)

	if activeTab == "Fish" then
		-- Style rarity filter pills
		for _, rName in ipairs(RARITY_FILTERS) do
			local pill = rarityPillButtons[rName]
			if pill then
				local isAct = (activeRarityFilter == rName)
				local col = if rName == "All"
					then Palette.Colors.HeaderSky
					else (RarityConfig.Tiers[rName] and RarityConfig.Tiers[rName].color or Palette.Colors.SlateSilver)
				pill.BackgroundColor3 = if isAct then col else Palette.Colors.DarkCardBg
				pill.TextColor3 = if isAct then Palette.Colors.SailCream else Palette.Colors.DarkMutedText
				for _, ch in ipairs(pill:GetChildren()) do
					if ch:IsA("UIStroke") and ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
						ch.Color = if isAct then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark
						ch.Thickness = if isAct then 2.4 else 1.8
					end
				end
			end
		end

		if weightFilterBtn then
			weightFilterBtn.Text = if activeWeightFilter == "All"
				then "⚖ Weight: All"
				elseif activeWeightFilter == "Giants" then "🐋 Giants Only"
				else ("⚖ Weight: " .. activeWeightFilter)
			weightFilterBtn.BackgroundColor3 = if activeWeightFilter == "All" then Palette.Colors.DarkCardBg else Palette.Colors.HeaderSky
		end
		sortCycleBtn.Text = "⇅ " .. activeSortMode
		local filterIsOn = CatchFilter.isActive(state.catchFilter)
		if catchFilterExpanded then
			catchFilterToggleBtn.Text = "🎯 Hide Filter"
			catchFilterToggleBtn.BackgroundColor3 = Palette.Colors.HeaderGold
		elseif filterIsOn then
			catchFilterToggleBtn.Text = "🎯 Filter (ON)"
			catchFilterToggleBtn.BackgroundColor3 = Palette.Colors.HarborBrassDark
		else
			catchFilterToggleBtn.Text = "🎯 Catch Filter"
			catchFilterToggleBtn.BackgroundColor3 = Palette.Colors.DarkCardBg
		end

		-- Gather all fish and compute canonical value rank (#1..#N matching Flex Hotbar top-4!)
		local raw = state.bagContents or {}
		local allFish = {}
		local totalValue = 0
		for _, item in ipairs(raw) do
			if type(item) == "table" and type(item.fishId) == "string" then
				table.insert(allFish, item)
				totalValue += tonumber(item.value) or 0
			end
		end
		table.sort(allFish, function(a, b)
			return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
		end)
		local valueRankByUid: { [string]: number } = {}
		for rank, item in ipairs(allFish) do
			if type(item.uid) == "string" then
				valueRankByUid[item.uid] = rank
			end
		end

		-- Apply rarity + weight filter + live header search filters
		local filtered = {}
		for _, item in ipairs(allFish) do
			local fishDef = FishConfig.ById[item.fishId]
			local displayName = if fishDef then fishDef.displayName else tostring(item.fishId)
			local tier = RarityConfig.Tiers[item.rarity] or RarityConfig.Tiers.Common
			local rMatch = (activeRarityFilter == "All") or (item.rarity == activeRarityFilter)
			local wVal = tonumber(item.weight) or 0
			local wMatch = true
			if activeWeightFilter == "5kg+" then
				wMatch = wVal >= 5
			elseif activeWeightFilter == "15kg+" then
				wMatch = wVal >= 15
			elseif activeWeightFilter == "50kg+" then
				wMatch = wVal >= 50
			elseif activeWeightFilter == "Giants" then
				wMatch = SizeTiers.classify(item.fishId, wVal) ~= nil
			end
			local sMatch = matchesSearch(displayName .. " " .. tier.displayName .. " " .. formatMutTag(item) .. " " .. Format.weight(wVal))
			if rMatch and wMatch and sMatch then
				table.insert(filtered, item)
			end
		end

		-- Sort according to activeSortMode (supports Value, Rarity, Weight ↓ Heaviest, Weight ↑ Lightest!)
		table.sort(filtered, function(a, b)
			if activeSortMode == "Rarity" then
				local ta = (RarityConfig.Tiers[a.rarity] and RarityConfig.Tiers[a.rarity].tierIndex) or 0
				local tb = (RarityConfig.Tiers[b.rarity] and RarityConfig.Tiers[b.rarity].tierIndex) or 0
				if ta ~= tb then
					return ta > tb
				end
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			elseif activeSortMode == "Weight ↓" then
				local wa = tonumber(a.weight) or 0
				local wb = tonumber(b.weight) or 0
				if math.abs(wa - wb) > 0.001 then
					return wa > wb
				end
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			elseif activeSortMode == "Weight ↑" then
				local wa = tonumber(a.weight) or 0
				local wb = tonumber(b.weight) or 0
				if math.abs(wa - wb) > 0.001 then
					return wa < wb
				end
				return (tonumber(a.value) or 0) < (tonumber(b.value) or 0)
			else
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			end
		end)

		if #allFish == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "Your Fish Bag is empty!\nFace open water at your pier & cast your rod."
		elseif #filtered == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No fish match this filter.\nTry switching Rarity to 'All' or clearing the search bar."
		else
			emptyLbl.Visible = false
		end

		-- Build fast lookup of which fish uids are assigned to hotbar slots 2..5
		local hotbarSlotByUid: { [string]: number } = {}
		if type(state.hotbarSlots) == "table" then
			for slotIdx = 2, 5 do
				local hUid = state.hotbarSlots[tostring(slotIdx)]
				if type(hUid) == "string" and hUid ~= "" then
					hotbarSlotByUid[hUid] = slotIdx
				end
			end
		end

		-- Prune cached fish cards that are no longer in bagContents (sold/stocked/deposited)
		local ownedUids: { [string]: boolean } = {}
		for _, item in ipairs(allFish) do
			if type(item.uid) == "string" then
				ownedUids[item.uid] = true
			end
		end
		for cachedUid, cachedEntry in pairs(fishCardCache) do
			if not ownedUids[cachedUid] then
				if cachedEntry.card and cachedEntry.card.Parent then
					cachedEntry.card:Destroy()
				end
				fishCardCache[cachedUid] = nil
			end
		end

		-- Update or create cached fish cards IN-PLACE (ZERO 3D ViewportFrame reloads on click, lock, sort, or filter!)
		local visibleUids: { [string]: boolean } = {}
		local selectedItem: any = nil
		for i, item in ipairs(filtered) do
			local uid = tostring(item.uid)
			local isLocked = item.locked == true
			local isSel = (selectedUid ~= nil and uid == selectedUid)
			local valRank = valueRankByUid[uid] or i
			if isSel then
				selectedItem = item
			end
			visibleUids[uid] = true

			local entry = fishCardCache[uid]
			local mutId = getPrimaryMutationId(item)
			local fishKey = tostring(item.fishId) .. "::" .. tostring(mutId or "")
			if not entry or entry.fishKey ~= fishKey or not entry.card.Parent then
				if entry and entry.card and entry.card.Parent then
					entry.card:Destroy()
				end
				entry = createCachedFishCard(item)
				fishCardCache[uid] = entry
			end

			entry.card.Visible = true
			entry.card.LayoutOrder = i
			entry.isLocked = isLocked
			entry.isSelected = isSel
			entry.rankTag.Text = "#" .. tostring(valRank)
			entry.rankTag.TextColor3 = if valRank <= 4 then Palette.Colors.HarborBrass else Palette.Colors.SailCream

			local hbSlot = hotbarSlotByUid[uid]
			if hbSlot then
				entry.hotbarBadge.Visible = true
				entry.hotbarBadge.Text = "HB #" .. tostring(hbSlot)
			else
				entry.hotbarBadge.Visible = false
			end

			local tier = RarityConfig.Tiers[item.rarity] or RarityConfig.Tiers.Common
			entry.metaLbl.Text = string.format("%s • %s", tier.displayName, Format.money(item.value or 0))
			applyFishCardVisualState(entry)

			if pendingCoachLockUid == uid then
				if isLocked then
					pendingCoachLockUid = nil
					UiArrowTutorial.pointAt(nil)
				else
					UiArrowTutorial.pointAt("FishLockBtn_" .. uid, "LOCK!")
				end
			end
		end

		-- Hide owned cards that do not match current search/filter without destroying their 3D ViewportFrames
		for cachedUid, cachedEntry in pairs(fishCardCache) do
			if not visibleUids[cachedUid] then
				cachedEntry.card.Visible = false
			end
		end

		if not selectedItem then
			selectedUid = nil
		end

		cachedBagTotalValue = totalValue
		cachedFilteredCount = #filtered
		cachedAllFishCount = #allFish
		updateFishFooter(state)

		if recalcFishGrid then
			recalcFishGrid()
		end
	elseif activeTab == "Rods" then
		emptyLbl.Visible = false
		local order = 0
		local money = tonumber(state.money) or 0
		local pearls = tonumber(state.pearls) or 0
		local rodLevels = state.rodLevels or {}

		local eqId = tostring(state.equippedRod or "StarterRod")
		local eqLvl = math.clamp(math.floor(tonumber(rodLevels[eqId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
		local eqStats = RodsConfig.getRodStats(eqId, eqLvl)
		local activeBoost = state.activeLuckBoost
		local potBonus = if type(activeBoost) == "table" and (tonumber(activeBoost.expiresAt) or 0) > os.time()
			then math.max(0, tonumber(activeBoost.bonus) or 0)
			else 0
		order += 1
		local luckBanner = ChunkyUI.createPanel({
			name = "TotalLuckBanner",
			size = UDim2.new(1, -8, 0, 38),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkInnerBg,
			cornerRadius = UDim.new(0, 10),
			strokeColor = if potBonus > 0 then Palette.Colors.Success else Palette.Colors.HeaderSky,
			strokeThickness = 2.0,
			parent = listScroll,
			zIndex = 27,
		})
		luckBanner.LayoutOrder = order
		local potStr = if potBonus > 0 then string.format(" (+%.2f 🧪 Potion!)", potBonus) else ""
		ChunkyUI.createLabel({
			name = "LuckText",
			text = string.format("🍀 Total Luck: x%.2f%s  •  Equip or permanently upgrade owned rods below!", eqStats.luck + potBonus, potStr),
			size = UDim2.new(1, -16, 1, 0),
			position = UDim2.new(0, 8, 0, 0),
			textColor = if potBonus > 0 then Color3.fromRGB(142, 255, 178) else Palette.Colors.SeafoamRim,
			textSize = 12,
			parent = luckBanner,
			zIndex = 28,
			stroke = true,
		})

		local ownedRods = {}
		for _, rod in ipairs(RodsConfig.List) do
			if state.rods and state.rods[rod.id] and matchesSearch(rod.displayName) then
				table.insert(ownedRods, rod)
			end
		end
		table.sort(ownedRods, function(a, b)
			local aEq = (state.equippedRod == a.id)
			local bEq = (state.equippedRod == b.id)
			if aEq ~= bEq then
				return aEq
			end
			return a.order < b.order
		end)

		for _, rod in ipairs(ownedRods) do
			order += 1
			local eq = state.equippedRod == rod.id
			local rLvl = math.clamp(math.floor(tonumber(rodLevels[rod.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			local rStats = RodsConfig.getRodStats(rod.id, rLvl)
			local rChallenge = RodsConfig.getCatchChallenge("Epic", rod.id, rLvl, false)
			local upgCost = RodsConfig.getUpgradeCost(rod.id, rLvl)
			local lvlBadge = if rLvl >= RodsConfig.MaxUpgradeLevel then " ★MAX" else string.format(" Lv.%d", rLvl)

			local isRodSel = (selectedRodId == rod.id)
			local row = ChunkyUI.createPanel({
				name = "RodRow_" .. rod.id,
				size = UDim2.new(1, -8, 0, 84),
				position = UDim2.new(0, 0, 0, 0),
				bgColor = if isRodSel then Palette.Colors.CardHoverBg else Palette.Colors.DarkCardBg,
				cornerRadius = UDim.new(0, 11),
				strokeColor = if eq then Palette.Colors.HarborBrass elseif isRodSel then Palette.Colors.SeafoamRim else Palette.Colors.OutlineDark,
				strokeThickness = if eq or isRodSel then 2.6 else 2.2,
				parent = listScroll,
				zIndex = 27,
			})
			row.LayoutOrder = order

			-- Tapping anywhere on the left info area selects this rod so you can also tap Slot [1] in the Hotbar tray to equip!
			local selectArea = Instance.new("TextButton")
			selectArea.Name = "SelectRodArea"
			selectArea.Size = UDim2.new(1, -196, 1, 0)
			selectArea.Position = UDim2.new(0, 0, 0, 0)
			selectArea.BackgroundTransparency = 1
			selectArea.Text = ""
			selectArea.ZIndex = 29
			selectArea.Parent = row
			selectArea.Activated:Connect(function()
				EffectsController.playSound("TabSwitch")
				selectedRodId = if selectedRodId == rod.id then nil else rod.id
				BagController.refresh(State.get())
			end)

			local titleLbl = ChunkyUI.createLabel({
				name = "Title",
				text = "🎣 " .. rod.displayName .. lvlBadge,
				size = UDim2.new(1, -196, 0, 22),
				position = UDim2.new(0, 12, 0, 6),
				textColor = if rLvl >= RodsConfig.MaxUpgradeLevel then Palette.Colors.HarborBrass else Palette.Colors.SailCream,
				textSize = 15,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
				stroke = true,
			})
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local subTxt: string
			local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))
			local upgLockMsg = if upgCost then Progression.describeLock("RodUpgrade", upgCost.nextLevel, playerLevel) else nil
			local autoLabel = if rChallenge.canAutoTap and rChallenge.autoTapInterval
				then string.format("🤖 Auto %.2fs/tap", rChallenge.autoTapInterval)
				else "Manual Tap"
			if upgCost then
				local nextStats = RodsConfig.getRodStats(rod.id, upgCost.nextLevel)
				local nextChallenge = RodsConfig.getCatchChallenge("Mythic", rod.id, upgCost.nextLevel, false)
				local curMythicCh = RodsConfig.getCatchChallenge("Mythic", rod.id, rLvl, false)
				subTxt = string.format(
					"Luck %.2f→%.2f • Power x%.2f→x%.2f • Mythic Hold %d%%→%d%% • %s%s",
					rStats.luck,
					nextStats.luck,
					curMythicCh.tapPower,
					nextChallenge.tapPower,
					curMythicCh.holdChancePct,
					nextChallenge.holdChancePct,
					autoLabel,
					if upgLockMsg then (" • 🔒 " .. upgLockMsg) else ""
				)
			else
				local curMythicCh = RodsConfig.getCatchChallenge("Mythic", rod.id, rLvl, false)
				subTxt = string.format(
					"Luck x%.2f • Power x%.2f • Mythic Hold %d%% • %s",
					rStats.luck,
					curMythicCh.tapPower,
					curMythicCh.holdChancePct,
					autoLabel
				)
			end
			local subLbl = ChunkyUI.createLabel({
				name = "Sub",
				text = subTxt,
				size = UDim2.new(1, -196, 0, 38),
				position = UDim2.new(0, 12, 0, 29),
				textColor = Palette.Colors.DarkMutedText,
				textSize = 11,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
			})
			subLbl.TextWrapped = true

			ChunkyUI.createGlossyButton({
				name = "EquipHandBtn",
				text = if eq then "IN HAND" else "EQUIP",
				size = UDim2.fromOffset(78, 42),
				position = UDim2.new(1, -106, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				color = if eq then disabledCol else Palette.Colors.HeaderSky,
				textSize = 12,
				parent = row,
				zIndex = 28,
				onClick = if eq then nil else function()
					selectedRodId = nil
					Net.get("EquipRod"):FireServer(rod.id)
				end,
			})

			if not upgCost then
				ChunkyUI.createGlossyButton({
					name = "UpgradeRodBtn",
					text = "★ MAX",
					size = UDim2.fromOffset(88, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = Palette.Colors.HeaderGold,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = nil,
				})
			elseif upgLockMsg then
				ChunkyUI.createGlossyButton({
					name = "UpgradeRodBtn",
					text = string.format("🔒 LV.%d", upgCost.requiredLevel),
					size = UDim2.fromOffset(88, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = disabledCol,
					textSize = 11,
					parent = row,
					zIndex = 28,
					onClick = function()
						Net.get("BuyItem"):FireServer("RodUpgrade", rod.id)
					end,
				})
			else
				local canAfford = (money >= upgCost.coins) and (pearls >= upgCost.pearls)
				local costTxt = "⚡ " .. Format.money(upgCost.coins) .. (if upgCost.pearls > 0 then ("\n+" .. tostring(upgCost.pearls) .. "🦪") else "")
				ChunkyUI.createGlossyButton({
					name = "UpgradeRodBtn",
					text = costTxt,
					size = UDim2.fromOffset(88, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = if canAfford then Palette.Colors.Success else disabledCol,
					textSize = 11,
					parent = row,
					zIndex = 28,
					onClick = function()
						Net.get("BuyItem"):FireServer("RodUpgrade", rod.id)
					end,
				})
			end
		end
		if #ownedRods == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching rods found."
		end
	elseif activeTab == "Boats" then
		local order = 0
		for _, boat in ipairs(BoatsConfig.List) do
			if state.boats and state.boats[boat.id] and matchesSearch(boat.displayName .. " " .. boat.description) then
				order += 1
				local eq = state.equippedBoat == boat.id
				makeActionRow(
					order,
					"⛵ " .. boat.displayName,
					string.format("+%d Cooler Slots • %s", boat.coolerBonus or 0, boat.description),
					if eq then "DOCKED" else "EQUIP",
					if eq then disabledCol else Palette.Colors.HeaderSky,
					if eq then Palette.Colors.HarborBrass else nil,
					if eq then nil else function()
						Net.get("EquipBoat"):FireServer(boat.id)
					end
				)
			end
		end
		emptyLbl.Visible = (order == 0)
		emptyLbl.Text = if searchQuery ~= ""
			then "No matching boats found."
			else "No boats owned yet!\nVisit the Harbor Shop to buy your first Rowboat."
	elseif activeTab == "Gear" then
		emptyLbl.Visible = false
		local order = 0
		local bagInfo = BagsConfig.ById[state.bag] or BagsConfig.List[1]
		if matchesSearch(bagInfo.displayName .. " bag") then
			order += 1
			makeActionRow(order, "🎒 " .. bagInfo.displayName, string.format("Holds up to %d fish in your bag.", cap), "ACTIVE", disabledCol, nil, nil)
		end

		local sLvl = math.clamp(tonumber(state.customerLevel) or 1, 1, #HarborConfig.Market.customerLevels)
		local stallInfo = HarborConfig.Market.customerLevels[sLvl]
		if matchesSearch("stall market " .. stallInfo.label) then
			order += 1
			makeActionRow(
				order,
				string.format("🏪 Stall Lv.%d: %s", sLvl, stallInfo.label),
				string.format("Stacks %d/%d fish • Customers every %.1fs!", tonumber(state.stockCount) or 0, stallInfo.stockCapacity or 5, stallInfo.interval),
				"LV." .. tostring(sLvl),
				Palette.Colors.HeaderGold,
				nil,
				nil
			)
		end

		local bLvl = math.clamp(tonumber(state.bucketLevel) or 1, 1, #HarborConfig.Bucket.levels)
		local bInfo = HarborConfig.Bucket.levels[bLvl]
		if matchesSearch("bucket " .. bInfo.label) then
			order += 1
			makeActionRow(
				order,
				"🪣 " .. bInfo.label,
				string.format("Stores %d/%d passive fish from Auto Rods & Nets.", tonumber(state.bucketCount) or 0, bInfo.capacity),
				"LV." .. tostring(bLvl),
				Palette.Colors.HeaderSky,
				nil,
				nil
			)
		end

		local netLvls = if type(state.netLevels) == "table" then state.netLevels else {}
		local trawlCfg = NetsConfig.ById.HarborTrawlNet or NetsConfig.List[1]
		local hasNet = trawlCfg ~= nil and state.nets ~= nil and state.nets[trawlCfg.id] == true
		local netScoopLvl = if hasNet and trawlCfg then NetsConfig.clampScoopLevel(netLvls[trawlCfg.id]) else 0
		local netDesc = if hasNet and trawlCfg
			then string.format("%s (Scoop Lv.%d • Fixed %dh Cap)", trawlCfg.displayName, netScoopLvl, trawlCfg.capHours or 4)
			else "No Fishing Net owned yet — visit Harbor Shop!"
		if matchesSearch("net nets trawl offline " .. netDesc) then
			order += 1
			makeActionRow(
				order,
				string.format("🕸 Harbor Trawl Net & Offline (%dh Cap)", tonumber(state.offlineCapHours) or 2),
				netDesc,
				if hasNet then ("SCOOP LV." .. tostring(netScoopLvl)) else "NONE",
				if hasNet then Palette.Colors.HeaderSky else disabledCol,
				nil,
				nil
			)
		end

		local potions = if type(state.potions) == "table" then state.potions else {}
		for _, pDef in ipairs(DailyRewardsConfig.Potions) do
			if matchesSearch(pDef.displayName .. " potion luck") then
				local cnt = math.max(0, math.floor(tonumber(potions[pDef.id]) or 0))
				order += 1
				makeActionRow(
					order,
					string.format("%s %s (x%d)", pDef.icon, pDef.displayName, cnt),
					pDef.description,
					if cnt > 0 then "DRINK" else "NONE",
					if cnt > 0 then pDef.color else disabledCol,
					if cnt > 0 then pDef.color else nil,
					if cnt > 0 then function()
						Net.get("UsePotion"):FireServer(pDef.id)
					end else nil
				)
			end
		end
		if order == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching gear found."
		end
	elseif activeTab == "Titles" then
		emptyLbl.Visible = false
		local order = 0
		local rawTitleId = if type(state.equippedTitle) == "string" and state.equippedTitle ~= "" then state.equippedTitle else nil
		local eqDef = if rawTitleId then TitlesConfig.ById[rawTitleId] else nil

		order += 1
		local banner = ChunkyUI.createPanel({
			name = "EquippedTitleBanner",
			size = UDim2.new(1, -8, 0, 46),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkInnerBg,
			cornerRadius = UDim.new(0, 10),
			strokeColor = if eqDef then eqDef.color else Palette.Colors.PixelBorder,
			strokeThickness = 2.2,
			parent = listScroll,
			zIndex = 27,
		})
		banner.LayoutOrder = order

		local bannerLbl = ChunkyUI.createLabel({
			name = "EqTitleLbl",
			text = if eqDef
				then string.format("Overhead Title: %s %s  ✨", eqDef.icon, eqDef.displayName)
				else "Overhead Title: None — Unlock a prestige title below!",
			size = UDim2.new(1, -16, 1, 0),
			position = UDim2.new(0, 8, 0, 0),
			textColor = if eqDef then Color3.fromRGB(255, 255, 255) else Palette.Colors.DarkMutedText,
			textSize = 15,
			parent = banner,
			zIndex = 28,
			stroke = true,
		})
		if eqDef then
			local bGrad = Instance.new("UIGradient")
			bGrad.Color = TitlesConfig.buildColorSequence(eqDef)
			bGrad.Parent = bannerLbl
		end

		local shownTitles = 0
		for _, def in ipairs(TitlesConfig.List) do
			if matchesSearch(def.displayName .. " " .. def.requirementText) then
				shownTitles += 1
				order += 1
				local unlocked = TitlesConfig.isUnlocked(def.id, state)
				local isEq = (eqDef ~= nil and eqDef.id == def.id)
				local row = ChunkyUI.createPanel({
					name = "TitleRow_" .. def.id,
					size = UDim2.new(1, -8, 0, 74),
					position = UDim2.new(0, 0, 0, 0),
					bgColor = Palette.Colors.DarkCardBg,
					cornerRadius = UDim.new(0, 11),
					strokeColor = if isEq then Palette.Colors.HarborBrass elseif unlocked then def.accentColor else Palette.Colors.OutlineDark,
					strokeThickness = if isEq then 2.6 else 2.0,
					parent = listScroll,
					zIndex = 27,
				})
				row.LayoutOrder = order

				local tLbl = ChunkyUI.createLabel({
					name = "Title",
					text = string.format("%s %s", def.icon, def.displayName),
					size = UDim2.new(1, -132, 0, 26),
					position = UDim2.new(0, 12, 0, 7),
					textColor = if unlocked then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(185, 192, 206),
					textSize = 16,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
					stroke = true,
				})
				tLbl.TextTruncate = Enum.TextTruncate.AtEnd
				-- Render each prestige title's actual overhead gradient right inside the Titles tab preview!
				local rowGrad = Instance.new("UIGradient")
				rowGrad.Color = TitlesConfig.buildColorSequence(def)
				rowGrad.Transparency = NumberSequence.new(if unlocked then 0 else 0.35)
				rowGrad.Parent = tLbl

				local progTxt = TitlesConfig.getProgressText(def.id, state)
				local sLbl = ChunkyUI.createLabel({
					name = "Sub",
					text = if unlocked then (def.requirementText .. "  •  ✨ Floating VFX") else progTxt,
					size = UDim2.new(1, -132, 0, 32),
					position = UDim2.new(0, 12, 0, 35),
					textColor = if unlocked then Color3.fromRGB(168, 236, 186) else Palette.Colors.DarkMutedText,
					textSize = 11,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
				})
				sLbl.TextWrapped = true

				local btnTxt = if isEq then "UNEQUIP" elseif unlocked then "EQUIP" else "LOCKED"
				local btnCol = if isEq then Palette.Colors.HeaderGold elseif unlocked then Palette.Colors.Success else disabledCol
				ChunkyUI.createGlossyButton({
					name = "EquipTitleBtn",
					text = btnTxt,
					size = UDim2.fromOffset(104, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = btnCol,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = if isEq then function()
						Net.get("EquipTitle"):FireServer("")
					end elseif unlocked then function()
						Net.get("EquipTitle"):FireServer(def.id)
					end else nil,
				})
			end
		end
		if shownTitles == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching titles found."
		end
	end
	refreshHotbarTray(state)
	fishGridScroll.CanvasPosition = prevFishScroll
	listScroll.CanvasPosition = prevListScroll
end

function BagController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Bag",
		title = "Inventory (0/5)",
		headerColor = Palette.Colors.DockWood,
		icon = "🎒",
		searchPlaceholder = "Search items...",
		onSearchChanged = function(txt)
			searchQuery = string.lower(string.gsub(txt, "^%s*(.-)%s*$", "%1"))
			if UIState.isMenuOpen("Bag") then
				BagController.refresh(State.get())
			end
		end,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.84,
		heightScale = 0.88,
		maxWidth = 810,
		maxHeight = 576,
	})

	-- Row 1: Category Tab Bar (Fish | Rods | Boats | Gear | Titles)
	local tabBar = Instance.new("Frame")
	tabBar.Name = "InventoryTabs"
	tabBar.Size = UDim2.new(1, 0, 0, 36)
	tabBar.Position = UDim2.new(0, 0, 0, 0)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 26
	tabBar.Parent = panelHandle.body

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = tabBar

	local tabDefs: { { id: InvTab, label: string, color: Color3 } } = {
		{ id = "Fish", label = "🐟 Fish", color = Palette.Colors.HeaderSky },
		{ id = "Rods", label = "🎣 Rods", color = Palette.Colors.DockWood },
		{ id = "Boats", label = "⛵ Boats", color = Palette.Colors.Success },
		{ id = "Gear", label = "🎒 Gear", color = Palette.Colors.HeaderPurple },
		{ id = "Titles", label = "🏅 Titles", color = Palette.Colors.HeaderGold },
	}
	for i, t in ipairs(tabDefs) do
		local b = ChunkyUI.createGlossyButton({
			name = "InvTab_" .. t.id,
			text = t.label,
			size = UDim2.new(0.2, -5, 0, 34),
			color = t.color,
			textSize = 13,
			cornerRadius = UDim.new(0, 9),
			parent = tabBar,
			zIndex = 27,
			onClick = function()
				if activeTab ~= t.id then
					EffectsController.playSound("TabSwitch")
					selectedHotbarSlot = nil
					selectedRodId = nil
				end
				activeTab = t.id
				BagController.refresh(State.get())
			end,
		})
		b.LayoutOrder = i
		tabButtons[t.id] = b
	end

	-- Row 2A (Fish Tab Only): Full-Width Rarity Filter Pills (zero crowding!)
	fishControlsRow = Instance.new("Frame")
	fishControlsRow.Name = "FishControlsRow"
	fishControlsRow.Size = UDim2.new(1, 0, 0, 28)
	fishControlsRow.Position = UDim2.new(0, 0, 0, 41)
	fishControlsRow.BackgroundTransparency = 1
	fishControlsRow.ZIndex = 26
	fishControlsRow.Parent = panelHandle.body

	local pillsStrip = Instance.new("Frame")
	pillsStrip.Name = "RarityFilterStrip"
	pillsStrip.Size = UDim2.fromScale(1, 1)
	pillsStrip.Position = UDim2.new(0, 0, 0, 0)
	pillsStrip.BackgroundTransparency = 1
	pillsStrip.ZIndex = 27
	pillsStrip.Parent = fishControlsRow

	local pillLay = Instance.new("UIListLayout")
	pillLay.FillDirection = Enum.FillDirection.Horizontal
	pillLay.Padding = UDim.new(0, 4)
	pillLay.SortOrder = Enum.SortOrder.LayoutOrder
	pillLay.VerticalAlignment = Enum.VerticalAlignment.Center
	pillLay.Parent = pillsStrip

	for idx, rName in ipairs(RARITY_FILTERS) do
		local col = if rName == "All"
			then Palette.Colors.HeaderSky
			else (RarityConfig.Tiers[rName] and RarityConfig.Tiers[rName].color or Palette.Colors.SlateSilver)
		local pill = ChunkyUI.createGlossyButton({
			name = "RarityPill_" .. rName,
			text = rName,
			size = UDim2.new(1 / #RARITY_FILTERS, -4, 0, 24),
			color = col,
			textSize = 11,
			cornerRadius = UDim.new(0, 7),
			parent = pillsStrip,
			zIndex = 28,
			onClick = function()
				if activeRarityFilter ~= rName then
					EffectsController.playSound("TabSwitch")
				end
				activeRarityFilter = rName
				BagController.refresh(State.get())
			end,
		})
		pill.LayoutOrder = idx
		pill.TextTruncate = Enum.TextTruncate.AtEnd
		rarityPillButtons[rName] = pill
	end

	-- Row 2B (Fish Tab Only): Bag Weight Filter + Sort Direction (Value / Rarity / Weight ↓ / Weight ↑) + Catch Filter Toggle
	fishActionRow = Instance.new("Frame")
	fishActionRow.Name = "FishActionRow"
	fishActionRow.Size = UDim2.new(1, 0, 0, 28)
	fishActionRow.Position = UDim2.new(0, 0, 0, 72)
	fishActionRow.BackgroundTransparency = 1
	fishActionRow.ZIndex = 26
	fishActionRow.Parent = panelHandle.body

	local actLay = Instance.new("UIListLayout")
	actLay.FillDirection = Enum.FillDirection.Horizontal
	actLay.Padding = UDim.new(0, 6)
	actLay.SortOrder = Enum.SortOrder.LayoutOrder
	actLay.VerticalAlignment = Enum.VerticalAlignment.Center
	actLay.Parent = fishActionRow

	weightFilterBtn = ChunkyUI.createGlossyButton({
		name = "WeightFilterBtn",
		text = "⚖ Weight: All",
		size = UDim2.new(0.34, -4, 0, 24),
		color = Palette.Colors.DarkCardBg,
		textSize = 11,
		parent = fishActionRow,
		zIndex = 28,
		onClick = function()
			EffectsController.playSound("TabSwitch")
			local curIdx = table.find(WEIGHT_FILTER_CYCLE, activeWeightFilter) or 1
			activeWeightFilter = WEIGHT_FILTER_CYCLE[(curIdx % #WEIGHT_FILTER_CYCLE) + 1]
			BagController.refresh(State.get())
		end,
	})
	weightFilterBtn.LayoutOrder = 1

	sortCycleBtn = ChunkyUI.createGlossyButton({
		name = "SortCycleBtn",
		text = "⇅ Value",
		size = UDim2.new(0.33, -4, 0, 24),
		color = Palette.Colors.DarkCardBg,
		textSize = 11,
		parent = fishActionRow,
		zIndex = 28,
		onClick = function()
			EffectsController.playSound("TabSwitch")
			local curIdx = table.find(SORT_CYCLE, activeSortMode) or 1
			activeSortMode = SORT_CYCLE[(curIdx % #SORT_CYCLE) + 1]
			BagController.refresh(State.get())
		end,
	})
	sortCycleBtn.LayoutOrder = 2

	catchFilterToggleBtn = ChunkyUI.createGlossyButton({
		name = "CatchFilterToggleBtn",
		text = "🎯 Catch Filter",
		size = UDim2.new(0.33, -4, 0, 24),
		color = Palette.Colors.DarkCardBg,
		textSize = 11,
		parent = fishActionRow,
		zIndex = 28,
		onClick = function()
			EffectsController.playSound("TabSwitch")
			catchFilterExpanded = not catchFilterExpanded
			if not catchFilterExpanded then
				showCatchFilterGuide = false
				UiArrowTutorial.pointAt(nil)
			end
			BagController.refresh(State.get())
		end,
	})
	catchFilterToggleBtn.LayoutOrder = 3

	-- Collapsible Catch Filter Drawer (slides cleanly above Fish Grid when toggled!)
	catchFilterDrawer = ChunkyUI.createPanel({
		name = "CatchFilterDrawer",
		size = UDim2.new(1, 0, 0, 112),
		position = UDim2.new(0, 0, 0, 103),
		bgColor = Palette.Colors.DarkInnerBg,
		cornerRadius = UDim.new(0, 10),
		strokeColor = Palette.Colors.HarborBrass,
		strokeThickness = 2.0,
		parent = panelHandle.body,
		zIndex = 27,
	})
	catchFilterDrawer.Visible = false
	UiArrowTutorial.registerTarget("CatchFilterDrawer", catchFilterDrawer, "Top", "SET FILTER!")

	-- Fish 3D Card Grid Container
	fishGridScroll = Instance.new("ScrollingFrame")
	fishGridScroll.Name = "FishCardGrid"
	ChunkyUI.styleScrollFrame(fishGridScroll)
	fishGridScroll.Size = UDim2.new(1, 0, 1, -152)
	fishGridScroll.Position = UDim2.new(0, 0, 0, 76)
	fishGridScroll.BackgroundColor3 = Palette.Colors.DarkInnerBg
	fishGridScroll.BackgroundTransparency = 0.45
	fishGridScroll.BorderSizePixel = 0
	fishGridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	fishGridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	fishGridScroll.ZIndex = 26
	fishGridScroll.Parent = panelHandle.body
	ChunkyUI.addCorner(fishGridScroll, UDim.new(0, 10))

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 6)
	gridPad.PaddingBottom = UDim.new(0, 6)
	gridPad.PaddingLeft = UDim.new(0, 6)
	gridPad.PaddingRight = UDim.new(0, 6)
	gridPad.Parent = fishGridScroll

	local fishGridLayout = Instance.new("UIGridLayout")
	fishGridLayout.CellSize = UDim2.fromOffset(124, 140)
	fishGridLayout.CellPadding = UDim2.fromOffset(7, 7)
	fishGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	fishGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	fishGridLayout.Parent = fishGridScroll

	recalcFishGrid = ChunkyUI.bindResponsiveGrid(fishGridScroll, fishGridLayout, {
		minCols = 3,
		maxCols = 5,
		targetCellWidth = 124,
		aspectRatio = 1.14,
		padX = 7,
		padY = 7,
	})

	-- Non-Fish Tabs List Container (Rods / Boats / Gear / Titles)
	listScroll = Instance.new("ScrollingFrame")
	listScroll.Name = "InventoryList"
	ChunkyUI.styleScrollFrame(listScroll)
	listScroll.Size = UDim2.new(1, 0, 1, -44)
	listScroll.Position = UDim2.new(0, 0, 0, 42)
	listScroll.BackgroundTransparency = 1
	listScroll.BorderSizePixel = 0
	listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	listScroll.Visible = false
	listScroll.ZIndex = 26
	listScroll.Parent = panelHandle.body

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 7)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = listScroll

	emptyLbl = ChunkyUI.createLabel({
		name = "EmptyBag",
		text = "Your Fish Bag is empty!",
		size = UDim2.new(1, -24, 0, 72),
		position = UDim2.fromScale(0.5, 0.48),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 14,
		parent = panelHandle.body,
		zIndex = 29,
	})

	-- Minecraft-Style 5-Slot Hotbar Tray (ONLY shown on Fish & Rods tabs! Slot 1 locked to Rod, Slots 2..5 hold chosen fish)
	hotbarTray = ChunkyUI.createPanel({
		name = "InventoryHotbarTray",
		size = UDim2.new(1, 0, 0, 74),
		position = UDim2.new(0, 0, 1, -142),
		bgColor = Palette.Colors.DarkPanelBg,
		strokeColor = Palette.Colors.PixelBorder,
		strokeThickness = 2.0,
		cornerDots = true,
		parent = panelHandle.body,
		zIndex = 27,
	})
	hotbarTray.Visible = false

	local hbHeader = Instance.new("Frame")
	hbHeader.Name = "HotbarHeader"
	hbHeader.Size = UDim2.new(1, -12, 0, 15)
	hbHeader.Position = UDim2.new(0, 6, 0, 2)
	hbHeader.BackgroundTransparency = 1
	hbHeader.ZIndex = 28
	hbHeader.Parent = hotbarTray

	ChunkyUI.createLabel({
		name = "HotbarTitle",
		text = "⚡ HOTBAR",
		size = UDim2.fromOffset(78, 15),
		position = UDim2.new(0, 0, 0, 0),
		textColor = Palette.Colors.HarborBrass,
		textSize = 10,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = hbHeader,
		zIndex = 29,
		stroke = true,
	})

	hotbarHintLbl = ChunkyUI.createLabel({
		name = "HotbarHint",
		text = "Slot [1] Rod 🔒 • Tap a Fish then Slot [2–5] to assign!",
		size = UDim2.new(1, -82, 1, 0),
		position = UDim2.new(0, 82, 0, 0),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 10,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = hbHeader,
		zIndex = 29,
		stroke = true,
	})
	hotbarHintLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local hbRow = Instance.new("Frame")
	hbRow.Name = "HotbarSlotRow"
	hbRow.Size = UDim2.new(1, -12, 0, 52)
	hbRow.Position = UDim2.new(0, 6, 0, 19)
	hbRow.BackgroundTransparency = 1
	hbRow.ZIndex = 28
	hbRow.Parent = hotbarTray

	local hbLay = Instance.new("UIListLayout")
	hbLay.FillDirection = Enum.FillDirection.Horizontal
	hbLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	hbLay.VerticalAlignment = Enum.VerticalAlignment.Center
	hbLay.Padding = UDim.new(0, 6)
	hbLay.SortOrder = Enum.SortOrder.LayoutOrder
	hbLay.Parent = hbRow

	table.clear(hotbarSlotsUI)
	for i = 1, 5 do
		local slotIdx = i
		local btn = Instance.new("TextButton")
		btn.Name = "InvHotbarSlot_" .. tostring(i)
		btn.Size = UDim2.fromOffset(58, 50)
		btn.BackgroundColor3 = Palette.Colors.DarkInnerBg
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = i
		btn.ZIndex = 29
		btn.Parent = hbRow
		local st = ChunkyUI.addStroke(btn, 2.0, Palette.Colors.OutlineDark)

		local innerRim = Instance.new("Frame")
		innerRim.Name = "InnerRim"
		innerRim.Size = UDim2.new(1, -4, 1, -4)
		innerRim.Position = UDim2.fromOffset(2, 2)
		innerRim.BackgroundTransparency = 1
		innerRim.ZIndex = 29
		innerRim.Parent = btn
		local innerStroke = Instance.new("UIStroke")
		innerStroke.Thickness = 1.4
		innerStroke.Color = Palette.Colors.PixelBorder
		innerStroke.Transparency = 0.55
		innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		innerStroke.LineJoinMode = Enum.LineJoinMode.Miter
		innerStroke.Parent = innerRim

		local numTag = ChunkyUI.createLabel({
			name = "Num",
			text = tostring(i),
			size = UDim2.fromOffset(14, 14),
			position = UDim2.new(0, 3, 0, 2),
			textColor = Palette.Colors.SailCream,
			textSize = 9,
			font = Palette.Fonts.Heading,
			parent = btn,
			zIndex = 32,
			stroke = true,
		})
		numTag.TextXAlignment = Enum.TextXAlignment.Left

		local lockOrClearLbl = ChunkyUI.createLabel({
			name = "SlotBadge",
			text = if i == 1 then "🔒" else "",
			size = UDim2.fromOffset(14, 14),
			position = UDim2.new(1, -2, 0, 2),
			anchorPoint = Vector2.new(1, 0),
			textColor = Palette.Colors.HarborBrass,
			textSize = 10,
			parent = btn,
			zIndex = 32,
		})
		lockOrClearLbl.Visible = (i == 1)

		local clearBtn: TextButton? = nil
		if i >= 2 then
			local cBtn = Instance.new("TextButton")
			cBtn.Name = "ClearSlotBtn"
			cBtn.Size = UDim2.fromOffset(16, 15)
			cBtn.Position = UDim2.new(1, -2, 0, 2)
			cBtn.AnchorPoint = Vector2.new(1, 0)
			cBtn.BackgroundColor3 = Palette.Colors.CloseRed
			cBtn.BorderSizePixel = 0
			cBtn.Text = "×"
			cBtn.TextColor3 = Palette.Colors.SailCream
			cBtn.FontFace = Palette.Fonts.Heading
			cBtn.TextSize = 11
			cBtn.AutoButtonColor = false
			cBtn.Visible = false
			cBtn.ZIndex = 34
			cBtn.Parent = btn
			ChunkyUI.addStroke(cBtn, 1.2, Palette.Colors.OutlineDark)
			cBtn.Activated:Connect(function()
				EffectsController.playSound("TabSwitch")
				if selectedHotbarSlot == slotIdx then
					selectedHotbarSlot = nil
				end
				Net.get("SetHotbarSlot"):FireServer("Clear", slotIdx)
			end)
			clearBtn = cBtn
		end

		local iconLbl = ChunkyUI.createLabel({
			name = "Icon",
			text = if i == 1 then "🎣" else "·",
			size = UDim2.new(1, 0, 0, 26),
			position = UDim2.new(0, 0, 0, 5),
			textColor = Palette.Colors.SailCream,
			textSize = 18,
			parent = btn,
			zIndex = 30,
			stroke = true,
		})

		local vp = Instance.new("ViewportFrame")
		vp.Name = "FishVp"
		vp.Size = UDim2.fromScale(0.84, 0.64)
		vp.Position = UDim2.fromScale(0.5, 0.42)
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.BackgroundTransparency = 1
		vp.Visible = false
		vp.ZIndex = 30
		vp.Parent = btn

		local subLbl = ChunkyUI.createLabel({
			name = "Sub",
			text = "",
			size = UDim2.new(1, -4, 0, 13),
			position = UDim2.new(0, 2, 1, -14),
			textColor = Palette.Colors.SailCream,
			textSize = 8,
			parent = btn,
			zIndex = 31,
			stroke = true,
		})
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local dimOverlay = Instance.new("Frame")
		dimOverlay.Name = "DimOverlay"
		dimOverlay.Size = UDim2.fromScale(1, 1)
		dimOverlay.BackgroundColor3 = Palette.Colors.DarkInnerBg
		dimOverlay.BackgroundTransparency = 0.52
		dimOverlay.BorderSizePixel = 0
		dimOverlay.Visible = false
		dimOverlay.ZIndex = 33
		dimOverlay.Parent = btn

		btn.Activated:Connect(function()
			local curState = State.get()
			if slotIdx == 1 then
				if activeTab == "Rods" then
					if selectedRodId and selectedRodId ~= curState.equippedRod then
						EffectsController.playSound("TabSwitch")
						local equipId = selectedRodId
						selectedRodId = nil
						Net.get("EquipRod"):FireServer(equipId)
					else
						flashHotbarHint("Slot [1] holds your equipped Fishing Rod! Select a Rod above to swap.")
					end
				else
					flashHotbarHint("Slot [1] is permanently locked to your Fishing Rod!")
				end
				return
			end

			-- Slots 2..5
			if activeTab ~= "Fish" then
				flashHotbarHint("Switch to the 🐟 Fish tab to edit Fish Hotbar slots [2–5]!")
				return
			end

			if selectedUid then
				-- 2-tap assign: Fish card -> Hotbar Slot [2..5]
				EffectsController.playSound("TabSwitch")
				local uidToAssign = selectedUid
				selectedUid = nil
				selectedHotbarSlot = nil
				Net.get("SetHotbarSlot"):FireServer("Assign", slotIdx, uidToAssign)
				updateFishSelectionInPlace(curState)
			elseif selectedHotbarSlot then
				if selectedHotbarSlot == slotIdx then
					-- Double-tap same slot clears it without deleting the fish
					EffectsController.playSound("TabSwitch")
					selectedHotbarSlot = nil
					Net.get("SetHotbarSlot"):FireServer("Clear", slotIdx)
					refreshHotbarTray(curState)
				else
					-- Slot-to-Slot swap!
					EffectsController.playSound("TabSwitch")
					local fromSlot = selectedHotbarSlot
					selectedHotbarSlot = nil
					Net.get("SetHotbarSlot"):FireServer("Swap", fromSlot, slotIdx)
					refreshHotbarTray(curState)
				end
			else
				local slotObj = hotbarSlotsUI[slotIdx]
				if slotObj and slotObj.fishUid then
					EffectsController.playSound("TabSwitch")
					selectedHotbarSlot = slotIdx
					refreshHotbarTray(curState)
				else
					flashHotbarHint("Tap any Fish card above first, then tap Slot [" .. tostring(slotIdx) .. "]!")
				end
			end
		end)

		table.insert(hotbarSlotsUI, {
			btn = btn,
			stroke = st,
			innerRimStroke = innerStroke,
			numTag = numTag,
			lockOrClearLbl = lockOrClearLbl,
			clearBtn = clearBtn,
			vp = vp,
			iconLbl = iconLbl,
			subLbl = subLbl,
			dimOverlay = dimOverlay,
			fishUid = nil,
			lastFishKey = nil,
		})
	end

	-- Fish Action & Selection Footer
	fishFooterHolder = Instance.new("Frame")
	fishFooterHolder.Name = "FishFooter"
	fishFooterHolder.Size = UDim2.new(1, 0, 0, 62)
	fishFooterHolder.Position = UDim2.new(0, 0, 1, -62)
	fishFooterHolder.BackgroundTransparency = 1
	fishFooterHolder.ZIndex = 26
	fishFooterHolder.Parent = panelHandle.body

	local summaryBar = Instance.new("Frame")
	summaryBar.Name = "SummaryBar"
	summaryBar.Size = UDim2.new(1, 0, 0, 22)
	summaryBar.Position = UDim2.new(0, 0, 0, 0)
	summaryBar.BackgroundTransparency = 1
	summaryBar.ZIndex = 27
	summaryBar.Parent = fishFooterHolder

	totalValueLbl = ChunkyUI.createLabel({
		name = "TotalBagValue",
		text = "Bag Value: $0",
		size = UDim2.new(1, -96, 1, 0),
		position = UDim2.new(0, 4, 0, 0),
		textColor = Palette.Colors.Success,
		textSize = 13,
		xAlign = Enum.TextXAlignment.Left,
		parent = summaryBar,
		zIndex = 27,
		stroke = true,
	})
	totalValueLbl.TextTruncate = Enum.TextTruncate.AtEnd

	quickLockBtn = ChunkyUI.createGlossyButton({
		name = "QuickLockBtn",
		text = "🔒 Lock",
		size = UDim2.fromOffset(88, 22),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.HeaderGold,
		textSize = 11,
		cornerRadius = UDim.new(0, 7),
		parent = summaryBar,
		zIndex = 28,
		onClick = function()
			if selectedUid then
				local wasLocked = string.find(quickLockBtn.Text, "Unlock") ~= nil
				local nextLocked = not wasLocked
				local entry = fishCardCache[selectedUid]
				if entry then
					entry.isLocked = nextLocked
					applyFishCardVisualState(entry)
				end
				local stNow = State.get()
				if type(stNow.bagContents) == "table" then
					for _, bf in ipairs(stNow.bagContents) do
						if type(bf) == "table" and bf.uid == selectedUid then
							bf.locked = nextLocked
							break
						end
					end
				end
				EffectsController.playSound(if wasLocked then "FishUnlock" else "FishLock")
				Net.get("ToggleFishLock"):FireServer(selectedUid)
			end
		end,
	})
	quickLockBtn.Visible = false

	local btnRow = Instance.new("Frame")
	btnRow.Size = UDim2.new(1, 0, 0, 38)
	btnRow.Position = UDim2.new(0, 0, 1, -38)
	btnRow.BackgroundTransparency = 1
	btnRow.ZIndex = 26
	btnRow.Parent = fishFooterHolder

	lockRareBtn = ChunkyUI.createGlossyButton({
		name = "LockRareBtn",
		text = "🔒 Lock Rare+",
		size = UDim2.new(0.28, 0, 0, 36),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.HarborBrassDark,
		textSize = 13,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			-- Optimistically mark all Rare+ fish locked locally so immediate Stock clicks never show them!
			local stNow = State.get()
			if type(stNow.bagContents) == "table" then
				for _, bf in ipairs(stNow.bagContents) do
					if type(bf) == "table" and RarityConfig.RareOrBetter[bf.rarity] == true then
						bf.locked = true
						local e = fishCardCache[bf.uid]
						if e then
							e.isLocked = true
							applyFishCardVisualState(e)
						end
					end
				end
			end
			Net.get("LockAllRare"):FireServer()
		end,
	})

	stallHintLbl = ChunkyUI.createLabel({
		name = "StallOnlyHint",
		text = "🏪 Walk to your Market Stall to stock & sell fish",
		size = UDim2.new(0.64, 0, 0, 34),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = btnRow,
		zIndex = 27,
		stroke = true,
	})
	stallHintLbl.TextTruncate = Enum.TextTruncate.AtEnd
	stallHintLbl.Visible = false

	primaryBtn = ChunkyUI.createGlossyButton({
		name = "PrimaryBtn",
		text = "STOCK ALL",
		size = UDim2.new(0.36, 0, 0, 36),
		position = UDim2.new(0.30, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.Success,
		textSize = 14,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			local mode = computeStallMode(State.get())
			if mode == "Coral" then
				RareSaleGuard.confirmOrExecute("IslandSell", nil, function()
					Net.get("IslandQuickSell"):FireServer()
				end)
			elseif mode == "Market" then
				RareSaleGuard.confirmOrExecute("StockAll", nil, function()
					Net.get("StockAll"):FireServer()
				end)
			end
		end,
	})

	secondaryBtn = ChunkyUI.createGlossyButton({
		name = "SecondaryBtn",
		text = "STOCK TOP",
		size = UDim2.new(0.32, 0, 0, 36),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DockWood,
		textSize = 13,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			if computeStallMode(State.get()) ~= "Market" then
				return
			end
			local uid = selectedUid
			if uid then
				local entry = fishCardCache[uid]
				if entry and entry.isLocked then
					EffectsController.playSound("UiError")
					Net.get("StockHeld"):FireServer(uid)
					return
				end
			end
			RareSaleGuard.confirmOrExecute("StockOne", uid, function()
				Net.get("StockHeld"):FireServer(uid)
			end)
		end,
	})

	-- PC/Laptop Minecraft-style quick-assign: while Inventory Fish tab is open & a fish is selected, press [2]..[5]!
	UserInputService.InputBegan:Connect(function(input, _gameProcessed)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if not UIState.isMenuOpen("Bag") or activeTab ~= "Fish" then
			return
		end
		for idx, kc in ipairs(HOTBAR_KEY_CODES) do
			if input.KeyCode == kc then
				if idx == 1 then
					flashHotbarHint("Slot [1] is permanently locked to your Fishing Rod!")
					return
				end
				if selectedUid then
					EffectsController.playSound("TabSwitch")
					local uidToAssign = selectedUid
					selectedUid = nil
					selectedHotbarSlot = nil
					Net.get("SetHotbarSlot"):FireServer("Assign", idx, uidToAssign)
					updateFishSelectionInPlace(State.get())
				end
				return
			end
		end
	end)

	-- Live stall proximity watcher while Inventory Fish tab is open (updates footer buttons ONLY — zero 3D card reload!)
	task.spawn(function()
		while true do
			task.wait(0.35)
			if UIState.isMenuOpen("Bag") and activeTab == "Fish" then
				local st = State.get()
				local mode = computeStallMode(st)
				if mode ~= lastStallMode then
					updateFishFooter(st)
				end
			end
		end
	end)

	RareSaleGuard.setInventoryCoachOpener(function(fishUid)
		BagController.openToTab("Fish", nil, fishUid)
	end)

	UIState.onChanged(function(snap)
		local isOpenNow = (snap.activeMenu == "Bag")
		if isOpenNow and not wasBagOpen then
			wasBagOpen = true
			selectedHotbarSlot = nil
			selectedRodId = nil
			local st = State.get()
			lastBagSignature = computeBagSignature(st)
			BagController.refresh(st)
		elseif not isOpenNow then
			wasBagOpen = false
			selectedHotbarSlot = nil
			selectedRodId = nil
			if pendingCoachLockUid or showCatchFilterGuide then
				pendingCoachLockUid = nil
				showCatchFilterGuide = false
				UiArrowTutorial.pointAt(nil)
			end
		end
	end)
	State.onChanged(function(st)
		if UIState.isMenuOpen("Bag") then
			local sig = computeBagSignature(st)
			if sig ~= lastBagSignature then
				lastBagSignature = sig
				BagController.refresh(st)
			end
		end
	end)
end

function BagController.openToTab(tab: InvTab, spotIndex: number?, coachLockUid: string?)
	activeTab = tab
	if spotIndex then
		selectedAutoSpot = math.clamp(spotIndex, 1, HarborConfig.AutoRod.maxSpots)
	end
	if coachLockUid then
		-- Ensure target fish is immediately visible for RareSaleGuard coach mark!
		activeRarityFilter = "All"
		searchQuery = ""
		if panelHandle and panelHandle.searchBox then
			panelHandle.searchBox.Text = ""
		end
	end
	pendingCoachLockUid = coachLockUid
	UIState.openMenu("Bag")
	BagController.refresh(State.get())
end

function BagController.openToCatchFilter(showGuide: boolean?)
	activeTab = "Fish"
	catchFilterExpanded = true
	showCatchFilterGuide = (showGuide == true)
	UIState.openMenu("Bag")
	local st = State.get()
	lastBagSignature = computeBagSignature(st)
	BagController.refresh(st)
	if showGuide then
		task.defer(function()
			if UIState.isMenuOpen("Bag") and catchFilterExpanded then
				UiArrowTutorial.pointAt("CatchFilterDrawer", "SET FILTER!")
			end
		end)
	end
end

return BagController
