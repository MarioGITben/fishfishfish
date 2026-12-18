--!strict

-- Giant Fish size tiers (Epic / Legendary / Mythic only).
-- A "giant" is a catch whose weight is far ABOVE the species' normal weightRange max.
-- Giants are identified purely by weight (weight > species max), so no save-data schema change is needed:
-- normal rolls are always capped at weightRange[2].

local FishConfig = require(script.Parent.Fish)

export type SizeTier = {
	id: string,
	displayName: string,
	rarity: string,
	chance: number, -- per catch of that rarity (before luck)
	multMin: number, -- weight = species max * m, m in [multMin, multMax]
	multMax: number,
	color: Color3,
	extraTapsMult: number, -- boss-fight reel: more taps
	extraWindowSeconds: number, -- boss-fight reel: more time
	holdPenalty: number, -- extra line-snap tension on giants (overcome by upgrading Rod Level!)
	xpMultiplier: number, -- bonus XP multiplier for landing a giant catch
	aquariumBonusMult: number, -- extra Aquarium Market bonus for storing this giant
}

local Tiers: { [string]: SizeTier } = {
	Epic = {
		id = "Colossal",
		displayName = "Colossal",
		rarity = "Epic",
		chance = 1 / 250,
		multMin = 2,
		multMax = 3,
		color = Color3.fromRGB(196, 120, 255),
		extraTapsMult = 1.35,
		extraWindowSeconds = 0.6,
		holdPenalty = 0.08,
		xpMultiplier = 1.5,
		aquariumBonusMult = 1.25,
	},
	Legendary = {
		id = "Titanic",
		displayName = "Titanic",
		rarity = "Legendary",
		chance = 1 / 600,
		multMin = 5,
		multMax = 10,
		color = Color3.fromRGB(255, 196, 64),
		extraTapsMult = 1.55,
		extraWindowSeconds = 0.8,
		holdPenalty = 0.14,
		xpMultiplier = 2.0,
		aquariumBonusMult = 1.5,
	},
	Mythic = {
		id = "Unbelievable",
		displayName = "Unbelievable",
		rarity = "Mythic",
		chance = 1 / 1500,
		multMin = 15,
		multMax = 50,
		color = Color3.fromRGB(96, 240, 255),
		extraTapsMult = 1.80,
		extraWindowSeconds = 1.0,
		holdPenalty = 0.20,
		xpMultiplier = 3.0,
		aquariumBonusMult = 2.0,
	},
}

local Order = { "Colossal", "Titanic", "Unbelievable" }

local ById: { [string]: SizeTier } = {}
for _, tier in pairs(Tiers) do
	ById[tier.id] = tier
end

local SizeTiers = {
	-- Kill switch: false stops NEW giants from rolling (existing giants keep working).
	Enabled = true,
	Tiers = Tiers, -- keyed by species rarity
	ById = ById, -- keyed by tier id
	Order = Order,
	LuckSlope = 0.15, -- chance * (1 + (luck - 1) * LuckSlope); ~x1.42 at the 3.8 luck cap
	ValueExponent = 1.05, -- value size multiplier above max = 1.65 * (weight / max) ^ ValueExponent
	WeightTolerance = 0.05, -- weight must exceed species max by more than this to count as a giant
}

function SizeTiers.getChance(rarity: string, luck: number, chanceMult: number?): number
	local tier = Tiers[rarity]
	if not tier then
		return 0
	end
	local l = math.max(1, luck)
	local mult = math.max(0.1, tonumber(chanceMult) or 1.0)
	return math.clamp(tier.chance * (1 + (l - 1) * SizeTiers.LuckSlope) * mult, 0, 1)
end

-- Weight for a giant of this species: max * m, m skewed toward the low end of the tier (top end is much rarer).
function SizeTiers.rollWeight(fishInfo: FishConfig.FishInfo, rng: Random): (number, SizeTier?)
	local tier = Tiers[fishInfo.rarity]
	if not tier then
		return fishInfo.weightRange[2], nil
	end
	local u = rng:NextNumber()
	local m = tier.multMin + (tier.multMax - tier.multMin) * (u * u)
	local weight = math.floor(fishInfo.weightRange[2] * m * 10 + 0.5) / 10
	return weight, tier
end

-- Full giant roll for a catch of `fishInfo`. Returns (weight, tier) on a hit, or (nil, nil).
-- `force` guarantees a hit (test hook). Does not touch `rng` for non-Epic+ species.
function SizeTiers.tryRoll(fishInfo: FishConfig.FishInfo, luck: number, rng: Random, force: boolean?, chanceMult: number?): (number?, SizeTier?)
	if not SizeTiers.Enabled and not force then
		return nil, nil
	end
	local tier = Tiers[fishInfo.rarity]
	if not tier then
		return nil, nil
	end
	if force or rng:NextNumber() < SizeTiers.getChance(fishInfo.rarity, luck, chanceMult) then
		local weight, t = SizeTiers.rollWeight(fishInfo, rng)
		return weight, t
	end
	return nil, nil
end

-- Giant tier of an existing catch (nil for normal fish).
function SizeTiers.classify(fishId: string, weight: number?): SizeTier?
	local info = FishConfig.ById[fishId]
	if not info or type(weight) ~= "number" then
		return nil
	end
	local tier = Tiers[info.rarity]
	if tier and weight > info.weightRange[2] + SizeTiers.WeightTolerance then
		return tier
	end
	return nil
end

-- weight / species max (>= 1 for giants, nil for unknown species)
function SizeTiers.ratio(fishId: string, weight: number?): number?
	local info = FishConfig.ById[fishId]
	if not info or type(weight) ~= "number" then
		return nil
	end
	return weight / math.max(0.0001, info.weightRange[2])
end

-- Highest weight this species can ever legitimately have (used as a save-data sanity clamp).
function SizeTiers.getMaxPossibleWeight(fishId: string): number?
	local info = FishConfig.ById[fishId]
	if not info then
		return nil
	end
	local tier = Tiers[info.rarity]
	local mult = if tier then tier.multMax else 1
	return info.weightRange[2] * mult + 0.2
end

local VISUAL_K = { held = 0.6, aquarium = 0.5 }
local VISUAL_CAP = { held = 1.85, aquarium = 2.6 }

-- Visual scale multiplier for a giant, based on weight ratio. Always >= 1.
function SizeTiers.visualScale(ratio: number, context: "held" | "aquarium"): number
	if ratio <= 1 then
		return 1
	end
	return math.clamp(1 + VISUAL_K[context] * math.log(ratio), 1, VISUAL_CAP[context])
end

return SizeTiers
