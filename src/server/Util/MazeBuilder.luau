--!strict

-- Server-Side Dungeon Builder for Stromboli Volcano Maze & Capo Peloro Mountain Maze.
-- Preserves existing rock entrances (VolcanoEntryTunnel & SicilyFramedEntrance) while
-- replacing legacy interiors with textured PBR + MagicaVoxel labyrinths and corner vaults.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MazeConfig = require(Shared.Config.MazeConfig)
local PropModels = Shared.Util:WaitForChild("PropModels")
local MazeProps = require(PropModels:WaitForChild("MazeProps"))

local MazeBuilder = {}

-- Subtle tiled PBR rock/stone grain texture IDs (standard Roblox studio textures)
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

export type BuiltTripwire = {
	id: string,
	model: Model,
	sensor: BasePart,
	originCF: CFrame,
	corridorWidth: number,
}

export type BuiltMazeData = {
	volcanoFolder: Folder?,
	mountainFolder: Folder?,
	doorsByGateId: { [string]: BuiltDoor },
	finaleDoors: { Left: Part?, Right: Part?, LeftLavaTiles: { BasePart }, RightLavaTiles: { BasePart } },
	cannibals: { BuiltCannibal },
	tripwires: { BuiltTripwire },
	mountaineer: { model: Model, prompt: ProximityPrompt, spawnCF: CFrame }?,
	windVents: { { id: string, pos: Vector3, dir: Vector3 } },
	dartPlates: { { id: string, sensor: BasePart, pushBackPos: Vector3 } },
	frostPatches: { { id: string, sensor: BasePart } },
}

local function applyGrainTexture(p: BasePart, color: Color3, transparency: number, studsPerTile: number)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top }) do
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
	p.CastShadow = (p.CanCollide and (transparency or 0) < 0.5)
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
		local p = mkBlock(m, nm, sz, cf * relCF, col, Enum.Material.SmoothPlastic, false, 0)
		return p
	end

	local hrp = mkBlock(m, "HumanoidRootPart", Vector3.new(2, 2, 1), cf * CFrame.new(0, 3, 0), shirtCol, Enum.Material.SmoothPlastic, false, 1)
	local torso = limb("Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), shirtCol)
	local head = limb("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4.6, 0), skinCol)
	limb("Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 3, 0), skinCol)
	limb("Right Arm", Vector3.new(1, 2, 1), CFrame.new(1.5, 3, 0), skinCol)
	limb("Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, 1, 0), pantsCol)
	limb("Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, 1, 0), pantsCol)

	-- Subtle eyes on head front (-Z)
	for _, sx in ipairs({ -0.25, 0.25 }) do
		limb("Eye_" .. tostring(sx), Vector3.new(0.16, 0.16, 0.08), CFrame.new(sx, 4.68, -0.60), Color3.fromRGB(22, 18, 22))
	end

	local hum = Instance.new("Humanoid")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.Parent = m

	m.PrimaryPart = hrp
	m.Parent = parent
	-- Reference torso/head so strict type-check knows they're used
	if torso and head then
		head:SetAttribute("IsNpcHead", true)
	end
	return m
end

local function isCharOpen(ch: string): boolean
	return ch ~= "#"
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

	-- Main textured floor slab & ceiling roof
	local floorSlab = mkBlock(container, "MazeFloor", Vector3.new(totalW, 2.0, totalD), CFrame.new(centerX, origin.Y - 1.0, centerZ), floorCol, floorMat, true)
	applyGrainTexture(floorSlab, texCol, texTrans, 12)
	mkBlock(container, "MazeCeiling", Vector3.new(totalW + 4, 2.0, totalD + 4), CFrame.new(centerX, origin.Y + wh + 1.0, centerZ), ceilCol, wallMat, true)

	for r = 1, rows do
		local line = cfg.grid[r]
		for c = 1, cols do
			local ch = string.sub(line, c, c)
			local cellPos = MazeConfig.cellToWorld(origin, cs, c, r, 0)
			if not isCharOpen(ch) then
				local wall = mkBlock(
					container,
					string.format("Wall_%d_%d", c, r),
					Vector3.new(cs, wh, cs),
					CFrame.new(cellPos.X, origin.Y + wh * 0.5, cellPos.Z),
					wallCol,
					wallMat,
					true
				)
				applyGrainTexture(wall, texCol, texTrans, 10)
			elseif ch == "+" then
				-- Elevated basalt platform (+1.8 studs)
				mkBlock(
					container,
					string.format("ElevPlatform_%d_%d", c, r),
					Vector3.new(cs - 0.1, 1.8, cs - 0.1),
					CFrame.new(cellPos.X, origin.Y + 0.9, cellPos.Z),
					Color3.fromRGB(54, 48, 56),
					Enum.Material.Cobblestone,
					true
				)
			elseif cfg.id == "Volcano" and ((c + r) % 4 == 0) then
				-- Warm volcanic ceiling ember sconce so corridors stay richly readable
				local sconce = mkBlock(
					container,
					string.format("EmberSconce_%d_%d", c, r),
					Vector3.new(1.2, 0.35, 1.2),
					CFrame.new(cellPos.X, origin.Y + wh - 0.25, cellPos.Z),
					Color3.fromRGB(255, 138, 48),
					Enum.Material.Neon,
					false
				)
				local pl = Instance.new("PointLight")
				pl.Color = Color3.fromRGB(255, 142, 56)
				pl.Range = 28
				pl.Brightness = 1.05
				pl.Parent = sconce
			end
		end
	end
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
	local pos = MazeConfig.cellToWorld(cfg.origin, cs, gateDef.cell.col, gateDef.cell.row, wh * 0.5)
	local closedCF = CFrame.new(pos)

	local door = mkBlock(parent, "MazeDoor_" .. gateDef.id, Vector3.new(cs - 0.4, wh - 0.2, 2.4), closedCF, doorColor, Enum.Material.Slate, true)
	door:SetAttribute("MazeId", mazeId)
	door:SetAttribute("GateId", gateDef.id)
	door:SetAttribute("ClosedY", closedCF.Position.Y)

	local rune = mkBlock(door, "DoorRune", Vector3.new(cs * 0.55, 1.1, 2.55), closedCF * CFrame.new(0, -1.2, 0), trimColor, Enum.Material.Neon, false)
	rune.Parent = door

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

function MazeBuilder.buildAll(): BuiltMazeData
	local out: BuiltMazeData = {
		volcanoFolder = nil,
		mountainFolder = nil,
		doorsByGateId = {},
		finaleDoors = { Left = nil, Right = nil, LeftLavaTiles = {}, RightLavaTiles = {} },
		cannibals = {},
		tripwires = {},
		mountaineer = nil,
		windVents = {},
		dartPlates = {},
		frostPatches = {},
	}

	local messina = workspace:FindFirstChild("MessinaStraitsZone")
	if not messina then
		warn("[MazeBuilder] MessinaStraitsZone not found!")
		return out
	end

	-- ========================================================================
	-- 1. BUILD VOLCANO MAZE (StromboliSecretCavern)
	-- ========================================================================
	local aeolian = messina:FindFirstChild("AeolianTreasureIsland")
	local stromboli = if aeolian then aeolian:FindFirstChild("StromboliSecretCavern") else nil
	if stromboli then
		for _, ch in ipairs(stromboli:GetChildren()) do
			if ch.Name ~= "VolcanoEntryTunnel" then
				ch:Destroy()
			end
		end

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

		-- Central Volcano Conduit Reactor Core (8, 8)
		local corePos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, vCfg.conduitCoreCell.col, vCfg.conduitCoreCell.row, 0)
		MazeProps.buildVolcanoConduitCore(CFrame.new(corePos), vFolder)

		-- Entrance Lore Tablet just inside south mouth
		local entryPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, 8, 14, 0)
		MazeProps.buildEntranceLoreTablet(CFrame.new(entryPos + Vector3.new(-4.5, 0, 3.0)), "Volcano", vFolder)

		-- True-path Conduit Pipe Segments tagged by Stage0..Stage3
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

		-- Fractured Dead-End Conduit Stubs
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

		-- 5 Puzzle / Finale Doors
		for _, gDef in ipairs(vCfg.GateDefs) do
			local doorInfo = buildGateDoor(vFolder, "Volcano", gDef, vCfg, Color3.fromRGB(48, 38, 42), Color3.fromRGB(255, 132, 38))
			out.doorsByGateId[gDef.id] = doorInfo
		end

		-- Finale Two-Door Fork (L @ (7,3), R @ (9,3)) + Collapsible Lava Pit Panels under BOTH!
		for _, sideSpec in ipairs({ { side = "Left", col = 7, row = 3 }, { side = "Right", col = 9, row = 3 } }) do
			local dPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, sideSpec.col, sideSpec.row, vCfg.wallHeight * 0.5)
			local dPart = mkBlock(vFolder, "FinaleForkDoor_" .. sideSpec.side, Vector3.new(vCfg.cellSize - 0.4, vCfg.wallHeight - 0.2, 2.2), CFrame.new(dPos), Color3.fromRGB(56, 36, 36), Enum.Material.Slate, true)
			dPart:SetAttribute("MazeId", "Volcano")
			dPart:SetAttribute("GateId", "Volcano_TTT")
			dPart:SetAttribute("ClosedY", dPos.Y)
			dPart:SetAttribute("ForkSide", sideSpec.side)

			-- Glowing CrackedLava pit beneath floor (revealed if floor collapses!)
			local pitPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, sideSpec.col, sideSpec.row - 1, -2.5)
			mkBlock(vFolder, "LavaPit_" .. sideSpec.side, Vector3.new(vCfg.cellSize - 0.6, 1.0, vCfg.cellSize - 0.6), CFrame.new(pitPos), Color3.fromRGB(255, 92, 22), Enum.Material.CrackedLava, false)
			local trapFloor = mkBlock(vFolder, "TrapFloor_" .. sideSpec.side, Vector3.new(vCfg.cellSize - 0.5, 1.2, vCfg.cellSize - 0.5), CFrame.new(pitPos.X, vCfg.origin.Y - 0.6, pitPos.Z), Color3.fromRGB(42, 36, 40), Enum.Material.Basalt, true)
			trapFloor.CanTouch = true
			trapFloor:SetAttribute("ForkTrapSide", sideSpec.side)
			if sideSpec.side == "Left" then
				out.finaleDoors.Left = dPart
				table.insert(out.finaleDoors.LeftLavaTiles, trapFloor)
			else
				out.finaleDoors.Right = dPart
				table.insert(out.finaleDoors.RightLavaTiles, trapFloor)
			end
		end

		-- Tripwire Arrow Traps
		for _, tw in ipairs(vCfg.Tripwires) do
			local pos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, tw.cell.col, tw.cell.row, 0)
			local rot = if tw.axis == "Z" then CFrame.Angles(0, math.rad(90), 0) else CFrame.new()
			local cf = CFrame.new(pos) * rot
			local trapModel = MazeProps.buildTripwireTrap(cf, vCfg.cellSize, vFolder)
			local sensor = trapModel:FindFirstChild("TripwireSensor") :: BasePart
			table.insert(out.tripwires, {
				id = tw.id,
				model = trapModel,
				sensor = sensor,
				originCF = cf,
				corridorWidth = vCfg.cellSize,
			})
		end

		-- 3 Stranded Castaway Cannibal NPCs
		for _, npcSpec in ipairs(vCfg.CannibalSpawns) do
			local nPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, npcSpec.cell.col, npcSpec.cell.row, 0)
			local spawnCF = CFrame.new(nPos) * CFrame.Angles(0, math.rad(npcSpec.yawDeg), 0)
			local npcModel = buildR6Npc(
				vFolder,
				"CannibalNpc_" .. npcSpec.id,
				spawnCF,
				Color3.fromRGB(92, 68, 52),
				Color3.fromRGB(52, 42, 36),
				Color3.fromRGB(168, 138, 114)
			)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "CastawayTalkPrompt_" .. npcSpec.id
			prompt.ObjectText = npcSpec.name
			prompt.ActionText = "Talk"
			prompt.MaxActivationDistance = 12
			prompt.HoldDuration = 0
			prompt.RequiresLineOfSight = false
			prompt.Style = Enum.ProximityPromptStyle.Custom
			prompt.Parent = npcModel:FindFirstChild("Torso") :: BasePart

			table.insert(out.cannibals, {
				id = npcSpec.id,
				model = npcModel,
				spawnCF = spawnCF,
				prompt = prompt,
			})
		end

		-- Outer NW Corner Vault Room (col=1..2, row=1..2)
		local vaultPos = MazeConfig.cellToWorld(vCfg.origin, vCfg.cellSize, 1.5, 1.5, 0)
		local vChest = MazeProps.buildMazeVaultChest(CFrame.new(vaultPos + Vector3.new(-3.5, 0, -3.5)) * CFrame.Angles(0, math.rad(-135), 0), "Volcano", vFolder)
		local vPrompt = Instance.new("ProximityPrompt")
		vPrompt.Name = "VolcanoVaultPrompt"
		vPrompt.ObjectText = "Volcano Grand Vault"
		vPrompt.ActionText = "Claim Volcano Vault"
		vPrompt.MaxActivationDistance = 12
		vPrompt.HoldDuration = 0
		vPrompt.RequiresLineOfSight = false
		vPrompt.Style = Enum.ProximityPromptStyle.Custom
		vPrompt.Parent = vChest.PrimaryPart

		MazeProps.buildFutureRewardPedestal(CFrame.new(vaultPos + Vector3.new(4.0, 0, -3.5)), "Volcano", vFolder)
		MazeProps.buildMazeReturnWaystone(CFrame.new(vaultPos + Vector3.new(4.0, 0, 4.0)), "Volcano", vFolder)
	end

	-- ========================================================================
	-- 2. BUILD MOUNTAIN MAZE (SicilySecretMaze)
	-- ========================================================================
	local capo = messina:FindFirstChild("CapoPeloro")
	local sicilyMaze = if capo then capo:FindFirstChild("SicilySecretMaze") else nil
	if sicilyMaze then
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

		-- Entrance Lore Tablet
		local mEntryPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, 6, 10, 0)
		MazeProps.buildEntranceLoreTablet(CFrame.new(mEntryPos + Vector3.new(-5.5, 0, 4.0)), "Mountain", mFolder)

		-- Swaying Sea-Crystal Lantern Trail along true path
		for idx, pt in ipairs(mCfg.LanternTrail) do
			local lPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, pt.col, pt.row, mCfg.wallHeight - 1.5)
			local lantern = MazeProps.buildSeaCrystalLantern(CFrame.new(lPos), true, mFolder)
			lantern:SetAttribute("LanternIdx", idx)
		end

		-- Mountain Puzzle Gates (Math, Crystal Mirrors, Mini 1-Q)
		for _, gDef in ipairs(mCfg.GateDefs) do
			local doorInfo = buildGateDoor(mFolder, "Mountain", gDef, mCfg, Color3.fromRGB(94, 108, 122), Color3.fromRGB(88, 232, 255))
			out.doorsByGateId[gDef.id] = doorInfo
		end

		-- Mirror Pedestal Decoration at Gate 2
		local mirrorCell = mCfg.GateDefs[2].cell
		local mPedPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, mirrorCell.col, mirrorCell.row + 0.55, 0)
		MazeProps.buildMirrorPedestal(CFrame.new(mPedPos + Vector3.new(4.8, 0, 0)), mFolder)

		-- Non-Lethal Wind-Gust Vents
		for _, wv in ipairs(mCfg.WindVents) do
			local wPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, wv.cell.col, wv.cell.row, 0)
			MazeProps.buildWindGustVent(CFrame.new(wPos), mFolder)
			table.insert(out.windVents, { id = wv.id, pos = wPos, dir = wv.dir })
		end

		-- Visible Pressure-Plate Dart Traps
		for _, dp in ipairs(mCfg.DartPlates) do
			local dPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, dp.cell.col, dp.cell.row, 0.12)
			local plate = mkBlock(mFolder, "DartPlate_" .. dp.id, Vector3.new(8.0, 0.24, 8.0), CFrame.new(dPos), Color3.fromRGB(224, 118, 62), Enum.Material.Neon, false)
			plate.CanTouch = true
			local pushPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, dp.pushBackCell.col, dp.pushBackCell.row, 3.0)
			table.insert(out.dartPlates, { id = dp.id, sensor = plate, pushBackPos = pushPos })
		end

		-- Slick Moss / Frost Patches
		for _, fp in ipairs(mCfg.FrostPatches) do
			local fPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, fp.cell.col, fp.cell.row, 0.08)
			local frost = mkBlock(mFolder, "FrostPatch_" .. fp.id, Vector3.new(12.0, 0.16, 12.0), CFrame.new(fPos), Color3.fromRGB(168, 232, 248), Enum.Material.Glacier, false)
			frost.CanTouch = true
			table.insert(out.frostPatches, { id = fp.id, sensor = frost })
		end

		-- Lost Mountaineer NPC ("Beppe the Mountaineer")
		local npcCfg = mCfg.Mountaineer
		local mNpcPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, npcCfg.cell.col, npcCfg.cell.row, 0)
		local mSpawnCF = CFrame.new(mNpcPos) * CFrame.Angles(0, math.rad(npcCfg.yawDeg), 0)
		local mNpcModel = buildR6Npc(
			mFolder,
			"MountaineerNpc",
			mSpawnCF,
			Color3.fromRGB(62, 118, 86),
			Color3.fromRGB(68, 56, 44),
			Color3.fromRGB(234, 196, 162)
		)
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

		-- Outer NE Corner Treasure Room (col=10..11, row=1..2)
		local mVaultPos = MazeConfig.cellToWorld(mCfg.origin, mCfg.cellSize, 10.5, 1.5, 0)
		local mChest = MazeProps.buildMazeVaultChest(CFrame.new(mVaultPos + Vector3.new(3.5, 0, -3.5)) * CFrame.Angles(0, math.rad(135), 0), "Mountain", mFolder)
		local mVaultPrompt = Instance.new("ProximityPrompt")
		mVaultPrompt.Name = "MountainVaultPrompt"
		mVaultPrompt.ObjectText = "Mountain Treasure Vault"
		mVaultPrompt.ActionText = "Claim Mountain Treasure"
		mVaultPrompt.MaxActivationDistance = 12
		mVaultPrompt.HoldDuration = 0
		mVaultPrompt.RequiresLineOfSight = false
		mVaultPrompt.Style = Enum.ProximityPromptStyle.Custom
		mVaultPrompt.Parent = mChest.PrimaryPart

		MazeProps.buildFutureRewardPedestal(CFrame.new(mVaultPos + Vector3.new(-3.5, 0, -3.5)), "Mountain", mFolder)
		MazeProps.buildMazeReturnWaystone(CFrame.new(mVaultPos + Vector3.new(-3.5, 0, 3.5)), "Mountain", mFolder)
	end

	return out
end

return MazeBuilder
