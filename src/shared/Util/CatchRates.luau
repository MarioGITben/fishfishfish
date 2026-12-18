--!strict

-- Shared Pure Catch-Rate Calculator (mirrors RollService.luau 1:1):
-- Used by IndexController (live % chances for each clicked fish) and verified by HarborTests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local RodsConfig = require(Shared.Config.Rods)
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local MutationsConfig = require(Shared.Config.Mutations)
local SizeTiers = require(Shared.Config.SizeTiers)

local CatchRates = {}

local function getZoneBucket(zoneId: string, rarityId: string): { FishConfig.FishInfo }?
	if zoneId == "MythicZone" then
		local cb = FishConfig.ByZoneAndRarity.CoralBay
		return if cb then cb[rarityId] else nil
	elseif zoneId == "DeepOcean" then
		local deep = FishConfig.ByZoneAndRarity.DeepOcean
		if deep and deep[rarityId] and #deep[rarityId] > 0 then
			return deep[rarityId]
		end
		local sd = FishConfig.ByZoneAndRarity.ShallowDock
		return if sd then sd[rarityId] else nil
	end
	local zb = FishConfig.ByZoneAndRarity[zoneId] or FishConfig.ByZoneAndRarity.ShallowDock
	return if zb then zb[rarityId] else nil
end

function CatchRates.getMythicChance(zoneId: string, luck: number): number
	if zoneId == "ShallowDock" then
		return 0
	end
	local rates = ZonesConfig.MythicRates
	local maxCap = DailyRewardsConfig.MaxPotionLuckCap or RodsConfig.MaxLuckCap
	local clampedLuck = math.clamp(luck, 1.0, maxCap)
	if zoneId == "MythicZone" then
		local base = rates.MythicZoneBaseChance or (1 / 100000)
		local maxC = rates.MythicZoneMaxChance or 0.08
		return math.clamp(base * clampedLuck, base, maxC)
	elseif zoneId == "MessinaStraits" then
		local base = rates.MessinaBaseChance or (1 / 250000)
		local maxC = rates.MessinaMaxChance or 0.06
		return math.clamp(base * clampedLuck, base, maxC)
	elseif zoneId == "DeepOcean" then
		local base = rates.DeepOceanMythicChance or (1 / 500000)
		local maxC = rates.DeepOceanMaxChance or 0.04
		return math.clamp(base * clampedLuck, base, maxC)
	end
	local modSpec = IslandRegistry.ById[zoneId]
	if modSpec and modSpec.fishing and modSpec.fishing.mythicBaseChance then
		local base = modSpec.fishing.mythicBaseChance
		local maxC = modSpec.fishing.mythicMaxChance or 0.05
		return math.clamp(base * clampedLuck, base, maxC)
	end
	local base = rates.OutsideMythicZoneChance or (1 / 1000000)
	local maxC = rates.OutsideMaxChance or 0.03
	return math.clamp(base * clampedLuck, base, maxC)
end

-- Resolves the canonical home fishing zone for an Index tab / fish
function CatchRates.resolveZoneForFish(fish: FishConfig.FishInfo, tabZoneId: string?): (string, boolean)
	local isNightOnly = (fish :: any).nightOnly == true
	if tabZoneId == "NightTide" or isNightOnly then
		-- Night Tide fish can be caught during Night Tide in ShallowDock/CoralBay; use the fish's own zone (or ShallowDock)
		local z = if fish.zone == "CoralBay" then "CoralBay" else "ShallowDock"
		return z, true
	end
	if tabZoneId == "MythicZone" or fish.zone == "MythicZone" then
		return "MythicZone", false
	end
	if tabZoneId == "DeepOcean" or fish.zone == "DeepOcean" then
		return "DeepOcean", false
	end
	if tabZoneId == "MessinaStraits" or fish.zone == "MessinaStraits" then
		return "MessinaStraits", false
	end
	if tabZoneId and IslandRegistry.ById[tabZoneId] and IslandRegistry.ById[tabZoneId].isFishableZone then
		return tabZoneId, false
	end
	if IslandRegistry.ById[fish.zone] and IslandRegistry.ById[fish.zone].isFishableZone then
		return fish.zone, false
	end
	if fish.zone == "CoralBay" then
		return "CoralBay", false
	end
	return "ShallowDock", false
end

-- Exact probability (0..1) of catching `fishId` on a single cast in `zoneId` with `luck` and `isNight`
function CatchRates.getFishChance(fishId: string, zoneId: string, luck: number, isNight: boolean?): number
	local fish = FishConfig.ById[fishId]
	if not fish then
		return 0
	end

	local night = isNight == true
	if (fish :: any).nightOnly == true and not night then
		return 0
	end

	local maxCap = DailyRewardsConfig.MaxPotionLuckCap or RodsConfig.MaxLuckCap
	local clampedLuck = math.clamp(luck, 1.0, maxCap)
	local isMythicZone = (zoneId == "MythicZone")
	local isDeepOcean = (zoneId == "DeepOcean")
	local isMessina = (zoneId == "MessinaStraits")

	local mythicBucket = getZoneBucket(zoneId, "Mythic")
	local canRollMythic = isMythicZone or (mythicBucket ~= nil and #mythicBucket > 0)
	local mythicProb = if canRollMythic then CatchRates.getMythicChance(zoneId, clampedLuck) else 0

	if fish.rarity == "Mythic" then
		if not canRollMythic then
			return 0
		end
		if isMythicZone then
			local rates = ZonesConfig.MythicRates
			local otherCount = 0
			for _, f in ipairs(FishConfig.List) do
				if f.rarity == "Mythic" and f.id ~= rates.MythicZoneFeaturedFishId then
					otherCount += 1
				end
			end
			if fish.id == rates.MythicZoneFeaturedFishId then
				return mythicProb * (if otherCount == 0 then 1.0 else rates.MythicZoneFeaturedWeight)
			else
				if otherCount == 0 then
					return 0
				end
				return mythicProb * (1.0 - rates.MythicZoneFeaturedWeight) / otherCount
			end
		else
			local rawPool = mythicBucket or {}
			local poolCount = 0
			local inPool = false
			for _, f in ipairs(rawPool) do
				if not (f :: any).nightOnly or night then
					poolCount += 1
					if f.id == fish.id then
						inPool = true
					end
				end
			end
			if night then
				for _, f in ipairs(FishConfig.List) do
					if (f :: any).nightOnly and f.rarity == "Mythic" then
						poolCount += 1
						if f.id == fish.id then
							inPool = true
						end
					end
				end
			end
			if not inPool or poolCount <= 0 then
				return 0
			end
			return mythicProb / poolCount
		end
	end

	-- Non-Mythic rarity share
	local luckSlope = RarityConfig.LuckSlope or 0.30
	local modSpec = IslandRegistry.ById[zoneId]
	local modLegMult = if modSpec and modSpec.fishing and modSpec.fishing.legendaryWeightMult then modSpec.fishing.legendaryWeightMult else 1.0
	local legMult = if isDeepOcean then ZonesConfig.DeepOcean.LegendaryWeightMult elseif isMessina then (ZonesConfig.MessinaStraits.LegendaryWeightMult or 2.0) else modLegMult
	local totalWeight = 0
	local targetTierWeight = 0
	for _, rarityId in ipairs(RarityConfig.Order) do
		if rarityId == "Mythic" then
			continue
		end
		local bucket = getZoneBucket(zoneId, rarityId)
		if bucket and #bucket > 0 then
			local tier = RarityConfig.Tiers[rarityId]
			local w = tier.weight * (1 + (clampedLuck - 1) * tier.tierIndex * luckSlope)
			if rarityId == "Legendary" and legMult > 1 then
				w *= legMult
			end
			totalWeight += w
			if rarityId == fish.rarity then
				targetTierWeight = w
			end
		end
	end
	if totalWeight <= 0 or targetTierWeight <= 0 then
		return 0
	end

	local rarityProb = (1.0 - mythicProb) * (targetTierWeight / totalWeight)

	-- Species share inside that rarity pool (matching RollService.rollCatch)
	local rawPool = getZoneBucket(zoneId, fish.rarity) or {}
	local poolCount = 0
	local inPool = false
	for _, f in ipairs(rawPool) do
		if not (f :: any).nightOnly or night then
			poolCount += 1
			if f.id == fish.id then
				inPool = true
			end
		end
	end
	if night then
		for _, f in ipairs(FishConfig.List) do
			if (f :: any).nightOnly and f.rarity == fish.rarity then
				poolCount += 1
				if f.id == fish.id then
					inPool = true
				end
			end
		end
	end
	if not inPool or poolCount <= 0 then
		return 0
	end

	return rarityProb / poolCount
end

local function formatCommaInt(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

local function formatCompactCount(denom: number): string
	if denom >= 1e9 then
		local v = denom / 1e9
		return (if v >= 10 then string.format("%.1fB", v) else string.format("%.2fB", v)):gsub("%.0+B$", "B")
	elseif denom >= 1e6 then
		local v = denom / 1e6
		return (if v >= 10 then string.format("%.1fM", v) else string.format("%.2fM", v)):gsub("%.0+M$", "M")
	elseif denom >= 1e3 then
		local v = denom / 1e3
		return (if v >= 10 then string.format("%.1fK", v) else string.format("%.2fK", v)):gsub("%.0+K$", "K")
	end
	return tostring(denom)
end

-- Trending Roblox RNG "1 in X" odds formatter (zero drop-rate changes)
function CatchRates.formatOdds(prob: number, compact: boolean?): string
	if type(prob) ~= "number" or prob <= 0 then
		return "—"
	end
	local denom = math.max(1, math.floor(1 / prob + 0.5))
	if denom >= 1e6 then
		return "1 in " .. formatCompactCount(denom)
	elseif denom >= 1e3 then
		if compact then
			return "1 in " .. formatCompactCount(denom)
		else
			return "1 in " .. formatCommaInt(denom)
		end
	end
	return "1 in " .. tostring(denom)
end

-- Prestige color tiers for "1 in X" odds:
-- < 1K: Cream/Gold | 1K+: Glowing Cyan | 100K+: Vibrant Magenta | 1M+: Rainbow Shimmer
function CatchRates.getOddsTierColor(prob: number): (Color3, boolean)
	if type(prob) ~= "number" or prob <= 0 then
		return Color3.fromRGB(190, 202, 218), false
	end
	local denom = 1 / prob
	if denom >= 1e6 then
		return Color3.new(1, 1, 1), true
	elseif denom >= 1e5 then
		return Color3.fromRGB(255, 108, 240), false
	elseif denom >= 1e3 then
		return Color3.fromRGB(72, 234, 255), false
	end
	return Color3.fromRGB(255, 224, 130), false
end

-- Combined single-cast catch probability when Species × Mutation × Giant Size Tier stack!
function CatchRates.getCombinedCatchChance(
	fishId: string,
	zoneId: string,
	luck: number,
	isNight: boolean?,
	mutationId: string?,
	sizeTierId: string?,
	giantChanceMult: number?
): number
	local baseProb = CatchRates.getFishChance(fishId, zoneId, luck, isNight)
	if baseProb <= 0 then
		local fish = FishConfig.ById[fishId]
		if fish then
			local homeZone, homeNight = CatchRates.resolveZoneForFish(fish, fish.zone)
			baseProb = CatchRates.getFishChance(fishId, homeZone, luck, homeNight)
		end
	end
	if baseProb <= 0 then
		return 0
	end

	local prob = baseProb
	if type(mutationId) == "string" and mutationId ~= "" then
		local mut = MutationsConfig.ById[mutationId]
		if mut and mut.chance > 0 then
			prob *= mut.chance
		end
	end

	if type(sizeTierId) == "string" and sizeTierId ~= "" then
		local st = SizeTiers.ById[sizeTierId]
		if st then
			local stChance = SizeTiers.getChance(st.rarity, luck, giantChanceMult)
			if stChance > 0 then
				prob *= stChance
			end
		end
	end

	return prob
end

function CatchRates.formatPercent(prob: number): string
	local pct = math.max(0, prob) * 100
	if pct <= 0 then
		return "0%"
	elseif pct >= 10 then
		return string.format("%.1f%%", pct)
	elseif pct >= 1 then
		return string.format("%.2f%%", pct)
	elseif pct >= 0.01 then
		return string.format("%.2f%%", pct)
	elseif pct >= 0.0005 then
		return string.format("%.3f%%", pct)
	else
		return string.format("%.4f%%", pct)
	end
end

return CatchRates
