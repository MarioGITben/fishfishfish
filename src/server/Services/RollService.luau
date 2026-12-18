--!strict

-- Pure, server-authoritative roll logic (testable in isolation without Players/Remotes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local RetentionConfig = require(Shared.Config.Retention)
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local WeightedRandom = require(Shared.Util.WeightedRandom)
local SizeTiers = require(Shared.Config.SizeTiers)

export type RollOptions = {
	commonOnly: boolean?,
	forcedRarity: string?,
	eventActive: boolean?,
	guaranteedFirstCatch: boolean?,
	isNight: boolean?,
	mutationChanceMultiplier: number?,
	rareBoost: number?, -- Optional bad-luck protection multiplier applied to Rare/Epic weights
	legendaryBoost: number?, -- Optional extra multiplier applied to Legendary weight (e.g. Deep-Sea Hotspots!)
	maxTierIndex: number?, -- Optional rarity tierIndex cap (3 = Epic max for AutoRod / offline idle so Legendary+ are Manual Rod only!)
	allowGiants: boolean?, -- Epic+ Giant size roll (Rod catches only; AutoRod/Net/Bucket leave this off)
	giantChanceMultiplier: number?, -- Optional Bait/Elixir multiplier on Giant size roll
	forceGiant: boolean?, -- Test hook: guarantees a giant on Epic+ catches
}

export type RollResult = {
	fishId: string,
	displayName: string,
	zone: string,
	rarity: string,
	mutation: string?,
	mutations: { string }?,
	weight: number,
	value: number,
	sizeTier: string?, -- Giant tier id ("Colossal" / "Titanic" / "Unbelievable") or nil for normal fish
}

local RollService = {}

local MAX_STACKED_MUTATIONS = 2

-- Sea-only mutation multiplier (with generous synergy bonus if legacy/special fish carry 2 mutations!)
function RollService.computeMutationMultiplier(mutations: { string }?): number
	if not mutations or #mutations == 0 then
		return 1
	end
	local product = 1
	local validCount = 0
	local count = math.min(#mutations, MAX_STACKED_MUTATIONS)
	for i = 1, count do
		local m = MutationsConfig.ById[mutations[i]]
		if m then
			product *= m.multiplier
			validCount += 1
		end
	end
	if validCount <= 0 then
		return 1
	end
	return math.min(250, product)
end

function RollService.computeValue(
	baseValue: number,
	weight: number,
	weightRange: { number },
	mutationOrList: (string | { string })?
): number
	local minW = weightRange[1]
	local maxW = weightRange[2]
	local span = math.max(0.0001, maxW - minW)
	local t = math.clamp((weight - minW) / span, 0, 1)
	local sizeMultiplier = 0.85 + 0.60 * t -- 0.85x to 1.45x (avg 1.15x) so weight matters without inflating cash!
	local sizeRatio = weight / math.max(0.0001, maxW)
	if sizeRatio > 1 then
		-- Giants: superlinear trophy payout (continuous at the max: 1.45 * 1 ^ x = 1.45)
		sizeMultiplier = 1.45 * sizeRatio ^ SizeTiers.ValueExponent
	end

	local mutationMultiplier = 1
	if type(mutationOrList) == "string" then
		local m = MutationsConfig.ById[mutationOrList]
		if m then
			mutationMultiplier = m.multiplier
		end
	elseif type(mutationOrList) == "table" then
		mutationMultiplier = RollService.computeMutationMultiplier(mutationOrList)
	end

	return math.max(1, math.floor(baseValue * sizeMultiplier * mutationMultiplier + 0.5))
end

-- Pure testable Pearl drop roll (guarantees 1 Pearl on a player's very first Rare+ catch!)
function RollService.rollPearlDrop(rarity: string, extraChance: number, isFirstRare: boolean, rng: Random): number
	local baseChance = RetentionConfig.Pearls.dropChanceByRarity[rarity] or 0
	if baseChance <= 0 then
		return 0
	end
	if isFirstRare then
		return math.max(1, RetentionConfig.Pearls.dropAmountByRarity[rarity] or 1)
	end
	local totalChance = math.clamp(baseChance + math.max(0, extraChance), 0, 1)
	if rng:NextNumber() < totalChance then
		return RetentionConfig.Pearls.dropAmountByRarity[rarity] or 1
	end
	return 0
end

-- Normal weighted non-event mutation roll (used by both Fishing and Fish Fusion)
function RollService.pickWeightedNonEventMutation(rng: Random, excludeId: string?): string?
	local entries = {}
	for _, mut in ipairs(MutationsConfig.List) do
		if not mut.eventOnly and mut.id ~= excludeId then
			table.insert(entries, { item = mut.id, weight = mut.chance })
		end
	end
	if #entries == 0 then
		return nil
	end
	return WeightedRandom.pick(entries, rng)
end

function RollService.rollMutation(rng: Random, eventActive: boolean?, chanceMultiplier: number?): string?
	local mult = math.max(0.1, chanceMultiplier or 1.0)
	for _, mutation in ipairs(MutationsConfig.List) do
		if not mutation.eventOnly or eventActive then
			if rng:NextNumber() < (mutation.chance * mult) then
				return mutation.id
			end
		end
	end
	return nil
end

-- Resolves the species bucket for a given zone & rarity:
-- • MythicZone borrows CoralBay buckets for Common..Legendary
-- • DeepOcean uses DeepOcean Legendary/Mythic + ShallowDock Common..Epic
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

-- Exact Mythic drop probability:
-- • ShallowDock: 0% (Legendary & Mythic are strictly offshore!)
-- • DeepOcean (Open Sea): 0.05% (1 in 2,000)
-- • CoralBay: 0.05% (1 in 2,000)
-- • MythicZone: boosted 2.5% base scaling cleanly up to 6.5% with Rod luck!
function RollService.getMythicChance(zoneId: string, luck: number): number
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

function RollService.rollRarity(
	zoneId: string,
	luck: number,
	rng: Random,
	rareBoost: number?,
	maxTierIndex: number?,
	legendaryBoost: number?
): string
	local maxCap = DailyRewardsConfig.MaxPotionLuckCap or RodsConfig.MaxLuckCap
	local clampedLuck = math.clamp(luck, 1.0, maxCap)
	local isMythicZone = (zoneId == "MythicZone")
	local isDeepOcean = (zoneId == "DeepOcean")
	local isMessina = (zoneId == "MessinaStraits")
	local capTier = maxTierIndex or 99

	local mythicBucket = getZoneBucket(zoneId, "Mythic")
	local canRollMythic = (capTier >= 5) and (isMythicZone or (mythicBucket ~= nil and #mythicBucket > 0))
	if canRollMythic then
		local mythicProb = RollService.getMythicChance(zoneId, clampedLuck)
		if mythicProb > 0 and rng:NextNumber() < mythicProb then
			return "Mythic"
		end
	end

	local luckSlope = RarityConfig.LuckSlope or 0.30
	local boost = if rareBoost and rareBoost > 1 then rareBoost else 1
	local modSpec = IslandRegistry.ById[zoneId]
	local modLegMult = if modSpec and modSpec.fishing and modSpec.fishing.legendaryWeightMult then modSpec.fishing.legendaryWeightMult else 1.0
	local legMult = (if isDeepOcean then ZonesConfig.DeepOcean.LegendaryWeightMult elseif isMessina then (ZonesConfig.MessinaStraits.LegendaryWeightMult or 2.0) else modLegMult)
		* (if legendaryBoost and legendaryBoost > 1 then legendaryBoost else 1.0)

	local entries = {}
	for _, rarityId in ipairs(RarityConfig.Order) do
		if rarityId == "Mythic" then
			continue
		end
		local tier = RarityConfig.Tiers[rarityId]
		if tier.tierIndex > capTier then
			continue
		end
		local bucket = getZoneBucket(zoneId, rarityId)
		if bucket and #bucket > 0 then
			-- Luck gently shifts weight toward higher tiers without inverting tier rarity order
			local boostedWeight = tier.weight * (1 + (clampedLuck - 1) * tier.tierIndex * luckSlope)
			if (rarityId == "Rare" or rarityId == "Epic") and boost > 1 then
				boostedWeight *= boost
			elseif rarityId == "Legendary" and legMult > 1 then
				boostedWeight *= legMult
			end
			table.insert(entries, {
				item = rarityId,
				weight = boostedWeight,
			})
		end
	end

	return WeightedRandom.pick(entries, rng)
end

function RollService.rollCatch(zoneId: string, luck: number, rng: Random, options: RollOptions?): RollResult
	local opts = options or {}
	local isMythicZone = (zoneId == "MythicZone")
	local isDeepOcean = (zoneId == "DeepOcean")
	local resolvedZone = if isMythicZone or isDeepOcean or FishConfig.ByZoneAndRarity[zoneId] then zoneId else "ShallowDock"

	local rarity: string
	if type(opts.forcedRarity) == "string" and RarityConfig.Tiers[opts.forcedRarity] then
		rarity = opts.forcedRarity
	elseif opts.commonOnly then
		rarity = "Common"
	elseif opts.guaranteedFirstCatch then
		-- First catch is always a bright Common/Uncommon starter fish so the celebration hits fast
		rarity = if rng:NextNumber() < 0.35 then "Uncommon" else "Common"
	else
		rarity = RollService.rollRarity(resolvedZone, luck, rng, opts.rareBoost, opts.maxTierIndex, opts.legendaryBoost)
	end

	local fish: FishConfig.FishInfo
	if isMythicZone and rarity == "Mythic" then
		-- Inside MythicZone, rolling Mythic features Poseidon's Trident Fish (60%) while keeping all Mythics catchable (40% split)!
		local rates = ZonesConfig.MythicRates
		local featured = FishConfig.ById[rates.MythicZoneFeaturedFishId]
		local otherMythics: { FishConfig.FishInfo } = {}
		for _, f in ipairs(FishConfig.List) do
			if f.rarity == "Mythic" and f.id ~= rates.MythicZoneFeaturedFishId then
				table.insert(otherMythics, f)
			end
		end
		if featured and (#otherMythics == 0 or rng:NextNumber() < rates.MythicZoneFeaturedWeight) then
			fish = featured
		else
			fish = WeightedRandom.uniform(otherMythics, rng)
		end
	else
		local pool = {}
		local rawPool = getZoneBucket(resolvedZone, rarity) or getZoneBucket(resolvedZone, "Common") or FishConfig.ByZoneAndRarity.ShallowDock.Common
		for _, f in ipairs(rawPool) do
			if not (f :: any).nightOnly or opts.isNight then
				table.insert(pool, f)
			end
		end
		-- Include universal Night Glow fish of matching rarity during Night Tide
		if opts.isNight then
			for _, f in ipairs(FishConfig.List) do
				if (f :: any).nightOnly and f.rarity == rarity then
					table.insert(pool, f)
				end
			end
		end
		if #pool == 0 then
			pool = rawPool
		end
		fish = WeightedRandom.uniform(pool, rng)
	end

	local mutation: string? = nil
	if not opts.commonOnly then
		mutation = RollService.rollMutation(rng, opts.eventActive, opts.mutationChanceMultiplier)
	end

	local weight: number
	local sizeTierId: string? = nil
	local giantWeight: number? = nil
	local giantTier: SizeTiers.SizeTier? = nil
	if (opts.allowGiants or opts.forceGiant) and not opts.commonOnly and not opts.guaranteedFirstCatch then
		giantWeight, giantTier = SizeTiers.tryRoll(fish, luck, rng, opts.forceGiant, opts.giantChanceMultiplier)
	end
	if giantWeight and giantTier then
		weight = giantWeight
		sizeTierId = giantTier.id
	else
		local rawWeight = rng:NextNumber(fish.weightRange[1], fish.weightRange[2])
		weight = math.floor(rawWeight * 10 + 0.5) / 10
	end
	local mutationsList = if mutation then { mutation } else nil
	local value = RollService.computeValue(fish.baseValue, weight, fish.weightRange, mutationsList)

	return {
		fishId = fish.id,
		displayName = fish.displayName,
		zone = resolvedZone,
		rarity = fish.rarity,
		mutation = mutation,
		mutations = mutationsList,
		weight = weight,
		value = value,
		sizeTier = sizeTierId,
	}
end

return RollService
