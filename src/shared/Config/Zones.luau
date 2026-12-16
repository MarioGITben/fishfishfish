--!strict

local IslandRegistry = require(script.Parent.IslandRegistry)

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

-- Append all modular fishable islands from src/shared/Config/Islands/ automatically
for _, spec in ipairs(IslandRegistry.FishableList) do
	table.insert(List, {
		id = spec.id,
		displayName = spec.displayName,
		price = spec.price,
		order = spec.order,
		theme = spec.theme,
		color = spec.color,
		waterColor = spec.waterColor,
		spawnPosition = spec.spawnPosition,
	})
end

-- 1-in-Million RNG Mythic drop-rate configuration (scales multiplicatively with Luck!):
-- • ShallowDock: 0% (Legendary & Mythic are strictly offshore!)
-- • CoralBay: 1 in 1,000,000 base -> scales smoothly up to 3% with future high-Luck Rods/Boats!
-- • DeepOcean: 1 in 500,000 base (1 in 1M per species) -> scales up to 4% with Luck!
-- • MessinaStraits: 1 in 250,000 base -> scales up to 6% with Luck!
-- • MythicZone: 1 in 100,000 base -> scales up to 8% with Luck!
local MythicRates = {
	OutsideMythicZoneChance = 1 / 1000000, -- 1 in 1,000,000 base (CoralBay)
	OutsideMaxChance = 0.03,               -- 3% cap at extreme future Luck
	DeepOceanMythicChance = 1 / 500000,    -- 1 in 500,000 base (1 in 1M per species)
	DeepOceanMaxChance = 0.04,             -- 4% cap
	MythicZoneBaseChance = 1 / 100000,     -- 1 in 100,000 base
	MythicZoneMaxChance = 0.08,            -- 8% cap
	MythicZoneLuckSlope = 1.0,
	MythicZoneFeaturedFishId = "PoseidonsTridentFish",
	MythicZoneFeaturedWeight = 0.60,
	MessinaBaseChance = 1 / 250000,        -- 1 in 250,000 base (CharybdisLeviathan)
	MessinaMaxChance = 0.06,               -- 6% cap
	MessinaLuckSlope = 1.0,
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
	{ id = "MessinaStraits", centerX = 4300, centerZ = -4300, halfX = 2650, halfZ = 2650 },
}

-- Append all modular islands (ElNido, TradingIsland, IslaDeMuerta, etc.) so Deep Ocean & Hotspots exclude them!
for _, spec in ipairs(IslandRegistry.List) do
	table.insert(IslandExclusions, {
		id = spec.id,
		centerX = spec.bounds.centerX,
		centerZ = spec.bounds.centerZ,
		halfX = spec.bounds.halfX,
		halfZ = spec.bounds.halfZ,
	})
end

-- Single source of truth for playable 18,200 × 18,200 ocean boat clamp bounds (200-stud buffer inside WorldWalls15k [-10500..7032, -7166..10366])
local OceanBounds = {
	minX = -10300,
	maxX = 6966,
	minZ = -7100,
	maxZ = 10166,
	clampMinX = -10300,
	clampMaxX = 6966,
	clampMinZ = -7100,
	clampMaxZ = 10166,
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
	Center = Vector3.new(4300, 0, -4300),
	BasinHalfX = 2600,
	BasinHalfZ = 2600,
	RingInnerRadius = 2050,
	RingCenterRadius = 2620,
	RingOuterRadius = 3320,
	RingSafeRadius = 3750,
	RingMinSafeResistance = 0.62,
	TrenchCenter = Vector3.new(4060, 0.32, -4120),
	AeolianIslandCenter = Vector3.new(5580, 0, -5460),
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
	-- 12 Colossal Charybdis Whirlpools forming a wide 360° encircling maelstrom ring around Messina
	Whirlpools = (function(): { WhirlpoolVortexSpec }
		local list: { WhirlpoolVortexSpec } = {}
		local cx, cz = 4300, -4300
		local ringR = 2620
		for i = 0, 11 do
			local ang = math.rad(i * 30)
			table.insert(list, {
				id = "CharybdisRing_" .. tostring(i + 1),
				x = math.floor(cx + math.cos(ang) * ringR + 0.5),
				z = math.floor(cz + math.sin(ang) * ringR + 0.5),
				outerRadius = 460,
				eyeRadius = 105,
				swirlSpeed = 68,
				pullSpeed = 50,
				yawTorque = 2.55,
				clockwise = (i % 2 == 0),
				minSafeResistance = 0.62, -- Trawler (0.72)+ can cross; Rowboat/Motorboat get spun & ejected
			})
		end
		return list
	end)(),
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
	Islands = IslandRegistry,
	distanceFromHarbor = distanceFromHarbor,
	distanceToDeepOcean = distanceToDeepOcean,
	isInsideIslandExclusion = isInsideIslandExclusion,
	isDeepOceanPosition = isDeepOceanPosition,
	resolveIslandZoneAt = IslandRegistry.resolveIslandZoneAt,
	getLockedIslandAt = IslandRegistry.getLockedIslandAt,
	pushOutsideLockedIsland = IslandRegistry.pushOutsideLockedIsland,
}
