--!strict

-- Boat System, Coral Bay Island bonuses, and Shark Water settings (Coral Bay Expansion Plan)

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
	description: string,
}

local List: { BoatInfo } = {
	{
		id = "Rowboat",
		displayName = "Brick Rowboat",
		price = 14000,
		pearlCost = 3,
		indexRequired = 0,
		speed = 34,
		seats = 1,
		coolerBonus = 5,
		lagoonBonus = 0,
		color = Color3.fromRGB(214, 128, 62),
		accentColor = Color3.fromRGB(255, 212, 48),
		order = 1,
		description = "1 seat • Sturdy • +5 Boat Cooler. Explores the Deep Ocean safely!",
	},
	{
		id = "Motorboat",
		displayName = "Harbor Motorboat",
		price = 150000,
		pearlCost = 8,
		indexRequired = 0,
		speed = 56,
		seats = 2,
		coolerBonus = 12,
		lagoonBonus = 0,
		color = Color3.fromRGB(46, 198, 226),
		accentColor = Color3.fromRGB(248, 250, 255),
		order = 2,
		description = "2 seats (bring a friend!) • Fast • +12 Boat Cooler.",
	},
	{
		id = "Trawler",
		displayName = "Captain's Trawler",
		price = 750000,
		pearlCost = 15,
		indexRequired = 15,
		speed = 76,
		seats = 4,
		coolerBonus = 25,
		lagoonBonus = 0.15,
		color = Color3.fromRGB(44, 88, 178),
		accentColor = Color3.fromRGB(242, 76, 58),
		order = 3,
		description = "4 seats • Fastest • +25 Boat Cooler • +15% Lagoon value!",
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
