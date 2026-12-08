--!strict

-- Shared Rarity Tier + Minimum Weight + Optional Trophy Safety Catch Filter evaluator & sanitizer.
-- Strictly applies ONLY to Player Character Auto-Fishing (FishingService), never to manual casts or Auto-Rods!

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
	keepBounty: boolean,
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
		-- Strict tier skip by default: opt-in overrides only bypass unchecked tiers when explicitly enabled!
		keepMutated = false,
		keepGiants = false,
		keepNewIndex = false,
		keepBounty = false,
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
	out.keepMutated = (src.keepMutated == true)
	out.keepGiants = (src.keepGiants == true)
	out.keepNewIndex = (src.keepNewIndex == true)
	out.keepBounty = (src.keepBounty == true)
	return out :: CatchFilterConfig
end

function CatchFilter.applyPreset(filter: CatchFilterConfig, presetId: string): boolean
	if presetId == "Reset" then
		for _, rId in ipairs(RarityConfig.Order) do
			filter[rId] = true
		end
		filter.minWeight = 0
		filter.keepMutated = false
		filter.keepGiants = false
		filter.keepNewIndex = false
		filter.keepBounty = false
		return true
	elseif presetId == "All" then
		for _, rId in ipairs(RarityConfig.Order) do
			filter[rId] = true
		end
		return true
	elseif presetId == "Uncommon+" then
		filter.Common = false
		filter.Uncommon = true
		filter.Rare = true
		filter.Epic = true
		filter.Legendary = true
		filter.Mythic = true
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
	elseif presetId == "Mythic" then
		filter.Common = false
		filter.Uncommon = false
		filter.Rare = false
		filter.Epic = false
		filter.Legendary = false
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

-- Evaluates whether a rolled fish should be auto-skipped by the player's Auto-Fishing Catch Filter.
-- Strictly enforces checked/unchecked rarity tiers by default; only bypasses unchecked tiers for active Bounty
-- or explicitly enabled safety toggles (keepNewIndex / keepGiants / keepMutated == true)!
function CatchFilter.evaluateSkip(rawFilter: any, roll: any, opts: EvalOptions?): (boolean, ("Rarity" | "Weight")?)
	if type(rawFilter) ~= "table" or type(roll) ~= "table" then
		return false, nil
	end
	local f = CatchFilter.normalize(rawFilter)

	-- 1. Opt-in Safety Keep Protections (strict tier skip by default; must be explicitly toggled ON!)
	if f.keepBounty == true and opts and type(opts.activeBountyFishId) == "string" and opts.activeBountyFishId ~= "" and roll.fishId == opts.activeBountyFishId then
		return false, nil
	end

	if f.keepNewIndex == true and opts and opts.isNewIndex == true then
		return false, nil
	end

	if f.keepGiants == true and type(roll.sizeTier) == "string" and roll.sizeTier ~= "" then
		return false, nil
	end

	if f.keepMutated == true and hasAnyMutation(roll) then
		return false, nil
	end

	-- 2. Strict Canonical Rarity Tier Check (prefers FishConfig canonical species rarity so fallback rolls can never bypass!)
	local fishDef = if type(roll.fishId) == "string" then FishConfig.ById[roll.fishId] else nil
	local rawRarity = if fishDef and RarityConfig.Tiers[fishDef.rarity]
		then fishDef.rarity
		elseif type(roll.rarity) == "string" and RarityConfig.Tiers[roll.rarity] then roll.rarity
		else "Common"
	if f[rawRarity] == false then
		return true, "Rarity"
	end

	-- 4. Minimum Weight (kg) Check
	local minW = f.minWeight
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
		if not f.Common and not f.Uncommon and not f.Rare and not f.Epic and not f.Legendary and f.Mythic then
			table.insert(parts, "Mythic")
		elseif not f.Common and not f.Uncommon and not f.Rare and not f.Epic and f.Legendary and f.Mythic then
			table.insert(parts, "Leg+")
		elseif not f.Common and not f.Uncommon and not f.Rare and f.Epic and f.Legendary and f.Mythic then
			table.insert(parts, "Epic+")
		elseif not f.Common and not f.Uncommon and f.Rare and f.Epic and f.Legendary and f.Mythic then
			table.insert(parts, "Rare+")
		elseif not f.Common and f.Uncommon and f.Rare and f.Epic and f.Legendary and f.Mythic then
			table.insert(parts, "Unc+")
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
