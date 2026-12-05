--!strict

-- Unified MagicaVoxel Fishing Rod Builder (6/6 Blueprint Models)
-- Builds handcrafted matte SmoothPlastic + Metal/Neon voxel fishing rods for:
-- 1. Held Player Rod Tools (RodToolService.buildRodTool) — preserves Handle grip & Tip.RodTip Attachment
-- 2. Planted Plot Spring Auto-Rods (HarborPropBuilder.buildSpringAutoRod) — shares palettes & hardware specs
-- 3. Studio Showcase Models (RodModelBuilder.buildShowcaseModel)
-- Supports Permanent Rod Upgrade visual perks (Lv.3 glowing tip, Lv.4 glowing guide cores, Lv.5 MAX sparkle aura)!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RodsConfig = require(Shared.Config.Rods)

local RodModelBuilder = {}

export type RodTheme = {
	id: string,
	archetype: "PierSpinning" | "SplitSpinning" | "TopBaitcaster",
	guidesOnTop: boolean,
	buttColor: Color3,
	buttMat: Enum.Material?,
	gripColorA: Color3,
	gripColorB: Color3,
	wrapColor: Color3,
	wrapAccent: Color3,
	seatColor: Color3,
	seatMat: Enum.Material?,
	reelBody: Color3,
	reelMetal: Color3,
	reelLine: Color3,
	reelLineNeon: boolean?,
	blankLowerA: Color3,
	blankLowerB: Color3,
	blankUpperA: Color3,
	blankUpperB: Color3,
	blankUpperMat: Enum.Material?,
	prismaticBlank: boolean?,
	ferruleColor: Color3,
	ferruleMat: Enum.Material?,
	guideFrame: Color3,
	guideBind: Color3,
	tipColor: Color3,
	glowColor: Color3,
	sparkleColorA: Color3?,
	sparkleColorB: Color3?,
	baseSparkles: number?,
	trailColorA: Color3?,
	trailColorB: Color3?,
	tipLightRange: number?,
	outlineColor: Color3,
}

local THEMES: { [string]: RodTheme } = {
	-- 1. Wooden Pier Rod (exact blueprint: Natural Oak/Walnut, Cork grips, Seafoam wrap, Brass hardware, Charcoal spinning reel)
	StarterRod = {
		id = "StarterRod",
		archetype = "PierSpinning",
		guidesOnTop = true,
		buttColor = Color3.fromRGB(48, 52, 58),
		gripColorA = Color3.fromRGB(186, 142, 92),
		gripColorB = Color3.fromRGB(148, 108, 66),
		wrapColor = Color3.fromRGB(78, 178, 168),
		wrapAccent = Color3.fromRGB(44, 72, 92),
		seatColor = Color3.fromRGB(204, 146, 72),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(58, 66, 76),
		reelMetal = Color3.fromRGB(168, 178, 190),
		reelLine = Color3.fromRGB(84, 196, 184),
		blankLowerA = Color3.fromRGB(134, 96, 62),
		blankLowerB = Color3.fromRGB(92, 64, 42),
		blankUpperA = Color3.fromRGB(122, 86, 56),
		blankUpperB = Color3.fromRGB(84, 58, 38),
		ferruleColor = Color3.fromRGB(198, 134, 64),
		ferruleMat = Enum.Material.Metal,
		guideFrame = Color3.fromRGB(198, 134, 68),
		guideBind = Color3.fromRGB(166, 98, 52),
		tipColor = Color3.fromRGB(154, 164, 176),
		glowColor = Color3.fromRGB(118, 242, 224),
		sparkleColorA = Color3.fromRGB(232, 198, 128),
		sparkleColorB = Color3.fromRGB(168, 242, 232),
		baseSparkles = 0,
		trailColorA = Color3.fromRGB(255, 248, 224),
		trailColorB = Color3.fromRGB(128, 222, 212),
		tipLightRange = 6,
		outlineColor = Color3.fromRGB(18, 14, 12),
	},

	-- 2. Teal Spinner Rod (exact blueprint: Split-Grip Teal EVA + Slate Carbon stem, Anodized Teal/Silver reel, Under-Mounted Silver guides w/ Mint wraps)
	TealSpinner = {
		id = "TealSpinner",
		archetype = "SplitSpinning",
		guidesOnTop = false,
		buttColor = Color3.fromRGB(22, 148, 152),
		gripColorA = Color3.fromRGB(26, 158, 162),
		gripColorB = Color3.fromRGB(16, 96, 104),
		wrapColor = Color3.fromRGB(118, 246, 224),
		wrapAccent = Color3.fromRGB(56, 66, 76),
		seatColor = Color3.fromRGB(198, 208, 220),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(22, 144, 148),
		reelMetal = Color3.fromRGB(204, 214, 226),
		reelLine = Color3.fromRGB(118, 246, 224),
		reelLineNeon = true,
		blankLowerA = Color3.fromRGB(20, 136, 142),
		blankLowerB = Color3.fromRGB(14, 78, 86),
		blankUpperA = Color3.fromRGB(24, 152, 156),
		blankUpperB = Color3.fromRGB(16, 92, 98),
		ferruleColor = Color3.fromRGB(196, 208, 220),
		ferruleMat = Enum.Material.Metal,
		guideFrame = Color3.fromRGB(204, 214, 226),
		guideBind = Color3.fromRGB(118, 246, 224),
		tipColor = Color3.fromRGB(204, 214, 226),
		glowColor = Color3.fromRGB(118, 246, 224),
		sparkleColorA = Color3.fromRGB(72, 226, 248),
		sparkleColorB = Color3.fromRGB(218, 252, 255),
		baseSparkles = 4,
		trailColorA = Color3.fromRGB(118, 246, 224),
		trailColorB = Color3.fromRGB(46, 198, 226),
		tipLightRange = 7,
		outlineColor = Color3.fromRGB(10, 22, 26),
	},

	-- 3. Coral Striker Rod (exact blueprint: Heavy Offshore TOP-MOUNTED Coral Baitcaster w/ twin-knob power handle, Gimbal butt, Coral -> Deep Carbon blank)
	CoralStriker = {
		id = "CoralStriker",
		archetype = "TopBaitcaster",
		guidesOnTop = true,
		buttColor = Color3.fromRGB(236, 96, 108),
		gripColorA = Color3.fromRGB(246, 104, 118),
		gripColorB = Color3.fromRGB(244, 114, 28),
		wrapColor = Color3.fromRGB(224, 246, 236),
		wrapAccent = Color3.fromRGB(244, 114, 28),
		seatColor = Color3.fromRGB(240, 118, 34),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(246, 104, 118),
		reelMetal = Color3.fromRGB(198, 208, 220),
		reelLine = Color3.fromRGB(224, 246, 236),
		blankLowerA = Color3.fromRGB(246, 104, 118),
		blankLowerB = Color3.fromRGB(244, 114, 28),
		blankUpperA = Color3.fromRGB(46, 52, 64),
		blankUpperB = Color3.fromRGB(34, 38, 48),
		ferruleColor = Color3.fromRGB(244, 114, 28),
		ferruleMat = Enum.Material.SmoothPlastic,
		guideFrame = Color3.fromRGB(200, 210, 222),
		guideBind = Color3.fromRGB(244, 114, 28),
		tipColor = Color3.fromRGB(200, 210, 222),
		glowColor = Color3.fromRGB(255, 138, 92),
		sparkleColorA = Color3.fromRGB(255, 114, 152),
		sparkleColorB = Color3.fromRGB(255, 178, 72),
		baseSparkles = 6,
		trailColorA = Color3.fromRGB(255, 108, 166),
		trailColorB = Color3.fromRGB(255, 168, 62),
		tipLightRange = 8,
		outlineColor = Color3.fromRGB(28, 12, 16),
	},

	-- 4. Harbor Captain Rod (exact blueprint: Ornate Captain's Brass gimbal & seat, Dark Teak grip, Gunmetal/Brass star-drag reel, Harbor Navy composite blank)
	CaptainRod = {
		id = "CaptainRod",
		archetype = "PierSpinning",
		guidesOnTop = true,
		buttColor = Color3.fromRGB(214, 174, 86),
		buttMat = Enum.Material.Metal,
		gripColorA = Color3.fromRGB(98, 66, 46),
		gripColorB = Color3.fromRGB(74, 48, 34),
		wrapColor = Color3.fromRGB(34, 52, 86),
		wrapAccent = Color3.fromRGB(214, 174, 86),
		seatColor = Color3.fromRGB(214, 174, 86),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(64, 72, 84),
		reelMetal = Color3.fromRGB(214, 174, 86),
		reelLine = Color3.fromRGB(142, 224, 212),
		blankLowerA = Color3.fromRGB(88, 60, 44),
		blankLowerB = Color3.fromRGB(34, 52, 86),
		blankUpperA = Color3.fromRGB(34, 52, 86),
		blankUpperB = Color3.fromRGB(24, 38, 66),
		ferruleColor = Color3.fromRGB(214, 174, 86),
		ferruleMat = Enum.Material.Metal,
		guideFrame = Color3.fromRGB(168, 176, 188),
		guideBind = Color3.fromRGB(214, 174, 86),
		tipColor = Color3.fromRGB(178, 186, 198),
		glowColor = Color3.fromRGB(246, 206, 102),
		sparkleColorA = Color3.fromRGB(76, 152, 255),
		sparkleColorB = Color3.fromRGB(255, 218, 72),
		baseSparkles = 8,
		trailColorA = Color3.fromRGB(68, 146, 255),
		trailColorB = Color3.fromRGB(255, 214, 62),
		tipLightRange = 9,
		outlineColor = Color3.fromRGB(12, 16, 28),
	},

	-- 5. Golden Brick Rod (exact blueprint: Gleaming Gold butt & seat, Staggered Terracotta Brick & Warm Amber masonry grip/blank, Gold & Gunmetal reel)
	GoldenBrickRod = {
		id = "GoldenBrickRod",
		archetype = "PierSpinning",
		guidesOnTop = true,
		buttColor = Color3.fromRGB(246, 198, 66),
		buttMat = Enum.Material.Metal,
		gripColorA = Color3.fromRGB(178, 88, 56),
		gripColorB = Color3.fromRGB(168, 102, 42),
		wrapColor = Color3.fromRGB(246, 198, 66),
		wrapAccent = Color3.fromRGB(34, 44, 72),
		seatColor = Color3.fromRGB(246, 198, 66),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(78, 84, 92),
		reelMetal = Color3.fromRGB(246, 198, 66),
		reelLine = Color3.fromRGB(255, 226, 112),
		reelLineNeon = true,
		blankLowerA = Color3.fromRGB(178, 88, 56),
		blankLowerB = Color3.fromRGB(142, 68, 42),
		blankUpperA = Color3.fromRGB(156, 82, 48),
		blankUpperB = Color3.fromRGB(48, 54, 76),
		ferruleColor = Color3.fromRGB(246, 198, 66),
		ferruleMat = Enum.Material.Metal,
		guideFrame = Color3.fromRGB(246, 198, 66),
		guideBind = Color3.fromRGB(168, 102, 42),
		tipColor = Color3.fromRGB(246, 198, 66),
		glowColor = Color3.fromRGB(255, 222, 86),
		sparkleColorA = Color3.fromRGB(255, 214, 62),
		sparkleColorB = Color3.fromRGB(255, 248, 186),
		baseSparkles = 12,
		trailColorA = Color3.fromRGB(255, 204, 42),
		trailColorB = Color3.fromRGB(255, 250, 198),
		tipLightRange = 11,
		outlineColor = Color3.fromRGB(28, 18, 10),
	},

	-- 6. Prismatic Index Rod (exact blueprint: Carbon Black quilted grip, Brushed Silver/Gunmetal seat w/ Teal Anodized collar, Iridescent Prismatic faceted blank!)
	PrismaticIndexRod = {
		id = "PrismaticIndexRod",
		archetype = "PierSpinning",
		guidesOnTop = true,
		buttColor = Color3.fromRGB(36, 40, 48),
		gripColorA = Color3.fromRGB(42, 46, 56),
		gripColorB = Color3.fromRGB(64, 68, 80),
		wrapColor = Color3.fromRGB(42, 168, 178),
		wrapAccent = Color3.fromRGB(204, 214, 226),
		seatColor = Color3.fromRGB(186, 196, 210),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(62, 74, 88),
		reelMetal = Color3.fromRGB(204, 214, 226),
		reelLine = Color3.fromRGB(68, 228, 232),
		reelLineNeon = true,
		blankLowerA = Color3.fromRGB(224, 238, 252),
		blankLowerB = Color3.fromRGB(108, 232, 255),
		blankUpperA = Color3.fromRGB(204, 152, 255),
		blankUpperB = Color3.fromRGB(142, 248, 224),
		prismaticBlank = true,
		ferruleColor = Color3.fromRGB(196, 208, 222),
		ferruleMat = Enum.Material.Metal,
		guideFrame = Color3.fromRGB(204, 214, 226),
		guideBind = Color3.fromRGB(42, 168, 178),
		tipColor = Color3.fromRGB(210, 222, 236),
		glowColor = Color3.fromRGB(122, 242, 255),
		sparkleColorA = Color3.fromRGB(112, 240, 255),
		sparkleColorB = Color3.fromRGB(216, 148, 255),
		baseSparkles = 18,
		trailColorA = Color3.fromRGB(112, 240, 255),
		trailColorB = Color3.fromRGB(216, 148, 255),
		tipLightRange = 13,
		outlineColor = Color3.fromRGB(14, 18, 32),
	},
}

function RodModelBuilder.getTheme(rodId: string): RodTheme
	return THEMES[rodId] or THEMES.StarterRod
end

local function makeVoxelPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	anchored: boolean,
	reflectance: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Reflectance = reflectance or 0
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
	p.CastShadow = (p.Material ~= Enum.Material.Neon)
	return p
end

local function attachPart(root: BasePart, part: Part, relCF: CFrame, parent: Instance, anchored: boolean): Part
	part.CFrame = root.CFrame * relCF
	part.Parent = parent
	if not anchored then
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = part
		w.Parent = part
	end
	return part
end

-- Helper: builds a MagicaVoxel eyelet ring guide (foot + stepped hollow voxel ring + ceramic inner core)
local function buildLineGuide(
	root: BasePart,
	parent: Instance,
	anchored: boolean,
	namePrefix: string,
	baseCF: CFrame,
	dirY: number, -- +1 top-mounted, -1 under-mounted
	ringScale: number,
	theme: RodTheme,
	isDoubleFoot: boolean,
	glowCore: boolean
)
	local bindLen = if isDoubleFoot then 0.24 else 0.16
	-- Thread wrap binding collar around blank
	attachPart(
		root,
		makeVoxelPart(namePrefix .. "_Bind", Vector3.new(0.24 * ringScale + 0.06, 0.24 * ringScale + 0.06, bindLen), theme.guideBind, Enum.Material.SmoothPlastic, anchored),
		baseCF,
		parent,
		anchored
	)
	-- Guide foot strut(s)
	local footH = 0.18 * ringScale + 0.08
	attachPart(
		root,
		makeVoxelPart(namePrefix .. "_FootA", Vector3.new(0.06, footH, 0.06), theme.guideFrame, theme.ferruleMat, anchored),
		baseCF * CFrame.new(0, dirY * (footH * 0.5 + 0.06), 0.04),
		parent,
		anchored
	)
	if isDoubleFoot then
		attachPart(
			root,
			makeVoxelPart(namePrefix .. "_FootB", Vector3.new(0.06, footH, 0.06), theme.guideFrame, theme.ferruleMat, anchored),
			baseCF * CFrame.new(0, dirY * (footH * 0.5 + 0.06), -0.06),
			parent,
			anchored
		)
	end
	-- Crisp square-octagonal voxel eyelet ring (top/bot/left/right bars leaving clear center!)
	local r = 0.12 * ringScale + 0.05
	local t = 0.055
	local ringCenter = baseCF * CFrame.new(0, dirY * (footH + r + 0.04), 0)
	local coreColor = if glowCore then theme.glowColor else Color3.fromRGB(26, 30, 40)
	local coreMat = if glowCore then Enum.Material.Neon else Enum.Material.SmoothPlastic
	attachPart(root, makeVoxelPart(namePrefix .. "_Top", Vector3.new(r * 2 + t, t, t), theme.guideFrame, theme.ferruleMat, anchored), ringCenter * CFrame.new(0, r, 0), parent, anchored)
	attachPart(root, makeVoxelPart(namePrefix .. "_Bot", Vector3.new(r * 2 + t, t, t), theme.guideFrame, theme.ferruleMat, anchored), ringCenter * CFrame.new(0, -r, 0), parent, anchored)
	attachPart(root, makeVoxelPart(namePrefix .. "_L", Vector3.new(t, r * 2, t), theme.guideFrame, theme.ferruleMat, anchored), ringCenter * CFrame.new(-r, 0, 0), parent, anchored)
	attachPart(root, makeVoxelPart(namePrefix .. "_R", Vector3.new(t, r * 2, t), theme.guideFrame, theme.ferruleMat, anchored), ringCenter * CFrame.new(r, 0, 0), parent, anchored)
	-- Inner ceramic/glowing bead accent
	attachPart(root, makeVoxelPart(namePrefix .. "_Core", Vector3.new(r * 1.15, r * 1.15, t * 0.7), coreColor, coreMat, anchored), ringCenter, parent, anchored)
end

-- Core rod assembly builder (shared by Tool builder & Showcase Model builder)
local function assembleRod(
	root: BasePart,
	parent: Instance,
	rodInfo: RodsConfig.RodInfo,
	theme: RodTheme,
	rodLevel: number,
	anchored: boolean,
	includeHighlight: boolean
): Part
	local isGold = rodInfo.id == "GoldenBrickRod"
	local isPrismatic = theme.prismaticBlank == true
	local isSplit = theme.archetype == "SplitSpinning"
	local isBaitcaster = theme.archetype == "TopBaitcaster"

	-- Rod runs cleanly from Butt (+Z ≈ +1.15) through Handle/Grip (0) to Tip (-Z ≈ -length - 1.1)
	local buttZ = 1.18

	------------------------------------------------------------------------
	-- 1. BUTT CAP & REAR GRIP (z = +1.18 .. +0.15)
	------------------------------------------------------------------------
	if isBaitcaster then
		-- Slotted offshore Gimbal Butt Cap (Coral Pink + Metallic Silver ring)
		attachPart(root, makeVoxelPart("ButtGimbal", Vector3.new(0.42, 0.42, 0.24), theme.buttColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, buttZ), parent, anchored)
		attachPart(root, makeVoxelPart("ButtGimbalSlot", Vector3.new(0.44, 0.14, 0.14), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, 0, buttZ + 0.08), parent, anchored)
		attachPart(root, makeVoxelPart("ButtCollar", Vector3.new(0.44, 0.44, 0.10), theme.wrapColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, buttZ - 0.16), parent, anchored)
	elseif theme.buttMat == Enum.Material.Metal then
		-- Weighted Brass/Gold pommel butt cap (CaptainRod / GoldenBrickRod)
		attachPart(root, makeVoxelPart("ButtPommel", Vector3.new(0.46, 0.46, 0.26), theme.buttColor, Enum.Material.Metal, anchored, 0.14), CFrame.new(0, 0, buttZ), parent, anchored)
		attachPart(root, makeVoxelPart("ButtTrim", Vector3.new(0.48, 0.48, 0.10), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, buttZ - 0.17), parent, anchored)
	else
		-- Classic rounded rubber/metal butt cap (Wooden Pier / Teal Spinner / Prismatic Index)
		attachPart(root, makeVoxelPart("ButtCap", Vector3.new(0.42, 0.42, 0.22), theme.buttColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, buttZ), parent, anchored)
		attachPart(root, makeVoxelPart("ButtRing", Vector3.new(0.44, 0.44, 0.09), theme.ferruleColor, theme.ferruleMat, anchored), CFrame.new(0, 0, buttZ - 0.15), parent, anchored)
	end

	if isSplit then
		-- Teal Spinner Split-Grip: compact rear butt foam -> sleek exposed Slate Carbon stem -> contoured mid EVA grip!
		attachPart(root, makeVoxelPart("SplitRearFoam", Vector3.new(0.38, 0.38, 0.34), theme.gripColorA, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, 0.88), parent, anchored)
		attachPart(root, makeVoxelPart("SplitCarbonStem", Vector3.new(0.22, 0.22, 0.56), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, 0.44), parent, anchored)
		attachPart(root, makeVoxelPart("SplitMidGrip", Vector3.new(0.38, 0.38, 0.42), theme.gripColorA, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, -0.02), parent, anchored)
		attachPart(root, makeVoxelPart("SplitMintRing", Vector3.new(0.40, 0.40, 0.08), theme.wrapColor, Enum.Material.Neon, anchored), CFrame.new(0, 0, 0.19), parent, anchored)
	else
		-- Full contoured sculpted rear grip with alternating grain / masonry-brick bands!
		for i = 0, 4 do
			local z = 0.92 - i * 0.20
			local w = 0.40 - i * 0.01
			local col = if (i % 2 == 0) then theme.gripColorA else theme.gripColorB
			attachPart(root, makeVoxelPart("GripSeg_" .. i, Vector3.new(w, w, 0.19), col, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, z), parent, anchored)
		end
		-- Signature decorative thread wrap band (Seafoam-Teal on Wooden Pier, Sea Foam White on Coral, Navy/Gold on Captain, Gold on Brick, Teal on Prismatic!)
		attachPart(root, makeVoxelPart("DecorWrapA", Vector3.new(0.39, 0.39, 0.18), theme.wrapColor, if isPrismatic then Enum.Material.Neon else Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, -0.08), parent, anchored)
		attachPart(root, makeVoxelPart("DecorWrapB", Vector3.new(0.41, 0.41, 0.07), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, -0.19), parent, anchored)
	end

	------------------------------------------------------------------------
	-- 2. REEL SEAT, LOCKING COLLARS & FOREGRIP (z = -0.25 .. -1.05)
	------------------------------------------------------------------------
	local seatZ = -0.56
	local seatMat = theme.seatMat or Enum.Material.Metal
	attachPart(root, makeVoxelPart("SeatNutBack", Vector3.new(0.44, 0.44, 0.12), theme.seatColor, seatMat, anchored, 0.12), CFrame.new(0, 0, seatZ + 0.28), parent, anchored)
	attachPart(root, makeVoxelPart("SeatBarrel", Vector3.new(0.36, 0.36, 0.46), theme.seatColor, seatMat, anchored, 0.10), CFrame.new(0, 0, seatZ), parent, anchored)
	attachPart(root, makeVoxelPart("SeatNutFront", Vector3.new(0.44, 0.44, 0.12), theme.seatColor, seatMat, anchored, 0.12), CFrame.new(0, 0, seatZ - 0.28), parent, anchored)

	-- Foregrip ahead of reel seat
	attachPart(root, makeVoxelPart("ForegripA", Vector3.new(0.36, 0.36, 0.24), theme.gripColorA, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, -0.98), parent, anchored)
	local foreCollar = attachPart(root, makeVoxelPart("ForegripCollar", Vector3.new(0.38, 0.38, 0.10), theme.ferruleColor, theme.ferruleMat, anchored, 0.12), CFrame.new(0, 0, -1.14), parent, anchored)
	local auraBaseAtt: Attachment? = nil
	if isPrismatic then
		local att = Instance.new("Attachment")
		att.Name = "AuraBase"
		att.Parent = foreCollar
		auraBaseAtt = att
	end

	------------------------------------------------------------------------
	-- 3. HANDCRAFTED SPINNING OR TOP-MOUNTED BAITCASTER REEL!
	------------------------------------------------------------------------
	local lineMat = if theme.reelLineNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if isBaitcaster then
		-- Under-seat Trigger Finger Hook (classic offshore casting rod!)
		attachPart(root, makeVoxelPart("CastingTrigger", Vector3.new(0.14, 0.34, 0.16), theme.seatColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, -0.28, seatZ + 0.06) * CFrame.Angles(math.rad(-22), 0, 0), parent, anchored)

		-- TOP-MOUNTED Coral Pink & Strike Orange Heavy Baitcaster Reel (+Y above seat!)
		local ry = 0.42
		attachPart(root, makeVoxelPart("BaitcasterFoot", Vector3.new(0.24, 0.14, 0.44), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, 0.22, seatZ), parent, anchored)
		-- Left & right sculpted Coral side plates
		attachPart(root, makeVoxelPart("ReelPlateL", Vector3.new(0.22, 0.56, 0.62), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(-0.28, ry, seatZ), parent, anchored)
		attachPart(root, makeVoxelPart("ReelPlateR", Vector3.new(0.22, 0.56, 0.62), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(0.28, ry, seatZ), parent, anchored)
		-- Orange top bridge & thumb bar
		attachPart(root, makeVoxelPart("ReelBridge", Vector3.new(0.46, 0.14, 0.32), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, ry + 0.24, seatZ - 0.08), parent, anchored)
		-- Exposed metallic spool & Sea Foam White braided line core
		attachPart(root, makeVoxelPart("ReelSpoolCore", Vector3.new(0.36, 0.36, 0.36), theme.reelLine, lineMat, anchored), CFrame.new(0, ry, seatZ - 0.04), parent, anchored)
		attachPart(root, makeVoxelPart("ReelSpoolFrame", Vector3.new(0.42, 0.12, 0.42), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, ry - 0.20, seatZ - 0.04), parent, anchored)
		-- Star drag wheel + TWIN-KNOB POWER CRANK HANDLE on +X!
		attachPart(root, makeVoxelPart("StarDrag", Vector3.new(0.10, 0.30, 0.30), theme.wrapAccent, Enum.Material.Metal, anchored), CFrame.new(0.42, ry, seatZ + 0.04), parent, anchored)
		attachPart(root, makeVoxelPart("PowerCrankBar", Vector3.new(0.10, 0.12, 0.86), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0.50, ry, seatZ + 0.04) * CFrame.Angles(math.rad(28), 0, 0), parent, anchored)
		attachPart(root, makeVoxelPart("PowerKnobA", Vector3.new(0.22, 0.22, 0.24), Color3.fromRGB(46, 52, 62), Enum.Material.SmoothPlastic, anchored), CFrame.new(0.58, ry + 0.22, seatZ - 0.30), parent, anchored)
		attachPart(root, makeVoxelPart("PowerKnobACap", Vector3.new(0.24, 0.14, 0.14), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0.62, ry + 0.22, seatZ - 0.30), parent, anchored)
		attachPart(root, makeVoxelPart("PowerKnobB", Vector3.new(0.22, 0.22, 0.24), Color3.fromRGB(46, 52, 62), Enum.Material.SmoothPlastic, anchored), CFrame.new(0.58, ry - 0.22, seatZ + 0.38), parent, anchored)
		attachPart(root, makeVoxelPart("PowerKnobBCap", Vector3.new(0.24, 0.14, 0.14), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0.62, ry - 0.22, seatZ + 0.38), parent, anchored)
	else
		-- UNDER-MOUNTED (-Y) Heavy-Duty Handcrafted Spinning Reel (Wooden Pier / Teal / Captain / Golden Brick / Prismatic)!
		local ry = -0.68
		local rz = seatZ - 0.04
		-- Curved reel stem attaching cleanly beneath the seat
		attachPart(root, makeVoxelPart("ReelStem", Vector3.new(0.14, 0.44, 0.18), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, -0.34, seatZ + 0.06) * CFrame.Angles(math.rad(16), 0, 0), parent, anchored)
		-- Main sculpted gear housing & rear drag cap
		attachPart(root, makeVoxelPart("ReelBody", Vector3.new(0.38, 0.42, 0.56), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, ry, rz + 0.16), parent, anchored)
		attachPart(root, makeVoxelPart("ReelDragCap", Vector3.new(0.24, 0.24, 0.16), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, ry - 0.04, rz + 0.48), parent, anchored)
		-- Front flanged spool + wound Seafoam/Mint/Gold line core + bail arch!
		attachPart(root, makeVoxelPart("SpoolFlangeBack", Vector3.new(0.46, 0.46, 0.10), theme.reelMetal, Enum.Material.Metal, anchored, 0.14), CFrame.new(0, ry + 0.04, rz - 0.14), parent, anchored)
		attachPart(root, makeVoxelPart("SpoolLine", Vector3.new(0.38, 0.38, 0.28), theme.reelLine, lineMat, anchored), CFrame.new(0, ry + 0.04, rz - 0.30), parent, anchored)
		attachPart(root, makeVoxelPart("SpoolFlangeFront", Vector3.new(0.44, 0.44, 0.10), theme.reelMetal, Enum.Material.Metal, anchored, 0.14), CFrame.new(0, ry + 0.04, rz - 0.46), parent, anchored)
		attachPart(root, makeVoxelPart("BailWire", Vector3.new(0.50, 0.07, 0.34), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, ry + 0.26, rz - 0.24), parent, anchored)
		-- Offset crank arm + ergonomic paddle knob on +X side!
		attachPart(root, makeVoxelPart("CrankHub", Vector3.new(0.16, 0.18, 0.18), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0.24, ry, rz + 0.16), parent, anchored)
		attachPart(root, makeVoxelPart("CrankArm", Vector3.new(0.08, 0.42, 0.10), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0.34, ry - 0.16, rz + 0.22) * CFrame.Angles(math.rad(-22), 0, 0), parent, anchored)
		attachPart(root, makeVoxelPart("CrankKnob", Vector3.new(0.22, 0.16, 0.18), theme.buttColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0.44, ry - 0.34, rz + 0.28), parent, anchored)
	end

	------------------------------------------------------------------------
	-- 4. 4-STAGE TAPERED ROD BLANK + FERRULES + 4 STEPPED LINE GUIDES!
	------------------------------------------------------------------------
	local totalBlankLen = math.max(4.4, rodInfo.length)
	local segLens = {
		totalBlankLen * 0.30,
		totalBlankLen * 0.27,
		totalBlankLen * 0.23,
		totalBlankLen * 0.20,
	}
	local segWidths = { 0.24, 0.19, 0.145, 0.105 }
	local segPitchDeg = { 1.5, 2.2, 3.0, 4.0 } -- Crisp sleek straight-taper silhouette with subtle ~10.7 deg tip bow matching all 6 blueprints!
	local guideDirY = if theme.guidesOnTop then 1 else -1
	local glowGuides = (rodLevel >= 4)

	local curCF = CFrame.new(0, 0, -1.18)
	local prismCycle = {
		Color3.fromRGB(224, 238, 252), -- Ice Pearl
		Color3.fromRGB(108, 232, 255), -- Prism Cyan
		Color3.fromRGB(204, 152, 255), -- Prism Violet
		Color3.fromRGB(142, 248, 224), -- Prism Mint
	}

	for sIdx = 1, 4 do
		local sLen = segLens[sIdx]
		local sW = segWidths[sIdx]
		local pitch = math.rad(segPitchDeg[sIdx])
		local segStart = curCF * CFrame.Angles(pitch, 0, 0)

		-- Split each stage into 2 crisp voxel grain/pattern sub-bands so wood grain, terracotta bricks, & prismatic facets really pop!
		for sub = 0, 1 do
			local subLen = sLen * 0.505
			local subCenter = segStart * CFrame.new(0, 0, -(sub * sLen * 0.5 + subLen * 0.5))
			local col: Color3
			local mat: Enum.Material = Enum.Material.SmoothPlastic
			if isPrismatic then
				local pIdx = ((sIdx - 1) * 2 + sub) % #prismCycle + 1
				col = prismCycle[pIdx]
				mat = if (pIdx == 2 or pIdx == 3) then Enum.Material.Neon else Enum.Material.SmoothPlastic
			elseif sIdx <= 2 then
				col = if (sub == 0) then theme.blankLowerA else theme.blankLowerB
			else
				col = if (sub == 0) then theme.blankUpperA else theme.blankUpperB
				if theme.blankUpperMat then
					mat = theme.blankUpperMat
				end
			end
			local blankPart = attachPart(
				root,
				makeVoxelPart(string.format("Blank_%d_%d", sIdx, sub), Vector3.new(sW, sW, subLen), col, mat, anchored),
				subCenter,
				parent,
				anchored
			)
			if isPrismatic and mat == Enum.Material.Neon then
				CollectionService:AddTag(blankPart, "PrismaticRodNeon")
			end
			-- Lv.4+ secondary mid-blank shimmer aura (stage 3)
			if sIdx == 3 and sub == 0 and (rodLevel >= 4 or isGold or isPrismatic) then
				local midAura = Instance.new("ParticleEmitter")
				midAura.Name = "RodBlankShimmer"
				midAura.Color = ColorSequence.new(theme.sparkleColorA or theme.glowColor, theme.sparkleColorB or Color3.fromRGB(255, 252, 224))
				midAura.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.16),
					NumberSequenceKeypoint.new(1, 0),
				})
				midAura.Lifetime = NumberRange.new(0.35, 0.70)
				midAura.Rate = if rodLevel >= 5 then 10 elseif rodLevel >= 4 then 6 else 4
				midAura.Speed = NumberRange.new(0.3, 1.0)
				midAura.SpreadAngle = Vector2.new(180, 180)
				midAura.LightEmission = 0.85
				midAura.Parent = blankPart
			end
		end

		-- Ferrule joint collar at end of stages 1..3
		local segEnd = segStart * CFrame.new(0, 0, -sLen)
		if sIdx < 4 then
			attachPart(
				root,
				makeVoxelPart("Ferrule_" .. sIdx, Vector3.new(sW + 0.055, sW + 0.055, 0.14), theme.ferruleColor, theme.ferruleMat, anchored, 0.12),
				segEnd,
				parent,
				anchored
			)
		end

		-- Stepped Line Guide near the upper portion of each blank stage!
		local guideCF = segStart * CFrame.new(0, 0, -sLen * 0.78)
		local ringScale = 1.15 - (sIdx - 1) * 0.22
		buildLineGuide(root, parent, anchored, "Guide_" .. sIdx, guideCF, guideDirY, ringScale, theme, isBaitcaster, glowGuides)

		curCF = segEnd
	end

	------------------------------------------------------------------------
	-- 5. REINFORCED TIP-TOP GUIDE (`Tip` + `RodTip` Attachment for Fishing Line!)
	------------------------------------------------------------------------
	local tipGlow = (rodLevel >= 3) or isGold or isPrismatic
	local tipMat = if tipGlow then Enum.Material.Neon else (theme.ferruleMat or Enum.Material.Metal)
	local tipCol = if rodLevel >= 3 then theme.glowColor else theme.tipColor

	-- Metal sleeve capping the rod tip
	attachPart(
		root,
		makeVoxelPart("TipSleeve", Vector3.new(0.14, 0.14, 0.22), theme.tipColor, Enum.Material.Metal, anchored, 0.15),
		curCF * CFrame.new(0, 0, -0.06),
		parent,
		anchored
	)

	-- Required `Tip` Part + `RodTip` Attachment (used by EffectsController.getRodTipAttachment!)
	local tipPart = makeVoxelPart("Tip", Vector3.new(0.20, 0.20, 0.20), tipCol, tipMat, anchored, 0.1)
	attachPart(root, tipPart, curCF * CFrame.new(0, guideDirY * 0.07, -0.22), parent, anchored)
	if isPrismatic then
		CollectionService:AddTag(tipPart, "PrismaticRodNeon")
	end

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTip"
	tipAtt.Position = Vector3.new(0, 0, -0.08)
	tipAtt.Parent = tipPart

	-- Soft luminous PointLight on high-tier rods (Captain/Golden/Prismatic) OR any rod Lv.3+
	local hasTipLight = (rodLevel >= 3) or (rodInfo.order >= 4)
	if hasTipLight then
		local pl = Instance.new("PointLight")
		pl.Name = "RodTipGlow"
		pl.Color = theme.glowColor
		pl.Brightness = if isPrismatic then 2.2 elseif rodLevel >= 5 then 1.45 elseif rodInfo.order >= 5 then 1.2 else 0.85
		pl.Range = (if isPrismatic then 18 else (theme.tipLightRange or 8)) + (rodLevel - 1) * 1.2
		pl.Parent = tipPart
		if isPrismatic then
			CollectionService:AddTag(pl, "PrismaticRodLight")
		end
	end

	-- UNIQUE ENDGAME GLOWING FX SUITE FOR PRISMATIC INDEX ROD:
	-- 1. Luminous Prismatic Blank Energy Aura Beam wrapping the shaft
	-- 2. 3 Large Floating Orbiting Neon Prism Shards (Motor6D helix animated at 60 FPS on client!)
	-- 3. Prominent Spinning Prismatic Crystal Tip Halo Ring
	-- 4. Rising Iridescent Aura Motes along the rod shaft
	if isPrismatic then
		if auraBaseAtt then
			local auraBeam = Instance.new("Beam")
			auraBeam.Name = "PrismaticBlankAura"
			auraBeam.Attachment0 = auraBaseAtt
			auraBeam.Attachment1 = tipAtt
			auraBeam.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(92, 238, 255)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(214, 128, 255)),
				ColorSequenceKeypoint.new(0.70, Color3.fromRGB(118, 252, 212)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 96)),
			})
			auraBeam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(0.5, 0.24),
				NumberSequenceKeypoint.new(1, 0.30),
			})
			auraBeam.Width0 = 0.54
			auraBeam.Width1 = 0.36
			auraBeam.LightEmission = 1
			auraBeam.FaceCamera = true
			auraBeam.Parent = tipPart
		end

		-- 3 Large Floating Orbiting Neon Prism Crystal Shards along the upper blank & tip!
		local shardColors = {
			Color3.fromRGB(96, 240, 255),
			Color3.fromRGB(216, 132, 255),
			Color3.fromRGB(255, 224, 96),
		}
		for sIdx = 1, 3 do
			local zDist = -(2.8 + sIdx * 2.15)
			local baseOff = CFrame.new(0, 0.15 * sIdx, zDist)
			local shard = makeVoxelPart(
				"PrismaticOrbitShard_" .. tostring(sIdx),
				Vector3.new(0.32, 0.68, 0.32),
				shardColors[sIdx],
				Enum.Material.Neon,
				anchored
			)
			shard.CFrame = root.CFrame * baseOff * CFrame.new(0.92, 0, 0) * CFrame.Angles(math.rad(35), 0, math.rad(45))
			shard.Parent = parent
			CollectionService:AddTag(shard, "PrismaticRodNeon")

			if not anchored then
				local j = Instance.new("Motor6D")
				j.Name = "PrismaticOrbitJoint_" .. tostring(sIdx)
				j.Part0 = root
				j.Part1 = shard
				j.C0 = baseOff * CFrame.new(0.92, 0, 0) * CFrame.Angles(math.rad(35), 0, math.rad(45))
				j.C1 = CFrame.new()
				j:SetAttribute("BaseZ", zDist)
				j:SetAttribute("BaseY", 0.15 * sIdx)
				j:SetAttribute("ShardIndex", sIdx)
				j.Parent = root
				CollectionService:AddTag(j, "PrismaticOrbitShard")
			end
		end

		-- Prominent Spinning Glowing Crystal Tip Halo Ring (4 Neon crystal arcs welded to a Motor6D hub!)
		local haloHub = makeVoxelPart("PrismaticTipHalo", Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, anchored)
		haloHub.Transparency = 1
		local haloRestCF = curCF * CFrame.new(0, guideDirY * 0.07, -0.22)
		haloHub.CFrame = root.CFrame * haloRestCF
		haloHub.Parent = parent
		local haloRadius = 0.78
		for hIdx = 1, 4 do
			local ang = math.rad((hIdx - 1) * 90)
			local gem = makeVoxelPart(
				"PrismaticHaloGem_" .. tostring(hIdx),
				Vector3.new(0.56, 0.16, 0.16),
				if hIdx % 2 == 1 then Color3.fromRGB(108, 242, 255) else Color3.fromRGB(224, 146, 255),
				Enum.Material.Neon,
				anchored
			)
			gem.CFrame = haloHub.CFrame * CFrame.Angles(0, 0, ang) * CFrame.new(0, haloRadius, 0)
			gem.Parent = parent
			CollectionService:AddTag(gem, "PrismaticRodNeon")
			if not anchored then
				local w = Instance.new("WeldConstraint")
				w.Part0 = haloHub
				w.Part1 = gem
				w.Parent = gem
			end
		end
		if not anchored then
			local haloJoint = Instance.new("Motor6D")
			haloJoint.Name = "PrismaticHaloJoint"
			haloJoint.Part0 = tipPart
			haloJoint.Part1 = haloHub
			haloJoint.C0 = CFrame.new()
			haloJoint.C1 = CFrame.new()
			haloJoint.Parent = tipPart
			CollectionService:AddTag(haloJoint, "PrismaticTipHalo")
		end

		-- Rising iridescent aura motes drifting off the rod shaft
		local motes = Instance.new("ParticleEmitter")
		motes.Name = "PrismaticAuraMotes"
		motes.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 240, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(216, 132, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 232, 112)),
		})
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.6, 0.18),
			NumberSequenceKeypoint.new(1, 0),
		})
		motes.Lifetime = NumberRange.new(0.55, 1.05)
		motes.Rate = 14
		motes.Speed = NumberRange.new(0.8, 2.0)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.LightEmission = 1
		motes.Parent = tipPart
	end

	-- Tier-signature & upgrade-scaled tip particles (TealSpinner+, CaptainRod, GoldenBrickRod, PrismaticIndexRod, or any rod Lv.3+)
	local sparkleRate = theme.baseSparkles or 0
	if rodLevel >= 3 then
		sparkleRate += (rodLevel - 2) * 4
	end
	if rodLevel >= 5 then
		sparkleRate = math.max(sparkleRate + 4, 14)
	end
	if sparkleRate > 0 then
		local colA = theme.sparkleColorA or theme.glowColor
		local colB = theme.sparkleColorB or Color3.fromRGB(255, 250, 224)
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "RodMasterySparkles"
		if isPrismatic then
			sparkles.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(112, 240, 255)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(216, 148, 255)),
				ColorSequenceKeypoint.new(0.70, Color3.fromRGB(142, 248, 224)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 244, 178)),
			})
		else
			sparkles.Color = ColorSequence.new(colA, colB)
		end
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if rodLevel >= 5 or isPrismatic then 0.34 else 0.22),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Lifetime = NumberRange.new(0.42, 0.88)
		sparkles.Rate = sparkleRate
		sparkles.Speed = NumberRange.new(0.8, 2.4)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.LightEmission = 0.95
		sparkles.Parent = tipPart
	end

	-- Clean matte MagicaVoxel finish (zero black Highlight outlines!)
	local _ = includeHighlight
	return tipPart
end

-- Builds a playable held Roblox Tool for RodToolService!
function RodModelBuilder.buildRodTool(rodId: string, rodLevel: number?): Tool
	local info = RodsConfig.ById[rodId] or RodsConfig.List[1]
	local theme = RodModelBuilder.getTheme(info.id)
	local lvl = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, 5)

	local tool = Instance.new("Tool")
	tool.Name = if lvl >= 5 then (info.displayName .. " ★") elseif lvl > 1 then string.format("%s Lv.%d", info.displayName, lvl) else info.displayName
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("RodId", info.id)
	tool:SetAttribute("RodLevel", lvl)

	-- Natural right-hand grip holding right around the rear grip/reel seat pointing forward & slightly upward
	tool.GripPos = Vector3.new(0, -0.15, 0.35)
	tool.GripForward = Vector3.new(0, -0.22, -0.975).Unit
	tool.GripRight = Vector3.new(1, 0, 0)
	tool.GripUp = Vector3.new(0, 0.975, -0.22).Unit

	-- Invisible clean Handle core so GripPos is 100% consistent across all 6 rod archetypes!
	local handle = makeVoxelPart("Handle", Vector3.new(0.42, 0.42, 1.25), theme.gripColorA, Enum.Material.SmoothPlastic, false)
	handle.Transparency = 1
	handle.Parent = tool

	assembleRod(handle, tool, info, theme, lvl, false, true)
	return tool
end

-- Builds an anchored 3D Model for Studio Showcase or Shop Preview!
function RodModelBuilder.buildShowcaseModel(rodId: string, rodLevel: number?, includeHighlight: boolean?): Model
	local info = RodsConfig.ById[rodId] or RodsConfig.List[1]
	local theme = RodModelBuilder.getTheme(info.id)
	local lvl = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, 5)

	local model = Instance.new("Model")
	model.Name = info.id
	model:SetAttribute("RodId", info.id)
	model:SetAttribute("RodLevel", lvl)

	local core = makeVoxelPart("Handle", Vector3.new(0.42, 0.42, 1.25), theme.gripColorA, Enum.Material.SmoothPlastic, true)
	core.Transparency = 1
	core.CFrame = CFrame.new(0, 0, 0)
	core.Parent = model
	model.PrimaryPart = core

	assembleRod(core, model, info, theme, lvl, true, includeHighlight ~= false)
	return model
end

return RodModelBuilder
