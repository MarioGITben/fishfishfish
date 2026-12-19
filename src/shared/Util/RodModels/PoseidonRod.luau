--!strict

-- Poseidon's Trident Rod (Modular 3D 4-Joint Articulated Slim12 PBR Rod + Bold Atlantean Storm Sovereign VFX & Dynamic Lighting)
-- Clones ReplicatedStorage.Assets.RodModels.PoseidonRod (~13.21 st vertical trident, 4 gold-collared blank segments
-- wired to RodFlex_1..4 Motor6Ds), and wraps it in 3 VfxTier-budgeted, high-contrast Atlantean Storm layers:
--   • VfxTier 1 (Essential Core): Luminous core aurora spine (Texture=""), 6-Point Royal Gold-Cyan Spearhead Star Flare,
--     vertical Trident Prong Storm Arcs (Lv.3+), & Day/Night/Bite-reactive Trident Crown PointLight (Shadows=false)
--   • VfxTier 2 (Rich Mid): Bold Ocean Current + Golden Lightning Counter-Helix, Cross-Crown Prong Plasma Bridge (Lv.4+),
--     Gold Collar Electric Sparks (RodCollarSpark), & Royal Diamond Star Sparkles
--   • VfxTier 3 (Flagship Ultra): Trident Neck Storm Vortex Pulse (Lv.4+), Warm Gold Shaft Accent PointLight (Lv.4+),
--     & Billowing Seafoam Wisps / Droplets

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PoseidonRod = {}

PoseidonRod.Id = "PoseidonRod"
PoseidonRod.GripPitchDeg = 24
PoseidonRod.HolsterScale = 0.68

PoseidonRod.VFX_TEXTURES = {
	WaterRibbonBeam = "rbxassetid://12402893521",   -- Wavy flowing ocean current ribbon
	EnergyCoreBeam = "rbxassetid://74970414136395", -- Crisp electric gold-cyan lightning filament
	WaterSlash = "rbxassetid://13189665112",        -- Curved tidal storm slash
	SeafoamPuff = "rbxassetid://131917326401050",   -- Stylized billowing seafoam mist
	BubbleRing = "rbxassetid://86803327592449",     -- Crisp aqua droplet ring
	WaterDroplet = "rbxassetid://79998832137235",   -- Electric storm spark flecks
	DiamondSparkle = "rbxasset://textures/particles/sparkles_main.dds", -- Crisp built-in 4-point diamond star sparkle
	SwirlVortexRing = "rbxassetid://12386390257",   -- Glowing radial vortex ring
	SwirlSeafoamCloud = "rbxassetid://12402864591", -- Swirling abyssal storm cloud
	SwirlWhirlpool = "rbxassetid://14186707980",    -- Stylized whirlpool spiral
	SwirlMaelstrom = "rbxassetid://243432382",      -- Dark-core abyssal maelstrom
}

PoseidonRod.Theme = {
	id = "PoseidonRod",
	archetype = "PierSpinning",
	guidesOnTop = true,
	buttColor = Color3.fromRGB(238, 186, 62),
	buttMat = Enum.Material.Metal,
	gripColorA = Color3.fromRGB(16, 42, 76),
	gripColorB = Color3.fromRGB(24, 68, 114),
	wrapColor = Color3.fromRGB(58, 232, 255),
	wrapAccent = Color3.fromRGB(244, 196, 68),
	seatColor = Color3.fromRGB(238, 186, 62),
	seatMat = Enum.Material.Metal,
	reelBody = Color3.fromRGB(22, 78, 128),
	reelMetal = Color3.fromRGB(244, 198, 72),
	reelLine = Color3.fromRGB(82, 244, 255),
	reelLineNeon = true,
	blankLowerA = Color3.fromRGB(18, 48, 86),
	blankLowerB = Color3.fromRGB(238, 186, 62),
	blankUpperA = Color3.fromRGB(36, 178, 226),
	blankUpperB = Color3.fromRGB(98, 246, 255),
	ferruleColor = Color3.fromRGB(242, 194, 66),
	ferruleMat = Enum.Material.Metal,
	guideFrame = Color3.fromRGB(242, 194, 66),
	guideBind = Color3.fromRGB(56, 234, 255),
	tipColor = Color3.fromRGB(118, 250, 255),
	glowColor = Color3.fromRGB(64, 238, 255),
	sparkleColorA = Color3.fromRGB(76, 244, 255),
	sparkleColorB = Color3.fromRGB(255, 214, 76),
	baseSparkles = 18,
	trailColorA = Color3.fromRGB(54, 234, 255),
	trailColorB = Color3.fromRGB(255, 212, 74),
	tipLightRange = 18,
	outlineColor = Color3.fromRGB(8, 22, 42),
}

PoseidonRod.EnergyPalette = {
	core = Color3.fromRGB(244, 255, 255),
	mid = Color3.fromRGB(48, 238, 255),
	midB = Color3.fromRGB(255, 212, 68),
	outer = Color3.fromRGB(14, 72, 168),
	accent = Color3.fromRGB(172, 252, 255),
}

local STRIP_MESH_NAMES: { [string]: boolean } = {
	Tide_Ribbon = true,
	Tide_Foam = true,
	Tide_Droplets = true,
	Hook_Gold = true,
	Hook_Crystal = true,
}

local DEFAULT_PIVOT_ZS = { -1.50, -3.20, -4.70, -5.98 }
local DEFAULT_TIP_LOCAL_Z = -11.26

type LevelVfxProfile = {
	strands: number,
	coreWidth: number,
	wMin: number,
	wMax: number,
	lightningWidth: number,
	midTransp: number,
	texSpeed: number,
	foamRate: number,
	sparkRate: number,
	sparkleRate: number,
	dropRate: number,
	particleScale: number,
	prongArcWidth: number,
	lightRange: number,
	lightBright: number,
	coreColor: ColorSequence,
	strand1Color: ColorSequence,
	lightningColor: ColorSequence,
	dropletColor: ColorSequence,
	inlayColor: Color3,
}

-- 5-tier Bold Atlantean Storm Sovereign progression (Lv.1 -> Lv.5 MAX)
local LEVEL_PROFILES: { [number]: LevelVfxProfile } = {
	[1] = {
		strands = 1,
		coreWidth = 0.14,
		wMin = 0.24,
		wMax = 0.36,
		lightningWidth = 0,
		midTransp = 0.26,
		texSpeed = 2.0,
		foamRate = 4,
		sparkRate = 0,
		sparkleRate = 4,
		dropRate = 5,
		particleScale = 0.92,
		prongArcWidth = 0,
		lightRange = 14,
		lightBright = 1.6,
		coreColor = ColorSequence.new(Color3.fromRGB(48, 224, 255), Color3.fromRGB(236, 255, 255)),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 102, 224)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(62, 236, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(226, 255, 255)),
		}),
		lightningColor = ColorSequence.new(Color3.fromRGB(255, 214, 72), Color3.fromRGB(255, 252, 224)),
		dropletColor = ColorSequence.new(Color3.fromRGB(214, 252, 255), Color3.fromRGB(64, 224, 255)),
		inlayColor = Color3.fromRGB(64, 228, 255),
	},
	[2] = {
		strands = 2,
		coreWidth = 0.16,
		wMin = 0.26,
		wMax = 0.42,
		lightningWidth = 0.19,
		midTransp = 0.20,
		texSpeed = 2.35,
		foamRate = 6,
		sparkRate = 4,
		sparkleRate = 6,
		dropRate = 7,
		particleScale = 1.02,
		prongArcWidth = 0,
		lightRange = 16,
		lightBright = 1.85,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 178, 255)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(238, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 222, 92)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 118, 240)),
			ColorSequenceKeypoint.new(0.46, Color3.fromRGB(66, 244, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 255, 255)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 206, 56)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 254, 232)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(82, 246, 255)),
		}),
		dropletColor = ColorSequence.new(Color3.fromRGB(230, 255, 255), Color3.fromRGB(72, 240, 255)),
		inlayColor = Color3.fromRGB(82, 238, 255),
	},
	[3] = {
		strands = 2,
		coreWidth = 0.18,
		wMin = 0.30,
		wMax = 0.48,
		lightningWidth = 0.24,
		midTransp = 0.14,
		texSpeed = 2.65,
		foamRate = 7,
		sparkRate = 6,
		sparkleRate = 8,
		dropRate = 9,
		particleScale = 1.12,
		prongArcWidth = 0.20,
		lightRange = 18,
		lightBright = 2.1,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 198, 255)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(246, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 68)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 118, 248)),
			ColorSequenceKeypoint.new(0.44, Color3.fromRGB(68, 246, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(244, 255, 255)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 212, 58)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 255, 244)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(72, 246, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 104)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 255, 255)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(74, 244, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 218, 84)),
		}),
		inlayColor = Color3.fromRGB(112, 246, 255),
	},
	[4] = {
		strands = 2,
		coreWidth = 0.20,
		wMin = 0.34,
		wMax = 0.54,
		lightningWidth = 0.29,
		midTransp = 0.10,
		texSpeed = 3.00,
		foamRate = 9,
		sparkRate = 8,
		sparkleRate = 10,
		dropRate = 11,
		particleScale = 1.22,
		prongArcWidth = 0.24,
		lightRange = 20,
		lightBright = 2.35,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(56, 228, 255)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(250, 255, 255)),
			ColorSequenceKeypoint.new(0.76, Color3.fromRGB(255, 216, 68)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(142, 250, 255)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 86, 240)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(58, 246, 255)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(255, 216, 72)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 255, 255)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 210, 52)),
			ColorSequenceKeypoint.new(0.38, Color3.fromRGB(255, 255, 248)),
			ColorSequenceKeypoint.new(0.72, Color3.fromRGB(64, 246, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 62)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 255, 255)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(68, 246, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 66)),
		}),
		inlayColor = Color3.fromRGB(146, 250, 255),
	},
	[5] = {
		strands = 2,
		coreWidth = 0.23,
		wMin = 0.38,
		wMax = 0.60,
		lightningWidth = 0.34,
		midTransp = 0.06,
		texSpeed = 3.35,
		foamRate = 10,
		sparkRate = 10,
		sparkleRate = 12,
		dropRate = 13,
		particleScale = 1.32,
		prongArcWidth = 0.28,
		lightRange = 22,
		lightBright = 2.65,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(56, 238, 255)),
			ColorSequenceKeypoint.new(0.34, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.68, Color3.fromRGB(255, 216, 62)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(244, 255, 255)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 72, 244)),
			ColorSequenceKeypoint.new(0.34, Color3.fromRGB(56, 246, 255)),
			ColorSequenceKeypoint.new(0.68, Color3.fromRGB(250, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 58)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 54)),
			ColorSequenceKeypoint.new(0.32, Color3.fromRGB(255, 255, 252)),
			ColorSequenceKeypoint.new(0.64, Color3.fromRGB(64, 248, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 220, 68)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(252, 255, 255)),
			ColorSequenceKeypoint.new(0.40, Color3.fromRGB(68, 248, 255)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(255, 216, 62)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(82, 126, 255)),
		}),
		inlayColor = Color3.fromRGB(196, 254, 255),
	},
}

local function getLevelProfile(rodLevel: number): LevelVfxProfile
	local lvl = math.clamp(math.floor(rodLevel), 1, 5)
	return LEVEL_PROFILES[lvl] or LEVEL_PROFILES[1]
end

local function tagManagedBeam(b: Beam, tier: number, segs: number, w0: number, w1: number)
	b:SetAttribute("VfxTier", tier)
	b:SetAttribute("BaseSegments", segs)
	b:SetAttribute("BaseWidth0", w0)
	b:SetAttribute("BaseWidth1", w1)
	b:SetAttribute("RodId", "PoseidonRod")
	CollectionService:AddTag(b, "RodVfxManaged")
end

local function tagManagedEmitter(em: ParticleEmitter, tier: number, rate: number)
	em:SetAttribute("VfxTier", tier)
	em:SetAttribute("BaseRate", rate)
	em:SetAttribute("RodId", "PoseidonRod")
	CollectionService:AddTag(em, "RodVfxManaged")
end

local function makeCleanPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	anchored: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = anchored
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = not anchored
	p.CastShadow = false
	return p
end

local function weldToRoot(root: BasePart, part: BasePart, anchored: boolean)
	if not anchored then
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = part
		w.Parent = part
	end
end

local function createFlexChain(
	root: BasePart,
	parent: Instance,
	pivotZs: { number },
	anchored: boolean
): ({ [number]: BasePart }, { [number]: number })
	local segRoots: { [number]: BasePart } = { [0] = root }
	local segPivotZs: { [number]: number } = { [0] = 0 }
	local jointCount = #pivotZs

	if anchored then
		for idx = 1, jointCount do
			segRoots[idx] = root
			segPivotZs[idx] = 0
		end
		return segRoots, segPivotZs
	end

	local prevPart: BasePart = root
	for idx = 1, jointCount do
		local pz = pivotZs[idx]
		local pivot = makeCleanPart("RodFlexPivot_" .. tostring(idx), Vector3.new(0.10, 0.10, 0.10), PoseidonRod.Theme.ferruleColor, Enum.Material.SmoothPlastic, false)
		pivot.Transparency = 1
		pivot.CFrame = root.CFrame * CFrame.new(0, 0, pz)
		pivot.Parent = parent

		local joint = Instance.new("Motor6D")
		joint.Name = "RodFlex_" .. tostring(idx)
		joint.Part0 = prevPart
		joint.Part1 = pivot
		joint.C0 = prevPart.CFrame:ToObjectSpace(pivot.CFrame)
		joint.C1 = CFrame.new()
		joint.Parent = pivot

		segRoots[idx] = pivot
		segPivotZs[idx] = pz
		prevPart = pivot
	end

	return segRoots, segPivotZs
end

local function resolveSegmentForZ(zPos: number, pivotZs: { number }): number
	for idx = #pivotZs, 1, -1 do
		if zPos <= pivotZs[idx] then
			return idx
		end
	end
	return 0
end

local function buildProceduralFallback(root: BasePart, parent: Instance, segRoots: { [number]: BasePart }, anchored: boolean, prof: LevelVfxProfile)
	local topIdx = #segRoots
	local shaft = makeCleanPart("Shaft_Enamel", Vector3.new(0.36, 0.36, 7.6), Color3.fromRGB(16, 44, 82), Enum.Material.SmoothPlastic, anchored)
	shaft.CFrame = root.CFrame * CFrame.new(0, 0, -3.1)
	shaft.Parent = parent
	weldToRoot(segRoots[1] or root, shaft, anchored)

	local crown = makeCleanPart("Trident_Gold", Vector3.new(0.45, 2.51, 2.80), Color3.fromRGB(238, 186, 62), Enum.Material.Metal, anchored)
	crown.CFrame = root.CFrame * CFrame.new(0, 0, -8.52)
	crown.Parent = parent
	weldToRoot(segRoots[topIdx] or root, crown, anchored)

	local spear = makeCleanPart("Cut_Crystals", Vector3.new(0.42, 0.72, 1.95), Color3.fromRGB(72, 240, 255), Enum.Material.Neon, anchored)
	spear.CFrame = root.CFrame * CFrame.new(0, 0, -10.20)
	spear.Parent = parent
	weldToRoot(segRoots[topIdx] or root, spear, anchored)

	local inlays = makeCleanPart("Neon_Inlays", Vector3.new(0.40, 0.40, 3.8), prof.inlayColor, Enum.Material.Neon, anchored)
	inlays.CFrame = root.CFrame * CFrame.new(0, 0, -3.5)
	inlays.Parent = parent
	weldToRoot(segRoots[2] or root, inlays, anchored)
end

local function attachLivePoseidonVfx(
	root: BasePart,
	segRoots: { [number]: BasePart },
	segPivotZs: { [number]: number },
	pivotZs: { number },
	tipPart: BasePart,
	tipLocalZ: number,
	rodLevel: number,
	anchored: boolean,
	isHolster: boolean
)
	local tex = PoseidonRod.VFX_TEXTURES
	local prof = getLevelProfile(rodLevel)
	local topSeg = #pivotZs
	local finialHost = segRoots[topSeg] or root
	local finialPivotZ = segPivotZs[topSeg] or 0
	local ribbonIntensity = if isHolster then 0.56 elseif anchored then 0.85 else 1.0

	local spiralContainer = Instance.new("Folder")
	spiralContainer.Name = "PoseidonLiveSpiralVfx"
	spiralContainer:SetAttribute("RodLevel", rodLevel)
	spiralContainer:SetAttribute("StrandCount", prof.strands)
	spiralContainer:SetAttribute("IsAnchored", anchored)
	spiralContainer:SetAttribute("IsHolster", isHolster)
	spiralContainer.Parent = root

	-- 1. VfxTier 1 BOLD Luminous Core Aurora Spine (Texture="", crisp daylight contrast + potato-safe core!)
	local coreStartAtt = Instance.new("Attachment")
	coreStartAtt.Name = "PoseidonCoreStartAtt"
	coreStartAtt.Position = Vector3.new(0, 0, -1.35)
	coreStartAtt.Parent = root

	local coreEndAtt = Instance.new("Attachment")
	coreEndAtt.Name = "PoseidonCoreEndAtt"
	coreEndAtt.Position = Vector3.new(0, 0, -8.35 - finialPivotZ)
	coreEndAtt.Parent = finialHost

	local coreBeam = Instance.new("Beam")
	coreBeam.Name = "PoseidonCoreAurora"
	coreBeam.Attachment0 = coreStartAtt
	coreBeam.Attachment1 = coreEndAtt
	coreBeam.Texture = ""
	coreBeam.Color = prof.coreColor
	coreBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.12, if isHolster then 0.34 else 0.08),
		NumberSequenceKeypoint.new(0.55, if isHolster then 0.24 else 0.02),
		NumberSequenceKeypoint.new(0.90, if isHolster then 0.38 else 0.12),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	local cw0 = prof.coreWidth * 1.15 * ribbonIntensity
	local cw1 = prof.coreWidth * 0.82 * ribbonIntensity
	coreBeam.Width0 = cw0
	coreBeam.Width1 = cw1
	coreBeam.Segments = 14
	coreBeam.CurveSize0 = 0.72
	coreBeam.CurveSize1 = -0.72
	coreBeam.LightEmission = 1
	coreBeam.LightInfluence = 0
	coreBeam.FaceCamera = true
	coreBeam:SetAttribute("RibbonPhase", 0.35)
	coreBeam:SetAttribute("RibbonAmp", 0.72)
	coreBeam:SetAttribute("BaseWidth0", cw0)
	coreBeam:SetAttribute("BaseWidth1", cw1)
	coreBeam:SetAttribute("IsPrismatic", false)
	coreBeam.Parent = spiralContainer
	tagManagedBeam(coreBeam, 1, 14, cw0, cw1)
	if not anchored then
		CollectionService:AddTag(coreBeam, "RodEnergyRibbon")
	end

	-- 2. VfxTier 2 Bold Counter-Spiraling Storm Current (Strand 1) + Golden Lightning Helix (Strand 2, Lv.2+)
	local numNodes = 9
	local zStart = -1.35
	local zEnd = math.max(tipLocalZ + 3.45, -7.80)
	local taggedParts: { [BasePart]: boolean } = {}

	for strand = 1, prof.strands do
		local isLightning = (strand == 2)
		local phaseOffset = (strand - 1) * math.pi
		local baseRadius = if isLightning then 0.40 else 0.52
		local turns = if isLightning then 4.5 else 3.3
		local nodes: { Attachment } = {}

		for i = 0, numNodes - 1 do
			local alpha = i / (numNodes - 1)
			local zPos = zStart + (zEnd - zStart) * alpha
			local radius = baseRadius * (0.76 + 0.36 * math.sin(alpha * math.pi * 0.88))
			local angle = phaseOffset + alpha * (math.pi * turns)

			local segIdx = if anchored then 0 else resolveSegmentForZ(zPos, pivotZs)
			local hostPart = segRoots[segIdx] or root
			local localZ = zPos - (segPivotZs[segIdx] or 0)

			local att = Instance.new("Attachment")
			att.Name = string.format("SpiralNode_%d_%d", strand, i + 1)
			att.Position = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, localZ)
			att:SetAttribute("BaseAngle", angle)
			att:SetAttribute("Radius", radius)
			att:SetAttribute("ZPos", localZ)
			att:SetAttribute("Strand", strand)
			att.Parent = hostPart
			taggedParts[hostPart] = true
			table.insert(nodes, att)
		end

		for i = 1, #nodes - 1 do
			local segAlpha0 = (i - 1) / (#nodes - 1)
			local segAlpha1 = i / (#nodes - 1)
			local w0: number
			local w1: number
			if isLightning then
				w0 = prof.lightningWidth * (0.74 + 0.36 * math.sin(segAlpha0 * math.pi)) * ribbonIntensity
				w1 = prof.lightningWidth * (0.74 + 0.36 * math.sin(segAlpha1 * math.pi)) * ribbonIntensity
			else
				w0 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha0 * math.pi)) * ribbonIntensity
				w1 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha1 * math.pi)) * ribbonIntensity
			end

			local beam = Instance.new("Beam")
			beam.Name = string.format(if isLightning then "PoseidonGoldLightning_%d" else "PoseidonStormRibbon_%d", i)
			beam.Attachment0 = nodes[i]
			beam.Attachment1 = nodes[i + 1]
			beam.Texture = if isLightning then tex.EnergyCoreBeam else tex.WaterRibbonBeam
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = if isLightning then 1.55 else 2.15
			beam.TextureSpeed = if isLightning then (prof.texSpeed * 1.50) else prof.texSpeed
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 10
			beam.CurveSize0 = if isLightning then 0.22 else 0.30
			beam.CurveSize1 = if isLightning then -0.22 else -0.30
			beam.Width0 = w0
			beam.Width1 = w1
			beam.Color = if isLightning then prof.lightningColor else prof.strand1Color
			local edgeFade0 = if i == 1 then 0.90 else math.min(0.84, prof.midTransp + 0.08)
			local edgeFade1 = if i == (#nodes - 1) then 0.86 else math.min(0.84, prof.midTransp + 0.08)
			local midTransp = if isLightning then math.max(0.04, prof.midTransp - 0.04) else prof.midTransp
			if isHolster then
				midTransp = math.min(0.56, midTransp + 0.22)
			end
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, edgeFade0),
				NumberSequenceKeypoint.new(0.5, midTransp),
				NumberSequenceKeypoint.new(1, edgeFade1),
			})
			beam.Parent = spiralContainer
			tagManagedBeam(beam, 2, 10, w0, w1)
		end
	end

	if not anchored then
		for hostPart in pairs(taggedParts) do
			hostPart:SetAttribute("PoseidonRodLevel", rodLevel)
			hostPart:SetAttribute("SpiralRodId", "PoseidonRod")
			CollectionService:AddTag(hostPart, "PoseidonSpiralVfx")
		end
	end

	-- 3. VfxTier 2 Gold Collar Electric Sparks (Segments 2 & 3) + Crisp Royal Diamond Star Sparkles
	local pScale = prof.particleScale
	if prof.sparkRate > 0 and not isHolster then
		for _, segIdx in ipairs({ 2, 3 }) do
			local collarHost = segRoots[segIdx] or root
			local collarAtt = Instance.new("Attachment")
			collarAtt.Name = "PoseidonCollarSparkAtt_" .. tostring(segIdx)
			collarAtt.Position = Vector3.new(0, 0, -0.18)
			collarAtt.Parent = collarHost

			local sparks = Instance.new("ParticleEmitter")
			sparks.Name = "PoseidonCollarSparks"
			sparks.Texture = tex.WaterDroplet
			sparks.Color = prof.lightningColor
			sparks.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.06 * pScale),
				NumberSequenceKeypoint.new(0.24, 0.20 * pScale),
				NumberSequenceKeypoint.new(1, 0),
			})
			sparks.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.65, 0.42),
				NumberSequenceKeypoint.new(1, 1),
			})
			sparks.Lifetime = NumberRange.new(0.24, 0.48)
			local rate = if anchored then math.max(2, math.floor(prof.sparkRate * 0.5)) else prof.sparkRate
			sparks.Rate = rate
			sparks.Speed = NumberRange.new(1.6, 3.6)
			sparks.Drag = 4.0
			sparks.RotSpeed = NumberRange.new(-280, 280)
			sparks.Rotation = NumberRange.new(0, 360)
			sparks.SpreadAngle = Vector2.new(180, 180)
			sparks.LightEmission = 1
			sparks.LightInfluence = 0
			sparks.Parent = collarAtt
			tagManagedEmitter(sparks, 2, rate)
			if not anchored then
				CollectionService:AddTag(sparks, "RodCollarSpark")
			end
		end
	end

	-- Crisp Royal Gold-Cyan Diamond Star Sparkles around Spearhead (VfxTier 2)
	if not isHolster then
		local starEm = Instance.new("ParticleEmitter")
		starEm.Name = "PoseidonDiamondSparkles"
		starEm.Texture = tex.DiamondSparkle
		starEm.Color = prof.dropletColor
		starEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.04 * pScale),
			NumberSequenceKeypoint.new(0.30, 0.34 * pScale),
			NumberSequenceKeypoint.new(0.75, 0.18 * pScale),
			NumberSequenceKeypoint.new(1, 0),
		})
		starEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.25, 0.0),
			NumberSequenceKeypoint.new(0.78, 0.40),
			NumberSequenceKeypoint.new(1, 1),
		})
		starEm.Lifetime = NumberRange.new(0.45, 0.85)
		local sRate = if anchored then math.max(3, math.floor(prof.sparkleRate * 0.5)) else prof.sparkleRate
		starEm.Rate = sRate
		starEm.Speed = NumberRange.new(0.9, 2.5)
		starEm.Drag = 3.2
		starEm.RotSpeed = NumberRange.new(-140, 140)
		starEm.Rotation = NumberRange.new(0, 360)
		starEm.Acceleration = Vector3.new(0, 1.8, 0)
		starEm.SpreadAngle = Vector2.new(180, 180)
		starEm.LightEmission = 1
		starEm.LightInfluence = 0
		starEm.Parent = tipPart
		tagManagedEmitter(starEm, 2, sRate)
	end

	-- 4. VfxTier 3 Flagship Seafoam Wisps, Bubble Droplets & Trident Neck Storm Vortex Pulse (Lv.4-5)
	local midHost = segRoots[3] or segRoots[2] or root
	local shaftAnchor = Instance.new("Attachment")
	shaftAnchor.Name = "PoseidonShaftVfxAnchor"
	shaftAnchor.Position = Vector3.new(0, 0, -0.45)
	shaftAnchor.Parent = midHost

	local foam = Instance.new("ParticleEmitter")
	foam.Name = "PoseidonSeafoamWisps"
	foam.Texture = tex.SeafoamPuff
	foam.Color = prof.strand1Color
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.09 * pScale),
		NumberSequenceKeypoint.new(0.32, 0.30 * pScale),
		NumberSequenceKeypoint.new(0.80, 0.18 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.86),
		NumberSequenceKeypoint.new(0.28, 0.44),
		NumberSequenceKeypoint.new(0.76, 0.76),
		NumberSequenceKeypoint.new(1, 1),
	})
	foam.Lifetime = NumberRange.new(0.50, 0.92)
	local foamRate = if isHolster then 2 elseif anchored then math.max(3, math.floor(prof.foamRate * 0.5)) else prof.foamRate
	foam.Rate = foamRate
	foam.Speed = NumberRange.new(0.6, 1.7)
	foam.Drag = 3.4
	foam.RotSpeed = NumberRange.new(-110, 110)
	foam.Rotation = NumberRange.new(0, 360)
	foam.Acceleration = Vector3.new(0, 1.5, 0)
	foam.SpreadAngle = Vector2.new(180, 180)
	foam.LightEmission = 0.88
	foam.LightInfluence = 0
	foam.Parent = shaftAnchor
	tagManagedEmitter(foam, 3, foamRate)

	local droplets = Instance.new("ParticleEmitter")
	droplets.Name = "PoseidonAquaDroplets"
	droplets.Texture = tex.BubbleRing
	droplets.Color = prof.dropletColor
	droplets.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06 * pScale),
		NumberSequenceKeypoint.new(0.28, 0.22 * pScale),
		NumberSequenceKeypoint.new(0.76, 0.12 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	droplets.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.40),
		NumberSequenceKeypoint.new(0.22, 0.08),
		NumberSequenceKeypoint.new(0.76, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	droplets.Lifetime = NumberRange.new(0.48, 0.90)
	local dropRate = if isHolster then 2 elseif anchored then math.max(3, math.floor(prof.dropRate * 0.5)) else prof.dropRate
	droplets.Rate = dropRate
	droplets.Speed = NumberRange.new(0.8, 2.2)
	droplets.Drag = 3.2
	droplets.Acceleration = Vector3.new(0, 2.1, 0)
	droplets.SpreadAngle = Vector2.new(180, 180)
	droplets.LightEmission = 1
	droplets.LightInfluence = 0
	droplets.Parent = tipPart
	tagManagedEmitter(droplets, 3, dropRate)

	if rodLevel >= 4 and not isHolster then
		local neckAtt = Instance.new("Attachment")
		neckAtt.Name = "PoseidonNeckVortexAtt"
		neckAtt.Position = Vector3.new(0, 0, -7.85 - finialPivotZ)
		neckAtt.Parent = finialHost

		local vortex = Instance.new("ParticleEmitter")
		vortex.Name = "PoseidonCrownVortexRing"
		vortex.Texture = tex.SwirlVortexRing
		vortex.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 96)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(56, 244, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 118, 240)),
		})
		vortex.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.45, if rodLevel >= 5 then 2.35 else 1.85),
			NumberSequenceKeypoint.new(1, if rodLevel >= 5 then 2.95 else 2.30),
		})
		vortex.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.84),
			NumberSequenceKeypoint.new(0.28, if rodLevel >= 5 then 0.36 else 0.48),
			NumberSequenceKeypoint.new(0.76, 0.78),
			NumberSequenceKeypoint.new(1, 1),
		})
		vortex.Lifetime = NumberRange.new(0.95, 1.15)
		local vRate = if anchored then 1.2 else (if rodLevel >= 5 then 2.4 else 1.6)
		vortex.Rate = vRate
		vortex.Speed = NumberRange.new(0.02, 0.05)
		vortex.RotSpeed = NumberRange.new(-155, -110)
		vortex.Rotation = NumberRange.new(0, 360)
		vortex.LockedToPart = true
		vortex.LightEmission = 1
		vortex.LightInfluence = 0
		vortex.Parent = neckAtt
		tagManagedEmitter(vortex, 3, vRate)
	end

	-- 5. Lv.3+ Complete 3-Arc Sovereign Storm Crown (Top -> Apex, Bot -> Apex [VfxTier 1], Top <-> Bot Cross-Bridge [VfxTier 2, Lv.4+])
	if not anchored and not isHolster and prof.prongArcWidth > 0 then
		local prongZ = -8.87 - finialPivotZ
		local prongY = 1.08
		local spearZ = (tipLocalZ + 0.38) - finialPivotZ

		local spearAtt = Instance.new("Attachment")
		spearAtt.Name = "ProngApexAtt"
		spearAtt.Position = Vector3.new(0, 0, spearZ)
		spearAtt.Parent = finialHost

		local topAtt = Instance.new("Attachment")
		topAtt.Name = "ProngTopAtt"
		topAtt.Position = Vector3.new(0, prongY, prongZ)
		topAtt.Parent = finialHost

		local botAtt = Instance.new("Attachment")
		botAtt.Name = "ProngBotAtt"
		botAtt.Position = Vector3.new(0, -prongY, prongZ)
		botAtt.Parent = finialHost

		local function makeLightningArc(name: string, a0: Attachment, a1: Attachment, w0: number, w1: number, sign: number, tier: number)
			local arc = Instance.new("Beam")
			arc.Name = name
			arc.Attachment0 = a0
			arc.Attachment1 = a1
			arc.Texture = tex.EnergyCoreBeam
			arc.TextureMode = Enum.TextureMode.Stretch
			arc.TextureSpeed = 4.0 + (rodLevel - 3) * 0.55
			arc.Color = prof.lightningColor
			arc.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.85),
				NumberSequenceKeypoint.new(0.22, 0.10),
				NumberSequenceKeypoint.new(0.52, 0.02),
				NumberSequenceKeypoint.new(0.82, 0.16),
				NumberSequenceKeypoint.new(1, 0.85),
			})
			arc.Width0 = w0
			arc.Width1 = w1
			arc.Segments = 10
			arc.CurveSize0 = 0.34 * sign
			arc.CurveSize1 = -0.24 * sign
			arc.LightEmission = 1
			arc.LightInfluence = 0
			arc.FaceCamera = true
			arc:SetAttribute("BaseSign", sign)
			arc:SetAttribute("RodLevel", rodLevel)
			arc:SetAttribute("ArcStyle", "PoseidonStorm")
			arc.Parent = spiralContainer
			tagManagedBeam(arc, tier, 10, w0, w1)
			CollectionService:AddTag(arc, "PoseidonProngArc")
		end

		makeLightningArc("PoseidonProngArc_1", topAtt, spearAtt, prof.prongArcWidth, prof.prongArcWidth * 0.72, 1, 1)
		makeLightningArc("PoseidonProngArc_2", botAtt, spearAtt, prof.prongArcWidth, prof.prongArcWidth * 0.72, -1, 1)
		if rodLevel >= 4 then
			makeLightningArc("PoseidonCrownBridgeArc", topAtt, botAtt, prof.prongArcWidth * 0.85, prof.prongArcWidth * 0.85, 1, 2)
		end
	end

	-- 6. VfxTier 1 Blazing 6-Point Royal Gold-Cyan Spearhead Star Flare (starts at Lv.2! Fixed visible on Tip!)
	if rodLevel >= 2 and not isHolster then
		local flareStuds = 2.15 + (rodLevel - 2) * 0.50
		local flareGui = Instance.new("BillboardGui")
		flareGui.Name = "RodStarFlare"
		flareGui.Adornee = tipPart
		flareGui.Size = UDim2.fromScale(flareStuds, flareStuds)
		flareGui.LightInfluence = 0
		flareGui.MaxDistance = 105
		flareGui.AlwaysOnTop = false
		flareGui.Parent = tipPart
		flareGui:SetAttribute("BaseSize", flareStuds)
		flareGui:SetAttribute("IsPrismatic", false)
		flareGui:SetAttribute("RodId", "PoseidonRod")

		local rootFrame = Instance.new("Frame")
		rootFrame.Name = "StarRoot"
		rootFrame.Size = UDim2.fromScale(1, 1)
		rootFrame.Position = UDim2.fromScale(0.5, 0.5)
		rootFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		rootFrame.BackgroundTransparency = 1
		rootFrame.Parent = flareGui

		local function makeSpike(name: string, sx: number, sy: number, rot: number, col: Color3, alpha: number, z: number, gradRot: number)
			local bar = Instance.new("Frame")
			bar.Name = name
			bar.Size = UDim2.fromScale(sx, sy)
			bar.Position = UDim2.fromScale(0.5, 0.5)
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.Rotation = rot
			bar.BackgroundColor3 = col
			bar.BackgroundTransparency = alpha
			bar.BorderSizePixel = 0
			bar.ZIndex = z
			bar.Parent = rootFrame
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = bar
			local g = Instance.new("UIGradient")
			g.Rotation = gradRot
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.22, 0.34),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.78, 0.34),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = bar
		end

		makeSpike("AuraH", 0.96, 0.11, 0, Color3.fromRGB(56, 244, 255), 0.14, 1, 0)
		makeSpike("AuraV", 0.11, 0.96, 0, Color3.fromRGB(255, 214, 62), 0.14, 1, 90)
		if rodLevel >= 3 then
			makeSpike("DiagA", 0.64, 0.068, 45, Color3.fromRGB(255, 224, 92), 0.22, 2, 0)
			makeSpike("DiagB", 0.64, 0.068, -45, Color3.fromRGB(72, 246, 255), 0.22, 2, 0)
		end
		if rodLevel >= 5 then
			makeSpike("TriA", 0.52, 0.048, 22, Color3.fromRGB(255, 232, 132), 0.34, 2, 0)
			makeSpike("TriB", 0.52, 0.048, -22, Color3.fromRGB(142, 252, 255), 0.34, 2, 0)
		end
		makeSpike("CoreH", 0.82, 0.048, 0, Color3.fromRGB(252, 255, 255), 0.0, 3, 0)
		makeSpike("CoreV", 0.048, 0.82, 0, Color3.fromRGB(252, 255, 255), 0.0, 3, 90)
		CollectionService:AddTag(flareGui, "RodStarFlare")
	end

	-- 7. Dynamic Day/Night & Bite-Reactive Rod Lighting (Shadows = false, zero shadow-map lag, 4-tier potato budgeted!)
	if not isHolster then
		local headLight = Instance.new("PointLight")
		headLight.Name = "PoseidonCrownLight"
		headLight.Color = Color3.fromRGB(56, 236, 255)
		headLight.Range = prof.lightRange
		headLight.Brightness = if anchored then (prof.lightBright * 0.72) else prof.lightBright
		headLight.Shadows = false
		headLight:SetAttribute("VfxTier", 1)
		headLight:SetAttribute("RodId", "PoseidonRod")
		headLight:SetAttribute("BaseRange", prof.lightRange)
		headLight:SetAttribute("BaseBrightness", headLight.Brightness)
		headLight:SetAttribute("BaseColor", Color3.fromRGB(56, 236, 255))
		headLight:SetAttribute("BiteColor", Color3.fromRGB(255, 226, 118))
		headLight.Parent = tipPart
		if not anchored then
			CollectionService:AddTag(headLight, "RodDynamicLight")
		end

		if rodLevel >= 4 and not anchored then
			local shaftLight = Instance.new("PointLight")
			shaftLight.Name = "PoseidonShaftGoldLight"
			shaftLight.Color = Color3.fromRGB(255, 214, 88)
			shaftLight.Range = 10
			shaftLight.Brightness = 1.25
			shaftLight.Shadows = false
			shaftLight:SetAttribute("VfxTier", 3)
			shaftLight:SetAttribute("RodId", "PoseidonRod")
			shaftLight:SetAttribute("BaseRange", 10)
			shaftLight:SetAttribute("BaseBrightness", 1.25)
			shaftLight:SetAttribute("BaseColor", Color3.fromRGB(255, 214, 88))
			shaftLight:SetAttribute("BiteColor", Color3.fromRGB(168, 250, 255))
			shaftLight.Parent = segRoots[2] or root
			CollectionService:AddTag(shaftLight, "RodDynamicLight")
		end
	end

	-- 8. Broad Cyan-Gold Storm-Slash Cast Whip Trail (locked to RodFlexPivot_4!)
	if not anchored and not isHolster then
		local trailA = Instance.new("Attachment")
		trailA.Name = "PoseidonTrailA"
		trailA.Position = Vector3.new(0, 0, -6.80 - finialPivotZ)
		trailA.Parent = finialHost

		local trailB = Instance.new("Attachment")
		trailB.Name = "PoseidonTrailB"
		trailB.Position = Vector3.new(0, 0, tipLocalZ - finialPivotZ)
		trailB.Parent = finialHost

		local trail = Instance.new("Trail")
		trail.Name = "RodSwingTrail"
		trail.Attachment0 = trailA
		trail.Attachment1 = trailB
		trail.Texture = tex.WaterRibbonBeam
		trail.TextureMode = Enum.TextureMode.Stretch
		trail.Color = prof.strand1Color
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, math.clamp(0.26 - (rodLevel - 1) * 0.04, 0.10, 0.26)),
			NumberSequenceKeypoint.new(0.55, 0.58),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Lifetime = 0.34
		trail.MinLength = 0.12
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Enabled = false
		trail.Parent = finialHost
	end
end

function PoseidonRod.assemble(
	root: BasePart,
	parent: Instance,
	_rodInfo: any,
	_theme: any,
	rodLevel: number,
	anchored: boolean,
	isHolster: boolean?
): BasePart
	local prof = getLevelProfile(rodLevel)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local rodModels = assets and assets:FindFirstChild("RodModels")
	local template = rodModels and rodModels:FindFirstChild("PoseidonRod")

	local pivotZs = table.clone(DEFAULT_PIVOT_ZS)
	local tipLocalZ = DEFAULT_TIP_LOCAL_Z

	if template and template:IsA("Model") then
		local parsed: { number } = {}
		for i = 1, 4 do
			local f = tonumber(template:GetAttribute("FlexPivotZ_" .. tostring(i)))
			if f then
				table.insert(parsed, f)
			end
		end
		if #parsed >= 3 then
			pivotZs = parsed
		end
		local tz = tonumber(template:GetAttribute("TipLocalZ"))
		if tz then
			tipLocalZ = tz
		end
	end

	local segRoots, segPivotZs = createFlexChain(root, parent, pivotZs, anchored)
	local topSeg = #pivotZs

	if template and template:IsA("Model") then
		local srcRoot = template:FindFirstChild("RootPart") :: BasePart?
		local srcRootCF = if srcRoot then srcRoot.CFrame else CFrame.new()

		for _, desc in ipairs(template:GetDescendants()) do
			if desc:IsA("MeshPart") and not STRIP_MESH_NAMES[desc.Name] then
				local meshClone = desc:Clone()
				for _, sub in ipairs(meshClone:GetDescendants()) do
					if sub:IsA("Motor6D") or sub:IsA("Bone") or sub:IsA("CFrameValue") or sub:IsA("Script") or sub:IsA("LocalScript") then
						sub:Destroy()
					end
				end
				local rel = srcRootCF:ToObjectSpace(desc.CFrame)
				meshClone.CFrame = root.CFrame * rel
				meshClone.Anchored = anchored
				meshClone.CanCollide = false
				meshClone.CanQuery = false
				meshClone.CanTouch = false
				meshClone.CastShadow = false
				meshClone.Massless = not anchored
				if meshClone.Name == "Tip" then
					meshClone.Name = "TipFinialMesh"
				end
				if meshClone.Name == "Neon_Inlays" or meshClone.Name == "Handle_Glow" then
					meshClone.Material = Enum.Material.Neon
					meshClone.Color = prof.inlayColor
				end
				local segIdx = math.clamp(math.floor(tonumber(desc:GetAttribute("FlexSegment")) or 0), 0, topSeg)
				meshClone.Parent = parent
				weldToRoot(segRoots[segIdx] or root, meshClone, anchored)
			end
		end
	else
		buildProceduralFallback(root, parent, segRoots, anchored, prof)
	end

	local tipPart = makeCleanPart("Tip", Vector3.new(0.18, 0.18, 0.18), prof.inlayColor, Enum.Material.Neon, anchored)
	tipPart.Transparency = 1
	tipPart.CFrame = root.CFrame * CFrame.new(0, 0.02, tipLocalZ)
	tipPart.Parent = parent
	weldToRoot(segRoots[topSeg] or root, tipPart, anchored)

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTip"
	tipAtt.Position = Vector3.new(0, 0, -0.08)
	tipAtt.Parent = tipPart

	attachLivePoseidonVfx(root, segRoots, segPivotZs, pivotZs, tipPart, tipLocalZ, rodLevel, anchored, isHolster == true)
	return tipPart
end

return PoseidonRod
