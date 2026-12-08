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

-- 5 fishing zones: Shallow Dock, Deep Ocean (Open Sea), Coral Bay, Mythic Zone (Poseidon's Sanctuary), and Straits of Messina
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
	{
		id = "MessinaStraits",
		displayName = "Straits of Messina",
		price = 0,
		order = 5,
		theme = "Mythic Whirlpool & Swordfish Trench — Italy's legendary deep-sea strait (×3 Value Species!)",
		color = Color3.fromRGB(36, 132, 224),
		waterColor = Color3.fromRGB(14, 58, 142),
		spawnPosition = Vector3.new(4060, 6, -4120),
	},
}

-- Strict Mythic drop-rate configuration:
-- • ShallowDock: 0% (no Legendary or Mythic near harbor!)
-- • DeepOcean (Open Sea): 0.05% (1 in 2,000) + ×2.0 Legendary weight (×3.0 in Hotspots!)
-- • CoralBay: 0.05% (1 in 2,000)
-- • MythicZone: boosted 2.5% base up to 6.5% at max luck cap!
local MythicRates = {
	OutsideMythicZoneChance = 0.0005,   -- 0.05% (CoralBay)
	DeepOceanMythicChance = 0.0005,     -- 0.05% (1 in 2,000 far out in Open Sea!)
	MythicZoneBaseChance = 0.025,       -- 2.5%
	MythicZoneMaxChance = 0.065,        -- 6.5%
	MythicZoneLuckSlope = 1.15,
	MythicZoneFeaturedFishId = "PoseidonsTridentFish",
	MythicZoneFeaturedWeight = 0.60,
	MessinaBaseChance = 0.015,          -- 1.5% base for CharybdisLeviathan
	MessinaMaxChance = 0.045,           -- 4.5% at max luck cap
	MessinaLuckSlope = 0.95,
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
	{ id = "CoralBay",       centerX = -150, centerZ = 682,   halfX = 155, halfZ = 110 },
	{ id = "MythicZone",     centerX = 190,  centerZ = 760,   halfX = 125, halfZ = 125 },
	{ id = "MessinaStraits", centerX = 4100, centerZ = -4200, halfX = 950, halfZ = 950 },
}

-- Single source of truth for playable 15,000 × 15,000 ocean boat clamp bounds (200-stud buffer inside ±7,300 walls)
local OceanBounds = {
	minX = -7234,
	maxX = 6966,
	minZ = -7100,
	maxZ = 7100,
	clampMinX = -7234,
	clampMaxX = 6966,
	clampMinZ = -7100,
	clampMaxZ = 7100,
}

-- True Distant Open Sea ("DeepOcean") 360° radial outer ring & 3 truly random Deep-Sea Hotspots
local DeepOcean = {
	HarborCenterX = -134,
	HarborCenterZ = 0,
	MinRadius = 1350, -- Far past Coral Bay (~682m) & Mythic Zone (~826m); reserves 350..1,350m 360° belt for future islands!
	-- Keep 5-minute random Deep-Sea Hotspots within a reachable 1,350..3,800 stud ring inside the 15,000x15,000 ocean
	SpawnBounds = {
		minX = -3800,
		maxX = 3532,
		minZ = -3666,
		maxZ = 3666,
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

export type WhirlpoolVortexSpec = {
	id: string,
	x: number,
	z: number,
	outerRadius: number,
	eyeRadius: number,
	swirlSpeed: number,
	pullSpeed: number,
	yawTorque: number,
	clockwise: boolean,
	minSafeResistance: number,
}

local MessinaStraits = {
	Center = Vector3.new(4060, 0, -4120),
	BasinHalfX = 950,
	BasinHalfZ = 950,
	TrenchCenter = Vector3.new(4060, 0.32, -4120),
	AeolianIslandCenter = Vector3.new(4560, 0, -4640),
	-- Fishing bonuses in the Swordfish Trench
	BaseLuckBonus = 0.45,
	LegendaryWeightMult = 2.0,
	BoilingCurrentLuckBonus = 0.35,
	BoilingCurrentRadius = 85,
	BoilingCurrentRotateSeconds = 240,
	-- Aeolian Treasure Island Vault & Relics
	TreasureCooldown = 900, -- 15 minutes
	TreasureRotateSeconds = 600, -- 10 minutes random relocation
	GrandVaultMinCoins = 25000,
	GrandVaultMaxCoins = 65000,
	GrandVaultMinPearls = 2,
	GrandVaultMaxPearls = 4,
	RelicMinCoins = 8000,
	RelicMaxCoins = 18000,
	RelicPearlChance = 0.45,
	TreasureSpotCount = 12,
	-- Tidal Surge/Lull rhythm
	TidalPeriodSeconds = 10.0,
	-- 5 Colossal Charybdis Whirlpools across the SW approach mouth of the strait
	Whirlpools = {
		{
			id = "CharybdisMain",
			x = 3520,
			z = -3650,
			outerRadius = 165,
			eyeRadius = 46,
			swirlSpeed = 52,
			pullSpeed = 40,
			yawTorque = 2.1,
			clockwise = true,
			minSafeResistance = 0.65, -- Trawler (0.72)+ can power through; Rowboat/Motorboat get spun & ejected
		},
		{
			id = "ScyllaEddyNW",
			x = 3350,
			z = -3840,
			outerRadius = 125,
			eyeRadius = 34,
			swirlSpeed = 42,
			pullSpeed = 30,
			yawTorque = 1.65,
			clockwise = false,
			minSafeResistance = 0.50,
		},
		{
			id = "CalabriaEddySE",
			x = 3720,
			z = -3470,
			outerRadius = 125,
			eyeRadius = 34,
			swirlSpeed = 42,
			pullSpeed = 30,
			yawTorque = 1.65,
			clockwise = false,
			minSafeResistance = 0.50,
		},
		{
			id = "PeloroVortexN",
			x = 3590,
			z = -3910,
			outerRadius = 115,
			eyeRadius = 30,
			swirlSpeed = 38,
			pullSpeed = 26,
			yawTorque = 1.45,
			clockwise = true,
			minSafeResistance = 0.40,
		},
		{
			id = "TrenchEddyE",
			x = 3810,
			z = -3690,
			outerRadius = 115,
			eyeRadius = 30,
			swirlSpeed = 38,
			pullSpeed = 26,
			yawTorque = 1.45,
			clockwise = false,
			minSafeResistance = 0.40,
		},
	} :: { WhirlpoolVortexSpec },
	VoyageBuoys = {
		Vector3.new(1120, 0.32, -1280),
		Vector3.new(2100, 0.32, -2260),
		Vector3.new(2950, 0.32, -3100),
	},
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
	OceanBounds = OceanBounds,
	DeepOcean = DeepOcean,
	MessinaStraits = MessinaStraits,
	IslandExclusions = IslandExclusions,
	distanceFromHarbor = distanceFromHarbor,
	distanceToDeepOcean = distanceToDeepOcean,
	isInsideIslandExclusion = isInsideIslandExclusion,
	isDeepOceanPosition = isDeepOceanPosition,
}
