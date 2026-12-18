--!strict

-- Aqua Tide Rod (Modular 3D Articulated PBR Rod + 5-Level Evolving Bioluminescent Aqua VFX)
-- Clones ReplicatedStorage.Assets.RodModels.AquaRod (normalized solid obsidian/gold/crystal PBR meshes),
-- mounts its 4 articulated blank segments onto RodFlex_1..3 Motor6Ds so the rod bends smoothly during
-- Cast, Hold, Biting, and Escape animations, strips all static 3D tide/hook meshes, and wraps the
-- flexing shaft in silky emerald-aqua water currents, soft bokeh droplets, crescent prong arcs (Lv.3+),
-- and a dynamic cast wave trail!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AquaRod = {}

AquaRod.Id = "AquaRod"
AquaRod.GripPitchDeg = 22

-- Verified smooth VFX Studio & feathered bokeh textures (zero blocky pixel sprites!)
AquaRod.VFX_TEXTURES = {
	WaterRibbonBeam = "rbxassetid://12402893521",   -- Wavy dual-strand flowing water ribbon
	EnergyCoreBeam = "rbxassetid://74970414136395", -- Luminous aquatic energy arc
	SeafoamPuff = "rbxassetid://131917326401050",   -- Stylized billowing seafoam mist
	BubbleRing = "rbxassetid://86803327592449",     -- Crisp translucent aqua droplet ring
	SoftBokeh = "rbxasset://textures/particles/smoke_main.dds", -- Feathered radial glow bokeh
	SwirlVortexRing = "rbxassetid://12386390257",   -- Glowing radial tidal ripple ring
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
	tipLightRange = 0,
	outlineColor = Color3.fromRGB(8, 20, 24),
}

AquaRod.EnergyPalette = {
	core = Color3.fromRGB(236, 255, 252),
	mid = Color3.fromRGB(44, 244, 216),
	midB = Color3.fromRGB(36, 208, 152),
	outer = Color3.fromRGB(10, 92, 108),
	accent = Color3.fromRGB(246, 208, 92),
}

local STRIP_MESH_NAMES: { [string]: boolean } = {
	AquaArticulatedTide_Droplets = true,
	AquaArticulatedTide_Foam = true,
	AquaArticulatedTide_Ribbon = true,
	Hook_Crystal = true,
	Hook_Gold = true,
	Hook_Obsidian = true,
}

type LevelVfxProfile = {
	strands: number,
	wMin: number,
	wMax: number,
	midTransp: number,
	texSpeed: number,
	mistRate: number,
	dropRate: number,
	particleScale: number,
	prongArcWidth: number,
	strand1Color: ColorSequence,
	strand2Color: ColorSequence,
	dropletColor: ColorSequence,
	inlayColor: Color3,
}

-- 5-tier balanced bioluminescent emerald-aqua progression (sleek & luminous, never blocks the obsidian-gold rod!)
local LEVEL_PROFILES: { [number]: LevelVfxProfile } = {
	[1] = {
		strands = 1,
		wMin = 0.14,
		wMax = 0.21,
		midTransp = 0.36,
		texSpeed = 1.65,
		mistRate = 4,
		dropRate = 5,
		particleScale = 0.80,
		prongArcWidth = 0,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(12, 118, 118)),
			ColorSequenceKeypoint.new(0.52, Color3.fromRGB(48, 236, 208)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 255, 246)),
		}),
		strand2Color = ColorSequence.new(Color3.fromRGB(34, 208, 178), Color3.fromRGB(196, 255, 246)),
		dropletColor = ColorSequence.new(Color3.fromRGB(204, 255, 248), Color3.fromRGB(46, 228, 204)),
		inlayColor = Color3.fromRGB(44, 232, 206),
	},
	[2] = {
		strands = 2,
		wMin = 0.16,
		wMax = 0.24,
		midTransp = 0.30,
		texSpeed = 1.95,
		mistRate = 6,
		dropRate = 7,
		particleScale = 0.88,
		prongArcWidth = 0,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(14, 134, 128)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(52, 246, 218)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 255, 250)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 184, 146)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(92, 252, 228)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(218, 255, 248)),
		}),
		dropletColor = ColorSequence.new(Color3.fromRGB(224, 255, 250), Color3.fromRGB(48, 242, 212)),
		inlayColor = Color3.fromRGB(54, 242, 216),
	},
	[3] = {
		strands = 2,
		wMin = 0.18,
		wMax = 0.27,
		midTransp = 0.26,
		texSpeed = 2.20,
		mistRate = 8,
		dropRate = 9,
		particleScale = 0.96,
		prongArcWidth = 0.085,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 142, 136)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(54, 248, 222)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(234, 255, 252)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 206, 158)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(162, 255, 242)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(250, 218, 114)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(234, 255, 252)),
			ColorSequenceKeypoint.new(0.60, Color3.fromRGB(54, 246, 218)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(248, 216, 108)),
		}),
		inlayColor = Color3.fromRGB(74, 248, 224),
	},
	[4] = {
		strands = 2,
		wMin = 0.20,
		wMax = 0.30,
		midTransp = 0.22,
		texSpeed = 2.45,
		mistRate = 9,
		dropRate = 11,
		particleScale = 1.04,
		prongArcWidth = 0.105,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 128, 148)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(48, 250, 224)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(248, 214, 96)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 255, 252)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 248, 218)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(240, 255, 252)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 202, 72)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 255, 252)),
			ColorSequenceKeypoint.new(0.52, Color3.fromRGB(52, 248, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(248, 212, 82)),
		}),
		inlayColor = Color3.fromRGB(108, 252, 232),
	},
	[5] = {
		strands = 2,
		wMin = 0.22,
		wMax = 0.33,
		midTransp = 0.18,
		texSpeed = 2.75,
		mistRate = 11,
		dropRate = 12,
		particleScale = 1.12,
		prongArcWidth = 0.125,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 118, 152)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(46, 252, 224)),
			ColorSequenceKeypoint.new(0.68, Color3.fromRGB(244, 255, 252)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 72)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 216, 78)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(198, 255, 246)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(42, 244, 206)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 134, 128)),
		}),
		dropletColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 255, 254)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(54, 252, 222)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(255, 216, 78)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(32, 186, 168)),
		}),
		inlayColor = Color3.fromRGB(154, 255, 242),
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

local function weldParts(a: BasePart, b: BasePart, anchored: boolean)
	if not anchored then
		local w = Instance.new("WeldConstraint")
		w.Part0 = a
		w.Part1 = b
		w.Parent = b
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

-- Procedural obsidian-aqua fallback for headless unit tests when ReplicatedStorage.Assets isn't mounted
local function buildProceduralFallback(
	root: BasePart,
	parent: Instance,
	segRoots: { [number]: BasePart },
	anchored: boolean,
	prof: LevelVfxProfile
)
	local specs = {
		{ name = "Handle", seg = 0, z = -0.55, sz = Vector3.new(0.38, 0.30, 2.30), col = Color3.fromRGB(16, 22, 28), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_1", seg = 0, z = -2.25, sz = Vector3.new(0.18, 0.18, 1.05), col = Color3.fromRGB(14, 52, 46), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_2", seg = 1, z = -3.26, sz = Vector3.new(0.17, 0.17, 0.90), col = Color3.fromRGB(16, 68, 58), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_3", seg = 2, z = -4.06, sz = Vector3.new(0.16, 0.16, 0.78), col = Color3.fromRGB(18, 84, 72), mat = Enum.Material.SmoothPlastic },
		{ name = "RodSegment_4", seg = 3, z = -4.78, sz = Vector3.new(0.15, 0.15, 0.68), col = Color3.fromRGB(20, 98, 84), mat = Enum.Material.SmoothPlastic },
		{ name = "Aqua_Obsidian", seg = 3, z = -5.92, sz = Vector3.new(1.16, 0.28, 1.56), col = Color3.fromRGB(18, 22, 26), mat = Enum.Material.SmoothPlastic },
		{ name = "Aqua_Gold", seg = 3, z = -5.44, sz = Vector3.new(0.92, 0.30, 0.80), col = Color3.fromRGB(228, 174, 56), mat = Enum.Material.Metal },
		{ name = "Cut_Crystals", seg = 3, z = -5.66, sz = Vector3.new(0.54, 0.44, 1.02), col = prof.inlayColor, mat = Enum.Material.Neon },
	}
	for _, s in ipairs(specs) do
		local p = makeCleanPart(s.name, s.sz, s.col, s.mat, anchored)
		p.CFrame = root.CFrame * CFrame.new(0, 0, s.z)
		p.Parent = parent
		weldParts(segRoots[s.seg] or root, p, anchored)
	end
end

-- Picks which flex segment owns a given local Z so helical water ribbons curve smoothly WITH the bending rod!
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
	local ribbonIntensity = if isHolster then 0.62 elseif anchored then 0.85 else 1.0

	-- 1. Live Flexing Helical Aqua Current Ribbons (parented per flex segment so ribbons bend with the rod!)
	local spiralContainer = Instance.new("Folder")
	spiralContainer.Name = "AquaLiveSpiralVfx"
	spiralContainer:SetAttribute("RodLevel", rodLevel)
	spiralContainer:SetAttribute("StrandCount", prof.strands)
	spiralContainer:SetAttribute("IsAnchored", anchored)
	spiralContainer:SetAttribute("IsHolster", isHolster)
	spiralContainer.Parent = root

	local numNodes = 7
	local zStart = -1.05
	local zEnd = -5.45
	local baseRadius = 0.44
	local taggedParts: { [BasePart]: boolean } = {}

	for strand = 1, prof.strands do
		local phaseOffset = (strand - 1) * math.pi
		local nodes: { Attachment } = {}
		for i = 0, numNodes - 1 do
			local alpha = i / (numNodes - 1)
			local zPos = zStart + (zEnd - zStart) * alpha
			-- Sleek taper near fore-grip, graceful tidal flare toward obsidian crescent collar
			local radius = baseRadius * (0.74 + 0.42 * math.sin(alpha * math.pi * 0.86))
			local angle = phaseOffset + alpha * (math.pi * 3.2)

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
			beam.Name = string.format("AquaWaterRibbon_%d_%d", strand, i)
			beam.Attachment0 = nodes[i]
			beam.Attachment1 = nodes[i + 1]
			beam.Texture = tex.WaterRibbonBeam
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 2.0
			beam.TextureSpeed = if strand == 1 then prof.texSpeed else (prof.texSpeed * 0.86)
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 10
			beam.CurveSize0 = 0.22
			beam.CurveSize1 = -0.22
			beam.Width0 = w0
			beam.Width1 = w1
			beam.Color = if strand == 1 then prof.strand1Color else prof.strand2Color
			local edgeFade0 = if i == 1 then 0.92 else math.min(0.88, prof.midTransp + 0.08)
			local edgeFade1 = if i == (#nodes - 1) then 0.88 else math.min(0.88, prof.midTransp + 0.08)
			local midTransp = prof.midTransp
			if isHolster then
				midTransp = math.min(0.56, midTransp + 0.20)
			end
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, edgeFade0),
				NumberSequenceKeypoint.new(0.5, midTransp),
				NumberSequenceKeypoint.new(1, edgeFade1),
			})
			beam.Parent = spiralContainer
		end
	end

	-- Tag every flex host part for live client-side corkscrew water animation (PerfTier-scaled!)
	if not anchored then
		for hostPart in pairs(taggedParts) do
			hostPart:SetAttribute("PoseidonRodLevel", rodLevel)
			hostPart:SetAttribute("SpiralRodId", "AquaRod")
			CollectionService:AddTag(hostPart, "PoseidonSpiralVfx")
		end
	end

	-- 2. Feathered Aqua Mist & Bioluminescent Droplet Motes along mid-shaft & crescent head
	local midHost = segRoots[2] or root
	local shaftAnchor = Instance.new("Attachment")
	shaftAnchor.Name = "AquaShaftVfxAnchor"
	shaftAnchor.Position = Vector3.new(0, 0, -0.35)
	shaftAnchor.Parent = midHost

	local pScale = prof.particleScale
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "AquaMistWisps"
	mist.Texture = tex.SeafoamPuff
	mist.Color = prof.strand1Color
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06 * pScale),
		NumberSequenceKeypoint.new(0.32, 0.22 * pScale),
		NumberSequenceKeypoint.new(0.80, 0.14 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.88),
		NumberSequenceKeypoint.new(0.28, 0.46),
		NumberSequenceKeypoint.new(0.76, 0.76),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.Lifetime = NumberRange.new(0.50, 0.95)
	mist.Rate = if isHolster then 2 elseif anchored then math.max(3, math.floor(prof.mistRate * 0.55)) else prof.mistRate
	mist.Speed = NumberRange.new(0.45, 1.35)
	mist.Drag = 3.4
	mist.RotSpeed = NumberRange.new(-90, 90)
	mist.Rotation = NumberRange.new(0, 360)
	mist.Acceleration = Vector3.new(0, 1.3, 0)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.LightEmission = 0.88
	mist.LightInfluence = 0
	mist.Parent = shaftAnchor

	local droplets = Instance.new("ParticleEmitter")
	droplets.Name = "AquaCrystalDroplets"
	droplets.Texture = tex.BubbleRing
	droplets.Color = prof.dropletColor
	droplets.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05 * pScale),
		NumberSequenceKeypoint.new(0.28, 0.16 * pScale),
		NumberSequenceKeypoint.new(0.76, 0.10 * pScale),
		NumberSequenceKeypoint.new(1, 0),
	})
	droplets.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.46),
		NumberSequenceKeypoint.new(0.22, 0.10),
		NumberSequenceKeypoint.new(0.76, 0.50),
		NumberSequenceKeypoint.new(1, 1),
	})
	droplets.Lifetime = NumberRange.new(0.48, 0.92)
	droplets.Rate = if isHolster then 3 elseif anchored then math.max(3, math.floor(prof.dropRate * 0.55)) else prof.dropRate
	droplets.Speed = NumberRange.new(0.65, 1.85)
	droplets.Drag = 3.2
	droplets.Acceleration = Vector3.new(0, 1.9, 0)
	droplets.SpreadAngle = Vector2.new(180, 180)
	droplets.LightEmission = 1
	droplets.LightInfluence = 0
	droplets.Parent = tipPart

	-- Soft feathered bioluminescent radial bokeh shimmer at Lv.4+ (clean halo, zero chunky balls)
	if rodLevel >= 4 and not isHolster then
		local bokeh = Instance.new("ParticleEmitter")
		bokeh.Name = "AquaBiolumBokeh"
		bokeh.Texture = tex.SoftBokeh
		bokeh.Color = prof.dropletColor
		bokeh.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08 * pScale),
			NumberSequenceKeypoint.new(0.30, 0.28 * pScale),
			NumberSequenceKeypoint.new(1, 0),
		})
		bokeh.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.58),
			NumberSequenceKeypoint.new(0.26, 0.18),
			NumberSequenceKeypoint.new(0.74, 0.58),
			NumberSequenceKeypoint.new(1, 1),
		})
		bokeh.Lifetime = NumberRange.new(0.55, 0.95)
		bokeh.Rate = if anchored then 4 else (if rodLevel >= 5 then 10 else 7)
		bokeh.Speed = NumberRange.new(0.35, 1.15)
		bokeh.Drag = 2.8
		bokeh.Acceleration = Vector3.new(0, 1.5, 0)
		bokeh.SpreadAngle = Vector2.new(180, 180)
		bokeh.LightEmission = 1
		bokeh.LightInfluence = 0
		bokeh.Parent = tipPart
	end

	-- 3. Lv.3+ Obsidian Crescent Prong Aqua-Energy Arcs (locked directly to RodFlexPivot_3 so arcs flex with head!)
	local finialHost = segRoots[3] or root
	local finialPivotZ = segPivotZs[3] or 0
	if not anchored and not isHolster and prof.prongArcWidth > 0 then
		local prongZ = -5.88 - finialPivotZ
		local prongX = 0.54
		local apexZ = -6.58 - finialPivotZ

		local apexAtt = Instance.new("Attachment")
		apexAtt.Name = "AquaCrescentApexAtt"
		apexAtt.Position = Vector3.new(0, 0.02, apexZ)
		apexAtt.Parent = finialHost

		for idx, side in ipairs({ -1, 1 }) do
			local pAtt = Instance.new("Attachment")
			pAtt.Name = if side < 0 then "AquaProngLAtt" else "AquaProngRAtt"
			pAtt.Position = Vector3.new(side * prongX, 0.02, prongZ)
			pAtt.Parent = finialHost

			local arc = Instance.new("Beam")
			arc.Name = "AquaProngArc_" .. tostring(idx)
			arc.Attachment0 = pAtt
			arc.Attachment1 = apexAtt
			arc.Texture = tex.EnergyCoreBeam
			arc.TextureMode = Enum.TextureMode.Stretch
			arc.TextureSpeed = 3.2 + (rodLevel - 3) * 0.45
			arc.Color = if rodLevel >= 5
				then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 72)),
					ColorSequenceKeypoint.new(0.45, Color3.fromRGB(238, 255, 252)),
					ColorSequenceKeypoint.new(0.76, Color3.fromRGB(48, 250, 222)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 222, 104)),
				})
				else ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(46, 246, 216)),
					ColorSequenceKeypoint.new(0.55, Color3.fromRGB(232, 255, 252)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 212, 92)),
				})
			arc.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.88),
				NumberSequenceKeypoint.new(0.28, 0.20),
				NumberSequenceKeypoint.new(0.55, 0.08),
				NumberSequenceKeypoint.new(0.82, 0.24),
				NumberSequenceKeypoint.new(1, 0.88),
			})
			arc.Width0 = prof.prongArcWidth
			arc.Width1 = prof.prongArcWidth * 0.70
			arc.Segments = 10
			arc.CurveSize0 = 0.22 * (-side)
			arc.CurveSize1 = -0.16 * (-side)
			arc.LightEmission = 1
			arc.LightInfluence = 0
			arc.FaceCamera = true
			arc:SetAttribute("BaseSign", -side)
			arc:SetAttribute("RodLevel", rodLevel)
			arc.Parent = spiralContainer
			CollectionService:AddTag(arc, "PoseidonProngArc")
		end
	end

	-- 4. Feathered 4-Point Aqua Star Glint at Lv.3+ tip (zero circle blobs!)
	if rodLevel >= 3 and not isHolster then
		local flareStuds = 1.45 + (rodLevel - 3) * 0.24
		local flareGui = Instance.new("BillboardGui")
		flareGui.Name = "RodStarFlare"
		flareGui.Adornee = tipPart
		flareGui.Size = UDim2.fromScale(flareStuds, flareStuds)
		flareGui.LightInfluence = 0
		flareGui.MaxDistance = 85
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
				NumberSequenceKeypoint.new(0.24, 0.45),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.76, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = bar
		end

		makeSpike("AuraH", 0.92, 0.10, 0, Color3.fromRGB(48, 246, 220), 0.24, 1, 0)
		makeSpike("AuraV", 0.10, 0.92, 0, Color3.fromRGB(246, 212, 92), 0.26, 1, 90)
		if rodLevel >= 4 then
			makeSpike("DiagA", 0.54, 0.06, 45, Color3.fromRGB(168, 255, 244), 0.34, 2, 0)
			makeSpike("DiagB", 0.54, 0.06, -45, Color3.fromRGB(48, 246, 220), 0.34, 2, 0)
		end
		makeSpike("CoreH", 0.74, 0.042, 0, Color3.fromRGB(244, 255, 254), 0.0, 3, 0)
		makeSpike("CoreV", 0.042, 0.74, 0, Color3.fromRGB(244, 255, 254), 0.0, 3, 90)
		CollectionService:AddTag(flareGui, "RodStarFlare")
	end

	-- 5. Cast Whip Swing Trail (locked to flexing upper finial so cast arcs feel super fluid!)
	if not anchored and not isHolster then
		local trailA = Instance.new("Attachment")
		trailA.Name = "AquaTrailA"
		trailA.Position = Vector3.new(0, 0, -4.65 - finialPivotZ)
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
			NumberSequenceKeypoint.new(0, math.clamp(0.40 - (rodLevel - 1) * 0.05, 0.20, 0.40)),
			NumberSequenceKeypoint.new(0.55, 0.68),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Lifetime = 0.26
		trail.MinLength = 0.14
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Enabled = false -- Flashed during cast whip release by EffectsController.flashRodThrowTrail!
		trail.Parent = finialHost
	end
end

-- Main assembly entry point called by RodModelBuilder for Tool, ShowcaseModel, and BackHolsterModel!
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

	local pivotZs = { -2.84, -3.70, -4.43 }
	local tipLocalZ = -6.73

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
				weldParts(segRoots[segIdx] or root, meshClone, anchored)
			end
		end
	else
		buildProceduralFallback(root, parent, segRoots, anchored, prof)
	end

	-- Invisible Tip anchor mounted to RodFlexPivot_3 so fishing line & VFX move seamlessly with the bending rod tip!
	local tipPart = makeCleanPart("Tip", Vector3.new(0.18, 0.18, 0.18), prof.inlayColor, Enum.Material.Neon, anchored)
	tipPart.Transparency = 1
	tipPart.CFrame = root.CFrame * CFrame.new(0, 0.02, tipLocalZ)
	tipPart.Parent = parent
	weldParts(segRoots[3] or root, tipPart, anchored)

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTip"
	tipAtt.Position = Vector3.new(0, 0, -0.08)
	tipAtt.Parent = tipPart

	attachLiveAquaVfx(root, segRoots, segPivotZs, pivotZs, tipPart, tipLocalZ, rodLevel, anchored, isHolster == true)
	return tipPart
end

return AquaRod
