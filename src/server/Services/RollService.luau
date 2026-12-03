--!strict

-- Pure, server-authoritative roll logic (testable in isolation without Players/Remotes).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local WeightedRandom = require(Shared.Util.WeightedRandom)

export type RollOptions = {
	commonOnly: boolean?,
	eventActive: boolean?,
	guaranteedFirstCatch: boolean?,
}

export type RollResult = {
	fishId: string,
	displayName: string,
	zone: string,
	rarity: string,
	mutation: string?,
	weight: number,
	value: number,
}

local RollService = {}

function RollService.computeValue(baseValue: number, weight: number, weightRange: { number }, mutationId: string?): number
	local minW = weightRange[1]
	local maxW = weightRange[2]
	local span = math.max(0.0001, maxW - minW)
	local t = math.clamp((weight - minW) / span, 0, 1)
	local sizeMultiplier = 0.8 + 0.4 * t -- ±20% based on fish size

	local mutationMultiplier = 1
	if mutationId then
		local m = MutationsConfig.ById[mutationId]
		if m then
			mutationMultiplier = m.multiplier
		end
	end

	return math.max(1, math.floor(baseValue * sizeMultiplier * mutationMultiplier + 0.5))
end

function RollService.rollMutation(rng: Random, eventActive: boolean?): string?
	for _, mutation in ipairs(MutationsConfig.List) do
		if not mutation.eventOnly or eventActive then
			if rng:NextNumber() < mutation.chance then
				return mutation.id
			end
		end
	end
	return nil
end

function RollService.rollRarity(zoneId: string, luck: number, rng: Random): string
	local clampedLuck = math.clamp(luck, 1.0, RodsConfig.MaxLuckCap)
	local zoneBuckets = FishConfig.ByZoneAndRarity[zoneId] or FishConfig.ByZoneAndRarity.ShallowDock

	local entries = {}
	for _, rarityId in ipairs(RarityConfig.Order) do
		local bucket = zoneBuckets[rarityId]
		if bucket and #bucket > 0 then
			local tier = RarityConfig.Tiers[rarityId]
			-- Luck gently shifts weight toward higher tiers without inverting tier rarity order
			local boostedWeight = tier.weight * (1 + (clampedLuck - 1) * tier.tierIndex * 0.45)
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
	local resolvedZone = if FishConfig.ByZoneAndRarity[zoneId] then zoneId else "ShallowDock"
	local zoneBuckets = FishConfig.ByZoneAndRarity[resolvedZone]

	local rarity: string
	if opts.commonOnly then
		rarity = "Common"
	elseif opts.guaranteedFirstCatch then
		-- First catch is always a bright Common/Uncommon starter fish so the celebration hits fast
		rarity = if rng:NextNumber() < 0.35 then "Uncommon" else "Common"
	else
		rarity = RollService.rollRarity(resolvedZone, luck, rng)
	end

	local pool = zoneBuckets[rarity] or zoneBuckets.Common
	local fish = WeightedRandom.uniform(pool, rng)

	-- Nets give common fish only; rods & auto rods can roll mutations (and even nets can roll weight)
	local mutation: string? = nil
	if not opts.commonOnly then
		mutation = RollService.rollMutation(rng, opts.eventActive)
	end

	local rawWeight = rng:NextNumber(fish.weightRange[1], fish.weightRange[2])
	local weight = math.floor(rawWeight * 10 + 0.5) / 10
	local value = RollService.computeValue(fish.baseValue, weight, fish.weightRange, mutation)

	return {
		fishId = fish.id,
		displayName = fish.displayName,
		zone = resolvedZone,
		rarity = rarity,
		mutation = mutation,
		weight = weight,
		value = value,
	}
end

return RollService
