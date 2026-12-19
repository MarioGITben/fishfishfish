--!strict

-- Server-Side Dungeon Builder for Stromboli Volcano Maze & Capo Peloro Mountain Maze.
-- Uses greedy run-length wall/floor merging, 8-stud perimeter seals, 6-stud ceiling,
-- entrance vestibule collars, floor-sinking auto-oriented doors, and MazeLight tagging.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MazeConfig = require(Shared.Config.MazeConfig)
local PropModels = Shared.Util:WaitForChild("PropModels")
local MazeProps = require(PropModels:WaitForChild("MazeProps"))

local MazeBuilder = {}

local STONE_TEX_ID = "rbxassetid://6372755229"

export type BuiltDoor = {
	mazeId: string,
	gateId: string,
	part: Part,
	prompt: ProximityPrompt,
	closedCF: CFrame,
}

export type BuiltCannibal = {
	id: string,
	model: Model,
	spawnCF: CFrame,
	prompt: ProximityPrompt,
}

export type BuiltPatrolCannibal = {
	id: string,
	name: string,
	model: Model,
	waypoints: { Vector3 },
	prompt: ProximityPrompt,
}

export type BuiltTripwire = {
	id: string,
	model: Model,
	sensor: BasePart,
	originCF: CFrame,
	corridorWidth: number,
}

export type BuiltCollapseTile = {
	id: string,
	tile: BasePart,
	pitSensor: BasePart,
	pos: Vector3,
	returnPos: Vector3?,
}

export type BuiltVaultMeta = {
	chestPos: Vector3,
	pedestalPos: Vector3,
	portalPos: Vector3,
	chestModel: Model?,
	pedestalPrompt: ProximityPrompt?,
}

export type BuiltMazeData = {
	volcanoFolder: Folder?,
	mountainFolder: Folder?,
	volcanoVault: BuiltVaultMeta?,
	mountainVault: BuiltVaultMeta?,
	doorsByGateId: { [string]: BuiltDoor },
	finaleDoors: { Left: Part?, Right: Part?, LeftLavaTiles: { BasePart }, RightLavaTiles: { BasePart } },
	cannibals: { BuiltCannibal },
	cannibalPatrols: { BuiltPatrolCannibal },
	tripwires: { BuiltTripwire },
	magmaGeysers: { { id: string, pos: Vector3, phaseOffset: number, model: Model } },
	lavaBridges: { BuiltCollapseTile },
	sweepingBlades: { { id: string, pos: Vector3, axis: "X" | "Z", phaseOffset: number, model: Model } },
	mountaineer: { model: Model, prompt: ProximityPrompt, spawnCF: CFrame }?,
	windVents: { { id: string, pos: Vector3, dir: Vector3 } },
	dartPlates: { { id: string, sensor: BasePart, pushBackPos: Vector3 } },
	frostPatches: { { id: string, sensor: BasePart } },
	iceCollapseTiles: { BuiltCollapseTile },
	rollingBoulders: { { id: string, startPos: Vector3, endPos: Vector3, dodgePos: Vector3, model: Model } },
	decoyChests: { { id: string, prompt: ProximityPrompt, returnPos: Vector3, lid: BasePart? } },
}

local function tagMazeLight(pl: PointLight, mazeId: string)
	pl.Shadows = false
	pl.Enabled = false
	pl:SetAttribute("MazeId", mazeId)
	CollectionService:AddTag(pl, "MazeLight")
end

local function applyGrainTexture(p: BasePart, color: Color3, transparency: number, studsPerTile: number, faces: { Enum.NormalId }?)
	local list = faces or { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top }
	for _, face in ipairs(list) do
		local tex = Instance.new("Texture")
		tex.Face = face
		tex.Texture = STONE_TEX_ID
		tex.Color3 = color
		tex.Transparency = transparency
		tex.StudsPerTileU = studsPerTile
		tex.StudsPerTileV = studsPerTile
		tex.Parent = p
	end
end

local function mkBlock(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	canCollide: boolean?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if canCollide ~= nil then canCollide else true
	p.CanQuery = canCollide ~= false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = transparency or 0
	p.Parent = parent
	return p
end

local function buildR6Npc(
	parent: Instance,
	name: string,
	cf: CFrame,
	shirtCol: Color3,
	pantsCol: Color3,
	skinCol: Color3
): Model
	local m = Instance.new("Model")
	m.Name = name

	local function limb(nm: string, sz: Vector3, relCF: CFrame, col: Color3): Part
		return mkBlock(m, nm, sz, cf * relCF, col, Enum.Material.SmoothPlastic, false, 0)
	end

	local hrp = mkBlock(m, "HumanoidRootPart", Vector3.new(2, 2, 1), cf * CFrame.new(0, 3, 0), shirtCol, Enum.Material.SmoothPlastic, false, 1)
	local torso = limb("Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), shirtCol)
	local head = limb("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4.6, 0), skinCol)
	limb("Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 3, 0), skinCol)
	limb("Right Arm", Vector3.new(1, 2, 1), CFrame.new(1.5, 3, 0), skinCol)
	limb("Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, 1, 0), pantsCol)
	limb("Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, 1, 0), pantsCol)

	for _, sx in ipairs({ -0.25, 0.25 }) do
		limb("Eye_" .. tostring(sx), Vector3.new(0.16, 0.16, 0.08), CFrame.new(sx, 4.68, -0.60), Color3.fromRGB(22, 18, 22))
	end

	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.Parent = m

	m.PrimaryPart = hrp
	m.Parent = parent
	if torso and head then
		head:SetAttribute("IsNpcHead", true)
	end
	return m
end

local function isCharOpen(ch: string): boolean
	return ch ~= "#"
end

local function cellKey(c: number, r: number): string
	return tostring(c) .. "," .. tostring(r)
end

-- Greedy rectangle merger for walls ('#') and non-pit floors to cut part/texture counts ~70%
local function buildMergedRects(
	cols: number,
	rows: number,
	predicate: (number, number) -> boolean
): { { c1: number, r1: number, w: number, h: number } }
	local used: { [string]: boolean } = {}
	local rects: { { c1: number, r1: number, w: number, h: number } } = {}
	for r = 1, rows do
		for c = 1, cols do
			if not used[cellKey(c, r)] and predicate(c, r) then
				local w = 1
				while c + w <= cols and not used[cellKey(c + w, r)] and predicate(c + w, r) do
					w += 1
				end
				local h = 1
				while r + h <= rows do
					local rowOk = true
					for cc = c, c + w - 1 do
						if used[cellKey(cc, r + h)] or not predicate(cc, r + h) then
							rowOk = false
							break
						end
					end
					if not rowOk then break end
					h += 1
				end
				for rr = r, r + h - 1 do
					for cc = c, c + w - 1 do
						used[cellKey(cc, rr)] = true
					end
				end
				table.insert(rects, { c1 = c, r1 = r, w = w, h = h })
			end
		end
	end
	return rects
end

local function buildOuterPerimeterShell(container: Instance, cfg: any, wallCol: Color3, wallMat: Enum.Material)
	local cs = cfg.cellSize
	local totalW = cfg.cols * cs
	local totalD = cfg.rows * cs
	local wh = cfg.wallHeight
	local origin: Vector3 = cfg.origin
	-- Cap perimeter shell top strictly 0.08 st BELOW MazeCeiling bottom (origin.Y + wh - 0.20) to prevent any coplanar Z-fighting!
	local shellBottomY = origin.Y - 4.0
	local shellTopY = origin.Y + wh - 0.28
	local miterShellH = shellTopY - shellBottomY
	local miterShellY = shellBottomY + miterShellH * 0.5
	local entCol = cfg.entranceCell.col

	mkBlock(container, "OuterShell_N", Vector3.new(totalW + 16, miterShellH, 8), CFrame.new(origin.X + totalW * 0.5, miterShellY, origin.Z - 4), wallCol, wallMat, true)
	mkBlock(container, "OuterShell_W", Vector3.new(8, miterShellH, totalD), CFrame.new(origin.X - 4, miterShellY, origin.Z + totalD * 0.5), wallCol, wallMat, true)
	mkBlock(container, "OuterShell_E", Vector3.new(8, miterShellH, totalD), CFrame.new(origin.X + totalW + 4, miterShellY, origin.Z + totalD * 0.5), wallCol, wallMat, true)

	-- South perimeter split around Entrance cell
	local leftW = (entCol - 1) * cs
	if leftW > 0 then
		mkBlock(container, "OuterShell_SW", Vector3.new(leftW + 8, miterShellH, 8), CFrame.new(origin.X + leftW * 0.5 - 4, miterShellY, origin.Z + totalD + 4), wallCol, wallMat, true)
	end
	local rightW = (cfg.cols - entCol) * cs
	if rightW > 0 then
		mkBlock(container, "OuterShell_SE", Vector3.new(rightW + 8, miterShellH, 8), CFrame.new(origin.X + totalW - rightW * 0.5 + 4, miterShellY, origin.Z + totalD + 4), wallCol, wallMat, true)
	end
	-- Top lintel above entrance (+0.08 st clearance above MazeCeiling top & inset width)
	local lintelBottomY = origin.Y + wh + 2.48
	local lintelH = 5.4
	mkBlock(container, "OuterShell_EntranceLintel", Vector3.new(cs - 0.16, lintelH, 8), CFrame.new(origin.X + (entCol - 0.5) * cs, lintelBottomY + lintelH * 0.5, origin.Z + totalD + 4), wallCol, wallMat, true)
end

local function buildGridWallsAndFloors(
	container: Instance,
	cfg: any,
	wallCol: Color3,
	wallMat: Enum.Material,
	floorCol: Color3,
	floorMat: Enum.Material,
	ceilCol: Color3,
	texCol: Color3,
	texTrans: number
)
	local cs = cfg.cellSize
	local cols = cfg.cols
	local rows = cfg.rows
	local wh = cfg.wallHeight
	local origin: Vector3 = cfg.origin
	local totalW = cols * cs
	local totalD = rows * cs
	local centerX = origin.X + totalW * 0.5
	local centerZ = origin.Z + totalD * 0.5
	local pitCells: { [string]: boolean } = cfg.PitCells or {}

	-- 2.6-stud thick MazeCeiling dropped 0.20 st below Cave cap / Lava rock (0.00 coplanar faces!)
	local ceilBottomY = origin.Y + wh - 0.20
	mkBlock(container, "MazeCeiling", Vector3.new(totalW + 15.84, 2.6, totalD + 15.84), CFrame.new(centerX, ceilBottomY + 1.3, centerZ), ceilCol, wallMat, true)
	buildOuterPerimeterShell(container, cfg, wallCol, wallMat)

	-- Merged Floor slabs (skipping pitCells so real pits open beneath CollapseTiles!)
	local floorRects = buildMergedRects(cols, rows, function(c, r)
		return not pitCells[cellKey(c, r)]
	end)
	for idx, rect in ipairs(floorRects) do
		local w = rect.w * cs
		local d = rect.h * cs
		local x = origin.X + (rect.c1 - 1) * cs + w * 0.5
		local z = origin.Z + (rect.r1 - 1) * cs + d * 0.5
		local fSlab = mkBlock(container, "MazeFloor_" .. idx, Vector3.new(w, 2.0, d), CFrame.new(x, origin.Y - 1.0, z), floorCol, floorMat, true)
		applyGrainTexture(fSlab, texCol, texTrans, 12, { Enum.NormalId.Top })
	end

	-- Merged Interior Wall blocks (embed top 0.16 st into MazeCeiling: zero coplanar Z-fighting & zero light leaks!)
	local wallRects = buildMergedRects(cols, rows, function(c, r)
		local ch = string.sub(cfg.grid[r], c, c)
		return not isCharOpen(ch)
	end)
	local embedWallH = wh - 0.04
	for idx, rect in ipairs(wallRects) do
		local w = rect.w * cs
		local d = rect.h * cs
		local x = origin.X + (rect.c1 - 1) * cs + w * 0.5
		local z = origin.Z + (rect.r1 - 1) * cs + d * 0.5
		local wall = mkBlock(container, "MazeWall_" .. idx, Vector3.new(w, embedWallH, d), CFrame.new(x, origin.Y + embedWallH * 0.5, z), wallCol, wallMat, true)
		applyGrainTexture(wall, texCol, texTrans, 10, { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right })
	end

	-- Spaced Volcano ceiling ember sconces (every 6th open cell, MazeLight culled outside maze)
	if cfg.id == "Volcano" then
		for r = 1, rows do
			local line = cfg.grid[r]
			for c = 1, cols do
				local ch = string.sub(line, c, c)
				if isCharOpen(ch) and ((c + r) % 6 == 0) then
					local cellPos = MazeConfig.cellToWorld(origin, cs, c, r, 0)
					local sconce = mkBlock(
						container,
						string.format("EmberSconce_%d_%d", c, r),
						Vector3.new(1.2, 0.35, 1.2),
						CFrame.new(cellPos.X, ceilBottomY - 0.25, cellPos.Z),
						Color3.fromRGB(255, 138, 48),
						Enum.Material.Neon,
						false
					)
					local pl = Instance.new("PointLight")
					pl.Color = Color3.fromRGB(255, 142, 56)
					pl.Range = 24
					pl.Brightness = 1.05
					tagMazeLight(pl, "Volcano")
					pl.Parent = sconce
				end
			end
		end
	end
end

local function isCorridorEastWest(cfg: any, c: number, r: number): boolean
	local g = cfg.grid
	local northWall = r <= 1 or not isCharOpen(string.sub(g[r - 1], c, c))
	local southWall = r >= cfg.rows or not isCharOpen(string.sub(g[r + 1], c, c))
	return northWall and southWall
end

local function buildGateDoor(
	parent: Instance,
	mazeId: string,
	gateDef: { id: string, label: string, kind: string, cell: { col: number, row: number }, stage: number },
	cfg: any,
	doorColor: Color3,
	trimColor: Color3
): BuiltDoor
	local cs = cfg.cellSize
	local wh = cfg.wallHeight
	local doorH = wh - 0.28
	local pos = MazeConfig.cellToWorld(cfg.origin, cs, gateDef.cell.col, gateDef.cell.row, doorH * 0.5)
	local ew = isCorridorEastWest(cfg, gateDef.cell.col, gateDef.cell.row)
	local closedCF = if ew then CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0) else CFrame.new(pos)

	local door = mkBlock(parent, "MazeDoor_" .. gateDef.id, Vector3.new(cs - 0.10, doorH, 2.4), closedCF, doorColor, Enum.Material.Slate, true)
	door:SetAttribute("MazeId", mazeId)
	door:SetAttribute("GateId", gateDef.id)
	door:SetAttribute("ClosedY", closedCF.Position.Y)
	door:SetAttribute("OpenY", closedCF.Position.Y - wh - 1.2)
	CollectionService:AddTag(door, "MazeDoor")

	local rune = mkBlock(door, "DoorRune", Vector3.new(cs * 0.55, 1.1, 2.55), closedCF * CFrame.new(0, -1.2, 0), trimColor, Enum.Material.Neon, false)
	rune:SetAttribute("ClosedY", closedCF.Position.Y - 1.2)
	rune:SetAttribute("OpenY", closedCF.Position.Y - wh - 2.4)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MazeGatePrompt_" .. gateDef.id
	prompt.ObjectText = gateDef.label
	prompt.ActionText = "Unlock Seal"
	prompt.MaxActivationDistance = 14
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = door

	return {
		mazeId = mazeId,
		gateId = gateDef.id,
		part = door,
		prompt = prompt,
		closedCF = closedCF,
	}
end

local function buildPitShaft(parent: Instance, name: string, pos: Vector3, cs: number, kind: "Volcano" | "Mountain"): BasePart
	local wallCol = if kind == "Volcano" then Color3.fromRGB(28, 22, 26) else Color3.fromRGB(92, 104, 118)
	local depth = 10.0
	local half = cs * 0.5
	-- 4 mitered pit shaft walls (-0.06 st below floor top to prevent rim Z-fighting)
	local rimY = pos.Y - depth * 0.5 - 0.06
	mkBlock(parent, name .. "_N", Vector3.new(cs, depth, 1.0), CFrame.new(pos.X, rimY, pos.Z - half + 0.5), wallCol, Enum.Material.Basalt, true)
	mkBlock(parent, name .. "_S", Vector3.new(cs, depth, 1.0), CFrame.new(pos.X, rimY, pos.Z + half - 0.5), wallCol, Enum.Material.Basalt, true)
	mkBlock(parent, name .. "_W", Vector3.new(1.0, depth, cs - 2.0), CFrame.new(pos.X - half + 0.5, rimY, pos.Z), wallCol, Enum.Material.Basalt, true)
	mkBlock(parent, name .. "_E", Vector3.new(1.0, depth, cs - 2.0), CFrame.new(pos.X + half - 0.5, rimY, pos.Z), wallCol, Enum.Material.Basalt, true)

	local bottomCol = if kind == "Volcano" then Color3.fromRGB(255, 84, 18) else Color3.fromRGB(196, 232, 248)
	local bottomMat = if kind == "Volcano" then Enum.Material.CrackedLava else Enum.Material.Snow
	local sensor = mkBlock(parent, name .. "_Bottom", Vector3.new(cs - 1.2, 1.2, cs - 1.2), CFrame.new(pos.X, pos.Y - depth + 0.6, pos.Z), bottomCol, bottomMat, true)
	sensor.CanTouch = true
	return sensor
end

function MazeBuilder.buildVolcano(out: BuiltMazeData): Folder?
	local messina = workspace:FindFirstChild("MessinaStraitsZone")
	local aeolian = if messina then messina:FindFirstChild("AeolianTreasureIsland") else nil
	local stromboli = if aeolian then aeolian:FindFirstChild("StromboliSecretCavern") else nil
	if not stromboli then return nil end

	for _, ch in ipairs(stromboli:GetChildren()) do
		if ch.Name ~= "VolcanoEntryTunnel" then
			ch:Destroy()
		end
	end

	-- Clear prior Volcano entries on shift rebuild
	for gid, door in pairs(out.doorsByGateId) do
		if door.mazeId == "Volcano" then
			out.doorsByGateId[gid] = nil
		end
	end
	out.finaleDoors = { Left = nil, Right = nil, LeftLavaTiles = {}, RightLavaTiles = {} }
	out.cannibals = {}
	out.cannibalPatrols = {}
	out.tripwires = {}
	out.magmaGeysers = {}
	out.lavaBridges = {}
	out.sweepingBlades = {}

	local vFolder = Instance.new("Folder")
	vFolder.Name = "VolcanoLabyrinth"
	vFolder.Parent = stromboli
	out.volcanoFolder = vFolder

	local vCfg = MazeConfig.Volcano
	buildGridWallsAndFloors(
		vFolder,
		vCfg,
		Color3.fromRGB(36, 32, 38),
		Enum.Material.Basalt,
		Color3.fromRGB(28, 26, 32),
		Enum.Material.Slate,
		Color3.fromRGB(22, 20, 26),
		Color3.fromRGB(72, 62, 68),
		0.72
	)

	-- Entrance Vestibule Collar sealing Z=-5373.9..-5368.9 into VolcanoEntryTunnel (0.08 st clear of MazeFloor/OuterShell/MazeCeiling)
	local entPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, vCfg.entranceCell.col, vCfg.entranceCell.row, 0)
	mkBlock(vFolder, "VestibuleFloor", Vector3.new(vCfg.cellSize - 0.16, 2.0, 4.84), CFrame.new(entPos.X, vCfg.origin.Y - 1.0, -5371.4), Color3.fromRGB(28, 26, 32), Enum.Material.Slate, true)
	mkBlock(vFolder, "VestibuleCeil", Vector3.new(vCfg.cellSize + 7.8, 2.4, 4.84), CFrame.new(entPos.X, vCfg.origin.Y + vCfg.wallHeight + 1.08, -5371.4), Color3.fromRGB(22, 20, 26), Enum.Material.Basalt, true)
	mkBlock(vFolder, "VestibuleCheekL", Vector3.new(3.0, vCfg.wallHeight - 0.28, 4.84), CFrame.new(entPos.X - vCfg.cellSize * 0.5 - 1.58, vCfg.origin.Y + (vCfg.wallHeight - 0.28) * 0.5, -5371.4), Color3.fromRGB(36, 32, 38), Enum.Material.Basalt, true)
	mkBlock(vFolder, "VestibuleCheekR", Vector3.new(3.0, vCfg.wallHeight - 0.28, 4.84), CFrame.new(entPos.X + vCfg.cellSize * 0.5 + 1.58, vCfg.origin.Y + (vCfg.wallHeight - 0.28) * 0.5, -5371.4), Color3.fromRGB(36, 32, 38), Enum.Material.Basalt, true)

	-- Central Conduit Core
	local corePos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, vCfg.conduitCoreCell.col, vCfg.conduitCoreCell.row, 0)
	local coreModel = MazeProps.buildVolcanoConduitCore(CFrame.new(corePos), vFolder)
	for _, d in ipairs(coreModel:GetDescendants()) do
		if d:IsA("PointLight") then tagMazeLight(d, "Volcano") end
	end

	-- Entrance Lore Tablet
	local lorePos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, vCfg.entranceCell.col, vCfg.entranceCell.row - 1, 0)
	MazeProps.buildEntranceLoreTablet(CFrame.new(lorePos + Vector3.new(-4.2, 0, 2.0)), "Volcano", vFolder)

	-- Conduit Pipes
	for stageName, pts in pairs(vCfg.ConduitSegments) do
		local pipeModel = Instance.new("Folder")
		pipeModel.Name = "Conduit_" .. stageName
		pipeModel:SetAttribute("ConduitStage", stageName)
		pipeModel.Parent = vFolder
		for i = 1, #pts - 1 do
			local a = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, pts[i].col, pts[i].row, vCfg.wallHeight - 1.2)
			local b = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, pts[i + 1].col, pts[i + 1].row, vCfg.wallHeight - 1.2)
			MazeProps.buildConduitPipeSegment(a, b, stageName == "Stage0", false, pipeModel)
		end
	end
	for idx, stubPts in ipairs(vCfg.DeadEndStubs) do
		local stubFolder = Instance.new("Folder")
		stubFolder.Name = "DeadConduitStub_" .. tostring(idx)
		stubFolder.Parent = vFolder
		for i = 1, #stubPts - 1 do
			local a = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, stubPts[i].col, stubPts[i].row, vCfg.wallHeight - 1.2)
			local b = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, stubPts[i + 1].col, stubPts[i + 1].row, vCfg.wallHeight - 1.2)
			MazeProps.buildConduitPipeSegment(a, b, false, true, stubFolder)
		end
	end

	-- 5 Puzzle Doors (auto-oriented, sink into floor)
	for _, gDef in ipairs(vCfg.GateDefs) do
		local doorInfo = buildGateDoor(vFolder, "Volcano", gDef, vCfg, Color3.fromRGB(48, 38, 42), Color3.fromRGB(255, 132, 38))
		out.doorsByGateId[gDef.id] = doorInfo
	end

	-- Finale Twin Fork Doors + Cutout Real Lava Pits
	local forkDefs = {
		{ side = "Left" :: "Left", doorCell = vCfg.FinaleForkDoors.Left, lavaCell = vCfg.FinaleLavaCells.Left },
		{ side = "Right" :: "Right", doorCell = vCfg.FinaleForkDoors.Right, lavaCell = vCfg.FinaleLavaCells.Right },
	}
	for _, spec in ipairs(forkDefs) do
		local dPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, spec.doorCell.col, spec.doorCell.row, vCfg.wallHeight * 0.5)
		local forkCF = CFrame.new(dPos) * CFrame.Angles(0, math.rad(90), 0)
		local dPart = mkBlock(vFolder, "FinaleForkDoor_" .. spec.side, Vector3.new(vCfg.cellSize - 0.10, vCfg.wallHeight - 0.08, 2.2), forkCF, Color3.fromRGB(56, 36, 36), Enum.Material.Slate, true)
		dPart:SetAttribute("MazeId", "Volcano")
		dPart:SetAttribute("GateId", "Volcano_TTT")
		dPart:SetAttribute("ClosedY", dPos.Y)
		dPart:SetAttribute("OpenY", dPos.Y - vCfg.wallHeight - 1.2)
		dPart:SetAttribute("ForkSide", spec.side)
		CollectionService:AddTag(dPart, "MazeDoor")

		local forkRune = mkBlock(dPart, "DoorRune", Vector3.new(vCfg.cellSize * 0.55, 1.1, 2.36), forkCF * CFrame.new(0, -1.2, 0), Color3.fromRGB(255, 128, 48), Enum.Material.Neon, false)
		forkRune:SetAttribute("ClosedY", dPos.Y - 1.2)
		forkRune:SetAttribute("OpenY", dPos.Y - vCfg.wallHeight - 2.4)

		local pitPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, spec.lavaCell.col, spec.lavaCell.row, 0)
		local pitSensor = buildPitShaft(vFolder, "FinaleLavaPit_" .. spec.side, pitPos, vCfg.cellSize, "Volcano")
		pitSensor:SetAttribute("ForkTrapSide", spec.side)
		local trapFloor = MazeProps.buildCollapseTile(CFrame.new(pitPos), vCfg.cellSize, "Volcano", vFolder)
		trapFloor:SetAttribute("ForkTrapSide", spec.side)
		if spec.side == "Left" then
			out.finaleDoors.Left = dPart
			table.insert(out.finaleDoors.LeftLavaTiles, trapFloor)
		else
			out.finaleDoors.Right = dPart
			table.insert(out.finaleDoors.RightLavaTiles, trapFloor)
		end
	end

	-- Lava Bridges (Cutout Pit + Collapse Tile)
	for _, lb in ipairs(vCfg.LavaBridges) do
		local lPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, lb.cell.col, lb.cell.row, 0)
		local pitSensor = buildPitShaft(vFolder, "BridgePit_" .. lb.id, lPos, vCfg.cellSize, "Volcano")
		local tile = MazeProps.buildCollapseTile(CFrame.new(lPos), vCfg.cellSize, "Volcano", vFolder)
		tile.Name = "LavaBridgeTile_" .. lb.id
		table.insert(out.lavaBridges, { id = lb.id, tile = tile, pitSensor = pitSensor, pos = lPos })
	end

	-- Tripwires
	for _, tw in ipairs(vCfg.Tripwires) do
		local pos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, tw.cell.col, tw.cell.row, 0)
		local rot = if tw.axis == "Z" then CFrame.Angles(0, math.rad(90), 0) else CFrame.new()
		local cf = CFrame.new(pos) * rot
		local trapModel = MazeProps.buildTripwireTrap(cf, vCfg.cellSize, vFolder)
		local sensor = trapModel:FindFirstChild("TripwireSensor") :: BasePart
		table.insert(out.tripwires, { id = tw.id, model = trapModel, sensor = sensor, originCF = cf, corridorWidth = vCfg.cellSize })
	end

	-- Magma Geysers
	for _, mg in ipairs(vCfg.MagmaGeysers) do
		local gPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, mg.cell.col, mg.cell.row, 0)
		local gModel = MazeProps.buildMagmaGeyserVent(CFrame.new(gPos), vFolder)
		gModel:SetAttribute("PhaseOffset", mg.phaseOffset)
		table.insert(out.magmaGeysers, { id = mg.id, pos = gPos, phaseOffset = mg.phaseOffset, model = gModel })
	end

	-- Sweeping Obsidian Blades
	for _, sb in ipairs(vCfg.SweepingBlades) do
		local bPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, sb.cell.col, sb.cell.row, 0)
		local rot = if sb.axis == "Z" then CFrame.Angles(0, math.rad(90), 0) else CFrame.new()
		local bModel = MazeProps.buildObsidianSweeperBlade(CFrame.new(bPos) * rot, vCfg.cellSize, vFolder)
		bModel:SetAttribute("PhaseOffset", sb.phaseOffset)
		bModel:SetAttribute("BaseCF", CFrame.new(bPos) * rot)
		table.insert(out.sweepingBlades, { id = sb.id, pos = bPos, axis = sb.axis, phaseOffset = sb.phaseOffset, model = bModel })
	end

	-- Stationary Decoy Castaways
	for _, npcSpec in ipairs(vCfg.CannibalSpawns) do
		local nPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, npcSpec.cell.col, npcSpec.cell.row, 0)
		local spawnCF = CFrame.new(nPos) * CFrame.Angles(0, math.rad(npcSpec.yawDeg), 0)
		local npcModel = buildR6Npc(vFolder, "CannibalNpc_" .. npcSpec.id, spawnCF, Color3.fromRGB(92, 68, 52), Color3.fromRGB(52, 42, 36), Color3.fromRGB(168, 138, 114))
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CastawayTalkPrompt_" .. npcSpec.id
		prompt.ObjectText = npcSpec.name
		prompt.ActionText = "Talk"
		prompt.MaxActivationDistance = 12
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Parent = npcModel:FindFirstChild("Torso") :: BasePart
		table.insert(out.cannibals, { id = npcSpec.id, model = npcModel, spawnCF = spawnCF, prompt = prompt })
	end

	-- Patrolling Cannibals (client-animated along waypoints, server aggro check)
	for _, pat in ipairs(vCfg.CannibalPatrols) do
		local wpPositions: { Vector3 } = {}
		for _, wp in ipairs(pat.waypoints) do
			table.insert(wpPositions, MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, wp.col, wp.row, 0))
		end
		local startPos = wpPositions[1]
		local npcModel = buildR6Npc(vFolder, "CannibalPatrol_" .. pat.id, CFrame.new(startPos), Color3.fromRGB(112, 46, 38), Color3.fromRGB(48, 36, 34), Color3.fromRGB(158, 126, 104))
		npcModel:SetAttribute("WpA", wpPositions[1])
		npcModel:SetAttribute("WpB", wpPositions[2] or wpPositions[1])
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PatrolCannibalPrompt_" .. pat.id
		prompt.ObjectText = pat.name
		prompt.ActionText = "Distract"
		prompt.MaxActivationDistance = 10
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Parent = npcModel:FindFirstChild("Torso") :: BasePart
		table.insert(out.cannibalPatrols, { id = pat.id, name = pat.name, model = npcModel, waypoints = wpPositions, prompt = prompt })
	end

	-- Outer NW Grand Volcano Vault Sanctuary (col 2, rows 2..4 -> 14 x 42 st; 0 wall/door clipping!)
	local vNorth = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, 2, 2, 0)
	local vMid = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, 2, 3, 0)
	local vSouth = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, 2, 4, 0)
	local vFloorY = vCfg.origin.Y
	local vCeilH = vCfg.wallHeight - 0.20

	local vDaisPos = Vector3.new(vNorth.X, vFloorY, vNorth.Z - 2.5)
	local vChestPos = Vector3.new(vNorth.X, vFloorY + 0.90, vNorth.Z - 2.8)
	local vPedPos = Vector3.new(vMid.X - 2.4, vFloorY, vMid.Z)
	local vPortalPos = Vector3.new(vSouth.X, vFloorY, vSouth.Z + 2.8)

	MazeProps.buildVaultSanctuaryDecor({
		daisCF = CFrame.new(vDaisPos),
		daisSize = Vector2.new(11.6, 8.2),
		runners = {
			{ cf = CFrame.new(vMid.X + 2.0, vFloorY, (vNorth.Z + vSouth.Z) * 0.5 + 1.2), size = Vector2.new(4.2, 25.8) },
			{ cf = CFrame.new(vMid.X + 4.4, vFloorY, vMid.Z), size = Vector2.new(5.2, 4.2) },
		},
		braziers = {
			Vector3.new(vNorth.X - 4.6, vFloorY, vNorth.Z + 3.4),
			Vector3.new(vNorth.X + 4.6, vFloorY, vNorth.Z + 3.4),
		},
		pilasters = {
			{ cf = CFrame.new(vCfg.origin.X + 14.42, vFloorY, vNorth.Z + 6.5) * CFrame.Angles(0, math.rad(90), 0), height = vCeilH },
			{ cf = CFrame.new(vCfg.origin.X + 14.42, vFloorY, vSouth.Z - 6.0) * CFrame.Angles(0, math.rad(90), 0), height = vCeilH },
			{ cf = CFrame.new(vCfg.origin.X + 27.58, vFloorY, vNorth.Z + 6.5) * CFrame.Angles(0, math.rad(-90), 0), height = vCeilH },
			{ cf = CFrame.new(vCfg.origin.X + 27.58, vFloorY, vSouth.Z - 6.0) * CFrame.Angles(0, math.rad(-90), 0), height = vCeilH },
		},
	}, "Volcano", vFolder)

	-- Volcano Grand Vault Chest centered on North Dais facing South (+Z) toward arriving players
	local vChest = MazeProps.buildMazeVaultChest(CFrame.new(vChestPos) * CFrame.Angles(0, math.rad(180), 0), "Volcano", vFolder)
	local vPrompt = Instance.new("ProximityPrompt")
	vPrompt.Name = "VolcanoVaultPrompt"
	vPrompt.ObjectText = "Volcano Grand Vault"
	vPrompt.ActionText = "Claim Volcano Vault"
	vPrompt.MaxActivationDistance = 12
	vPrompt.HoldDuration = 0
	vPrompt.RequiresLineOfSight = false
	vPrompt.Style = Enum.ProximityPromptStyle.Custom
	vPrompt.Parent = vChest.PrimaryPart

	-- Volcanic Relic Pedestal on West-Center Altar facing East (+X) toward Gate 5 entry
	local vPed = MazeProps.buildFutureRewardPedestal(CFrame.new(vPedPos) * CFrame.Angles(0, math.rad(-90), 0), "Volcano", vFolder)
	-- Grand Obsidian-Magma Return Portal Archway framing the South Alcove facing North (-Z)
	MazeProps.buildMazeReturnPortal(CFrame.new(vPortalPos), "Volcano", vFolder)

	out.volcanoVault = {
		chestPos = vChestPos,
		pedestalPos = vPedPos,
		portalPos = vPortalPos,
		chestModel = vChest,
		pedestalPrompt = vPed:FindFirstChildWhichIsA("ProximityPrompt", true),
	}
	return vFolder
end

function MazeBuilder.buildMountain(out: BuiltMazeData): Folder?
	local messina = workspace:FindFirstChild("MessinaStraitsZone")
	local capo = if messina then messina:FindFirstChild("CapoPeloro") else nil
	local sicilyMaze = if capo then capo:FindFirstChild("SicilySecretMaze") else nil
	if not sicilyMaze then return nil end

	for _, ch in ipairs(sicilyMaze:GetChildren()) do
		if ch.Name ~= "SicilyFramedEntrance" then
			ch:Destroy()
		end
	end

	local mFolder = Instance.new("Folder")
	mFolder.Name = "MountainLabyrinth"
	mFolder.Parent = sicilyMaze
	out.mountainFolder = mFolder

	local mCfg = MazeConfig.Mountain
	buildGridWallsAndFloors(
		mFolder,
		mCfg,
		Color3.fromRGB(114, 122, 134),
		Enum.Material.Limestone,
		Color3.fromRGB(96, 108, 102),
		Enum.Material.Cobblestone,
		Color3.fromRGB(78, 86, 98),
		Color3.fromRGB(168, 178, 188),
		0.74
	)

	-- Entrance Vestibule Collar sealing Z=-4387.3..-4380.9 into SicilyFramedEntrance (0.08 st clear of MazeFloor/OuterShell/MazeCeiling)
	local entPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, mCfg.entranceCell.col, mCfg.entranceCell.row, 0)
	mkBlock(mFolder, "VestibuleFloor", Vector3.new(mCfg.cellSize - 0.16, 2.0, 6.24), CFrame.new(entPos.X, mCfg.origin.Y - 1.0, -4384.1), Color3.fromRGB(96, 108, 102), Enum.Material.Cobblestone, true)
	mkBlock(mFolder, "VestibuleCeil", Vector3.new(27.8, 2.4, 6.24), CFrame.new(entPos.X, mCfg.origin.Y + mCfg.wallHeight + 1.08, -4384.1), Color3.fromRGB(78, 86, 98), Enum.Material.Limestone, true)
	mkBlock(mFolder, "VestibuleCheekL", Vector3.new(4.0, mCfg.wallHeight - 0.28, 6.24), CFrame.new(entPos.X - mCfg.cellSize * 0.5 - 2.08, mCfg.origin.Y + (mCfg.wallHeight - 0.28) * 0.5, -4384.1), Color3.fromRGB(114, 122, 134), Enum.Material.Limestone, true)
	mkBlock(mFolder, "VestibuleCheekR", Vector3.new(4.0, mCfg.wallHeight - 0.28, 6.24), CFrame.new(entPos.X + mCfg.cellSize * 0.5 + 2.08, mCfg.origin.Y + (mCfg.wallHeight - 0.28) * 0.5, -4384.1), Color3.fromRGB(114, 122, 134), Enum.Material.Limestone, true)

	local mEntryPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, mCfg.entranceCell.col, mCfg.entranceCell.row - 1, 0)
	MazeProps.buildEntranceLoreTablet(CFrame.new(mEntryPos + Vector3.new(-4.8, 0, 2.5)), "Mountain", mFolder)

	-- True Swaying Sea-Crystal Lantern Trail (with MazeLight culling)
	for idx, pt in ipairs(mCfg.LanternTrail) do
		local lPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, pt.col, pt.row, mCfg.wallHeight - 1.5)
		local lantern = MazeProps.buildSeaCrystalLantern(CFrame.new(lPos), true, mFolder)
		lantern:SetAttribute("LanternIdx", idx)
		for _, d in ipairs(lantern:GetDescendants()) do
			if d:IsA("PointLight") then tagMazeLight(d, "Mountain") end
		end
	end

	-- Decoy Lanterns (dim green-white flicker into trap/dead-end alcoves)
	for idx, pt in ipairs(mCfg.DecoyLanterns) do
		local lPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, pt.col, pt.row, mCfg.wallHeight - 1.5)
		local lantern = MazeProps.buildDecoyLantern(CFrame.new(lPos), mFolder)
		lantern:SetAttribute("DecoyIdx", idx)
		for _, d in ipairs(lantern:GetDescendants()) do
			if d:IsA("PointLight") then tagMazeLight(d, "Mountain") end
		end
	end

	-- Mountain Puzzle Gates (auto-oriented, sink into floor)
	for _, gDef in ipairs(mCfg.GateDefs) do
		local doorInfo = buildGateDoor(mFolder, "Mountain", gDef, mCfg, Color3.fromRGB(94, 108, 122), Color3.fromRGB(88, 232, 255))
		out.doorsByGateId[gDef.id] = doorInfo
	end

	local mirrorCell = mCfg.GateDefs[2].cell
	local mPedPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, mirrorCell.col, mirrorCell.row + 0.55, 0)
	MazeProps.buildMirrorPedestal(CFrame.new(mPedPos + Vector3.new(4.2, 0, 0)), mFolder)

	-- Wind-Gust Vents
	for _, wv in ipairs(mCfg.WindVents) do
		local wPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, wv.cell.col, wv.cell.row, 0)
		MazeProps.buildWindGustVent(CFrame.new(wPos), mFolder)
		table.insert(out.windVents, { id = wv.id, pos = wPos, dir = wv.dir })
	end

	-- Stealth Pressure-Plate Dart Traps (0.05 st clear above MazeFloor)
	for _, dp in ipairs(mCfg.DartPlates) do
		local dPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, dp.cell.col, dp.cell.row, 0.13)
		local plate = mkBlock(mFolder, "DartPlate_" .. dp.id, Vector3.new(8.5, 0.16, 8.5), CFrame.new(dPos), Color3.fromRGB(134, 120, 110), Enum.Material.Slate, false)
		plate.CanTouch = true
		local pushPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, dp.pushBackCell.col, dp.pushBackCell.row, 3.0)
		table.insert(out.dartPlates, { id = dp.id, sensor = plate, pushBackPos = pushPos })
	end

	-- Slick Frost Patches (0.05 st clear above MazeFloor)
	for _, fp in ipairs(mCfg.FrostPatches) do
		local fPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, fp.cell.col, fp.cell.row, 0.13)
		local frost = mkBlock(mFolder, "FrostPatch_" .. fp.id, Vector3.new(mCfg.cellSize - 2.0, 0.16, mCfg.cellSize - 2.0), CFrame.new(fPos), Color3.fromRGB(168, 232, 248), Enum.Material.Glacier, false)
		frost.CanTouch = true
		frost:SetAttribute("IsFrostPatch", true)
		table.insert(out.frostPatches, { id = fp.id, sensor = frost })
	end

	-- Crumbling Glacial Ice Bridges over Snow Chasms
	for _, ic in ipairs(mCfg.IceCollapseTiles) do
		local iPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, ic.cell.col, ic.cell.row, 0)
		local retPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, ic.returnCell.col, ic.returnCell.row, 3.0)
		local pitSensor = buildPitShaft(mFolder, "IceChasm_" .. ic.id, iPos, mCfg.cellSize, "Mountain")
		local tile = MazeProps.buildCollapseTile(CFrame.new(iPos), mCfg.cellSize, "Mountain", mFolder)
		tile.Name = "IceCollapseTile_" .. ic.id
		table.insert(out.iceCollapseTiles, { id = ic.id, tile = tile, pitSensor = pitSensor, pos = iPos, returnPos = retPos })
	end

	-- Rolling Snow/Limestone Boulders (client-animated along start->end)
	for _, rb in ipairs(mCfg.RollingBoulders) do
		local sPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, rb.startCell.col, rb.startCell.row, 0)
		local ePos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, rb.endCell.col, rb.endCell.row, 0)
		local dPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, rb.dodgeCell.col, rb.dodgeCell.row, 0)
		local bModel = MazeProps.buildRollingBoulder(CFrame.new(sPos), mCfg.cellSize * 0.56, mFolder)
		bModel:SetAttribute("StartPos", sPos)
		bModel:SetAttribute("EndPos", ePos)
		table.insert(out.rollingBoulders, { id = rb.id, startPos = sPos, endPos = ePos, dodgePos = dPos, model = bModel })
	end

	-- Decoy Mimic Chest
	for _, dc in ipairs(mCfg.DecoyChests) do
		local cPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, dc.cell.col, dc.cell.row, 0)
		local rPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, dc.returnCell.col, dc.returnCell.row, 3.0)
		local chest = MazeProps.buildDecoyMimicChest(CFrame.new(cPos), mFolder)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DecoyMimicPrompt_" .. dc.id
		prompt.ObjectText = "Shimmering Chest"
		prompt.ActionText = "Open Treasure"
		prompt.MaxActivationDistance = 10
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Parent = chest.PrimaryPart
		table.insert(out.decoyChests, { id = dc.id, prompt = prompt, returnPos = rPos, lid = chest:FindFirstChild("ChestLid") :: BasePart? })
	end

	-- Lost Mountaineer NPC ("Beppe the Mountaineer")
	local npcCfg = mCfg.Mountaineer
	local mNpcPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, npcCfg.cell.col, npcCfg.cell.row, 0)
	local mSpawnCF = CFrame.new(mNpcPos) * CFrame.Angles(0, math.rad(npcCfg.yawDeg), 0)
	local mNpcModel = buildR6Npc(mFolder, "MountaineerNpc", mSpawnCF, Color3.fromRGB(62, 118, 86), Color3.fromRGB(68, 56, 44), Color3.fromRGB(234, 196, 162))
	local mPrompt = Instance.new("ProximityPrompt")
	mPrompt.Name = "MountaineerTalkPrompt"
	mPrompt.ObjectText = npcCfg.name
	mPrompt.ActionText = "Talk"
	mPrompt.MaxActivationDistance = 12
	mPrompt.HoldDuration = 0
	mPrompt.RequiresLineOfSight = false
	mPrompt.Style = Enum.ProximityPromptStyle.Custom
	mPrompt.Parent = mNpcModel:FindFirstChild("Torso") :: BasePart
	out.mountaineer = { model = mNpcModel, prompt = mPrompt, spawnCF = mSpawnCF }

	-- Outer NE Grand Mountain Royal Sanctuary (cols 12..14, rows 2..3 -> 54 x 36 st!)
	local mFloorY = mCfg.origin.Y
	local mCeilH = mCfg.wallHeight - 0.20
	local mHeroEast = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, 14, 2, 0)
	local mSouthEast = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, 14, 3, 0)
	local mSouthWest = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, 12, 3, 0)

	local mDaisPos = Vector3.new(mHeroEast.X - 0.5, mFloorY, (mHeroEast.Z + mSouthEast.Z) * 0.5)
	local mPedPos = Vector3.new(mHeroEast.X - 0.5, mFloorY + 0.90, mHeroEast.Z + 0.5) -- Directly down Gate 3 sightline!
	local mChestPos = Vector3.new(mSouthEast.X - 0.5, mFloorY + 0.90, mSouthEast.Z - 1.5)
	local mPortalPos = Vector3.new(mSouthWest.X + 5.0, mFloorY, mSouthWest.Z + 4.4)

	MazeProps.buildVaultSanctuaryDecor({
		daisCF = CFrame.new(mDaisPos),
		daisSize = Vector2.new(15.0, 29.0),
		runners = {
			{ cf = CFrame.new(mCfg.origin.X + 216.5, mFloorY, mHeroEast.Z), size = Vector2.new(35.0, 5.4) },
			{ cf = CFrame.new(mPortalPos.X, mFloorY, mSouthWest.Z - 4.8), size = Vector2.new(4.4, 20.5) },
		},
		braziers = {
			Vector3.new(mDaisPos.X - 9.2, mFloorY, mDaisPos.Z - 13.2),
			Vector3.new(mDaisPos.X - 9.2, mFloorY, mDaisPos.Z + 13.2),
		},
		pilasters = {
			{ cf = CFrame.new(mCfg.origin.X + 212.0, mFloorY, mCfg.origin.Z + 18.42) * CFrame.Angles(0, math.rad(180), 0), height = mCeilH },
			{ cf = CFrame.new(mCfg.origin.X + 230.0, mFloorY, mCfg.origin.Z + 18.42) * CFrame.Angles(0, math.rad(180), 0), height = mCeilH },
			{ cf = CFrame.new(mCfg.origin.X + 228.0, mFloorY, mCfg.origin.Z + 53.58), height = mCeilH },
			{ cf = CFrame.new(mCfg.origin.X + 198.42, mFloorY, mSouthWest.Z) * CFrame.Angles(0, math.rad(90), 0), height = mCeilH },
		},
		chandeliers = {
			Vector3.new(mCfg.origin.X + 216.0, mFloorY + mCeilH, mHeroEast.Z),
			Vector3.new(mCfg.origin.X + 226.0, mFloorY + mCeilH, mSouthWest.Z - 3.5),
		},
	}, "Mountain", mFolder)

	-- Centerpiece Ceiling-Safe Levitating Poseidon's Trident Rod Pedestal facing West toward Gate 3 entry!
	local mPed = MazeProps.buildFutureRewardPedestal(CFrame.new(mPedPos) * CFrame.Angles(0, math.rad(90), 0), "Mountain", mFolder)

	-- Grand Atlantean Treasure Chest on South-East Dais facing Northwest toward the hall center!
	local mChest = MazeProps.buildMazeVaultChest(CFrame.new(mChestPos) * CFrame.Angles(0, math.rad(68), 0), "Mountain", mFolder)
	local mVaultPrompt = Instance.new("ProximityPrompt")
	mVaultPrompt.Name = "MountainVaultPrompt"
	mVaultPrompt.ObjectText = "Mountain Treasure Vault"
	mVaultPrompt.ActionText = "Claim Mountain Treasure"
	mVaultPrompt.MaxActivationDistance = 12
	mVaultPrompt.HoldDuration = 0
	mVaultPrompt.RequiresLineOfSight = false
	mVaultPrompt.Style = Enum.ProximityPromptStyle.Custom
	mVaultPrompt.Parent = mChest.PrimaryPart

	-- Grand Atlantean Return Portal Archway framing South-West Alcove facing North (-Z)!
	MazeProps.buildMazeReturnPortal(CFrame.new(mPortalPos), "Mountain", mFolder)

	out.mountainVault = {
		chestPos = mChestPos,
		pedestalPos = mPedPos,
		portalPos = mPortalPos,
		chestModel = mChest,
		pedestalPrompt = mPed:FindFirstChildWhichIsA("ProximityPrompt", true),
	}
	return mFolder
end

function MazeBuilder.buildAll(): BuiltMazeData
	local out: BuiltMazeData = {
		volcanoFolder = nil,
		mountainFolder = nil,
		volcanoVault = nil,
		mountainVault = nil,
		doorsByGateId = {},
		finaleDoors = { Left = nil, Right = nil, LeftLavaTiles = {}, RightLavaTiles = {} },
		cannibals = {},
		cannibalPatrols = {},
		tripwires = {},
		magmaGeysers = {},
		lavaBridges = {},
		sweepingBlades = {},
		mountaineer = nil,
		windVents = {},
		dartPlates = {},
		frostPatches = {},
		iceCollapseTiles = {},
		rollingBoulders = {},
		decoyChests = {},
	}
	MazeBuilder.buildVolcano(out)
	MazeBuilder.buildMountain(out)
	return out
end

return MazeBuilder
