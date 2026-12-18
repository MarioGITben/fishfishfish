--!strict

-- Reusable Modular Prop Kit: MazeProps (Volcano Maze & Mountain Maze MagicaVoxel Props)
-- Enforces 0-Studs matte SmoothPlastic/Metal/Neon/PBR finishes, >= 0.04 stud trim separation,
-- and CanCollide/CanQuery/CanTouch/CastShadow = false on all decorative parts.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PropKit = require(script.Parent.PropKit)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MazeConfig = require(Shared.Config.MazeConfig)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)

local MazeProps = {}

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	transparency: number?,
	canCollide: boolean?
): Part
	return PropKit.makePart({
		parent = parent,
		name = name,
		size = size,
		cf = cf,
		color = color,
		mat = mat,
		transparency = transparency,
		canCollide = if canCollide ~= nil then canCollide else false,
		castShadow = false,
	})
end

function MazeProps.buildVolcanoConduitCore(cf: CFrame, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "VolcanoConduitCore"

	local basalt = Color3.fromRGB(36, 32, 38)
	local brass = Color3.fromRGB(204, 152, 62)
	local magma = Color3.fromRGB(255, 118, 32)
	local hotCore = Color3.fromRGB(255, 206, 88)

	part(m, "BasePlinth", Vector3.new(6.8, 1.0, 6.8), cf * CFrame.new(0, 0.5, 0), basalt, Enum.Material.Basalt, 0, true)
	part(m, "StepPlinth", Vector3.new(5.2, 0.7, 5.2), cf * CFrame.new(0, 1.35, 0), Color3.fromRGB(48, 42, 48), Enum.Material.Slate, 0, true)
	part(m, "ReactorShell", Vector3.new(3.4, 5.8, 3.4), cf * CFrame.new(0, 4.6, 0), basalt, Enum.Material.CorrodedMetal, 0.58, true)
	for _, corner in ipairs({ { -1.45, -1.45 }, { 1.45, -1.45 }, { -1.45, 1.45 }, { 1.45, 1.45 } }) do
		part(m, "CageRib", Vector3.new(0.45, 5.8, 0.45), cf * CFrame.new(corner[1], 4.6, corner[2]), brass, Enum.Material.Metal, 0, false)
	end
	part(m, "MagmaCore", Vector3.new(2.4, 4.4, 2.4), cf * CFrame.new(0, 4.6, 0), magma, Enum.Material.Neon, 0.14)
	part(m, "InnerHeart", Vector3.new(1.3, 2.6, 1.3), cf * CFrame.new(0, 4.6, 0), hotCore, Enum.Material.Neon, 0)
	part(m, "TopCrown", Vector3.new(4.2, 0.9, 4.2), cf * CFrame.new(0, 7.95, 0), brass, Enum.Material.Metal)

	for i = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(i * 90), 0)
		part(m, "Manifold_" .. tostring(i + 1), Vector3.new(1.1, 1.1, 1.4), cf * rot * CFrame.new(0, 2.5, -2.2), brass, Enum.Material.Metal)
		part(m, "ManifoldGlow_" .. tostring(i + 1), Vector3.new(0.7, 0.7, 1.48), cf * rot * CFrame.new(0, 2.5, -2.2), magma, Enum.Material.Neon)
	end

	local light = Instance.new("PointLight")
	light.Color = magma
	light.Range = 28
	light.Brightness = 1.6
	light.Parent = m:FindFirstChild("InnerHeart")

	m.PrimaryPart = m:FindFirstChild("BasePlinth") :: BasePart
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildConduitPipeSegment(
	pA: Vector3,
	pB: Vector3,
	lit: boolean,
	fractured: boolean,
	parent: Instance?
): Model
	local m = Instance.new("Model")
	m.Name = if fractured then "ConduitPipe_Fractured" else "ConduitPipe_Lit"

	local delta = pB - pA
	local dist = delta.Magnitude
	if dist < 0.2 then
		if parent then m.Parent = parent end
		return m
	end
	local mid = (pA + pB) * 0.5
	local look = CFrame.lookAt(mid, pB)

	local casingCol = Color3.fromRGB(44, 40, 46)
	local veinCol = if fractured then Color3.fromRGB(72, 34, 28) elseif lit then Color3.fromRGB(255, 132, 38) else Color3.fromRGB(168, 72, 24)
	local mat = if fractured then Enum.Material.Slate else Enum.Material.Neon

	local segDist = math.max(0.2, dist - 0.12)
	part(m, "Casing", Vector3.new(0.72, 0.36, segDist), look, casingCol, Enum.Material.CorrodedMetal)
	if fractured then
		-- Broken dead-end segment with dark gap in middle (+0.06 st vertical clear above Casing)
		part(m, "DeadVeinA", Vector3.new(0.32, 0.38, segDist * 0.36), look * CFrame.new(0, 0.08, -segDist * 0.28), veinCol, mat)
		part(m, "DeadVeinB", Vector3.new(0.28, 0.36, segDist * 0.22), look * CFrame.new(0.08, 0.08, segDist * 0.32) * CFrame.Angles(0, math.rad(14), 0), veinCol, mat)
	else
		local vein = part(m, "MagmaVein", Vector3.new(0.36, 0.38, segDist - 0.04), look * CFrame.new(0, 0.08, 0), veinCol, mat)
		vein:SetAttribute("ConduitLit", lit)
	end

	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildTripwireTrap(cf: CFrame, corridorWidth: number, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "TripwireArrowTrap"

	local halfW = corridorWidth * 0.5
	local slitCol = Color3.fromRGB(32, 28, 34)
	local brass = Color3.fromRGB(172, 128, 52)
	part(m, "WallSlitL", Vector3.new(0.45, 1.2, 1.2), cf * CFrame.new(-halfW + 0.225, 2.2, 0), slitCol, Enum.Material.CorrodedMetal)
	part(m, "WallSlitR", Vector3.new(0.45, 1.2, 1.2), cf * CFrame.new(halfW - 0.225, 2.2, 0), slitCol, Enum.Material.CorrodedMetal)
	part(m, "AnchorPegL", Vector3.new(0.28, 0.45, 0.28), cf * CFrame.new(-halfW + 0.36, 0.9, 0), brass, Enum.Material.Metal)
	part(m, "AnchorPegR", Vector3.new(0.28, 0.45, 0.28), cf * CFrame.new(halfW - 0.36, 0.9, 0), brass, Enum.Material.Metal)

	-- Thin, low-visibility tripwire string spanning exactly between inner pegs (players can spot & jump over!)
	part(m, "TripwireString", Vector3.new(math.max(1.0, corridorWidth - 0.72), 0.08, 0.08), cf * CFrame.new(0, 0.95, 0), Color3.fromRGB(196, 152, 92), Enum.Material.SmoothPlastic, 0.35)

	local sensor = part(m, "TripwireSensor", Vector3.new(corridorWidth - 1.0, 2.2, 1.4), cf * CFrame.new(0, 1.1, 0), Color3.fromRGB(255, 80, 40), Enum.Material.SmoothPlastic, 1)
	sensor.CanTouch = true
	sensor.CanQuery = true

	m.PrimaryPart = sensor
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildSkullGhostModel(): Model
	local m = Instance.new("Model")
	m.Name = "VolcanoSkullGhostVfx"

	local boneGhost = Color3.fromRGB(218, 246, 255)
	local eyeFlame = Color3.fromRGB(255, 114, 42)
	local wispCol = Color3.fromRGB(48, 22, 34)

	local cranium = part(m, "Cranium", Vector3.new(2.2, 1.8, 2.1), CFrame.new(0, 0.5, 0), boneGhost, Enum.Material.Neon, 0.24)
	part(m, "BrowRidge", Vector3.new(2.3, 0.35, 0.45), CFrame.new(0, 0.65, -0.95), boneGhost, Enum.Material.Neon, 0.22)
	part(m, "CheekL", Vector3.new(0.65, 0.65, 0.65), CFrame.new(-0.72, 0.0, -0.82), boneGhost, Enum.Material.Neon, 0.24)
	part(m, "CheekR", Vector3.new(0.65, 0.65, 0.65), CFrame.new(0.72, 0.0, -0.82), boneGhost, Enum.Material.Neon, 0.24)
	part(m, "Jaw", Vector3.new(1.5, 0.6, 1.35), CFrame.new(0, -0.62, -0.25), boneGhost, Enum.Material.Neon, 0.28)
	for t = -1, 1 do
		part(m, "Tooth_" .. tostring(t + 2), Vector3.new(0.28, 0.28, 0.24), CFrame.new(t * 0.42, -0.24, -0.88), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, 0.15)
	end
	part(m, "EyeL", Vector3.new(0.46, 0.46, 0.30), CFrame.new(-0.52, 0.34, -0.98), eyeFlame, Enum.Material.Neon, 0.05)
	part(m, "EyeR", Vector3.new(0.46, 0.46, 0.30), CFrame.new(0.52, 0.34, -0.98), eyeFlame, Enum.Material.Neon, 0.05)
	part(m, "EmberCloak", Vector3.new(2.6, 2.8, 2.4), CFrame.new(0, -0.6, 0.1), wispCol, Enum.Material.SmoothPlastic, 0.62)

	local glow = Instance.new("PointLight")
	glow.Color = eyeFlame
	glow.Range = 16
	glow.Brightness = 1.8
	glow.Parent = cranium

	local em = Instance.new("ParticleEmitter")
	em.Texture = "rbxasset://textures/particles/smoke_main.dds"
	em.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 118, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 18, 28)),
	})
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 1.8),
	})
	em.Speed = NumberRange.new(2, 5)
	em.Lifetime = NumberRange.new(0.6, 1.1)
	em.Rate = 18
	em.Parent = cranium

	m.PrimaryPart = cranium
	return m
end

function MazeProps.buildSeaCrystalLantern(cf: CFrame, lit: boolean, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = if lit then "SeaCrystalLantern_Lit" else "SeaCrystalLantern_Dim"

	local iron = Color3.fromRGB(58, 66, 78)
	local crystal = if lit then Color3.fromRGB(88, 238, 255) else Color3.fromRGB(48, 64, 76)
	local ribbonCol = if lit then Color3.fromRGB(118, 246, 238) else Color3.fromRGB(64, 72, 82)

	local anchor = part(m, "ChainAnchor", Vector3.new(0.24, 1.5, 0.24), cf * CFrame.new(0, 0.75, 0), iron, Enum.Material.Metal)
	part(m, "CageCap", Vector3.new(1.1, 0.22, 1.1), cf * CFrame.new(0, -0.05, 0), iron, Enum.Material.Metal)
	local core = part(m, "CrystalCore", Vector3.new(0.76, 1.05, 0.76), cf * CFrame.new(0, -0.68, 0), crystal, if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic, if lit then 0.08 else 0.45)
	part(m, "CageBase", Vector3.new(0.95, 0.20, 0.95), cf * CFrame.new(0, -1.26, 0), iron, Enum.Material.Metal)
	local ribbon = part(m, "WindRibbon", Vector3.new(0.16, 1.25, 0.42), cf * CFrame.new(0, -1.96, 0), ribbonCol, Enum.Material.Fabric)
	ribbon:SetAttribute("IsLanternRibbon", true)

	if lit then
		local pl = Instance.new("PointLight")
		pl.Color = crystal
		pl.Range = 22
		pl.Brightness = 1.35
		pl.Parent = core
	end

	m.PrimaryPart = anchor
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildWindGustVent(cf: CFrame, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "MountainWindVent"
	local stone = Color3.fromRGB(108, 118, 132)
	local ventCol = Color3.fromRGB(54, 64, 76)
	local base = part(m, "VentFrame", Vector3.new(3.6, 0.30, 3.6), cf * CFrame.new(0, 0.20, 0), stone, Enum.Material.Cobblestone, 0, true)
	for i = -1, 1 do
		part(m, "Grate_" .. tostring(i + 2), Vector3.new(3.0, 0.18, 0.46), cf * CFrame.new(0, 0.42, i * 0.92), ventCol, Enum.Material.Metal)
	end
	part(m, "VentGlow", Vector3.new(2.4, 0.14, 2.4), cf * CFrame.new(0, 0.35, 0), Color3.fromRGB(142, 232, 255), Enum.Material.Neon, 0.35)
	m.PrimaryPart = base
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildMirrorPedestal(cf: CFrame, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "CrystalMirrorPedestal"
	local stone = Color3.fromRGB(118, 128, 142)
	local crystal = Color3.fromRGB(128, 246, 255)
	local base = part(m, "Pedestal", Vector3.new(2.8, 3.2, 2.8), cf * CFrame.new(0, 1.6, 0), stone, Enum.Material.Limestone, 0, true)
	part(m, "MirrorFrame", Vector3.new(2.6, 2.4, 0.42), cf * CFrame.new(0, 4.4, 0), Color3.fromRGB(204, 158, 68), Enum.Material.Metal)
	part(m, "MirrorGlass", Vector3.new(2.1, 1.9, 0.48), cf * CFrame.new(0, 4.4, 0), crystal, Enum.Material.Neon, 0.2)
	m.PrimaryPart = base
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildMazeVaultChest(cf: CFrame, kind: "Volcano" | "Mountain", parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = if kind == "Volcano" then "VolcanoVaultChest" else "MountainVaultChest"

	local bodyCol = if kind == "Volcano" then Color3.fromRGB(48, 36, 44) else Color3.fromRGB(122, 78, 44)
	local trimCol = if kind == "Volcano" then Color3.fromRGB(255, 168, 48) else Color3.fromRGB(98, 228, 246)
	local glowCol = if kind == "Volcano" then Color3.fromRGB(255, 122, 34) else Color3.fromRGB(108, 242, 255)

	local base = part(m, "ChestBase", Vector3.new(5.6, 2.4, 3.6), cf * CFrame.new(0, 1.2, 0), bodyCol, Enum.Material.SmoothPlastic, 0, true)
	part(m, "ChestLid", Vector3.new(5.8, 1.4, 3.8), cf * CFrame.new(0, 3.1, 0), bodyCol, Enum.Material.SmoothPlastic, 0, true)
	part(m, "TrimFront", Vector3.new(5.9, 0.42, 0.24), cf * CFrame.new(0, 2.4, -1.85), trimCol, Enum.Material.Metal)
	part(m, "TrimLock", Vector3.new(0.95, 1.15, 0.34), cf * CFrame.new(0, 2.4, -1.92), glowCol, Enum.Material.Neon)

	local pl = Instance.new("PointLight")
	pl.Color = glowCol
	pl.Range = 20
	pl.Brightness = 1.4
	pl.Shadows = false
	pl.Enabled = false
	pl:SetAttribute("MazeId", kind)
	CollectionService:AddTag(pl, "MazeLight")
	pl.Parent = base

	m.PrimaryPart = base
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildFutureRewardPedestal(cf: CFrame, kind: "Volcano" | "Mountain", parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = if kind == "Volcano" then "VolcanoFutureRewardPedestal" else "MountainFutureRewardPedestal"

	local stoneCol = if kind == "Volcano" then Color3.fromRGB(40, 34, 42) else Color3.fromRGB(106, 118, 134)
	local rimCol = Color3.fromRGB(224, 174, 62)
	local relicCol = if kind == "Volcano" then Color3.fromRGB(255, 118, 36) else Color3.fromRGB(96, 236, 255)

	local plinth = part(m, "PedestalPlinth", Vector3.new(4.2, 1.2, 4.2), cf * CFrame.new(0, 0.6, 0), stoneCol, Enum.Material.Basalt, 0, true)
	part(m, "PedestalPillar", Vector3.new(2.8, 2.2, 2.8), cf * CFrame.new(0, 2.3, 0), stoneCol, Enum.Material.Slate, 0, true)
	part(m, "BrassCap", Vector3.new(3.2, 0.32, 3.2), cf * CFrame.new(0, 3.56, 0), rimCol, Enum.Material.Metal)

	local rewards = if kind == "Volcano" then MazeConfig.Volcano.Rewards else MazeConfig.Mountain.Rewards
	local customId = rewards and rewards.customPedestalModelId
	local signText = if kind == "Volcano" then "VOLCANO REWARD PEDESTAL\nComing Soon!" else "MOUNTAIN RELIC PEDESTAL\nComing Soon!"
	local signOffsetY = 6.8

	if customId == "PoseidonRod" then
		-- Glowing aqua-gold Atlantean seal ring on the brass cap
		part(m, "AtlanteanSealRing", Vector3.new(2.55, 0.12, 2.55), cf * CFrame.new(0, 3.78, 0), Color3.fromRGB(58, 232, 255), Enum.Material.Neon, 0.25)
		local rodShowcase = RodModelBuilder.buildShowcaseModel("PoseidonRod", 5, false)
		rodShowcase.Name = "PedestalPoseidonRod"
		-- Heroic upward diagonal pose clear of the Atlantean Seal Ring below & signboard above!
		rodShowcase:PivotTo(cf * CFrame.new(0, 4.75, 0) * CFrame.Angles(math.rad(58), math.rad(28), math.rad(10)))
		rodShowcase.Parent = m
		signText = "POSEIDON'S TRIDENT ROD\nMessina Chapter Vault Relic"
		signOffsetY = 11.6
	else
		-- Placeholder floating crystal (replaced automatically once customPedestalModelId is set in MazeConfig)
		part(m, "PlaceholderRelicCrystal", Vector3.new(1.1, 1.9, 1.1), cf * CFrame.new(0, 5.2, 0) * CFrame.Angles(math.rad(15), math.rad(45), 0), relicCol, Enum.Material.Neon, 0.16)
	end

	PropKit.createWorldSignboard({
		name = "PedestalSign",
		parent = plinth,
		size = UDim2.fromOffset(252, 50),
		studsOffset = Vector3.new(0, signOffsetY, 0),
		maxDistance = 30,
		text = signText,
		accentColor = rimCol,
	})

	m.PrimaryPart = plinth
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildMazeReturnWaystone(cf: CFrame, kind: "Volcano" | "Mountain", parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = if kind == "Volcano" then "AncientVolcanoWaystone" else "AncientReturnWaystone"

	local stoneCol = if kind == "Volcano" then Color3.fromRGB(46, 38, 44) else Color3.fromRGB(102, 114, 128)
	local runeCol = if kind == "Volcano" then Color3.fromRGB(255, 132, 42) else Color3.fromRGB(92, 234, 255)

	local base = part(m, "WaystoneBase", Vector3.new(4.2, 1.0, 4.2), cf * CFrame.new(0, 0.5, 0), stoneCol, Enum.Material.Cobblestone, 0, true)
	local obelisk = part(m, "WaystoneObelisk", Vector3.new(2.0, 5.8, 2.0), cf * CFrame.new(0, 3.9, 0), stoneCol, Enum.Material.Slate, 0, true)
	part(m, "RuneBand", Vector3.new(2.14, 0.9, 2.14), cf * CFrame.new(0, 4.6, 0), runeCol, Enum.Material.Neon)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = if kind == "Volcano" then "VolcanoWaystoneReturnPrompt" else "WaystoneReturnPrompt"
	prompt.ObjectText = if kind == "Volcano" then "Volcano Return Waystone" else "Ancient Return Waystone"
	prompt.ActionText = "Return to Entrance"
	prompt.MaxActivationDistance = 12
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = obelisk

	m.PrimaryPart = base
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildEntranceLoreTablet(cf: CFrame, kind: "Volcano" | "Mountain", parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = if kind == "Volcano" then "VolcanoLoreTablet" else "MountainLoreTablet"

	local stoneCol = if kind == "Volcano" then Color3.fromRGB(44, 38, 44) else Color3.fromRGB(108, 118, 130)
	local trimCol = if kind == "Volcano" then Color3.fromRGB(255, 142, 46) else Color3.fromRGB(102, 232, 255)

	local plinth = part(m, "TabletBase", Vector3.new(3.8, 1.1, 2.2), cf * CFrame.new(0, 0.55, 0), stoneCol, Enum.Material.Slate, 0, true)
	local slab = part(m, "TabletSlab", Vector3.new(3.2, 4.0, 0.75), cf * CFrame.new(0, 3.1, 0), stoneCol, Enum.Material.Basalt, 0, true)
	part(m, "TabletRune", Vector3.new(2.8, 0.24, 0.84), cf * CFrame.new(0, 4.7, 0), trimCol, Enum.Material.Neon)

	PropKit.createWorldSignboard({
		name = "LoreTabletSign",
		parent = slab,
		size = UDim2.fromOffset(268, 66),
		studsOffset = Vector3.new(0, 3.2, 0),
		maxDistance = 30,
		text = if kind == "Volcano"
			then "STROMBOLI LABYRINTH\nDANGER: Lethal traps & roaming\ncastaways — proceed with caution!"
			else "MONTE PELORO LABYRINTH\nALERT: Shifting seals, icy chasms\n& rolling boulders ahead!",
		accentColor = trimCol,
	})

	m.PrimaryPart = plinth
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildMagmaGeyserVent(cf: CFrame, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "MagmaGeyserVent"
	local rim = part(m, "GeyserRim", Vector3.new(5.4, 0.38, 5.4), cf * CFrame.new(0, 0.24, 0), Color3.fromRGB(48, 36, 36), Enum.Material.Basalt, 0, false)
	local core = part(m, "GeyserCore", Vector3.new(3.6, 0.36, 3.6), cf * CFrame.new(0, 0.34, 0), Color3.fromRGB(255, 110, 28), Enum.Material.Neon, 0.2, false)
	local plume = part(m, "GeyserPlume", Vector3.new(3.2, 12.0, 3.2), cf * CFrame.new(0, 6.2, 0), Color3.fromRGB(255, 84, 18), Enum.Material.Neon, 1.0, false)
	plume.CanCollide = false
	m.PrimaryPart = rim
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildObsidianSweeperBlade(cf: CFrame, cellSize: number, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "ObsidianSweeperBlade"
	local pivot = part(m, "BladePivot", Vector3.new(2.0, 0.8, 2.0), cf * CFrame.new(0, 13.7, 0), Color3.fromRGB(42, 36, 44), Enum.Material.Metal, 0, false)
	local rod = part(m, "BladeArm", Vector3.new(0.45, 9.8, 0.45), cf * CFrame.new(0, 8.8, 0), Color3.fromRGB(72, 62, 68), Enum.Material.Metal, 0, false)
	local blade = part(m, "BladeEdge", Vector3.new(cellSize * 0.58, 1.8, 0.55), cf * CFrame.new(0, 3.4, 0), Color3.fromRGB(255, 72, 26), Enum.Material.Neon, 0.15, false)
	rod.CanCollide = false
	blade.CanCollide = false
	m.PrimaryPart = pivot
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildRollingBoulder(cf: CFrame, diameter: number, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "RollingBoulder"
	local d = diameter
	local core = part(m, "BoulderCore", Vector3.new(d, d, d), cf * CFrame.new(0, d * 0.5, 0), Color3.fromRGB(118, 126, 136), Enum.Material.Slate, 0, false)
	part(m, "BoulderBandA", Vector3.new(d * 1.06, d * 0.72, d * 0.72), cf * CFrame.new(0, d * 0.5, 0), Color3.fromRGB(96, 104, 114), Enum.Material.Cobblestone, 0, false)
	part(m, "BoulderBandB", Vector3.new(d * 0.72, d * 0.64, d * 1.06), cf * CFrame.new(0, d * 0.5, 0), Color3.fromRGB(142, 152, 164), Enum.Material.Limestone, 0, false)
	m.PrimaryPart = core
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildCollapseTile(cf: CFrame, cellSize: number, kind: "Volcano" | "Mountain", parent: Instance?): BasePart
	local col = if kind == "Volcano" then Color3.fromRGB(52, 38, 38) else Color3.fromRGB(164, 224, 244)
	local mat = if kind == "Volcano" then Enum.Material.CrackedLava else Enum.Material.Glacier
	local p = part(parent, "CollapseTile_" .. kind, Vector3.new(cellSize - 2.12, 1.16, cellSize - 2.12), cf * CFrame.new(0, -0.54, 0), col, mat, 0, true)
	p:SetAttribute("OrigColor", col)
	p.CanTouch = true
	return p
end

function MazeProps.buildDecoyLantern(cf: CFrame, parent: Instance?): Model
	return MazeProps.buildSeaCrystalLantern(cf, false, parent)
end

function MazeProps.buildDecoyMimicChest(cf: CFrame, parent: Instance?): Model
	local m = MazeProps.buildMazeVaultChest(cf, "Mountain", parent)
	m.Name = "DecoyMimicChest"
	return m
end

return MazeProps
