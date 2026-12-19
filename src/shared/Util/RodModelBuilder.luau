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

-- Hybrid auto-discovery for modular per-rod models under src/shared/Util/RodModels/<RodId>.luau
local CustomRodModules: { [string]: any } = {}
do
	local rodModelsFolder = script.Parent and script.Parent:FindFirstChild("RodModels")
	if rodModelsFolder then
		for _, child in ipairs(rodModelsFolder:GetChildren()) do
			if child:IsA("ModuleScript") then
				local ok, mod = pcall(require, child)
				if ok and type(mod) == "table" then
					local id = if type(mod.Id) == "string" and mod.Id ~= "" then mod.Id else child.Name
					CustomRodModules[id] = mod
				end
			end
		end
	end
end

-- Snug palm-centered right-hand grip wrapping right behind the reel seat / mid-grip across all rod archetypes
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

	-- 5. Golden Brick Rod (Reference Sheet: Obsidian-Black Segmented Blank + Golden Collars + Spiraling Gold Chain + Radiant Golden Ingot Tip + Orbiting Mini Bricks!)
	GoldenBrickRod = {
		id = "GoldenBrickRod",
		archetype = "PierSpinning",
		guidesOnTop = true,
		buttColor = Color3.fromRGB(248, 194, 48),
		buttMat = Enum.Material.Metal,
		gripColorA = Color3.fromRGB(24, 24, 30),
		gripColorB = Color3.fromRGB(36, 36, 44),
		wrapColor = Color3.fromRGB(248, 194, 48),
		wrapAccent = Color3.fromRGB(255, 228, 108),
		seatColor = Color3.fromRGB(248, 194, 48),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(28, 28, 36),
		reelMetal = Color3.fromRGB(248, 194, 48),
		reelLine = Color3.fromRGB(255, 228, 112),
		reelLineNeon = true,
		blankLowerA = Color3.fromRGB(24, 24, 30),
		blankLowerB = Color3.fromRGB(34, 34, 42),
		blankUpperA = Color3.fromRGB(24, 24, 30),
		blankUpperB = Color3.fromRGB(38, 38, 46),
		ferruleColor = Color3.fromRGB(248, 194, 48),
		ferruleMat = Enum.Material.Metal,
		guideFrame = Color3.fromRGB(248, 194, 48),
		guideBind = Color3.fromRGB(255, 212, 72),
		tipColor = Color3.fromRGB(255, 214, 62),
		glowColor = Color3.fromRGB(255, 226, 92),
		sparkleColorA = Color3.fromRGB(255, 214, 62),
		sparkleColorB = Color3.fromRGB(255, 248, 192),
		baseSparkles = 14,
		trailColorA = Color3.fromRGB(255, 206, 48),
		trailColorB = Color3.fromRGB(255, 250, 204),
		tipLightRange = 12,
		outlineColor = Color3.fromRGB(22, 16, 8),
	},

	-- 6. Prismatic Index Rod (Reference Blueprint: Winged Golden Sunburst Pommel, Rainbow Crystal Shaft w/ Gold Collars, 4-Point Golden Starburst Tip!)
	PrismaticIndexRod = {
		id = "PrismaticIndexRod",
		archetype = "PierSpinning",
		guidesOnTop = true,
		buttColor = Color3.fromRGB(246, 198, 62),
		buttMat = Enum.Material.Metal,
		gripColorA = Color3.fromRGB(58, 36, 118),
		gripColorB = Color3.fromRGB(82, 46, 152),
		wrapColor = Color3.fromRGB(255, 212, 74),
		wrapAccent = Color3.fromRGB(96, 240, 255),
		seatColor = Color3.fromRGB(246, 198, 62),
		seatMat = Enum.Material.Metal,
		reelBody = Color3.fromRGB(246, 198, 62),
		reelMetal = Color3.fromRGB(255, 224, 108),
		reelLine = Color3.fromRGB(118, 246, 255),
		reelLineNeon = true,
		blankLowerA = Color3.fromRGB(122, 64, 248),
		blankLowerB = Color3.fromRGB(52, 238, 255),
		blankUpperA = Color3.fromRGB(255, 212, 62),
		blankUpperB = Color3.fromRGB(255, 78, 198),
		prismaticBlank = true,
		ferruleColor = Color3.fromRGB(248, 198, 62),
		ferruleMat = Enum.Material.Metal,
		guideFrame = Color3.fromRGB(248, 198, 62),
		guideBind = Color3.fromRGB(224, 88, 255),
		tipColor = Color3.fromRGB(255, 226, 92),
		glowColor = Color3.fromRGB(255, 232, 112),
		sparkleColorA = Color3.fromRGB(96, 244, 255),
		sparkleColorB = Color3.fromRGB(255, 112, 224),
		baseSparkles = 22,
		trailColorA = Color3.fromRGB(255, 218, 72),
		trailColorB = Color3.fromRGB(96, 244, 255),
		tipLightRange = 0,
		outlineColor = Color3.fromRGB(18, 14, 38),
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
	local custom = CustomRodModules[rodId]
	if custom and custom.Theme then
		return custom.Theme
	end
	return THEMES[rodId] or THEMES.StarterRod
end

function RodModelBuilder.getEnergyPalette(rodId: string): EnergyPalette
	local custom = CustomRodModules[rodId]
	if custom and custom.EnergyPalette then
		return custom.EnergyPalette
	end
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
	p.CastShadow = false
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
	local auraBaseAtt: Attachment? = nil
	local auraBaseAttB: Attachment? = nil
	local wantsShaftRibbon = isPrismatic or isGold or (rodInfo.order >= 2) or (rodLevel >= 3)

	if isPrismatic then
		-- PRISMATIC ROD BLUEPRINT POMMEL & WINGED GOLDEN SUNBURST MEDALLION!
		local C_GOLD = Color3.fromRGB(248, 198, 62)
		local C_GOLD_BRIGHT = Color3.fromRGB(255, 228, 112)
		local C_GOLD_DEEP = Color3.fromRGB(198, 142, 34)
		local pommelCenterZ = 0.72

		-- Sharp Golden Diamond Pommel Spike at base (+Z)
		attachPart(root, makeVoxelPart("PrismPommelSpikeA", Vector3.new(0.28, 0.28, 0.34), C_GOLD, Enum.Material.Metal, anchored, 0.16), CFrame.new(0, 0, buttZ + 0.10) * CFrame.Angles(0, 0, math.rad(45)), parent, anchored)
		attachPart(root, makeVoxelPart("PrismPommelSpikeTip", Vector3.new(0.14, 0.14, 0.28), C_GOLD_BRIGHT, Enum.Material.Neon, anchored), CFrame.new(0, 0, buttZ + 0.32) * CFrame.Angles(0, 0, math.rad(45)), parent, anchored)

		-- Ornate Geared Golden Sunburst Medallion Housing framing a Faceted Prismatic Crystal Lens!
		attachPart(root, makeVoxelPart("SunburstRingA", Vector3.new(0.76, 0.76, 0.26), C_GOLD, Enum.Material.Metal, anchored, 0.18), CFrame.new(0, 0, pommelCenterZ), parent, anchored)
		attachPart(root, makeVoxelPart("SunburstRingB", Vector3.new(0.76, 0.76, 0.24), C_GOLD_DEEP, Enum.Material.Metal, anchored, 0.15), CFrame.new(0, 0, pommelCenterZ) * CFrame.Angles(0, 0, math.rad(45)), parent, anchored)
		-- 4 sculpted sunburst cardinal crown teeth
		for _, ang in ipairs({ 0, 90, 180, 270 }) do
			local rad = math.rad(ang)
			attachPart(
				root,
				makeVoxelPart("SunburstTooth_" .. tostring(ang), Vector3.new(0.16, 0.22, 0.18), C_GOLD_BRIGHT, Enum.Material.Metal, anchored, 0.18),
				CFrame.new(math.cos(rad) * 0.44, math.sin(rad) * 0.44, pommelCenterZ) * CFrame.Angles(0, 0, rad),
				parent,
				anchored
			)
		end
		-- Faceted glowing Prismatic Crystal Core Lens inside the Sunburst Medallion!
		local coreLens = attachPart(
			root,
			makeVoxelPart("PrismCoreLens", Vector3.new(0.42, 0.42, 0.32), Color3.fromRGB(118, 246, 255), Enum.Material.Neon, anchored),
			CFrame.new(0, 0, pommelCenterZ) * CFrame.Angles(0, 0, math.rad(45)),
			parent,
			anchored
		)
		CollectionService:AddTag(coreLens, "PrismaticRodNeon")
		attachPart(
			root,
			makeVoxelPart("PrismCoreStar", Vector3.new(0.24, 0.24, 0.36), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, anchored),
			CFrame.new(0, 0, pommelCenterZ),
			parent,
			anchored
		)

		-- Twin Sweeping Crystalline Prismatic Wing-Fins flaring symmetrically Port & Starboard (-X / +X)!
		local wingColors = {
			Color3.fromRGB(255, 92, 214), -- Outer magenta feather crystal
			Color3.fromRGB(92, 238, 255), -- Mid prism cyan crystal
			Color3.fromRGB(168, 98, 255), -- Inner cosmic violet crystal
		}
		for _, side in ipairs({ -1, 1 }) do
			local tag = if side < 0 then "L" else "R"
			-- Golden wing root mount
			attachPart(
				root,
				makeVoxelPart("WingMount_" .. tag, Vector3.new(0.24, 0.22, 0.30), C_GOLD, Enum.Material.Metal, anchored, 0.16),
				CFrame.new(side * 0.46, 0, pommelCenterZ - 0.08) * CFrame.Angles(0, side * math.rad(-18), 0),
				parent,
				anchored
			)
			-- 3 fanned prismatic crystal wing blades sweeping upward/forward along -Z!
			for wIdx = 1, 3 do
				local bladeLen = 0.78 - (wIdx - 1) * 0.14
				local outX = side * (0.64 + (wIdx - 1) * 0.14)
				local shiftZ = pommelCenterZ - 0.14 - (wIdx - 1) * 0.18
				local yawDeg = side * (36 - (wIdx - 1) * 9)
				local wingBlade = attachPart(
					root,
					makeVoxelPart("PrismWing_" .. tag .. tostring(wIdx), Vector3.new(0.14, 0.22 - (wIdx - 1) * 0.03, bladeLen), wingColors[wIdx], Enum.Material.Neon, anchored),
					CFrame.new(outX, (wIdx - 2) * 0.06, shiftZ) * CFrame.Angles(0, math.rad(yawDeg), math.rad(side * 12)),
					parent,
					anchored
				)
				CollectionService:AddTag(wingBlade, "PrismaticRodNeon")
			end
		end

		-- Twin glowing soft-gradient Prismatic Halo Rings around the pommel base (via delicate Beam arcs, zero chunky rings!)
		local haloHost = attachPart(
			root,
			makeVoxelPart("PrismBaseHaloAnchor", Vector3.new(0.2, 0.2, 0.2), C_GOLD, Enum.Material.SmoothPlastic, anchored),
			CFrame.new(0, 0, pommelCenterZ + 0.10),
			parent,
			anchored
		)
		haloHost.Transparency = 1
		local hRad = 0.78
		local ha0 = Instance.new("Attachment")
		ha0.Position = Vector3.new(-hRad, 0, 0)
		ha0.CFrame = CFrame.new(-hRad, 0, 0) * CFrame.Angles(0, 0, math.rad(90))
		ha0.Parent = haloHost
		local ha1 = Instance.new("Attachment")
		ha1.Position = Vector3.new(hRad, 0, 0)
		ha1.CFrame = CFrame.new(hRad, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
		ha1.Parent = haloHost
		for hIdx = 1, 2 do
			local sign = if hIdx == 1 then 1 else -1
			local hb = Instance.new("Beam")
			hb.Name = "PrismBaseHalo_" .. tostring(hIdx)
			hb.Attachment0 = ha0
			hb.Attachment1 = ha1
			hb.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 92, 214)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 232, 112)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(92, 240, 255)),
			})
			hb.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(0.5, 0.12),
				NumberSequenceKeypoint.new(1, 0.55),
			})
			hb.Width0 = 0.12
			hb.Width1 = 0.12
			hb.Segments = 16
			hb.CurveSize0 = sign * hRad * 1.32
			hb.CurveSize1 = sign * hRad * 1.32
			hb.LightEmission = 1
			hb.LightInfluence = 0
			hb.FaceCamera = true
			hb.Parent = haloHost
		end

		-- Sleek indigo-gold crystal grip & gold collar leading into the rainbow shaft (z = +0.20 .. -1.14)
		for i = 0, 3 do
			local z = 0.18 - i * 0.28
			local col = if (i % 2 == 0) then theme.gripColorA else theme.gripColorB
			attachPart(root, makeVoxelPart("PrismGrip_" .. i, Vector3.new(0.36, 0.36, 0.25), col, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, z), parent, anchored)
		end
		attachPart(root, makeVoxelPart("PrismGuardCollarA", Vector3.new(0.46, 0.46, 0.12), C_GOLD, Enum.Material.Metal, anchored, 0.18), CFrame.new(0, 0, 0.34), parent, anchored)
		local foreCollar = attachPart(root, makeVoxelPart("ForegripCollar", Vector3.new(0.42, 0.42, 0.14), C_GOLD, Enum.Material.Metal, anchored, 0.18), CFrame.new(0, 0, -1.12), parent, anchored)

		local att = Instance.new("Attachment")
		att.Name = "AuraBase"
		att.CFrame = CFrame.new(0, 0.04, 0.18) * CFrame.Angles(0, 0, math.rad(45))
		att.Parent = foreCollar
		auraBaseAtt = att

		local attB = Instance.new("Attachment")
		attB.Name = "AuraBaseB"
		attB.CFrame = CFrame.new(0, 0.04, 0.18) * CFrame.Angles(0, 0, math.rad(-45))
		attB.Parent = foreCollar
		auraBaseAttB = attB
	else
		if isBaitcaster then
			-- Slotted offshore Gimbal Butt Cap (Coral Pink + Metallic Silver ring)
			attachPart(root, makeVoxelPart("ButtGimbal", Vector3.new(0.42, 0.42, 0.24), theme.buttColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, buttZ), parent, anchored)
			attachPart(root, makeVoxelPart("ButtGimbalSlot", Vector3.new(0.44, 0.14, 0.14), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, 0, buttZ + 0.08), parent, anchored)
			attachPart(root, makeVoxelPart("ButtCollar", Vector3.new(0.44, 0.44, 0.10), theme.wrapColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, buttZ - 0.16), parent, anchored)
		elseif theme.buttMat == Enum.Material.Metal then
			-- Weighted Brass/Gold pommel butt cap (CaptainRod / GoldenBrickRod)
			attachPart(root, makeVoxelPart("ButtPommel", Vector3.new(0.46, 0.46, 0.26), theme.buttColor, Enum.Material.Metal, anchored, 0.14), CFrame.new(0, 0, buttZ), parent, anchored)
			attachPart(root, makeVoxelPart("ButtTrim", Vector3.new(0.48, 0.48, 0.10), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, buttZ - 0.17), parent, anchored)
			if isGold then
				-- Winged Golden Diamond Pommel matching GoldenBrickRod reference sheet!
				attachPart(root, makeVoxelPart("GoldPommelDiamond", Vector3.new(0.32, 0.32, 0.16), Color3.fromRGB(255, 232, 108), Enum.Material.Neon, anchored), CFrame.new(0, 0, buttZ + 0.12) * CFrame.Angles(0, 0, math.rad(45)), parent, anchored)
				attachPart(root, makeVoxelPart("GoldPommelWingL", Vector3.new(0.30, 0.12, 0.18), theme.buttColor, Enum.Material.Metal, anchored, 0.16), CFrame.new(-0.32, 0, buttZ + 0.04) * CFrame.Angles(0, math.rad(18), 0), parent, anchored)
				attachPart(root, makeVoxelPart("GoldPommelWingR", Vector3.new(0.30, 0.12, 0.18), theme.buttColor, Enum.Material.Metal, anchored, 0.16), CFrame.new(0.32, 0, buttZ + 0.04) * CFrame.Angles(0, math.rad(-18), 0), parent, anchored)
			end
		else
			-- Classic rounded rubber/metal butt cap (Wooden Pier / Teal Spinner)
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
			-- Signature decorative thread wrap band
			attachPart(root, makeVoxelPart("DecorWrapA", Vector3.new(0.39, 0.39, 0.18), theme.wrapColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, 0, -0.08), parent, anchored)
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
		if wantsShaftRibbon then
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
		local function createPivotJoint(parentPart: BasePart, pivotName: string, jointName: string, relToRootCF: CFrame): BasePart
			local pivot = makeVoxelPart(pivotName, Vector3.new(0.12, 0.12, 0.12), theme.reelMetal, Enum.Material.SmoothPlastic, anchored)
			pivot.Transparency = 1
			pivot.CFrame = root.CFrame * relToRootCF
			pivot.Parent = parent
			if not anchored then
				local j = Instance.new("Motor6D")
				j.Name = jointName
				j.Part0 = parentPart
				j.Part1 = pivot
				j.C0 = parentPart.CFrame:ToObjectSpace(pivot.CFrame)
				j.C1 = CFrame.new()
				j.Parent = pivot
			end
			return pivot
		end

		if isBaitcaster then
			-- Under-seat Trigger Finger Hook (classic offshore casting rod!)
			attachPart(root, makeVoxelPart("CastingTrigger", Vector3.new(0.14, 0.34, 0.16), theme.seatColor, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, -0.28, seatZ + 0.06) * CFrame.Angles(math.rad(-22), 0, 0), parent, anchored)

			-- TOP-MOUNTED Coral Pink & Strike Orange Heavy Baitcaster Reel (+Y above seat!)
			local ry = 0.42
			attachPart(root, makeVoxelPart("BaitcasterFoot", Vector3.new(0.24, 0.14, 0.44), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, 0.22, seatZ), parent, anchored)
			attachPart(root, makeVoxelPart("ReelPlateL", Vector3.new(0.22, 0.56, 0.62), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(-0.28, ry, seatZ), parent, anchored)
			attachPart(root, makeVoxelPart("ReelPlateR", Vector3.new(0.22, 0.56, 0.62), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(0.28, ry, seatZ), parent, anchored)
			attachPart(root, makeVoxelPart("ReelBridge", Vector3.new(0.46, 0.14, 0.32), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, ry + 0.24, seatZ - 0.08), parent, anchored)
			attachPart(root, makeVoxelPart("ReelSpoolCore", Vector3.new(0.36, 0.36, 0.36), theme.reelLine, lineMat, anchored), CFrame.new(0, ry, seatZ - 0.04), parent, anchored)
			attachPart(root, makeVoxelPart("ReelSpoolFrame", Vector3.new(0.42, 0.12, 0.42), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, ry - 0.20, seatZ - 0.04), parent, anchored)
			attachPart(root, makeVoxelPart("StarDrag", Vector3.new(0.10, 0.30, 0.30), theme.wrapAccent, Enum.Material.Metal, anchored), CFrame.new(0.42, ry, seatZ + 0.04), parent, anchored)
			local crankPivotCF = CFrame.new(0.46, ry, seatZ + 0.04)
			local crankPivot = if not anchored then createPivotJoint(root, "ReelCrankPivot", "ReelCrankJoint", crankPivotCF) else root
			local function crankRel(cf: CFrame): CFrame
				return if not anchored then crankPivotCF:ToObjectSpace(cf) else cf
			end
			attachPart(crankPivot, makeVoxelPart("PowerCrankBar", Vector3.new(0.10, 0.12, 0.86), theme.reelMetal, Enum.Material.Metal, anchored), crankRel(CFrame.new(0.50, ry, seatZ + 0.04) * CFrame.Angles(math.rad(28), 0, 0)), parent, anchored)
			attachPart(crankPivot, makeVoxelPart("PowerKnobA", Vector3.new(0.22, 0.22, 0.24), Color3.fromRGB(46, 52, 62), Enum.Material.SmoothPlastic, anchored), crankRel(CFrame.new(0.58, ry + 0.22, seatZ - 0.30)), parent, anchored)
			attachPart(crankPivot, makeVoxelPart("PowerKnobACap", Vector3.new(0.24, 0.14, 0.14), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), crankRel(CFrame.new(0.62, ry + 0.22, seatZ - 0.30)), parent, anchored)
			attachPart(crankPivot, makeVoxelPart("PowerKnobB", Vector3.new(0.22, 0.22, 0.24), Color3.fromRGB(46, 52, 62), Enum.Material.SmoothPlastic, anchored), crankRel(CFrame.new(0.58, ry - 0.22, seatZ + 0.38)), parent, anchored)
			attachPart(crankPivot, makeVoxelPart("PowerKnobBCap", Vector3.new(0.24, 0.14, 0.14), theme.wrapAccent, Enum.Material.SmoothPlastic, anchored), crankRel(CFrame.new(0.62, ry - 0.22, seatZ + 0.38)), parent, anchored)
		else
			-- UNDER-MOUNTED (-Y) Heavy-Duty Handcrafted Spinning Reel (Wooden Pier / Teal / Captain / Golden Brick)!
			local ry = -0.68
			local rz = seatZ - 0.04
			attachPart(root, makeVoxelPart("ReelStem", Vector3.new(0.14, 0.44, 0.18), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, -0.34, seatZ + 0.06) * CFrame.Angles(math.rad(16), 0, 0), parent, anchored)
			attachPart(root, makeVoxelPart("ReelBody", Vector3.new(0.38, 0.42, 0.56), theme.reelBody, Enum.Material.SmoothPlastic, anchored), CFrame.new(0, ry, rz + 0.16), parent, anchored)
			attachPart(root, makeVoxelPart("ReelDragCap", Vector3.new(0.24, 0.24, 0.16), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, ry - 0.04, rz + 0.48), parent, anchored)
			attachPart(root, makeVoxelPart("SpoolFlangeBack", Vector3.new(0.46, 0.46, 0.10), theme.reelMetal, Enum.Material.Metal, anchored, 0.14), CFrame.new(0, ry + 0.04, rz - 0.14), parent, anchored)
			attachPart(root, makeVoxelPart("SpoolLine", Vector3.new(0.38, 0.38, 0.28), theme.reelLine, lineMat, anchored), CFrame.new(0, ry + 0.04, rz - 0.30), parent, anchored)
			attachPart(root, makeVoxelPart("SpoolFlangeFront", Vector3.new(0.44, 0.44, 0.10), theme.reelMetal, Enum.Material.Metal, anchored, 0.14), CFrame.new(0, ry + 0.04, rz - 0.46), parent, anchored)
			attachPart(root, makeVoxelPart("BailWire", Vector3.new(0.50, 0.07, 0.34), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0, ry + 0.26, rz - 0.24), parent, anchored)
			attachPart(root, makeVoxelPart("CrankHub", Vector3.new(0.16, 0.18, 0.18), theme.reelMetal, Enum.Material.Metal, anchored), CFrame.new(0.24, ry, rz + 0.16), parent, anchored)
			local crankPivotCF = CFrame.new(0.24, ry, rz + 0.16)
			local crankPivot = if not anchored then createPivotJoint(root, "ReelCrankPivot", "ReelCrankJoint", crankPivotCF) else root
			local function crankRel(cf: CFrame): CFrame
				return if not anchored then crankPivotCF:ToObjectSpace(cf) else cf
			end
			attachPart(crankPivot, makeVoxelPart("CrankArm", Vector3.new(0.08, 0.42, 0.10), theme.reelMetal, Enum.Material.Metal, anchored), crankRel(CFrame.new(0.34, ry - 0.16, rz + 0.22) * CFrame.Angles(math.rad(-22), 0, 0)), parent, anchored)
			attachPart(crankPivot, makeVoxelPart("CrankKnob", Vector3.new(0.22, 0.16, 0.18), theme.buttColor, Enum.Material.SmoothPlastic, anchored), crankRel(CFrame.new(0.44, ry - 0.34, rz + 0.28)), parent, anchored)
		end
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
	-- Full-spectrum rainbow crystal palette matching Prismatic Rod blueprint (Violet -> Blue -> Cyan -> Mint -> Gold -> Coral -> Magenta -> Amethyst)
	local prismCycle = {
		Color3.fromRGB(122, 64, 248),  -- Royal Violet
		Color3.fromRGB(64, 146, 255),  -- Sapphire Blue
		Color3.fromRGB(52, 238, 255),  -- Prism Cyan
		Color3.fromRGB(68, 234, 174),  -- Emerald Mint
		Color3.fromRGB(255, 212, 62),  -- Solar Gold
		Color3.fromRGB(255, 118, 92),  -- Warm Coral
		Color3.fromRGB(255, 78, 198),  -- Neon Magenta
		Color3.fromRGB(168, 92, 255),  -- Cosmic Amethyst
	}

	local segBlankCFs: { CFrame } = {}
	local segBlankParts: { BasePart } = {}
	local stageRoot: BasePart = root
	local stageRootRelCF = CFrame.new()

	for sIdx = 1, 4 do
		local sLen = segLens[sIdx]
		local sW = segWidths[sIdx]
		local pitch = math.rad(segPitchDeg[sIdx])
		local segStart = curCF * CFrame.Angles(pitch, 0, 0)
		local segMidCF = segStart * CFrame.new(0, 0, -sLen * 0.5)
		table.insert(segBlankCFs, segMidCF)

		-- Articulated Motor6D flex joint at the base of stages 2, 3, and 4 on playable held rods!
		if sIdx >= 2 and not anchored then
			local flexPivot = makeVoxelPart("RodFlexPivot_" .. tostring(sIdx - 1), Vector3.new(0.10, 0.10, 0.10), theme.ferruleColor, Enum.Material.SmoothPlastic, false)
			flexPivot.Transparency = 1
			flexPivot.CFrame = root.CFrame * segStart
			flexPivot.Parent = parent

			local flexJoint = Instance.new("Motor6D")
			flexJoint.Name = "RodFlex_" .. tostring(sIdx - 1)
			flexJoint.Part0 = stageRoot
			flexJoint.Part1 = flexPivot
			flexJoint.C0 = stageRoot.CFrame:ToObjectSpace(flexPivot.CFrame)
			flexJoint.C1 = CFrame.new()
			flexJoint.Parent = flexPivot

			stageRoot = flexPivot
			stageRootRelCF = segStart
		end

		local function stageRel(cf: CFrame): CFrame
			return if not anchored then stageRootRelCF:ToObjectSpace(cf) else cf
		end

		-- Split each stage into 2 crisp voxel grain/pattern sub-bands so wood grain, terracotta bricks, & prismatic facets really pop!
		for sub = 0, 1 do
			local subLen = sLen * 0.505
			local subCenter = segStart * CFrame.new(0, 0, -(sub * sLen * 0.5 + subLen * 0.5))
			local col: Color3
			local mat: Enum.Material = Enum.Material.SmoothPlastic
			if isPrismatic then
				local pIdx = ((sIdx - 1) * 2 + sub) % #prismCycle + 1
				col = prismCycle[pIdx]
				mat = if (pIdx % 2 == 1) then Enum.Material.Neon else Enum.Material.SmoothPlastic
			elseif sIdx <= 2 then
				col = if (sub == 0) then theme.blankLowerA else theme.blankLowerB
			else
				col = if (sub == 0) then theme.blankUpperA else theme.blankUpperB
				if theme.blankUpperMat then
					mat = theme.blankUpperMat
				end
			end
			local blankPart = attachPart(
				stageRoot,
				makeVoxelPart(string.format("Blank_%d_%d", sIdx, sub), Vector3.new(sW, sW, subLen), col, mat, anchored),
				stageRel(subCenter),
				parent,
				anchored
			)
			if sub == 0 then
				table.insert(segBlankParts, blankPart)
			end
			-- Soft-gradient bokeh stardust stream rising softly off the upper blank (Reference #1 glow-gradient style!)
			if sIdx == 3 and sub == 0 and (rodLevel >= 3 or rodInfo.order >= 2) then
				local ep = RodModelBuilder.getEnergyPalette(rodInfo.id)
				local wisp = Instance.new("ParticleEmitter")
				wisp.Name = "RodBokehStardust"
				wisp.Texture = "rbxasset://textures/particles/smoke_main.dds" -- Smooth radial bokeh (zero pixel dots!)
				wisp.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, ep.core),
					ColorSequenceKeypoint.new(0.28, ep.mid),
					ColorSequenceKeypoint.new(0.68, ep.midB),
					ColorSequenceKeypoint.new(1, ep.outer),
				})
				wisp.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.06),
					NumberSequenceKeypoint.new(0.22, if isPrismatic then 0.28 elseif rodLevel >= 5 or isGold then 0.22 else 0.16),
					NumberSequenceKeypoint.new(0.70, 0.10),
					NumberSequenceKeypoint.new(1, 0),
				})
				wisp.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.65),
					NumberSequenceKeypoint.new(0.20, 0.06),
					NumberSequenceKeypoint.new(0.70, 0.42),
					NumberSequenceKeypoint.new(1, 1),
				})
				wisp.Lifetime = NumberRange.new(0.55, 1.05)
				local baseRate = if isPrismatic then 18 elseif isGold then 14 elseif rodInfo.order >= 4 then 10 else 8
				if rodLevel >= 4 then
					baseRate += (rodLevel - 3) * 3
				end
				wisp.Rate = if anchored then math.max(3, math.floor(baseRate * 0.45)) else baseRate
				wisp.Speed = NumberRange.new(0.35, 1.25)
				wisp.Drag = 2.6
				wisp.Acceleration = Vector3.new(0, 2.6, 0)
				wisp.SpreadAngle = Vector2.new(180, 180)
				wisp.LightEmission = 1
				wisp.LightInfluence = 0
				wisp.Parent = blankPart
			end
		end

		-- Ferrule joint collar at end of stages 1..3 (stepped ornate gold rings on Prismatic Rod!)
		local segEnd = segStart * CFrame.new(0, 0, -sLen)
		if sIdx < 4 then
			attachPart(
				stageRoot,
				makeVoxelPart("Ferrule_" .. sIdx, Vector3.new(sW + 0.065, sW + 0.065, 0.16), theme.ferruleColor, theme.ferruleMat, anchored, 0.15),
				stageRel(segEnd),
				parent,
				anchored
			)
			if isPrismatic then
				-- Blueprint gold side-tabs locking each crystal segment
				attachPart(
					stageRoot,
					makeVoxelPart("PrismCollarTabs_" .. sIdx, Vector3.new(sW + 0.14, sW * 0.65, 0.09), Color3.fromRGB(255, 224, 96), Enum.Material.Metal, anchored, 0.18),
					stageRel(segEnd),
					parent,
					anchored
				)
			end
		end

		-- Stepped Line Guide near the upper portion of each blank stage!
		local guideCF = segStart * CFrame.new(0, 0, -sLen * 0.78)
		local ringScale = 1.15 - (sIdx - 1) * 0.22
		buildLineGuide(stageRoot, parent, anchored, "Guide_" .. sIdx, stageRel(guideCF), guideDirY, ringScale, theme, isBaitcaster, glowGuides or isPrismatic)

		curCF = segEnd
	end

	------------------------------------------------------------------------
	-- 5. REINFORCED TIP-TOP GUIDE (`Tip` + `RodTip` Attachment — ZERO CIRCLE BALLS!)
	------------------------------------------------------------------------
	local tipGlow = (rodLevel >= 3) or isGold or isPrismatic
	local tipMat = if tipGlow then Enum.Material.Neon else (theme.ferruleMat or Enum.Material.Metal)
	local tipCol = if isPrismatic then Color3.fromRGB(255, 232, 108) elseif rodLevel >= 3 then theme.glowColor else theme.tipColor
	local tipRel = function(cf: CFrame): CFrame
		return if not anchored then stageRootRelCF:ToObjectSpace(cf) else cf
	end

	-- Metal sleeve capping the rod tip
	attachPart(
		stageRoot,
		makeVoxelPart("TipSleeve", Vector3.new(0.14, 0.14, 0.22), theme.tipColor, Enum.Material.Metal, anchored, 0.15),
		tipRel(curCF * CFrame.new(0, 0, -0.06)),
		parent,
		anchored
	)

	-- Required `Tip` Part + `RodTip` Attachment (used by EffectsController.getRodTipAttachment!)
	local tipPart = makeVoxelPart("Tip", Vector3.new(0.18, 0.18, 0.18), tipCol, tipMat, anchored, 0.1)
	attachPart(stageRoot, tipPart, tipRel(curCF * CFrame.new(0, if isPrismatic then 0 else guideDirY * 0.07, -0.22)), parent, anchored)

	-- Iconic 3D Sculpted 4-Point Golden Starburst Finial on PrismaticIndexRod (matches blueprint crown!)
	if isPrismatic then
		local C_STAR_GOLD = Color3.fromRGB(255, 226, 78)
		local C_STAR_CORE = Color3.fromRGB(255, 255, 232)
		-- Tall slender main tip spear (-Z) + lower stem (+Z) + crisp left/right starburst arms (-X/+X) + vertical accents
		attachPart(tipPart, makeVoxelPart("PrismStarPointFwd", Vector3.new(0.10, 0.10, 0.88), C_STAR_GOLD, Enum.Material.Neon, anchored), CFrame.new(0, 0, -0.36), parent, anchored)
		attachPart(tipPart, makeVoxelPart("PrismStarPointTip", Vector3.new(0.05, 0.05, 0.44), C_STAR_CORE, Enum.Material.Neon, anchored), CFrame.new(0, 0, -0.82), parent, anchored)
		attachPart(tipPart, makeVoxelPart("PrismStarArmH", Vector3.new(0.92, 0.10, 0.10), C_STAR_GOLD, Enum.Material.Neon, anchored), CFrame.new(0, 0, -0.10), parent, anchored)
		attachPart(tipPart, makeVoxelPart("PrismStarArmV", Vector3.new(0.10, 0.72, 0.10), C_STAR_GOLD, Enum.Material.Neon, anchored), CFrame.new(0, 0, -0.10), parent, anchored)
		attachPart(tipPart, makeVoxelPart("PrismStarCenter", Vector3.new(0.24, 0.24, 0.24), C_STAR_CORE, Enum.Material.Neon, anchored), CFrame.new(0, 0, -0.10) * CFrame.Angles(0, 0, math.rad(45)), parent, anchored)
	elseif isGold then
		-- Heroic 3D Radiant Golden Ingot Tip cradled in 4 gold claw prongs (matches GoldenBrickRod reference!)
		local C_INGOT = Color3.fromRGB(255, 206, 48)
		local C_INGOT_CORE = Color3.fromRGB(255, 242, 148)
		attachPart(tipPart, makeVoxelPart("GoldenTipIngot", Vector3.new(0.42, 0.26, 0.68), C_INGOT, Enum.Material.Metal, anchored, 0.16), CFrame.new(0, 0, -0.34) * CFrame.Angles(math.rad(14), math.rad(18), 0), parent, anchored)
		attachPart(tipPart, makeVoxelPart("GoldenTipIngotCore", Vector3.new(0.32, 0.18, 0.56), C_INGOT_CORE, Enum.Material.Neon, anchored), CFrame.new(0, 0, -0.34) * CFrame.Angles(math.rad(14), math.rad(18), 0), parent, anchored)
		attachPart(tipPart, makeVoxelPart("GoldClawL", Vector3.new(0.10, 0.10, 0.42), C_INGOT, Enum.Material.Metal, anchored), CFrame.new(-0.24, 0.04, -0.18) * CFrame.Angles(0, math.rad(-22), 0), parent, anchored)
		attachPart(tipPart, makeVoxelPart("GoldClawR", Vector3.new(0.10, 0.10, 0.42), C_INGOT, Enum.Material.Metal, anchored), CFrame.new(0.24, 0.04, -0.18) * CFrame.Angles(0, math.rad(22), 0), parent, anchored)
	end

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTip"
	tipAtt.Position = Vector3.new(0, 0, if isPrismatic then -0.96 elseif isGold then -0.72 else -0.08)
	tipAtt.Parent = tipPart

	-- Smooth Air-Swing Trail on Prismatic & GoldenBrickRod tips (zero pixel textures!)
	if not anchored and (isPrismatic or isGold) then
		local tA = Instance.new("Attachment")
		tA.Name = "SwingTrailA"
		tA.Position = Vector3.new(0, 0.16, -0.20)
		tA.Parent = tipPart
		local tB = Instance.new("Attachment")
		tB.Name = "SwingTrailB"
		tB.Position = Vector3.new(0, -0.16, -0.20)
		tB.Parent = tipPart
		local swingTrail = Instance.new("Trail")
		swingTrail.Name = "RodSwingTrail"
		swingTrail.Attachment0 = tA
		swingTrail.Attachment1 = tB
		swingTrail.Lifetime = 0.28
		swingTrail.MinLength = 0.1
		swingTrail.LightEmission = 1
		swingTrail.LightInfluence = 0
		swingTrail.Color = if isPrismatic
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 114, 186)),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 224, 88)),
				ColorSequenceKeypoint.new(0.7, Color3.fromRGB(82, 242, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 102, 255)),
			})
			else ColorSequence.new(Color3.fromRGB(255, 232, 128), Color3.fromRGB(248, 178, 38))
		swingTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.6, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		swingTrail.Parent = tipPart
	end

	------------------------------------------------------------------------
	-- 6. FEATHERED GLOW-GRADIENT WISP & BOKEH STARDUST VFX SUITE
	--    (Zero circular ball tips, zero harsh PointLight washout — pure additive gradient beauty!)
	------------------------------------------------------------------------
	local ep = RodModelBuilder.getEnergyPalette(rodInfo.id)

	-- A. Clean Feathered 4-Point Gradient Star Glint at Rod Tip (NO circle ball behind it!)
	local hasStarFlare = isPrismatic or isGold or (rodInfo.order >= 4) or (rodLevel >= 4)
	if hasStarFlare then
		local flareStuds = if isPrismatic then 2.85 elseif isGold then 1.95 elseif rodInfo.order >= 4 then 1.65 else 1.35
		flareStuds += (rodLevel - 1) * 0.10
		local flareGui = Instance.new("BillboardGui")
		flareGui.Name = "RodStarFlare"
		flareGui.Adornee = tipPart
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
				NumberSequenceKeypoint.new(0.24, 0.45),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.76, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Parent = bar
		end

		local flareMainA = if isPrismatic then Color3.fromRGB(255, 224, 82) else ep.mid
		local flareMainB = if isPrismatic then Color3.fromRGB(255, 128, 228) else ep.midB
		makeSpike("AuraH", 0.94, 0.11, 0, flareMainA, 0.22, 1, 0)
		makeSpike("AuraV", 0.11, 0.94, 0, flareMainB, 0.22, 1, 90)
		if isPrismatic or isGold or rodLevel >= 4 then
			makeSpike("DiagA", 0.56, 0.065, 45, ep.accent, 0.32, 2, 0)
			makeSpike("DiagB", 0.56, 0.065, -45, ep.mid, 0.32, 2, 0)
		end
		makeSpike("CoreH", 0.78, 0.045, 0, ep.core, 0.0, 3, 0)
		makeSpike("CoreV", 0.045, 0.78, 0, ep.core, 0.0, 3, 90)

		CollectionService:AddTag(flareGui, "RodStarFlare")
	end

	-- B. Smooth Feathered Glow-Gradient Ribbons spiraling cleanly along the Rod Shaft!
	if wantsShaftRibbon and auraBaseAtt then
		local auraTipAtt = Instance.new("Attachment")
		auraTipAtt.Name = "AuraTip"
		auraTipAtt.CFrame = CFrame.new(0, 0, -0.06) * CFrame.Angles(0, 0, math.rad(45))
		auraTipAtt.Parent = tipPart

		local auraTipAttB = Instance.new("Attachment")
		auraTipAttB.Name = "AuraTipB"
		auraTipAttB.CFrame = CFrame.new(0, 0, -0.06) * CFrame.Angles(0, 0, math.rad(-45))
		auraTipAttB.Parent = tipPart

		local function makeShaftRibbon(name: string, a0: Attachment, a1: Attachment, colSeq: ColorSequence, w0: number, w1: number, phaseOff: number, amp: number, speed: number)
			local lvlScale = 1.0 + math.max(0, rodLevel - 1) * 0.05
			local b = Instance.new("Beam")
			b.Name = name
			b.Attachment0 = a0
			b.Attachment1 = a1
			b.Texture = "" -- Smooth continuous aurora ribbon (zero pixel/dotted texture!)
			b.Color = colSeq
			b.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.0),
				NumberSequenceKeypoint.new(0.12, 0.14),
				NumberSequenceKeypoint.new(0.50, 0.02),
				NumberSequenceKeypoint.new(0.88, 0.14),
				NumberSequenceKeypoint.new(1, 1.0),
			})
			b.Width0 = w0 * lvlScale
			b.Width1 = w1 * lvlScale
			b.Segments = 32
			b.CurveSize0 = amp
			b.CurveSize1 = -amp
			b.LightEmission = 1
			b.LightInfluence = 0
			b.FaceCamera = true
			b:SetAttribute("RibbonPhase", phaseOff)
			b:SetAttribute("RibbonAmp", amp)
			b:SetAttribute("BaseWidth0", w0)
			b:SetAttribute("BaseWidth1", w1)
			b:SetAttribute("BaseSegments", 20)
			b:SetAttribute("VfxTier", if phaseOff == 0 then 1 else 2)
			b:SetAttribute("RodId", rodInfo.id)
			b:SetAttribute("IsPrismatic", isPrismatic)
			b.Segments = 20
			b.Parent = tipPart
			CollectionService:AddTag(b, "RodEnergyRibbon")
			CollectionService:AddTag(b, "RodVfxManaged")
			return b
		end

		local mainCol = if isPrismatic
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 88)),
				ColorSequenceKeypoint.new(0.28, Color3.fromRGB(255, 114, 186)),
				ColorSequenceKeypoint.new(0.60, Color3.fromRGB(82, 242, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 240, 148)),
			})
			else ColorSequence.new({
				ColorSequenceKeypoint.new(0, ep.outer),
				ColorSequenceKeypoint.new(0.32, ep.mid),
				ColorSequenceKeypoint.new(0.68, ep.core),
				ColorSequenceKeypoint.new(1, ep.midB),
			})

		makeShaftRibbon(
			if isPrismatic then "PrismaticBlankAura" else "RodShaftRibbonA",
			auraBaseAtt,
			auraTipAtt,
			mainCol,
			if isPrismatic then 0.28 elseif isGold then 0.20 elseif rodInfo.order >= 3 then 0.16 else 0.13,
			if isPrismatic then 0.16 elseif isGold then 0.12 else 0.08,
			0,
			if isPrismatic then 0.96 elseif isGold then 0.68 else 0.50,
			2.4
		)

		-- Counter-phase twin spiral ribbon on Prismatic, GoldenBrickRod & Lv.5 MAX rods!
		if (isPrismatic or isGold or rodLevel >= 5) and auraBaseAttB then
			local secondCol = if isPrismatic
				then ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(82, 242, 255)),
					ColorSequenceKeypoint.new(0.42, Color3.fromRGB(196, 102, 255)),
					ColorSequenceKeypoint.new(0.78, Color3.fromRGB(255, 220, 82)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				})
				else ColorSequence.new({
					ColorSequenceKeypoint.new(0, ep.midB),
					ColorSequenceKeypoint.new(0.5, ep.core),
					ColorSequenceKeypoint.new(1, ep.mid),
				})
			makeShaftRibbon(
				if isPrismatic then "PrismaticBlankAuraB" else "RodShaftRibbonB",
				auraBaseAttB,
				auraTipAttB,
				secondCol,
				if isPrismatic then 0.24 else 0.15,
				if isPrismatic then 0.14 else 0.09,
				math.pi,
				if isPrismatic then 0.92 else 0.58,
				-2.1
			)
		end
	end

	-- C. Floating Orbiting Crystals (Prismatic) + Spiraling Golden Chain & Orbiting Mini Bricks (GoldenBrickRod)
	if isGold and #segBlankCFs >= 3 then
		-- 3D Spiraling Golden Chain wrapping the obsidian shaft!
		local startZ = -1.25
		local endZ = curCF.Position.Z + 0.3
		local linkCount = 14
		for lIdx = 1, linkCount do
			local frac = lIdx / (linkCount + 1)
			local zPos = startZ + (endZ - startZ) * frac
			local ang = frac * math.pi * 6.0
			local rad = 0.24
			local link = makeVoxelPart(
				"GoldenChainLink_" .. tostring(lIdx),
				Vector3.new(0.10, 0.06, 0.18),
				Color3.fromRGB(248, 194, 48),
				Enum.Material.Metal,
				anchored,
				0.15
			)
			attachPart(root, link, CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, zPos) * CFrame.Angles(0, ang, math.rad(35)), parent, anchored)
		end

		-- 4..6 Orbiting Miniature Golden Bricks (scales with rodLevel!)
		local brickCount = if anchored then 4 else math.clamp(4 + math.floor((rodLevel - 1) / 2), 4, 6)
		for bIdx = 1, brickCount do
			local frac = bIdx / (brickCount + 1)
			local zPos = startZ + (endZ - startZ) * frac
			local rad = 0.54 + (bIdx % 2) * 0.20
			local ang = (bIdx - 1) * (math.pi * 2 / brickCount)
			local brick = makeVoxelPart(
				"GoldenOrbitBrick_" .. tostring(bIdx),
				Vector3.new(0.24, 0.13, 0.36),
				Color3.fromRGB(255, 208, 56),
				Enum.Material.Neon,
				anchored
			)
			brick.Transparency = 0.08
			local relCF = CFrame.new(math.cos(ang) * rad, math.sin(ang) * rad, zPos) * CFrame.Angles(math.rad(18), ang, math.rad(22))
			brick.CFrame = root.CFrame * relCF
			brick.Parent = parent
			if not anchored then
				local w = Instance.new("Weld")
				w.Name = "OrbitBrickWeld"
				w.Part0 = root
				w.Part1 = brick
				w.C0 = relCF
				w.Parent = brick
				brick:SetAttribute("OrbitZ", zPos)
				brick:SetAttribute("OrbitY", 0)
				brick:SetAttribute("OrbitRad", rad)
				brick:SetAttribute("OrbitPhase", ang)
				brick:SetAttribute("OrbitSpeed", 1.65 + (bIdx % 3) * 0.28)
				CollectionService:AddTag(brick, "GoldenOrbitBrick")
			end
		end
	end

	if isPrismatic and #segBlankCFs >= 4 then
		local crystalCols = {
			Color3.fromRGB(92, 242, 255),
			Color3.fromRGB(255, 102, 214),
			Color3.fromRGB(255, 226, 86),
			Color3.fromRGB(168, 106, 255),
			Color3.fromRGB(88, 246, 198),
			Color3.fromRGB(255, 138, 92),
		}
		local startZ = -1.35
		local endZ = curCF.Position.Z
		local crystalCount = if anchored then 4 else math.clamp(4 + math.floor((rodLevel - 1) / 2), 4, 6)
		for cIdx = 1, crystalCount do
			local frac = cIdx / (crystalCount + 1)
			local zPos = startZ + (endZ - startZ) * frac
			local yPos = curCF.Position.Y * frac
			local rad = 0.56 + (cIdx % 2) * 0.22
			local ang = (cIdx - 1) * (math.pi * 2 / crystalCount)
			local sz = 0.16 + (cIdx % 3) * 0.04
			local shard = makeVoxelPart(
				"PrismOrbitCrystal_" .. tostring(cIdx),
				Vector3.new(sz, sz * 1.65, sz),
				crystalCols[(cIdx - 1) % #crystalCols + 1],
				Enum.Material.Neon,
				anchored
			)
			shard.Transparency = 0.12
			local relCF = CFrame.new(math.cos(ang) * rad, yPos + math.sin(ang) * rad, zPos) * CFrame.Angles(math.rad(25), ang, math.rad(45))
			shard.CFrame = root.CFrame * relCF
			shard.Parent = parent
			if not anchored then
				local w = Instance.new("Weld")
				w.Name = "OrbitCrystalWeld"
				w.Part0 = root
				w.Part1 = shard
				w.C0 = relCF
				w.Parent = shard
				shard:SetAttribute("OrbitZ", zPos)
				shard:SetAttribute("OrbitY", yPos)
				shard:SetAttribute("OrbitRad", rad)
				shard:SetAttribute("OrbitPhase", ang)
				shard:SetAttribute("OrbitSpeed", 1.85 + (cIdx % 3) * 0.32)
				CollectionService:AddTag(shard, "PrismaticOrbitCrystal")
			end
		end
	end

	-- D. Bioluminescent Flowing Wisp & Bokeh Stardust Field on Rod Tip (Reference #1 layered gradient bokeh!)
	local sparkleRate = theme.baseSparkles or 0
	if rodLevel >= 3 then
		sparkleRate += (rodLevel - 2) * 4
	end
	if rodLevel >= 5 then
		sparkleRate = math.max(sparkleRate + 5, 16)
	end
	if sparkleRate > 0 then
		-- Layer 1: Smooth Feathered Radial Bokeh Glow (smoke_main.dds — zero pixel dots!)
		local softHalo = Instance.new("ParticleEmitter")
		softHalo.Name = "RodGradientGlowAura"
		softHalo.Texture = "rbxasset://textures/particles/smoke_main.dds"
		softHalo.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ep.core),
			ColorSequenceKeypoint.new(0.32, ep.mid),
			ColorSequenceKeypoint.new(0.72, ep.midB),
			ColorSequenceKeypoint.new(1, ep.outer),
		})
		softHalo.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.30, if isPrismatic then 0.42 elseif isGold then 0.34 else 0.26),
			NumberSequenceKeypoint.new(1, 0),
		})
		softHalo.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.24, 0.14),
			NumberSequenceKeypoint.new(0.74, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		softHalo.Lifetime = NumberRange.new(0.55, 0.95)
		softHalo.Rate = if anchored then 4 else (if isPrismatic then 12 else 8)
		softHalo.Speed = NumberRange.new(0.35, 1.15)
		softHalo.Drag = 2.8
		softHalo.Acceleration = Vector3.new(0, 1.4, 0)
		softHalo.SpreadAngle = Vector2.new(180, 180)
		softHalo.LightEmission = 1
		softHalo.LightInfluence = 0
		softHalo:SetAttribute("VfxTier", 3)
		softHalo:SetAttribute("BaseRate", softHalo.Rate)
		softHalo:SetAttribute("RodId", rodInfo.id)
		softHalo.Parent = tipPart
		CollectionService:AddTag(softHalo, "RodVfxManaged")

		-- Layer 2: Smooth Silky Radial Bokeh Motes (zero square pixel particles!)
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "RodMasterySparkles"
		sparkles.Texture = "rbxasset://textures/particles/smoke_main.dds"
		sparkles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ep.core),
			ColorSequenceKeypoint.new(0.30, ep.mid),
			ColorSequenceKeypoint.new(0.68, ep.midB),
			ColorSequenceKeypoint.new(1, ep.outer),
		})
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.24, if rodLevel >= 5 or isPrismatic then 0.32 else 0.22),
			NumberSequenceKeypoint.new(0.75, 0.12),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.40),
			NumberSequenceKeypoint.new(0.22, 0.04),
			NumberSequenceKeypoint.new(0.74, 0.40),
			NumberSequenceKeypoint.new(1, 1),
		})
		sparkles.Lifetime = NumberRange.new(0.50, 0.95)
		sparkles.Rate = if anchored then math.max(4, math.floor(sparkleRate * 0.45)) else sparkleRate
		sparkles.Speed = NumberRange.new(0.8, 2.4)
		sparkles.Drag = 3.4
		sparkles.Acceleration = Vector3.new(0, 2.2, 0)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.LightEmission = 1
		sparkles.LightInfluence = 0
		sparkles:SetAttribute("VfxTier", 2)
		sparkles:SetAttribute("BaseRate", sparkles.Rate)
		sparkles:SetAttribute("RodId", rodInfo.id)
		sparkles.Parent = tipPart
		CollectionService:AddTag(sparkles, "RodVfxManaged")
	end

	-- E. Subtle Crackling Gradient Wisp Tendrils along high-tier rods (TealSpinner = Electric Blue Wisp like Ref #1, Prismatic = Rainbow Storm Wisp!)
	if not anchored and (rodInfo.id == "TealSpinner" or isGold or isPrismatic or rodLevel >= 5) and #segBlankParts >= 3 then
		local arcPairs = {
			{ p0 = segBlankParts[1], p1 = segBlankParts[3], amp = 0.46 },
			{ p0 = segBlankParts[2], p1 = tipPart, amp = 0.56 },
		}
		for bIdx, pair in ipairs(arcPairs) do
			local a0 = Instance.new("Attachment")
			a0.Name = "BodyArcA_" .. tostring(bIdx)
			a0.Position = Vector3.new(0, 0.06, 0)
			a0.Parent = pair.p0
			local a1 = Instance.new("Attachment")
			a1.Name = "BodyArcB_" .. tostring(bIdx)
			a1.Position = Vector3.new(0, -0.04, 0)
			a1.Parent = pair.p1

			local bolt = Instance.new("Beam")
			bolt.Name = "RodBodyLightning_" .. tostring(bIdx)
			bolt.Attachment0 = a0
			bolt.Attachment1 = a1
			bolt.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, ep.outer),
				ColorSequenceKeypoint.new(0.32, ep.mid),
				ColorSequenceKeypoint.new(0.55, ep.core),
				ColorSequenceKeypoint.new(0.82, ep.midB),
				ColorSequenceKeypoint.new(1, ep.outer),
			})
			bolt.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.0),
				NumberSequenceKeypoint.new(0.18, 0.14),
				NumberSequenceKeypoint.new(0.50, 0.02),
				NumberSequenceKeypoint.new(0.82, 0.14),
				NumberSequenceKeypoint.new(1, 1.0),
			})
			bolt.Width0 = if isPrismatic then 0.11 else 0.085
			bolt.Width1 = if isPrismatic then 0.075 else 0.055
			bolt.Segments = 14
			bolt.CurveSize0 = pair.amp
			bolt.CurveSize1 = -pair.amp
			bolt.LightEmission = 1
			bolt.LightInfluence = 0
			bolt.FaceCamera = true
			bolt:SetAttribute("ArcAmp", pair.amp)
			bolt:SetAttribute("BaseSegments", 14)
			bolt:SetAttribute("VfxTier", 2)
			bolt:SetAttribute("RodId", rodInfo.id)
			bolt:SetAttribute("IsPrismatic", isPrismatic)
			bolt.Parent = pair.p0
			CollectionService:AddTag(bolt, "RodBodyArc")
			CollectionService:AddTag(bolt, "RodVfxManaged")
		end
	end

	-- Clean matte MagicaVoxel rod body with sleek feathered glow-gradient VFX (zero circular ball tips, zero black Highlight outlines!)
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
	local customMod = CustomRodModules[info.id]
	tool.GripPos = RodModelBuilder.ROD_GRIP_POS
	if customMod and type(customMod.GripPitchDeg) == "number" then
		local rad = math.rad(customMod.GripPitchDeg)
		tool.GripForward = Vector3.new(0, -math.sin(rad), -math.cos(rad)).Unit
		tool.GripRight = Vector3.new(1, 0, 0)
		tool.GripUp = Vector3.new(0, math.cos(rad), -math.sin(rad)).Unit
	else
		tool.GripForward = Vector3.new(0, -0.18, -0.984).Unit
		tool.GripRight = Vector3.new(1, 0, 0)
		tool.GripUp = Vector3.new(0, 0.984, -0.18).Unit
	end

	-- Invisible clean Handle core so GripPos is 100% consistent across all rod archetypes!
	local handle = makeVoxelPart("Handle", Vector3.new(0.42, 0.42, 1.25), theme.gripColorA, Enum.Material.SmoothPlastic, false)
	handle.Transparency = 1
	handle.Parent = tool

	if customMod and type(customMod.assemble) == "function" then
		customMod.assemble(handle, tool, info, theme, lvl, false, false)
	else
		assembleRod(handle, tool, info, theme, lvl, false, true)
	end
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

	local customMod = CustomRodModules[info.id]
	if customMod and type(customMod.assemble) == "function" then
		customMod.assemble(core, model, info, theme, lvl, true, false)
	else
		assembleRod(core, model, info, theme, lvl, true, includeHighlight ~= false)
	end
	return model
end

-- Builds a lightweight, massless, non-colliding MagicaVoxel rod model for diagonal back holstering!
function RodModelBuilder.buildBackHolsterModel(rodId: string, rodLevel: number?): Model
	local info = RodsConfig.ById[rodId] or RodsConfig.List[1]
	local theme = RodModelBuilder.getTheme(info.id)
	local lvl = math.clamp(math.floor(tonumber(rodLevel) or 1), 1, 5)

	local model = Instance.new("Model")
	model.Name = "BackHolsteredRod"
	model:SetAttribute("RodId", info.id)
	model:SetAttribute("RodLevel", lvl)

	local core = makeVoxelPart("Handle", Vector3.new(0.42, 0.42, 1.25), theme.gripColorA, Enum.Material.SmoothPlastic, false)
	core.Transparency = 1
	core.CFrame = CFrame.new(0, 0, 0)
	core.Parent = model
	model.PrimaryPart = core

	-- Build welded rod body (using anchored=false welds, zero flex Motor6Ds needed on back)
	local customMod = CustomRodModules[info.id]
	if customMod and type(customMod.assemble) == "function" then
		customMod.assemble(core, model, info, theme, lvl, true, true)
	else
		assembleRod(core, model, info, theme, lvl, true, false)
	end

	-- Scale gently (per-rod HolsterScale override for grand mythic rods, else 0.90x) and weld cleanly to Handle
	local scaleFactor = if customMod and type(customMod.HolsterScale) == "number" then customMod.HolsterScale else 0.90
	local origin = core.CFrame
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.CastShadow = false
			desc.Massless = true
			if desc ~= core then
				desc.Size *= scaleFactor
				local rel = origin:ToObjectSpace(desc.CFrame)
				desc.CFrame = origin * CFrame.new(rel.Position * scaleFactor) * (rel - rel.Position)
				local w = Instance.new("WeldConstraint")
				w.Part0 = core
				w.Part1 = desc
				w.Parent = desc
			end
		elseif desc:IsA("Attachment") then
			desc.Position *= scaleFactor
		elseif desc:IsA("BillboardGui") and desc.Name == "RodStarFlare" then
			local baseSz = tonumber(desc:GetAttribute("BaseSize")) or 2.0
			local holsterSz = baseSz * 0.58
			desc:SetAttribute("BaseSize", holsterSz)
			desc.Size = UDim2.fromScale(holsterSz, holsterSz)
		end
	end

	return model
end

return RodModelBuilder
