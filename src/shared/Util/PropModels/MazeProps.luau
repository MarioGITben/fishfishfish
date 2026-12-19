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

-- Verified zero-warning VFX Studio textures for Vault Portals, Pedestals & Chests
local VAULT_VFX_TEX = {
	SwirlWhirlpool = "rbxassetid://14186707980",
	SwirlVortexRing = "rbxassetid://12386390257",
	BubbleRing = "rbxassetid://86803327592449",
	DiamondSparkle = "rbxasset://textures/particles/sparkles_main.dds",
}

local function tagMazeLight(pl: PointLight, mazeId: string)
	pl.Shadows = false
	pl.Enabled = false
	pl:SetAttribute("MazeId", mazeId)
	CollectionService:AddTag(pl, "MazeLight")
end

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

function MazeProps.buildMazeVaultChest(cf: CFrame, kind: "Volcano" | "Mountain", parent: Instance?, isMimic: boolean?): Model
	local mimic = (isMimic == true)
	local m = Instance.new("Model")
	m.Name = if mimic then "DecoyMimicChest" elseif kind == "Volcano" then "VolcanoVaultChest" else "MountainVaultChest"

	local isVolc = (kind == "Volcano")
	local bodyCol = if isVolc then Color3.fromRGB(38, 30, 38) else Color3.fromRGB(112, 68, 38)
	local bodyAccent = if isVolc then Color3.fromRGB(54, 42, 52) else Color3.fromRGB(138, 86, 48)
	local trimCol = if isVolc then Color3.fromRGB(224, 162, 54) else Color3.fromRGB(218, 178, 72)
	local glowCol = if mimic
		then Color3.fromRGB(168, 118, 255)
		elseif isVolc then Color3.fromRGB(255, 128, 36)
		else Color3.fromRGB(76, 238, 255)
	local coolCol = if isVolc then Color3.fromRGB(112, 68, 56) else Color3.fromRGB(86, 118, 134)

	-- Single clean invisible collision hull (decorative geometry stays CanCollide = false for silky movement!)
	local base = part(m, "ChestBase", Vector3.new(5.8, 2.8, 3.8), cf * CFrame.new(0, 1.4, 0), bodyCol, Enum.Material.SmoothPlastic, 1, true)
	base.CanQuery = true

	-- 4 forged corner claw feet
	for _, fx in ipairs({ -2.42, 2.42 }) do
		for _, fz in ipairs({ -1.42, 1.42 }) do
			part(m, "ChestFoot", Vector3.new(0.76, 0.42, 0.76), cf * CFrame.new(fx, 0.21, fz), trimCol, Enum.Material.Metal)
		end
	end

	-- Recessed hollow coffer body so opening the hinged lid reveals the real treasure hoard inside!
	part(m, "CofferFloor", Vector3.new(5.52, 0.44, 3.52), cf * CFrame.new(0, 0.62, 0), bodyCol, Enum.Material.SmoothPlastic)
	part(m, "CofferWallFront", Vector3.new(5.52, 1.56, 0.40), cf * CFrame.new(0, 1.60, -1.56), bodyCol, Enum.Material.SmoothPlastic)
	part(m, "CofferWallBack", Vector3.new(5.52, 1.56, 0.40), cf * CFrame.new(0, 1.60, 1.56), bodyCol, Enum.Material.SmoothPlastic)
	part(m, "CofferWallLeft", Vector3.new(0.42, 1.56, 2.74), cf * CFrame.new(-2.55, 1.60, 0), bodyCol, Enum.Material.SmoothPlastic)
	part(m, "CofferWallRight", Vector3.new(0.42, 1.56, 2.74), cf * CFrame.new(2.55, 1.60, 0), bodyCol, Enum.Material.SmoothPlastic)

	-- Heavy forged metal banding & HOLLOW 4-bar upper rim frame (>= 0.06 st proud of walls -> zero Z-fighting, exposes real coffer interior when lid opens!)
	part(m, "LowerBand", Vector3.new(5.68, 0.28, 3.68), cf * CFrame.new(0, 0.92, 0), trimCol, Enum.Material.Metal)
	part(m, "UpperRimFront", Vector3.new(5.74, 0.26, 0.56), cf * CFrame.new(0, 2.30, -1.58), trimCol, Enum.Material.Metal)
	part(m, "UpperRimBack", Vector3.new(5.74, 0.26, 0.56), cf * CFrame.new(0, 2.30, 1.58), trimCol, Enum.Material.Metal)
	part(m, "UpperRimLeft", Vector3.new(0.56, 0.26, 2.64), cf * CFrame.new(-2.59, 2.30, 0), trimCol, Enum.Material.Metal)
	part(m, "UpperRimRight", Vector3.new(0.56, 0.26, 2.64), cf * CFrame.new(2.59, 2.30, 0), trimCol, Enum.Material.Metal)
	for _, bx in ipairs({ -2.68, -1.30, 1.30, 2.68 }) do
		part(m, "FrontStrap", Vector3.new(0.32, 1.54, 0.14), cf * CFrame.new(bx, 1.60, -1.82), trimCol, Enum.Material.Metal)
		part(m, "BackStrap", Vector3.new(0.32, 1.54, 0.14), cf * CFrame.new(bx, 1.60, 1.82), trimCol, Enum.Material.Metal)
	end
	for _, sx in ipairs({ -2.86, 2.86 }) do
		part(m, "SideHandle", Vector3.new(0.18, 0.54, 1.10), cf * CFrame.new(sx, 1.58, 0), trimCol, Enum.Material.Metal)
	end

	-- Overflowing Recessed Treasure Hoard nestled inside the hollow coffer (vividly revealed when the hinged lid swings open +65 deg!)
	part(m, "TreasureCavityShadow", Vector3.new(4.68, 0.16, 2.72), cf * CFrame.new(0, 1.06, 0), Color3.fromRGB(48, 32, 18), Enum.Material.SmoothPlastic)
	part(m, "TreasureGoldBase", Vector3.new(4.56, 0.62, 2.60), cf * CFrame.new(0, 1.44, 0), Color3.fromRGB(238, 184, 46), Enum.Material.Metal)
	part(m, "TreasureGoldMound", Vector3.new(3.76, 0.52, 1.96), cf * CFrame.new(0, 1.92, 0), Color3.fromRGB(255, 212, 66), Enum.Material.Metal)
	part(m, "TreasureGoldPeak", Vector3.new(2.35, 0.34, 1.22), cf * CFrame.new(0, 2.24, 0), Color3.fromRGB(255, 228, 96), Enum.Material.Metal)
	part(m, "TreasureBar_1", Vector3.new(0.92, 0.30, 0.44), cf * CFrame.new(-1.55, 2.18, -0.35) * CFrame.Angles(math.rad(12), math.rad(28), math.rad(-8)), Color3.fromRGB(255, 222, 82), Enum.Material.Metal)
	part(m, "TreasureBar_2", Vector3.new(0.92, 0.30, 0.44), cf * CFrame.new(1.52, 2.18, 0.32) * CFrame.Angles(math.rad(-10), math.rad(-22), math.rad(10)), Color3.fromRGB(255, 222, 82), Enum.Material.Metal)
	for idx, gx in ipairs({ -1.18, 0, 1.18 }) do
		local gemCol = if idx == 2 then glowCol elseif isVolc then Color3.fromRGB(255, 198, 74) else Color3.fromRGB(168, 252, 255)
		local gemY = if idx == 2 then 2.40 else 2.28
		part(m, "TreasureGem_" .. tostring(idx), Vector3.new(0.54, 0.54, 0.54), cf * CFrame.new(gx, gemY, (idx - 2) * 0.22) * CFrame.Angles(math.rad(35), math.rad(45), 0), gemCol, Enum.Material.Neon)
	end

	-- Glowing Biome Keystone Clasp on Front Rim
	part(m, "TrimFront", Vector3.new(1.52, 1.12, 0.22), cf * CFrame.new(0, 2.28, -1.92), trimCol, Enum.Material.Metal)
	local lockPart = part(m, "TrimLock", Vector3.new(0.88, 0.88, 0.20), cf * CFrame.new(0, 2.28, -2.02) * CFrame.Angles(0, 0, math.rad(45)), glowCol, Enum.Material.Neon)
	lockPart:SetAttribute("ReadyColor", glowCol)
	lockPart:SetAttribute("CooldownColor", coolCol)

	-- Articulated Hinged Domed Lid (swings open 65 deg around rear LidHingePivot on claim!)
	local lidModel = Instance.new("Model")
	lidModel.Name = "ChestLidModel"
	lidModel.Parent = m
	local hingeCF = cf * CFrame.new(0, 2.40, 1.82)
	local lidPivot = part(lidModel, "LidHingePivot", Vector3.new(0.2, 0.2, 0.2), hingeCF, trimCol, Enum.Material.Metal, 1, false)
	lidModel.PrimaryPart = lidPivot
	lidModel:SetAttribute("ClosedPivotCF", hingeCF)

	-- Stepped domed MagicaVoxel lid body & crown
	local lidLower = part(lidModel, "ChestLid", Vector3.new(5.84, 0.62, 3.86), cf * CFrame.new(0, 2.74, 0), bodyCol, Enum.Material.SmoothPlastic)
	part(lidModel, "LidDomeMid", Vector3.new(5.54, 0.52, 3.06), cf * CFrame.new(0, 3.28, 0), bodyAccent, Enum.Material.SmoothPlastic)
	part(lidModel, "LidDomeTop", Vector3.new(5.32, 0.28, 1.84), cf * CFrame.new(0, 3.66, 0), bodyCol, Enum.Material.SmoothPlastic)
	for _, bx in ipairs({ -2.66, -1.30, 1.30, 2.66 }) do
		part(lidModel, "LidStrapBase", Vector3.new(0.36, 0.68, 3.96), cf * CFrame.new(bx, 2.75, 0), trimCol, Enum.Material.Metal)
		part(lidModel, "LidStrapCrown", Vector3.new(0.36, 0.58, 3.16), cf * CFrame.new(bx, 3.30, 0), trimCol, Enum.Material.Metal)
		part(lidModel, "LidStrapTop", Vector3.new(0.36, 0.34, 1.94), cf * CFrame.new(bx, 3.68, 0), trimCol, Enum.Material.Metal)
	end
	for _, hx in ipairs({ -1.85, 1.85 }) do
		part(lidModel, "RearHinge", Vector3.new(0.56, 0.44, 0.34), cf * CFrame.new(hx, 2.42, 1.96), trimCol, Enum.Material.Metal)
	end
	-- Top glowing biome crest inlaid on the lid ridge
	part(lidModel, "LidCrestGlow", Vector3.new(1.42, 0.14, 0.72), cf * CFrame.new(0, 3.84, 0), glowCol, Enum.Material.Neon)

	-- Ready-state ambient golden/cyan treasure dust (PerfTier-budgeted by MazeController; omitted on mimic decoys)
	if not mimic then
		local shimmer = Instance.new("ParticleEmitter")
		shimmer.Name = "VaultChestShimmer"
		shimmer.Texture = VAULT_VFX_TEX.DiamondSparkle
		shimmer.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 240)),
			ColorSequenceKeypoint.new(0.5, glowCol),
			ColorSequenceKeypoint.new(1, trimCol),
		})
		shimmer.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(0.35, 0.34),
			NumberSequenceKeypoint.new(1, 0),
		})
		shimmer.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.20),
			NumberSequenceKeypoint.new(0.75, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		shimmer.Lifetime = NumberRange.new(0.9, 1.6)
		shimmer.Speed = NumberRange.new(1.2, 2.6)
		shimmer.Acceleration = Vector3.new(0, 1.4, 0)
		shimmer.SpreadAngle = Vector2.new(35, 35)
		shimmer.RotSpeed = NumberRange.new(-90, 90)
		shimmer.EmissionDirection = Enum.NormalId.Top
		shimmer.LightEmission = 1
		shimmer.LightInfluence = 0
		shimmer.Rate = 6
		shimmer:SetAttribute("BaseRate", 6)
		shimmer.Enabled = false
		shimmer.Parent = lidLower
	end

	local pl = Instance.new("PointLight")
	pl.Color = if isVolc then glowCol else Color3.fromRGB(255, 226, 154)
	pl.Range = if isVolc then 20 else 16
	pl.Brightness = if isVolc then 1.35 else 0.85
	tagMazeLight(pl, kind)
	pl.Parent = base

	m:SetAttribute("MazeId", kind)
	m:SetAttribute("IsMimic", mimic)
	CollectionService:AddTag(m, "MazeVaultChest")
	m.PrimaryPart = base
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildFutureRewardPedestal(cf: CFrame, kind: "Volcano" | "Mountain", parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = if kind == "Volcano" then "VolcanoFutureRewardPedestal" else "MountainFutureRewardPedestal"

	local isVolc = (kind == "Volcano")
	local stoneCol = if isVolc then Color3.fromRGB(38, 32, 40) else Color3.fromRGB(108, 122, 138)
	local stoneAccent = if isVolc then Color3.fromRGB(52, 42, 52) else Color3.fromRGB(132, 146, 162)
	local rimCol = Color3.fromRGB(224, 174, 62)
	local relicCol = if isVolc then Color3.fromRGB(255, 118, 36) else Color3.fromRGB(72, 240, 255)

	-- Stepped ceremonial octagonal-feel altar base (0 Studs, smooth step colliders!)
	local plinth = part(m, "PedestalPlinth", Vector3.new(4.8, 0.70, 4.8), cf * CFrame.new(0, 0.35, 0), stoneCol, if isVolc then Enum.Material.Basalt else Enum.Material.Limestone, 0, true)
	part(m, "PedestalSubStep", Vector3.new(3.8, 0.56, 3.8), cf * CFrame.new(0, 0.98, 0), stoneAccent, Enum.Material.Slate, 0, true)
	local pillar = part(m, "PedestalPillar", Vector3.new(2.55, 2.25, 2.55), cf * CFrame.new(0, 2.38, 0), stoneCol, Enum.Material.Slate, 0, true)
	-- 4 forged brass corner flutes + glowing vertical rune bands (+0.06 st proud -> zero Z-fighting!)
	for _, fx in ipairs({ -1.24, 1.24 }) do
		for _, fz in ipairs({ -1.24, 1.24 }) do
			part(m, "PillarFlute", Vector3.new(0.28, 2.18, 0.28), cf * CFrame.new(fx, 2.38, fz), rimCol, Enum.Material.Metal)
		end
	end
	part(m, "BrassCap", Vector3.new(3.55, 0.38, 3.55), cf * CFrame.new(0, 3.68, 0), rimCol, Enum.Material.Metal)

	-- Glowing concentric floor seal cleanly +0.06 st above BrassCap
	local sealRing = part(m, "AtlanteanSealRing", Vector3.new(2.90, 0.10, 2.90), cf * CFrame.new(0, 3.94, 0), relicCol, Enum.Material.Neon, 0.18)

	-- Horizontal VFX-Studio Swirling Containment Halo + Rising Sparkles (PerfTier-scaled by MazeController!)
	local haloAtt = Instance.new("Attachment")
	haloAtt.Name = "PedestalHaloAtt"
	haloAtt.Position = Vector3.new(0, 0.12, 0)
	haloAtt.Parent = sealRing

	local haloEm = Instance.new("ParticleEmitter")
	haloEm.Name = "PedestalAuraHalo"
	haloEm.Texture = VAULT_VFX_TEX.SwirlVortexRing
	haloEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	haloEm.EmissionDirection = Enum.NormalId.Top
	haloEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 255)),
		ColorSequenceKeypoint.new(0.5, relicCol),
		ColorSequenceKeypoint.new(1, rimCol),
	})
	haloEm.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.1),
		NumberSequenceKeypoint.new(0.5, 3.7),
		NumberSequenceKeypoint.new(1, 4.1),
	})
	haloEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.78),
		NumberSequenceKeypoint.new(0.25, 0.22),
		NumberSequenceKeypoint.new(0.75, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	haloEm.Lifetime = NumberRange.new(1.05, 1.15)
	haloEm.Speed = NumberRange.new(0.01, 0.01)
	haloEm.RotSpeed = NumberRange.new(95, 120)
	haloEm.Rotation = NumberRange.new(0, 360)
	haloEm.LockedToPart = true
	haloEm.LightEmission = 1
	haloEm.LightInfluence = 0
	haloEm.Rate = 2.0
	haloEm:SetAttribute("BaseRate", 2.0)
	haloEm.Enabled = false
	haloEm.Parent = haloAtt

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "PedestalMotes"
	motes.Texture = VAULT_VFX_TEX.DiamondSparkle
	motes.Color = ColorSequence.new(Color3.fromRGB(255, 255, 245), relicCol)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(0.35, 0.30),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	motes.Lifetime = NumberRange.new(1.0, 1.7)
	motes.Speed = NumberRange.new(1.4, 2.8)
	motes.SpreadAngle = Vector2.new(28, 28)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Rate = 7
	motes:SetAttribute("BaseRate", 7)
	motes.Enabled = false
	motes.Parent = sealRing

	local pl = Instance.new("PointLight")
	pl.Color = if isVolc then relicCol else Color3.fromRGB(128, 238, 255)
	pl.Range = 22
	pl.Brightness = if isVolc then 1.65 else 1.45
	tagMazeLight(pl, kind)
	pl.Parent = sealRing

	local rewards = if isVolc then MazeConfig.Volcano.Rewards else MazeConfig.Mountain.Rewards
	local customId = rewards and rewards.customPedestalModelId
	local signText = if isVolc then "VOLCANO RELIC ALTAR\nAncient Relic Coming Soon!" else "MOUNTAIN RELIC ALTAR\nAncient Relic Coming Soon!"
	local signOffsetY = 8.4
	local relicTargetName = "RelicFloatGroup"

	if customId == "PoseidonRod" then
		-- Ceiling-Safe Heroic Levitating Poseidon's Trident Rod (scaled 0.68x & exact bbox-centered at Y=7.10 -> peak Y<=10.1, 3.7 st clear of 13.8 ceiling!)
		local rodShowcase = RodModelBuilder.buildShowcaseModel("PoseidonRod", 5, false)
		rodShowcase.Name = "PedestalPoseidonRod"
		rodShowcase:ScaleTo(0.68)
		local targetOrient = cf * CFrame.Angles(math.rad(28), math.rad(24), math.rad(8))
		rodShowcase:PivotTo(targetOrient)
		local bbCF = rodShowcase:GetBoundingBox()
		local desiredCenter = (cf * CFrame.new(0, 7.10, 0)).Position
		local delta = desiredCenter - bbCF.Position
		local finalPivot = rodShowcase:GetPivot() + delta
		rodShowcase:PivotTo(finalPivot)
		rodShowcase:SetAttribute("BasePivotCF", finalPivot)
		rodShowcase:SetAttribute("SpinAnchorPos", desiredCenter)
		rodShowcase.Parent = m

		-- Interactive Pedestal Prompt so players walking straight to the Trident can claim or inspect Messina Contract progress!
		local pedPrompt = Instance.new("ProximityPrompt")
		pedPrompt.Name = "MountainPedestalPrompt"
		pedPrompt.ObjectText = "Poseidon's Trident Rod"
		pedPrompt.ActionText = "Claim / Inspect Trident"
		pedPrompt.MaxActivationDistance = 13
		pedPrompt.HoldDuration = 0
		pedPrompt.RequiresLineOfSight = false
		pedPrompt.Style = Enum.ProximityPromptStyle.Custom
		pedPrompt.Parent = pillar

		relicTargetName = "PedestalPoseidonRod"
		signText = "POSEIDON'S TRIDENT ROD\nMessina Chapter Vault Relic"
		signOffsetY = 10.6
	else
		-- Sculpted Floating Magma-Heart / Sea-Crystal Relic inside a tilted brass orbital gyro ring (client-levitated!)
		local floatGrp = Instance.new("Model")
		floatGrp.Name = "RelicFloatGroup"
		local floatCenter = cf * CFrame.new(0, 6.25, 0)
		local floatRoot = part(floatGrp, "RelicCorePivot", Vector3.new(0.2, 0.2, 0.2), floatCenter, relicCol, Enum.Material.Neon, 1, false)
		floatGrp.PrimaryPart = floatRoot
		part(floatGrp, "RelicCrystalCore", Vector3.new(1.15, 2.05, 1.15), floatCenter * CFrame.Angles(math.rad(16), math.rad(45), 0), relicCol, Enum.Material.Neon, 0.10)
		part(floatGrp, "RelicCrystalCross", Vector3.new(1.48, 1.22, 1.48), floatCenter * CFrame.Angles(math.rad(-14), math.rad(22), math.rad(12)), Color3.fromRGB(255, 224, 128), Enum.Material.Neon, 0.26)
		-- Tilted 4-bar brass orbital gyro ring
		local ringTilt = floatCenter * CFrame.Angles(math.rad(22), 0, math.rad(-18))
		for i = 0, 3 do
			local rot = CFrame.Angles(0, math.rad(i * 90), 0)
			part(floatGrp, "GyroBar_" .. tostring(i + 1), Vector3.new(2.25, 0.16, 0.22), ringTilt * rot * CFrame.new(0, 0, -1.16), rimCol, Enum.Material.Metal)
		end
		floatGrp:SetAttribute("BasePivotCF", floatCenter)
		floatGrp:SetAttribute("SpinAnchorPos", floatCenter.Position)
		floatGrp.Parent = m
		signOffsetY = 8.8
	end

	PropKit.createWorldSignboard({
		name = "PedestalSign",
		parent = plinth,
		size = UDim2.fromOffset(260, 52),
		studsOffset = Vector3.new(0, signOffsetY, 0),
		maxDistance = 32,
		text = signText,
		accentColor = rimCol,
	})

	m:SetAttribute("MazeId", kind)
	m:SetAttribute("RelicTargetName", relicTargetName)
	CollectionService:AddTag(m, "MazeVaultPedestal")
	m.PrimaryPart = plinth
	if parent then m.Parent = parent end
	return m
end

function MazeProps.buildMazeReturnPortal(cf: CFrame, kind: "Volcano" | "Mountain", parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = if kind == "Volcano" then "AncientVolcanoPortal" else "AncientMountainPortal"

	local isVolc = (kind == "Volcano")
	local stoneCol = if isVolc then Color3.fromRGB(36, 30, 38) else Color3.fromRGB(108, 122, 138)
	local stoneAccent = if isVolc then Color3.fromRGB(52, 42, 50) else Color3.fromRGB(136, 150, 166)
	local trimCol = if isVolc then Color3.fromRGB(218, 156, 52) else Color3.fromRGB(224, 184, 76)
	local runeCol = if isVolc then Color3.fromRGB(255, 126, 36) else Color3.fromRGB(64, 240, 255)
	local coreInnerCol = if isVolc then Color3.fromRGB(255, 214, 108) else Color3.fromRGB(178, 254, 255)
	local stoneMat = if isVolc then Enum.Material.Basalt else Enum.Material.Limestone

	-- 2-step ceremonial archway dais (smooth walkable step-ups, 9.2 st wide x 10.4 st total height -> 3.4 st clear of 13.8 ceiling!)
	local base = part(m, "PortalBase", Vector3.new(9.2, 0.45, 4.6), cf * CFrame.new(0, 0.225, 0), stoneCol, stoneMat, 0, true)
	part(m, "PortalStep", Vector3.new(8.2, 0.40, 3.8), cf * CFrame.new(0, 0.65, 0), stoneAccent, Enum.Material.Slate, 0, true)

	-- Twin sculpted pillars with forged metal collars & recessed vertical glowing rune channels
	for _, px in ipairs({ -3.35, 3.35 }) do
		part(m, "PortalPillar", Vector3.new(1.65, 7.65, 1.85), cf * CFrame.new(px, 4.68, 0), stoneCol, stoneMat, 0, true)
		part(m, "PillarBaseCollar", Vector3.new(2.05, 0.56, 2.25), cf * CFrame.new(px, 1.12, 0), trimCol, Enum.Material.Metal)
		part(m, "PillarMidBand", Vector3.new(1.88, 0.34, 2.08), cf * CFrame.new(px, 4.75, 0), trimCol, Enum.Material.Metal)
		part(m, "PillarCapCollar", Vector3.new(2.10, 0.60, 2.30), cf * CFrame.new(px, 8.28, 0), trimCol, Enum.Material.Metal)
		-- Glowing vertical runes proud on front & back faces (+0.06 st -> zero Z-fighting!)
		part(m, "PillarRuneF", Vector3.new(0.42, 6.20, 0.14), cf * CFrame.new(px, 4.75, -0.98), runeCol, Enum.Material.Neon)
		part(m, "PillarRuneB", Vector3.new(0.42, 6.20, 0.14), cf * CFrame.new(px, 4.75, 0.98), runeCol, Enum.Material.Neon)
	end

	-- Corbeled Archway Lintel & Biome Crown Crest (top Y = 10.35 st!)
	part(m, "PortalLintel", Vector3.new(9.0, 1.12, 2.18), cf * CFrame.new(0, 9.08, 0), stoneCol, stoneMat, 0, true)
	part(m, "LintelTrim", Vector3.new(9.2, 0.28, 2.32), cf * CFrame.new(0, 8.58, 0), trimCol, Enum.Material.Metal)
	part(m, "PortalCrownCap", Vector3.new(6.2, 0.62, 1.72), cf * CFrame.new(0, 9.94, 0), stoneAccent, Enum.Material.Slate)
	part(m, "KeystoneCrest", Vector3.new(1.55, 1.45, 0.52), cf * CFrame.new(0, 9.32, -1.16) * CFrame.Angles(0, 0, math.rad(45)), trimCol, Enum.Material.Metal)
	part(m, "KeystoneGem", Vector3.new(0.86, 0.86, 0.32), cf * CFrame.new(0, 9.32, -1.38) * CFrame.Angles(0, 0, math.rad(45)), coreInnerCol, Enum.Material.Neon)
	if isVolc then
		-- Forged volcanic horns flanking crown
		part(m, "CrownHornL", Vector3.new(0.42, 1.35, 0.42), cf * CFrame.new(-2.45, 10.20, 0) * CFrame.Angles(0, 0, math.rad(24)), trimCol, Enum.Material.Metal)
		part(m, "CrownHornR", Vector3.new(0.42, 1.35, 0.42), cf * CFrame.new(2.45, 10.20, 0) * CFrame.Angles(0, 0, math.rad(-24)), trimCol, Enum.Material.Metal)
	else
		-- Sea-crystal fins flanking crown
		part(m, "CrownFinL", Vector3.new(0.36, 1.28, 0.48), cf * CFrame.new(-2.45, 10.18, 0) * CFrame.Angles(0, 0, math.rad(20)), runeCol, Enum.Material.Neon, 0.14)
		part(m, "CrownFinR", Vector3.new(0.36, 1.28, 0.48), cf * CFrame.new(2.45, 10.18, 0) * CFrame.Angles(0, 0, math.rad(-20)), runeCol, Enum.Material.Neon, 0.14)
	end

	-- Shimmering Translucent Portal Membrane + True 3D VFX-Studio Counter-Spinning Vortex Core!
	local portalCore = part(m, "PortalVortexCore", Vector3.new(4.95, 7.45, 0.24), cf * CFrame.new(0, 4.62, 0), runeCol, Enum.Material.Neon, 0.54, false)
	portalCore.CanQuery = true

	local vortexOuter = Instance.new("ParticleEmitter")
	vortexOuter.Name = "PortalVortexOuter"
	vortexOuter.Texture = VAULT_VFX_TEX.SwirlWhirlpool
	vortexOuter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	vortexOuter.EmissionDirection = Enum.NormalId.Front
	vortexOuter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, coreInnerCol),
		ColorSequenceKeypoint.new(0.45, runeCol),
		ColorSequenceKeypoint.new(1, trimCol),
	})
	vortexOuter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.85),
		NumberSequenceKeypoint.new(0.5, 4.35),
		NumberSequenceKeypoint.new(1, 4.65),
	})
	vortexOuter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.78),
		NumberSequenceKeypoint.new(0.24, 0.16),
		NumberSequenceKeypoint.new(0.76, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	vortexOuter.Lifetime = NumberRange.new(1.0, 1.1)
	vortexOuter.Speed = NumberRange.new(0.01, 0.01)
	vortexOuter.RotSpeed = NumberRange.new(95, 125)
	vortexOuter.Rotation = NumberRange.new(0, 360)
	vortexOuter.LockedToPart = true
	vortexOuter.LightEmission = 1
	vortexOuter.LightInfluence = 0
	vortexOuter.Rate = 2.6
	vortexOuter:SetAttribute("BaseRate", 2.6)
	vortexOuter:SetAttribute("VfxTier", 1)
	vortexOuter.Enabled = false
	vortexOuter.Parent = portalCore

	local vortexInner = Instance.new("ParticleEmitter")
	vortexInner.Name = "PortalVortexInner"
	vortexInner.Texture = VAULT_VFX_TEX.SwirlVortexRing
	vortexInner.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	vortexInner.EmissionDirection = Enum.NormalId.Front
	vortexInner.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), runeCol)
	vortexInner.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.55),
		NumberSequenceKeypoint.new(0.5, 3.00),
		NumberSequenceKeypoint.new(1, 3.30),
	})
	vortexInner.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.80),
		NumberSequenceKeypoint.new(0.24, 0.18),
		NumberSequenceKeypoint.new(0.76, 0.34),
		NumberSequenceKeypoint.new(1, 1),
	})
	vortexInner.Lifetime = NumberRange.new(0.90, 1.00)
	vortexInner.Speed = NumberRange.new(0.01, 0.01)
	vortexInner.RotSpeed = NumberRange.new(-175, -145)
	vortexInner.Rotation = NumberRange.new(0, 360)
	vortexInner.LockedToPart = true
	vortexInner.LightEmission = 1
	vortexInner.LightInfluence = 0
	vortexInner.Rate = 2.4
	vortexInner:SetAttribute("BaseRate", 2.4)
	vortexInner:SetAttribute("VfxTier", 2)
	vortexInner.Enabled = false
	vortexInner.Parent = portalCore

	local motes = Instance.new("ParticleEmitter")
	motes.Name = "PortalAmbientMotes"
	motes.Texture = VAULT_VFX_TEX.DiamondSparkle
	motes.Color = ColorSequence.new(coreInnerCol, runeCol)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(0.35, 0.32),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	motes.Lifetime = NumberRange.new(0.8, 1.4)
	motes.Speed = NumberRange.new(1.6, 3.4)
	motes.SpreadAngle = Vector2.new(65, 65)
	motes.EmissionDirection = Enum.NormalId.Front
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Rate = 8
	motes:SetAttribute("BaseRate", 8)
	motes:SetAttribute("VfxTier", 2)
	motes.Enabled = false
	motes.Parent = portalCore

	local pl = Instance.new("PointLight")
	pl.Color = if isVolc then runeCol else Color3.fromRGB(118, 238, 255)
	pl.Range = 24
	pl.Brightness = if isVolc then 1.85 else 1.55
	tagMazeLight(pl, kind)
	pl.Parent = portalCore

	-- Press-[E] Return Prompt (preserves exact legacy names for seamless server/client routing!)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = if isVolc then "VolcanoWaystoneReturnPrompt" else "WaystoneReturnPrompt"
	prompt.ObjectText = if isVolc then "Volcano Return Portal" else "Atlantean Return Portal"
	prompt.ActionText = "Step Through Portal"
	prompt.MaxActivationDistance = 13
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Parent = portalCore

	m:SetAttribute("MazeId", kind)
	CollectionService:AddTag(m, "MazeVaultPortal")
	m.PrimaryPart = base
	if parent then m.Parent = parent end
	return m
end

-- Backwards-compatible alias
MazeProps.buildMazeReturnWaystone = MazeProps.buildMazeReturnPortal

-- Lightweight, zero-Z-fighting ceremonial room architecture (Dais, Runner Carpet, Braziers, Pilasters & Chandeliers)
function MazeProps.buildVaultSanctuaryDecor(
	spec: {
		daisCF: CFrame,
		daisSize: Vector2,
		runners: { { cf: CFrame, size: Vector2 } },
		braziers: { Vector3 },
		pilasters: { { cf: CFrame, height: number } },
		chandeliers: { Vector3 }?,
	},
	kind: "Volcano" | "Mountain",
	parent: Instance?
): Folder
	local f = Instance.new("Folder")
	f.Name = kind .. "VaultSanctuaryDecor"

	local isVolc = (kind == "Volcano")
	local stoneCol = if isVolc then Color3.fromRGB(40, 32, 42) else Color3.fromRGB(116, 130, 146)
	local stoneTop = if isVolc then Color3.fromRGB(50, 40, 52) else Color3.fromRGB(142, 156, 172)
	local carpetCol = if isVolc then Color3.fromRGB(116, 26, 30) else Color3.fromRGB(28, 74, 132)
	local brassCol = Color3.fromRGB(218, 172, 62)
	local glowCol = if isVolc then Color3.fromRGB(255, 126, 36) else Color3.fromRGB(72, 240, 255)
	local stoneMat = if isVolc then Enum.Material.Basalt else Enum.Material.Limestone

	-- 2-Step Walkable Ceremonial Dais (total height = 0.90 st, crisp brass lip sitting 0.01 st below dark stone top!)
	local dw, dd = spec.daisSize.X, spec.daisSize.Y
	part(f, "DaisStep1", Vector3.new(dw, 0.45, dd), spec.daisCF * CFrame.new(0, 0.225, 0), stoneCol, stoneMat, 0, true)
	part(f, "DaisStep2", Vector3.new(math.max(2, dw - 1.6), 0.45, math.max(2, dd - 1.6)), spec.daisCF * CFrame.new(0, 0.675, 0), stoneTop, Enum.Material.Slate, 0, true)
	part(f, "DaisTrim", Vector3.new(math.max(2, dw - 1.38), 0.12, math.max(2, dd - 1.38)), spec.daisCF * CFrame.new(0, 0.83, 0), brassCol, Enum.Material.Metal)

	-- Ceremonial Carpet Runners (+0.05 st clear above MazeFloor -> zero Z-fighting!)
	for idx, run in ipairs(spec.runners) do
		part(f, "CarpetBorder_" .. tostring(idx), Vector3.new(run.size.X + 0.52, 0.06, run.size.Y + 0.52), run.cf * CFrame.new(0, 0.05, 0), brassCol, Enum.Material.Metal)
		part(f, "CarpetRunner_" .. tostring(idx), Vector3.new(run.size.X, 0.08, run.size.Y), run.cf * CFrame.new(0, 0.08, 0), carpetCol, Enum.Material.Fabric)
	end

	-- Twin Biome Braziers (Flame Cauldron for Volcano; Sea-Crystal Basin for Mountain)
	for idx, bPos in ipairs(spec.braziers) do
		local bCF = CFrame.new(bPos)
		part(f, "BrazierBase_" .. tostring(idx), Vector3.new(2.0, 0.55, 2.0), bCF * CFrame.new(0, 0.275, 0), stoneCol, stoneMat, 0, true)
		part(f, "BrazierStem_" .. tostring(idx), Vector3.new(1.1, 1.55, 1.1), bCF * CFrame.new(0, 1.32, 0), stoneTop, Enum.Material.Slate, 0, true)
		part(f, "BrazierBowl_" .. tostring(idx), Vector3.new(2.15, 0.56, 2.15), bCF * CFrame.new(0, 2.38, 0), brassCol, Enum.Material.Metal)
		local ember = part(f, "BrazierFlame_" .. tostring(idx), Vector3.new(1.45, 0.72, 1.45), bCF * CFrame.new(0, 2.86, 0) * CFrame.Angles(0, math.rad(45), 0), glowCol, Enum.Material.Neon, 0.12)
		local bEm = Instance.new("ParticleEmitter")
		bEm.Name = "BrazierMotes"
		bEm.Texture = VAULT_VFX_TEX.DiamondSparkle
		bEm.Color = ColorSequence.new(Color3.fromRGB(255, 255, 240), glowCol)
		bEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
		bEm.Lifetime = NumberRange.new(0.7, 1.3)
		bEm.Speed = NumberRange.new(1.5, 3.2)
		bEm.SpreadAngle = Vector2.new(25, 25)
		bEm.EmissionDirection = Enum.NormalId.Top
		bEm.LightEmission = 1
		bEm.Rate = 5
		bEm:SetAttribute("BaseRate", 5)
		bEm:SetAttribute("VfxTier", 2)
		bEm:SetAttribute("MazeId", kind)
		bEm.Enabled = false
		CollectionService:AddTag(bEm, "MazeAmbientEmitter")
		bEm.Parent = ember
		local pl = Instance.new("PointLight")
		pl.Color = if isVolc then Color3.fromRGB(255, 162, 68) else Color3.fromRGB(255, 232, 186)
		pl.Range = 22
		pl.Brightness = if isVolc then 1.15 else 0.95
		tagMazeLight(pl, kind)
		pl.Parent = ember
	end

	-- Recessed Wall Pilasters (inset 0.08 st clear of floor & ceiling -> zero Z-fighting!)
	for idx, pil in ipairs(spec.pilasters) do
		local h = pil.height - 0.16
		part(f, "VaultPilaster_" .. tostring(idx), Vector3.new(1.35, h, 0.72), pil.cf * CFrame.new(0, h * 0.5 + 0.08, 0), stoneTop, stoneMat)
		part(f, "PilasterCap_" .. tostring(idx), Vector3.new(1.75, 0.55, 0.96), pil.cf * CFrame.new(0, h - 0.28, 0), brassCol, Enum.Material.Metal)
		part(f, "PilasterRune_" .. tostring(idx), Vector3.new(0.36, h * 0.55, 0.80), pil.cf * CFrame.new(0, h * 0.5, 0), glowCol, Enum.Material.Neon)
	end

	-- Optional Overhead Sea-Crystal Chandeliers (Mountain Royal Hall)
	if spec.chandeliers then
		for idx, cPos in ipairs(spec.chandeliers) do
			local cCF = CFrame.new(cPos)
			part(f, "ChandelierChain_" .. tostring(idx), Vector3.new(0.24, 2.2, 0.24), cCF * CFrame.new(0, -1.1, 0), brassCol, Enum.Material.Metal)
			part(f, "ChandelierRing_" .. tostring(idx), Vector3.new(3.4, 0.26, 3.4), cCF * CFrame.new(0, -2.3, 0), brassCol, Enum.Material.Metal)
			local crystal = part(f, "ChandelierCore_" .. tostring(idx), Vector3.new(1.25, 1.45, 1.25), cCF * CFrame.new(0, -2.4, 0) * CFrame.Angles(0, math.rad(45), 0), glowCol, Enum.Material.Neon, 0.10)
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 236, 196)
			pl.Range = 30
			pl.Brightness = 0.95
			tagMazeLight(pl, kind)
			pl.Parent = crystal
		end
	end

	if parent then f.Parent = parent end
	return f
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
	return MazeProps.buildMazeVaultChest(cf, "Mountain", parent, true)
end

return MazeProps
