--!strict

-- Shared Pure Catch-Rate Calculator (mirrors RollService.luau 1:1):
-- Used by IndexController (live % chances for each clicked fish) and verified by HarborTests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local RodsConfig = require(Shared.Config.Rods)
local ZonesConfig = require(Shared.Config.Zones)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)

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
	local rates = ZonesConfig.MythicRates
	if zoneId == "MythicZone" then
		local maxCap = DailyRewardsConfig.MaxPotionLuckCap or RodsConfig.MaxLuckCap
		local clampedLuck = math.clamp(luck, 1.0, maxCap)
		local boosted = rates.MythicZoneBaseChance * (1 + (clampedLuck - 1) * rates.MythicZoneLuckSlope)
		return math.clamp(boosted, rates.MythicZoneBaseChance, rates.MythicZoneMaxChance)
	elseif zoneId == "MessinaStraits" then
		local maxCap = DailyRewardsConfig.MaxPotionLuckCap or RodsConfig.MaxLuckCap
		local clampedLuck = math.clamp(luck, 1.0, maxCap)
		local base = rates.MessinaBaseChance or 0.015
		local maxC = rates.MessinaMaxChance or 0.045
		local slope = rates.MessinaLuckSlope or 0.95
		return math.clamp(base * (1 + (clampedLuck - 1) * slope), base, maxC)
	elseif zoneId == "DeepOcean" then
		return rates.DeepOceanMythicChance or 0.0005
	elseif zoneId == "ShallowDock" then
		return 0
	end
	return rates.OutsideMythicZoneChance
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
	local legMult = if isDeepOcean then ZonesConfig.DeepOcean.LegendaryWeightMult elseif isMessina then (ZonesConfig.MessinaStraits.LegendaryWeightMult or 2.0) else 1.0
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
