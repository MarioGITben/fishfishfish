--!strict

-- Clean Dark Voxel (Flat Retro Pixel-RPG) 3D Fish Index Modal:
-- • 0px Miter double-bordered charcoal box + square book icon + live "X / 27" pixel counter
-- • Detached right-side square Rarity Rail (All, Common..Mythic) + top Zone Pill Strip
-- • LIVE ANIMATED ROTATING LIGHT-RAY SUNBURSTS behind every fish card & the Right-Side Inspector!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local SizeTiers = require(Shared.Config.SizeTiers)
local RodsConfig = require(Shared.Config.Rods)
local RetentionConfig = require(Shared.Config.Retention)
local TitlesConfig = require(Shared.Config.Titles)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local CatchRates = require(Shared.Util.CatchRates)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local EffectsController = require(script.Parent.EffectsController)

type ZoneTabDef = {
	id: string,
	shortTitle: string,
	icon: string,
	bgColor: Color3,
	milestoneId: string?,
}

local ZONE_TABS: { ZoneTabDef } = {
	{
		id = "AllZones",
		shortTitle = "All",
		icon = "🗺",
		bgColor = Palette.Colors.HeaderSky,
		milestoneId = nil,
	},
	{
		id = "ShallowDock",
		shortTitle = "Dock",
		icon = "🏖",
		bgColor = Color3.fromRGB(48, 178, 118),
		milestoneId = "ShallowDockComplete",
	},
	{
		id = "DeepOcean",
		shortTitle = "Sea",
		icon = "🌊",
		bgColor = Color3.fromRGB(34, 118, 212),
		milestoneId = "DeepOceanComplete",
	},
	{
		id = "CoralBay",
		shortTitle = "Coral",
		icon = "🏝",
		bgColor = Color3.fromRGB(224, 96, 146),
		milestoneId = "CoralBayComplete",
	},
	{
		id = "NightTide",
		shortTitle = "Night",
		icon = "🌙",
		bgColor = Color3.fromRGB(124, 78, 224),
		milestoneId = "NightGlowComplete",
	},
	{
		id = "MythicZone",
		shortTitle = "Mythic",
		icon = "🔱",
		bgColor = Color3.fromRGB(148, 68, 236),
		milestoneId = "MythicZoneComplete",
	},
	{
		id = "MessinaStraits",
		shortTitle = "Messina",
		icon = "🌀",
		bgColor = Color3.fromRGB(36, 132, 224),
		milestoneId = "MessinaStraitsComplete",
	},
}

local RARITY_RAIL_ORDER = { "All", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local RARITY_TILE_COLORS: { [string]: Color3 } = {
	All = Palette.Colors.HarborBrass,
	Common = Color3.fromRGB(142, 162, 178),
	Uncommon = Color3.fromRGB(54, 196, 118),
	Rare = Color3.fromRGB(44, 146, 238),
	Epic = Color3.fromRGB(232, 58, 68),
	Legendary = Color3.fromRGB(242, 174, 42),
	Mythic = Color3.fromRGB(168, 82, 255),
}

local IndexController = {}

local panelHandle: SidePanel.SidePanelHandle
local activeZoneId = "AllZones"
local activeRarityId = "All"
local selectedFishId: string = FishConfig.List[1].id

local zoneButtons: { [string]: TextButton } = {}
local rarityRailButtons: { [string]: TextButton } = {}
local tileStrokesById: { [string]: UIStroke } = {}
local lastRenderedSignature = ""
local lastInspectorModelKey = ""
local wasIndexOpen = false
local rebuildCount = 0
local luckStripLbl: TextLabel
local gridScroll: ScrollingFrame
local recalcGrid: (() -> ())? = nil
local emptyFilterBox: Frame
local emptyFilterLbl: TextLabel
local progressFill: Frame
local progressLabel: TextLabel
local claimAllBtn: TextButton

-- Right-Side Coastal Inspector & Rewards Pane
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
		if zoneId == "AllZones" then
			table.insert(out, f)
		elseif zoneId == "NightTide" then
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
			if f.rarity == "Mythic" then
				table.insert(out, f)
			end
		elseif zoneId == "MessinaStraits" then
			if f.zone == "MessinaStraits" and not isNight then
				table.insert(out, f)
			end
		end
	end
	table.sort(out, function(a, b)
		local ta = (RarityConfig.Tiers[a.rarity] and RarityConfig.Tiers[a.rarity].tierIndex) or 0
		local tb = (RarityConfig.Tiers[b.rarity] and RarityConfig.Tiers[b.rarity].tierIndex) or 0
		if ta ~= tb then
			return ta < tb
		end
		return (a.baseValue or 0) < (b.baseValue or 0)
	end)
	return out
end

local function getFilteredFishList(zoneId: string, rarityId: string): { any }
	local zoneList = getZoneFishList(zoneId)
	if rarityId == "All" then
		return zoneList
	end
	local out = {}
	for _, f in ipairs(zoneList) do
		if f.rarity == rarityId then
			table.insert(out, f)
		end
	end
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
	elseif ms.kind == "Rarity" then
		target = 0
		for _, f in ipairs(FishConfig.List) do
			if f.rarity == ms.rarity then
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

local function findMilestoneById(msId: string?): any?
	if not msId then
		return nil
	end
	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		if ms.id == msId then
			return ms
		end
	end
	return nil
end

-- Pure, unit-testable fingerprint of everything that visually affects the Fish Index grid.
-- Prevents background StateSync ticks (money, register, bucket, bag, XP) from causing a reload loop!
function IndexController.computeGridSignature(state: any, zoneId: string, rarityId: string, isNightNow: boolean): string
	local effLuck, potBonus = computePlayerEffectiveLuck(state)
	local parts: { string } = {
		zoneId,
		rarityId,
		if isNightNow then "N" else "D",
		string.format("%.2f:%.2f", effLuck, potBonus),
	}
	local indexData = if type(state) == "table" and type(state.index) == "table" then state.index else {}
	for _, f in ipairs(FishConfig.List) do
		local entry = indexData[f.id]
		if type(entry) == "table" and (entry.caught or 0) > 0 then
			local gt = SizeTiers.classify(f.id, tonumber(entry.bestWeight))
			table.insert(parts, f.id .. ":" .. (if gt then gt.id else "1"))
		end
	end
	local claimed = if type(state) == "table" and type(state.claimedIndexMilestones) == "table" then state.claimedIndexMilestones else {}
	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		if claimed[ms.id] == true then
			table.insert(parts, "C:" .. ms.id)
		end
	end
	return table.concat(parts, "|")
end

function IndexController.getRebuildCount(): number
	return rebuildCount
end

local function updateTileSelectionVisuals()
	for fishId, stroke in pairs(tileStrokesById) do
		if stroke and stroke.Parent then
			local isSel = (fishId == selectedFishId)
			stroke.Thickness = if isSel then 3.2 else 2.2
			stroke.Color = if isSel then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark
		end
	end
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

	local effLuck, potBonus = computePlayerEffectiveLuck(state)
	local zoneHint = if activeZoneId == "AllZones" then fish.zone else activeZoneId
	local zoneForRate, isNightRate = CatchRates.resolveZoneForFish(fish, zoneHint)
	local liveProb = CatchRates.getFishChance(fish.id, zoneForRate, effLuck, isNightRate)
	local baseProb = CatchRates.getFishChance(fish.id, zoneForRate, 1.0, isNightRate)
	local liveOddsStr = CatchRates.formatOdds(liveProb, false)
	local baseOddsStr = CatchRates.formatOdds(baseProb, false)
	local oddsCol, oddsRainbow = CatchRates.getOddsTierColor(liveProb)

	local modelKey = fish.id .. ":" .. (if discovered then "1" else "0")
	if lastInspectorModelKey ~= modelKey then
		lastInspectorModelKey = modelKey
		ChunkyUI.setViewportFish(previewViewport, fish.id, not discovered, nil, 1.24)
	end
	ChunkyUI.tintCardAura(previewStage, tileCol, not discovered, fish.rarity)
	local stageStroke = previewStage:FindFirstChildOfClass("UIStroke")
	if stageStroke then
		stageStroke.Color = if discovered then tileCol else Palette.Colors.PixelBorder
	end
	previewRarityPill.BackgroundColor3 = tileCol
	previewRarityLbl.Text = string.upper(tier.displayName)

	chanceMainLbl.Text = string.format("🎯 %s Odds", liveOddsStr)
	ChunkyUI.clearMutationGradient(chanceMainLbl)
	if oddsRainbow then
		chanceMainLbl.TextColor3 = Color3.new(1, 1, 1)
		ChunkyUI.addRainbowGradient(chanceMainLbl)
	else
		chanceMainLbl.TextColor3 = oddsCol
	end
	local homeNote = ""
	if activeZoneId == "MythicZone" and fish.zone ~= "MythicZone" then
		local homeZone, homeNight = CatchRates.resolveZoneForFish(fish, fish.zone)
		local homeBase = CatchRates.getFishChance(fish.id, homeZone, 1.0, homeNight)
		homeNote = string.format(" • Home: %s", CatchRates.formatOdds(homeBase, false))
	end
	if math.abs(effLuck - 1.0) > 0.01 then
		local potNote = if potBonus > 0 then " +🧪" else ""
		chanceBaseLbl.Text = string.format("Base: %s • Luck x%.2f%s%s", baseOddsStr, effLuck, potNote, homeNote)
	else
		chanceBaseLbl.Text = string.format("Base: %s%s", baseOddsStr, if homeNote ~= "" then homeNote else " (Upgrade Rod for better odds!)")
	end
	local chanceStroke = chancePill:FindFirstChildOfClass("UIStroke")
	if chanceStroke then
		chanceStroke.Color = if potBonus > 0 then Palette.Colors.Success else Palette.Colors.HeaderSky
	end

	local whereStr = if (fish :: any).nightOnly
		then "Night Tide"
		elseif fish.zone == "MythicZone" then "Mythic Zone"
		elseif fish.zone == "DeepOcean" then "Deep Ocean (Open Sea)"
		elseif fish.zone == "CoralBay" then "Coral Bay"
		else "Shallow Dock"
	local rodOnlyTag = if fish.rarity == "Legendary" or fish.rarity == "Mythic" then " • 🎣 Manual Rod" else ""
	local unlockTitles = TitlesConfig.getFishUnlockTitles(fish.id)
	local titleHint = ""
	if #unlockTitles > 0 then
		local primaryTitle = unlockTitles[1]
		titleHint = string.format("\n🏅 Unlocks: %s", primaryTitle.displayName)
	end

	if discovered then
		local bestW = tonumber(entry.bestWeight) or 0
		local bestGiant = SizeTiers.classify(fish.id, bestW)
		local giantIcon = if bestGiant then (if bestGiant.id == "Unbelievable" then "🌌" elseif bestGiant.id == "Titanic" then "🐋" else "🐟") else ""
		local bestStr = if bestGiant
			then string.format("%s (%s %s)", Format.weight(bestW), giantIcon, string.upper(bestGiant.displayName))
			else Format.weight(bestW)
		previewNameLbl.Text = fish.displayName
		previewNameLbl.TextColor3 = if bestGiant then bestGiant.color else Palette.Colors.SailCream
		previewStatsLbl.Text = string.format(
			"Caught: x%d • Best: %s • %s\n%s%s%s",
			entry.caught or 1,
			bestStr,
			Format.money(fish.baseValue),
			whereStr,
			rodOnlyTag,
			titleHint
		)
	else
		previewNameLbl.Text = "???"
		previewNameLbl.TextColor3 = Palette.Colors.DarkMutedText
		previewStatsLbl.Text = string.format("Undiscovered • %s%s%s", whereStr, rodOnlyTag, titleHint)
	end

	-- Right-bottom Rewards Box for the active zone's milestone (or first ready/unclaimed milestone on AllZones!)
	local activeTabDef = ZONE_TABS[1]
	for _, z in ipairs(ZONE_TABS) do
		if z.id == activeZoneId then
			activeTabDef = z
			break
		end
	end
	local ms = findMilestoneById(activeTabDef.milestoneId)
	if not ms then
		-- Pick first claimable, else first unclaimed
		for _, candidate in ipairs(RetentionConfig.IndexMilestones) do
			local _, _, comp, clm = evaluateClientMilestone(state, candidate)
			if comp and not clm then
				ms = candidate
				break
			end
		end
		if not ms then
			for _, candidate in ipairs(RetentionConfig.IndexMilestones) do
				local _, _, _, clm = evaluateClientMilestone(state, candidate)
				if not clm then
					ms = candidate
					break
				end
			end
		end
		ms = ms or RetentionConfig.IndexMilestones[1]
	end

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
	zoneClaimBtn:SetAttribute("MilestoneReady", complete and not claimed)
	if claimed then
		zoneClaimBtn.Text = "CLAIMED ✓"
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.PanelDark
	elseif complete then
		zoneClaimBtn.Text = "CLAIM!"
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.Success
	else
		zoneClaimBtn.Text = string.format("%d / %d", cur, tgt)
		zoneClaimBtn.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
	end
end

local function rebuildGrid(state: any, resetScroll: boolean?)
	if not gridScroll then
		return
	end

	local isNightNow = workspace:GetAttribute("IsNightTide") == true
	local prevCanvasPos = gridScroll.CanvasPosition
	lastRenderedSignature = IndexController.computeGridSignature(state, activeZoneId, activeRarityId, isNightNow)
	rebuildCount += 1
	table.clear(tileStrokesById)

	for _, ch in ipairs(gridScroll:GetChildren()) do
		if ch:IsA("TextButton") then
			ch:Destroy()
		end
	end

	local effLuck, potBonus = computePlayerEffectiveLuck(state)
	local potTag = if potBonus > 0 then string.format(" (+%.2f 🧪)", potBonus) else ""
	luckStripLbl.Text = string.format("🍀 Live Luck: x%.2f%s  •  Select any fish for live 1-in-X Odds!", effLuck, potTag)

	local indexData = state.index or {}
	local list = getFilteredFishList(activeZoneId, activeRarityId)
	local foundInView = 0

	local selInView = false
	for _, f in ipairs(list) do
		if f.id == selectedFishId then
			selInView = true
			break
		end
	end
	if not selInView and list[1] then
		selectedFishId = list[1].id
	end

	emptyFilterBox.Visible = (#list == 0)
	if #list == 0 then
		local zoneName = "this zone"
		for _, z in ipairs(ZONE_TABS) do
			if z.id == activeZoneId then
				zoneName = z.shortTitle
				break
			end
		end
		emptyFilterLbl.Text = string.format("No %s fish found in %s.", activeRarityId, zoneName)
	end

	for i, fish in ipairs(list) do
		local entry = indexData[fish.id]
		local discovered = entry ~= nil and (entry.caught or 0) > 0
		if discovered then
			foundInView += 1
		end
		local tileCol = RARITY_TILE_COLORS[fish.rarity] or RARITY_TILE_COLORS.Common
		local isSelected = (fish.id == selectedFishId)
		local zoneHint = if activeZoneId == "AllZones" then fish.zone else activeZoneId
		local zoneForRate, isNightRate = CatchRates.resolveZoneForFish(fish, zoneHint)
		local tileProb = CatchRates.getFishChance(fish.id, zoneForRate, effLuck, isNightRate)
		local tilePct = CatchRates.formatOdds(tileProb, true)
		local tileOddsCol, tileOddsRainbow = CatchRates.getOddsTierColor(tileProb)

		local isHighTier = (fish.rarity == "Epic" or fish.rarity == "Legendary" or fish.rarity == "Mythic")
		local isMythic = (fish.rarity == "Mythic")

		local tile = Instance.new("TextButton")
		tile.Name = "FishTile_" .. fish.id
		tile.Size = UDim2.fromOffset(102, 108)
		-- Clean Dark Voxel recessed box behind live animated rotating light rays!
		tile.BackgroundColor3 = if discovered then Palette.Colors.DarkCardBg else Color3.fromRGB(24, 28, 36)
		tile.BorderSizePixel = 0
		tile.Text = ""
		tile.AutoButtonColor = false
		tile.LayoutOrder = i
		tile.ZIndex = 28
		tile.Parent = gridScroll
		local tileStroke = ChunkyUI.addStroke(
			tile,
			if isSelected then 3.2 else 2.2,
			if isSelected then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark
		)
		tileStrokesById[fish.id] = tileStroke

		ChunkyUI.addCardAura(tile, tileCol, {
			sunburst = true,
			slash = discovered and isHighTier,
			rainbow = discovered and isMythic,
			isSilhouette = not discovered,
			rarity = fish.rarity,
			spinSpeed = if isMythic then 34 elseif isHighTier then 26 else 20,
			zIndex = 28,
		})

		local tileScale = Instance.new("UIScale")
		tileScale.Scale = 1
		tileScale.Parent = tile
		tile.MouseEnter:Connect(function()
			TweenService:Create(tileScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.03 }):Play()
			if fish.id ~= selectedFishId then
				tileStroke.Color = Palette.Colors.PixelCorner
			end
		end)
		tile.MouseLeave:Connect(function()
			TweenService:Create(tileScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
			if fish.id ~= selectedFishId then
				tileStroke.Color = Palette.Colors.OutlineDark
			end
		end)

		-- Giant record badge at top-left of discovered tile when player's Best Weight is a Giant!
		local tileGiant = if discovered then SizeTiers.classify(fish.id, tonumber(entry.bestWeight)) else nil
		if tileGiant then
			local gChip = Instance.new("Frame")
			gChip.Name = "GiantChip"
			gChip.Size = UDim2.fromOffset(20, 18)
			gChip.Position = UDim2.new(0, 5, 0, 5)
			gChip.BackgroundColor3 = Palette.Colors.DarkInnerBg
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

		-- Subtle 1-in-X odds pill at top-right of every tile
		local pctChip = Instance.new("Frame")
		pctChip.Name = "PctChip"
		pctChip.Size = UDim2.fromOffset(72, 20)
		pctChip.Position = UDim2.new(1, -4, 0, 4)
		pctChip.AnchorPoint = Vector2.new(1, 0)
		pctChip.BackgroundColor3 = Palette.Colors.DarkInnerBg
		pctChip.BackgroundTransparency = 0.22
		pctChip.BorderSizePixel = 0
		pctChip.ZIndex = 30
		pctChip.Parent = tile
		ChunkyUI.addCorner(pctChip, UDim.new(0, 5))

		local pctLbl = ChunkyUI.createLabel({
			name = "PctText",
			text = tilePct,
			size = UDim2.fromScale(1, 1),
			textColor = tileOddsCol,
			textSize = 9,
			parent = pctChip,
			zIndex = 31,
			stroke = true,
		})
		if tileOddsRainbow then
			ChunkyUI.addRainbowGradient(pctLbl)
		end

		ChunkyUI.createFishViewport({
			parent = tile,
			fishId = fish.id,
			size = UDim2.fromScale(0.95, 0.70),
			position = UDim2.fromScale(0.5, 0.42),
			anchorPoint = Vector2.new(0.5, 0.5),
			silhouette = not discovered,
			zIndex = 30,
			zoomMult = 1.25,
		})

		-- Crisp flat dark voxel bottom scrim for Fish Name or "???"
		local scrim = Instance.new("Frame")
		scrim.Name = "NameScrim"
		scrim.Size = UDim2.new(1, -8, 0, 26)
		scrim.Position = UDim2.new(0, 4, 1, -30)
		scrim.BackgroundColor3 = Palette.Colors.DarkInnerBg
		scrim.BackgroundTransparency = 0.14
		scrim.BorderSizePixel = 0
		scrim.ZIndex = 30
		scrim.Parent = tile
		ChunkyUI.addStroke(scrim, 1.4, Palette.Colors.OutlineDark)

		local nameLbl = ChunkyUI.createLabel({
			name = "TileName",
			text = if discovered then fish.displayName else "???",
			size = UDim2.new(1, -6, 1, 0),
			position = UDim2.new(0, 3, 0, 0),
			textColor = if discovered then Palette.Colors.SailCream else Palette.Colors.DarkMutedText,
			textSize = 11,
			parent = scrim,
			zIndex = 31,
			stroke = true,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		tile.Activated:Connect(function()
			if selectedFishId == fish.id then
				return
			end
			selectedFishId = fish.id
			EffectsController.playSound("TabSwitch")
			updateTileSelectionVisuals()
			refreshInspector(State.get())
		end)
	end

	-- Update Progress Bar for active view
	local totalInView = math.max(1, #list)
	progressFill.Size = UDim2.fromScale(if #list > 0 then math.clamp(foundInView / totalInView, 0, 1) else 0, 1)
	progressLabel.Text = string.format("%d / %d Discovered", foundInView, #list)

	-- Update Top Zone Pills (counts, active styling, claimable dot & Night LIVE!)
	for _, z in ipairs(ZONE_TABS) do
		local btn = zoneButtons[z.id]
		if btn then
			local zList = getZoneFishList(z.id)
			local zFound = 0
			for _, f in ipairs(zList) do
				if indexData[f.id] and (indexData[f.id].caught or 0) > 0 then
					zFound += 1
				end
			end
			local labelText = if z.id == "NightTide" and isNightNow
				then string.format("🌙 LIVE %d/%d", zFound, #zList)
				else string.format("%s %s %d/%d", z.icon, z.shortTitle, zFound, #zList)
			btn.Text = labelText
			ChunkyUI.styleTabButton(btn, z.id == activeZoneId, z.bgColor, "Bottom")

			local canClaimZone = false
			if z.milestoneId then
				local ms = findMilestoneById(z.milestoneId)
				if ms then
					local _, _, comp, clm = evaluateClientMilestone(state, ms)
					canClaimZone = comp and not clm
				end
			end
			ChunkyUI.setTabDot(btn, canClaimZone, Palette.Colors.Success)
		end
	end

	-- Update Detached Right-Side Rarity Rail active state (Clean Dark Voxel inactive + vibrant matte active!)
	for _, rName in ipairs(RARITY_RAIL_ORDER) do
		local btn = rarityRailButtons[rName]
		if btn then
			local isAct = (activeRarityId == rName)
			local baseCol = RARITY_TILE_COLORS[rName] or Palette.Colors.SlateSilver
			btn.BackgroundColor3 = if isAct then baseCol else Palette.Colors.DarkCardBg
			btn.TextColor3 = if isAct then Palette.Colors.SailCream else baseCol
			for _, ch in ipairs(btn:GetChildren()) do
				if ch:IsA("UIStroke") and ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
					ch.Color = if isAct then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark
					ch.Thickness = if isAct then 3.0 else 2.2
				end
			end
		end
	end

	-- Update Header Counter Pill ("X / 27") + CLAIM ALL button
	local totalDiscovered = 0
	for _, entry in pairs(indexData) do
		if type(entry) == "table" and (entry.caught or 0) > 0 then
			totalDiscovered += 1
		end
	end
	if panelHandle.counterLabel then
		panelHandle.counterLabel.Text = string.format("%d / %d", totalDiscovered, #FishConfig.List)
	end

	local claimable = IndexController.getClaimableCount(state)
	claimAllBtn.Text = if claimable > 0 then string.format("CLAIM ALL (%d)!", claimable) else "CLAIM ALL (0)"
	claimAllBtn.BackgroundColor3 = if claimable > 0 then Palette.Colors.Success else Color3.fromRGB(48, 54, 68)

	if recalcGrid then
		recalcGrid()
	end
	if resetScroll then
		gridScroll.CanvasPosition = Vector2.zero
	else
		gridScroll.CanvasPosition = prevCanvasPos
	end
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
		icon = "📖",
		rightCounterText = string.format("0 / %d", #FishConfig.List),
		parent = menusGui,
		layout = "Center",
		widthScale = 0.90,
		heightScale = 0.85,
		maxWidth = 910,
		maxHeight = 548,
		rightRailWidth = 124,
	})

	-- Detached Right-Side Rarity Filter Rail (Reference 1 signature silhouette in Coastal Wharf style!)
	if panelHandle.rightRail then
		local rLayout = Instance.new("UIListLayout")
		rLayout.FillDirection = Enum.FillDirection.Vertical
		rLayout.Padding = UDim.new(0, 6)
		rLayout.SortOrder = Enum.SortOrder.LayoutOrder
		rLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rLayout.Parent = panelHandle.rightRail

		for idx, rName in ipairs(RARITY_RAIL_ORDER) do
			local btn = ChunkyUI.createDetachedTab({
				name = "RarityTab_" .. rName,
				text = if rName == "All" then "★ All" else rName,
				color = RARITY_TILE_COLORS[rName] or Palette.Colors.SlateSilver,
				size = UDim2.new(1, 0, 0, 36),
				parent = panelHandle.rightRail,
				layoutOrder = idx,
				zIndex = 27,
				onClick = function()
					if activeRarityId == rName then
						return
					end
					activeRarityId = rName
					EffectsController.playSound("TabSwitch")
					rebuildGrid(State.get(), true)
				end,
			})
			rarityRailButtons[rName] = btn
		end
	end

	-- Top Horizontal Zone Filter Strip (All | Dock | Sea | Coral | Night | Mythic)
	local zoneStrip = Instance.new("Frame")
	zoneStrip.Name = "ZoneStrip"
	zoneStrip.Size = UDim2.new(1, 0, 0, 32)
	zoneStrip.Position = UDim2.new(0, 0, 0, 0)
	zoneStrip.BackgroundTransparency = 1
	zoneStrip.ZIndex = 26
	zoneStrip.Parent = panelHandle.body

	local zLayout = Instance.new("UIListLayout")
	zLayout.FillDirection = Enum.FillDirection.Horizontal
	zLayout.Padding = UDim.new(0, 5)
	zLayout.SortOrder = Enum.SortOrder.LayoutOrder
	zLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	zLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	zLayout.Parent = zoneStrip

	for i, z in ipairs(ZONE_TABS) do
		local btn = ChunkyUI.createGlossyButton({
			name = "Zone_" .. z.id,
			text = z.icon .. " " .. z.shortTitle,
			size = UDim2.new(1 / #ZONE_TABS, -5, 0, 30),
			color = z.bgColor,
			textSize = 10,
			cornerRadius = UDim.new(0, 8),
			parent = zoneStrip,
			zIndex = 28,
			onClick = function()
				if activeZoneId == z.id then
					return
				end
				activeZoneId = z.id
				EffectsController.playSound("TabSwitch")
				rebuildGrid(State.get(), true)
			end,
		})
		btn.LayoutOrder = i
		btn.TextTruncate = Enum.TextTruncate.None
		zoneButtons[z.id] = btn
	end

	-- Left Main Container (Live Luck Strip + Responsive 3-4 Col Fish Grid + Progress Bar)
	local leftMain = ChunkyUI.createPanel({
		name = "IndexGridContainer",
		size = UDim2.new(0.63, -5, 1, -84),
		position = UDim2.new(0, 0, 0, 38),
		bgColor = Palette.Colors.DarkInnerBg,
		cornerRadius = UDim.new(0, 12),
		parent = panelHandle.body,
		zIndex = 26,
	})

	-- Top Live Luck Strip inside Left Main
	local luckStrip = ChunkyUI.createPanel({
		name = "LuckStrip",
		size = UDim2.new(1, -12, 0, 28),
		position = UDim2.new(0, 6, 0, 6),
		bgColor = Palette.Colors.DarkCardBg,
		cornerRadius = UDim.new(0, 7),
		strokeThickness = 1.8,
		parent = leftMain,
		zIndex = 27,
	})
	luckStripLbl = ChunkyUI.createLabel({
		name = "LuckStripText",
		text = "🍀 Live Luck: x1.00 • Select any fish for live 1-in-X Odds!",
		size = UDim2.new(1, -10, 1, 0),
		position = UDim2.new(0, 5, 0, 0),
		textColor = Palette.Colors.SeafoamRim,
		textSize = 11,
		parent = luckStrip,
		zIndex = 28,
		stroke = true,
	})
	luckStripLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- Responsive 3-4 Column Double-Framed Fish Grid
	gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "FishGrid"
	gridScroll.Size = UDim2.new(1, -12, 1, -78)
	gridScroll.Position = UDim2.new(0, 6, 0, 38)
	gridScroll.BackgroundTransparency = 1
	gridScroll.BorderSizePixel = 0
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	gridScroll.ZIndex = 27
	gridScroll.Parent = leftMain
	ChunkyUI.styleScrollFrame(gridScroll)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(112, 124)
	gridLayout.CellPadding = UDim2.fromOffset(7, 7)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.Parent = gridScroll

	recalcGrid = ChunkyUI.bindResponsiveGrid(gridScroll, gridLayout, {
		minCols = 3,
		maxCols = 4,
		targetCellWidth = 112,
		aspectRatio = 1.12,
		padX = 7,
		padY = 7,
	})

	-- Smart Empty-Filter Callout (shown when Zone + Rarity combination has 0 species!)
	emptyFilterBox = ChunkyUI.createPanel({
		name = "EmptyFilterBox",
		size = UDim2.new(1, -24, 0, 114),
		position = UDim2.fromScale(0.5, 0.48),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkCardBg,
		cornerRadius = UDim.new(0, 11),
		strokeColor = Palette.Colors.SeafoamRim,
		strokeThickness = 2.0,
		parent = leftMain,
		zIndex = 32,
	})
	emptyFilterBox.Visible = false

	emptyFilterLbl = ChunkyUI.createLabel({
		name = "EmptyMsg",
		text = "No fish match this filter.",
		size = UDim2.new(1, -16, 0, 38),
		position = UDim2.new(0, 8, 0, 10),
		textColor = Palette.Colors.SailCream,
		textSize = 13,
		parent = emptyFilterBox,
		zIndex = 33,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "ResetZonesBtn",
		text = "Show All Zones",
		size = UDim2.new(0.46, 0, 0, 34),
		position = UDim2.new(0.03, 0, 1, -12),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.HeaderSky,
		textSize = 12,
		parent = emptyFilterBox,
		zIndex = 33,
		onClick = function()
			activeZoneId = "AllZones"
			rebuildGrid(State.get())
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "ResetRarityBtn",
		text = "Show All Rarities",
		size = UDim2.new(0.46, 0, 0, 34),
		position = UDim2.new(0.97, 0, 1, -12),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.HeaderGold,
		textSize = 12,
		parent = emptyFilterBox,
		zIndex = 33,
		onClick = function()
			activeRarityId = "All"
			rebuildGrid(State.get())
		end,
	})

	-- Bottom Segmented Pixel Progress Bar
	local progTrack = Instance.new("Frame")
	progTrack.Name = "ZoneProgressTrack"
	progTrack.Size = UDim2.new(1, -12, 0, 28)
	progTrack.Position = UDim2.new(0, 6, 1, -34)
	progTrack.BackgroundColor3 = Palette.Colors.DarkPanelBg
	progTrack.BorderSizePixel = 0
	progTrack.ZIndex = 27
	progTrack.Parent = leftMain
	ChunkyUI.addStroke(progTrack, 2.2, Palette.Colors.OutlineDark)

	progressFill = Instance.new("Frame")
	progressFill.Name = "Fill"
	progressFill.Size = UDim2.fromScale(0, 1)
	progressFill.BackgroundColor3 = Palette.Colors.Success
	progressFill.BorderSizePixel = 0
	progressFill.ZIndex = 28
	progressFill.Parent = progTrack
	ChunkyUI.addPixelProgressSegments(progTrack, 10, 29)

	progressLabel = ChunkyUI.createLabel({
		name = "ProgText",
		text = "0 / 27 Discovered",
		size = UDim2.fromScale(1, 1),
		textColor = Palette.Colors.SailCream,
		textSize = 11,
		font = Palette.Fonts.Heading,
		parent = progTrack,
		zIndex = 30,
		stroke = true,
	})

	-- RIGHT-SIDE COASTAL INSPECTOR & REWARDS PANE
	local rightCol = Instance.new("Frame")
	rightCol.Name = "InspectorCol"
	rightCol.Size = UDim2.new(0.37, -3, 1, -84)
	rightCol.Position = UDim2.new(0.63, 3, 0, 38)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 26
	rightCol.Parent = panelHandle.body

	local previewBox = ChunkyUI.createPanel({
		name = "PreviewBox",
		size = UDim2.new(1, 0, 0.64, -3),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		cornerRadius = UDim.new(0, 12),
		parent = rightCol,
		zIndex = 27,
	})

	previewStage = Instance.new("Frame")
	previewStage.Name = "PreviewStage"
	previewStage.Size = UDim2.new(1, -14, 0, 110)
	previewStage.Position = UDim2.new(0, 7, 0, 7)
	previewStage.BackgroundColor3 = Palette.Colors.DarkInnerBg
	previewStage.BorderSizePixel = 0
	previewStage.ZIndex = 28
	previewStage.Parent = previewBox
	ChunkyUI.addStroke(previewStage, 2.2, Palette.Colors.PixelBorder)
	ChunkyUI.addCardAura(previewStage, Palette.Colors.PixelBorder, {
		sunburst = true,
		isSilhouette = true,
		spinSpeed = 24,
		zIndex = 28,
	})

	previewViewport = ChunkyUI.createFishViewport({
		parent = previewStage,
		fishId = selectedFishId,
		size = UDim2.fromScale(0.98, 0.96),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		silhouette = true,
		zIndex = 30,
		zoomMult = 1.24,
	})

	previewRarityPill = Instance.new("Frame")
	previewRarityPill.Name = "RarityPill"
	previewRarityPill.Size = UDim2.fromOffset(94, 22)
	previewRarityPill.Position = UDim2.new(1, -6, 0, 6)
	previewRarityPill.AnchorPoint = Vector2.new(1, 0)
	previewRarityPill.BackgroundColor3 = RARITY_TILE_COLORS.Common
	previewRarityPill.BorderSizePixel = 0
	previewRarityPill.ZIndex = 31
	previewRarityPill.Parent = previewStage
	ChunkyUI.addCorner(previewRarityPill, UDim.new(1, 0))
	ChunkyUI.addStroke(previewRarityPill, 1.6, Palette.Colors.OutlineDark)

	previewRarityLbl = ChunkyUI.createLabel({
		name = "PreviewRarity",
		text = "COMMON",
		size = UDim2.fromScale(1, 1),
		textColor = Palette.Colors.SailCream,
		textSize = 10,
		parent = previewRarityPill,
		zIndex = 32,
		stroke = true,
	})

	previewNameLbl = ChunkyUI.createLabel({
		name = "PreviewName",
		text = "???",
		size = UDim2.new(1, -14, 0, 23),
		position = UDim2.new(0, 7, 0, 120),
		textColor = Palette.Colors.SailCream,
		textSize = 15,
		parent = previewBox,
		zIndex = 29,
		stroke = true,
	})
	previewNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	chancePill = Instance.new("Frame")
	chancePill.Name = "CatchChancePill"
	chancePill.Size = UDim2.new(1, -14, 0, 44)
	chancePill.Position = UDim2.new(0, 7, 0, 145)
	chancePill.BackgroundColor3 = Palette.Colors.DarkInnerBg
	chancePill.BorderSizePixel = 0
	chancePill.ZIndex = 28
	chancePill.Parent = previewBox
	ChunkyUI.addCorner(chancePill, UDim.new(0, 8))
	ChunkyUI.addStroke(chancePill, 2.0, Palette.Colors.HeaderSky)

	chanceMainLbl = ChunkyUI.createLabel({
		name = "ChanceMain",
		text = "🎯 1 in 5 Odds",
		size = UDim2.new(1, -8, 0, 22),
		position = UDim2.new(0, 4, 0, 2),
		textColor = Palette.Colors.HarborBrass,
		textSize = 13,
		parent = chancePill,
		zIndex = 29,
		stroke = true,
	})

	chanceBaseLbl = ChunkyUI.createLabel({
		name = "ChanceBase",
		text = "Base: 18.4%",
		size = UDim2.new(1, -8, 0, 17),
		position = UDim2.new(0, 4, 0, 24),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 10,
		parent = chancePill,
		zIndex = 29,
	})
	chanceBaseLbl.TextTruncate = Enum.TextTruncate.AtEnd

	previewStatsLbl = ChunkyUI.createLabel({
		name = "PreviewStats",
		text = "???",
		size = UDim2.new(1, -14, 0, 48),
		position = UDim2.new(0, 7, 1, -51),
		textColor = Palette.Colors.SeafoamRim,
		textSize = 10,
		parent = previewBox,
		zIndex = 29,
	})
	previewStatsLbl.TextWrapped = true

	-- Right-Bottom Milestone Rewards Sub-Card
	local rewardsBox = ChunkyUI.createPanel({
		name = "RewardsBox",
		size = UDim2.new(1, 0, 0.36, -3),
		position = UDim2.new(0, 0, 0.64, 3),
		bgColor = Palette.Colors.DarkCardBg,
		rimColor = Palette.Colors.Success,
		strokeColor = Palette.Colors.Success,
		strokeThickness = 2.2,
		parent = rightCol,
		zIndex = 27,
	})

	rewardDescLbl = ChunkyUI.createLabel({
		name = "RewardsTitle",
		text = "Zone Rewards:",
		size = UDim2.new(1, -12, 0, 19),
		position = UDim2.new(0, 6, 0, 5),
		textColor = Color3.fromRGB(196, 248, 212),
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = rewardsBox,
		zIndex = 28,
		stroke = true,
	})
	rewardDescLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local rRow = Instance.new("Frame")
	rRow.Size = UDim2.new(1, -12, 0, 36)
	rRow.Position = UDim2.new(0, 6, 0, 26)
	rRow.BackgroundTransparency = 1
	rRow.ZIndex = 28
	rRow.Parent = rewardsBox

	local rCashCard = ChunkyUI.createPanel({
		name = "RewardCash",
		size = UDim2.new(0.48, 0, 1, 0),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		cornerRadius = UDim.new(0, 8),
		strokeThickness = 1.8,
		parent = rRow,
		zIndex = 28,
	})
	rewardCashLbl = ChunkyUI.createLabel({
		name = "Amt",
		text = "$450",
		size = UDim2.fromScale(1, 1),
		textColor = Palette.Colors.Success,
		textSize = 13,
		parent = rCashCard,
		zIndex = 29,
		stroke = true,
	})

	local rPearlCard = ChunkyUI.createPanel({
		name = "RewardPearl",
		size = UDim2.new(0.48, 0, 1, 0),
		position = UDim2.new(0.52, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		cornerRadius = UDim.new(0, 8),
		strokeThickness = 1.8,
		parent = rRow,
		zIndex = 28,
	})
	rewardPearlLbl = ChunkyUI.createLabel({
		name = "Amt",
		text = "+2 🦪",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(214, 168, 255),
		textSize = 13,
		parent = rPearlCard,
		zIndex = 29,
		stroke = true,
	})

	zoneClaimBtn = ChunkyUI.createGlossyButton({
		name = "ZoneClaimBtn",
		text = "LOCKED",
		size = UDim2.new(1, -12, 0, 32),
		position = UDim2.new(0.5, 0, 1, -6),
		anchorPoint = Vector2.new(0.5, 1),
		color = Color3.fromRGB(36, 60, 78),
		textSize = 13,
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
		size = UDim2.new(1, 0, 0, 38),
		position = UDim2.new(0, 0, 1, -38),
		color = Palette.Colors.HeaderSky,
		textSize = 17,
		parent = panelHandle.body,
		zIndex = 28,
		onClick = function()
			Net.get("ClaimAllIndexRewards"):FireServer()
		end,
	})

	UiArrowTutorial.registerTarget("IndexClaimAll", claimAllBtn, "Top", "CLAIM!")

	UIState.onChanged(function(snap)
		local isOpenNow = (snap.activeMenu == "Index")
		if isOpenNow and not wasIndexOpen then
			wasIndexOpen = true
			local st = State.get()
			local sig = IndexController.computeGridSignature(st, activeZoneId, activeRarityId, workspace:GetAttribute("IsNightTide") == true)
			if sig ~= lastRenderedSignature then
				rebuildGrid(st, false)
			else
				refreshInspector(st)
			end
		elseif not isOpenNow then
			wasIndexOpen = false
		end
	end)
	State.onChanged(function(st)
		if UIState.isMenuOpen("Index") then
			local sig = IndexController.computeGridSignature(st, activeZoneId, activeRarityId, workspace:GetAttribute("IsNightTide") == true)
			if sig ~= lastRenderedSignature then
				rebuildGrid(st, false)
			end
		end
	end)
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(function()
		if UIState.isMenuOpen("Index") then
			local st = State.get()
			local sig = IndexController.computeGridSignature(st, activeZoneId, activeRarityId, workspace:GetAttribute("IsNightTide") == true)
			if sig ~= lastRenderedSignature then
				rebuildGrid(st, false)
			end
		end
	end)
end

return IndexController
