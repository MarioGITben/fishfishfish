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
local BaitConfig = require(Shared.Config.Bait)
local RetentionConfig = require(Shared.Config.Retention)
local TitlesConfig = require(Shared.Config.Titles)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local CatchRates = require(Shared.Util.CatchRates)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local EffectsController = require(script.Parent.EffectsController)

type ZoneTabDef = {
	id: string,
	shortTitle: string,
	icon3D: string,
	bgColor: Color3,
	milestoneId: string?,
}

local ZONE_TABS: { ZoneTabDef } = {
	{
		id = "AllZones",
		shortTitle = "ALL",
		icon3D = "ZoneAllFish",
		bgColor = Palette.Colors.HeaderSky,
		milestoneId = nil,
	},
	{
		id = "ShallowDock",
		shortTitle = "DOCK",
		icon3D = "ZoneDockPier",
		bgColor = Color3.fromRGB(48, 178, 118),
		milestoneId = "ShallowDockComplete",
	},
	{
		id = "DeepOcean",
		shortTitle = "SEA",
		icon3D = "ZoneSeaWaves",
		bgColor = Color3.fromRGB(34, 118, 212),
		milestoneId = "DeepOceanComplete",
	},
	{
		id = "CoralBay",
		shortTitle = "CORAL",
		icon3D = "ZoneCoralReef",
		bgColor = Color3.fromRGB(224, 96, 146),
		milestoneId = "CoralBayComplete",
	},
	{
		id = "NightTide",
		shortTitle = "NIGHT",
		icon3D = "ZoneNightMoon",
		bgColor = Color3.fromRGB(124, 78, 224),
		milestoneId = "NightGlowComplete",
	},
	{
		id = "MythicZone",
		shortTitle = "MYTHIC",
		icon3D = "ZoneMythicTrident",
		bgColor = Color3.fromRGB(148, 68, 236),
		milestoneId = "MythicZoneComplete",
	},
	{
		id = "MessinaStraits",
		shortTitle = "MESSINA",
		icon3D = "ZoneMessinaAnchor",
		bgColor = Color3.fromRGB(36, 132, 224),
		milestoneId = "MessinaStraitsComplete",
	},
	{
		id = "TradingIsland",
		shortTitle = "TRADE",
		icon3D = "ZoneTradingCoin",
		bgColor = Color3.fromRGB(244, 178, 56),
		milestoneId = "TradingIslandComplete",
	},
	{
		id = "ElNido",
		shortTitle = "EL NIDO",
		icon3D = "ZoneElNidoPalm",
		bgColor = Color3.fromRGB(42, 212, 168),
		milestoneId = "ElNidoComplete",
	},
}

local RARITY_RAIL_ORDER = { "All", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
local SORT_CYCLE = { "Odds", "Rarity", "Discovered", "Value" }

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
local activeSortIdx = 1
local searchQuery = ""
local selectedFishId: string = FishConfig.List[1].id

local zoneNavTabs: { [string]: { btn: TextButton, subLbl: TextLabel, dot: Frame, setActive: (boolean) -> () } } = {}
local tileStrokesById: { [string]: UIStroke } = {}
local lastRenderedSignature = ""
local lastInspectorModelKey = ""
local wasIndexOpen = false
local rebuildCount = 0
local luckStripLbl: TextLabel
local rarityCycleBtn: TextButton
local sortCycleBtn: TextButton
local gridScroll: ScrollingFrame
local recalcGrid: (() -> ())? = nil
local emptyFilterBox: Frame
local emptyFilterLbl: TextLabel
local progressFill: Frame
local progressLabel: TextLabel

-- Right-Side Coastal Inspector & Rewards Pane
local previewStage: Frame
local previewViewport: ViewportFrame
local previewNameLbl: TextLabel
local previewRarityPill: Frame
local previewRarityLbl: TextLabel
local chancePill: Frame
local chanceMainLbl: TextLabel
local chanceBaseLbl: TextLabel
local statTiles: { { frame: Frame, labelLbl: TextLabel, valueLbl: TextLabel } } = {}
local titleHintLbl: TextLabel
local rewardDescLbl: TextLabel
local masteryBarFill: Frame
local masteryBarLbl: TextLabel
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
		elseif zoneId == "TradingIsland" then
			if f.zone == "TradingIsland" and not isNight then
				table.insert(out, f)
			end
		elseif zoneId == "ElNido" then
			if f.zone == "ElNido" and not isNight then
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

local function getFilteredFishList(zoneId: string, rarityId: string, state: any?): { any }
	local zoneList = getZoneFishList(zoneId)
	local out = {}
	for _, f in ipairs(zoneList) do
		local passRarity = (rarityId == "All" or f.rarity == rarityId)
		local nightTag = if (f :: any).nightOnly == true then " night" else ""
		local hay = string.lower(f.displayName .. " " .. tostring(f.rarity) .. " " .. tostring(f.zone or "") .. nightTag)
		local passSearch = (searchQuery == "") or (string.find(hay, searchQuery, 1, true) ~= nil)
		if passRarity and passSearch then
			table.insert(out, f)
		end
	end
	local sortMode = SORT_CYCLE[activeSortIdx] or "Odds"
	local indexData = if type(state) == "table" and type(state.index) == "table" then state.index else {}
	if sortMode == "Discovered" then
		table.sort(out, function(a, b)
			local aDisc = indexData[a.id] ~= nil and (indexData[a.id].caught or 0) > 0
			local bDisc = indexData[b.id] ~= nil and (indexData[b.id].caught or 0) > 0
			if aDisc ~= bDisc then
				return aDisc
			end
			return (a.baseValue or 0) < (b.baseValue or 0)
		end)
	elseif sortMode == "Value" then
		table.sort(out, function(a, b)
			return (a.baseValue or 0) > (b.baseValue or 0)
		end)
	elseif sortMode == "Rarity" then
		table.sort(out, function(a, b)
			local ta = (RarityConfig.Tiers[a.rarity] and RarityConfig.Tiers[a.rarity].tierIndex) or 0
			local tb = (RarityConfig.Tiers[b.rarity] and RarityConfig.Tiers[b.rarity].tierIndex) or 0
			if ta ~= tb then
				return ta > tb
			end
			return (a.baseValue or 0) > (b.baseValue or 0)
		end)
	end
	return out
end

local function computePlayerEffectiveLuck(state: any): (number, number)
	local eqRodId = tostring(state.equippedRod or "StarterRod")
	local rodLevels = if type(state.rodLevels) == "table" then state.rodLevels else {}
	local eqLvl = math.clamp(math.floor(tonumber(rodLevels[eqRodId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
	local rodLuck = RodsConfig.getRodStats(eqRodId, eqLvl).luck
	local boost = state.activeLuckBoost
	local potBonus = if type(boost) == "table" and (tonumber(boost.expiresAt) or 0) > State.getServerNow()
		then math.max(0, tonumber(boost.bonus) or 0)
		else 0
	local eqBaitId = if type(state.equippedBait) == "string" then state.equippedBait else nil
	local baitMap = if type(state.bait) == "table" then state.bait else {}
	local bDef = if eqBaitId and (tonumber(baitMap[eqBaitId]) or 0) > 0 then BaitConfig.ById[eqBaitId] else nil
	local baitBonus = if bDef then bDef.luckBonus else 0
	return rodLuck + potBonus + baitBonus, potBonus + baitBonus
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
	local oddsCol, oddsRainbow = CatchRates.getOddsTierColor(baseProb)

	local modelKey = fish.id .. ":" .. (if discovered then "1" else "0")
	if lastInspectorModelKey ~= modelKey then
		lastInspectorModelKey = modelKey
		local tankModel, tankDir, tankZoom = ShopPreviewBuilder.build({
			kind = "FishTank",
			id = fish.id,
			silhouette = not discovered,
		})
		local center, dist, baseDir = ChunkyUI.setViewportModel(previewViewport, tankModel, tankDir, tankZoom)
		ChunkyUI.bindViewportDragSpin(previewViewport, center, dist, baseDir)
	end
	local stageStroke = previewStage:FindFirstChildOfClass("UIStroke")
	if stageStroke then
		stageStroke.Color = if discovered then tileCol else Palette.HarborModal.CardBorder
	end
	previewRarityPill.BackgroundColor3 = tileCol
	previewRarityLbl.Text = string.upper(tier.displayName)

	chanceMainLbl.Text = string.format("🎯 %s", baseOddsStr)
	ChunkyUI.clearMutationGradient(chanceMainLbl)
	if oddsRainbow then
		chanceMainLbl.TextColor3 = Color3.new(1, 1, 1)
		ChunkyUI.addRainbowGradient(chanceMainLbl)
	else
		chanceMainLbl.TextColor3 = oddsCol
	end
	chanceBaseLbl.Text = string.format("Base Odds (1.00×) • With Luck x%.2f: %s", effLuck, liveOddsStr)
	local chanceStroke = chancePill:FindFirstChildOfClass("UIStroke")
	if chanceStroke then
		chanceStroke.Color = if potBonus > 0 then Palette.Colors.Success else Palette.HarborModal.BrassGold
	end

	local whereStr = if (fish :: any).nightOnly
		then "Night Tide"
		elseif fish.zone == "MythicZone" then "Mythic Zone"
		elseif fish.zone == "DeepOcean" then "Deep Ocean"
		elseif fish.zone == "CoralBay" then "Coral Bay"
		elseif fish.zone == "MessinaStraits" then "Messina"
		elseif fish.zone == "TradingIsland" then "Trading Island"
		elseif fish.zone == "ElNido" then "El Nido"
		else "Shallow Dock"
	local isManualOnly = (fish.rarity == "Legendary" or fish.rarity == "Mythic")
	local unlockTitles = TitlesConfig.getFishUnlockTitles(fish.id)
	if #unlockTitles > 0 then
		titleHintLbl.Visible = true
		titleHintLbl.Text = string.format("🏅 Unlocks Title: %s", unlockTitles[1].displayName)
	else
		titleHintLbl.Visible = false
	end

	if discovered then
		local bestW = tonumber(entry.bestWeight) or 0
		local bestGiant = SizeTiers.classify(fish.id, bestW)
		local bestStr = if bestGiant
			then string.format("%s (%s)", Format.weight(bestW), string.upper(bestGiant.displayName))
			else Format.weight(bestW)
		previewNameLbl.Text = fish.displayName
		previewNameLbl.TextColor3 = if bestGiant then bestGiant.color else Color3.new(1, 1, 1)

		statTiles[1].labelLbl.Text = "🎣 Caught"
		statTiles[1].valueLbl.Text = "x" .. tostring(entry.caught or 1)
		statTiles[1].valueLbl.TextColor3 = Color3.fromRGB(168, 226, 255)

		statTiles[2].labelLbl.Text = "⚖ Best"
		statTiles[2].valueLbl.Text = bestStr
		statTiles[2].valueLbl.TextColor3 = if bestGiant then bestGiant.color else Color3.new(1, 1, 1)

		statTiles[3].labelLbl.Text = "💰 Base Value"
		statTiles[3].valueLbl.Text = Format.money(fish.baseValue)
		statTiles[3].valueLbl.TextColor3 = Color3.fromRGB(116, 236, 168)

		statTiles[4].labelLbl.Text = "📍 Zone"
		statTiles[4].valueLbl.Text = whereStr
		statTiles[4].valueLbl.TextColor3 = Color3.fromRGB(246, 214, 128)
	else
		previewNameLbl.Text = "??? (Undiscovered)"
		previewNameLbl.TextColor3 = Palette.HarborModal.MutedSlate

		statTiles[1].labelLbl.Text = "📍 Zone"
		statTiles[1].valueLbl.Text = whereStr
		statTiles[1].valueLbl.TextColor3 = Color3.fromRGB(168, 226, 255)

		statTiles[2].labelLbl.Text = "🌙 Window"
		statTiles[2].valueLbl.Text = if (fish :: any).nightOnly then "Night Tide Only" else "Anytime"
		statTiles[2].valueLbl.TextColor3 = if (fish :: any).nightOnly then Color3.fromRGB(194, 162, 255) else Color3.new(1, 1, 1)

		statTiles[3].labelLbl.Text = "🎣 Gear"
		statTiles[3].valueLbl.Text = if isManualOnly then "Manual Rod" else "Any Rod"
		statTiles[3].valueLbl.TextColor3 = if isManualOnly then Color3.fromRGB(255, 198, 92) else Color3.fromRGB(116, 236, 168)

		statTiles[4].labelLbl.Text = "🎯 Base Odds"
		statTiles[4].valueLbl.Text = baseOddsStr
		statTiles[4].valueLbl.TextColor3 = Color3.fromRGB(246, 214, 128)
	end

	-- Right-bottom Mastery Rewards Card
	local activeTabDef = ZONE_TABS[1]
	for _, z in ipairs(ZONE_TABS) do
		if z.id == activeZoneId then
			activeTabDef = z
			break
		end
	end
	local ms = findMilestoneById(activeTabDef.milestoneId)
	if not ms then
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

	local shortTitle = string.gsub(ms.title, "%s*%([^)]*%)", "")
	rewardDescLbl.Text = string.upper(shortTitle)
	masteryBarFill.Size = UDim2.fromScale(math.clamp(cur / math.max(1, tgt), 0, 1), 1)
	masteryBarLbl.Text = string.format("%d / %d", cur, tgt)
	rewardCashLbl.Text = Format.money(ms.rewardMoney or 0)
	rewardPearlLbl.Text = if ms.rewardRodId then "★ Prismatic Rod" else ("+" .. tostring(ms.rewardPearls or 0) .. " Pearls")

	local totalClaimable = IndexController.getClaimableCount(state)
	zoneClaimBtn:SetAttribute("MilestoneId", ms.id)
	zoneClaimBtn:SetAttribute("MilestoneReady", complete and not claimed)
	if totalClaimable > 1 then
		zoneClaimBtn.Text = string.format("CLAIM ALL (%d)", totalClaimable)
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.Success
		zoneClaimBtn:SetAttribute("ClaimAllMode", true)
	elseif complete and not claimed then
		zoneClaimBtn.Text = "CLAIM REWARD"
		zoneClaimBtn.BackgroundColor3 = Palette.Colors.Success
		zoneClaimBtn:SetAttribute("ClaimAllMode", false)
	elseif claimed then
		zoneClaimBtn.Text = "CLAIMED ✓"
		zoneClaimBtn.BackgroundColor3 = Palette.HarborModal.SlatePanel
		zoneClaimBtn:SetAttribute("ClaimAllMode", false)
	else
		zoneClaimBtn.Text = string.format("PROGRESS %d / %d", cur, tgt)
		zoneClaimBtn.BackgroundColor3 = Palette.HarborModal.BrassGold
		zoneClaimBtn:SetAttribute("ClaimAllMode", false)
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
	luckStripLbl.Text = string.format("  🍀 Base Odds (x1.00) • Live: x%.2f%s  ", effLuck, potTag)
	if rarityCycleBtn then
		rarityCycleBtn.Text = "Rarity: " .. activeRarityId
	end
	if sortCycleBtn then
		sortCycleBtn.Text = "Sort: " .. (SORT_CYCLE[activeSortIdx] or "Odds")
	end

	local indexData = state.index or {}
	local list = getFilteredFishList(activeZoneId, activeRarityId, state)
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
		local tileProb = CatchRates.getFishChance(fish.id, zoneForRate, 1.0, isNightRate)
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
			rainbow = false,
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

	-- Update Left Rail Zone Tabs (counts, active styling, claimable dot)
	for _, z in ipairs(ZONE_TABS) do
		local nav = zoneNavTabs[z.id]
		if nav then
			local zList = getZoneFishList(z.id)
			local zFound = 0
			for _, f in ipairs(zList) do
				if indexData[f.id] and (indexData[f.id].caught or 0) > 0 then
					zFound += 1
				end
			end
			nav.subLbl.Text = string.format("%d/%d", zFound, #zList)
			nav.setActive(z.id == activeZoneId)

			local canClaimZone = false
			if z.milestoneId then
				local ms = findMilestoneById(z.milestoneId)
				if ms then
					local _, _, comp, clm = evaluateClientMilestone(state, ms)
					canClaimZone = comp and not clm
				end
			end
			nav.dot.Visible = canClaimZone
		end
	end

	-- Update Header Counter Badge ("X / 37")
	local totalDiscovered = 0
	for _, entry in pairs(indexData) do
		if type(entry) == "table" and (entry.caught or 0) > 0 then
			totalDiscovered += 1
		end
	end
	if panelHandle.headerBadgeLabel then
		panelHandle.headerBadgeLabel.Text = string.format("  %d / %d  ", totalDiscovered, #FishConfig.List)
	end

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
		title = "FISH INDEX",
		theme = "WoodBrass",
		icon3D = "Index",
		headerBadgeText = string.format("0 / %d", #FishConfig.List),
		searchPlaceholder = "Search fish...",
		onSearchChanged = function(q: string)
			searchQuery = string.lower(string.gsub(q, "^%s*(.-)%s*$", "%1"))
			rebuildGrid(State.get(), true)
		end,
		leftRailWidth = 76,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.88,
		heightScale = 0.88,
		maxWidth = 880,
		maxHeight = 568,
	})

	-- Left Zone Navigation Rail (All / Dock / Sea / Coral / Night / Mythic / Messina)
	if panelHandle.leftRail then
		local railScroll = Instance.new("ScrollingFrame")
		railScroll.Name = "ZoneRailScroll"
		railScroll.Size = UDim2.fromScale(1, 1)
		railScroll.BackgroundTransparency = 1
		railScroll.BorderSizePixel = 0
		railScroll.ScrollBarThickness = 0
		railScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		railScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
		railScroll.ZIndex = 27
		railScroll.Parent = panelHandle.leftRail

		local rLayout = Instance.new("UIListLayout")
		rLayout.FillDirection = Enum.FillDirection.Vertical
		rLayout.Padding = UDim.new(0, 5)
		rLayout.SortOrder = Enum.SortOrder.LayoutOrder
		rLayout.Parent = railScroll

		for idx, z in ipairs(ZONE_TABS) do
			local tabBtn = Instance.new("TextButton")
			tabBtn.Name = "ZoneTab_" .. z.id
			tabBtn.Size = UDim2.new(1, 0, 0, 62)
			tabBtn.BackgroundColor3 = Palette.HarborModal.CardBg
			tabBtn.BorderSizePixel = 0
			tabBtn.Text = ""
			tabBtn.AutoButtonColor = false
			tabBtn.LayoutOrder = idx
			tabBtn.ZIndex = 28
			tabBtn.Parent = railScroll
			ChunkyUI.addCorner(tabBtn, UDim.new(0, 8))
			local st = ChunkyUI.addStroke(tabBtn, 1.6, Palette.HarborModal.CardBorder)
			st.Transparency = 0.15

			ChunkyUI.attachHudIcon3D(tabBtn, z.icon3D, UDim2.fromOffset(30, 30), UDim2.new(0.5, 0, 0, 4), Vector2.new(0.5, 0), 29)

			local tLbl = ChunkyUI.createLabel({
				name = "Title",
				text = z.shortTitle,
				size = UDim2.new(1, -4, 0, 13),
				position = UDim2.new(0, 2, 0, 35),
				textColor = Color3.new(1, 1, 1),
				textSize = 10,
				font = Palette.Fonts.Body,
				parent = tabBtn,
				zIndex = 29,
			})
			local subLbl = ChunkyUI.createLabel({
				name = "Count",
				text = "0/0",
				size = UDim2.new(1, -4, 0, 12),
				position = UDim2.new(0, 2, 0, 47),
				textColor = Palette.HarborModal.MutedSlate,
				textSize = 9,
				font = Palette.Fonts.Body,
				parent = tabBtn,
				zIndex = 29,
			})
			local dot = Instance.new("Frame")
			dot.Name = "ClaimDot"
			dot.Size = UDim2.fromOffset(8, 8)
			dot.Position = UDim2.new(1, -5, 0, 5)
			dot.AnchorPoint = Vector2.new(1, 0)
			dot.BackgroundColor3 = Palette.Colors.Success
			dot.BorderSizePixel = 0
			dot.Visible = false
			dot.ZIndex = 31
			dot.Parent = tabBtn
			ChunkyUI.addCorner(dot, UDim.new(1, 0))

			local function setActive(isAct: boolean)
				tabBtn.BackgroundColor3 = if isAct then Palette.HarborModal.ActiveTabBg else Palette.HarborModal.CardBg
				st.Color = if isAct then Palette.HarborModal.ActiveTabBorder else Palette.HarborModal.CardBorder
				st.Thickness = if isAct then 2.2 else 1.5
				tLbl.TextColor3 = if isAct then Color3.new(1, 1, 1) else Palette.HarborModal.MutedSlate
				subLbl.TextColor3 = if isAct then Color3.fromRGB(224, 248, 255) else Palette.HarborModal.MutedSlate
			end
			tabBtn.Activated:Connect(function()
				if activeZoneId == z.id then
					return
				end
				activeZoneId = z.id
				EffectsController.playSound("TabSwitch")
				rebuildGrid(State.get(), true)
			end)
			zoneNavTabs[z.id] = { btn = tabBtn, subLbl = subLbl, dot = dot, setActive = setActive }
		end
	end

	-- Center Column: Top Filter/Sort Strip + 4-Col Fish Grid + Overall Progress Bar
	local centerCol = Instance.new("Frame")
	centerCol.Name = "IndexCenterCol"
	centerCol.Size = UDim2.new(0.62, -6, 1, 0)
	centerCol.Position = UDim2.new(0, 0, 0, 0)
	centerCol.BackgroundTransparency = 1
	centerCol.ZIndex = 26
	centerCol.Parent = panelHandle.body

	local subHdr = Instance.new("Frame")
	subHdr.Name = "SubHeader"
	subHdr.Size = UDim2.new(1, 0, 0, 30)
	subHdr.BackgroundTransparency = 1
	subHdr.ZIndex = 27
	subHdr.Parent = centerCol

	luckStripLbl = Instance.new("TextLabel")
	luckStripLbl.Name = "LuckPill"
	luckStripLbl.AutomaticSize = Enum.AutomaticSize.X
	luckStripLbl.Size = UDim2.fromOffset(0, 26)
	luckStripLbl.Position = UDim2.new(0, 0, 0.5, 0)
	luckStripLbl.AnchorPoint = Vector2.new(0, 0.5)
	luckStripLbl.BackgroundColor3 = Color3.fromRGB(24, 68, 52)
	luckStripLbl.FontFace = Palette.Fonts.Body
	luckStripLbl.TextSize = 11
	luckStripLbl.TextColor3 = Color3.fromRGB(132, 246, 168)
	luckStripLbl.Text = "  🍀 Base Odds (x1.00)  "
	luckStripLbl.ZIndex = 28
	luckStripLbl.Parent = subHdr
	ChunkyUI.addCorner(luckStripLbl, UDim.new(0, 6))
	ChunkyUI.addStroke(luckStripLbl, 1.4, Palette.Colors.Success)

	sortCycleBtn = ChunkyUI.createGlossyButton({
		name = "SortCycleBtn",
		text = "Sort: Odds",
		size = UDim2.fromOffset(108, 26),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.HarborModal.CardBg,
		font = Palette.Fonts.Body,
		textSize = 11,
		cornerRadius = UDim.new(0, 6),
		parent = subHdr,
		zIndex = 28,
		onClick = function()
			activeSortIdx = (activeSortIdx % #SORT_CYCLE) + 1
			EffectsController.playSound("TabSwitch")
			rebuildGrid(State.get(), true)
		end,
	})

	rarityCycleBtn = ChunkyUI.createGlossyButton({
		name = "RarityCycleBtn",
		text = "Rarity: All",
		size = UDim2.fromOffset(118, 26),
		position = UDim2.new(1, -114, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.HarborModal.CardBg,
		font = Palette.Fonts.Body,
		textSize = 11,
		cornerRadius = UDim.new(0, 6),
		parent = subHdr,
		zIndex = 28,
		onClick = function()
			local curIdx = table.find(RARITY_RAIL_ORDER, activeRarityId) or 1
			activeRarityId = RARITY_RAIL_ORDER[(curIdx % #RARITY_RAIL_ORDER) + 1]
			EffectsController.playSound("TabSwitch")
			rebuildGrid(State.get(), true)
		end,
	})

	local leftMain = ChunkyUI.createModalCard({
		name = "IndexGridContainer",
		size = UDim2.new(1, 0, 1, -66),
		position = UDim2.new(0, 0, 0, 36),
		bgColor = Palette.HarborModal.PanelNavy,
		borderColor = Palette.HarborModal.CardBorder,
		parent = centerCol,
		zIndex = 26,
	}).frame :: Frame

	gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Name = "FishGrid"
	gridScroll.Size = UDim2.new(1, -10, 1, -10)
	gridScroll.Position = UDim2.fromOffset(5, 5)
	gridScroll.BackgroundTransparency = 1
	gridScroll.BorderSizePixel = 0
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	gridScroll.ZIndex = 27
	gridScroll.Parent = leftMain
	ChunkyUI.styleScrollFrame(gridScroll)

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(112, 122)
	gridLayout.CellPadding = UDim2.fromOffset(7, 7)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	gridLayout.Parent = gridScroll

	recalcGrid = ChunkyUI.bindResponsiveGrid(gridScroll, gridLayout, {
		minCols = 3,
		maxCols = 4,
		targetCellWidth = 112,
		aspectRatio = 1.10,
		padX = 7,
		padY = 7,
	})

	emptyFilterBox = ChunkyUI.createModalCard({
		name = "EmptyFilterBox",
		size = UDim2.new(1, -24, 0, 108),
		position = UDim2.fromScale(0.5, 0.48),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.HarborModal.CardBg,
		borderColor = Palette.HarborModal.ActiveTabBorder,
		parent = leftMain,
		zIndex = 32,
	}).frame :: Frame
	emptyFilterBox.Visible = false

	emptyFilterLbl = ChunkyUI.createLabel({
		name = "EmptyMsg",
		text = "No fish match this filter.",
		size = UDim2.new(1, -16, 0, 38),
		position = UDim2.new(0, 8, 0, 8),
		textColor = Color3.new(1, 1, 1),
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = emptyFilterBox,
		zIndex = 33,
	})

	ChunkyUI.createGlossyButton({
		name = "ResetZonesBtn",
		text = "Show All Zones",
		size = UDim2.new(0.46, 0, 0, 32),
		position = UDim2.new(0.03, 0, 1, -10),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.HeaderSky,
		font = Palette.Fonts.Body,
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
		size = UDim2.new(0.46, 0, 0, 32),
		position = UDim2.new(0.97, 0, 1, -10),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.HarborModal.BrassGold,
		font = Palette.Fonts.Body,
		textSize = 12,
		parent = emptyFilterBox,
		zIndex = 33,
		onClick = function()
			activeRarityId = "All"
			rebuildGrid(State.get())
		end,
	})

	local progTrack = Instance.new("Frame")
	progTrack.Name = "ZoneProgressTrack"
	progTrack.Size = UDim2.new(1, 0, 0, 24)
	progTrack.Position = UDim2.new(0, 0, 1, 0)
	progTrack.AnchorPoint = Vector2.new(0, 1)
	progTrack.BackgroundColor3 = Palette.HarborModal.CardDark
	progTrack.BorderSizePixel = 0
	progTrack.ClipsDescendants = true
	progTrack.ZIndex = 27
	progTrack.Parent = centerCol
	ChunkyUI.addCorner(progTrack, UDim.new(0, 6))
	ChunkyUI.addStroke(progTrack, 1.4, Palette.HarborModal.CardBorder)

	progressFill = Instance.new("Frame")
	progressFill.Name = "Fill"
	progressFill.Size = UDim2.fromScale(0, 1)
	progressFill.BackgroundColor3 = Palette.Colors.Success
	progressFill.BorderSizePixel = 0
	progressFill.ZIndex = 28
	progressFill.Parent = progTrack

	progressLabel = ChunkyUI.createLabel({
		name = "ProgText",
		text = "0 / 37 Discovered",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = progTrack,
		zIndex = 30,
		stroke = true,
	})

	local rightCol = Instance.new("Frame")
	rightCol.Name = "InspectorCol"
	rightCol.Size = UDim2.new(0.38, -6, 1, 0)
	rightCol.Position = UDim2.new(0.62, 6, 0, 0)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 26
	rightCol.Parent = panelHandle.body

	local previewBox = ChunkyUI.createModalCard({
		name = "PreviewBox",
		size = UDim2.new(1, 0, 0.63, -4),
		bgColor = Color3.fromRGB(20, 32, 48),
		borderColor = Palette.HarborModal.CardBorder,
		parent = rightCol,
		zIndex = 27,
	}).frame :: Frame

	previewStage = Instance.new("Frame")
	previewStage.Name = "PreviewStage"
	previewStage.Size = UDim2.new(1, -14, 0, 118)
	previewStage.Position = UDim2.new(0, 7, 0, 7)
	previewStage.BackgroundColor3 = Palette.HarborModal.CardDark
	previewStage.BorderSizePixel = 0
	previewStage.ZIndex = 28
	previewStage.Parent = previewBox
	ChunkyUI.addCorner(previewStage, UDim.new(0, 8))
	ChunkyUI.addStroke(previewStage, 1.6, Palette.HarborModal.CardBorder)

	previewViewport = Instance.new("ViewportFrame")
	previewViewport.Name = "TankViewport"
	previewViewport.Size = UDim2.fromScale(1, 1)
	previewViewport.BackgroundTransparency = 1
	previewViewport.ZIndex = 29
	previewViewport.Parent = previewStage

	previewRarityPill = Instance.new("Frame")
	previewRarityPill.Name = "RarityPill"
	previewRarityPill.Size = UDim2.fromOffset(88, 18)
	previewRarityPill.Position = UDim2.new(0.5, 0, 0, 130)
	previewRarityPill.AnchorPoint = Vector2.new(0.5, 0)
	previewRarityPill.BackgroundColor3 = RARITY_TILE_COLORS.Common
	previewRarityPill.BorderSizePixel = 0
	previewRarityPill.ZIndex = 30
	previewRarityPill.Parent = previewBox
	ChunkyUI.addCorner(previewRarityPill, UDim.new(0, 5))

	previewRarityLbl = ChunkyUI.createLabel({
		name = "PreviewRarity",
		text = "COMMON",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = previewRarityPill,
		zIndex = 31,
	})

	previewNameLbl = ChunkyUI.createLabel({
		name = "PreviewName",
		text = "???",
		size = UDim2.new(1, -16, 0, 22),
		position = UDim2.new(0, 8, 0, 150),
		textColor = Color3.new(1, 1, 1),
		textSize = 16,
		font = Palette.Fonts.Body,
		parent = previewBox,
		zIndex = 29,
	})
	previewNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	chancePill = Instance.new("Frame")
	chancePill.Name = "CatchChancePill"
	chancePill.Size = UDim2.new(1, -16, 0, 24)
	chancePill.Position = UDim2.new(0, 8, 0, 174)
	chancePill.BackgroundColor3 = Palette.HarborModal.CardDark
	chancePill.BorderSizePixel = 0
	chancePill.ZIndex = 28
	chancePill.Parent = previewBox
	ChunkyUI.addCorner(chancePill, UDim.new(0, 5))
	ChunkyUI.addStroke(chancePill, 1.2, Palette.HarborModal.BrassGold)

	chanceMainLbl = ChunkyUI.createLabel({
		name = "ChanceMain",
		text = "🎯 1 in 5",
		size = UDim2.new(0.38, -4, 1, 0),
		position = UDim2.fromOffset(6, 0),
		textColor = Palette.Colors.Success,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = chancePill,
		zIndex = 29,
	})
	chanceBaseLbl = ChunkyUI.createLabel({
		name = "ChanceBase",
		text = "Base 1 in 5 × Luck x1.00",
		size = UDim2.new(0.62, -6, 1, 0),
		position = UDim2.new(0.38, 0, 0, 0),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 10,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = chancePill,
		zIndex = 29,
	})
	chanceBaseLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local statGrid = Instance.new("Frame")
	statGrid.Name = "StatGrid"
	statGrid.Size = UDim2.new(1, -16, 0, 84)
	statGrid.Position = UDim2.new(0, 8, 0, 202)
	statGrid.BackgroundTransparency = 1
	statGrid.ZIndex = 28
	statGrid.Parent = previewBox
	local gLay = Instance.new("UIGridLayout")
	gLay.CellSize = UDim2.new(0.5, -3, 0, 39)
	gLay.CellPadding = UDim2.fromOffset(6, 5)
	gLay.SortOrder = Enum.SortOrder.LayoutOrder
	gLay.Parent = statGrid

	table.clear(statTiles)
	for idx = 1, 4 do
		statTiles[idx] = ChunkyUI.createInspectorStatTile({
			name = "FishStat_" .. tostring(idx),
			label = "Stat",
			value = "-",
			parent = statGrid,
			zIndex = 29,
			layoutOrder = idx,
		})
	end

	titleHintLbl = ChunkyUI.createLabel({
		name = "TitleHint",
		text = "",
		size = UDim2.new(1, -16, 0, 16),
		position = UDim2.new(0, 8, 1, -20),
		textColor = Palette.HarborModal.BrassGold,
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = previewBox,
		zIndex = 29,
	})
	titleHintLbl.Visible = false

	local rewardsBox = ChunkyUI.createModalCard({
		name = "RewardsBox",
		size = UDim2.new(1, 0, 0.37, -4),
		position = UDim2.new(0, 0, 0.63, 4),
		bgColor = Palette.HarborModal.CardGold,
		borderColor = Palette.HarborModal.BrassGold,
		parent = rightCol,
		zIndex = 27,
	}).frame :: Frame
	ChunkyUI.addBrassCornerBrackets(rewardsBox, 31)

	rewardDescLbl = ChunkyUI.createLabel({
		name = "RewardsTitle",
		text = "MASTERY REWARD",
		size = UDim2.new(1, -24, 0, 18),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Color3.fromRGB(255, 232, 164),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = rewardsBox,
		zIndex = 28,
	})
	rewardDescLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local mTrack = Instance.new("Frame")
	mTrack.Name = "MasteryTrack"
	mTrack.Size = UDim2.new(1, -24, 0, 16)
	mTrack.Position = UDim2.new(0, 12, 0, 28)
	mTrack.BackgroundColor3 = Palette.HarborModal.CardDark
	mTrack.BorderSizePixel = 0
	mTrack.ClipsDescendants = true
	mTrack.ZIndex = 28
	mTrack.Parent = rewardsBox
	ChunkyUI.addCorner(mTrack, UDim.new(0, 5))
	ChunkyUI.addStroke(mTrack, 1.2, Palette.HarborModal.BrassDark)

	masteryBarFill = Instance.new("Frame")
	masteryBarFill.Size = UDim2.fromScale(0, 1)
	masteryBarFill.BackgroundColor3 = Palette.Colors.Success
	masteryBarFill.BorderSizePixel = 0
	masteryBarFill.ZIndex = 29
	masteryBarFill.Parent = mTrack

	masteryBarLbl = ChunkyUI.createLabel({
		name = "MasteryCount",
		text = "0 / 10",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = mTrack,
		zIndex = 30,
		stroke = true,
	})

	local rRow = Instance.new("Frame")
	rRow.Size = UDim2.new(1, -24, 0, 44)
	rRow.Position = UDim2.new(0, 12, 0, 50)
	rRow.BackgroundTransparency = 1
	rRow.ZIndex = 28
	rRow.Parent = rewardsBox

	local rCashCard = ChunkyUI.createInspectorStatTile({
		name = "RewardCash",
		label = "💰 Coins",
		value = "$450",
		valueColor = Color3.fromRGB(116, 236, 168),
		parent = rRow,
		zIndex = 28,
	})
	rCashCard.frame.Size = UDim2.new(0.48, 0, 1, 0)
	rewardCashLbl = rCashCard.valueLbl

	local rPearlCard = ChunkyUI.createInspectorStatTile({
		name = "RewardPearl",
		label = "🦪 Bonus",
		value = "+2 Pearls",
		valueColor = Color3.fromRGB(224, 182, 255),
		parent = rRow,
		zIndex = 28,
	})
	rPearlCard.frame.Size = UDim2.new(0.48, 0, 1, 0)
	rPearlCard.frame.Position = UDim2.new(0.52, 0, 0, 0)
	rewardPearlLbl = rPearlCard.valueLbl

	zoneClaimBtn = ChunkyUI.createGlossyButton({
		name = "ZoneClaimBtn",
		text = "CLAIM ALL (0)",
		size = UDim2.new(1, -24, 0, 34),
		position = UDim2.new(0.5, 0, 1, -10),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.HarborModal.BrassGold,
		font = Palette.Fonts.Body,
		textSize = 12,
		parent = rewardsBox,
		zIndex = 29,
		onClick = function()
			if zoneClaimBtn:GetAttribute("ClaimAllMode") == true then
				Net.get("ClaimAllIndexRewards"):FireServer()
			else
				local msId = zoneClaimBtn:GetAttribute("MilestoneId")
				if type(msId) == "string" then
					Net.get("ClaimIndexReward"):FireServer(msId)
				end
			end
		end,
	})

	UiArrowTutorial.registerTarget("IndexClaimAll", zoneClaimBtn, "Top", "CLAIM!")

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
		elseif not isOpenNow and wasIndexOpen then
			wasIndexOpen = false
			searchQuery = ""
			if panelHandle and panelHandle.searchBox then
				panelHandle.searchBox.Text = ""
			end
			-- Free 3D ViewportFrame world models on close to keep mobile GPU memory lean
			if gridScroll then
				for _, ch in ipairs(gridScroll:GetChildren()) do
					if ch:IsA("GuiObject") then
						ch:Destroy()
					end
				end
			end
			lastRenderedSignature = ""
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
