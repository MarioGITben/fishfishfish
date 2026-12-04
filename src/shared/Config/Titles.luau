--!strict

-- Unlockable & Equippable Overhead Player Titles (e.g. Novice Angler -> Pro Fisher -> Mythic Champion):
-- Displayed as a crisp colored overhead pill above each player's head and selectable in Inventory -> Titles!

export type TitleDef = {
	id: string,
	displayName: string,
	icon: string,
	color: Color3,
	accentColor: Color3,
	requirementText: string,
	order: number,
}

local List: { TitleDef } = {
	{
		id = "NoviceAngler",
		displayName = "Novice Angler",
		icon = "🎣",
		color = Color3.fromRGB(118, 186, 242),
		accentColor = Color3.fromRGB(58, 128, 212),
		requirementText = "Starter title (Unlocked!)",
		order = 1,
	},
	{
		id = "PierFisher",
		displayName = "Pier Fisher",
		icon = "🐟",
		color = Color3.fromRGB(62, 214, 124),
		accentColor = Color3.fromRGB(32, 152, 82),
		requirementText = "Catch 15 total fish",
		order = 2,
	},
	{
		id = "ReefHunter",
		displayName = "Reef Hunter",
		icon = "🌊",
		color = Color3.fromRGB(54, 214, 242),
		accentColor = Color3.fromRGB(28, 146, 198),
		requirementText = "Discover 8 unique Fish Index species",
		order = 3,
	},
	{
		id = "ProFisher",
		displayName = "Pro Fisher",
		icon = "⭐",
		color = Color3.fromRGB(255, 206, 54),
		accentColor = Color3.fromRGB(224, 142, 28),
		requirementText = "Catch 50 fish OR reach Level 5",
		order = 4,
	},
	{
		id = "HarborCaptain",
		displayName = "Harbor Captain",
		icon = "⛵",
		color = Color3.fromRGB(72, 142, 255),
		accentColor = Color3.fromRGB(36, 78, 192),
		requirementText = "Own any Boat from the Harbor Shop",
		order = 5,
	},
	{
		id = "MarketMogul",
		displayName = "Market Mogul",
		icon = "🏪",
		color = Color3.fromRGB(246, 158, 52),
		accentColor = Color3.fromRGB(192, 96, 26),
		requirementText = "Earn $5,000 total cash",
		order = 6,
	},
	{
		id = "MasterCollector",
		displayName = "Master Collector",
		icon = "📖",
		color = Color3.fromRGB(196, 108, 255),
		accentColor = Color3.fromRGB(122, 54, 204),
		requirementText = "Discover 15 unique Fish Index species",
		order = 7,
	},
	{
		id = "OceanLegend",
		displayName = "Ocean Legend",
		icon = "👑",
		color = Color3.fromRGB(255, 224, 92),
		accentColor = Color3.fromRGB(232, 152, 24),
		requirementText = "Reach Level 12 OR own Golden Brick / Prismatic Rod",
		order = 8,
	},
	{
		id = "MythicChampion",
		displayName = "Mythic Champion",
		icon = "🔱",
		color = Color3.fromRGB(92, 244, 255),
		accentColor = Color3.fromRGB(238, 86, 212),
		requirementText = "Catch any Mythic fish",
		order = 9,
	},
}

local ById: { [string]: TitleDef } = {}
for _, t in ipairs(List) do
	ById[t.id] = t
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

local FishConfig = require(script.Parent.Fish)

local function hasMythicDiscovery(data: any): boolean
	if type(data) ~= "table" or type(data.index) ~= "table" then
		return false
	end
	for fishId, entry in pairs(data.index) do
		if type(entry) == "table" and (tonumber(entry.caught) or 0) > 0 then
			local fishDef = FishConfig.ById[fishId]
			if fishDef and fishDef.rarity == "Mythic" then
				return true
			end
		end
	end
	return false
end

local function hasAnyBoat(data: any): boolean
	if type(data) ~= "table" or type(data.boats) ~= "table" then
		return false
	end
	for _, owned in pairs(data.boats) do
		if owned == true then
			return true
		end
	end
	return false
end

-- Pure testable evaluator (shared by TitleService & BagController!)
local function isUnlocked(titleId: string, data: any): boolean
	if titleId == "NoviceAngler" then
		return true
	end
	if type(data) ~= "table" then
		return false
	end
	local catches = tonumber(data.stats and data.stats.totalCatches) or 0
	local earned = tonumber(data.stats and data.stats.totalEarned) or 0
	local level = tonumber(data.level) or 1
	local idxCount = countIndex(data)
	local rods = if type(data.rods) == "table" then data.rods else {}

	if titleId == "PierFisher" then
		return catches >= 15
	elseif titleId == "ReefHunter" then
		return idxCount >= 8
	elseif titleId == "ProFisher" then
		return catches >= 50 or level >= 5
	elseif titleId == "HarborCaptain" then
		return hasAnyBoat(data)
	elseif titleId == "MarketMogul" then
		return earned >= 5000
	elseif titleId == "MasterCollector" then
		return idxCount >= 15
	elseif titleId == "OceanLegend" then
		return level >= 12 or rods.GoldenBrickRod == true or rods.PrismaticIndexRod == true
	elseif titleId == "MythicChampion" then
		return hasMythicDiscovery(data)
	end
	return false
end

local function getProgressText(titleId: string, data: any): string
	if isUnlocked(titleId, data) then
		return "Unlocked!"
	end
	local catches = tonumber(data and data.stats and data.stats.totalCatches) or 0
	local earned = tonumber(data and data.stats and data.stats.totalEarned) or 0
	local level = tonumber(data and data.level) or 1
	local idxCount = countIndex(data)

	if titleId == "PierFisher" then
		return string.format("Catch 15 fish (%d/15)", catches)
	elseif titleId == "ReefHunter" then
		return string.format("Discover 8 Fish Index (%d/8)", idxCount)
	elseif titleId == "ProFisher" then
		return string.format("50 fish (%d/50) or Lv.5 (Lv.%d)", catches, level)
	elseif titleId == "HarborCaptain" then
		return "Buy any Boat at the Harbor Shop"
	elseif titleId == "MarketMogul" then
		return string.format("Earn $5,000 ($%d/$5,000)", math.floor(earned))
	elseif titleId == "MasterCollector" then
		return string.format("Discover 15 Fish Index (%d/15)", idxCount)
	elseif titleId == "OceanLegend" then
		return string.format("Reach Lv.12 (Lv.%d) or own Golden/Prismatic Rod", level)
	elseif titleId == "MythicChampion" then
		return "Catch any Mythic fish!"
	end
	local def = ById[titleId]
	return if def then def.requirementText else "Locked"
end

return {
	List = List,
	ById = ById,
	isUnlocked = isUnlocked,
	getProgressText = getProgressText,
}
