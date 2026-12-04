--!strict

export type ZoneInfo = {
	id: string,
	displayName: string,
	price: number,
	order: number,
	theme: string,
	color: Color3,
	waterColor: Color3,
	spawnPosition: Vector3,
}

-- 3 fishing zones: Shallow Dock, Coral Bay, and Mythic Zone (Poseidon's Sanctuary)
local List: { ZoneInfo } = {
	{
		id = "ShallowDock",
		displayName = "Shallow Dock",
		price = 0,
		order = 1,
		theme = "Sunny wooden pier",
		color = Color3.fromRGB(214, 128, 62),
		waterColor = Color3.fromRGB(78, 206, 238),
		spawnPosition = Vector3.new(95, 6, -6),
	},
	{
		id = "CoralBay",
		displayName = "Coral Bay",
		price = 450,
		order = 2,
		theme = "Tropical reef with colorful coral bricks",
		color = Color3.fromRGB(255, 112, 166),
		waterColor = Color3.fromRGB(40, 204, 196),
		spawnPosition = Vector3.new(215, 6, -6),
	},
	{
		id = "MythicZone",
		displayName = "Mythic Zone",
		price = 0,
		order = 3,
		theme = "Poseidon's ancient glowing Atlantean sanctuary (+Mythic Chance!)",
		color = Color3.fromRGB(58, 224, 255),
		waterColor = Color3.fromRGB(20, 148, 236),
		spawnPosition = Vector3.new(190, 6, 760),
	},
}

-- Strict Mythic drop-rate configuration:
-- • Outside MythicZone: strictly 0.0001% (1 in 1,000,000)
-- • Inside MythicZone: boosted 2.5% base up to 6.5% at max luck cap!
local MythicRates = {
	OutsideMythicZoneChance = 0.000001, -- 0.0001%
	MythicZoneBaseChance = 0.025,       -- 2.5%
	MythicZoneMaxChance = 0.065,        -- 6.5%
	MythicZoneLuckSlope = 1.15,
	MythicZoneFeaturedFishId = "PoseidonsTridentFish",
	MythicZoneFeaturedWeight = 0.60,
}

local ById: { [string]: ZoneInfo } = {}
for _, zone in ipairs(List) do
	ById[zone.id] = zone
end

return {
	List = List,
	ById = ById,
	MythicRates = MythicRates,
}
