--!strict

-- Strict 6-Layer Open-Water Fishing Verification (shared by Server FishingService & Client Controllers):
-- Guarantees players can ONLY cast when standing near open fishing water, facing it,
-- with the bobber landing unobstructed on a genuine FishingArea water surface (never pier, land, sand, or Shark Water!).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZonesConfig = require(Shared.Config.Zones)

export type ValidationResult = {
	ok: boolean,
	reason: string?,
	zoneId: string?,
	splashPos: Vector3?,
}

local WaterCheck = {}

WaterCheck.MAX_PLAYER_TO_WATER_DIST = 26
WaterCheck.MIN_CAST_DIST = 3.5
WaterCheck.MAX_CAST_DIST = 28
WaterCheck.MIN_FACING_DOT = 0.20 -- ~78 degree cone in front of player (prevents casting backwards on [F]/Mobile!)

local PROBE_DISTANCES = { 9, 13, 17, 6, 21, 25 }
local BOAT_PROBE_DISTANCES = { 9, 13, 17, 6, 21, 25, 29 }
local PROBE_ANGLES = { 0, math.rad(16), math.rad(-16), math.rad(32), math.rad(-32) }

local IGNORE_FOLDER_NAMES = {
	"ClientGuideArrows",
	"ClientUpgradeRings",
	"ClientCustomerNpcs",
	"ClientAmbientNpcs",
	"ClientEffects",
	"ClientWaterCastRing",
	"FishDisplay",
}

local function buildExcludeList(character: Model): { Instance }
	local list: { Instance } = { character }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character and p.Character ~= character then
			table.insert(list, p.Character)
		end
	end
	for _, name in ipairs(IGNORE_FOLDER_NAMES) do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	return list
end

local function isInFishingAreaXZ(part: BasePart, worldPt: Vector3): boolean
	local localPos = part.CFrame:PointToObjectSpace(worldPt)
	local half = part.Size * 0.5
	return math.abs(localPos.X) <= (half.X - 0.35) and math.abs(localPos.Z) <= (half.Z - 0.35)
end

-- Recognizes EVERY genuine open water surface in the world (PlotWater, ShallowHarborWater, MidOceanWater,
-- OuterOcean_NW/NE/SW/SE, CoralBayWater, CalmLagoonWater, etc.) while strictly excluding Aquariums & solid floors!
local function isOpenWaterPart(inst: BasePart): boolean
	if inst.Name == "AquariumWater" then
		return false
	end
	local clientVis = workspace:FindFirstChild("ClientPlotVisuals")
	if clientVis and inst:IsDescendantOf(clientVis) then
		return false
	end
	if CollectionService:HasTag(inst, "FishingArea") then
		return true
	end
	if inst.CanCollide then
		return false
	end
	local n = string.lower(inst.Name)
	return string.find(n, "water", 1, true) ~= nil
		or string.find(n, "ocean", 1, true) ~= nil
		or string.find(n, "lagoon", 1, true) ~= nil
		or string.find(n, "sharksurface", 1, true) ~= nil
end

local function isPointInsideAnyBoatFootprint(x: number, z: number): boolean
	local boatsF = workspace:FindFirstChild("PlayerBoats")
	if not boatsF then
		return false
	end
	local probePt = Vector3.new(x, 0, z)
	for _, boat in ipairs(boatsF:GetChildren()) do
		if boat:IsA("Model") then
			local hull = (boat.PrimaryPart or boat:FindFirstChild("HullBase")) :: BasePart?
			if hull then
				local rel = hull.CFrame:PointToObjectSpace(Vector3.new(probePt.X, hull.Position.Y, probePt.Z))
				local half = hull.Size * 0.5
				if math.abs(rel.X) <= (half.X + 0.85) and math.abs(rel.Z) <= (half.Z + 0.85) then
					return true
				end
			end
		end
	end
	return false
end

function WaterCheck.isStandingAboveBoatDeck(rootPos: Vector3): boolean
	local boatsF = workspace:FindFirstChild("PlayerBoats")
	if not boatsF then
		return false
	end
	for _, boat in ipairs(boatsF:GetChildren()) do
		if boat:IsA("Model") then
			local hull = (boat.PrimaryPart or boat:FindFirstChild("HullBase")) :: BasePart?
			if hull then
				local rel = hull.CFrame:PointToObjectSpace(rootPos)
				local half = hull.Size * 0.5
				if math.abs(rel.X) <= (half.X + 1.5) and math.abs(rel.Z) <= (half.Z + 1.5) then
					local highestDeckTop = hull.Position.Y + hull.Size.Y * 0.5 + 4.5
					for _, colName in ipairs({ "WalkableMainDeckCollider", "WalkableForecastleCollider", "WalkableQuarterdeckFloor" }) do
						local col = boat:FindFirstChild(colName, true)
						if col and col:IsA("BasePart") then
							local topY = col.Position.Y + col.Size.Y * 0.5
							if topY > highestDeckTop then
								highestDeckTop = topY
							end
						end
					end
					if rootPos.Y > (highestDeckTop + 6.0) then
						return true
					end
				end
			end
		end
	end
	return false
end

function WaterCheck.hasBoatOverheadShelter(rootPos: Vector3, character: Model): boolean
	local boatsF = workspace:FindFirstChild("PlayerBoats")
	if not boatsF then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { boatsF }
	params.IgnoreWater = true
	local hit = workspace:Raycast(rootPos + Vector3.new(0, 2.0, 0), Vector3.new(0, 7.0, 0), params)
	if hit and hit.Instance and hit.Instance:IsA("BasePart") then
		if hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 and not hit.Instance:IsDescendantOf(character) then
			return true
		end
	end
	return false
end

-- Top-down raycast: passes ONLY if the FIRST solid/water hit at (x, z) is genuine open water!
-- Any pier plank, boat hull/deck, plot deck, island sand, rock, plaza, or wall above the water rejects immediately.
local function checkOpenWaterAt(x: number, z: number, exclude: { Instance }): (BasePart?, Vector3?)
	if isPointInsideAnyBoatFootprint(x, z) then
		return nil, nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = table.clone(exclude)
	params.IgnoreWater = true

	local origin = Vector3.new(x, 18, z)
	local dir = Vector3.new(0, -24, 0)

	for _ = 1, 8 do
		local hit = workspace:Raycast(origin, dir, params)
		if not hit then
			return nil, nil
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") then
			if isOpenWaterPart(inst) then
				local topY = inst.Position.Y + inst.Size.Y * 0.5
				return inst, Vector3.new(hit.Position.X, topY, hit.Position.Z)
			end
			-- Solid collidable geometry above water (pier, deck, land, island, plaza, wall) blocks open water!
			if inst.CanCollide and inst.Transparency < 0.95 then
				return nil, nil
			end
			-- Ignore non-collidable trigger/decoration parts and keep tracing straight down
			local nextExclude = table.clone(params.FilterDescendantsInstances)
			table.insert(nextExclude, inst)
			params.FilterDescendantsInstances = nextExclude
			origin = hit.Position + Vector3.new(0, -0.05, 0)
			dir = Vector3.new(0, -24, 0)
		else
			return nil, nil
		end
	end

	return nil, nil
end

-- 5-point open-water footprint check: guarantees the cast lands in genuine OPEN water
-- (prevents fishing through 1-stud gaps between wooden pier planks or clipping dock edges!)
local OPEN_WATER_FOOTPRINT = 1.4
local function checkWideOpenWaterAt(x: number, z: number, exclude: { Instance }): (BasePart?, Vector3?)
	local centerArea, centerHit = checkOpenWaterAt(x, z, exclude)
	if not centerArea or not centerHit then
		return nil, nil
	end
	local offsets = {
		{ OPEN_WATER_FOOTPRINT, 0 },
		{ -OPEN_WATER_FOOTPRINT, 0 },
		{ 0, OPEN_WATER_FOOTPRINT },
		{ 0, -OPEN_WATER_FOOTPRINT },
	}
	for _, off in ipairs(offsets) do
		local a = checkOpenWaterAt(x + off[1], z + off[2], exclude)
		if not a then
			return nil, nil
		end
	end
	return centerArea, centerHit
end

-- Line-of-sight check from rod/shoulder height to splashPos (blocks casting through walls, shops, stalls, cliffs)
local function hasClearLineOfSight(hrpPos: Vector3, splashPos: Vector3, exclude: { Instance }): boolean
	local startPos = hrpPos + Vector3.new(0, 3.0, 0)
	local endPos = splashPos + Vector3.new(0, 0.45, 0)
	local delta = endPos - startPos
	if delta.Magnitude < 0.5 then
		return true
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list = table.clone(exclude)
	for _, area in ipairs(CollectionService:GetTagged("FishingArea")) do
		table.insert(list, area)
	end
	params.FilterDescendantsInstances = list
	params.IgnoreWater = true

	local curOrigin = startPos
	for _ = 1, 5 do
		local rem = endPos - curOrigin
		if rem.Magnitude < 0.5 then
			return true
		end
		local hit = workspace:Raycast(curOrigin, rem, params)
		if not hit then
			return true
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") then
			if inst.CanCollide and inst.Transparency < 0.95 then
				-- Allow casting smoothly over low pier handrails (< 3.2 studs tall and below shoulder height)
				local hitTop = inst.Position.Y + inst.Size.Y * 0.5
				local isLowRail = (inst.Size.Y <= 3.2) and (hitTop <= hrpPos.Y + 3.0)
				if not isLowRail then
					return false
				end
			end
			local nextList = table.clone(params.FilterDescendantsInstances)
			table.insert(nextList, inst)
			params.FilterDescendantsInstances = nextList
			curOrigin = hit.Position + rem.Unit * 0.1
		else
			return true
		end
	end

	return true
end

local function distanceToNearestFishingArea(rootPos: Vector3): number
	local best = math.huge
	for _, inst in ipairs(CollectionService:GetTagged("FishingArea")) do
		if inst:IsA("BasePart") then
			local localPos = inst.CFrame:PointToObjectSpace(rootPos)
			local half = inst.Size * 0.5
			local clamped = Vector3.new(
				math.clamp(localPos.X, -half.X, half.X),
				math.clamp(localPos.Y, -half.Y, half.Y),
				math.clamp(localPos.Z, -half.Z, half.Z)
			)
			local worldPt = inst.CFrame:PointToWorldSpace(clamped)
			local d = (Vector3.new(worldPt.X, 0, worldPt.Z) - Vector3.new(rootPos.X, 0, rootPos.Z)).Magnitude
			if d < best then
				best = d
			end
		end
	end
	return best
end

local function rotateY(vec: Vector3, radians: number): Vector3
	local c = math.cos(radians)
	local s = math.sin(radians)
	return Vector3.new(vec.X * c - vec.Z * s, 0, vec.X * s + vec.Z * c)
end

-- Full 6-layer validation! Call on both Server (authoritative) and Client (instant feedback + cast ring).
function WaterCheck.validateCast(character: Model?, aimedWorldPos: Vector3?): ValidationResult
	if not character then
		return { ok = false, reason = "NoCharacter" }
	end

	local hum = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not hrp then
		return { ok = false, reason = "NotAlive" }
	end

	-- 1. Cannot fish while swimming, wading in Shark Water, seated/driving, on a boat roof/mast, inside a cabin, or while Boat is moving!
	if hum:GetState() == Enum.HumanoidStateType.Swimming then
		return { ok = false, reason = "Swimming" }
	end
	local onBoat = (character:GetAttribute("OnBoat") == true)
	if character:GetAttribute("DrivingBoat") == true or hum.SeatPart ~= nil then
		return { ok = false, reason = "DrivingBoat" }
	end
	if character:GetAttribute("InSharkWater") == true and not onBoat then
		return { ok = false, reason = "InSharkWater" }
	end
	if onBoat and character:GetAttribute("BoatMoving") == true then
		return { ok = false, reason = "BoatMoving" }
	end

	local rootPos = hrp.Position
	if WaterCheck.isStandingAboveBoatDeck(rootPos) then
		return { ok = false, reason = "BoatRoofBlocked" }
	end
	if onBoat and WaterCheck.hasBoatOverheadShelter(rootPos, character) then
		return { ok = false, reason = "CastBlocked" }
	end
	local flatForward = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if flatForward.Magnitude < 0.01 then
		flatForward = Vector3.new(0, 0, -1)
	else
		flatForward = flatForward.Unit
	end

	local exclude = buildExcludeList(character)
	local function resolveZone(areaPart: BasePart, hitPos: Vector3): string
		local attr = areaPart:GetAttribute("ZoneId")
		if type(attr) == "string" and attr ~= "" then
			return attr
		end
		-- Future-island plug-and-play support: any bounds BasePart tagged "IslandZoneBounds" with a ZoneId attribute resolves automatically!
		for _, tagPart in ipairs(CollectionService:GetTagged("IslandZoneBounds")) do
			if tagPart:IsA("BasePart") then
				local zId = tagPart:GetAttribute("ZoneId")
				if type(zId) == "string" and zId ~= "" then
					local rel = tagPart.CFrame:PointToObjectSpace(hitPos)
					local half = tagPart.Size * 0.5
					if math.abs(rel.X) <= half.X + 45 and math.abs(rel.Z) <= half.Z + 45 then
						return zId
					end
				end
			end
		end
		local mythicIsland = workspace:FindFirstChild("MythicZoneIsland")
		local mythicBounds = if mythicIsland then mythicIsland:FindFirstChild("MythicZoneBounds", true) else nil
		if mythicBounds and mythicBounds:IsA("BasePart") then
			local rel = mythicBounds.CFrame:PointToObjectSpace(hitPos)
			local half = mythicBounds.Size * 0.5
			if math.abs(rel.X) <= half.X + 45 and math.abs(rel.Z) <= half.Z + 45 then
				return "MythicZone"
			end
		end
		local island = workspace:FindFirstChild("CoralBayIsland")
		local bounds = if island then island:FindFirstChild("CoralBayBounds", true) else nil
		if bounds and bounds:IsA("BasePart") then
			local rel = bounds.CFrame:PointToObjectSpace(hitPos)
			local half = bounds.Size * 0.5
			if math.abs(rel.X) <= half.X + 45 and math.abs(rel.Z) <= half.Z + 45 then
				return "CoralBay"
			end
		end
		if string.sub(areaPart.Name, 1, 10) == "OuterOcean" or areaPart.Name == "MidOceanWater" then
			return if ZonesConfig.isDeepOceanPosition(hitPos) then "DeepOcean" else "ShallowDock"
		end
		return "ShallowDock"
	end

	-- 3A. Explicit aimed point (e.g. PC mouse click directly on ANY water surface!) — strictly re-validated!
	if typeof(aimedWorldPos) == "Vector3" then
		-- First verify the clicked target itself is genuine open water (clicking land/pier/building ALWAYS rejects!)
		local rawWater = checkOpenWaterAt(aimedWorldPos.X, aimedWorldPos.Z, exclude)
		if not rawWater then
			return { ok = false, reason = "NotOpenWater" }
		end

		local flatDelta = Vector3.new(aimedWorldPos.X - rootPos.X, 0, aimedWorldPos.Z - rootPos.Z)
		local dist = flatDelta.Magnitude
		if dist < WaterCheck.MIN_CAST_DIST then
			return { ok = false, reason = "TooFarFromWater" }
		end

		-- If player clicks farther out on the open sea (e.g. 40+ studs away), smoothly clamp cast along that exact aim ray
		-- up to MAX_CAST_DIST (still strictly verifying open water + clear line of sight at the landing spot!).
		local maxCastDist = if onBoat then 32 else WaterCheck.MAX_CAST_DIST
		local dir = flatDelta.Unit
		local testDists: { number }
		if dist <= maxCastDist then
			testDists = { dist }
		else
			testDists = { maxCastDist, 24, 19, 14, 9 }
		end

		local sawBlockedAim = false
		for _, td in ipairs(testDists) do
			local tx = rootPos.X + dir.X * td
			local tz = rootPos.Z + dir.Z * td
			local areaPart, waterHit = checkWideOpenWaterAt(tx, tz, exclude)
			if areaPart and waterHit then
				if hasClearLineOfSight(rootPos, waterHit, exclude) then
					return {
						ok = true,
						zoneId = resolveZone(areaPart, waterHit),
						splashPos = waterHit,
					}
				else
					sawBlockedAim = true
				end
			end
		end

		if sawBlockedAim then
			return { ok = false, reason = "CastBlocked" }
		end
		return { ok = false, reason = if dist > maxCastDist then "TooFarFromWater" else "NotOpenWater" }
	end

	-- 3B. Forward-facing probe (F key / Mobile CAST button / Live Target Ring)
	local probeDists = if onBoat then BOAT_PROBE_DISTANCES else PROBE_DISTANCES
	local sawBlocked = false
	for _, angle in ipairs(PROBE_ANGLES) do
		local dir = rotateY(flatForward, angle).Unit
		if flatForward:Dot(dir) < WaterCheck.MIN_FACING_DOT then
			continue
		end
		for _, dist in ipairs(probeDists) do
			local cx = rootPos.X + dir.X * dist
			local cz = rootPos.Z + dir.Z * dist
			local areaPart, waterHit = checkWideOpenWaterAt(cx, cz, exclude)
			if areaPart and waterHit then
				if hasClearLineOfSight(rootPos, waterHit, exclude) then
					return {
						ok = true,
						zoneId = resolveZone(areaPart, waterHit),
						splashPos = waterHit,
					}
				else
					sawBlocked = true
				end
			end
		end
	end

	if sawBlocked then
		return { ok = false, reason = "CastBlocked" }
	end

	-- Check if any open water is even nearby (360° probe) so we show the clearest message ("TooFarFromWater" vs "FaceWater")!
	for deg = 0, 315, 45 do
		local rad = math.rad(deg)
		local dir = Vector3.new(math.cos(rad), 0, math.sin(rad))
		for _, d in ipairs({ 8, 15, 22 }) do
			if checkOpenWaterAt(rootPos.X + dir.X * d, rootPos.Z + dir.Z * d, exclude) then
				return { ok = false, reason = "FaceWater" }
			end
		end
	end

	return { ok = false, reason = "TooFarFromWater" }
end

function WaterCheck.getReasonMessage(reason: string?): string
	if reason == "Swimming" then
		return "Swim onto a dock or boat to cast your rod!"
	elseif reason == "InSharkWater" then
		return "Get back on the dock — you can't fish inside Shark Water!"
	elseif reason == "DrivingBoat" then
		return "Stand up at the boat's railing to cast your rod!"
	elseif reason == "BoatRoofBlocked" then
		return "Step down to the deck railing to fish!"
	elseif reason == "BoatMoving" then
		return "Slow down and stop your boat to cast your rod!"
	elseif reason == "TooFarFromWater" then
		return "Step closer to the water's edge to cast!"
	elseif reason == "FaceWater" then
		return "Face the open water to cast your rod!"
	elseif reason == "NotOpenWater" then
		return "Move to the edge and cast directly into open water!"
	elseif reason == "CastBlocked" then
		return "Something is blocking your cast! Move to a clear spot by the water."
	end
	return "Step up to the water's edge and face the water to cast!"
end

return WaterCheck
