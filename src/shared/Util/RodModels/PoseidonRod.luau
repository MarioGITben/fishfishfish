--!strict

-- Poseidon's Trident Rod (Modular 3D Rod Model + Live VFX Studio Spiraling Water VFX)
-- Clones ReplicatedStorage.Assets.RodModels.PoseidonRod (4 solid PBR meshes only:
-- Trident_Gold, Shaft_Enamel, Cut_Crystals, Neon_Inlays), strips static 3D water/hook
-- meshes (Tide_Ribbon, Tide_Foam, Tide_Droplets, Hook_Gold, Hook_Crystal), rotates 180 deg
-- so the crystal trident spearhead aims strictly along -Z, shifts grip cleanly to the rear
-- handle just above the golden pommel (true fishing-rod hold, not a mid-shaft spear!),
-- angles upward at 24 deg via GripPitchDeg, and wraps the upper shaft (cleanly ahead of
-- the angler's fist) in balanced, level-evolving VFX Studio spiraling water ribbons,
-- seafoam wisps, aqua droplet rings, and Lv.3+ turquoise-gold prong arcs!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PoseidonRod = {}

PoseidonRod.Id = "PoseidonRod"
-- Held fishing-rod upward pitch angle (matches standard rods' 10.4 deg grip + 10.7 deg curved blank bow)
PoseidonRod.GripPitchDeg = 24

-- Curated VFX Studio texture IDs (verified from installed VFX Studio plugin)
PoseidonRod.VFX_TEXTURES = {
	WaterRibbonBeam = "rbxassetid://12402893521",   -- VFX Studio -> Beam (wavy dual-strand flowing water ribbon)
	EnergyCoreBeam = "rbxassetid://74970414136395", -- VFX Studio -> Beam (luminous core lightning/current stream)
	WaterSlash = "rbxassetid://13189665112",        -- VFX Studio -> Water (curved water arc slash)
	SeafoamPuff = "rbxassetid://131917326401050",   -- VFX Studio -> Water (stylized billowing seafoam puffs)
	BubbleRing = "rbxassetid://86803327592449",     -- VFX Studio -> Water (crisp aqua droplet/bubble ring)
	WaterDroplet = "rbxassetid://79998832137235",   -- VFX Studio -> Water (splash droplet flecks)
	SwirlVortexRing = "rbxassetid://12386390257",   -- VFX Studio -> Swirl (glowing radial vortex ring)
	SwirlSeafoamCloud = "rbxassetid://12402864591", -- VFX Studio -> Swirl (swirling abyssal cloud)
	SwirlWhirlpool = "rbxassetid://14186707980",    -- VFX Studio -> Swirl (stylized anime whirlpool spiral)
	SwirlMaelstrom = "rbxassetid://243432382",      -- VFX Studio -> Swirl (dark-core abyssal maelstrom)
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
	tipLightRange = 0,
	outlineColor = Color3.fromRGB(8, 22, 42),
}

PoseidonRod.EnergyPalette = {
	core = Color3.fromRGB(240, 255, 255),
	mid = Color3.fromRGB(48, 234, 255),
	midB = Color3.fromRGB(255, 208, 72),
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

-- Fallback normalized geometry constants (overridden automatically from normalized template attributes!)
local DEFAULT_PIVOT_ZS = { -2.58, -3.35, -4.01 }
local DEFAULT_TIP_LOCAL_Z = -6.88

type LevelVfxProfile = {
	strands: number,
	wMin: number,
	wMax: number,
	midTransp: number,
	texSpeed: number,
	foamRate: number,
	dropRate: number,
	particleScale: number,
	prongArcWidth: number,
	strand1Color: ColorSequence,
	strand2Color: ColorSequence,
	dropletColor: ColorSequence,
	inlayColor: Color3,
}

-- 5-tier balanced progression (Lv.1 Calm Tide -> Lv.5 MAX Sovereign of Atlantis):
-- Width capped at <= 0.36 & midTransp >= 0.18 so the water spiral never looks overly bold or blocks the trident!
local LEVEL_PROFILES: { [number]: LevelVfxProfile } = {
	[1] = {
		strands = 1,
		wMin = 0.16,
		wMax = 0.23,
		midTransp = 0.36,
		texSpeed = 1.75,
		foamRate = 4,
		dropRate = 5,
		particleScale = 0.82,
		prongArcWidth = 0,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(18, 108, 214)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(68, 224, 248)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(178, 248, 255)),
		}),
		strand2Color = ColorSequence.new(Color3.fromRGB(48, 198, 244), Color3.fromRGB(178, 248, 255)),
		dropletColor = ColorSequence.new(Color3.fromRGB(188, 248, 255), Color3.fromRGB(64, 216, 248)),
		inlayColor = Color3.fromRGB(48, 206, 244),
	},
	[2] = {
		strands = 2,
		wMin = 0.18,
		wMax = 0.26,
		midTransp = 0.30,
		texSpeed = 2.05,
		foamRate = 6,
		dropRate = 7,
		particleScale = 0.90,
		prongArcWidth = 0,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 126, 232)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(66, 238, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 254, 255)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 162, 238)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(116, 244, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(204, 252, 255)),
		}),
		dropletColor = ColorSequence.new(Color3.fromRGB(218, 252, 255), Color3.fromRGB(68, 234, 255)),
		inlayColor = Color3.fromRGB(56, 226, 255),
	},
	[3] = {
		strands = 2,
		wMin = 0.20,
		wMax = 0.29,
		midTransp = 0.26,
		texSpeed = 2.30,
		foamRate = 8,
		dropRate = 9,
		particleScale = 0.98,
		prongArcWidth = 0.09,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 134, 238)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(68, 242, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(226, 254, 255)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 198, 248)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(182, 252, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 126)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(228, 254, 255)),
			ColorSequenceKeypoint.new(0.60, Color3.fromRGB(72, 240, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 118)),
		}),
		inlayColor = Color3.fromRGB(72, 238, 255),
	},
	[4] = {
		strands = 2,
		wMin = 0.22,
		wMax = 0.33,
		midTransp = 0.22,
		texSpeed = 2.55,
		foamRate = 9,
		dropRate = 11,
		particleScale = 1.06,
		prongArcWidth = 0.11,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 88, 224)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(58, 238, 255)),
			ColorSequenceKeypoint.new(0.82, Color3.fromRGB(255, 218, 92)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 254, 255)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(64, 240, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(238, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 206, 74)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(236, 255, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(68, 242, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 212, 78)),
		}),
		inlayColor = Color3.fromRGB(118, 246, 255),
	},
	[5] = {
		strands = 2,
		wMin = 0.24,
		wMax = 0.36,
		midTransp = 0.18,
		texSpeed = 2.85,
		foamRate = 11,
		dropRate = 12,
		particleScale = 1.14,
		prongArcWidth = 0.13,
		-- Full 4-Stop Sovereign Gradient: Deep Abyssal Indigo -> Electric Cyan -> Pure Pearl-White -> Radiant Atlantean Gold
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(44, 72, 226)),
			ColorSequenceKeypoint.new(0.36, Color3.fromRGB(56, 242, 255)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(246, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 212, 68)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 216, 76)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(210, 254, 255)),
			ColorSequenceKeypoint.new(0.72, Color3.fromRGB(48, 234, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(28, 102, 228)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 255, 255)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(68, 244, 255)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(255, 216, 76)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(82, 118, 255)),
		}),
		inlayColor = Color3.fromRGB(186, 252, 255),
	},
}

local function getLevelProfile(rodLevel: number): LevelVfxProfile
	local lvl = math.clamp(math.floor(rodLevel), 1, 5)
	return LEVEL_PROFILES[lvl] or LEVEL_PROFILES[1]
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

-- Creates articulated Motor6D flex pivots (RodFlex_1..3) matching EffectsController.updateRodFlex!
local function createFlexChain(
	root: BasePart,
	parent: Instance,
	pivotZs: { number },
	anchored: boolean
): ({ [number]: BasePart }, { [number]: number })
	local segRoots: { [number]: BasePart } = { [0] = root }
	local segPivotZs: { [number]: number } = { [0] = 0 }

	if anchored then
		for idx = 1, 3 do
			segRoots[idx] = root
			segPivotZs[idx] = 0
		end
		return segRoots, segPivotZs
	end

	local prevPart: BasePart = root
	for idx = 1, 3 do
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
	if zPos <= pivotZs[3] then
		return 3
	elseif zPos <= pivotZs[2] then
		return 2
	elseif zPos <= pivotZs[1] then
		return 1
	end
	return 0
end

-- Headless / fallback sleek procedural trident when Studio Assets.RodModels.PoseidonRod isn't loaded
local function buildProceduralFallback(root: BasePart, parent: Instance, segRoots: { [number]: BasePart }, anchored: boolean, prof: LevelVfxProfile)
	local shaft = makeCleanPart("Shaft_Enamel", Vector3.new(0.28, 0.28, 5.8), Color3.fromRGB(16, 44, 82), Enum.Material.SmoothPlastic, anchored)
	shaft.CFrame = root.CFrame * CFrame.new(0, 0, -2.55)
	shaft.Parent = parent
	weldToRoot(segRoots[1] or root, shaft, anchored)

	local crown = makeCleanPart("Trident_Gold", Vector3.new(1.42, 0.32, 0.90), Color3.fromRGB(238, 186, 62), Enum.Material.Metal, anchored)
	crown.CFrame = root.CFrame * CFrame.new(0, 0, -5.25)
	crown.Parent = parent
	weldToRoot(segRoots[3] or root, crown, anchored)

	local spear = makeCleanPart("Cut_Crystals", Vector3.new(0.38, 0.32, 1.45), Color3.fromRGB(72, 240, 255), Enum.Material.Neon, anchored)
	spear.CFrame = root.CFrame * CFrame.new(0, 0, -5.95)
	spear.Parent = parent
	weldToRoot(segRoots[3] or root, spear, anchored)

	local inlays = makeCleanPart("Neon_Inlays", Vector3.new(0.32, 0.32, 3.3), prof.inlayColor, Enum.Material.Neon, anchored)
	inlays.CFrame = root.CFrame * CFrame.new(0, 0, -2.75)
	inlays.Parent = parent
	weldToRoot(segRoots[2] or root, inlays, anchored)
end

-- Attaches balanced, level-evolving VFX Studio spiraling water ribbons (bending seamlessly WITH RodFlex_1..3!),
-- seafoam wisps, aqua droplet rings, and Lv.3+ turquoise-gold prong arcs!
local function attachLivePoseidonVfx(
	root: BasePart,
	segRoots: { [number]: BasePart },
	segPivotZs: { [number]: number },
	pivotZs: { number },
	tipPart: BasePart,
	tipLocalZ: number,
	parent: Instance,
	rodLevel: number,
	anchored: boolean,
	isHolster: boolean
)
	local tex = PoseidonRod.VFX_TEXTURES
	local prof = getLevelProfile(rodLevel)
	local ribbonIntensity = if isHolster then 0.65 elseif anchored then 0.86 else 1.0

	-- 1. Live Spiraling Water Ribbon(s) starting CLEANLY AHEAD OF THE HAND (zStart = -1.05 -> crown zEnd = -4.95)!
	local spiralContainer = Instance.new("Folder")
	spiralContainer.Name = "PoseidonLiveSpiralVfx"
	spiralContainer:SetAttribute("RodLevel", rodLevel)
	spiralContainer:SetAttribute("StrandCount", prof.strands)
	spiralContainer:SetAttribute("IsAnchored", anchored)
	spiralContainer:SetAttribute("IsHolster", isHolster)
	spiralContainer.Parent = root

	local numNodes = 7
	local zStart = -1.05
	local zEnd = -4.95
	local baseRadius = 0.48
	local taggedParts: { [BasePart]: boolean } = {}

	for strand = 1, prof.strands do
		local phaseOffset = (strand - 1) * math.pi
		local nodes: { Attachment } = {}
		for i = 0, numNodes - 1 do
			local alpha = i / (numNodes - 1)
			local zPos = zStart + (zEnd - zStart) * alpha
			-- Gently taper from tight near fore-grip to graceful flare near trident collar
			local radius = baseRadius * (0.78 + 0.38 * math.sin(alpha * math.pi * 0.85))
			local angle = phaseOffset + alpha * (math.pi * 3.1)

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
			-- Tapered ribbon width: slender at fore-grip, peaking gracefully near upper shaft, capped <= 0.36
			local w0 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha0 * math.pi)) * ribbonIntensity
			local w1 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha1 * math.pi)) * ribbonIntensity

			local beam = Instance.new("Beam")
			beam.Name = string.format("PoseidonWaterRibbon_%d_%d", strand, i)
			beam.Attachment0 = nodes[i]
			beam.Attachment1 = nodes[i + 1]
			beam.Texture = tex.WaterRibbonBeam
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 2.1
			beam.TextureSpeed = if strand == 1 then prof.texSpeed else (prof.texSpeed * 0.84)
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 10
			beam.CurveSize0 = 0.24
			beam.CurveSize1 = -0.24
			beam.Width0 = w0
			beam.Width1 = w1
			beam.Color = if strand == 1 then prof.strand1Color else prof.strand2Color
			local edgeFade0 = if i == 1 then 0.90 else math.min(0.88, prof.midTransp + 0.08)
			local edgeFade1 = if i == (#nodes - 1) then 0.88 else math.min(0.88, prof.midTransp + 0.08)
			local midTransp = prof.midTransp
			if isHolster then
				midTransp = math.min(0.55, midTransp + 0.20)
			end
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, edgeFade0),
				NumberSequenceKeypoint.new(0.5, midTransp),
				NumberSequenceKeypoint.new(1, edgeFade1),
			})
			beam.Parent = spiralContainer
		end
	end

	-- Tag every flex host part for client-side live helical corkscrew rotation (0ms idle server cost, PerfTier-scaled!)
	if not anchored then
		for hostPart in pairs(taggedParts) do
			hostPart:SetAttribute("PoseidonRodLevel", rodLevel)
			CollectionService:AddTag(hostPart, "PoseidonSpiralVfx")
		end
	end

	-- 2. Stylized VFX Studio Seafoam Wisps & Crisp Aqua Bubble Droplets along upper shaft & trident head
	local midHost = segRoots[2] or root
	local shaftAnchor = Instance.new("Attachment")
	shaftAnchor.Name = "PoseidonShaftVfxAnchor"
	shaftAnchor.Position = Vector3.new(0, 0, -0.30)
	shaftAnchor.Parent = midHost

	local pScale = prof.particleScale
	local foam = Instance.new("ParticleEmitter")
	foam.Name = "PoseidonSeafoamWisps"
	foam.Texture = tex.SeafoamPuff
	foam.Color = prof.strand1Color
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.07 * pScale),
		NumberSequenceKeypoint.new(0.32, 0.24 * pScale),
		NumberSequenceKeypoint.new(0.80, 0.16 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.88),
		NumberSequenceKeypoint.new(0.28, 0.48),
		NumberSequenceKeypoint.new(0.75, 0.76),
		NumberSequenceKeypoint.new(1, 1),
	})
	foam.Lifetime = NumberRange.new(0.50, 0.95)
	foam.Rate = if isHolster then 2 elseif anchored then math.max(3, math.floor(prof.foamRate * 0.55)) else prof.foamRate
	foam.Speed = NumberRange.new(0.5, 1.5)
	foam.Drag = 3.4
	foam.RotSpeed = NumberRange.new(-100, 100)
	foam.Rotation = NumberRange.new(0, 360)
	foam.Acceleration = Vector3.new(0, 1.4, 0)
	foam.SpreadAngle = Vector2.new(180, 180)
	foam.LightEmission = 0.82
	foam.LightInfluence = 0
	foam.Parent = shaftAnchor

	local droplets = Instance.new("ParticleEmitter")
	droplets.Name = "PoseidonAquaDroplets"
	droplets.Texture = tex.BubbleRing
	droplets.Color = prof.dropletColor
	droplets.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05 * pScale),
		NumberSequenceKeypoint.new(0.30, 0.17 * pScale),
		NumberSequenceKeypoint.new(0.78, 0.10 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	droplets.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.48),
		NumberSequenceKeypoint.new(0.22, 0.12),
		NumberSequenceKeypoint.new(0.76, 0.52),
		NumberSequenceKeypoint.new(1, 1),
	})
	droplets.Lifetime = NumberRange.new(0.48, 0.90)
	droplets.Rate = if isHolster then 3 elseif anchored then math.max(3, math.floor(prof.dropRate * 0.55)) else prof.dropRate
	droplets.Speed = NumberRange.new(0.7, 1.9)
	droplets.Drag = 3.2
	droplets.Acceleration = Vector3.new(0, 2.0, 0)
	droplets.SpreadAngle = Vector2.new(180, 180)
	droplets.LightEmission = 1
	droplets.LightInfluence = 0
	droplets.Parent = tipPart

	-- 3. Subtle Lv.3+ Turquoise-Gold Prong Sea-Lightning Arcs (mounted to RodFlexPivot_3 so they flex with trident!)
	local finialHost = segRoots[3] or root
	local finialPivotZ = segPivotZs[3] or 0
	if not anchored and not isHolster and prof.prongArcWidth > 0 then
		local prongZ = -5.35 - finialPivotZ
		local prongX = 0.64
		local spearZ = -6.55 - finialPivotZ
		local prongOffsets = {
			{ name = "ProngL", pos = Vector3.new(-prongX, 0.04, prongZ), sign = 1 },
			{ name = "ProngR", pos = Vector3.new(prongX, 0.04, prongZ), sign = -1 },
		}
		local spearAtt = Instance.new("Attachment")
		spearAtt.Name = "ProngApexAtt"
		spearAtt.Position = Vector3.new(0, 0.04, spearZ)
		spearAtt.Parent = finialHost

		for idx, pInfo in ipairs(prongOffsets) do
			local pAtt = Instance.new("Attachment")
			pAtt.Name = pInfo.name .. "Att"
			pAtt.Position = pInfo.pos
			pAtt.Parent = finialHost

			local arc = Instance.new("Beam")
			arc.Name = "PoseidonProngArc_" .. tostring(idx)
			arc.Attachment0 = pAtt
			arc.Attachment1 = spearAtt
			arc.Texture = tex.EnergyCoreBeam
			arc.TextureMode = Enum.TextureMode.Stretch
			arc.TextureSpeed = 3.4 + (rodLevel - 3) * 0.45
			arc.Color = if rodLevel >= 5
				then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 212, 68)),
					ColorSequenceKeypoint.new(0.45, Color3.fromRGB(238, 255, 255)),
					ColorSequenceKeypoint.new(0.75, Color3.fromRGB(68, 244, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 218, 92)),
				})
				else ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 218, 92)),
					ColorSequenceKeypoint.new(0.50, Color3.fromRGB(78, 246, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(236, 255, 255)),
				})
			arc.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.88),
				NumberSequenceKeypoint.new(0.28, 0.22),
				NumberSequenceKeypoint.new(0.55, 0.10),
				NumberSequenceKeypoint.new(0.82, 0.26),
				NumberSequenceKeypoint.new(1, 0.88),
			})
			arc.Width0 = prof.prongArcWidth
			arc.Width1 = prof.prongArcWidth * 0.70
			arc.Segments = 10
			arc.CurveSize0 = 0.24 * pInfo.sign
			arc.CurveSize1 = -0.18 * pInfo.sign
			arc.LightEmission = 1
			arc.LightInfluence = 0
			arc.FaceCamera = true
			arc:SetAttribute("BaseSign", pInfo.sign)
			arc:SetAttribute("RodLevel", rodLevel)
			arc.Parent = spiralContainer
			CollectionService:AddTag(arc, "PoseidonProngArc")
		end
	end

	-- 4. Subtle swing Trail on held playable rod (mounted on RodFlexPivot_3 so cast arc tracks flexing tip!)
	if not anchored and not isHolster then
		local trailA = Instance.new("Attachment")
		trailA.Name = "PoseidonTrailA"
		trailA.Position = Vector3.new(0, 0, -4.45 - finialPivotZ)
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
			NumberSequenceKeypoint.new(0, math.clamp(0.42 - (rodLevel - 1) * 0.05, 0.22, 0.42)),
			NumberSequenceKeypoint.new(0.55, 0.70),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Lifetime = 0.26
		trail.MinLength = 0.15
		trail.LightEmission = 1
		trail.LightInfluence = 0
		-- Starts disabled (only flashed during actual cast whip release by EffectsController.flashRodThrowTrail!)
		trail.Enabled = false
		trail.Parent = finialHost
	end

	local _ = parent
end

-- Main assembly entry point called by RodModelBuilder for Tool, ShowcaseModel, and BackHolsterModel!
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
		local f1 = tonumber(template:GetAttribute("FlexPivotZ_1"))
		local f2 = tonumber(template:GetAttribute("FlexPivotZ_2"))
		local f3 = tonumber(template:GetAttribute("FlexPivotZ_3"))
		local tz = tonumber(template:GetAttribute("TipLocalZ"))
		if f1 and f2 and f3 then
			pivotZs = { f1, f2, f3 }
		end
		if tz then
			tipLocalZ = tz
		end
	end

	local segRoots, segPivotZs = createFlexChain(root, parent, pivotZs, anchored)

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
				local segIdx = math.clamp(math.floor(tonumber(desc:GetAttribute("FlexSegment")) or 0), 0, 3)
				meshClone.Parent = parent
				weldToRoot(segRoots[segIdx] or root, meshClone, anchored)
			end
		end
	else
		buildProceduralFallback(root, parent, segRoots, anchored, prof)
	end

	-- Invisible Tip anchor mounted to RodFlexPivot_3 so fishing line & VFX track the bending trident spearhead!
	local tipPart = makeCleanPart("Tip", Vector3.new(0.18, 0.18, 0.18), prof.inlayColor, Enum.Material.Neon, anchored)
	tipPart.Transparency = 1
	tipPart.CFrame = root.CFrame * CFrame.new(0, 0.02, tipLocalZ)
	tipPart.Parent = parent
	weldToRoot(segRoots[3] or root, tipPart, anchored)

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTip"
	tipAtt.Position = Vector3.new(0, 0, -0.08)
	tipAtt.Parent = tipPart

	attachLivePoseidonVfx(root, segRoots, segPivotZs, pivotZs, tipPart, tipLocalZ, parent, rodLevel, anchored, isHolster == true)
	return tipPart
end

return PoseidonRod
