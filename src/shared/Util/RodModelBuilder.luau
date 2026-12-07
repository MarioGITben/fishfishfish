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

-- Snug palm-centered right-hand grip wrapping right behind the reel seat / mid-grip across all 6 rod archetypes
RodModelBuilder.ROD_GRIP_POS = Vector3.new(0, -0.02, -0.22)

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

export type EnergyPalette = {
	core: Color3,
	mid: Color3,
	midB: Color3,
	outer: Color3,
	accent: Color3,
}

local ENERGY_PALETTES: { [string]: EnergyPalette } = {
	-- StarterRod (Lv.3+): Clean crisp white-seafoam star glint & warm harbor gold
	StarterRod = {
		core = Color3.fromRGB(255, 255, 248),
		mid = Color3.fromRGB(118, 246, 224),
		midB = Color3.fromRGB(255, 226, 132),
		outer = Color3.fromRGB(36, 128, 162),
		accent = Color3.fromRGB(255, 232, 148),
	},
	-- TealSpinner (Ref top-right: Electric Blue Star-Wisp Orb!)
	TealSpinner = {
		core = Color3.fromRGB(244, 255, 255),
		mid = Color3.fromRGB(56, 232, 255),
		midB = Color3.fromRGB(72, 168, 255),
		outer = Color3.fromRGB(26, 62, 212),
		accent = Color3.fromRGB(168, 252, 255),
	},
	-- CoralStriker (Ref right-middle: Fiery Solar/Coral Plasma Meteor!)
	CoralStriker = {
		core = Color3.fromRGB(255, 252, 224),
		mid = Color3.fromRGB(255, 132, 54),
		midB = Color3.fromRGB(255, 86, 142),
		outer = Color3.fromRGB(196, 28, 86),
		accent = Color3.fromRGB(255, 214, 72),
	},
	-- CaptainRod (Ref top-left & bottom-center: Storm Lightning Bolt & Electric Plasma Sphere!)
	CaptainRod = {
		core = Color3.fromRGB(246, 252, 255),
		mid = Color3.fromRGB(72, 192, 255),
		midB = Color3.fromRGB(255, 214, 64),
		outer = Color3.fromRGB(32, 52, 186),
		accent = Color3.fromRGB(255, 232, 112),
	},
	-- GoldenBrickRod (Ref bottom-right: Radiant Solar Comet & Flame Corona!)
	GoldenBrickRod = {
		core = Color3.fromRGB(255, 255, 238),
		mid = Color3.fromRGB(255, 206, 48),
		midB = Color3.fromRGB(255, 142, 34),
		outer = Color3.fromRGB(214, 68, 22),
		accent = Color3.fromRGB(255, 246, 168),
	},
	-- PrismaticIndexRod (Ref top-right magenta/cyan plasma sphere + cosmic star comet + violet tendrils!)
	PrismaticIndexRod = {
		core = Color3.fromRGB(255, 255, 255),
		mid = Color3.fromRGB(78, 240, 255),
		midB = Color3.fromRGB(228, 88, 255),
		outer = Color3.fromRGB(74, 34, 188),
		accent = Color3.fromRGB(255, 224, 96),
	},
}

function RodModelBuilder.getTheme(rodId: string): RodTheme
	return THEMES[rodId] or THEMES.StarterRod
end

function RodModelBuilder.getEnergyPalette(rodId: string): EnergyPalette
	return ENERGY_PALETTES[rodId] or ENERGY_PALETTES.StarterRod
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
	local auraBaseAttB: Attachment? = nil
	local wantsShaftRibbon = isPrismatic or isGold or (rodLevel >= 4) or (rodInfo.order >= 4 and rodLevel >= 3)
	if wantsShaftRibbon then
		-- Keep local +X perpendicular to the -Z rod shaft (+45 deg / -45 deg roll) so CurveSize0/1 weave a true 3D double-helix!
		local att = Instance.new("Attachment")
		att.Name = "AuraBase"
		att.CFrame = CFrame.new(0, 0.04, -0.05) * CFrame.Angles(0, 0, math.rad(45))
		att.Parent = foreCollar
		auraBaseAtt = att

		local attB = Instance.new("Attachment")
		attB.Name = "AuraBaseB"
		attB.CFrame = CFrame.new(0, 0.04, -0.05) * CFrame.Angles(0, 0, math.rad(-45))
		attB.Parent = foreCollar
		auraBaseAttB = attB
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

	local segBlankCFs: { CFrame } = {}
	local segBlankParts: { BasePart } = {}
	local bodyEp = RodModelBuilder.getEnergyPalette(rodInfo.id)

	for sIdx = 1, 4 do
		local sLen = segLens[sIdx]
		local sW = segWidths[sIdx]
		local pitch = math.rad(segPitchDeg[sIdx])
		local segStart = curCF * CFrame.Angles(pitch, 0, 0)
		local segMidCF = segStart * CFrame.new(0, 0, -sLen * 0.5)
		table.insert(segBlankCFs, segMidCF)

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
			if sub == 0 then
				table.insert(segBlankParts, blankPart)
			end
			if isPrismatic and mat == Enum.Material.Neon then
				CollectionService:AddTag(blankPart, "PrismaticRodNeon")
			end
			-- Unique Full-Body Anime Energy Glow Sleeve wrapping every blank segment (not just the tip!)
			local wantsBodyJacket = (rodInfo.order >= 2) or (sIdx >= 3) or (rodLevel >= 2)
			if wantsBodyJacket then
				local segFrac = ((sIdx - 1) * 2 + sub + 0.5) / 8
				local glowPad = if isPrismatic then 0.085 elseif isGold then 0.075 elseif rodInfo.order >= 3 then 0.062 else 0.048
				local jacket = Instance.new("Part")
				jacket.Name = string.format("BodyAuraJacket_%d_%d", sIdx, sub)
				jacket.Size = Vector3.new(sW + glowPad, sW + glowPad, subLen * 0.96)
				jacket.Color = if (sub == 0) then bodyEp.mid else bodyEp.midB
				jacket.Material = Enum.Material.Neon
				local baseT = if isPrismatic then 0.44 elseif isGold then 0.48 elseif rodInfo.order == 4 then 0.52 elseif rodInfo.order == 3 then 0.54 elseif rodInfo.order == 2 then 0.58 else 0.72
				jacket.Transparency = baseT
				jacket.TopSurface = Enum.SurfaceType.Smooth
				jacket.BottomSurface = Enum.SurfaceType.Smooth
				jacket.Anchored = anchored
				jacket.CanCollide = false
				jacket.CanQuery = false
				jacket.CanTouch = false
				jacket.Massless = not anchored
				jacket.CastShadow = false
				attachPart(root, jacket, subCenter, parent, anchored)
				jacket:SetAttribute("SegmentFrac", segFrac)
				jacket:SetAttribute("BaseTrans", baseT)
				jacket:SetAttribute("RodId", rodInfo.id)
				jacket:SetAttribute("IsPrismatic", isPrismatic)
				CollectionService:AddTag(jacket, "RodBodyGlow")
			end
			-- Stylized flowing mid-blank energy wisps (TealSpinner+ or Lv.3+; restrained rate on anchored Showcase pedestals!)
			if sIdx == 3 and sub == 0 and (rodLevel >= 3 or rodInfo.order >= 2) then
				local ep = RodModelBuilder.getEnergyPalette(rodInfo.id)
				local wisp = Instance.new("ParticleEmitter")
				wisp.Name = "RodEnergyWisps"
				wisp.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, ep.core),
					ColorSequenceKeypoint.new(0.32, ep.mid),
					ColorSequenceKeypoint.new(0.72, ep.midB),
					ColorSequenceKeypoint.new(1, ep.outer),
				})
				wisp.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.08),
					NumberSequenceKeypoint.new(0.25, if isPrismatic or rodLevel >= 5 then 0.24 else 0.17),
					NumberSequenceKeypoint.new(1, 0),
				})
				wisp.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.25),
					NumberSequenceKeypoint.new(0.65, 0.45),
					NumberSequenceKeypoint.new(1, 1),
				})
				wisp.Squash = NumberSequence.new(0.45)
				wisp.Lifetime = NumberRange.new(0.38, 0.72)
				local baseRate = if isPrismatic then 10 elseif isGold then 8 elseif rodInfo.order >= 4 then 6 else 4
				if rodLevel >= 4 then
					baseRate += (rodLevel - 3) * 3
				end
				wisp.Rate = if anchored then math.max(2, math.floor(baseRate * 0.45)) else baseRate
				wisp.Speed = NumberRange.new(0.4, 1.3)
				wisp.Drag = 3.2
				wisp.Acceleration = Vector3.new(0, 3.2, 0)
				wisp.SpreadAngle = Vector2.new(180, 180)
				wisp.LightEmission = 0.95
				wisp.Parent = blankPart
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

	------------------------------------------------------------------------
	-- 6. STYLIZED NON-VOXEL ENERGY VFX SUITE (Layered White-Hot Core,
	--    Curved Tapered Energy Ribbons, Crackling Plasma Arcs & 4-Point Star Flare!)
	------------------------------------------------------------------------
	local ep = RodModelBuilder.getEnergyPalette(rodInfo.id)

	-- Soft luminous PointLight on high-tier rods (TealSpinner+ Lv.3, Captain+, Golden, Prismatic) OR any rod Lv.3+
	local hasTipLight = (rodLevel >= 3) or (rodInfo.order >= 3)
	if hasTipLight then
		local pl = Instance.new("PointLight")
		pl.Name = "RodTipGlow"
		pl.Color = ep.mid
		pl.Brightness = if isPrismatic then 2.1 elseif rodLevel >= 5 then 1.55 elseif isGold then 1.35 elseif rodInfo.order >= 4 then 1.05 else 0.78
		pl.Range = (if isPrismatic then 18 else (theme.tipLightRange or 8)) + (rodLevel - 1) * 1.2
		pl.Shadows = false
		pl.Parent = tipPart
		if isPrismatic then
			CollectionService:AddTag(pl, "PrismaticRodLight")
		end
	end

	-- A. Smooth Layered Non-Voxel Tip Plasma Orb (White-Hot Core Ball + Translucent Outer Energy Halo Ball!)
	local hasTipOrb = (rodInfo.order >= 2) or (rodLevel >= 3)
	if hasTipOrb then
		local coreDiam = if isPrismatic then 0.30 elseif isGold then 0.27 elseif rodInfo.order >= 4 then 0.24 else 0.20
		coreDiam += (rodLevel - 1) * 0.015
		local coreBall = Instance.new("Part")
		coreBall.Name = "TipEnergyCore"
		coreBall.Shape = Enum.PartType.Ball
		coreBall.Size = Vector3.new(coreDiam, coreDiam, coreDiam)
		coreBall.Color = ep.core
		coreBall.Material = Enum.Material.Neon
		coreBall.Transparency = 0.05
		coreBall.TopSurface = Enum.SurfaceType.Smooth
		coreBall.BottomSurface = Enum.SurfaceType.Smooth
		coreBall.Anchored = anchored
		coreBall.CanCollide = false
		coreBall.CanQuery = false
		coreBall.CanTouch = false
		coreBall.Massless = not anchored
		coreBall.CastShadow = false
		attachPart(tipPart, coreBall, CFrame.new(0, 0, -0.10), parent, anchored)
		coreBall:SetAttribute("BaseDiam", coreDiam)
		CollectionService:AddTag(coreBall, "RodTipCore")

		local haloDiam = coreDiam * (if isPrismatic then 2.35 elseif isGold then 2.15 else 1.95)
		local haloBall = Instance.new("Part")
		haloBall.Name = "TipEnergyHalo"
		haloBall.Shape = Enum.PartType.Ball
		haloBall.Size = Vector3.new(haloDiam, haloDiam, haloDiam)
		haloBall.Color = ep.mid
		haloBall.Material = Enum.Material.Neon
		haloBall.Transparency = if isPrismatic then 0.56 else 0.64
		haloBall.TopSurface = Enum.SurfaceType.Smooth
		haloBall.BottomSurface = Enum.SurfaceType.Smooth
		haloBall.Anchored = anchored
		haloBall.CanCollide = false
		haloBall.CanQuery = false
		haloBall.CanTouch = false
		haloBall.Massless = not anchored
		haloBall.CastShadow = false
		attachPart(tipPart, haloBall, CFrame.new(0, 0, -0.10), parent, anchored)
		haloBall:SetAttribute("BaseDiam", haloDiam)
		haloBall:SetAttribute("IsPrismatic", isPrismatic)
		CollectionService:AddTag(haloBall, "RodTipHalo")
		if isPrismatic then
			CollectionService:AddTag(haloBall, "PrismaticRodNeon")
		end
	end

	-- B. Crisp Rotating 4-Point Stylized Star Flare at Rod Tip (Ref: top-right blue star & cosmic comet flare!)
	local hasStarFlare = isPrismatic or isGold or (rodInfo.order >= 4) or (rodInfo.order >= 2 and rodLevel >= 3) or (rodLevel >= 5)
	if hasStarFlare then
		local flareStuds = if isPrismatic then 2.65 elseif isGold then 2.25 elseif rodInfo.order >= 4 then 1.95 else 1.55
		flareStuds += (rodLevel - 1) * 0.14
		local flareGui = Instance.new("BillboardGui")
		flareGui.Name = "RodStarFlare"
		flareGui.Size = UDim2.fromScale(flareStuds, flareStuds)
		flareGui.StudsOffsetWorldSpace = Vector3.new(0, 0, 0)
		flareGui.LightInfluence = 0
		flareGui.MaxDistance = 90
		flareGui.AlwaysOnTop = false
		flareGui.Parent = tipPart
		flareGui:SetAttribute("BaseSize", flareStuds)
		flareGui:SetAttribute("IsPrismatic", isPrismatic)
		flareGui:SetAttribute("RodId", rodInfo.id)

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
				NumberSequenceKeypoint.new(0.28, 0.35),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.72, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = bar
		end

		-- Outer vibrant colored aura rays (horizontal & vertical)
		makeSpike("AuraH", 0.96, 0.13, 0, ep.mid, 0.25, 1, 0)
		makeSpike("AuraV", 0.13, 0.96, 0, ep.midB, 0.25, 1, 90)
		-- Diagonal accent rays (45 / -45 deg) for rich celestial star silhouette
		if isPrismatic or isGold or rodLevel >= 4 then
			makeSpike("DiagA", 0.62, 0.08, 45, ep.accent, 0.30, 2, 0)
			makeSpike("DiagB", 0.62, 0.08, -45, ep.mid, 0.30, 2, 0)
		end
		-- Razor white-hot inner cross-flare
		makeSpike("CoreH", 0.82, 0.055, 0, ep.core, 0.0, 3, 0)
		makeSpike("CoreV", 0.055, 0.82, 0, ep.core, 0.0, 3, 90)
		-- Hot white center star bead
		local dot = Instance.new("Frame")
		dot.Name = "CoreDot"
		dot.Size = UDim2.fromScale(0.18, 0.18)
		dot.Position = UDim2.fromScale(0.5, 0.5)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundColor3 = ep.core
		dot.BackgroundTransparency = 0.05
		dot.BorderSizePixel = 0
		dot.ZIndex = 4
		dot.Parent = rootFrame
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = dot

		CollectionService:AddTag(flareGui, "RodStarFlare")
	end

	-- C. Smooth Tapered 3D Double-Helix Energy Ribbons weaving tightly around the Rod Shaft!
	if wantsShaftRibbon and auraBaseAtt then
		local auraTipAtt = Instance.new("Attachment")
		auraTipAtt.Name = "AuraTip"
		auraTipAtt.CFrame = CFrame.new(0, 0, -0.04) * CFrame.Angles(0, 0, math.rad(45))
		auraTipAtt.Parent = tipPart

		local auraTipAttB = Instance.new("Attachment")
		auraTipAttB.Name = "AuraTipB"
		auraTipAttB.CFrame = CFrame.new(0, 0, -0.04) * CFrame.Angles(0, 0, math.rad(-45))
		auraTipAttB.Parent = tipPart

		local function makeShaftRibbon(name: string, a0: Attachment, a1: Attachment, colSeq: ColorSequence, w0: number, w1: number, phaseOff: number, amp: number, speed: number)
			local b = Instance.new("Beam")
			b.Name = name
			b.Attachment0 = a0
			b.Attachment1 = a1
			b.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength = 2.0
			b.TextureSpeed = speed
			b.Color = colSeq
			b.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.0),
				NumberSequenceKeypoint.new(0.14, 0.25),
				NumberSequenceKeypoint.new(0.50, 0.12),
				NumberSequenceKeypoint.new(0.86, 0.25),
				NumberSequenceKeypoint.new(1, 1.0),
			})
			b.Width0 = w0
			b.Width1 = w1
			b.Segments = 20
			b.CurveSize0 = amp
			b.CurveSize1 = -amp
			b.LightEmission = 1
			b.LightInfluence = 0
			b.FaceCamera = true
			b:SetAttribute("RibbonPhase", phaseOff)
			b:SetAttribute("RibbonAmp", amp)
			b:SetAttribute("IsPrismatic", isPrismatic)
			b.Parent = tipPart
			CollectionService:AddTag(b, "RodEnergyRibbon")
			return b
		end

		-- Richly saturated multi-stop energy streams (vivid in both bright daytime AND Night Tide — zero milky washout!)
		local mainCol = if isPrismatic
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, ep.outer),
				ColorSequenceKeypoint.new(0.30, ep.mid),
				ColorSequenceKeypoint.new(0.65, ep.midB),
				ColorSequenceKeypoint.new(1, ep.accent),
			})
			else ColorSequence.new({
				ColorSequenceKeypoint.new(0, ep.outer),
				ColorSequenceKeypoint.new(0.45, ep.mid),
				ColorSequenceKeypoint.new(1, ep.accent),
			})

		makeShaftRibbon(
			if isPrismatic then "PrismaticBlankAura" else "RodShaftRibbonA",
			auraBaseAtt,
			auraTipAtt,
			mainCol,
			if isPrismatic then 0.22 elseif isGold then 0.18 else 0.15,
			if isPrismatic then 0.14 elseif isGold then 0.12 else 0.09,
			0,
			if isPrismatic then 0.85 else 0.62,
			2.6
		)

		-- Counter-phase orthogonal double-helix ribbon on Prismatic, GoldenBrickRod & Lv.5 MAX rods!
		if (isPrismatic or isGold or rodLevel >= 5) and auraBaseAttB then
			local secondCol = ColorSequence.new({
				ColorSequenceKeypoint.new(0, ep.midB),
				ColorSequenceKeypoint.new(0.5, ep.accent),
				ColorSequenceKeypoint.new(1, ep.mid),
			})
			makeShaftRibbon(
				if isPrismatic then "PrismaticBlankAuraB" else "RodShaftRibbonB",
				auraBaseAttB,
				auraTipAttB,
				secondCol,
				if isPrismatic then 0.18 else 0.14,
				if isPrismatic then 0.12 else 0.09,
				math.pi,
				if isPrismatic then 0.80 else 0.56,
				-2.2
			)
		end
	end

	-- D. Crackling Plasma / Lightning Arcs dancing around the Rod Tip (Ref: storm bolt & crackling energy spheres!)
	local arcCount = if isPrismatic then 3 elseif isGold or rodInfo.order >= 4 then 2 elseif rodLevel >= 5 then 2 else 0
	if arcCount > 0 and not anchored then
		local arcRadius = if isPrismatic then 0.96 elseif isGold then 0.80 else 0.68
		for aIdx = 1, arcCount do
			local ang0 = (aIdx - 1) * (math.pi * 2 / arcCount)
			local ang1 = ang0 + math.rad(135)
			local p0 = Instance.new("Attachment")
			p0.Name = "PlasmaArcA_" .. tostring(aIdx)
			p0.Position = Vector3.new(math.cos(ang0) * arcRadius, math.sin(ang0) * arcRadius, -0.06)
			p0.Parent = tipPart

			local p1 = Instance.new("Attachment")
			p1.Name = "PlasmaArcB_" .. tostring(aIdx)
			p1.Position = Vector3.new(math.cos(ang1) * arcRadius, math.sin(ang1) * arcRadius, -0.14)
			p1.Parent = tipPart

			local arc = Instance.new("Beam")
			arc.Name = "TipPlasmaArc_" .. tostring(aIdx)
			arc.Attachment0 = p0
			arc.Attachment1 = p1
			arc.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, if aIdx % 2 == 1 then ep.mid else ep.midB),
				ColorSequenceKeypoint.new(0.5, ep.core),
				ColorSequenceKeypoint.new(1, if aIdx % 2 == 1 then ep.accent else ep.mid),
			})
			arc.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.80),
				NumberSequenceKeypoint.new(0.22, 0.0),
				NumberSequenceKeypoint.new(0.78, 0.0),
				NumberSequenceKeypoint.new(1, 0.80),
			})
			arc.Width0 = 0.095
			arc.Width1 = 0.065
			arc.Segments = 10
			arc.CurveSize0 = 0.55
			arc.CurveSize1 = -0.55
			arc.LightEmission = 1
			arc.LightInfluence = 0
			arc.FaceCamera = true
			arc:SetAttribute("ArcIndex", aIdx)
			arc:SetAttribute("ArcRadius", arcRadius)
			arc:SetAttribute("IsPrismatic", isPrismatic)
			arc.Parent = tipPart
			CollectionService:AddTag(arc, "RodPlasmaArc")
		end
	end

	-- E. Rising Cosmic Aura Motes on PrismaticIndexRod (white-hot -> cyan -> magenta -> gold)
	if isPrismatic then
		local motes = Instance.new("ParticleEmitter")
		motes.Name = "PrismaticAuraMotes"
		motes.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ep.core),
			ColorSequenceKeypoint.new(0.28, ep.mid),
			ColorSequenceKeypoint.new(0.62, ep.midB),
			ColorSequenceKeypoint.new(1, ep.accent),
		})
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.3, 0.30),
			NumberSequenceKeypoint.new(1, 0),
		})
		motes.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		motes.Squash = NumberSequence.new(0.35)
		motes.Lifetime = NumberRange.new(0.55, 1.05)
		motes.Rate = if anchored then 6 else 14
		motes.Speed = NumberRange.new(0.9, 2.2)
		motes.Drag = 3.0
		motes.Acceleration = Vector3.new(0, 3.8, 0)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.LightEmission = 1
		motes.Parent = tipPart
	end

	-- F. Tier-signature & upgrade-scaled multi-stop tip energy sparks (TealSpinner+, Captain, Gold, Prismatic, or any rod Lv.3+)
	local sparkleRate = theme.baseSparkles or 0
	if rodLevel >= 3 then
		sparkleRate += (rodLevel - 2) * 4
	end
	if rodLevel >= 5 then
		sparkleRate = math.max(sparkleRate + 4, 14)
	end
	if sparkleRate > 0 then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "RodMasterySparkles"
		sparkles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ep.core),
			ColorSequenceKeypoint.new(0.30, ep.mid),
			ColorSequenceKeypoint.new(0.68, ep.midB),
			ColorSequenceKeypoint.new(1, ep.outer),
		})
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.22, if rodLevel >= 5 or isPrismatic then 0.34 else 0.24),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.72, 0.42),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparkles.Lifetime = NumberRange.new(0.42, 0.85)
		sparkles.Rate = if anchored then math.max(3, math.floor(sparkleRate * 0.45)) else sparkleRate
		sparkles.Speed = NumberRange.new(1.0, 2.8)
		sparkles.Drag = 3.8
		sparkles.Acceleration = Vector3.new(0, 2.4, 0)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.LightEmission = 1
		sparkles.Parent = tipPart
	end

	-- G. Unique Per-Rod Full-Body Anime VFX Signatures (Shaft Lightning Arcs, Traveling Energy Rings & Elemental Body Aura!)
	if not anchored then
		-- G1. Crackling Full-Shaft Electric Lightning Arcs (TealSpinner = Tempest Storm Surge, PrismaticIndexRod = Cosmic Storm!)
		if (rodInfo.id == "TealSpinner" or isPrismatic) and #segBlankParts >= 3 then
			local arcPairs = {
				{ p0 = segBlankParts[1], p1 = segBlankParts[3], amp = 0.55 },
				{ p0 = segBlankParts[2], p1 = tipPart, amp = 0.62 },
			}
			for bIdx, pair in ipairs(arcPairs) do
				local a0 = Instance.new("Attachment")
				a0.Name = "BodyArcA_" .. tostring(bIdx)
				a0.Position = Vector3.new(0, 0.08, 0)
				a0.Parent = pair.p0
				local a1 = Instance.new("Attachment")
				a1.Name = "BodyArcB_" .. tostring(bIdx)
				a1.Position = Vector3.new(0, -0.06, 0)
				a1.Parent = pair.p1

				local bolt = Instance.new("Beam")
				bolt.Name = "RodBodyLightning_" .. tostring(bIdx)
				bolt.Attachment0 = a0
				bolt.Attachment1 = a1
				bolt.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, ep.mid),
					ColorSequenceKeypoint.new(0.5, ep.core),
					ColorSequenceKeypoint.new(1, ep.accent),
				})
				bolt.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.85),
					NumberSequenceKeypoint.new(0.18, 0.0),
					NumberSequenceKeypoint.new(0.82, 0.0),
					NumberSequenceKeypoint.new(1, 0.85),
				})
				bolt.Width0 = if isPrismatic then 0.13 else 0.10
				bolt.Width1 = if isPrismatic then 0.09 else 0.07
				bolt.Segments = 12
				bolt.CurveSize0 = pair.amp
				bolt.CurveSize1 = -pair.amp
				bolt.LightEmission = 1
				bolt.LightInfluence = 0
				bolt.FaceCamera = true
				bolt:SetAttribute("ArcAmp", pair.amp)
				bolt:SetAttribute("IsPrismatic", isPrismatic)
				bolt.Parent = pair.p0
				CollectionService:AddTag(bolt, "RodBodyArc")
			end
		end

		-- G2. Traveling Anime Energy Pulse Rings surging up the rod shaft (CaptainRod = Tidal Rings, GoldenBrickRod = Solar Shock-Rings, PrismaticIndexRod = Cosmic Rings!)
		local ringCount = if isPrismatic then 3 elseif isGold then 3 elseif rodInfo.id == "CaptainRod" then 2 elseif rodInfo.id == "CoralStriker" then 2 else 0
		if ringCount > 0 and #segBlankCFs >= 4 then
			local startPos = segBlankCFs[1].Position
			local endPos = curCF.Position
			for rIdx = 1, ringCount do
				local ring = Instance.new("Part")
				ring.Name = "RodPulseRing_" .. tostring(rIdx)
				ring.Shape = Enum.PartType.Cylinder
				local baseRad = if isPrismatic then 0.52 elseif isGold then 0.46 elseif rodInfo.id == "CaptainRod" then 0.42 else 0.36
				ring.Size = Vector3.new(0.08, baseRad, baseRad)
				ring.Color = if (rIdx % 2 == 1) then ep.mid else ep.accent
				ring.Material = Enum.Material.Neon
				ring.Transparency = 0.42
				ring.TopSurface = Enum.SurfaceType.Smooth
				ring.BottomSurface = Enum.SurfaceType.Smooth
				ring.Anchored = false
				ring.CanCollide = false
				ring.CanQuery = false
				ring.CanTouch = false
				ring.Massless = true
				ring.CastShadow = false
				ring.Parent = parent

				local weld = Instance.new("Weld")
				weld.Name = "PulseRingWeld"
				weld.Part0 = root
				weld.Part1 = ring
				weld.C0 = CFrame.new(startPos) * CFrame.Angles(0, math.rad(90), 0)
				weld.Parent = ring

				ring:SetAttribute("StartPos", startPos)
				ring:SetAttribute("EndPos", endPos)
				ring:SetAttribute("BaseRad", baseRad)
				ring:SetAttribute("RingPhase", (rIdx - 1) / ringCount)
				ring:SetAttribute("RingSpeed", if isPrismatic then 0.95 elseif isGold then 0.82 elseif rodInfo.id == "CaptainRod" then 0.68 else 0.75)
				ring:SetAttribute("IsPrismatic", isPrismatic)
				CollectionService:AddTag(ring, "RodBodyPulseRing")
			end
		end

		-- G3. CoralStriker Full-Shaft Blazing Ember Stream & StarterRod Gentle Coastal Breeze Motes!
		if (rodInfo.id == "CoralStriker" or rodInfo.id == "StarterRod" or isGold or isPrismatic) and #segBlankParts >= 2 then
			local bodyMotes = Instance.new("ParticleEmitter")
			bodyMotes.Name = "RodBodySignatureParticles"
			bodyMotes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			bodyMotes.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, ep.core),
				ColorSequenceKeypoint.new(0.45, ep.mid),
				ColorSequenceKeypoint.new(1, ep.outer),
			})
			bodyMotes.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(0.3, if isPrismatic or isGold then 0.28 elseif rodInfo.id == "CoralStriker" then 0.24 else 0.16),
				NumberSequenceKeypoint.new(1, 0),
			})
			bodyMotes.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.18),
				NumberSequenceKeypoint.new(0.7, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			bodyMotes.Lifetime = NumberRange.new(0.45, 0.90)
			bodyMotes.Rate = if isPrismatic then 12 elseif isGold then 10 elseif rodInfo.id == "CoralStriker" then 9 else 4
			bodyMotes.Speed = NumberRange.new(0.5, 1.4)
			bodyMotes.Drag = 2.5
			bodyMotes.Acceleration = Vector3.new(0, if rodInfo.id == "CoralStriker" or isGold then 2.8 else 1.4, 0)
			bodyMotes.SpreadAngle = Vector2.new(180, 180)
			bodyMotes.LightEmission = 1
			bodyMotes.LightInfluence = 0
			bodyMotes.Parent = segBlankParts[2]
		end
	end

	-- Clean matte MagicaVoxel rod body with sleek non-voxel energy VFX (zero black Highlight outlines!)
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

	-- Snug palm-centered right-hand grip wrapping right around the grip/reel-seat collar pointing forward & gently upward
	tool.GripPos = RodModelBuilder.ROD_GRIP_POS
	tool.GripForward = Vector3.new(0, -0.18, -0.984).Unit
	tool.GripRight = Vector3.new(1, 0, 0)
	tool.GripUp = Vector3.new(0, 0.984, -0.18).Unit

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
