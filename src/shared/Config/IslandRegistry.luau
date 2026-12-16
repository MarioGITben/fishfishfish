--!strict

-- Auto-Discovering Modular Island Registry (mirrors FishModels/ & HudIconModels/ architecture):
-- Drop any new <IslandId>.luau module inside src/shared/Config/Islands/ and every shared, server & client system
-- automatically registers its zone bounds, Deep Ocean exclusion, fishing bonuses, calm wave pockets, compass landmark,
-- and optional server-authoritative future-update lock barrier!

export type IslandBounds = {
	centerX: number,
	centerZ: number,
	halfX: number,
	halfZ: number,
}

export type IslandLandBox = {
	name: string,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

export type LuckPocketSpec = {
	id: string,
	displayName: string,
	center: Vector3,
	radius: number,
	luckBonus: number,
	toastText: string?,
}

export type CalmPocketSpec = {
	x: number,
	z: number,
	radius: number,
}

export type LockedIslandSpec = {
	id: string,
	displayName: string,
	barrierModelName: string?,
	enabled: boolean,
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	pushOutBuffer: number,
	warningBuffer: number,
	message: string,
	warningMessage: string?,
}

export type IslandFishingSpec = {
	baseLuckBonus: number?,
	legendaryWeightMult: number?,
	mythicBaseChance: number?,
	mythicMaxChance: number?,
	cascadeSpringLuckBonus: number?,
	cascadeBounds: { minX: number, maxX: number, minZ: number, maxZ: number }?,
}

export type IslandSpec = {
	id: string,
	displayName: string,
	shortLabel: string,
	workspaceName: string,
	barrierModelName: string?,
	order: number,
	isFishableZone: boolean,
	price: number,
	theme: string,
	color: Color3,
	waterColor: Color3,
	spawnPosition: Vector3,
	bounds: IslandBounds,
	landBox: IslandLandBox?,
	fishing: IslandFishingSpec?,
	luckPockets: { LuckPocketSpec }?,
	calmPockets: { CalmPocketSpec }?,
	compassLandmark: any?,
	biome: {
		enterToast: string,
		bannerColor: Color3,
		ccTint: Color3,
		ccSaturation: number,
		ccContrast: number,
	}?,
	locked: {
		enabled: boolean,
		minX: number,
		maxX: number,
		minZ: number,
		maxZ: number,
		pushOutBuffer: number,
		warningBuffer: number,
		message: string,
		warningMessage: string?,
	}?,
}

local IslandRegistry = {}

local List: { IslandSpec } = {}
local ById: { [string]: IslandSpec } = {}
local FishableList: { IslandSpec } = {}
local LockedList: { LockedIslandSpec } = {}

local islandsFolder = script.Parent and script.Parent:FindFirstChild("Islands")
if islandsFolder then
	for _, child in ipairs(islandsFolder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, mod = pcall(require, child)
			if ok and type(mod) == "table" and type((mod :: any).id) == "string" then
				local spec = mod :: IslandSpec
				table.insert(List, spec)
				ById[spec.id] = spec
			end
		end
	end
end

table.sort(List, function(a, b)
	return (a.order or 99) < (b.order or 99)
end)

for _, spec in ipairs(List) do
	if spec.isFishableZone then
		table.insert(FishableList, spec)
	end
	if spec.locked then
		table.insert(LockedList, {
			id = spec.id,
			displayName = spec.displayName,
			barrierModelName = spec.barrierModelName,
			enabled = spec.locked.enabled == true,
			minX = spec.locked.minX,
			maxX = spec.locked.maxX,
			minZ = spec.locked.minZ,
			maxZ = spec.locked.maxZ,
			pushOutBuffer = spec.locked.pushOutBuffer or 80,
			warningBuffer = spec.locked.warningBuffer or 300,
			message = spec.locked.message,
			warningMessage = spec.locked.warningMessage,
		})
	end
end

IslandRegistry.List = List
IslandRegistry.ById = ById
IslandRegistry.FishableList = FishableList
IslandRegistry.LockedList = LockedList

-- Helper that finds an island model inside Workspace.Islands (preferred) or Workspace root (legacy fallback)
function IslandRegistry.findWorkspaceIsland(workspaceName: string): Instance?
	local folder = workspace:FindFirstChild("Islands")
	if folder then
		local inside = folder:FindFirstChild(workspaceName)
		if inside then
			return inside
		end
	end
	return workspace:FindFirstChild(workspaceName)
end

-- Pure coordinate zone resolver for all modular fishable islands (works even before StreamingEnabled loads bounds parts!)
function IslandRegistry.resolveIslandZoneAt(pos: Vector3): string?
	for _, spec in ipairs(FishableList) do
		local b = spec.bounds
		if math.abs(pos.X - b.centerX) <= b.halfX and math.abs(pos.Z - b.centerZ) <= b.halfZ then
			return spec.id
		end
	end
	return nil
end

-- True when pos lies inside any modular island's zone bounds (optionally expanded by margin)
function IslandRegistry.isInsideIslandBounds(zoneId: string, pos: Vector3, extraMargin: number?): boolean
	local spec = ById[zoneId]
	if not spec then
		return false
	end
	local m = extraMargin or 0
	local b = spec.bounds
	return math.abs(pos.X - b.centerX) <= (b.halfX + m) and math.abs(pos.Z - b.centerZ) <= (b.halfZ + m)
end

-- Server-authoritative locked-island barrier check (returns active LockedIslandSpec if pos is inside a sealed island!)
function IslandRegistry.getLockedIslandAt(pos: Vector3): LockedIslandSpec?
	for _, lock in ipairs(LockedList) do
		-- Re-read live enabled flag from underlying spec so tests/toggles reflect immediately
		local spec = ById[lock.id]
		local isEnabled = if spec and spec.locked then (spec.locked.enabled == true) else lock.enabled
		if isEnabled then
			if pos.X >= lock.minX and pos.X <= lock.maxX and pos.Z >= lock.minZ and pos.Z <= lock.maxZ then
				return lock
			end
		end
	end
	return nil
end

-- True when pos is approaching within warningBuffer studs outside an active sealed island barrier
function IslandRegistry.getWarningLockedIslandAt(pos: Vector3): LockedIslandSpec?
	for _, lock in ipairs(LockedList) do
		local spec = ById[lock.id]
		local isEnabled = if spec and spec.locked then (spec.locked.enabled == true) else lock.enabled
		if isEnabled then
			local wb = lock.warningBuffer
			local insideWarn = pos.X >= (lock.minX - wb)
				and pos.X <= (lock.maxX + wb)
				and pos.Z >= (lock.minZ - wb)
				and pos.Z <= (lock.maxZ + wb)
			if insideWarn then
				return lock
			end
		end
	end
	return nil
end

-- Pure helper: computes the nearest safe open-water position cleanly OUTSIDE a locked island barrier AABB
-- (and clamped inside the playable ocean walls so players are never pushed out-of-bounds!).
function IslandRegistry.pushOutsideLockedIsland(pos: Vector3, lock: LockedIslandSpec, yLevel: number?): Vector3
	local pad = lock.pushOutBuffer or 80
	local outY = yLevel or pos.Y
	-- Candidate exit points on the 4 sides; prefer North/East open ocean approaches when near SW world walls
	local dWest = math.abs(pos.X - lock.minX)
	local dEast = math.abs(lock.maxX - pos.X)
	local dNorth = math.abs(pos.Z - lock.minZ)
	local dSouth = math.abs(lock.maxZ - pos.Z)

	local tx, tz = pos.X, pos.Z
	local best = math.min(dNorth, dEast, dWest, dSouth)
	if best == dNorth then
		tz = lock.minZ - pad
	elseif best == dEast then
		tx = lock.maxX + pad
	elseif best == dWest then
		tx = lock.minX - pad
	else
		tz = lock.maxZ + pad
	end

	-- Keep pushed point safely inside the 18.2k ocean wall buffer (minX=-10280, maxZ=10140)
	tx = math.clamp(tx, -10260, 6940)
	tz = math.clamp(tz, -7060, 10120)

	-- If clamping pushed us back into the locked box (e.g. player glitched into SW corner), force NE open sea!
	if tx >= lock.minX and tx <= lock.maxX and tz >= lock.minZ and tz <= lock.maxZ then
		if dNorth <= dEast then
			tz = lock.minZ - pad
		else
			tx = lock.maxX + pad
		end
	end
	return Vector3.new(tx, outY, tz)
end

-- Pure helper: returns active LuckPocketSpec if `pos` is inside one of `zoneId`'s hidden bonus pockets
function IslandRegistry.getActiveLuckPocket(zoneId: string, pos: Vector3): LuckPocketSpec?
	local spec = ById[zoneId]
	if not spec or not spec.luckPockets then
		return nil
	end
	for _, pocket in ipairs(spec.luckPockets) do
		local dx = pos.X - pocket.center.X
		local dz = pos.Z - pocket.center.Z
		if (dx * dx + dz * dz) <= (pocket.radius * pocket.radius) then
			return pocket
		end
	end
	return nil
end

-- Pure helper: checks whether a cast landed in Trading Island's flowing Spring stream or Cascade Pools
function IslandRegistry.isCascadeSpringCast(zoneId: string, splashPos: Vector3, waterPart: BasePart?): boolean
	local spec = ById[zoneId]
	if not spec or not spec.fishing or not spec.fishing.cascadeSpringLuckBonus then
		return false
	end
	if waterPart and waterPart:GetAttribute("IsCascadeSpring") == true then
		return true
	end
	local cb = spec.fishing.cascadeBounds
	if cb and splashPos.Y >= 1.2 then
		if splashPos.X >= cb.minX and splashPos.X <= cb.maxX and splashPos.Z >= cb.minZ and splashPos.Z <= cb.maxZ then
			return true
		end
	end
	return false
end

-- Server-authoritative fishing luck & value bonus calculator for all modular islands!
function IslandRegistry.getFishingBonus(zoneId: string, splashPos: Vector3, waterPart: BasePart?): (number, number, string?)
	local spec = ById[zoneId]
	if not spec or not spec.fishing then
		return 0, 1.0, nil
	end
	local extraLuck = spec.fishing.baseLuckBonus or 0
	local bonusLabel: string? = nil

	if IslandRegistry.isCascadeSpringCast(zoneId, splashPos, waterPart) then
		extraLuck += spec.fishing.cascadeSpringLuckBonus or 0
		bonusLabel = "SpringCascade"
	else
		local pocket = IslandRegistry.getActiveLuckPocket(zoneId, splashPos)
		if pocket then
			extraLuck += pocket.luckBonus
			bonusLabel = pocket.id
		end
	end
	return extraLuck, 1.0, bonusLabel
end

-- Smooth 0..1 wave calming mask for piers & inner lagoons on modular islands (0 = calmest, 1 = open sea)
local function smoothstep01(x: number): number
	local c = math.clamp(x, 0, 1)
	return c * c * (3 - 2 * c)
end

function IslandRegistry.getCalmPocketMask(pos: Vector3): number
	local mask = 1.0
	for _, spec in ipairs(List) do
		if spec.calmPockets then
			for _, pk in ipairs(spec.calmPockets) do
				local dx = pos.X - pk.x
				local dz = pos.Z - pk.z
				local distSq = dx * dx + dz * dz
				local r = pk.radius
				if distSq < r * r then
					local dist = math.sqrt(distSq)
					local pocket = smoothstep01((dist - r * 0.42) / (r * 0.58))
					if pocket < mask then
						mask = pocket
					end
				end
			end
		end
	end
	return mask
end

-- Collects all extra discoverable Compass Landmarks declared by modular unlocked islands
function IslandRegistry.getExtraCompassLandmarks(): { any }
	local out = {}
	for _, spec in ipairs(List) do
		local isLocked = spec.locked ~= nil and spec.locked.enabled == true
		if spec.compassLandmark and not isLocked then
			table.insert(out, spec.compassLandmark)
		end
	end
	return out
end

return IslandRegistry
