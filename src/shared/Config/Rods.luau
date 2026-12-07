--!strict

local Progression = require(script.Parent.Progression)

export type RodInfo = {
	id: string,
	displayName: string,
	price: number,
	luck: number,
	biteMin: number,
	biteMax: number,
	color: Color3,
	accentColor: Color3,
	length: number,
	order: number,
	indexRewardOnly: boolean?,
	description: string,
}

-- 5 distinct rods (doc checklist: "5 rods and 2 nets with distinct looks")
local List: { RodInfo } = {
	{
		id = "StarterRod",
		displayName = "Wooden Pier Rod",
		price = 0,
		luck = 1.0,
		biteMin = 2.0,
		biteMax = 4.0,
		color = Color3.fromRGB(142, 102, 68),
		accentColor = Color3.fromRGB(204, 146, 72),
		length = 5.5,
		order = 1,
		description = "Handcrafted natural oak pier rod with brass fittings and seafoam wraps.",
	},
	{
		id = "TealSpinner",
		displayName = "Teal Spinner Rod",
		price = 300,
		luck = 1.25,
		biteMin = 1.7,
		biteMax = 3.4,
		color = Color3.fromRGB(46, 198, 226),
		accentColor = Color3.fromRGB(255, 255, 255),
		length = 6.2,
		order = 2,
		description = "Light plastic rod with a faster bite rate.",
	},
	{
		id = "CoralStriker",
		displayName = "Coral Striker Rod",
		price = 1800,
		luck = 1.55,
		biteMin = 1.5,
		biteMax = 3.0,
		color = Color3.fromRGB(255, 108, 166),
		accentColor = Color3.fromRGB(72, 232, 214),
		length = 6.8,
		order = 3,
		description = "Bright reef rod tuned for Rare and Epic fish.",
	},
	{
		id = "CaptainRod",
		displayName = "Harbor Captain Rod",
		price = 18000,
		luck = 1.95,
		biteMin = 1.2,
		biteMax = 2.5,
		color = Color3.fromRGB(44, 88, 178),
		accentColor = Color3.fromRGB(255, 206, 48),
		length = 7.4,
		order = 4,
		description = "Oversized navy-and-gold rod for big catches.",
	},
	{
		id = "GoldenBrickRod",
		displayName = "Golden Brick Rod",
		price = 120000,
		luck = 2.5,
		biteMin = 1.0,
		biteMax = 2.1,
		color = Color3.fromRGB(255, 196, 36),
		accentColor = Color3.fromRGB(255, 248, 174),
		length = 8.0,
		order = 5,
		description = "Legendary gleaming rod with maximum shop luck.",
	},
	{
		id = "PrismaticIndexRod",
		displayName = "Prismatic Index Rod",
		price = 0,
		luck = 2.85,
		biteMin = 0.85,
		biteMax = 1.85,
		color = Color3.fromRGB(122, 236, 255),
		accentColor = Color3.fromRGB(204, 152, 255),
		length = 8.4,
		order = 6,
		indexRewardOnly = true,
		description = "Refractive prismatic composite rod earned exclusively from the Fish Index!",
	},
}

local ById: { [string]: RodInfo } = {}
for _, rod in ipairs(List) do
	ById[rod.id] = rod
end

export type RodUpgradeTier = {
	level: number,
	label: string,
	luckBonus: number,
	biteSpeedMult: number, -- multiplier applied to bite delay (lower = faster!)
	mutationMultiplier: number,
	pearlChanceBonus: number,
	costMult: number,
	pearlCost: number,
}

-- Permanent Per-Rod Upgrade Curve (Lv.1 Base -> Lv.5 MAX), replacing consumable Bait!
local UpgradeTiers: { RodUpgradeTier } = {
	{ level = 1, label = "Base", luckBonus = 0.00, biteSpeedMult = 1.00, mutationMultiplier = 1.00, pearlChanceBonus = 0.00, costMult = 0, pearlCost = 0 },
	{ level = 2, label = "Tuned", luckBonus = 0.15, biteSpeedMult = 0.92, mutationMultiplier = 1.15, pearlChanceBonus = 0.02, costMult = 1.0, pearlCost = 0 },
	{ level = 3, label = "Reinforced", luckBonus = 0.35, biteSpeedMult = 0.84, mutationMultiplier = 1.35, pearlChanceBonus = 0.05, costMult = 2.2, pearlCost = 0 },
	{ level = 4, label = "Masterwork", luckBonus = 0.60, biteSpeedMult = 0.76, mutationMultiplier = 1.65, pearlChanceBonus = 0.09, costMult = 4.5, pearlCost = 1 },
	{ level = 5, label = "MAX", luckBonus = 0.95, biteSpeedMult = 0.68, mutationMultiplier = 2.05, pearlChanceBonus = 0.14, costMult = 8.5, pearlCost = 2 },
}

local MAX_UPGRADE_LEVEL = #UpgradeTiers

local function getRodStats(rodId: string, level: number?): {
	level: number,
	label: string,
	luck: number,
	luckBonus: number,
	biteMin: number,
	biteMax: number,
	biteSpeedMult: number,
	mutationMultiplier: number,
	pearlChanceBonus: number,
}
	local rod = ById[rodId] or List[1]
	local lvl = math.clamp(math.floor(tonumber(level) or 1), 1, MAX_UPGRADE_LEVEL)
	local tier = UpgradeTiers[lvl] or UpgradeTiers[1]
	return {
		level = lvl,
		label = tier.label,
		luck = rod.luck + tier.luckBonus,
		luckBonus = tier.luckBonus,
		biteMin = math.max(Progression.Wait.BiteDelayFloorMin, rod.biteMin * tier.biteSpeedMult * Progression.Wait.BiteDelayScale),
		biteMax = math.max(Progression.Wait.BiteDelayFloorMax, rod.biteMax * tier.biteSpeedMult * Progression.Wait.BiteDelayScale),
		biteSpeedMult = tier.biteSpeedMult,
		mutationMultiplier = tier.mutationMultiplier,
		pearlChanceBonus = tier.pearlChanceBonus,
	}
end

local function getUpgradeCost(rodId: string, currentLevel: number?): { coins: number, pearls: number, nextLevel: number, nextLabel: string, requiredLevel: number }?
	local rod = ById[rodId]
	if not rod then
		return nil
	end
	local lvl = math.clamp(math.floor(tonumber(currentLevel) or 1), 1, MAX_UPGRADE_LEVEL)
	if lvl >= MAX_UPGRADE_LEVEL then
		return nil
	end
	local nextTier = UpgradeTiers[lvl + 1]
	local baseCost = if rod.indexRewardOnly then 20000 else math.max(85, math.floor(rod.price * 0.35 + 0.5))
	local coins = math.max(50, math.floor((baseCost * nextTier.costMult) / 5 + 0.5) * 5)
	local pearls = 0
	if nextTier.pearlCost > 0 then
		-- StarterRod stays coin-only so new players can max it early; higher tiers use Pearls at Lv.4-5!
		if rod.order >= 3 then
			pearls = nextTier.pearlCost
		elseif rod.order == 2 and nextTier.level >= 5 then
			pearls = 1
		end
	end
	return {
		coins = coins,
		pearls = pearls,
		nextLevel = nextTier.level,
		nextLabel = nextTier.label,
		requiredLevel = Progression.getRequiredLevel("RodUpgrade", nextTier.level),
	}
end

local BASE_TAPS_BY_RARITY: { [string]: number } = {
	Common = 2,
	Uncommon = 3,
	Rare = 4,
	Epic = 7,
	Legendary = 10,
	Mythic = 14,
}

local BASE_WINDOW_BY_RARITY: { [string]: number } = {
	Common = 2.4,
	Uncommon = 2.9,
	Rare = 3.5,
	Epic = 4.2,
	Legendary = 5.0,
	Mythic = 6.5,
}

local BASE_HOLD_BY_RARITY: { [string]: number } = {
	Common = 1.00,
	Uncommon = 1.00,
	Rare = 0.88,
	Epic = 0.78,
	Legendary = 0.68,
	Mythic = 0.55,
}

-- Auto-Tap assist in manual mode is unlocked on high-tier rods (order >= 4: Harbor Captain Rod, Golden Brick Rod, Prismatic Index Rod).
-- Player Auto-Fishing (hands-free Cast + Reel with ALL fish tiers including Legendary & Mythic!) works on ALL 6 rods from Lv.1!
local BASE_AUTO_TAP_BY_ORDER: { [number]: number } = {
	[4] = 0.52, -- Harbor Captain Rod
	[5] = 0.44, -- Golden Brick Rod
	[6] = 0.38, -- Prismatic Index Rod
}

local BASE_AUTO_FISH_BY_ORDER: { [number]: number } = {
	[1] = 0.62, -- Wooden Pier Rod
	[2] = 0.56, -- Teal Spinner
	[3] = 0.50, -- Coral Striker
	[4] = 0.44, -- Harbor Captain Rod
	[5] = 0.38, -- Golden Brick Rod
	[6] = 0.32, -- Prismatic Index Rod
}

local function getAutoFishReelInterval(rodId: string?, rodLevel: number?): number
	local rod = if type(rodId) == "string" then (ById[rodId] or List[1]) else List[1]
	local lvl = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, MAX_UPGRADE_LEVEL)
	local base = BASE_AUTO_FISH_BY_ORDER[rod.order] or 0.62
	return math.max(0.26, math.floor((base * (1 - (lvl - 1) * 0.06)) * 100 + 0.5) / 100)
end

local function canUseAutoTap(rodId: string?): boolean
	if type(rodId) ~= "string" then
		return false
	end
	local rod = ById[rodId]
	return rod ~= nil and rod.order >= 4
end

local BASE_PULLBACK_BY_RARITY: { [string]: number } = {
	Common = 0.08,
	Uncommon = 0.13,
	Rare = 0.19,
	Epic = 0.27,
	Legendary = 0.35,
	Mythic = 0.43,
}

local MAX_FIGHT_SECONDS_BY_RARITY: { [string]: number } = {
	Common = 14.0,
	Uncommon = 15.0,
	Rare = 16.5,
	Epic = 18.0,
	Legendary = 20.0,
	Mythic = 24.0,
}

-- Unified Tug-of-War Reeling Resolver (merged timing + tapping -> 100% GUARANTEED catch at full bar!):
-- • Fish continuously pulls progress backward (`pullBackPerSec`) while every Tap / Auto-Tap surges progress forward (`tapGainPct`).
-- • Higher Rod Tier (1..6) & Rod Upgrade Level (1..5) boost forward tap surge AND calm fish pullback resistance!
-- • Filling the bar to 100% GUARANTEES the catch (holdChance = 1.0 — zero unfair RNG line snaps!).
local function getCatchChallenge(rarity: string, rodId: string, rodLevel: number?, isFirstCatch: boolean?, giantTier: { extraTapsMult: number, extraWindowSeconds: number, holdPenalty: number? }?): {
	tapsRequired: number,
	tapPower: number,
	effectiveTaps: number,
	windowSeconds: number,
	holdChance: number,
	holdChancePct: number,
	startProgress: number,
	pullBackPerSec: number,
	tapGainPct: number,
	maxFightSeconds: number,
	canAutoTap: boolean,
	autoTapInterval: number?,
}
	if isFirstCatch then
		return {
			tapsRequired = 1,
			tapPower = 1,
			effectiveTaps = 1,
			windowSeconds = 10.0,
			holdChance = 1.0,
			holdChancePct = 100,
			startProgress = 0.55,
			pullBackPerSec = 0.04,
			tapGainPct = 0.55,
			maxFightSeconds = 12.0,
			canAutoTap = false,
			autoTapInterval = nil,
		}
	end

	local rod = ById[rodId] or List[1]
	local lvl = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, MAX_UPGRADE_LEVEL)
	local baseTaps = BASE_TAPS_BY_RARITY[rarity] or 2
	local basePull = BASE_PULLBACK_BY_RARITY[rarity] or 0.08
	local maxFight = MAX_FIGHT_SECONDS_BY_RARITY[rarity] or 16.0

	-- Giant boss-fight: heavier tug-of-war resistance & longer fight cap (overcome by steady tapping + upgraded Rod Power!)
	if giantTier then
		baseTaps = math.ceil(baseTaps * giantTier.extraTapsMult)
		local gPullMult = 1.0 + math.min(0.40, (giantTier.extraTapsMult - 1.0) * 0.45)
		basePull *= gPullMult
		maxFight += math.max(3.0, giantTier.extraWindowSeconds)
	end

	-- Stronger Rod Tier (1..6) & Upgrade Level (1..5) boost forward tapPower AND reduce fish pullback resistance!
	local tapPower = math.floor((1.0 + (rod.order - 1) * 0.16 + (lvl - 1) * 0.18) * 100 + 0.5) / 100
	local effectiveTaps = math.max(1, math.ceil(baseTaps / tapPower))
	local rodCalmFactor = math.clamp(1.0 - (rod.order - 1) * 0.065 - (lvl - 1) * 0.055, 0.48, 1.0)
	local pullBackPerSec = math.max(0.04, math.floor((basePull * rodCalmFactor) * 1000 + 0.5) / 1000)
	local startProgress = 0.28
	-- Normalized forward progress gain per tap (so filling from 0.28 -> 1.00 scales cleanly with rarity & rod power!)
	local tapGainPct = math.clamp(math.floor(((0.76 * tapPower) / math.max(1, baseTaps)) * 1000 + 0.5) / 1000, 0.055, 0.52)

	-- High-Tier Auto-Tap cadence (CaptainRod, GoldenBrickRod, PrismaticIndexRod only):
	local baseAuto = BASE_AUTO_TAP_BY_ORDER[rod.order]
	local hasAutoTap = baseAuto ~= nil
	local autoTapInterval: number? = nil
	if baseAuto then
		autoTapInterval = math.max(0.26, math.floor((baseAuto * (1 - (lvl - 1) * 0.06)) * 100 + 0.5) / 100)
	end

	return {
		tapsRequired = baseTaps,
		tapPower = tapPower,
		effectiveTaps = effectiveTaps,
		windowSeconds = maxFight,
		holdChance = 1.0, -- 100% GUARANTEED catch once you fill the Tug-of-War bar!
		holdChancePct = 100,
		startProgress = startProgress,
		pullBackPerSec = pullBackPerSec,
		tapGainPct = tapGainPct,
		maxFightSeconds = maxFight,
		canAutoTap = hasAutoTap,
		autoTapInterval = autoTapInterval,
	}
end

-- Rarity & Weight Catch Filter: unlocked for ALL rods (Lv.1+!) so Player Auto-Fishing & Filter Guide work immediately!
-- CaptainRod+ owners still enjoy a faster re-bite bounce when skipping filtered catches (see FishingService).
local function canUseCatchFilter(rodId: string?): boolean
	if type(rodId) ~= "string" then
		return false
	end
	return ById[rodId] ~= nil
end

local function hasFastSkipBounce(rodId: string?): boolean
	if type(rodId) ~= "string" then
		return false
	end
	local rod = ById[rodId]
	return rod ~= nil and rod.order >= 4
end

return {
	List = List,
	ById = ById,
	MaxLuckCap = 3.8, -- Raised cleanly so upgraded end-game rods feel genuinely stronger (outside Mythic stays 0.05%)
	MaxUpgradeLevel = MAX_UPGRADE_LEVEL,
	UpgradeTiers = UpgradeTiers,
	getRodStats = getRodStats,
	getUpgradeCost = getUpgradeCost,
	getCatchChallenge = getCatchChallenge,
	getAutoFishReelInterval = getAutoFishReelInterval,
	canUseAutoTap = canUseAutoTap,
	canUseCatchFilter = canUseCatchFilter,
	hasFastSkipBounce = hasFastSkipBounce,
}
