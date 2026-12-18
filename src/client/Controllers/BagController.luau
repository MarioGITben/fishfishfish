--!strict

-- Clean Dark Voxel (Flat Retro Pixel-RPG) Multi-Tab Inventory Modal (Fish / Rods / Boats / Gear / Titles):
-- • 0px Miter double-bordered charcoal box with square backpack icon & recessed Header Search Bar
-- • Tab 1 (🐟 Fish): Responsive 3D Pixel Card Grid with animated rotating light rays on Top-4 & Rare+ fish,
--   rarity filter pills, Value/Rarity/Weight sort cycle, per-fish 🔒 Lock button & collapsible Catch Filter!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
local BaitConfig = require(Shared.Config.Bait)
local HarborConfig = require(Shared.Config.Harbor)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local TitlesConfig = require(Shared.Config.Titles)
local ItemsConfig = require(Shared.Config.Items)
local CatchRates = require(Shared.Util.CatchRates)
local TitleBadgeBuilder = require(Shared.Util.TitleBadgeBuilder)
local Progression = require(Shared.Config.Progression)
local PerfConfig = require(Shared.Config.PerfConfig)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)
local SizeTiers = require(Shared.Config.SizeTiers)
local CatchFilter = require(Shared.Util.CatchFilter)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)
local EffectsController = require(script.Parent.EffectsController)

type InvTab = "Fish" | "Rods" | "Boats" | "Gear" | "Items" | "Titles"
type SortMode = "Value" | "Rarity" | "Weight ↓" | "Weight ↑"
type BagWeightFilter = "All" | "5kg+" | "15kg+" | "50kg+" | "Giants"
type StallMode = "None" | "Market" | "Coral" | "Offshore"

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

type ItemCardEntry = {
	itemKey: string,
	kind: "Item" | "Bait" | "Potion",
	rawId: string,
	card: TextButton,
	stroke: UIStroke,
	hotbarBadge: TextLabel,
	stackBadge: TextLabel,
	nameLbl: TextLabel,
	metaLbl: TextLabel,
	vp: ViewportFrame,
	accentColor: Color3,
	isSelected: boolean,
}

type UnifiedItemDisplay = {
	key: string,
	kind: "Item" | "Bait" | "Potion",
	rawId: string,
	displayName: string,
	cardMeta: string,
	footerTip: string,
	rarity: string,
	accentColor: Color3,
	stackCount: number?,
	searchText: string,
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
local leftNavTabs: { [InvTab]: { btn: TextButton, setActive: (boolean) -> () } } = {}
local rarityPillButtons: { [string]: TextButton } = {}
local activeTab: InvTab = "Fish"
local activeRarityFilter = "All"
local activeWeightFilter: BagWeightFilter = "All"
local activeSortMode: SortMode = "Value"
local inspectorPanel: Frame
local inspectorVp: ViewportFrame
local inspectorTitleHost: Frame
local inspectorTitleLbl: TextLabel
local inspectorBadgeLbl: TextLabel
local inspectorCategoryLbl: TextLabel
local inspectorSubBox: Frame
local inspectorSubLbl: TextLabel
local inspectorDeltaFrame: Frame
local inspectorStatGrid: Frame
local inspectorActionBtn: TextButton
local inspectorActionFn: (() -> ())? = nil
local subHeaderBar: Frame
local subStatusPill: TextLabel
local subSortBtn: TextButton
local nonFishSortModes: { [InvTab]: number } = { Rods = 1, Boats = 1, Gear = 1, Items = 1, Titles = 1 }
local inspectedRows: { { key: string, card: { frame: GuiObject, setSelected: (boolean) -> () }, data: any } } = {}
local selectedInspectKey: string? = nil

type InspectorMeta = {
	badgeText: string?,
	categoryText: string?,
	deltaRows: { { label: string, current: string, nextVal: string? } }?,
	statTiles: { { label: string, value: string, color: Color3? } }?,
	ctaText: string?,
	ctaColor: Color3?,
	ctaClick: (() -> ())?,
	itemBadge: string?,
	customTitleId: string?,
	customTitleLocked: boolean?,
	customTitleAccent: Color3?,
}
local searchQuery = ""
local selectedAutoSpot = 1
local pendingCoachLockUid: string? = nil

local fishControlsRow: Frame
local fishActionRow: Frame
local weightFilterBtn: TextButton
local sortCycleBtn: TextButton
local catchFilterToggleBtn: TextButton
local fishGridFrame: Frame
local fishGridScroll: ScrollingFrame
local listScroll: ScrollingFrame
local recalcFishGrid: (() -> ())? = nil
local itemsGridFrame: Frame
local itemsGridScroll: ScrollingFrame
local recalcItemsGrid: (() -> ())? = nil
local fishEmptySlotPool: { Frame } = {}
local itemsEmptySlotPool: { Frame } = {}
local itemsFooterBar: Frame
local itemsFooterLbl: TextLabel
local itemsQuickSlotBtn: TextButton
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
local itemCardCache: { [string]: ItemCardEntry } = {}
local selectedUid: string? = nil
local selectedHotbarSlot: number? = nil
local selectedRodId: string? = nil
local selectedItemId: string? = nil
local lastItemClickId: string? = nil
local lastItemClickAt = 0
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

	-- Offshore exploring (on a Boat, Coral Bay, Mythic Zone, or outside Safe Harbor Basin)
	local onBoat = char:GetAttribute("OnBoat") == true
	local inHarborBasin = pos.X >= -442 and pos.X <= 175 and pos.Z >= -93 and pos.Z <= 93
	if onBoat or (state and state.onCoralBay == true) or not inHarborBasin then
		return "Offshore"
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
			if activeTab == "Fish" or activeTab == "Rods" or activeTab == "Items" then
				-- Refresh hint cleanly without touching any 3D cards
				local st = State.get()
				if hotbarHintLbl then
					if activeTab == "Rods" then
						hotbarHintLbl.Text = if selectedRodId and selectedRodId ~= st.equippedRod
							then "Tap Slot [1] (or EQUIP) to place Rod in Slot 1!"
							else "Slot [1] is locked to your Fishing Rod • Equip any Rod above!"
						hotbarHintLbl.TextColor3 = Palette.Colors.SeafoamRim
					elseif activeTab == "Items" then
						if selectedItemId and string.sub(selectedItemId, 1, 5) == "item:" then
							hotbarHintLbl.Text = "Tap Slot [2–5] (or press 2–5) to place item on Hotbar!"
							hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
						elseif selectedItemId and string.sub(selectedItemId, 1, 5) == "bait:" then
							hotbarHintLbl.Text = "Tap EQUIP BAIT above (or double-tap card) to attach Bait to your Rod!"
							hotbarHintLbl.TextColor3 = Palette.Colors.SeafoamRim
						elseif selectedItemId and string.sub(selectedItemId, 1, 7) == "potion:" then
							hotbarHintLbl.Text = "Tap DRINK POTION above (or double-tap card) to activate Luck Boost!"
							hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
						elseif selectedHotbarSlot then
							hotbarHintLbl.Text = string.format("Slot [%d] selected — tap another Slot [2–5] to swap, or × to clear!", selectedHotbarSlot)
							hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
						else
							hotbarHintLbl.Text = "Tap any owned Item, Bait, or Potion above to Equip, Drink, or Slot!"
							hotbarHintLbl.TextColor3 = Palette.Colors.DarkMutedText
						end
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
		tostring(selectedAutoSpot),
		tostring(state.equippedRod or ""),
		tostring(state.equippedBoat or ""),
		tostring(state.equippedTitle or ""),
		tostring(state.bag or ""),
		tostring(state.level or 1),
		tostring(state.autoRods or 0),
		computeStallMode(state),
	}
	if activeTab == "Fish" or activeTab == "Rods" or activeTab == "Items" then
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
		table.insert(parts, "B:" .. tostring(state.bucketLevel or 1) .. ":" .. tostring(state.customerLevel or 1) .. ":" .. tostring(state.aquariumLevel or 1) .. ":" .. tostring(state.aquariumCount or 0) .. ":" .. tostring(state.chestLevel or 0) .. ":" .. tostring(state.chestCount or 0) .. ":" .. tostring(state.offlineCapHours or 2))
		local netsMap = if type(state.nets) == "table" then state.nets else {}
		local netLvls = if type(state.netLevels) == "table" then state.netLevels else {}
		for _, n in ipairs(NetsConfig.List) do
			if netsMap[n.id] then
				table.insert(parts, n.id .. "@" .. tostring(NetsConfig.clampScoopLevel(netLvls[n.id])))
			end
		end
	elseif activeTab == "Items" then
		local itemsMap = if type(state.items) == "table" then state.items else {}
		for _, itemDef in ipairs(ItemsConfig.List) do
			table.insert(parts, itemDef.id .. ":" .. (if itemsMap[itemDef.id] == true then "1" else "0"))
		end
		local baitMap = if type(state.bait) == "table" then state.bait else {}
		table.insert(parts, "EB:" .. tostring(state.equippedBait or ""))
		for _, bDef in ipairs(BaitConfig.List) do
			table.insert(parts, "B_" .. bDef.id .. ":" .. tostring(tonumber(baitMap[bDef.id]) or 0))
		end
		local pots = if type(state.potions) == "table" then state.potions else {}
		local boost = state.activeLuckBoost
		local actPotId = if type(boost) == "table" and (tonumber(boost.expiresAt) or 0) > State.getServerNow()
			then tostring(boost.potionId or "")
			else ""
		table.insert(parts, "AP:" .. actPotId)
		for _, pDef in ipairs(DailyRewardsConfig.Potions) do
			table.insert(parts, "P_" .. pDef.id .. ":" .. tostring(tonumber(pots[pDef.id]) or 0))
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

-- Subtle inline 3D thumbnail hover-spin controller (NO showroom modal inside Inventory!)
local hoveredInvPreview: { cam: Camera, center: Vector3, dist: number, baseDir: Vector3, angle: number }? = nil
local invSpinConn: RBXScriptConnection? = nil

local function stopInvHoverSpin()
	hoveredInvPreview = nil
	if invSpinConn then
		invSpinConn:Disconnect()
		invSpinConn = nil
	end
end

local function startInvHoverSpin(cam: Camera, center: Vector3, dist: number, baseDir: Vector3)
	hoveredInvPreview = { cam = cam, center = center, dist = dist, baseDir = baseDir, angle = 0 }
	if invSpinConn then
		return
	end
	invSpinConn = RunService.RenderStepped:Connect(function(dt)
		local h = hoveredInvPreview
		if not h or not h.cam.Parent or not UIState.isMenuOpen("Bag") then
			stopInvHoverSpin()
			return
		end
		h.angle = (h.angle + math.min(dt, 0.05) * 1.15) % (math.pi * 2)
		local rotated = (CFrame.Angles(0, h.angle, 0):VectorToWorldSpace(h.baseDir)).Unit
		h.cam.CFrame = CFrame.lookAt(h.center + rotated * h.dist, h.center)
	end)
end

-- Mounts a framed inline 3D ViewportFrame thumbnail on the left of any Inventory row (zero showroom button!)
local function attachInlineModelPreview(
	row: GuiObject,
	spec: ShopPreviewBuilder.PreviewSpec,
	accentCol: Color3,
	boxSize: number,
	dimLocked: boolean?
)
	local box = Instance.new("Frame")
	box.Name = "ModelPreviewBox"
	box.Size = UDim2.fromOffset(boxSize, boxSize)
	box.Position = UDim2.new(0, 8, 0.5, 0)
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.BackgroundColor3 = Palette.Colors.DarkInnerBg
	box.BorderSizePixel = 0
	box.ClipsDescendants = true
	box.ZIndex = 28
	box.Parent = row
	ChunkyUI.addCorner(box, UDim.new(0, 9))
	ChunkyUI.addStroke(box, 2.0, accentCol)
	ChunkyUI.addCardAura(box, accentCol, {
		sunburst = true,
		rarity = "Rare",
		zIndex = 28,
	})

	local vp = Instance.new("ViewportFrame")
	vp.Name = "ModelPreview"
	vp.Size = UDim2.fromScale(0.96, 0.96)
	vp.Position = UDim2.fromScale(0.5, 0.5)
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.BackgroundTransparency = 1
	vp.ImageTransparency = if dimLocked then 0.45 else 0
	vp.ZIndex = 30
	vp.Parent = box

	local model, viewDir, zoomMult = ShopPreviewBuilder.build(spec)
	local center, dist, baseDir = ChunkyUI.setViewportModel(vp, model, viewDir, zoomMult)
	local vpCam = vp.CurrentCamera
	if vpCam and center and dist and baseDir then
		row.MouseEnter:Connect(function()
			startInvHoverSpin(vpCam, center, dist, baseDir)
		end)
		row.MouseLeave:Connect(function()
			if hoveredInvPreview and hoveredInvPreview.cam == vpCam then
				stopInvHoverSpin()
				if vpCam.Parent then
					vpCam.CFrame = CFrame.lookAt(center + baseDir * dist, center)
				end
			end
		end)
	end
end

local function applyInspectorSelection(key: string, fromClick: boolean?)
	if not inspectorPanel then
		return
	end
	local chosen: any = nil
	for _, r in ipairs(inspectedRows) do
		local isSel = (r.key == key)
		r.card.setSelected(isSel)
		if isSel then
			chosen = r.data
		end
	end
	if not chosen and #inspectedRows > 0 then
		chosen = inspectedRows[1].data
		inspectedRows[1].card.setSelected(true)
		selectedInspectKey = inspectedRows[1].key
	end
	if not chosen then
		return
	end

	local meta: InspectorMeta? = chosen.meta
	inspectorTitleLbl.Text = chosen.title or "Item"

	local badgeTxt = if meta and meta.badgeText then meta.badgeText else chosen.btnText
	if badgeTxt and badgeTxt ~= "" then
		inspectorBadgeLbl.Visible = true
		inspectorBadgeLbl.Text = "  " .. badgeTxt .. "  "
	else
		inspectorBadgeLbl.Visible = false
	end

	local catTxt = if meta and meta.categoryText then meta.categoryText else (string.upper(tostring(activeTab)) .. " INSPECTOR")
	inspectorCategoryLbl.Text = "  " .. catTxt .. "  "

	-- Clear previous dynamic delta rows / stat tiles
	for _, ch in ipairs(inspectorDeltaFrame:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	for _, ch in ipairs(inspectorStatGrid:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	if meta and meta.deltaRows and #meta.deltaRows > 0 then
		inspectorDeltaFrame.Visible = true
		inspectorStatGrid.Visible = false
		inspectorSubBox.Visible = false
		for idx, rowInfo in ipairs(meta.deltaRows) do
			local rFrame = Instance.new("Frame")
			rFrame.Name = "DeltaRow_" .. tostring(idx)
			rFrame.Size = UDim2.new(1, 0, 0, 22)
			rFrame.BackgroundColor3 = Palette.HarborModal.CardDark
			rFrame.BorderSizePixel = 0
			rFrame.LayoutOrder = idx
			rFrame.ZIndex = 29
			rFrame.Parent = inspectorDeltaFrame
			ChunkyUI.addCorner(rFrame, UDim.new(0, 5))

			ChunkyUI.createLabel({
				name = "Lbl",
				text = rowInfo.label,
				size = UDim2.new(0.46, -6, 1, 0),
				position = UDim2.fromOffset(8, 0),
				textColor = Palette.HarborModal.MutedSlate,
				textSize = 11,
				font = Palette.Fonts.Body,
				xAlign = Enum.TextXAlignment.Left,
				parent = rFrame,
				zIndex = 30,
			})

			local valStr = if rowInfo.nextVal and rowInfo.nextVal ~= ""
				then (rowInfo.current .. " → " .. rowInfo.nextVal)
				else rowInfo.current
			ChunkyUI.createLabel({
				name = "Val",
				text = valStr,
				size = UDim2.new(0.54, -8, 1, 0),
				position = UDim2.new(0.46, 0, 0, 0),
				textColor = if rowInfo.nextVal then Color3.fromRGB(108, 238, 146) else Color3.new(1, 1, 1),
				textSize = 11,
				font = Palette.Fonts.Body,
				xAlign = Enum.TextXAlignment.Right,
				parent = rFrame,
				zIndex = 30,
			})
		end
	elseif meta and meta.statTiles and #meta.statTiles > 0 then
		inspectorDeltaFrame.Visible = false
		inspectorStatGrid.Visible = true
		inspectorSubBox.Visible = false
		for idx, tileInfo in ipairs(meta.statTiles) do
			ChunkyUI.createInspectorStatTile({
				name = "StatTile_" .. tostring(idx),
				label = tileInfo.label,
				value = tileInfo.value,
				valueColor = tileInfo.color,
				parent = inspectorStatGrid,
				zIndex = 29,
				layoutOrder = idx,
			})
		end
	else
		inspectorDeltaFrame.Visible = false
		inspectorStatGrid.Visible = false
		inspectorSubBox.Visible = true
		inspectorSubLbl.Text = chosen.subtitle or ""
	end

	local ctaTxt = if meta and meta.ctaText then meta.ctaText else chosen.btnText
	local ctaCol = if meta and meta.ctaColor then meta.ctaColor else chosen.btnColor
	local ctaCb = if meta and meta.ctaClick ~= nil then meta.ctaClick else chosen.onClick
	if ctaTxt and ctaTxt ~= "" then
		inspectorActionBtn.Visible = true
		inspectorActionBtn.Text = ctaTxt
		inspectorActionBtn.BackgroundColor3 = ctaCol or Palette.Colors.Success
		inspectorActionFn = ctaCb
		inspectorActionBtn.Active = (ctaCb ~= nil)
	else
		inspectorActionBtn.Visible = false
		inspectorActionFn = nil
	end

	if meta and meta.customTitleId then
		if inspectorVp then
			inspectorVp.Visible = false
		end
		if inspectorTitleHost then
			inspectorTitleHost.Visible = true
			for _, ch in ipairs(inspectorTitleHost:GetChildren()) do
				if ch:IsA("GuiObject") then
					ch:Destroy()
				end
			end
			local accentCol = meta.customTitleAccent or Palette.HarborModal.BrassGold
			local stage = Instance.new("Frame")
			stage.Name = "TitleStage"
			stage.Size = UDim2.new(1, -16, 0, 74)
			stage.Position = UDim2.new(0.5, 0, 0, 12)
			stage.AnchorPoint = Vector2.new(0.5, 0)
			stage.BackgroundColor3 = Color3.fromRGB(16, 26, 42)
			stage.BorderSizePixel = 0
			stage.ZIndex = 29
			stage.Parent = inspectorTitleHost
			ChunkyUI.addCorner(stage, UDim.new(0, 8))
			ChunkyUI.addStroke(stage, 1.5, accentCol)

			local bannerHost = Instance.new("Frame")
			bannerHost.Name = "BannerHost"
			bannerHost.Size = UDim2.new(0.92, 0, 0.78, 0)
			bannerHost.Position = UDim2.fromScale(0.5, 0.5)
			bannerHost.AnchorPoint = Vector2.new(0.5, 0.5)
			bannerHost.BackgroundTransparency = 1
			bannerHost.ZIndex = 30
			bannerHost.Parent = stage
			TitleBadgeBuilder.build(meta.customTitleId, bannerHost, "Banner", 31)

			if meta.customTitleLocked then
				local lockPill = Instance.new("TextLabel")
				lockPill.Name = "LockTag"
				lockPill.Size = UDim2.fromOffset(64, 18)
				lockPill.Position = UDim2.new(1, -6, 0, 6)
				lockPill.AnchorPoint = Vector2.new(1, 0)
				lockPill.BackgroundColor3 = Color3.fromRGB(28, 34, 46)
				lockPill.FontFace = Palette.Fonts.Body
				lockPill.TextSize = 10
				lockPill.TextColor3 = Color3.fromRGB(220, 228, 240)
				lockPill.Text = "🔒 LOCKED"
				lockPill.ZIndex = 34
				lockPill.Parent = stage
				ChunkyUI.addCorner(lockPill, UDim.new(0, 4))
			end

			local lp = Players.LocalPlayer
			local dispName = if lp then lp.DisplayName else "Captain"
			ChunkyUI.createLabel({
				name = "DisplayNamePreview",
				text = dispName .. "  (Overhead Preview)",
				size = UDim2.new(1, -12, 0, 22),
				position = UDim2.new(0.5, 0, 0, 92),
				anchorPoint = Vector2.new(0.5, 0),
				textColor = if meta.customTitleLocked then Palette.HarborModal.MutedSlate else Color3.fromRGB(238, 244, 255),
				textSize = 12,
				font = Palette.Fonts.Body,
				parent = inspectorTitleHost,
				zIndex = 29,
			})
			if fromClick then
				EffectsController.playSound(if meta.customTitleLocked then "UiClick" else "RewardSparkle")
			end
		end
	else
		if inspectorTitleHost then
			inspectorTitleHost.Visible = false
		end
		if inspectorVp then
			inspectorVp.Visible = true
		end
		if chosen.previewSpec then
			local model, viewDir, zoomMult = ShopPreviewBuilder.build(chosen.previewSpec)
			if model then
				local center, dist, baseDir = ChunkyUI.setViewportModel(inspectorVp, model, viewDir, (zoomMult or 1) * 1.12)
				ChunkyUI.bindViewportDragSpin(inspectorVp, center, dist, baseDir)
			end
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
	onClick: (() -> ())?,
	previewSpec: ShopPreviewBuilder.PreviewSpec?,
	previewAccent: Color3?,
	meta: InspectorMeta?
)
	local hasTitlePreview = meta ~= nil and meta.customTitleId ~= nil
	local hasPreview = (previewSpec ~= nil) or hasTitlePreview
	local rowH = if hasPreview then 72 else 64
	local leftPad = if hasTitlePreview then 146 elseif previewSpec ~= nil then 78 else 12
	local rightPad = if btnText ~= "" then 106 else 14
	local rowKey = activeTab .. "_" .. tostring(order) .. "_" .. title

	local card = ChunkyUI.createModalCard({
		name = "InvRow_" .. tostring(order),
		size = UDim2.new(1, -6, 0, rowH),
		bgColor = Palette.HarborModal.CardBg,
		borderColor = accentColor or Palette.HarborModal.CardBorder,
		parent = listScroll,
		zIndex = 27,
		clickable = true,
		onClick = function()
			selectedInspectKey = rowKey
			applyInspectorSelection(rowKey, true)
		end,
	})
	local row = card.frame
	row.LayoutOrder = order

	table.insert(inspectedRows, {
		key = rowKey,
		card = card,
		data = {
			title = title,
			subtitle = subtitle,
			btnText = btnText,
			btnColor = btnColor,
			accentColor = accentColor,
			onClick = onClick,
			previewSpec = previewSpec,
			previewAccent = previewAccent,
			meta = meta,
		},
	})

	if hasTitlePreview and meta and meta.customTitleId then
		local titleBox = Instance.new("Frame")
		titleBox.Name = "TitleBadgePreviewBox"
		titleBox.Size = UDim2.fromOffset(128, 48)
		titleBox.Position = UDim2.new(0, 8, 0.5, 0)
		titleBox.AnchorPoint = Vector2.new(0, 0.5)
		titleBox.BackgroundColor3 = Palette.Colors.DarkInnerBg
		titleBox.BorderSizePixel = 0
		titleBox.ClipsDescendants = true
		titleBox.ZIndex = 28
		titleBox.Parent = row
		ChunkyUI.addCorner(titleBox, UDim.new(0, 8))
		ChunkyUI.addStroke(titleBox, 1.5, previewAccent or accentColor or Palette.HarborModal.CardBorder)
		local badgeStage = Instance.new("Frame")
		badgeStage.Name = "Stage"
		badgeStage.Size = UDim2.new(0.92, 0, 0.84, 0)
		badgeStage.Position = UDim2.fromScale(0.5, 0.5)
		badgeStage.AnchorPoint = Vector2.new(0.5, 0.5)
		badgeStage.BackgroundTransparency = 1
		badgeStage.ZIndex = 29
		badgeStage.Parent = titleBox
		TitleBadgeBuilder.build(meta.customTitleId, badgeStage, "Card", 31)
		if meta.customTitleLocked then
			local dim = Instance.new("Frame")
			dim.Name = "LockedDim"
			dim.Size = UDim2.fromScale(1, 1)
			dim.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
			dim.BackgroundTransparency = 0.42
			dim.BorderSizePixel = 0
			dim.ZIndex = 34
			dim.Parent = titleBox
		end
	elseif previewSpec then
		attachInlineModelPreview(row, previewSpec, previewAccent or accentColor or Palette.Colors.HeaderSky, 58, false)
	end

	local tLbl = ChunkyUI.createLabel({
		name = "Title",
		text = title,
		size = UDim2.new(1, -(leftPad + rightPad), 0, 22),
		position = UDim2.new(0, leftPad, 0, if hasPreview then 9 else 8),
		textColor = Palette.Colors.SailCream,
		textSize = 14,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local sLbl = ChunkyUI.createLabel({
		name = "Sub",
		text = subtitle,
		size = UDim2.new(1, -(leftPad + rightPad), 0, 32),
		position = UDim2.new(0, leftPad, 0, if hasPreview then 33 else 30),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	sLbl.TextWrapped = true

	if btnText ~= "" then
		ChunkyUI.createGlossyButton({
			name = "ActBtn",
			text = btnText,
			size = UDim2.fromOffset(88, 32),
			position = UDim2.new(1, -10, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = btnColor,
			font = Palette.Fonts.Body,
			textSize = 11,
			parent = row,
			zIndex = 28,
			onClick = function()
				selectedInspectKey = rowKey
				applyInspectorSelection(rowKey)
				if onClick then
					onClick()
				end
			end,
		})
	end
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
	elseif stallMode == "Offshore" then
		local chestLvl = math.floor(tonumber(state and state.chestLevel) or 0)
		local eqBoat = state and state.equippedBoat
		local boatInfo = if type(eqBoat) == "string" then BoatsConfig.ById[eqBoat] else nil
		local courierUnlocked = chestLvl >= 1 and boatInfo ~= nil and (boatInfo.order or 0) >= (HarborConfig.Chest.minCourierBoatOrder or 3)
		local unlockedCount = 0
		for _, bf in ipairs((state and state.bagContents) or {}) do
			if type(bf) == "table" and bf.locked ~= true then
				unlockedCount += 1
			end
		end

		lockRareBtn.Size = UDim2.new(0.28, 0, 0, 36)
		secondaryBtn.Visible = false
		if courierUnlocked then
			primaryBtn.Visible = true
			primaryBtn.Text = if unlockedCount > 0
				then string.format("👻 SEND TO CHEST (%d)", unlockedCount)
				else "👻 COURIER (0 UNLOCKED)"
			primaryBtn.BackgroundColor3 = if unlockedCount > 0 then Color3.fromRGB(44, 178, 212) else disabledCol
			primaryBtn.Size = UDim2.new(0.69, 0, 0, 36)
			primaryBtn.Position = UDim2.new(0.30, 0, 0.5, 0)
			if stallHintLbl then
				stallHintLbl.Visible = false
			end
		else
			primaryBtn.Visible = false
			if stallHintLbl then
				stallHintLbl.Visible = true
				if chestLvl < 1 then
					stallHintLbl.Text = "🔒 Ghost Courier: Buy Storage Chest on plot + Boat Lv.3+"
				else
					stallHintLbl.Text = "🔒 Ghost Courier unlocks with Boat Lv.3+ (Trawler+)"
				end
				stallHintLbl.TextColor3 = Palette.Colors.HarborBrass
			end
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
	hotbarTray.Visible = true

	local isRodsTab = (activeTab == "Rods")
	local isFishTab = (activeTab == "Fish")
	hotbarTray.Position = if isFishTab then UDim2.new(0, 0, 1, -142) else UDim2.new(0, 0, 1, -70)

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
		elseif activeTab == "Boats" then
			hotbarHintLbl.Text = "Slot [1] Rod • Equip or recall any Boat above!"
			hotbarHintLbl.TextColor3 = Palette.HarborModal.MutedSlate
		elseif activeTab == "Gear" then
			hotbarHintLbl.Text = "Slot [1] Rod • Gear passive effects active on plot & bag!"
			hotbarHintLbl.TextColor3 = Palette.HarborModal.MutedSlate
		elseif activeTab == "Items" then
			if selectedItemId and string.sub(selectedItemId, 1, 5) == "item:" then
				hotbarHintLbl.Text = "Tap Slot [2–5] (or press 2–5) to place item on Hotbar!"
				hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
			elseif selectedItemId and string.sub(selectedItemId, 1, 5) == "bait:" then
				hotbarHintLbl.Text = "Tap EQUIP BAIT above (or double-tap card) to attach Bait to your Rod!"
				hotbarHintLbl.TextColor3 = Palette.Colors.SeafoamRim
			elseif selectedItemId and string.sub(selectedItemId, 1, 7) == "potion:" then
				hotbarHintLbl.Text = "Tap DRINK POTION above (or double-tap card) to activate Luck Boost!"
				hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
			elseif selectedHotbarSlot then
				hotbarHintLbl.Text = string.format("Slot [%d] selected — tap another Slot [2–5] to swap, or × to clear!", selectedHotbarSlot)
				hotbarHintLbl.TextColor3 = Palette.Colors.HarborBrass
			else
				hotbarHintLbl.Text = "Tap any owned Item, Bait, or Potion above to Equip, Drink, or Slot!"
				hotbarHintLbl.TextColor3 = Palette.Colors.DarkMutedText
			end
		elseif activeTab == "Titles" then
			hotbarHintLbl.Text = "Slot [1] Rod • Equip or unequip titles to display overhead!"
			hotbarHintLbl.TextColor3 = Palette.HarborModal.MutedSlate
		elseif selectedUid then
			local selOddsStr = ""
			if type(state.bagContents) == "table" then
				for _, bf in ipairs(state.bagContents) do
					if type(bf) == "table" and bf.uid == selectedUid then
						local fishInfo = FishConfig.ById[bf.fishId]
						if fishInfo then
							local hz, hn = CatchRates.resolveZoneForFish(fishInfo, fishInfo.zone)
							local mutId = if type(bf.mutations) == "table" and bf.mutations[1] then bf.mutations[1] else bf.mutation
							local gTier = SizeTiers.classify(bf.fishId, tonumber(bf.bestWeight or bf.weight))
							local prob = CatchRates.getCombinedCatchChance(bf.fishId, hz, 1.0, hn, mutId, if gTier then gTier.id else nil)
							local odds = CatchRates.formatOdds(prob, false)
							if odds ~= "—" then
								selOddsStr = string.format("🎯 %s • ", odds)
							end
						end
						break
					end
				end
			end
			hotbarHintLbl.Text = selOddsStr .. "Tap Slot [2–5] (or press 2–5) to place!"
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
		local rodModel, viewDir, zoomMult = ShopPreviewBuilder.build({ kind = "Rod", id = rodInfo.id, level = rodLvl })
		ChunkyUI.setViewportModel(s1.vp, rodModel, viewDir, zoomMult * 0.98)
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
	local isTargetingFishSlot = (activeTab == "Fish" and selectedUid ~= nil)
		or (activeTab == "Items" and selectedItemId ~= nil and string.sub(selectedItemId, 1, 5) == "item:")

	for idx = 2, 5 do
		local slot = hotbarSlotsUI[idx]
		local uid = assigned[tostring(idx)]
		local parsedItemId = ItemsConfig.parseHotbarToken(uid)
		local itemInfo = if parsedItemId and type(state.items) == "table" and state.items[parsedItemId] == true
			then ItemsConfig.ById[parsedItemId]
			else nil
		local fish = if not itemInfo and type(uid) == "string" then fishByUid[uid] else nil
		local isPickedSlot = (not isRodsTab) and (selectedHotbarSlot == idx)

		slot.dimOverlay.Visible = isRodsTab

		if itemInfo then
			local itemKey = "Item::" .. itemInfo.id
			slot.fishUid = uid
			slot.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
			ChunkyUI.clearMutationGradient(slot.innerRimStroke)
			ChunkyUI.clearMutationGradient(slot.subLbl)
			slot.innerRimStroke.Color = itemInfo.accentColor
			slot.innerRimStroke.Thickness = 1.6
			slot.innerRimStroke.Transparency = 0.12
			slot.iconLbl.Visible = false
			slot.vp.Visible = true
			if slot.lastFishKey ~= itemKey then
				slot.lastFishKey = itemKey
				local model, viewDir, zoomMult = ShopPreviewBuilder.build({ kind = "Item", id = itemInfo.id })
				ChunkyUI.setViewportModel(slot.vp, model, viewDir, zoomMult * 0.96)
			end
			slot.subLbl.Text = itemInfo.shortName
			slot.subLbl.TextColor3 = itemInfo.accentColor
			if slot.clearBtn then
				slot.clearBtn.Visible = not isRodsTab
			end
		elseif fish then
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
		rainbow = false,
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

local function findHotbarSlotForItem(state: any, itemId: string): number?
	local assigned = if type(state) == "table" and type(state.hotbarSlots) == "table" then state.hotbarSlots else {}
	for sIdx = 2, 5 do
		if ItemsConfig.parseHotbarToken(assigned[tostring(sIdx)]) == itemId then
			return sIdx
		end
	end
	return nil
end

local function applyItemCardVisualState(entry: ItemCardEntry)
	if entry.isSelected then
		entry.stroke.Color = Palette.Colors.HarborBrass
		entry.stroke.Thickness = 3.0
		entry.card.BackgroundColor3 = Color3.fromRGB(36, 46, 66)
	else
		entry.stroke.Color = entry.accentColor
		entry.stroke.Thickness = 2.0
		entry.card.BackgroundColor3 = Palette.Colors.DarkInnerBg
	end
end

local function parseUnifiedItemKey(key: string?): (("Item" | "Bait" | "Potion")?, string?)
	if type(key) ~= "string" then
		return nil, nil
	end
	if string.sub(key, 1, 5) == "item:" then
		return "Item", string.sub(key, 6)
	elseif string.sub(key, 1, 5) == "bait:" then
		return "Bait", string.sub(key, 6)
	elseif string.sub(key, 1, 7) == "potion:" then
		return "Potion", string.sub(key, 8)
	end
	return nil, nil
end

local function collectOwnedUnifiedItems(state: any): { UnifiedItemDisplay }
	local out: { UnifiedItemDisplay } = {}
	local itemsMap = if type(state) == "table" and type(state.items) == "table" then state.items else {}
	for _, itemDef in ipairs(ItemsConfig.List) do
		if itemsMap[itemDef.id] == true then
			table.insert(out, {
				key = "item:" .. itemDef.id,
				kind = "Item",
				rawId = itemDef.id,
				displayName = itemDef.displayName,
				cardMeta = itemDef.cardMeta or itemDef.category,
				footerTip = itemDef.footerTip or itemDef.description,
				rarity = itemDef.rarity,
				accentColor = itemDef.accentColor,
				stackCount = nil,
				searchText = itemDef.displayName .. " " .. itemDef.category .. " " .. (itemDef.footerTip or "") .. " " .. itemDef.description,
			})
		end
	end

	local baitMap = if type(state) == "table" and type(state.bait) == "table" then state.bait else {}
	for _, bDef in ipairs(BaitConfig.List) do
		local qty = math.max(0, math.floor(tonumber(baitMap[bDef.id]) or 0))
		if qty > 0 then
			local fastPct = math.floor((1.0 - bDef.biteSpeedMult) * 100 + 0.5)
			local rar = if bDef.order >= 5 then "Mythic" elseif bDef.order >= 4 then "Legendary" elseif bDef.order >= 3 then "Epic" elseif bDef.order >= 2 then "Rare" else "Uncommon"
			table.insert(out, {
				key = "bait:" .. bDef.id,
				kind = "Bait",
				rawId = bDef.id,
				displayName = bDef.displayName,
				cardMeta = string.format("+%.2f Luck • +%d%% Bite", bDef.luckBonus, fastPct),
				footerTip = string.format("+%.2f Luck • +%d%% Bite • %.2g× Mut (×%d left)", bDef.luckBonus, fastPct, bDef.mutationMultiplier, qty),
				rarity = rar,
				accentColor = bDef.color,
				stackCount = qty,
				searchText = bDef.displayName .. " bait lure " .. bDef.description,
			})
		end
	end

	local potMap = if type(state) == "table" and type(state.potions) == "table" then state.potions else {}
	for _, pDef in ipairs(DailyRewardsConfig.Potions) do
		local qty = math.max(0, math.floor(tonumber(potMap[pDef.id]) or 0))
		if qty > 0 then
			local mins = math.floor(pDef.durationSeconds / 60)
			local rar = if pDef.tierOrder >= 4 then "Mythic" elseif pDef.tierOrder >= 3 then "Legendary" elseif pDef.tierOrder >= 2 then "Epic" else "Rare"
			table.insert(out, {
				key = "potion:" .. pDef.id,
				kind = "Potion",
				rawId = pDef.id,
				displayName = pDef.displayName,
				cardMeta = string.format("%s • %dm", pDef.shortLabel, mins),
				footerTip = string.format("%s for %d min (×%d owned)", pDef.shortLabel, mins, qty),
				rarity = rar,
				accentColor = pDef.color,
				stackCount = qty,
				searchText = pDef.displayName .. " potion elixir luck " .. pDef.description,
			})
		end
	end

	return out
end

local function updateItemsFooter(state: any)
	if not itemsFooterLbl or not itemsQuickSlotBtn then
		return
	end
	local ownedAll = collectOwnedUnifiedItems(state)
	local kind, rawId = parseUnifiedItemKey(selectedItemId)
	local selEntry: UnifiedItemDisplay? = nil
	if selectedItemId then
		for _, e in ipairs(ownedAll) do
			if e.key == selectedItemId then
				selEntry = e
				break
			end
		end
	end

	if selEntry and kind and rawId then
		if kind == "Item" then
			local slottedIdx = findHotbarSlotForItem(state, rawId)
			itemsFooterLbl.Text = string.format("🔥 %s — %s", selEntry.displayName, selEntry.footerTip)
			itemsFooterLbl.TextColor3 = Palette.Colors.SailCream
			itemsQuickSlotBtn.Visible = true
			itemsQuickSlotBtn.Text = if slottedIdx then ("× Unslot [#" .. tostring(slottedIdx) .. "]") else "⚡ Quick Slot"
			itemsQuickSlotBtn.BackgroundColor3 = if slottedIdx then Palette.HarborModal.BrassGold else Palette.Colors.Success
		elseif kind == "Bait" then
			local isEq = (state.equippedBait == rawId)
			itemsFooterLbl.Text = string.format("🪱 %s — %s", selEntry.displayName, selEntry.footerTip)
			itemsFooterLbl.TextColor3 = Palette.Colors.SailCream
			itemsQuickSlotBtn.Visible = true
			itemsQuickSlotBtn.Text = if isEq then "× UNEQUIP BAIT" else "🪱 EQUIP BAIT"
			itemsQuickSlotBtn.BackgroundColor3 = if isEq then Palette.HarborModal.BrassGold else Palette.Colors.Success
		elseif kind == "Potion" then
			local pDef = DailyRewardsConfig.PotionById[rawId]
			local boost = state.activeLuckBoost
			local isAct = type(boost) == "table" and (tonumber(boost.expiresAt) or 0) > State.getServerNow() and boost.potionId == rawId
			itemsFooterLbl.Text = string.format("%s %s — %s", if pDef then pDef.icon else "🧪", selEntry.displayName, selEntry.footerTip)
			itemsFooterLbl.TextColor3 = Palette.Colors.SailCream
			itemsQuickSlotBtn.Visible = true
			itemsQuickSlotBtn.Text = if isAct then "🧪 EXTEND BOOST" else "🧪 DRINK POTION"
			itemsQuickSlotBtn.BackgroundColor3 = if isAct then Palette.HarborModal.BrassGold else Palette.Colors.Success
		end
	else
		local eqBaitId = if type(state.equippedBait) == "string" then state.equippedBait else nil
		local eqDef = if eqBaitId then BaitConfig.ById[eqBaitId] else nil
		local baitTag = if eqDef then ("  •  Active Bait: " .. eqDef.shortName) else ""
		itemsFooterLbl.Text = if #ownedAll > 0
			then string.format("🎒 Owned: %d %s%s  •  Tap any card to Equip or Drink!", #ownedAll, if #ownedAll == 1 then "Item" else "Items", baitTag)
			else "🎒 No Items, Bait, or Potions yet! Visit Trading Island or Messina Town Stalls."
		itemsFooterLbl.TextColor3 = Palette.Colors.DarkMutedText
		itemsQuickSlotBtn.Visible = false
	end
end

local function updateItemSelectionInPlace(state: any)
	for itemKey, entry in pairs(itemCardCache) do
		local nextSel = (selectedItemId ~= nil and itemKey == selectedItemId)
		if entry.isSelected ~= nextSel then
			entry.isSelected = nextSel
			applyItemCardVisualState(entry)
		end
	end
	updateItemsFooter(state)
	refreshHotbarTray(state)
end

local function quickUseOrSlotUnifiedItem(itemKey: string)
	local kind, rawId = parseUnifiedItemKey(itemKey)
	if not kind or not rawId then
		return
	end
	local stNow = State.get()
	if kind == "Bait" then
		local qty = if type(stNow.bait) == "table" then (tonumber(stNow.bait[rawId]) or 0) else 0
		if qty <= 0 then
			return
		end
		EffectsController.playSound("TabSwitch")
		local isEq = (stNow.equippedBait == rawId)
		Net.get("EquipBait"):FireServer(if isEq then nil else rawId)
		return
	elseif kind == "Potion" then
		local qty = if type(stNow.potions) == "table" then (tonumber(stNow.potions[rawId]) or 0) else 0
		if qty <= 0 then
			return
		end
		EffectsController.playSound("TabSwitch")
		Net.get("UsePotion"):FireServer(rawId)
		return
	end

	-- Equippable Tool Item (MessinaTorch) -> Hotbar Slots 2..5
	local itemsMap = if type(stNow.items) == "table" then stNow.items else {}
	if itemsMap[rawId] ~= true then
		return
	end
	local slottedIdx = findHotbarSlotForItem(stNow, rawId)
	if slottedIdx then
		EffectsController.playSound("TabSwitch")
		selectedItemId = nil
		Net.get("SetHotbarSlot"):FireServer("Clear", slottedIdx)
		updateItemSelectionInPlace(stNow)
		return
	end
	local hbNow = if type(stNow.hotbarSlots) == "table" then stNow.hotbarSlots else {}
	local freeSlot: number? = nil
	for sIdx = 2, 5 do
		if hbNow[tostring(sIdx)] == nil then
			freeSlot = sIdx
			break
		end
	end
	if freeSlot then
		EffectsController.playSound("TabSwitch")
		selectedItemId = nil
		Net.get("SetHotbarSlot"):FireServer("Assign", freeSlot, ItemsConfig.toHotbarToken(rawId))
		updateItemSelectionInPlace(stNow)
	else
		selectedItemId = itemKey
		selectedHotbarSlot = nil
		updateItemSelectionInPlace(stNow)
		flashHotbarHint("Hotbar full! Tap any Slot [2–5] below to replace it.")
	end
end

local function createCachedItemCard(itemDef: UnifiedItemDisplay): ItemCardEntry
	local card = Instance.new("TextButton")
	card.Name = "ItemCard_" .. itemDef.kind .. "_" .. itemDef.rawId
	card.Size = UDim2.fromOffset(112, 124)
	card.BackgroundColor3 = Palette.Colors.DarkInnerBg
	card.BorderSizePixel = 0
	card.Text = ""
	card.AutoButtonColor = false
	card.ZIndex = 27
	card.Parent = itemsGridScroll
	local cardStroke = ChunkyUI.addStroke(card, 2.0, itemDef.accentColor)

	ChunkyUI.addCardAura(card, itemDef.accentColor, {
		sunburst = true,
		slash = true,
		rarity = itemDef.rarity,
		spinSpeed = 24,
		zIndex = 27,
	})

	local hotbarBadge = ChunkyUI.createLabel({
		name = "HotbarBadge",
		text = "HB #2",
		size = UDim2.fromOffset(56, 17),
		position = UDim2.new(0, 5, 0, 5),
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

	local stackBadge = ChunkyUI.createLabel({
		name = "StackBadge",
		text = "×1",
		size = UDim2.fromOffset(38, 17),
		position = UDim2.new(1, -5, 0, 5),
		anchorPoint = Vector2.new(1, 0),
		textColor = Palette.Colors.SailCream,
		textSize = 10,
		font = Palette.Fonts.Heading,
		parent = card,
		zIndex = 31,
		stroke = true,
	})
	stackBadge.BackgroundTransparency = 0.12
	stackBadge.BackgroundColor3 = Palette.Colors.DarkPanelBg
	ChunkyUI.addStroke(stackBadge, 1.4, Palette.Colors.OutlineDark)
	stackBadge.Visible = false

	local vp = Instance.new("ViewportFrame")
	vp.Name = "ItemViewport"
	vp.Size = UDim2.fromScale(0.92, 0.64)
	vp.Position = UDim2.fromScale(0.5, 0.38)
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.BackgroundTransparency = 1
	vp.ZIndex = 29
	vp.Parent = card
	local model, viewDir, zoomMult = ShopPreviewBuilder.build({ kind = itemDef.kind, id = itemDef.rawId })
	ChunkyUI.setViewportModel(vp, model, viewDir, (zoomMult or 1.1) * 1.05)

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
		name = "ItemName",
		text = itemDef.displayName,
		size = UDim2.new(1, -6, 0, 20),
		position = UDim2.new(0, 3, 0, 1),
		textColor = Palette.Colors.SailCream,
		textSize = 11,
		parent = scrim,
		zIndex = 31,
		stroke = true,
	})
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local metaLbl = ChunkyUI.createLabel({
		name = "ItemMeta",
		text = itemDef.cardMeta,
		size = UDim2.new(1, -6, 0, 17),
		position = UDim2.new(0, 3, 0, 21),
		textColor = itemDef.accentColor,
		textSize = 10,
		parent = scrim,
		zIndex = 31,
		stroke = true,
	})
	metaLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local entry: ItemCardEntry = {
		itemKey = itemDef.key,
		kind = itemDef.kind,
		rawId = itemDef.rawId,
		card = card,
		stroke = cardStroke,
		hotbarBadge = hotbarBadge,
		stackBadge = stackBadge,
		nameLbl = nameLbl,
		metaLbl = metaLbl,
		vp = vp,
		accentColor = itemDef.accentColor,
		isSelected = false,
	}

	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = card
	card.MouseEnter:Connect(function()
		TweenService:Create(cardScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.03 }):Play()
		if not entry.isSelected then
			cardStroke.Color = Palette.Colors.PixelCorner
		end
	end)
	card.MouseLeave:Connect(function()
		TweenService:Create(cardScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		applyItemCardVisualState(entry)
	end)

	card.Activated:Connect(function()
		local now = os.clock()
		local isDouble = (lastItemClickId == itemDef.key and (now - lastItemClickAt) <= 0.35)
		if isDouble then
			lastItemClickId = nil
			lastItemClickAt = 0
			quickUseOrSlotUnifiedItem(itemDef.key)
			return
		end
		lastItemClickId = itemDef.key
		lastItemClickAt = now
		EffectsController.playSound("TabSwitch")
		selectedHotbarSlot = nil
		selectedItemId = if selectedItemId == itemDef.key then nil else itemDef.key
		updateItemSelectionInPlace(State.get())
	end)

	applyItemCardVisualState(entry)
	return entry
end

-- Pooled recessed empty RPG inventory slots so grids stay crisp, balanced, and polished
-- while owned Fish / Items always start cleanly at Slot #1!
local function createEmptyInventorySlot(parentScroll: ScrollingFrame, slotIdx: number, subText: string): Frame
	local slot = Instance.new("Frame")
	slot.Name = "EmptySlot_" .. tostring(slotIdx)
	slot.Size = UDim2.fromOffset(112, 124)
	slot.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	slot.BackgroundTransparency = 0.24
	slot.BorderSizePixel = 0
	slot.LayoutOrder = 10000 + slotIdx
	slot.ZIndex = 27
	slot.Parent = parentScroll

	local st = Instance.new("UIStroke")
	st.Thickness = 1.6
	st.Color = Color3.fromRGB(48, 70, 98)
	st.Transparency = 0.28
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.LineJoinMode = Enum.LineJoinMode.Miter
	st.Parent = slot

	-- Subtle sunken inner well
	local well = Instance.new("Frame")
	well.Name = "InnerWell"
	well.Size = UDim2.new(1, -12, 1, -12)
	well.Position = UDim2.fromOffset(6, 6)
	well.BackgroundColor3 = Color3.fromRGB(11, 18, 32)
	well.BackgroundTransparency = 0.35
	well.BorderSizePixel = 0
	well.ZIndex = 27
	well.Parent = slot

	local wellStroke = Instance.new("UIStroke")
	wellStroke.Thickness = 1.0
	wellStroke.Color = Color3.fromRGB(36, 54, 78)
	wellStroke.Transparency = 0.45
	wellStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	wellStroke.LineJoinMode = Enum.LineJoinMode.Miter
	wellStroke.Parent = well

	-- 4 subtle 3x3 pixel brass corner ticks matching Harbor Wood-and-Brass chrome
	local cornerPositions = {
		UDim2.new(0, 3, 0, 3),
		UDim2.new(1, -6, 0, 3),
		UDim2.new(0, 3, 1, -6),
		UDim2.new(1, -6, 1, -6),
	}
	for cIdx, cPos in ipairs(cornerPositions) do
		local dot = Instance.new("Frame")
		dot.Name = "Corner_" .. tostring(cIdx)
		dot.Size = UDim2.fromOffset(3, 3)
		dot.Position = cPos
		dot.BackgroundColor3 = Palette.HarborModal.BrassDark
		dot.BackgroundTransparency = 0.48
		dot.BorderSizePixel = 0
		dot.ZIndex = 28
		dot.Parent = slot
	end

	local plusLbl = ChunkyUI.createLabel({
		name = "EmptyIcon",
		text = "·",
		size = UDim2.new(1, 0, 0, 28),
		position = UDim2.new(0, 0, 0.5, -20),
		textColor = Color3.fromRGB(74, 102, 138),
		textSize = 26,
		font = Palette.Fonts.Heading,
		parent = slot,
		zIndex = 28,
		stroke = false,
	})
	plusLbl.TextTransparency = 0.35

	local emptyTag = ChunkyUI.createLabel({
		name = "EmptySub",
		text = subText,
		size = UDim2.new(1, -10, 0, 16),
		position = UDim2.new(0, 5, 0.5, 4),
		textColor = Color3.fromRGB(92, 120, 154),
		textSize = 9,
		font = Palette.Fonts.Body,
		parent = slot,
		zIndex = 28,
		stroke = false,
	})
	emptyTag.TextTransparency = 0.32

	return slot
end

local function syncEmptyGridSlots(pool: { Frame }, parentScroll: ScrollingFrame, targetCount: number, subText: string)
	local count = math.max(0, math.floor(targetCount))
	while #pool < count do
		local idx = #pool + 1
		table.insert(pool, createEmptyInventorySlot(parentScroll, idx, subText))
	end
	for i, slot in ipairs(pool) do
		local show = i <= count
		slot.Visible = show
		if show then
			slot.LayoutOrder = 10000 + i
			local sub = slot:FindFirstChild("EmptySub")
			if sub and sub:IsA("TextLabel") then
				sub.Text = subText
			end
		end
	end
end

function BagController.refresh(state: any)
	if not panelHandle or not fishGridScroll or not listScroll then
		return
	end
	lastBagSignature = computeBagSignature(state)

	-- Wood-and-Brass Left Nav Rail styling
	for tId, tab in pairs(leftNavTabs) do
		tab.setActive(tId == activeTab)
	end

	local isFishTab = (activeTab == "Fish")
	local isItemsTab = (activeTab == "Items")
	local isGridTab = isFishTab or isItemsTab

	local cap = math.max(1, tonumber(state.bagCapacity) or 5)
	local bagCount = tonumber(state.bagCount) or 0
	local capWrap = panelHandle.header:FindFirstChild("HeaderCapacityWrap")
	if capWrap and capWrap:IsA("GuiObject") then
		capWrap.Visible = isFishTab
	end
	if isFishTab then
		if panelHandle.capacityText then
			panelHandle.capacityText.Text = string.format("(%d / %d)", bagCount, cap)
		end
		if panelHandle.capacityFill then
			panelHandle.capacityFill.Size = UDim2.new(math.clamp(bagCount / cap, 0, 1), 0, 1, 0)
		end
	end
	fishControlsRow.Visible = isFishTab
	if fishActionRow then
		fishActionRow.Visible = isFishTab
	end
	fishFooterHolder.Visible = isFishTab
	if fishGridFrame then
		fishGridFrame.Visible = isFishTab
	end
	fishGridScroll.Visible = isFishTab
	if itemsGridFrame then
		itemsGridFrame.Visible = isItemsTab
	end
	if itemsGridScroll then
		itemsGridScroll.Visible = isItemsTab
	end
	if itemsFooterBar then
		itemsFooterBar.Visible = isItemsTab
	end
	listScroll.Visible = not isGridTab
	if subHeaderBar then
		subHeaderBar.Visible = not isGridTab
	end

	if isGridTab then
		if isFishTab then
			local topOffset = 66
			if fishGridFrame then
				fishGridFrame.Position = UDim2.new(0, 0, 0, topOffset)
				fishGridFrame.Size = UDim2.new(1, 0, 1, -(topOffset + 132))
			end
		end
		if inspectorPanel then
			inspectorPanel.Visible = false
		end
	else
		listScroll.Position = UDim2.new(0, 0, 0, 36)
		listScroll.Size = UDim2.new(0.58, -6, 1, -110)
		if inspectorPanel then
			inspectorPanel.Position = UDim2.new(0.58, 6, 0, 36)
			inspectorPanel.Size = UDim2.new(0.42, -6, 1, -110)
			inspectorPanel.Visible = true
		end
	end

	local prevFishScroll = fishGridScroll.CanvasPosition
	local prevItemsScroll = if itemsGridScroll then itemsGridScroll.CanvasPosition else Vector2.zero
	local prevListScroll = listScroll.CanvasPosition
	-- Zero-Reload Grid Caches: NEVER destroy fishGridScroll or itemsGridScroll cards here!
	if not isGridTab then
		stopInvHoverSpin()
		table.clear(inspectedRows)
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
		if filterIsOn then
			catchFilterToggleBtn.Text = "🎯 Auto: " .. CatchFilter.summarize(state.catchFilter)
			catchFilterToggleBtn.BackgroundColor3 = Palette.Colors.HarborBrassDark
		else
			catchFilterToggleBtn.Text = "🎯 Auto Filter"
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
			local giantTag = if SizeTiers.classify(item.fishId, wVal) ~= nil then " giant" else ""
			local lockTag = if item.locked == true then " locked" else ""
			local zoneTag = if fishDef and fishDef.zone then (" " .. tostring(fishDef.zone)) else ""
			local sMatch = matchesSearch(displayName .. " " .. tier.displayName .. " " .. formatMutTag(item) .. " " .. Format.weight(wVal) .. giantTag .. lockTag .. zoneTag)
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
			emptyLbl.Visible = false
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

		-- Cap simultaneous mounted ViewportFrame cards by PerfTier (keeps mobile VRAM & UI snappy!)
		local BAG_RENDER_CAP = PerfConfig.getSpec(Players.LocalPlayer).bagRenderCap
		local renderCount = math.min(#filtered, BAG_RENDER_CAP)

		-- Prune cached fish cards that are no longer in top render slice
		local keepUids: { [string]: boolean } = {}
		for i = 1, renderCount do
			local item = filtered[i]
			if type(item.uid) == "string" then
				keepUids[item.uid] = true
			end
		end
		for cachedUid, cachedEntry in pairs(fishCardCache) do
			if not keepUids[cachedUid] then
				if cachedEntry.card and cachedEntry.card.Parent then
					cachedEntry.card:Destroy()
				end
				fishCardCache[cachedUid] = nil
			end
		end

		-- Update or create cached fish cards IN-PLACE (ZERO 3D ViewportFrame reloads on click, lock, sort, or filter!)
		local visibleUids: { [string]: boolean } = {}
		local selectedItem: any = nil
		for i = 1, renderCount do
			local item = filtered[i]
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

		-- Trailing recessed empty Fish slots matching live Bag capacity (capped at 25 for 60-144 FPS perf)
		local isUnfilteredFish = (activeRarityFilter == "All") and (activeWeightFilter == "All") and (searchQuery == "")
		local emptyFishSlots = if isUnfilteredFish then math.clamp(cap - renderCount, 0, 25) else 0
		syncEmptyGridSlots(fishEmptySlotPool, fishGridScroll, emptyFishSlots, "EMPTY SLOT")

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

		local potStr = if potBonus > 0 then string.format(" (+%.2f 🧪)", potBonus) else ""
		subStatusPill.Text = string.format("  🍀 Total Luck: x%.2f%s  ", eqStats.luck + potBonus, potStr)
		subStatusPill.BackgroundColor3 = if potBonus > 0 then Color3.fromRGB(26, 86, 56) else Color3.fromRGB(24, 68, 52)
		subStatusPill.TextColor3 = Color3.fromRGB(132, 246, 168)

		local rodSortIdx = nonFishSortModes.Rods or 1
		local rodSortLabels = { "Sort: Power ↓", "Sort: Luck ↓", "Sort: Level ↓" }
		subSortBtn.Text = rodSortLabels[rodSortIdx] or rodSortLabels[1]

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
			local aLvl = math.clamp(math.floor(tonumber(rodLevels[a.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			local bLvl = math.clamp(math.floor(tonumber(rodLevels[b.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			if rodSortIdx == 2 then
				return RodsConfig.getRodStats(a.id, aLvl).luck > RodsConfig.getRodStats(b.id, bLvl).luck
			elseif rodSortIdx == 3 then
				if aLvl ~= bLvl then
					return aLvl > bLvl
				end
			end
			return a.order > b.order
		end)

		local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))
		for _, rod in ipairs(ownedRods) do
			order += 1
			local eq = (state.equippedRod == rod.id)
			local rLvl = math.clamp(math.floor(tonumber(rodLevels[rod.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			local rStats = RodsConfig.getRodStats(rod.id, rLvl)
			local curMythicCh = RodsConfig.getCatchChallenge("Mythic", rod.id, rLvl, false)
			local upgCost = RodsConfig.getUpgradeCost(rod.id, rLvl)
			local upgLockMsg = if upgCost then Progression.describeLock("RodUpgrade", upgCost.nextLevel, playerLevel) else nil
			local autoSpd = RodsConfig.getAutoFishReelInterval(rod.id, rLvl)
			local lvlTag = if rLvl >= RodsConfig.MaxUpgradeLevel then "★MAX" else string.format("LV.%d", rLvl)

			local deltaRows: { { label: string, current: string, nextVal: string? } } = {}
			local ctaText = "★ MAX LEVEL"
			local ctaColor = Palette.HarborModal.BrassGold
			local ctaClick: (() -> ())? = nil
			local inspBadge = "★ MAX LEVEL"

			if upgCost then
				local nextStats = RodsConfig.getRodStats(rod.id, upgCost.nextLevel)
				local nextChallenge = RodsConfig.getCatchChallenge("Mythic", rod.id, upgCost.nextLevel, false)
				local nextAutoSpd = RodsConfig.getAutoFishReelInterval(rod.id, upgCost.nextLevel)
				inspBadge = string.format("LV.%d → LV.%d", rLvl, upgCost.nextLevel)
				table.insert(deltaRows, {
					label = "↑ Luck",
					current = string.format("%.2f", rStats.luck),
					nextVal = string.format("%.2f", nextStats.luck),
				})
				table.insert(deltaRows, {
					label = "↑ Power",
					current = string.format("x%.2f", curMythicCh.tapPower),
					nextVal = string.format("x%.2f", nextChallenge.tapPower),
				})
				table.insert(deltaRows, {
					label = "↑ Mythic Hold",
					current = string.format("%d%%", curMythicCh.holdChancePct),
					nextVal = string.format("%d%%", nextChallenge.holdChancePct),
				})
				table.insert(deltaRows, {
					label = "↑ Auto-Fish",
					current = string.format("%.2fs", autoSpd),
					nextVal = string.format("%.2fs", nextAutoSpd),
				})

				if upgLockMsg then
					ctaText = string.format("🔒 REQUIRES LV.%d", upgCost.requiredLevel)
					ctaColor = disabledCol
					ctaClick = function()
						Net.get("BuyItem"):FireServer("RodUpgrade", rod.id)
					end
				else
					local canAfford = (money >= upgCost.coins) and (pearls >= upgCost.pearls)
					ctaText = "UPGRADE • " .. Format.money(upgCost.coins) .. (if upgCost.pearls > 0 then (" +" .. tostring(upgCost.pearls) .. "🦪") else "")
					ctaColor = if canAfford then Palette.Colors.Success else disabledCol
					ctaClick = function()
						Net.get("BuyItem"):FireServer("RodUpgrade", rod.id)
					end
				end
			else
				table.insert(deltaRows, { label = "★ Luck", current = string.format("x%.2f", rStats.luck), nextVal = nil })
				table.insert(deltaRows, { label = "★ Power", current = string.format("x%.2f", curMythicCh.tapPower), nextVal = nil })
				table.insert(deltaRows, { label = "★ Mythic Hold", current = string.format("%d%%", curMythicCh.holdChancePct), nextVal = nil })
				table.insert(deltaRows, { label = "★ Auto-Fish", current = string.format("%.2fs", autoSpd), nextVal = nil })
			end

			makeActionRow(
				order,
				string.format("%s (%s)", rod.displayName, lvlTag),
				string.format("Luck x%.2f • Power x%.2f", rStats.luck, curMythicCh.tapPower),
				if eq then "IN HAND" else "EQUIP",
				if eq then Palette.HarborModal.BrassGold else Palette.Colors.HeaderSky,
				if eq then Palette.HarborModal.BrassGold else nil,
				if eq then nil else function()
					selectedRodId = nil
					Net.get("EquipRod"):FireServer(rod.id)
				end,
				{ kind = "Rod", id = rod.id, level = rLvl },
				if eq then Palette.HarborModal.BrassGold else (rod.color or Palette.Colors.HeaderSky),
				{
					badgeText = inspBadge,
					categoryText = "FISHING ROD",
					deltaRows = deltaRows,
					ctaText = ctaText,
					ctaColor = ctaColor,
					ctaClick = ctaClick,
				}
			)
		end
		if #ownedRods == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching rods found."
		end
	elseif activeTab == "Boats" then
		local order = 0
		local eqBoatInfo = BoatsConfig.ById[state.equippedBoat or ""]
		subStatusPill.Text = "  Active: " .. (if eqBoatInfo then eqBoatInfo.displayName else "None") .. "  "
		subStatusPill.BackgroundColor3 = Color3.fromRGB(24, 58, 86)
		subStatusPill.TextColor3 = Color3.fromRGB(116, 224, 255)

		local boatSortIdx = nonFishSortModes.Boats or 1
		local boatSortLabels = { "Sort: Cooler ↓", "Sort: Speed ↓" }
		subSortBtn.Text = boatSortLabels[boatSortIdx] or boatSortLabels[1]

		local ownedBoats = {}
		for _, boat in ipairs(BoatsConfig.List) do
			if state.boats and state.boats[boat.id] and matchesSearch(boat.displayName .. " " .. boat.description) then
				table.insert(ownedBoats, boat)
			end
		end
		table.sort(ownedBoats, function(a, b)
			if boatSortIdx == 2 then
				return (a.speed or 0) > (b.speed or 0)
			end
			return (a.coolerBonus or 0) > (b.coolerBonus or 0)
		end)

		for _, boat in ipairs(ownedBoats) do
			order += 1
			local eq = (state.equippedBoat == boat.id)
			local resistPct = math.floor((tonumber(boat.currentResistance) or 0) * 100 + 0.5)
			local resistText = if resistPct >= 70 then "High Resist" elseif resistPct >= 40 then "Med Resist" else "Low Resist"
			local lagoonVal = if (boat.lagoonBonus or 0) > 0
				then string.format("+%d%%", math.floor(boat.lagoonBonus * 100 + 0.5))
				else (tostring(boat.speed) .. " KTS")
			local lagoonLbl = if (boat.lagoonBonus or 0) > 0 then "🌊 Lagoon" else "⛵ Speed"
			local boostCat = if boat.boost then boat.boost.label else "OAR POWERED"

			makeActionRow(
				order,
				boat.displayName,
				string.format("+%d Cooler • %d Seats", boat.coolerBonus or 0, boat.seats or 1),
				if eq then "DOCKED" else "EQUIP",
				if eq then Palette.HarborModal.BrassGold else Palette.Colors.HeaderSky,
				if eq then Palette.HarborModal.BrassGold else nil,
				if eq then nil else function()
					Net.get("EquipBoat"):FireServer(boat.id)
				end,
				{ kind = "Boat", id = boat.id },
				if eq then Palette.HarborModal.BrassGold else (boat.accentColor or Palette.Colors.HeaderSky),
				{
					badgeText = if eq then "DOCKED AT PIER" else "OWNED BOAT",
					categoryText = boostCat,
					statTiles = {
						{ label = "🧊 Cooler", value = "+" .. tostring(boat.coolerBonus or 0) .. " Slots", color = Color3.fromRGB(168, 226, 255) },
						{ label = "👥 Seats", value = tostring(boat.seats or 1) .. (if (boat.seats or 1) == 1 then " Player" else " Players"), color = Color3.new(1, 1, 1) },
						{ label = lagoonLbl, value = lagoonVal, color = Color3.fromRGB(116, 236, 168) },
						{ label = "🌀 Whirlpool", value = resistText, color = Color3.fromRGB(246, 214, 128) },
					},
					ctaText = if eq then "RETURN TO DOCK" else "EQUIP BOAT",
					ctaColor = if eq then Palette.Colors.Success else Palette.Colors.HeaderSky,
					ctaClick = function()
						if eq then
							Net.get("ResetBoat"):FireServer()
						else
							Net.get("EquipBoat"):FireServer(boat.id)
						end
					end,
				}
			)
		end
		emptyLbl.Visible = (order == 0)
		emptyLbl.Text = if searchQuery ~= ""
			then "No matching boats found."
			else "No boats owned yet!\nVisit the Harbor Shop to buy your first Rowboat."
	elseif activeTab == "Gear" then
		emptyLbl.Visible = false
		local order = 0
		local bagInfo = BagsConfig.ById[state.bag] or BagsConfig.List[1]
		subStatusPill.Text = "  Active: " .. bagInfo.displayName .. "  "
		subStatusPill.BackgroundColor3 = Color3.fromRGB(24, 58, 86)
		subStatusPill.TextColor3 = Color3.fromRGB(116, 224, 255)
		subSortBtn.Text = "Sort: Gear"

		if matchesSearch(bagInfo.displayName .. " bag") then
			order += 1
			makeActionRow(
				order,
				bagInfo.displayName,
				string.format("Holds up to %d fish in your bag.", cap),
				"ACTIVE",
				disabledCol,
				nil,
				nil,
				{ kind = "Bag", id = bagInfo.id },
				bagInfo.color or Palette.Colors.DockWood,
				{
					badgeText = "EQUIPPED BAG",
					categoryText = "PORTABLE CARRY",
					statTiles = {
						{ label = "🎒 Capacity", value = tostring(bagCount) .. " / " .. tostring(cap) .. " Fish", color = Color3.fromRGB(168, 226, 255) },
						{ label = "📍 Scope", value = "On Player", color = Color3.new(1, 1, 1) },
						{ label = "⚡ Status", value = "Active", color = Color3.fromRGB(116, 236, 168) },
						{ label = "🛒 Upgrade", value = "Harbor Shop", color = Color3.fromRGB(246, 214, 128) },
					},
					ctaText = "ACTIVE",
					ctaColor = disabledCol,
				}
			)
		end

		local sLvl = math.clamp(tonumber(state.customerLevel) or 1, 1, #HarborConfig.Market.customerLevels)
		local stallInfo = HarborConfig.Market.customerLevels[sLvl]
		if matchesSearch("stall market " .. stallInfo.label) then
			order += 1
			makeActionRow(
				order,
				string.format("Stall Lv.%d: %s", sLvl, stallInfo.label),
				string.format("Stacks %d/%d fish • Customers every %.1fs!", tonumber(state.stockCount) or 0, stallInfo.stockCapacity or 5, stallInfo.interval),
				"LV." .. tostring(sLvl),
				Palette.Colors.HeaderGold,
				nil,
				nil,
				{ kind = "Stall", id = tostring(sLvl) },
				Palette.Colors.HeaderGold,
				{
					badgeText = "LEVEL " .. tostring(sLvl),
					categoryText = "HARBOR MARKET STALL",
					statTiles = {
						{ label = "🐟 Stocked", value = string.format("%d / %d Fish", tonumber(state.stockCount) or 0, stallInfo.stockCapacity or 5), color = Color3.fromRGB(168, 226, 255) },
						{ label = "⏱ Interval", value = string.format("%.1fs / Buyer", stallInfo.interval), color = Color3.fromRGB(116, 236, 168) },
						{ label = "📍 Location", value = "Home Plot", color = Color3.new(1, 1, 1) },
						{ label = "⭐ Tier", value = "Lv." .. tostring(sLvl), color = Color3.fromRGB(246, 214, 128) },
					},
					ctaText = "ACTIVE ON PLOT",
					ctaColor = disabledCol,
				}
			)
		end

		local bLvl = math.clamp(tonumber(state.bucketLevel) or 1, 1, #HarborConfig.Bucket.levels)
		local bInfo = HarborConfig.Bucket.levels[bLvl]
		if matchesSearch("bucket " .. bInfo.label) then
			order += 1
			makeActionRow(
				order,
				bInfo.label,
				string.format("Stores %d/%d passive fish from Auto Rods & Nets.", tonumber(state.bucketCount) or 0, bInfo.capacity),
				"LV." .. tostring(bLvl),
				Palette.Colors.HeaderSky,
				nil,
				nil,
				{ kind = "Bucket", id = tostring(bLvl) },
				Palette.Colors.HeaderSky,
				{
					badgeText = "LEVEL " .. tostring(bLvl),
					categoryText = "PASSIVE CATCH BUCKET",
					statTiles = {
						{ label = "🪣 Stored", value = string.format("%d / %d Fish", tonumber(state.bucketCount) or 0, bInfo.capacity), color = Color3.fromRGB(168, 226, 255) },
						{ label = "🎣 Source", value = "Auto-Rods & Net", color = Color3.fromRGB(116, 236, 168) },
						{ label = "📍 Location", value = "Home Plot", color = Color3.new(1, 1, 1) },
						{ label = "⭐ Tier", value = "Lv." .. tostring(bLvl), color = Color3.fromRGB(246, 214, 128) },
					},
					ctaText = "ACTIVE ON PLOT",
					ctaColor = disabledCol,
				}
			)
		end

		-- Storage Chest (Lv.1-4 owned vault + Ghost Courier overview!)
		local chestLvl = math.clamp(math.floor(tonumber(state.chestLevel) or 0), 0, #HarborConfig.Chest.levels)
		if chestLvl >= 1 then
			local cInfo = HarborConfig.Chest.levels[chestLvl]
			if cInfo and matchesSearch("chest storage vault courier " .. cInfo.label) then
				order += 1
				makeActionRow(
					order,
					string.format("%s (Lv.%d)", cInfo.label, chestLvl),
					string.format("Stores %d/%d fish safely on your plot • Ghost Courier ready!", tonumber(state.chestCount) or 0, cInfo.capacity),
					"LV." .. tostring(chestLvl),
					Palette.Colors.HarborBrass,
					Palette.Colors.HarborBrass,
					nil,
					{ kind = "Chest", id = tostring(chestLvl) },
					Palette.Colors.HarborBrass,
					{
						badgeText = "LV." .. tostring(chestLvl) .. (if chestLvl < #HarborConfig.Chest.levels then (" → LV." .. tostring(chestLvl + 1)) else " MAX"),
						categoryText = "PLOT STORAGE & COURIER",
						statTiles = {
							{ label = "📦 Storage", value = string.format("%d / %d Fish", tonumber(state.chestCount) or 0, cInfo.capacity), color = Color3.fromRGB(168, 226, 255) },
							{ label = "👻 Courier", value = "Boat Lv.3+ Ready", color = Color3.fromRGB(116, 236, 168) },
							{ label = "📍 Location", value = "Home Plot", color = Color3.new(1, 1, 1) },
							{ label = "⭐ Tier", value = "Lv." .. tostring(chestLvl), color = Color3.fromRGB(246, 214, 128) },
						},
						ctaText = "OPEN CHEST",
						ctaColor = Palette.Colors.Success,
						ctaClick = function()
							UIState.openMenu("Chest")
						end,
					}
				)
			end
		end

		-- Fish Aquarium (Lv.1-4 display tank & value bonus overview!)
		local aqLvl = math.clamp(math.floor(tonumber(state.aquariumLevel) or 1), 1, #HarborConfig.Aquarium.levels)
		local aqInfo = HarborConfig.Aquarium.levels[aqLvl]
		if aqInfo and matchesSearch("aquarium tank display bonus " .. aqInfo.label) then
			order += 1
			local bonusPct = math.floor((tonumber(state.aquariumBonusPct) or 0) + 0.5)
			makeActionRow(
				order,
				string.format("%s (Lv.%d)", aqInfo.label, aqLvl),
				string.format("Displays %d/%d swimmers • +%d%% Market Sale Value Bonus!", tonumber(state.aquariumCount) or 0, aqInfo.capacity, bonusPct),
				"LV." .. tostring(aqLvl),
				Palette.Colors.SeafoamRim,
				nil,
				nil,
				{ kind = "Aquarium", id = tostring(aqLvl) },
				Palette.Colors.SeafoamRim,
				{
					badgeText = "LEVEL " .. tostring(aqLvl),
					categoryText = "AQUARIUM SHOWCASE",
					statTiles = {
						{ label = "🐠 Swimmers", value = string.format("%d / %d Fish", tonumber(state.aquariumCount) or 0, aqInfo.capacity), color = Color3.fromRGB(168, 226, 255) },
						{ label = "💰 Market Bonus", value = "+" .. tostring(bonusPct) .. "% Value", color = Color3.fromRGB(116, 236, 168) },
						{ label = "📍 Location", value = "Home Plot", color = Color3.new(1, 1, 1) },
						{ label = "⭐ Tier", value = "Lv." .. tostring(aqLvl), color = Color3.fromRGB(246, 214, 128) },
					},
					ctaText = "ACTIVE ON PLOT",
					ctaColor = disabledCol,
				}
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
				string.format("Harbor Trawl Net (%dh Cap)", tonumber(state.offlineCapHours) or 2),
				netDesc,
				if hasNet then ("LV." .. tostring(netScoopLvl)) else "NONE",
				if hasNet then Palette.Colors.HeaderSky else disabledCol,
				nil,
				nil,
				{ kind = "Net", id = if trawlCfg then trawlCfg.id else "HarborTrawlNet" },
				if hasNet then Palette.Colors.HeaderSky else Palette.Colors.PixelBorder,
				{
					badgeText = if hasNet then ("SCOOP LV." .. tostring(netScoopLvl)) else "NOT OWNED",
					categoryText = "OFFLINE FISHING NET",
					statTiles = {
						{ label = "🕸 Status", value = if hasNet then "Deployed" else "Not Owned", color = Color3.fromRGB(168, 226, 255) },
						{ label = "⏱ Offline Cap", value = tostring(tonumber(state.offlineCapHours) or 2) .. " Hours", color = Color3.fromRGB(116, 236, 168) },
						{ label = "📍 Location", value = "Home Pier", color = Color3.new(1, 1, 1) },
						{ label = "⭐ Scoop", value = if hasNet then ("Lv." .. tostring(netScoopLvl)) else "—", color = Color3.fromRGB(246, 214, 128) },
					},
					ctaText = if hasNet then "ACTIVE ON PIER" else "VISIT HARBOR SHOP",
					ctaColor = disabledCol,
				}
			)
		end

		if order == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching gear found."
		end
	elseif activeTab == "Items" then
		local ownedList = collectOwnedUnifiedItems(state)
		local filteredItems: { UnifiedItemDisplay } = {}
		local ownedKeyMap: { [string]: boolean } = {}
		for _, itemDef in ipairs(ownedList) do
			ownedKeyMap[itemDef.key] = true
			if matchesSearch(itemDef.searchText) then
				table.insert(filteredItems, itemDef)
			end
		end

		if selectedItemId and ownedKeyMap[selectedItemId] ~= true then
			selectedItemId = nil
		end

		if #ownedList == 0 and searchQuery == "" then
			emptyLbl.Visible = false
		elseif #filteredItems == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No items match your search."
		else
			emptyLbl.Visible = false
		end

		local keepKeys: { [string]: boolean } = {}
		for _, itemDef in ipairs(filteredItems) do
			keepKeys[itemDef.key] = true
		end
		for cachedKey, cachedEntry in pairs(itemCardCache) do
			if not keepKeys[cachedKey] then
				if cachedEntry.card and cachedEntry.card.Parent then
					cachedEntry.card:Destroy()
				end
				itemCardCache[cachedKey] = nil
			end
		end

		local boost = state.activeLuckBoost
		local activePotionId = if type(boost) == "table" and (tonumber(boost.expiresAt) or 0) > State.getServerNow()
			then tostring(boost.potionId or "")
			else nil

		for i, itemDef in ipairs(filteredItems) do
			local entry = itemCardCache[itemDef.key]
			if not entry or not entry.card.Parent then
				if entry and entry.card and entry.card.Parent then
					entry.card:Destroy()
				end
				entry = createCachedItemCard(itemDef)
				itemCardCache[itemDef.key] = entry
			end
			entry.card.Visible = true
			entry.card.LayoutOrder = i
			entry.isSelected = (selectedItemId ~= nil and itemDef.key == selectedItemId)

			if itemDef.stackCount and itemDef.stackCount > 0 then
				entry.stackBadge.Visible = true
				entry.stackBadge.Text = "×" .. tostring(itemDef.stackCount)
			else
				entry.stackBadge.Visible = false
			end

			if itemDef.kind == "Item" then
				local hbSlot = findHotbarSlotForItem(state, itemDef.rawId)
				if hbSlot then
					entry.hotbarBadge.Visible = true
					entry.hotbarBadge.Text = "HB #" .. tostring(hbSlot)
					entry.hotbarBadge.BackgroundColor3 = Palette.Colors.HarborBrass
					entry.hotbarBadge.TextColor3 = Palette.Colors.DarkPanelBg
				else
					entry.hotbarBadge.Visible = false
				end
			elseif itemDef.kind == "Bait" then
				if state.equippedBait == itemDef.rawId then
					entry.hotbarBadge.Visible = true
					entry.hotbarBadge.Text = "EQUIPPED"
					entry.hotbarBadge.BackgroundColor3 = Palette.Colors.Success
					entry.hotbarBadge.TextColor3 = Palette.Colors.SailCream
				else
					entry.hotbarBadge.Visible = false
				end
			elseif itemDef.kind == "Potion" then
				if activePotionId == itemDef.rawId then
					entry.hotbarBadge.Visible = true
					entry.hotbarBadge.Text = "ACTIVE"
					entry.hotbarBadge.BackgroundColor3 = Color3.fromRGB(46, 198, 232)
					entry.hotbarBadge.TextColor3 = Palette.Colors.DarkPanelBg
				else
					entry.hotbarBadge.Visible = false
				end
			end
			applyItemCardVisualState(entry)
		end

		-- Trailing recessed empty RPG slots on ITEMS tab (always at least 10 balanced slots when unfiltered)
		local emptyItemSlots = 0
		if searchQuery == "" then
			local targetTotalSlots = math.max(10, math.ceil(math.max(1, #filteredItems) / 5) * 5)
			emptyItemSlots = math.max(0, targetTotalSlots - #filteredItems)
		end
		syncEmptyGridSlots(itemsEmptySlotPool, itemsGridScroll, emptyItemSlots, "EMPTY SLOT")

		updateItemsFooter(state)
		if recalcItemsGrid then
			recalcItemsGrid()
		end
	elseif activeTab == "Titles" then
		emptyLbl.Visible = false
		local order = 0
		local rawTitleId = if type(state.equippedTitle) == "string" and state.equippedTitle ~= "" then state.equippedTitle else nil
		local eqDef = if rawTitleId then TitlesConfig.ById[rawTitleId] else nil

		subStatusPill.Text = "  Equipped: " .. (if eqDef then eqDef.displayName else "None") .. "  "
		subStatusPill.BackgroundColor3 = Color3.fromRGB(24, 58, 86)
		subStatusPill.TextColor3 = Color3.fromRGB(116, 224, 255)

		local titleSortIdx = nonFishSortModes.Titles or 1
		local titleSortLabels = { "Sort: Unlocked", "Sort: Order" }
		subSortBtn.Text = titleSortLabels[titleSortIdx] or titleSortLabels[1]

		local sortedTitles = {}
		for _, def in ipairs(TitlesConfig.List) do
			if matchesSearch(def.displayName .. " " .. def.requirementText) then
				table.insert(sortedTitles, def)
			end
		end
		table.sort(sortedTitles, function(a, b)
			if titleSortIdx == 1 then
				local aEq = (eqDef ~= nil and eqDef.id == a.id)
				local bEq = (eqDef ~= nil and eqDef.id == b.id)
				if aEq ~= bEq then
					return aEq
				end
				local aUn = TitlesConfig.isUnlocked(a.id, state)
				local bUn = TitlesConfig.isUnlocked(b.id, state)
				if aUn ~= bUn then
					return aUn
				end
			end
			return a.order < b.order
		end)

		local shownTitles = 0
		for _, def in ipairs(sortedTitles) do
			shownTitles += 1
			order += 1
			local unlocked = TitlesConfig.isUnlocked(def.id, state)
			local isEq = (eqDef ~= nil and eqDef.id == def.id)
			local progTxt = TitlesConfig.getProgressText(def.id, state)
			local btnTxt = if isEq then "UNEQUIP" elseif unlocked then "EQUIP" else "LOCKED"
			local btnCol = if isEq then Palette.HarborModal.BrassGold elseif unlocked then Palette.Colors.HeaderSky else disabledCol
			local cb: (() -> ())? = if isEq
				then function()
					Net.get("EquipTitle"):FireServer("")
				end
				elseif unlocked then function()
					Net.get("EquipTitle"):FireServer(def.id)
				end
				else nil

			makeActionRow(
				order,
				def.displayName,
				if unlocked then def.requirementText else progTxt,
				btnTxt,
				btnCol,
				if isEq then Palette.HarborModal.BrassGold elseif unlocked then def.accentColor else nil,
				cb,
				nil,
				if unlocked then def.accentColor else Palette.Colors.SlateSilver,
				{
					badgeText = if isEq then "EQUIPPED OVERHEAD" elseif unlocked then "UNLOCKED" else "LOCKED",
					categoryText = "PRESTIGE TITLE",
					customTitleId = def.id,
					customTitleLocked = not unlocked,
					customTitleAccent = if unlocked then def.accentColor else Palette.Colors.SlateSilver,
					statTiles = {
						{ label = "🏷 Type", value = "Overhead Title", color = Color3.fromRGB(168, 226, 255) },
						{ label = "✨ VFX Style", value = tostring(def.vfxStyle), color = def.color },
						{ label = "📖 Requirement", value = progTxt, color = Color3.new(1, 1, 1) },
						{ label = "🏆 Status", value = if isEq then "Equipped" elseif unlocked then "Unlocked" else "Locked", color = if unlocked then Color3.fromRGB(116, 236, 168) else Palette.HarborModal.MutedSlate },
					},
					ctaText = if isEq then "UNEQUIP TITLE" elseif unlocked then "EQUIP TITLE" else "LOCKED",
					ctaColor = if isEq then Palette.HarborModal.BrassGold elseif unlocked then Palette.Colors.HeaderSky else disabledCol,
					ctaClick = cb,
				}
			)
		end
		if shownTitles == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching titles found."
		end
	end
	if not isGridTab and inspectorPanel then
		if #inspectedRows > 0 then
			inspectorPanel.Visible = true
			listScroll.Size = UDim2.new(0.58, -6, 1, -110)
			applyInspectorSelection(selectedInspectKey or inspectedRows[1].key)
		else
			inspectorPanel.Visible = false
			listScroll.Size = UDim2.new(1, 0, 1, -110)
		end
	end
	refreshHotbarTray(state)
	fishGridScroll.CanvasPosition = prevFishScroll
	if itemsGridScroll then
		itemsGridScroll.CanvasPosition = prevItemsScroll
	end
	listScroll.CanvasPosition = prevListScroll
end

function BagController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Bag",
		title = "INVENTORY",
		theme = "WoodBrass",
		icon3D = "Bag",
		showCapacityBar = true,
		leftRailWidth = 76,
		searchPlaceholder = "Search items...",
		onSearchChanged = function(txt)
			searchQuery = string.lower(string.gsub(txt, "^%s*(.-)%s*$", "%1"))
			if UIState.isMenuOpen("Bag") then
				BagController.refresh(State.get())
			end
		end,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.86,
		heightScale = 0.88,
		maxWidth = 860,
		maxHeight = 560,
	})

	-- Left Navigation Rail (FISH / RODS / BOATS / GEAR / TITLES)
	if panelHandle.leftRail then
		local railLayout = Instance.new("UIListLayout")
		railLayout.FillDirection = Enum.FillDirection.Vertical
		railLayout.Padding = UDim.new(0, 6)
		railLayout.SortOrder = Enum.SortOrder.LayoutOrder
		railLayout.Parent = panelHandle.leftRail

		local tabDefs: { { id: InvTab, label: string, icon3D: string } } = {
			{ id = "Fish", label = "FISH", icon3D = "FishTab" },
			{ id = "Items", label = "ITEMS", icon3D = "ItemsTab" },
			{ id = "Rods", label = "RODS", icon3D = "RodTab" },
			{ id = "Boats", label = "BOATS", icon3D = "BoatTab" },
			{ id = "Gear", label = "GEAR", icon3D = "GearToolbox" },
			{ id = "Titles", label = "TITLES", icon3D = "TitleCrown" },
		}
		for i, t in ipairs(tabDefs) do
			local navTab = ChunkyUI.createLeftNavTab({
				name = "InvTab_" .. t.id,
				icon3D = t.icon3D,
				label = t.label,
				parent = panelHandle.leftRail,
				zIndex = 28,
				layoutOrder = i,
				onClick = function()
					if activeTab ~= t.id then
						EffectsController.playSound("TabSwitch")
						selectedHotbarSlot = nil
						selectedRodId = nil
						selectedItemId = nil
						selectedInspectKey = nil
					end
					activeTab = t.id
					BagController.refresh(State.get())
				end,
			})
			leftNavTabs[t.id] = navTab
		end
	end

	-- Row 2A (Fish Tab Only): Full-Width Rarity Filter Pills (zero crowding!)
	fishControlsRow = Instance.new("Frame")
	fishControlsRow.Name = "FishControlsRow"
	fishControlsRow.Size = UDim2.new(1, 0, 0, 28)
	fishControlsRow.Position = UDim2.new(0, 0, 0, 0)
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

	local shortTierLabels: { [string]: string } = {
		All = "All",
		Common = "Common",
		Uncommon = "Unc.",
		Rare = "Rare",
		Epic = "Epic",
		Legendary = "Leg.",
		Mythic = "Mythic",
	}
	for idx, rName in ipairs(RARITY_FILTERS) do
		local col = if rName == "All"
			then Palette.Colors.HeaderSky
			else (RarityConfig.Tiers[rName] and RarityConfig.Tiers[rName].color or Palette.Colors.SlateSilver)
		local pill = ChunkyUI.createGlossyButton({
			name = "RarityPill_" .. rName,
			text = shortTierLabels[rName] or rName,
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
		pill.TextScaled = true
		pill.TextTruncate = Enum.TextTruncate.None
		local pCap = Instance.new("UITextSizeConstraint")
		pCap.MinTextSize = 8
		pCap.MaxTextSize = 11
		pCap.Parent = pill
		rarityPillButtons[rName] = pill
	end

	-- Row 2B (Fish Tab Only): Bag Weight Filter + Sort Direction (Value / Rarity / Weight ↓ / Weight ↑) + Catch Filter Toggle
	fishActionRow = Instance.new("Frame")
	fishActionRow.Name = "FishActionRow"
	fishActionRow.Size = UDim2.new(1, 0, 0, 28)
	fishActionRow.Position = UDim2.new(0, 0, 0, 32)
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
		text = "🎯 Auto Filter",
		size = UDim2.new(0.33, -4, 0, 24),
		color = Palette.Colors.DarkCardBg,
		textSize = 11,
		parent = fishActionRow,
		zIndex = 28,
		onClick = function()
			EffectsController.playSound("TabSwitch")
			UIState.openMenu("CatchFilter")
		end,
	})
	catchFilterToggleBtn.LayoutOrder = 3
	catchFilterToggleBtn.TextTruncate = Enum.TextTruncate.AtEnd

	-- Fish 3D Card Grid Container (outer styled Frame wraps ScrollingFrame so _PixelChrome NEVER enters UIGridLayout!)
	fishGridFrame = Instance.new("Frame")
	fishGridFrame.Name = "FishCardGridFrame"
	fishGridFrame.Size = UDim2.new(1, 0, 1, -152)
	fishGridFrame.Position = UDim2.new(0, 0, 0, 76)
	fishGridFrame.BackgroundColor3 = Palette.Colors.DarkInnerBg
	fishGridFrame.BackgroundTransparency = 0.45
	fishGridFrame.BorderSizePixel = 0
	fishGridFrame.ZIndex = 26
	fishGridFrame.Parent = panelHandle.body
	ChunkyUI.applyPixelChrome(fishGridFrame, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.DarkInnerBg,
		bgTransparency = 0.45,
		borderColor = Palette.HarborModal.CardBorder,
		borderTransparency = 0.25,
	})

	fishGridScroll = Instance.new("ScrollingFrame")
	fishGridScroll.Name = "FishCardGrid"
	ChunkyUI.styleScrollFrame(fishGridScroll)
	fishGridScroll.Size = UDim2.new(1, -4, 1, -4)
	fishGridScroll.Position = UDim2.fromOffset(2, 2)
	fishGridScroll.BackgroundTransparency = 1
	fishGridScroll.BorderSizePixel = 0
	fishGridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	fishGridScroll.CanvasSize = UDim2.fromOffset(0, 0)
	fishGridScroll.ZIndex = 27
	fishGridScroll.Parent = fishGridFrame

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

	-- Items 3D Card Grid Container (outer styled Frame wraps ScrollingFrame so _PixelChrome NEVER enters UIGridLayout!)
	itemsGridFrame = Instance.new("Frame")
	itemsGridFrame.Name = "ItemsCardGridFrame"
	itemsGridFrame.Size = UDim2.new(1, 0, 1, -110)
	itemsGridFrame.Position = UDim2.new(0, 0, 0, 0)
	itemsGridFrame.BackgroundColor3 = Palette.Colors.DarkInnerBg
	itemsGridFrame.BackgroundTransparency = 0.45
	itemsGridFrame.BorderSizePixel = 0
	itemsGridFrame.Visible = false
	itemsGridFrame.ZIndex = 26
	itemsGridFrame.Parent = panelHandle.body
	ChunkyUI.applyPixelChrome(itemsGridFrame, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.DarkInnerBg,
		bgTransparency = 0.45,
		borderColor = Palette.HarborModal.CardBorder,
		borderTransparency = 0.25,
	})

	itemsGridScroll = Instance.new("ScrollingFrame")
	itemsGridScroll.Name = "ItemsCardGrid"
	ChunkyUI.styleScrollFrame(itemsGridScroll)
	itemsGridScroll.Size = UDim2.new(1, -4, 1, -4)
	itemsGridScroll.Position = UDim2.fromOffset(2, 2)
	itemsGridScroll.BackgroundTransparency = 1
	itemsGridScroll.BorderSizePixel = 0
	itemsGridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	itemsGridScroll.CanvasSize = UDim2.fromOffset(0, 0)
	itemsGridScroll.Visible = false
	itemsGridScroll.ZIndex = 27
	itemsGridScroll.Parent = itemsGridFrame

	local itemsGridPad = Instance.new("UIPadding")
	itemsGridPad.PaddingTop = UDim.new(0, 6)
	itemsGridPad.PaddingBottom = UDim.new(0, 6)
	itemsGridPad.PaddingLeft = UDim.new(0, 6)
	itemsGridPad.PaddingRight = UDim.new(0, 6)
	itemsGridPad.Parent = itemsGridScroll

	local itemsGridLayout = Instance.new("UIGridLayout")
	itemsGridLayout.CellSize = UDim2.fromOffset(124, 140)
	itemsGridLayout.CellPadding = UDim2.fromOffset(7, 7)
	itemsGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	itemsGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	itemsGridLayout.Parent = itemsGridScroll

	recalcItemsGrid = ChunkyUI.bindResponsiveGrid(itemsGridScroll, itemsGridLayout, {
		minCols = 3,
		maxCols = 5,
		targetCellWidth = 124,
		aspectRatio = 1.14,
		padX = 7,
		padY = 7,
	})

	itemsFooterBar = Instance.new("Frame")
	itemsFooterBar.Name = "ItemsFooterBar"
	itemsFooterBar.Size = UDim2.new(1, 0, 0, 36)
	itemsFooterBar.Position = UDim2.new(0, 0, 1, -108)
	itemsFooterBar.BackgroundTransparency = 1
	itemsFooterBar.Visible = false
	itemsFooterBar.ZIndex = 27
	itemsFooterBar.Parent = panelHandle.body

	itemsFooterLbl = ChunkyUI.createLabel({
		name = "ItemsFooterLbl",
		text = "",
		size = UDim2.new(1, -152, 1, 0),
		position = UDim2.new(0, 4, 0, 0),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 12,
		xAlign = Enum.TextXAlignment.Left,
		parent = itemsFooterBar,
		zIndex = 27,
		stroke = true,
	})
	itemsFooterLbl.TextTruncate = Enum.TextTruncate.AtEnd

	itemsQuickSlotBtn = ChunkyUI.createGlossyButton({
		name = "ItemsQuickSlotBtn",
		text = "⚡ Quick Slot",
		size = UDim2.fromOffset(142, 34),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.Success,
		textSize = 11,
		cornerRadius = UDim.new(0, 0),
		parent = itemsFooterBar,
		zIndex = 28,
		onClick = function()
			if selectedItemId then
				quickUseOrSlotUnifiedItem(selectedItemId)
			end
		end,
	})
	itemsQuickSlotBtn.Visible = false

	-- Top Sub-Header Strip (Rods / Boats / Gear / Titles)
	subHeaderBar = Instance.new("Frame")
	subHeaderBar.Name = "SubHeaderBar"
	subHeaderBar.Size = UDim2.new(1, 0, 0, 30)
	subHeaderBar.Position = UDim2.new(0, 0, 0, 0)
	subHeaderBar.BackgroundTransparency = 1
	subHeaderBar.Visible = false
	subHeaderBar.ZIndex = 26
	subHeaderBar.Parent = panelHandle.body

	subStatusPill = Instance.new("TextLabel")
	subStatusPill.Name = "SubStatusPill"
	subStatusPill.AutomaticSize = Enum.AutomaticSize.X
	subStatusPill.Size = UDim2.fromOffset(0, 26)
	subStatusPill.Position = UDim2.new(0, 0, 0.5, 0)
	subStatusPill.AnchorPoint = Vector2.new(0, 0.5)
	subStatusPill.BackgroundColor3 = Color3.fromRGB(24, 58, 86)
	subStatusPill.FontFace = Palette.Fonts.Body
	subStatusPill.TextSize = 12
	subStatusPill.TextColor3 = Color3.fromRGB(116, 224, 255)
	subStatusPill.Text = "  Active  "
	subStatusPill.ZIndex = 27
	subStatusPill.Parent = subHeaderBar
	ChunkyUI.addCorner(subStatusPill, UDim.new(0, 6))
	ChunkyUI.addStroke(subStatusPill, 1.4, Color3.fromRGB(56, 134, 188))

	subSortBtn = ChunkyUI.createGlossyButton({
		name = "SubSortBtn",
		text = "Sort: Default",
		size = UDim2.fromOffset(144, 26),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.HarborModal.CardBg,
		font = Palette.Fonts.Body,
		textSize = 11,
		cornerRadius = UDim.new(0, 6),
		parent = subHeaderBar,
		zIndex = 27,
		onClick = function()
			local cur = nonFishSortModes[activeTab] or 1
			local maxModes = if activeTab == "Rods" then 3 elseif activeTab == "Boats" or activeTab == "Titles" then 2 else 1
			nonFishSortModes[activeTab] = (cur % maxModes) + 1
			BagController.refresh(State.get())
		end,
	})

	-- Non-Fish Tabs List Container (Rods / Boats / Gear / Titles)
	listScroll = Instance.new("ScrollingFrame")
	listScroll.Name = "InventoryList"
	ChunkyUI.styleScrollFrame(listScroll)
	listScroll.Size = UDim2.new(0.58, -6, 1, -110)
	listScroll.Position = UDim2.new(0, 0, 0, 36)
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

	-- Right-Side Brass-Cornered 3D Showcase Inspector (Rods / Boats / Gear / Titles)
	local inspCard = ChunkyUI.createModalCard({
		name = "InventoryInspector",
		size = UDim2.new(0.42, -6, 1, -110),
		position = UDim2.new(0.58, 6, 0, 36),
		bgColor = Color3.fromRGB(20, 32, 48),
		borderColor = Palette.HarborModal.CardBorder,
		parent = panelHandle.body,
		zIndex = 27,
	})
	inspectorPanel = inspCard.frame :: Frame
	inspectorPanel.Visible = false
	ChunkyUI.addBrassCornerBrackets(inspectorPanel, 31)

	-- Soft radial glow pedestal behind the 3D showcase model
	local glowPad = Instance.new("Frame")
	glowPad.Name = "ShowcaseGlowPad"
	glowPad.Size = UDim2.fromOffset(180, 42)
	glowPad.Position = UDim2.new(0.5, 0, 0, 126)
	glowPad.AnchorPoint = Vector2.new(0.5, 0.5)
	glowPad.BackgroundColor3 = Color3.fromRGB(58, 178, 228)
	glowPad.BackgroundTransparency = 0.62
	glowPad.BorderSizePixel = 0
	glowPad.ZIndex = 27
	glowPad.Parent = inspectorPanel
	ChunkyUI.addCorner(glowPad, UDim.new(1, 0))
	local gpGrad = Instance.new("UIGradient")
	gpGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	gpGrad.Parent = glowPad

	inspectorVp = Instance.new("ViewportFrame")
	inspectorVp.Name = "InspectorViewport"
	inspectorVp.Size = UDim2.new(1, -16, 0, 138)
	inspectorVp.Position = UDim2.fromOffset(8, 8)
	inspectorVp.BackgroundTransparency = 1
	inspectorVp.ZIndex = 28
	inspectorVp.Parent = inspectorPanel

	inspectorTitleHost = Instance.new("Frame")
	inspectorTitleHost.Name = "InspectorTitleHost"
	inspectorTitleHost.Size = UDim2.new(1, -16, 0, 128)
	inspectorTitleHost.Position = UDim2.fromOffset(8, 12)
	inspectorTitleHost.BackgroundTransparency = 1
	inspectorTitleHost.Visible = false
	inspectorTitleHost.ZIndex = 28
	inspectorTitleHost.Parent = inspectorPanel

	inspectorTitleLbl = ChunkyUI.createLabel({
		name = "InspectorTitle",
		text = "Item",
		size = UDim2.new(1, -24, 0, 22),
		position = UDim2.new(0, 12, 0, 146),
		textColor = Color3.new(1, 1, 1),
		textSize = 16,
		font = Palette.Fonts.Body,
		parent = inspectorPanel,
		zIndex = 28,
	})
	inspectorTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	inspectorBadgeLbl = Instance.new("TextLabel")
	inspectorBadgeLbl.Name = "InspectorBadge"
	inspectorBadgeLbl.AutomaticSize = Enum.AutomaticSize.X
	inspectorBadgeLbl.Size = UDim2.fromOffset(0, 18)
	inspectorBadgeLbl.Position = UDim2.new(0.5, 0, 0, 170)
	inspectorBadgeLbl.AnchorPoint = Vector2.new(0.5, 0)
	inspectorBadgeLbl.BackgroundColor3 = Color3.fromRGB(124, 92, 34)
	inspectorBadgeLbl.FontFace = Palette.Fonts.Body
	inspectorBadgeLbl.TextSize = 10
	inspectorBadgeLbl.TextColor3 = Color3.fromRGB(255, 232, 158)
	inspectorBadgeLbl.Text = "  ACTIVE  "
	inspectorBadgeLbl.ZIndex = 28
	inspectorBadgeLbl.Parent = inspectorPanel
	ChunkyUI.addCorner(inspectorBadgeLbl, UDim.new(0, 5))
	ChunkyUI.addStroke(inspectorBadgeLbl, 1, Palette.HarborModal.BrassGold)

	inspectorCategoryLbl = Instance.new("TextLabel")
	inspectorCategoryLbl.Name = "InspectorCategory"
	inspectorCategoryLbl.AutomaticSize = Enum.AutomaticSize.X
	inspectorCategoryLbl.Size = UDim2.fromOffset(0, 18)
	inspectorCategoryLbl.Position = UDim2.new(0.5, 0, 0, 192)
	inspectorCategoryLbl.AnchorPoint = Vector2.new(0.5, 0)
	inspectorCategoryLbl.BackgroundColor3 = Color3.fromRGB(32, 66, 98)
	inspectorCategoryLbl.FontFace = Palette.Fonts.Body
	inspectorCategoryLbl.TextSize = 10
	inspectorCategoryLbl.TextColor3 = Color3.fromRGB(174, 224, 255)
	inspectorCategoryLbl.Text = "  GEAR INSPECTOR  "
	inspectorCategoryLbl.ZIndex = 28
	inspectorCategoryLbl.Parent = inspectorPanel
	ChunkyUI.addCorner(inspectorCategoryLbl, UDim.new(0, 5))
	ChunkyUI.addStroke(inspectorCategoryLbl, 1, Color3.fromRGB(64, 140, 214))

	-- 4-Row Upgrade Delta Table (Rods)
	inspectorDeltaFrame = Instance.new("Frame")
	inspectorDeltaFrame.Name = "InspectorDeltaTable"
	inspectorDeltaFrame.Size = UDim2.new(1, -24, 0, 98)
	inspectorDeltaFrame.Position = UDim2.new(0, 12, 0, 216)
	inspectorDeltaFrame.BackgroundTransparency = 1
	inspectorDeltaFrame.Visible = false
	inspectorDeltaFrame.ZIndex = 28
	inspectorDeltaFrame.Parent = inspectorPanel
	local dLay = Instance.new("UIListLayout")
	dLay.FillDirection = Enum.FillDirection.Vertical
	dLay.Padding = UDim.new(0, 3)
	dLay.SortOrder = Enum.SortOrder.LayoutOrder
	dLay.Parent = inspectorDeltaFrame

	-- 2x2 Real-Stat Tile Grid (Boats / Gear / Titles)
	inspectorStatGrid = Instance.new("Frame")
	inspectorStatGrid.Name = "InspectorStatGrid"
	inspectorStatGrid.Size = UDim2.new(1, -24, 0, 96)
	inspectorStatGrid.Position = UDim2.new(0, 12, 0, 216)
	inspectorStatGrid.BackgroundTransparency = 1
	inspectorStatGrid.Visible = false
	inspectorStatGrid.ZIndex = 28
	inspectorStatGrid.Parent = inspectorPanel
	local gLay = Instance.new("UIGridLayout")
	gLay.CellSize = UDim2.new(0.5, -3, 0, 44)
	gLay.CellPadding = UDim2.fromOffset(6, 6)
	gLay.SortOrder = Enum.SortOrder.LayoutOrder
	gLay.Parent = inspectorStatGrid

	local subBox = ChunkyUI.createModalCard({
		name = "InspectorDescBox",
		size = UDim2.new(1, -24, 0, 88),
		position = UDim2.new(0, 12, 0, 218),
		bgColor = Color3.fromRGB(16, 26, 40),
		borderColor = Palette.HarborModal.CardBorder,
		parent = inspectorPanel,
		zIndex = 28,
	})
	inspectorSubBox = subBox.frame :: Frame
	inspectorSubLbl = ChunkyUI.createLabel({
		name = "Sub",
		text = "",
		size = UDim2.new(1, -16, 1, -12),
		position = UDim2.fromOffset(8, 6),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = subBox.frame,
		zIndex = 29,
	})
	inspectorSubLbl.TextWrapped = true

	inspectorActionBtn = ChunkyUI.createGlossyButton({
		name = "InspectorActionBtn",
		text = "EQUIP",
		size = UDim2.new(1, -24, 0, 38),
		position = UDim2.new(0.5, 0, 1, -10),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 13,
		parent = inspectorPanel,
		zIndex = 29,
		onClick = function()
			if inspectorActionFn then
				inspectorActionFn()
			end
		end,
	})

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
		size = UDim2.new(1, 0, 0, 68),
		position = UDim2.new(0, 0, 1, -70),
		bgColor = Palette.HudGlass.BgDark,
		strokeColor = Palette.HarborModal.CardBorder,
		strokeThickness = 1.6,
		cornerDots = true,
		parent = panelHandle.body,
		zIndex = 27,
	})
	ChunkyUI.addCorner(hotbarTray, UDim.new(0, 8))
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
		ChunkyUI.addCorner(btn, UDim.new(0, 6))
		local st = ChunkyUI.addStroke(btn, 1.6, Palette.HudGlass.HotbarSlotBorder)
		local innerStroke = st

		local numTag = ChunkyUI.createLabel({
			name = "Num",
			text = tostring(i),
			size = UDim2.fromOffset(14, 14),
			position = UDim2.new(0, 4, 0, 2),
			textColor = Palette.Colors.SailCream,
			textSize = 10,
			font = Palette.Fonts.Body,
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
			if activeTab ~= "Fish" and activeTab ~= "Items" then
				flashHotbarHint("Switch to 🐟 Fish or 🔥 Items tab to edit Hotbar slots [2–5]!")
				return
			end

			if activeTab == "Items" and selectedItemId and string.sub(selectedItemId, 1, 5) == "item:" then
				EffectsController.playSound("TabSwitch")
				local token = ItemsConfig.toHotbarToken(string.sub(selectedItemId, 6))
				selectedItemId = nil
				selectedHotbarSlot = nil
				Net.get("SetHotbarSlot"):FireServer("Assign", slotIdx, token)
				refreshHotbarTray(curState)
			elseif selectedUid then
				-- 2-tap assign: Fish card -> Hotbar Slot [2..5]
				EffectsController.playSound("TabSwitch")
				local uidToAssign = selectedUid
				selectedUid = nil
				selectedHotbarSlot = nil
				Net.get("SetHotbarSlot"):FireServer("Assign", slotIdx, uidToAssign)
				updateFishSelectionInPlace(curState)
			elseif selectedHotbarSlot then
				if selectedHotbarSlot == slotIdx then
					-- Double-tap same slot clears it without deleting the fish/item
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
					flashHotbarHint(if activeTab == "Items"
						then ("Tap an owned Item above first, then tap Slot [" .. tostring(slotIdx) .. "]!")
						else ("Tap any Fish card above first, then tap Slot [" .. tostring(slotIdx) .. "]!"))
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
	fishFooterHolder.Size = UDim2.new(1, 0, 0, 56)
	fishFooterHolder.Position = UDim2.new(0, 0, 1, -56)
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
			elseif mode == "Offshore" then
				EffectsController.playSound("UiClick")
				Net.get("DeliverToChest"):FireServer()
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
		if not UIState.isMenuOpen("Bag") or (activeTab ~= "Fish" and activeTab ~= "Items") then
			return
		end
		for idx, kc in ipairs(HOTBAR_KEY_CODES) do
			if input.KeyCode == kc then
				if idx == 1 then
					flashHotbarHint("Slot [1] is permanently locked to your Fishing Rod!")
					return
				end
				if activeTab == "Items" and selectedItemId and string.sub(selectedItemId, 1, 5) == "item:" then
					EffectsController.playSound("TabSwitch")
					local token = ItemsConfig.toHotbarToken(string.sub(selectedItemId, 6))
					selectedItemId = nil
					selectedHotbarSlot = nil
					Net.get("SetHotbarSlot"):FireServer("Assign", idx, token)
					updateItemSelectionInPlace(State.get())
				elseif activeTab == "Fish" and selectedUid then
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
			selectedItemId = nil
			local st = State.get()
			lastBagSignature = computeBagSignature(st)
			BagController.refresh(st)
		elseif not isOpenNow then
			if wasBagOpen then
				for _, cachedEntry in pairs(fishCardCache) do
					if cachedEntry.card and cachedEntry.card.Parent then
						cachedEntry.card:Destroy()
					end
				end
				table.clear(fishCardCache)
				for _, cachedItem in pairs(itemCardCache) do
					if cachedItem.card and cachedItem.card.Parent then
						cachedItem.card:Destroy()
					end
				end
				table.clear(itemCardCache)
				for _, slot in ipairs(fishEmptySlotPool) do
					if slot.Parent then
						slot:Destroy()
					end
				end
				table.clear(fishEmptySlotPool)
				for _, slot in ipairs(itemsEmptySlotPool) do
					if slot.Parent then
						slot:Destroy()
					end
				end
				table.clear(itemsEmptySlotPool)
				lastBagSignature = ""
			end
			wasBagOpen = false
			stopInvHoverSpin()
			selectedHotbarSlot = nil
			selectedRodId = nil
			selectedItemId = nil
			if pendingCoachLockUid then
				pendingCoachLockUid = nil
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

function BagController.openToCatchFilter(_showGuide: boolean?)
	UIState.openMenu("CatchFilter")
end

return BagController
