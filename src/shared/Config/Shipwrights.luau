--!strict

-- Centralized Registry of Messina Straits Island Shipwright Docks & Open-Water Boat Berths.
-- All pier & berth coordinates are Studio-verified clear of rocks, ladders, and Story NPCs.

export type SideBerthSpec = {
	edgePos: Vector3,
	sideOut: Vector3,
	heading: Vector3,
}

export type ShipwrightDockSpec = {
	id: string,
	islandName: string,
	stationId: string,
	npcName: string,
	npcTitle: string,
	npcPosition: Vector3,
	lookAt: Vector3,
	yawDeg: number,
	shirtColor: Color3,
	pantsColor: Color3,
	pierRespawnCF: CFrame,
	pierWaterEdge: Vector3,
	berthForward: Vector3,
	berthLateral: Vector3,
	islandCenter: Vector3,
	islandRadius: number,
	sideBerths: { SideBerthSpec },
	berthSlots: { CFrame },
}

local Shipwrights = {}

local BOAT_SIDE_CLEARANCE: { [string]: number } = {
	Rowboat = 10,
	Motorboat = 13,
	Trawler = 14,
	SolarYacht = 16,
	RoyalSchooner = 24,
}

local List: { ShipwrightDockSpec } = {
	{
		id = "CapoPeloro",
		islandName = "Capo Peloro",
		stationId = "CapoPeloroDock",
		npcName = "Shipwright Matteo",
		npcTitle = "Capo Peloro Dockmaster",
		npcPosition = Vector3.new(3736, 6.0, -3920),
		lookAt = Vector3.new(3745, 6.0, -3920),
		yawDeg = -90,
		shirtColor = Color3.fromRGB(58, 108, 152),
		pantsColor = Color3.fromRGB(48, 42, 38),
		pierRespawnCF = CFrame.lookAt(Vector3.new(3745, 9.2, -3945), Vector3.new(3745, 9.2, -3895)),
		pierWaterEdge = Vector3.new(3745, 0.85, -3906),
		berthForward = Vector3.new(0, 0, 1),
		berthLateral = Vector3.new(1, 0, 0),
		islandCenter = Vector3.new(3660, 0, -4220),
		islandRadius = 480,
		sideBerths = {
			-- Slot 1: East side of TownJettyDeck (X=3759), parallel facing South (+Z)
			{ edgePos = Vector3.new(3759, 0.85, -3946), sideOut = Vector3.new(1, 0, 0), heading = Vector3.new(0, 0, 1) },
			-- Slot 2: West side of TownJettyDeck (X=3731), parallel facing South (+Z)
			{ edgePos = Vector3.new(3731, 0.85, -3946), sideOut = Vector3.new(-1, 0, 0), heading = Vector3.new(0, 0, 1) },
			-- Slot 3: East side outer open water, parallel facing South (+Z)
			{ edgePos = Vector3.new(3759, 0.85, -3842), sideOut = Vector3.new(1, 0, 0), heading = Vector3.new(0, 0, 1) },
		},
		berthSlots = {
			CFrame.lookAt(Vector3.new(3773, 0.85, -3946), Vector3.new(3773, 0.85, -3906)),
			CFrame.lookAt(Vector3.new(3717, 0.85, -3946), Vector3.new(3717, 0.85, -3906)),
			CFrame.lookAt(Vector3.new(3773, 0.85, -3842), Vector3.new(3773, 0.85, -3802)),
		},
	},
	{
		id = "Aeolian",
		islandName = "Aeolian Treasure Island",
		stationId = "AeolianPier",
		npcName = "Shipwright Marco",
		npcTitle = "Aeolian Pier Shipwright",
		npcPosition = Vector3.new(4462, 5.8, -5340),
		lookAt = Vector3.new(4450, 5.8, -5350),
		yawDeg = 50,
		shirtColor = Color3.fromRGB(168, 92, 52),
		pantsColor = Color3.fromRGB(46, 44, 52),
		pierRespawnCF = CFrame.lookAt(Vector3.new(4485, 9.0, -5350), Vector3.new(4440, 9.0, -5350)),
		pierWaterEdge = Vector3.new(4440, 0.85, -5350),
		berthForward = Vector3.new(-1, 0, 0),
		berthLateral = Vector3.new(0, 0, -1),
		islandCenter = Vector3.new(4560, 0, -4920),
		islandRadius = 560,
		sideBerths = {
			-- Slot 1: North side of AeolianPier (Z=-5371), parallel facing West (-X)
			{ edgePos = Vector3.new(4455, 0.85, -5371), sideOut = Vector3.new(0, 0, -1), heading = Vector3.new(-1, 0, 0) },
			-- Slot 2: South side of AeolianPier outer (Z=-5329), parallel facing West (-X)
			{ edgePos = Vector3.new(4435, 0.85, -5329), sideOut = Vector3.new(0, 0, 1), heading = Vector3.new(-1, 0, 0) },
			-- Slot 3: North side outer slot, parallel facing West (-X)
			{ edgePos = Vector3.new(4455, 0.85, -5411), sideOut = Vector3.new(0, 0, -1), heading = Vector3.new(-1, 0, 0) },
		},
		berthSlots = {
			CFrame.lookAt(Vector3.new(4455, 0.85, -5385), Vector3.new(4415, 0.85, -5385)),
			CFrame.lookAt(Vector3.new(4435, 0.85, -5315), Vector3.new(4395, 0.85, -5315)),
			CFrame.lookAt(Vector3.new(4455, 0.85, -5425), Vector3.new(4415, 0.85, -5425)),
		},
	},
	{
		id = "Calabria",
		islandName = "Calabria Cliffs",
		stationId = "CalabriaPier",
		npcName = "Shipwright Enzo",
		npcTitle = "Calabria Cliff Shipwright",
		npcPosition = Vector3.new(4274, 5.9, -3090),
		lookAt = Vector3.new(4262, 5.9, -3100),
		yawDeg = 50,
		shirtColor = Color3.fromRGB(72, 134, 96),
		pantsColor = Color3.fromRGB(44, 48, 56),
		pierRespawnCF = CFrame.lookAt(Vector3.new(4305, 9.1, -3100), Vector3.new(4260, 9.1, -3100)),
		pierWaterEdge = Vector3.new(4258, 0.85, -3100),
		berthForward = Vector3.new(-1, 0, 0),
		berthLateral = Vector3.new(0, 0, -1),
		islandCenter = Vector3.new(4420, 0, -3500),
		islandRadius = 520,
		sideBerths = {
			-- Slot 1: Broadside off Calabria sand edge (X=4220), parallel facing North (-Z)
			{ edgePos = Vector3.new(4220, 0.85, -3100), sideOut = Vector3.new(-1, 0, 0), heading = Vector3.new(0, 0, -1) },
			-- Slot 2: Broadside North-offset
			{ edgePos = Vector3.new(4220, 0.85, -3160), sideOut = Vector3.new(-1, 0, 0), heading = Vector3.new(0, 0, -1) },
			-- Slot 3: Broadside South-offset
			{ edgePos = Vector3.new(4220, 0.85, -3040), sideOut = Vector3.new(-1, 0, 0), heading = Vector3.new(0, 0, -1) },
		},
		berthSlots = {
			CFrame.lookAt(Vector3.new(4206, 0.85, -3100), Vector3.new(4206, 0.85, -3140)),
			CFrame.lookAt(Vector3.new(4206, 0.85, -3160), Vector3.new(4206, 0.85, -3200)),
			CFrame.lookAt(Vector3.new(4206, 0.85, -3040), Vector3.new(4206, 0.85, -3080)),
		},
	},
}

local ById: { [string]: ShipwrightDockSpec } = {}
for _, dock in ipairs(List) do
	ById[dock.id] = dock
end

function Shipwrights.findNearestDock(pos: Vector3): ShipwrightDockSpec
	local best = List[1]
	local bestDist = math.huge
	for _, dock in ipairs(List) do
		local dx = pos.X - dock.npcPosition.X
		local dz = pos.Z - dock.npcPosition.Z
		local d = dx * dx + dz * dz
		if d < bestDist then
			bestDist = d
			best = dock
		end
	end
	return best
end

function Shipwrights.getBoatBerthCFrame(dock: ShipwrightDockSpec, slotIndex: number, boatId: string?): CFrame
	local slot = dock.sideBerths[slotIndex] or dock.sideBerths[1]
	local sideClear = BOAT_SIDE_CLEARANCE[boatId or ""] or 16
	local pos = slot.edgePos + slot.sideOut * sideClear
	pos = Vector3.new(pos.X, 0.85, pos.Z)
	return CFrame.lookAt(pos, pos + slot.heading * 40)
end

function Shipwrights.findCurrentIslandDock(pos: Vector3): ShipwrightDockSpec?
	local best: ShipwrightDockSpec? = nil
	local bestDist = math.huge
	for _, dock in ipairs(List) do
		local dx = pos.X - dock.islandCenter.X
		local dz = pos.Z - dock.islandCenter.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d <= dock.islandRadius and d < bestDist then
			bestDist = d
			best = dock
		end
	end
	return best
end

Shipwrights.List = List
Shipwrights.ById = ById

return Shipwrights
