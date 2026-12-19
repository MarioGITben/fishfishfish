--!strict

-- Poseidon's Trident Rod (4-Joint Articulated Slim12 PBR Rod + Reference-Matched Double-Portal Maelstrom & Torrent VFX)
-- Built specifically to match Reference Artwork #2 (zero generic standard-rod straight ribbons):
--   1. Wide Braided Double-Helix Stick Ribbons: Deep Ocean Cerulean-Cyan (VfxTier 1) + Radiant Atlantean Gold & White (VfxTier 2)
--      + floating translucent Bubbles (BubbleRing) & twinkling Gold/White 4-Point Stars along RodSegment_1..4
--   2. ICONIC DOUBLE STAGGERED 3D PERPENDICULAR WATER MAELSTROM PORTALS (VelocityPerpendicular along -Z, flexing with RodFlex_4!):
--      • Rear Neck Portal (z = -6.70, glowing Cyan-White SwirlVortexRing)
--      • Giant Crown Maelstrom Portal (z = -8.45, massive 5.2-stud swirling Ocean-Foam SwirlWhirlpool + counter-ring + bubbles!)
--   3. 3 Fierce 3D Jagged Icy-White & Cyan Sea-Lightning Bolts snapping from Upper Prong, Lower Prong & Center Crystal -> Spearhead Core
--   4. Blazing White-Cyan Spearhead Starburst + Surging Dual-Stream Ocean Water Torrent Plume extending forward off the tip (Lv.4-5)
--   5. Shadowless Day/Night/Bite-reactive Cyan->Gold PointLights (RodDynamicLight) + 4-Tier Potato Budgeting

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PoseidonRod = {}

PoseidonRod.Id = "PoseidonRod"
PoseidonRod.GripPitchDeg = 24
PoseidonRod.HolsterScale = 0.68

PoseidonRod.VFX_TEXTURES = {
	WaterRibbonBeam = "rbxassetid://12402893521",    -- VFX Studio wavy flowing ocean ribbon
	EnergyCoreBeam = "rbxassetid://74970414136395",  -- VFX Studio razor-sharp sea-lightning core
	WaterSlash = "rbxassetid://13189665112",         -- VFX Studio curved wave slash curl
	SeafoamPuff = "rbxassetid://131917326401050",    -- VFX Studio billowing ocean foam mist
	BubbleRing = "rbxassetid://86803327592449",      -- VFX Studio crisp translucent water bubbles
	WaterDroplet = "rbxassetid://79998832137235",    -- VFX Studio fine ocean spray droplets
	DiamondSparkle = "rbxasset://textures/particles/sparkles_main.dds", -- Built-in crisp 4-point gold/white stars
	SwirlVortexRing = "rbxassetid://12386390257",    -- VFX Studio glowing radial portal ring
	SwirlSeafoamCloud = "rbxassetid://12402864591",  -- VFX Studio swirling ocean seafoam rim
	SwirlWhirlpool = "rbxassetid://14186707980",     -- VFX Studio dramatic whirlpool portal ring
	SwirlMaelstrom = "rbxassetid://243432382",       -- VFX Studio dark-core abyssal maelstrom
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
	wMin: number,
	wMax: number,
	goldWidth: number,
	midTransp: number,
	texSpeed: number,
	rearPortalSize: number,
	crownPortalSize: number,
	boltWidth: number,
	bubbleRate: number,
	starRate: number,
	sprayRate: number,
	lightRange: number,
	lightBright: number,
	oceanColor: ColorSequence,
	goldColor: ColorSequence,
	lightningColor: ColorSequence,
	starColor: ColorSequence,
	inlayColor: Color3,
}

local LEVEL_PROFILES: { [number]: LevelVfxProfile } = {
	[1] = {
		strands = 1,
		wMin = 0.36,
		wMax = 0.56,
		goldWidth = 0,
		midTransp = 0.18,
		texSpeed = 2.2,
		rearPortalSize = 0,
		crownPortalSize = 0,
		boltWidth = 0,
		bubbleRate = 5,
		starRate = 4,
		sprayRate = 0,
		lightRange = 14,
		lightBright = 1.60,
		oceanColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 128, 232)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(56, 232, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(224, 255, 255)),
		}),
		goldColor = ColorSequence.new(Color3.fromRGB(255, 214, 72), Color3.fromRGB(255, 252, 224)),
		lightningColor = ColorSequence.new(Color3.fromRGB(92, 246, 255), Color3.fromRGB(255, 255, 255)),
		starColor = ColorSequence.new(Color3.fromRGB(255, 244, 186), Color3.fromRGB(255, 214, 72)),
		inlayColor = Color3.fromRGB(64, 228, 255),
	},
	[2] = {
		strands = 2,
		wMin = 0.42,
		wMax = 0.64,
		goldWidth = 0.44,
		midTransp = 0.14,
		texSpeed = 2.55,
		rearPortalSize = 0,
		crownPortalSize = 2.65,
		boltWidth = 0,
		bubbleRate = 7,
		starRate = 6,
		sprayRate = 0,
		lightRange = 16,
		lightBright = 1.85,
		oceanColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(20, 144, 244)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(62, 240, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 255, 255)),
		}),
		goldColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 212, 68)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 252, 224)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 226, 118)),
		}),
		lightningColor = ColorSequence.new(Color3.fromRGB(108, 248, 255), Color3.fromRGB(255, 255, 255)),
		starColor = ColorSequence.new(Color3.fromRGB(255, 252, 220), Color3.fromRGB(255, 216, 76)),
		inlayColor = Color3.fromRGB(82, 238, 255),
	},
	[3] = {
		strands = 2,
		wMin = 0.48,
		wMax = 0.72,
		goldWidth = 0.52,
		midTransp = 0.10,
		texSpeed = 2.90,
		rearPortalSize = 1.95,
		crownPortalSize = 3.05,
		boltWidth = 0.16,
		bubbleRate = 10,
		starRate = 9,
		sprayRate = 6,
		lightRange = 18,
		lightBright = 2.10,
		oceanColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 152, 252)),
			ColorSequenceKeypoint.new(0.44, Color3.fromRGB(68, 244, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 255, 255)),
		}),
		goldColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 64)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(255, 254, 234)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 108)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(78, 244, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(152, 252, 255)),
		}),
		starColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 240)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 220, 84)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 252, 255)),
		}),
		inlayColor = Color3.fromRGB(112, 246, 255),
	},
	[4] = {
		strands = 2,
		wMin = 0.54,
		wMax = 0.80,
		goldWidth = 0.60,
		midTransp = 0.06,
		texSpeed = 3.25,
		rearPortalSize = 2.25,
		crownPortalSize = 3.35,
		boltWidth = 0.18,
		bubbleRate = 13,
		starRate = 12,
		sprayRate = 12,
		lightRange = 20,
		lightBright = 2.35,
		oceanColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 160, 255)),
			ColorSequenceKeypoint.new(0.40, Color3.fromRGB(72, 248, 255)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(248, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(128, 244, 255)),
		}),
		goldColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 58)),
			ColorSequenceKeypoint.new(0.44, Color3.fromRGB(255, 255, 240)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 222, 92)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(82, 246, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 254, 255)),
		}),
		starColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 244)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 218, 72)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(186, 254, 255)),
		}),
		inlayColor = Color3.fromRGB(146, 250, 255),
	},
	[5] = {
		strands = 2,
		wMin = 0.60,
		wMax = 0.90,
		goldWidth = 0.68,
		midTransp = 0.03,
		texSpeed = 3.60,
		rearPortalSize = 2.50,
		crownPortalSize = 3.65,
		boltWidth = 0.21,
		bubbleRate = 16,
		starRate = 14,
		sprayRate = 18,
		lightRange = 22,
		lightBright = 2.65,
		oceanColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 168, 255)),
			ColorSequenceKeypoint.new(0.36, Color3.fromRGB(78, 250, 255)),
			ColorSequenceKeypoint.new(0.72, Color3.fromRGB(252, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(118, 244, 255)),
		}),
		goldColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 216, 56)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(255, 255, 244)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(255, 224, 96)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 246, 198)),
		}),
		lightningColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(88, 248, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(178, 255, 255)),
		}),
		starColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 248)),
			ColorSequenceKeypoint.new(0.48, Color3.fromRGB(255, 218, 66)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 254, 255)),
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

local function weldToRoot(root: BasePart, part: BasePart, anchored: boolean)
	if not anchored then
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = part
		w.Parent = part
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
		pA:Lerp(pB, 0.35) + arcOut * 0.90,
		pA:Lerp(pB, 0.70) + arcOut * 0.65,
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
			att:SetAttribute("JitterAmp", 0.28)
			att:SetAttribute("BoltSeed", i * 2.1 + pA.Y * 2.7)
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
		b.TextureSpeed = 4.5
		b.Color = col
		b.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.5, 0.0),
			NumberSequenceKeypoint.new(1, 0.12),
		})
		b.Width0 = boltWidth
		b.Width1 = boltWidth * 0.88
		b.Segments = 1
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Parent = container
		tagManagedBeam(b, tier, 1, boltWidth, boltWidth * 0.88)
	end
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

local function attachReferencePoseidonVfx(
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
	local ribbonIntensity = if isHolster then 0.52 elseif anchored then 0.85 else 1.0

	local vfxFolder = Instance.new("Folder")
	vfxFolder.Name = "PoseidonLiveSpiralVfx"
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

	-- 1. WIDE BRAIDED DOUBLE-HELIX OCEAN-CYAN [T1] + WHITE-HOT CORE FILAMENT [T2] + RADIANT ATLANTEAN GOLD [T2] RIBBONS (Ref #2!)
	local numNodes = 13
	local zStart = -1.05
	local zEnd = -7.00 -- Funnels cleanly into PoseidonRearPortalAtt (z = -6.95)!
	local totalZSpan = math.abs(zEnd - zStart)
	local dzStep = totalZSpan / (numNodes - 1)
	local taggedParts: { [BasePart]: boolean } = {}

	for strand = 1, prof.strands do
		local isGoldStrand = (strand == 2)
		local phaseOffset = (strand - 1) * math.pi
		local baseRadius = if isGoldStrand then 0.64 else 0.72
		local turns = if isGoldStrand then 4.2 else 3.8
		local dThetaPerZ = (math.pi * turns) / totalZSpan
		local dThetaStep = (math.pi * turns) / (numNodes - 1)
		local nodes: { Attachment } = {}
		local radii: { number } = {}

		for i = 0, numNodes - 1 do
			local alpha = i / (numNodes - 1)
			local zPos = zStart + (zEnd - zStart) * alpha
			-- Graceful mid-shaft swell + trumpet Flare-Into-Portal funnel on final 2 nodes (alpha > 0.78)!
			local bodySwell = 0.62 + 0.42 * math.sin(alpha * math.pi * 0.88)
			local funnelFlare = if alpha > 0.78 then (0.26 * (((alpha - 0.78) / 0.22) ^ 1.5)) else 0
			local radius = baseRadius * (bodySwell + funnelFlare)
			-- Approximate radial slope dr/ds for crisp portal-flare tangent!
			local drBody = baseRadius * (0.42 * math.pi * 0.88 * math.cos(alpha * math.pi * 0.88)) / totalZSpan
			local drFlare = if alpha > 0.78 then (baseRadius * 0.26 * 1.5 * (((alpha - 0.78) / 0.22) ^ 0.5) / (0.22 * totalZSpan)) else 0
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
			local w0: number
			local w1: number
			if isGoldStrand then
				w0 = prof.goldWidth * (0.72 + 0.36 * math.sin(segAlpha0 * math.pi * 0.92)) * ribbonIntensity
				w1 = prof.goldWidth * (0.72 + 0.36 * math.sin(segAlpha1 * math.pi * 0.92)) * ribbonIntensity
			else
				w0 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha0 * math.pi * 0.92)) * ribbonIntensity
				w1 = (prof.wMin + (prof.wMax - prof.wMin) * math.sin(segAlpha1 * math.pi * 0.92)) * ribbonIntensity
			end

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
			beam.Name = string.format(if isGoldStrand then "PoseidonGoldRibbon_%d" else "PoseidonOceanRibbon_%d", i)
			beam.Attachment0 = nodes[i]
			beam.Attachment1 = nodes[i + 1]
			beam.Texture = tex.WaterRibbonBeam
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 2.6
			beam.TextureSpeed = if isGoldStrand then (prof.texSpeed * 1.12) else prof.texSpeed
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 10
			beam.CurveSize0 = ctrlLen
			beam.CurveSize1 = -ctrlLen
			beam.Width0 = w0
			beam.Width1 = w1
			beam.Color = if isGoldStrand then prof.goldColor else prof.oceanColor
			beam.Transparency = transpSeq
			beam.Parent = vfxFolder
			tagManagedBeam(beam, strandTier, 10, w0, w1)

			-- Glowing White-Hot Inner Sea-Current Core Filament riding Strand 1's exact attachments (VfxTier 2, 0 extra attachments!)
			if not isGoldStrand and not isHolster then
				local cw0 = w0 * 0.36
				local cw1 = w1 * 0.36
				local core = Instance.new("Beam")
				core.Name = string.format("PoseidonCoreFilament_%d", i)
				core.Attachment0 = nodes[i]
				core.Attachment1 = nodes[i + 1]
				core.Texture = tex.EnergyCoreBeam
				core.TextureMode = Enum.TextureMode.Wrap
				core.TextureLength = 2.2
				core.TextureSpeed = prof.texSpeed * 1.35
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
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(168, 254, 255)),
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
			hostPart:SetAttribute("SpiralRodId", "PoseidonRod")
			CollectionService:AddTag(hostPart, "PoseidonSpiralVfx")
		end
	end

	-- Floating Translucent Ocean Bubbles + Twinkling Gold & White 4-Point Stars along the braided stick (Ref #2!)
	if not isHolster then
		for _, segIdx in ipairs({ 1, 2, 3 }) do
			local host = segRoots[segIdx] or root
			local stickAtt = Instance.new("Attachment")
			stickAtt.Name = "PoseidonStickSparkAtt_" .. tostring(segIdx)
			stickAtt.Position = Vector3.new(0, 0, -0.50)
			stickAtt.Parent = host

			local bub = Instance.new("ParticleEmitter")
			bub.Name = "PoseidonStickBubbles"
			bub.Texture = tex.BubbleRing
			bub.Color = ColorSequence.new(Color3.fromRGB(238, 255, 255), Color3.fromRGB(78, 238, 255))
			bub.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.06),
				NumberSequenceKeypoint.new(0.30, 0.24),
				NumberSequenceKeypoint.new(0.80, 0.16),
				NumberSequenceKeypoint.new(1, 0),
			})
			bub.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.35),
				NumberSequenceKeypoint.new(0.25, 0.08),
				NumberSequenceKeypoint.new(0.76, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			bub.Lifetime = NumberRange.new(0.60, 1.15)
			local bRate = if anchored then math.max(2, math.floor(prof.bubbleRate * 0.28)) else math.max(2, math.floor(prof.bubbleRate * 0.42))
			bub.Rate = bRate
			bub.Speed = NumberRange.new(0.45, 1.35)
			bub.Drag = 2.8
			bub.Acceleration = Vector3.new(0, 1.6, 0)
			bub.SpreadAngle = Vector2.new(180, 180)
			bub.LightEmission = 1
			bub.LightInfluence = 0
			bub.Parent = stickAtt
			tagManagedEmitter(bub, 2, bRate)

			if segIdx >= 2 then
				local stars = Instance.new("ParticleEmitter")
				stars.Name = "PoseidonGoldStars"
				stars.Texture = tex.DiamondSparkle
				stars.Color = prof.starColor
				stars.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.05),
					NumberSequenceKeypoint.new(0.32, 0.30),
					NumberSequenceKeypoint.new(0.75, 0.16),
					NumberSequenceKeypoint.new(1, 0),
				})
				stars.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.20),
					NumberSequenceKeypoint.new(0.25, 0.0),
					NumberSequenceKeypoint.new(0.78, 0.42),
					NumberSequenceKeypoint.new(1, 1),
				})
				stars.Lifetime = NumberRange.new(0.48, 0.90)
				local sRate = if anchored then math.max(2, math.floor(prof.starRate * 0.35)) else math.max(3, math.floor(prof.starRate * 0.55))
				stars.Rate = sRate
				stars.Speed = NumberRange.new(0.6, 1.8)
				stars.Drag = 3.2
				stars.RotSpeed = NumberRange.new(-150, 150)
				stars.Rotation = NumberRange.new(0, 360)
				stars.SpreadAngle = Vector2.new(180, 180)
				stars.LightEmission = 1
				stars.LightInfluence = 0
				stars.Parent = stickAtt
				tagManagedEmitter(stars, 2, sRate)
				if not anchored then
					CollectionService:AddTag(stars, "RodCollarSpark")
				end
			end
		end
	end

	-- 2. ICONIC DOUBLE STAGGERED 3D PERPENDICULAR WATER MAELSTROM PORTALS (Ref #2 — Tightly Proportioned!)
	if prof.crownPortalSize > 0 and not isHolster then
		local portalScale = if anchored then 0.62 else 1.0
		-- A. Rear Collar Portal Ring (z = -6.95, VfxTier 2, Lv.3+)
		if prof.rearPortalSize > 0 then
			local rearAtt = Instance.new("Attachment")
			rearAtt.Name = "PoseidonRearPortalAtt"
			rearAtt.Position = Vector3.new(0, 0, -6.95 - finialPivotZ)
			rearAtt.Parent = finialHost

			local rearRing = Instance.new("ParticleEmitter")
			rearRing.Name = "PoseidonRearPortalRing"
			rearRing.Texture = tex.SwirlVortexRing
			rearRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			rearRing.EmissionDirection = Enum.NormalId.Front
			rearRing.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 255)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(68, 244, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(28, 162, 244)),
			})
			local szR = prof.rearPortalSize * portalScale
			rearRing.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, szR * 0.88),
				NumberSequenceKeypoint.new(0.5, szR),
				NumberSequenceKeypoint.new(1, szR * 1.08),
			})
			rearRing.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.76),
				NumberSequenceKeypoint.new(0.24, 0.16),
				NumberSequenceKeypoint.new(0.76, 0.30),
				NumberSequenceKeypoint.new(1, 1),
			})
			rearRing.Lifetime = NumberRange.new(0.90, 1.00)
			local rrRate = if anchored then 1.6 else 2.6
			rearRing.Rate = rrRate
			rearRing.Speed = NumberRange.new(0.01, 0.01)
			rearRing.RotSpeed = NumberRange.new(-195, -160)
			rearRing.Rotation = NumberRange.new(0, 360)
			rearRing.LockedToPart = true
			rearRing.LightEmission = 1
			rearRing.LightInfluence = 0
			rearRing.Parent = rearAtt
			tagManagedEmitter(rearRing, 2, rrRate)
		end

		-- B. Trident Crown Maelstrom Portal (z = -8.48 — tightly hugs the 2.51-stud vertical golden trident!)
		local crownAtt = Instance.new("Attachment")
		crownAtt.Name = "PoseidonCrownPortalAtt"
		crownAtt.Position = Vector3.new(0, 0, -8.48 - finialPivotZ)
		crownAtt.Parent = finialHost

		local szC = prof.crownPortalSize * portalScale
		-- Ring 1 (VfxTier 1 — keeps signature giant 3D maelstrom portal even on Medium & Potato Low!)
		local mainPortal = Instance.new("ParticleEmitter")
		mainPortal.Name = "PoseidonCrownMaelstrom"
		mainPortal.Texture = tex.SwirlWhirlpool
		mainPortal.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		mainPortal.EmissionDirection = Enum.NormalId.Front
		mainPortal.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 255)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(64, 242, 255)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(28, 172, 248)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 250, 255)),
		})
		mainPortal.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, szC * 0.88),
			NumberSequenceKeypoint.new(0.5, szC),
			NumberSequenceKeypoint.new(1, szC * 1.08),
		})
		mainPortal.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.22, 0.12),
			NumberSequenceKeypoint.new(0.75, 0.24),
			NumberSequenceKeypoint.new(1, 1),
		})
		mainPortal.Lifetime = NumberRange.new(0.95, 1.05)
		local mpRate = if anchored then 1.8 else 2.8
		mainPortal.Rate = mpRate
		mainPortal.Speed = NumberRange.new(0.01, 0.01)
		mainPortal.RotSpeed = NumberRange.new(130, 155)
		mainPortal.Rotation = NumberRange.new(0, 360)
		mainPortal.LockedToPart = true
		mainPortal.LightEmission = 1
		mainPortal.LightInfluence = 0
		mainPortal.Parent = crownAtt
		tagManagedEmitter(mainPortal, 1, mpRate)

		-- Ring 2 (VfxTier 2 — counter-spinning glowing concentric cyan vortex ring!)
		local subPortal = Instance.new("ParticleEmitter")
		subPortal.Name = "PoseidonCrownVortexSub"
		subPortal.Texture = tex.SwirlVortexRing
		subPortal.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		subPortal.EmissionDirection = Enum.NormalId.Front
		subPortal.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(82, 246, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 118)),
		})
		subPortal.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, szC * 0.70),
			NumberSequenceKeypoint.new(0.5, szC * 0.82),
			NumberSequenceKeypoint.new(1, szC * 0.90),
		})
		subPortal.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.78),
			NumberSequenceKeypoint.new(0.25, 0.18),
			NumberSequenceKeypoint.new(0.76, 0.34),
			NumberSequenceKeypoint.new(1, 1),
		})
		subPortal.Lifetime = NumberRange.new(0.85, 0.95)
		local spRate = if anchored then 1.5 else 2.5
		subPortal.Rate = spRate
		subPortal.Speed = NumberRange.new(0.01, 0.01)
		subPortal.RotSpeed = NumberRange.new(-215, -180)
		subPortal.Rotation = NumberRange.new(0, 360)
		subPortal.LockedToPart = true
		subPortal.LightEmission = 1
		subPortal.LightInfluence = 0
		subPortal.Parent = crownAtt
		tagManagedEmitter(subPortal, 2, spRate)

		-- Ring 3 (VfxTier 3 — orbiting ocean foam cloud rim + crown water bubbles!)
		if rodLevel >= 4 then
			local foamRim = Instance.new("ParticleEmitter")
			foamRim.Name = "PoseidonCrownFoamRim"
			foamRim.Texture = tex.SwirlSeafoamCloud
			foamRim.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			foamRim.EmissionDirection = Enum.NormalId.Front
			foamRim.Color = ColorSequence.new(Color3.fromRGB(232, 255, 255), Color3.fromRGB(48, 224, 255))
			foamRim.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, szC * 0.90),
				NumberSequenceKeypoint.new(1, szC * 1.02),
			})
			foamRim.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.86),
				NumberSequenceKeypoint.new(0.35, 0.50),
				NumberSequenceKeypoint.new(1, 1),
			})
			foamRim.Lifetime = NumberRange.new(1.0, 1.15)
			local frRate = if anchored then 1.0 else 1.8
			foamRim.Rate = frRate
			foamRim.Speed = NumberRange.new(0.01, 0.01)
			foamRim.RotSpeed = NumberRange.new(80, 105)
			foamRim.Rotation = NumberRange.new(0, 360)
			foamRim.LockedToPart = true
			foamRim.LightEmission = 1
			foamRim.LightInfluence = 0
			foamRim.Parent = crownAtt
			tagManagedEmitter(foamRim, 3, frRate)
		end
	end

	-- 3. 3 FIERCE 3D JAGGED SEA-LIGHTNING BOLTS FROM TRIDENT PRONGS -> SPEARHEAD CORE (Ref #2, Lv.3+)
	if not anchored and not isHolster and prof.boltWidth > 0 then
		local prongZ = -8.87 - finialPivotZ
		local prongY = 1.08
		local spearZ = (tipLocalZ + 0.12) - finialPivotZ

		-- Upper Gold Prong -> Spearhead Core (VfxTier 1)
		buildJaggedBolt(vfxFolder, finialHost, "PoseidonBoltTop",
			Vector3.new(0, prongY, prongZ), Vector3.new(0, 0.08, spearZ), Vector3.new(0.16, 0.34, 0),
			prof.boltWidth, prof.lightningColor, tex.EnergyCoreBeam, 1)

		-- Lower Gold Prong -> Spearhead Core (VfxTier 1)
		buildJaggedBolt(vfxFolder, finialHost, "PoseidonBoltBot",
			Vector3.new(0, -prongY, prongZ), Vector3.new(0, -0.08, spearZ), Vector3.new(-0.16, -0.34, 0),
			prof.boltWidth, prof.lightningColor, tex.EnergyCoreBeam, 1)

		-- Central Crystal Crown -> Spearhead Core (VfxTier 2, Lv.4+)
		if rodLevel >= 4 then
			buildJaggedBolt(vfxFolder, finialHost, "PoseidonBoltMid",
				Vector3.new(0, 0, -8.52 - finialPivotZ), Vector3.new(0, 0, spearZ), Vector3.new(0.32, 0.14, 0),
				prof.boltWidth * 0.85, prof.lightningColor, tex.EnergyCoreBeam, 2)
		end
	end

	-- 4. BLAZING WHITE-CYAN SPEARHEAD STARBURST + SURGING DUAL-STREAM OCEAN WATER TORRENT PLUME (Ref #2!)
	if rodLevel >= 2 and not isHolster then
		local flareStuds = 2.65 + (rodLevel - 2) * 0.48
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
				NumberSequenceKeypoint.new(0.20, 0.28),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.80, 0.28),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = bar
		end

		makeSpike("AuraH", 0.96, 0.13, 0, Color3.fromRGB(64, 244, 255), 0.10, 1, 0)
		makeSpike("AuraV", 0.13, 0.96, 0, Color3.fromRGB(224, 254, 255), 0.10, 1, 90)
		makeSpike("DiagA", 0.68, 0.08, 45, Color3.fromRGB(142, 252, 255), 0.18, 2, 0)
		makeSpike("DiagB", 0.68, 0.08, -45, Color3.fromRGB(64, 244, 255), 0.18, 2, 0)
		makeSpike("CoreH", 0.84, 0.056, 0, Color3.fromRGB(255, 255, 255), 0.0, 3, 0)
		makeSpike("CoreV", 0.056, 0.84, 0, Color3.fromRGB(255, 255, 255), 0.0, 3, 90)
		CollectionService:AddTag(flareGui, "RodStarFlare")
	end

	-- Surging Dual-Stream Ocean Water Torrent pouring forward off the Spearhead Tip (Ref #2 — always live at Lv.4-5!)
	if rodLevel >= 4 and not isHolster then
		local tStart = Instance.new("Attachment")
		tStart.Name = "PoseidonTorrentStartAtt"
		tStart.Position = Vector3.new(0, 0, tipLocalZ - finialPivotZ)
		tStart.Parent = finialHost

		local tEndA = Instance.new("Attachment")
		tEndA.Name = "PoseidonTorrentEndA"
		tEndA.Position = Vector3.new(0.28, 0.34, (tipLocalZ - 3.30) - finialPivotZ)
		tEndA.Parent = finialHost

		local tEndB = Instance.new("Attachment")
		tEndB.Name = "PoseidonTorrentEndB"
		tEndB.Position = Vector3.new(-0.28, -0.34, (tipLocalZ - 3.05) - finialPivotZ)
		tEndB.Parent = finialHost

		local torrentSpecs = {
			{ name = "PoseidonTipTorrent_1", a1 = tEndA, w0 = 0.68, w1 = 1.35, c0 = 0.85, c1 = -0.95, spd = 3.8, phase = 0.0 },
			{ name = "PoseidonTipTorrent_2", a1 = tEndB, w0 = 0.56, w1 = 1.15, c0 = -0.80, c1 = 0.90, spd = 3.3, phase = math.pi },
		}
		for _, ts in ipairs(torrentSpecs) do
			local tb = Instance.new("Beam")
			tb.Name = ts.name
			tb.Attachment0 = tStart
			tb.Attachment1 = ts.a1
			tb.Texture = tex.WaterRibbonBeam
			tb.TextureMode = Enum.TextureMode.Wrap
			tb.TextureLength = 2.4
			tb.TextureSpeed = ts.spd
			tb.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(78, 248, 255)),
				ColorSequenceKeypoint.new(0.75, Color3.fromRGB(28, 198, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 252, 255)),
			})
			tb.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(0.55, 0.22),
				NumberSequenceKeypoint.new(1, 1.0),
			})
			local sc = if rodLevel >= 5 then 1.0 else 0.78
			tb.Width0 = ts.w0 * sc
			tb.Width1 = ts.w1 * sc
			tb.Segments = 10
			tb.CurveSize0 = ts.c0
			tb.CurveSize1 = ts.c1
			tb.LightEmission = 1
			tb.LightInfluence = 0
			tb.FaceCamera = true
			tb:SetAttribute("PlumeStyle", "PoseidonTorrent")
			tb:SetAttribute("PlumePhase", ts.phase)
			tb:SetAttribute("BaseWidth0", ts.w0 * sc)
			tb:SetAttribute("BaseWidth1", ts.w1 * sc)
			tb.Parent = vfxFolder
			tagManagedBeam(tb, 2, 10, ts.w0 * sc, ts.w1 * sc)
			if not anchored then
				CollectionService:AddTag(tb, "RodTipPlume")
			end
		end

		-- Fine ocean spray droplets & wave slash curls bursting forward off the spearhead torrent (Ref #2!)
		local sprayEm = Instance.new("ParticleEmitter")
		sprayEm.Name = "PoseidonTorrentSpray"
		sprayEm.Texture = tex.WaterDroplet
		sprayEm.EmissionDirection = Enum.NormalId.Front
		sprayEm.Color = ColorSequence.new(Color3.fromRGB(252, 255, 255), Color3.fromRGB(64, 244, 255))
		sprayEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16),
			NumberSequenceKeypoint.new(0.40, 0.30),
			NumberSequenceKeypoint.new(1, 0),
		})
		sprayEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.72, 0.40),
			NumberSequenceKeypoint.new(1, 1),
		})
		sprayEm.Lifetime = NumberRange.new(0.28, 0.54)
		local spRate = if anchored then 6 else prof.sprayRate
		sprayEm.Rate = spRate
		sprayEm.Speed = NumberRange.new(7, 15)
		sprayEm.Drag = 3.8
		sprayEm.Acceleration = Vector3.new(0, -3.5, 0)
		sprayEm.SpreadAngle = Vector2.new(30, 30)
		sprayEm.LightEmission = 1
		sprayEm.LightInfluence = 0
		sprayEm.Parent = tipPart
		tagManagedEmitter(sprayEm, 3, spRate)

		local slashEm = Instance.new("ParticleEmitter")
		slashEm.Name = "PoseidonTorrentCurls"
		slashEm.Texture = tex.WaterSlash
		slashEm.EmissionDirection = Enum.NormalId.Front
		slashEm.Color = ColorSequence.new(Color3.fromRGB(238, 255, 255), Color3.fromRGB(48, 232, 255))
		slashEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.55, 1.35),
			NumberSequenceKeypoint.new(1, 0.25),
		})
		slashEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.65, 0.65),
			NumberSequenceKeypoint.new(1, 1),
		})
		slashEm.Lifetime = NumberRange.new(0.28, 0.50)
		local slRate = if anchored then 3 else 7
		slashEm.Rate = slRate
		slashEm.Speed = NumberRange.new(6, 12)
		slashEm.Drag = 4.0
		slashEm.RotSpeed = NumberRange.new(-220, 220)
		slashEm.Rotation = NumberRange.new(0, 360)
		slashEm.SpreadAngle = Vector2.new(26, 26)
		slashEm.LightEmission = 1
		slashEm.LightInfluence = 0
		slashEm.Parent = tipPart
		tagManagedEmitter(slashEm, 3, slRate)
	end

	-- 5. Shadowless Day/Night/Bite-Reactive Dynamic Lighting (RodDynamicLight)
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

	-- 6. Broad Ocean-Storm Cast Whip Trail (locked to RodFlexPivot_4!)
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
		trail.Color = prof.oceanColor
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, math.clamp(0.24 - (rodLevel - 1) * 0.04, 0.10, 0.24)),
			NumberSequenceKeypoint.new(0.55, 0.56),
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

	attachReferencePoseidonVfx(root, segRoots, segPivotZs, pivotZs, tipPart, tipLocalZ, rodLevel, anchored, isHolster == true)
	return tipPart
end

return PoseidonRod
