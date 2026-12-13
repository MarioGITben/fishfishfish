--!strict

-- Centralized Registry of Messina Straits Island Shipwright Docks & Open-Water Boat Berths.
-- All pier & berth coordinates are Studio-verified clear of rocks, ladders, and Story NPCs.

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
	berthSlots: { CFrame },
}

local Shipwrights = {}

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
		berthSlots = {
			-- South open water off MessinaTownDock, facing South (+Z)
			CFrame.lookAt(Vector3.new(3745, 0.85, -3876), Vector3.new(3745, 0.85, -3820)),
			CFrame.lookAt(Vector3.new(3772, 0.85, -3876), Vector3.new(3772, 0.85, -3820)),
			CFrame.lookAt(Vector3.new(3718, 0.85, -3876), Vector3.new(3718, 0.85, -3820)),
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
		berthSlots = {
			-- West open water off AeolianPier, facing West (-X)
			CFrame.lookAt(Vector3.new(4408, 0.85, -5350), Vector3.new(4350, 0.85, -5350)),
			CFrame.lookAt(Vector3.new(4408, 0.85, -5376), Vector3.new(4350, 0.85, -5376)),
			CFrame.lookAt(Vector3.new(4408, 0.85, -5324), Vector3.new(4350, 0.85, -5324)),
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
		berthSlots = {
			-- West open water 30 st clear of Pale sand, facing West (-X)
			CFrame.lookAt(Vector3.new(4190, 0.85, -3100), Vector3.new(4130, 0.85, -3100)),
			CFrame.lookAt(Vector3.new(4190, 0.85, -3126), Vector3.new(4130, 0.85, -3126)),
			CFrame.lookAt(Vector3.new(4190, 0.85, -3074), Vector3.new(4130, 0.85, -3074)),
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

Shipwrights.List = List
Shipwrights.ById = ById

return Shipwrights
