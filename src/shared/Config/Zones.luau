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

-- 4 fishing zones: Shallow Dock, Deep Ocean (Open Sea), Coral Bay, and Mythic Zone (Poseidon's Sanctuary)
local List: { ZoneInfo } = {
	{
		id = "ShallowDock",
		displayName = "Shallow Dock",
		price = 0,
		order = 1,
		theme = "Sunny wooden pier (Common–Epic)",
		color = Color3.fromRGB(214, 128, 62),
		waterColor = Color3.fromRGB(78, 206, 238),
		spawnPosition = Vector3.new(95, 6, -6),
	},
	{
		id = "DeepOcean",
		displayName = "Deep Ocean",
		price = 0,
		order = 2,
		theme = "Vast distant open sea far beyond the islands (×2 Legendary & 3 Random Hotspots!)",
		color = Color3.fromRGB(26, 98, 206),
		waterColor = Color3.fromRGB(16, 62, 138),
		spawnPosition = Vector3.new(-134, 6, -1550),
	},
	{
		id = "CoralBay",
		displayName = "Coral Bay",
		price = 450,
		order = 3,
		theme = "Tropical reef with colorful coral bricks",
		color = Color3.fromRGB(255, 112, 166),
		waterColor = Color3.fromRGB(40, 204, 196),
		spawnPosition = Vector3.new(215, 6, -6),
	},
	{
		id = "MythicZone",
		displayName = "Mythic Zone",
		price = 0,
		order = 4,
		theme = "Poseidon's ancient glowing Atlantean sanctuary (+Mythic Chance!)",
		color = Color3.fromRGB(58, 224, 255),
		waterColor = Color3.fromRGB(20, 148, 236),
		spawnPosition = Vector3.new(190, 6, 760),
	},
}

-- Strict Mythic drop-rate configuration:
-- • ShallowDock: 0% (no Legendary or Mythic near harbor!)
-- • DeepOcean (Open Sea): 0.05% (1 in 2,000) + ×2.0 Legendary weight (×3.0 in Hotspots!)
-- • CoralBay: 0.0001% (1 in 1,000,000)
-- • MythicZone: boosted 2.5% base up to 6.5% at max luck cap!
local MythicRates = {
	OutsideMythicZoneChance = 0.000001, -- 0.0001% (CoralBay)
	DeepOceanMythicChance = 0.0005,     -- 0.05% (1 in 2,000 far out in Open Sea!)
	MythicZoneBaseChance = 0.025,       -- 2.5%
	MythicZoneMaxChance = 0.065,        -- 6.5%
	MythicZoneLuckSlope = 1.15,
	MythicZoneFeaturedFishId = "PoseidonsTridentFish",
	MythicZoneFeaturedWeight = 0.60,
}

export type IslandExclusion = {
	id: string,
	centerX: number,
	centerZ: number,
	halfX: number,
	halfZ: number,
}

-- Register every Island / Future Zone perimeter here so Deep Ocean & random Deep-Sea Hotspots ALWAYS exclude them!
-- Future islands placed inside the 350..1,350 stud Mid-Sea Belt (or further) can be added as a single entry below:
local IslandExclusions: { IslandExclusion } = {
	{ id = "CoralBay",   centerX = -150, centerZ = 682, halfX = 155, halfZ = 110 },
	{ id = "MythicZone", centerX = 190,  centerZ = 760, halfX = 125, halfZ = 125 },
}

-- True Distant Open Sea ("DeepOcean") 360° radial outer ring & 3 truly random Deep-Sea Hotspots
local DeepOcean = {
	HarborCenterX = -134,
	HarborCenterZ = 0,
	MinRadius = 1350, -- Far past Coral Bay (~682m) & Mythic Zone (~826m); reserves 350..1,350m 360° belt for future islands!
	-- Playable ocean bounds with 140-stud margin inside Boat clamp walls (X=[-2520..2252], Z=[-2386..2386])
	SpawnBounds = {
		minX = -2380,
		maxX = 2112,
		minZ = -2246,
		maxZ = 2246,
	},
	LegendaryWeightMult = 2.0,
	HotspotLegendaryWeightMult = 1.5, -- stacks to x3.0 Legendary weight inside an active Hotspot!
	HotspotLuckBonus = 0.60,
	HotspotValueMult = 1.25,
	HotspotRadius = 65,
	HotspotActiveCount = 3,
	HotspotMinSeparation = 750, -- spreads the 3 random Hotspots cleanly across different sea sectors
	HotspotRotateSeconds = 300, -- 5 minutes (generous for long manual open-sea voyages)
	HotspotWarnBeforeRotateSeconds = 30,
}

local function distanceFromHarbor(pos: Vector3): number
	local dx = pos.X - DeepOcean.HarborCenterX
	local dz = pos.Z - DeepOcean.HarborCenterZ
	return math.sqrt(dx * dx + dz * dz)
end

local function distanceToDeepOcean(pos: Vector3): number
	return math.max(0, DeepOcean.MinRadius - distanceFromHarbor(pos))
end

local function isInsideIslandExclusion(pos: Vector3): boolean
	for _, exc in ipairs(IslandExclusions) do
		if math.abs(pos.X - exc.centerX) <= exc.halfX and math.abs(pos.Z - exc.centerZ) <= exc.halfZ then
			return true
		end
	end
	return false
end

-- Pure single source of truth: true when `pos` is in distant Deep Ocean waters (R >= 1,350 from Harbor and outside every Island).
local function isDeepOceanPosition(pos: Vector3): boolean
	if distanceFromHarbor(pos) < DeepOcean.MinRadius then
		return false
	end
	if isInsideIslandExclusion(pos) then
		return false
	end
	return true
end

local ById: { [string]: ZoneInfo } = {}
for _, zone in ipairs(List) do
	ById[zone.id] = zone
end

return {
	List = List,
	ById = ById,
	MythicRates = MythicRates,
	DeepOcean = DeepOcean,
	IslandExclusions = IslandExclusions,
	distanceFromHarbor = distanceFromHarbor,
	distanceToDeepOcean = distanceToDeepOcean,
	isInsideIslandExclusion = isInsideIslandExclusion,
	isDeepOceanPosition = isDeepOceanPosition,
}
