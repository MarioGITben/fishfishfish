--!strict

-- Server-authoritative Boat Spawning, Butter-Smooth Physics, Obstacle-Free Visibility-Graph Auto-Sail,
-- Passenger Protection, and Automatic Harbor Redocking on Player Death.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local BoatsConfig = require(Shared.Config.Boats)
local Progression = require(Shared.Config.Progression)
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local MazeConfig = require(Shared.Config.MazeConfig)
local ShipwrightsConfig = require(Shared.Config.Shipwrights)
local StationsConfig = require(Shared.Config.Stations)
local BoatBuilder = require(Shared.Util.BoatBuilder)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local ShopService = require(script.Parent.ShopService)
local CoralBayService = require(script.Parent.CoralBayService)
local RodToolService = require(script.Parent.RodToolService)

export type LandBox = {
	name: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

type BoatRecord = {
	owner: Player,
	plotId: number,
	boatId: string,
	model: Model,
	driverSeat: VehicleSeat,
	allSeats: { BasePart },
	linVel: LinearVelocity?,
	alignOri: AlignOrientation?,
	wakeTrail: Trail?,
	location: "Home" | "CoralBay" | "MythicZone" | "MessinaStraits" | "ElNido" | "TradingIsland" | "Sailing" | "Exploring",
	mode: "Idle" | "Manual" | "AutoSail",
	sailToken: number,
	currentSpeed: number,
	currentTurnRate: number,
	currentYaw: number,
	currentRoll: number,
	currentPitch: number,
	manualOverrideHold: number,
	boardingLockUntil: number,
	boardingToken: number,
	suppressDismountPivotUntil: number,
	nextNetOwnerCheckAt: number,
	seatedAtByPlayer: { [Player]: number },
	seatImmunityUntil: { [Player]: number },
	eyeStuckSeconds: number,
	eyeDeathPending: boolean,
}

local BoatService = {}

local boatsFolder: Folder
local boatByOwner: { [Player]: BoatRecord } = {}
local boatByRider: { [Player]: BoatRecord } = {}
local swimmerEyeStuck: { [Player]: number } = {}
local pendingWhirlpoolRespawn: { [Player]: { cf: CFrame, islandName: string } } = {}

local WATER_Y = 0.85

-- Exact padded world land exclusion boxes measured from Studio Workspace geometry
-- (HarborWorld + Plots, CoralBayIsland, MythicZoneIsland) so Auto-Sail NEVER cuts through land or piers!
local LAND_BOXES: { LandBox } = {
	{ name = "Harbor", minX = -455, maxX = 175, minZ = -102, maxZ = 108 },
	{ name = "CoralBay", minX = -308, maxX = 8, minZ = 582, maxZ = 788 },
	{ name = "MythicZone", minX = 86, maxX = 294, minZ = 658, maxZ = 864 },
	{ name = "CapoPeloro", minX = 3300, maxX = 4020, minZ = -4550, maxZ = -4090 },
	{ name = "CalabriaCliffs", minX = 4070, maxX = 4770, minZ = -3990, maxZ = -3570 },
	{ name = "AeolianIsland", minX = 4250, maxX = 4870, minZ = -4910, maxZ = -4370 },
}
for _, spec in ipairs(IslandRegistry.List) do
	if spec.landBox then
		table.insert(LAND_BOXES, spec.landBox)
	end
end
BoatService.LAND_BOXES = LAND_BOXES

local CORNER_PAD = 18

local function extractYaw(cf: CFrame): number
	local lv = cf.LookVector
	return math.atan2(-lv.X, -lv.Z)
end

local function wrapAngle(a: number): number
	while a > math.pi do
		a -= math.pi * 2
	end
	while a < -math.pi do
		a += math.pi * 2
	end
	return a
end

local function lerpAngle(cur: number, target: number, alpha: number): number
	local diff = wrapAngle(target - cur)
	return wrapAngle(cur + diff * math.clamp(alpha, 0, 1))
end

local function pointInBox(p: Vector3, box: LandBox, eps: number?): boolean
	local e = eps or 0
	return p.X > (box.minX + e) and p.X < (box.maxX - e) and p.Z > (box.minZ + e) and p.Z < (box.maxZ - e)
end

-- Exact 2D slab-method line segment vs AABB intersection test (returns true if segment enters box interior).
local function segmentIntersectsBox(a: Vector3, b: Vector3, box: LandBox): boolean
	local dx = b.X - a.X
	local dz = b.Z - a.Z
	local tMin = 0.0
	local tMax = 1.0

	if math.abs(dx) < 1e-6 then
		if a.X <= box.minX or a.X >= box.maxX then
			return false
		end
	else
		local invD = 1 / dx
		local t1 = (box.minX - a.X) * invD
		local t2 = (box.maxX - a.X) * invD
		if t1 > t2 then
			t1, t2 = t2, t1
		end
		tMin = math.max(tMin, t1)
		tMax = math.min(tMax, t2)
		if tMin >= tMax then
			return false
		end
	end

	if math.abs(dz) < 1e-6 then
		if a.Z <= box.minZ or a.Z >= box.maxZ then
			return false
		end
	else
		local invD = 1 / dz
		local t1 = (box.minZ - a.Z) * invD
		local t2 = (box.maxZ - a.Z) * invD
		if t1 > t2 then
			t1, t2 = t2, t1
		end
		tMin = math.max(tMin, t1)
		tMax = math.min(tMax, t2)
		if tMin >= tMax then
			return false
		end
	end

	return tMax > tMin and tMax > 0.001 and tMin < 0.999
end

function BoatService.segmentHitsLandBox(a: Vector3, b: Vector3): boolean
	for _, box in ipairs(LAND_BOXES) do
		if segmentIntersectsBox(a, b, box) then
			return true
		end
	end
	return false
end

-- Pushes a position that sits inside a padded land box out to the nearest open-water perimeter point.
local function pushOutsideLandBoxes(pos: Vector3, pad: number): Vector3
	local x, z = pos.X, pos.Z
	for _, box in ipairs(LAND_BOXES) do
		if x > box.minX and x < box.maxX and z > box.minZ and z < box.maxZ then
			local dLeft = math.abs(x - box.minX)
			local dRight = math.abs(box.maxX - x)
			local dNorth = math.abs(z - box.minZ)
			local dSouth = math.abs(box.maxZ - z)
			local best = math.min(dLeft, dRight, dNorth, dSouth)
			if best == dNorth then
				z = box.minZ - pad
			elseif best == dSouth then
				z = box.maxZ + pad
			elseif best == dLeft then
				x = box.minX - pad
			else
				x = box.maxX + pad
			end
		end
	end
	return Vector3.new(x, WATER_Y, z)
end

-- Pure, unit-testable obstacle-free Visibility-Graph + Dijkstra sea-lane router!
-- Guarantees every open-ocean segment between berth/dock approaches has ZERO land-box intersections.
function BoatService.computeSafeRoute(
	startPos: Vector3,
	endPos: Vector3,
	plotId: number,
	destination: "CoralBay" | "MythicZone" | "Home",
	startLocation: string?
): { Vector3 }
	local s0 = Vector3.new(startPos.X, WATER_Y, startPos.Z)
	local e0 = Vector3.new(endPos.X, WATER_Y, endPos.Z)

	-- 1. Compute perpendicular dock exit point (strictly outside its own land box)
	local startApproach: Vector3
	if startLocation == "Home" then
		local exitZ = if plotId <= 4 then -124 else 128
		startApproach = Vector3.new(s0.X, WATER_Y, exitZ)
	elseif startLocation == "CoralBay" then
		startApproach = Vector3.new(s0.X, WATER_Y, 558)
	elseif startLocation == "MythicZone" then
		startApproach = Vector3.new(s0.X, WATER_Y, 634)
	else
		startApproach = pushOutsideLandBoxes(s0, CORNER_PAD)
	end

	-- 2. Compute perpendicular destination dock approach point (strictly outside its land box)
	local endApproach: Vector3
	if destination == "Home" then
		local appZ = if plotId <= 4 then -124 else 128
		endApproach = Vector3.new(e0.X, WATER_Y, appZ)
	elseif destination == "CoralBay" then
		endApproach = Vector3.new(e0.X, WATER_Y, 558)
	else
		endApproach = Vector3.new(e0.X, WATER_Y, 634)
	end

	-- 3. Build compact open-water visibility graph (startApproach + endApproach + 12 box corners + 4 sea-lane junctions)
	local nodes: { Vector3 } = { startApproach, endApproach }
	for _, box in ipairs(LAND_BOXES) do
		local corners = {
			Vector3.new(box.minX - CORNER_PAD, WATER_Y, box.minZ - CORNER_PAD),
			Vector3.new(box.maxX + CORNER_PAD, WATER_Y, box.minZ - CORNER_PAD),
			Vector3.new(box.minX - CORNER_PAD, WATER_Y, box.maxZ + CORNER_PAD),
			Vector3.new(box.maxX + CORNER_PAD, WATER_Y, box.maxZ + CORNER_PAD),
		}
		for _, c in ipairs(corners) do
			local blocked = false
			for _, other in ipairs(LAND_BOXES) do
				if pointInBox(c, other, -1) then
					blocked = true
					break
				end
			end
			if not blocked then
				table.insert(nodes, c)
			end
		end
	end
	-- Add helpful mid-channel sea-lane waypoints between Coral Bay & Mythic Zone and north/south channels
	table.insert(nodes, Vector3.new(47, WATER_Y, 630))
	table.insert(nodes, Vector3.new(47, WATER_Y, 745))
	table.insert(nodes, Vector3.new(205, WATER_Y, 130))
	table.insert(nodes, Vector3.new(-150, WATER_Y, 540))

	local n = #nodes
	local dist: { number } = table.create(n, math.huge)
	local prev: { number } = table.create(n, 0)
	local visited: { boolean } = table.create(n, false)
	dist[1] = 0

	for _ = 1, n do
		local u = 0
		local bestD = math.huge
		for i = 1, n do
			if not visited[i] and dist[i] < bestD then
				bestD = dist[i]
				u = i
			end
		end
		if u == 0 or u == 2 then
			break
		end
		visited[u] = true
		local pu = nodes[u]
		for v = 1, n do
			if not visited[v] then
				local pv = nodes[v]
				local segLen = (pv - pu).Magnitude
				if dist[u] + segLen < dist[v] and not BoatService.segmentHitsLandBox(pu, pv) then
					dist[v] = dist[u] + segLen
					prev[v] = u
				end
			end
		end
	end

	-- 4. Reconstruct full smooth waypoint list: s0 -> [dijkstra path] -> e0
	local middle: { Vector3 } = {}
	if prev[2] ~= 0 or dist[2] < math.huge then
		local cur = 2
		while cur ~= 0 do
			table.insert(middle, 1, nodes[cur])
			cur = prev[cur]
		end
	else
		-- Ultra-safe fallback via open East Channel if ever unreachable
		middle = {
			startApproach,
			Vector3.new(205, WATER_Y, startApproach.Z),
			Vector3.new(205, WATER_Y, endApproach.Z),
			endApproach,
		}
	end

	local route: { Vector3 } = { s0 }
	local function appendIfFar(pt: Vector3)
		local last = route[#route]
		if (pt - last).Magnitude >= 4.0 then
			table.insert(route, pt)
		end
	end
	for _, pt in ipairs(middle) do
		appendIfFar(pt)
	end
	appendIfFar(e0)
	return route
end

local function getBerthCFrame(plotId: number, boatId: string?): CFrame
	local baseCF = CFrame.new(-48, WATER_Y, 64) * CFrame.Angles(0, math.pi, 0)
	local plot = PlotService.getPlotById(plotId)
	if plot then
		local berth = plot:FindFirstChild("BoatBerth", true)
		if berth and berth:IsA("BasePart") then
			baseCF = CFrame.new(berth.Position.X, WATER_Y, berth.Position.Z) * (berth.CFrame - berth.CFrame.Position)
		end
	end
	-- Hug the wooden pier edge cleanly (~2 studs mooring clearance) so players board directly from dry wood!
	local fwdClear = if boatId == "RoyalSchooner"
		then 13.9
		elseif boatId == "SolarYacht" then 9.0
		elseif boatId == "Trawler" then 7.5
		elseif boatId == "Motorboat" then 6.0
		else 4.5
	local spawnPos = (baseCF * CFrame.new(0, 0, -fwdClear)).Position
	return CFrame.new(spawnPos.X, WATER_Y, spawnPos.Z) * CFrame.Angles(0, -math.rad(90), 0)
end

local function getIslandParkingCFrame(plotId: number): CFrame
	local island = workspace:FindFirstChild("CoralBayIsland")
	local dock = if island then island:FindFirstChild("IslandBoatParking", true) else nil
	local basePos = if dock and dock:IsA("BasePart") then dock.Position else Vector3.new(-150, WATER_Y, 616)
	local slotOffsetX = ((plotId - 4.5) * 24.0)
	return CFrame.new(basePos.X + slotOffsetX, WATER_Y, basePos.Z)
end

local function isNearCoralBayDock(pos: Vector3): boolean
	local island = workspace:FindFirstChild("CoralBayIsland")
	local dock = if island then island:FindFirstChild("IslandBoatParking", true) else nil
	if dock and dock:IsA("BasePart") then
		return math.abs(pos.X - dock.Position.X) <= 135 and math.abs(pos.Z - (dock.Position.Z + 40)) <= 95
	end
	return pos.Z >= 580 and pos.X < 30
end

local function getMythicParkingCFrame(plotId: number): CFrame
	local island = workspace:FindFirstChild("MythicZoneIsland")
	local dock = if island then island:FindFirstChild("MythicBoatParking", true) else nil
	local basePos = if dock and dock:IsA("BasePart") then dock.Position else Vector3.new(190, WATER_Y, 696)
	local slotOffsetX = ((plotId - 4.5) * 24.0)
	return CFrame.new(basePos.X + slotOffsetX, WATER_Y, basePos.Z)
end

local function isNearMythicZoneDock(pos: Vector3): boolean
	local island = workspace:FindFirstChild("MythicZoneIsland")
	local dock = if island then island:FindFirstChild("MythicBoatParking", true) else nil
	if dock and dock:IsA("BasePart") then
		return math.abs(pos.X - dock.Position.X) <= 115 and math.abs(pos.Z - (dock.Position.Z + 45)) <= 100
	end
	return pos.X >= 75 and pos.Z >= 650
end

local function isNearMessinaZone(pos: Vector3): boolean
	local c = ZonesConfig.MessinaStraits.Center
	return math.abs(pos.X - c.X) <= (ZonesConfig.MessinaStraits.BasinHalfX or 950)
		and math.abs(pos.Z - c.Z) <= (ZonesConfig.MessinaStraits.BasinHalfZ or 950)
end

local function syncRiderUI(player: Player, rec: BoatRecord?, isSeated: boolean)
	if not player.Parent then
		return
	end
	if not isSeated or not rec then
		Net.get("BoatStateSync"):FireClient(player, { seated = false })
		return
	end
	local boatInfo = BoatsConfig.ById[rec.boatId]
	Net.get("BoatStateSync"):FireClient(player, {
		seated = true,
		isDriver = (rec.owner == player),
		ownerName = rec.owner.DisplayName,
		boatId = rec.boatId,
		boatName = if boatInfo then boatInfo.displayName else rec.boatId,
		location = rec.location,
		lightsOn = rec.model:GetAttribute("LightsOn") == true,
	})
end

-- Pure, unit-tested boat deck check (works identically for boat owner AND co-op friend passengers!)
-- Tight deck bounds (rel.Y >= 1.15) ensure players who drop into open water right beside their boat immediately lose OnBoat!
function BoatService.isPointOnBoatDeck(hullCF: CFrame, hullSize: Vector3, worldPos: Vector3): boolean
	local rel = hullCF:PointToObjectSpace(worldPos)
	local half = hullSize * 0.5
	return math.abs(rel.X) <= (half.X + 0.65)
		and math.abs(rel.Z) <= (half.Z + 0.75)
		and rel.Y >= 1.15
		and rel.Y <= 38.0
end

-- Returns the BoatRecord a player is currently riding OR standing on (owner OR friend passenger on ANY boat!)
function BoatService.findBoatForPlayer(player: Player): BoatRecord?
	local seatedRec = boatByRider[player]
	if seatedRec and seatedRec.model.Parent and seatedRec.model.PrimaryPart then
		return seatedRec
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return nil
	end
	for _, rec in pairs(boatByOwner) do
		local hull = rec.model.PrimaryPart
		if rec.model.Parent and hull and BoatService.isPointOnBoatDeck(hull.CFrame, hull.Size, hrp.Position) then
			return rec
		end
	end
	return nil
end

function BoatService.isPlayerOnAnyBoat(player: Player): boolean
	return BoatService.findBoatForPlayer(player) ~= nil
end

-- Collects EVERY player aboard a boat (both seated riders AND friends standing on deck!)
local function getAllAboardPlayers(rec: BoatRecord): { Player }
	local seen: { [Player]: boolean } = {}
	local out: { Player } = {}
	for _, seat in ipairs(rec.allSeats) do
		local occ = seat.Occupant
		if occ and occ.Parent then
			local p = Players:GetPlayerFromCharacter(occ.Parent)
			if p and not seen[p] then
				seen[p] = true
				table.insert(out, p)
			end
		end
	end
	local hull = rec.model.PrimaryPart
	if hull and rec.model.Parent then
		for _, p in ipairs(Players:GetPlayers()) do
			if not seen[p] then
				local ch = p.Character
				local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp and BoatService.isPointOnBoatDeck(hull.CFrame, hull.Size, hrp.Position) then
					seen[p] = true
					table.insert(out, p)
				end
			end
		end
	end
	return out
end

local function getSeatedPlayers(rec: BoatRecord): { Player }
	local riders = {}
	for _, seat in ipairs(rec.allSeats) do
		local occ = seat.Occupant
		if occ and occ.Parent then
			local p = Players:GetPlayerFromCharacter(occ.Parent)
			if p then
				table.insert(riders, p)
			end
		end
	end
	return riders
end

local function unseatAll(rec: BoatRecord)
	for _, seat in ipairs(rec.allSeats) do
		local occ = seat.Occupant
		if occ then
			occ.Sit = false
			if occ.Parent then
				occ.Parent:SetAttribute("OnBoat", false)
				occ.Parent:SetAttribute("DrivingBoat", false)
				local p = Players:GetPlayerFromCharacter(occ.Parent)
				if p then
					boatByRider[p] = nil
					syncRiderUI(p, nil, false)
				end
			end
		end
		local sw = seat:FindFirstChild("SeatWeld")
		if sw then
			sw:Destroy()
		end
	end
end

local function destroyBoat(owner: Player)
	local rec = boatByOwner[owner]
	if not rec then
		return
	end
	rec.sailToken += 1
	unseatAll(rec)
	if rec.model.Parent then
		rec.model:Destroy()
	end
	boatByOwner[owner] = nil
	owner:SetAttribute("ActiveBoatId", "")
end

function BoatService.despawnBoatForPlayer(owner: Player): boolean
	local hadBoat = (boatByOwner[owner] ~= nil)
	destroyBoat(owner)
	return hadBoat
end

local function countIslandVisitors(): number
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if DataService.isOnCoralBay(p) then
			count += 1
		end
	end
	return count
end

-- Build shared RaycastParams ignoring the boat itself, all player boats, and all characters.
local function makeBoatRayParams(boatModel: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { boatModel }
	if boatsFolder then
		table.insert(ignore, boatsFolder)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	return params
end

-- Full-hull 5-point open-water clearance probe (center, bow, stern, port-bow, starboard-bow)!
local function isBoatWaterClear(boatModel: Model, cf: CFrame): boolean
	local pos = cf.Position
	local ob = ZonesConfig.OceanBounds
	if pos.X < ob.minX or pos.X > ob.maxX or pos.Z < ob.minZ or pos.Z > ob.maxZ then
		return false
	end
	if IslandRegistry.getLockedIslandAt(pos) ~= nil then
		return false
	end

	local primary = boatModel.PrimaryPart
	local halfW = if primary then primary.Size.X * 0.45 else 3.2
	local halfL = if primary then primary.Size.Z * 0.48 else 6.0

	local params = makeBoatRayParams(boatModel)
	local offsets = {
		Vector3.new(0, 0, 0),
		Vector3.new(0, 0, -halfL),
		Vector3.new(0, 0, halfL * 0.85),
		Vector3.new(-halfW, 0, -halfL * 0.65),
		Vector3.new(halfW, 0, -halfL * 0.65),
	}

	for _, off in ipairs(offsets) do
		local pt = cf:PointToWorldSpace(off)
		local hit = workspace:Raycast(Vector3.new(pt.X, 14, pt.Z), Vector3.new(0, -13.2, 0), params)
		if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
			return false
		end
	end
	return true
end

-- Live forward lookahead probe for Auto-Sail (catches any unexpected part/pier/buoy ahead!).
local function isForwardPathBlocked(boatModel: Model, pos: Vector3, dirUnit: Vector3, lookDist: number): boolean
	local params = makeBoatRayParams(boatModel)
	local origin = Vector3.new(pos.X, 3.2, pos.Z)
	local hit = workspace:Raycast(origin, dirUnit * lookDist, params)
	if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
		return true
	end
	local ahead = pos + dirUnit * (lookDist * 0.72)
	local downHit = workspace:Raycast(Vector3.new(ahead.X, 14, ahead.Z), Vector3.new(0, -13.2, 0), params)
	if downHit and downHit.Instance:IsA("BasePart") and downHit.Instance.CanCollide and downHit.Instance.Transparency < 0.95 then
		return true
	end
	return false
end

local function setBoatSpeedVisuals(rec: BoatRecord, speed: number)
	local hull = rec.model.PrimaryPart
	if hull then
		local knots = math.floor(math.abs(speed) * 0.58 + 0.5)
		if hull:GetAttribute("SpeedKnots") ~= knots then
			hull:SetAttribute("SpeedKnots", knots)
		end
	end
	if rec.wakeTrail and rec.wakeTrail.Parent then
		rec.wakeTrail.Enabled = math.abs(speed) > 4.5
	end
end

local function zeroBoatAssemblyVelocities(model: Model, hull: BasePart)
	hull.AssemblyLinearVelocity = Vector3.zero
	hull.AssemblyAngularVelocity = Vector3.zero
	for _, ch in ipairs(model:GetChildren()) do
		if ch:IsA("BasePart") then
			ch.AssemblyLinearVelocity = Vector3.zero
			ch.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function setBoatPhysicsMode(rec: BoatRecord, mode: "Idle" | "Manual" | "AutoSail")
	if rec.mode == mode then
		return
	end
	rec.mode = mode
	rec.model:SetAttribute("BoatMode", mode)
	local hull = rec.model.PrimaryPart
	if not hull then
		return
	end

	if mode == "Idle" then
		if rec.linVel then
			rec.linVel.VectorVelocity = Vector3.zero
			rec.linVel.Enabled = false
		end
		if rec.alignOri then
			rec.alignOri.Enabled = false
		end
		-- Anchor FIRST so ownership reverts to Server, THEN zero AssemblyLinearVelocity on hull + all deck colliders
		-- so Roblox NEVER turns an anchored moving boat into a permanent conveyor belt!
		hull.Anchored = true
		zeroBoatAssemblyVelocities(rec.model, hull)
		task.defer(function()
			if rec.model.Parent and hull.Parent and hull.Anchored then
				zeroBoatAssemblyVelocities(rec.model, hull)
			end
		end)
	elseif mode == "Manual" then
		if os.clock() >= (rec.boardingLockUntil or 0) then
			hull.Anchored = false
		end
		if rec.alignOri then
			rec.alignOri.CFrame = CFrame.Angles(0, extractYaw(hull.CFrame), 0)
			rec.alignOri.Enabled = true
		end
		if rec.linVel then
			rec.linVel.VectorVelocity = Vector3.zero
			rec.linVel.Enabled = true
		end
		if not hull.Anchored then
			pcall(function()
				hull:SetNetworkOwner(rec.owner)
			end)
		end
	elseif mode == "AutoSail" then
		hull.Anchored = false
		pcall(function()
			hull:SetNetworkOwner(nil)
		end)
		if rec.alignOri then
			rec.alignOri.CFrame = CFrame.Angles(0, extractYaw(hull.CFrame), 0)
			rec.alignOri.Enabled = true
		end
		if rec.linVel then
			rec.linVel.VectorVelocity = Vector3.zero
			rec.linVel.Enabled = true
		end
	end
end

function BoatService.spawnBoatForPlayer(
	owner: Player,
	boatId: string,
	isFirstPurchase: boolean?,
	overrideCF: CFrame?,
	overrideLocation: ("Home" | "CoralBay" | "MythicZone" | "MessinaStraits" | "ElNido" | "TradingIsland" | "Sailing" | "Exploring")?
)
	local plotId = PlotService.getPlotId(owner)
	if not plotId and not overrideCF then
		return
	end

	destroyBoat(owner)

	local berthCF = overrideCF or getBerthCFrame(plotId or 1, boatId)
	local boatInfo = BoatsConfig.ById[boatId] or BoatsConfig.List[1]
	local model = BoatBuilder.build(boatId, berthCF)
	model.Name = "Boat_" .. tostring(owner.UserId)
	model:SetAttribute("OwnerUserId", owner.UserId)
	model:SetAttribute("BoatId", boatId)
	model:SetAttribute("PlotId", plotId or 0)
	model:SetAttribute("BoatMode", "Idle")
	model:SetAttribute("MaxFwdSpeed", boatInfo.speed * 0.92)
	model:SetAttribute("MaxRevSpeed", boatInfo.speed * 0.42)
	model:SetAttribute("LightsOn", workspace:GetAttribute("IsNightTide") == true)
	model:SetAttribute("LightsManualOverride", false)
	owner:SetAttribute("ActiveBoatId", boatId)
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
		model:AddPersistentPlayer(owner)
	end)
	model.Parent = boatsFolder

	local driverSeat = model:FindFirstChild("DriverSeat") :: VehicleSeat
	local allSeats: { BasePart } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			table.insert(allSeats, d)
		end
	end
	local primary = model.PrimaryPart
	local linVel = if primary then primary:FindFirstChild("BoatLinVel") :: LinearVelocity? else nil
	local alignOri = if primary then primary:FindFirstChild("BoatAlignOri") :: AlignOrientation? else nil
	local wakeTrail = if primary then primary:FindFirstChild("BoatWakeTrail") :: Trail? else nil

	local rec: BoatRecord = {
		owner = owner,
		plotId = plotId or 0,
		boatId = boatId,
		model = model,
		driverSeat = driverSeat,
		allSeats = allSeats,
		linVel = linVel,
		alignOri = alignOri,
		wakeTrail = wakeTrail,
		location = overrideLocation or "Home",
		mode = "Idle",
		sailToken = 0,
		currentSpeed = 0,
		currentTurnRate = 0,
		currentYaw = extractYaw(berthCF),
		currentRoll = 0,
		currentPitch = 0,
		manualOverrideHold = 0,
		boardingLockUntil = 0,
		boardingToken = 0,
		suppressDismountPivotUntil = 0,
		nextNetOwnerCheckAt = 0,
		seatedAtByPlayer = {},
		seatImmunityUntil = {},
		eyeStuckSeconds = 0,
		eyeDeathPending = false,
	}
	boatByOwner[owner] = rec
	setBoatSpeedVisuals(rec, 0)

	-- Track server-only OnBoat & DrivingBoat attributes on every seat (hide held items while driving + clean deck dismount!)
	local preDriveHeldByPlayer: { [Player]: { kind: "Rod" | "Fish" | "Empty", fishUid: string? } } = {}
	for _, seat in ipairs(allSeats) do
		local currentOccupantPlayer: Player? = nil
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local occ = seat.Occupant
			if occ and occ.Parent then
				local p = Players:GetPlayerFromCharacter(occ.Parent)
				if p then
					if seat == driverSeat and p ~= owner then
						occ.Sit = false
						return
					end
					if os.clock() < (rec.seatImmunityUntil[p] or 0) and os.clock() > (rec.boardingLockUntil or 0) then
						occ.Sit = false
						return
					end
					currentOccupantPlayer = p
					boatByRider[p] = rec
					rec.seatedAtByPlayer[p] = os.clock()
					occ.Parent:SetAttribute("OnBoat", true)
					if seat == driverSeat then
						-- Snapshot currently held hand item (Rod or Flex Fish) and hide it cleanly while driving!
						local heldTool = occ.Parent:FindFirstChildOfClass("Tool")
						if heldTool then
							local fUid = heldTool:GetAttribute("FlexFishUid")
							if type(fUid) == "string" and fUid ~= "" then
								preDriveHeldByPlayer[p] = { kind = "Fish", fishUid = fUid }
							else
								preDriveHeldByPlayer[p] = { kind = "Rod", fishUid = nil }
							end
						else
							preDriveHeldByPlayer[p] = { kind = "Empty", fishUid = nil }
						end
						occ.Parent:SetAttribute("DrivingBoat", true)
						RodToolService.unequipHandTools(p)
						if p == owner and rec.location ~= "Sailing" then
							if os.clock() >= rec.boardingLockUntil and primary then
								-- Direct walk-onto-seat boarding: briefly anchor & flat-level hull so player walk momentum never jerks the boat!
								local savedYaw = extractYaw(primary.CFrame)
								local savedFlatCF = CFrame.new(primary.Position.X, WATER_Y, primary.Position.Z) * CFrame.Angles(0, savedYaw, 0)
								rec.boardingLockUntil = os.clock() + 0.14
								rec.boardingToken += 1
								local myBoardToken = rec.boardingToken
								primary.Anchored = true
								zeroBoatAssemblyVelocities(rec.model, primary)
								setBoatPhysicsMode(rec, "Manual")
								task.delay(0.12, function()
									if rec.boardingToken ~= myBoardToken then
										return
									end
									if rec.model.Parent and primary.Parent then
										rec.model:PivotTo(savedFlatCF)
										primary.AssemblyLinearVelocity = Vector3.zero
										primary.AssemblyAngularVelocity = Vector3.zero
										rec.currentYaw = savedYaw
										if rec.alignOri then
											rec.alignOri.CFrame = CFrame.Angles(0, savedYaw, 0)
											rec.alignOri.Enabled = true
										end
										if rec.linVel then
											rec.linVel.VectorVelocity = Vector3.zero
											rec.linVel.Enabled = true
										end
										rec.boardingLockUntil = 0
										if rec.driverSeat.Occupant ~= nil then
											primary.Anchored = false
											pcall(function()
												primary:SetNetworkOwner(rec.owner)
											end)
										end
									end
								end)
							else
								setBoatPhysicsMode(rec, "Manual")
							end
						end
					end
					syncRiderUI(p, rec, true)
				end
			else
				if currentOccupantPlayer then
					local prev = currentOccupantPlayer
					currentOccupantPlayer = nil
					rec.seatImmunityUntil[prev] = os.clock() + 1.2
					if boatByRider[prev] == rec then
						boatByRider[prev] = nil
					end
					local prevChar = prev.Character
					if prevChar then
						prevChar:SetAttribute("OnBoat", false)
						if seat == driverSeat then
							prevChar:SetAttribute("DrivingBoat", false)
							-- Safe deck dismount: keep avatar cleanly on top of upper helm deck (Quarterdeck/Flybridge) or MainDeckCollider!
							local hrp = prevChar:FindFirstChild("HumanoidRootPart")
							local deck = rec.model:FindFirstChild("WalkableQuarterdeckFloor")
								or rec.model:FindFirstChild("WalkableFlybridgeFloor")
								or rec.model:FindFirstChild("WalkableMainDeckCollider")
							if hrp and hrp:IsA("BasePart") and deck and deck:IsA("BasePart") then
								task.defer(function()
									if os.clock() < (rec.suppressDismountPivotUntil or 0) then
										return
									end
									if not prevChar.Parent or not hrp.Parent or not deck.Parent then
										return
									end
									local hum = prevChar:FindFirstChildOfClass("Humanoid")
									if hum and hum.SeatPart == nil then
										-- At Home berth, step the player cleanly onto the dry wooden pier!
										if rec.location == "Home" then
											local plot = PlotService.getPlotById(rec.plotId)
											local berth = if plot then plot:FindFirstChild("BoatBerth", true) else nil
											if berth and berth:IsA("BasePart") then
												prevChar:PivotTo(CFrame.new(berth.Position.X, berth.Position.Y + 4.2, berth.Position.Z))
												hrp.AssemblyLinearVelocity = Vector3.zero
												return
											end
										end
										local rel = deck.CFrame:PointToObjectSpace(hrp.Position)
										local halfX = math.max(0.5, deck.Size.X * 0.5 - 1.1)
										local halfZ = math.max(0.5, deck.Size.Z * 0.5 - 1.4)
										local clampedX = math.clamp(rel.X, -halfX, halfX)
										local clampedZ = math.clamp(rel.Z, -halfZ, halfZ)
										local safeY = deck.Size.Y * 0.5 + 3.1
										local safePos = (deck.CFrame * CFrame.new(clampedX, safeY, clampedZ)).Position
										hrp.CFrame = CFrame.new(safePos, safePos + deck.CFrame.LookVector)
										hrp.AssemblyLinearVelocity = Vector3.zero
										hrp.AssemblyAngularVelocity = Vector3.zero
									end
								end)
							end
							-- Restore the player's previously held Rod or Flex Fish when exiting the helm!
							local snap = preDriveHeldByPlayer[prev]
							preDriveHeldByPlayer[prev] = nil
							task.defer(function()
								if not prev.Parent or not prev.Character or prev.Character:GetAttribute("DrivingBoat") == true then
									return
								end
								if snap and snap.kind == "Fish" and type(snap.fishUid) == "string" then
									RodToolService.equipFlexFish(prev, snap.fishUid)
								elseif not snap or snap.kind == "Rod" then
									RodToolService.giveEquippedRod(prev)
								end
							end)
						end
					end
					syncRiderUI(prev, nil, false)
				end
			end
		end)
	end

	-- Wire BoardBoatPrompt on the boat
	local prompt = model.PrimaryPart and model.PrimaryPart:FindFirstChild("BoardBoatPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(triggerPlayer)
			BoatService.boardBoat(triggerPlayer, rec)
		end)
	end

	Net.get("BoatDropped"):FireClient(owner, {
		boatId = boatId,
		berthPos = berthCF.Position,
		isFirstPurchase = isFirstPurchase == true,
	})
end

function BoatService.boardBoat(player: Player, targetRec: BoatRecord?)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hum or not hrp or hum.Health <= 0 then
		return
	end

	-- Resolve target boat: explicit prompt boat -> player's own nearby boat (scaled by boat size for open-water berths) -> nearest friend's boat within 34 studs!
	local ownRec = boatByOwner[player]
	local ownBoardDist = if ownRec and ownRec.boatId == "RoyalSchooner"
		then 78
		elseif ownRec and (ownRec.boatId == "SolarYacht" or ownRec.boatId == "Trawler") then 56
		else 44
	local FRIEND_BOARD_DIST = 34
	local rec = targetRec
	if not rec then
		if ownRec and ownRec.model.Parent and ownRec.model.PrimaryPart then
			if (hrp.Position - ownRec.model.PrimaryPart.Position).Magnitude <= ownBoardDist then
				rec = ownRec
			end
		end
		if not rec then
			local bestDist = FRIEND_BOARD_DIST
			for _, candidate in pairs(boatByOwner) do
				local hull = candidate.model.PrimaryPart
				if candidate.model.Parent and hull then
					local d = (hrp.Position - hull.Position).Magnitude
					if d <= bestDist then
						bestDist = d
						rec = candidate
					end
				end
			end
		end
	end

	if not rec or not rec.model.Parent then
		return
	end

	local primary = rec.model.PrimaryPart
	local maxBoardDist = if player == rec.owner then ownBoardDist else FRIEND_BOARD_DIST
	if not primary or (hrp.Position - primary.Position).Magnitude > maxBoardDist then
		Net.get("ActionError"):FireClient(player, { code = "TooFarBoat", message = "Walk closer to a Boat to board!" })
		return
	end

	local function seatPlayerSafely(seat: Seat | VehicleSeat)
		local savedYaw = extractYaw(primary.CFrame)
		local savedFlatCF = CFrame.new(primary.Position.X, WATER_Y, primary.Position.Z) * CFrame.Angles(0, savedYaw, 0)
		-- Lock boarding for 0.14s so synchronous Occupant signal never unanchors HullBase mid-SeatWeld!
		rec.boardingLockUntil = os.clock() + 0.14
		rec.boardingToken += 1
		local myBoardToken = rec.boardingToken
		rec.seatedAtByPlayer[player] = os.clock()
		primary.Anchored = true
		primary.AssemblyLinearVelocity = Vector3.zero
		primary.AssemblyAngularVelocity = Vector3.zero

		-- Detach from any prior seat and clear orphaned SeatWeld before teleporting onto the target seat!
		if hum.Sit then
			hum.Sit = false
		end
		local oldWeld = seat:FindFirstChild("SeatWeld")
		if oldWeld then
			oldWeld:Destroy()
		end
		char:PivotTo(seat.CFrame * CFrame.new(0, 1.8, 0))
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero

		seat:Sit(hum)

		task.delay(0.12, function()
			if rec.boardingToken ~= myBoardToken then
				return
			end
			if rec.model.Parent and primary.Parent then
				rec.model:PivotTo(savedFlatCF)
				primary.AssemblyLinearVelocity = Vector3.zero
				primary.AssemblyAngularVelocity = Vector3.zero
				rec.currentYaw = savedYaw
				if rec.alignOri then
					rec.alignOri.CFrame = CFrame.Angles(0, savedYaw, 0)
				end
				rec.boardingLockUntil = 0
				local driverSeated = rec.driverSeat ~= nil and rec.driverSeat.Occupant ~= nil
				if rec.mode == "Manual" or rec.mode == "AutoSail" or driverSeated then
					primary.Anchored = false
					if rec.linVel then
						rec.linVel.Enabled = true
					end
					if rec.alignOri then
						rec.alignOri.Enabled = true
					end
					if rec.mode == "Manual" or driverSeated then
						pcall(function()
							primary:SetNetworkOwner(rec.owner)
						end)
					end
				end
			end
		end)
	end

	if player == rec.owner then
		if rec.driverSeat.Occupant == nil then
			seatPlayerSafely(rec.driverSeat)
		elseif rec.driverSeat.Occupant == hum then
			-- Recovery refresh if client watchdog detected stale anchor/ownership while seated
			setBoatPhysicsMode(rec, "Manual")
			primary.Anchored = false
			if rec.linVel then
				rec.linVel.Enabled = true
			end
			if rec.alignOri then
				rec.alignOri.Enabled = true
			end
			pcall(function()
				primary:SetNetworkOwner(rec.owner)
			end)
		end
	else
		for _, seat in ipairs(rec.allSeats) do
			if seat ~= rec.driverSeat and seat.Occupant == nil then
				seatPlayerSafely(seat)
				return
			end
		end
		Net.get("ActionError"):FireClient(player, {
			code = "BoatSeatsFull",
			message = "Seats are full — jump onto the deck to ride & fish with your friends!",
		})
	end
end

function BoatService.sailBoat(player: Player, _destination: any)
	-- Auto-Sailing is intentionally disabled so players manually steer & explore the open sea!
	if not RateLimiter.allow(player, "SailBoat", 1.0) then
		return
	end
	Net.get("ActionError"):FireClient(player, {
		code = "ManualSailOnly",
		message = "Steer your boat manually to explore Deep Ocean, Coral Bay & Mythic Zone!",
	})
end

function BoatService._legacyAutoSailUnused(player: Player, destination: any)
	if not RateLimiter.allow(player, "SailBoat", 1.0) then
		return
	end
	if destination ~= "CoralBay" and destination ~= "MythicZone" and destination ~= "Home" then
		return
	end

	local rec = boatByOwner[player]
	if not rec or not rec.model.Parent or not rec.model.PrimaryPart then
		return
	end
	if rec.location == "Sailing" or rec.location == destination then
		return
	end

	local occ = rec.driverSeat.Occupant
	if not occ or not occ.Parent or Players:GetPlayerFromCharacter(occ.Parent) ~= player then
		return
	end

	if destination == "CoralBay" and countIslandVisitors() >= BoatsConfig.MaxIslandVisitors then
		Net.get("FishEscaped"):FireClient(player, { reason = "IslandFull" })
		return
	end
	if destination == "MythicZone" then
		local data = DataService.get(player)
		local pLevel = if data then data.level else 1
		local lockMsg = Progression.describeLock("Zone", "MythicZone", pLevel)
		if lockMsg then
			Net.get("ActionError"):FireClient(player, {
				code = "LevelLocked",
				message = "Mythic Zone " .. string.lower(lockMsg) .. "!",
			})
			return
		end
	end

	local boatInfo = BoatsConfig.ById[rec.boatId] or BoatsConfig.List[1]
	local cruiseSpeed = boatInfo.speed
	local curPos = Vector3.new(rec.model.PrimaryPart.Position.X, WATER_Y, rec.model.PrimaryPart.Position.Z)
	local targetCF = if destination == "CoralBay"
		then getIslandParkingCFrame(rec.plotId)
		elseif destination == "MythicZone" then getMythicParkingCFrame(rec.plotId)
		else getBerthCFrame(rec.plotId, rec.boatId)

	local waypoints = BoatService.computeSafeRoute(curPos, targetCF.Position, rec.plotId, destination, rec.location)

	rec.location = "Sailing"
	rec.manualOverrideHold = 0
	rec.sailToken += 1
	local myToken = rec.sailToken
	rec.currentYaw = extractYaw(rec.model.PrimaryPart.CFrame)
	setBoatPhysicsMode(rec, "AutoSail")

	for _, rider in ipairs(getSeatedPlayers(rec)) do
		syncRiderUI(rider, rec, true)
	end

	-- Butter-smooth obstacle-free physics Auto-Sail loop (unanchored LinearVelocity + AlignOrientation = native 60-144 FPS client interpolation!)
	task.spawn(function()
		local wpIdx = 2

		while wpIdx <= #waypoints do
			local dt = RunService.Heartbeat:Wait()
			local hull = rec.model.PrimaryPart
			if rec.sailToken ~= myToken or not rec.model.Parent or not hull then
				return
			end
			local pos = Vector3.new(hull.Position.X, WATER_Y, hull.Position.Z)

			-- Instant manual W/A/S/D override: if owner steers or throttles > 0.16s, hand off smoothly to client-owned manual helm!
			local seat = rec.driverSeat
			local driverOcc = seat and seat.Occupant
			if driverOcc and driverOcc.Parent and Players:GetPlayerFromCharacter(driverOcc.Parent) == player then
				if math.abs(seat.ThrottleFloat) > 0.28 or math.abs(seat.SteerFloat) > 0.28 then
					rec.manualOverrideHold += dt
					if rec.manualOverrideHold >= 0.16 then
						rec.sailToken += 1
						rec.location = "Exploring"
						setBoatPhysicsMode(rec, "Manual")
						for _, rider in ipairs(getSeatedPlayers(rec)) do
							syncRiderUI(rider, rec, true)
						end
						Net.get("UpgradeFeedback"):FireClient(player, {
							category = "Boat",
							itemId = "ManualOverride",
							displayName = "⛵ Manual helm taken — WASD to steer!",
						})
						return
					end
				else
					rec.manualOverrideHold = math.max(0, rec.manualOverrideHold - dt * 2)
				end
			end

			local targetPt = waypoints[wpIdx]
			local toTarget = Vector3.new(targetPt.X - pos.X, 0, targetPt.Z - pos.Z)
			local distToWp = toTarget.Magnitude
			local isFinalWp = (wpIdx == #waypoints)
			local arriveRadius = if isFinalWp then 3.2 else 12.5

			if distToWp <= arriveRadius then
				wpIdx += 1
				continue
			end

			local desiredDir = toTarget.Unit
			-- Live Layer-2 forward lookahead avoidance (skip on final 22 studs of docking so boat enters berth cleanly!)
			if not isFinalWp or distToWp > 22 then
				if isForwardPathBlocked(rec.model, pos, desiredDir, 22) then
					local leftDir = (CFrame.Angles(0, math.rad(32), 0):VectorToWorldSpace(desiredDir)).Unit
					local rightDir = (CFrame.Angles(0, math.rad(-32), 0):VectorToWorldSpace(desiredDir)).Unit
					if not isForwardPathBlocked(rec.model, pos, leftDir, 20) then
						desiredDir = leftDir
					elseif not isForwardPathBlocked(rec.model, pos, rightDir, 20) then
						desiredDir = rightDir
					end
				end
			end

			-- Smooth yaw steering & docking slowdown via LinearVelocity + AlignOrientation (client BoatMotionController layers wave roll/pitch!)
			local targetYaw = math.atan2(-desiredDir.X, -desiredDir.Z)
			rec.currentYaw = lerpAngle(rec.currentYaw, targetYaw, math.min(1, dt * 4.4))

			local desiredSpeed = cruiseSpeed
			if isFinalWp and distToWp < 32 then
				desiredSpeed = math.max(8.0, cruiseSpeed * (distToWp / 32))
			end
			rec.currentSpeed += (desiredSpeed - rec.currentSpeed) * math.min(1, dt * 3.0)

			local moveDir = Vector3.new(-math.sin(rec.currentYaw), 0, -math.cos(rec.currentYaw))
			local yVel = (WATER_Y - hull.Position.Y) * 14
			if rec.linVel then
				rec.linVel.VectorVelocity = Vector3.new(moveDir.X * rec.currentSpeed, yVel, moveDir.Z * rec.currentSpeed)
			end
			if rec.alignOri then
				rec.alignOri.CFrame = CFrame.Angles(0, rec.currentYaw, 0)
			end
			setBoatSpeedVisuals(rec, rec.currentSpeed)
		end

		if rec.sailToken ~= myToken or not rec.model.Parent then
			return
		end

		-- Park cleanly at final berth / landing dock
		rec.currentSpeed = 0
		rec.currentTurnRate = 0
		rec.currentRoll = 0
		rec.currentPitch = 0
		rec.currentYaw = extractYaw(targetCF)
		setBoatPhysicsMode(rec, "Idle")
		rec.model:PivotTo(targetCF)
		setBoatSpeedVisuals(rec, 0)
		rec.location = destination

		local riders = getSeatedPlayers(rec)
		for _, rider in ipairs(riders) do
			if destination == "CoralBay" then
				DataService.setOnMythicZone(rider, false)
				CoralBayService.onArriveCoralBay(rider)
			elseif destination == "MythicZone" then
				CoralBayService.onReturnHome(rider)
				DataService.setOnMythicZone(rider, true)
			else
				DataService.setOnMythicZone(rider, false)
				CoralBayService.onReturnHome(rider)
			end
			syncRiderUI(rider, rec, true)
		end

		if destination == "CoralBay" or destination == "MythicZone" then
			local islandName = if destination == "MythicZone" then "MythicZoneIsland" else "CoralBayIsland"
			local spawnName = if destination == "MythicZone" then "MythicLandingSpawn" else "IslandLandingSpawn"
			local island = workspace:FindFirstChild(islandName)
			local landSpawn = if island then island:FindFirstChild(spawnName, true) else nil
			task.delay(0.35, function()
				if rec.sailToken ~= myToken then
					return
				end
				for _, rider in ipairs(getSeatedPlayers(rec)) do
					local ch = rider.Character
					local h = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
					local r = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if h then
						h.Sit = false
					end
					if r and landSpawn and landSpawn:IsA("BasePart") then
						task.delay(0.08, function()
							if r.Parent then
								r.CFrame = landSpawn.CFrame + Vector3.new(math.random(-4, 4), 3, math.random(-2, 2))
							end
						end)
					end
				end
			end)
		end
	end)
end

function BoatService.resetBoatToHome(player: Player)
	local rec = boatByOwner[player]
	if not rec or not rec.model.Parent then
		return
	end
	rec.sailToken += 1
	rec.boardingToken += 1
	rec.boardingLockUntil = 0
	rec.currentSpeed = 0
	rec.currentTurnRate = 0
	rec.currentRoll = 0
	rec.currentPitch = 0
	unseatAll(rec)
	local berthCF = getBerthCFrame(rec.plotId, rec.boatId)
	rec.currentYaw = extractYaw(berthCF)
	setBoatPhysicsMode(rec, "Idle")
	rec.model:PivotTo(berthCF)
	setBoatSpeedVisuals(rec, 0)
	rec.location = "Home"
	local boardPrompt = rec.model.PrimaryPart and rec.model.PrimaryPart:FindFirstChild("BoardBoatPrompt")
	if boardPrompt and boardPrompt:IsA("ProximityPrompt") then
		boardPrompt.Enabled = true
	end
end

local function hookPlayerDeathReset(player: Player)
	local function bindChar(char: Model)
		if boatByRider[player] ~= nil then
			boatByRider[player] = nil
		end
		char:SetAttribute("OnBoat", false)
		char:SetAttribute("DrivingBoat", false)
		char:SetAttribute("BoatMoving", false)
		syncRiderUI(player, nil, false)
		swimmerEyeStuck[player] = 0
		player:SetAttribute("WhirlpoolEyeSec", 0)
		local wpResp = pendingWhirlpoolRespawn[player]
		if wpResp then
			pendingWhirlpoolRespawn[player] = nil
			player:SetAttribute("_WhirlpoolRespawnPending", nil)
			player:SetAttribute("_WhirlpoolRespawnGuardUntil", os.clock() + 1.2)
			DataService.setOnMessinaStraits(player, true)
			task.spawn(function()
				local hrpW = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
				if hrpW then
					task.wait(0.08)
					hrpW.AssemblyLinearVelocity = Vector3.zero
					char:PivotTo(wpResp.cf)
				end
				Net.get("UpgradeFeedback"):FireClient(player, {
					category = "Boat",
					itemId = "WhirlpoolRescue",
					displayName = string.format("⚓ Washed ashore at %s Pier! Visit the Shipwright to launch your boat.", wpResp.islandName),
				})
			end)
		end

		local existingRec = boatByOwner[player]
		if existingRec and existingRec.model.Parent then
			for _, s in ipairs(existingRec.allSeats) do
				if s.Occupant == nil then
					local sw = s:FindFirstChild("SeatWeld")
					if sw then
						sw:Destroy()
					end
				end
			end
			local bp = existingRec.model.PrimaryPart and existingRec.model.PrimaryPart:FindFirstChild("BoardBoatPrompt")
			if bp and bp:IsA("ProximityPrompt") then
				bp.Enabled = true
			end
		end
		local hum = char:WaitForChild("Humanoid", 8) :: Humanoid?
		if not hum then
			return
		end
		hum.Died:Connect(function()
			local hrpD = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local diedInMaze = (player:GetAttribute("_MazeRespawnPending") ~= nil)
				or (hrpD ~= nil and MazeConfig.detectMazeAtPos(hrpD.Position) ~= nil)
			local diedInWhirlpool = (player:GetAttribute("_WhirlpoolRespawnPending") ~= nil)
			if not diedInMaze and not diedInWhirlpool then
				DataService.setOnMythicZone(player, false)
				DataService.setOnMessinaStraits(player, false)
				CoralBayService.onReturnHome(player)
			end
			char:SetAttribute("OnBoat", false)
			char:SetAttribute("DrivingBoat", false)
			char:SetAttribute("BoatMoving", false)
			player:SetAttribute("WhirlpoolEyeSec", 0)
			local rec = boatByOwner[player]
			if not diedInMaze and not diedInWhirlpool and rec and rec.model.Parent then
				BoatService.resetBoatToHome(player)
				Net.get("UpgradeFeedback"):FireClient(player, {
					category = "Boat",
					itemId = "DeathReset",
					displayName = "⛵ Your boat returned safely to your Harbor!",
				})
			end
		end)
	end

	if player.Character then
		task.spawn(bindChar, player.Character)
	end
	player.CharacterAdded:Connect(bindChar)
end

function BoatService.Init()
	-- Ensure WaterSafetyFloor_* sits deep enough inside Terrain Water (Top = -5.00) so R6 & tall R15 avatars trigger native Swimming!
	local hw = workspace:FindFirstChild("HarborWorld")
	local oceanF = if hw then hw:FindFirstChild("Ocean") else nil
	if oceanF then
		for _, ch in ipairs(oceanF:GetChildren()) do
			if ch:IsA("BasePart") and string.sub(ch.Name, 1, 16) == "WaterSafetyFloor" then
				ch.Position = Vector3.new(ch.Position.X, -5.50, ch.Position.Z)
			end
		end
	end

	boatsFolder = workspace:FindFirstChild("PlayerBoats") :: Folder? or Instance.new("Folder")
	boatsFolder.Name = "PlayerBoats"
	boatsFolder.Parent = workspace

	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayerDeathReset(p)
	end
	Players.PlayerAdded:Connect(hookPlayerDeathReset)

	DataService.onProfileLoaded(function(player, data)
		if data.equippedBoat and BoatsConfig.ById[data.equippedBoat] then
			task.delay(0.4, function()
				if player.Parent then
					BoatService.spawnBoatForPlayer(player, data.equippedBoat :: string, false)
				end
			end)
		end
	end)

	ShopService.onBoatEquipped(function(player, boatId, isFirstBoat)
		BoatService.spawnBoatForPlayer(player, boatId, isFirstBoat)
	end)

	PlotService.onTeleportHome(function(player, stationId)
		local stInfo = if type(stationId) == "string" then StationsConfig.ById[stationId] else nil
		local isMessinaTravel = (stInfo ~= nil and stInfo.region == "Messina")
		if not isMessinaTravel then
			DataService.setOnMythicZone(player, false)
			DataService.setOnMessinaStraits(player, false)
			CoralBayService.onReturnHome(player)
		else
			DataService.setOnMessinaStraits(player, true)
		end
		local ownRec = boatByOwner[player]
		if ownRec then
			ownRec.suppressDismountPivotUntil = os.clock() + 0.6
		end
		if player.Character then
			local hum = player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.Sit = false
			end
			player.Character:SetAttribute("OnBoat", false)
			player.Character:SetAttribute("DrivingBoat", false)
			player.Character:SetAttribute("BoatMoving", false)
		end
		if isMessinaTravel then
			BoatService.despawnBoatForPlayer(player)
		else
			BoatService.resetBoatToHome(player)
		end
	end)

	-- Messina Shipwright Pier Boat Spawn / Dock Remote
	Net.get("ShipwrightBoatAction").OnServerEvent:Connect(function(player, payload)
		if not RateLimiter.allow(player, "ShipwrightBoatAction", 0.8) then
			return
		end
		if type(payload) ~= "table" then
			return
		end
		local action = payload.action
		local dockId = payload.dockId
		local dock = if type(dockId) == "string" then ShipwrightsConfig.ById[dockId] else nil
		if not dock then
			return
		end
		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp or not hum or hum.Health <= 0 or (hrp.Position - dock.npcPosition).Magnitude > 24 then
			Net.get("ShipwrightBoatResult"):FireClient(player, {
				ok = false,
				action = tostring(action or ""),
				message = "Stand closer to the Shipwright!",
			})
			return
		end

		if action == "Dock" then
			local docked = BoatService.despawnBoatForPlayer(player)
			Net.get("ShipwrightBoatResult"):FireClient(player, {
				ok = docked,
				action = "Dock",
				dockId = dock.id,
				message = if docked then "⚓ Boat docked cleanly into storage!" else "No boat is currently deployed.",
			})
		elseif action == "Spawn" then
			local boatId = payload.boatId
			local data = DataService.get(player)
			local boatInfo = if type(boatId) == "string" then BoatsConfig.ById[boatId] else nil
			if not data or not boatInfo or not data.boats or data.boats[boatId] ~= true then
				Net.get("ShipwrightBoatResult"):FireClient(player, {
					ok = false,
					action = "Spawn",
					message = "You don't own that boat yet!",
				})
				return
			end

			-- Pick first unoccupied open-water berth slot sized cleanly for this boat!
			local chosenSlot = ShipwrightsConfig.getBoatBerthCFrame(dock, 1, boatId)
			for slotIdx = 1, #dock.berthSlots do
				local slotCF = ShipwrightsConfig.getBoatBerthCFrame(dock, slotIdx, boatId)
				local occupied = false
				for owner, otherRec in pairs(boatByOwner) do
					if owner ~= player and otherRec.model.Parent and otherRec.model.PrimaryPart then
						if (otherRec.model.PrimaryPart.Position - slotCF.Position).Magnitude < 36 then
							occupied = true
							break
						end
					end
				end
				if not occupied then
					chosenSlot = slotCF
					break
				end
			end

			data.equippedBoat = boatId
			DataService.setOnMessinaStraits(player, true)
			BoatService.spawnBoatForPlayer(player, boatId, false, chosenSlot, "MessinaStraits")
			DataService.syncClient(player)
			Net.get("ShipwrightBoatResult"):FireClient(player, {
				ok = true,
				action = "Spawn",
				dockId = dock.id,
				boatId = boatId,
				boatName = boatInfo.displayName,
				spawnPos = chosenSlot.Position,
				message = string.format("⚓ %s launched at %s Pier!", boatInfo.displayName, dock.islandName),
			})
		end
	end)

	Net.get("BoardBoat").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "BoardBoat", 0.4) then
			return
		end
		BoatService.boardBoat(player, nil)
	end)

	Net.get("SailBoat").OnServerEvent:Connect(function(player, destination)
		BoatService.sailBoat(player, destination)
	end)

	-- Legacy remote kept as a safe no-op: players stop on their own by releasing steering controls!
	Net.get("BoatAnchorToggle").OnServerEvent:Connect(function(_player) end)

	-- Model-specific Toggleable Boat Lights (driver seated OR standing on own boat's deck fishing!)
	Net.get("ToggleBoatLights").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ToggleBoatLights", 0.18) then
			return
		end
		local rec = boatByOwner[player]
		if not rec or not rec.model.Parent then
			return
		end
		local activeRec = BoatService.findBoatForPlayer(player)
		if activeRec ~= rec then
			return
		end
		local nextOn = not (rec.model:GetAttribute("LightsOn") == true)
		rec.model:SetAttribute("LightsOn", nextOn)
		rec.model:SetAttribute("LightsManualOverride", true)
		if boatByRider[player] == rec then
			syncRiderUI(player, rec, true)
		end
	end)

	-- Option A: Auto-ON when Night Tide begins (and Auto-OFF at Dawn), resetting manual override cleanly on phase change!
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(function()
		local isNight = workspace:GetAttribute("IsNightTide") == true
		for owner, rec in pairs(boatByOwner) do
			if rec.model.Parent then
				rec.model:SetAttribute("LightsManualOverride", false)
				rec.model:SetAttribute("LightsOn", isNight)
				if boatByRider[owner] == rec then
					syncRiderUI(owner, rec, true)
				end
			end
		end
	end)

	Net.get("ResetBoat").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ResetBoat", BoatsConfig.ResetBoatCooldown) then
			return
		end
		DataService.setOnMythicZone(player, false)
		DataService.setOnMessinaStraits(player, false)
		CoralBayService.onReturnHome(player)
		BoatService.resetBoatToHome(player)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Boat",
			itemId = "Reset",
			displayName = "Boat returned to your harbor berth!",
		})
	end)

	Players.PlayerRemoving:Connect(function(player)
		swimmerEyeStuck[player] = nil
		pendingWhirlpoolRespawn[player] = nil
		boatByRider[player] = nil
		destroyBoat(player)
	end)
end

local function triggerWhirlpoolEyeKill(victims: { Player }, deathPos: Vector3, isBoat: boolean, boatOwnerToSink: Player?)
	local nearestDock = ShipwrightsConfig.findNearestDock(deathPos)
	for _, plr in ipairs(victims) do
		if plr.Parent and pendingWhirlpoolRespawn[plr] == nil then
			pendingWhirlpoolRespawn[plr] = {
				cf = nearestDock.pierRespawnCF,
				islandName = nearestDock.islandName,
			}
			plr:SetAttribute("_WhirlpoolRespawnPending", true)
			plr:SetAttribute("WhirlpoolEyeSec", 5.0)
			Net.get("WhirlpoolEyeDeath"):FireClient(plr, {
				pos = deathPos,
				cause = "WhirlpoolEye",
				isBoat = isBoat,
				respawnIsland = nearestDock.islandName,
			})
		end
	end
	task.delay(0.45, function()
		if boatOwnerToSink and boatOwnerToSink.Parent then
			destroyBoat(boatOwnerToSink)
		end
		for _, plr in ipairs(victims) do
			if plr.Parent and plr.Character then
				local hum = plr.Character:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					hum.Health = 0
				end
			end
		end
	end)
end

function BoatService.Start()
	-- Server-authoritative Boat Monitor:
	-- • Grants owner network ownership in "Manual" mode so client BoatMotionController runs silky 60-144 FPS helm physics!
	-- • Enforces ocean bounds, speed caps, Mythic Zone Lv.25 gate, Coral Bay / Mythic arrival, deck Shark protection & 5s Whirlpool Eye death!
	RunService.Heartbeat:Connect(function(rawDt: number)
		local dt = math.clamp(rawDt, 0.001, 0.2)
		local movingByRec: { [BoatRecord]: boolean } = {}
		local boatRidersHandled: { [Player]: boolean } = {}

		for owner, rec in pairs(boatByOwner) do
			if not rec.model.Parent or not rec.model.PrimaryPart then
				continue
			end
			local hull = rec.model.PrimaryPart
			local boatInfo = BoatsConfig.ById[rec.boatId] or BoatsConfig.List[1]
			local pos2d = Vector3.new(hull.Position.X, WATER_Y, hull.Position.Z)
			local whirlpoolRes = WhirlpoolMath.computeCurrentForce(pos2d, rec.boatId, false, workspace:GetServerTimeNow())
			-- Match legitimate max client speed: Open-Sea Tailwind (1.25x) * Windy (1.10x) * Nitro Boost (1.52x) = 2.09x (+ jitter headroom)
			local maxAllowedSpeed = boatInfo.speed * (if whirlpoolRes.intensity > 0.05 then 2.75 else 2.35)

			local vel = hull.AssemblyLinearVelocity
			local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
			local movingNow = (rec.location == "Sailing") or (horizSpeed > 1.5)
			movingByRec[rec] = movingNow

			if rec.location ~= "Sailing" then
				local seat = rec.driverSeat
				local occ = seat and seat.Occupant
				local hasDriver = occ ~= nil
					and occ.Parent ~= nil
					and Players:GetPlayerFromCharacter(occ.Parent) == owner

				if hasDriver then
					if rec.mode ~= "Manual" then
						setBoatPhysicsMode(rec, "Manual")
					else
						-- Re-assert network ownership & constraints if Roblox ever reset ownership on seat weld or passenger board/exit!
						if os.clock() >= (rec.boardingLockUntil or 0) then
							if hull.Anchored then
								hull.Anchored = false
							end
							if rec.linVel and not rec.linVel.Enabled then
								rec.linVel.Enabled = true
							end
							if rec.alignOri and not rec.alignOri.Enabled then
								rec.alignOri.Enabled = true
							end
						end
						local hbNow = os.clock()
						if hbNow >= (rec.nextNetOwnerCheckAt or 0) and not hull.Anchored then
							rec.nextNetOwnerCheckAt = hbNow + 0.25
							local okOwner, curOwner = pcall(function()
								return hull:GetNetworkOwner()
							end)
							if okOwner and curOwner ~= owner then
								pcall(function()
									hull:SetNetworkOwner(owner)
								end)
							end
						end
					end
					-- Server anti-cheat bounds, Y clamp, sealed-island barrier & speed cap (matches 18.2k ocean!)
					local p = hull.Position
					local ob = ZonesConfig.OceanBounds
					local lockedBoat = IslandRegistry.getLockedIslandAt(p)
					if lockedBoat then
						local safeOut = IslandRegistry.pushOutsideLockedIsland(p, lockedBoat, WATER_Y)
						local away = Vector3.new(safeOut.X - p.X, 0, safeOut.Z - p.Z)
						local outYaw = if away.Magnitude > 0.5 then math.atan2(-away.X, -away.Z) else extractYaw(hull.CFrame)
						rec.model:PivotTo(CFrame.new(safeOut) * CFrame.Angles(0, outYaw, 0))
						hull.AssemblyLinearVelocity = Vector3.zero
						hull.AssemblyAngularVelocity = Vector3.zero
						if RateLimiter.allow(owner, "LockedIslandToast", 2.5) then
							Net.get("ActionError"):FireClient(owner, {
								code = "LockedIsland",
								message = lockedBoat.message,
							})
						end
					elseif p.X < (ob.minX - 20) or p.X > (ob.maxX + 20) or p.Z < (ob.minZ - 20) or p.Z > (ob.maxZ + 20) or math.abs(p.Y - WATER_Y) > 6 then
						local clamped = Vector3.new(math.clamp(p.X, ob.clampMinX, ob.clampMaxX), WATER_Y, math.clamp(p.Z, ob.clampMinZ, ob.clampMaxZ))
						rec.model:PivotTo(CFrame.new(clamped) * CFrame.Angles(0, extractYaw(hull.CFrame), 0))
						hull.AssemblyLinearVelocity = Vector3.zero
					elseif horizSpeed > maxAllowedSpeed then
						local capped = Vector3.new(vel.X, 0, vel.Z).Unit * maxAllowedSpeed
						hull.AssemblyLinearVelocity = Vector3.new(capped.X, 0, capped.Z)
					end

					-- Server-authoritative Charybdis Whirlpool tangential slingshot (spins & flings hull organically, no static teleport!)
					if whirlpoolRes.insideEye and RateLimiter.allow(owner, "WhirlpoolEject", 1.8) then
						local slingVel = WhirlpoolMath.getSlingshotVelocity(whirlpoolRes.dominantVortex, pos2d)
						hull.AssemblyLinearVelocity = Vector3.new(slingVel.X, 0, slingVel.Z)
						hull.AssemblyAngularVelocity = Vector3.new(0, 4.2, 0)
						rec.model:SetAttribute("WhirlpoolSlingshotAt", workspace:GetServerTimeNow())
						Net.get("WhirlpoolEject"):FireClient(owner, {
							vortexId = if whirlpoolRes.dominantVortex then whirlpoolRes.dominantVortex.id else "CharybdisRing",
							boatId = rec.boatId,
							slingshotVel = slingVel,
						})
					end

					-- 5-Second Charybdis Whirlpool Eye Death Check for ALL boats & aboard riders
					local aboardPlayers: { Player } = {}
					for _, s in ipairs(rec.allSeats) do
						local occ = s.Occupant
						if occ and occ.Parent then
							local pPlr = Players:GetPlayerFromCharacter(occ.Parent)
							if pPlr and not table.find(aboardPlayers, pPlr) then
								table.insert(aboardPlayers, pPlr)
								boatRidersHandled[pPlr] = true
							end
						end
					end
					if whirlpoolRes.inVortexEye and #aboardPlayers > 0 and not rec.eyeDeathPending then
						rec.eyeStuckSeconds = math.min(5.0, (rec.eyeStuckSeconds or 0) + dt)
					else
						rec.eyeStuckSeconds = math.max(0, (rec.eyeStuckSeconds or 0) - dt * 2.0)
					end
					local repSec = math.floor(rec.eyeStuckSeconds * 10 + 0.5) / 10
					for _, pPlr in ipairs(aboardPlayers) do
						if pPlr:GetAttribute("WhirlpoolEyeSec") ~= repSec then
							pPlr:SetAttribute("WhirlpoolEyeSec", repSec)
						end
					end
					if rec.eyeStuckSeconds >= 5.0 and not rec.eyeDeathPending and #aboardPlayers > 0 then
						rec.eyeDeathPending = true
						triggerWhirlpoolEyeKill(aboardPlayers, hull.Position, true, owner)
					end

					rec.currentSpeed = horizSpeed
					rec.currentYaw = extractYaw(hull.CFrame)
					setBoatSpeedVisuals(rec, horizSpeed)

					-- Seated Passenger Weld Guard (speed-scaled drift tolerance + never snaps intact SeatWeld during fast boosts!)
					local nowGuard = os.clock()
					for _, s in ipairs(rec.allSeats) do
						local occ = s.Occupant
						if occ and occ.Parent then
							local pChar = occ.Parent
							local pPlr = Players:GetPlayerFromCharacter(pChar)
							local seatedAt = if pPlr then (rec.seatedAtByPlayer[pPlr] or 0) else 0
							local sw = s:FindFirstChild("SeatWeld")
							local baseDrift = if s == rec.driverSeat then 12.0 else 7.5
							local maxDrift = math.max(baseDrift, horizSpeed * 0.28 + 6.0)
							local pHrp = pChar:FindFirstChild("HumanoidRootPart")
							if (not sw) and (nowGuard - seatedAt) >= 0.65 and pHrp and pHrp:IsA("BasePart") and (pHrp.Position - s.Position).Magnitude > maxDrift then
								pChar:PivotTo(s.CFrame * CFrame.new(0, 1.2, 0))
								pHrp.AssemblyLinearVelocity = hull.AssemblyLinearVelocity
								pHrp.AssemblyAngularVelocity = Vector3.zero
								s:Sit(occ)
							end
						end
					end

					-- Server-authoritative Zone arrival & Mythic Lv.25 enforcement
					local pos = Vector3.new(hull.Position.X, WATER_Y, hull.Position.Z)
					local inBay = isNearCoralBayDock(pos)
					local inMythic = isNearMythicZoneDock(pos)
					local inMessina = isNearMessinaZone(pos)

					if inMythic then
						local data = DataService.get(owner)
						local pLvl = if data then data.level else 1
						local lockMsg = Progression.describeLock("Zone", "MythicZone", pLvl)
						if lockMsg then
							-- Bounce under-leveled player cleanly back outside Mythic perimeter
							local pushBack = Vector3.new(pos.X, WATER_Y, math.min(pos.Z, 610))
							rec.model:PivotTo(CFrame.new(pushBack) * CFrame.Angles(0, math.pi, 0))
							hull.AssemblyLinearVelocity = Vector3.zero
							Net.get("ActionError"):FireClient(owner, {
								code = "LevelLocked",
								message = "Mythic Zone " .. string.lower(lockMsg) .. "!",
							})
						elseif rec.location ~= "MythicZone" then
							rec.location = "MythicZone"
							for _, r in ipairs(getAllAboardPlayers(rec)) do
								CoralBayService.onReturnHome(r)
								DataService.setOnMythicZone(r, true)
								if boatByRider[r] == rec then
									syncRiderUI(r, rec, true)
								end
							end
						end
					elseif not inMythic and rec.location == "MythicZone" then
						rec.location = "Exploring"
						for _, r in ipairs(getAllAboardPlayers(rec)) do
							DataService.setOnMythicZone(r, false)
							if boatByRider[r] == rec then
								syncRiderUI(r, rec, true)
							end
						end
					elseif inBay and rec.location ~= "CoralBay" then
						rec.location = "CoralBay"
						for _, r in ipairs(getAllAboardPlayers(rec)) do
							DataService.setOnMythicZone(r, false)
							CoralBayService.onArriveCoralBay(r)
							if boatByRider[r] == rec then
								syncRiderUI(r, rec, true)
							end
						end
					elseif not inBay and rec.location == "CoralBay" then
						rec.location = "Exploring"
						for _, r in ipairs(getAllAboardPlayers(rec)) do
							CoralBayService.onReturnHome(r)
							if boatByRider[r] == rec then
								syncRiderUI(r, rec, true)
							end
						end
					elseif inMessina and rec.location ~= "MessinaStraits" then
						rec.location = "MessinaStraits"
						for _, r in ipairs(getAllAboardPlayers(rec)) do
							DataService.setOnMythicZone(r, false)
							CoralBayService.onReturnHome(r)
							DataService.setOnMessinaStraits(r, true)
							if boatByRider[r] == rec then
								syncRiderUI(r, rec, true)
							end
						end
					elseif not inMessina and rec.location == "MessinaStraits" then
						rec.location = "Exploring"
						for _, r in ipairs(getAllAboardPlayers(rec)) do
							DataService.setOnMessinaStraits(r, false)
							if boatByRider[r] == rec then
								syncRiderUI(r, rec, true)
							end
						end
					elseif rec.location == "Home" and horizSpeed > 2.5 then
						rec.location = "Exploring"
						for _, r in ipairs(getSeatedPlayers(rec)) do
							syncRiderUI(r, rec, true)
						end
					end
				else
					-- No driver seated: anchor cleanly in place right away so the boat never drifts while fishing on deck!
					if rec.mode ~= "Idle" then
						setBoatPhysicsMode(rec, "Idle")
						setBoatSpeedVisuals(rec, 0)
					else
						setBoatSpeedVisuals(rec, 0)
					end
				end
			end
		end

		-- Co-op Multi-Boat Presence Check across ALL players & ALL boats!
		-- Any player seated in OR standing on ANY player's boat (even if their own boat is parked back at Harbor!)
		-- keeps OnBoat=true, stays 100% Shark-safe, and can fish together with friends out in Deep Ocean / Coral Bay / Mythic Zone!
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			if not char then
				continue
			end
			local activeRec = BoatService.findBoatForPlayer(p)
			local isOnBoatNow = activeRec ~= nil
			local isBoatMovingNow = isOnBoatNow and (movingByRec[activeRec :: BoatRecord] == true)
			if char:GetAttribute("OnBoat") ~= isOnBoatNow then
				char:SetAttribute("OnBoat", isOnBoatNow)
			end
			if char:GetAttribute("BoatMoving") ~= isBoatMovingNow then
				char:SetAttribute("BoatMoving", isBoatMovingNow)
			end

			-- Server-authoritative locked-island barrier check for EVERY player (blocks swimmers, jump-offs, noclip & teleports!)
			local hrpLock = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrpLock then
				local pLock = IslandRegistry.getLockedIslandAt(hrpLock.Position)
				if pLock then
					local safeOut = IslandRegistry.pushOutsideLockedIsland(hrpLock.Position, pLock, math.max(WATER_Y + 3.5, hrpLock.Position.Y))
					local humLock = char:FindFirstChildOfClass("Humanoid")
					if humLock and humLock.SeatPart ~= nil then
						humLock.Sit = false
					end
					char:PivotTo(CFrame.new(safeOut))
					hrpLock.AssemblyLinearVelocity = Vector3.zero
					hrpLock.AssemblyAngularVelocity = Vector3.zero
					if RateLimiter.allow(p, "LockedIslandToast", 2.5) then
						Net.get("ActionError"):FireClient(p, {
							code = "LockedIsland",
							message = pLock.message,
						})
					end
				end
			end

			-- Unseated Swimmer 5-Second Charybdis Whirlpool Eye Death Check
			if not boatRidersHandled[p] then
				local hrpP = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local humP = char:FindFirstChildOfClass("Humanoid")
				local isSwimmingInMessina = (not isOnBoatNow)
					and hrpP ~= nil
					and humP ~= nil
					and humP.Health > 0
					and humP.SeatPart == nil
					and hrpP.Position.X > 2000
					and hrpP.Position.Z < -2000
					and hrpP.Position.Y <= 4.8
				local inEye = false
				if isSwimmingInMessina and hrpP then
					local wpSwim = WhirlpoolMath.computeCurrentForce(hrpP.Position, nil, false, workspace:GetServerTimeNow())
					inEye = wpSwim.inVortexEye
				end
				local prevSec = swimmerEyeStuck[p] or 0
				local nextSec = if inEye then math.min(5.0, prevSec + dt) else math.max(0, prevSec - dt * 2.0)
				swimmerEyeStuck[p] = nextSec
				local repSec = math.floor(nextSec * 10 + 0.5) / 10
				if p:GetAttribute("WhirlpoolEyeSec") ~= repSec then
					p:SetAttribute("WhirlpoolEyeSec", repSec)
				end
				if nextSec >= 5.0 and hrpP and pendingWhirlpoolRespawn[p] == nil then
					swimmerEyeStuck[p] = 0
					triggerWhirlpoolEyeKill({ p }, hrpP.Position, false, nil)
				end
			end
		end
	end)
end

return BoatService
