--!strict

-- Pet-Index Style 3D Silhouette Fish Index Modal (Reference Image 3!):
-- • Sky-blue diagonal-sheen glossy header ("Fish Index") + red [X] close button
-- • Left Zone Tabs (Shallow Dock, Coral Bay, Night Tide) with live discovery counters
-- • Center 4-Column Square Rarity-Gradient Fish Tile Grid with actual 3D ViewportFrame fish models:
--     - Undiscovered fish render as dark crisp 3D silhouettes with "???"
--     - Discovered fish render in full 3D color with name!
-- • Bottom chunky green Zone Progress Bar + prominent "CLAIM ALL (X)!" button
-- • Right-Side Inspector Pane (large 3D preview, rarity, record weight/value) + Rewards Box & CLAIM button!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local RetentionConfig = require(Shared.Config.Retention)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)

type ZoneTabDef = {
	id: string,
	title: string,
	icon: string,
	bgColor: Color3,
	milestoneId: string,
}

local ZONE_TABS: { ZoneTabDef } = {
	{
		id = "ShallowDock",
		title = "Shallow\nDock",
		icon = "🏖",
		bgColor = Color3.fromRGB(48, 178, 112),
		milestoneId = "ShallowDockComplete",
	},
	{
		id = "CoralBay",
		title = "Coral\nBay",
		icon = "🏝",
		bgColor = Color3.fromRGB(232, 92, 148),
		milestoneId = "CoralBayComplete",
	},
	{
		id = "NightTide",
		title = "Night\nTide",
		icon = "🌙",
		bgColor = Color3.fromRGB(112, 68, 224),
		milestoneId = "NightGlowComplete",
	},
	{
		id = "MythicZone",
		title = "Mythic\nZone",
		icon = "🔱",
		bgColor = Color3.fromRGB(36, 158, 232),
		milestoneId = "MythicZoneComplete",
	},
}

local RARITY_TILE_COLORS: { [string]: Color3 } = {
	Common = Color3.fromRGB(142, 152, 168),
	Uncommon = Color3.fromRGB(58, 224, 96),
	Rare = Color3.fromRGB(46, 134, 255),
	Epic = Color3.fromRGB(214, 68, 255),
	Legendary = Color3.fromRGB(255, 198, 32),
	Mythic = Color3.fromRGB(255, 92, 186),
}

local IndexController = {}

local panelHandle: SidePanel.SidePanelHandle
local activeZoneId = "ShallowDock"
local selectedFishId: string = FishConfig.List[1].id

local zoneButtons: { [string]: { btn: TextButton, stroke: UIStroke, countLbl: TextLabel } } = {}
local gridScroll: ScrollingFrame
local progressFill: Frame
local progressLabel: TextLabel
local claimAllBtn: TextButton

-- Right-Side Inspector & Rewards Pane
local previewViewport: ViewportFrame
local previewNameLbl: TextLabel
local previewRarityLbl: TextLabel
local previewStatsLbl: TextLabel
local rewardDescLbl: TextLabel
local rewardCashLbl: TextLabel
local rewardPearlLbl: TextLabel
local zoneClaimBtn: TextButton

local function getZoneFishList(zoneId: string): { any }
	local out = {}
	for _, f in ipairs(FishConfig.List) do
		local isNight = (f :: any).nightOnly == true
		if zoneId == "NightTide" then
			if isNight then
				table.insert(out, f)
			end
		elseif zoneId == "ShallowDock" then
			if f.zone == "ShallowDock" and not isNight then
				table.insert(out, f)
			end
		elseif zoneId == "CoralBay" then
			if f.zone == "CoralBay" and not isNight then
				table.insert(out, f)
			end
		end
	end
	return out
end

local function evaluateClientMilestone(state: any, ms: any): (number, number, boolean, boolean)
	local indexData = state.index or {}
	local current = 0
	local target = 1

	if ms.kind == "Count" then
		target = ms.target or 10
		for _, entry in pairs(indexData) do
			if type(entry) == "table" and (entry.caught or 0) > 0 then
				current += 1
			end
		end
	elseif ms.kind == "Zone" then
		local list = FishConfig.ByZone[ms.zone] or {}
		target = #list
		for _, f in ipairs(list) do
			if indexData[f.id] and (indexData[f.id].caught or 0) > 0 then
				current += 1
			end
		end
	elseif ms.kind == "Night" then
		target = 0
		for _, f in ipairs(FishConfig.List) do
			if (f :: any).nightOnly then
				target += 1
				if indexData[f.id] and (indexData[f.id].caught or 0) > 0 then
					current += 1
				end
			end
		end
		target = math.max(1, target)
	end

	local claimed = state.claimedIndexMilestones and state.claimedIndexMilestones[ms.id] == true
	return math.min(current, target), target, current >= target, claimed
end

function IndexController.getClaimableCount(state: any): number
	local count = 0
	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		local _, _, complete, claimed = evaluateClientMilestone(state, ms)
		if complete and not claimed then
			count += 1
		end
	end
	return count
end

local function findMilestoneById(msId: string): any?
	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		if ms.id == msId then
			return ms
		end
	end
	return nil
end

local function refreshInspector(state: any)
	if not previewViewport then
		return
	end
	local fish = FishConfig.ById[selectedFishId] or FishConfig.List[1]
	local entry = state.index and state.index[fish.id]
	local discovered = entry ~= nil and (entry.caught or 0) > 0
	local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common

	ChunkyUI.setViewportFish(previewViewport, fish.id, not discovered)
	if discovered then
		previewNameLbl.Text = fish.displayName
		previewNameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		previewRarityLbl.Text = tier.displayName
		previewRarityLbl.TextColor3 = tier.color
		local keepWarn = if RarityConfig.RareOrBetter[fish.rarity] then "\n⚠ Selling last copy resets Index to 0!" else ""
		previewStatsLbl.Text = string.format(
			"Owned/Logged: x%d • Best: %s\nBase: %s%s",
			entry.caught or 1,
			Format.weight(entry.bestWeight or 0),
			Format.money(fish.baseValue),
			keepWarn
		)
	else
		previewNameLbl.Text = "???"
		previewNameLbl.TextColor3 = Color3.fromRGB(218, 224, 236)
		previewRarityLbl.Text = tier.displayName
		previewRarityLbl.TextColor3 = tier.color
		local where = if (fish :: any).nightOnly then "Night Tide (3m)" else fish.zone
		previewStatsLbl.Text = "???\nFound in " .. where
	end

	-- Right-bottom Rewards Box for the active zone's milestone (or Collector10/20 if zone already claimed!)
	local activeTabDef = ZONE_TABS[1]
	for _, z in ipairs(ZONE_TABS) do
		if z.id == activeZoneId then
			activeTabDef = z
			break
		end
	end
	local ms = findMilestoneById(activeTabDef.milestoneId) or RetentionConfig.IndexMilestones[1]
	local cur, tgt, complete, claimed = evaluateClientMilestone(state, ms)
	-- If this zone milestone is already claimed, show next unclaimed overall milestone (10 / 20 unique!)
	if claimed then
		for _, candidate in ipairs(RetentionConfig.IndexMilestones) do
			local _, _, _, cClaimed = evaluateClientMilestone(state, candidate)
			if not cClaimed then
				ms = candidate
				cur, tgt, complete, claimed = evaluateClientMilestone(state, candidate)
				break
			end
		end
	end

	rewardDescLbl.Text = string.format("%s (%d/%d)", ms.title, cur, tgt)
	rewardCashLbl.Text = Format.money(ms.rewardMoney or 0)
	rewardPearlLbl.Text = if ms.rewardRodId then "★ ROD" else ("+" .. tostring(ms.rewardPearls or 0) .. " 🦪")

	zoneClaimBtn:SetAttribute("MilestoneId", ms.id)
	if claimed then
		zoneClaimBtn.Text = "CLAIMED ✓"
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.PanelDark
	elseif complete then
		zoneClaimBtn.Text = "CLAIM!"
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.Success
	else
		zoneClaimBtn.Text = string.format("%d / %d", cur, tgt)
		zoneClaimBtn.BackgroundColor3 = Color3.fromRGB(78, 86, 104)
	end
end

local function rebuildGrid(state: any)
	if not gridScroll then
		return
	end
	for _, ch in ipairs(gridScroll:GetChildren()) do
		if ch:IsA("TextButton") then
			ch:Destroy()
		end
	end

	local indexData = state.index or {}
	local list = getZoneFishList(activeZoneId)
	local foundInZone = 0

	-- Ensure selectedFishId belongs to current zone if nothing explicitly picked
	local selInZone = false
	for _, f in ipairs(list) do
		if f.id == selectedFishId then
			selInZone = true
			break
		end
	end
	if not selInZone and list[1] then
		selectedFishId = list[1].id
	end

	for i, fish in ipairs(list) do
		local entry = indexData[fish.id]
		local discovered = entry ~= nil and (entry.caught or 0) > 0
		if discovered then
			foundInZone += 1
		end
		local tileCol = RARITY_TILE_COLORS[fish.rarity] or RARITY_TILE_COLORS.Common
		local isSelected = (fish.id == selectedFishId)

		local tile = Instance.new("TextButton")
		tile.Name = "FishTile_" .. fish.id
		tile.Size = UDim2.fromOffset(82, 82)
		tile.BackgroundColor3 = tileCol
		tile.BorderSizePixel = 0
		tile.Text = ""
		tile.AutoButtonColor = false
		tile.LayoutOrder = i
		tile.ZIndex = 28
		tile.Parent = gridScroll
		ChunkyUI.addCorner(tile, UDim.new(0, 8))
		ChunkyUI.addStroke(
			tile,
			if isSelected then 3.5 else 2.2,
			if isSelected then Color3.fromRGB(255, 255, 255) else Palette.Colors.OutlineDark
		)

		if fish.rarity == "Mythic" then
			ChunkyUI.addRainbowGradient(tile)
		else
			ChunkyUI.addVerticalGradient(tile, tileCol)
		end

		ChunkyUI.createFishViewport({
			parent = tile,
			fishId = fish.id,
			size = UDim2.fromScale(0.86, 0.72),
			position = UDim2.fromScale(0.5, 0.56),
			anchorPoint = Vector2.new(0.5, 0.5),
			silhouette = not discovered,
			zIndex = 29,
		})

		local nameLbl = ChunkyUI.createLabel({
			name = "TileName",
			text = if discovered then fish.displayName else "???",
			size = UDim2.new(1, -6, 0, 18),
			position = UDim2.new(0, 3, 0, 2),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 11,
			parent = tile,
			zIndex = 30,
			stroke = true,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		tile.Activated:Connect(function()
			selectedFishId = fish.id
			rebuildGrid(State.get())
			refreshInspector(State.get())
		end)
	end

	-- Update Zone Progress Bar (just like Image 3's chunky green bar!)
	local totalInZone = math.max(1, #list)
	progressFill.Size = UDim2.fromScale(math.clamp(foundInZone / totalInZone, 0, 1), 1)
	progressLabel.Text = string.format("%d / %d", foundInZone, totalInZone)

	-- Update Left Zone Tabs counts & active border
	for _, z in ipairs(ZONE_TABS) do
		local ui = zoneButtons[z.id]
		if ui then
			local zList = getZoneFishList(z.id)
			local zFound = 0
			for _, f in ipairs(zList) do
				if indexData[f.id] and (indexData[f.id].caught or 0) > 0 then
					zFound += 1
				end
			end
			ui.countLbl.Text = string.format("%d/%d", zFound, #zList)
			ui.stroke.Color = if z.id == activeZoneId then Color3.fromRGB(255, 255, 255) else Palette.Colors.OutlineDark
			ui.stroke.Thickness = if z.id == activeZoneId then 3.2 else 2.2
		end
	end

	-- Update Header Total + CLAIM ALL (X)! button
	local totalDiscovered = 0
	for _, entry in pairs(indexData) do
		if type(entry) == "table" and (entry.caught or 0) > 0 then
			totalDiscovered += 1
		end
	end
	panelHandle.titleLabel.Text = string.format("Fish Index  (%d / %d)", totalDiscovered, #FishConfig.List)

	local claimable = IndexController.getClaimableCount(state)
	claimAllBtn.Text = if claimable > 0 then string.format("CLAIM ALL (%d)!", claimable) else "CLAIM ALL (0)"
	claimAllBtn.BackgroundColor3 = if claimable > 0 then Palette.Colors.HeaderSky else Color3.fromRGB(66, 74, 92)

	refreshInspector(state)
end

function IndexController.toggle(forceVisible: boolean?)
	if forceVisible == false then
		if UIState.isMenuOpen("Index") then
			UIState.closeMenu()
		end
	else
		UIState.openMenu("Index")
	end
end

function IndexController.isOpen(): boolean
	return UIState.isMenuOpen("Index")
end

function IndexController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Index",
		title = "Fish Index",
		headerColor = Palette.Colors.HeaderSky,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.80,
		heightScale = 0.84,
		maxWidth = 740,
		maxHeight = 490,
	})

	-- Inner dark frame container (left zone tabs + center 3D grid + bottom progress bar)
	local leftMain = ChunkyUI.createPanel({
		name = "IndexGridContainer",
		size = UDim2.new(0.68, -6, 1, -48),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkInnerBg,
		parent = panelHandle.body,
		zIndex = 26,
	})

	-- Left Zone Selector Column (Shallow Dock, Coral Bay, Night Tide)
	local zoneCol = Instance.new("Frame")
	zoneCol.Name = "ZoneTabs"
	zoneCol.Size = UDim2.new(0, 86, 1, -12)
	zoneCol.Position = UDim2.new(0, 6, 0, 6)
	zoneCol.BackgroundTransparency = 1
	zoneCol.ZIndex = 27
	zoneCol.Parent = leftMain

	local zLayout = Instance.new("UIListLayout")
	zLayout.Padding = UDim.new(0, 6)
	zLayout.Parent = zoneCol

	for _, z in ipairs(ZONE_TABS) do
		local btn = Instance.new("TextButton")
		btn.Name = "Zone_" .. z.id
		btn.Size = UDim2.new(1, 0, 0.315, 0)
		btn.BackgroundColor3 = z.bgColor
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ZIndex = 28
		btn.Parent = zoneCol
		ChunkyUI.addCorner(btn, UDim.new(0, 8))
		local st = ChunkyUI.addStroke(btn, 2.2, Palette.Colors.OutlineDark)
		ChunkyUI.addVerticalGradient(btn, z.bgColor)

		ChunkyUI.createLabel({
			name = "Icon",
			text = z.icon,
			size = UDim2.new(1, 0, 0, 22),
			position = UDim2.new(0, 0, 0, 4),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 18,
			parent = btn,
			zIndex = 29,
			stroke = true,
		})

		ChunkyUI.createLabel({
			name = "Title",
			text = z.title,
			size = UDim2.new(1, -6, 0, 30),
			position = UDim2.new(0, 3, 0, 24),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 12,
			parent = btn,
			zIndex = 29,
			stroke = true,
		})

		local countLbl = ChunkyUI.createLabel({
			name = "Count",
			text = "0/10",
			size = UDim2.new(1, -6, 0, 16),
			position = UDim2.new(0, 3, 1, -18),
			textColor = Color3.fromRGB(255, 244, 180),
			textSize = 11,
			parent = btn,
			zIndex = 29,
			stroke = true,
		})

		btn.Activated:Connect(function()
			activeZoneId = z.id
			rebuildGrid(State.get())
		end)

		zoneButtons[z.id] = { btn = btn, stroke = st, countLbl = countLbl }
	end

	-- Center 4-Column Square 3D Silhouette Grid
	gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "FishGrid"
	gridScroll.Size = UDim2.new(1, -102, 1, -50)
	gridScroll.Position = UDim2.new(0, 96, 0, 6)
	gridScroll.BackgroundTransparency = 1
	gridScroll.BorderSizePixel = 0
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	gridScroll.ZIndex = 27
	gridScroll.Parent = leftMain
	ChunkyUI.styleScrollFrame(gridScroll)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(82, 82)
	gridLayout.CellPadding = UDim2.fromOffset(6, 6)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.Parent = gridScroll

	-- Bottom Chunky Green Progress Bar inside leftMain (Image 3 style!)
	local progTrack = Instance.new("Frame")
	progTrack.Name = "ZoneProgressTrack"
	progTrack.Size = UDim2.new(1, -104, 0, 32)
	progTrack.Position = UDim2.new(0, 96, 1, -38)
	progTrack.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
	progTrack.BorderSizePixel = 0
	progTrack.ZIndex = 27
	progTrack.Parent = leftMain
	ChunkyUI.addCorner(progTrack, UDim.new(0, 8))
	ChunkyUI.addStroke(progTrack, 2.4, Palette.Colors.OutlineDark)

	progressFill = Instance.new("Frame")
	progressFill.Name = "Fill"
	progressFill.Size = UDim2.fromScale(0, 1)
	progressFill.BackgroundColor3 = Palette.Colors.Success
	progressFill.BorderSizePixel = 0
	progressFill.ZIndex = 28
	progressFill.Parent = progTrack
	ChunkyUI.addCorner(progressFill, UDim.new(0, 6))
	ChunkyUI.addVerticalGradient(progressFill, Palette.Colors.Success)

	progressLabel = ChunkyUI.createLabel({
		name = "ProgText",
		text = "0 / 10",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = progTrack,
		zIndex = 29,
		stroke = true,
	})

	-- RIGHT-SIDE INSPECTOR & REWARDS PANE (Reference Image 3 Right Column!)
	local rightCol = Instance.new("Frame")
	rightCol.Name = "InspectorCol"
	rightCol.Size = UDim2.new(0.32, -2, 1, -48)
	rightCol.Position = UDim2.new(0.68, 2, 0, 0)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 26
	rightCol.Parent = panelHandle.body

	local previewBox = ChunkyUI.createPanel({
		name = "PreviewBox",
		size = UDim2.new(1, 0, 0.57, -4),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		parent = rightCol,
		zIndex = 27,
	})

	previewViewport = ChunkyUI.createFishViewport({
		parent = previewBox,
		fishId = selectedFishId,
		size = UDim2.new(1, -16, 0.56, 0),
		position = UDim2.new(0.5, 0, 0.30, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		silhouette = true,
		zIndex = 28,
	})

	previewNameLbl = ChunkyUI.createLabel({
		name = "PreviewName",
		text = "???",
		size = UDim2.new(1, -10, 0, 22),
		position = UDim2.new(0, 5, 0.58, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 16,
		parent = previewBox,
		zIndex = 29,
		stroke = true,
	})
	previewNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	previewRarityLbl = ChunkyUI.createLabel({
		name = "PreviewRarity",
		text = "Common",
		size = UDim2.new(1, -10, 0, 18),
		position = UDim2.new(0, 5, 0.70, 0),
		textColor = Palette.Colors.NeutralLight,
		textSize = 13,
		parent = previewBox,
		zIndex = 29,
		stroke = true,
	})

	previewStatsLbl = ChunkyUI.createLabel({
		name = "PreviewStats",
		text = "???",
		size = UDim2.new(1, -10, 0.20, 0),
		position = UDim2.new(0, 5, 0.80, 0),
		textColor = Color3.fromRGB(168, 240, 182),
		textSize = 11,
		parent = previewBox,
		zIndex = 29,
	})

	-- Right-Bottom Rewards Sub-Card (matching Image 3's "Rewards: $100 + Pearls -> CLAIM!")
	local rewardsBox = ChunkyUI.createPanel({
		name = "RewardsBox",
		size = UDim2.new(1, 0, 0.43, -2),
		position = UDim2.new(0, 0, 0.57, 2),
		bgColor = Color3.fromRGB(20, 28, 24),
		parent = rightCol,
		zIndex = 27,
	})
	ChunkyUI.addStroke(rewardsBox, 2.5, Color3.fromRGB(48, 178, 86))

	rewardDescLbl = ChunkyUI.createLabel({
		name = "RewardsTitle",
		text = "Zone Rewards:",
		size = UDim2.new(1, -10, 0, 20),
		position = UDim2.new(0, 5, 0, 4),
		textColor = Color3.fromRGB(196, 248, 204),
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = rewardsBox,
		zIndex = 28,
		stroke = true,
	})
	rewardDescLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local rRow = Instance.new("Frame")
	rRow.Size = UDim2.new(1, -10, 0, 44)
	rRow.Position = UDim2.new(0, 5, 0, 26)
	rRow.BackgroundTransparency = 1
	rRow.ZIndex = 28
	rRow.Parent = rewardsBox

	local rCashCard = ChunkyUI.createPanel({
		name = "RewardCash",
		size = UDim2.new(0.48, 0, 1, 0),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		parent = rRow,
		zIndex = 28,
	})
	rewardCashLbl = ChunkyUI.createLabel({
		name = "Amt",
		text = "$450",
		size = UDim2.fromScale(1, 1),
		textColor = Palette.Colors.Success,
		textSize = 14,
		parent = rCashCard,
		zIndex = 29,
		stroke = true,
	})

	local rPearlCard = ChunkyUI.createPanel({
		name = "RewardPearl",
		size = UDim2.new(0.48, 0, 1, 0),
		position = UDim2.new(0.52, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		parent = rRow,
		zIndex = 28,
	})
	rewardPearlLbl = ChunkyUI.createLabel({
		name = "Amt",
		text = "+2 🦪",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(208, 152, 255),
		textSize = 14,
		parent = rPearlCard,
		zIndex = 29,
		stroke = true,
	})

	zoneClaimBtn = ChunkyUI.createGlossyButton({
		name = "ZoneClaimBtn",
		text = "LOCKED",
		size = UDim2.new(1, -12, 0, 34),
		position = UDim2.new(0.5, 0, 1, -6),
		anchorPoint = Vector2.new(0.5, 1),
		color = Color3.fromRGB(78, 86, 104),
		textSize = 15,
		parent = rewardsBox,
		zIndex = 29,
		onClick = function()
			local msId = zoneClaimBtn:GetAttribute("MilestoneId")
			if type(msId) == "string" then
				Net.get("ClaimIndexReward"):FireServer(msId)
			end
		end,
	})

	-- Bottom Full-Width "CLAIM ALL (X)!" Bar (Image 3 Signature Footer!)
	claimAllBtn = ChunkyUI.createGlossyButton({
		name = "ClaimAllIndexBtn",
		text = "CLAIM ALL (0)",
		size = UDim2.new(1, 0, 0, 40),
		position = UDim2.new(0, 0, 1, -40),
		color = Palette.Colors.HeaderSky,
		textSize = 19,
		parent = panelHandle.body,
		zIndex = 28,
		onClick = function()
			Net.get("ClaimAllIndexRewards"):FireServer()
		end,
	})

	UiArrowTutorial.registerTarget("IndexClaimAll", claimAllBtn, "Top", "CLAIM!")

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Index" then
			rebuildGrid(State.get())
		end
	end)
	State.onChanged(function(st)
		if UIState.isMenuOpen("Index") then
			rebuildGrid(st)
		end
	end)
end

return IndexController
