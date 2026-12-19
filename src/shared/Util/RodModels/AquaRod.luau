--!strict

-- Aqua Tide Rod (4-Joint Articulated Slim12 PBR Rod + Reference-Matched Deep-Spring Vortex & Jagged Lightning VFX)
-- Built specifically to match Reference Artwork #1 (zero generic standard-rod straight ribbons):
--   1. Wide Braided Double-Helix Stick Ribbons: Electric Cyan (VfxTier 1) + Bioluminescent Mint-Lime (VfxTier 2)
--      + orbiting aqua star dust along RodSegment_1..4
--   2. True 3D Perpendicular Collar Water-Vortex Portal (VelocityPerpendicular along -Z, tilting with RodFlex_4!):
--      Stacked SwirlVortexRing (VfxTier 1) + counter-spinning SwirlWhirlpool (VfxTier 2) + Aqua Mist Rim (VfxTier 3)
--   3. 4 Razor-Sharp 3D Jagged Cyan-White Lightning Bolts wrapping BOTH obsidian crescent horns into the tip core
--      (piecewise zig-zag Attachment chains animated at 20 Hz via RodJaggedLightning!)
--   4. Blazing White-Hot Cyan Tip Starburst + Perpendicular Tip Ring + Forward Cyan Energy Jet & Spray Streaks (Lv.4-5)
--   5. Shadowless Day/Night/Bite-reactive Bioluminescent PointLights (RodDynamicLight) + 4-Tier Potato Budgeting

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AquaRod = {}

AquaRod.Id = "AquaRod"
AquaRod.GripPitchDeg = 22
AquaRod.HolsterScale = 0.70

AquaRod.VFX_TEXTURES = {
	WaterRibbonBeam = "rbxassetid://12402893521",    -- VFX Studio wavy dual-strand water ribbon
	EnergyCoreBeam = "rbxassetid://74970414136395",  -- VFX Studio razor-bright electric energy bolt
	SeafoamPuff = "rbxassetid://131917326401050",    -- VFX Studio stylized aqua mist puff
	BubbleRing = "rbxassetid://86803327592449",      -- VFX Studio crisp bubble droplet
	WaterDroplet = "rbxassetid://79998832137235",    -- VFX Studio high-speed energy/water spray flecks
	DiamondSparkle = "rbxasset://textures/particles/sparkles_main.dds", -- Built-in crisp 4-point star sparkle
	SwirlVortexRing = "rbxassetid://12386390257",    -- VFX Studio glowing radial vortex ring
	SwirlWhirlpool = "rbxassetid://14186707980",     -- VFX Studio stylized water whirlpool ring
	SwirlSeafoamCloud = "rbxassetid://12402864591",  -- VFX Studio swirling seafoam portal rim
}

AquaRod.Theme = {
	id = "AquaRod",
	archetype = "PierSpinning",
	guidesOnTop = true,
	buttColor = Color3.fromRGB(224, 168, 52),
	buttMat = Enum.Material.Metal,
	gripColorA = Color3.fromRGB(16, 22, 28),
	gripColorB = Color3.fromRGB(18, 48, 52),
	wrapColor = Color3.fromRGB(44, 246, 255),
	wrapAccent = Color3.fromRGB(178, 255, 168),
	seatColor = Color3.fromRGB(228, 174, 56),
	seatMat = Enum.Material.Metal,
	reelBody = Color3.fromRGB(18, 28, 36),
	reelMetal = Color3.fromRGB(228, 174, 56),
	reelLine = Color3.fromRGB(54, 248, 255),
	reelLineNeon = true,
	blankLowerA = Color3.fromRGB(14, 20, 24),
	blankLowerB = Color3.fromRGB(16, 78, 62),
	blankUpperA = Color3.fromRGB(22, 134, 118),
	blankUpperB = Color3.fromRGB(54, 244, 218),
	ferruleColor = Color3.fromRGB(226, 168, 48),
	ferruleMat = Enum.Material.Metal,
	guideFrame = Color3.fromRGB(226, 168, 48),
	guideBind = Color3.fromRGB(48, 246, 255),
	tipColor = Color3.fromRGB(128, 254, 255),
	glowColor = Color3.fromRGB(48, 248, 255),
	sparkleColorA = Color3.fromRGB(54, 248, 255),
	sparkleColorB = Color3.fromRGB(186, 255, 172),
	baseSparkles = 16,
	trailColorA = Color3.fromRGB(46, 248, 255),
	trailColorB = Color3.fromRGB(186, 255, 224),
	tipLightRange = 16,
	outlineColor = Color3.fromRGB(8, 20, 24),
}

AquaRod.EnergyPalette = {
	core = Color3.fromRGB(244, 255, 255),
	mid = Color3.fromRGB(44, 248, 255),
	midB = Color3.fromRGB(162, 255, 178),
	outer = Color3.fromRGB(10, 108, 138),
	accent = Color3.fromRGB(238, 255, 172),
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
	wMin: number,
	wMax: number,
	midTransp: number,
	texSpeed: number,
	portalOuterSize: number,
	portalInnerSize: number,
	boltWidth: number,
	dustRate: number,
	sprayRate: number,
	lightRange: number,
	lightBright: number,
	strand1Color: ColorSequence, -- Electric Aqua-Cyan
	strand2Color: ColorSequence, -- Bioluminescent Mint-Lime
	lightningColor: ColorSequence,
	dustColor: ColorSequence,
	inlayColor: Color3,
}

local LEVEL_PROFILES: { [number]: LevelVfxProfile } = {
	[1] = {
		strands = 1,
		wMin = 0.34,
		wMax = 0.54,
		midTransp = 0.18,
		texSpeed = 2.2,
		portalOuterSize = 0,
		portalInnerSize = 0,
		boltWidth = 0,
		dustRate = 5,
		sprayRate = 0,
		lightRange = 13,
		lightBright = 1.50,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(18, 174, 224)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(48, 246, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(224, 255, 255)),
		}),
		strand2Color = ColorSequence.new(Color3.fromRGB(132, 255, 178), Color3.fromRGB(236, 255, 204)),
		lightningColor = ColorSequence.new(Color3.fromRGB(64, 248, 255), Color3.fromRGB(255, 255, 255)),
		dustColor = ColorSequence.new(Color3.fromRGB(230, 255, 255), Color3.fromRGB(56, 244, 255)),
		inlayColor = Color3.fromRGB(54, 244, 255),
	},
	[2] = {
		strands = 2,
		wMin = 0.40,
		wMax = 0.62,
		midTransp = 0.14,
		texSpeed = 2.55,
		portalOuterSize = 3.2,
		portalInnerSize = 0,
		boltWidth = 0,
		dustRate = 7,
		sprayRate = 0,
		lightRange = 15,
		lightBright = 1.75,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(18, 188, 244)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(52, 250, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 255, 255)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(118, 255, 176)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(218, 255, 196)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(148, 255, 232)),
		}),
		lightningColor = ColorSequence.new(Color3.fromRGB(68, 250, 255), Color3.fromRGB(255, 255, 255)),
		dustColor = ColorSequence.new(Color3.fromRGB(240, 255, 255), Color3.fromRGB(142, 255, 212)),
		inlayColor = Color3.fromRGB(74, 250, 255),
	},
	[3] = {
		strands = 2,
		wMin = 0.46,
		wMax = 0.70,
		midTransp = 0.10,
		texSpeed = 2.85,
		portalOuterSize = 3.7,
		portalInnerSize = 2.5,
		boltWidth = 0.14,
		dustRate = 10,
		sprayRate = 6,
		lightRange = 17,
		lightBright = 2.0,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 196, 255)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(58, 252, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 255, 255)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(132, 255, 168)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(234, 255, 188)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 255, 236)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(54, 246, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(128, 252, 255)),
		}),
		dustColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 255)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(64, 250, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(186, 255, 182)),
		}),
		inlayColor = Color3.fromRGB(102, 254, 255),
	},
	[4] = {
		strands = 2,
		wMin = 0.52,
		wMax = 0.78,
		midTransp = 0.06,
		texSpeed = 3.15,
		portalOuterSize = 4.1,
		portalInnerSize = 2.9,
		boltWidth = 0.16,
		dustRate = 12,
		sprayRate = 12,
		lightRange = 19,
		lightBright = 2.25,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 204, 255)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(68, 254, 255)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(246, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(142, 255, 248)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(146, 255, 158)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(244, 255, 186)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 255, 238)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(62, 248, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(156, 254, 255)),
		}),
		dustColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 255, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(62, 252, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(204, 255, 178)),
		}),
		inlayColor = Color3.fromRGB(136, 255, 255),
	},
	[5] = {
		strands = 2,
		wMin = 0.58,
		wMax = 0.88,
		midTransp = 0.03,
		texSpeed = 3.45,
		portalOuterSize = 4.5,
		portalInnerSize = 3.2,
		boltWidth = 0.18,
		dustRate = 15,
		sprayRate = 16,
		lightRange = 21,
		lightBright = 2.50,
		strand1Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 210, 255)),
			ColorSequenceKeypoint.new(0.36, Color3.fromRGB(78, 255, 255)),
			ColorSequenceKeypoint.new(0.72, Color3.fromRGB(252, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(136, 255, 252)),
		}),
		strand2Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(156, 255, 154)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(248, 255, 184)),
			ColorSequenceKeypoint.new(0.82, Color3.fromRGB(178, 255, 232)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(122, 252, 218)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(72, 250, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(164, 255, 255)),
		}),
		dustColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(68, 254, 255)),
			ColorSequenceKeypoint.new(0.82, Color3.fromRGB(214, 255, 174)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(96, 248, 244)),
		}),
		inlayColor = Color3.fromRGB(168, 255, 255),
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

local function makeCleanPart(name: string, size: Vector3, color: Color3, material: Enum.Material, anchored: boolean): Part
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

local function createFlexChain(root: BasePart, parent: Instance, pivotZs: { number }, anchored: boolean): ({ [number]: BasePart }, { [number]: number })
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

-- Helper: builds a razor-sharp 3-segment piecewise 3D jagged lightning bolt between pA -> pB (jittered live by EffectsController!)
local function buildJaggedBolt(
	container: Instance,
	host: BasePart,
	namePrefix: string,
	pA: Vector3,
	pB: Vector3,
	arcOut: Vector3,
	boltWidth: number,
	col: ColorSequence,
	texId: string,
	tier: number
)
	local pts = {
		pA,
		pA:Lerp(pB, 0.34) + arcOut * 0.85,
		pA:Lerp(pB, 0.68) + arcOut * 0.95,
		pB,
	}
	local atts: { Attachment } = {}
	for i, pt in ipairs(pts) do
		local att = Instance.new("Attachment")
		att.Name = namePrefix .. "_Pt" .. tostring(i)
		att.Position = pt
		att.Parent = host
		if i == 2 or i == 3 then
			att:SetAttribute("BasePos", pt)
			att:SetAttribute("JitterAmp", 0.24)
			att:SetAttribute("BoltSeed", i * 1.7 + pA.Y * 3.1)
			CollectionService:AddTag(att, "RodJaggedLightning")
		end
		table.insert(atts, att)
	end
	for i = 1, #atts - 1 do
		local b = Instance.new("Beam")
		b.Name = namePrefix .. "_Seg" .. tostring(i)
		b.Attachment0 = atts[i]
		b.Attachment1 = atts[i + 1]
		b.Texture = texId
		b.TextureMode = Enum.TextureMode.Stretch
		b.TextureSpeed = 4.2
		b.Color = col
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.5, 0.0),
			NumberSequenceKeypoint.new(1, 0.14),
		})
		b.Width0 = boltWidth
		b.Width1 = boltWidth * 0.92
		b.Segments = 1 -- Crisp razor-sharp kinked lightning vertices (ultra-low triangle count!)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Parent = container
		tagManagedBeam(b, tier, 1, boltWidth, boltWidth * 0.92)
	end
end

local function buildProceduralFallback(root: BasePart, parent: Instance, segRoots: { [number]: BasePart }, anchored: boolean, prof: LevelVfxProfile)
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

local function attachReferenceAquaVfx(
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
	local ribbonIntensity = if isHolster then 0.52 elseif anchored then 0.85 else 1.0

	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "AquaLiveSpiralVfx"
	vfxFolder:SetAttribute("RodLevel", rodLevel)
	vfxFolder:SetAttribute("StrandCount", prof.strands)
	vfxFolder:SetAttribute("IsAnchored", anchored)
	vfxFolder:SetAttribute("IsHolster", isHolster)
	vfxFolder.Parent = root

	-- Exact analytic 3D helix tangent CFrame (Attachment.Axis == RightVector -> zero-kink silky Beam coils!)
	local function computeHelixNodeCFrame(angle: number, radius: number, localZ: number, dThetaPerZ: number, drPerZ: number): CFrame
		local cosA = math.cos(angle)
		local sinA = math.sin(angle)
		local pos = Vector3.new(cosA * radius, sinA * radius, localZ)
		local tx = -radius * dThetaPerZ * sinA + drPerZ * cosA
		local ty = radius * dThetaPerZ * cosA + drPerZ * sinA
		local tangent = Vector3.new(tx, ty, -1.0).Unit
		local radial = Vector3.new(cosA, sinA, 0)
		local up = tangent:Cross(radial)
		if up.Magnitude < 1e-4 then
			up = Vector3.new(0, 1, 0)
		else
			up = up.Unit
		end
		local zCol = tangent:Cross(up).Unit
		return CFrame.fromMatrix(pos, tangent, up, zCol)
	end

	-- 1. WIDE BRAIDED DOUBLE-HELIX WATER RIBBONS (Ref #1: Electric Cyan [T1] + White-Hot Core Filament [T2] + Mint-Lime [T2]!)
	local numNodes = 13
	local zStart = -1.10
	local zEnd = -8.10 -- Funnels cleanly into AquaCollarPortalAtt (z = -8.10)!
	local totalZSpan = math.abs(zEnd - zStart)
	local dzStep = totalZSpan / (numNodes - 1)
	local baseRadius = 0.70
	local turns = 4.0
	local dThetaPerZ = (math.pi * turns) / totalZSpan
	local dThetaStep = (math.pi * turns) / (numNodes - 1)
	local taggedParts: { [BasePart]: boolean } = {}

	for strand = 1, prof.strands do
		local phaseOffset = (strand - 1) * math.pi
		local nodes: { Attachment } = {}
		local radii: { number } = {}
		for i = 0, numNodes - 1 do
			local alpha = i / (numNodes - 1)
			local zPos = zStart + (zEnd - zStart) * alpha
			-- Wide graceful mid-shaft swell + trumpet Flare-Into-Portal funnel on final 2 nodes (alpha > 0.78)!
			local bodySwell = 0.62 + 0.42 * math.sin(alpha * math.pi * 0.88)
			local funnelFlare = if alpha > 0.78 then (0.28 * (((alpha - 0.78) / 0.22) ^ 1.5)) else 0
			local radius = baseRadius * (bodySwell + funnelFlare)
			local drBody = baseRadius * (0.42 * math.pi * 0.88 * math.cos(alpha * math.pi * 0.88)) / totalZSpan
			local drFlare = if alpha > 0.78 then (baseRadius * 0.28 * 1.5 * (((alpha - 0.78) / 0.22) ^ 0.5) / (0.22 * totalZSpan)) else 0
			local drPerZ = drBody + drFlare
			local angle = phaseOffset + alpha * (math.pi * turns)

			local segIdx = if anchored then 0 else resolveSegmentForZ(zPos, pivotZs)
			local hostPart = segRoots[segIdx] or root
			local localZ = zPos - (segPivotZs[segIdx] or 0)

			local att = Instance.new("Attachment")
			att.Name = string.format("SpiralNode_%d_%d", strand, i + 1)
			att.CFrame = computeHelixNodeCFrame(angle, radius, localZ, dThetaPerZ, drPerZ)
			att:SetAttribute("BaseAngle", angle)
			att:SetAttribute("Radius", radius)
			att:SetAttribute("ZPos", localZ)
			att:SetAttribute("DThetaPerZ", dThetaPerZ)
			att:SetAttribute("DrPerZ", drPerZ)
			att:SetAttribute("Strand", strand)
			att.Parent = hostPart
			taggedParts[hostPart] = true
			table.insert(nodes, att)
			table.insert(radii, radius)
		end

		local strandTier = if strand == 1 then 1 else 2
		for i = 1, #nodes - 1 do
			local segAlpha0 = (i - 1) / (#nodes - 1)
			local segAlpha1 = i / (#nodes - 1)
			local w0 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha0 * math.pi * 0.92)) * ribbonIntensity
			local w1 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha1 * math.pi * 0.92)) * ribbonIntensity

			-- Exact cubic-Bezier helix control length along oriented Attachment.Axis!
			local avgR = (radii[i] + radii[i + 1]) * 0.5
			local lCirc = (4 / 3) * avgR * math.tan(dThetaStep * 0.25)
			local ctrlLen = math.sqrt(lCirc * lCirc + (dzStep / 3) * (dzStep / 3))

			local midTransp = prof.midTransp
			if isHolster then
				midTransp = math.min(0.56, midTransp + 0.24)
			end
			-- Seamless continuous transparency on interior spans (ZERO node-pinching seams!); taper ONLY at ends!
			local transpSeq: NumberSequence
			if i == 1 then
				transpSeq = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.95),
					NumberSequenceKeypoint.new(0.45, midTransp),
					NumberSequenceKeypoint.new(1, midTransp),
				})
			elseif i == (#nodes - 1) then
				transpSeq = NumberSequence.new({
					NumberSequenceKeypoint.new(0, midTransp),
					NumberSequenceKeypoint.new(0.55, midTransp),
					NumberSequenceKeypoint.new(1, 0.94),
				})
			else
				transpSeq = NumberSequence.new(midTransp)
			end

			local beam = Instance.new("Beam")
			beam.Name = string.format("AquaBraidRibbon_%d_%d", strand, i)
			beam.Attachment0 = nodes[i]
			beam.Attachment1 = nodes[i + 1]
			beam.Texture = tex.WaterRibbonBeam
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 2.6
			beam.TextureSpeed = if strand == 1 then prof.texSpeed else (prof.texSpeed * 0.92)
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 10
			beam.CurveSize0 = ctrlLen
			beam.CurveSize1 = -ctrlLen
			beam.Width0 = w0
			beam.Width1 = w1
			beam.Color = if strand == 1 then prof.strand1Color else prof.strand2Color
			beam.Transparency = transpSeq
			beam.Parent = vfxFolder
			tagManagedBeam(beam, strandTier, 10, w0, w1)

			-- Glowing White-Cyan Inner Energy Core Filament riding Strand 1's exact attachments (VfxTier 2, 0 extra attachments!)
			if strand == 1 and not isHolster then
				local cw0 = w0 * 0.36
				local cw1 = w1 * 0.36
				local core = Instance.new("Beam")
				core.Name = string.format("AquaCoreFilament_%d", i)
				core.Attachment0 = nodes[i]
				core.Attachment1 = nodes[i + 1]
				core.Texture = tex.EnergyCoreBeam
				core.TextureMode = Enum.TextureMode.Wrap
				core.TextureLength = 2.2
				core.TextureSpeed = prof.texSpeed * 1.32
				core.LightEmission = 1
				core.LightInfluence = 0
				core.FaceCamera = true
				core.Segments = 8
				core.CurveSize0 = ctrlLen
				core.CurveSize1 = -ctrlLen
				core.Width0 = cw0
				core.Width1 = cw1
				core.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(142, 255, 248)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				})
				core.Transparency = if i == 1
					then NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.14), NumberSequenceKeypoint.new(1, 0.14) })
					elseif i == (#nodes - 1) then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(0.5, 0.14), NumberSequenceKeypoint.new(1, 1) })
					else NumberSequence.new(0.14)
				core.Parent = vfxFolder
				tagManagedBeam(core, 2, 8, cw0, cw1)
			end
		end
	end

	if not anchored then
		for hostPart in pairs(taggedParts) do
			hostPart:SetAttribute("PoseidonRodLevel", rodLevel)
			hostPart:SetAttribute("SpiralRodId", "AquaRod")
			CollectionService:AddTag(hostPart, "PoseidonSpiralVfx")
		end
	end

	-- Orbiting Aqua Star-Dust & Luminous Micro-Droplets tracing the braided helix (Segments 2 & 3, VfxTier 2)
	if not isHolster then
		for _, segIdx in ipairs({ 2, 3 }) do
			local host = segRoots[segIdx] or root
			local dustAtt = Instance.new("Attachment")
			dustAtt.Name = "AquaBraidDustAtt_" .. tostring(segIdx)
			dustAtt.Position = Vector3.new(0, 0, -0.55)
			dustAtt.Parent = host

			local dust = Instance.new("ParticleEmitter")
			dust.Name = "AquaBraidStarDust"
			dust.Texture = tex.DiamondSparkle
			dust.Color = prof.dustColor
			dust.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.04),
				NumberSequenceKeypoint.new(0.32, 0.22),
				NumberSequenceKeypoint.new(0.75, 0.12),
				NumberSequenceKeypoint.new(1, 0),
			})
			dust.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.25),
				NumberSequenceKeypoint.new(0.25, 0.0),
				NumberSequenceKeypoint.new(0.76, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			dust.Lifetime = NumberRange.new(0.45, 0.88)
			local rate = if anchored then math.max(3, math.floor(prof.dustRate * 0.45)) else prof.dustRate
			dust.Rate = rate
			dust.Speed = NumberRange.new(0.5, 1.5)
			dust.Drag = 3.0
			dust.RotSpeed = NumberRange.new(-140, 140)
			dust.Rotation = NumberRange.new(0, 360)
			dust.SpreadAngle = Vector2.new(180, 180)
			dust.LightEmission = 1
			dust.LightInfluence = 0
			dust.Parent = dustAtt
			tagManagedEmitter(dust, 2, rate)
			if not anchored then
				CollectionService:AddTag(dust, "RodCollarSpark")
			end
		end
	end

	-- 2. TRUE 3D PERPENDICULAR COLLAR WATER-VORTEX PORTAL RING (Ref #1: Dramatic tilted ellipse right behind obsidian crescent!)
	if prof.portalOuterSize > 0 and not isHolster then
		local portalAtt = Instance.new("Attachment")
		portalAtt.Name = "AquaCollarPortalAtt"
		portalAtt.Position = Vector3.new(0, 0, -8.10 - finialPivotZ)
		portalAtt.Parent = finialHost

		-- Ring A (VfxTier 1 — keeps signature 3D portal ring even on Medium & Potato Low!)
		local outerRing = Instance.new("ParticleEmitter")
		outerRing.Name = "AquaPortalOuterRing"
		outerRing.Texture = tex.SwirlVortexRing
		outerRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		outerRing.EmissionDirection = Enum.NormalId.Front -- -Z along rod shaft -> ring lies perpendicular to rod in true 3D!
		outerRing.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(238, 255, 255)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(52, 252, 255)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(142, 255, 212)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(28, 198, 232)),
		})
		local portalScale = if anchored then 0.55 else 1.0
		local szO = prof.portalOuterSize * portalScale
		outerRing.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, szO * 0.86),
			NumberSequenceKeypoint.new(0.45, szO),
			NumberSequenceKeypoint.new(1, szO * 1.08),
		})
		outerRing.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.22, 0.14),
			NumberSequenceKeypoint.new(0.75, 0.24),
			NumberSequenceKeypoint.new(1, 1),
		})
		outerRing.Lifetime = NumberRange.new(0.95, 1.05)
		local rA = if anchored then 1.8 else 2.8
		outerRing.Rate = rA
		outerRing.Speed = NumberRange.new(0.01, 0.01)
		outerRing.RotSpeed = NumberRange.new(150, 175)
		outerRing.Rotation = NumberRange.new(0, 360)
		outerRing.LockedToPart = true
		outerRing.LightEmission = 1
		outerRing.LightInfluence = 0
		outerRing.Parent = portalAtt
		tagManagedEmitter(outerRing, 1, rA)

		-- Ring B (VfxTier 2 — counter-spinning bright inner whirlpool ring!)
		if prof.portalInnerSize > 0 then
			local innerRing = Instance.new("ParticleEmitter")
			innerRing.Name = "AquaPortalInnerRing"
			innerRing.Texture = tex.SwirlWhirlpool
			innerRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			innerRing.EmissionDirection = Enum.NormalId.Front
			innerRing.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(168, 255, 248)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(64, 248, 255)),
			})
			local szI = prof.portalInnerSize * portalScale
			innerRing.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, szI * 0.88),
				NumberSequenceKeypoint.new(0.5, szI),
				NumberSequenceKeypoint.new(1, szI * 1.08),
			})
			innerRing.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.78),
				NumberSequenceKeypoint.new(0.25, 0.18),
				NumberSequenceKeypoint.new(0.75, 0.34),
				NumberSequenceKeypoint.new(1, 1),
			})
			innerRing.Lifetime = NumberRange.new(0.85, 0.95)
			local rB = if anchored then 1.6 else 2.6
			innerRing.Rate = rB
			innerRing.Speed = NumberRange.new(0.01, 0.01)
			innerRing.RotSpeed = NumberRange.new(-225, -190)
			innerRing.Rotation = NumberRange.new(0, 360)
			innerRing.LockedToPart = true
			innerRing.LightEmission = 1
			innerRing.LightInfluence = 0
			innerRing.Parent = portalAtt
			tagManagedEmitter(innerRing, 2, rB)
		end

		-- Ring C (VfxTier 3 — soft cyan portal mist bloom!)
		if rodLevel >= 4 then
			local rimMist = Instance.new("ParticleEmitter")
			rimMist.Name = "AquaPortalMistRim"
			rimMist.Texture = tex.SwirlSeafoamCloud
			rimMist.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			rimMist.EmissionDirection = Enum.NormalId.Front
			rimMist.Color = ColorSequence.new(Color3.fromRGB(78, 252, 255), Color3.fromRGB(142, 255, 218))
			rimMist.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, szO * 0.95),
				NumberSequenceKeypoint.new(1, szO * 1.18),
			})
			rimMist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.86),
				NumberSequenceKeypoint.new(0.35, 0.52),
				NumberSequenceKeypoint.new(1, 1),
			})
			rimMist.Lifetime = NumberRange.new(1.0, 1.15)
			local rC = if anchored then 1.0 else 1.8
			rimMist.Rate = rC
			rimMist.Speed = NumberRange.new(0.01, 0.01)
			rimMist.RotSpeed = NumberRange.new(85, 110)
			rimMist.Rotation = NumberRange.new(0, 360)
			rimMist.LockedToPart = true
			rimMist.LightEmission = 1
			rimMist.LightInfluence = 0
			rimMist.Parent = portalAtt
			tagManagedEmitter(rimMist, 3, rC)
		end
	end

	-- 3. 4 RAZOR-SHARP 3D JAGGED CYAN-WHITE LIGHTNING BOLTS WRAPPING THE OBSIDIAN CRESCENT HEAD (Ref #1, Lv.3+)
	if not anchored and not isHolster and prof.boltWidth > 0 then
		local collarZ = -8.35 - finialPivotZ
		local hornZ = -9.55 - finialPivotZ
		local apexZ = (tipLocalZ + 0.15) - finialPivotZ
		local hornY = 0.96

		-- Upper Crescent Horn Lightning (Collar -> Upper Horn -> TipCore, VfxTier 1)
		buildJaggedBolt(vfxFolder, finialHost, "AquaBoltUpA",
			Vector3.new(0, 0.48, collarZ), Vector3.new(0, hornY, hornZ), Vector3.new(0.14, 0.30, 0),
			prof.boltWidth, prof.lightningColor, tex.EnergyCoreBeam, 1)
		buildJaggedBolt(vfxFolder, finialHost, "AquaBoltUpB",
			Vector3.new(0, hornY, hornZ), Vector3.new(0, 0.06, apexZ), Vector3.new(-0.14, 0.24, -0.06),
			prof.boltWidth, prof.lightningColor, tex.EnergyCoreBeam, 1)

		-- Lower Crescent Horn Lightning (Collar -> Lower Horn -> TipCore, VfxTier 1/2)
		buildJaggedBolt(vfxFolder, finialHost, "AquaBoltDnA",
			Vector3.new(0, -0.48, collarZ), Vector3.new(0, -hornY, hornZ), Vector3.new(-0.14, -0.30, 0),
			prof.boltWidth, prof.lightningColor, tex.EnergyCoreBeam, 2)
		buildJaggedBolt(vfxFolder, finialHost, "AquaBoltDnB",
			Vector3.new(0, -hornY, hornZ), Vector3.new(0, -0.06, apexZ), Vector3.new(0.14, -0.24, -0.06),
			prof.boltWidth, prof.lightningColor, tex.EnergyCoreBeam, 2)
	end

	-- 4. BLAZING WHITE-HOT CYAN TIP STARBURST + CIRCULAR TIP HALO + FORWARD CYAN ENERGY JET (Ref #1!)
	if rodLevel >= 2 and not isHolster then
		local flareStuds = 2.40 + (rodLevel - 2) * 0.45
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
				NumberSequenceKeypoint.new(0.20, 0.30),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.80, 0.30),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = bar
		end

		makeSpike("AuraH", 0.96, 0.13, 0, Color3.fromRGB(54, 248, 255), 0.12, 1, 0)
		makeSpike("AuraV", 0.13, 0.96, 0, Color3.fromRGB(224, 255, 255), 0.12, 1, 90)
		makeSpike("DiagA", 0.68, 0.08, 45, Color3.fromRGB(168, 255, 255), 0.20, 2, 0)
		makeSpike("DiagB", 0.68, 0.08, -45, Color3.fromRGB(54, 248, 255), 0.20, 2, 0)
		makeSpike("CoreH", 0.82, 0.055, 0, Color3.fromRGB(255, 255, 255), 0.0, 3, 0)
		makeSpike("CoreV", 0.055, 0.82, 0, Color3.fromRGB(255, 255, 255), 0.0, 3, 90)
		CollectionService:AddTag(flareGui, "RodStarFlare")

		-- Glowing circular cyan halo ring right at the tip focal burst (Ref #1!)
		local tipRing = Instance.new("ParticleEmitter")
		tipRing.Name = "AquaTipHaloRing"
		tipRing.Texture = tex.SwirlVortexRing
		tipRing.Color = ColorSequence.new(Color3.fromRGB(240, 255, 255), Color3.fromRGB(48, 246, 255))
		tipRing.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.35),
			NumberSequenceKeypoint.new(0.5, 2.35),
			NumberSequenceKeypoint.new(1, 2.85),
		})
		tipRing.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.30, 0.26),
			NumberSequenceKeypoint.new(1, 1),
		})
		tipRing.Lifetime = NumberRange.new(0.75, 0.90)
		local trRate = if anchored then 1.2 else 2.2
		tipRing.Rate = trRate
		tipRing.Speed = NumberRange.new(0.02, 0.05)
		tipRing.RotSpeed = NumberRange.new(-140, -100)
		tipRing.Rotation = NumberRange.new(0, 360)
		tipRing.LockedToPart = true
		tipRing.LightEmission = 1
		tipRing.LightInfluence = 0
		tipRing.Parent = tipPart
		tagManagedEmitter(tipRing, 2, trRate)
	end

	-- Forward Cyan Energy Jet & Directional Spray Cone (Ref #1 — always live at Lv.4-5, surges 1.6x during bites!)
	if rodLevel >= 4 and not isHolster then
		local jetStart = Instance.new("Attachment")
		jetStart.Name = "AquaJetStartAtt"
		jetStart.Position = Vector3.new(0, 0, tipLocalZ - finialPivotZ)
		jetStart.Parent = finialHost

		local jetEnd = Instance.new("Attachment")
		jetEnd.Name = "AquaJetEndAtt"
		jetEnd.Position = Vector3.new(0, 0, (tipLocalZ - 2.65) - finialPivotZ)
		jetEnd.Parent = finialHost

		local jetBeam = Instance.new("Beam")
		jetBeam.Name = "AquaForwardEnergyJet"
		jetBeam.Attachment0 = jetStart
		jetBeam.Attachment1 = jetEnd
		jetBeam.Texture = tex.EnergyCoreBeam
		jetBeam.TextureMode = Enum.TextureMode.Wrap
		jetBeam.TextureLength = 2.0
		jetBeam.TextureSpeed = 4.5
		jetBeam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.40, Color3.fromRGB(72, 252, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 198, 248)),
		})
		jetBeam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.55, 0.22),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		local jw0 = if rodLevel >= 5 then 0.62 else 0.48
		local jw1 = if rodLevel >= 5 then 0.92 else 0.72
		jetBeam.Width0 = jw0
		jetBeam.Width1 = jw1
		jetBeam.Segments = 8
		jetBeam.CurveSize0 = 0.14
		jetBeam.CurveSize1 = -0.18
		jetBeam.LightEmission = 1
		jetBeam.LightInfluence = 0
		jetBeam.FaceCamera = true
		jetBeam:SetAttribute("PlumeStyle", "AquaJet")
		jetBeam:SetAttribute("BaseWidth0", jw0)
		jetBeam:SetAttribute("BaseWidth1", jw1)
		jetBeam.Parent = vfxFolder
		tagManagedBeam(jetBeam, 2, 8, jw0, jw1)
		if not anchored then
			CollectionService:AddTag(jetBeam, "RodTipPlume")
		end

		-- Directional stretched cyan energy streaks shooting forward off the tip (Ref #1!)
		local sprayEm = Instance.new("ParticleEmitter")
		sprayEm.Name = "AquaForwardEnergySpray"
		sprayEm.Texture = tex.WaterDroplet
		sprayEm.Orientation = Enum.ParticleOrientation.VelocityParallel
		sprayEm.EmissionDirection = Enum.NormalId.Front -- shoots forward along -Z!
		sprayEm.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(48, 246, 255))
		sprayEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(0.45, 0.18),
			NumberSequenceKeypoint.new(1, 0),
		})
		sprayEm.Squash = NumberSequence.new(1.35)
		sprayEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.70, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		sprayEm.Lifetime = NumberRange.new(0.22, 0.42)
		local spRate = if anchored then 6 else prof.sprayRate
		sprayEm.Rate = spRate
		sprayEm.Speed = NumberRange.new(8, 16)
		sprayEm.Drag = 4.2
		sprayEm.SpreadAngle = Vector2.new(26, 26)
		sprayEm.LightEmission = 1
		sprayEm.LightInfluence = 0
		sprayEm.Parent = tipPart
		tagManagedEmitter(sprayEm, 3, spRate)

		local mistJet = Instance.new("ParticleEmitter")
		mistJet.Name = "AquaForwardMistCone"
		mistJet.Texture = tex.SeafoamPuff
		mistJet.EmissionDirection = Enum.NormalId.Front
		mistJet.Color = ColorSequence.new(Color3.fromRGB(236, 255, 255), Color3.fromRGB(48, 242, 255))
		mistJet.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.32),
			NumberSequenceKeypoint.new(0.55, 0.85),
			NumberSequenceKeypoint.new(1, 0.20),
		})
		mistJet.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.65, 0.65),
			NumberSequenceKeypoint.new(1, 1),
		})
		mistJet.Lifetime = NumberRange.new(0.26, 0.48)
		local mjRate = if anchored then 4 else 10
		mistJet.Rate = mjRate
		mistJet.Speed = NumberRange.new(5, 11)
		mistJet.Drag = 4.5
		mistJet.RotSpeed = NumberRange.new(-160, 160)
		mistJet.Rotation = NumberRange.new(0, 360)
		mistJet.SpreadAngle = Vector2.new(22, 22)
		mistJet.LightEmission = 1
		mistJet.LightInfluence = 0
		mistJet.Parent = tipPart
		tagManagedEmitter(mistJet, 3, mjRate)
	end

	-- 5. Shadowless Day/Night/Bite-Reactive Bioluminescent PointLights (RodDynamicLight)
	if not isHolster then
		local headLight = Instance.new("PointLight")
		headLight.Name = "AquaCrescentLight"
		headLight.Color = Color3.fromRGB(46, 248, 255)
		headLight.Range = prof.lightRange
		headLight.Brightness = if anchored then (prof.lightBright * 0.72) else prof.lightBright
		headLight.Shadows = false
		headLight:SetAttribute("VfxTier", 1)
		headLight:SetAttribute("RodId", "AquaRod")
		headLight:SetAttribute("BaseRange", prof.lightRange)
		headLight:SetAttribute("BaseBrightness", headLight.Brightness)
		headLight:SetAttribute("BaseColor", Color3.fromRGB(46, 248, 255))
		headLight:SetAttribute("BiteColor", Color3.fromRGB(186, 255, 224))
		headLight.Parent = tipPart
		if not anchored then
			CollectionService:AddTag(headLight, "RodDynamicLight")
		end

		if rodLevel >= 4 and not anchored then
			local gripLight = Instance.new("PointLight")
			gripLight.Name = "AquaGripPearlLight"
			gripLight.Color = Color3.fromRGB(148, 255, 212)
			gripLight.Range = 9
			gripLight.Brightness = 1.18
			gripLight.Shadows = false
			gripLight:SetAttribute("VfxTier", 3)
			gripLight:SetAttribute("RodId", "AquaRod")
			gripLight:SetAttribute("BaseRange", 9)
			gripLight:SetAttribute("BaseBrightness", 1.18)
			gripLight:SetAttribute("BaseColor", Color3.fromRGB(148, 255, 212))
			gripLight:SetAttribute("BiteColor", Color3.fromRGB(238, 255, 178))
			gripLight.Parent = segRoots[1] or root
			CollectionService:AddTag(gripLight, "RodDynamicLight")
		end
	end

	-- 6. Silky Cast Whip Swing Trail (flashed on throw release by EffectsController!)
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
			NumberSequenceKeypoint.new(0, math.clamp(0.24 - (rodLevel - 1) * 0.04, 0.10, 0.24)),
			NumberSequenceKeypoint.new(0.55, 0.56),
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

	attachReferenceAquaVfx(root, segRoots, segPivotZs, pivotZs, tipPart, tipLocalZ, rodLevel, anchored, isHolster == true)
	return tipPart
end

return AquaRod
