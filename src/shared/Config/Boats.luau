--!strict

-- Boat System, Coral Bay Island bonuses, and Shark Water settings (Coral Bay Expansion Plan)

export type BoatBoostSpec = {
	label: string,
	speedMult: number, -- forward speed multiplier while boosting
	duration: number, -- seconds of continuous boost from full bar
	recharge: number, -- seconds to recharge from empty to full
}

export type BoatInfo = {
	id: string,
	displayName: string,
	price: number,
	pearlCost: number,
	indexRequired: number,
	speed: number, -- studs/sec for server-controlled Auto-Sail
	seats: number,
	coolerBonus: number, -- bonus fish capacity while on Coral Bay
	lagoonBonus: number, -- extra value multiplier in Calm Lagoon (e.g. 0.15 = +15%)
	color: Color3,
	accentColor: Color3,
	order: number,
	currentResistance: number, -- 0..1 ability to fight Messina Whirlpool currents
	description: string,
	boost: BoatBoostSpec?, -- model-specific turbo/sail boost (nil for oar-powered Rowboat)
}

local List: { BoatInfo } = {
	{
		id = "Rowboat",
		displayName = "Brick Rowboat",
		price = 10000,
		pearlCost = 2,
		indexRequired = 0,
		speed = 34,
		seats = 1,
		coolerBonus = 5,
		lagoonBonus = 0,
		color = Color3.fromRGB(156, 92, 48),
		accentColor = Color3.fromRGB(48, 102, 182),
		order = 1,
		currentResistance = 0.15,
		description = "1 seat • Sturdy • +5 Boat Cooler. Explores the Deep Ocean safely (too weak for Messina Whirlpools)!",
	},
	{
		id = "Motorboat",
		displayName = "Harbor Motorboat",
		price = 65000,
		pearlCost = 6,
		indexRequired = 0,
		speed = 56,
		seats = 2,
		coolerBonus = 12,
		lagoonBonus = 0,
		color = Color3.fromRGB(38, 86, 154),
		accentColor = Color3.fromRGB(224, 174, 114),
		order = 2,
		currentResistance = 0.42,
		description = "2 seats (bring a friend!) • Diesel Boost • +12 Boat Cooler • Light Whirlpool Resistance.",
		boost = {
			label = "DIESEL OVERDRIVE",
			speedMult = 1.32,
			duration = 4.2,
			recharge = 6.2,
		},
	},
	{
		id = "Trawler",
		displayName = "Captain's Trawler",
		price = 320000,
		pearlCost = 12,
		indexRequired = 15,
		speed = 76,
		seats = 4,
		coolerBonus = 25,
		lagoonBonus = 0.15,
		color = Color3.fromRGB(208, 214, 222),
		accentColor = Color3.fromRGB(46, 134, 174),
		order = 3,
		currentResistance = 0.72,
		description = "4 seats • Outboard Nitro Boost • +25 Cooler • +15% Lagoon • Fights Messina Whirlpools!",
		boost = {
			label = "OUTBOARD NITRO",
			speedMult = 1.52,
			duration = 5.0,
			recharge = 5.0,
		},
	},
	{
		id = "SolarYacht",
		displayName = "Solar Flybridge Yacht",
		price = 1100000,
		pearlCost = 22,
		indexRequired = 20,
		speed = 92,
		seats = 6,
		coolerBonus = 45,
		lagoonBonus = 0.25,
		color = Color3.fromRGB(214, 220, 228),
		accentColor = Color3.fromRGB(36, 68, 118),
		order = 4,
		currentResistance = 0.90,
		description = "6 seats • Solar Surge Boost • +45 Cooler • +25% Lagoon • High Whirlpool Resistance!",
		boost = {
			label = "SOLAR SURGE",
			speedMult = 1.42,
			duration = 6.2,
			recharge = 4.4,
		},
	},
	{
		id = "RoyalSchooner",
		displayName = "Pirate Schooner",
		price = 2800000,
		pearlCost = 34,
		indexRequired = 24,
		speed = 108,
		seats = 8,
		coolerBonus = 70,
		lagoonBonus = 0.35,
		color = Color3.fromRGB(58, 44, 38),
		accentColor = Color3.fromRGB(214, 168, 66),
		order = 5,
		currentResistance = 1.00,
		description = "8 seats • Full-Sail Gale Boost • +70 Cooler • +35% Lagoon • Masters Charybdis Whirlpools!",
		boost = {
			label = "FULL-SAIL GALE",
			speedMult = 1.48,
			duration = 7.0,
			recharge = 5.5,
		},
	},
}

local ById: { [string]: BoatInfo } = {}
for _, boat in ipairs(List) do
	ById[boat.id] = boat
end

return {
	List = List,
	ById = ById,

	-- Island Gameplay Tuning
	IslandSellMultiplier = 0.70, -- 70% quick-sell at Coral Bay stall vs 100% on your plot Market Stall
	CoralBayBaseLuckBonus = 0.35, -- higher base rarity weights on Coral Bay Island
	FadingLuckMax = 0.35, -- +35% arrival luck that fades over FadingLuckDuration seconds
	FadingLuckDuration = 300, -- 5 minutes, resets when player returns to home harbor
	HotSpotDuration = 300, -- rotates every 5 minutes across 12 Coral Bay spots
	HotSpotLuckBonus = 0.50, -- +50% luck when fishing near the glowing Hot Spot
	HotSpotRadius = 22,
	TreasureCooldown = 600, -- 10 minutes between Treasure Cove chest claims
	TreasureMinCoins = 120,
	TreasureMaxCoins = 260,
	MaxIslandVisitors = 8,
	ResetBoatCooldown = 5.0,
}
