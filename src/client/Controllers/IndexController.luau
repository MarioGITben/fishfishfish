--!strict

-- Overhauled Polished 3D Silhouette Fish Index Modal:
-- • Fixed 4-Zone Left Rail (Shallow Dock, Coral Bay, Night Tide, Mythic Zone) with unified active/inactive tab polish,
--   claimable milestone dots, and live Night Tide indicator!
-- • Center Rarity-Sorted 3D Fish Grid with crisp bottom nameplate scrims (100% readable on Legendary/Mythic tiles)
--   and a live Total Luck header strip.
-- • Spacious Right-Side Inspector displaying exact live % Catch Chance (equipped Rod + Level + Luck Potion)
--   alongside Base % for EVERY clicked fish (discovered or silhouetted!).
-- • Wired Zone Milestone & CLAIM ALL rewards through RewardClaimModal.confirm.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local SizeTiers = require(Shared.Config.SizeTiers)
local RodsConfig = require(Shared.Config.Rods)
local RetentionConfig = require(Shared.Config.Retention)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local CatchRates = require(Shared.Util.CatchRates)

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
		id = "DeepOcean",
		title = "Open\nSea",
		icon = "🌊",
		bgColor = Color3.fromRGB(26, 98, 206),
		milestoneId = "DeepOceanComplete",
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
	Common = Color3.fromRGB(122, 134, 152),
	Uncommon = Color3.fromRGB(48, 198, 92),
	Rare = Color3.fromRGB(44, 132, 248),
	Epic = Color3.fromRGB(196, 68, 246),
	Legendary = Color3.fromRGB(246, 182, 34),
	Mythic = Color3.fromRGB(246, 86, 182),
}

local IndexController = {}

local panelHandle: SidePanel.SidePanelHandle
local activeZoneId = "ShallowDock"
local selectedFishId: string = FishConfig.List[1].id

local zoneButtons: { [string]: { btn: TextButton, countLbl: TextLabel, titleLbl: TextLabel } } = {}
local luckStripLbl: TextLabel
local gridScroll: ScrollingFrame
local progressFill: Frame
local progressLabel: TextLabel
local claimAllBtn: TextButton

-- Right-Side Inspector & Rewards Pane
local previewStage: Frame
local previewViewport: ViewportFrame
local previewNameLbl: TextLabel
local previewRarityPill: Frame
local previewRarityLbl: TextLabel
local chancePill: Frame
local chanceMainLbl: TextLabel
local chanceBaseLbl: TextLabel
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
		elseif zoneId == "DeepOcean" then
			if f.zone == "DeepOcean" and not isNight then
				table.insert(out, f)
			end
		elseif zoneId == "CoralBay" then
			if f.zone == "CoralBay" and not isNight then
				table.insert(out, f)
			end
		elseif zoneId == "MythicZone" then
			if f.zone == "MythicZone" then
				table.insert(out, f)
			end
		end
	end
	-- Sort cleanly from Common -> Mythic so % catch chances descend naturally!
	table.sort(out, function(a, b)
		local ta = (RarityConfig.Tiers[a.rarity] and RarityConfig.Tiers[a.rarity].tierIndex) or 1
		local tb = (RarityConfig.Tiers[b.rarity] and RarityConfig.Tiers[b.rarity].tierIndex) or 1
		if ta ~= tb then
			return ta < tb
		end
		return (a.baseValue or 0) < (b.baseValue or 0)
	end)
	return out
end

local function computePlayerEffectiveLuck(state: any): (number, number)
	local eqRodId = tostring(state.equippedRod or "StarterRod")
	local rodLevels = if type(state.rodLevels) == "table" then state.rodLevels else {}
	local eqLvl = math.clamp(math.floor(tonumber(rodLevels[eqRodId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
	local rodLuck = RodsConfig.getRodStats(eqRodId, eqLvl).luck
	local boost = state.activeLuckBoost
	local potBonus = if type(boost) == "table" and (tonumber(boost.expiresAt) or 0) > os.time()
		then math.max(0, tonumber(boost.bonus) or 0)
		else 0
	return rodLuck + potBonus, potBonus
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
		target = math.max(1, #list)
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
	local tileCol = RARITY_TILE_COLORS[fish.rarity] or RARITY_TILE_COLORS.Common

	-- Live exact % catch chance (using equipped Rod + Level + Active Luck Potion) vs Base 1.0x Luck!
	local effLuck, potBonus = computePlayerEffectiveLuck(state)
	local zoneForRate, isNightRate = CatchRates.resolveZoneForFish(fish, activeZoneId)
	local liveProb = CatchRates.getFishChance(fish.id, zoneForRate, effLuck, isNightRate)
	local baseProb = CatchRates.getFishChance(fish.id, zoneForRate, 1.0, isNightRate)
	local livePctStr = CatchRates.formatPercent(liveProb)
	local basePctStr = CatchRates.formatPercent(baseProb)

	ChunkyUI.setViewportFish(previewViewport, fish.id, not discovered)
	local stageStroke = previewStage:FindFirstChildOfClass("UIStroke")
	if stageStroke then
		stageStroke.Color = tileCol
	end
	previewRarityPill.BackgroundColor3 = tileCol
	previewRarityLbl.Text = string.upper(tier.displayName)

	chanceMainLbl.Text = string.format("🎯 %s Chance", livePctStr)
	if math.abs(effLuck - 1.0) > 0.01 then
		local potNote = if potBonus > 0 then " +🧪" else ""
		chanceBaseLbl.Text = string.format("Base: %s • With Luck x%.2f%s", basePctStr, effLuck, potNote)
	else
		chanceBaseLbl.Text = string.format("Base: %s (Upgrade Rod for higher odds!)", basePctStr)
	end
	local chanceStroke = chancePill:FindFirstChildOfClass("UIStroke")
	if chanceStroke then
		chanceStroke.Color = if potBonus > 0 then Color3.fromRGB(62, 224, 134) else Palette.Colors.HeaderSky
	end

	local whereStr = if (fish :: any).nightOnly
		then "Night Tide"
		elseif fish.zone == "MythicZone" then "Mythic Zone"
		elseif fish.zone == "DeepOcean" then "Deep Ocean (Open Sea)"
		elseif fish.zone == "CoralBay" then "Coral Bay"
		else "Shallow Dock"
	local rodOnlyTag = if fish.rarity == "Legendary" or fish.rarity == "Mythic" then " • 🎣 Manual Rod Only" else ""

	if discovered then
		local bestW = tonumber(entry.bestWeight) or 0
		local bestGiant = SizeTiers.classify(fish.id, bestW)
		local giantIcon = if bestGiant then (if bestGiant.id == "Unbelievable" then "🌌" elseif bestGiant.id == "Titanic" then "🐋" else "🐟") else ""
		local bestStr = if bestGiant
			then string.format("%s (%s %s)", Format.weight(bestW), giantIcon, string.upper(bestGiant.displayName))
			else Format.weight(bestW)
		previewNameLbl.Text = fish.displayName
		previewNameLbl.TextColor3 = if bestGiant then bestGiant.color else Color3.fromRGB(255, 255, 255)
		previewStatsLbl.Text = string.format(
			"Lifetime Caught: x%d  •  Best: %s\nBase: %s  •  Zone: %s%s",
			entry.caught or 1,
			bestStr,
			Format.money(fish.baseValue),
			whereStr,
			rodOnlyTag
		)
	else
		previewNameLbl.Text = "???"
		previewNameLbl.TextColor3 = Color3.fromRGB(214, 222, 236)
		previewStatsLbl.Text = string.format("Undiscovered Species\nFound in: %s%s", whereStr, rodOnlyTag)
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
	zoneClaimBtn:SetAttribute("MilestoneTitle", ms.title)
	zoneClaimBtn:SetAttribute(
		"MilestoneReward",
		Format.money(ms.rewardMoney or 0) .. (if ms.rewardRodId then " + Prismatic Rod" elseif (ms.rewardPearls or 0) > 0 then (" + " .. tostring(ms.rewardPearls) .. "🦪") else "")
	)
	zoneClaimBtn:SetAttribute("MilestoneReady", complete and not claimed)
	if claimed then
		zoneClaimBtn.Text = "CLAIMED ✓"
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.PanelDark
	elseif complete then
		zoneClaimBtn.Text = "CLAIM!"
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.Success
	else
		zoneClaimBtn.Text = string.format("%d / %d", cur, tgt)
		zoneClaimBtn.BackgroundColor3 = Color3.fromRGB(72, 80, 98)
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

	local effLuck, potBonus = computePlayerEffectiveLuck(state)
	local potTag = if potBonus > 0 then string.format(" (+%.2f 🧪)", potBonus) else ""
	luckStripLbl.Text = string.format("🍀 Live Luck: x%.2f%s  •  Click any fish for exact %% Catch Chance!", effLuck, potTag)

	local indexData = state.index or {}
	local list = getZoneFishList(activeZoneId)
	local foundInZone = 0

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
		local zoneForRate, isNightRate = CatchRates.resolveZoneForFish(fish, activeZoneId)
		local tilePct = CatchRates.formatPercent(CatchRates.getFishChance(fish.id, zoneForRate, effLuck, isNightRate))

		local tile = Instance.new("TextButton")
		tile.Name = "FishTile_" .. fish.id
		tile.Size = UDim2.fromOffset(88, 92)
		tile.BackgroundColor3 = tileCol
		tile.BorderSizePixel = 0
		tile.Text = ""
		tile.AutoButtonColor = false
		tile.LayoutOrder = i
		tile.ZIndex = 28
		tile.Parent = gridScroll
		ChunkyUI.addCorner(tile, UDim.new(0, 9))
		ChunkyUI.addStroke(
			tile,
			if isSelected then 3.4 else 2.0,
			if isSelected then Color3.fromRGB(255, 255, 255) else Palette.Colors.OutlineDark
		)

		if fish.rarity == "Mythic" then
			ChunkyUI.addRainbowGradient(tile)
		else
			ChunkyUI.addVerticalGradient(tile, tileCol)
		end

		-- Giant record badge at top-left of discovered tile when player's Best Weight is a Giant!
		local tileGiant = if discovered then SizeTiers.classify(fish.id, tonumber(entry.bestWeight)) else nil
		if tileGiant then
			local gChip = Instance.new("Frame")
			gChip.Name = "GiantChip"
			gChip.Size = UDim2.fromOffset(20, 18)
			gChip.Position = UDim2.new(0, 4, 0, 4)
			gChip.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
			gChip.BackgroundTransparency = 0.14
			gChip.BorderSizePixel = 0
			gChip.ZIndex = 30
			gChip.Parent = tile
			ChunkyUI.addCorner(gChip, UDim.new(0, 5))
			ChunkyUI.addStroke(gChip, 1.5, tileGiant.color)
			ChunkyUI.createLabel({
				name = "GiantIcon",
				text = if tileGiant.id == "Unbelievable" then "🌌" elseif tileGiant.id == "Titanic" then "🐋" else "🐟",
				size = UDim2.fromScale(1, 1),
				textColor = tileGiant.color,
				textSize = 11,
				parent = gChip,
				zIndex = 31,
			})
		end

		-- Subtle % chance pill at top-right of every tile!
		local pctChip = Instance.new("Frame")
		pctChip.Name = "PctChip"
		pctChip.Size = UDim2.fromOffset(48, 16)
		pctChip.Position = UDim2.new(1, -4, 0, 4)
		pctChip.AnchorPoint = Vector2.new(1, 0)
		pctChip.BackgroundColor3 = Color3.fromRGB(14, 18, 26)
		pctChip.BackgroundTransparency = 0.22
		pctChip.BorderSizePixel = 0
		pctChip.ZIndex = 30
		pctChip.Parent = tile
		ChunkyUI.addCorner(pctChip, UDim.new(0, 5))

		ChunkyUI.createLabel({
			name = "PctText",
			text = tilePct,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(255, 242, 168),
			textSize = 9,
			parent = pctChip,
			zIndex = 31,
			stroke = true,
		})

		ChunkyUI.createFishViewport({
			parent = tile,
			fishId = fish.id,
			size = UDim2.fromScale(0.84, 0.64),
			position = UDim2.fromScale(0.5, 0.45),
			anchorPoint = Vector2.new(0.5, 0.5),
			silhouette = not discovered,
			zIndex = 29,
		})

		-- Crisp dark bottom scrim so names & "???" are 100% readable on Legendary/Mythic tiles!
		local scrim = Instance.new("Frame")
		scrim.Name = "NameScrim"
		scrim.Size = UDim2.new(1, -4, 0, 20)
		scrim.Position = UDim2.new(0, 2, 1, -22)
		scrim.BackgroundColor3 = Color3.fromRGB(14, 18, 26)
		scrim.BackgroundTransparency = 0.24
		scrim.BorderSizePixel = 0
		scrim.ZIndex = 30
		scrim.Parent = tile
		ChunkyUI.addCorner(scrim, UDim.new(0, 6))

		local nameLbl = ChunkyUI.createLabel({
			name = "TileName",
			text = if discovered then fish.displayName else "???",
			size = UDim2.new(1, -6, 1, 0),
			position = UDim2.new(0, 3, 0, 0),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 10,
			parent = scrim,
			zIndex = 31,
			stroke = true,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		tile.Activated:Connect(function()
			selectedFishId = fish.id
			rebuildGrid(State.get())
			refreshInspector(State.get())
		end)
	end

	-- Update Zone Progress Bar
	local totalInZone = math.max(1, #list)
	progressFill.Size = UDim2.fromScale(math.clamp(foundInZone / totalInZone, 0, 1), 1)
	progressLabel.Text = string.format("%d / %d Discovered", foundInZone, totalInZone)

	-- Update Left Zone Tabs counts, unified active styling, claimable dot & Night Tide status!
	local isNightNow = workspace:GetAttribute("IsNightTide") == true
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
			if z.id == "NightTide" then
				ui.titleLbl.Text = if isNightNow then "Night\nLIVE!" else "Night\nTide"
			end
			ChunkyUI.styleTabButton(ui.btn, z.id == activeZoneId, z.bgColor, "Left")
			local ms = findMilestoneById(z.milestoneId)
			local canClaimZone = false
			if ms then
				local _, _, comp, clm = evaluateClientMilestone(state, ms)
				canClaimZone = comp and not clm
			end
			ChunkyUI.setTabDot(ui.btn, canClaimZone, Palette.Colors.Success)
		end
	end

	-- Update Header Total + CLAIM ALL (X)! button
	local totalDiscovered = 0
	for _, entry in pairs(indexData) do
		if type(entry) == "table" and (entry.caught or 0) > 0 then
			totalDiscovered += 1
		end
	end
	panelHandle.titleLabel.Text = string.format("📖 Fish Index  (%d / %d)", totalDiscovered, #FishConfig.List)

	local claimable = IndexController.getClaimableCount(state)
	claimAllBtn.Text = if claimable > 0 then string.format("CLAIM ALL (%d)!", claimable) else "CLAIM ALL (0)"
	claimAllBtn.BackgroundColor3 = if claimable > 0 then Palette.Colors.Success else Color3.fromRGB(64, 72, 90)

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
		title = "📖 Fish Index",
		headerColor = Palette.Colors.HeaderSky,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.84,
		heightScale = 0.86,
		maxWidth = 790,
		maxHeight = 520,
	})

	-- Left Main Container (4 fixed Zone Tabs + Live Luck Strip + 3D Fish Grid + Progress Bar)
	local leftMain = ChunkyUI.createPanel({
		name = "IndexGridContainer",
		size = UDim2.new(0.63, -6, 1, -48),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkInnerBg,
		parent = panelHandle.body,
		zIndex = 26,
	})

	-- Left Zone Selector Column (ALL 4 tabs cleanly sized at 25% - 5px -> ZERO vertical overflow!)
	local zoneCol = Instance.new("Frame")
	zoneCol.Name = "ZoneTabs"
	zoneCol.Size = UDim2.new(0, 88, 1, -12)
	zoneCol.Position = UDim2.new(0, 6, 0, 6)
	zoneCol.BackgroundTransparency = 1
	zoneCol.ZIndex = 27
	zoneCol.Parent = leftMain

	local zLayout = Instance.new("UIListLayout")
	zLayout.Padding = UDim.new(0, 6)
	zLayout.SortOrder = Enum.SortOrder.LayoutOrder
	zLayout.Parent = zoneCol

	for i, z in ipairs(ZONE_TABS) do
		local btn = Instance.new("TextButton")
		btn.Name = "Zone_" .. z.id
		btn.Size = UDim2.new(1, 0, 1 / #ZONE_TABS, -4)
		btn.BackgroundColor3 = z.bgColor
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.LayoutOrder = i
		btn.ZIndex = 28
		btn.Parent = zoneCol
		ChunkyUI.addCorner(btn, UDim.new(0, 9))
		ChunkyUI.addStroke(btn, 2.2, Palette.Colors.OutlineDark)

		ChunkyUI.createLabel({
			name = "Icon",
			text = z.icon,
			size = UDim2.new(1, 0, 0, 20),
			position = UDim2.new(0, 0, 0, 4),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 16,
			parent = btn,
			zIndex = 29,
			stroke = true,
		})

		local titleLbl = ChunkyUI.createLabel({
			name = "Title",
			text = z.title,
			size = UDim2.new(1, -8, 0, 28),
			position = UDim2.new(0, 4, 0, 22),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 11,
			parent = btn,
			zIndex = 29,
			stroke = true,
		})

		local countLbl = ChunkyUI.createLabel({
			name = "Count",
			text = "0/10",
			size = UDim2.new(1, -8, 0, 16),
			position = UDim2.new(0, 4, 1, -18),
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

		zoneButtons[z.id] = { btn = btn, countLbl = countLbl, titleLbl = titleLbl }
	end

	-- Top Live Luck Strip above Grid
	local luckStrip = ChunkyUI.createPanel({
		name = "LuckStrip",
		size = UDim2.new(1, -106, 0, 24),
		position = UDim2.new(0, 100, 0, 6),
		bgColor = Palette.Colors.DarkCardBg,
		parent = leftMain,
		zIndex = 27,
	})
	luckStripLbl = ChunkyUI.createLabel({
		name = "LuckStripText",
		text = "🍀 Live Luck: x1.00 • Click any fish for exact % Catch Chance!",
		size = UDim2.new(1, -10, 1, 0),
		position = UDim2.new(0, 5, 0, 0),
		textColor = Color3.fromRGB(168, 244, 198),
		textSize = 10,
		parent = luckStrip,
		zIndex = 28,
		stroke = true,
	})
	luckStripLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- Center 4-Column Square 3D Silhouette Grid
	gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "FishGrid"
	gridScroll.Size = UDim2.new(1, -104, 1, -78)
	gridScroll.Position = UDim2.new(0, 100, 0, 34)
	gridScroll.BackgroundTransparency = 1
	gridScroll.BorderSizePixel = 0
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	gridScroll.ZIndex = 27
	gridScroll.Parent = leftMain
	ChunkyUI.styleScrollFrame(gridScroll)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(88, 92)
	gridLayout.CellPadding = UDim2.fromOffset(6, 6)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.Parent = gridScroll

	-- Bottom Chunky Green Progress Bar
	local progTrack = Instance.new("Frame")
	progTrack.Name = "ZoneProgressTrack"
	progTrack.Size = UDim2.new(1, -106, 0, 30)
	progTrack.Position = UDim2.new(0, 100, 1, -36)
	progTrack.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
	progTrack.BorderSizePixel = 0
	progTrack.ZIndex = 27
	progTrack.Parent = leftMain
	ChunkyUI.addCorner(progTrack, UDim.new(0, 8))
	ChunkyUI.addStroke(progTrack, 2.2, Palette.Colors.OutlineDark)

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
		text = "0 / 10 Discovered",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		parent = progTrack,
		zIndex = 29,
		stroke = true,
	})

	-- SPACIOUS RIGHT-SIDE INSPECTOR & REWARDS PANE (zero cramped/overlapping labels!)
	local rightCol = Instance.new("Frame")
	rightCol.Name = "InspectorCol"
	rightCol.Size = UDim2.new(0.37, -2, 1, -48)
	rightCol.Position = UDim2.new(0.63, 2, 0, 0)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 26
	rightCol.Parent = panelHandle.body

	local previewBox = ChunkyUI.createPanel({
		name = "PreviewBox",
		size = UDim2.new(1, 0, 0.62, -4),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		parent = rightCol,
		zIndex = 27,
	})

	previewStage = Instance.new("Frame")
	previewStage.Name = "PreviewStage"
	previewStage.Size = UDim2.new(1, -16, 0, 108)
	previewStage.Position = UDim2.new(0, 8, 0, 8)
	previewStage.BackgroundColor3 = Palette.Colors.DarkInnerBg
	previewStage.BorderSizePixel = 0
	previewStage.ZIndex = 28
	previewStage.Parent = previewBox
	ChunkyUI.addCorner(previewStage, UDim.new(0, 10))
	ChunkyUI.addStroke(previewStage, 2.2, Palette.Colors.HeaderSky)

	previewViewport = ChunkyUI.createFishViewport({
		parent = previewStage,
		fishId = selectedFishId,
		size = UDim2.fromScale(0.92, 0.90),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		silhouette = true,
		zIndex = 29,
	})

	previewRarityPill = Instance.new("Frame")
	previewRarityPill.Name = "RarityPill"
	previewRarityPill.Size = UDim2.fromOffset(82, 20)
	previewRarityPill.Position = UDim2.new(1, -6, 0, 6)
	previewRarityPill.AnchorPoint = Vector2.new(1, 0)
	previewRarityPill.BackgroundColor3 = RARITY_TILE_COLORS.Common
	previewRarityPill.BorderSizePixel = 0
	previewRarityPill.ZIndex = 30
	previewRarityPill.Parent = previewStage
	ChunkyUI.addCorner(previewRarityPill, UDim.new(1, 0))
	ChunkyUI.addStroke(previewRarityPill, 1.6, Palette.Colors.OutlineDark)

	previewRarityLbl = ChunkyUI.createLabel({
		name = "PreviewRarity",
		text = "COMMON",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 10,
		parent = previewRarityPill,
		zIndex = 31,
		stroke = true,
	})

	previewNameLbl = ChunkyUI.createLabel({
		name = "PreviewName",
		text = "???",
		size = UDim2.new(1, -16, 0, 22),
		position = UDim2.new(0, 8, 0, 120),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 16,
		parent = previewBox,
		zIndex = 29,
		stroke = true,
	})
	previewNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- Dedicated Highlighted Catch Chance % Pill (shown for EVERY clicked fish!)
	chancePill = Instance.new("Frame")
	chancePill.Name = "CatchChancePill"
	chancePill.Size = UDim2.new(1, -16, 0, 42)
	chancePill.Position = UDim2.new(0, 8, 0, 146)
	chancePill.BackgroundColor3 = Color3.fromRGB(18, 28, 42)
	chancePill.BorderSizePixel = 0
	chancePill.ZIndex = 28
	chancePill.Parent = previewBox
	ChunkyUI.addCorner(chancePill, UDim.new(0, 8))
	ChunkyUI.addStroke(chancePill, 2.0, Palette.Colors.HeaderSky)

	chanceMainLbl = ChunkyUI.createLabel({
		name = "ChanceMain",
		text = "🎯 18.4% Chance",
		size = UDim2.new(1, -10, 0, 22),
		position = UDim2.new(0, 5, 0, 2),
		textColor = Color3.fromRGB(255, 236, 128),
		textSize = 14,
		parent = chancePill,
		zIndex = 29,
		stroke = true,
	})

	chanceBaseLbl = ChunkyUI.createLabel({
		name = "ChanceBase",
		text = "Base: 18.4%",
		size = UDim2.new(1, -10, 0, 16),
		position = UDim2.new(0, 5, 0, 23),
		textColor = Color3.fromRGB(172, 214, 246),
		textSize = 10,
		parent = chancePill,
		zIndex = 29,
	})
	chanceBaseLbl.TextTruncate = Enum.TextTruncate.AtEnd

	previewStatsLbl = ChunkyUI.createLabel({
		name = "PreviewStats",
		text = "???",
		size = UDim2.new(1, -16, 0, 38),
		position = UDim2.new(0, 8, 1, -42),
		textColor = Color3.fromRGB(178, 236, 194),
		textSize = 11,
		parent = previewBox,
		zIndex = 29,
	})
	previewStatsLbl.TextWrapped = true

	-- Right-Bottom Milestone Rewards Sub-Card
	local rewardsBox = ChunkyUI.createPanel({
		name = "RewardsBox",
		size = UDim2.new(1, 0, 0.38, -2),
		position = UDim2.new(0, 0, 0.62, 2),
		bgColor = Color3.fromRGB(20, 28, 24),
		parent = rightCol,
		zIndex = 27,
	})
	ChunkyUI.addStroke(rewardsBox, 2.4, Color3.fromRGB(48, 178, 86))

	rewardDescLbl = ChunkyUI.createLabel({
		name = "RewardsTitle",
		text = "Zone Rewards:",
		size = UDim2.new(1, -12, 0, 20),
		position = UDim2.new(0, 6, 0, 4),
		textColor = Color3.fromRGB(196, 248, 204),
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = rewardsBox,
		zIndex = 28,
		stroke = true,
	})
	rewardDescLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local rRow = Instance.new("Frame")
	rRow.Size = UDim2.new(1, -12, 0, 40)
	rRow.Position = UDim2.new(0, 6, 0, 26)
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
		color = Color3.fromRGB(72, 80, 98),
		textSize = 14,
		parent = rewardsBox,
		zIndex = 29,
		onClick = function()
			local msId = zoneClaimBtn:GetAttribute("MilestoneId")
			if type(msId) == "string" then
				Net.get("ClaimIndexReward"):FireServer(msId)
			end
		end,
	})

	-- Bottom Full-Width "CLAIM ALL (X)!" Bar
	claimAllBtn = ChunkyUI.createGlossyButton({
		name = "ClaimAllIndexBtn",
		text = "CLAIM ALL (0)",
		size = UDim2.new(1, 0, 0, 40),
		position = UDim2.new(0, 0, 1, -40),
		color = Palette.Colors.HeaderSky,
		textSize = 18,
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
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(function()
		if UIState.isMenuOpen("Index") then
			rebuildGrid(State.get())
		end
	end)
end

return IndexController
