--!strict

-- Shared Pure + Spatial-Query Shark Navigation, Safe-Island Water & Regional Species Resolver:
-- Single source of truth shared by Server (SharkService) and Client (BoatAndSharkController) so
-- sharks NEVER stalk, patrol, dive, or bite through any island landmass, beach, lagoon, or inland pool!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)

export type LandBox = {
	id: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

export type PatrolOrbitSpec = {
	center: Vector3,
	radius: number,
	speed: number,
	angle: number,
	species: string,
}

local SharkNavigation = {}

-- Exact individual landmass footprints (measured directly from Workspace bounds):
-- Covers Main Harbor, Coral Bay, Mythic Zone, Trading Island, Isla de Muerta, Messina's 3 sub-islands,
-- and all 8 El Nido karst sub-islands so deep outer channels remain open while EVERY beach & cliff is protected!
local ISLAND_LAND_BOXES: { LandBox } = {
	-- Main Harbor Island & Safe Harbor Basin
	{ id = "Harbor", minX = -442, maxX = 175, minZ = -93, maxZ = 93 },
	-- Coral Bay Island
	{ id = "CoralBay", minX = -265, maxX = -35, minZ = 615, maxZ = 755 },
	-- Mythic Zone (Poseidon's Sanctuary)
	{ id = "MythicZone", minX = 105, maxX = 275, minZ = 675, maxZ = 845 },
	-- Trading Island (Bazaar, Customs Pier, East Quay & Fringing Reef)
	{ id = "TradingIsland", minX = 1650, maxX = 2065, minZ = 2485, maxZ = 2810 },
	-- Isla de Muerta (Sealed Barrier Footprint)
	{ id = "IslaDeMuerta", minX = -10093, maxX = -7169, minZ = 7034, maxZ = 9969 },
	-- Messina Straits 3 Sub-Islands
	{ id = "Messina_CapoPeloro", minX = 1860, maxX = 4160, minZ = -5340, maxZ = -3780 },
	{ id = "Messina_CalabriaCliffs", minX = 4185, maxX = 6140, minZ = -3885, maxZ = -2340 },
	{ id = "Messina_AeolianIsland", minX = 4540, maxX = 6620, minZ = -6340, maxZ = -4580 },
	-- El Nido 8 Individual Karst Sub-Islands (allows Tiger Sharks in wide deep channels while protecting every karst shore!)
	{ id = "ElNido_Lagen", minX = -4555, maxX = -3698, minZ = -288, maxZ = 345 },
	{ id = "ElNido_Cadlao", minX = -3688, maxX = -2704, minZ = -349, maxZ = 535 },
	{ id = "ElNido_Miniloc", minX = -3775, maxX = -3041, minZ = -1180, maxZ = -400 },
	{ id = "ElNido_Matinloc", minX = -3692, maxX = -3028, minZ = -2084, maxZ = -920 },
	{ id = "ElNido_Tapiutan", minX = -3800, maxX = -3404, minZ = -2417, maxZ = -1729 },
	{ id = "ElNido_Shimizu", minX = -4161, maxX = -3771, minZ = -1382, maxZ = -1034 },
	{ id = "ElNido_Dilumacad", minX = -3139, maxX = -2526, minZ = -778, maxZ = -513 },
	{ id = "ElNido_Entalula", minX = -4100, maxX = -3821, minZ = -803, maxZ = -558 },
}

-- Messina's 4 Pier & Harbor Calm Pockets (mirrors WhirlpoolMath)
local MESSINA_SAFE_PIERS: { { x: number, z: number, radius: number } } = {
	{ x = 3745, z = -3966, radius = 155 }, -- MessinaTownDock
	{ x = 3930, z = -3960, radius = 95 },  -- SicilyFishingPier
	{ x = 4320, z = -3100, radius = 180 }, -- CalabriaPier
	{ x = 4520, z = -5350, radius = 180 }, -- AeolianPier
}

-- Reusable RaycastParams (zero per-frame allocations!)
local sharedRayParams = RaycastParams.new()
sharedRayParams.FilterType = Enum.RaycastFilterType.Exclude
sharedRayParams.IgnoreWater = true

local cachedInlandParts: { BasePart } = {}
local inlandCacheInitialized = false

local function refreshInlandCache()
	table.clear(cachedInlandParts)
	for _, inst in ipairs(CollectionService:GetTagged("InlandWater")) do
		if inst:IsA("BasePart") then
			table.insert(cachedInlandParts, inst)
		end
	end
end

local function ensureInlandCache()
	if inlandCacheInitialized then
		return
	end
	inlandCacheInitialized = true
	refreshInlandCache()
	CollectionService:GetInstanceAddedSignal("InlandWater"):Connect(refreshInlandCache)
	CollectionService:GetInstanceRemovedSignal("InlandWater"):Connect(refreshInlandCache)
end

-- Pure AABB check against EVERY individual landmass (+ shoreline margin).
-- Returns `(true, outwardNormal)` pointing strictly AWAY from the nearest island edge when inside/too close to land!
function SharkNavigation.isOverIslandLand(pos: Vector3, margin: number?): (boolean, Vector3?)
	local m = margin or 22
	for _, box in ipairs(ISLAND_LAND_BOXES) do
		local minX = box.minX - m
		local maxX = box.maxX + m
		local minZ = box.minZ - m
		local maxZ = box.maxZ + m
		if pos.X >= minX and pos.X <= maxX and pos.Z >= minZ and pos.Z <= maxZ then
			local dW = math.abs(pos.X - minX)
			local dE = math.abs(maxX - pos.X)
			local dN = math.abs(pos.Z - minZ)
			local dS = math.abs(maxZ - pos.Z)
			local best = math.min(dW, dE, dN, dS)
			local outNorm: Vector3
			if best == dW then
				outNorm = Vector3.new(-1, 0, 0)
			elseif best == dE then
				outNorm = Vector3.new(1, 0, 0)
			elseif best == dN then
				outNorm = Vector3.new(0, 0, -1)
			else
				outNorm = Vector3.new(0, 0, 1)
			end
			return true, outNorm
		end
	end
	return false, nil
end

-- Pure check: true whenever `pos` lies inside ANY shark-safe island harbor, lagoon, pier pocket, or shoreline buffer!
function SharkNavigation.isInSafeIslandWater(pos: Vector3): boolean
	-- 1. Individual landmasses + 22-stud shoreline/beach protection buffer
	local overLand = SharkNavigation.isOverIslandLand(pos, 22)
	if overLand then
		return true
	end
	-- 2. All modular island calm pockets (El Nido's 3 secret lagoons, Cadlao Cove, Entalula, Trading Island Customs Pier & East Quay!)
	if IslandRegistry.getCalmPocketMask(pos) < 0.72 then
		return true
	end
	-- 3. Messina's 4 Pier Calm Pockets
	for _, pk in ipairs(MESSINA_SAFE_PIERS) do
		local dx = pos.X - pk.x
		local dz = pos.Z - pk.z
		if (dx * dx + dz * dz) <= (pk.radius * pk.radius) then
			return true
		end
	end
	return false
end

-- True when `pos` sits inside/over any tagged InlandWater pool, lake, spring, or tidepool!
function SharkNavigation.isPointInInlandWater(pos: Vector3): boolean
	ensureInlandCache()
	for _, part in ipairs(cachedInlandParts) do
		if part.Parent then
			local rel = part.CFrame:PointToObjectSpace(pos)
			local half = part.Size * 0.5
			if math.abs(rel.X) <= (half.X + 4.0) and math.abs(rel.Z) <= (half.Z + 4.0) and math.abs(rel.Y) <= (half.Y + 6.0) then
				return true
			end
		end
	end
	return false
end

local function buildWaterlineFilter(extraIgnore: { Instance }?): { Instance }
	local list: { Instance } = {}
	for _, folderName in ipairs({ "PlayerBoats", "ClientEffects", "ClientGuideArrows", "ClientUpgradeRings", "ClientCustomerNpcs", "ClientAmbientNpcs" }) do
		local f = workspace:FindFirstChild(folderName)
		if f then
			table.insert(list, f)
		end
	end
	if extraIgnore then
		for _, inst in ipairs(extraIgnore) do
			if inst then
				table.insert(list, inst)
			end
		end
	end
	return list
end

local function isSolidBlockingHit(hit: RaycastResult?): boolean
	if not hit then
		return false
	end
	local inst = hit.Instance
	if inst:IsA("Terrain") then
		return hit.Material ~= Enum.Material.Water and hit.Material ~= Enum.Material.Air
	end
	if inst:IsA("BasePart") then
		if CollectionService:HasTag(inst, "FishingArea") or CollectionService:HasTag(inst, "InlandWater") then
			return false
		end
		return inst.CanCollide and inst.Transparency < 0.95
	end
	return false
end

-- Waterline obstacle probe from `origin` along horizontal `dir * dist` (Y = 0.65, IgnoreWater = true).
-- Returns `(blocked, hitNormal)` so sharks can steer smoothly around or away from any real rock/cliff/dock!
function SharkNavigation.raycastWaterObstacle(origin: Vector3, dir: Vector3, dist: number, extraIgnore: { Instance }?): (boolean, Vector3?)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.001 or dist <= 0.1 then
		return false, nil
	end
	sharedRayParams.FilterDescendantsInstances = buildWaterlineFilter(extraIgnore)
	local startPt = Vector3.new(origin.X, 0.65, origin.Z)
	local hit = workspace:Raycast(startPt, flat.Unit * dist, sharedRayParams)
	if isSolidBlockingHit(hit) and hit then
		local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
		return true, if n.Magnitude > 0.01 then n.Unit else -flat.Unit
	end
	return false, nil
end

-- Verifies a completely unobstructed open-water approach path between `fromPos` and `toPos`
-- (both analytical landmass clearance AND live waterline raycast!).
function SharkNavigation.hasClearWaterPath(fromPos: Vector3, toPos: Vector3, extraIgnore: { Instance }?): boolean
	local p0 = Vector3.new(fromPos.X, 0.65, fromPos.Z)
	local p1 = Vector3.new(toPos.X, 0.65, toPos.Z)
	local delta = p1 - p0
	local dist = delta.Magnitude
	if dist < 1.0 then
		return not SharkNavigation.isOverIslandLand(p1, 8)
	end

	-- 1. Analytical landmass check along the segment (excludes island interior even if StreamingEnabled hasn't streamed far cliffs)
	local samples = math.clamp(math.ceil(dist / 10), 2, 8)
	for i = 0, samples - 1 do
		local alpha = i / samples
		local samplePt = p0:Lerp(p1, alpha)
		if SharkNavigation.isOverIslandLand(samplePt, 8) then
			return false
		end
	end

	-- 2. Live physical waterline raycast (blocks cliffs, piers, sea-stacks, Terrain shores, breakwaters!)
	local blocked = SharkNavigation.raycastWaterObstacle(p0, delta, dist, extraIgnore)
	return not blocked
end

local COMPASS_12: { Vector3 } = {}
for i = 0, 11 do
	local a = math.rad(i * 30)
	table.insert(COMPASS_12, Vector3.new(math.cos(a), 0, math.sin(a)))
end

-- Finds a guaranteed unobstructed open-water spawn origin for a shark attack toward `targetPos`.
-- Returns `nil` if the player is boxed in by island terrain/cliffs (suppresses any clip-through bite!).
function SharkNavigation.findClearAttackOrigin(
	targetPos: Vector3,
	preferredOrigin: Vector3?,
	dist: number?,
	extraIgnore: { Instance }?
): Vector3?
	local approachDist = dist or 26
	if preferredOrigin then
		local prefDist = (Vector3.new(preferredOrigin.X - targetPos.X, 0, preferredOrigin.Z - targetPos.Z)).Magnitude
		if prefDist >= 5 and prefDist <= 85
			and not SharkNavigation.isOverIslandLand(preferredOrigin, 12)
			and SharkNavigation.hasClearWaterPath(preferredOrigin, targetPos, extraIgnore)
		then
			return Vector3.new(preferredOrigin.X, -0.8, preferredOrigin.Z)
		end
	end

	for _, dir in ipairs(COMPASS_12) do
		local cand = Vector3.new(targetPos.X + dir.X * approachDist, -1.0, targetPos.Z + dir.Z * approachDist)
		if not SharkNavigation.isOverIslandLand(cand, 14)
			and not SharkNavigation.isInSafeIslandWater(cand)
			and SharkNavigation.hasClearWaterPath(cand, targetPos, extraIgnore)
		then
			return cand
		end
	end
	return nil
end

-- Pure deterministic regional predator resolver shared by Server (SharkService) & Client (BoatAndSharkController):
-- • Messina Straits -> MessinaHammerhead
-- • El Nido outer deep channels -> TigerShark
-- • Trading Island & SE tropical belt -> BullShark
-- • Far Deep Ocean (R >= 1,350) -> AbyssalMako (and GreatWhite in alternating quadrants)
-- • Mid / Inner Open Ocean -> GreatWhite
function SharkNavigation.resolveSharkSpecies(pos: Vector3): string
	-- 1. Straits of Messina
	local mc = ZonesConfig.MessinaStraits.Center
	local mhX = ZonesConfig.MessinaStraits.BasinHalfX or 2600
	local mhZ = ZonesConfig.MessinaStraits.BasinHalfZ or 2600
	if math.abs(pos.X - mc.X) <= mhX and math.abs(pos.Z - mc.Z) <= mhZ then
		return "MessinaHammerhead"
	end

	-- 2. El Nido Islands outer deep channels & western tropical waters
	if math.abs(pos.X - (-3566)) <= 1500 and math.abs(pos.Z - (-837)) <= 2050 then
		return "TigerShark"
	end

	-- 3. Trading Island outer approaches & SE tropical shoals
	if math.abs(pos.X - 1858) <= 950 and math.abs(pos.Z - 2647) <= 950 then
		return "BullShark"
	end

	-- 4. Far Deep Ocean (R >= 1,350 studs): Abyssal Mako & Great White share the abyssal frontier
	if ZonesConfig.distanceFromHarbor(pos) >= (ZonesConfig.DeepOcean.MinRadius or 1350) then
		-- Deterministic sector split: North & West/SW far deep sea ruled by AbyssalMako, East/SE mixes GreatWhite
		if pos.Z <= 200 or pos.X <= -400 then
			return "AbyssalMako"
		end
		return "GreatWhite"
	end

	return "GreatWhite"
end

-- Pure helper to verify any patrol orbit stays 100% clear of every island landmass & safe lagoon/harbor
function SharkNavigation.isOrbitClearOfIslands(center: Vector3, radius: number, margin: number?): boolean
	local m = margin or 16
	if SharkNavigation.isOverIslandLand(center, m) or SharkNavigation.isInSafeIslandWater(center) then
		return false
	end
	for i = 0, 15 do
		local a = (i / 16) * math.pi * 2
		local pt = Vector3.new(center.X + math.cos(a) * radius, center.Y, center.Z + math.sin(a) * radius)
		if SharkNavigation.isOverIslandLand(pt, m) or SharkNavigation.isInSafeIslandWater(pt) then
			return false
		end
	end
	return true
end

-- Canonical verified ambient patrol orbits across all 5 predator regions (validated in HarborTests.spec.luau!)
SharkNavigation.AMBIENT_SHARK_ORBITS = {
	-- Mid / Open Ocean Great White Sharks (9)
	{ center = Vector3.new(-320, -0.45, 220), radius = 28, speed = 0.58, angle = 0.0, species = "GreatWhite" },
	{ center = Vector3.new(-150, -0.45, 310), radius = 34, speed = -0.52, angle = 1.5, species = "GreatWhite" },
	{ center = Vector3.new(-40,  -0.45, 430), radius = 32, speed = 0.60, angle = 3.1, species = "GreatWhite" },
	{ center = Vector3.new(-260, -0.45, 470), radius = 30, speed = -0.55, angle = 4.6, species = "GreatWhite" },
	{ center = Vector3.new(-160, -0.45, -240), radius = 36, speed = 0.50, angle = 2.0, species = "GreatWhite" },
	{ center = Vector3.new(330,  -0.45, 190), radius = 34, speed = -0.54, angle = 0.8, species = "GreatWhite" },
	{ center = Vector3.new(-580, -0.45, 80),  radius = 34, speed = 0.54, angle = 3.9, species = "GreatWhite" },
	{ center = Vector3.new(30,   -0.45, 625), radius = 30, speed = 0.56, angle = 1.1, species = "GreatWhite" },
	{ center = Vector3.new(365,  -0.45, 665), radius = 34, speed = -0.54, angle = 4.2, species = "GreatWhite" },

	-- Far Deep-Sea Abyssal Mako Sharks (5 — high-speed pelagic patrols past R >= 1,450!)
	{ center = Vector3.new(-134,  -0.45, -1580), radius = 44, speed = 0.62, angle = 0.4, species = "AbyssalMako" },
	{ center = Vector3.new(-1760, -0.45, -80),   radius = 44, speed = 0.64, angle = 3.7, species = "AbyssalMako" },
	{ center = Vector3.new(-1680, -0.45, 1480),  radius = 46, speed = -0.60, angle = 1.2, species = "AbyssalMako" },
	{ center = Vector3.new(-120,  -0.45, 1620),  radius = 44, speed = -0.62, angle = 5.0, species = "AbyssalMako" },
	{ center = Vector3.new(1520,  -0.45, -1420), radius = 46, speed = 0.62, angle = 2.5, species = "AbyssalMako" },

	-- Far East Deep-Sea Great White (1)
	{ center = Vector3.new(1520,  -0.45, 80),    radius = 42, speed = -0.52, angle = 2.1, species = "GreatWhite" },

	-- Messina Straits Mediterranean Hammerheads (4 — verified clear inside the deep central Swordfish Trench!)
	{ center = Vector3.new(3920, -0.45, -3660), radius = 44, speed = 0.56, angle = 0.6, species = "MessinaHammerhead" },
	{ center = Vector3.new(4360, -0.45, -4240), radius = 48, speed = -0.54, angle = 2.4, species = "MessinaHammerhead" },
	{ center = Vector3.new(4620, -0.45, -4120), radius = 46, speed = 0.58, angle = 4.1, species = "MessinaHammerhead" },
	{ center = Vector3.new(4320, -0.45, -4680), radius = 46, speed = -0.52, angle = 5.3, species = "MessinaHammerhead" },

	-- El Nido Islands Tropical Tiger Sharks (4 — patrolling deep outer channels outside all 8 karst islands & lagoons!)
	{ center = Vector3.new(-2520, -0.45, -180),  radius = 44, speed = 0.54, angle = 0.5, species = "TigerShark" },
	{ center = Vector3.new(-2760, -0.45, -1320), radius = 46, speed = -0.56, angle = 2.2, species = "TigerShark" },
	{ center = Vector3.new(-4420, -0.45, -960),  radius = 44, speed = 0.55, angle = 3.9, species = "TigerShark" },
	{ center = Vector3.new(-3320, -0.45, 760),   radius = 46, speed = -0.54, angle = 5.1, species = "TigerShark" },

	-- Trading Island & Southern Shoals Bull Sharks (4 — patrolling deep outer approaches clear of harbor & beaches!)
	{ center = Vector3.new(1860, -0.45, 2220), radius = 40, speed = 0.58, angle = 0.9, species = "BullShark" },
	{ center = Vector3.new(2340, -0.45, 2640), radius = 42, speed = -0.56, angle = 2.6, species = "BullShark" },
	{ center = Vector3.new(1380, -0.45, 2680), radius = 42, speed = 0.58, angle = 4.3, species = "BullShark" },
	{ center = Vector3.new(1860, -0.45, 3080), radius = 44, speed = -0.55, angle = 5.6, species = "BullShark" },
} :: { PatrolOrbitSpec }

SharkNavigation.ISLAND_LAND_BOXES = ISLAND_LAND_BOXES

return SharkNavigation
