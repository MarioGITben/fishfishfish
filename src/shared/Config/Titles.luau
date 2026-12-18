--!strict

-- Exclusive Prestige Overhead Player Titles (6 Prestige Titles — background-free floating gradient text + 3D VFX!):
-- Displayed above each player's head with per-title animated letter gradients & stylized particle motifs,
-- and previewable/equippable in Inventory -> Titles!

local FishConfig = require(script.Parent.Fish)
local ZonesConfig = require(script.Parent.Zones)

export type TitleVfxStyle = "Archivist" | "Sovereign" | "Ocean" | "Mythic" | "Prism" | "Abyssal"

export type TitleDef = {
	id: string,
	displayName: string,
	icon: string,
	color: Color3,
	accentColor: Color3,
	gradientColors: { Color3 },
	particlePrimary: Color3,
	particleSecondary: Color3,
	vfxStyle: TitleVfxStyle,
	requirementText: string,
	order: number,
}

local LegacyMigrations: { [string]: string } = {
	MasterCollector = "HarborArchivist",
}

local List: { TitleDef } = {
	{
		id = "HarborArchivist",
		displayName = "Harbor Archivist",
		icon = "📖",
		color = Color3.fromRGB(246, 214, 118),
		accentColor = Color3.fromRGB(84, 224, 178),
		gradientColors = {
			Color3.fromRGB(255, 232, 138),
			Color3.fromRGB(244, 188, 76),
			Color3.fromRGB(92, 232, 186),
		},
		particlePrimary = Color3.fromRGB(255, 224, 118),
		particleSecondary = Color3.fromRGB(92, 234, 184),
		vfxStyle = "Archivist",
		requirementText = "Discover 15 unique Fish Index species",
		order = 1,
	},
	{
		id = "SovereignOfTheTides",
		displayName = "Sovereign of the Tides",
		icon = "👑",
		color = Color3.fromRGB(255, 214, 68),
		accentColor = Color3.fromRGB(255, 138, 36),
		gradientColors = {
			Color3.fromRGB(255, 246, 162),
			Color3.fromRGB(255, 198, 46),
			Color3.fromRGB(255, 128, 32),
		},
		particlePrimary = Color3.fromRGB(255, 222, 78),
		particleSecondary = Color3.fromRGB(255, 148, 44),
		vfxStyle = "Sovereign",
		requirementText = "Collect any Legendary fish",
		order = 2,
	},
	{
		id = "OceanLegend",
		displayName = "Ocean Legend",
		icon = "🌊",
		color = Color3.fromRGB(84, 234, 255),
		accentColor = Color3.fromRGB(36, 132, 255),
		gradientColors = {
			Color3.fromRGB(186, 252, 255),
			Color3.fromRGB(64, 224, 255),
			Color3.fromRGB(42, 132, 255),
		},
		particlePrimary = Color3.fromRGB(96, 240, 255),
		particleSecondary = Color3.fromRGB(52, 148, 255),
		vfxStyle = "Ocean",
		requirementText = "Reach Level 12 OR own Golden Brick / Prismatic Rod",
		order = 3,
	},
	{
		id = "MythicChampion",
		displayName = "Mythic Champion",
		icon = "🔱",
		color = Color3.fromRGB(255, 114, 232),
		accentColor = Color3.fromRGB(84, 242, 255),
		gradientColors = {
			Color3.fromRGB(255, 108, 226),
			Color3.fromRGB(92, 244, 255),
			Color3.fromRGB(255, 218, 86),
		},
		particlePrimary = Color3.fromRGB(255, 112, 232),
		particleSecondary = Color3.fromRGB(86, 244, 255),
		vfxStyle = "Mythic",
		requirementText = "Catch any Mythic fish",
		order = 4,
	},
	{
		id = "PrismOfTheFirstSea",
		displayName = "Prism of the First Sea",
		icon = "💎",
		color = Color3.fromRGB(255, 142, 236),
		accentColor = Color3.fromRGB(96, 248, 255),
		gradientColors = {
			Color3.fromRGB(255, 96, 198),
			Color3.fromRGB(255, 224, 72),
			Color3.fromRGB(78, 246, 255),
			Color3.fromRGB(182, 114, 255),
		},
		particlePrimary = Color3.fromRGB(255, 138, 242),
		particleSecondary = Color3.fromRGB(96, 248, 255),
		vfxStyle = "Prism",
		requirementText = "Collect a 0.05% Base Mythic fish (Harbor King Koi or Prismatic Coral Dragon)",
		order = 5,
	},
	{
		id = "AbyssalLaureate",
		displayName = "Abyssal Laureate",
		icon = "🌌",
		color = Color3.fromRGB(154, 134, 255),
		accentColor = Color3.fromRGB(78, 242, 255),
		gradientColors = {
			Color3.fromRGB(132, 92, 255),
			Color3.fromRGB(78, 214, 255),
			Color3.fromRGB(218, 248, 255),
		},
		particlePrimary = Color3.fromRGB(136, 98, 255),
		particleSecondary = Color3.fromRGB(82, 244, 255),
		vfxStyle = "Abyssal",
		requirementText = "Collect a 1.50% Base Mythic fish (Poseidon's Trident Fish)",
		order = 6,
	},
}

local ById: { [string]: TitleDef } = {}
for _, t in ipairs(List) do
	ById[t.id] = t
end

-- Computes a Mythic fish's canonical home-zone base catch chance (at luck = 1.0)
local function getMythicHomeBaseChance(fish: FishConfig.FishInfo): number
	if fish.rarity ~= "Mythic" then
		return 0
	end
	local rates = ZonesConfig.MythicRates
	if fish.zone == "DeepOcean" then
		return rates.DeepOceanMythicChance or 0.0005
	elseif fish.zone == "CoralBay" then
		return rates.OutsideMythicZoneChance or 0.0005
	elseif fish.zone == "MythicZone" then
		local otherCount = 0
		for _, f in ipairs(FishConfig.List) do
			if f.rarity == "Mythic" and f.id ~= rates.MythicZoneFeaturedFishId then
				otherCount += 1
			end
		end
		if fish.id == rates.MythicZoneFeaturedFishId then
			return rates.MythicZoneBaseChance * (if otherCount == 0 then 1.0 else rates.MythicZoneFeaturedWeight)
		elseif otherCount > 0 then
			return rates.MythicZoneBaseChance * (1.0 - rates.MythicZoneFeaturedWeight) / otherCount
		end
	end
	return 0
end

local function isBaseRateMythic(fish: FishConfig.FishInfo, targetChance: number): boolean
	if fish.rarity ~= "Mythic" then
		return false
	end
	local baseChance = getMythicHomeBaseChance(fish)
	return math.abs(baseChance - targetChance) < 1e-5
end

local function countIndex(data: any): number
	local n = 0
	if type(data) == "table" and type(data.index) == "table" then
		for _, entry in pairs(data.index) do
			if type(entry) == "table" and (tonumber(entry.caught) or 0) > 0 then
				n += 1
			end
		end
	end
	return n
end

local function hasRarityDiscovery(data: any, rarityName: string): boolean
	if type(data) ~= "table" or type(data.index) ~= "table" then
		return false
	end
	for fishId, entry in pairs(data.index) do
		if type(entry) == "table" and (tonumber(entry.caught) or 0) > 0 then
			local fishDef = FishConfig.ById[fishId]
			if fishDef and fishDef.rarity == rarityName then
				return true
			end
		end
	end
	return false
end

local function hasBaseRateMythicDiscovery(data: any, targetChance: number): boolean
	if type(data) ~= "table" or type(data.index) ~= "table" then
		return false
	end
	for fishId, entry in pairs(data.index) do
		if type(entry) == "table" and (tonumber(entry.caught) or 0) > 0 then
			local fishDef = FishConfig.ById[fishId]
			if fishDef and isBaseRateMythic(fishDef, targetChance) then
				return true
			end
		end
	end
	return false
end

-- Helper for Fish Index inspector: returns prestige titles specifically tied to catching `fishId`
local function getFishUnlockTitles(fishId: string): { TitleDef }
	local out: { TitleDef } = {}
	local fish = FishConfig.ById[fishId]
	if not fish then
		return out
	end
	if fish.rarity == "Legendary" then
		table.insert(out, ById.SovereignOfTheTides)
	elseif fish.rarity == "Mythic" then
		if isBaseRateMythic(fish, 0.0005) then
			table.insert(out, ById.PrismOfTheFirstSea)
		elseif isBaseRateMythic(fish, 0.015) then
			table.insert(out, ById.AbyssalLaureate)
		end
		table.insert(out, ById.MythicChampion)
	end
	return out
end

-- Builds a ColorSequence from a TitleDef's gradientColors
local function buildColorSequence(def: TitleDef): ColorSequence
	local cols = def.gradientColors
	if #cols <= 1 then
		return ColorSequence.new(cols[1] or def.color)
	end
	local kps: { ColorSequenceKeypoint } = {}
	for i, c in ipairs(cols) do
		local t = (i - 1) / (#cols - 1)
		table.insert(kps, ColorSequenceKeypoint.new(t, c))
	end
	return ColorSequence.new(kps)
end

-- Pure testable evaluator (shared by TitleService & BagController!)
local function isUnlocked(titleId: string, data: any): boolean
	if type(data) ~= "table" then
		return false
	end
	local level = tonumber(data.level) or 1
	local idxCount = countIndex(data)
	local rods = if type(data.rods) == "table" then data.rods else {}

	if titleId == "HarborArchivist" then
		return idxCount >= 15
	elseif titleId == "SovereignOfTheTides" then
		return hasRarityDiscovery(data, "Legendary")
	elseif titleId == "OceanLegend" then
		return level >= 12 or rods.GoldenBrickRod == true or rods.PrismaticIndexRod == true or rods.PoseidonRod == true
	elseif titleId == "MythicChampion" then
		return hasRarityDiscovery(data, "Mythic")
	elseif titleId == "PrismOfTheFirstSea" then
		return hasBaseRateMythicDiscovery(data, 0.0005)
	elseif titleId == "AbyssalLaureate" then
		return hasBaseRateMythicDiscovery(data, 0.015)
	end
	return false
end

local function getProgressText(titleId: string, data: any): string
	if isUnlocked(titleId, data) then
		return "Unlocked!"
	end
	local level = tonumber(data and data.level) or 1
	local idxCount = countIndex(data)

	if titleId == "HarborArchivist" then
		return string.format("Discover 15 Fish Index species (%d/15)", idxCount)
	elseif titleId == "SovereignOfTheTides" then
		return "Collect any Legendary fish (0/1)"
	elseif titleId == "OceanLegend" then
		return string.format("Reach Lv.12 (Lv.%d) or own Golden/Prismatic Rod", level)
	elseif titleId == "MythicChampion" then
		return "Catch any Mythic fish (0/1)"
	elseif titleId == "PrismOfTheFirstSea" then
		return "Collect a 0.05% Base Mythic fish (0/1)"
	elseif titleId == "AbyssalLaureate" then
		return "Collect a 1.50% Base Mythic fish (0/1)"
	end
	local def = ById[titleId]
	return if def then def.requirementText else "Locked"
end

return {
	List = List,
	ById = ById,
	LegacyMigrations = LegacyMigrations,
	isUnlocked = isUnlocked,
	getProgressText = getProgressText,
	getFishUnlockTitles = getFishUnlockTitles,
	buildColorSequence = buildColorSequence,
}
