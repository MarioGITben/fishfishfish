--!strict

-- Shared Rarity + Minimum Weight + Trophy Safety Catch Filter evaluator & sanitizer.
-- Used identically by FishingService, BucketService, IdleService, DataService, FishingController & BagController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared.Config.Rarity)
local FishConfig = require(Shared.Config.Fish)

export type CatchFilterConfig = {
	Common: boolean,
	Uncommon: boolean,
	Rare: boolean,
	Epic: boolean,
	Legendary: boolean,
	Mythic: boolean,
	minWeight: number,
	keepMutated: boolean,
	keepGiants: boolean,
	keepNewIndex: boolean,
	[string]: any,
}

export type EvalOptions = {
	isNewIndex: boolean?,
	activeBountyFishId: string?,
}

local CatchFilter = {}

CatchFilter.WEIGHT_PRESETS = { 0, 2, 5, 15, 30, 50, 100 }
CatchFilter.MAX_MIN_WEIGHT = 1000

function CatchFilter.createDefault(): CatchFilterConfig
	return {
		Common = true,
		Uncommon = true,
		Rare = true,
		Epic = true,
		Legendary = true,
		Mythic = true,
		minWeight = 0,
		keepMutated = true,
		keepGiants = true,
		keepNewIndex = true,
	}
end

function CatchFilter.sanitizeMinWeight(raw: any): number
	local n = tonumber(raw)
	if not n or n ~= n or n <= 0 then
		return 0
	end
	local clamped = math.clamp(n, 0, CatchFilter.MAX_MIN_WEIGHT)
	return math.floor(clamped * 10 + 0.5) / 10
end

function CatchFilter.normalize(raw: any): CatchFilterConfig
	local src = if type(raw) == "table" then raw else {}
	local out: any = {}
	local enabledTiers = 0
	for _, rId in ipairs(RarityConfig.Order) do
		local v = if src[rId] == nil then true else (src[rId] == true)
		out[rId] = v
		if v then
			enabledTiers += 1
		end
	end
	if enabledTiers == 0 then
		for _, rId in ipairs(RarityConfig.Order) do
			out[rId] = true
		end
	end
	out.minWeight = CatchFilter.sanitizeMinWeight(src.minWeight)
	out.keepMutated = if src.keepMutated == nil then true else (src.keepMutated == true)
	out.keepGiants = if src.keepGiants == nil then true else (src.keepGiants == true)
	out.keepNewIndex = if src.keepNewIndex == nil then true else (src.keepNewIndex == true)
	return out :: CatchFilterConfig
end

function CatchFilter.applyPreset(filter: CatchFilterConfig, presetId: string): boolean
	if presetId == "Reset" then
		for _, rId in ipairs(RarityConfig.Order) do
			filter[rId] = true
		end
		filter.minWeight = 0
		filter.keepMutated = true
		filter.keepGiants = true
		filter.keepNewIndex = true
		return true
	elseif presetId == "All" then
		for _, rId in ipairs(RarityConfig.Order) do
			filter[rId] = true
		end
		return true
	elseif presetId == "Rare+" then
		filter.Common = false
		filter.Uncommon = false
		filter.Rare = true
		filter.Epic = true
		filter.Legendary = true
		filter.Mythic = true
		return true
	elseif presetId == "Epic+" then
		filter.Common = false
		filter.Uncommon = false
		filter.Rare = false
		filter.Epic = true
		filter.Legendary = true
		filter.Mythic = true
		return true
	elseif presetId == "Leg+" then
		filter.Common = false
		filter.Uncommon = false
		filter.Rare = false
		filter.Epic = false
		filter.Legendary = true
		filter.Mythic = true
		return true
	end
	return false
end

local function hasAnyMutation(roll: any): boolean
	if type(roll) ~= "table" then
		return false
	end
	if type(roll.mutation) == "string" and roll.mutation ~= "" then
		return true
	end
	if type(roll.mutations) == "table" and #roll.mutations > 0 then
		return true
	end
	return false
end

-- Evaluates whether a rolled fish should be auto-skipped by the player's Catch Filter.
-- Always protects active Bounty target, and honors keepNewIndex / keepGiants / keepMutated safety toggles!
function CatchFilter.evaluateSkip(rawFilter: any, roll: any, opts: EvalOptions?): (boolean, ("Rarity" | "Weight")?)
	if type(rawFilter) ~= "table" or type(roll) ~= "table" then
		return false, nil
	end

	-- 1. Never auto-skip the player's active Rare Fish Bounty target!
	if opts and type(opts.activeBountyFishId) == "string" and opts.activeBountyFishId ~= "" and roll.fishId == opts.activeBountyFishId then
		return false, nil
	end

	-- 2. Safety Keep Protections (default ON)
	local keepNewIdx = (rawFilter.keepNewIndex ~= false)
	if keepNewIdx and opts and opts.isNewIndex == true then
		return false, nil
	end

	local keepGiants = (rawFilter.keepGiants ~= false)
	if keepGiants and type(roll.sizeTier) == "string" and roll.sizeTier ~= "" then
		return false, nil
	end

	local keepMut = (rawFilter.keepMutated ~= false)
	if keepMut and hasAnyMutation(roll) then
		return false, nil
	end

	-- 3. Rarity Tier Check
	local rarity = tostring(roll.rarity or "Common")
	if rawFilter[rarity] == false then
		return true, "Rarity"
	end

	-- 4. Minimum Weight (kg) Check
	local minW = CatchFilter.sanitizeMinWeight(rawFilter.minWeight)
	if minW > 0 then
		local w = tonumber(roll.weight) or 0
		if w < minW then
			return true, "Weight"
		end
	end

	return false, nil
end

function CatchFilter.countSkippedRarities(rawFilter: any): number
	if type(rawFilter) ~= "table" then
		return 0
	end
	local skipped = 0
	for _, rId in ipairs(RarityConfig.Order) do
		if rawFilter[rId] == false then
			skipped += 1
		end
	end
	return skipped
end

function CatchFilter.isActive(rawFilter: any): boolean
	if type(rawFilter) ~= "table" then
		return false
	end
	if CatchFilter.countSkippedRarities(rawFilter) > 0 then
		return true
	end
	return CatchFilter.sanitizeMinWeight(rawFilter.minWeight) > 0
end

local function formatWeightShort(kg: number): string
	if math.abs(kg - math.floor(kg + 0.5)) < 0.05 then
		return string.format("%dkg", math.floor(kg + 0.5))
	end
	return string.format("%.1fkg", kg)
end

-- Compact human-readable summary for HUD pills & badges (e.g., "All Kept", "Rare+ • >=15kg", "2 Tiers Skipped")
function CatchFilter.summarize(rawFilter: any): string
	if type(rawFilter) ~= "table" then
		return "All Kept"
	end
	local f = CatchFilter.normalize(rawFilter)
	local parts: { string } = {}

	local skipped = CatchFilter.countSkippedRarities(f)
	if skipped > 0 then
		if not f.Common and not f.Uncommon and not f.Rare and not f.Epic and f.Legendary and f.Mythic then
			table.insert(parts, "Leg+")
		elseif not f.Common and not f.Uncommon and not f.Rare and f.Epic and f.Legendary and f.Mythic then
			table.insert(parts, "Epic+")
		elseif not f.Common and not f.Uncommon and f.Rare and f.Epic and f.Legendary and f.Mythic then
			table.insert(parts, "Rare+")
		else
			table.insert(parts, string.format("%d Tier%s Off", skipped, if skipped == 1 then "" else "s"))
		end
	end

	if f.minWeight > 0 then
		table.insert(parts, ">=" .. formatWeightShort(f.minWeight))
	end

	if #parts == 0 then
		return "All Kept"
	end
	return table.concat(parts, " • ")
end

-- Returns the highest normal (non-giant) fish weight in a zone so the UI can warn against overly strict minWeight!
function CatchFilter.getZoneMaxNormalWeight(zoneId: string): number
	local maxW = 0
	for _, fish in ipairs(FishConfig.List) do
		if zoneId == "All" or fish.zone == zoneId or (zoneId == "MythicZone" and fish.rarity == "Mythic") then
			local hi = if type(fish.weightRange) == "table" then (tonumber(fish.weightRange[2]) or 0) else 0
			if hi > maxW then
				maxW = hi
			end
		end
	end
	return if maxW > 0 then maxW else 30
end

return CatchFilter
