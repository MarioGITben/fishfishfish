--!strict

-- Aqua Tide Rod (Modular 3D 4-Joint Articulated Slim12 PBR Rod + Bold Deep-Spring Bioluminescent Assassin VFX & Dynamic Lighting)
-- Clones ReplicatedStorage.Assets.RodModels.AquaRod (~12.64 st vertical obsidian crescent, 4 gold-collared blank segments
-- wired to RodFlex_1..4 Motor6Ds), and wraps it in 3 VfxTier-budgeted, 100% distinct liquid-bioluminescent layers:
--   • VfxTier 1 (Essential Core): Silky Bioluminescent Core Ribbon (Texture=""), 4-Point Emerald-Pearl Crescent Star Flare,
--     smooth vertical Obsidian Crescent Veil (Lv.3+), & Day/Night/Bite-reactive Bioluminescent Head PointLight (Shadows=false)
--   • VfxTier 2 (Rich Mid): Twin Phase-Locked Laminar Liquid-Silk Ribbons, Inner Moon-Crescent Bridge (Lv.4+),
--     Spinning Emerald Radial Tidal Halo (Lv.3+), Rising Stick Pearl-Dew (RodCollarSpark), & Deep-Spring Diamond Sparkles
--   • VfxTier 3 (Flagship Ultra): Counter-Spinning Moon-Pearl Inner Halo Ring (Lv.4+), Moon-Pearl Grip Accent PointLight (Lv.4+),
--     & Feathered Waterfall Mist / Bioluminescent Radial Bokeh

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AquaRod = {}

AquaRod.Id = "AquaRod"
AquaRod.GripPitchDeg = 22
AquaRod.HolsterScale = 0.70

AquaRod.VFX_TEXTURES = {
	WaterRibbonBeam = "rbxassetid://12402893521",   -- Silky dual-strand flowing water ribbon
	EnergyCoreBeam = "rbxassetid://74970414136395", -- Luminous aquatic energy arc
	SeafoamPuff = "rbxassetid://131917326401050",   -- Stylized billowing waterfall mist
	BubbleRing = "rbxassetid://86803327592449",     -- Crisp translucent aqua pearl bubble
	DiamondSparkle = "rbxasset://textures/particles/sparkles_main.dds", -- Crisp built-in 4-point bioluminescent diamond sparkle
	SoftBokeh = "rbxasset://textures/particles/smoke_main.dds", -- Feathered bioluminescent radial bokeh
	SwirlVortexRing = "rbxassetid://12386390257",   -- Dual-layer radial tidal ripple halo
}

AquaRod.Theme = {
	id = "AquaRod",
	archetype = "PierSpinning",
	guidesOnTop = true,
	buttColor = Color3.fromRGB(224, 168, 52),
	buttMat = Enum.Material.Metal,
	gripColorA = Color3.fromRGB(16, 22, 28),
	gripColorB = Color3.fromRGB(18, 48, 52),
	wrapColor = Color3.fromRGB(44, 242, 214),
	wrapAccent = Color3.fromRGB(228, 174, 56),
	seatColor = Color3.fromRGB(228, 174, 56),
	seatMat = Enum.Material.Metal,
	reelBody = Color3.fromRGB(18, 28, 36),
	reelMetal = Color3.fromRGB(228, 174, 56),
	reelLine = Color3.fromRGB(54, 248, 224),
	reelLineNeon = true,
	blankLowerA = Color3.fromRGB(14, 20, 24),
	blankLowerB = Color3.fromRGB(16, 78, 62),
	blankUpperA = Color3.fromRGB(22, 134, 118),
	blankUpperB = Color3.fromRGB(54, 244, 218),
	ferruleColor = Color3.fromRGB(226, 168, 48),
	ferruleMat = Enum.Material.Metal,
	guideFrame = Color3.fromRGB(226, 168, 48),
	guideBind = Color3.fromRGB(48, 242, 214),
	tipColor = Color3.fromRGB(82, 252, 232),
	glowColor = Color3.fromRGB(48, 246, 220),
	sparkleColorA = Color3.fromRGB(54, 248, 222),
	sparkleColorB = Color3.fromRGB(244, 204, 88),
	baseSparkles = 16,
	trailColorA = Color3.fromRGB(46, 246, 218),
	trailColorB = Color3.fromRGB(186, 255, 246),
	tipLightRange = 16,
	outlineColor = Color3.fromRGB(8, 20, 24),
}

AquaRod.EnergyPalette = {
	core = Color3.fromRGB(240, 255, 252),
	mid = Color3.fromRGB(44, 250, 218),
	midB = Color3.fromRGB(36, 216, 162),
	outer = Color3.fromRGB(10, 96, 108),
	accent = Color3.fromRGB(246, 218, 112),
}

local STRIP_MESH_NAMES: { [string]: boolean } = {
	AquaArticulatedTide_Droplets = true,
	AquaArticulatedTide_Foam = true,
	AquaArticulatedTide_Ribbon = true,
	Hook_Crystal = true,
	Hook_Gold = true,
	Hook_Obsidian = true,
}

local DEFAULT_PIVOT_ZS = { -1.63, -3.50, -5.20, -6.64 }
local DEFAULT_TIP_LOCAL_Z = -10.62

type LevelVfxProfile = {
	strands: number,
	coreWidth: number,
	wMin: number,
	wMax: number,
	midTransp: number,
	texSpeed: number,
	mistRate: number,
	dewRate: number,
	sparkleRate: number,
	dropRate: number,
	particleScale: number,
	crescentArcWidth: number,
	lightRange: number,
	lightBright: number,
	coreColor: ColorSequence,
	strand1Color: ColorSequence,
	strand2Color: ColorSequence,
	dropletColor: ColorSequence,
	inlayColor: Color3,
}

-- 5-tier Bold Deep-Spring Bioluminescent progression (emerald-teal -> moon-pearl fluid neon!)
local LEVEL_PROFILES: { [number]: LevelVfxProfile } = {
	[1] = {
		strands = 1,
		coreWidth = 0.13,
		wMin = 0.22,
		wMax = 0.34,
		midTransp = 0.26,
		texSpeed = 1.85,
		mistRate = 4,
		dewRate = 3,
		sparkleRate = 4,
		dropRate = 5,
		particleScale = 0.90,
		crescentArcWidth = 0,
		lightRange = 13,
		lightBright = 1.50,
		coreColor = ColorSequence.new(Color3.fromRGB(36, 224, 192), Color3.fromRGB(232, 255, 250)),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 124, 118)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(44, 246, 212)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 255, 248)),
		}),
		strand2Color = ColorSequence.new(Color3.fromRGB(28, 214, 174), Color3.fromRGB(220, 255, 248)),
		dropletColor = ColorSequence.new(Color3.fromRGB(224, 255, 250), Color3.fromRGB(42, 238, 206)),
		inlayColor = Color3.fromRGB(54, 244, 214),
	},
	[2] = {
		strands = 2,
		coreWidth = 0.15,
		wMin = 0.25,
		wMax = 0.38,
		midTransp = 0.20,
		texSpeed = 2.15,
		mistRate = 6,
		dewRate = 4,
		sparkleRate = 6,
		dropRate = 7,
		particleScale = 1.00,
		crescentArcWidth = 0,
		lightRange = 14.75,
		lightBright = 1.74,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 214, 182)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(238, 255, 252)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(78, 252, 224)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(12, 138, 128)),
			ColorSequenceKeypoint.new(0.46, Color3.fromRGB(48, 252, 218)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(236, 255, 252)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 198, 152)),
			ColorSequenceKeypoint.new(0.54, Color3.fromRGB(142, 255, 238)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(242, 255, 252)),
		}),
		dropletColor = ColorSequence.new(Color3.fromRGB(234, 255, 252), Color3.fromRGB(46, 248, 216)),
		inlayColor = Color3.fromRGB(72, 250, 222),
	},
	[3] = {
		strands = 2,
		coreWidth = 0.17,
		wMin = 0.28,
		wMax = 0.44,
		midTransp = 0.14,
		texSpeed = 2.45,
		mistRate = 7,
		dewRate = 5,
		sparkleRate = 8,
		dropRate = 9,
		particleScale = 1.08,
		crescentArcWidth = 0.19,
		lightRange = 16.5,
		lightBright = 1.98,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 232, 202)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(246, 255, 254)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(92, 255, 228)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 148, 136)),
			ColorSequenceKeypoint.new(0.44, Color3.fromRGB(48, 254, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(244, 255, 254)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 222, 162)),
			ColorSequenceKeypoint.new(0.54, Color3.fromRGB(192, 255, 246)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(250, 255, 254)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 255, 254)),
			ColorSequenceKeypoint.new(0.60, Color3.fromRGB(52, 252, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(192, 255, 240)),
		}),
		inlayColor = Color3.fromRGB(98, 254, 230),
	},
	[4] = {
		strands = 2,
		coreWidth = 0.19,
		wMin = 0.32,
		wMax = 0.50,
		midTransp = 0.10,
		texSpeed = 2.80,
		mistRate = 9,
		dewRate = 6,
		sparkleRate = 10,
		dropRate = 11,
		particleScale = 1.18,
		crescentArcWidth = 0.23,
		lightRange = 18.25,
		lightBright = 2.22,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 244, 214)),
			ColorSequenceKeypoint.new(0.44, Color3.fromRGB(250, 255, 254)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(152, 255, 238)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(252, 234, 148)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 138, 146)),
			ColorSequenceKeypoint.new(0.40, Color3.fromRGB(46, 254, 222)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(238, 255, 252)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(250, 230, 140)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 250, 208)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(246, 255, 254)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(54, 238, 210)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 255, 254)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(48, 254, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(248, 228, 134)),
		}),
		inlayColor = Color3.fromRGB(132, 255, 238),
	},
	[5] = {
		strands = 2,
		coreWidth = 0.21,
		wMin = 0.36,
		wMax = 0.56,
		midTransp = 0.06,
		texSpeed = 3.15,
		mistRate = 10,
		dewRate = 8,
		sparkleRate = 12,
		dropRate = 13,
		particleScale = 1.28,
		crescentArcWidth = 0.26,
		lightRange = 20,
		lightBright = 2.48,
		coreColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 250, 218)),
			ColorSequenceKeypoint.new(0.36, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(142, 255, 236)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 234, 136)),
		}),
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 130, 152)),
			ColorSequenceKeypoint.new(0.34, Color3.fromRGB(44, 255, 222)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(248, 255, 254)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 230, 128)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(242, 255, 254)),
			ColorSequenceKeypoint.new(0.38, Color3.fromRGB(54, 255, 216)),
			ColorSequenceKeypoint.new(0.74, Color3.fromRGB(28, 214, 176)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(252, 228, 122)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(252, 255, 254)),
			ColorSequenceKeypoint.new(0.44, Color3.fromRGB(48, 255, 222)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(192, 255, 242)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(252, 228, 118)),
		}),
		inlayColor = Color3.fromRGB(174, 255, 246),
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
	b:SetAttribute("RodId", "AquaRod")
	CollectionService:AddTag(b, "RodVfxManaged")
end

local function tagManagedEmitter(em: ParticleEmitter, tier: number, rate: number)
	em:SetAttribute("VfxTier", tier)
	em:SetAttribute("BaseRate", rate)
	em:SetAttribute("RodId", "AquaRod")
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

local function weldParts(a: BasePart, b: BasePart, anchored: boolean)
	if not anchored then
		local w = Instance.new("WeldConstraint")
		w.Part0 = a
		w.Part1 = b
		w.Parent = b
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
		local pivot = makeCleanPart("RodFlexPivot_" .. tostring(idx), Vector3.new(0.10, 0.10, 0.10), AquaRod.Theme.ferruleColor, Enum.Material.SmoothPlastic, false)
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

local function buildProceduralFallback(
	root: BasePart,
	parent: Instance,
	segRoots: { [number]: BasePart },
	anchored: boolean,
	prof: LevelVfxProfile
)
	local topSeg = #segRoots
	local specs = {
		{ name = "Handle", seg = 0, z = -0.35, sz = Vector3.new(0.42, 0.42, 3.05), col = Color3.fromRGB(16, 22, 28), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_1", seg = 1, z = -2.22, sz = Vector3.new(0.38, 0.38, 1.72), col = Color3.fromRGB(14, 52, 46), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_2", seg = 2, z = -3.76, sz = Vector3.new(0.35, 0.35, 1.52), col = Color3.fromRGB(16, 68, 58), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_3", seg = 3, z = -5.12, sz = Vector3.new(0.32, 0.32, 1.31), col = Color3.fromRGB(18, 84, 72), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_4", seg = topSeg, z = -6.28, sz = Vector3.new(0.31, 0.31, 1.15), col = Color3.fromRGB(20, 98, 84), mat = Enum.Material.SmoothPlastic },
		{ name = "Aqua_Obsidian", seg = topSeg, z = -9.32, sz = Vector3.new(0.44, 1.94, 2.56), col = Color3.fromRGB(18, 22, 26), mat = Enum.Material.SmoothPlastic },
		{ name = "Aqua_Gold", seg = topSeg, z = -8.50, sz = Vector3.new(0.52, 1.52, 1.34), col = Color3.fromRGB(228, 174, 56), mat = Enum.Material.Metal },
		{ name = "Cut_Crystals", seg = topSeg, z = -8.75, sz = Vector3.new(0.81, 0.96, 1.63), col = prof.inlayColor, mat = Enum.Material.Neon },
	}
	for _, s in ipairs(specs) do
		local p = makeCleanPart(s.name, s.sz, s.col, s.mat, anchored)
		p.CFrame = root.CFrame * CFrame.new(0, 0, s.z)
		p.Parent = parent
		weldParts(segRoots[s.seg] or root, p, anchored)
	end
end

local function attachLiveAquaVfx(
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
	local tex = AquaRod.VFX_TEXTURES
	local prof = getLevelProfile(rodLevel)
	local topSeg = #pivotZs
	local finialHost = segRoots[topSeg] or root
	local finialPivotZ = segPivotZs[topSeg] or 0
	local ribbonIntensity = if isHolster then 0.54 elseif anchored then 0.85 else 1.0

	local spiralContainer = Instance.new("Folder")
	spiralContainer.Name = "AquaLiveSpiralVfx"
	spiralContainer:SetAttribute("RodLevel", rodLevel)
	spiralContainer:SetAttribute("StrandCount", prof.strands)
	spiralContainer:SetAttribute("IsAnchored", anchored)
	spiralContainer:SetAttribute("IsHolster", isHolster)
	spiralContainer.Parent = root

	-- 1. VfxTier 1 BOLD Bioluminescent Liquid-Neon Core Ribbon (Texture="", vivid daylight contrast + potato-safe core!)
	local coreStartAtt = Instance.new("Attachment")
	coreStartAtt.Name = "AquaCoreStartAtt"
	coreStartAtt.Position = Vector3.new(0, 0, -1.45)
	coreStartAtt.Parent = root

	local coreEndAtt = Instance.new("Attachment")
	coreEndAtt.Name = "AquaCoreEndAtt"
	coreEndAtt.Position = Vector3.new(0, 0, -8.75 - finialPivotZ)
	coreEndAtt.Parent = finialHost

	local coreBeam = Instance.new("Beam")
	coreBeam.Name = "AquaCoreLiquidSpine"
	coreBeam.Attachment0 = coreStartAtt
	coreBeam.Attachment1 = coreEndAtt
	coreBeam.Texture = ""
	coreBeam.Color = prof.coreColor
	coreBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.12, if isHolster then 0.34 else 0.08),
		NumberSequenceKeypoint.new(0.54, if isHolster then 0.24 else 0.02),
		NumberSequenceKeypoint.new(0.90, if isHolster then 0.38 else 0.12),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	local cw0 = prof.coreWidth * 1.12 * ribbonIntensity
	local cw1 = prof.coreWidth * 0.78 * ribbonIntensity
	coreBeam.Width0 = cw0
	coreBeam.Width1 = cw1
	coreBeam.Segments = 14
	coreBeam.CurveSize0 = 0.64
	coreBeam.CurveSize1 = -0.64
	coreBeam.LightEmission = 1
	coreBeam.LightInfluence = 0
	coreBeam.FaceCamera = true
	coreBeam:SetAttribute("RibbonPhase", 1.55)
	coreBeam:SetAttribute("RibbonAmp", 0.64)
	coreBeam:SetAttribute("BaseWidth0", cw0)
	coreBeam:SetAttribute("BaseWidth1", cw1)
	coreBeam:SetAttribute("IsPrismatic", false)
	coreBeam.Parent = spiralContainer
	tagManagedBeam(coreBeam, 1, 14, cw0, cw1)
	if not anchored then
		CollectionService:AddTag(coreBeam, "RodEnergyRibbon")
	end

	-- 2. VfxTier 2 Twin Phase-Locked Laminar Liquid-Silk Ribbons gliding smoothly forward along RodSegment_1..4!
	local numNodes = 9
	local zStart = -1.45
	local zEnd = math.max(tipLocalZ + 2.45, -8.15)
	local baseRadius = 0.44
	local taggedParts: { [BasePart]: boolean } = {}

	for strand = 1, prof.strands do
		local phaseOffset = (strand - 1) * math.pi
		local nodes: { Attachment } = {}
		for i = 0, numNodes - 1 do
			local alpha = i / (numNodes - 1)
			local zPos = zStart + (zEnd - zStart) * alpha
			local radius = baseRadius * (0.72 + 0.40 * math.sin(alpha * math.pi * 0.86))
			local angle = phaseOffset + alpha * (math.pi * 2.8)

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
			local w0 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha0 * math.pi)) * ribbonIntensity
			local w1 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha1 * math.pi)) * ribbonIntensity

			local beam = Instance.new("Beam")
			beam.Name = string.format("AquaLiquidSilk_%d_%d", strand, i)
			beam.Attachment0 = nodes[i]
			beam.Attachment1 = nodes[i + 1]
			beam.Texture = tex.WaterRibbonBeam
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 2.2
			beam.TextureSpeed = if strand == 1 then prof.texSpeed else (prof.texSpeed * 0.90)
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 10
			beam.CurveSize0 = 0.26
			beam.CurveSize1 = -0.26
			beam.Width0 = w0
			beam.Width1 = w1
			beam.Color = if strand == 1 then prof.strand1Color else prof.strand2Color
			local edgeFade0 = if i == 1 then 0.92 else math.min(0.84, prof.midTransp + 0.08)
			local edgeFade1 = if i == (#nodes - 1) then 0.86 else math.min(0.84, prof.midTransp + 0.08)
			local midTransp = prof.midTransp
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
			hostPart:SetAttribute("SpiralRodId", "AquaRod")
			CollectionService:AddTag(hostPart, "PoseidonSpiralVfx")
		end
	end

	-- 3. VfxTier 2 Rising Bioluminescent Stick Pearl-Dew (Segments 2 & 3) + Deep-Spring Diamond Sparkles
	local pScale = prof.particleScale
	if not isHolster then
		for _, segIdx in ipairs({ 2, 3 }) do
			local dewHost = segRoots[segIdx] or root
			local dewAtt = Instance.new("Attachment")
			dewAtt.Name = "AquaStickDewAtt_" .. tostring(segIdx)
			dewAtt.Position = Vector3.new(0, 0, -0.45)
			dewAtt.Parent = dewHost

			local dew = Instance.new("ParticleEmitter")
			dew.Name = "AquaStickPearlDew"
			dew.Texture = tex.BubbleRing
			dew.Color = prof.dropletColor
			dew.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.05 * pScale),
				NumberSequenceKeypoint.new(0.32, 0.17 * pScale),
				NumberSequenceKeypoint.new(0.78, 0.10 * pScale),
				NumberSequenceKeypoint.new(1, 0),
			})
			dew.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.40),
				NumberSequenceKeypoint.new(0.24, 0.08),
				NumberSequenceKeypoint.new(0.76, 0.50),
				NumberSequenceKeypoint.new(1, 1),
			})
			dew.Lifetime = NumberRange.new(0.55, 1.02)
			local rate = if anchored then math.max(2, math.floor(prof.dewRate * 0.5)) else prof.dewRate
			dew.Rate = rate
			dew.Speed = NumberRange.new(0.40, 1.15)
			dew.Drag = 2.8
			dew.Acceleration = Vector3.new(0, 1.9, 0)
			dew.SpreadAngle = Vector2.new(180, 180)
			dew.LightEmission = 1
			dew.LightInfluence = 0
			dew.Parent = dewAtt
			tagManagedEmitter(dew, 2, rate)
			if not anchored then
				CollectionService:AddTag(dew, "RodCollarSpark")
			end
		end

		local starEm = Instance.new("ParticleEmitter")
		starEm.Name = "AquaDiamondSparkles"
		starEm.Texture = tex.DiamondSparkle
		starEm.Color = prof.dropletColor
		starEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.04 * pScale),
			NumberSequenceKeypoint.new(0.32, 0.32 * pScale),
			NumberSequenceKeypoint.new(0.76, 0.16 * pScale),
			NumberSequenceKeypoint.new(1, 0),
		})
		starEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(0.26, 0.0),
			NumberSequenceKeypoint.new(0.78, 0.40),
			NumberSequenceKeypoint.new(1, 1),
		})
		starEm.Lifetime = NumberRange.new(0.48, 0.88)
		local sRate = if anchored then math.max(3, math.floor(prof.sparkleRate * 0.5)) else prof.sparkleRate
		starEm.Rate = sRate
		starEm.Speed = NumberRange.new(0.7, 2.0)
		starEm.Drag = 3.1
		starEm.RotSpeed = NumberRange.new(-110, 110)
		starEm.Rotation = NumberRange.new(0, 360)
		starEm.Acceleration = Vector3.new(0, 1.6, 0)
		starEm.SpreadAngle = Vector2.new(180, 180)
		starEm.LightEmission = 1
		starEm.LightInfluence = 0
		starEm.Parent = tipPart
		tagManagedEmitter(starEm, 2, sRate)
	end

	-- 4. VfxTier 3 Flagship Waterfall Mist, Crystal Droplets & Bioluminescent Radial Bokeh
	local midHost = segRoots[3] or segRoots[2] or root
	local shaftAnchor = Instance.new("Attachment")
	shaftAnchor.Name = "AquaShaftVfxAnchor"
	shaftAnchor.Position = Vector3.new(0, 0, -0.50)
	shaftAnchor.Parent = midHost

	local mist = Instance.new("ParticleEmitter")
	mist.Name = "AquaMistWisps"
	mist.Texture = tex.SeafoamPuff
	mist.Color = prof.strand1Color
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08 * pScale),
		NumberSequenceKeypoint.new(0.34, 0.28 * pScale),
		NumberSequenceKeypoint.new(0.80, 0.16 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.86),
		NumberSequenceKeypoint.new(0.28, 0.44),
		NumberSequenceKeypoint.new(0.76, 0.76),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Lifetime = NumberRange.new(0.55, 0.98)
	local mistRate = if isHolster then 2 elseif anchored then math.max(3, math.floor(prof.mistRate * 0.5)) else prof.mistRate
	mist.Rate = mistRate
	mist.Speed = NumberRange.new(0.45, 1.35)
	mist.Drag = 3.4
	mist.RotSpeed = NumberRange.new(-80, 80)
	mist.Rotation = NumberRange.new(0, 360)
	mist.Acceleration = Vector3.new(0, 1.4, 0)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.LightEmission = 0.88
	mist.LightInfluence = 0
	mist.Parent = shaftAnchor
	tagManagedEmitter(mist, 3, mistRate)

	local droplets = Instance.new("ParticleEmitter")
	droplets.Name = "AquaCrystalDroplets"
	droplets.Texture = tex.BubbleRing
	droplets.Color = prof.dropletColor
	droplets.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06 * pScale),
		NumberSequenceKeypoint.new(0.28, 0.20 * pScale),
		NumberSequenceKeypoint.new(0.76, 0.12 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	droplets.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.40),
		NumberSequenceKeypoint.new(0.22, 0.08),
		NumberSequenceKeypoint.new(0.76, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	droplets.Lifetime = NumberRange.new(0.50, 0.94)
	local dropRate = if isHolster then 2 elseif anchored then math.max(3, math.floor(prof.dropRate * 0.5)) else prof.dropRate
	droplets.Rate = dropRate
	droplets.Speed = NumberRange.new(0.65, 1.90)
	droplets.Drag = 3.1
	droplets.Acceleration = Vector3.new(0, 2.0, 0)
	droplets.SpreadAngle = Vector2.new(180, 180)
	droplets.LightEmission = 1
	droplets.LightInfluence = 0
	droplets.Parent = tipPart
	tagManagedEmitter(droplets, 3, dropRate)

	if rodLevel >= 3 and not isHolster then
		local bokeh = Instance.new("ParticleEmitter")
		bokeh.Name = "AquaBiolumBokeh"
		bokeh.Texture = tex.SoftBokeh
		bokeh.Color = prof.dropletColor
		bokeh.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10 * pScale),
			NumberSequenceKeypoint.new(0.32, 0.36 * pScale),
			NumberSequenceKeypoint.new(1, 0),
		})
		bokeh.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.60),
			NumberSequenceKeypoint.new(0.28, 0.20),
			NumberSequenceKeypoint.new(0.74, 0.60),
			NumberSequenceKeypoint.new(1, 1),
		})
		bokeh.Lifetime = NumberRange.new(0.55, 0.96)
		local bRate = if anchored then 3 else (if rodLevel >= 5 then 9 elseif rodLevel == 4 then 6 else 4)
		bokeh.Rate = bRate
		bokeh.Speed = NumberRange.new(0.35, 1.15)
		bokeh.Drag = 2.8
		bokeh.Acceleration = Vector3.new(0, 1.5, 0)
		bokeh.SpreadAngle = Vector2.new(180, 180)
		bokeh.LightEmission = 1
		bokeh.LightInfluence = 0
		bokeh.Parent = tipPart
		tagManagedEmitter(bokeh, 3, bRate)
	end

	-- 5. Dual Counter-Spinning Bioluminescent Radial Tidal Halo (Outer Emerald VfxTier 2 @ Lv.3+, Inner Moon-Pearl VfxTier 3 @ Lv.4+)
	if rodLevel >= 3 and not isHolster then
		local haloAtt = Instance.new("Attachment")
		haloAtt.Name = "AquaTideHaloAtt"
		haloAtt.Position = Vector3.new(0, 0, -8.75 - finialPivotZ)
		haloAtt.Parent = finialHost

		local halo = Instance.new("ParticleEmitter")
		halo.Name = "AquaRadialTideHalo"
		halo.Texture = tex.SwirlVortexRing
		halo.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(232, 255, 252)),
			ColorSequenceKeypoint.new(0.52, Color3.fromRGB(44, 254, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 138, 132)),
		})
		halo.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.78),
			NumberSequenceKeypoint.new(0.45, if rodLevel >= 5 then 2.15 elseif rodLevel == 4 then 1.80 else 1.45),
			NumberSequenceKeypoint.new(1, if rodLevel >= 5 then 2.68 elseif rodLevel == 4 then 2.25 else 1.82),
		})
		halo.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.82),
			NumberSequenceKeypoint.new(0.28, if rodLevel >= 5 then 0.34 elseif rodLevel == 4 then 0.44 else 0.54),
			NumberSequenceKeypoint.new(0.76, 0.76),
			NumberSequenceKeypoint.new(1, 1),
		})
		halo.Lifetime = NumberRange.new(1.10, 1.30)
		local hRate = if anchored then 1.2 else (if rodLevel >= 5 then 2.4 elseif rodLevel == 4 then 1.8 else 1.3)
		halo.Rate = hRate
		halo.Speed = NumberRange.new(0.02, 0.05)
		halo.RotSpeed = NumberRange.new(95, 130)
		halo.Rotation = NumberRange.new(0, 360)
		halo.LockedToPart = true
		halo.LightEmission = 1
		halo.LightInfluence = 0
		halo.Parent = haloAtt
		tagManagedEmitter(halo, 2, hRate)

		if rodLevel >= 4 then
			local innerHalo = Instance.new("ParticleEmitter")
			innerHalo.Name = "AquaInnerPearlHalo"
			innerHalo.Texture = tex.SwirlVortexRing
			innerHalo.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(186, 255, 244)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(252, 232, 138)),
			})
			innerHalo.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(0.50, if rodLevel >= 5 then 1.40 else 1.15),
				NumberSequenceKeypoint.new(1, if rodLevel >= 5 then 1.75 else 1.45),
			})
			innerHalo.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.84),
				NumberSequenceKeypoint.new(0.30, 0.42),
				NumberSequenceKeypoint.new(0.78, 0.80),
				NumberSequenceKeypoint.new(1, 1),
			})
			innerHalo.Lifetime = NumberRange.new(0.95, 1.15)
			local ihRate = if anchored then 1.0 else (if rodLevel >= 5 then 2.0 else 1.4)
			innerHalo.Rate = ihRate
			innerHalo.Speed = NumberRange.new(0.02, 0.05)
			innerHalo.RotSpeed = NumberRange.new(-145, -105)
			innerHalo.Rotation = NumberRange.new(0, 360)
			innerHalo.LockedToPart = true
			innerHalo.LightEmission = 1
			innerHalo.LightInfluence = 0
			innerHalo.Parent = haloAtt
			tagManagedEmitter(innerHalo, 3, ihRate)
		end
	end

	-- 6. Lv.3+ Smooth Harmonic Obsidian Crescent Moon-Tide Veil (Top/Bot -> Apex [VfxTier 1], Inner Moon-Crescent Bridge [VfxTier 2, Lv.4+])
	if not anchored and not isHolster and prof.crescentArcWidth > 0 then
		local prongZ = -9.75 - finialPivotZ
		local prongY = 0.86
		local apexZ = (tipLocalZ + 0.28) - finialPivotZ

		local apexAtt = Instance.new("Attachment")
		apexAtt.Name = "AquaCrescentApexAtt"
		apexAtt.Position = Vector3.new(0, 0, apexZ)
		apexAtt.Parent = finialHost

		local topAtt = Instance.new("Attachment")
		topAtt.Name = "AquaProngTopAtt"
		topAtt.Position = Vector3.new(0, prongY, prongZ)
		topAtt.Parent = finialHost

		local botAtt = Instance.new("Attachment")
		botAtt.Name = "AquaProngBotAtt"
		botAtt.Position = Vector3.new(0, -prongY, prongZ)
		botAtt.Parent = finialHost

		local function makeCrescentArc(name: string, a0: Attachment, a1: Attachment, w0: number, w1: number, sign: number, tier: number)
			local arc = Instance.new("Beam")
			arc.Name = name
			arc.Attachment0 = a0
			arc.Attachment1 = a1
			arc.Texture = tex.WaterRibbonBeam
			arc.TextureMode = Enum.TextureMode.Stretch
			arc.TextureSpeed = 2.6 + (rodLevel - 3) * 0.40
			arc.Color = prof.strand1Color
			arc.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.86),
				NumberSequenceKeypoint.new(0.24, 0.14),
				NumberSequenceKeypoint.new(0.55, 0.04),
				NumberSequenceKeypoint.new(0.82, 0.18),
				NumberSequenceKeypoint.new(1, 0.86),
			})
			arc.Width0 = w0
			arc.Width1 = w1
			arc.Segments = 12
			arc.CurveSize0 = 0.34 * sign
			arc.CurveSize1 = -0.24 * sign
			arc.LightEmission = 1
			arc.LightInfluence = 0
			arc.FaceCamera = true
			arc:SetAttribute("BaseSign", sign)
			arc:SetAttribute("RodLevel", rodLevel)
			arc:SetAttribute("ArcStyle", "AquaCrescent")
			arc.Parent = spiralContainer
			tagManagedBeam(arc, tier, 12, w0, w1)
			CollectionService:AddTag(arc, "PoseidonProngArc")
		end

		makeCrescentArc("AquaCrescentArc_1", topAtt, apexAtt, prof.crescentArcWidth, prof.crescentArcWidth * 0.72, -1, 1)
		makeCrescentArc("AquaCrescentArc_2", botAtt, apexAtt, prof.crescentArcWidth, prof.crescentArcWidth * 0.72, 1, 1)
		if rodLevel >= 4 then
			makeCrescentArc("AquaCrescentBridgeArc", topAtt, botAtt, prof.crescentArcWidth * 0.80, prof.crescentArcWidth * 0.80, 1, 2)
		end
	end

	-- 7. VfxTier 1 Blazing 4-Point Bioluminescent Emerald-Pearl Crescent Star Flare (starts at Lv.2! Fixed visible on Tip!)
	if rodLevel >= 2 and not isHolster then
		local flareStuds = 2.00 + (rodLevel - 2) * 0.42
		local flareGui = Instance.new("BillboardGui")
		flareGui.Name = "RodStarFlare"
		flareGui.Adornee = tipPart
		flareGui.Size = UDim2.fromScale(flareStuds, flareStuds)
		flareGui.LightInfluence = 0
		flareGui.MaxDistance = 100
		flareGui.AlwaysOnTop = false
		flareGui.Parent = tipPart
		flareGui:SetAttribute("BaseSize", flareStuds)
		flareGui:SetAttribute("IsPrismatic", false)
		flareGui:SetAttribute("RodId", "AquaRod")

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
				NumberSequenceKeypoint.new(0.22, 0.36),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.78, 0.36),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = bar
		end

		makeSpike("AuraH", 0.94, 0.11, 0, Color3.fromRGB(44, 254, 220), 0.16, 1, 0)
		makeSpike("AuraV", 0.11, 0.94, 0, Color3.fromRGB(232, 255, 250), 0.18, 1, 90)
		if rodLevel >= 3 then
			makeSpike("DiagA", 0.60, 0.064, 45, Color3.fromRGB(168, 255, 244), 0.24, 2, 0)
			makeSpike("DiagB", 0.60, 0.064, -45, Color3.fromRGB(44, 252, 218), 0.24, 2, 0)
		end
		makeSpike("CoreH", 0.78, 0.046, 0, Color3.fromRGB(250, 255, 254), 0.0, 3, 0)
		makeSpike("CoreV", 0.046, 0.78, 0, Color3.fromRGB(250, 255, 254), 0.0, 3, 90)
		CollectionService:AddTag(flareGui, "RodStarFlare")
	end

	-- 8. Dynamic Day/Night & Bite-Reactive Bioluminescent Lighting (Shadows = false, 4-tier potato budgeted!)
	if not isHolster then
		local headLight = Instance.new("PointLight")
		headLight.Name = "AquaCrescentLight"
		headLight.Color = Color3.fromRGB(46, 248, 216)
		headLight.Range = prof.lightRange
		headLight.Brightness = if anchored then (prof.lightBright * 0.72) else prof.lightBright
		headLight.Shadows = false
		headLight:SetAttribute("VfxTier", 1)
		headLight:SetAttribute("RodId", "AquaRod")
		headLight:SetAttribute("BaseRange", prof.lightRange)
		headLight:SetAttribute("BaseBrightness", headLight.Brightness)
		headLight:SetAttribute("BaseColor", Color3.fromRGB(46, 248, 216))
		headLight:SetAttribute("BiteColor", Color3.fromRGB(186, 255, 244))
		headLight.Parent = tipPart
		if not anchored then
			CollectionService:AddTag(headLight, "RodDynamicLight")
		end

		if rodLevel >= 4 and not anchored then
			local gripLight = Instance.new("PointLight")
			gripLight.Name = "AquaGripPearlLight"
			gripLight.Color = Color3.fromRGB(148, 255, 240)
			gripLight.Range = 9
			gripLight.Brightness = 1.18
			gripLight.Shadows = false
			gripLight:SetAttribute("VfxTier", 3)
			gripLight:SetAttribute("RodId", "AquaRod")
			gripLight:SetAttribute("BaseRange", 9)
			gripLight:SetAttribute("BaseBrightness", 1.18)
			gripLight:SetAttribute("BaseColor", Color3.fromRGB(148, 255, 240))
			gripLight:SetAttribute("BiteColor", Color3.fromRGB(252, 232, 138))
			gripLight.Parent = segRoots[1] or root
			CollectionService:AddTag(gripLight, "RodDynamicLight")
		end
	end

	-- 9. Silky Liquid-Wave Cast Whip Trail (locked to RodFlexPivot_4!)
	if not anchored and not isHolster then
		local trailA = Instance.new("Attachment")
		trailA.Name = "AquaTrailA"
		trailA.Position = Vector3.new(0, 0, -7.20 - finialPivotZ)
		trailA.Parent = finialHost

		local trailB = Instance.new("Attachment")
		trailB.Name = "AquaTrailB"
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
			NumberSequenceKeypoint.new(0, math.clamp(0.26 - (rodLevel - 1) * 0.04, 0.12, 0.26)),
			NumberSequenceKeypoint.new(0.55, 0.58),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Lifetime = 0.32
		trail.MinLength = 0.12
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Enabled = false
		trail.Parent = finialHost
	end
end

function AquaRod.assemble(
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
	local template = rodModels and rodModels:FindFirstChild("AquaRod")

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
				weldParts(segRoots[segIdx] or root, meshClone, anchored)
			end
		end
	else
		buildProceduralFallback(root, parent, segRoots, anchored, prof)
	end

	local tipPart = makeCleanPart("Tip", Vector3.new(0.18, 0.18, 0.18), prof.inlayColor, Enum.Material.Neon, anchored)
	tipPart.Transparency = 1
	tipPart.CFrame = root.CFrame * CFrame.new(0, 0.02, tipLocalZ)
	tipPart.Parent = parent
	weldParts(segRoots[topSeg] or root, tipPart, anchored)

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTip"
	tipAtt.Position = Vector3.new(0, 0, -0.08)
	tipAtt.Parent = tipPart

	attachLiveAquaVfx(root, segRoots, segPivotZs, pivotZs, tipPart, tipLocalZ, rodLevel, anchored, isHolster == true)
	return tipPart
end

return AquaRod
