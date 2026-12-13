--!strict

-- Handcrafted MagicaVoxel 3D Market Stall Builder (Per-Tier Modular Architecture)
-- • Builds standalone, zero-Studs matte MagicaVoxel stalls anchored local to MarketCounter.CFrame
--   (+Z faces the Harbor Boulevard / NPC customers; Plot5..8 mirror automatically!).
-- • Preserves exact DisplaySlot_1..12 alignment on the crushed-ice bed (local Y ≈ +1.65) and keeps
--   full walkway clearance around CashRegister (+X), NpcCounter (+Z), and rear patio (-Z).
-- • Uses greedy-merge-friendly voxel bands & template caching for lean part counts (< 480 single-story,
--   < 650 walkable 2-story landmarks) and sub-millisecond :Clone() + :PivotTo() spawning across all 8 plots.
--
-- Tier Remodel Status (10-Tier Progressive Scale Architecture):
--   • Lv.1 ("Harbor Fish Stall"): Bespoke MagicaVoxel blueprint (compact 0.76x starter scale -> ~13.7w).
--   • Lv.2 ("Captain's Wharf Stall"): Bespoke MagicaVoxel blueprint (0.86x wharf scale -> ~17.5w).
--   • Lv.3 ("Commodore's Pier Market"): Bespoke MagicaVoxel blueprint (0.97x pier scale -> ~20.2w).
--   • Lv.4 ("Admiral's Watchtower Market"): Bespoke MagicaVoxel blueprint (1.10x watchtower scale -> ~23.0w).
--   • Lv.5 ("Grand Lighthouse Market"): Bespoke MagicaVoxel blueprint (native ~25.1w x ~19.2h lighthouse landmark).
--   • Lv.6 ("Oceanic Bazaar"): Bespoke Mythic Craft walkable 2-story + furnished interior + 360° Front & Rear View!
--   • Lv.7 ("Celestial Aquarium"): Bespoke Divine Craft walkable 2-story sanctuary + Celestial Whale + Glass Aquarium Dome!
--   • Lv.8 ("Oceanic Emporium"): Bespoke Legendary Craft monumental 2-story palace pushed forward toward road (~35.8w x ~30.5h)!
--   • Lv.9 ("Ethereal Marine Sanctuary"): Bespoke walkable 3-story sanctuary scaled front & deep rear (~39.5w x ~22.5d x ~34.8h)!
--   • Lv.10 ("The Oceanic Atlas"): Bespoke Mythic Craft walkable 3-story citadel (~41.8w x ~23.6d x ~40.5h) — requires Mythic CelestialWhale!

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)

local MarketStallBuilder = {}

local MAX_STALL_LEVEL = 10
local FLOOR_Y = -1.55 -- Top of MarketPatio relative to MarketCounter.CFrame
MarketStallBuilder.MaxLevel = MAX_STALL_LEVEL

local templateCache: { [number]: Model } = {}

type TierTheme = {
	awningA: Color3,
	awningAShade: Color3,
	awningB: Color3,
	awningBShade: Color3,
	woodWarm: Color3,
	woodMid: Color3,
	woodDark: Color3,
	woodSeam: Color3,
	woodLight: Color3,
	crateAccent: Color3,
	crateAccentDark: Color3,
	fishMain: Color3,
	fishLight: Color3,
	fishBelly: Color3,
	lanternColor: Color3,
	lightColor: Color3,
	chalkTitle: string,
	chalkSub: string,
	chalkAccent: Color3,
}

local LEVEL_THEMES: { [number]: TierTheme } = {
	[1] = {
		-- Level 1: Harbor Fish Stall (matches uploaded reference blueprint!)
		awningA = Color3.fromRGB(45, 111, 214), -- Vibrant Harbor Blue
		awningAShade = Color3.fromRGB(32, 82, 168),
		awningB = Color3.fromRGB(240, 235, 224), -- Warm Sail Canvas Cream
		awningBShade = Color3.fromRGB(212, 204, 188),
		woodWarm = Color3.fromRGB(184, 122, 66),
		woodMid = Color3.fromRGB(148, 92, 46),
		woodDark = Color3.fromRGB(102, 60, 30),
		woodSeam = Color3.fromRGB(74, 42, 20),
		woodLight = Color3.fromRGB(212, 152, 92),
		crateAccent = Color3.fromRGB(42, 102, 188),
		crateAccentDark = Color3.fromRGB(28, 70, 138),
		fishMain = Color3.fromRGB(38, 96, 192),
		fishLight = Color3.fromRGB(82, 148, 232),
		fishBelly = Color3.fromRGB(224, 236, 248),
		lanternColor = Color3.fromRGB(255, 222, 112),
		lightColor = Color3.fromRGB(255, 208, 106),
		chalkTitle = "FRESH CATCH",
		chalkSub = "HARBOR STALL",
		chalkAccent = Color3.fromRGB(156, 216, 255),
	},
	[2] = {
		-- Level 2: Captain's Wharf Stall (matches uploaded Lv.2 reference blueprint!)
		awningA = Color3.fromRGB(40, 98, 204), -- Rich Royal-Harbor Blue
		awningAShade = Color3.fromRGB(28, 70, 156),
		awningB = Color3.fromRGB(244, 240, 230), -- Warm Sail Canvas Cream
		awningBShade = Color3.fromRGB(214, 206, 190),
		woodWarm = Color3.fromRGB(186, 120, 62),
		woodMid = Color3.fromRGB(146, 88, 44),
		woodDark = Color3.fromRGB(98, 56, 28),
		woodSeam = Color3.fromRGB(70, 38, 18),
		woodLight = Color3.fromRGB(218, 156, 94),
		crateAccent = Color3.fromRGB(42, 102, 194),
		crateAccentDark = Color3.fromRGB(28, 70, 142),
		fishMain = Color3.fromRGB(40, 102, 198),
		fishLight = Color3.fromRGB(88, 156, 238),
		fishBelly = Color3.fromRGB(232, 242, 252),
		lanternColor = Color3.fromRGB(255, 224, 114),
		lightColor = Color3.fromRGB(255, 206, 102),
		chalkTitle = "FRESH CATCH",
		chalkSub = "CAPTAIN'S WHARF",
		chalkAccent = Color3.fromRGB(156, 218, 255),
	},
	[3] = {
		-- Level 3: Commodore's Pier Market (matches uploaded Lv.3 reference blueprint!)
		awningA = Color3.fromRGB(36, 92, 206), -- Bold Commodore Royal Blue
		awningAShade = Color3.fromRGB(24, 64, 154),
		awningB = Color3.fromRGB(246, 242, 232), -- Crisp Sail Canvas Cream
		awningBShade = Color3.fromRGB(214, 206, 190),
		woodWarm = Color3.fromRGB(184, 116, 58),
		woodMid = Color3.fromRGB(142, 84, 40),
		woodDark = Color3.fromRGB(94, 52, 26),
		woodSeam = Color3.fromRGB(66, 36, 16),
		woodLight = Color3.fromRGB(218, 154, 90),
		crateAccent = Color3.fromRGB(38, 96, 196),
		crateAccentDark = Color3.fromRGB(24, 64, 138),
		fishMain = Color3.fromRGB(38, 98, 202),
		fishLight = Color3.fromRGB(88, 158, 242),
		fishBelly = Color3.fromRGB(234, 244, 254),
		lanternColor = Color3.fromRGB(255, 224, 112),
		lightColor = Color3.fromRGB(255, 208, 102),
		chalkTitle = "FRESH CATCH",
		chalkSub = "COMMODORE'S PIER",
		chalkAccent = Color3.fromRGB(156, 220, 255),
	},
	[4] = {
		-- Level 4: Admiral's Watchtower Market (matches uploaded Lv.4 master-craft blueprint!)
		awningA = Color3.fromRGB(34, 88, 206), -- Master Admiral Royal Blue
		awningAShade = Color3.fromRGB(22, 60, 152),
		awningB = Color3.fromRGB(248, 244, 234), -- Crisp Sail Canvas Cream
		awningBShade = Color3.fromRGB(214, 206, 190),
		woodWarm = Color3.fromRGB(186, 118, 58),
		woodMid = Color3.fromRGB(142, 84, 40),
		woodDark = Color3.fromRGB(92, 50, 24),
		woodSeam = Color3.fromRGB(64, 34, 16),
		woodLight = Color3.fromRGB(222, 158, 92),
		crateAccent = Color3.fromRGB(40, 98, 202),
		crateAccentDark = Color3.fromRGB(24, 62, 138),
		fishMain = Color3.fromRGB(36, 98, 206),
		fishLight = Color3.fromRGB(90, 162, 246),
		fishBelly = Color3.fromRGB(236, 246, 255),
		lanternColor = Color3.fromRGB(255, 226, 114),
		lightColor = Color3.fromRGB(255, 210, 104),
		chalkTitle = "FRESH CATCH",
		chalkSub = "ADMIRAL'S WATCH",
		chalkAccent = Color3.fromRGB(255, 220, 112),
	},
	[5] = {
		-- Level 5: Grand Lighthouse Market (matches uploaded Lv.5 legendary-craft blueprint!)
		awningA = Color3.fromRGB(30, 84, 206), -- Legendary Harbor Sapphire Blue
		awningAShade = Color3.fromRGB(20, 56, 148),
		awningB = Color3.fromRGB(248, 244, 234), -- Warm Ivory Canvas
		awningBShade = Color3.fromRGB(214, 206, 190),
		woodWarm = Color3.fromRGB(188, 120, 58),
		woodMid = Color3.fromRGB(144, 84, 40),
		woodDark = Color3.fromRGB(92, 48, 24),
		woodSeam = Color3.fromRGB(64, 34, 16),
		woodLight = Color3.fromRGB(226, 162, 92),
		crateAccent = Color3.fromRGB(38, 96, 204),
		crateAccentDark = Color3.fromRGB(22, 60, 138),
		fishMain = Color3.fromRGB(34, 96, 208),
		fishLight = Color3.fromRGB(92, 166, 248),
		fishBelly = Color3.fromRGB(238, 246, 255),
		lanternColor = Color3.fromRGB(255, 228, 116),
		lightColor = Color3.fromRGB(255, 212, 104),
		chalkTitle = "FRESH CATCH",
		chalkSub = "GRAND LIGHTHOUSE",
		chalkAccent = Color3.fromRGB(255, 222, 96),
	},
	[6] = {
		-- Level 6: Oceanic Bazaar (Mythic Craft • Rich Coral Stone, Aqua Crystals, Brass, Navy/Cream Sails & Purple Banners!)
		awningA = Color3.fromRGB(32, 62, 124), -- Mythic Deep Oceanic Navy Sail
		awningAShade = Color3.fromRGB(22, 42, 88),
		awningB = Color3.fromRGB(214, 202, 178), -- Balanced Warm Canvas (zero Night-Tide washout!)
		awningBShade = Color3.fromRGB(178, 164, 140),
		woodWarm = Color3.fromRGB(148, 92, 48), -- Rich Driftwood & Mahogany
		woodMid = Color3.fromRGB(108, 64, 34),
		woodDark = Color3.fromRGB(68, 38, 20),
		woodSeam = Color3.fromRGB(46, 26, 14),
		woodLight = Color3.fromRGB(186, 130, 74),
		crateAccent = Color3.fromRGB(26, 132, 162),
		crateAccentDark = Color3.fromRGB(16, 86, 112),
		fishMain = Color3.fromRGB(30, 82, 178),
		fishLight = Color3.fromRGB(78, 172, 232),
		fishBelly = Color3.fromRGB(216, 232, 246),
		lanternColor = Color3.fromRGB(246, 206, 98),
		lightColor = Color3.fromRGB(76, 214, 246),
		chalkTitle = "MYTHIC CATCH",
		chalkSub = "OCEANIC BAZAAR",
		chalkAccent = Color3.fromRGB(92, 228, 250),
	},
	[7] = {
		-- Level 7: Celestial Aquarium (Divine Craft • Twilight Pearl, Coral Stone, Divine Gold, Aqua Crystal & Royal Amethyst!)
		awningA = Color3.fromRGB(94, 44, 168), -- Royal Celestial Amethyst Violet
		awningAShade = Color3.fromRGB(62, 28, 118),
		awningB = Color3.fromRGB(216, 212, 232), -- Shimmering Twilight Pearl Sail Canvas
		awningBShade = Color3.fromRGB(178, 172, 204),
		woodWarm = Color3.fromRGB(148, 98, 58), -- Polished Driftwood-Gold Planks
		woodMid = Color3.fromRGB(108, 68, 40),
		woodDark = Color3.fromRGB(64, 38, 24),
		woodSeam = Color3.fromRGB(44, 26, 18),
		woodLight = Color3.fromRGB(192, 146, 88),
		crateAccent = Color3.fromRGB(42, 152, 206),
		crateAccentDark = Color3.fromRGB(24, 94, 148),
		fishMain = Color3.fromRGB(24, 98, 214),
		fishLight = Color3.fromRGB(82, 210, 244),
		fishBelly = Color3.fromRGB(216, 232, 248),
		lanternColor = Color3.fromRGB(172, 118, 248),
		lightColor = Color3.fromRGB(78, 216, 248),
		chalkTitle = "DIVINE CATCH",
		chalkSub = "CELESTIAL AQUARIUM",
		chalkAccent = Color3.fromRGB(104, 234, 252),
	},
	[8] = {
		-- Level 8: Oceanic Emporium (Legendary Craft • Twilight Pearl, Coral Stone, Gold, Royal Violet, Sapphire & Aqua!)
		awningA = Color3.fromRGB(86, 40, 162), -- Royal Emporium Violet
		awningAShade = Color3.fromRGB(54, 24, 112),
		awningB = Color3.fromRGB(216, 212, 232), -- Twilight Pearl Ivory Silk
		awningBShade = Color3.fromRGB(178, 172, 204),
		woodWarm = Color3.fromRGB(142, 88, 48), -- Polished Gilded Mahogany Planks
		woodMid = Color3.fromRGB(102, 60, 34),
		woodDark = Color3.fromRGB(60, 34, 20),
		woodSeam = Color3.fromRGB(40, 22, 14),
		woodLight = Color3.fromRGB(190, 142, 82),
		crateAccent = Color3.fromRGB(32, 120, 206),
		crateAccentDark = Color3.fromRGB(20, 72, 142),
		fishMain = Color3.fromRGB(24, 88, 204),
		fishLight = Color3.fromRGB(78, 206, 244),
		fishBelly = Color3.fromRGB(218, 232, 248),
		lanternColor = Color3.fromRGB(244, 204, 102),
		lightColor = Color3.fromRGB(76, 216, 248),
		chalkTitle = "LEGENDARY CATCH",
		chalkSub = "OCEANIC EMPORIUM",
		chalkAccent = Color3.fromRGB(238, 196, 78),
	},
	[9] = {
		-- Level 9: Ethereal Marine Sanctuary (High-Contrast Abyssal Slate, Burnished Gold, Deep Walnut, Ethereal Indigo & Ivory Bones!)
		awningA = Color3.fromRGB(64, 28, 138), -- Deep Ethereal Abyssal Indigo-Violet
		awningAShade = Color3.fromRGB(38, 16, 86),
		awningB = Color3.fromRGB(224, 212, 192), -- Carved Whale-Bone Warm Ivory
		awningBShade = Color3.fromRGB(178, 164, 142),
		woodWarm = Color3.fromRGB(118, 72, 42), -- Rich Burnished Sanctuary Walnut
		woodMid = Color3.fromRGB(84, 48, 28),
		woodDark = Color3.fromRGB(48, 28, 18),
		woodSeam = Color3.fromRGB(30, 18, 12),
		woodLight = Color3.fromRGB(172, 122, 68),
		crateAccent = Color3.fromRGB(38, 118, 206),
		crateAccentDark = Color3.fromRGB(22, 62, 132),
		fishMain = Color3.fromRGB(24, 86, 198),
		fishLight = Color3.fromRGB(84, 202, 242),
		fishBelly = Color3.fromRGB(222, 232, 246),
		lanternColor = Color3.fromRGB(178, 114, 248),
		lightColor = Color3.fromRGB(86, 216, 248),
		chalkTitle = "ETHEREAL CATCH",
		chalkSub = "MARINE SANCTUARY",
		chalkAccent = Color3.fromRGB(168, 124, 255),
	},
	[10] = {
		-- Level 10: The Oceanic Atlas (High-Contrast Abyssal Navy-Slate, Midnight Violet, Antique Gold & Deep Sapphire!)
		awningA = Color3.fromRGB(54, 24, 128), -- Deep Mythic Atlas Indigo
		awningAShade = Color3.fromRGB(32, 14, 82),
		awningB = Color3.fromRGB(218, 214, 232), -- Muted Celestial Pearl-Silver
		awningBShade = Color3.fromRGB(162, 158, 192),
		woodWarm = Color3.fromRGB(112, 66, 38), -- Deep Celestial Port Walnut
		woodMid = Color3.fromRGB(78, 44, 26),
		woodDark = Color3.fromRGB(44, 26, 18),
		woodSeam = Color3.fromRGB(28, 16, 12),
		woodLight = Color3.fromRGB(168, 118, 66),
		crateAccent = Color3.fromRGB(32, 112, 204),
		crateAccentDark = Color3.fromRGB(18, 56, 128),
		fishMain = Color3.fromRGB(18, 78, 196),
		fishLight = Color3.fromRGB(72, 204, 244),
		fishBelly = Color3.fromRGB(220, 232, 246),
		lanternColor = Color3.fromRGB(174, 112, 248),
		lightColor = Color3.fromRGB(78, 218, 248),
		chalkTitle = "MYTHIC ATLAS",
		chalkSub = "THE OCEANIC ATLAS",
		chalkAccent = Color3.fromRGB(96, 230, 255),
	},
}

local function makeSmoothPart(props: {
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	castShadow: boolean?,
	parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.name
	p.Size = props.size
	p.CFrame = props.cf
	p.Color = props.color
	p.Material = props.material or Enum.Material.SmoothPlastic
	p.Transparency = props.transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	local sz = props.size
	local maxAx = math.max(sz.X, sz.Y, sz.Z)
	local minAx = math.min(sz.X, sz.Y, sz.Z)
	local vol = sz.X * sz.Y * sz.Z
	local autoShadow = (p.Transparency < 0.5)
		and (p.Material ~= Enum.Material.Neon)
		and (p.Material ~= Enum.Material.Glass)
		and (p.Shape == Enum.PartType.Block)
		and (maxAx >= 4.0)
		and (minAx >= 0.45)
		and (vol >= 8.0)
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else autoShadow
	p.Parent = props.parent
	return p
end

-- Helper: creates a solid walkable architectural floor/railing/counter part (0 Studs, CanCollide + CanQuery = true!)
local function makeWalkablePart(props: {
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3?,
	material: Enum.Material?,
	transparency: number?,
	castShadow: boolean?,
	parent: Instance,
}): Part
	local trans = props.transparency or 0
	local p = makeSmoothPart({
		name = props.name,
		size = props.size,
		cf = props.cf,
		color = props.color or Color3.fromRGB(255, 255, 255),
		material = props.material,
		transparency = trans,
		castShadow = props.castShadow,
		parent = props.parent,
	})
	p.CanCollide = true
	p.CanQuery = true
	return p
end

-- Helper: builds a smooth climbable staircase (non-colliding sculpted visual steps + invisible WedgePart ramp!)
-- climbDir must be a horizontal unit Vector3 pointing from bottom of stairs toward the upper landing.
local function addWalkableStaircase(props: {
	parent: Instance,
	rampName: string,
	bottomCenter: Vector3,
	climbDir: Vector3,
	width: number,
	height: number,
	runLength: number,
	numSteps: number,
	stepColor: Color3,
	trimColor: Color3,
	trimMaterial: Enum.Material?,
})
	local dir = Vector3.new(props.climbDir.X, 0, props.climbDir.Z).Unit
	local baseCF = CFrame.lookAt(props.bottomCenter, props.bottomCenter + dir)
	local dh = props.height / props.numSteps
	local dd = props.runLength / props.numSteps

	-- Visual sculpted steps (CanCollide = false so R15 feet glide seamlessly up the invisible ramp!)
	for i = 1, props.numSteps do
		local stepY = (i - 0.5) * dh
		local stepZ = -(i - 0.5) * dd
		makeSmoothPart({
			name = "StairStep_" .. tostring(i),
			size = Vector3.new(props.width, dh, dd + 0.08),
			cf = baseCF * CFrame.new(0, stepY, stepZ),
			color = props.stepColor,
			parent = props.parent,
		})
	end

	-- Twin gleaming angled side stringers
	local diag = math.sqrt(props.height * props.height + props.runLength * props.runLength)
	local slopeAng = math.atan2(props.height, props.runLength)
	local midCF = baseCF * CFrame.new(0, props.height * 0.5, -props.runLength * 0.5) * CFrame.Angles(slopeAng, 0, 0)
	for _, side in ipairs({ -1, 1 }) do
		makeSmoothPart({
			name = "StairStringer",
			size = Vector3.new(0.24, 0.36, diag + 0.25),
			cf = midCF * CFrame.new(side * (props.width * 0.5 + 0.10), 0.14, 0),
			color = props.trimColor,
			material = props.trimMaterial,
			parent = props.parent,
		})
	end

	-- Smooth invisible WedgePart climb ramp (+Z faces climbDir so low toe is at bottomCenter and high face is at landing!)
	local rampMid = props.bottomCenter + dir * (props.runLength * 0.5) + Vector3.new(0, props.height * 0.5, 0)
	local wedge = Instance.new("WedgePart")
	wedge.Name = props.rampName
	wedge.Size = Vector3.new(props.width, props.height, props.runLength)
	wedge.CFrame = CFrame.lookAt(rampMid, rampMid - dir)
	wedge.Transparency = 1
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.FrontSurface = Enum.SurfaceType.Smooth
	wedge.BackSurface = Enum.SurfaceType.Smooth
	wedge.LeftSurface = Enum.SurfaceType.Smooth
	wedge.RightSurface = Enum.SurfaceType.Smooth
	wedge.Anchored = true
	wedge.CanCollide = true
	wedge.CanQuery = true
	wedge.CanTouch = false
	wedge.CastShadow = false
	wedge.Parent = props.parent
end

-- Helper: adds a small smooth invisible entry ramp (for dock entrance stairs)
local function addSmoothEntryRamp(parent: Instance, name: string, bottomCenter: Vector3, climbDir: Vector3, width: number, height: number, runLength: number)
	local dir = Vector3.new(climbDir.X, 0, climbDir.Z).Unit
	local mid = bottomCenter + dir * (runLength * 0.5) + Vector3.new(0, height * 0.5, 0)
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = Vector3.new(width, height, runLength)
	wedge.CFrame = CFrame.lookAt(mid, mid - dir)
	wedge.Transparency = 1
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.FrontSurface = Enum.SurfaceType.Smooth
	wedge.BackSurface = Enum.SurfaceType.Smooth
	wedge.LeftSurface = Enum.SurfaceType.Smooth
	wedge.RightSurface = Enum.SurfaceType.Smooth
	wedge.Anchored = true
	wedge.CanCollide = true
	wedge.CanQuery = true
	wedge.CanTouch = false
	wedge.CastShadow = false
	wedge.Parent = parent
end

-- Helper: adds a solid waist-high 2nd-floor balustrade railing between p1 and p2 (CanCollide = true!)
local function addWalkableRailing(
	parent: Instance,
	namePrefix: string,
	p1: Vector3,
	p2: Vector3,
	height: number,
	postColor: Color3,
	railColor: Color3,
	railMat: Enum.Material?
)
	local delta = p2 - p1
	local len = delta.Magnitude
	if len < 0.2 then
		return
	end
	local mid = (p1 + p2) * 0.5
	local railCF = CFrame.lookAt(mid, p2)

	-- Solid invisible barrier along the railing so players never slip off the 2nd floor
	makeWalkablePart({
		name = namePrefix .. "_Collider",
		size = Vector3.new(0.32, height, len),
		cf = railCF * CFrame.new(0, height * 0.5, 0),
		transparency = 1,
		castShadow = false,
		parent = parent,
	})
	-- Top & mid visual bars
	makeSmoothPart({
		name = namePrefix .. "_TopRail",
		size = Vector3.new(0.24, 0.20, len + 0.18),
		cf = railCF * CFrame.new(0, height, 0),
		color = railColor,
		material = railMat,
		parent = parent,
	})
	makeSmoothPart({
		name = namePrefix .. "_MidRail",
		size = Vector3.new(0.14, 0.12, len),
		cf = railCF * CFrame.new(0, height * 0.48, 0),
		color = postColor,
		parent = parent,
	})
	-- Support balusters spaced cleanly every ~3.4 studs
	local numSpans = math.max(1, math.floor(len / 3.4 + 0.5))
	for i = 0, numSpans do
		local t = i / numSpans
		local pos = p1:Lerp(p2, t)
		makeSmoothPart({
			name = namePrefix .. "_Post",
			size = Vector3.new(0.26, height + 0.14, 0.26),
			cf = CFrame.new(pos.X, pos.Y + height * 0.5, pos.Z),
			color = postColor,
			parent = parent,
		})
	end
end

-- Helper: builds a glowing bioluminescent Floating Jellyfish Lantern (NightLantern + LIVE StallFloatBob animated!)
local function drawJellyfishLantern(
	parent: Instance,
	name: string,
	pos: Vector3,
	capColor: Color3,
	glowColor: Color3,
	scale: number
)
	local s = scale
	local jellyModel = Instance.new("Model")
	jellyModel.Name = name
	jellyModel.Parent = parent

	-- Outer translucent dome bell (PrimaryPart pivot for smooth levitation!)
	local bell = makeSmoothPart({
		name = name .. "_Bell",
		size = Vector3.new(2.2 * s, 1.45 * s, 2.2 * s),
		cf = CFrame.new(pos),
		color = capColor,
		material = Enum.Material.Glass,
		transparency = 0.35,
		castShadow = false,
		parent = jellyModel,
	})
	bell.Shape = Enum.PartType.Ball
	jellyModel.PrimaryPart = bell
	-- Inner bioluminescent Neon core (NightLantern reactive!)
	local core = makeSmoothPart({
		name = name .. "_Core",
		size = Vector3.new(1.35 * s, 0.95 * s, 1.35 * s),
		cf = CFrame.new(pos + Vector3.new(0, -0.05 * s, 0)),
		color = glowColor,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = jellyModel,
	})
	core.Shape = Enum.PartType.Ball
	CollectionService:AddTag(core, "NightLantern")
	core:SetAttribute("DayColor", glowColor)

	-- Golden filigree halo rim
	local rim = makeSmoothPart({
		name = name .. "_Rim",
		size = Vector3.new(0.14 * s, 2.25 * s, 2.25 * s),
		cf = CFrame.new(pos + Vector3.new(0, -0.22 * s, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color = Color3.fromRGB(234, 184, 58),
		material = Enum.Material.Metal,
		parent = jellyModel,
	})
	rim.Shape = Enum.PartType.Cylinder

	-- 4 shimmering trailing bioluminescent tentacles
	local offsets = {
		{ -0.45, -0.35, 1.95 },
		{  0.45, -0.35, 1.65 },
		{ -0.30,  0.42, 1.75 },
		{  0.32,  0.40, 2.15 },
	}
	for idx, off in ipairs(offsets) do
		local tLen = off[3] * s
		local tPart = makeSmoothPart({
			name = name .. "_Tendril_" .. tostring(idx),
			size = Vector3.new(0.11 * s, tLen, 0.11 * s),
			cf = CFrame.new(pos + Vector3.new(off[1] * s, -0.45 * s - tLen * 0.5, off[2] * s)),
			color = if idx % 2 == 1 then glowColor else capColor,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = jellyModel,
		})
		CollectionService:AddTag(tPart, "NightLantern")
		tPart:SetAttribute("DayColor", tPart.Color)
	end

	jellyModel:SetAttribute("BobAmp", 0.24 * s)
	jellyModel:SetAttribute("BobSpeed", 1.65)
	jellyModel:SetAttribute("SpinSpeed", 0.24)
	CollectionService:AddTag(jellyModel, "StallFloatBob")
end

-- Helper: draws a clean, greedy-merge-friendly banded oak barrel (merges to ~7 parts!)
local function drawBarrel(
	g: MagicaVoxelKit.VoxelCanvas,
	cx: number,
	cz: number,
	yBase: number,
	height: number,
	halfW: number
)
	local yTop = yBase + height - 1
	-- Solid core wood cylinder-box
	g:fillBox(cx - halfW, yBase, cz - halfW, cx + halfW, yTop, cz + halfW, "woodMid", false)
	-- Chamfer vertical corners for authentic rounded barrel silhouette
	for _, ox in ipairs({ -halfW, halfW }) do
		for _, oz in ipairs({ -halfW, halfW }) do
			g:clear(cx + ox, yBase, cz + oz)
			g:clear(cx + ox, yTop, cz + oz)
		end
	end
	-- Dark recessed top lid interior
	if halfW >= 1 then
		g:fillBox(cx - (halfW - 1), yTop, cz - (halfW - 1), cx + (halfW - 1), yTop, cz + (halfW - 1), "woodDark", false)
	end
	-- Twin wrought-iron barrel hoops (solid horizontal bands merge into 1–2 cuboids!)
	for _, hy in ipairs({ yBase + 1, yTop - 1 }) do
		g:fillBox(cx - halfW, hy, cz - halfW, cx + halfW, hy, cz + halfW, "ironDark", false)
	end
end

-- Helper: draws a rounded wooden dock bollard with coiled rope collar (greedy-merges to ~6 parts!)
local function drawDockPost(
	g: MagicaVoxelKit.VoxelCanvas,
	cx: number,
	cz: number,
	yMin: number,
	yTop: number,
	ropeY1: number,
	ropeY2: number
)
	g:fillBox(cx - 1, yMin, cz - 1, cx + 1, yTop - 1, cz + 1, "woodWarm", false)
	-- Rope collar bands (solid horizontal wraps merge cleanly!)
	g:fillBox(cx - 1, ropeY1, cz - 1, cx + 1, ropeY1, cz + 1, "ropeShade", false)
	if ropeY2 > ropeY1 then
		g:fillBox(cx - 1, ropeY2, cz - 1, cx + 1, ropeY2, cz + 1, "rope", false)
	end
	-- Chamfered lighter top cap
	g:fillBox(cx - 1, yTop, cz, cx + 1, yTop, cz, "woodLight", false)
	g:fillBox(cx, yTop, cz - 1, cx, yTop, cz + 1, "woodLight", false)
end

-- Helper: builds the fine-detail Oval Wooden Fish Sign + Sculpted 3D Roof Marlin atop the canopy
local function buildRoofSignAndMarlin(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.24)
	local pal: MagicaVoxelKit.VoxelPalette = {
		woodFrame = { color = theme.woodDark },
		woodPlaque = { color = theme.woodLight },
		woodBack = { color = theme.woodMid },
		rackWood = { color = theme.woodDark },
		rackMid = { color = theme.woodMid },
		netRope = { color = Color3.fromRGB(206, 174, 118) },
		fishMain = { color = theme.fishMain },
		fishLight = { color = theme.fishLight },
		fishBelly = { color = theme.fishBelly },
		fishFin = { color = Color3.fromRGB(26, 68, 146) },
		eyeWhite = { color = Color3.fromRGB(246, 248, 252) },
		eyeDark = { color = Color3.fromRGB(18, 24, 34) },
	}

	-- 1. Rustic A-Frame Timber Cradle behind sign (supports the 3D roof marlin)
	g:drawLine(-12, 0, -5, -9, 8, -6, "rackWood", false)
	g:drawLine(-11, 0, -5, -8, 8, -6, "rackWood", false)
	g:drawLine(12, 0, -5, 9, 8, -6, "rackWood", false)
	g:drawLine(11, 0, -5, 8, 8, -6, "rackWood", false)
	g:fillBox(-10, 4, -5, 10, 4, -5, "rackMid", false)
	-- Coiled rope netting tucked cleanly into the roof cradle behind the oval sign
	g:fillBox(-9, 2, -4, 9, 3, -5, "netRope", false)

	-- 2. Sculpted 3D Blue-and-Silver Roof Marlin / Tuna perched behind & above the oval sign!
	--    Faces left (-X bill, +X forked tail), visible proudly from both front and back!
	for ix = -11, 10 do
		local t = (ix + 11) / 21
		local halfH = if t < 0.18
			then 0.8 + t * 9.5
			elseif t < 0.65 then 2.7 - (t - 0.18) * 1.5
			else math.max(0.7, 1.9 - (t - 0.65) * 3.5)
		local halfZ = math.max(0.8, halfH * 0.6)
		local cy = 7.4 + math.sin(t * math.pi) * 0.8
		local yLo, yHi = math.floor(cy - halfH), math.ceil(cy + halfH)
		local zR = math.ceil(halfZ)
		for iy = yLo, yHi do
			local dy = (iy - cy) / math.max(0.5, halfH)
			local role = if dy > 0.25
				then "fishMain"
				elseif dy > -0.25 then "fishLight"
				else "fishBelly"
			for iz = -zR, zR do
				local dz = iz / math.max(0.5, halfZ)
				if dy * dy + dz * dz <= 1.05 then
					g:set(ix, iy, iz - 5, role)
				end
			end
		end
	end
	-- Pointed Marlin Bill extending left (-X)
	g:fillBox(-16, 8, -5, -12, 8, -5, "fishFin", false)
	g:set(-12, 7, -5, "fishBelly")
	-- Expressive Marlin Eye on front (+Z) & back (-Z) flanks
	g:set(-8, 8, -3, "eyeWhite")
	g:set(-9, 8, -3, "eyeDark")
	g:set(-8, 8, -7, "eyeWhite")
	g:set(-9, 8, -7, "eyeDark")
	-- Sweeping Marlin Sail / Dorsal Fin along upper back
	g:fillBox(-5, 11, -5, 3, 11, -5, "fishFin", false)
	g:fillBox(-4, 12, -5, 1, 12, -5, "fishFin", false)
	g:fillBox(-3, 13, -5, -1, 13, -5, "fishLight", false)
	-- Dramatic Forked Crescent Tail Fin (+X)
	g:drawLine(10, 7, -5, 14, 11, -5, "fishFin", false)
	g:drawLine(11, 7, -5, 15, 11, -5, "fishMain", false)
	g:drawLine(10, 7, -5, 14, 3, -5, "fishFin", false)
	g:drawLine(11, 7, -5, 15, 3, -5, "fishMain", false)
	g:set(12, 7, -5, "fishMain")

	-- 3. Framed Oval Wooden Fish Sign (front-center peak facing +Z!)
	for ix = -10, 10 do
		for iy = 0, 9 do
			local nx = ix / 10.2
			local ny = (iy - 4.5) / 4.7
			local d = nx * nx + ny * ny
			if d <= 1.0 then
				local isRim = d >= 0.72
				g:set(ix, iy, -1, "woodBack")
				g:set(ix, iy, 0, if isRim then "woodFrame" else "woodPlaque")
				if isRim then
					g:set(ix, iy, 1, "woodFrame")
				end
			end
		end
	end
	-- Raised Carved Blue Fish Emblem right on the Oval Wooden Sign face (z = +1)!
	g:fillBox(-4, 5, 1, 3, 6, 1, "fishMain", false)
	g:fillBox(-5, 4, 1, 4, 4, 1, "fishLight", false)
	g:fillBox(-4, 3, 1, 3, 3, 1, "fishBelly", false)
	g:fillBox(-2, 7, 1, 1, 7, 1, "fishMain", false)
	g:set(5, 5, 1, "fishMain")
	g:fillBox(6, 3, 1, 6, 6, 1, "fishMain", false)
	g:set(-3, 5, 1, "eyeWhite")
	g:set(-4, 5, 1, "eyeDark")

	MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofSignAndMarlin",
		-- Perched cleanly above the front awning ridge so zero stripes clip the oval rim!
		originCF = CFrame.new(0, 6.05, 0.10) * CFrame.Angles(math.rad(8), 0, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
end

-- Helper: builds the freestanding angled A-Frame Wooden Chalkboard Menu
local function buildChalkboardMenu(parent: Model, theme: TierTheme, customCF: CFrame?)
	local boardCF = customCF or (CFrame.new(5.65, -0.75, 2.95) * CFrame.Angles(0, math.rad(-18), 0))
	local boardModel = Instance.new("Model")
	boardModel.Name = "ChalkboardMenu"
	boardModel.Parent = parent

	for _, xSide in ipairs({ -0.82, 0.82 }) do
		makeSmoothPart({
			name = "LegFront",
			size = Vector3.new(0.18, 2.35, 0.18),
			cf = boardCF * CFrame.new(xSide, 1.12, 0.24) * CFrame.Angles(math.rad(-11), 0, 0),
			color = theme.woodDark,
			parent = boardModel,
		})
		makeSmoothPart({
			name = "LegBack",
			size = Vector3.new(0.18, 2.35, 0.18),
			cf = boardCF * CFrame.new(xSide, 1.12, -0.24) * CFrame.Angles(math.rad(11), 0, 0),
			color = theme.woodDark,
			parent = boardModel,
		})
	end
	makeSmoothPart({
		name = "FrameTop",
		size = Vector3.new(1.82, 0.18, 0.26),
		cf = boardCF * CFrame.new(0, 2.24, 0),
		color = theme.woodMid,
		parent = boardModel,
	})
	makeSmoothPart({
		name = "FrameBottom",
		size = Vector3.new(1.76, 0.16, 0.18),
		cf = boardCF * CFrame.new(0, 0.48, 0.36) * CFrame.Angles(math.rad(-11), 0, 0),
		color = theme.woodMid,
		parent = boardModel,
	})

	local slate = makeSmoothPart({
		name = "ChalkSlate",
		size = Vector3.new(1.52, 1.66, 0.12),
		cf = boardCF * CFrame.new(0, 1.34, 0.20) * CFrame.Angles(math.rad(-11), 0, 0),
		color = Color3.fromRGB(32, 38, 46),
		parent = boardModel,
	})

	local sg = Instance.new("SurfaceGui")
	sg.Name = "ChalkMenuGui"
	sg.Face = Enum.NormalId.Back -- Faces +Z toward Harbor Boulevard shoppers!
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 75
	sg.LightInfluence = 0.2
	sg.Parent = slate

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(30, 36, 44)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local border = Instance.new("UIStroke")
	border.Thickness = 4
	border.Color = Color3.fromRGB(224, 228, 232)
	border.Transparency = 0.35
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Parent = bg

	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.new(1, -8, 0.42, 0)
	icon.Position = UDim2.new(0, 4, 0.04, 0)
	icon.BackgroundTransparency = 1
	icon.FontFace = Palette.Fonts.Banner
	icon.Text = "🐟"
	icon.TextScaled = true
	icon.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -10, 0.26, 0)
	title.Position = UDim2.new(0, 5, 0.46, 0)
	title.BackgroundTransparency = 1
	title.FontFace = Palette.Fonts.Banner
	title.Text = theme.chalkTitle
	title.TextColor3 = Color3.fromRGB(244, 246, 248)
	title.TextScaled = true
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -12, 0.20, 0)
	sub.Position = UDim2.new(0, 6, 0.74, 0)
	sub.BackgroundTransparency = 1
	sub.FontFace = Palette.Fonts.Heading
	sub.Text = "~ " .. theme.chalkSub .. " ~"
	sub.TextColor3 = theme.chalkAccent
	sub.TextScaled = true
	sub.Parent = bg
end

-- Level 1: Harbor Fish Stall (and temporary palette host for Lv.2–4 until bespoke references arrive)
local function buildHarborFishStall(level: number): Model
	local theme = LEVEL_THEMES[level] or LEVEL_THEMES[1]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv" .. tostring(level)

	-- Exact origin pivot at MarketCounter.CFrame (0, 0, 0) for instant :Clone() + :PivotTo()
	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Main Architecture Grid: V = 0.40 studs, grounded at originY = -1.75
	--   iy = 0  -> Y ∈ [-1.95, -1.55] (grounded flush into patio/sand)
	--   iy = 2  -> Y ∈ [-1.15, -0.75] (raised timber dock deck surface)
	--   iy = 8  -> Y ∈ [+1.25, +1.65] (crushed ice display bed directly under DisplaySlot_1..12!)
	--   iy = 15 -> Y ∈ [+4.05, +4.45] (front awning eave -> ~5.8 studs headroom above patio)
	--   iy = 21 -> Y ∈ [+6.45, +6.85] (rear awning ridge peak)
	local g = MagicaVoxelKit.createGrid(0.40)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		rope = { color = Color3.fromRGB(220, 192, 140) },
		ropeShade = { color = Color3.fromRGB(176, 146, 98) },
		netRope = { color = Color3.fromRGB(214, 184, 130) },
		netDark = { color = Color3.fromRGB(168, 138, 92) },
		cork = { color = Color3.fromRGB(216, 166, 96) },
		awningA = { color = theme.awningA },
		awningAShade = { color = theme.awningAShade },
		awningB = { color = theme.awningB },
		awningBShade = { color = theme.awningBShade },
		iceBright = { color = Color3.fromRGB(230, 246, 255) },
		iceMid = { color = Color3.fromRGB(178, 222, 248) },
		iceDeep = { color = Color3.fromRGB(128, 190, 232) },
		ironDark = { color = Color3.fromRGB(44, 50, 62), material = Enum.Material.Metal },
		ironLight = { color = Color3.fromRGB(132, 142, 156), material = Enum.Material.Metal },
		crateBlue = { color = theme.crateAccent },
		crateBlueDark = { color = theme.crateAccentDark },
		buoyRed = { color = Color3.fromRGB(218, 66, 56) },
		buoyWhite = { color = Color3.fromRGB(242, 238, 230) },
		moss = { color = Color3.fromRGB(106, 142, 62) },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- =========================================================================
	-- 1. WOODEN DECK (BASE PLATFORM) & UNDER-DECK PILINGS
	-- =========================================================================
	-- Grounded timber sleeper beams & perimeter joists (iy = 0..1)
	g:fillBox(-21, 0, -8, 21, 1, -7, "woodDark", false)
	g:fillBox(-21, 0, 7, 21, 1, 8, "woodDark", false)
	g:fillBox(-21, 0, -7, -20, 1, 7, "woodSeam", false)
	g:fillBox(20, 0, -7, 21, 1, 7, "woodSeam", false)

	-- Raised Planked Wooden Deck (iy = 2, clean full-width plank strips merge to ~16 parts!)
	g:fillBox(-21, 2, -9, 21, 2, 9, "woodWarm", false)
	for iz = -8, 8 do
		if iz % 3 == 0 then
			g:fillBox(-20, 2, iz, 20, 2, iz, "woodSeam", false)
		elseif (iz % 6 == 1) or (iz % 6 == -5) then
			g:fillBox(-20, 2, iz, 20, 2, iz, "woodLight", false)
		elseif (iz % 6 == 4) or (iz % 6 == -2) then
			g:fillBox(-20, 2, iz, 20, 2, iz, "woodMid", false)
		end
	end
	-- Dark outer deck framing rim
	g:fillBox(-21, 2, -9, 21, 2, -9, "woodDark", false)
	g:fillBox(-21, 2, 9, 21, 2, 9, "woodDark", false)
	g:fillBox(-21, 2, -8, -21, 2, 8, "woodDark", false)
	g:fillBox(21, 2, -8, 21, 2, 8, "woodDark", false)

	-- Subtle coastal moss tuft on front-left post base (faithful to reference!)
	g:fillBox(-20, 3, 5, -19, 3, 6, "moss", false)
	g:set(-20, 4, 6, "moss")

	-- =========================================================================
	-- 2. STRUCTURAL DOCK POSTS (BOLLARDS WITH COILED ROPE WRAPS)
	-- =========================================================================
	drawDockPost(g, -19, 8, 0, 7, 4, 5)
	drawDockPost(g, 19, 8, 0, 7, 4, 5)
	drawDockPost(g, 21, 7, 0, 5, 3, 3) -- Companion short dock piling!
	drawDockPost(g, -20, -8, 0, 5, 3, 3)
	drawDockPost(g, 20, -8, 0, 5, 3, 3)

	-- =========================================================================
	-- 3. FISH DISPLAY COUNTER (MAIN STALL AREA) + CRUSHED ICE BED
	-- =========================================================================
	-- Counter spans ix: -15..+15 (12.4 studs wide), iz: -5..+5 (4.4 studs deep)
	-- DisplaySlot_1..12 occupy ix: -13..+13, iz: -3..+3 at Y = +1.75 (resting right atop iy = 8 ice!)
	g:fillBox(-15, 3, -5, 15, 7, 5, "woodWarm", false)
	-- Crisp horizontal plank seams around the exterior (greedy-merges cleanly!)
	for _, sy in ipairs({ 4, 6 }) do
		g:fillBox(-15, sy, 5, 15, sy, 5, "woodSeam", false)
		g:fillBox(-15, sy, -5, 15, sy, -5, "woodSeam", false)
		g:fillBox(-15, sy, -5, -15, sy, 5, "woodSeam", false)
		g:fillBox(15, sy, -5, 15, sy, 5, "woodSeam", false)
	end
	-- Slanted rear/side counter rim lips & lighter cap trim
	g:fillBox(-15, 8, 5, 15, 8, 5, "woodLight", false)
	g:fillBox(-15, 8, -5, -15, 8, 5, "woodLight", false)
	g:fillBox(15, 8, -5, 15, 8, 5, "woodLight", false)
	g:fillBox(-15, 8, -5, 15, 9, -5, "woodLight", false)
	g:fillBox(-15, 9, -5, -15, 9, -1, "woodLight", false)
	g:fillBox(15, 9, -5, 15, 9, -1, "woodLight", false)
	-- Corner vertical timber posts & front crate dividers
	for _, bx in ipairs({ -15, -8, 0, 8, 15 }) do
		g:fillBox(bx, 3, 5, bx, 8, 5, "woodDark", false)
	end
	for _, cx in ipairs({ -15, 15 }) do
		g:fillBox(cx, 3, -5, cx, 9, -5, "woodDark", false)
	end

	-- Sparkling Crushed Ice Bed at iy = 8 (top Y = +1.65) in crisp ice facet patches!
	g:fillBox(-14, 8, -4, 14, 8, 4, "iceBright", false)
	for _, patch in ipairs({
		{ -13, -3, -7, 0, "iceMid" },
		{ -2, 1, 5, 4, "iceMid" },
		{ 8, -3, 13, 1, "iceMid" },
		{ -9, 2, -4, 4, "iceDeep" },
		{ 2, -4, 6, -1, "iceDeep" },
	}) do
		g:fillBox(patch[1], 8, patch[2], patch[3], 8, patch[4], patch[5], false)
	end

	-- =========================================================================
	-- 4. SLANTED CANOPY POSTS, ROOF RAFTERS & HANGING LANTERN BEAM
	-- =========================================================================
	for _, side in ipairs({ -1, 1 }) do
		-- Lower slanted front post (iy = 3..9) + upper leaned shaft (iy = 10..15)
		local fx1 = if side < 0 then -17 else 16
		local fx2 = if side < 0 then -16 else 17
		g:fillBox(fx1, 3, 5, fx2, 9, 6, "woodWarm", false)
		g:fillBox(fx1 - side, 10, 5, fx2 - side, 15, 6, "woodWarm", false)
		-- Coiled rope wraps at post base (iy = 3..4) & top (iy = 13..14)
		g:fillBox(fx1, 3, 5, fx2, 3, 6, "ropeShade", false)
		g:fillBox(fx1, 4, 5, fx2, 4, 6, "rope", false)
		g:fillBox(fx1 - side, 13, 5, fx2 - side, 13, 6, "ropeShade", false)
		g:fillBox(fx1 - side, 14, 5, fx2 - side, 14, 6, "rope", false)

		-- Rear vertical timber posts (iy = 3..20) with rope lashings
		g:fillBox(fx1, 3, -8, fx2, 20, -7, "woodMid", false)
		g:fillBox(fx1, 3, -8, fx2, 4, -7, "rope", false)
		g:fillBox(fx1, 18, -8, fx2, 18, -7, "rope", false)

		-- Sloped side timber rafters (clean 2-step beams merge into ~6 parts instead of ~40 single voxels!)
		g:fillBox(side * 16, 19, -8, side * 16, 20, -3, "woodDark", false)
		g:fillBox(side * 16, 17, -2, side * 16, 18, 3, "woodDark", false)
		g:fillBox(side * 16, 15, 4, side * 16, 16, 8, "woodDark", false)
		-- Clean stepped corner braces
		g:fillBox(side * 14, 14, 5, side * 15, 14, 5, "woodDark", false)
		g:fillBox(side * 14, 18, -7, side * 15, 18, -7, "woodDark", false)
	end

	-- Horizontal front & rear header cross-beams
	g:fillBox(-17, 15, 5, 17, 15, 6, "woodDark", false)
	g:fillBox(-17, 20, -8, 17, 20, -7, "woodDark", false)

	-- =========================================================================
	-- 5. HANGING WROUGHT-IRON LANTERN (LEFT OVERHANGING ROOF BEAM + NIGHT LIGHT)
	-- =========================================================================
	-- Extended left timber beam projecting out to ix = -22 at iy = 17, iz = +4..+5
	g:fillBox(-22, 17, 4, -15, 17, 5, "woodMid", false)
	g:fillBox(-22, 16, 4, -21, 16, 5, "woodDark", false)
	g:drawLine(-19, 16, 5, -16, 14, 5, "woodDark", false)

	-- Iron suspension chain (ix = -21, iz = +4, iy = 15..16)
	g:fillBox(-21, 15, 4, -21, 16, 4, "ironDark", false)

	-- Classic hanging wrought-iron Harbor Lantern floating cleanly mid-air (iy = 11..14)!
	g:fillBox(-22, 14, 3, -20, 14, 5, "ironDark", false) -- Lantern peaked iron cap
	g:fillBox(-22, 11, 3, -20, 11, 5, "ironDark", false) -- Lantern iron base
	-- Full bright glowing golden glass panes (iy = 12..13, NightLantern!) with crisp dark corner posts
	g:fillBox(-22, 12, 3, -20, 13, 5, "lanternGlow", false)
	for _, lx in ipairs({ -22, -20 }) do
		for _, lz in ipairs({ 3, 5 }) do
			g:fillBox(lx, 12, lz, lx, 13, lz, "ironDark", false)
		end
	end

	-- =========================================================================
	-- 6. ICONIC BLUE & WHITE STRIPED SLOPED CANOPY AWNING
	-- =========================================================================
	-- 6 clean stepped Z-bands across 13 alternating 3-voxel stripes (greedy-merges to ~78 parts!)
	local awningBands = {
		{ z1 = -9, z2 = -6, y = 21 },
		{ z1 = -5, z2 = -3, y = 20 },
		{ z1 = -2, z2 = 0,  y = 19 },
		{ z1 = 1,  z2 = 3,  y = 18 },
		{ z1 = 4,  z2 = 6,  y = 17 },
		{ z1 = 7,  z2 = 8,  y = 16 },
		{ z1 = 9,  z2 = 10, y = 15 },
	}
	for _, band in ipairs(awningBands) do
		for stripeIdx = 0, 12 do
			local x1 = -18 + stripeIdx * 3
			local x2 = math.min(18, x1 + 2)
			local role = if (stripeIdx % 2 == 0) then "awningA" else "awningB"
			g:fillBox(x1, band.y, band.z1, x2, band.y, band.z2, role, false)
		end
	end
	-- Scalloped Canvas Valance Flap across front eave (iz = +10, iy = 14)
	for stripeIdx = 0, 12 do
		local x1 = -18 + stripeIdx * 3
		if x1 + 1 <= 18 then
			local role = if (stripeIdx % 2 == 0) then "awningAShade" else "awningBShade"
			g:set(x1 + 1, 14, 10, role)
		end
	end

	-- =========================================================================
	-- 7. DRAPED FISHING NETS, CORK FLOATS & LIFEBUOY RING
	-- =========================================================================
	-- Sweeping catenary fishing net swag hanging under the right awning eave (ix = +4..+17, iz = +9)
	-- Uses clean stepped horizontal rope strands + cork floats (lean part count & open counter view!)
	g:fillBox(4, 14, 9, 17, 14, 9, "netRope", false)
	g:fillBox(6, 13, 9, 15, 13, 9, "netDark", false)
	g:fillBox(8, 12, 9, 13, 12, 9, "netRope", false)
	-- Open diamond mesh cutouts
	for _, cx in ipairs({ 6, 10, 14 }) do
		g:clear(cx, 14, 9)
	end
	g:clear(9, 13, 9)
	g:clear(12, 13, 9)
	-- Round warm-tan cork floats knotted along the hanging awning net
	for _, fl in ipairs({ { 5, 13, 10 }, { 10, 12, 10 }, { 15, 13, 10 } }) do
		g:set(fl[1], fl[2], fl[3], "cork")
	end

	-- Secondary small draped net hanging off front-right deck edge beside dock post
	g:fillBox(12, 3, 9, 18, 3, 9, "netRope", false)
	g:fillBox(13, 2, 9, 17, 2, 9, "netDark", false)
	g:fillBox(14, 1, 9, 16, 1, 9, "netRope", false)
	g:clear(15, 2, 9)
	g:set(14, 1, 10, "cork")
	g:set(17, 2, 10, "cork")

	-- Classic Red-and-White Lifebuoy Ring hanging on the front-left canopy post!
	local bY, bZ = 12, 6
	g:fillBox(-18, bY + 2, bZ - 1, -18, bY + 2, bZ + 1, "buoyWhite", false)
	g:fillBox(-18, bY - 2, bZ - 1, -18, bY - 2, bZ + 1, "buoyWhite", false)
	g:fillBox(-18, bY - 1, bZ - 2, -18, bY + 1, bZ - 2, "buoyRed", false)
	g:fillBox(-18, bY - 1, bZ + 2, -18, bY + 1, bZ + 2, "buoyRed", false)
	g:set(-18, bY + 2, bZ, "buoyRed")
	g:set(-18, bY - 2, bZ, "buoyRed")
	g:set(-18, bY + 3, bZ, "rope")

	-- =========================================================================
	-- 8. BARRELS, BLUE FISH CRATE & METAL PAIL (STORAGE DECOR)
	-- =========================================================================
	drawBarrel(g, -6, -7, 3, 5, 1) -- Rear Oak Barrel visible through open stall
	drawBarrel(g, 18, -4, 3, 5, 1) -- Right-side Oak Barrel
	drawBarrel(g, 19, 3, 3, 4, 1)  -- Front-right small barrel beside dock posts

	-- Blue Harbor Fish Crate / Tub with crushed ice inside (right deck wing)
	g:fillBox(16, 3, 0, 19, 4, 2, "crateBlueDark", false)
	g:fillBox(16, 5, 0, 19, 5, 2, "crateBlue", false)
	g:fillBox(17, 5, 1, 18, 5, 1, "iceBright", false)

	-- Small Galvanized Metal Fish Pail on the front-left deck beside the counter!
	g:fillBox(-14, 3, 6, -13, 3, 7, "ironDark", false)
	g:fillBox(-14, 4, 6, -13, 4, 7, "ironLight", false)
	g:set(-13, 5, 6, "ironDark")

	-- Compile main MagicaVoxel architecture + Night-Tide reactive hanging lantern PointLight!
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = theme.lightColor,
		lightOffset = Vector3.new(-8.4, 5.0, 1.6), -- Exact center of raised hanging iron lantern!
		lightRange = 24,
		lightDayBrightness = 0.30,
		lightNightBrightness = 2.00,
		tagAsRemodel = false,
	})

	-- Fine-detail Oval Wooden Fish Sign + Sculpted 3D Roof Marlin atop the canopy
	buildRoofSignAndMarlin(model, theme)

	-- Angled A-Frame Wooden Chalkboard Menu standing cleanly on the right-front deck
	buildChalkboardMenu(model, theme)

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds the fine-detail Wooden Ship's Wheel (Helm) + Upgraded Oval Fish Sign for Lv.2
local function buildRoofWheelAndSign(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.25)
	local pal: MagicaVoxelKit.VoxelPalette = {
		woodFrame = { color = theme.woodDark },
		woodPlaque = { color = theme.woodLight },
		woodBack = { color = theme.woodMid },
		wheelWood = { color = Color3.fromRGB(174, 108, 52) },
		wheelDark = { color = Color3.fromRGB(116, 66, 30) },
		wheelSpoke = { color = Color3.fromRGB(204, 140, 76) },
		brass = { color = Color3.fromRGB(232, 184, 62), material = Enum.Material.Metal },
		leaf = { color = Color3.fromRGB(96, 152, 54) },
		fishMain = { color = theme.fishMain },
		fishLight = { color = theme.fishLight },
		fishBelly = { color = theme.fishBelly },
		eyeWhite = { color = Color3.fromRGB(246, 248, 252) },
		eyeDark = { color = Color3.fromRGB(18, 24, 34) },
	}

	-- 1. Grand Sculpted Wooden Ship's Helm Wheel crowning the upper roof (centered at x=+3, y=9, z=-5)!
	local wx, wy, wz = 3, 9, -5
	-- Circular wooden wheel rim (radius ~6.2 voxels = 1.55 studs, plus protruding spoke handles out to r=9!)
	for dx = -7, 7 do
		for dy = -7, 7 do
			local d = math.sqrt(dx * dx + dy * dy)
			if d >= 5.0 and d <= 6.7 then
				local role = if d > 6.0 then "wheelDark" else "wheelWood"
				g:set(wx + dx, wy + dy, wz, role)
				g:set(wx + dx, wy + dy, wz - 1, "wheelDark")
			end
		end
	end
	-- 8 radiating wooden spokes + protruding turned handles past the rim!
	local dirs = {
		{ 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
		{ 0.707, 0.707 }, { -0.707, 0.707 }, { 0.707, -0.707 }, { -0.707, -0.707 },
	}
	for _, dir in ipairs(dirs) do
		local x2 = math.floor(wx + dir[1] * 9.2 + 0.5)
		local y2 = math.floor(wy + dir[2] * 9.2 + 0.5)
		g:drawLine(wx, wy, wz, x2, y2, wz, "wheelSpoke", false)
		-- Brass tip ring / turned knob at end of each helm handle
		g:set(x2, y2, wz, "wheelWood")
	end
	-- Central brass & oak hub
	g:fillBox(wx - 1, wy - 1, wz - 1, wx + 1, wy + 1, wz + 1, "wheelDark", false)
	g:set(wx, wy, wz + 1, "brass")
	g:set(wx, wy, wz - 1, "brass")
	-- Supporting angled roof timber braces & coastal foliage tufts flanking the helm wheel
	g:drawLine(wx - 9, 1, wz, wx - 4, 5, wz, "wheelDark", false)
	g:drawLine(wx + 9, 1, wz, wx + 4, 5, wz, "wheelDark", false)
	g:fillBox(wx + 7, 2, wz, wx + 9, 3, wz + 1, "leaf", false)
	g:fillBox(wx - 12, 2, wz + 1, wx - 10, 3, wz + 2, "leaf", false)

	-- 2. Upgraded Large Oval Wooden Fish Sign mounted proudly at front-center (shifted slightly left of wheel like blueprint!)
	local sx = -2
	for ix = -11, 11 do
		for iy = 0, 10 do
			local nx = ix / 11.2
			local ny = (iy - 5.0) / 5.2
			local d = nx * nx + ny * ny
			if d <= 1.0 then
				local isRim = d >= 0.72
				g:set(sx + ix, iy, -1, "woodBack")
				g:set(sx + ix, iy, 0, if isRim then "woodFrame" else "woodPlaque")
				if isRim then
					g:set(sx + ix, iy, 1, "woodFrame")
				end
			end
		end
	end
	-- Bold Carved Blue-and-Silver Fish Emblem on front of the oval plaque (z = +1)
	g:fillBox(sx - 5, 6, 1, sx + 4, 7, 1, "fishMain", false)
	g:fillBox(sx - 6, 5, 1, sx + 5, 5, 1, "fishLight", false)
	g:fillBox(sx - 5, 3, 1, sx + 4, 4, 1, "fishBelly", false)
	g:fillBox(sx - 2, 8, 1, sx + 2, 8, 1, "fishMain", false)
	g:fillBox(sx + 6, 4, 1, sx + 6, 6, 1, "fishMain", false)
	g:fillBox(sx + 7, 3, 1, sx + 7, 7, 1, "fishMain", false)
	g:set(sx - 4, 6, 1, "eyeWhite")
	g:set(sx - 5, 6, 1, "eyeDark")

	MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofWheelAndSign",
		originCF = CFrame.new(0, 6.62, 0.08) * CFrame.Angles(math.rad(6), 0, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
end

-- Helper: builds a smooth tilted striped awning wing (crisp slanted canvas matching Lv.2 blueprint!)
local function buildSlopedCanopyWing(
	parent: Instance,
	namePrefix: string,
	centerCF: CFrame,
	totalWidth: number,
	slopeDepth: number,
	numStripes: number,
	tiltDeg: number,
	theme: TierTheme
)
	local stripeW = totalWidth / numStripes
	local startX = -totalWidth * 0.5 + stripeW * 0.5
	local rotCF = centerCF * CFrame.Angles(math.rad(tiltDeg), 0, 0)

	for i = 0, numStripes - 1 do
		local isBlue = (i % 2 == 0)
		local xOff = startX + i * stripeW
		makeSmoothPart({
			name = namePrefix .. "_Stripe_" .. tostring(i + 1),
			size = Vector3.new(stripeW, 0.26, slopeDepth),
			cf = rotCF * CFrame.new(xOff, 0, 0),
			color = if isBlue then theme.awningA else theme.awningB,
			parent = parent,
		})
		-- Hanging vertical scalloped valance trim along the front eave edge
		makeSmoothPart({
			name = namePrefix .. "_Valance_" .. tostring(i + 1),
			size = Vector3.new(stripeW * 0.92, 0.48, 0.16),
			cf = rotCF * CFrame.new(xOff, -0.26, slopeDepth * 0.5 - 0.04) * CFrame.Angles(math.rad(-tiltDeg), 0, 0),
			color = if isBlue then theme.awningAShade else theme.awningBShade,
			parent = parent,
		})
	end
end

-- Helper: builds the 4 Decorative Blue Fish Pennant Banners hanging under the Lv.2 front eaves
local function buildFishPennantBanners(parent: Model, theme: TierTheme)
	local bannerModel = Instance.new("Model")
	bannerModel.Name = "DecorativeBanners"
	bannerModel.Parent = parent

	for i, xPos in ipairs({ -6.4, -4.6, -1.8, 0.2 }) do
		local flag = makeSmoothPart({
			name = "PennantBanner_" .. tostring(i),
			size = Vector3.new(1.15, 1.38, 0.08),
			cf = CFrame.new(xPos, 3.88, 3.32),
			color = theme.awningA,
			parent = bannerModel,
		})
		-- Top horizontal wooden dowel rod holding the banner cleanly below the valance
		makeSmoothPart({
			name = "BannerRod_" .. tostring(i),
			size = Vector3.new(1.32, 0.12, 0.12),
			cf = CFrame.new(xPos, 4.58, 3.32),
			color = theme.woodDark,
			parent = bannerModel,
		})

		local sg = Instance.new("SurfaceGui")
		sg.Name = "BannerFishGui"
		sg.Face = Enum.NormalId.Back -- Faces +Z toward Harbor Boulevard!
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 70
		sg.LightInfluence = 0.2
		sg.Parent = flag

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningA
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Color = Color3.fromRGB(238, 244, 255)
		stroke.Transparency = 0.25
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.84, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.08, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextScaled = true
		lbl.Parent = bg
	end
end

-- Helper: draws a hanging wrought-iron harbor lantern in voxel space (merges cleanly!)
local function drawHangingLantern(g: MagicaVoxelKit.VoxelCanvas, cx: number, cz: number, yTopChain: number, yBase: number)
	-- Iron suspension chain
	g:fillBox(cx, yBase + 4, cz, cx, yTopChain, cz, "ironDark", false)
	-- Peaked iron cap & base tray
	g:fillBox(cx - 1, yBase + 3, cz - 1, cx + 1, yBase + 3, cz + 1, "ironDark", false)
	g:fillBox(cx - 1, yBase, cz - 1, cx + 1, yBase, cz + 1, "ironDark", false)
	-- Bright glowing golden Neon glass core (NightLantern tagged!) + 4 crisp iron corner ribs
	g:fillBox(cx - 1, yBase + 1, cz - 1, cx + 1, yBase + 2, cz + 1, "lanternGlow", false)
	for _, ox in ipairs({ -1, 1 }) do
		for _, oz in ipairs({ -1, 1 }) do
			g:fillBox(cx + ox, yBase + 1, cz + oz, cx + ox, yBase + 2, cz + oz, "ironDark", false)
		end
	end
end

-- Level 2: Captain's Wharf Stall (Full bespoke MagicaVoxel remodel matching uploaded Lv.2 blueprint!)
local function buildCaptainsWharfStall(): Model
	local theme = LEVEL_THEMES[2]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv2"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Main Architecture Grid: V = 0.40 studs, grounded at originY = -1.75
	local g = MagicaVoxelKit.createGrid(0.40)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		rope = { color = Color3.fromRGB(224, 196, 144) },
		ropeShade = { color = Color3.fromRGB(178, 148, 100) },
		netRope = { color = Color3.fromRGB(218, 188, 134) },
		netDark = { color = Color3.fromRGB(170, 140, 94) },
		cork = { color = Color3.fromRGB(232, 162, 86) },
		iceBright = { color = Color3.fromRGB(232, 246, 255) },
		iceMid = { color = Color3.fromRGB(178, 224, 250) },
		iceDeep = { color = Color3.fromRGB(128, 190, 234) },
		ironDark = { color = Color3.fromRGB(46, 52, 66), material = Enum.Material.Metal },
		ironLight = { color = Color3.fromRGB(136, 148, 164), material = Enum.Material.Metal },
		brass = { color = Color3.fromRGB(232, 186, 62), material = Enum.Material.Metal },
		crateBlue = { color = theme.crateAccent },
		crateBlueDark = { color = theme.crateAccentDark },
		leaf = { color = Color3.fromRGB(98, 158, 56) },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- =========================================================================
	-- 1. EXPANDED STEPPED WOODEN DECK PLATFORM (20.4 x 8.4 STUDS)
	-- =========================================================================
	-- Grounded timber sleeper beams (iy = 0..1) + front entry step ledge (iz = +10, iy = 1)
	g:fillBox(-23, 0, -9, 23, 1, -8, "woodDark", false)
	g:fillBox(-23, 0, 8, 23, 1, 9, "woodDark", false)
	g:fillBox(-23, 0, -8, -22, 1, 8, "woodSeam", false)
	g:fillBox(22, 0, -8, 23, 1, 8, "woodSeam", false)
	g:fillBox(-21, 0, 10, 21, 1, 10, "woodMid", false) -- Front stepped wharf edge!

	-- Raised planked wooden deck surface (iy = 2, X: -23..+23, Z: -9..+9)
	g:fillBox(-23, 2, -9, 23, 2, 9, "woodWarm", false)
	for iz = -8, 8 do
		if iz % 3 == 0 then
			g:fillBox(-22, 2, iz, 22, 2, iz, "woodSeam", false)
		elseif (iz % 6 == 1) or (iz % 6 == -5) then
			g:fillBox(-22, 2, iz, 22, 2, iz, "woodLight", false)
		elseif (iz % 6 == 4) or (iz % 6 == -2) then
			g:fillBox(-22, 2, iz, 22, 2, iz, "woodMid", false)
		end
	end
	g:fillBox(-23, 2, -9, 23, 2, -9, "woodDark", false)
	g:fillBox(-23, 2, 9, 23, 2, 9, "woodDark", false)
	g:fillBox(-23, 2, -8, -23, 2, 8, "woodDark", false)
	g:fillBox(23, 2, -8, 23, 2, 8, "woodDark", false)

	-- =========================================================================
	-- 2. CORNER DOCK POSTS & LOW CROSS-BRACED CORNER RAILINGS
	-- =========================================================================
	drawDockPost(g, -21, 8, 0, 8, 4, 6) -- Front-left wharf corner post
	drawDockPost(g, 21, 8, 0, 8, 4, 6)  -- Front-right wharf corner post
	drawDockPost(g, -22, -8, 0, 6, 3, 4)
	drawDockPost(g, 22, -8, 0, 6, 3, 4)

	-- Sturdy low wooden side railings framing left & right wings (faithful to Lv.2 blueprint!)
	for _, side in ipairs({ -1, 1 }) do
		local rx = side * 21
		g:fillBox(rx, 6, 1, rx, 6, 7, "woodLight", false) -- Top rail bar
		g:fillBox(rx, 4, 1, rx, 4, 7, "woodMid", false)   -- Mid rail bar
		g:fillBox(rx, 3, 1, rx, 6, 2, "woodDark", false)  -- Mid rail post
	end

	-- =========================================================================
	-- 3. LARGE UPGRADED FISH DISPLAY COUNTER + CRUSHED ICE BED
	-- =========================================================================
	-- Spans ix: -16..+14 (12.4 studs wide), iz: -5..+5 -> DisplaySlot_1..12 sit right on iy=8 ice!
	g:fillBox(-16, 3, -5, 14, 7, 5, "woodWarm", false)
	for _, sy in ipairs({ 4, 6 }) do
		g:fillBox(-16, sy, 5, 14, sy, 5, "woodSeam", false)
		g:fillBox(-16, sy, -5, 14, sy, -5, "woodSeam", false)
		g:fillBox(-16, sy, -5, -16, sy, 5, "woodSeam", false)
		g:fillBox(14, sy, -5, 14, sy, 5, "woodSeam", false)
	end
	-- Heavy wood rim & slanted rear edge
	g:fillBox(-16, 8, 5, 14, 8, 5, "woodLight", false)
	g:fillBox(-16, 8, -5, -16, 8, 5, "woodLight", false)
	g:fillBox(14, 8, -5, 14, 8, 5, "woodLight", false)
	g:fillBox(-16, 8, -5, 14, 9, -5, "woodLight", false)
	g:fillBox(-16, 9, -5, -16, 9, -1, "woodLight", false)
	g:fillBox(14, 9, -5, 14, 9, -1, "woodLight", false)
	-- Corner vertical dividers & dark timber pilasters
	for _, bx in ipairs({ -16, -9, -1, 7, 14 }) do
		g:fillBox(bx, 3, 5, bx, 8, 5, "woodDark", false)
	end
	g:fillBox(-16, 3, -5, -16, 9, -5, "woodDark", false)
	g:fillBox(14, 3, -5, 14, 9, -5, "woodDark", false)

	-- Sparkling Crushed Ice Bed at iy = 8 (top Y = +1.65)
	g:fillBox(-15, 8, -4, 13, 8, 4, "iceBright", false)
	for _, patch in ipairs({
		{ -14, -3, -7, 1, "iceMid" },
		{ -3, 0, 4, 4, "iceMid" },
		{ 6, -4, 12, 0, "iceMid" },
		{ -10, 2, -5, 4, "iceDeep" },
		{ 1, -3, 5, -1, "iceDeep" },
	}) do
		g:fillBox(patch[1], 8, patch[2], patch[3], 8, patch[4], patch[5], false)
	end

	-- Front woven wooden fish basket + small potted coastal green bush right beside counter (from blueprint!)
	g:fillBox(-3, 3, 6, 0, 4, 7, "woodMid", false)
	g:fillBox(-3, 5, 6, 0, 5, 7, "rope", false)
	g:fillBox(2, 3, 6, 3, 3, 7, "woodDark", false)
	g:fillBox(2, 4, 6, 3, 5, 7, "leaf", false)
	g:fillBox(-15, 9, -4, -12, 9, -3, "leaf", false) -- Small left-rear greenery tuft behind counter

	-- =========================================================================
	-- 4. STRUCTURAL TIMBER COLUMNS (3 FRONT BAYS + REAR SUPPORT FRAME)
	-- =========================================================================
	-- Three sturdy front timber columns (left -19, center-right +10, far-right +21) with rope wraps!
	for _, px in ipairs({ -19, 10, 20 }) do
		g:fillBox(px, 3, 5, px + 1, 16, 6, "woodWarm", false)
		g:fillBox(px, 3, 5, px + 1, 4, 6, "rope", false)
		g:fillBox(px, 14, 5, px + 1, 15, 6, "rope", false)
	end
	-- Rear vertical timber posts (iy = 3..21)
	for _, px in ipairs({ -19, 10, 20 }) do
		g:fillBox(px, 3, -8, px + 1, 21, -7, "woodMid", false)
		g:fillBox(px, 3, -8, px + 1, 4, -7, "rope", false)
	end
	-- Horizontal front fascia & rear ridge header beams + extended left/right lantern brackets
	g:fillBox(-25, 16, 5, 25, 16, 6, "woodDark", false)
	g:fillBox(-20, 21, -8, 21, 21, -7, "woodDark", false)
	-- Side roof support beams tucked cleanly underneath the tilted canopy (zero poke-through!)
	for _, rx in ipairs({ -19, 10, 20 }) do
		g:fillBox(rx, 18, -8, rx, 19, -2, "woodDark", false)
		g:fillBox(rx, 16, -1, rx, 17, 4, "woodDark", false)
	end

	-- =========================================================================
	-- 5. UPGRADED HANGING LANTERNS SUITE (4 WARM WROUGHT-IRON LANTERNS!)
	-- =========================================================================
	drawHangingLantern(g, -24, 5, 16, 12) -- Far-left overhanging eave lantern
	drawHangingLantern(g, -12, 7, 16, 13) -- Inner left-front lantern (high & clear over ice counter!)
	drawHangingLantern(g, 15, 7, 16, 13)  -- Inner right-wing lantern
	drawHangingLantern(g, 24, 5, 16, 12)  -- Far-right overhanging eave lantern

	-- =========================================================================
	-- 6. DRAPED FISHING NETS + GLOWING CORK FLOATS (RIGHT WING)
	-- =========================================================================
	g:fillBox(11, 15, 8, 22, 15, 8, "netRope", false)
	g:fillBox(12, 14, 8, 21, 14, 8, "netDark", false)
	g:fillBox(14, 13, 8, 19, 13, 8, "netRope", false)
	g:clear(14, 15, 8)
	g:clear(18, 15, 8)
	g:clear(16, 14, 8)
	-- Warm orange-tan cork floats knotted along the sweeping right-wing net
	for _, fl in ipairs({ { 12, 14, 9 }, { 16, 13, 9 }, { 20, 14, 9 } }) do
		g:set(fl[1], fl[2], fl[3], "cork")
	end

	-- =========================================================================
	-- 7. CAST-IRON NAUTICAL ANCHOR + BARREL, CRATES & PAILS (STORAGE DECOR)
	-- =========================================================================
	-- Sculpted Cast-Iron Ship's Anchor leaning proudly at front-right corner (ix = +12..+16, iz = +8)!
	g:fillBox(14, 3, 8, 14, 9, 8, "ironDark", false) -- Central anchor shank
	g:fillBox(12, 8, 8, 16, 8, 8, "ironLight", false) -- Upper horizontal crossbar stock
	g:fillBox(13, 10, 8, 15, 10, 8, "ironLight", false) -- Top anchor ring
	g:fillBox(12, 3, 8, 16, 3, 8, "ironDark", false) -- Lower curved anchor crown
	g:fillBox(12, 4, 8, 12, 5, 8, "ironLight", false) -- Left fluke tip
	g:fillBox(16, 4, 8, 16, 5, 8, "ironLight", false) -- Right fluke tip

	-- Wooden fish pail beside the anchor
	g:fillBox(17, 3, 7, 18, 4, 8, "woodMid", false)
	g:fillBox(17, 4, 7, 18, 4, 8, "ironDark", false)

	-- Large iron-hooped Oak Barrel in the right wing + Stacked Wooden Crates!
	drawBarrel(g, 17, -4, 3, 6, 1)
	-- Braced Wooden Shipping Crate beside barrel (right wing)
	g:fillBox(16, 3, 0, 19, 6, 3, "woodWarm", false)
	g:fillBox(16, 3, 0, 19, 3, 3, "woodDark", false)
	g:fillBox(16, 6, 0, 19, 6, 3, "woodDark", false)
	-- Small Blue Metal Harbor Pail perched neatly behind the right counter wing
	g:fillBox(13, 3, -3, 14, 5, -2, "crateBlue", false)
	g:fillBox(13, 5, -3, 14, 5, -2, "crateBlueDark", false)
	-- Extra compact wooden storage crate tucked on the far-left deck
	g:fillBox(-22, 3, 1, -20, 4, 3, "woodMid", false)
	g:fillBox(-22, 5, 1, -20, 5, 3, "woodDark", false)

	-- Compile main MagicaVoxel architecture + Left Lantern Night-Tide PointLight!
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = theme.lightColor,
		lightOffset = Vector3.new(-9.6, 5.0, 2.0), -- Far-left hanging lantern
		lightRange = 28,
		lightDayBrightness = 0.26,
		lightNightBrightness = 1.85,
		tagAsRemodel = false,
	})

	-- Secondary Night-Tide warm PointLight on the Right-Wing hanging lantern for balanced golden glow!
	local rightLightHost = makeSmoothPart({
		name = "RightLanternLightHost",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(9.6, 3.25, 2.0),
		color = theme.lightColor,
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	local rightLight = Instance.new("PointLight")
	rightLight.Color = theme.lightColor
	rightLight.Range = 26
	rightLight.Brightness = 0.26
	rightLight:SetAttribute("DayBrightness", 0.26)
	rightLight:SetAttribute("NightBrightness", 1.85)
	rightLight.Parent = rightLightHost
	CollectionService:AddTag(rightLight, "NightLanternLight")

	-- =========================================================================
	-- 8. UPGRADED MULTI-WING BLUE & WHITE STRIPED SLOPED CANOPY AWNING
	-- =========================================================================
	local canopyModel = Instance.new("Model")
	canopyModel.Name = "UpgradedStripedCanopy"
	canopyModel.Parent = model

	-- Main Front Sloped Canopy (Left + Center spanning X: -9.8..+4.2, 11 bold stripes!)
	buildSlopedCanopyWing(
		canopyModel,
		"MainCanopy",
		CFrame.new(-2.8, 6.14, -0.1),
		14.2,
		7.6,
		11,
		18,
		theme
	)
	-- Extended Right Wing Sloped Canopy (wrapping over right storage wing X: +4.1..+10.1, slightly stepped!)
	buildSlopedCanopyWing(
		canopyModel,
		"RightWingCanopy",
		CFrame.new(7.1, 6.32, -0.1),
		6.2,
		7.8,
		5,
		18,
		theme
	)
	-- Upper Raised Dormer / Ridge Crest Canopy peeking behind the Ship's Wheel & Fish Sign!
	buildSlopedCanopyWing(
		canopyModel,
		"UpperCrestCanopy",
		CFrame.new(-3.2, 7.82, -1.65),
		6.0,
		3.6,
		5,
		22,
		theme
	)

	-- =========================================================================
	-- 9. SHIP'S CLOCK / COMPASS MEDALLION, PENNANT BANNERS, ROOF WHEEL & CHALKBOARD
	-- =========================================================================
	-- Hanging brass-rimmed Ship's Compass / Clock Dial under right awning wing (faithful to reference!)
	local dialRim = makeSmoothPart({
		name = "CompassRim",
		size = Vector3.new(0.18, 1.05, 1.05),
		cf = CFrame.new(7.2, 3.55, 2.0) * CFrame.Angles(0, math.rad(90), 0),
		color = Color3.fromRGB(192, 152, 62),
		material = Enum.Material.Metal,
		parent = model,
	})
	dialRim.Shape = Enum.PartType.Cylinder
	local dialFace = makeSmoothPart({
		name = "CompassFace",
		size = Vector3.new(0.22, 0.82, 0.82),
		cf = CFrame.new(7.2, 3.55, 2.0) * CFrame.Angles(0, math.rad(90), 0),
		color = Color3.fromRGB(242, 238, 226),
		parent = model,
	})
	dialFace.Shape = Enum.PartType.Cylinder

	-- 4 Decorative Blue Fish Pennant Banners across front eaves
	buildFishPennantBanners(model, theme)

	-- Grand Wooden Ship's Wheel (Helm) + Upgraded Oval Wooden Fish Sign atop the roof!
	buildRoofWheelAndSign(model, theme)

	-- Freestanding A-Frame Wooden Chalkboard Menu positioned cleanly beside counter & anchor
	buildChalkboardMenu(model, theme, CFrame.new(3.45, -0.75, 3.05) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: draws a compact slim 2x2 rope-capped pier walkway bollard (greedy-merges cleanly!)
local function drawPierBollard(g: MagicaVoxelKit.VoxelCanvas, cx: number, cz: number, yMin: number, yTop: number)
	g:fillBox(cx, yMin, cz, cx + 1, yTop - 1, cz + 1, "woodWarm", false)
	g:fillBox(cx, yTop - 2, cz, cx + 1, yTop - 2, cz + 1, "rope", false)
	g:fillBox(cx, yTop, cz, cx + 1, yTop, cz + 1, "woodLight", false)
end

-- Helper: builds the Giant 8-Spoke Ship's Wheel framing the Carved Blue Fish Crest + Perched Seagull (Lv.3!)
local function buildRoofWheelCrestAndSeagull(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.25)
	local pal: MagicaVoxelKit.VoxelPalette = {
		wheelWood = { color = Color3.fromRGB(178, 110, 52) },
		wheelDark = { color = Color3.fromRGB(112, 62, 28) },
		wheelSpoke = { color = Color3.fromRGB(208, 144, 78) },
		woodPlaque = { color = Color3.fromRGB(218, 168, 108) },
		brass = { color = Color3.fromRGB(236, 188, 62), material = Enum.Material.Metal },
		fishMain = { color = theme.fishMain },
		fishLight = { color = theme.fishLight },
		fishBelly = { color = theme.fishBelly },
		eyeWhite = { color = Color3.fromRGB(246, 248, 252) },
		eyeDark = { color = Color3.fromRGB(18, 24, 34) },
		gullWhite = { color = Color3.fromRGB(246, 248, 252) },
		gullGrey = { color = Color3.fromRGB(142, 154, 170) },
		gullTip = { color = Color3.fromRGB(36, 42, 54) },
		gullBeak = { color = Color3.fromRGB(242, 182, 48) },
		leaf = { color = Color3.fromRGB(92, 156, 54) },
	}

	-- 1. Giant 8-Spoke Circular Wooden Ship's Wheel framing the Blue Fish Emblem inside!
	local wx, wy = 0, 9
	for dx = -8, 8 do
		for dy = -8, 8 do
			local d = math.sqrt(dx * dx + dy * dy)
			if d <= 8.2 then
				if d >= 5.6 then
					-- Thick sculpted circular wheel rim with brass accent studs
					local isOuter = d >= 7.2
					g:set(wx + dx, wy + dy, 0, if isOuter then "wheelDark" else "wheelWood")
					g:set(wx + dx, wy + dy, -1, "wheelDark")
					if not isOuter then
						g:set(wx + dx, wy + dy, 1, "wheelWood")
					end
				else
					-- Recessed warm wood medallion plaque inside the wheel ring!
					g:set(wx + dx, wy + dy, -1, "wheelDark")
					g:set(wx + dx, wy + dy, 0, "woodPlaque")
				end
			end
		end
	end

	-- 8 radiating turned wooden helm handles extending outward from the wheel rim!
	local dirs = {
		{ 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
		{ 0.707, 0.707 }, { -0.707, 0.707 }, { 0.707, -0.707 }, { -0.707, -0.707 },
	}
	for _, dir in ipairs(dirs) do
		local x1 = math.floor(wx + dir[1] * 7.8 + 0.5)
		local y1 = math.floor(wy + dir[2] * 7.8 + 0.5)
		local x2 = math.floor(wx + dir[1] * 10.6 + 0.5)
		local y2 = math.floor(wy + dir[2] * 10.6 + 0.5)
		g:drawLine(x1, y1, 0, x2, y2, 0, "wheelSpoke", false)
		g:set(x2, y2, 0, "wheelWood")
	end

	-- Carved Blue-and-Silver Fish Emblem framed proudly INSIDE the giant Ship's Wheel (z = +1)!
	g:fillBox(-4, wy + 1, 1, 3, wy + 2, 1, "fishMain", false)
	g:fillBox(-5, wy, 1, 4, wy, 1, "fishLight", false)
	g:fillBox(-4, wy - 2, 1, 3, wy - 1, 1, "fishBelly", false)
	g:fillBox(-2, wy + 3, 1, 1, wy + 3, 1, "fishMain", false)
	g:fillBox(4, wy - 1, 1, 4, wy + 1, 1, "fishMain", false)
	g:fillBox(5, wy - 2, 1, 5, wy + 2, 1, "fishMain", false)
	g:set(-3, wy + 1, 1, "eyeWhite")
	g:set(-4, wy + 1, 1, "eyeDark")

	-- Coastal greenery accent tucked behind top of gallery beside the flag mast
	g:fillBox(8, 8, -3, 12, 10, -2, "leaf", false)

	-- 2. Cute Sculpted White Harbor Seagull perched on the upper-right roof rail (x = +21, y = +6, z = -2)!
	local gx, gy, gz = 20, 6, -2
	g:fillBox(gx - 2, gy + 1, gz - 1, gx + 2, gy + 2, gz + 1, "gullWhite", false) -- Plump white body
	g:fillBox(gx - 1, gy + 2, gz - 1, gx + 2, gy + 2, gz + 1, "gullGrey", false)  -- Folded grey mantle wings
	g:fillBox(gx + 3, gy + 2, gz, gx + 4, gy + 2, gz, "gullTip", false)           -- Dark wingtip & tail
	g:fillBox(gx - 3, gy + 3, gz - 1, gx - 1, gy + 4, gz + 1, "gullWhite", false) -- Head & neck
	g:set(gx - 4, gy + 3, gz, "gullBeak")                                         -- Yellow beak facing left
	g:set(gx - 3, gy + 4, gz + 1, "eyeDark")                                      -- Crisp eye
	g:set(gx - 1, gy, gz, "gullBeak")                                             -- Little orange-yellow feet
	g:set(gx + 1, gy, gz, "gullBeak")

	MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofWheelCrest",
		originCF = CFrame.new(-1.8, 6.42, -0.35) * CFrame.Angles(math.rad(6), 0, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
end

-- Helper: builds the tall Rooftop Wooden Mast & Double-Sided Blue Fish Sail Flag (Lv.3!)
local function buildSailFlagMast(parent: Model, theme: TierTheme)
	local mastModel = Instance.new("Model")
	mastModel.Name = "SailFlagMast"
	mastModel.Parent = parent

	-- Sturdy vertical wooden mast rising proudly above the upper gallery
	makeSmoothPart({
		name = "MastPole",
		size = Vector3.new(0.42, 4.4, 0.42),
		cf = CFrame.new(0.95, 9.75, -1.65),
		color = theme.woodDark,
		parent = mastModel,
	})
	-- Carved brass & oak finial ball atop mast
	local finial = makeSmoothPart({
		name = "MastFinial",
		size = Vector3.new(0.68, 0.68, 0.68),
		cf = CFrame.new(0.95, 12.05, -1.65),
		color = Color3.fromRGB(236, 188, 62),
		material = Enum.Material.Metal,
		parent = mastModel,
	})
	finial.Shape = Enum.PartType.Ball

	-- Waving Royal Blue Sail Flag flying cleanly to the right (+X)
	local flag = makeSmoothPart({
		name = "SailFlagCloth",
		size = Vector3.new(3.45, 1.95, 0.12),
		cf = CFrame.new(2.75, 10.65, -1.65) * CFrame.Angles(0, math.rad(-8), 0),
		color = theme.awningA,
		parent = mastModel,
	})

	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "SailFlagGui_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 65
		sg.LightInfluence = 0.2
		sg.Parent = flag

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningA
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 5
		stroke.Color = Color3.fromRGB(236, 244, 255)
		stroke.Transparency = 0.22
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.80, 0, 0.76, 0)
		lbl.Position = UDim2.new(0.10, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextScaled = true
		lbl.Parent = bg
	end
end

-- Helper: adds a single Night-Tide reactive PointLight anchor at a given local position
local function addNightLanternLight(
	parent: Instance,
	name: string,
	localPos: Vector3,
	lightColor: Color3,
	range: number,
	nightBright: number,
	dayBright: number?,
	shadows: boolean?
)
	local dayB = dayBright or 0.14
	local host = makeSmoothPart({
		name = name,
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(localPos),
		color = lightColor,
		transparency = 1,
		castShadow = false,
		parent = parent,
	})
	local pl = Instance.new("PointLight")
	pl.Color = lightColor
	pl.Range = range
	pl.Brightness = dayB
	pl.Shadows = false -- prevents cage-bar shadow stripes under Future per-pixel lighting!
	pl:SetAttribute("DayBrightness", dayB)
	pl:SetAttribute("NightBrightness", nightBright)
	pl.Parent = host
	CollectionService:AddTag(pl, "NightLanternLight")
end

-- Level 3: Commodore's Pier Market (Full bespoke MagicaVoxel remodel matching uploaded Lv.3 blueprint!)
local function buildCommodoresPierStall(): Model
	local theme = LEVEL_THEMES[3]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv3"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Main Architecture Grid: V = 0.40 studs, grounded at originY = -1.75
	local g = MagicaVoxelKit.createGrid(0.40)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		rope = { color = Color3.fromRGB(226, 198, 146) },
		ropeShade = { color = Color3.fromRGB(178, 148, 100) },
		netRope = { color = Color3.fromRGB(220, 190, 134) },
		netDark = { color = Color3.fromRGB(170, 140, 94) },
		cork = { color = Color3.fromRGB(234, 164, 86) },
		iceBright = { color = Color3.fromRGB(232, 246, 255) },
		iceMid = { color = Color3.fromRGB(178, 224, 250) },
		iceDeep = { color = Color3.fromRGB(128, 190, 234) },
		ironDark = { color = Color3.fromRGB(44, 50, 64), material = Enum.Material.Metal },
		ironLight = { color = Color3.fromRGB(138, 150, 166), material = Enum.Material.Metal },
		buoyRed = { color = Color3.fromRGB(222, 68, 56) },
		buoyWhite = { color = Color3.fromRGB(244, 240, 232) },
		starfish = { color = Color3.fromRGB(238, 106, 56) },
		leaf = { color = Color3.fromRGB(92, 158, 54) },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- =========================================================================
	-- 1. DOCK EXPANSION — WIDE STEPPED PIER WALKWAY & ROPE-STRUNG BOLLARDS
	-- =========================================================================
	-- Grounded timber sleeper beams (iy = 0..1) + expanded front pier walkway (iz = +10..+11)
	g:fillBox(-25, 0, -9, 25, 1, -8, "woodDark", false)
	g:fillBox(-25, 0, 9, 25, 1, 10, "woodDark", false)
	g:fillBox(-25, 0, -8, -24, 1, 9, "woodSeam", false)
	g:fillBox(24, 0, -8, 25, 1, 9, "woodSeam", false)
	g:fillBox(-23, 0, 11, 23, 1, 11, "woodMid", false) -- Front stepped pier fascia!

	-- Wide planked pier deck surface (iy = 2, X: -25..+25 -> 20.4 studs, Z: -9..+10 -> 8.0 studs)
	g:fillBox(-25, 2, -9, 25, 2, 10, "woodWarm", false)
	for iz = -8, 9 do
		if iz % 4 == 0 then
			g:fillBox(-24, 2, iz, 24, 2, iz, "woodSeam", false)
		elseif iz % 4 == 2 or iz % 4 == -2 then
			g:fillBox(-24, 2, iz, 24, 2, iz, "woodLight", false)
		end
	end
	g:fillBox(-25, 2, -9, 25, 2, -9, "woodDark", false)
	g:fillBox(-25, 2, 10, 25, 2, 10, "woodDark", false)
	g:fillBox(-25, 2, -8, -25, 2, 9, "woodDark", false)
	g:fillBox(25, 2, -8, 25, 2, 9, "woodDark", false)

	-- Perimeter Rope-Linked Pier Walkway Bollards along front & side edges!
	for _, bx in ipairs({ -25, -15, -5, 5, 24 }) do
		drawPierBollard(g, bx, 9, 0, 6)
	end
	drawPierBollard(g, -25, -9, 0, 6)
	drawPierBollard(g, 24, -9, 0, 6)
	drawPierBollard(g, 24, 2, 0, 6)

	-- Sagging Tan Pier Guard Ropes linking the walkway bollards!
	g:fillBox(-23, 4, 10, -16, 4, 10, "rope", false)
	g:fillBox(-13, 4, 10, -6, 4, 10, "rope", false)
	g:fillBox(-3, 4, 10, 4, 4, 10, "rope", false)
	g:fillBox(25, 4, 4, 25, 4, 8, "rope", false)

	-- Rubber Dock Fender Tire mounted on the far-left pier beam edge (faithful to Lv.3 blueprint!)
	g:fillBox(-26, 0, 5, -26, 2, 7, "ironDark", false)
	g:clear(-26, 1, 6)

	-- =========================================================================
	-- 2. LARGE UPGRADED FISH DISPLAY COUNTER + CRUSHED ICE BED (DisplaySlot_1..12)
	-- =========================================================================
	-- Centered on DisplaySlot_1..12 (ix: -15..+12, iz: -5..+5, top ice at iy = 8 -> local Y = +1.65)
	g:fillBox(-15, 3, -5, 12, 7, 5, "woodWarm", false)
	for _, sy in ipairs({ 4, 6 }) do
		g:fillBox(-15, sy, 5, 12, sy, 5, "woodSeam", false)
	end
	g:fillBox(-15, 8, 5, 12, 8, 5, "woodLight", false)
	g:fillBox(-15, 8, -5, -15, 8, 5, "woodLight", false)
	g:fillBox(12, 8, -5, 12, 8, 5, "woodLight", false)
	g:fillBox(-15, 8, -5, 12, 9, -5, "woodLight", false)
	g:fillBox(-15, 9, -5, -15, 9, -1, "woodLight", false)
	g:fillBox(12, 9, -5, 12, 9, -1, "woodLight", false)
	for _, bx in ipairs({ -15, -6, 3, 12 }) do
		g:fillBox(bx, 3, 5, bx, 8, 5, "woodDark", false)
	end
	g:fillBox(-15, 3, -5, -15, 9, -5, "woodDark", false)
	g:fillBox(12, 3, -5, 12, 9, -5, "woodDark", false)

	-- Sparkling Crushed Ice Bed at iy = 8 (top Y = +1.65)
	g:fillBox(-14, 8, -4, 11, 8, 4, "iceBright", false)
	for _, patch in ipairs({
		{ -13, -3, -7, 0, "iceMid" },
		{ -3, 1, 3, 4, "iceMid" },
		{ 5, -4, 10, 0, "iceMid" },
		{ -9, 2, -4, 4, "iceDeep" },
	}) do
		g:fillBox(patch[1], 8, patch[2], patch[3], 8, patch[4], patch[5], false)
	end

	-- Small woven fish basket & coastal potted fern beside counter walkway
	g:fillBox(1, 3, 6, 3, 4, 7, "woodMid", false)
	g:fillBox(1, 5, 6, 3, 5, 7, "rope", false)
	g:fillBox(-19, 3, 5, -17, 3, 7, "woodDark", false)
	g:fillBox(-19, 4, 5, -17, 5, 7, "leaf", false)

	-- =========================================================================
	-- 3. TALLER TWO-STORY TIMBER SUPERSTRUCTURE & UPPER GALLERY BALUSTRADE
	-- =========================================================================
	-- 3 Heavy rope-wrapped front timber columns (left -18, center-right +8, far-right +20)
	for _, px in ipairs({ -18, 8, 20 }) do
		local colTop = if px >= 8 then 20 else 16
		g:fillBox(px, 3, 5, px + 1, colTop, 6, "woodWarm", false)
		g:fillBox(px, 3, 5, px + 1, 4, 6, "rope", false)
		g:fillBox(px, colTop - 2, 5, px + 1, colTop - 1, 6, "rope", false)
	end
	-- Rear taller vertical timber columns (iy = 3..23)
	for _, px in ipairs({ -18, 8, 20 }) do
		g:fillBox(px, 3, -8, px + 1, 23, -7, "woodMid", false)
		g:fillBox(px, 3, -8, px + 1, 4, -7, "rope", false)
	end
	-- Horizontal main fascia beams & overhanging left/right lantern arms
	g:fillBox(-26, 16, 5, 9, 16, 6, "woodDark", false)   -- Left + main lower header beam
	g:fillBox(8, 20, 5, 25, 20, 6, "woodDark", false)    -- High upper-right canopy header beam!
	g:fillBox(9, 15, 5, 22, 15, 6, "woodMid", false)     -- Mid lower-right secondary canopy beam!
	g:fillBox(-19, 23, -8, 21, 23, -7, "woodDark", false)

	-- Tall Upper Roof Gallery Frame & Balustrade behind the Ship's Wheel & Seagull (iy = 20..24, iz = -3..-2)
	g:fillBox(-15, 22, -3, 12, 22, -2, "woodWarm", false)
	g:fillBox(-15, 24, -3, 12, 24, -2, "woodLight", false)
	for _, gx in ipairs({ -15, -7, 7, 11 }) do
		g:fillBox(gx, 19, -3, gx + 1, 25, -2, "woodDark", false)
	end
	-- Lush trailing green coastal vine clinging down the left timber column (faithful to blueprint!)
	g:fillBox(-19, 11, 5, -19, 15, 6, "leaf", false)
	g:set(-19, 10, 6, "leaf")

	-- =========================================================================
	-- 4. BRIGHTER 5-LANTERN SUITE (5 HANGING WROUGHT-IRON LANTERNS!)
	-- =========================================================================
	drawHangingLantern(g, -25, 5, 16, 12) -- 1. Far-left overhanging eave lantern
	drawHangingLantern(g, -16, 7, 16, 12) -- 2. Left-inner post lantern
	drawHangingLantern(g, 4, 7, 16, 12)   -- 3. Center-front counter lantern
	drawHangingLantern(g, 11, 7, 15, 11)  -- 4. Mid-right column lantern
	drawHangingLantern(g, 24, 6, 20, 14)  -- 5. Far-right high upper-eave lantern

	-- =========================================================================
	-- 5. DOUBLE-LAYER DRAPED FISHING NETS + LIFEBUOY RING
	-- =========================================================================
	-- Upper Layer 1 Sweeping Fishing Net hanging under the high right canopy (iy = 17..19, iz = +7)
	g:fillBox(10, 19, 7, 23, 19, 7, "netRope", false)
	g:fillBox(12, 18, 7, 21, 18, 7, "netDark", false)
	g:fillBox(14, 17, 7, 19, 17, 7, "netRope", false)
	g:clear(13, 19, 7)
	g:clear(19, 19, 7)
	g:clear(16, 18, 7)
	for _, fl in ipairs({ { 11, 18, 8 }, { 16, 17, 8 }, { 21, 18, 8 } }) do
		g:set(fl[1], fl[2], fl[3], "cork")
	end

	-- Lower Layer 2 Tucked Fishing Net beneath the secondary right canopy (iy = 12..14, iz = +7)
	g:fillBox(13, 14, 7, 21, 14, 7, "netRope", false)
	g:fillBox(15, 13, 7, 19, 13, 7, "netDark", false)
	g:set(17, 12, 8, "cork")

	-- Classic Red-and-White Lifebuoy Ring hanging cleanly under the lower-right canopy!
	local bX, bY, bZ = 16, 11, 3
	g:fillBox(bX - 1, bY + 2, bZ, bX + 1, bY + 2, bZ, "buoyWhite", false)
	g:fillBox(bX - 1, bY - 2, bZ, bX + 1, bY - 2, bZ, "buoyWhite", false)
	g:fillBox(bX - 2, bY - 1, bZ, bX - 2, bY + 1, bZ, "buoyRed", false)
	g:fillBox(bX + 2, bY - 1, bZ, bX + 2, bY + 1, bZ, "buoyRed", false)
	g:set(bX, bY + 2, bZ, "buoyRed")
	g:set(bX, bY - 2, bZ, "buoyRed")

	-- =========================================================================
	-- 6. EXTENDED STORAGE (3 OAK BARRELS, BRACED CRATE) + ANCHOR + STARFISH
	-- =========================================================================
	drawBarrel(g, -21, 1, 3, 5, 1)  -- Far-left pier oak barrel
	drawBarrel(g, 14, -1, 3, 6, 1)  -- Right extended storage barrel #1
	drawBarrel(g, 18, -2, 3, 6, 1)  -- Right extended storage barrel #2
	-- Braced wooden shipping crate on the far-right deck wing
	g:fillBox(20, 3, 1, 23, 6, 4, "woodWarm", false)
	g:fillBox(20, 3, 1, 23, 3, 4, "woodDark", false)
	g:fillBox(20, 6, 1, 23, 6, 4, "woodDark", false)
	g:fillBox(22, 7, 1, 23, 8, 2, "leaf", false) -- Coastal greenery accent behind right post

	-- Prominent Cast-Iron Ship's Anchor at front-right pier corner (ix = +14..+18, iz = +9)
	g:fillBox(16, 3, 9, 16, 10, 9, "ironDark", false)
	g:fillBox(14, 8, 9, 18, 8, 9, "ironLight", false)
	g:fillBox(15, 11, 9, 17, 11, 9, "ironLight", false)
	g:fillBox(14, 3, 9, 18, 3, 9, "ironDark", false)
	g:fillBox(14, 4, 9, 14, 5, 9, "ironLight", false)
	g:fillBox(18, 4, 9, 18, 5, 9, "ironLight", false)
	-- Bright orange-red coastal Starfish & Fern tuft beside the anchor (exact Lv.3 blueprint touch!)
	g:fillBox(10, 3, 8, 12, 4, 9, "leaf", false)
	g:set(10, 4, 9, "starfish")
	g:set(11, 3, 10, "starfish")

	-- Compile main MagicaVoxel architecture + Left Lantern Night-Tide PointLight (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = theme.lightColor,
		lightOffset = Vector3.new(-9.8, 5.2, 2.0), -- Far-left lantern
		lightRange = 28,
		lightDayBrightness = 0.24,
		lightNightBrightness = 1.70,
		tagAsRemodel = false,
	})

	-- Two additional Night-Tide warm PointLights (#2 center-front, #3 far-right) for balanced 3-zone glow!
	addNightLanternLight(model, "CenterLanternLightHost", Vector3.new(1.6, 3.6, 2.8), theme.lightColor, 26, 1.70, 0.24)
	addNightLanternLight(model, "RightLanternLightHost", Vector3.new(9.6, 4.2, 2.4), theme.lightColor, 28, 1.70, 0.24)

	-- =========================================================================
	-- 7. DOUBLE-LAYER BLUE & WHITE STRIPED CANOPY (4 CLEAN SLOPED PLANES!)
	-- =========================================================================
	local canopyModel = Instance.new("Model")
	canopyModel.Name = "DoubleLayerCanopy"
	canopyModel.Parent = model

	-- 1. Lower Front Main Canopy over the fish display counter (7 bold stripes)
	buildSlopedCanopyWing(
		canopyModel,
		"MainFrontCanopy",
		CFrame.new(-2.0, 5.75, 0.45),
		10.8,
		6.2,
		7,
		18,
		theme
	)
	-- 2. Upper Right High Canopy — LAYER 1 soaring above the right gallery (7 bold stripes!)
	buildSlopedCanopyWing(
		canopyModel,
		"UpperRightCanopy",
		CFrame.new(6.3, 7.65, -0.35),
		7.6,
		6.6,
		7,
		18,
		theme
	)
	-- 3. Lower Right Secondary Canopy — LAYER 2 tucked cleanly underneath Layer 1 (5 crisp stripes!)
	buildSlopedCanopyWing(
		canopyModel,
		"LowerRightCanopy",
		CFrame.new(6.6, 5.15, 1.40),
		5.6,
		3.8,
		5,
		18,
		theme
	)
	-- 4. Left Upper Wing Canopy sheltering the far-left pier barrel & lantern (5 stripes)
	buildSlopedCanopyWing(
		canopyModel,
		"LeftWingCanopy",
		CFrame.new(-8.6, 6.75, -0.30),
		3.8,
		6.0,
		5,
		18,
		theme
	)

	-- =========================================================================
	-- 8. DECORATIVE BLUE FISH PENNANT BANNERS (3 FRONT + 1 LEFT WING!)
	-- =========================================================================
	local bannerModel = Instance.new("Model")
	bannerModel.Name = "DecorativeBanners"
	bannerModel.Parent = model

	local bannerSpecs = {
		{ x = -5.1, y = 3.92, z = 3.35, w = 1.18, h = 1.42 },
		{ x = -2.0, y = 3.92, z = 3.35, w = 1.18, h = 1.42 },
		{ x = 1.1,  y = 3.92, z = 3.35, w = 1.18, h = 1.42 },
		{ x = -8.4, y = 4.95, z = 2.48, w = 1.05, h = 1.25 }, -- Left upper-wing banner!
	}
	for i, sp in ipairs(bannerSpecs) do
		local flag = makeSmoothPart({
			name = "PennantBanner_" .. tostring(i),
			size = Vector3.new(sp.w, sp.h, 0.08),
			cf = CFrame.new(sp.x, sp.y, sp.z),
			color = theme.awningA,
			parent = bannerModel,
		})
		makeSmoothPart({
			name = "BannerRod_" .. tostring(i),
			size = Vector3.new(sp.w + 0.16, 0.12, 0.12),
			cf = CFrame.new(sp.x, sp.y + sp.h * 0.5 + 0.04, sp.z),
			color = theme.woodDark,
			parent = bannerModel,
		})
		local sg = Instance.new("SurfaceGui")
		sg.Name = "BannerFishGui"
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 70
		sg.LightInfluence = 0.2
		sg.Parent = flag

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningA
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Color = Color3.fromRGB(238, 244, 255)
		stroke.Transparency = 0.25
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.84, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.08, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 9. GIANT SHIP WHEEL CREST + PERCHED SEAGULL + SAIL FLAG MAST + CHALKBOARD
	-- =========================================================================
	buildRoofWheelCrestAndSeagull(model, theme)
	buildSailFlagMast(model, theme)
	buildChalkboardMenu(model, theme, CFrame.new(2.95, -0.75, 3.25) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds the Glowing Watchtower Observation Cabin + Tall Crow's Nest Mast & Sail Flag (Lv.4!)
local function buildWatchtowerAndCrowsNest(parent: Model, theme: TierTheme)
	local towerModel = Instance.new("Model")
	towerModel.Name = "WatchtowerAndMast"
	towerModel.Parent = parent

	local C_GOLD = Color3.fromRGB(238, 190, 62)

	-- 1. Glowing Left-Roof Watchtower Lantern Cabin (X = -5.6, Y = 7.4..10.5, Z = -1.65)
	local tx, tz = -5.6, -1.65
	-- Timber cabin base plinth
	makeSmoothPart({
		name = "WatchtowerBase",
		size = Vector3.new(3.2, 0.55, 3.0),
		cf = CFrame.new(tx, 7.65, tz),
		color = theme.woodDark,
		parent = towerModel,
	})
	-- Warm glowing golden Neon observation cabin windows (NightLantern tagged!)
	local glowCore = makeSmoothPart({
		name = "WatchtowerGlassCore",
		size = Vector3.new(2.55, 1.65, 2.35),
		cf = CFrame.new(tx, 8.70, tz),
		color = theme.lanternColor,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = towerModel,
	})
	CollectionService:AddTag(glowCore, "NightLantern")
	glowCore:SetAttribute("DayColor", theme.lanternColor)

	-- 4 dark timber corner posts + front/back window mullions framing the glowing glass!
	for _, ox in ipairs({ -1.32, 1.32 }) do
		for _, oz in ipairs({ -1.22, 1.22 }) do
			makeSmoothPart({
				name = "WatchtowerCornerPost",
				size = Vector3.new(0.32, 1.80, 0.32),
				cf = CFrame.new(tx + ox, 8.70, tz + oz),
				color = theme.woodDark,
				parent = towerModel,
			})
		end
	end
	makeSmoothPart({
		name = "WatchtowerMullionV",
		size = Vector3.new(0.18, 1.68, 2.52),
		cf = CFrame.new(tx, 8.70, tz),
		color = theme.woodDark,
		parent = towerModel,
	})
	makeSmoothPart({
		name = "WatchtowerMullionH",
		size = Vector3.new(2.74, 0.16, 2.52),
		cf = CFrame.new(tx, 8.72, tz),
		color = theme.woodDark,
		parent = towerModel,
	})
	-- Stepped Royal Blue & Cream Watchtower Turret Roof Cap
	makeSmoothPart({
		name = "WatchtowerEave",
		size = Vector3.new(3.55, 0.28, 3.35),
		cf = CFrame.new(tx, 9.66, tz),
		color = theme.awningA,
		parent = towerModel,
	})
	makeSmoothPart({
		name = "WatchtowerRoofMid",
		size = Vector3.new(2.65, 0.36, 2.45),
		cf = CFrame.new(tx, 9.96, tz),
		color = theme.awningB,
		parent = towerModel,
	})
	local turretCap = makeSmoothPart({
		name = "WatchtowerRoofCap",
		size = Vector3.new(1.55, 0.34, 1.45),
		cf = CFrame.new(tx, 10.28, tz),
		color = theme.awningA,
		parent = towerModel,
	})
	-- Subtle warm golden celebratory embers rising softly from the Watchtower peak!
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "WatchtowerEmbers"
	sp.Color = ColorSequence.new(Color3.fromRGB(255, 224, 112), Color3.fromRGB(255, 255, 255))
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	sp.Lifetime = NumberRange.new(1.0, 1.8)
	sp.Rate = 5
	sp.Speed = NumberRange.new(0.8, 2.0)
	sp.SpreadAngle = Vector2.new(35, 35)
	sp.LightEmission = 0.85
	sp.Parent = turretCap

	-- Upper-left Observation Deck Balustrade beside the Watchtower
	makeSmoothPart({
		name = "ObsRailTopL",
		size = Vector3.new(3.2, 0.22, 0.22),
		cf = CFrame.new(-8.4, 8.25, -0.55),
		color = theme.woodLight,
		parent = towerModel,
	})
	for _, rx in ipairs({ -9.6, -8.4, -7.2 }) do
		makeSmoothPart({
			name = "ObsPostL",
			size = Vector3.new(0.24, 1.0, 0.24),
			cf = CFrame.new(rx, 7.75, -0.55),
			color = theme.woodDark,
			parent = towerModel,
		})
	end

	-- 2. Tall Rooftop Mast with Wooden Crow's Nest Lookout Basket & Split-Tail Sail Flag!
	local mx, mz = 1.25, -1.75
	makeSmoothPart({
		name = "MastPole",
		size = Vector3.new(0.44, 5.2, 0.44),
		cf = CFrame.new(mx, 10.25, mz),
		color = theme.woodDark,
		parent = towerModel,
	})
	-- Wooden Crow's Nest Lookout Basket encircling the mast at Y = 8.9..10.1!
	makeSmoothPart({
		name = "CrowsNestFloor",
		size = Vector3.new(2.45, 0.30, 2.30),
		cf = CFrame.new(mx, 8.95, mz),
		color = theme.woodDark,
		parent = towerModel,
	})
	makeSmoothPart({
		name = "CrowsNestRailF",
		size = Vector3.new(2.45, 0.24, 0.22),
		cf = CFrame.new(mx, 9.95, mz + 1.05),
		color = theme.woodLight,
		parent = towerModel,
	})
	makeSmoothPart({
		name = "CrowsNestRailB",
		size = Vector3.new(2.45, 0.24, 0.22),
		cf = CFrame.new(mx, 9.95, mz - 1.05),
		color = theme.woodLight,
		parent = towerModel,
	})
	for _, cx in ipairs({ -1.10, 1.10 }) do
		for _, cz in ipairs({ -1.02, 1.02 }) do
			makeSmoothPart({
				name = "CrowsNestPost",
				size = Vector3.new(0.24, 1.05, 0.24),
				cf = CFrame.new(mx + cx, 9.50, mz + cz),
				color = theme.woodMid,
				parent = towerModel,
			})
		end
	end

	-- Gleaming brass orb finial atop the Crow's Nest Mast
	local finial = makeSmoothPart({
		name = "MastFinial",
		size = Vector3.new(0.74, 0.74, 0.74),
		cf = CFrame.new(mx, 12.95, mz),
		color = C_GOLD,
		material = Enum.Material.Metal,
		parent = towerModel,
	})
	finial.Shape = Enum.PartType.Ball

	-- Large Royal Blue Fish Sail Flag flying proudly from the Crow's Nest Mast!
	local flag = makeSmoothPart({
		name = "SailFlagCloth",
		size = Vector3.new(3.85, 2.05, 0.12),
		cf = CFrame.new(mx + 1.95, 11.45, mz) * CFrame.Angles(0, math.rad(-8), 0),
		color = theme.awningA,
		parent = towerModel,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "SailFlagGui_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 65
		sg.LightInfluence = 0.2
		sg.Parent = flag

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningA
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 5
		stroke.Color = Color3.fromRGB(240, 246, 255)
		stroke.Transparency = 0.20
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.80, 0, 0.76, 0)
		lbl.Position = UDim2.new(0.10, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextScaled = true
		lbl.Parent = bg
	end
end

-- Helper: draws a cute sculpted white-and-grey Harbor Seagull in voxel space
local function drawSeagull(g: MagicaVoxelKit.VoxelCanvas, gx: number, gy: number, gz: number, faceDir: number)
	g:fillBox(gx - 2, gy + 1, gz - 1, gx + 2, gy + 2, gz + 1, "gullWhite", false)
	g:fillBox(gx - 1, gy + 2, gz - 1, gx + 1, gy + 2, gz + 1, "gullGrey", false)
	g:fillBox(gx - faceDir * 3, gy + 2, gz, gx - faceDir * 4, gy + 2, gz, "gullTip", false)
	g:fillBox(gx + faceDir * 1, gy + 3, gz - 1, gx + faceDir * 3, gy + 4, gz + 1, "gullWhite", false)
	g:set(gx + faceDir * 4, gy + 3, gz, "gullBeak")
	g:set(gx + faceDir * 3, gy + 4, gz + 1, "eyeDark")
	g:set(gx - 1, gy, gz, "gullBeak")
	g:set(gx + 1, gy, gz, "gullBeak")
end

-- Helper: builds the Grand 8-Spoke Ship Wheel framing Carved Fish Crest + TWIN Perched Seagulls (Lv.4!)
local function buildGrandWheelAndTwinSeagulls(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.25)
	local pal: MagicaVoxelKit.VoxelPalette = {
		wheelWood = { color = Color3.fromRGB(184, 114, 52) },
		wheelDark = { color = Color3.fromRGB(112, 62, 26) },
		wheelSpoke = { color = Color3.fromRGB(214, 148, 80) },
		woodPlaque = { color = Color3.fromRGB(224, 174, 112) },
		fishMain = { color = theme.fishMain },
		fishLight = { color = theme.fishLight },
		fishBelly = { color = theme.fishBelly },
		eyeWhite = { color = Color3.fromRGB(246, 248, 252) },
		eyeDark = { color = Color3.fromRGB(18, 24, 34) },
		gullWhite = { color = Color3.fromRGB(246, 248, 252) },
		gullGrey = { color = Color3.fromRGB(142, 154, 170) },
		gullTip = { color = Color3.fromRGB(36, 42, 54) },
		gullBeak = { color = Color3.fromRGB(244, 184, 48) },
	}

	-- 1. Grand 8-Spoke Wooden Ship's Wheel framing the Carved Blue Fish Emblem inside!
	local wx, wy = 0, 9
	for dx = -8, 8 do
		for dy = -8, 8 do
			local d = math.sqrt(dx * dx + dy * dy)
			if d <= 8.4 then
				if d >= 5.7 then
					local isOuter = d >= 7.3
					g:set(wx + dx, wy + dy, 0, if isOuter then "wheelDark" else "wheelWood")
					g:set(wx + dx, wy + dy, -1, "wheelDark")
					if not isOuter then
						g:set(wx + dx, wy + dy, 1, "wheelWood")
					end
				else
					g:set(wx + dx, wy + dy, -1, "wheelDark")
					g:set(wx + dx, wy + dy, 0, "woodPlaque")
				end
			end
		end
	end
	local dirs = {
		{ 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
		{ 0.707, 0.707 }, { -0.707, 0.707 }, { 0.707, -0.707 }, { -0.707, -0.707 },
	}
	for _, dir in ipairs(dirs) do
		local x1 = math.floor(wx + dir[1] * 8.0 + 0.5)
		local y1 = math.floor(wy + dir[2] * 8.0 + 0.5)
		local x2 = math.floor(wx + dir[1] * 11.0 + 0.5)
		local y2 = math.floor(wy + dir[2] * 11.0 + 0.5)
		g:drawLine(x1, y1, 0, x2, y2, 0, "wheelSpoke", false)
		g:set(x2, y2, 0, "wheelWood")
	end

	-- Carved Blue-and-Silver Fish Emblem framed proudly inside the Grand Ship's Wheel!
	g:fillBox(-4, wy + 1, 1, 3, wy + 2, 1, "fishMain", false)
	g:fillBox(-5, wy, 1, 4, wy, 1, "fishLight", false)
	g:fillBox(-4, wy - 2, 1, 3, wy - 1, 1, "fishBelly", false)
	g:fillBox(-2, wy + 3, 1, 1, wy + 3, 1, "fishMain", false)
	g:fillBox(4, wy - 1, 1, 4, wy + 1, 1, "fishMain", false)
	g:fillBox(5, wy - 2, 1, 5, wy + 2, 1, "fishMain", false)
	g:set(-3, wy + 1, 1, "eyeWhite")
	g:set(-4, wy + 1, 1, "eyeDark")

	-- 2. TWIN Perched White Harbor Seagulls!
	--    Seagull #1 perched proudly atop the left Watchtower Turret Roof Cap (facing right +1)
	drawSeagull(g, -16, 16, -6, 1)
	--    Seagull #2 perched on the upper-right observation railing (facing left -1)
	drawSeagull(g, 25, 10, -4, -1)

	MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofGrandWheel",
		originCF = CFrame.new(-1.6, 6.55, -0.30) * CFrame.Angles(math.rad(6), 0, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
end

-- Level 4: Admiral's Watchtower Market (Full bespoke MagicaVoxel master-craft remodel matching Lv.4 blueprint!)
local function buildAdmiralsWatchtowerStall(): Model
	local theme = LEVEL_THEMES[4]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv4"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Main Architecture Grid: V = 0.40 studs, grounded at originY = -1.75
	local g = MagicaVoxelKit.createGrid(0.40)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		rope = { color = Color3.fromRGB(228, 200, 148) },
		netRope = { color = Color3.fromRGB(222, 192, 136) },
		netDark = { color = Color3.fromRGB(172, 142, 94) },
		cork = { color = Color3.fromRGB(236, 166, 86) },
		iceBright = { color = Color3.fromRGB(234, 248, 255) },
		iceMid = { color = Color3.fromRGB(178, 224, 250) },
		iceDeep = { color = Color3.fromRGB(128, 190, 234) },
		ironDark = { color = Color3.fromRGB(44, 50, 64), material = Enum.Material.Metal },
		ironLight = { color = Color3.fromRGB(140, 152, 168), material = Enum.Material.Metal },
		crateBlue = { color = theme.crateAccent },
		buoyRed = { color = Color3.fromRGB(224, 68, 56) },
		buoyWhite = { color = Color3.fromRGB(246, 242, 234) },
		leaf = { color = Color3.fromRGB(84, 156, 54) },
		leafDark = { color = Color3.fromRGB(54, 114, 38) },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- =========================================================================
	-- 1. MASTER EXPANDED PIER PLATFORM WITH FRONT-RIGHT STAIRS & ROPE BOLLARDS
	-- =========================================================================
	-- Grounded timber sleeper beams (iy = 0..1)
	g:fillBox(-25, 0, -9, 25, 1, -8, "woodDark", false)
	g:fillBox(-25, 0, 9, 25, 1, 10, "woodDark", false)
	g:fillBox(-25, 0, -8, -24, 1, 9, "woodSeam", false)
	g:fillBox(24, 0, -8, 25, 1, 9, "woodSeam", false)
	-- Front-right wooden entry stairs + pier fascia step (iz = +11, iy = 0..1)!
	g:fillBox(-23, 0, 11, 14, 1, 11, "woodMid", false)
	g:fillBox(15, 0, 11, 24, 1, 11, "woodLight", false) -- Highlighted front-right entry stairs!

	-- Wide Master Planked Pier Deck (iy = 2, X: -25..+25, Z: -9..+10)
	g:fillBox(-25, 2, -9, 25, 2, 10, "woodWarm", false)
	for _, sz in ipairs({ -6, -1, 4, 8 }) do
		g:fillBox(-24, 2, sz, 24, 2, sz, "woodSeam", false)
	end
	g:fillBox(-24, 2, 6, 24, 2, 7, "woodLight", false)
	g:fillBox(-25, 2, -9, 25, 2, -9, "woodDark", false)
	g:fillBox(-25, 2, 10, 25, 2, 10, "woodDark", false)
	g:fillBox(-25, 2, -8, -25, 2, 9, "woodDark", false)
	g:fillBox(25, 2, -8, 25, 2, 9, "woodDark", false)

	-- 5 Perimeter Rope-Linked Pier Walkway Bollards + Drooping Tan Harbor Ropes!
	drawPierBollard(g, -25, 9, 0, 6)
	drawPierBollard(g, 24, 9, 0, 6)
	for _, bx in ipairs({ -16, -6, 4 }) do
		g:fillBox(bx, 0, 9, bx + 1, 5, 10, "woodWarm", false)
		g:fillBox(bx, 6, 9, bx + 1, 6, 10, "woodLight", false)
	end
	g:fillBox(24, 0, 1, 25, 5, 2, "woodWarm", false)
	g:fillBox(24, 6, 1, 25, 6, 2, "woodLight", false)

	g:fillBox(-23, 4, 10, -17, 4, 10, "rope", false)
	g:fillBox(-14, 4, 10, -7, 4, 10, "rope", false)
	g:fillBox(-4, 4, 10, 3, 4, 10, "rope", false)
	g:fillBox(25, 4, 3, 25, 4, 8, "rope", false)

	-- =========================================================================
	-- 2. LARGE MASTER FISH DISPLAY COUNTER + CRUSHED ICE BED (DisplaySlot_1..12)
	-- =========================================================================
	g:fillBox(-15, 3, -5, 12, 7, 5, "woodWarm", false)
	g:fillBox(-15, 5, 5, 12, 5, 5, "woodSeam", false)
	g:fillBox(-15, 8, 5, 12, 8, 5, "woodLight", false)
	g:fillBox(-15, 8, -5, -15, 8, 5, "woodLight", false)
	g:fillBox(12, 8, -5, 12, 8, 5, "woodLight", false)
	g:fillBox(-15, 8, -5, 12, 9, -5, "woodLight", false)
	g:fillBox(-15, 9, -5, -15, 9, -1, "woodLight", false)
	g:fillBox(12, 9, -5, 12, 9, -1, "woodLight", false)
	for _, bx in ipairs({ -15, -6, 3, 12 }) do
		g:fillBox(bx, 3, 5, bx, 8, 5, "woodDark", false)
	end
	g:fillBox(-15, 3, -5, -15, 9, -5, "woodDark", false)
	g:fillBox(12, 3, -5, 12, 9, -5, "woodDark", false)

	-- Sparkling Crushed Ice Bed at iy = 8 (top Y = +1.65)
	g:fillBox(-14, 8, -4, 11, 8, 4, "iceBright", false)
	for _, patch in ipairs({
		{ -13, -3, -6, 1, "iceMid" },
		{ -2, 0, 5, 4, "iceMid" },
		{ 6, -4, 10, 1, "iceDeep" },
	}) do
		g:fillBox(patch[1], 8, patch[2], patch[3], 8, patch[4], patch[5], false)
	end

	-- Under-counter stacked fish trays & woven front basket (faithful to Lv.4 blueprint!)
	g:fillBox(-12, 3, 6, -8, 4, 7, "crateBlue", false)
	g:fillBox(0, 3, 6, 3, 4, 7, "woodMid", false)
	g:fillBox(0, 5, 6, 3, 5, 7, "rope", false)

	-- =========================================================================
	-- 3. MASTER TWO-STORY TIMBER SUPERSTRUCTURE & OBSERVATION DECK FRAME
	-- =========================================================================
	for _, px in ipairs({ -18, 8, 20 }) do
		local colTop = if px >= 8 then 20 else 16
		g:fillBox(px, 3, 5, px + 1, colTop, 6, "woodWarm", false)
		g:fillBox(px, 3, 5, px + 1, 4, 6, "rope", false)
		g:fillBox(px, colTop - 2, 5, px + 1, colTop - 1, 6, "rope", false)
	end
	for _, px in ipairs({ -18, 8, 20 }) do
		g:fillBox(px, 3, -8, px + 1, 23, -7, "woodMid", false)
		g:fillBox(px, 3, -8, px + 1, 4, -7, "rope", false)
	end
	-- Horizontal main fascia beams & overhanging left/right lantern arms
	g:fillBox(-26, 16, 5, 9, 16, 6, "woodDark", false)
	g:fillBox(8, 20, 5, 25, 20, 6, "woodDark", false)
	g:fillBox(9, 15, 5, 22, 15, 6, "woodMid", false)
	g:fillBox(-19, 23, -8, 21, 23, -7, "woodDark", false)

	-- Upper Right Observation Gallery Rail framing the Crow's Nest & Seagull #2 (iy = 22..25)
	g:fillBox(5, 23, -4, 15, 23, -3, "woodWarm", false)
	g:fillBox(5, 25, -4, 15, 25, -3, "woodLight", false)
	for _, gx in ipairs({ 6, 11, 14 }) do
		g:fillBox(gx, 21, -4, gx + 1, 26, -3, "woodDark", false)
	end

	-- =========================================================================
	-- 4. PREMIUM 6-LANTERN SUITE (6 HANGING WROUGHT-IRON LANTERNS!)
	-- =========================================================================
	drawHangingLantern(g, -25, 5, 16, 12) -- 1. Far-left overhanging eave lantern
	drawHangingLantern(g, -19, 7, 16, 12) -- 2. Mid-left post lantern
	drawHangingLantern(g, -14, 7, 16, 12) -- 3. Inner-left counter lantern
	drawHangingLantern(g, 7, 7, 16, 12)   -- 4. Center-right counter lantern
	drawHangingLantern(g, 13, 7, 15, 11)  -- 5. Mid-right lower-canopy lantern
	drawHangingLantern(g, 24, 6, 20, 14)  -- 6. Far-right upper-eave lantern

	-- =========================================================================
	-- 5. DOUBLE-LAYER DRAPED FISHING NETS + TWIN LIFEBUOY RINGS
	-- =========================================================================
	-- Upper Layer 1 Sweeping Fishing Net under high right canopy
	g:fillBox(10, 19, 7, 23, 19, 7, "netRope", false)
	g:fillBox(12, 18, 7, 21, 18, 7, "netDark", false)
	g:fillBox(14, 17, 7, 19, 17, 7, "netRope", false)
	for _, fl in ipairs({ { 11, 18, 8 }, { 16, 17, 8 }, { 21, 18, 8 } }) do
		g:set(fl[1], fl[2], fl[3], "cork")
	end
	-- Lower Layer 2 Fishing Net + Hanging Silver Fish & Lifebuoy Ring #1
	g:fillBox(13, 14, 7, 21, 14, 7, "netRope", false)
	g:fillBox(15, 13, 7, 19, 13, 7, "netDark", false)
	g:fillBox(14, 11, 6, 14, 12, 6, "crateBlue", false) -- Hanging dried fish #1
	g:fillBox(20, 11, 6, 20, 12, 6, "crateBlue", false) -- Hanging dried fish #2
	-- Lifebuoy Ring #1 hanging under lower-right canopy
	local bX, bY, bZ = 17, 11, 5
	g:fillBox(bX - 1, bY + 1, bZ, bX + 1, bY + 1, bZ, "buoyWhite", false)
	g:fillBox(bX - 1, bY - 1, bZ, bX + 1, bY - 1, bZ, "buoyWhite", false)
	g:set(bX - 1, bY, bZ, "buoyRed")
	g:set(bX + 1, bY, bZ, "buoyRed")

	-- Lifebuoy Ring #2 propped at the front-right anchor corner (exact Lv.4 blueprint detail!)
	local b2X, b2Y, b2Z = 11, 5, 8
	g:fillBox(b2X - 1, b2Y + 1, b2Z, b2X + 1, b2Y + 1, b2Z, "buoyRed", false)
	g:fillBox(b2X - 1, b2Y - 1, b2Z, b2X + 1, b2Y - 1, b2Z, "buoyWhite", false)
	g:set(b2X - 1, b2Y, b2Z, "buoyWhite")
	g:set(b2X + 1, b2Y, b2Z, "buoyRed")

	-- =========================================================================
	-- 6. MASTER STORAGE (3 OAK BARRELS, CRATE, PINE BUSH & ENHANCED ANCHOR)
	-- =========================================================================
	drawBarrel(g, -22, 2, 3, 5, 1)  -- Far-left pier oak barrel
	drawBarrel(g, 15, -1, 3, 6, 1)  -- Right extended storage oak barrel #1
	drawBarrel(g, 19, -2, 3, 6, 1)  -- Right extended storage oak barrel #2
	-- Braced wooden shipping crate on far-right deck
	g:fillBox(20, 3, 2, 23, 6, 4, "woodWarm", false)
	g:fillBox(20, 6, 2, 23, 6, 4, "woodDark", false)

	-- Tall Potted Coastal Pine / Cypress Bush on the left wing beside the counter (exact Lv.4 touch!)
	g:fillBox(-17, 3, 1, -16, 4, 2, "woodDark", false)
	g:fillBox(-18, 5, 0, -15, 7, 3, "leafDark", false)
	g:fillBox(-17, 8, 1, -16, 10, 2, "leaf", false)
	-- Extra coastal greenery tufts on right post & front steps
	g:fillBox(22, 7, 1, 23, 8, 2, "leaf", false)
	g:fillBox(8, 3, 8, 10, 4, 9, "leaf", false)

	-- Enhanced Cast-Iron Ship's Anchor leaning at the front-right pier corner beside stairs
	g:fillBox(15, 3, 9, 15, 10, 9, "ironDark", false)
	g:fillBox(13, 8, 9, 17, 8, 9, "ironLight", false)
	g:fillBox(14, 11, 9, 16, 11, 9, "ironLight", false)
	g:fillBox(13, 3, 9, 17, 3, 9, "ironDark", false)
	g:fillBox(13, 4, 9, 13, 5, 9, "ironLight", false)
	g:fillBox(17, 4, 9, 17, 5, 9, "ironLight", false)

	-- Compile main MagicaVoxel architecture + Left Lantern Night-Tide PointLight (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = theme.lightColor,
		lightOffset = Vector3.new(-9.8, 5.2, 2.0), -- Far-left lantern
		lightRange = 22,
		lightDayBrightness = 0.18,
		lightNightBrightness = 0.90,
		tagAsRemodel = false,
	})

	-- Three additional Night-Tide warm PointLights (#2 Watchtower, #3 Center-Front, #4 Right Eave) = 4 total!
	addNightLanternLight(model, "WatchtowerLightHost", Vector3.new(-5.6, 8.7, -1.65), theme.lightColor, 24, 1.05, 0.18)
	addNightLanternLight(model, "CenterLanternLightHost", Vector3.new(2.8, 3.6, 2.8), theme.lightColor, 20, 0.85, 0.18, true)
	addNightLanternLight(model, "RightLanternLightHost", Vector3.new(9.6, 4.2, 2.4), theme.lightColor, 22, 0.85, 0.18)

	-- =========================================================================
	-- 7. MASTER DOUBLE-LAYER BLUE & WHITE STRIPED CANOPY (4 CLEAN PLANES!)
	-- =========================================================================
	local canopyModel = Instance.new("Model")
	canopyModel.Name = "MasterCanopy"
	canopyModel.Parent = model

	-- 1. Wide Front Main Canopy (7 bold royal-blue & cream stripes!)
	buildSlopedCanopyWing(
		canopyModel,
		"MainFrontCanopy",
		CFrame.new(-1.8, 5.85, 0.50),
		11.2,
		6.2,
		7,
		18,
		theme
	)
	-- 2. Upper Right High Canopy — LAYER 1 soaring above right gallery (7 bold stripes!)
	buildSlopedCanopyWing(
		canopyModel,
		"UpperRightCanopy",
		CFrame.new(6.4, 7.75, -0.35),
		7.8,
		6.6,
		7,
		18,
		theme
	)
	-- 3. Lower Right Secondary Canopy — LAYER 2 tucked cleanly below Layer 1 (5 stripes!)
	buildSlopedCanopyWing(
		canopyModel,
		"LowerRightCanopy",
		CFrame.new(6.7, 5.20, 1.45),
		5.6,
		3.8,
		5,
		18,
		theme
	)
	-- 4. Left Overhang Canopy framing the glowing Watchtower Cabin (3 wide stripes!)
	buildSlopedCanopyWing(
		canopyModel,
		"LeftWatchtowerCanopy",
		CFrame.new(-8.6, 6.75, -0.25),
		3.8,
		5.8,
		3,
		18,
		theme
	)

	-- =========================================================================
	-- 8. 5 DECORATIVE BLUE FISH PENNANT BANNERS (4 LARGE FRONT + 1 RIGHT EAVE!)
	-- =========================================================================
	local bannerModel = Instance.new("Model")
	bannerModel.Name = "DecorativeBanners"
	bannerModel.Parent = model

	local bannerSpecs = {
		{ x = -5.4, y = 4.02, z = 3.42, w = 1.15, h = 1.42 },
		{ x = -3.1, y = 4.02, z = 3.42, w = 1.15, h = 1.42 },
		{ x = -0.8, y = 4.02, z = 3.42, w = 1.15, h = 1.42 },
		{ x = 1.5,  y = 4.02, z = 3.42, w = 1.15, h = 1.42 },
		{ x = 8.4,  y = 5.98, z = 2.72, w = 1.02, h = 1.28 }, -- Right upper-eave pennant banner!
	}
	for i, sp in ipairs(bannerSpecs) do
		local flag = makeSmoothPart({
			name = "PennantBanner_" .. tostring(i),
			size = Vector3.new(sp.w, sp.h, 0.08),
			cf = CFrame.new(sp.x, sp.y, sp.z),
			color = theme.awningA,
			parent = bannerModel,
		})
		makeSmoothPart({
			name = "BannerRod_" .. tostring(i),
			size = Vector3.new(sp.w + 0.16, 0.12, 0.12),
			cf = CFrame.new(sp.x, sp.y + sp.h * 0.5 + 0.04, sp.z),
			color = theme.woodDark,
			parent = bannerModel,
		})
		local sg = Instance.new("SurfaceGui")
		sg.Name = "BannerFishGui"
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 70
		sg.LightInfluence = 0.2
		sg.Parent = flag

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningA
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 4
		stroke.Color = Color3.fromRGB(240, 246, 255)
		stroke.Transparency = 0.25
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.84, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.08, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 9. WATCHTOWER + CROW'S NEST + GRAND WHEEL & TWIN SEAGULLS + CHALKBOARD
	-- =========================================================================
	buildWatchtowerAndCrowsNest(model, theme)
	buildGrandWheelAndTwinSeagulls(model, theme)
	buildChalkboardMenu(model, theme, CFrame.new(2.75, -0.75, 3.25) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds the Towering Lighthouse Beacon, Flagship Gaff Sail & Upper Observation Deck (Lv.5!)
local function buildLighthouseAndFlagship(parent: Model, theme: TierTheme)
	local landmarkModel = Instance.new("Model")
	landmarkModel.Name = "LighthouseAndFlagship"
	landmarkModel.Parent = parent

	local C_GOLD = Color3.fromRGB(242, 192, 58)
	local C_CREAM = Color3.fromRGB(244, 238, 224)
	local C_LEAF = Color3.fromRGB(78, 156, 54)

	-- =========================================================================
	-- 1. ICONIC WHITE & GOLD LIGHTHOUSE TOWER BEACON (Right Landmark: X = +7.8, Z = -2.3!)
	-- =========================================================================
	local lx, lz = 7.8, -2.3
	-- Heavy timber-and-stone lighthouse base foundation (Y = 7.4..9.3)
	makeSmoothPart({
		name = "LighthousePlinth",
		size = Vector3.new(4.2, 1.8, 4.2),
		cf = CFrame.new(lx, 8.3, lz),
		color = theme.woodDark,
		parent = landmarkModel,
	})
	-- Tapered Cream-White Cylindrical Lighthouse Shaft (Y = 9.1..12.2)
	local shaft = makeSmoothPart({
		name = "LighthouseShaft",
		size = Vector3.new(3.2, 3.3, 3.3),
		cf = CFrame.new(lx, 10.75, lz) * CFrame.Angles(0, 0, math.rad(90)),
		color = C_CREAM,
		parent = landmarkModel,
	})
	shaft.Shape = Enum.PartType.Cylinder
	-- Gleaming Gold Trim Bands around Lighthouse Shaft
	for _, gy in ipairs({ 9.35, 11.95 }) do
		local band = makeSmoothPart({
			name = "LighthouseGoldBand",
			size = Vector3.new(0.28, 3.52, 3.52),
			cf = CFrame.new(lx, gy, lz) * CFrame.Angles(0, 0, math.rad(90)),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = landmarkModel,
		})
		band.Shape = Enum.PartType.Cylinder
	end
	-- Dark Maritime Arched Lighthouse Window facing Harbor Boulevard (+Z)
	makeSmoothPart({
		name = "LighthouseWindow",
		size = Vector3.new(0.75, 1.15, 0.25),
		cf = CFrame.new(lx, 10.65, lz + 1.60),
		color = Color3.fromRGB(34, 42, 58),
		parent = landmarkModel,
	})
	-- Circular Wooden Observation Gallery Deck around Beacon Room (Y = 12.35)
	local gallery = makeSmoothPart({
		name = "LighthouseGalleryDeck",
		size = Vector3.new(0.38, 4.35, 4.35),
		cf = CFrame.new(lx, 12.35, lz) * CFrame.Angles(0, 0, math.rad(90)),
		color = theme.woodDark,
		parent = landmarkModel,
	})
	gallery.Shape = Enum.PartType.Cylinder
	local galleryRail = makeSmoothPart({
		name = "LighthouseGalleryRail",
		size = Vector3.new(0.24, 4.45, 4.45),
		cf = CFrame.new(lx, 13.05, lz) * CFrame.Angles(0, 0, math.rad(90)),
		color = C_GOLD,
		material = Enum.Material.Metal,
		parent = landmarkModel,
	})
	galleryRail.Shape = Enum.PartType.Cylinder

	-- Glowing 360° Golden Lighthouse Lantern Beacon Room (Y = 12.5..14.6, NightLantern tagged!)
	local beacon = makeSmoothPart({
		name = "LighthouseBeaconCore",
		size = Vector3.new(2.15, 2.55, 2.55),
		cf = CFrame.new(lx, 13.65, lz) * CFrame.Angles(0, 0, math.rad(90)),
		color = theme.lanternColor,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = landmarkModel,
	})
	beacon.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(beacon, "NightLantern")
	beacon:SetAttribute("DayColor", theme.lanternColor)

	-- 4 crisp dark iron lantern mullions framing the glowing beacon glass!
	for _, ang in ipairs({ 0, 90 }) do
		makeSmoothPart({
			name = "BeaconMullion",
			size = Vector3.new(2.72, 2.15, 0.18),
			cf = CFrame.new(lx, 13.65, lz) * CFrame.Angles(0, math.rad(ang), 0),
			color = Color3.fromRGB(40, 46, 60),
			material = Enum.Material.Metal,
			parent = landmarkModel,
		})
	end
	-- Royal Blue Domed Lighthouse Cupola Roof + Gleaming Gold Spire Finial (Y = 14.7..16.9!)
	local domeBase = makeSmoothPart({
		name = "LighthouseDomeBase",
		size = Vector3.new(0.45, 3.25, 3.25),
		cf = CFrame.new(lx, 14.88, lz) * CFrame.Angles(0, 0, math.rad(90)),
		color = theme.awningA,
		parent = landmarkModel,
	})
	domeBase.Shape = Enum.PartType.Cylinder
	local domeTop = makeSmoothPart({
		name = "LighthouseDomeTop",
		size = Vector3.new(2.2, 1.45, 2.2),
		cf = CFrame.new(lx, 15.45, lz),
		color = theme.awningA,
		parent = landmarkModel,
	})
	domeTop.Shape = Enum.PartType.Ball
	local spire = makeSmoothPart({
		name = "LighthouseGoldSpire",
		size = Vector3.new(0.28, 1.35, 0.28),
		cf = CFrame.new(lx, 16.55, lz),
		color = C_GOLD,
		material = Enum.Material.Metal,
		parent = landmarkModel,
	})
	-- Warm golden lighthouse beacon sparkles!
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "LighthouseBeaconAura"
	sp.Color = ColorSequence.new(Color3.fromRGB(255, 228, 112), Color3.fromRGB(255, 255, 255))
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	sp.Lifetime = NumberRange.new(1.0, 1.8)
	sp.Rate = 7
	sp.Speed = NumberRange.new(1.0, 2.4)
	sp.SpreadAngle = Vector2.new(60, 60)
	sp.LightEmission = 0.9
	sp.Parent = spire

	-- =========================================================================
	-- 2. FLAGSHIP GAFF SAIL STRUCTURE & UPPER OBSERVATION DECK BALUSTRADE
	-- =========================================================================
	-- Upper Observation Deck Balustrade spanning left & center second story (Y = 8.0..9.6)
	makeSmoothPart({
		name = "ObsDeckRailTop",
		size = Vector3.new(15.6, 0.26, 0.26),
		cf = CFrame.new(-2.4, 9.65, -1.65),
		color = theme.woodLight,
		parent = landmarkModel,
	})
	makeSmoothPart({
		name = "ObsDeckRailMid",
		size = Vector3.new(15.6, 0.22, 0.22),
		cf = CFrame.new(-2.4, 8.95, -1.65),
		color = theme.woodWarm,
		parent = landmarkModel,
	})
	for _, px in ipairs({ -10.0, -7.2, -4.4, -1.2, 2.0, 5.2 }) do
		makeSmoothPart({
			name = "ObsDeckPost",
			size = Vector3.new(0.32, 1.85, 0.32),
			cf = CFrame.new(px, 8.95, -1.65),
			color = theme.woodDark,
			parent = landmarkModel,
		})
	end

	-- Tall Flagship Mast & Angled Gaff Boom flying the Diagonal Royal Blue Flagship Sail!
	makeSmoothPart({
		name = "FlagshipMastPole",
		size = Vector3.new(0.46, 5.4, 0.46),
		cf = CFrame.new(3.6, 11.4, -2.25),
		color = theme.woodDark,
		parent = landmarkModel,
	})
	makeSmoothPart({
		name = "FlagshipGaffBoom",
		size = Vector3.new(6.2, 0.30, 0.30),
		cf = CFrame.new(0.75, 12.88, -2.30) * CFrame.Angles(0, 0, math.rad(14)),
		color = theme.woodMid,
		parent = landmarkModel,
	})
	local mastBall = makeSmoothPart({
		name = "FlagshipMastFinial",
		size = Vector3.new(0.76, 0.76, 0.76),
		cf = CFrame.new(3.6, 14.2, -2.25),
		color = C_GOLD,
		material = Enum.Material.Metal,
		parent = landmarkModel,
	})
	mastBall.Shape = Enum.PartType.Ball

	-- Giant Angled Royal Blue Flagship Sail with Double-Sided Crisp White Fish Silhouette!
	local sailCloth = makeSmoothPart({
		name = "FlagshipSailCloth",
		size = Vector3.new(5.6, 2.75, 0.14),
		cf = CFrame.new(0.75, 11.45, -2.25) * CFrame.Angles(0, math.rad(-5), math.rad(14)),
		color = theme.awningA,
		parent = landmarkModel,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "FlagshipSailGui_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 60
		sg.LightInfluence = 0.2
		sg.Parent = sailCloth

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningA
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 6
		stroke.Color = C_GOLD
		stroke.Transparency = 0.15
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.78, 0, 0.76, 0)
		lbl.Position = UDim2.new(0.11, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- Lush Coastal Palm Fronds peeking behind the far-left deck & beside the Lighthouse!
	for _, palm in ipairs({
		{ x = -11.4, y = 7.4, z = -1.6, rot = 28 },
		{ x = -10.8, y = 7.8, z = -1.9, rot = 12 },
		{ x = 10.6,  y = 9.4, z = -2.2, rot = -26 },
		{ x = 10.2,  y = 9.9, z = -2.5, rot = -12 },
	}) do
		makeSmoothPart({
			name = "PalmFrond",
			size = Vector3.new(2.6, 0.24, 1.05),
			cf = CFrame.new(palm.x, palm.y, palm.z) * CFrame.Angles(0, 0, math.rad(palm.rot)),
			color = C_LEAF,
			parent = landmarkModel,
		})
	end

	-- =========================================================================
	-- 3. MOORED MINIATURE WOODEN ROWBOAT (Front-Left Pier Edge — Signature Lv.5 Touch!)
	-- =========================================================================
	local boatCF = CFrame.new(-10.2, -1.25, 4.15) * CFrame.Angles(0, math.rad(14), 0)
	makeSmoothPart({
		name = "MiniRowboatHull",
		size = Vector3.new(3.6, 0.72, 1.55),
		cf = boatCF,
		color = theme.woodMid,
		parent = landmarkModel,
	})
	makeSmoothPart({
		name = "MiniRowboatRim",
		size = Vector3.new(3.8, 0.18, 1.72),
		cf = boatCF * CFrame.new(0, 0.36, 0),
		color = theme.woodLight,
		parent = landmarkModel,
	})
	makeSmoothPart({
		name = "MiniRowboatBench",
		size = Vector3.new(0.55, 0.14, 1.45),
		cf = boatCF * CFrame.new(0, 0.22, 0),
		color = theme.woodDark,
		parent = landmarkModel,
	})
end

-- Helper: builds the Grand Gold-Trimmed Ship's Wheel Crest + 3 Perched Harbor Seagulls (Lv.5!)
local function buildLighthouseWheelAndSeagulls(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.26)
	local pal: MagicaVoxelKit.VoxelPalette = {
		wheelWood = { color = Color3.fromRGB(190, 120, 52) },
		wheelDark = { color = Color3.fromRGB(114, 62, 26) },
		wheelSpoke = { color = Color3.fromRGB(238, 186, 62), material = Enum.Material.Metal }, -- Gold-trimmed spokes!
		woodPlaque = { color = Color3.fromRGB(226, 178, 114) },
		fishMain = { color = theme.fishMain },
		fishLight = { color = theme.fishLight },
		fishBelly = { color = theme.fishBelly },
		eyeWhite = { color = Color3.fromRGB(246, 248, 252) },
		eyeDark = { color = Color3.fromRGB(18, 24, 34) },
		gullWhite = { color = Color3.fromRGB(248, 250, 254) },
		gullGrey = { color = Color3.fromRGB(142, 154, 170) },
		gullTip = { color = Color3.fromRGB(36, 42, 54) },
		gullBeak = { color = Color3.fromRGB(246, 186, 48) },
	}

	-- Grand 8-Spoke Gold-Trimmed Ship's Wheel framing the Carved Blue Fish Crest!
	local wx, wy = 0, 9
	for dx = -8, 8 do
		for dy = -8, 8 do
			local d = math.sqrt(dx * dx + dy * dy)
			if d <= 8.5 then
				if d >= 5.7 then
					local isOuter = d >= 7.3
					g:set(wx + dx, wy + dy, 0, if isOuter then "wheelDark" else "wheelWood")
					g:set(wx + dx, wy + dy, -1, "wheelDark")
					if not isOuter then
						g:set(wx + dx, wy + dy, 1, "wheelWood")
					end
				else
					g:set(wx + dx, wy + dy, -1, "wheelDark")
					g:set(wx + dx, wy + dy, 0, "woodPlaque")
				end
			end
		end
	end
	local dirs = {
		{ 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
		{ 0.707, 0.707 }, { -0.707, 0.707 }, { 0.707, -0.707 }, { -0.707, -0.707 },
	}
	for _, dir in ipairs(dirs) do
		local x1 = math.floor(wx + dir[1] * 8.0 + 0.5)
		local y1 = math.floor(wy + dir[2] * 8.0 + 0.5)
		local x2 = math.floor(wx + dir[1] * 11.2 + 0.5)
		local y2 = math.floor(wy + dir[2] * 11.2 + 0.5)
		g:drawLine(x1, y1, 0, x2, y2, 0, "wheelSpoke", false)
		g:set(x2, y2, 0, "wheelWood")
	end

	-- Carved Blue-and-Silver Fish Emblem framed inside the Grand Ship's Wheel
	g:fillBox(-4, wy + 1, 1, 3, wy + 2, 1, "fishMain", false)
	g:fillBox(-5, wy, 1, 4, wy, 1, "fishLight", false)
	g:fillBox(-4, wy - 2, 1, 3, wy - 1, 1, "fishBelly", false)
	g:fillBox(-2, wy + 3, 1, 1, wy + 3, 1, "fishMain", false)
	g:fillBox(4, wy - 1, 1, 4, wy + 1, 1, "fishMain", false)
	g:fillBox(5, wy - 2, 1, 5, wy + 2, 1, "fishMain", false)
	g:set(-3, wy + 1, 1, "eyeWhite")
	g:set(-4, wy + 1, 1, "eyeDark")

	-- 3 Perched White Harbor Seagulls overlooking the Grand Lighthouse Market!
	drawSeagull(g, -22, 12, -5, 1)  -- Seagull #1 on left observation rail
	drawSeagull(g, 19, 12, -5, -1)  -- Seagull #2 near Flagship Sail mast
	drawSeagull(g, 45, 10, -2, -1)  -- Seagull #3 perched cleanly clear of Lighthouse shaft!

	MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofLighthouseWheel",
		originCF = CFrame.new(-1.4, 6.65, -0.25) * CFrame.Angles(math.rad(6), 0, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
end

-- Level 5: Grand Lighthouse Market (Full bespoke MagicaVoxel remodel matching uploaded Lv.5 blueprint!)
local function buildGrandLighthouseMarket(): Model
	local theme = LEVEL_THEMES[5]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv5"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Main Architecture Grid: V = 0.44 studs (naturally grand monumental scale: ~25.5w x ~10.2d!)
	local g = MagicaVoxelKit.createGrid(0.44)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		gold = { color = Color3.fromRGB(242, 192, 58), material = Enum.Material.Metal },
		rope = { color = Color3.fromRGB(228, 200, 148) },
		netRope = { color = Color3.fromRGB(222, 192, 136) },
		netDark = { color = Color3.fromRGB(172, 142, 94) },
		cork = { color = Color3.fromRGB(238, 168, 86) },
		iceBright = { color = Color3.fromRGB(234, 248, 255) },
		iceMid = { color = Color3.fromRGB(178, 224, 250) },
		iceDeep = { color = Color3.fromRGB(128, 190, 234) },
		ironDark = { color = Color3.fromRGB(44, 50, 64), material = Enum.Material.Metal },
		ironLight = { color = Color3.fromRGB(142, 154, 170), material = Enum.Material.Metal },
		clothBlue = { color = theme.awningA },
		fishCoral = { color = Color3.fromRGB(238, 108, 76) },
		buoyRed = { color = Color3.fromRGB(226, 68, 56) },
		buoyWhite = { color = Color3.fromRGB(246, 242, 234) },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- =========================================================================
	-- 1. GRAND EXPANDED DOCK PLATFORM (25.5 x 10.2 STUDS) + MAIN ENTRANCE STAIRS
	-- =========================================================================
	-- Grounded timber sleeper beams (iy = 0..1)
	g:fillBox(-28, 0, -10, 28, 1, -9, "woodDark", false)
	g:fillBox(-28, 0, 9, 28, 1, 10, "woodDark", false)
	g:fillBox(-28, 0, -9, -27, 1, 9, "woodSeam", false)
	g:fillBox(27, 0, -9, 28, 1, 9, "woodSeam", false)
	-- Wide Carved 3-Step Grand Entrance Staircase on Front-Right (ix = +12..+22, iz = +10..+11)!
	g:fillBox(12, 0, 11, 22, 1, 11, "woodLight", false)
	g:fillBox(13, 1, 10, 21, 1, 10, "woodWarm", false)

	-- Wide Planked Pier Deck Surface (iy = 2, X: -28..+28 -> 25.1 studs, Z: -10..+10 -> 9.2 studs)
	g:fillBox(-28, 2, -10, 28, 2, 10, "woodWarm", false)
	for _, sz in ipairs({ -7, -2, 3, 7 }) do
		g:fillBox(-27, 2, sz, 27, 2, sz, "woodSeam", false)
	end
	g:fillBox(-27, 2, 5, 27, 2, 6, "woodLight", false)
	g:fillBox(-28, 2, -10, 28, 2, -10, "woodDark", false)
	g:fillBox(-28, 2, 10, 28, 2, 10, "woodDark", false)
	g:fillBox(-28, 2, -9, -28, 2, 9, "woodDark", false)
	g:fillBox(28, 2, -9, 28, 2, 9, "woodDark", false)

	-- Perimeter Rope-Linked Dock Bollards + Blue Cloth Pier Edge Swags!
	drawPierBollard(g, -28, 9, 0, 6)
	drawPierBollard(g, 27, 9, 0, 6)
	for _, bx in ipairs({ -18, -9, 1, 10 }) do
		g:fillBox(bx, 0, 9, bx + 1, 5, 10, "woodWarm", false)
		g:fillBox(bx, 6, 9, bx + 1, 6, 10, "woodLight", false)
	end
	g:fillBox(-26, 4, 10, -19, 4, 10, "rope", false)
	g:fillBox(-16, 4, 10, -10, 4, 10, "rope", false)
	g:fillBox(-7, 4, 10, 0, 4, 10, "rope", false)
	g:fillBox(3, 4, 10, 9, 4, 10, "rope", false)
	-- Signature Blue Cloth Valance Swags draped along front dock edge (from Lv.5 blueprint!)
	g:fillBox(-15, 2, 10, -11, 3, 10, "clothBlue", false)
	g:fillBox(-6, 2, 10, -1, 3, 10, "clothBlue", false)

	-- =========================================================================
	-- 2. MAX-AREA FISH DISPLAY COUNTER + CRUSHED ICE BED
	-- =========================================================================
	-- Wide counter spans ix: -17..+9 (11.9 studs wide), iz: -5..+5 -> top crushed ice at iy = 8 (Y = +1.99)
	g:fillBox(-17, 3, -5, 9, 7, 5, "woodWarm", false)
	g:fillBox(-17, 5, 5, 9, 5, 5, "woodSeam", false)
	g:fillBox(-17, 8, 5, 9, 8, 5, "woodLight", false)
	g:fillBox(-17, 8, -5, -17, 8, 5, "woodLight", false)
	g:fillBox(9, 8, -5, 9, 8, 5, "woodLight", false)
	g:fillBox(-17, 8, -5, 9, 9, -5, "woodLight", false)
	for _, bx in ipairs({ -17, -8, 1, 9 }) do
		g:fillBox(bx, 3, 5, bx, 8, 5, "woodDark", false)
	end
	-- Decorative front counter blue emblem plaque
	g:fillBox(-5, 4, 6, -3, 6, 6, "clothBlue", false)
	-- Sparkling Crushed Ice Bed at iy = 8
	g:fillBox(-16, 8, -4, 8, 8, 4, "iceBright", false)
	for _, patch in ipairs({
		{ -15, -3, -8, 1, "iceMid" },
		{ -3, 0, 4, 4, "iceMid" },
		{ 2, -4, 7, 0, "iceDeep" },
	}) do
		g:fillBox(patch[1], 8, patch[2], patch[3], 8, patch[4], patch[5], false)
	end

	-- =========================================================================
	-- 3. GRAND ARCHWAY MAIN ENTRANCE + TWO-STORY SUPERSTRUCTURE
	-- =========================================================================
	-- Heavy rope-wrapped timber columns across main hall & grand right archway
	for _, px in ipairs({ -20, -12, 8, 13, 21 }) do
		local colTop = if px >= 8 then 18 else 16
		g:fillBox(px, 3, 5, px + 1, colTop, 6, "woodWarm", false)
		g:fillBox(px, 3, 5, px + 1, 4, 6, "rope", false)
		g:fillBox(px, colTop - 2, 5, px + 1, colTop - 1, 6, "rope", false)
	end
	-- Rear heavy timber structural columns supporting Observation Deck & Lighthouse
	for _, px in ipairs({ -20, 8, 21 }) do
		g:fillBox(px, 3, -8, px + 1, 20, -7, "woodMid", false)
	end
	-- Grand Arched Main Entrance Timber & Gold Keystone Arch (ix = +13..+21, iy = 12..15, iz = +5..+6!)
	g:fillBox(14, 14, 5, 20, 15, 6, "woodWarm", false)
	g:fillBox(15, 15, 5, 19, 15, 6, "gold", false) -- Gold-trimmed grand entrance arch crest!
	g:fillBox(13, 12, 5, 14, 13, 6, "woodDark", false)
	g:fillBox(20, 12, 5, 21, 13, 6, "woodDark", false)
	-- Iconic Red-and-White Lifebuoy Ring mounted right inside the Grand Archway keystone!
	g:fillBox(16, 13, 6, 18, 13, 6, "buoyWhite", false)
	g:fillBox(16, 11, 6, 18, 11, 6, "buoyWhite", false)
	g:set(16, 12, 6, "buoyRed")
	g:set(18, 12, 6, "buoyRed")

	-- Horizontal main fascia beams & hanging lantern arms
	g:fillBox(-27, 16, 5, 12, 16, 6, "woodDark", false)
	g:fillBox(8, 18, 5, 27, 18, 6, "woodDark", false)
	g:fillBox(-20, 20, -8, 22, 20, -7, "woodDark", false)

	-- Hanging Row of Silver & Coral Market Fish suspended under Center Main Canopy (Lv.5 touch!)
	for _, fx in ipairs({ -9, -6, -3, 0, 3 }) do
		local fCol = if (fx % 2 == 0) then "fishCoral" else "ironLight"
		g:fillBox(fx, 11, 5, fx, 13, 5, fCol, false)
	end

	-- =========================================================================
	-- 4. PREMIUM 6-LANTERN SUITE (6 HANGING WROUGHT-IRON LANTERNS!)
	-- =========================================================================
	drawHangingLantern(g, -26, 5, 16, 12) -- 1. Far-left eave lantern
	drawHangingLantern(g, -15, 7, 16, 12) -- 2. Left-inner counter lantern
	drawHangingLantern(g, 5, 7, 16, 12)   -- 3. Right-center counter lantern
	drawHangingLantern(g, 11, 7, 16, 11)  -- 4. Grand Archway left entrance lantern
	drawHangingLantern(g, 23, 7, 18, 12)  -- 5. Grand Archway right lantern
	drawHangingLantern(g, 26, 5, 18, 13)  -- 6. Far-right wing lantern

	-- =========================================================================
	-- 5. DRAPED FISHING NETS + PREMIUM ANCHOR + GRAND BARRELS & CRATES
	-- =========================================================================
	g:fillBox(11, 17, 7, 25, 17, 7, "netRope", false)
	g:fillBox(13, 16, 7, 23, 16, 7, "netDark", false)
	g:fillBox(15, 15, 7, 21, 15, 7, "netRope", false)
	for _, fl in ipairs({ { 12, 16, 8 }, { 18, 15, 8 }, { 24, 16, 8 } }) do
		g:set(fl[1], fl[2], fl[3], "cork")
	end

	-- Grand Barrels & Crates Storage (left & right wings!)
	drawBarrel(g, -24, 2, 3, 5, 1)  -- Far-left barrel #1
	drawBarrel(g, -20, -2, 3, 5, 1) -- Left wing barrel #2
	drawBarrel(g, 24, 2, 3, 6, 1)   -- Far-right storage barrel #3
	-- Braced wooden storage crates
	g:fillBox(-26, 3, -3, -23, 5, 0, "woodWarm", false)
	g:fillBox(22, 3, -3, 25, 6, 0, "woodWarm", false)
	g:fillBox(22, 6, -3, 25, 6, 0, "woodDark", false)

	-- Premium Heavy Cast-Iron Ship's Anchor + Lifebuoy beside the Grand Entrance Stairs!
	g:fillBox(9, 3, 9, 9, 10, 9, "ironDark", false)
	g:fillBox(7, 8, 9, 11, 8, 9, "ironLight", false)
	g:fillBox(8, 11, 9, 10, 11, 9, "gold", false) -- Gold-accented anchor crown ring!
	g:fillBox(7, 3, 9, 11, 3, 9, "ironDark", false)
	g:fillBox(7, 4, 9, 7, 5, 9, "ironLight", false)
	g:fillBox(11, 4, 9, 11, 5, 9, "ironLight", false)
	-- Corner Lifebuoy beside anchor
	g:fillBox(4, 5, 7, 6, 5, 7, "buoyRed", false)
	g:fillBox(4, 3, 7, 6, 3, 7, "buoyWhite", false)
	g:set(4, 4, 7, "buoyWhite")
	g:set(6, 4, 7, "buoyRed")

	-- Compile main MagicaVoxel architecture + Left Eave Night-Tide PointLight (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = theme.lightColor,
		lightOffset = Vector3.new(-11.4, 5.4, 2.2),
		lightRange = 22,
		lightDayBrightness = 0.18,
		lightNightBrightness = 0.85,
		tagAsRemodel = false,
	})

	-- Three additional Night-Tide warm PointLights (#2 Lighthouse Beacon, #3 Center Counter, #4 Grand Archway) = 4 total!
	addNightLanternLight(model, "LighthouseBeaconLight", Vector3.new(7.8, 13.65, -2.3), theme.lightColor, 28, 1.05, 0.18)
	addNightLanternLight(model, "CenterLanternLight", Vector3.new(-1.2, 4.0, 3.0), theme.lightColor, 20, 0.82, 0.18, true)
	addNightLanternLight(model, "GrandArchLight", Vector3.new(8.2, 4.2, 2.8), theme.lightColor, 20, 0.82, 0.18)

	-- =========================================================================
	-- 6. TRIPLE-LAYER BLUE & WHITE STRIPED LUXURY CANOPY (5 CLEAN SLOPED WINGS!)
	-- =========================================================================
	local canopyModel = Instance.new("Model")
	canopyModel.Name = "TripleLayerCanopy"
	canopyModel.Parent = model

	-- Layer 1: Upper-Left & Upper-Right flanking the Grand Ship Wheel & Lighthouse!
	buildSlopedCanopyWing(canopyModel, "UpperLeftWing", CFrame.new(-7.4, 7.65, -0.30), 5.6, 5.8, 5, 18, theme)
	buildSlopedCanopyWing(canopyModel, "UpperRightWing", CFrame.new(5.4, 7.85, -0.25), 6.2, 5.8, 5, 18, theme)
	-- Layer 2: Center Front Main Canopy over the max-area fish counter
	buildSlopedCanopyWing(canopyModel, "CenterMainCanopy", CFrame.new(-1.6, 6.25, 0.70), 9.6, 5.4, 7, 18, theme)
	-- Layer 3: Far-Left Lower Wing + Right Grand Archway Canopy
	buildSlopedCanopyWing(canopyModel, "LowerLeftWing", CFrame.new(-10.8, 6.45, 0.45), 3.6, 4.8, 3, 18, theme)
	buildSlopedCanopyWing(canopyModel, "RightArchCanopy", CFrame.new(10.0, 6.75, 0.45), 4.6, 5.2, 3, 18, theme)

	-- =========================================================================
	-- 7. PRESTIGE BLUE & GOLD BANNERS (4 FRONT + 1 GRAND ARCHWAY PRESTIGE BANNER!)
	-- =========================================================================
	local bannerModel = Instance.new("Model")
	bannerModel.Name = "DecorativeBanners"
	bannerModel.Parent = model
	local C_GOLD = Color3.fromRGB(242, 192, 58)

	local bannerSpecs = {
		{ x = -7.6, y = 5.45, z = 2.65, w = 1.05, h = 1.32 },
		{ x = -4.2, y = 4.45, z = 3.35, w = 1.15, h = 1.42 },
		{ x = -1.6, y = 4.45, z = 3.35, w = 1.15, h = 1.42 },
		{ x = 1.0,  y = 4.45, z = 3.35, w = 1.15, h = 1.42 },
		{ x = 9.4,  y = 4.95, z = 3.15, w = 1.22, h = 1.56 }, -- Prestige banner over Grand Archway!
	}
	for i, sp in ipairs(bannerSpecs) do
		local flag = makeSmoothPart({
			name = "PennantBanner_" .. tostring(i),
			size = Vector3.new(sp.w, sp.h, 0.08),
			cf = CFrame.new(sp.x, sp.y, sp.z),
			color = theme.awningA,
			parent = bannerModel,
		})
		makeSmoothPart({
			name = "BannerRod_" .. tostring(i),
			size = Vector3.new(sp.w + 0.16, 0.12, 0.12),
			cf = CFrame.new(sp.x, sp.y + sp.h * 0.5 + 0.04, sp.z),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = bannerModel,
		})
		local sg = Instance.new("SurfaceGui")
		sg.Name = "BannerFishGui"
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 70
		sg.LightInfluence = 0.2
		sg.Parent = flag

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningA
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 5
		stroke.Color = C_GOLD
		stroke.Transparency = 0.12
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = bg

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.84, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.08, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 8. LIGHTHOUSE TOWER + FLAGSHIP SAIL + GRAND WHEEL & 3 SEAGULLS + CHALKBOARD
	-- =========================================================================
	buildLighthouseAndFlagship(model, theme)
	buildLighthouseWheelAndSeagulls(model, theme)
	buildChalkboardMenu(model, theme, CFrame.new(2.2, -0.65, 3.65) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds the Sculpted Golden Marlin Arch Centerpiece (Lv.6 Oceanic Bazaar!)
local function buildMarlinArchCenterpiece(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.26)
	local pal: MagicaVoxelKit.VoxelPalette = {
		gold = { color = Color3.fromRGB(242, 190, 56), material = Enum.Material.Metal },
		goldDark = { color = Color3.fromRGB(178, 122, 34), material = Enum.Material.Metal },
		woodDark = { color = theme.woodDark },
		fishMain = { color = theme.fishMain },
		fishLight = { color = theme.fishLight },
		fishBelly = { color = theme.fishBelly },
		fishFin = { color = Color3.fromRGB(242, 190, 56), material = Enum.Material.Metal },
		aqua = { color = Color3.fromRGB(92, 242, 255), material = Enum.Material.Neon, nightLantern = true },
		eyeWhite = { color = Color3.fromRGB(248, 250, 254) },
		eyeDark = { color = Color3.fromRGB(16, 22, 34) },
	}

	-- 1. Gleaming Golden Crescent & Circular Ring Arch (radius ~9 voxels = 2.34 studs!)
	local cx, cy = 0, 9
	for dx = -10, 10 do
		for dy = -9, 10 do
			local d = math.sqrt(dx * dx + dy * dy)
			if d >= 7.0 and d <= 9.2 then
				local isOuter = d >= 8.2
				g:set(cx + dx, cy + dy, 0, if isOuter then "gold" else "goldDark")
				g:set(cx + dx, cy + dy, -1, "woodDark")
			end
		end
	end
	-- Dramatic upturned Golden Crescent Horn tips flanking the Marlin Arch!
	g:fillBox(-12, 7, 0, -10, 11, 0, "gold", false)
	g:fillBox(10, 7, 0, 12, 11, 0, "gold", false)
	g:set(0, 19, 0, "gold")
	g:set(0, 18, 1, "aqua") -- Glowing Aqua Keystone Gem atop the arch!

	-- 2. Heroic Sculpted 3D Blue-and-Gold Marlin leaping across the front of the Arch!
	for ix = -11, 10 do
		local t = (ix + 11) / 21
		local halfH = if t < 0.22
			then 0.9 + t * 9.0
			elseif t < 0.68 then 2.9 - (t - 0.22) * 1.6
			else math.max(0.8, 2.1 - (t - 0.68) * 3.8)
		local yCenter = cy + 0.8 + math.sin(t * math.pi) * 1.4
		for iy = math.floor(yCenter - halfH), math.ceil(yCenter + halfH) do
			local dy = (iy - yCenter) / math.max(0.5, halfH)
			local role = if dy > 0.25 then "fishMain" elseif dy > -0.25 then "fishLight" else "fishBelly"
			g:set(ix, iy, 1, role)
			g:set(ix, iy, 2, role)
		end
	end
	-- Long Golden Marlin Bill pointing left (-X)
	g:fillBox(-18, cy + 2, 2, -12, cy + 2, 2, "fishFin", false)
	-- Sweeping Marlin Sail Dorsal Fin + Golden Edge
	g:fillBox(-6, cy + 5, 2, 3, cy + 5, 2, "fishMain", false)
	g:fillBox(-4, cy + 6, 2, 2, cy + 6, 2, "fishFin", false)
	g:fillBox(-2, cy + 7, 2, 1, cy + 7, 2, "fishFin", false)
	-- Dramatic Forked Crescent Tail (+X)
	g:drawLine(10, cy + 1, 2, 14, cy + 5, 2, "fishMain", false)
	g:drawLine(11, cy + 1, 2, 15, cy + 5, 2, "fishFin", false)
	g:drawLine(10, cy + 1, 2, 14, cy - 3, 2, "fishMain", false)
	g:drawLine(11, cy + 1, 2, 15, cy - 3, 2, "fishFin", false)
	-- Expressive Marlin Eye
	g:set(-8, cy + 2, 2, "eyeWhite")
	g:set(-9, cy + 2, 2, "eyeDark")

	MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofMarlinArch",
		originCF = CFrame.new(-1.6, 10.15, 0.35) * CFrame.Angles(math.rad(6), 0, 0),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
end

-- Helper: builds the Aqua Beacon Lighthouse, Spire Mast, Billowing Cream Oceanic Sail,
-- Harpoon Crane, Sweeping Sail Canopies, Walkable 2-Story Floors/Stairs & Furnished Interior (Lv.6 Front + Rear!)
local function buildOceanicBazaarLandmarks(parent: Model, theme: TierTheme)
	local lm = Instance.new("Model")
	lm.Name = "OceanicBazaarLandmarks"
	lm.Parent = parent

	local C_BRASS = Color3.fromRGB(224, 174, 52)
	local C_STONE = Color3.fromRGB(158, 168, 186)
	local C_STONE_D = Color3.fromRGB(88, 98, 118)
	local C_AQUA = Color3.fromRGB(64, 214, 244)
	local C_PURPLE = Color3.fromRGB(86, 40, 138)
	local C_TEAL = Color3.fromRGB(26, 118, 148)
	local C_LEAF = Color3.fromRGB(68, 146, 52)

	local ROOF_LIFT = 3.0 -- Elevates the upper roof crown for a full walkable 2nd-floor observation deck!
	local FLOOR1_Y = -0.60
	local FLOOR2_Y = 5.75

	-- =========================================================================
	-- 0. WALKABLE 2-STORY STRUCTURAL FLOORS, SMOOTH STAIRCASE & FURNISHED INTERIOR!
	-- =========================================================================
	-- 1st-Floor Walkable Pier Deck (top surface exact Y = -0.60) + Smooth Entry Ramps + Counter-Only Collider!
	makeWalkablePart({
		name = "WalkableFloor_1F",
		size = Vector3.new(26.8, 0.95, 9.7),
		cf = CFrame.new(0, FLOOR1_Y - 0.475, -0.23),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	addSmoothEntryRamp(lm, "EntryRamp_FrontRight", Vector3.new(8.5, FLOOR_Y, 5.45), Vector3.new(0, 0, -1), 4.6, 0.95, 1.25)
	addSmoothEntryRamp(lm, "EntryRamp_Rear", Vector3.new(0, FLOOR_Y, -5.85), Vector3.new(0, 0, 1), 5.6, 0.95, 1.15)
	-- Solid collider covering ONLY the fish counter so players walk freely inside & behind it!
	makeWalkablePart({
		name = "CounterCollider",
		size = Vector3.new(11.3, 2.75, 4.35),
		cf = CFrame.new(-2.3, FLOOR1_Y + 1.375, 0.23),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})

	-- Walkable 2nd-Floor Observation Deck (3 flush timber slabs leaving open stairwell at X: +5.5..+8.3, Z: -2.9..+3.2!)
	local deckThick = 0.42
	local deckMidY = FLOOR2_Y - deckThick * 0.5
	makeWalkablePart({
		name = "WalkableFloor_2F",
		size = Vector3.new(16.5, deckThick, 8.2),
		cf = CFrame.new(-2.75, deckMidY, -0.90),
		color = theme.woodWarm,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_Landing",
		size = Vector3.new(5.3, deckThick, 2.1),
		cf = CFrame.new(8.15, deckMidY, -3.95),
		color = theme.woodWarm,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_EastBalcony",
		size = Vector3.new(2.5, deckThick, 6.1),
		cf = CFrame.new(9.55, deckMidY, 0.15),
		color = theme.woodWarm,
		parent = lm,
	})
	-- Gleaming brass fascia trim wrapping the 2nd-floor deck perimeter
	makeSmoothPart({ name = "Deck2F_FrontTrim", size = Vector3.new(22.0, 0.34, 0.28), cf = CFrame.new(-0.1, deckMidY, 3.25), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "Deck2F_RearTrim", size = Vector3.new(22.0, 0.34, 0.28), cf = CFrame.new(-0.1, deckMidY, -5.05), color = C_BRASS, material = Enum.Material.Metal, parent = lm })

	-- Walkable Interior Grand Staircase (Right Bay X = +6.9, climbing smoothly rearward from Z = +3.3 -> -2.9!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp",
		bottomCenter = Vector3.new(6.9, FLOOR1_Y, 3.3),
		climbDir = Vector3.new(0, 0, -1),
		width = 2.6,
		height = FLOOR2_Y - FLOOR1_Y,
		runLength = 6.2,
		numSteps = 8,
		stepColor = theme.woodLight,
		trimColor = C_BRASS,
		trimMaterial = Enum.Material.Metal,
	})

	-- Solid Waist-High 2nd-Floor Perimeter & Stairwell Safety Balustrades (CanCollide = true!)
	local rH = 2.05
	addWalkableRailing(lm, "Rail2F_Front", Vector3.new(-10.85, FLOOR2_Y, 3.05), Vector3.new(5.35, FLOOR2_Y, 3.05), rH, theme.woodDark, C_BRASS, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Left", Vector3.new(-10.85, FLOOR2_Y, -4.85), Vector3.new(-10.85, FLOOR2_Y, 3.05), rH, theme.woodDark, C_BRASS, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Rear", Vector3.new(-10.85, FLOOR2_Y, -4.85), Vector3.new(10.65, FLOOR2_Y, -4.85), rH, theme.woodDark, C_BRASS, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Right", Vector3.new(10.65, FLOOR2_Y, -4.85), Vector3.new(10.65, FLOOR2_Y, 3.05), rH, theme.woodDark, C_BRASS, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_StairGuard", Vector3.new(5.45, FLOOR2_Y, -2.85), Vector3.new(5.45, FLOOR2_Y, 3.05), rH, theme.woodDark, C_BRASS, Enum.Material.Metal)

	-- 4 Upper Carved Coral-Stone 2nd-Floor Columns supporting the elevated Sail Roof!
	for _, cp in ipairs({ { -9.8, 2.5 }, { 4.8, 2.5 }, { -9.8, -4.3 }, { 4.8, -4.3 } }) do
		makeSmoothPart({ name = "UpperOceanColumn", size = Vector3.new(0.88, 4.9, 0.88), cf = CFrame.new(cp[1], FLOOR2_Y + 2.45, cp[2]), color = C_STONE, parent = lm })
		makeSmoothPart({ name = "UpperOceanColCap", size = Vector3.new(1.06, 0.34, 1.06), cf = CFrame.new(cp[1], FLOOR2_Y + 4.75, cp[2]), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	end

	-- 1st-Floor Interior Furnishings: Brass Sea-Chart Navigator Table + Interior Aqua Chandelier!
	makeSmoothPart({ name = "SeaChartTableBase", size = Vector3.new(3.2, 1.55, 1.8), cf = CFrame.new(-5.4, FLOOR1_Y + 0.78, -2.7), color = theme.woodDark, parent = lm })
	local chartTop = makeSmoothPart({ name = "SeaChartTableTop", size = Vector3.new(3.6, 0.22, 2.1), cf = CFrame.new(-5.4, FLOOR1_Y + 1.62, -2.7), color = theme.woodLight, parent = lm })
	makeSmoothPart({ name = "SeaChartGlowingMap", size = Vector3.new(2.7, 0.06, 1.45), cf = CFrame.new(-5.4, FLOOR1_Y + 1.75, -2.7), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(chartTop, "InteriorProp")
	makeSmoothPart({ name = "NavigatorStool", size = Vector3.new(0.95, 1.05, 0.95), cf = CFrame.new(-5.4, FLOOR1_Y + 0.52, -1.25), color = theme.woodMid, parent = lm })
	-- Hanging 1F Interior Brass & Aqua Crystal Chandelier (LIVE gentle spin & hover!)
	makeSmoothPart({ name = "InteriorChandelierChain", size = Vector3.new(0.14, 1.15, 0.14), cf = CFrame.new(-1.8, FLOOR2_Y - 0.85, -2.4), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	local chandRig = Instance.new("Model")
	chandRig.Name = "InteriorChandelierRig"
	chandRig.Parent = lm
	local chRing = makeSmoothPart({ name = "InteriorChandelierRing", size = Vector3.new(0.18, 2.1, 2.1), cf = CFrame.new(-1.8, FLOOR2_Y - 1.45, -2.4) * CFrame.Angles(0, 0, math.rad(90)), color = C_BRASS, material = Enum.Material.Metal, parent = chandRig })
	chRing.Shape = Enum.PartType.Cylinder
	chandRig.PrimaryPart = chRing
	local chOrb = makeSmoothPart({ name = "InteriorChandelierOrb", size = Vector3.new(0.92, 0.92, 0.92), cf = CFrame.new(-1.8, FLOOR2_Y - 1.48, -2.4), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = chandRig })
	chOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(chOrb, "NightLantern")
	chOrb:SetAttribute("DayColor", C_AQUA)
	chandRig:SetAttribute("BobAmp", 0.08)
	chandRig:SetAttribute("BobSpeed", 1.4)
	chandRig:SetAttribute("SpinSpeed", 0.45)
	CollectionService:AddTag(chandRig, "StallFloatBob")

	-- Soft rising aqua mist billowing from the Rear Aqua Crystal Fountain!
	local rearMistHost = makeSmoothPart({
		name = "RearFountainMistHost",
		size = Vector3.new(1.4, 0.2, 1.4),
		cf = CFrame.new(0, 2.55, -3.7),
		color = C_AQUA,
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	local fMist = Instance.new("ParticleEmitter")
	fMist.Name = "FountainSplashMist"
	fMist.Color = ColorSequence.new(Color3.fromRGB(132, 232, 255), Color3.fromRGB(230, 248, 255))
	fMist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(0.6, 0.38), NumberSequenceKeypoint.new(1, 0) })
	fMist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 1) })
	fMist.Lifetime = NumberRange.new(0.7, 1.3)
	fMist.Rate = 8
	fMist.Speed = NumberRange.new(2.0, 3.8)
	fMist.Acceleration = Vector3.new(0, -5.8, 0)
	fMist.EmissionDirection = Enum.NormalId.Top
	fMist.SpreadAngle = Vector2.new(34, 34)
	fMist.LightEmission = 0.48
	fMist.Parent = rearMistHost

	-- 2nd-Floor Viewpoint Furnishings: Captain's Brass Helm, Harbor Spyglass Telescope & Aqua Lantern Pedestal!
	makeSmoothPart({ name = "HelmPedestal", size = Vector3.new(0.85, 2.1, 0.85), cf = CFrame.new(-1.6, FLOOR2_Y + 1.05, 1.9), color = theme.woodDark, parent = lm })
	local helmWheel = makeSmoothPart({ name = "CaptainBrassHelm", size = Vector3.new(0.24, 2.1, 2.1), cf = CFrame.new(-1.6, FLOOR2_Y + 2.25, 1.45) * CFrame.Angles(0, math.rad(90), 0), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	helmWheel.Shape = Enum.PartType.Cylinder
	makeSmoothPart({ name = "SpyglassStand", size = Vector3.new(0.32, 2.2, 0.32), cf = CFrame.new(-8.2, FLOOR2_Y + 1.1, 1.7), color = theme.woodDark, parent = lm })
	local spyTube = makeSmoothPart({ name = "HarborSpyglass", size = Vector3.new(2.2, 0.38, 0.38), cf = CFrame.new(-8.2, FLOOR2_Y + 2.35, 1.7) * CFrame.Angles(0, math.rad(90), math.rad(14)), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	spyTube.Shape = Enum.PartType.Cylinder
	makeSmoothPart({ name = "Deck2F_LanternPost", size = Vector3.new(0.55, 2.3, 0.55), cf = CFrame.new(-8.6, FLOOR2_Y + 1.15, -3.4), color = C_STONE_D, parent = lm })
	local d2Orb = makeSmoothPart({ name = "Deck2F_AquaLantern", size = Vector3.new(0.95, 0.95, 0.95), cf = CFrame.new(-8.6, FLOOR2_Y + 2.65, -3.4), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	d2Orb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(d2Orb, "NightLantern")
	d2Orb:SetAttribute("DayColor", C_AQUA)

	-- =========================================================================
	-- 1. AQUA BEACON LIGHTHOUSE TOWER (Right Landmark: X = +9.4, Z = -2.4, Grounded solidly on 2F Deck!)
	-- =========================================================================
	local lx, lz = 9.4, -2.4
	-- Carved Coral-Stone Base grounded flush onto 2nd-Floor Deck (Y = 5.75..12.95) & Brass Trim
	makeSmoothPart({ name = "AquaTowerBase", size = Vector3.new(3.9, 7.2, 3.9), cf = CFrame.new(lx, FLOOR2_Y + 3.6, lz), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "AquaTowerMid", size = Vector3.new(3.4, 2.2, 3.4), cf = CFrame.new(lx, 11.2 + ROOF_LIFT, lz), color = C_STONE, parent = lm })
	makeSmoothPart({ name = "AquaTowerBrassBand", size = Vector3.new(3.7, 0.32, 3.7), cf = CFrame.new(lx, 10.2 + ROOF_LIFT, lz), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	-- Circular Observation Gallery Balcony (visible from BOTH front & rear!)
	local gal = makeSmoothPart({ name = "AquaGalleryDeck", size = Vector3.new(0.40, 4.6, 4.6), cf = CFrame.new(lx, 12.45 + ROOF_LIFT, lz) * CFrame.Angles(0, 0, math.rad(90)), color = theme.woodDark, parent = lm })
	gal.Shape = Enum.PartType.Cylinder
	local gRail = makeSmoothPart({ name = "AquaGalleryRail", size = Vector3.new(0.26, 4.7, 4.7), cf = CFrame.new(lx, 13.15 + ROOF_LIFT, lz) * CFrame.Angles(0, 0, math.rad(90)), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	gRail.Shape = Enum.PartType.Cylinder

	-- Iconic 360° Glowing AQUA CRYSTAL BEACON ORB (NightLantern + LIVE gentle levitation & spin!) caged in Brass Arches!
	local aquaOrb = makeSmoothPart({
		name = "AquaBeaconOrb",
		size = Vector3.new(2.75, 2.75, 2.75),
		cf = CFrame.new(lx, 14.35 + ROOF_LIFT, lz),
		color = C_AQUA,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	aquaOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(aquaOrb, "NightLantern")
	aquaOrb:SetAttribute("DayColor", C_AQUA)
	aquaOrb:SetAttribute("BobAmp", 0.22)
	aquaOrb:SetAttribute("BobSpeed", 1.9)
	aquaOrb:SetAttribute("SpinSpeed", 0.65)
	CollectionService:AddTag(aquaOrb, "StallFloatBob")

	for _, ang in ipairs({ 0, 90 }) do
		makeSmoothPart({ name = "BeaconBrassCage", size = Vector3.new(3.05, 0.24, 0.24), cf = CFrame.new(lx, 14.35 + ROOF_LIFT, lz) * CFrame.Angles(0, math.rad(ang), 0), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	end
	-- Royal Navy & Brass Lighthouse Cap + Aqua Crystal Sparkles!
	local cap = makeSmoothPart({ name = "AquaTowerCap", size = Vector3.new(0.45, 3.3, 3.3), cf = CFrame.new(lx, 15.85 + ROOF_LIFT, lz) * CFrame.Angles(0, 0, math.rad(90)), color = theme.awningA, parent = lm })
	cap.Shape = Enum.PartType.Cylinder
	local spire = makeSmoothPart({ name = "AquaTowerSpire", size = Vector3.new(0.32, 1.45, 0.32), cf = CFrame.new(lx, 16.85 + ROOF_LIFT, lz), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "AquaBeaconSparkles"
	sp.Color = ColorSequence.new(C_AQUA, Color3.fromRGB(255, 255, 255))
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.30), NumberSequenceKeypoint.new(1, 0) })
	sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	sp.Lifetime = NumberRange.new(1.0, 1.8)
	sp.Rate = 8
	sp.Speed = NumberRange.new(1.0, 2.5)
	sp.SpreadAngle = Vector2.new(75, 75)
	sp.LightEmission = 0.95
	sp.Parent = spire

	-- Royal Purple Mythic Banner draped down front & rear of Aqua Beacon Tower!
	for _, zSide in ipairs({ 2.22, -2.26 }) do
		local pFlag = makeSmoothPart({ name = "RoyalPurpleBanner", size = Vector3.new(2.15, 3.1, 0.12), cf = CFrame.new(lx, 8.65 + ROOF_LIFT, lz + zSide), color = C_PURPLE, parent = lm })
		local sg = Instance.new("SurfaceGui")
		sg.Face = if zSide > 0 then Enum.NormalId.Back else Enum.NormalId.Front
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 60
		sg.LightInfluence = 0.2
		sg.Parent = pFlag
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = C_PURPLE
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local st = Instance.new("UIStroke")
		st.Thickness = 5
		st.Color = C_BRASS
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = bg
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.8, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.1, 0, 0.14, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "⚜️"
		lbl.TextColor3 = C_BRASS
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 2. TALL PURPLE-PENNANT SPIRE MAST + BILLOWING CREAM OCEANIC CREST SAIL (360°!)
	-- =========================================================================
	local mx, mz = 4.6, -2.5
	makeSmoothPart({ name = "SpireTowerBase", size = Vector3.new(2.2, 4.4, 2.2), cf = CFrame.new(mx, 10.6 + ROOF_LIFT, mz), color = theme.woodDark, parent = lm })
	makeSmoothPart({ name = "SpireMastPole", size = Vector3.new(0.45, 5.4, 0.45), cf = CFrame.new(mx, 15.2 + ROOF_LIFT, mz), color = theme.woodMid, parent = lm })
	local mastOrb = makeSmoothPart({ name = "SpireFinial", size = Vector3.new(0.76, 0.76, 0.76), cf = CFrame.new(mx, 18.0 + ROOF_LIFT, mz), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	mastOrb.Shape = Enum.PartType.Ball
	-- Royal Purple Swallowtail Pennant flying from Spire Summit!
	makeSmoothPart({ name = "PurpleSummitPennant", size = Vector3.new(3.2, 0.95, 0.10), cf = CFrame.new(mx + 1.65, 17.05 + ROOF_LIFT, mz) * CFrame.Angles(0, math.rad(-10), 0), color = C_PURPLE, parent = lm })

	-- Grand Billowing Enchanted Cream-Ivory Canvas Sail (Double-Sided Oceanic Crest visible Front & Rear!)
	local sail = makeSmoothPart({
		name = "OceanicPremiumSail",
		size = Vector3.new(6.4, 3.65, 0.16),
		cf = CFrame.new(1.15, 11.45 + ROOF_LIFT, -2.35) * CFrame.Angles(math.rad(-8), math.rad(-6), math.rad(10)),
		color = theme.awningB,
		parent = lm,
	})
	makeSmoothPart({ name = "SailTopYard", size = Vector3.new(6.8, 0.28, 0.28), cf = CFrame.new(1.15, 13.25 + ROOF_LIFT, -2.55) * CFrame.Angles(0, math.rad(-6), math.rad(10)), color = theme.woodDark, parent = lm })
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "OceanicSailCrest_" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 60
		sg.LightInfluence = 0.2
		sg.Parent = sail
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = theme.awningB
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local st = Instance.new("UIStroke")
		st.Thickness = 6
		st.Color = theme.awningA
		st.Transparency = 0.25
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = bg
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.76, 0, 0.76, 0)
		lbl.Position = UDim2.new(0.12, 0, 0.12, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🦈"
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 3. SWEEPING NAVY & ENCHANTED CREAM SAIL CANOPIES (360° 2ND-FLOOR ROOF!)
	-- =========================================================================
	local canopySpecs = {
		-- Main Front Pitched Sail Roof shading the 2nd-Floor Observation Deck cleanly!
		{ name = "FrontSailNavyL", size = Vector3.new(7.4, 0.28, 6.4), cf = CFrame.new(-4.8, 7.75 + ROOF_LIFT, 0.45) * CFrame.Angles(math.rad(18), 0, math.rad(4)), col = theme.awningA },
		{ name = "FrontSailCreamL", size = Vector3.new(4.8, 0.26, 4.8), cf = CFrame.new(-9.6, 6.65 + ROOF_LIFT, 0.85) * CFrame.Angles(math.rad(18), 0, math.rad(8)), col = theme.awningB },
		{ name = "FrontSailNavyR", size = Vector3.new(7.4, 0.28, 6.4), cf = CFrame.new(2.8, 7.80 + ROOF_LIFT, 0.40) * CFrame.Angles(math.rad(18), 0, math.rad(-4)), col = theme.awningA },
		{ name = "FrontSailCreamR", size = Vector3.new(4.8, 0.26, 4.8), cf = CFrame.new(7.6, 6.65 + ROOF_LIFT, 0.85) * CFrame.Angles(math.rad(18), 0, math.rad(-8)), col = theme.awningB },
		-- Rear Sloping Sail Roof covering the 2nd-Floor Rear Observation Deck & 1F Aqua Fountain!
		{ name = "RearSailNavy", size = Vector3.new(17.2, 0.28, 5.2), cf = CFrame.new(-0.8, 7.85 + ROOF_LIFT, -3.55) * CFrame.Angles(math.rad(-18), 0, 0), col = theme.awningA },
		{ name = "RearSailCreamTrim", size = Vector3.new(17.4, 0.26, 1.3), cf = CFrame.new(-0.8, 6.95 + ROOF_LIFT, -5.85) * CFrame.Angles(math.rad(-18), 0, 0), col = theme.awningB },
		-- Gleaming Brass Canopy Ridge & Front Curved Arch Trim
		{ name = "SailBrassRidge", size = Vector3.new(16.6, 0.34, 0.40), cf = CFrame.new(-0.8, 8.55 + ROOF_LIFT, -1.25), col = C_BRASS, mat = Enum.Material.Metal },
		{ name = "FrontArchBrassTrim", size = Vector3.new(10.8, 0.32, 0.32), cf = CFrame.new(-1.6, 5.85, 3.15), col = C_BRASS, mat = Enum.Material.Metal },
	}
	for _, cs in ipairs(canopySpecs) do
		makeSmoothPart({
			name = cs.name,
			size = cs.size,
			cf = cs.cf,
			color = cs.col,
			material = cs.mat,
			parent = lm,
		})
	end

	-- =========================================================================
	-- 4. LUXURY HARPOON CRANE & LIVE BREEZE-SWAYING HANGING FISH NET BASKET!
	-- =========================================================================
	makeSmoothPart({ name = "HarpoonCraneBoom", size = Vector3.new(5.4, 0.38, 0.38), cf = CFrame.new(-9.8, 11.45, 1.25) * CFrame.Angles(0, 0, math.rad(-26)), color = theme.woodDark, parent = lm })
	makeSmoothPart({ name = "LuxuryHarpoonBarrel", size = Vector3.new(2.8, 0.26, 0.26), cf = CFrame.new(-10.8, 12.85, 1.25) * CFrame.Angles(0, 0, math.rad(-32)), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "NetBasketRope", size = Vector3.new(0.14, 2.4, 0.14), cf = CFrame.new(-11.8, 11.0, 1.25), color = Color3.fromRGB(224, 196, 142), parent = lm })
	local basketRig = Instance.new("Model")
	basketRig.Name = "HarpoonBasketRig"
	basketRig.Parent = lm
	local basket = makeSmoothPart({ name = "HangingFishNetBasket", size = Vector3.new(1.85, 1.55, 1.85), cf = CFrame.new(-11.8, 9.15, 1.25), color = Color3.fromRGB(214, 184, 128), parent = basketRig })
	basket.Shape = Enum.PartType.Ball
	basketRig.PrimaryPart = basket
	local catchMound = makeSmoothPart({ name = "BasketSilverCatch", size = Vector3.new(1.45, 0.72, 1.45), cf = CFrame.new(-11.8, 9.55, 1.25), color = Color3.fromRGB(168, 212, 242), parent = basketRig })
	catchMound.Shape = Enum.PartType.Ball
	basketRig:SetAttribute("BobAmp", 0.10)
	basketRig:SetAttribute("BobSpeed", 1.55)
	basketRig:SetAttribute("SwayX", 0.22)
	CollectionService:AddTag(basketRig, "StallFloatBob")

	-- =========================================================================
	-- 5. LIVE BOBBING MOORED FRONT-LEFT SKIFF BOAT + REAR DUAL COASTAL PALMS!
	-- =========================================================================
	local boatCF = CFrame.new(-11.8, -1.25, 3.85) * CFrame.Angles(0, math.rad(16), 0)
	local skiffRig = Instance.new("Model")
	skiffRig.Name = "MooredSkiffRig"
	skiffRig.Parent = lm
	local skiffHull = makeSmoothPart({ name = "SkiffHull", size = Vector3.new(4.2, 0.78, 1.65), cf = boatCF, color = theme.woodMid, parent = skiffRig })
	skiffRig.PrimaryPart = skiffHull
	makeSmoothPart({ name = "SkiffTrim", size = Vector3.new(4.4, 0.20, 1.82), cf = boatCF * CFrame.new(0, 0.38, 0), color = C_BRASS, material = Enum.Material.Metal, parent = skiffRig })
	skiffRig:SetAttribute("BobAmp", 0.14)
	skiffRig:SetAttribute("BobSpeed", 1.65)
	skiffRig:SetAttribute("PitchAmp", 2.5)
	CollectionService:AddTag(skiffRig, "StallFloatBob")

	-- Rear Dual Coastal Palm Fronds flanking Back-Left & Back-Right of the Rear View!
	for _, side in ipairs({ -1, 1 }) do
		local px, pz = side * 11.4, -4.1
		makeSmoothPart({ name = "RearPalmTrunk", size = Vector3.new(0.42, 3.2, 0.42), cf = CFrame.new(px, 0.65, pz) * CFrame.Angles(0, 0, math.rad(-side * 10)), color = theme.woodMid, parent = lm })
		for _, rotY in ipairs({ 0, 72, 144, 216, 288 }) do
			makeSmoothPart({
				name = "RearPalmLeaf",
				size = Vector3.new(2.2, 0.20, 0.85),
				cf = CFrame.new(px + side * 0.25, 2.35, pz) * CFrame.Angles(0, math.rad(rotY), math.rad(22)),
				color = C_LEAF,
				parent = lm,
			})
		end
	end

	-- Center Front Teal Mythic Banner hanging inside main archway (3D sculpted brass-and-aqua diamond — zero missing glyph!)
	local mFlagCF = CFrame.new(2.15, 4.45, 2.95)
	makeSmoothPart({ name = "MythicAquaBanner", size = Vector3.new(1.35, 2.05, 0.10), cf = mFlagCF, color = C_TEAL, parent = lm })
	makeSmoothPart({ name = "MythicAquaBannerRod", size = Vector3.new(1.56, 0.14, 0.16), cf = mFlagCF * CFrame.new(0, 1.06, 0), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "MythicAquaBannerRim", size = Vector3.new(1.42, 0.12, 0.14), cf = mFlagCF * CFrame.new(0, -1.04, 0), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "MythicAquaBannerDiamond", size = Vector3.new(0.68, 0.68, 0.14), cf = mFlagCF * CFrame.new(0, 0.04, 0.03) * CFrame.Angles(0, 0, math.rad(45)), color = C_BRASS, material = Enum.Material.Metal, parent = lm })
	local mGem = makeSmoothPart({ name = "MythicAquaBannerGem", size = Vector3.new(0.40, 0.40, 0.16), cf = mFlagCF * CFrame.new(0, 0.04, 0.05) * CFrame.Angles(0, 0, math.rad(45)), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(mGem, "NightLantern")
	mGem:SetAttribute("DayColor", C_AQUA)
end

-- Level 6: Oceanic Bazaar (Mythic Craft — Full 360° Front + Rear View MagicaVoxel Landmark!)
local function buildOceanicBazaar(): Model
	local theme = LEVEL_THEMES[6]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv6"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Main Architecture Grid: V = 0.46 studs (native ~27.4w x ~10.8d Mythic Bazaar scale!)
	local g = MagicaVoxelKit.createGrid(0.46)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		stoneLight = { color = Color3.fromRGB(162, 172, 190) },
		stoneMid = { color = Color3.fromRGB(118, 130, 152) },
		stoneDark = { color = Color3.fromRGB(74, 84, 104) },
		brass = { color = Color3.fromRGB(224, 174, 52), material = Enum.Material.Metal },
		aquaCrystal = { color = Color3.fromRGB(64, 214, 244), material = Enum.Material.Neon, nightLantern = true },
		coralPink = { color = Color3.fromRGB(234, 86, 152) },
		coralViolet = { color = Color3.fromRGB(164, 82, 232) },
		rope = { color = Color3.fromRGB(224, 196, 144) },
		netRope = { color = Color3.fromRGB(216, 186, 130) },
		cork = { color = Color3.fromRGB(238, 128, 72) },
		iceBright = { color = Color3.fromRGB(234, 248, 255) },
		iceMid = { color = Color3.fromRGB(174, 224, 252) },
		ironDark = { color = Color3.fromRGB(44, 50, 64), material = Enum.Material.Metal },
		ironLight = { color = Color3.fromRGB(146, 158, 174), material = Enum.Material.Metal },
		fishCoral = { color = Color3.fromRGB(238, 98, 76) },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- Helper: draws a Mythic Carved Coral-Stone OCEAN PILLAR inlaid with glowing Aqua Crystal & Brass Caps!
	local function drawOceanPillar(px: number, pz: number, yTop: number)
		g:fillBox(px, 3, pz, px + 1, yTop, pz + 1, "stoneMid", false)
		g:fillBox(px, 3, pz, px + 1, 4, pz + 1, "stoneDark", false)
		g:fillBox(px, 5, pz, px + 1, 5, pz + 1, "brass", false)
		g:fillBox(px, yTop - 1, pz, px + 1, yTop - 1, pz + 1, "brass", false)
		g:fillBox(px, yTop, pz, px + 1, yTop, pz + 1, "stoneLight", false)
		-- Glowing vertical Aqua Crystal core inlaid down the pillar face!
		g:fillBox(px, 7, pz + 1, px, yTop - 3, pz + 1, "aquaCrystal", false)
		g:fillBox(px, 7, pz, px, yTop - 3, pz, "aquaCrystal", false)
	end

	-- =========================================================================
	-- 1. GRAND STONE-AND-TIMBER WATERFRONT DOCK (FRONT + REAR EXTENSION!)
	-- =========================================================================
	-- Grounded stone-and-timber foundation (iy = 0..1) + Front-Right Carved Stone Entrance Stairs!
	g:fillBox(-29, 0, -11, 29, 1, -10, "stoneDark", false)
	g:fillBox(-29, 0, 9, 29, 1, 10, "stoneDark", false)
	g:fillBox(-29, 0, -10, -28, 1, 9, "woodSeam", false)
	g:fillBox(28, 0, -10, 29, 1, 9, "woodSeam", false)
	-- Front-Right Carved Stone Grand Entrance Stairs (ix = +14..+23, iz = +10..+11)
	g:fillBox(14, 0, 11, 23, 1, 11, "stoneLight", false)
	g:fillBox(15, 1, 10, 22, 1, 10, "stoneMid", false)
	-- Rear Stone Entry Step behind the Aqua Fountain (Rear View!)
	g:fillBox(-6, 0, -12, 6, 1, -12, "stoneLight", false)

	-- Wide Planked Waterfront Pier Deck (iy = 2, X: -29..+29 -> 27.1 studs, Z: -11..+10 -> 10.1 studs)
	g:fillBox(-29, 2, -11, 29, 2, 10, "woodWarm", false)
	for _, sz in ipairs({ -8, -3, 2, 7 }) do
		g:fillBox(-28, 2, sz, 28, 2, sz, "woodSeam", false)
	end
	g:fillBox(-29, 2, -11, 29, 2, -11, "stoneDark", false)
	g:fillBox(-29, 2, 10, 29, 2, 10, "stoneDark", false)
	g:fillBox(-29, 2, -10, -29, 2, 9, "stoneDark", false)
	g:fillBox(29, 2, -10, 29, 2, 9, "stoneDark", false)

	-- Perimeter Stone-and-Brass Dock Bollards with Glowing Aqua Crystal Gems & Ropes!
	for _, bx in ipairs({ -28, -19, -9, 1, 11, 27 }) do
		g:fillBox(bx, 0, 9, bx + 1, 5, 10, "stoneMid", false)
		g:fillBox(bx, 6, 9, bx + 1, 6, 10, "brass", false)
	end
	-- Rear View perimeter corner stone bollards
	for _, bx in ipairs({ -28, -12, 10, 27 }) do
		g:fillBox(bx, 0, -11, bx + 1, 5, -10, "stoneMid", false)
		g:fillBox(bx, 6, -11, bx + 1, 6, -10, "brass", false)
	end
	g:fillBox(-26, 4, 10, -20, 4, 10, "rope", false)
	g:fillBox(-17, 4, 10, -10, 4, 10, "rope", false)
	g:fillBox(-7, 4, 10, 0, 4, 10, "rope", false)
	g:fillBox(3, 4, 10, 10, 4, 10, "rope", false)

	-- =========================================================================
	-- 2. MAX-AREA MYTHIC FISH DISPLAY COUNTER + CRUSHED ICE BED
	-- =========================================================================
	-- Counter spans ix: -17..+7, iz: -4..+5 -> crushed ice top at iy = 8 (local Y = +2.16)
	g:fillBox(-17, 3, -4, 7, 7, 5, "woodWarm", false)
	g:fillBox(-17, 5, 5, 7, 5, 5, "brass", false)
	g:fillBox(-17, 8, 5, 7, 8, 5, "woodLight", false)
	g:fillBox(-17, 8, -4, -17, 8, 5, "woodLight", false)
	g:fillBox(7, 8, -4, 7, 8, 5, "woodLight", false)
	g:fillBox(-17, 8, -4, 7, 9, -4, "woodLight", false)
	for _, bx in ipairs({ -17, -9, -1, 7 }) do
		g:fillBox(bx, 3, 5, bx, 8, 5, "woodDark", false)
	end
	g:fillBox(-16, 8, -3, 6, 8, 4, "iceBright", false)
	g:fillBox(-14, 8, -2, -5, 8, 2, "iceMid", false)
	g:fillBox(0, 8, -2, 5, 8, 3, "iceMid", false)

	-- =========================================================================
	-- 3. CARVED CORAL-STONE OCEAN PILLARS (FRONT BAY + REAR COLONNADE!)
	-- =========================================================================
	-- Front Ocean Pillars (far-left, inner-left, center-right, far-right)
	drawOceanPillar(-21, 5, 16)
	drawOceanPillar(9, 5, 16)
	drawOceanPillar(22, 5, 16)
	-- Rear Colonnade Ocean Pillars (clearly defining the Rear View open gallery!)
	drawOceanPillar(-21, -8, 16)
	drawOceanPillar(-9, -8, 16)
	drawOceanPillar(9, -8, 16)
	drawOceanPillar(22, -8, 16)

	-- Horizontal dark mahogany & brass roof tie-beams (front + rear!)
	g:fillBox(-26, 16, 5, 25, 16, 6, "woodDark", false)
	g:fillBox(-22, 16, -8, 24, 16, -7, "woodDark", false)

	-- Glowing Front Keystone Aqua Medallion + Hanging Row of Market Fish!
	g:fillBox(-4, 13, 6, -2, 15, 6, "brass", false)
	g:set(-3, 14, 6, "aquaCrystal")
	for _, fx in ipairs({ -11, -8, -5, -1, 2 }) do
		local fCol = if (fx % 2 == 0) then "fishCoral" else "ironLight"
		g:fillBox(fx, 10, 5, fx, 12, 5, fCol, false)
	end

	-- =========================================================================
	-- 4. REAR VIEW CENTERPIECE: AQUA CRYSTAL FOUNTAIN / FISH PREP PEDESTAL!
	-- =========================================================================
	-- Centered cleanly on the Rear Pier Terrace (ix = -3..+3, iz = -10..-6)!
	g:fillBox(-3, 3, -10, 3, 4, -6, "stoneDark", false)
	g:fillBox(-2, 5, -9, 2, 5, -7, "brass", false)
	g:fillBox(-2, 6, -9, 2, 7, -7, "stoneLight", false)
	g:fillBox(-1, 8, -8, 1, 9, -8, "aquaCrystal", false) -- Glowing Rear Aqua Crystal Fountain Orb!

	-- =========================================================================
	-- 5. GRAND HANGING LANTERNS (FRONT + REAR VIEW!) & DRAPED RED-CORK NETS
	-- =========================================================================
	drawHangingLantern(g, -25, 5, 16, 12) -- Front Far-Left Grand Lantern
	drawHangingLantern(g, 8, 7, 16, 11)   -- Front Center-Right Arch Lantern
	drawHangingLantern(g, 24, 6, 16, 12)  -- Front Far-Right Lantern
	drawHangingLantern(g, -15, -8, 16, 12) -- Rear-Left Colonnade Lantern (Rear View!)
	drawHangingLantern(g, 15, -8, 16, 12)  -- Rear-Right Colonnade Lantern (Rear View!)

	-- Sweeping draped fishing nets with vibrant red-orange cork floats (left & right!)
	g:fillBox(-19, 14, 7, -11, 14, 7, "netRope", false)
	g:fillBox(-17, 13, 7, -13, 13, 7, "cork", false)
	g:fillBox(13, 14, 7, 22, 14, 7, "netRope", false)
	g:fillBox(15, 13, 7, 20, 13, 7, "cork", false)

	-- =========================================================================
	-- 6. VIBRANT CORAL PLANTERS, BARRELS, CRATES & HEAVY ANCHOR (FRONT + REAR!)
	-- =========================================================================
	-- Vibrant Magenta & Violet Reef Corals blooming in carved stone planters!
	g:fillBox(-25, 3, 5, -23, 4, 7, "stoneDark", false)
	g:fillBox(-25, 5, 5, -23, 6, 7, "coralPink", false)
	g:fillBox(3, 3, 7, 5, 4, 8, "stoneDark", false)
	g:fillBox(3, 5, 7, 5, 6, 8, "coralPink", false)
	g:fillBox(20, 3, 6, 22, 4, 8, "stoneDark", false)
	g:fillBox(20, 5, 6, 22, 7, 8, "coralViolet", false)
	-- Rear View Coral Planters flanking Rear Fountain!
	g:fillBox(-8, 3, -10, -6, 4, -9, "stoneDark", false)
	g:fillBox(-8, 5, -10, -6, 6, -9, "coralPink", false)
	g:fillBox(6, 3, -10, 8, 4, -9, "stoneDark", false)
	g:fillBox(6, 5, -10, 8, 6, -9, "coralViolet", false)

	-- Grand Oak Barrels & Crates Storage (kept on outer bays so the right interior staircase bay stays wide open!)
	drawBarrel(g, -24, 1, 3, 5, 1)
	drawBarrel(g, 25, 1, 3, 5, 1)
	g:fillBox(24, 3, -4, 27, 5, -1, "woodWarm", false)
	g:fillBox(24, 5, -4, 27, 5, -1, "brass", false)

	-- Heavy Cast-Iron Ship's Anchor at Front-Right Entrance
	g:fillBox(9, 3, 9, 9, 9, 9, "ironDark", false)
	g:fillBox(7, 7, 9, 11, 7, 9, "ironLight", false)
	g:fillBox(8, 10, 9, 10, 10, 9, "brass", false)
	g:fillBox(7, 3, 9, 11, 3, 9, "ironDark", false)
	g:fillBox(7, 4, 9, 7, 5, 9, "ironLight", false)
	g:fillBox(11, 4, 9, 11, 5, 9, "ironLight", false)

	-- Compile main MagicaVoxel architecture + Warm Left Lantern PointLight (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(242, 194, 96),
		lightOffset = Vector3.new(-11.5, 5.6, 2.3),
		lightRange = 18,
		lightDayBrightness = 0.14,
		lightNightBrightness = 0.56,
		tagAsRemodel = false,
	})

	-- Four additional Night-Tide PointLights: Aqua Beacon (#2), Front Arch (#3), Rear Aqua Fountain (#4), 1F Interior Chandelier (#5)!
	-- Balanced additive sum (2.85) with tight ranges & deck shadows for rich Night-Tide contrast and zero patio blowout!
	addNightLanternLight(model, "AquaBeaconLight", Vector3.new(9.4, 17.35, -2.4), Color3.fromRGB(68, 214, 246), 28, 0.75, 0.14)
	addNightLanternLight(model, "FrontArchLight", Vector3.new(-1.0, 5.2, 3.0), Color3.fromRGB(82, 206, 242), 16, 0.48, 0.12, true)
	addNightLanternLight(model, "RearFountainLight", Vector3.new(0, 3.8, -3.9), Color3.fromRGB(64, 212, 246), 17, 0.54, 0.12, true)
	addNightLanternLight(model, "InteriorChandelierLight", Vector3.new(-1.8, 4.4, -2.4), Color3.fromRGB(118, 202, 244), 16, 0.52, 0.12, true)

	-- Build Landmarks (Aqua Beacon Tower, Billowing Oceanic Sail, Harpoon Crane, Sweeping Canopies, Rear Palms!)
	buildOceanicBazaarLandmarks(model, theme)
	-- Build Fine-Detail Golden Marlin Arch Centerpiece!
	buildMarlinArchCenterpiece(model, theme)
	-- Chalkboard Menu beside Front-Right Entry
	buildChalkboardMenu(model, theme, CFrame.new(3.6, -0.60, 3.85) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds the Colossal Sculpted 3D Celestial Sapphire Whale soaring atop Level 7!
local function buildCelestialWhaleSculpture(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.36)
	local pal: MagicaVoxelKit.VoxelPalette = {
		whaleDeep = { color = Color3.fromRGB(22, 82, 198) },
		whaleMid = { color = Color3.fromRGB(46, 154, 244) },
		whaleAqua = { color = Color3.fromRGB(102, 238, 255), material = Enum.Material.Neon, nightLantern = true },
		whaleBelly = { color = Color3.fromRGB(220, 242, 255) },
		gold = { color = Color3.fromRGB(246, 198, 66), material = Enum.Material.Metal },
		eyeGlow = { color = Color3.fromRGB(255, 246, 186), material = Enum.Material.Neon, nightLantern = true },
	}

	-- Sweeping majestic whale torso spanning ix = -19 (head/brow facing front-left) -> +19 (tail fluke)
	-- Uses clean horizontal/vertical bands for ultra-lean greedy-merged voxel part counts!
	for ix = -19, 14 do
		local t = (ix + 19) / 33 -- 0 = snout, 1 = tail peduncle
		local archY = math.sin(t * math.pi) * 3.4 - t * 2.2
		local halfH = if t < 0.16
			then 1.2 + t * 14.5
			elseif t < 0.58 then 3.5 - (t - 0.16) * 1.4
			else math.max(0.7, 2.9 - (t - 0.58) * 5.2)
		local halfZ = math.max(0.8, halfH * 0.72)

		local yLo = math.floor(archY - halfH)
		local yHi = math.ceil(archY + halfH)
		local zR = math.max(1, math.floor(halfZ + 0.5))

		for iy = yLo, yHi do
			local dy = (iy - archY) / math.max(0.6, halfH)
			local role = if dy > 0.30
				then "whaleDeep"
				elseif dy > -0.22 then "whaleMid"
				else "whaleBelly"
			g:fillBox(ix, iy, -zR, ix, iy, zR, role, false)
		end

		-- Glowing bioluminescent celestial stripe along both upper flanks (every 3 voxels for crisp constellation look!)
		if ix >= -12 and ix <= 10 and (ix % 3 == 0) then
			local sy = math.floor(archY + halfH * 0.18)
			g:set(ix, sy, zR, "whaleAqua")
			g:set(ix, sy, -zR, "whaleAqua")
		end
	end

	-- Expressive glowing eyes on both sides of the whale's head
	g:set(-13, 1, 2, "eyeGlow")
	g:set(-13, 1, -2, "eyeGlow")

	-- Curved Dorsal Fin cresting the whale's back
	g:fillBox(-2, 6, 0, 3, 7, 0, "whaleDeep", false)
	g:fillBox(0, 8, 0, 3, 8, 0, "whaleAqua", false)

	-- Sweeping Pectoral Flippers (Front +Z and Back -Z wings!)
	g:fillBox(-11, -1, 3, -5, -1, 5, "whaleMid", false)
	g:fillBox(-9, -2, 5, -4, -2, 7, "whaleAqua", false)
	g:fillBox(-11, -1, -5, -5, -1, -3, "whaleMid", false)
	g:fillBox(-9, -2, -7, -4, -2, -5, "whaleAqua", false)

	-- Dramatic Forked Horizontal Tail Flukes (+X)
	g:fillBox(14, -2, -2, 16, -2, 2, "whaleMid", false)
	g:fillBox(16, -2, -6, 19, -2, -1, "whaleDeep", false)
	g:fillBox(16, -2, 1, 19, -2, 6, "whaleDeep", false)
	g:fillBox(18, -2, -7, 20, -2, -4, "whaleAqua", false)
	g:fillBox(18, -2, 4, 20, -2, 7, "whaleAqua", false)

	-- Ornate Golden Crown Crest on brow
	g:fillBox(-15, 4, -1, -12, 4, 1, "gold", false)

	local whaleOriginCF = CFrame.new(-1.2, 16.6, -1.0) * CFrame.Angles(math.rad(6), math.rad(14), math.rad(-8))
	local whaleModel = MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofCelestialWhale",
		originCF = whaleOriginCF,
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
	if whaleModel then
		local piv = makeSmoothPart({
			name = "CelestialWhaleFloatPivot",
			size = Vector3.new(0.3, 0.3, 0.3),
			cf = whaleOriginCF,
			color = Color3.fromRGB(255, 255, 255),
			transparency = 1,
			castShadow = false,
			parent = whaleModel,
		})
		whaleModel.PrimaryPart = piv
		whaleModel:SetAttribute("BobAmp", 0.42)
		whaleModel:SetAttribute("BobSpeed", 1.35)
		whaleModel:SetAttribute("PitchAmp", 3.5)
		CollectionService:AddTag(whaleModel, "StallFloatBob")
	end
end

-- Helper: builds Level 7's Translucent Glass Coral Aquarium Dome, Golden Astrolabe Rings,
-- Aqua Crystal Spire, 4 Floating Jellyfish Lanterns, Left Grand Sail Canopy, Rear Vaulted Dome,
-- Twin Trident Banners, Waterfalls, Moored Royal Skiff, and Walkable 2-Story Interior!
local function buildCelestialSanctuaryLandmarks(parent: Model, theme: TierTheme)
	local lm = Instance.new("Model")
	lm.Name = "CelestialSanctuaryLandmarks"
	lm.Parent = parent

	local C_GOLD = Color3.fromRGB(234, 184, 58)
	local C_PEARL = Color3.fromRGB(190, 198, 220)
	local C_STONE = Color3.fromRGB(146, 156, 184)
	local C_STONE_D = Color3.fromRGB(78, 88, 116)
	local C_AQUA = Color3.fromRGB(68, 218, 248)
	local C_WATER = Color3.fromRGB(26, 158, 216)
	local C_VIOLET = Color3.fromRGB(102, 48, 178)
	local C_VIOLET_L = Color3.fromRGB(156, 98, 236)
	local C_CORAL_P = Color3.fromRGB(232, 86, 152)
	local C_CORAL_O = Color3.fromRGB(242, 134, 74)

	local FLOOR1_Y = -0.55
	local FLOOR2_Y = 6.15

	-- =========================================================================
	-- 0. WALKABLE 2-STORY STRUCTURAL FLOORS, SMOOTH STAIRCASE & SANCTUARY INTERIOR!
	-- =========================================================================
	-- Walkable 1st-Floor Ocean Terrace (top surface exact Y = -0.55) + Front-Right & Rear Entry Ramps!
	makeWalkablePart({
		name = "WalkableFloor_1F",
		size = Vector3.new(29.2, 1.00, 11.4),
		cf = CFrame.new(0, FLOOR1_Y - 0.50, -0.24),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	addSmoothEntryRamp(lm, "EntryRamp_FrontRight", Vector3.new(9.1, FLOOR_Y, 6.25), Vector3.new(0, 0, -1), 5.0, 1.00, 1.35)
	addSmoothEntryRamp(lm, "EntryRamp_Rear", Vector3.new(0, FLOOR_Y, -6.55), Vector3.new(0, 0, 1), 6.8, 1.00, 1.30)
	-- Solid collider covering ONLY the luxury crushed-ice display counter
	makeWalkablePart({
		name = "CounterCollider",
		size = Vector3.new(12.2, 2.88, 4.55),
		cf = CFrame.new(-2.6, FLOOR1_Y + 1.44, 0.24),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})

	-- Walkable 2nd-Floor Observation Terrace (3 flush pearl-and-timber slabs around open stairwell X: +5.9..+8.9, Z: -3.2..+3.5!)
	local deckThick = 0.44
	local deckMidY = FLOOR2_Y - deckThick * 0.5
	makeWalkablePart({
		name = "WalkableFloor_2F",
		size = Vector3.new(18.6, deckThick, 9.2),
		cf = CFrame.new(-3.4, deckMidY, -0.95),
		color = C_PEARL,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_Landing",
		size = Vector3.new(6.3, deckThick, 2.35),
		cf = CFrame.new(9.05, deckMidY, -4.38),
		color = C_PEARL,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_EastBalcony",
		size = Vector3.new(3.3, deckThick, 6.85),
		cf = CFrame.new(10.55, deckMidY, 0.22),
		color = C_PEARL,
		parent = lm,
	})
	-- Gleaming Divine Gold Fascia Trim wrapping Front & Rear of the 2nd-Floor Terrace!
	makeSmoothPart({ name = "Terrace2F_GoldFront", size = Vector3.new(25.2, 0.36, 0.32), cf = CFrame.new(-0.2, deckMidY, 3.70), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "Terrace2F_GoldRear", size = Vector3.new(25.2, 0.36, 0.32), cf = CFrame.new(-0.2, deckMidY, -5.60), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- Walkable Grand Interior Staircase (Right Sanctuary Bay X = +7.4, climbing rearward Z = +3.5 -> -3.2!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp",
		bottomCenter = Vector3.new(7.4, FLOOR1_Y, 3.5),
		climbDir = Vector3.new(0, 0, -1),
		width = 2.8,
		height = FLOOR2_Y - FLOOR1_Y,
		runLength = 6.7,
		numSteps = 9,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})

	-- Solid Waist-High 2nd-Floor Golden Celestial Balustrades (CanCollide = true!)
	local rH = 2.15
	addWalkableRailing(lm, "Rail2F_Front", Vector3.new(-12.55, FLOOR2_Y, 3.48), Vector3.new(5.75, FLOOR2_Y, 3.48), rH, C_STONE, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Left", Vector3.new(-12.55, FLOOR2_Y, -5.40), Vector3.new(-12.55, FLOOR2_Y, 3.48), rH, C_STONE, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Rear", Vector3.new(-12.55, FLOOR2_Y, -5.40), Vector3.new(12.05, FLOOR2_Y, -5.40), rH, C_STONE, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Right", Vector3.new(12.05, FLOOR2_Y, -5.40), Vector3.new(12.05, FLOOR2_Y, 3.48), rH, C_STONE, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_StairGuard", Vector3.new(5.85, FLOOR2_Y, -3.15), Vector3.new(5.85, FLOOR2_Y, 3.48), rH, C_STONE, C_GOLD, Enum.Material.Metal)

	-- 1st-Floor Furnished Sanctuary Interior: Glowing Aqua Floor Mosaic, Celestial Merchant Altar, Treasure Chest & Jellyfish Chandelier!
	makeSmoothPart({ name = "SanctuaryFloorMosaic", size = Vector3.new(11.6, 0.08, 3.2), cf = CFrame.new(-2.0, FLOOR1_Y + 0.04, -3.55), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "SanctuaryMosaicGlow", size = Vector3.new(9.8, 0.09, 1.6), cf = CFrame.new(-2.0, FLOOR1_Y + 0.05, -3.55), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	-- Celestial Pearl & Gold Merchant Altar (rear-left interior)
	makeSmoothPart({ name = "MerchantAltarBase", size = Vector3.new(3.6, 1.65, 1.75), cf = CFrame.new(-6.6, FLOOR1_Y + 0.82, -3.4), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "MerchantAltarTop", size = Vector3.new(3.9, 0.24, 2.0), cf = CFrame.new(-6.6, FLOOR1_Y + 1.72, -3.4), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local altarOrb = makeSmoothPart({ name = "AltarPearlOrb", size = Vector3.new(1.05, 1.05, 1.05), cf = CFrame.new(-6.6, FLOOR1_Y + 2.38, -3.4), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	altarOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(altarOrb, "NightLantern")
	altarOrb:SetAttribute("DayColor", C_AQUA)
	-- Sunken-Gold Treasure Chest (inside rear-right sanctuary near stairs)
	makeSmoothPart({ name = "SanctuaryChestBase", size = Vector3.new(2.2, 1.25, 1.5), cf = CFrame.new(3.6, FLOOR1_Y + 0.62, -3.6), color = theme.woodDark, parent = lm })
	makeSmoothPart({ name = "SanctuaryChestGold", size = Vector3.new(2.3, 0.34, 1.6), cf = CFrame.new(3.6, FLOOR1_Y + 1.28, -3.6), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	-- Hanging 1st-Floor Interior Jellyfish Chandelier!
	drawJellyfishLantern(lm, "InteriorJellyfishChandelier", Vector3.new(-1.8, FLOOR2_Y - 1.35, -3.1), C_VIOLET_L, C_AQUA, 0.78)

	-- =========================================================================
	-- 1. ICONIC CENTERPIECE: TRANSLUCENT GLASS CORAL AQUARIUM DOME (2F VIEWPOINT!)
	-- =========================================================================
	local dx, dy, dz = -1.6, FLOOR2_Y, 0.35
	-- Carved Coral-Stone & Gold Plinth Ring (solid collider so players walk cleanly around the dome!)
	local domeBase = makeWalkablePart({
		name = "AquariumDomeBase",
		size = Vector3.new(0.85, 8.2, 8.2),
		cf = CFrame.new(dx, dy + 0.42, dz) * CFrame.Angles(0, 0, math.rad(90)),
		color = C_STONE_D,
		parent = lm,
	})
	domeBase.Shape = Enum.PartType.Cylinder
	local domeGoldRim = makeSmoothPart({
		name = "AquariumDomeGoldRim",
		size = Vector3.new(0.32, 8.5, 8.5),
		cf = CFrame.new(dx, dy + 0.92, dz) * CFrame.Angles(0, 0, math.rad(90)),
		color = C_GOLD,
		material = Enum.Material.Metal,
		parent = lm,
	})
	domeGoldRim.Shape = Enum.PartType.Cylinder
	-- Invisible solid dome cylinder collider
	local domeCol = makeWalkablePart({
		name = "AquariumDomeCollider",
		size = Vector3.new(4.2, 7.6, 7.6),
		cf = CFrame.new(dx, dy + 2.8, dz) * CFrame.Angles(0, 0, math.rad(90)),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	domeCol.Shape = Enum.PartType.Cylinder

	-- Translucent Curved Ocean Glass Dome + Glowing Cyan Water Core!
	local glassDome = makeSmoothPart({
		name = "AquariumGlassDome",
		size = Vector3.new(7.6, 6.8, 7.6),
		cf = CFrame.new(dx, dy + 2.25, dz),
		color = Color3.fromRGB(118, 224, 255),
		material = Enum.Material.Glass,
		transparency = 0.56,
		castShadow = false,
		parent = lm,
	})
	glassDome.Shape = Enum.PartType.Ball
	local waterCore = makeSmoothPart({
		name = "AquariumWaterCore",
		size = Vector3.new(6.8, 5.4, 6.8),
		cf = CFrame.new(dx, dy + 2.05, dz),
		color = C_WATER,
		material = Enum.Material.Glass,
		transparency = 0.68,
		castShadow = false,
		parent = lm,
	})
	waterCore.Shape = Enum.PartType.Ball

	-- Underwater Reef Coral Clusters & 4 Glowing Miniature Reef Fish Swimming Inside the Dome!
	local reefSpecs = {
		{ off = Vector3.new(-1.6, 1.35, 0.8), sz = Vector3.new(1.2, 1.5, 1.0), col = C_CORAL_P },
		{ off = Vector3.new( 1.4, 1.45, -0.6), sz = Vector3.new(1.3, 1.7, 1.1), col = C_VIOLET_L },
		{ off = Vector3.new( 0.0, 1.25, 1.5), sz = Vector3.new(1.5, 1.2, 1.0), col = C_CORAL_O },
		{ off = Vector3.new(-0.4, 1.55, -1.4), sz = Vector3.new(1.2, 1.9, 1.1), col = C_CORAL_P },
	}
	for i, rs in ipairs(reefSpecs) do
		makeSmoothPart({ name = "DomeReefCoral_" .. tostring(i), size = rs.sz, cf = CFrame.new(Vector3.new(dx, dy, dz) + rs.off), color = rs.col, parent = lm })
	end
	local domeFishSpecs = {
		{ off = Vector3.new(-1.5, 2.8,  1.2), rot = 24,  col = C_AQUA },
		{ off = Vector3.new( 1.6, 3.4,  0.9), rot = -35, col = C_GOLD },
		{ off = Vector3.new(-0.4, 3.8, -0.8), rot = 155, col = C_CORAL_P },
		{ off = Vector3.new( 0.8, 2.4, -1.5), rot = 118, col = C_AQUA },
	}
	for i, fs in ipairs(domeFishSpecs) do
		local df = makeSmoothPart({
			name = "DomeSwimFish_" .. tostring(i),
			size = Vector3.new(1.15, 0.42, 0.34),
			cf = CFrame.new(Vector3.new(dx, dy, dz) + fs.off) * CFrame.Angles(0, math.rad(fs.rot), 0),
			color = fs.col,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = lm,
		})
		CollectionService:AddTag(df, "NightLantern")
		df:SetAttribute("DayColor", fs.col)
		df:SetAttribute("BobAmp", 0.22)
		df:SetAttribute("BobSpeed", 1.70 + i * 0.22)
		df:SetAttribute("SwayX", 0.72)
		CollectionService:AddTag(df, "StallFloatBob")
	end

	-- Ornate OPEN Hollow Golden Arch Frame & Aqua Diamond Jewel framing the Front Glass Aquarium Dome!
	local archRad = 4.05
	local archCenter = Vector3.new(dx, dy + 2.15, dz + 3.15)
	for seg = 0, 7 do
		local a0 = (seg / 8) * math.pi
		local a1 = ((seg + 1) / 8) * math.pi
		local p0 = archCenter + Vector3.new(math.cos(a0) * archRad, math.sin(a0) * archRad, 0)
		local p1 = archCenter + Vector3.new(math.cos(a1) * archRad, math.sin(a1) * archRad, 0)
		local mid = (p0 + p1) * 0.5
		local segLen = (p1 - p0).Magnitude + 0.16
		makeSmoothPart({
			name = "AquariumFrontGoldArch_" .. tostring(seg + 1),
			size = Vector3.new(0.42, 0.42, segLen),
			cf = CFrame.lookAt(mid, p1),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = lm,
		})
	end
	local crestJewel = makeSmoothPart({
		name = "DomeCrestAquaJewel",
		size = Vector3.new(1.55, 1.55, 0.72),
		cf = CFrame.new(dx, dy + 6.45, dz + 3.25) * CFrame.Angles(0, 0, math.rad(45)),
		color = C_AQUA,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	CollectionService:AddTag(crestJewel, "NightLantern")
	crestJewel:SetAttribute("DayColor", C_AQUA)

	-- =========================================================================
	-- 2. LIVE COUNTER-ROTATING GOLDEN ASTROLABE ORBITAL RINGS ENCIRCLING THE CELESTIAL WHALE!
	-- =========================================================================
	local whaleCenter = Vector3.new(-1.2, 16.8, -1.0)
	for idx, spec in ipairs({ { 18, 12, -16, 6.8, 0.55 }, { -22, -18, 22, 5.6, -0.78 } }) do
		local ringCF = CFrame.new(whaleCenter) * CFrame.Angles(math.rad(spec[1]), math.rad(spec[2]), math.rad(spec[3]))
		local rad = spec[4]
		local ringModel = Instance.new("Model")
		ringModel.Name = "AstrolabeRingModel_" .. tostring(idx)
		ringModel.Parent = lm
		local ringPivot = makeSmoothPart({
			name = "AstrolabeRingPivot_" .. tostring(idx),
			size = Vector3.new(0.3, 0.3, 0.3),
			cf = ringCF,
			color = C_GOLD,
			transparency = 1,
			castShadow = false,
			parent = ringModel,
		})
		ringModel.PrimaryPart = ringPivot
		-- Build crisp 12-segment octagonal-smooth golden orbital ring (only 12 slim parts per ring!)
		for seg = 0, 11 do
			local a0 = (seg / 12) * math.pi * 2
			local a1 = ((seg + 1) / 12) * math.pi * 2
			local p0 = Vector3.new(math.cos(a0) * rad, 0, math.sin(a0) * rad)
			local p1 = Vector3.new(math.cos(a1) * rad, 0, math.sin(a1) * rad)
			local segMid = (p0 + p1) * 0.5
			local segLen = (p1 - p0).Magnitude + 0.14
			makeSmoothPart({
				name = "AstrolabeRing_" .. tostring(idx),
				size = Vector3.new(0.28, 0.28, segLen),
				cf = ringCF * CFrame.lookAt(segMid, p1),
				color = C_GOLD,
				material = Enum.Material.Metal,
				parent = ringModel,
			})
			if seg % 4 == 0 then
				local starNode = makeSmoothPart({
					name = "AstrolabeStarGem",
					size = Vector3.new(0.72, 0.72, 0.72),
					cf = ringCF * CFrame.new(p0),
					color = C_AQUA,
					material = Enum.Material.Neon,
					castShadow = false,
					parent = ringModel,
				})
				starNode.Shape = Enum.PartType.Ball
				CollectionService:AddTag(starNode, "NightLantern")
				starNode:SetAttribute("DayColor", C_AQUA)
			end
		end
		ringModel:SetAttribute("SpinSpeed", spec[5])
		CollectionService:AddTag(ringModel, "StallOrbitalRing")
	end

	-- =========================================================================
	-- 3. AQUA CRYSTAL SPIRE (LIGHTHOUSE BEACON TOWER: X = +10.2, Z = -2.2, Grounded flush on 2F Deck!)
	-- =========================================================================
	local sx, sz = 10.2, -2.2
	makeSmoothPart({ name = "SpireTowerLower", size = Vector3.new(3.9, 6.8, 3.9), cf = CFrame.new(sx, FLOOR2_Y + 3.4, sz), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "SpireTowerMid", size = Vector3.new(3.4, 3.2, 3.4), cf = CFrame.new(sx, 14.5, sz), color = C_PEARL, parent = lm })
	makeSmoothPart({ name = "SpireTowerGoldRing", size = Vector3.new(3.8, 0.36, 3.8), cf = CFrame.new(sx, 13.0, sz), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local spGal = makeSmoothPart({ name = "SpireGallery", size = Vector3.new(0.42, 4.8, 4.8), cf = CFrame.new(sx, 16.3, sz) * CFrame.Angles(0, 0, math.rad(90)), color = C_VIOLET, parent = lm })
	spGal.Shape = Enum.PartType.Cylinder
	local spRail = makeSmoothPart({ name = "SpireGalleryRail", size = Vector3.new(0.28, 4.9, 4.9), cf = CFrame.new(sx, 17.0, sz) * CFrame.Angles(0, 0, math.rad(90)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	spRail.Shape = Enum.PartType.Cylinder

	-- Iconic Faceted Glowing Aqua Crystal Spire Beacon (NightLantern + Sparkles!)
	local spireCrystal = makeSmoothPart({
		name = "AquaCrystalSpire",
		size = Vector3.new(2.2, 4.6, 2.2),
		cf = CFrame.new(sx, 19.6, sz) * CFrame.Angles(0, math.rad(45), 0),
		color = C_AQUA,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	CollectionService:AddTag(spireCrystal, "NightLantern")
	spireCrystal:SetAttribute("DayColor", C_AQUA)
	local spireTip = makeSmoothPart({
		name = "AquaCrystalSpireTip",
		size = Vector3.new(1.4, 2.6, 1.4),
		cf = CFrame.new(sx, 22.8, sz) * CFrame.Angles(0, math.rad(45), 0),
		color = Color3.fromRGB(186, 252, 255),
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	CollectionService:AddTag(spireTip, "NightLantern")
	spireTip:SetAttribute("DayColor", spireTip.Color)
	spireTip:SetAttribute("BobAmp", 0.35)
	spireTip:SetAttribute("BobSpeed", 2.0)
	spireTip:SetAttribute("SpinSpeed", 0.85)
	CollectionService:AddTag(spireTip, "StallFloatBob")

	for _, ang in ipairs({ 0, 90 }) do
		makeSmoothPart({ name = "SpireBeaconCage", size = Vector3.new(3.1, 0.24, 0.24), cf = CFrame.new(sx, 19.4, sz) * CFrame.Angles(0, math.rad(ang), 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end
	local spEmit = Instance.new("ParticleEmitter")
	spEmit.Name = "AquaSpireSparkles"
	spEmit.Color = ColorSequence.new(C_AQUA, Color3.fromRGB(255, 255, 255))
	spEmit.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.36), NumberSequenceKeypoint.new(1, 0) })
	spEmit.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
	spEmit.Lifetime = NumberRange.new(1.1, 2.0)
	spEmit.Rate = 10
	spEmit.Speed = NumberRange.new(1.2, 2.8)
	spEmit.SpreadAngle = Vector2.new(80, 80)
	spEmit.LightEmission = 0.95
	spEmit.Parent = spireTip

	-- =========================================================================
	-- 4. LEFT GRAND SAIL CANOPY, REAR VAULTED VIOLET DOME & TWIN TRIDENT BANNERS!
	-- =========================================================================
	-- Left Grand Legendary Pearl-and-Violet Sail Canopy shading the 2nd-floor Left Viewpoint!
	makeSmoothPart({ name = "LeftCanopyMast", size = Vector3.new(0.45, 5.6, 0.45), cf = CFrame.new(-9.6, FLOOR2_Y + 2.8, 0.4), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "LeftGrandSailPearl", size = Vector3.new(8.2, 0.26, 7.6), cf = CFrame.new(-9.8, FLOOR2_Y + 4.85, 0.35) * CFrame.Angles(math.rad(14), 0, math.rad(12)), color = theme.awningB, parent = lm })
	makeSmoothPart({ name = "LeftGrandSailVioletTrim", size = Vector3.new(8.4, 0.24, 1.8), cf = CFrame.new(-9.8, FLOOR2_Y + 4.15, 3.65) * CFrame.Angles(math.rad(14), 0, math.rad(12)), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "RightPavilionSail", size = Vector3.new(6.8, 0.26, 6.4), cf = CFrame.new(5.8, FLOOR2_Y + 4.95, 0.45) * CFrame.Angles(math.rad(14), 0, math.rad(-10)), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "RightPavilionPearlTrim", size = Vector3.new(7.0, 0.24, 1.5), cf = CFrame.new(5.8, FLOOR2_Y + 4.35, 3.25) * CFrame.Angles(math.rad(14), 0, math.rad(-10)), color = theme.awningB, parent = lm })

	-- Rear View Signature: Ornate Vaulted Royal-Violet & Gold Pavilion Dome (visible clearly from Rear View!)
	local rearDome = makeSmoothPart({
		name = "RearVaultedVioletDome",
		size = Vector3.new(13.6, 5.2, 7.2),
		cf = CFrame.new(-1.4, FLOOR2_Y + 5.8, -3.5),
		color = C_VIOLET,
		parent = lm,
	})
	rearDome.Shape = Enum.PartType.Ball
	makeSmoothPart({ name = "RearDomeVioletEave", size = Vector3.new(15.2, 0.28, 4.4), cf = CFrame.new(-1.4, FLOOR2_Y + 4.75, -4.3) * CFrame.Angles(math.rad(-16), 0, 0), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "RearDomeGoldTrim", size = Vector3.new(15.4, 0.26, 0.65), cf = CFrame.new(-1.4, FLOOR2_Y + 4.18, -6.2) * CFrame.Angles(math.rad(-16), 0, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local rearFinial = makeSmoothPart({ name = "RearDomeAquaOrb", size = Vector3.new(1.35, 1.35, 1.35), cf = CFrame.new(-1.4, FLOOR2_Y + 8.8, -3.5), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	rearFinial.Shape = Enum.PartType.Ball
	CollectionService:AddTag(rearFinial, "NightLantern")
	rearFinial:SetAttribute("DayColor", C_AQUA)

	-- 4 Upper Pearl-and-Gold 2nd-Floor Columns supporting the Left/Right/Rear Celestial Roofs!
	for _, cp in ipairs({ { -11.4, 2.8 }, { -11.4, -4.8 }, { 4.8, -4.8 }, { 11.2, 2.8 } }) do
		makeSmoothPart({ name = "UpperCelestialColumn", size = Vector3.new(0.92, 4.8, 0.92), cf = CFrame.new(cp[1], FLOOR2_Y + 2.4, cp[2]), color = C_PEARL, parent = lm })
		makeSmoothPart({ name = "UpperCelestialColCap", size = Vector3.new(1.12, 0.36, 1.12), cf = CFrame.new(cp[1], FLOOR2_Y + 4.65, cp[2]), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end

	-- Twin Royal Purple & Gold Trident Banners (🔱) flanking the Front Glass Aquarium Dome!
	for _, bx in ipairs({ -6.4, 3.2 }) do
		local banner = makeSmoothPart({ name = "DivineTridentBanner", size = Vector3.new(2.05, 3.8, 0.14), cf = CFrame.new(bx, FLOOR2_Y + 2.6, 3.72), color = C_VIOLET, parent = lm })
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 60
		sg.LightInfluence = 0.2
		sg.Parent = banner
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = C_VIOLET
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local st = Instance.new("UIStroke")
		st.Thickness = 6
		st.Color = C_GOLD
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = bg
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.8, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.1, 0, 0.14, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🔱"
		lbl.TextColor3 = C_GOLD
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 5. 4 FLOATING BIOLUMINESCENT JELLYFISH LANTERNS + WATERFALLS + ROYAL SKIFF!
	-- =========================================================================
	drawJellyfishLantern(lm, "Jellyfish_FrontLeft",  Vector3.new(-10.4, 14.0,  0.8), C_VIOLET_L, C_AQUA, 1.05)
	drawJellyfishLantern(lm, "Jellyfish_SpireRight", Vector3.new( 12.2, 16.8, -0.4), C_VIOLET_L, C_AQUA, 1.15)
	drawJellyfishLantern(lm, "Jellyfish_FrontArch",  Vector3.new(  9.4,  3.4,  3.2), C_VIOLET_L, C_AQUA, 0.72)
	drawJellyfishLantern(lm, "Jellyfish_RearArch",   Vector3.new( -1.4,  3.6, -5.6), C_VIOLET_L, C_AQUA, 0.82)

	-- Twin Cascading Translucent Aqua Waterfalls pouring from 2nd-floor terrace ledges (+ animated droplet & splash mist!)
	for _, wf in ipairs({ { x = 11.4, z = 2.0 }, { x = -11.8, z = 2.4 } }) do
		local wfCurtain = makeSmoothPart({
			name = "CelestialWaterfall",
			size = Vector3.new(1.55, 6.4, 0.34),
			cf = CFrame.new(wf.x, FLOOR1_Y + 3.25, wf.z),
			color = C_AQUA,
			material = Enum.Material.Glass,
			transparency = 0.42,
			castShadow = false,
			parent = lm,
		})
		local wfDrops = Instance.new("ParticleEmitter")
		wfDrops.Name = "WaterfallDropMist"
		wfDrops.Color = ColorSequence.new(Color3.fromRGB(132, 232, 255), Color3.fromRGB(232, 248, 255))
		wfDrops.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(0.7, 0.32), NumberSequenceKeypoint.new(1, 0) })
		wfDrops.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		wfDrops.Lifetime = NumberRange.new(0.6, 1.05)
		wfDrops.Rate = 8
		wfDrops.Speed = NumberRange.new(3.2, 5.4)
		wfDrops.Acceleration = Vector3.new(0, -13, 0)
		wfDrops.EmissionDirection = Enum.NormalId.Bottom
		wfDrops.SpreadAngle = Vector2.new(14, 14)
		wfDrops.LightEmission = 0.48
		wfDrops.Parent = wfCurtain
		local pool = makeSmoothPart({
			name = "WaterfallSplashPool",
			size = Vector3.new(2.2, 0.18, 1.6),
			cf = CFrame.new(wf.x, FLOOR1_Y + 0.08, wf.z + 0.35),
			color = C_AQUA,
			material = Enum.Material.Neon,
			transparency = 0.32,
			castShadow = false,
			parent = lm,
		})
		CollectionService:AddTag(pool, "NightLantern")
		pool:SetAttribute("DayColor", C_AQUA)
		local splash = Instance.new("ParticleEmitter")
		splash.Name = "WaterfallSplashMist"
		splash.Color = ColorSequence.new(Color3.fromRGB(168, 240, 255), Color3.fromRGB(238, 252, 255))
		splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.26), NumberSequenceKeypoint.new(0.55, 0.62), NumberSequenceKeypoint.new(1, 0) })
		splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(1, 1) })
		splash.Lifetime = NumberRange.new(0.55, 1.05)
		splash.Rate = 10
		splash.Speed = NumberRange.new(1.6, 3.2)
		splash.Acceleration = Vector3.new(0, -4.5, 0)
		splash.EmissionDirection = Enum.NormalId.Top
		splash.SpreadAngle = Vector2.new(44, 44)
		splash.LightEmission = 0.42
		splash.Parent = pool
	end

	-- Moored Front-Left Royal Sailing Skiff (violet-and-gold trimmed hull + pearl triangle sail!)
	local skiffCF = CFrame.new(-12.9, -1.15, 3.8) * CFrame.Angles(0, math.rad(18), 0)
	makeSmoothPart({ name = "RoyalSkiffHull", size = Vector3.new(4.2, 0.82, 1.7), cf = skiffCF, color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "RoyalSkiffGoldTrim", size = Vector3.new(4.4, 0.20, 1.88), cf = skiffCF * CFrame.new(0, 0.40, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "RoyalSkiffMast", size = Vector3.new(0.18, 3.6, 0.18), cf = skiffCF * CFrame.new(-0.2, 2.0, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "RoyalSkiffSail", size = Vector3.new(2.3, 2.4, 0.12), cf = skiffCF * CFrame.new(0.45, 2.25, 0) * CFrame.Angles(0, math.rad(12), math.rad(-8)), color = theme.awningB, parent = lm })
end

-- Level 7: Celestial Aquarium (Divine Craft — Walkable 2-Story Sanctuary, Celestial Whale & Glass Aquarium Dome!)
local function buildCelestialAquarium(): Model
	local theme = LEVEL_THEMES[7]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv7"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Main Architecture Grid: V = 0.48 studs (native ~30.6w x ~12.4d Divine Sanctuary scale!)
	local g = MagicaVoxelKit.createGrid(0.48)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		pearl = { color = Color3.fromRGB(190, 198, 220) },
		stoneMid = { color = Color3.fromRGB(138, 150, 178) },
		stoneDark = { color = Color3.fromRGB(78, 88, 116) },
		gold = { color = Color3.fromRGB(234, 184, 58), material = Enum.Material.Metal },
		aquaCrystal = { color = Color3.fromRGB(68, 218, 248), material = Enum.Material.Neon, nightLantern = true },
		violet = { color = Color3.fromRGB(122, 62, 202) },
		coralPink = { color = Color3.fromRGB(244, 96, 164) },
		coralViolet = { color = Color3.fromRGB(174, 92, 244) },
		rope = { color = Color3.fromRGB(246, 206, 98), material = Enum.Material.Metal },
		iceBright = { color = Color3.fromRGB(234, 248, 255) },
		iceMid = { color = Color3.fromRGB(156, 224, 255) },
		fishCoral = { color = Color3.fromRGB(248, 106, 86) },
		fishSilver = { color = Color3.fromRGB(166, 212, 246), material = Enum.Material.Metal },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- Helper: draws an Ornate Divine Pearl-and-Coral Pillar inlaid with Glowing Aqua Crystal & Gold!
	local function drawCelestialPillar(px: number, pz: number, yTop: number)
		g:fillBox(px, 3, pz, px + 1, yTop, pz + 1, "pearl", false)
		g:fillBox(px, 3, pz, px + 1, 4, pz + 1, "stoneDark", false)
		g:fillBox(px, 5, pz, px + 1, 5, pz + 1, "gold", false)
		g:fillBox(px, yTop - 1, pz, px + 1, yTop - 1, pz + 1, "gold", false)
		g:fillBox(px, yTop, pz, px + 1, yTop, pz + 1, "violet", false)
		g:fillBox(px, 7, pz + 1, px, yTop - 3, pz + 1, "aquaCrystal", false)
		g:fillBox(px, 7, pz, px, yTop - 3, pz, "aquaCrystal", false)
	end

	-- =========================================================================
	-- 1. ENHANCED OCEAN TERRACE PLATFORM (FRONT + REAR CORAL STAIRS!)
	-- =========================================================================
	g:fillBox(-30, 0, -12, 30, 1, -11, "stoneDark", false)
	g:fillBox(-30, 0, 10, 30, 1, 11, "stoneDark", false)
	g:fillBox(-30, 0, -11, -29, 1, 10, "stoneMid", false)
	g:fillBox(29, 0, -11, 30, 1, 10, "stoneMid", false)
	-- Front-Right Grand Pearl-and-Gold Entrance Staircase (ix = +14..+24, iz = +11..+12)
	g:fillBox(14, 0, 12, 24, 1, 12, "pearl", false)
	g:fillBox(15, 1, 11, 23, 1, 11, "gold", false)
	-- Rear Grand Coral Archway Entry Steps (ix = -7..+7, iz = -13)
	g:fillBox(-7, 0, -13, 7, 1, -13, "pearl", false)
	g:fillBox(-6, 1, -12, 6, 1, -12, "gold", false)

	-- Wide Planked & Pearl-Bordered Ocean Terrace Deck (iy = 2 -> top Y = -0.55)
	g:fillBox(-30, 2, -12, 30, 2, 11, "woodWarm", false)
	for _, sz in ipairs({ -9, -4, 1, 6 }) do
		g:fillBox(-29, 2, sz, 29, 2, sz, "woodSeam", false)
	end
	g:fillBox(-30, 2, -12, 30, 2, -12, "pearl", false)
	g:fillBox(-30, 2, 11, 30, 2, 11, "pearl", false)
	g:fillBox(-30, 2, -11, -30, 2, 10, "pearl", false)
	g:fillBox(30, 2, -11, 30, 2, 10, "pearl", false)

	-- Ornate Pearl Bollards with Glowing Aqua Crystal Caps & Golden Chains (Front + Rear!)
	for _, bx in ipairs({ -29, -20, -10, 1, 11, 28 }) do
		g:fillBox(bx, 0, 10, bx + 1, 5, 11, "stoneMid", false)
		g:fillBox(bx, 6, 10, bx + 1, 6, 11, "gold", false)
		g:set(bx, 7, 11, "aquaCrystal")
	end
	for _, bx in ipairs({ -29, -13, 11, 28 }) do
		g:fillBox(bx, 0, -12, bx + 1, 5, -11, "stoneMid", false)
		g:fillBox(bx, 6, -12, bx + 1, 6, -11, "gold", false)
		g:set(bx, 7, -12, "aquaCrystal")
	end
	g:fillBox(-27, 4, 11, -21, 4, 11, "rope", false)
	g:fillBox(-18, 4, 11, -11, 4, 11, "rope", false)
	g:fillBox(-8, 4, 11, 0, 4, 11, "rope", false)
	g:fillBox(3, 4, 11, 10, 4, 11, "rope", false)

	-- =========================================================================
	-- 2. LUXURY MAX-AREA FISH DISPLAY COUNTER + CRUSHED ICE BED
	-- =========================================================================
	-- Counter spans ix: -18..+7, iz: -4..+5 -> crushed ice top at iy = 8 (local Y = +2.33!)
	g:fillBox(-18, 3, -4, 7, 7, 5, "stoneMid", false)
	g:fillBox(-18, 4, 5, 7, 4, 5, "violet", false)
	g:fillBox(-18, 6, 5, 7, 6, 5, "gold", false)
	g:fillBox(-18, 8, 5, 7, 8, 5, "pearl", false)
	g:fillBox(-18, 8, -4, -18, 8, 5, "pearl", false)
	g:fillBox(7, 8, -4, 7, 8, 5, "pearl", false)
	g:fillBox(-18, 8, -4, 7, 9, -4, "pearl", false)
	for _, bx in ipairs({ -18, -10, -2, 7 }) do
		g:fillBox(bx, 3, 5, bx, 8, 5, "gold", false)
	end
	g:fillBox(-17, 8, -3, 6, 8, 4, "iceBright", false)
	g:fillBox(-15, 8, -2, -5, 8, 2, "iceMid", false)
	g:fillBox(0, 8, -2, 5, 8, 3, "iceMid", false)

	-- =========================================================================
	-- 3. CARVED PEARL & AQUA-CRYSTAL COLONNADE (OPEN FRONT + REAR CORAL ARCHWAYS!)
	-- =========================================================================
	drawCelestialPillar(-23, 5, 16)
	drawCelestialPillar(9, 5, 16)
	drawCelestialPillar(23, 5, 16)
	-- Rear Coral Colonnade Pillars framing Rear Sanctuary Archway
	drawCelestialPillar(-23, -10, 16)
	drawCelestialPillar(-10, -10, 16)
	drawCelestialPillar(9, -10, 16)
	drawCelestialPillar(23, -10, 16)

	-- Gilded Sanctuary Archway Lintels & Hanging Row of Iridescent Market Fish!
	g:fillBox(-26, 16, 5, 26, 16, 6, "violet", false)
	g:fillBox(-26, 15, 6, 26, 15, 6, "gold", false)
	g:fillBox(-24, 16, -10, 25, 16, -9, "violet", false)
	g:fillBox(-24, 15, -10, 25, 15, -10, "gold", false)
	for _, fx in ipairs({ -12, -9, -6, -3, 0, 3 }) do
		local fCol = if (fx % 2 == 0) then "fishCoral" else "fishSilver"
		g:fillBox(fx, 10, 5, fx, 12, 5, fCol, false)
	end

	-- =========================================================================
	-- 4. REAR VIEW AQUA PEARL SHRINE + VIBRANT CORAL GARDENS (FRONT & REAR!)
	-- =========================================================================
	g:fillBox(-3, 3, -12, 3, 4, -9, "stoneDark", false)
	g:fillBox(-2, 5, -11, 2, 5, -10, "gold", false)
	g:fillBox(-1, 6, -11, 1, 8, -10, "aquaCrystal", false)

	-- Lush Pink & Violet Coral Planters framing Front, Side & Rear Terraces!
	local coralPlots = {
		{ -27, -25, 5, 7, "coralPink" },
		{ 4, 6, 7, 9, "coralPink" },
		{ 25, 27, 6, 8, "coralViolet" },
		{ -10, -8, -12, -10, "coralPink" },
		{ 6, 8, -12, -10, "coralViolet" },
		{ 25, 27, -9, -7, "coralPink" },
	}
	for _, cp in ipairs(coralPlots) do
		g:fillBox(cp[1], 3, cp[3], cp[2], 4, cp[4], "stoneDark", false)
		g:fillBox(cp[1], 5, cp[3], cp[2], 7, cp[4], cp[5], false)
	end

	-- Outer-bay gilded storage barrels (clear of the open interior staircase bay!)
	drawBarrel(g, -26, 0, 3, 5, 1)
	drawBarrel(g, 26, -1, 3, 5, 1)

	-- Compile main MagicaVoxel sanctuary + Left Sail Glow PointLight (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(148, 122, 242),
		lightOffset = Vector3.new(-10.4, 12.2, 1.0),
		lightRange = 22,
		lightDayBrightness = 0.12,
		lightNightBrightness = 0.54,
		tagAsRemodel = false,
	})

	-- Four additional Night-Tide PointLights: Aqua Crystal Spire (#2), Glass Aquarium Dome (#3),
	-- 1F Interior Jellyfish Chandelier (#4), and Rear Coral Archway & Pearl Shrine (#5)! (Sum = 2.75, zero blowout!)
	addNightLanternLight(model, "AquaSpireLight", Vector3.new(10.2, 20.4, -2.2), Color3.fromRGB(68, 218, 248), 30, 0.72, 0.12)
	addNightLanternLight(model, "AquariumDomeLight", Vector3.new(-1.6, 8.8, 0.35), Color3.fromRGB(64, 208, 246), 20, 0.55, 0.12)
	addNightLanternLight(model, "SanctuaryInteriorLight", Vector3.new(-1.8, 4.4, -3.1), Color3.fromRGB(134, 152, 242), 16, 0.45, 0.12, true)
	addNightLanternLight(model, "RearShrineLight", Vector3.new(-1.4, 3.8, -5.6), Color3.fromRGB(68, 218, 248), 18, 0.49, 0.12, true)

	-- Build Landmarks (Glass Aquarium Dome, Astrolabe Rings, Aqua Spire, 4 Jellyfish Lanterns, Walkable 2F & Interior!)
	buildCelestialSanctuaryLandmarks(model, theme)
	-- Build Colossal 3D Sculpted Celestial Sapphire Whale soaring atop the Sanctuary!
	buildCelestialWhaleSculpture(model, theme)
	-- Chalkboard Menu beside Front-Right Grand Entrance
	buildChalkboardMenu(model, theme, CFrame.new(4.2, -0.52, 4.45) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds the Colossal Sculpted 3D Celestial Marlin Statue crowning Level 8 Oceanic Emporium!
local function buildCelestialMarlinCrown(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.36)
	local pal: MagicaVoxelKit.VoxelPalette = {
		marlinDeep = { color = Color3.fromRGB(20, 74, 194) },
		marlinMid = { color = Color3.fromRGB(54, 152, 242) },
		marlinBelly = { color = Color3.fromRGB(234, 246, 255) },
		marlinAqua = { color = Color3.fromRGB(96, 242, 255), material = Enum.Material.Neon, nightLantern = true },
		gold = { color = Color3.fromRGB(246, 198, 66), material = Enum.Material.Metal },
		violet = { color = Color3.fromRGB(116, 56, 196) },
		eyeGlow = { color = Color3.fromRGB(255, 246, 186), material = Enum.Material.Neon, nightLantern = true },
	}

	-- Ornate Golden Crest Base supporting the leaping Celestial Marlin!
	g:fillBox(-12, -5, -1, 12, -4, 1, "gold", false)
	g:fillBox(-9, -4, -1, 9, -3, 1, "violet", false)
	g:fillBox(-2, -3, -1, 2, 0, 1, "gold", false)
	g:set(0, -2, 1, "marlinAqua")
	g:set(0, -2, -1, "marlinAqua")

	-- Sweeping Heroic 3D Marlin Torso (facing front-left -X bill -> +X forked crescent tail!)
	for ix = -12, 12 do
		local t = (ix + 12) / 24
		local archY = 2.5 + math.sin(t * math.pi) * 2.4
		local halfH = if t < 0.22
			then 1.0 + t * 11.0
			elseif t < 0.62 then 3.4 - (t - 0.22) * 2.2
			else math.max(0.7, 2.5 - (t - 0.62) * 4.8)
		local zR = if halfH >= 2.2 then 2 else 1

		local yLo = math.floor(archY - halfH)
		local yHi = math.ceil(archY + halfH)
		for iy = yLo, yHi do
			local dy = (iy - archY) / math.max(0.5, halfH)
			local role = if dy > 0.28
				then "marlinDeep"
				elseif dy > -0.22 then "marlinMid"
				else "marlinBelly"
			g:fillBox(ix, iy, -zR, ix, iy, zR, role, false)
		end
		if ix >= -8 and ix <= 8 and (ix % 4 == 0) then
			g:set(ix, math.floor(archY + 0.5), zR, "marlinAqua")
			g:set(ix, math.floor(archY + 0.5), -zR, "marlinAqua")
		end
	end

	-- Long Gleaming Golden-Tipped Marlin Sword Bill pointing front-left (-X)!
	g:fillBox(-21, 3, 0, -13, 3, 0, "gold", false)
	g:fillBox(-17, 4, 0, -12, 4, 0, "marlinMid", false)
	-- Expressive Glowing Marlin Eyes
	g:set(-9, 4, 2, "eyeGlow")
	g:set(-9, 4, -2, "eyeGlow")
	-- Iconic Tall Sweeping Sail Dorsal Fin + Golden Edge!
	g:fillBox(-6, 7, 0, 5, 8, 0, "marlinDeep", false)
	g:fillBox(-4, 9, 0, 4, 10, 0, "marlinMid", false)
	g:fillBox(-2, 11, 0, 3, 11, 0, "marlinAqua", false)
	g:fillBox(-5, 7, 0, -5, 10, 0, "gold", false)
	-- Sweeping Pectoral Fins
	g:fillBox(-7, 1, 2, -2, 1, 4, "marlinMid", false)
	g:fillBox(-7, 1, -4, -2, 1, -2, "marlinMid", false)
	-- Dramatic Forked Crescent Tail (+X)
	g:fillBox(12, 2, 0, 14, 3, 0, "marlinMid", false)
	g:fillBox(14, 4, 0, 17, 7, 0, "marlinDeep", false)
	g:fillBox(16, 7, 0, 18, 8, 0, "gold", false)
	g:fillBox(14, -2, 0, 17, 1, 0, "marlinDeep", false)
	g:fillBox(16, -3, 0, 18, -2, 0, "gold", false)

	local marlinOriginCF = CFrame.new(-1.4, 16.25, -0.8) * CFrame.Angles(math.rad(4), math.rad(8), math.rad(-4))
	local marlinModel = MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofCelestialMarlin",
		originCF = marlinOriginCF,
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
	if marlinModel then
		local piv = makeSmoothPart({
			name = "CelestialMarlinFloatPivot",
			size = Vector3.new(0.3, 0.3, 0.3),
			cf = marlinOriginCF,
			color = Color3.fromRGB(255, 255, 255),
			transparency = 1,
			castShadow = false,
			parent = marlinModel,
		})
		marlinModel.PrimaryPart = piv
		marlinModel:SetAttribute("BobAmp", 0.40)
		marlinModel:SetAttribute("BobSpeed", 1.45)
		marlinModel:SetAttribute("PitchAmp", 3.0)
		CollectionService:AddTag(marlinModel, "StallFloatBob")
	end
end

-- Helper: builds Level 8's Dual Panoramic Reef Aquariums (1F + 2F), Left Luxury Lounge + Parasol,
-- Rooftop Aqua Dome Turret, Grand Violet Sail & Mast, 6 Hanging Jellyfish/Gold Lamps,
-- Walkable 2-Story Floors, Royal Staircase & Full 360° Rear View!
local function buildOceanicEmporiumLandmarks(parent: Model, theme: TierTheme)
	local lm = Instance.new("Model")
	lm.Name = "OceanicEmporiumLandmarks"
	lm.Parent = parent

	local C_GOLD = Color3.fromRGB(234, 184, 58)
	local C_PEARL = Color3.fromRGB(188, 196, 218)
	local C_STONE = Color3.fromRGB(142, 152, 182)
	local C_STONE_D = Color3.fromRGB(76, 84, 114)
	local C_AQUA = Color3.fromRGB(68, 218, 248)
	local C_WATER = Color3.fromRGB(24, 154, 214)
	local C_ROYAL_B = Color3.fromRGB(30, 92, 198)
	local C_VIOLET = Color3.fromRGB(94, 44, 168)
	local C_VIOLET_L = Color3.fromRGB(154, 96, 236)
	local C_CORAL_P = Color3.fromRGB(230, 84, 148)
	local C_CORAL_O = Color3.fromRGB(242, 134, 74)
	local C_LEAF = Color3.fromRGB(64, 150, 56)

	local FLOOR1_Y = -0.40
	local FLOOR2_Y = 6.55

	-- Helper: builds an open-windowed Panoramic Reef Aquarium Tank (Glass Front + Back, glowing corals & neon fish!)
	local function buildPanoramicReefTank(tankName: string, center: Vector3, w: number, h: number, d: number, numFish: number)
		-- Solid stone-and-gold tank base plinth + top gold cornice
		makeWalkablePart({
			name = tankName .. "_Base",
			size = Vector3.new(w + 0.4, 0.72, d + 0.4),
			cf = CFrame.new(center.X, center.Y + 0.36, center.Z),
			color = C_STONE_D,
			parent = lm,
		})
		makeSmoothPart({
			name = tankName .. "_TopGold",
			size = Vector3.new(w + 0.5, 0.34, d + 0.5),
			cf = CFrame.new(center.X, center.Y + h, center.Z),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = lm,
		})
		-- Invisible solid tank collider so players walk cleanly around both Front & Rear viewing faces
		makeWalkablePart({
			name = tankName .. "_Collider",
			size = Vector3.new(w, h, d),
			cf = CFrame.new(center.X, center.Y + h * 0.5, center.Z),
			transparency = 1,
			castShadow = false,
			parent = lm,
		})
		-- 4 Golden Corner Mullion Posts (leaving Front & Back 100% open crystal glass!)
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				makeSmoothPart({
					name = tankName .. "_CornerGold",
					size = Vector3.new(0.32, h, 0.32),
					cf = CFrame.new(center.X + sx * (w * 0.5), center.Y + h * 0.5, center.Z + sz * (d * 0.5)),
					color = C_GOLD,
					material = Enum.Material.Metal,
					parent = lm,
				})
			end
		end
		-- Crystal-clear Translucent Ocean Glass Shell + Inner Glowing Turquoise Water Volume
		makeSmoothPart({
			name = tankName,
			size = Vector3.new(w - 0.16, h - 0.78, d - 0.12),
			cf = CFrame.new(center.X, center.Y + 0.72 + (h - 0.78) * 0.5, center.Z),
			color = Color3.fromRGB(116, 226, 255),
			material = Enum.Material.Glass,
			transparency = 0.56,
			castShadow = false,
			parent = lm,
		})
		makeSmoothPart({
			name = tankName .. "_Water",
			size = Vector3.new(w - 0.55, h - 1.15, d - 0.50),
			cf = CFrame.new(center.X, center.Y + 0.78 + (h - 1.15) * 0.5, center.Z),
			color = C_WATER,
			material = Enum.Material.Glass,
			transparency = 0.72,
			castShadow = false,
			parent = lm,
		})
		-- Vibrant Reef Coral Clusters along the tank floor
		local coralCols = { C_CORAL_P, C_VIOLET_L, C_CORAL_O, C_CORAL_P }
		for i = 1, 4 do
			local frac = (i - 2.5) / 2.2
			makeSmoothPart({
				name = tankName .. "_Coral_" .. tostring(i),
				size = Vector3.new(1.35, 1.15 + (i % 2) * 0.55, 0.85),
				cf = CFrame.new(center.X + frac * (w * 0.40), center.Y + 1.25, center.Z + ((i % 2 == 0) and 0.25 or -0.25)),
				color = coralCols[i],
				parent = lm,
			})
		end
		-- Glowing Bioluminescent Reef Fish swimming inside the tank!
		local fishCols = { C_AQUA, C_GOLD, C_CORAL_P, C_AQUA, C_VIOLET_L, C_GOLD }
		for i = 1, numFish do
			local fracX = ((i - 1) / math.max(1, numFish - 1)) * 2 - 1
			local fy = center.Y + 2.0 + ((i * 7) % 3) * 0.85
			local fz = center.Z + ((i % 2 == 0) and 0.28 or -0.28)
			local fCol = fishCols[((i - 1) % #fishCols) + 1]
			local rf = makeSmoothPart({
				name = tankName .. "_Fish_" .. tostring(i),
				size = Vector3.new(1.25, 0.44, 0.34),
				cf = CFrame.new(center.X + fracX * (w * 0.36), fy, fz) * CFrame.Angles(0, math.rad((i % 2 == 0) and 16 or -18), 0),
				color = fCol,
				material = Enum.Material.Neon,
				castShadow = false,
				parent = lm,
			})
			CollectionService:AddTag(rf, "NightLantern")
			rf:SetAttribute("DayColor", fCol)
			rf:SetAttribute("BobAmp", 0.20)
			rf:SetAttribute("BobSpeed", 1.65 + (i % 3) * 0.25)
			rf:SetAttribute("SwayX", 0.65)
			CollectionService:AddTag(rf, "StallFloatBob")
		end
	end

	-- Helper: builds a Royal Fish Banner (Blue or Purple with Golden Border & Crisp 🐟 Icon!)
	local function addFishBanner(name: string, cf: CFrame, size: Vector3, bgCol: Color3, face: Enum.NormalId)
		local b = makeSmoothPart({ name = name, size = size, cf = cf, color = bgCol, parent = lm })
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 55
		sg.LightInfluence = 0.2
		sg.Parent = b
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = bgCol
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local st = Instance.new("UIStroke")
		st.Thickness = 6
		st.Color = C_GOLD
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = bg
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.8, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.1, 0, 0.14, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🐟"
		lbl.TextColor3 = Color3.fromRGB(246, 248, 255)
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 0. WALKABLE 2-STORY PALACE FLOORS, ROYAL STAIRCASE & FURNISHED 1F HALL!
	-- =========================================================================
	-- Walkable 1st-Floor Extended Grand Dock (top Y = -0.40) + Smooth Front-Right & Rear Entry Ramps!
	makeWalkablePart({
		name = "WalkableFloor_1F",
		size = Vector3.new(34.8, 1.15, 14.4),
		cf = CFrame.new(0, FLOOR1_Y - 0.575, -0.54),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	addSmoothEntryRamp(lm, "EntryRamp_FrontRight", Vector3.new(10.5, FLOOR_Y, 7.60), Vector3.new(0, 0, -1), 5.6, 1.15, 1.55)
	addSmoothEntryRamp(lm, "EntryRamp_Rear", Vector3.new(0, FLOOR_Y, -8.55), Vector3.new(0, 0, 1), 7.6, 1.15, 1.45)
	-- Solid collider covering ONLY the expanded 1st-floor fish display counter
	makeWalkablePart({
		name = "CounterCollider",
		size = Vector3.new(15.2, 2.70, 3.90),
		cf = CFrame.new(-3.5, FLOOR1_Y + 1.35, 2.16),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})

	-- Walkable 2nd-Floor Observation Deck & Luxury Lounge (3 flush slabs leaving open stairwell X: +7.1..+10.5, Z: -2.8..+4.8!)
	local deckThick = 0.48
	local deckMidY = FLOOR2_Y - deckThick * 0.5
	makeWalkablePart({
		name = "WalkableFloor_2F",
		size = Vector3.new(22.5, deckThick, 11.6),
		cf = CFrame.new(-4.15, deckMidY, -0.60),
		color = theme.woodWarm,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_Landing",
		size = Vector3.new(7.7, deckThick, 3.6),
		cf = CFrame.new(10.95, deckMidY, -4.60),
		color = theme.woodWarm,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_EastBalcony",
		size = Vector3.new(4.3, deckThick, 8.0),
		cf = CFrame.new(12.65, deckMidY, 1.20),
		color = theme.woodWarm,
		parent = lm,
	})
	-- Gleaming Divine Gold & Pearl 2nd-Floor Fascia Cornice wrapping Front & Rear!
	makeSmoothPart({ name = "Deck2F_GoldFront", size = Vector3.new(30.6, 0.42, 0.36), cf = CFrame.new(-0.3, deckMidY, 5.26), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "Deck2F_GoldRear", size = Vector3.new(30.6, 0.42, 0.36), cf = CFrame.new(-0.3, deckMidY, -6.46), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- Walkable Royal Interior Staircase (Right Archway Bay X = +8.8, climbing smoothly rearward Z = +4.8 -> -2.8!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp",
		bottomCenter = Vector3.new(8.8, FLOOR1_Y, 4.8),
		climbDir = Vector3.new(0, 0, -1),
		width = 3.2,
		height = FLOOR2_Y - FLOOR1_Y,
		runLength = 7.6,
		numSteps = 10,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})

	-- Solid Waist-High Golden Fish Balcony Balustrades (CanCollide = true around entire 2F perimeter & stairwell!)
	local rH = 2.20
	addWalkableRailing(lm, "Rail2F_Front", Vector3.new(-15.25, FLOOR2_Y, 5.05), Vector3.new(6.95, FLOOR2_Y, 5.05), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Left", Vector3.new(-15.25, FLOOR2_Y, -6.25), Vector3.new(-15.25, FLOOR2_Y, 5.05), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Rear", Vector3.new(-15.25, FLOOR2_Y, -6.25), Vector3.new(14.65, FLOOR2_Y, -6.25), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Right", Vector3.new(14.65, FLOOR2_Y, -6.25), Vector3.new(14.65, FLOOR2_Y, 5.05), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_StairGuard", Vector3.new(7.05, FLOOR2_Y, -2.75), Vector3.new(7.05, FLOOR2_Y, 5.05), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)

	-- =========================================================================
	-- 1. DUAL PANORAMIC REEF AQUARIUMS (1ST FLOOR WALL + 2ND FLOOR GALLERY!)
	-- =========================================================================
	-- 1st-Floor Panoramic Reef Aquarium directly behind the expanded crushed-ice counter!
	buildPanoramicReefTank("LowerAquariumTank", Vector3.new(-3.2, FLOOR1_Y, -1.1), 12.6, 5.85, 2.2, 6)
	-- 2nd-Floor Center Upper Panoramic Reef Aquarium Gallery (walkable 360° around both Front & Rear!)
	buildPanoramicReefTank("UpperAquariumTank", Vector3.new(-1.6, FLOOR2_Y, -0.3), 10.6, 5.55, 2.8, 5)

	-- Open Hollow Golden Crown Filigree Arch framing the Front of the 2nd-Floor Upper Aquarium!
	local archRad = 4.6
	local archC = Vector3.new(-1.6, FLOOR2_Y + 3.2, 1.35)
	for seg = 0, 5 do
		local a0 = math.rad(20) + (seg / 6) * math.rad(140)
		local a1 = math.rad(20) + ((seg + 1) / 6) * math.rad(140)
		local p0 = archC + Vector3.new(math.cos(a0) * archRad, math.sin(a0) * archRad * 0.65, 0)
		local p1 = archC + Vector3.new(math.cos(a1) * archRad, math.sin(a1) * archRad * 0.65, 0)
		makeSmoothPart({
			name = "UpperAquariumGoldArch_" .. tostring(seg + 1),
			size = Vector3.new(0.42, 0.42, (p1 - p0).Magnitude + 0.16),
			cf = CFrame.lookAt((p0 + p1) * 0.5, p1),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = lm,
		})
	end
	local crownGem = makeSmoothPart({
		name = "EmporiumCrownDiamond",
		size = Vector3.new(1.65, 1.65, 0.72),
		cf = CFrame.new(-1.6, FLOOR2_Y + 6.55, 1.45) * CFrame.Angles(0, 0, math.rad(45)),
		color = C_AQUA,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	CollectionService:AddTag(crownGem, "NightLantern")
	crownGem:SetAttribute("DayColor", C_AQUA)

	-- Furnished 1st-Floor Interior Gallery (behind Lower Aquarium: Mosaic, Appraisal Desk, Vault Chest!)
	makeSmoothPart({ name = "Emporium1F_Mosaic", size = Vector3.new(14.4, 0.08, 3.2), cf = CFrame.new(-2.4, FLOOR1_Y + 0.04, -4.5), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "Emporium1F_MosaicGlow", size = Vector3.new(12.2, 0.09, 1.5), cf = CFrame.new(-2.4, FLOOR1_Y + 0.05, -4.5), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	makeSmoothPart({ name = "AppraisalDeskBase", size = Vector3.new(3.8, 1.65, 1.8), cf = CFrame.new(-11.2, FLOOR1_Y + 0.82, -4.2), color = theme.woodDark, parent = lm })
	makeSmoothPart({ name = "AppraisalDeskGold", size = Vector3.new(4.1, 0.24, 2.0), cf = CFrame.new(-11.2, FLOOR1_Y + 1.72, -4.2), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "VaultChestBase", size = Vector3.new(2.4, 1.35, 1.6), cf = CFrame.new(4.4, FLOOR1_Y + 0.68, -4.6), color = theme.woodDark, parent = lm })
	makeSmoothPart({ name = "VaultChestGold", size = Vector3.new(2.5, 0.36, 1.7), cf = CFrame.new(4.4, FLOOR1_Y + 1.40, -4.6), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- =========================================================================
	-- 2. 2ND-FLOOR LEFT LUXURY LOUNGE (RELAX AREA) + OCTAGONAL PARASOL CANOPY!
	-- =========================================================================
	local lgX, lgZ = -11.4, -0.4
	-- Gold Center Parasol Pole & Sweeping Octagonal Violet & Pearl Canopy Roof!
	makeSmoothPart({ name = "LoungeParasolPole", size = Vector3.new(0.42, 6.2, 0.42), cf = CFrame.new(lgX, FLOOR2_Y + 3.1, lgZ), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local pCap = makeSmoothPart({ name = "LoungeParasolFinial", size = Vector3.new(1.05, 1.05, 1.05), cf = CFrame.new(lgX, FLOOR2_Y + 7.25, lgZ), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	pCap.Shape = Enum.PartType.Ball
	for i = 0, 5 do
		local ang = (i / 6) * math.pi * 2
		local col = if (i % 2 == 0) then C_VIOLET else theme.awningB
		local segCF = CFrame.new(lgX, FLOOR2_Y + 6.05, lgZ) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, 2.2) * CFrame.Angles(math.rad(20), 0, 0)
		makeSmoothPart({ name = "LoungeParasolPanel_" .. tostring(i + 1), size = Vector3.new(4.1, 0.24, 4.6), cf = segCF, color = col, parent = lm })
	end
	-- Plush Royal Velvet & Gold Lounge Sofa + Glowing Pearl Tea Table!
	makeSmoothPart({ name = "LoungeSofaSeat", size = Vector3.new(4.6, 0.95, 1.85), cf = CFrame.new(lgX, FLOOR2_Y + 0.48, lgZ - 2.3), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "LoungeSofaBack", size = Vector3.new(4.6, 1.65, 0.55), cf = CFrame.new(lgX, FLOOR2_Y + 1.25, lgZ - 3.0), color = C_ROYAL_B, parent = lm })
	makeSmoothPart({ name = "LoungeSofaGoldTrim", size = Vector3.new(4.8, 0.22, 2.0), cf = CFrame.new(lgX, FLOOR2_Y + 0.98, lgZ - 2.3), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local teaTable = makeSmoothPart({ name = "LoungePearlTable", size = Vector3.new(0.24, 2.2, 2.2), cf = CFrame.new(lgX, FLOOR2_Y + 1.05, lgZ + 0.35) * CFrame.Angles(0, 0, math.rad(90)), color = C_PEARL, parent = lm })
	teaTable.Shape = Enum.PartType.Cylinder
	makeSmoothPart({ name = "LoungeTablePedestal", size = Vector3.new(0.55, 1.0, 0.55), cf = CFrame.new(lgX, FLOOR2_Y + 0.50, lgZ + 0.35), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local tableOrb = makeSmoothPart({ name = "LoungeTableLamp", size = Vector3.new(0.65, 0.65, 0.65), cf = CFrame.new(lgX, FLOOR2_Y + 1.48, lgZ + 0.35), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	tableOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(tableOrb, "NightLantern")
	tableOrb:SetAttribute("DayColor", C_AQUA)

	-- =========================================================================
	-- 3. UPPER ROOF PAVILION, GRAND VIOLET SAIL & ROOFTOP AQUA DOME TURRET!
	-- =========================================================================
	-- 4 Upper Pearl & Gold Columns supporting the 2nd-Floor Curved Violet & Sapphire Pagoda Roofs
	for _, cp in ipairs({ { -7.4, 3.8 }, { 4.2, 3.8 }, { -7.4, -5.2 }, { 4.2, -5.2 } }) do
		makeSmoothPart({ name = "UpperEmporiumCol", size = Vector3.new(0.98, 6.2, 0.98), cf = CFrame.new(cp[1], FLOOR2_Y + 3.1, cp[2]), color = C_PEARL, parent = lm })
		makeSmoothPart({ name = "UpperEmporiumColCap", size = Vector3.new(1.22, 0.38, 1.22), cf = CFrame.new(cp[1], FLOOR2_Y + 6.05, cp[2]), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end
	-- Sweeping Upper Curved Royal Sapphire & Violet Pagoda Roofs (Front + Rear 360°!)
	makeSmoothPart({ name = "UpperRoofFront", size = Vector3.new(14.8, 0.34, 6.8), cf = CFrame.new(-1.6, FLOOR2_Y + 6.95, 1.8) * CFrame.Angles(math.rad(16), 0, 0), color = C_ROYAL_B, parent = lm })
	makeSmoothPart({ name = "UpperRoofFrontGold", size = Vector3.new(15.2, 0.30, 0.72), cf = CFrame.new(-1.6, FLOOR2_Y + 6.05, 5.05) * CFrame.Angles(math.rad(16), 0, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "UpperRoofRear", size = Vector3.new(15.4, 0.34, 6.6), cf = CFrame.new(-1.6, FLOOR2_Y + 6.95, -3.4) * CFrame.Angles(math.rad(-16), 0, 0), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "UpperRoofRearGold", size = Vector3.new(15.8, 0.30, 0.72), cf = CFrame.new(-1.6, FLOOR2_Y + 6.05, -6.55) * CFrame.Angles(math.rad(-16), 0, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "UpperRoofRidge", size = Vector3.new(15.2, 0.44, 0.52), cf = CFrame.new(-1.6, FLOOR2_Y + 7.95, -0.8), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- Sweeping Royal Violet & Gold Grand Sail + Tall Golden Mast grounded solidly on UpperRoofRidge!
	makeSmoothPart({ name = "EmporiumMainMast", size = Vector3.new(0.50, 13.2, 0.50), cf = CFrame.new(4.4, 20.8, -1.8), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local mastOrb = makeSmoothPart({ name = "EmporiumMastFinial", size = Vector3.new(0.95, 0.95, 0.95), cf = CFrame.new(4.4, 27.6, -1.8), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	mastOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(mastOrb, "NightLantern")
	mastOrb:SetAttribute("DayColor", C_AQUA)
	mastOrb:SetAttribute("BobAmp", 0.26)
	mastOrb:SetAttribute("BobSpeed", 2.0)
	mastOrb:SetAttribute("SpinSpeed", 0.75)
	CollectionService:AddTag(mastOrb, "StallFloatBob")
	makeSmoothPart({
		name = "EmporiumVioletGrandSail",
		size = Vector3.new(9.6, 5.2, 0.18),
		cf = CFrame.new(-0.4, 17.8, -2.1) * CFrame.Angles(math.rad(-6), math.rad(-8), math.rad(14)),
		color = C_VIOLET_L,
		parent = lm,
	})
	makeSmoothPart({
		name = "EmporiumSailGoldYard",
		size = Vector3.new(10.2, 0.30, 0.30),
		cf = CFrame.new(-0.4, 20.4, -2.3) * CFrame.Angles(0, math.rad(-8), math.rad(14)),
		color = C_GOLD,
		material = Enum.Material.Metal,
		parent = lm,
	})

	-- Right-Wing Rooftop AQUA DOME GAZEBO TURRET (Grounded solidly on 2nd-Floor East Balcony X = +12.2, Z = -1.6!)
	local tx, tz = 12.2, -1.6
	makeSmoothPart({ name = "AquaDomeTowerLower", size = Vector3.new(4.4, 6.4, 4.4), cf = CFrame.new(tx, FLOOR2_Y + 3.2, tz), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "AquaDomeTowerMid", size = Vector3.new(3.8, 3.6, 3.8), cf = CFrame.new(tx, FLOOR2_Y + 8.1, tz), color = C_PEARL, parent = lm })
	makeSmoothPart({ name = "AquaDomeGoldRing", size = Vector3.new(4.3, 0.38, 4.3), cf = CFrame.new(tx, FLOOR2_Y + 6.4, tz), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	-- Vaulted Royal Violet & Gold Gazebo Dome + Glowing Aqua Crystal Beacon Orb!
	local tDome = makeSmoothPart({ name = "RooftopVioletDome", size = Vector3.new(5.6, 4.4, 5.6), cf = CFrame.new(tx, FLOOR2_Y + 11.4, tz), color = C_VIOLET, parent = lm })
	tDome.Shape = Enum.PartType.Ball
	local tEave = makeSmoothPart({ name = "RooftopDomeGoldEave", size = Vector3.new(0.42, 6.4, 6.4), cf = CFrame.new(tx, FLOOR2_Y + 10.2, tz) * CFrame.Angles(0, 0, math.rad(90)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	tEave.Shape = Enum.PartType.Cylinder
	local tOrb = makeSmoothPart({
		name = "RooftopAquaBeaconOrb",
		size = Vector3.new(2.8, 2.8, 2.8),
		cf = CFrame.new(tx, FLOOR2_Y + 15.2, tz),
		color = C_AQUA,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	tOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(tOrb, "NightLantern")
	tOrb:SetAttribute("DayColor", C_AQUA)
	tOrb:SetAttribute("BobAmp", 0.28)
	tOrb:SetAttribute("BobSpeed", 1.9)
	tOrb:SetAttribute("SpinSpeed", 0.75)
	CollectionService:AddTag(tOrb, "StallFloatBob")
	for _, ang in ipairs({ 0, 90 }) do
		makeSmoothPart({ name = "RooftopBeaconCage", size = Vector3.new(3.2, 0.24, 0.24), cf = CFrame.new(tx, FLOOR2_Y + 15.2, tz) * CFrame.Angles(0, math.rad(ang), 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end
	local tSpire = makeSmoothPart({ name = "RooftopBeaconSpire", size = Vector3.new(0.36, 2.2, 0.36), cf = CFrame.new(tx, FLOOR2_Y + 17.5, tz), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local sp = Instance.new("ParticleEmitter")
	sp.Name = "AquaDomeSparkles"
	sp.Color = ColorSequence.new(C_AQUA, Color3.fromRGB(255, 255, 255))
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(1, 0) })
	sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
	sp.Lifetime = NumberRange.new(1.1, 2.0)
	sp.Rate = 10
	sp.Speed = NumberRange.new(1.4, 3.0)
	sp.SpreadAngle = Vector2.new(80, 80)
	sp.LightEmission = 0.95
	sp.Parent = tSpire

	-- =========================================================================
	-- 4. SWEEPING CANOPY DRAPES, FISH BANNERS, 6 JELLYFISH LAMPS & COASTAL PALMS!
	-- =========================================================================
	-- Sweeping Royal Violet & Sapphire Draped Canopy Valances along 1F Front Eaves!
	for _, vx in ipairs({ -10.8, -4.4, 2.4, 9.6 }) do
		makeSmoothPart({
			name = "EmporiumVioletDrape",
			size = Vector3.new(5.6, 0.32, 2.2),
			cf = CFrame.new(vx, FLOOR2_Y - 0.85, 5.2) * CFrame.Angles(math.rad(24), 0, 0),
			color = if (vx < 0) then C_ROYAL_B else C_VIOLET,
			parent = lm,
		})
	end
	-- Twin 2F Royal Blue Fish Banners + Central 1F Royal Purple Fish Banner (Front & Rear, clear of valances!)
	addFishBanner("UpperFishBanner_L", CFrame.new(-7.4, FLOOR2_Y + 3.4, 5.15), Vector3.new(2.15, 3.7, 0.14), C_ROYAL_B, Enum.NormalId.Back)
	addFishBanner("UpperFishBanner_R", CFrame.new(4.2, FLOOR2_Y + 3.4, 5.15), Vector3.new(2.15, 3.7, 0.14), C_ROYAL_B, Enum.NormalId.Back)
	addFishBanner("CenterPurpleBanner", CFrame.new(-7.6, FLOOR2_Y - 1.1, 6.22), Vector3.new(2.05, 3.2, 0.14), C_VIOLET, Enum.NormalId.Back)
	addFishBanner("RearFishBanner_L", CFrame.new(-7.4, FLOOR2_Y + 3.4, -6.38), Vector3.new(2.15, 3.7, 0.14), C_ROYAL_B, Enum.NormalId.Front)
	addFishBanner("RearFishBanner_R", CFrame.new(4.2, FLOOR2_Y + 3.4, -6.38), Vector3.new(2.15, 3.7, 0.14), C_ROYAL_B, Enum.NormalId.Front)

	-- 6 Hanging Bioluminescent Jellyfish Lamps (2F Lounge, 1F Archways, Front-Right Royal Stairs, 1F Interior, Rear Archway!)
	drawJellyfishLantern(lm, "Jellyfish_2FLounge",   Vector3.new(-13.8, FLOOR2_Y + 4.3,  3.2), C_VIOLET_L, C_AQUA, 0.92)
	drawJellyfishLantern(lm, "Jellyfish_1FLeft",     Vector3.new(-13.2, FLOOR2_Y - 1.7,  4.4), C_VIOLET_L, C_AQUA, 0.86)
	drawJellyfishLantern(lm, "Jellyfish_1FRight",    Vector3.new(  6.4, FLOOR2_Y - 1.6,  4.4), C_VIOLET_L, C_AQUA, 0.84)
	drawJellyfishLantern(lm, "Jellyfish_RoyalArch",  Vector3.new( 11.4, FLOOR2_Y - 1.4,  4.8), C_VIOLET_L, C_AQUA, 0.95)
	drawJellyfishLantern(lm, "Jellyfish_1FInterior", Vector3.new( -2.4, FLOOR2_Y - 1.5, -4.5), C_VIOLET_L, C_AQUA, 0.85)
	drawJellyfishLantern(lm, "Jellyfish_RearArch",   Vector3.new( -1.6, FLOOR2_Y - 1.4, -6.6), C_VIOLET_L, C_AQUA, 0.90)

	-- Lush Coastal Palms flanking the Coral Archways & 2F Terrace!
	local palmSpots = {
		{ x = 7.2,   y = FLOOR1_Y + 3.6, z = 5.4,  lean = 12 },
		{ x = 14.8,  y = FLOOR1_Y + 3.6, z = 5.0,  lean = -14 },
		{ x = -14.6, y = FLOOR2_Y + 2.0, z = -4.6, lean = 10 },
		{ x = -14.6, y = FLOOR1_Y + 2.4, z = -6.2, lean = 12 },
		{ x = 14.4,  y = FLOOR1_Y + 2.4, z = -6.2, lean = -12 },
	}
	for idx, ps in ipairs(palmSpots) do
		makeSmoothPart({ name = "EmporiumPalmTrunk_" .. tostring(idx), size = Vector3.new(0.46, 3.2, 0.46), cf = CFrame.new(ps.x, ps.y, ps.z) * CFrame.Angles(0, 0, math.rad(ps.lean)), color = theme.woodMid, parent = lm })
		for _, rotY in ipairs({ 0, 90, 180, 270 }) do
			makeSmoothPart({
				name = "EmporiumPalmLeaf",
				size = Vector3.new(2.3, 0.20, 0.86),
				cf = CFrame.new(ps.x, ps.y + 1.65, ps.z) * CFrame.Angles(0, math.rad(rotY), math.rad(22)),
				color = C_LEAF,
				parent = lm,
			})
		end
	end

	-- Extended Front-Left Waterfront Pier Bow & Gold Trim!
	local bowCF = CFrame.new(-15.6, -1.10, 4.4) * CFrame.Angles(0, math.rad(12), 0)
	makeSmoothPart({ name = "EmporiumPierBow", size = Vector3.new(4.8, 0.88, 2.0), cf = bowCF, color = theme.woodMid, parent = lm })
	makeSmoothPart({ name = "EmporiumPierBowGold", size = Vector3.new(5.0, 0.22, 2.16), cf = bowCF * CFrame.new(0, 0.44, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
end

-- Level 8: Oceanic Emporium (Legendary Craft — Monumental 2-Story Palace pushed forward toward Harbor Boulevard!)
local function buildOceanicEmporium(): Model
	local theme = LEVEL_THEMES[8]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv8"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Monumental Architecture Grid: V = 0.54 studs (~35.6w x ~15.8d pushed forward toward the road!)
	local g = MagicaVoxelKit.createGrid(0.54)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		pearl = { color = Color3.fromRGB(188, 196, 218) },
		stoneMid = { color = Color3.fromRGB(138, 150, 178) },
		stoneDark = { color = Color3.fromRGB(76, 84, 114) },
		gold = { color = Color3.fromRGB(234, 184, 58), material = Enum.Material.Metal },
		aquaCrystal = { color = Color3.fromRGB(68, 218, 248), material = Enum.Material.Neon, nightLantern = true },
		violet = { color = Color3.fromRGB(110, 54, 190) },
		royalBlue = { color = Color3.fromRGB(36, 104, 218) },
		coralPink = { color = Color3.fromRGB(244, 92, 162) },
		coralViolet = { color = Color3.fromRGB(172, 90, 244) },
		rope = { color = Color3.fromRGB(246, 206, 98), material = Enum.Material.Metal },
		iceBright = { color = Color3.fromRGB(234, 248, 255) },
		iceMid = { color = Color3.fromRGB(156, 224, 255) },
		lanternGlow = { color = theme.lanternColor, material = Enum.Material.Neon, nightLantern = true },
	}

	-- Helper: draws a Monumental Carved Coral Pillar inlaid with Glowing Aqua Crystal & Gold!
	local function drawCoralPillar(px: number, pz: number, yTop: number)
		g:fillBox(px, 3, pz, px + 1, yTop, pz + 1, "pearl", false)
		g:fillBox(px, 3, pz, px + 1, 4, pz + 1, "stoneDark", false)
		g:fillBox(px, 5, pz, px + 1, 5, pz + 1, "gold", false)
		g:fillBox(px, yTop - 1, pz, px + 1, yTop - 1, pz + 1, "gold", false)
		g:fillBox(px, yTop, pz, px + 1, yTop, pz + 1, "violet", false)
		g:fillBox(px, 7, pz + 1, px, yTop - 3, pz + 1, "aquaCrystal", false)
		g:fillBox(px, 7, pz, px, yTop - 3, pz, "aquaCrystal", false)
	end

	-- =========================================================================
	-- 1. EXTENDED GRAND WATERFRONT DOCK + FRONT-RIGHT ROYAL STAIRS + REAR STEPS!
	-- =========================================================================
	g:fillBox(-32, 0, -14, 32, 1, -13, "stoneDark", false)
	g:fillBox(-32, 0, 11, 32, 1, 12, "stoneDark", false)
	g:fillBox(-32, 0, -13, -31, 1, 11, "stoneMid", false)
	g:fillBox(31, 0, -13, 32, 1, 11, "stoneMid", false)
	-- Front-Right Premium Royal Entrance Staircase (ix = +14..+25, iz = +12..+13)
	g:fillBox(14, 0, 13, 25, 1, 13, "pearl", false)
	g:fillBox(15, 1, 12, 24, 1, 12, "gold", false)
	-- Rear Royal Entrance Steps (ix = -8..+8, iz = -15)
	g:fillBox(-8, 0, -15, 8, 1, -15, "pearl", false)
	g:fillBox(-7, 1, -14, 7, 1, -14, "gold", false)

	-- Wide Extended Mahogany & Pearl Pier Deck (iy = 2 -> top Y = -0.40)
	g:fillBox(-32, 2, -14, 32, 2, 12, "woodWarm", false)
	for _, sz in ipairs({ -10, -5, 0, 5, 9 }) do
		g:fillBox(-31, 2, sz, 31, 2, sz, "woodSeam", false)
	end
	g:fillBox(-32, 2, -14, 32, 2, -14, "pearl", false)
	g:fillBox(-32, 2, 12, 32, 2, 12, "pearl", false)
	g:fillBox(-32, 2, -13, -32, 2, 11, "pearl", false)
	g:fillBox(32, 2, -13, 32, 2, 11, "pearl", false)

	-- Ornate Dock Bollards with Glowing Aqua Crystal Gems & Gold Rail Chains (Front + Rear!)
	for _, bx in ipairs({ -31, -22, -12, -2, 8, 30 }) do
		g:fillBox(bx, 0, 11, bx + 1, 5, 12, "stoneMid", false)
		g:fillBox(bx, 6, 11, bx + 1, 6, 12, "gold", false)
		g:set(bx, 7, 12, "aquaCrystal")
	end
	for _, bx in ipairs({ -31, -15, 12, 30 }) do
		g:fillBox(bx, 0, -14, bx + 1, 5, -13, "stoneMid", false)
		g:fillBox(bx, 6, -14, bx + 1, 6, -13, "gold", false)
		g:set(bx, 7, -14, "aquaCrystal")
	end
	g:fillBox(-29, 4, 12, -23, 4, 12, "rope", false)
	g:fillBox(-20, 4, 12, -13, 4, 12, "rope", false)
	g:fillBox(-10, 4, 12, -3, 4, 12, "rope", false)
	g:fillBox(0, 4, 12, 7, 4, 12, "rope", false)

	-- =========================================================================
	-- 2. EXPANDED 1ST-FLOOR FISH DISPLAY COUNTER + CRUSHED ICE BED
	-- =========================================================================
	-- Counter spans ix: -20..+7, iz: +1..+7 -> crushed ice top at iy = 7 (local Y = +2.30!)
	g:fillBox(-20, 3, 1, 7, 6, 7, "stoneMid", false)
	g:fillBox(-20, 4, 7, 7, 4, 7, "royalBlue", false)
	g:fillBox(-20, 5, 7, 7, 5, 7, "gold", false)
	g:fillBox(-20, 7, 7, 7, 7, 7, "pearl", false)
	g:fillBox(-20, 7, 1, -20, 7, 7, "pearl", false)
	g:fillBox(7, 7, 1, 7, 7, 7, "pearl", false)
	g:fillBox(-20, 7, 1, 7, 8, 1, "pearl", false)
	for _, bx in ipairs({ -20, -11, -2, 7 }) do
		g:fillBox(bx, 3, 7, bx, 7, 7, "gold", false)
	end
	g:fillBox(-19, 7, 2, 6, 7, 6, "iceBright", false)
	g:fillBox(-16, 7, 3, -6, 7, 5, "iceMid", false)
	g:fillBox(-1, 7, 3, 5, 7, 5, "iceMid", false)

	-- =========================================================================
	-- 3. ENHANCED CORAL ARCHWAY COLONNADE (FRONT & REAR OPEN WALKABLE BAYS!)
	-- =========================================================================
	drawCoralPillar(-26, 8, 15)
	drawCoralPillar(-13, 8, 15)
	drawCoralPillar(10, 8, 15)
	drawCoralPillar(25, 8, 15)
	-- Rear Coral Colonnade Pillars framing Rear View 2-Story Palace!
	drawCoralPillar(-26, -11, 15)
	drawCoralPillar(-11, -11, 15)
	drawCoralPillar(10, -11, 15)
	drawCoralPillar(25, -11, 15)

	-- Gilded Archway Entablature Lintels (Front & Rear!)
	g:fillBox(-28, 15, 8, 28, 15, 9, "violet", false)
	g:fillBox(-28, 14, 9, 28, 14, 9, "gold", false)
	g:fillBox(-27, 15, -11, 27, 15, -10, "violet", false)
	g:fillBox(-27, 14, -11, 27, 14, -11, "gold", false)

	-- =========================================================================
	-- 4. REAR CRYSTAL SHRINE + VIBRANT CORAL PLANTERS (FRONT & REAR!)
	-- =========================================================================
	g:fillBox(-3, 3, -14, 3, 4, -11, "stoneDark", false)
	g:fillBox(-2, 5, -13, 2, 5, -12, "gold", false)
	g:fillBox(-1, 6, -13, 1, 8, -12, "aquaCrystal", false)

	local coralBeds = {
		{ -30, -28, 7, 9, "coralPink" },
		{ 9, 11, 10, 11, "coralPink" },
		{ 27, 29, 8, 10, "coralViolet" },
		{ -11, -9, -14, -12, "coralPink" },
		{ 7, 9, -14, -12, "coralViolet" },
		{ 27, 29, -11, -9, "coralPink" },
	}
	for _, cb in ipairs(coralBeds) do
		g:fillBox(cb[1], 3, cb[3], cb[2], 4, cb[4], "stoneDark", false)
		g:fillBox(cb[1], 5, cb[3], cb[2], 7, cb[4], cb[5], false)
	end

	-- Compile main monumental MagicaVoxel palace + Left Lounge Jellyfish Light (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(152, 122, 242),
		lightOffset = Vector3.new(-11.4, 11.2, 0.2),
		lightRange = 22,
		lightDayBrightness = 0.12,
		lightNightBrightness = 0.50,
		tagAsRemodel = false,
	})

	-- Five additional Night-Tide PointLights: Rooftop Aqua Dome Beacon (#2), Upper Reef Aquarium (#3),
	-- Lower Reef Aquarium (#4), 1F Interior Gallery (#5), and Rear Coral Shrine (#6)! (Sum = 3.05, zero blowout!)
	addNightLanternLight(model, "AquaDomeBeaconLight", Vector3.new(12.2, 21.8, -1.6), Color3.fromRGB(68, 218, 248), 32, 0.68, 0.12)
	addNightLanternLight(model, "UpperAquariumLight", Vector3.new(-1.6, 9.6, 0.6), Color3.fromRGB(64, 210, 246), 20, 0.52, 0.12)
	addNightLanternLight(model, "LowerAquariumLight", Vector3.new(-3.2, 3.2, 0.4), Color3.fromRGB(64, 210, 246), 16, 0.44, 0.12, true)
	addNightLanternLight(model, "EmporiumInteriorLight", Vector3.new(-2.4, 4.6, -4.5), Color3.fromRGB(136, 148, 240), 18, 0.42, 0.12, true)
	addNightLanternLight(model, "RearEmporiumLight", Vector3.new(-1.6, 4.2, -6.6), Color3.fromRGB(68, 218, 248), 18, 0.49, 0.12, true)

	-- Build Landmarks (Dual Reef Aquariums, Left Luxury Lounge + Parasol, Rooftop Aqua Dome, Walkable 2F & Stairs!)
	buildOceanicEmporiumLandmarks(model, theme)
	-- Build Colossal 3D Sculpted Celestial Marlin Statue crowning the Emporium!
	buildCelestialMarlinCrown(model, theme)
	-- Chalkboard Menu beside Front-Right Royal Entrance Stairs
	buildChalkboardMenu(model, theme, CFrame.new(5.2, -0.36, 5.95) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds a sculpted curved Pearl-Ivory Whale-Bone Rib Archway with flanking ribs & gold brackets!
local function buildWhaleBoneArch(
	parent: Instance,
	namePrefix: string,
	pLeft: Vector3,
	pRight: Vector3,
	archHeight: number,
	ribDroop: number,
	numRibs: number
)
	local C_IVORY = Color3.fromRGB(242, 234, 214)
	local C_IVORY_S = Color3.fromRGB(210, 198, 174)
	local C_GOLD = Color3.fromRGB(246, 198, 66)

	local segs = 8
	local pts: { Vector3 } = {}
	for i = 0, segs do
		local t = i / segs
		local base = pLeft:Lerp(pRight, t)
		local lift = math.sin(t * math.pi) * archHeight
		table.insert(pts, Vector3.new(base.X, base.Y + lift, base.Z))
	end

	for i = 1, segs do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) * 0.5
		local len = (b - a).Magnitude + 0.22
		local thick = 0.52 + math.sin(((i - 0.5) / segs) * math.pi) * 0.42
		makeSmoothPart({
			name = namePrefix .. "_Spine_" .. tostring(i),
			size = Vector3.new(thick, thick * 1.15, len),
			cf = CFrame.lookAt(mid, b),
			color = C_IVORY,
			parent = parent,
		})
	end

	-- Golden clasp rings anchoring arch ends & crown
	for _, idx in ipairs({ 2, 5, 8 }) do
		makeSmoothPart({
			name = namePrefix .. "_GoldClasp",
			size = Vector3.new(1.08, 1.08, 0.34),
			cf = CFrame.lookAt(pts[idx], pts[math.min(segs + 1, idx + 1)]),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = parent,
		})
	end

	-- Downward-curving whale ribs branching symmetrically off the main ivory spine!
	if numRibs > 0 and ribDroop > 0.2 then
		local spanDir = (pRight - pLeft)
		local outNormal = Vector3.new(-spanDir.Z, 0, spanDir.X)
		if outNormal.Magnitude > 0.01 then
			outNormal = outNormal.Unit
		else
			outNormal = Vector3.new(0, 0, 1)
		end
		for r = 1, numRibs do
			local t = r / (numRibs + 1)
			local base = pLeft:Lerp(pRight, t)
			local origin = Vector3.new(base.X, base.Y + math.sin(t * math.pi) * archHeight, base.Z)
			local ribTip = origin + outNormal * (ribDroop * 0.45) + Vector3.new(0, -ribDroop, 0)
			makeSmoothPart({
				name = namePrefix .. "_Rib_" .. tostring(r),
				size = Vector3.new(0.32, 0.38, (ribTip - origin).Magnitude),
				cf = CFrame.lookAt((origin + ribTip) * 0.5, ribTip),
				color = C_IVORY_S,
				parent = parent,
			})
		end
	end
end

-- Helper: builds the Giant Sculpted 3D Bioluminescent Celestial Jellyfish crowning Level 9's Rooftop Dome!
local function buildCelestialJellyfishCrown(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.42)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bellOuter = { color = Color3.fromRGB(72, 34, 168) },
		bellDeep = { color = Color3.fromRGB(36, 18, 96) },
		bellGlow = { color = Color3.fromRGB(64, 212, 246), material = Enum.Material.Neon, nightLantern = true },
		bellViolet = { color = Color3.fromRGB(142, 84, 232) },
		bellRim = { color = Color3.fromRGB(168, 226, 255), material = Enum.Material.Neon, nightLantern = true },
		gold = { color = Color3.fromRGB(218, 168, 48), material = Enum.Material.Metal },
	}

	-- Sculpted High-Contrast Umbrella Bell (deep royal violet exterior + concentrated glowing aqua inner heart!)
	for iy = 0, 6 do
		local t = iy / 6
		local r = math.max(1.5, math.sqrt(math.max(0, 1 - t * t * 0.85)) * 7.8)
		local ri = math.floor(r + 0.5)
		local role = if iy == 0 then "bellRim" elseif iy == 1 then "bellGlow" elseif iy <= 3 then "bellOuter" elseif iy <= 5 then "bellDeep" else "bellViolet"
		g:fillBox(-ri, iy, -math.floor(ri * 0.72), ri, iy, math.floor(ri * 0.72), role, false)
		g:fillBox(-math.floor(ri * 0.72), iy, -ri, math.floor(ri * 0.72), iy, ri, role, false)
	end
	-- Burnished Golden Halo Crest Ring around lower bell margin + Crown Finial
	g:fillBox(-7, 0, -2, -7, 0, 2, "gold", false)
	g:fillBox(7, 0, -2, 7, 0, 2, "gold", false)
	g:fillBox(-2, 0, 7, 2, 0, 7, "gold", false)
	g:fillBox(-2, 0, -7, 2, 0, -7, "gold", false)
	g:set(0, 7, 0, "gold")

	-- 8 Flowing Luminous Tentacles streaming gracefully down into the Rooftop Glass Jellyfish Dome!
	local tendrilSpots = {
		{ -5, -2, 12, "bellGlow" }, { 5, -2, 11, "bellViolet" },
		{ -4,  3, 13, "bellViolet" }, { 4,  3, 12, "bellGlow" },
		{ -2, -4, 15, "bellGlow" }, { 2, -4, 14, "bellViolet" },
		{ -1,  2, 16, "bellRim" }, { 1,  1, 15, "bellGlow" },
	}
	for _, ts in ipairs(tendrilSpots) do
		g:fillBox(ts[1], -ts[3], ts[2], ts[1], -1, ts[2], ts[4], false)
	end

	local jellyModel = MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofCelestialJellyfish",
		originCF = CFrame.new(-1.8, 25.6, -2.2),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
	if jellyModel then
		-- Animated levitating Celestial Jellyfish Crown!
		local piv = makeSmoothPart({
			name = "JellyFloatPivot",
			size = Vector3.new(0.3, 0.3, 0.3),
			cf = CFrame.new(-1.8, 25.6, -2.2),
			color = Color3.fromRGB(255, 255, 255),
			transparency = 1,
			castShadow = false,
			parent = jellyModel,
		})
		jellyModel.PrimaryPart = piv
		jellyModel:SetAttribute("BobAmp", 0.72)
		jellyModel:SetAttribute("BobSpeed", 1.55)
		jellyModel:SetAttribute("SpinSpeed", 0.24)
		CollectionService:AddTag(jellyModel, "StallFloatBob")
	end
end

-- Helper: builds Level 9's Deep Walkable 3-Story Sanctuary, 2-Flight Curved Grand Staircase,
-- Grand Whale-Bone Archways, Rooftop Celestial Jellyfish Dome, Towering Ethereal Crystal Spire,
-- Dual Panoramic Reef Aquariums, Carved Gothic Facades, Deep Rear Coral Fountain Shrine & 360° Rear View!
local function buildEtherealSanctuaryLandmarks(parent: Model, theme: TierTheme)
	local lm = Instance.new("Model")
	lm.Name = "EtherealSanctuaryLandmarks"
	lm.Parent = parent

	local C_GOLD = Color3.fromRGB(216, 166, 46)       -- Burnished Antique Gold (high contrast!)
	local C_PEARL = Color3.fromRGB(72, 82, 120)       -- Deep Twilight Slate-Stone (replaces washed-out white!)
	local C_IVORY = Color3.fromRGB(224, 212, 192)     -- Warm Carved Whale-Bone Ivory
	local C_STONE_D = Color3.fromRGB(44, 52, 82)      -- Deep Abyssal Obsidian-Slate
	local C_AQUA = Color3.fromRGB(64, 218, 246)       -- Rich Bioluminescent Aqua
	local C_WATER = Color3.fromRGB(22, 118, 198)      -- Deep Ocean Sapphire Water
	local C_VIOLET = Color3.fromRGB(56, 26, 124)      -- Rich Royal Obsidian-Violet
	local C_VIOLET_L = Color3.fromRGB(134, 78, 224)   -- Deep Amethyst Crystal
	local C_CORAL_P = Color3.fromRGB(214, 68, 142)    -- Rich Deep Reef Coral Pink
	local C_CORAL_O = Color3.fromRGB(224, 118, 56)    -- Deep Amber Coral

	local FLOOR1_Y = -0.35
	local MID_Y = 3.30
	local FLOOR2_Y = 6.95

	-- Helper: builds an open-windowed Panoramic Abyssal Reef Aquarium Tank (Front + Back translucent glass!)
	local function buildSanctuaryTank(tankName: string, center: Vector3, w: number, h: number, d: number, numFish: number)
		makeWalkablePart({
			name = tankName .. "_Base",
			size = Vector3.new(w + 0.4, 0.72, d + 0.4),
			cf = CFrame.new(center.X, center.Y + 0.36, center.Z),
			color = C_STONE_D,
			parent = lm,
		})
		makeSmoothPart({
			name = tankName .. "_TopGold",
			size = Vector3.new(w + 0.5, 0.36, d + 0.5),
			cf = CFrame.new(center.X, center.Y + h, center.Z),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = lm,
		})
		makeWalkablePart({
			name = tankName .. "_Collider",
			size = Vector3.new(w, h, d),
			cf = CFrame.new(center.X, center.Y + h * 0.5, center.Z),
			transparency = 1,
			castShadow = false,
			parent = lm,
		})
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				makeSmoothPart({
					name = tankName .. "_CornerGold",
					size = Vector3.new(0.34, h, 0.34),
					cf = CFrame.new(center.X + sx * (w * 0.5), center.Y + h * 0.5, center.Z + sz * (d * 0.5)),
					color = C_GOLD,
					material = Enum.Material.Metal,
					parent = lm,
				})
			end
		end
		makeSmoothPart({
			name = tankName,
			size = Vector3.new(w - 0.16, h - 0.78, d - 0.12),
			cf = CFrame.new(center.X, center.Y + 0.72 + (h - 0.78) * 0.5, center.Z),
			color = Color3.fromRGB(116, 224, 255),
			material = Enum.Material.Glass,
			transparency = 0.56,
			castShadow = false,
			parent = lm,
		})
		makeSmoothPart({
			name = tankName .. "_Water",
			size = Vector3.new(w - 0.55, h - 1.15, d - 0.50),
			cf = CFrame.new(center.X, center.Y + 0.78 + (h - 1.15) * 0.5, center.Z),
			color = C_WATER,
			material = Enum.Material.Glass,
			transparency = 0.72,
			castShadow = false,
			parent = lm,
		})
		local coralCols = { C_CORAL_P, C_VIOLET_L, C_CORAL_O, C_CORAL_P }
		for i = 1, 4 do
			local frac = (i - 2.5) / 2.2
			makeSmoothPart({
				name = tankName .. "_Coral_" .. tostring(i),
				size = Vector3.new(1.45, 1.2 + (i % 2) * 0.6, 0.90),
				cf = CFrame.new(center.X + frac * (w * 0.40), center.Y + 1.3, center.Z + ((i % 2 == 0) and 0.25 or -0.25)),
				color = coralCols[i],
				parent = lm,
			})
		end
		local fishCols = { C_AQUA, C_VIOLET_L, C_GOLD, C_CORAL_P, C_AQUA, C_GOLD }
		for i = 1, numFish do
			local fracX = ((i - 1) / math.max(1, numFish - 1)) * 2 - 1
			local fy = center.Y + 2.0 + ((i * 7) % 3) * 0.90
			local fz = center.Z + ((i % 2 == 0) and 0.30 or -0.30)
			local fCol = fishCols[((i - 1) % #fishCols) + 1]
			local rf = makeSmoothPart({
				name = tankName .. "_Fish_" .. tostring(i),
				size = Vector3.new(1.30, 0.46, 0.34),
				cf = CFrame.new(center.X + fracX * (w * 0.36), fy, fz) * CFrame.Angles(0, math.rad((i % 2 == 0) and 16 or -18), 0),
				color = fCol,
				material = Enum.Material.Neon,
				castShadow = false,
				parent = lm,
			})
			CollectionService:AddTag(rf, "NightLantern")
			rf:SetAttribute("DayColor", fCol)
			rf:SetAttribute("BobAmp", 0.20)
			rf:SetAttribute("BobSpeed", 1.65 + (i % 3) * 0.25)
			rf:SetAttribute("SwayX", 0.65)
			CollectionService:AddTag(rf, "StallFloatBob")
		end
	end

	-- Helper: Tideweave Royal Purple & Gold Trident Banner (🔱)
	local function addTideweaveBanner(name: string, cf: CFrame, size: Vector3, face: Enum.NormalId)
		local b = makeSmoothPart({ name = name, size = size, cf = cf, color = C_VIOLET, parent = lm })
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 55
		sg.LightInfluence = 0.2
		sg.Parent = b
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = C_VIOLET
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local st = Instance.new("UIStroke")
		st.Thickness = 6
		st.Color = C_GOLD
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Parent = bg
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.8, 0, 0.72, 0)
		lbl.Position = UDim2.new(0.1, 0, 0.14, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Banner
		lbl.Text = "🔱"
		lbl.TextColor3 = C_GOLD
		lbl.TextScaled = true
		lbl.Parent = bg
	end

	-- =========================================================================
	-- 0. DEEP WALKABLE 2-STORY FLOORS, 2-FLIGHT CURVED GRAND STAIRCASE & 1F HALL!
	-- =========================================================================
	-- Deep Walkable 1st-Floor Enchanted Dock (38.2w x 20.2d, top Y = -0.35!) + Front-Right & Rear Entry Ramps!
	makeWalkablePart({
		name = "WalkableFloor_1F",
		size = Vector3.new(38.2, 1.20, 20.2),
		cf = CFrame.new(0, FLOOR1_Y - 0.60, -1.96),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	addSmoothEntryRamp(lm, "EntryRamp_FrontRight", Vector3.new(12.2, FLOOR_Y, 8.95), Vector3.new(0, 0, -1), 6.2, 1.20, 1.65)
	addSmoothEntryRamp(lm, "EntryRamp_Rear", Vector3.new(0, FLOOR_Y, -12.80), Vector3.new(0, 0, 1), 8.6, 1.20, 1.55)
	-- Solid collider covering ONLY the expanded luxury crushed-ice counter
	makeWalkablePart({
		name = "CounterCollider",
		size = Vector3.new(16.2, 2.80, 4.00),
		cf = CFrame.new(-3.9, FLOOR1_Y + 1.40, 3.36),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})

	-- Deep Walkable 2nd-Floor Aquatic Observation Deck (32.4w x 17.0d! Open curved-stair cutout X:+9.8..+15.6, Z:-7.6..+6.2)
	local deckThick = 0.48
	local deckMidY = FLOOR2_Y - deckThick * 0.5
	makeWalkablePart({
		name = "WalkableFloor_2F",
		size = Vector3.new(26.6, deckThick, 17.0),
		cf = CFrame.new(-3.5, deckMidY, -2.30),
		color = theme.woodWarm,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_RearLanding",
		size = Vector3.new(4.8, deckThick, 3.2),
		cf = CFrame.new(12.2, deckMidY, -9.20),
		color = theme.woodWarm,
		parent = lm,
	})
	-- Grounded East-Rear Support Columns anchoring 2F Rear Landing & Stair Mid-Landing solidly to 1F!
	for _, sc in ipairs({ { 14.2, -10.4, FLOOR2_Y - FLOOR1_Y }, { 14.2, -7.8, FLOOR2_Y - FLOOR1_Y }, { 13.5, -1.2, MID_Y - FLOOR1_Y } }) do
		makeSmoothPart({ name = "StairSupportCol", size = Vector3.new(0.76, sc[3], 0.76), cf = CFrame.new(sc[1], FLOOR1_Y + sc[3] * 0.5, sc[2]), color = C_STONE_D, parent = lm })
		makeSmoothPart({ name = "StairSupportCap", size = Vector3.new(0.98, 0.30, 0.98), cf = CFrame.new(sc[1], FLOOR1_Y + sc[3] - 0.16, sc[2]), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end
	-- Gleaming Gold & Pearl 2nd-Floor Sanctuary Cornice Trim wrapping Front & Deep Rear!
	makeSmoothPart({ name = "Deck2F_GoldFront", size = Vector3.new(27.0, 0.44, 0.38), cf = CFrame.new(-3.5, deckMidY, 6.28), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "Deck2F_GoldRear", size = Vector3.new(31.6, 0.44, 0.38), cf = CFrame.new(-1.1, deckMidY, -10.88), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- 2-FLIGHT GRAND STAIRCASE (Cleanly aligned on X = 12.0: Flight 1 -> Mid-Landing -> Flight 2 -> Unobstructed 2F Rear Landing!)
	-- Flight 1: Z = +5.4 -> +0.4 (Y: -0.35 -> +3.30, smooth 36° climb!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp",
		bottomCenter = Vector3.new(12.0, FLOOR1_Y, 5.4),
		climbDir = Vector3.new(0, 0, -1),
		width = 3.2,
		height = MID_Y - FLOOR1_Y,
		runLength = 5.0,
		numSteps = 6,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})
	-- Flush Mid-Landing Platform (X: +10.2..+13.8, Z: -2.8..+0.4, Y = +3.30)
	makeWalkablePart({
		name = "StairMidLanding",
		size = Vector3.new(3.6, 0.42, 3.2),
		cf = CFrame.new(12.0, MID_Y - 0.21, -1.20),
		color = C_PEARL,
		parent = lm,
	})
	addWalkableRailing(lm, "MidLanding_OuterRail", Vector3.new(13.7, MID_Y, -2.7), Vector3.new(13.7, MID_Y, 0.3), 2.1, theme.woodDark, C_GOLD, Enum.Material.Metal)
	-- Flight 2: Z = -2.6 -> -7.6 (Y: +3.30 -> +6.95, smooth 36° climb right onto unobstructed 2F Rear Landing!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp_2",
		bottomCenter = Vector3.new(12.0, MID_Y, -2.6),
		climbDir = Vector3.new(0, 0, -1),
		width = 3.2,
		height = FLOOR2_Y - MID_Y,
		runLength = 5.0,
		numSteps = 6,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})

	-- Solid Waist-High Golden Sanctuary Balustrades wrapping Front, Left, Deep Rear & Stairwell!
	local rH = 2.25
	addWalkableRailing(lm, "Rail2F_Front", Vector3.new(-16.65, FLOOR2_Y, 6.05), Vector3.new(9.65, FLOOR2_Y, 6.05), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Left", Vector3.new(-16.65, FLOOR2_Y, -10.65), Vector3.new(-16.65, FLOOR2_Y, 6.05), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Rear", Vector3.new(-16.65, FLOOR2_Y, -10.65), Vector3.new(14.45, FLOOR2_Y, -10.65), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_RightRear", Vector3.new(14.45, FLOOR2_Y, -10.65), Vector3.new(14.45, FLOOR2_Y, -7.65), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_StairGuard", Vector3.new(9.75, FLOOR2_Y, -7.55), Vector3.new(9.75, FLOOR2_Y, 6.05), rH, theme.woodDark, C_GOLD, Enum.Material.Metal)

	-- =========================================================================
	-- 1. DUAL PANORAMIC REEF AQUARIUMS + DEEP REAR 1F SANCTUARY HALL & FOUNTAIN!
	-- =========================================================================
	buildSanctuaryTank("LowerSanctuaryTank", Vector3.new(-3.4, FLOOR1_Y, -0.2), 13.4, 6.20, 2.4, 6)
	buildSanctuaryTank("UpperSanctuaryTank", Vector3.new(-2.4, FLOOR2_Y, -1.6), 11.4, 5.65, 3.2, 6)

	-- Deep Rear 1st-Floor Sanctuary Hall (Z: -10.6..-2.6): Glowing Star-Constellation Mosaic, Coral Fountain, Reliquary & Vaults!
	makeSmoothPart({ name = "SanctuaryConstellationBase", size = Vector3.new(18.6, 0.08, 6.2), cf = CFrame.new(-2.0, FLOOR1_Y + 0.04, -6.4), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "SanctuaryConstellationGlow", size = Vector3.new(12.4, 0.09, 1.4), cf = CFrame.new(-2.0, FLOOR1_Y + 0.05, -6.4), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	-- Central Deep Rear Coral Fountain Shrine (X = -1.8, Z = -9.6) with Levitating Animated Crystal!
	local fBasin = makeWalkablePart({ name = "RearCoralFountainBasin", size = Vector3.new(0.85, 4.8, 4.8), cf = CFrame.new(-1.8, FLOOR1_Y + 0.42, -9.6) * CFrame.Angles(0, 0, math.rad(90)), color = C_STONE_D, parent = lm })
	fBasin.Shape = Enum.PartType.Cylinder
	local fWater = makeSmoothPart({ name = "RearCoralFountainWater", size = Vector3.new(0.24, 4.2, 4.2), cf = CFrame.new(-1.8, FLOOR1_Y + 0.88, -9.6) * CFrame.Angles(0, 0, math.rad(90)), color = C_WATER, material = Enum.Material.Glass, transparency = 0.25, castShadow = false, parent = lm })
	fWater.Shape = Enum.PartType.Cylinder
	local fMist = Instance.new("ParticleEmitter")
	fMist.Name = "FountainSplashMist"
	fMist.Color = ColorSequence.new(Color3.fromRGB(168, 246, 255), Color3.fromRGB(240, 252, 255))
	fMist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 0) })
	fMist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 1) })
	fMist.Lifetime = NumberRange.new(0.7, 1.3)
	fMist.Rate = 10
	fMist.Speed = NumberRange.new(2.4, 4.4)
	fMist.Acceleration = Vector3.new(0, -6.5, 0)
	fMist.EmissionDirection = Enum.NormalId.Right
	fMist.SpreadAngle = Vector2.new(36, 36)
	fMist.LightEmission = 0.55
	fMist.Parent = fWater
	local fCrystal = makeSmoothPart({ name = "RearCoralFountainCrystal", size = Vector3.new(1.25, 3.2, 1.25), cf = CFrame.new(-1.8, FLOOR1_Y + 2.55, -9.6) * CFrame.Angles(0, math.rad(45), 0), color = C_VIOLET_L, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(fCrystal, "NightLantern")
	fCrystal:SetAttribute("DayColor", C_VIOLET_L)
	fCrystal:SetAttribute("BobAmp", 0.36)
	fCrystal:SetAttribute("BobSpeed", 1.9)
	fCrystal:SetAttribute("SpinSpeed", 0.72)
	CollectionService:AddTag(fCrystal, "StallFloatBob")

	-- Better Front & Rear Architectural Facades: Carved Gothic-Nautical Colonnade Arch Spandrels & Golden Keystones!
	for _, zFace in ipairs({ 6.08, -10.82 }) do
		for _, bayX in ipairs({ -12.2, -2.4, 5.4 }) do
			-- Carved dark-slate arched lintel brackets + burnished gold keystone crest
			makeSmoothPart({ name = "SanctuaryFacadeBracketL", size = Vector3.new(2.2, 0.52, 0.38), cf = CFrame.new(bayX - 2.6, FLOOR2_Y - 1.15, zFace) * CFrame.Angles(0, 0, math.rad(28)), color = C_STONE_D, parent = lm })
			makeSmoothPart({ name = "SanctuaryFacadeBracketR", size = Vector3.new(2.2, 0.52, 0.38), cf = CFrame.new(bayX + 2.6, FLOOR2_Y - 1.15, zFace) * CFrame.Angles(0, 0, math.rad(-28)), color = C_STONE_D, parent = lm })
			makeSmoothPart({ name = "SanctuaryFacadeKeystone", size = Vector3.new(1.05, 1.05, 0.44), cf = CFrame.new(bayX, FLOOR2_Y - 0.35, zFace) * CFrame.Angles(0, 0, math.rad(45)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
			local kGem = makeSmoothPart({ name = "SanctuaryFacadeRune", size = Vector3.new(0.44, 0.44, 0.48), cf = CFrame.new(bayX, FLOOR2_Y - 0.35, zFace) * CFrame.Angles(0, 0, math.rad(45)), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
			CollectionService:AddTag(kGem, "NightLantern")
			kGem:SetAttribute("DayColor", C_AQUA)
		end
	end
	-- Warm Antique Brass Dock Sconce Lanterns flanking the Front-Right Royal Stairs!
	for _, lx in ipairs({ 9.6, 15.8 }) do
		makeSmoothPart({ name = "SanctuaryStairPost", size = Vector3.new(0.56, 3.1, 0.56), cf = CFrame.new(lx, FLOOR1_Y + 1.55, 7.2), color = C_STONE_D, parent = lm })
		makeSmoothPart({ name = "SanctuaryStairCap", size = Vector3.new(0.84, 0.28, 0.84), cf = CFrame.new(lx, FLOOR1_Y + 3.2, 7.2), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
		local warmBulb = makeSmoothPart({ name = "SanctuaryStairWarmOrb", size = Vector3.new(0.56, 0.72, 0.56), cf = CFrame.new(lx, FLOOR1_Y + 3.68, 7.2), color = Color3.fromRGB(255, 198, 92), material = Enum.Material.Neon, castShadow = false, parent = lm })
		CollectionService:AddTag(warmBulb, "NightLantern")
		warmBulb:SetAttribute("DayColor", Color3.fromRGB(255, 198, 92))
	end
	-- Pearl Reliquary Altar (Rear-Left) & Twin Abyssal Gold Treasure Vaults (Rear-Right)
	makeSmoothPart({ name = "PearlReliquaryBase", size = Vector3.new(4.2, 1.75, 2.0), cf = CFrame.new(-12.2, FLOOR1_Y + 0.88, -6.8), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "PearlReliquaryGold", size = Vector3.new(4.5, 0.28, 2.2), cf = CFrame.new(-12.2, FLOOR1_Y + 1.82, -6.8), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local relOrb = makeSmoothPart({ name = "PearlReliquaryOrb", size = Vector3.new(1.25, 1.25, 1.25), cf = CFrame.new(-12.2, FLOOR1_Y + 2.60, -6.8), color = C_PEARL, material = Enum.Material.Neon, castShadow = false, parent = lm })
	relOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(relOrb, "NightLantern")
	relOrb:SetAttribute("DayColor", C_AQUA)
	for _, vx in ipairs({ 4.6, 7.6 }) do
		makeSmoothPart({ name = "AbyssalVaultChest", size = Vector3.new(2.3, 1.35, 1.65), cf = CFrame.new(vx, FLOOR1_Y + 0.68, -7.8), color = theme.woodDark, parent = lm })
		makeSmoothPart({ name = "AbyssalVaultGold", size = Vector3.new(2.4, 0.36, 1.75), cf = CFrame.new(vx, FLOOR1_Y + 1.42, -7.8), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end

	-- =========================================================================
	-- 2. GRAND PEARL-IVORY WHALE-BONE ARCHWAYS (FRONT, ROOFTOP RIB CAGE & REAR!)
	-- =========================================================================
	-- Iconic Sweeping Front-Left Grand Whale-Bone Entrance Arch!
	buildWhaleBoneArch(lm, "GrandWhaleBoneArch_FrontL", Vector3.new(-17.8, FLOOR1_Y + 2.2, 6.2), Vector3.new(-5.6, FLOOR1_Y + 2.2, 6.2), 8.2, 2.8, 5)
	-- Dramatic Rooftop Whale-Bone Rib Cage flanking the Celestial Jellyfish Dome!
	buildWhaleBoneArch(lm, "RooftopWhaleRibs_Front", Vector3.new(-14.6, FLOOR2_Y + 6.4, 4.6), Vector3.new(8.8, FLOOR2_Y + 6.4, 4.6), 4.6, 3.6, 6)
	-- Deep Rear Whale-Bone Sanctuary Arches (trimmed cleanly west of the staircase at X = +8.6 so zero ribs poke through stairs!)
	buildWhaleBoneArch(lm, "RearWhaleBoneArch_1F", Vector3.new(-15.6, FLOOR1_Y + 2.2, -10.8), Vector3.new(8.6, FLOOR1_Y + 2.2, -10.8), 6.2, 2.2, 5)
	buildWhaleBoneArch(lm, "RearWhaleBoneArch_2F", Vector3.new(-14.6, FLOOR2_Y + 6.2, -10.6), Vector3.new(8.4, FLOOR2_Y + 6.2, -10.6), 5.2, 2.4, 5)

	-- =========================================================================
	-- 3. WALKABLE 3RD-FLOOR SKY-DOME MEZZANINE, CELESTIAL JELLYFISH DOME & ETHEREAL SPIRE!
	-- =========================================================================
	local FLOOR3_Y = 13.75
	-- 6 Upper Pearl & Gold Sanctuary Columns supporting the walkable 3rd-floor Sky-Dome Deck!
	for _, cp in ipairs({ { -15.0, 4.8 }, { -15.0, -9.2 }, { -8.6, 4.8 }, { 4.4, 4.8 }, { -8.6, -9.2 }, { 4.4, -9.2 } }) do
		makeSmoothPart({ name = "UpperSanctuaryCol", size = Vector3.new(0.98, 6.4, 0.98), cf = CFrame.new(cp[1], FLOOR2_Y + 3.2, cp[2]), color = C_PEARL, parent = lm })
		makeSmoothPart({ name = "UpperSanctuaryColCap", size = Vector3.new(1.24, 0.40, 1.24), cf = CFrame.new(cp[1], FLOOR2_Y + 6.25, cp[2]), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end

	-- Walkable 2F -> 3F West Sky Staircase (X = -12.6, climbing smoothly rearward Z = +4.4 -> -3.4, slope 41°!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp_3F",
		bottomCenter = Vector3.new(-12.6, FLOOR2_Y, 4.4),
		climbDir = Vector3.new(0, 0, -1),
		width = 2.8,
		height = FLOOR3_Y - FLOOR2_Y,
		runLength = 7.8,
		numSteps = 10,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})

	-- Walkable 3rd-Floor Sky-Dome Mezzanine (3 flush slabs leaving open stairwell cutout X: -14.2..-11.0, Z: -3.4..+4.4!)
	local f3MidY = FLOOR3_Y - 0.24
	makeWalkablePart({
		name = "WalkableFloor_3F",
		size = Vector3.new(20.6, 0.48, 16.4),
		cf = CFrame.new(-0.7, f3MidY, -2.2),
		color = C_VIOLET,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_3F_WestRearLanding",
		size = Vector3.new(4.4, 0.48, 7.0),
		cf = CFrame.new(-13.2, f3MidY, -6.9),
		color = C_VIOLET,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_3F_WestFrontStrip",
		size = Vector3.new(4.4, 0.48, 1.6),
		cf = CFrame.new(-13.2, f3MidY, 5.2),
		color = C_VIOLET,
		parent = lm,
	})
	-- Solid Waist-High Golden 3rd-Floor Sky Balustrades (CanCollide = true!)
	local r3H = 2.15
	addWalkableRailing(lm, "Rail3F_Front", Vector3.new(-15.2, FLOOR3_Y, 5.85), Vector3.new(9.4, FLOOR3_Y, 5.85), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_Left", Vector3.new(-15.2, FLOOR3_Y, -10.25), Vector3.new(-15.2, FLOOR3_Y, 5.85), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_Rear", Vector3.new(-15.2, FLOOR3_Y, -10.25), Vector3.new(9.4, FLOOR3_Y, -10.25), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_Right", Vector3.new(9.4, FLOOR3_Y, -10.25), Vector3.new(9.4, FLOOR3_Y, 5.85), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_StairGuard", Vector3.new(-10.9, FLOOR3_Y, -3.3), Vector3.new(-10.9, FLOOR3_Y, 4.4), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)

	-- 3rd-Floor Sky-Dome Furnishings: Interactive Abyssal Sky Telescope, Palace Trophy Pedestal & 3F Coral Planters!
	makeSmoothPart({ name = "SkyTelescopeStand", size = Vector3.new(0.40, 2.3, 0.40), cf = CFrame.new(-8.2, FLOOR3_Y + 1.15, 4.6), color = C_STONE_D, parent = lm })
	local skyScope = makeSmoothPart({ name = "AbyssalSkyTelescope", size = Vector3.new(2.6, 0.46, 0.46), cf = CFrame.new(-8.2, FLOOR3_Y + 2.45, 4.6) * CFrame.Angles(0, math.rad(90), math.rad(16)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	skyScope.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(skyScope, "PalaceSkyTelescope")
	-- 3rd-Floor Prestige Trophy Pedestal (showcases plot owner's prized TrophyFishId figurine!)
	makeSmoothPart({ name = "PalaceTrophyPlinth", size = Vector3.new(2.2, 1.65, 2.2), cf = CFrame.new(5.6, FLOOR3_Y + 0.825, 4.4), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "PalaceTrophyGoldRim", size = Vector3.new(2.45, 0.28, 2.45), cf = CFrame.new(5.6, FLOOR3_Y + 1.72, 4.4), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "PalaceTrophyAnchor", size = Vector3.new(0.4, 0.4, 0.4), cf = CFrame.new(5.6, FLOOR3_Y + 3.05, 4.4), color = C_AQUA, transparency = 1, castShadow = false, parent = lm })
	for _, cx in ipairs({ -13.6, 7.6 }) do
		makeSmoothPart({ name = "Sky3F_CoralPot", size = Vector3.new(1.8, 1.0, 1.8), cf = CFrame.new(cx, FLOOR3_Y + 0.5, -8.8), color = C_STONE_D, parent = lm })
		makeSmoothPart({ name = "Sky3F_CoralBloom", size = Vector3.new(1.5, 1.9, 1.5), cf = CFrame.new(cx, FLOOR3_Y + 1.9, -8.8), color = if cx < 0 then C_CORAL_P else C_VIOLET_L, parent = lm })
	end

	-- Sweeping Deep Violet & Gold Sanctuary Roof Eaves flanking the 3rd-floor Sky Deck!
	makeSmoothPart({ name = "SanctuaryRoofFrontEave", size = Vector3.new(26.2, 0.34, 4.8), cf = CFrame.new(-3.2, FLOOR2_Y + 6.05, 6.2) * CFrame.Angles(math.rad(16), 0, 0), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "SanctuaryRoofRearEave", size = Vector3.new(26.2, 0.34, 5.2), cf = CFrame.new(-3.2, FLOOR2_Y + 6.05, -10.8) * CFrame.Angles(math.rad(-16), 0, 0), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "SanctuaryRoofGoldFront", size = Vector3.new(26.6, 0.32, 0.70), cf = CFrame.new(-3.2, FLOOR2_Y + 5.38, 8.45) * CFrame.Angles(math.rad(16), 0, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "SanctuaryRoofGoldRear", size = Vector3.new(26.6, 0.32, 0.70), cf = CFrame.new(-3.2, FLOOR2_Y + 5.38, -13.15) * CFrame.Angles(math.rad(-16), 0, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- COLOSSAL ROOFTOP CELESTIAL JELLYFISH GLASS DOME (seated on circular dark-slate plinth so ZERO glass pokes into 2F ceiling!)
	local dx, dy, dz = -1.8, FLOOR3_Y, -2.2
	local domeCol = makeWalkablePart({
		name = "JellyfishDomeCollider",
		size = Vector3.new(5.2, 11.4, 11.4),
		cf = CFrame.new(dx, dy + 2.6, dz) * CFrame.Angles(0, 0, math.rad(90)),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	domeCol.Shape = Enum.PartType.Cylinder
	local domePlinth = makeSmoothPart({
		name = "JellyfishDomePlinth",
		size = Vector3.new(1.40, 11.9, 11.9),
		cf = CFrame.new(dx, dy + 0.70, dz) * CFrame.Angles(0, 0, math.rad(90)),
		color = C_STONE_D,
		parent = lm,
	})
	domePlinth.Shape = Enum.PartType.Cylinder
	local domeRing = makeSmoothPart({
		name = "JellyfishDomeGoldBase",
		size = Vector3.new(0.44, 12.4, 12.4),
		cf = CFrame.new(dx, dy + 1.48, dz) * CFrame.Angles(0, 0, math.rad(90)),
		color = C_GOLD,
		material = Enum.Material.Metal,
		parent = lm,
	})
	domeRing.Shape = Enum.PartType.Cylinder
	local glassDome = makeSmoothPart({
		name = "CelestialJellyfishDome",
		size = Vector3.new(11.6, 8.2, 11.6),
		cf = CFrame.new(dx, dy + 4.35, dz),
		color = Color3.fromRGB(102, 218, 255),
		material = Enum.Material.Glass,
		transparency = 0.54,
		castShadow = false,
		parent = lm,
	})
	glassDome.Shape = Enum.PartType.Ball
	local abyssWater = makeSmoothPart({
		name = "JellyfishDomeWater",
		size = Vector3.new(10.2, 6.8, 10.2),
		cf = CFrame.new(dx, dy + 3.85, dz),
		color = C_WATER,
		material = Enum.Material.Glass,
		transparency = 0.68,
		castShadow = false,
		parent = lm,
	})
	abyssWater.Shape = Enum.PartType.Ball
	-- Glowing Reef Corals & Luminous Abyssal Orbs swirling inside the Glass Dome!
	for i, cOff in ipairs({ Vector3.new(-2.4, 2.4, 1.8), Vector3.new(2.6, 2.6, -1.6), Vector3.new(0, 2.2, 2.8), Vector3.new(-1.2, 2.8, -2.6) }) do
		makeSmoothPart({ name = "DomeCoral_" .. tostring(i), size = Vector3.new(1.6, 2.2, 1.4), cf = CFrame.new(Vector3.new(dx, dy, dz) + cOff), color = if i % 2 == 1 then C_CORAL_P else C_VIOLET_L, parent = lm })
	end
	-- Gleaming Front Golden Abyssal Pearl Medallion Beacon (facing Front Boulevard, animated hover!)
	local pearlRing = makeSmoothPart({ name = "AbyssalBeaconRing", size = Vector3.new(0.45, 3.6, 3.6), cf = CFrame.new(dx, dy + 2.4, dz + 5.8) * CFrame.Angles(0, math.rad(90), 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	pearlRing.Shape = Enum.PartType.Cylinder
	local pearlOrb = makeSmoothPart({ name = "AbyssalBeaconOrb", size = Vector3.new(2.2, 2.2, 2.2), cf = CFrame.new(dx, dy + 2.4, dz + 6.05), color = Color3.fromRGB(164, 214, 255), material = Enum.Material.Neon, castShadow = false, parent = lm })
	pearlOrb.Shape = Enum.PartType.Ball
	CollectionService:AddTag(pearlOrb, "NightLantern")
	pearlOrb:SetAttribute("DayColor", C_AQUA)
	pearlOrb:SetAttribute("BobAmp", 0.24)
	pearlOrb:SetAttribute("BobSpeed", 2.2)
	CollectionService:AddTag(pearlOrb, "StallFloatBob")

	-- TOWERING EAST-REAR CORNER ETHEREAL CRYSTAL SPIRE (Grounded all the way to 1F at X = +16.6, Z = -9.2, 100% clear of stairs!)
	local sx, sz = 16.6, -9.2
	local spireBaseH = (FLOOR2_Y + 7.6) - FLOOR1_Y
	makeSmoothPart({ name = "EtherealSpireBase", size = Vector3.new(4.0, spireBaseH, 4.0), cf = CFrame.new(sx, FLOOR1_Y + spireBaseH * 0.5, sz), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "EtherealSpireGoldBelt1", size = Vector3.new(4.3, 0.42, 4.3), cf = CFrame.new(sx, FLOOR2_Y, sz), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "EtherealSpireMid", size = Vector3.new(3.4, 4.2, 3.4), cf = CFrame.new(sx, FLOOR2_Y + 9.6, sz) * CFrame.Angles(0, math.rad(45), 0), color = C_PEARL, parent = lm })
	makeSmoothPart({ name = "EtherealSpireGoldRing", size = Vector3.new(4.4, 0.44, 4.4), cf = CFrame.new(sx, FLOOR2_Y + 7.6, sz), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "EtherealSpireGoldRing2", size = Vector3.new(3.7, 0.36, 3.7), cf = CFrame.new(sx, FLOOR2_Y + 11.7, sz) * CFrame.Angles(0, math.rad(45), 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	-- Translucent Deep Amethyst Crystal Housing around a concentrated glowing Neon Core (zero daytime glare!)
	makeSmoothPart({
		name = "EtherealMainShard",
		size = Vector3.new(2.5, 9.6, 2.5),
		cf = CFrame.new(sx, FLOOR2_Y + 16.5, sz) * CFrame.Angles(0, math.rad(45), 0),
		color = Color3.fromRGB(108, 48, 212),
		material = Enum.Material.Glass,
		transparency = 0.22,
		castShadow = false,
		parent = lm,
	})
	local mainCore = makeSmoothPart({
		name = "EtherealMainCore",
		size = Vector3.new(0.95, 8.2, 0.95),
		cf = CFrame.new(sx, FLOOR2_Y + 16.5, sz) * CFrame.Angles(0, math.rad(45), 0),
		color = C_VIOLET_L,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	CollectionService:AddTag(mainCore, "NightLantern")
	mainCore:SetAttribute("DayColor", C_VIOLET_L)
	-- Animated Levitating & Spinning Apex Crystal Shard!
	local apexShard = makeSmoothPart({
		name = "EtherealApexShard",
		size = Vector3.new(1.35, 4.5, 1.35),
		cf = CFrame.new(sx, FLOOR2_Y + 23.6, sz) * CFrame.Angles(0, math.rad(45), 0),
		color = C_AQUA,
		material = Enum.Material.Neon,
		castShadow = false,
		parent = lm,
	})
	CollectionService:AddTag(apexShard, "NightLantern")
	apexShard:SetAttribute("DayColor", C_AQUA)
	apexShard:SetAttribute("BobAmp", 0.48)
	apexShard:SetAttribute("BobSpeed", 2.1)
	apexShard:SetAttribute("SpinSpeed", 0.85)
	CollectionService:AddTag(apexShard, "StallFloatBob")
	for _, off in ipairs({ { -1.6, 13.8, 1.0, 18 }, { 1.6, 14.2, -1.0, -16 }, { 0.8, 13.4, 1.6, 14 } }) do
		makeSmoothPart({
			name = "EtherealSubShard",
			size = Vector3.new(1.20, 5.2, 1.20),
			cf = CFrame.new(sx + off[1], FLOOR2_Y + off[2], sz + off[3]) * CFrame.Angles(0, math.rad(45), math.rad(off[4])),
			color = if off[1] < 0 then Color3.fromRGB(36, 152, 224) else Color3.fromRGB(98, 42, 198),
			material = Enum.Material.Glass,
			transparency = 0.20,
			castShadow = false,
			parent = lm,
		})
	end
	local spEmit = Instance.new("ParticleEmitter")
	spEmit.Name = "EtherealSpireSparkles"
	spEmit.Color = ColorSequence.new(C_VIOLET_L, C_AQUA)
	spEmit.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(1, 0) })
	spEmit.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(1, 1) })
	spEmit.Lifetime = NumberRange.new(1.2, 2.2)
	spEmit.Rate = 12
	spEmit.Speed = NumberRange.new(1.4, 3.2)
	spEmit.SpreadAngle = Vector2.new(85, 85)
	spEmit.LightEmission = 0.95
	spEmit.Parent = apexShard

	-- =========================================================================
	-- 4. TIDEWEAVE TRIDENT BANNERS, 6 JELLYFISH LAMPS & CARVED IVORY SKIFF BOW!
	-- =========================================================================
	-- Prominent Front & Deep Rear Tideweave Royal Purple Trident Banners (🔱)!
	addTideweaveBanner("TideweaveBanner_Front", CFrame.new(2.8, FLOOR2_Y + 0.6, 6.42), Vector3.new(2.35, 4.2, 0.16), Enum.NormalId.Back)
	addTideweaveBanner("TideweaveBanner_Rear", CFrame.new(-1.8, FLOOR2_Y + 0.8, -11.02), Vector3.new(2.35, 4.2, 0.16), Enum.NormalId.Front)

	-- 6 Floating Bioluminescent Jellyfish Lamps (Front-Left Arch, Front-Right Arch, 2F Terrace, Deep Rear 1F & 2F!)
	drawJellyfishLantern(lm, "Jellyfish_ArchFrontL",  Vector3.new(-12.6, FLOOR2_Y - 1.3,  6.2), C_VIOLET_L, C_AQUA, 1.05)
	drawJellyfishLantern(lm, "Jellyfish_ArchFrontR",  Vector3.new(  6.8, FLOOR2_Y - 1.6,  5.6), C_VIOLET_L, C_AQUA, 1.00)
	drawJellyfishLantern(lm, "Jellyfish_2FLeftDeck",  Vector3.new(-13.8, FLOOR2_Y + 4.4,  2.2), C_VIOLET_L, C_AQUA, 0.95)
	drawJellyfishLantern(lm, "Jellyfish_1FDeepHall",  Vector3.new( -2.0, FLOOR2_Y - 1.4, -6.4), C_VIOLET_L, C_AQUA, 0.95)
	drawJellyfishLantern(lm, "Jellyfish_RearArch1F",  Vector3.new( -8.2, FLOOR2_Y - 1.5, -10.8), C_VIOLET_L, C_AQUA, 0.90)
	drawJellyfishLantern(lm, "Jellyfish_RearArch2F",  Vector3.new(  4.8, FLOOR2_Y + 4.2, -10.4), C_VIOLET_L, C_AQUA, 0.95)

	-- Moored Front-Left Carved Ivory Whale-Bone Skiff Bow!
	local skiffCF = CFrame.new(-16.5, -1.05, 4.8) * CFrame.Angles(0, math.rad(16), 0)
	makeSmoothPart({ name = "IvorySkiffHull", size = Vector3.new(4.8, 0.92, 2.0), cf = skiffCF, color = theme.woodMid, parent = lm })
	makeSmoothPart({ name = "IvorySkiffTrim", size = Vector3.new(5.1, 0.24, 2.2), cf = skiffCF * CFrame.new(0, 0.48, 0), color = C_IVORY, parent = lm })
	makeSmoothPart({ name = "IvorySkiffProw", size = Vector3.new(1.8, 2.2, 0.55), cf = skiffCF * CFrame.new(-2.4, 0.85, 0) * CFrame.Angles(0, 0, math.rad(28)), color = C_IVORY, parent = lm })
end

-- Level 9: Ethereal Marine Sanctuary (Colossal Front + Deep Rear Scaled 2-Story Sanctuary!)
local function buildEtherealMarineSanctuary(): Model
	local theme = LEVEL_THEMES[9]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv9"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Colossal Front + Deep Rear Grid: V = 0.56 studs (~39.0w x ~21.2d!)
	local g = MagicaVoxelKit.createGrid(0.56)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		pearl = { color = Color3.fromRGB(72, 82, 118) },      -- Deep Twilight Slate-Stone (replaces bright white wash!)
		stoneMid = { color = Color3.fromRGB(58, 66, 98) },    -- Rich Abyssal Masonry
		stoneDark = { color = Color3.fromRGB(36, 42, 68) },   -- Deep Shadow Stone
		gold = { color = Color3.fromRGB(216, 166, 46), material = Enum.Material.Metal },
		aquaCrystal = { color = Color3.fromRGB(58, 212, 242), material = Enum.Material.Neon, nightLantern = true },
		amethyst = { color = Color3.fromRGB(142, 82, 232), material = Enum.Material.Neon, nightLantern = true },
		violet = { color = Color3.fromRGB(56, 26, 124) },
		coralPink = { color = Color3.fromRGB(214, 68, 142) },
		coralViolet = { color = Color3.fromRGB(128, 58, 212) },
		rope = { color = Color3.fromRGB(216, 174, 68), material = Enum.Material.Metal },
		iceBright = { color = Color3.fromRGB(212, 232, 246) },
		iceMid = { color = Color3.fromRGB(126, 192, 234) },
	}

	local function drawSanctuaryPillar(px: number, pz: number, yTop: number)
		g:fillBox(px, 3, pz, px + 1, yTop, pz + 1, "pearl", false)
		g:fillBox(px, 3, pz, px + 1, 4, pz + 1, "stoneDark", false)
		g:fillBox(px, 5, pz, px + 1, 5, pz + 1, "gold", false)
		g:fillBox(px, yTop - 1, pz, px + 1, yTop - 1, pz + 1, "gold", false)
		g:fillBox(px, yTop, pz, px + 1, yTop, pz + 1, "violet", false)
		g:fillBox(px, 7, pz + 1, px, yTop - 3, pz + 1, "aquaCrystal", false)
		g:fillBox(px, 7, pz, px, yTop - 3, pz, "amethyst", false)
	end

	-- =========================================================================
	-- 1. EXTENDED ENCHANTED DOCK (SCALED DEEP TO THE BACK: iz = -21..+14!)
	-- =========================================================================
	g:fillBox(-34, 0, -21, 34, 1, -20, "stoneDark", false)
	g:fillBox(-34, 0, 13, 34, 1, 14, "stoneDark", false)
	g:fillBox(-34, 0, -20, -33, 1, 13, "stoneMid", false)
	g:fillBox(33, 0, -20, 34, 1, 13, "stoneMid", false)
	-- Front-Right Grand Entry Stairs (ix = +15..+28, iz = +14..+15)
	g:fillBox(15, 0, 15, 28, 1, 15, "pearl", false)
	g:fillBox(16, 1, 14, 27, 1, 14, "gold", false)
	-- Deep Rear Sanctuary Entry Stairs (ix = -9..+9, iz = -22)
	g:fillBox(-9, 0, -22, 9, 1, -22, "pearl", false)
	g:fillBox(-8, 1, -21, 8, 1, -21, "gold", false)

	-- Wide Enchanted Plank & Pearl Pier Deck (iy = 2 -> top Y = -0.35, 38.6w x 20.2d!)
	g:fillBox(-34, 2, -21, 34, 2, 14, "woodWarm", false)
	for _, sz in ipairs({ -16, -10, -4, 2, 8 }) do
		g:fillBox(-33, 2, sz, 33, 2, sz, "woodSeam", false)
	end
	g:fillBox(-34, 2, -21, 34, 2, -21, "pearl", false)
	g:fillBox(-34, 2, 14, 34, 2, 14, "pearl", false)
	g:fillBox(-34, 2, -20, -34, 2, 13, "pearl", false)
	g:fillBox(34, 2, -20, 34, 2, 13, "pearl", false)

	-- Faceted Crystal Dock Bollards & Golden Chains (Front + Deep Rear!)
	for _, bx in ipairs({ -33, -24, -14, -3, 8, 32 }) do
		g:fillBox(bx, 0, 13, bx + 1, 5, 14, "stoneMid", false)
		g:fillBox(bx, 6, 13, bx + 1, 6, 14, "gold", false)
		g:fillBox(bx, 7, 14, bx, 8, 14, if (bx % 2 == 0) then "aquaCrystal" else "amethyst", false)
	end
	for _, bx in ipairs({ -33, -18, 14, 32 }) do
		g:fillBox(bx, 0, -21, bx + 1, 5, -20, "stoneMid", false)
		g:fillBox(bx, 6, -21, bx + 1, 6, -20, "gold", false)
		g:fillBox(bx, 7, -21, bx, 8, -21, "aquaCrystal", false)
	end
	g:fillBox(-31, 4, 14, -25, 4, 14, "rope", false)
	g:fillBox(-22, 4, 14, -15, 4, 14, "rope", false)
	g:fillBox(-12, 4, 14, -4, 4, 14, "rope", false)
	g:fillBox(-1, 4, 14, 7, 4, 14, "rope", false)

	-- =========================================================================
	-- 2. EXPANDED LUXURY FISH DISPLAY COUNTER + CRUSHED ICE BED
	-- =========================================================================
	-- Counter spans ix: -21..+7, iz: +3..+9 -> crushed ice top at iy = 7 (local Y = +2.45!)
	g:fillBox(-21, 3, 3, 7, 6, 9, "stoneMid", false)
	g:fillBox(-21, 4, 9, 7, 4, 9, "violet", false)
	g:fillBox(-21, 5, 9, 7, 5, 9, "gold", false)
	g:fillBox(-21, 7, 9, 7, 7, 9, "pearl", false)
	g:fillBox(-21, 7, 3, -21, 7, 9, "pearl", false)
	g:fillBox(7, 7, 3, 7, 7, 9, "pearl", false)
	g:fillBox(-21, 7, 3, 7, 8, 3, "pearl", false)
	for _, bx in ipairs({ -21, -12, -2, 7 }) do
		g:fillBox(bx, 3, 9, bx, 7, 9, "gold", false)
	end
	g:fillBox(-20, 7, 4, 6, 7, 8, "iceBright", false)
	g:fillBox(-17, 7, 5, -6, 7, 7, "iceMid", false)
	g:fillBox(-1, 7, 5, 5, 7, 7, "iceMid", false)

	-- =========================================================================
	-- 3. DEEP SANCTUARY CORAL PILLAR COLONNADE (OPEN FRONT, SIDES & DEEP REAR!)
	-- =========================================================================
	-- Front Row (iz = +10)
	drawSanctuaryPillar(-29, 10, 15)
	drawSanctuaryPillar(-15, 10, 15)
	drawSanctuaryPillar(11, 10, 15)
	drawSanctuaryPillar(29, 10, 15)
	-- Deep Rear Row (iz = -19 -> full 2-story deep sanctuary!)
	drawSanctuaryPillar(-29, -19, 15)
	drawSanctuaryPillar(-14, -19, 15)
	drawSanctuaryPillar(11, -19, 15)
	drawSanctuaryPillar(29, -19, 15)
	-- Mid-West Wall Pillar supporting deep 2F floor span
	drawSanctuaryPillar(-29, -5, 15)

	-- Gilded Archway Lintels (Front & Deep Rear!)
	g:fillBox(-30, 15, 10, 30, 15, 11, "violet", false)
	g:fillBox(-30, 14, 11, 30, 14, 11, "gold", false)
	g:fillBox(-30, 15, -19, 30, 15, -18, "violet", false)
	g:fillBox(-30, 14, -19, 30, 14, -19, "gold", false)

	-- =========================================================================
	-- 4. LUSH BIODIVERSE CORAL GARDENS (FRONT, SIDES & DEEP REAR!)
	-- =========================================================================
	local gardens = {
		{ -32, -30, 8, 11, "coralPink" },
		{ 9, 12, 11, 13, "coralViolet" },
		{ 30, 32, 8, 11, "coralPink" },
		{ -14, -11, -21, -19, "coralPink" },
		{ 8, 11, -21, -19, "coralViolet" },
		{ 30, 32, -16, -13, "coralPink" },
		{ -32, -30, -16, -13, "coralViolet" },
	}
	for _, gd in ipairs(gardens) do
		g:fillBox(gd[1], 3, gd[3], gd[2], 4, gd[4], "stoneDark", false)
		g:fillBox(gd[1], 5, gd[3], gd[2], 8, gd[4], gd[5], false)
	end

	-- Compile deep MagicaVoxel sanctuary + Front-Left Whale-Bone Arch Glow (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(186, 132, 255),
		lightOffset = Vector3.new(-12.6, 5.6, 6.2),
		lightRange = 22,
		lightDayBrightness = 0.10,
		lightNightBrightness = 0.44,
		tagAsRemodel = false,
	})

	-- Six additional Night-Tide PointLights (7 total!): balanced for rich bioluminescent glow with zero patio blowout!
	addNightLanternLight(model, "JellyfishDomeLight", Vector3.new(-1.8, 19.2, -2.2), Color3.fromRGB(72, 206, 246), 32, 0.66, 0.10)
	addNightLanternLight(model, "EtherealSpireLight", Vector3.new(16.6, 25.5, -9.2), Color3.fromRGB(148, 92, 244), 32, 0.68, 0.10)
	addNightLanternLight(model, "UpperSanctuaryLight", Vector3.new(-2.4, 9.8, -1.6), Color3.fromRGB(64, 208, 244), 20, 0.44, 0.10)
	addNightLanternLight(model, "LowerSanctuaryLight", Vector3.new(-3.4, 3.6, 0.2), Color3.fromRGB(64, 208, 244), 16, 0.38, 0.10, true)
	addNightLanternLight(model, "DeepHallLight", Vector3.new(-2.0, 5.2, -6.4), Color3.fromRGB(134, 114, 242), 18, 0.38, 0.10, true)
	addNightLanternLight(model, "RearFountainLight", Vector3.new(-1.8, 4.4, -9.8), Color3.fromRGB(68, 214, 246), 18, 0.42, 0.10, true)

	-- Build Landmarks (Whale-Bone Arches, Celestial Jellyfish Glass Dome, Ethereal Spire, 2-Flight Curved Stairs, Deep 2F!)
	buildEtherealSanctuaryLandmarks(model, theme)
	-- Build Giant Sculpted 3D Bioluminescent Celestial Jellyfish crowning the Rooftop Glass Dome!
	buildCelestialJellyfishCrown(model, theme)
	-- Chalkboard Menu beside Front-Right Royal Stairs
	buildChalkboardMenu(model, theme, CFrame.new(5.8, -0.30, 7.10) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- Helper: builds the Colossal Sculpted 3D Celestial Atlas Whale arcing across Level 10's 3rd-Floor Sky Garden!
local function buildAtlasWhaleSculpture(parent: Model, theme: TierTheme)
	local g = MagicaVoxelKit.createGrid(0.42)
	local pal: MagicaVoxelKit.VoxelPalette = {
		whaleDeep = { color = Color3.fromRGB(16, 52, 164) },
		whaleMid = { color = Color3.fromRGB(36, 128, 236) },
		whaleViolet = { color = Color3.fromRGB(106, 52, 204) },
		whaleBelly = { color = Color3.fromRGB(232, 244, 255) },
		whaleGroove = { color = Color3.fromRGB(168, 206, 242) },
		whaleAqua = { color = Color3.fromRGB(88, 242, 255), material = Enum.Material.Neon, nightLantern = true },
		gold = { color = Color3.fromRGB(246, 198, 66), material = Enum.Material.Metal },
		eyeGlow = { color = Color3.fromRGB(255, 248, 194), material = Enum.Material.Neon, nightLantern = true },
	}

	-- Sweeping monumental 3D Atlas Whale torso (ix = -21 snout -> +18 tail flukes -> ~17 studs long!)
	for ix = -21, 14 do
		local t = (ix + 21) / 35
		local archY = math.sin(t * math.pi) * 4.2 - t * 2.8
		local halfH = if t < 0.20
			then 1.4 + t * 16.0
			elseif t < 0.58 then 4.6 - (t - 0.20) * 2.0
			else math.max(0.9, 3.8 - (t - 0.58) * 6.5)
		local zR = math.max(1, math.floor(halfH * 0.68 + 0.5))
		local yLo = math.floor(archY - halfH)
		local yHi = math.ceil(archY + halfH)
		local jawY = math.floor(archY - halfH * 0.12)

		for iy = yLo, yHi do
			local dy = (iy - archY) / math.max(0.6, halfH)
			local role: string
			if iy < jawY and ix <= 2 then
				role = if (iy % 2 == 0) then "whaleBelly" else "whaleGroove"
			elseif iy == jawY and ix <= -4 then
				role = "gold"
			elseif dy > 0.45 then
				role = if (ix >= -6 and ix <= 6) then "whaleViolet" else "whaleDeep"
			elseif dy > -0.15 then
				role = "whaleMid"
			else
				role = "whaleDeep"
			end
			g:fillBox(ix, iy, -zR, ix, iy, zR, role, false)
		end

		-- Bioluminescent starlight constellation markings along flanks & spine
		if ix >= -14 and ix <= 10 and (ix % 4 == 0) then
			g:set(ix, math.floor(archY + halfH * 0.35), zR, "whaleAqua")
			g:set(ix, math.floor(archY + halfH * 0.35), -zR, "whaleAqua")
		end
	end

	-- Ornate Sculpted Whale Face: Deep Sapphire Brow Ridge, Recessed Dark Eye Sockets, Golden Filigree Curls & Glowing Eyes!
	g:fillBox(-17, 3, -3, -11, 4, 3, "whaleDeep", false)
	g:fillBox(-15, 2, 3, -11, 2, 3, "gold", false)
	g:fillBox(-15, 2, -3, -11, 2, -3, "gold", false)
	g:fillBox(-14, 3, 3, -11, 3, 3, "gold", false)
	g:fillBox(-14, 3, -3, -11, 3, -3, "gold", false)
	g:set(-13, 2, 3, "eyeGlow")
	g:set(-13, 2, -3, "eyeGlow")
	g:set(-12, 2, 3, "whaleAqua")
	g:set(-12, 2, -3, "whaleAqua")
	-- Golden Crown Diadem & Sculpted Nose Rim
	g:fillBox(-19, 0, -2, -18, 0, 2, "gold", false)
	g:set(-15, 4, 0, "whaleAqua")
	-- Golden Mythic Harness Ribbing
	g:fillBox(-4, 5, -2, -3, 5, 2, "gold", false)
	g:fillBox(4, 4, -2, 5, 4, 2, "gold", false)
	-- Sweeping Gold-Edged Pectoral Flippers (Front & Back!)
	g:fillBox(-11, -1, 3, -4, -1, 6, "whaleMid", false)
	g:fillBox(-10, -2, 6, -3, -2, 8, "whaleAqua", false)
	g:fillBox(-11, -1, 3, -9, -1, 7, "gold", false)
	g:fillBox(-11, -1, -6, -4, -1, -3, "whaleMid", false)
	g:fillBox(-10, -2, -8, -3, -2, -6, "whaleAqua", false)
	-- Broad Forked Horizontal Tail Flukes (+X)
	g:fillBox(14, -2, -2, 16, -2, 2, "whaleMid", false)
	g:fillBox(16, -2, -7, 19, -2, -1, "whaleDeep", false)
	g:fillBox(16, -2, 1, 19, -2, 7, "whaleDeep", false)
	g:fillBox(18, -2, -8, 20, -2, -4, "whaleAqua", false)
	g:fillBox(18, -2, 4, 20, -2, 8, "whaleAqua", false)

	local whaleModel = MagicaVoxelKit.compile(g, pal, {
		name = "StallRoofAtlasWhale",
		originCF = CFrame.new(-6.2, 22.8, 3.6) * CFrame.Angles(math.rad(4), math.rad(8), math.rad(-12)),
		parent = parent,
		defaultCanCollide = false,
		defaultCanQuery = false,
		tagAsRemodel = false,
	})
	if whaleModel then
		-- Animated levitating & gently swimming Colossal Atlas Whale!
		local piv = makeSmoothPart({
			name = "AtlasWhaleFloatPivot",
			size = Vector3.new(0.3, 0.3, 0.3),
			cf = CFrame.new(-6.2, 22.8, 3.6) * CFrame.Angles(math.rad(4), math.rad(8), math.rad(-12)),
			color = Color3.fromRGB(255, 255, 255),
			transparency = 1,
			castShadow = false,
			parent = whaleModel,
		})
		whaleModel.PrimaryPart = piv
		whaleModel:SetAttribute("BobAmp", 0.62)
		whaleModel:SetAttribute("BobSpeed", 1.25)
		whaleModel:SetAttribute("PitchAmp", 2.8)
		CollectionService:AddTag(whaleModel, "StallFloatBob")
	end
end

-- Helper: builds Level 10 ("The Oceanic Atlas") Walkable 3-Story Citadel Landmarks:
-- 3 Walkable Floors, Symmetrical Left+Right 1F->2F Grand Staircases, 2F->3F Sky Staircase,
-- Center Open-Arch Mega Manta Aquarium (gliding Manta Ray!), Central Glowing Royal Portal, Infinity Mega Aquarium Dome,
-- Spinning 3-Ring Celestial Orbital Spire, Sculpted Right Aqua Crystal Beacon, Deep Royal Manta Canopies,
-- 4 Cascading Infinity Waterfalls (Front + Rear!), 3F Sky Garden & Twin Moored Sailing Skiffs!
local function buildOceanicAtlasLandmarks(parent: Model, theme: TierTheme)
	local lm = Instance.new("Model")
	lm.Name = "OceanicAtlasLandmarks"
	lm.Parent = parent

	local C_GOLD = Color3.fromRGB(214, 162, 44)        -- Burnished Antique Gold (crisp high contrast!)
	local C_PEARL = Color3.fromRGB(64, 74, 112)        -- Deep Abyssal Twilight Slate (replaces bright white wash!)
	local C_STONE_D = Color3.fromRGB(38, 46, 76)       -- Deep Obsidian-Navy Masonry
	local C_AQUA = Color3.fromRGB(62, 214, 244)        -- Rich Bioluminescent Aqua
	local C_WATER = Color3.fromRGB(18, 108, 192)       -- Deep Abyssal Ocean Sapphire Water
	local C_SAPPHIRE = Color3.fromRGB(22, 68, 178)     -- Deep Royal Sapphire
	local C_VIOLET = Color3.fromRGB(52, 24, 118)       -- Deep Royal Obsidian-Violet
	local C_VIOLET_L = Color3.fromRGB(128, 74, 218)    -- Rich Amethyst Crystal (replaces pale pastel lavender!)
	local C_CORAL_P = Color3.fromRGB(212, 66, 140)     -- Deep Reef Magenta Coral
	local C_CORAL_O = Color3.fromRGB(222, 116, 54)     -- Deep Amber Coral
	local C_LEAF = Color3.fromRGB(48, 128, 52)         -- Deep Tropical Palm Green

	local FLOOR1_Y = -0.30
	local FLOOR2_Y = 6.95
	local FLOOR3_Y = 13.95

	-- Helper: builds a Royal Atlas Banner (Purple & Gold with sculpted 3D star-diamond crystal crest!)
	local function addAtlasBanner(name: string, cf: CFrame, size: Vector3, face: Enum.NormalId)
		makeSmoothPart({ name = name, size = size, cf = cf, color = C_VIOLET, parent = lm })
		-- Golden horizontal top rod & lower trim border
		makeSmoothPart({ name = name .. "_TopBar", size = Vector3.new(size.X + 0.34, 0.22, size.Z + 0.16), cf = cf * CFrame.new(0, size.Y * 0.5, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
		makeSmoothPart({ name = name .. "_BotBar", size = Vector3.new(size.X + 0.12, 0.18, size.Z + 0.10), cf = cf * CFrame.new(0, -size.Y * 0.46, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
		-- Sculpted 3D golden diamond + inner glowing aqua crystal (zero font-glyph '?' fallback!)
		local zDir = if face == Enum.NormalId.Front then -1 else 1
		local zOff = zDir * (size.Z * 0.5 + 0.05)
		makeSmoothPart({
			name = name .. "_GoldCrest",
			size = Vector3.new(0.95, 0.95, 0.10),
			cf = cf * CFrame.new(0, 0.12, zOff) * CFrame.Angles(0, 0, math.rad(45)),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = lm,
		})
		local gem = makeSmoothPart({
			name = name .. "_AquaGem",
			size = Vector3.new(0.56, 0.56, 0.12),
			cf = cf * CFrame.new(0, 0.12, zOff + zDir * 0.03) * CFrame.Angles(0, 0, math.rad(45)),
			color = C_AQUA,
			material = Enum.Material.Neon,
			castShadow = false,
			parent = lm,
		})
		CollectionService:AddTag(gem, "NightLantern")
		gem:SetAttribute("DayColor", C_AQUA)
	end

	-- Helper: builds a High-Contrast Cascading Infinity Waterfall (Deep Sapphire Glass + Subtle Mist Core + Carved Stone Head!)
	local function addInfinityWaterfall(name: string, x: number, yTop: number, yBot: number, z: number, w: number)
		local h = yTop - yBot
		-- Carved dark-stone crest lip framing the waterfall top
		makeSmoothPart({
			name = name .. "_StoneCrest",
			size = Vector3.new(w + 0.9, 0.56, 0.72),
			cf = CFrame.new(x, yTop + 0.08, z),
			color = C_STONE_D,
			parent = lm,
		})
		local wfCurtain = makeSmoothPart({
			name = name,
			size = Vector3.new(w, h, 0.42),
			cf = CFrame.new(x, yBot + h * 0.5, z),
			color = C_WATER,
			material = Enum.Material.Glass,
			transparency = 0.28,
			castShadow = false,
			parent = lm,
		})
		-- Animated falling water droplets along the Infinity Waterfall curtain!
		local wfDrops = Instance.new("ParticleEmitter")
		wfDrops.Name = "WaterfallDropMist"
		wfDrops.Color = ColorSequence.new(Color3.fromRGB(142, 238, 255), Color3.fromRGB(238, 252, 255))
		wfDrops.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.24), NumberSequenceKeypoint.new(0.7, 0.34), NumberSequenceKeypoint.new(1, 0) })
		wfDrops.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		wfDrops.Lifetime = NumberRange.new(0.65, 1.15)
		wfDrops.Rate = 10
		wfDrops.Speed = NumberRange.new(3.5, 6.0)
		wfDrops.Acceleration = Vector3.new(0, -14, 0)
		wfDrops.EmissionDirection = Enum.NormalId.Bottom
		wfDrops.SpreadAngle = Vector2.new(16, 16)
		wfDrops.LightEmission = 0.55
		wfDrops.Parent = wfCurtain
		-- Slim bioluminescent aqua center stream (zero whiteout glare!)
		makeSmoothPart({
			name = name .. "_Foam",
			size = Vector3.new(w * 0.26, h - 0.5, 0.16),
			cf = CFrame.new(x, yBot + h * 0.5, z),
			color = C_AQUA,
			material = Enum.Material.Neon,
			transparency = 0.42,
			castShadow = false,
			parent = lm,
		})
		local pool = makeSmoothPart({
			name = name .. "_Pool",
			size = Vector3.new(w + 1.2, 0.22, 2.2),
			cf = CFrame.new(x, yBot + 0.10, z),
			color = C_WATER,
			material = Enum.Material.Glass,
			transparency = 0.24,
			castShadow = false,
			parent = lm,
		})
		-- Frothy rising splash mist billowing off the Infinity Waterfall basin!
		local splash = Instance.new("ParticleEmitter")
		splash.Name = "WaterfallSplashMist"
		splash.Color = ColorSequence.new(Color3.fromRGB(178, 246, 255), Color3.fromRGB(246, 254, 255))
		splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.30), NumberSequenceKeypoint.new(0.55, 0.72), NumberSequenceKeypoint.new(1, 0) })
		splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 1) })
		splash.Lifetime = NumberRange.new(0.6, 1.15)
		splash.Rate = 12
		splash.Speed = NumberRange.new(1.8, 3.6)
		splash.Acceleration = Vector3.new(0, -4.5, 0)
		splash.EmissionDirection = Enum.NormalId.Top
		splash.SpreadAngle = Vector2.new(48, 48)
		splash.LightEmission = 0.45
		splash.Parent = pool
		makeSmoothPart({
			name = name .. "_PoolGlow",
			size = Vector3.new(w * 0.65, 0.14, 1.1),
			cf = CFrame.new(x, yBot + 0.12, z),
			color = C_AQUA,
			material = Enum.Material.Neon,
			transparency = 0.35,
			castShadow = false,
			parent = lm,
		})
	end

	-- =========================================================================
	-- 0. WALKABLE 3-STORY CITADEL FLOORS & SYMMETRICAL SWEEPING STAIRCASES!
	-- =========================================================================
	-- 1st Floor: Walkable Grand Celestial Port (40.4w x 22.0d, top Y = -0.30) + Central Front & Deep Rear Entry Ramps!
	makeWalkablePart({
		name = "WalkableFloor_1F",
		size = Vector3.new(40.4, 1.25, 22.0),
		cf = CFrame.new(0, FLOOR1_Y - 0.625, -2.32),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})
	addSmoothEntryRamp(lm, "EntryRamp_FrontCenter", Vector3.new(0, FLOOR_Y, 9.75), Vector3.new(0, 0, -1), 7.8, 1.25, 1.80)
	addSmoothEntryRamp(lm, "EntryRamp_Rear", Vector3.new(0, FLOOR_Y, -14.35), Vector3.new(0, 0, 1), 9.4, 1.25, 1.70)
	-- Solid collider covering ONLY the Front-Left Luxury Crushed-Ice Counter
	makeWalkablePart({
		name = "CounterCollider",
		size = Vector3.new(12.6, 2.90, 4.10),
		cf = CFrame.new(-8.1, FLOOR1_Y + 1.45, 4.06),
		transparency = 1,
		castShadow = false,
		parent = lm,
	})

	-- Central Monumental Royal Portal Archway on 1st Floor Front (X = 0, Z = +7.0) with Recessed Dark Jambs, Keystone & Sconces!
	local pCenter = Vector3.new(0, FLOOR1_Y + 2.6, 7.0)
	for _, sx in ipairs({ -3.9, 3.9 }) do
		makeSmoothPart({ name = "RoyalPortalJamb", size = Vector3.new(0.85, 5.4, 0.95), cf = CFrame.new(sx, FLOOR1_Y + 2.7, 6.95), color = C_STONE_D, parent = lm })
		makeSmoothPart({ name = "RoyalPortalJambCap", size = Vector3.new(1.08, 0.34, 1.12), cf = CFrame.new(sx, FLOOR1_Y + 5.4, 6.95), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
		local sconce = makeSmoothPart({ name = "RoyalPortalSconce", size = Vector3.new(0.46, 0.68, 0.46), cf = CFrame.new(sx * 1.18, FLOOR1_Y + 3.4, 7.42), color = Color3.fromRGB(255, 198, 92), material = Enum.Material.Neon, castShadow = false, parent = lm })
		CollectionService:AddTag(sconce, "NightLantern")
		sconce:SetAttribute("DayColor", Color3.fromRGB(255, 198, 92))
	end
	for seg = 0, 7 do
		local a0 = (seg / 8) * math.pi
		local a1 = ((seg + 1) / 8) * math.pi
		local p0 = pCenter + Vector3.new(math.cos(a0) * 3.8, math.sin(a0) * 3.6, 0)
		local p1 = pCenter + Vector3.new(math.cos(a1) * 3.8, math.sin(a1) * 3.6, 0)
		makeSmoothPart({
			name = "RoyalPortalArch_" .. tostring(seg + 1),
			size = Vector3.new(0.52, 0.52, (p1 - p0).Magnitude + 0.18),
			cf = CFrame.lookAt((p0 + p1) * 0.5, p1),
			color = C_GOLD,
			material = Enum.Material.Metal,
			parent = lm,
		})
	end
	-- Diamond Crown Keystone atop the Royal Portal Arch
	makeSmoothPart({ name = "RoyalPortalKeystone", size = Vector3.new(1.2, 1.2, 0.62), cf = CFrame.new(0, FLOOR1_Y + 6.35, 7.05) * CFrame.Angles(0, 0, math.rad(45)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local pKeyGem = makeSmoothPart({ name = "RoyalPortalKeyGem", size = Vector3.new(0.56, 0.56, 0.68), cf = CFrame.new(0, FLOOR1_Y + 6.35, 7.08) * CFrame.Angles(0, 0, math.rad(45)), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(pKeyGem, "NightLantern")
	pKeyGem:SetAttribute("DayColor", C_AQUA)
	-- Deep Translucent Royal Indigo Portal Veil + Focused Glowing Inner Rune (high contrast, zero glare!)
	makeSmoothPart({
		name = "RoyalPortalGlow",
		size = Vector3.new(5.6, 4.6, 0.22),
		cf = CFrame.new(0, FLOOR1_Y + 2.5, 6.75),
		color = Color3.fromRGB(82, 34, 178),
		material = Enum.Material.Glass,
		transparency = 0.48,
		castShadow = false,
		parent = lm,
	})
	local portalCore = makeSmoothPart({
		name = "RoyalPortalRuneCore",
		size = Vector3.new(1.3, 1.8, 0.14),
		cf = CFrame.new(0, FLOOR1_Y + 2.5, 6.75),
		color = C_AQUA,
		material = Enum.Material.Neon,
		transparency = 0.25,
		castShadow = false,
		parent = lm,
	})
	CollectionService:AddTag(portalCore, "NightLantern")
	portalCore:SetAttribute("DayColor", C_AQUA)

	-- Symmetrical Left & Right 1F -> 2F Sweeping Grand Staircases (smooth 41.5° climb!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp",
		bottomCenter = Vector3.new(14.6, FLOOR1_Y, 6.6),
		climbDir = Vector3.new(0, 0, -1),
		width = 3.2,
		height = FLOOR2_Y - FLOOR1_Y,
		runLength = 8.2,
		numSteps = 10,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp_L",
		bottomCenter = Vector3.new(-15.4, FLOOR1_Y, 6.6),
		climbDir = Vector3.new(0, 0, -1),
		width = 3.2,
		height = FLOOR2_Y - FLOOR1_Y,
		runLength = 8.2,
		numSteps = 10,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})

	-- 2nd Floor: Walkable Mega Aquarium & Royal Gallery Deck (top Y = +6.95, 36.4w x 18.6d!)
	-- Clean open stairwell cutouts at Left (X:-17.0..-13.8, Z:-1.6..+6.6) & Right (X:+13.0..+16.2, Z:-1.6..+6.6)
	local f2MidY = FLOOR2_Y - 0.24
	makeWalkablePart({
		name = "WalkableFloor_2F",
		size = Vector3.new(26.8, 0.48, 18.6),
		cf = CFrame.new(-0.4, f2MidY, -2.50),
		color = theme.woodWarm,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_WestRearLanding",
		size = Vector3.new(4.4, 0.48, 10.2),
		cf = CFrame.new(-16.0, f2MidY, -6.70),
		color = theme.woodWarm,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_2F_EastRearLanding",
		size = Vector3.new(4.6, 0.48, 10.2),
		cf = CFrame.new(15.3, f2MidY, -6.70),
		color = theme.woodWarm,
		parent = lm,
	})
	makeSmoothPart({ name = "Deck2F_AtlasGoldFront", size = Vector3.new(27.2, 0.44, 0.38), cf = CFrame.new(-0.4, f2MidY, 6.86), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "Deck2F_AtlasGoldRear", size = Vector3.new(36.2, 0.44, 0.38), cf = CFrame.new(-0.3, f2MidY, -11.86), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- Solid 2nd-Floor Golden Balustrades (CanCollide = true!)
	local r2H = 2.20
	addWalkableRailing(lm, "Rail2F_Front", Vector3.new(-13.6, FLOOR2_Y, 6.65), Vector3.new(12.8, FLOOR2_Y, 6.65), r2H, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Rear", Vector3.new(-18.0, FLOOR2_Y, -11.65), Vector3.new(17.4, FLOOR2_Y, -11.65), r2H, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Left", Vector3.new(-18.0, FLOOR2_Y, -11.65), Vector3.new(-18.0, FLOOR2_Y, -1.7), r2H, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_Right", Vector3.new(17.4, FLOOR2_Y, -11.65), Vector3.new(17.4, FLOOR2_Y, -1.7), r2H, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_StairGuardL", Vector3.new(-13.7, FLOOR2_Y, -1.6), Vector3.new(-13.7, FLOOR2_Y, 6.65), r2H, theme.woodDark, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail2F_StairGuardR", Vector3.new(12.9, FLOOR2_Y, -1.6), Vector3.new(12.9, FLOOR2_Y, 6.65), r2H, theme.woodDark, C_GOLD, Enum.Material.Metal)

	-- Walkable 2F -> 3F Sky Garden Grand Staircase (Rear-Right Gallery X = +10.2, Z = -1.6 -> -9.6, smooth 41° climb!)
	addWalkableStaircase({
		parent = lm,
		rampName = "WalkableStairRamp_3F",
		bottomCenter = Vector3.new(10.2, FLOOR2_Y, -1.6),
		climbDir = Vector3.new(0, 0, -1),
		width = 3.0,
		height = FLOOR3_Y - FLOOR2_Y,
		runLength = 8.0,
		numSteps = 10,
		stepColor = C_PEARL,
		trimColor = C_GOLD,
		trimMaterial = Enum.Material.Metal,
	})

	-- 3rd Floor: Walkable SKY GARDEN OBSERVATION DECK (top Y = +13.95, 32.8w x 17.6d!)
	-- Clean open stairwell cutout at X: +8.7..+11.7, Z: -9.6..-1.6 so avatar glides straight onto 3F Sky Garden!
	local f3MidY = FLOOR3_Y - 0.24
	makeWalkablePart({
		name = "WalkableFloor_3F",
		size = Vector3.new(25.2, 0.48, 17.6),
		cf = CFrame.new(-3.9, f3MidY, -2.50),
		color = C_VIOLET,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_3F_EastRearBridge",
		size = Vector3.new(7.6, 0.48, 2.6),
		cf = CFrame.new(12.5, f3MidY, -10.00),
		color = C_VIOLET,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_3F_EastFrontTerrace",
		size = Vector3.new(7.6, 0.48, 8.0),
		cf = CFrame.new(12.5, f3MidY, 2.30),
		color = C_VIOLET,
		parent = lm,
	})
	makeWalkablePart({
		name = "WalkableFloor_3F_EastRim",
		size = Vector3.new(4.6, 0.48, 7.0),
		cf = CFrame.new(14.0, f3MidY, -5.20),
		color = C_VIOLET,
		parent = lm,
	})
	makeSmoothPart({ name = "Deck3F_GoldFront", size = Vector3.new(33.2, 0.44, 0.38), cf = CFrame.new(-0.1, f3MidY, 6.38), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "Deck3F_GoldRear", size = Vector3.new(33.2, 0.44, 0.38), cf = CFrame.new(-0.1, f3MidY, -11.38), color = C_GOLD, material = Enum.Material.Metal, parent = lm })

	-- Solid Waist-High 3rd-Floor Sky Garden Golden Balustrades (CanCollide = true!)
	local r3H = 2.20
	addWalkableRailing(lm, "Rail3F_Front", Vector3.new(-16.3, FLOOR3_Y, 6.15), Vector3.new(16.1, FLOOR3_Y, 6.15), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_Left", Vector3.new(-16.3, FLOOR3_Y, -11.15), Vector3.new(-16.3, FLOOR3_Y, 6.15), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_Rear", Vector3.new(-16.3, FLOOR3_Y, -11.15), Vector3.new(16.1, FLOOR3_Y, -11.15), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_Right", Vector3.new(16.1, FLOOR3_Y, -11.15), Vector3.new(16.1, FLOOR3_Y, 6.15), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)
	addWalkableRailing(lm, "Rail3F_StairGuard", Vector3.new(8.6, FLOOR3_Y, -8.4), Vector3.new(8.6, FLOOR3_Y, -1.6), r3H, C_PEARL, C_GOLD, Enum.Material.Metal)

	-- 6 Upper 2F->3F Pearl & Gold Support Columns
	for _, cp in ipairs({ { -12.6, 5.2 }, { -12.6, -10.2 }, { -6.4, 5.2 }, { 6.4, 5.2 }, { -6.4, -10.2 }, { 6.4, -10.2 } }) do
		makeSmoothPart({ name = "AtlasUpperCol", size = Vector3.new(1.02, 6.6, 1.02), cf = CFrame.new(cp[1], FLOOR2_Y + 3.3, cp[2]), color = C_PEARL, parent = lm })
		makeSmoothPart({ name = "AtlasUpperColCap", size = Vector3.new(1.28, 0.40, 1.28), cf = CFrame.new(cp[1], FLOOR2_Y + 6.45, cp[2]), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end

	-- =========================================================================
	-- 1. CENTER 2F OPEN-ARCH MEGA AQUARIUM WINDOW + SCULPTED 3D MANTA RAY!
	-- =========================================================================
	local ax, ay, az = 0.0, FLOOR2_Y, 1.8
	local aw, ah, ad = 12.0, 6.0, 3.6
	makeWalkablePart({ name = "CenterAtlasAquarium_Base", size = Vector3.new(aw + 0.5, 0.72, ad + 0.5), cf = CFrame.new(ax, ay + 0.36, az), color = C_STONE_D, parent = lm })
	makeWalkablePart({ name = "CenterAtlasAquarium_Collider", size = Vector3.new(aw, ah, ad), cf = CFrame.new(ax, ay + ah * 0.5, az), transparency = 1, castShadow = false, parent = lm })
	makeSmoothPart({ name = "CenterAtlasAquarium", size = Vector3.new(aw - 0.16, ah - 0.80, ad - 0.14), cf = CFrame.new(ax, ay + 0.72 + (ah - 0.80) * 0.5, az), color = Color3.fromRGB(112, 224, 255), material = Enum.Material.Glass, transparency = 0.54, castShadow = false, parent = lm })
	makeSmoothPart({ name = "CenterAtlasAquarium_Water", size = Vector3.new(aw - 0.55, ah - 1.20, ad - 0.55), cf = CFrame.new(ax, ay + 0.80 + (ah - 1.20) * 0.5, az), color = C_WATER, material = Enum.Material.Glass, transparency = 0.70, castShadow = false, parent = lm })
	-- Open Hollow Golden Arch & Aqua Diamond Jewel framing the Front of the Mega Manta Aquarium!
	for seg = 0, 7 do
		local a0 = (seg / 8) * math.pi
		local a1 = ((seg + 1) / 8) * math.pi
		local p0 = Vector3.new(ax + math.cos(a0) * 6.0, ay + 1.4 + math.sin(a0) * 5.2, az + 1.95)
		local p1 = Vector3.new(ax + math.cos(a1) * 6.0, ay + 1.4 + math.sin(a1) * 5.2, az + 1.95)
		makeSmoothPart({ name = "AtlasAquariumGoldArch_" .. tostring(seg + 1), size = Vector3.new(0.46, 0.46, (p1 - p0).Magnitude + 0.18), cf = CFrame.lookAt((p0 + p1) * 0.5, p1), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end
	local mantaGem = makeSmoothPart({ name = "AtlasArchDiamond", size = Vector3.new(1.8, 1.8, 0.76), cf = CFrame.new(ax, ay + 6.95, az + 2.05) * CFrame.Angles(0, 0, math.rad(45)), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(mantaGem, "NightLantern")
	mantaGem:SetAttribute("DayColor", C_AQUA)
	-- Carved Dark-Slate Corner Spandrels & Rear Gallery Facade Framing!
	for _, sx in ipairs({ -6.1, 6.1 }) do
		makeSmoothPart({ name = "AtlasAquariumSpandrel", size = Vector3.new(0.75, 5.8, 0.75), cf = CFrame.new(ax + sx, ay + 2.9, az + 1.92), color = C_STONE_D, parent = lm })
		makeSmoothPart({ name = "AtlasAquariumSpandrelCap", size = Vector3.new(1.05, 0.34, 1.05), cf = CFrame.new(ax + sx, ay + 5.8, az + 1.92), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end
	-- Rear Facade Ornate Gilded Arch Brackets flanking the Rear Infinity Cascade (Z = -11.65)
	for _, rx in ipairs({ -5.6, 5.6 }) do
		makeSmoothPart({ name = "AtlasRearFacadePillar", size = Vector3.new(0.82, 6.4, 0.82), cf = CFrame.new(rx, FLOOR2_Y + 3.2, -11.45), color = C_STONE_D, parent = lm })
		makeSmoothPart({ name = "AtlasRearFacadeCap", size = Vector3.new(1.12, 0.36, 1.12), cf = CFrame.new(rx, FLOOR2_Y + 6.4, -11.45), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
		makeSmoothPart({ name = "AtlasRearFacadeKeystone", size = Vector3.new(0.95, 0.95, 0.42), cf = CFrame.new(rx * 1.95, FLOOR2_Y - 0.35, -11.65) * CFrame.Angles(0, 0, math.rad(45)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	end
	-- Animated Gliding 3D Sapphire & Violet Manta Ray swimming smoothly inside the Center 2F Mega Aquarium!
	local mantaModel = Instance.new("Model")
	mantaModel.Name = "AquariumMantaModel"
	mantaModel.Parent = lm
	local mantaBody = makeSmoothPart({ name = "AquariumMantaBody", size = Vector3.new(2.4, 0.45, 2.2), cf = CFrame.new(ax, ay + 3.4, az) * CFrame.Angles(math.rad(-8), 0, 0), color = C_SAPPHIRE, parent = mantaModel })
	makeSmoothPart({ name = "AquariumMantaWingL", size = Vector3.new(3.2, 0.24, 1.6), cf = CFrame.new(ax - 2.3, ay + 3.65, az + 0.1) * CFrame.Angles(math.rad(-8), math.rad(14), math.rad(14)), color = C_VIOLET_L, material = Enum.Material.Neon, castShadow = false, parent = mantaModel })
	makeSmoothPart({ name = "AquariumMantaWingR", size = Vector3.new(3.2, 0.24, 1.6), cf = CFrame.new(ax + 2.3, ay + 3.65, az + 0.1) * CFrame.Angles(math.rad(-8), math.rad(-14), math.rad(-14)), color = C_VIOLET_L, material = Enum.Material.Neon, castShadow = false, parent = mantaModel })
	makeSmoothPart({ name = "AquariumMantaTail", size = Vector3.new(0.24, 0.20, 2.4), cf = CFrame.new(ax, ay + 3.2, az - 2.0), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = mantaModel })
	mantaModel.PrimaryPart = mantaBody
	mantaModel:SetAttribute("BobAmp", 0.45)
	mantaModel:SetAttribute("BobSpeed", 1.85)
	mantaModel:SetAttribute("SwayX", 1.85)
	mantaModel:SetAttribute("PitchAmp", 5.5)
	CollectionService:AddTag(mantaModel, "StallFloatBob")
	for i, cOff in ipairs({ Vector3.new(-4.0, 1.35, 0.4), Vector3.new(-1.5, 1.25, -0.5), Vector3.new(2.0, 1.40, 0.5), Vector3.new(4.2, 1.30, -0.4) }) do
		makeSmoothPart({ name = "AtlasTankCoral_" .. tostring(i), size = Vector3.new(1.5, 1.45, 1.1), cf = CFrame.new(Vector3.new(ax, ay, az) + cOff), color = if i % 2 == 1 then C_CORAL_P else C_CORAL_O, parent = lm })
	end

	-- 1st-Floor Interior Hall Furnishings: Glowing Celestial Star-Map Floor Mosaic + Twin Golden Reliquary Pedestals!
	makeSmoothPart({ name = "Atlas1F_StarMosaic", size = Vector3.new(18.0, 0.08, 6.8), cf = CFrame.new(0, FLOOR1_Y + 0.04, -5.2), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "Atlas1F_StarGlow", size = Vector3.new(14.8, 0.09, 3.2), cf = CFrame.new(0, FLOOR1_Y + 0.05, -5.2), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	for _, rx in ipairs({ -9.6, 9.6 }) do
		makeSmoothPart({ name = "AtlasReliquaryPedestal", size = Vector3.new(2.2, 2.2, 2.2), cf = CFrame.new(rx, FLOOR1_Y + 1.1, -6.4), color = C_STONE_D, parent = lm })
		local rOrb = makeSmoothPart({ name = "AtlasReliquaryOrb", size = Vector3.new(1.3, 1.3, 1.3), cf = CFrame.new(rx, FLOOR1_Y + 2.85, -6.4), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
		rOrb.Shape = Enum.PartType.Ball
		CollectionService:AddTag(rOrb, "NightLantern")
		rOrb:SetAttribute("DayColor", C_AQUA)
	end

	-- =========================================================================
	-- 2. INFINITY MEGA AQUARIUM DOME + 3-RING CELESTIAL ORBITAL SPIRE + AQUA BEACON!
	-- =========================================================================
	-- Infinity Mega Aquarium Dome grounded solidly on circular dark-slate plinth (ZERO glass poking into 2F ceiling!)
	local dx, dy, dz = 1.0, FLOOR3_Y, -2.4
	local domeCol = makeWalkablePart({ name = "MegaDomeCollider", size = Vector3.new(6.4, 11.2, 11.2), cf = CFrame.new(dx, dy + 3.2, dz) * CFrame.Angles(0, 0, math.rad(90)), transparency = 1, castShadow = false, parent = lm })
	domeCol.Shape = Enum.PartType.Cylinder
	local domePlinth = makeSmoothPart({ name = "MegaDomePlinth", size = Vector3.new(1.60, 14.3, 14.3), cf = CFrame.new(dx, dy + 0.80, dz) * CFrame.Angles(0, 0, math.rad(90)), color = C_STONE_D, parent = lm })
	domePlinth.Shape = Enum.PartType.Cylinder
	local domeBase = makeSmoothPart({ name = "MegaDomeGoldBase", size = Vector3.new(0.46, 14.9, 14.9), cf = CFrame.new(dx, dy + 1.66, dz) * CFrame.Angles(0, 0, math.rad(90)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	domeBase.Shape = Enum.PartType.Cylinder
	local megaDome = makeSmoothPart({ name = "MegaAquariumDome", size = Vector3.new(14.2, 9.8, 14.2), cf = CFrame.new(dx, dy + 5.15, dz), color = Color3.fromRGB(98, 218, 255), material = Enum.Material.Glass, transparency = 0.52, castShadow = false, parent = lm })
	megaDome.Shape = Enum.PartType.Ball
	local megaWater = makeSmoothPart({ name = "MegaDomeWater", size = Vector3.new(12.6, 8.2, 12.6), cf = CFrame.new(dx, dy + 4.55, dz), color = C_WATER, material = Enum.Material.Glass, transparency = 0.68, castShadow = false, parent = lm })
	megaWater.Shape = Enum.PartType.Ball
	for i, cOff in ipairs({ Vector3.new(-3.0, 2.8, 2.2), Vector3.new(3.2, 3.0, -2.0), Vector3.new(0.4, 2.6, 3.6), Vector3.new(-1.8, 3.2, -3.2) }) do
		makeSmoothPart({ name = "MegaDomeCoral_" .. tostring(i), size = Vector3.new(1.8, 2.6, 1.6), cf = CFrame.new(Vector3.new(dx, dy, dz) + cOff), color = if i % 2 == 1 then C_CORAL_P else C_VIOLET_L, parent = lm })
	end

	-- CELESTIAL ORBITAL SPIRE (Apex of Mega Aquarium Dome: Y = 25.0..38.8 — Deep Cosmic Orb + 3 LIVE SPINNING Golden Gyroscopic Rings!)
	local ox, oy, oz = dx, dy + 15.8, dz
	makeSmoothPart({ name = "OrbitalSpireStem", size = Vector3.new(1.8, 6.4, 1.8), cf = CFrame.new(ox, dy + 11.8, oz), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	local orbitalCore = makeSmoothPart({ name = "CelestialOrbitalCore", size = Vector3.new(4.1, 4.1, 4.1), cf = CFrame.new(ox, oy, oz), color = Color3.fromRGB(116, 62, 224), material = Enum.Material.Neon, castShadow = false, parent = lm })
	orbitalCore.Shape = Enum.PartType.Ball
	CollectionService:AddTag(orbitalCore, "NightLantern")
	orbitalCore:SetAttribute("DayColor", Color3.fromRGB(116, 62, 224))
	local orbitalSpireTop = makeSmoothPart({ name = "CelestialOrbitalCrownTip", size = Vector3.new(0.85, 3.6, 0.85), cf = CFrame.new(ox, oy + 4.4, oz) * CFrame.Angles(0, math.rad(45), 0), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(orbitalSpireTop, "NightLantern")
	orbitalSpireTop:SetAttribute("DayColor", C_AQUA)
	orbitalSpireTop:SetAttribute("BobAmp", 0.36)
	orbitalSpireTop:SetAttribute("BobSpeed", 2.1)
	orbitalSpireTop:SetAttribute("SpinSpeed", 0.95)
	CollectionService:AddTag(orbitalSpireTop, "StallFloatBob")
	local orbEmit = Instance.new("ParticleEmitter")
	orbEmit.Name = "AtlasOrbitalSparkles"
	orbEmit.Color = ColorSequence.new(C_AQUA, C_VIOLET_L)
	orbEmit.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.48), NumberSequenceKeypoint.new(1, 0) })
	orbEmit.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(1, 1) })
	orbEmit.Lifetime = NumberRange.new(1.2, 2.2)
	orbEmit.Rate = 14
	orbEmit.Speed = NumberRange.new(1.6, 3.4)
	orbEmit.SpreadAngle = Vector2.new(90, 90)
	orbEmit.LightEmission = 0.95
	orbEmit.Parent = orbitalSpireTop

	-- 3 Counter-Rotating Golden Gyroscopic Orbital Rings (LIVE animated via DioramaMotionController!)
	for rIdx, spec in ipairs({ { 8.4, 18, 12, -16, 0.52 }, { 6.8, -24, -18, 24, -0.74 }, { 5.4, 58, 22, 10, 0.96 } }) do
		local ringCF = CFrame.new(ox, oy, oz) * CFrame.Angles(math.rad(spec[2]), math.rad(spec[3]), math.rad(spec[4]))
		local rad = spec[1]
		local ringModel = Instance.new("Model")
		ringModel.Name = "OrbitalRingModel_" .. tostring(rIdx)
		ringModel.Parent = lm
		local ringPivot = makeSmoothPart({
			name = "OrbitalRingPivot_" .. tostring(rIdx),
			size = Vector3.new(0.3, 0.3, 0.3),
			cf = ringCF,
			color = C_GOLD,
			transparency = 1,
			castShadow = false,
			parent = ringModel,
		})
		ringModel.PrimaryPart = ringPivot
		for seg = 0, 11 do
			local a0 = (seg / 12) * math.pi * 2
			local a1 = ((seg + 1) / 12) * math.pi * 2
			local p0 = Vector3.new(math.cos(a0) * rad, 0, math.sin(a0) * rad)
			local p1 = Vector3.new(math.cos(a1) * rad, 0, math.sin(a1) * rad)
			makeSmoothPart({
				name = "OrbitalRing_" .. tostring(rIdx),
				size = Vector3.new(0.32, 0.32, (p1 - p0).Magnitude + 0.16),
				cf = ringCF * CFrame.lookAt((p0 + p1) * 0.5, p1),
				color = C_GOLD,
				material = Enum.Material.Metal,
				parent = ringModel,
			})
			if seg % 4 == 0 then
				local starGem = makeSmoothPart({ name = "OrbitalStarNode", size = Vector3.new(0.82, 0.82, 0.82), cf = ringCF * CFrame.new(p0), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = ringModel })
				starGem.Shape = Enum.PartType.Ball
				CollectionService:AddTag(starGem, "NightLantern")
				starGem:SetAttribute("DayColor", C_AQUA)
			end
		end
		ringModel:SetAttribute("SpinSpeed", spec[5])
		CollectionService:AddTag(ringModel, "StallOrbitalRing")
	end

	-- Right-Wing AQUA CRYSTAL BEACON SPIRE (High-Contrast Dark Slate + Translucent Sapphire Glass + Animated Levitating Tip!)
	local bx, bz = 13.8, -4.2
	makeSmoothPart({ name = "AtlasBeaconBase", size = Vector3.new(3.8, 4.4, 3.8), cf = CFrame.new(bx, FLOOR3_Y + 2.2, bz) * CFrame.Angles(0, math.rad(45), 0), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "AtlasBeaconGoldCollar1", size = Vector3.new(4.2, 0.42, 4.2), cf = CFrame.new(bx, FLOOR3_Y + 4.45, bz) * CFrame.Angles(0, math.rad(45), 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "AtlasBeaconMid", size = Vector3.new(2.7, 3.8, 2.7), cf = CFrame.new(bx, FLOOR3_Y + 6.45, bz) * CFrame.Angles(0, math.rad(45), 0), color = C_PEARL, parent = lm })
	makeSmoothPart({ name = "AtlasBeaconGoldCollar2", size = Vector3.new(3.1, 0.36, 3.1), cf = CFrame.new(bx, FLOOR3_Y + 8.45, bz) * CFrame.Angles(0, math.rad(45), 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	-- 4 Angled Deep Translucent Amethyst Crystal Prongs flaring around the spire waist
	for _, angDeg in ipairs({ 0, 90, 180, 270 }) do
		local rad = math.rad(angDeg)
		local pCF = CFrame.new(bx + math.cos(rad) * 1.95, FLOOR3_Y + 7.4, bz + math.sin(rad) * 1.95)
			* CFrame.Angles(0, -rad, math.rad(-18))
		makeSmoothPart({ name = "AtlasBeaconProng", size = Vector3.new(0.76, 4.6, 0.76), cf = pCF, color = Color3.fromRGB(98, 44, 206), material = Enum.Material.Glass, transparency = 0.20, castShadow = false, parent = lm })
	end
	-- Translucent Deep Sapphire Crystal Obelisk + Concentrated Inner Neon Core + Levitating Apex Tip!
	makeSmoothPart({ name = "AtlasAquaBeaconCrystal", size = Vector3.new(1.85, 5.6, 1.85), cf = CFrame.new(bx, FLOOR3_Y + 11.4, bz) * CFrame.Angles(0, math.rad(45), 0), color = Color3.fromRGB(28, 138, 224), material = Enum.Material.Glass, transparency = 0.22, castShadow = false, parent = lm })
	local beaconCore = makeSmoothPart({ name = "AtlasAquaBeaconCore", size = Vector3.new(0.76, 4.6, 0.76), cf = CFrame.new(bx, FLOOR3_Y + 11.4, bz) * CFrame.Angles(0, math.rad(45), 0), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(beaconCore, "NightLantern")
	beaconCore:SetAttribute("DayColor", C_AQUA)
	local beaconTip = makeSmoothPart({ name = "AtlasAquaBeaconTip", size = Vector3.new(0.95, 3.8, 0.95), cf = CFrame.new(bx, FLOOR3_Y + 16.0, bz) * CFrame.Angles(0, math.rad(45), 0), color = C_AQUA, material = Enum.Material.Neon, castShadow = false, parent = lm })
	CollectionService:AddTag(beaconTip, "NightLantern")
	beaconTip:SetAttribute("DayColor", C_AQUA)
	beaconTip:SetAttribute("BobAmp", 0.44)
	beaconTip:SetAttribute("BobSpeed", 2.0)
	beaconTip:SetAttribute("SpinSpeed", 0.88)
	CollectionService:AddTag(beaconTip, "StallFloatBob")
	local bSp = Instance.new("ParticleEmitter")
	bSp.Name = "AtlasBeaconSparkles"
	bSp.Color = ColorSequence.new(C_AQUA, Color3.fromRGB(255, 255, 255))
	bSp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.40), NumberSequenceKeypoint.new(1, 0) })
	bSp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
	bSp.Lifetime = NumberRange.new(1.0, 1.9)
	bSp.Rate = 10
	bSp.Speed = NumberRange.new(1.4, 2.8)
	bSp.SpreadAngle = Vector2.new(80, 80)
	bSp.LightEmission = 0.95
	bSp.Parent = beaconTip

	-- =========================================================================
	-- 3. TWIN MANTA WING CANOPIES, 4 INFINITY WATERFALLS, SKY GARDEN & TWIN SKIFFS!
	-- =========================================================================
	-- Twin Sweeping Deep Royal-Indigo & Antique Gold Manta Wing Canopies (rich high contrast, zero pastel wash!)
	makeSmoothPart({ name = "MantaWingCanopy_L", size = Vector3.new(8.6, 0.34, 11.4), cf = CFrame.new(-14.6, FLOOR3_Y + 5.2, -1.6) * CFrame.Angles(0, 0, math.rad(22)), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "MantaWingGoldRim_L", size = Vector3.new(8.8, 0.28, 1.2), cf = CFrame.new(-14.6, FLOOR3_Y + 5.2, 4.4) * CFrame.Angles(0, 0, math.rad(22)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "MantaWingCanopy_R", size = Vector3.new(8.4, 0.34, 11.4), cf = CFrame.new(14.4, FLOOR3_Y + 5.2, -1.6) * CFrame.Angles(0, 0, math.rad(-22)), color = C_VIOLET, parent = lm })
	makeSmoothPart({ name = "MantaWingGoldRim_R", size = Vector3.new(8.6, 0.28, 1.2), cf = CFrame.new(14.4, FLOOR3_Y + 5.2, 4.4) * CFrame.Angles(0, 0, math.rad(-22)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	-- Sweeping Harmonic Whale-Bone Arch supporting the Colossal Atlas Whale!
	buildWhaleBoneArch(lm, "AtlasHarmonicWhaleArch", Vector3.new(-15.6, FLOOR3_Y + 0.6, 4.8), Vector3.new(6.8, FLOOR3_Y + 0.6, 4.8), 6.2, 2.2, 5)

	-- 4 CASCADING INFINITY WATERFALLS (Front-Left, Front-Right, East Spire & MASSIVE Rear Centerpiece Cascade!)
	addInfinityWaterfall("InfinityWaterfall_FrontL", -10.8, FLOOR3_Y, FLOOR1_Y, 6.4, 2.4)
	addInfinityWaterfall("InfinityWaterfall_FrontR",  10.2, FLOOR3_Y, FLOOR1_Y, 6.4, 2.4)
	addInfinityWaterfall("InfinityWaterfall_Spire",   15.2, FLOOR3_Y + 6.0, FLOOR2_Y, -1.2, 2.0)
	addInfinityWaterfall("InfinityWaterfall_Rear",     0.0, FLOOR3_Y, FLOOR1_Y, -11.6, 5.4)

	-- 3rd-Floor Sky Garden Prestige Perks: Interactive Atlas Sky Telescope (West) & Palace Trophy Pedestal (East)!
	makeSmoothPart({ name = "AtlasTelescopeStand", size = Vector3.new(0.42, 2.35, 0.42), cf = CFrame.new(-11.6, FLOOR3_Y + 1.175, 4.6), color = C_STONE_D, parent = lm })
	local atlasScope = makeSmoothPart({ name = "AtlasSkyTelescope", size = Vector3.new(2.8, 0.48, 0.48), cf = CFrame.new(-11.6, FLOOR3_Y + 2.50, 4.6) * CFrame.Angles(0, math.rad(90), math.rad(16)), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	atlasScope.Shape = Enum.PartType.Cylinder
	CollectionService:AddTag(atlasScope, "PalaceSkyTelescope")
	makeSmoothPart({ name = "PalaceTrophyPlinth", size = Vector3.new(2.3, 1.70, 2.3), cf = CFrame.new(12.2, FLOOR3_Y + 0.85, 4.4), color = C_STONE_D, parent = lm })
	makeSmoothPart({ name = "PalaceTrophyGoldRim", size = Vector3.new(2.55, 0.30, 2.55), cf = CFrame.new(12.2, FLOOR3_Y + 1.78, 4.4), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
	makeSmoothPart({ name = "PalaceTrophyAnchor", size = Vector3.new(0.4, 0.4, 0.4), cf = CFrame.new(12.2, FLOOR3_Y + 3.15, 4.4), color = C_AQUA, transparency = 1, castShadow = false, parent = lm })

	-- Twin Front & Rear Royal Purple Atlas Banners (✦)
	addAtlasBanner("AtlasBanner_FrontL", CFrame.new(-7.4, FLOOR3_Y - 1.0, 6.65), Vector3.new(2.15, 3.8, 0.14), Enum.NormalId.Back)
	addAtlasBanner("AtlasBanner_FrontR", CFrame.new( 7.4, FLOOR3_Y - 1.0, 6.65), Vector3.new(2.15, 3.8, 0.14), Enum.NormalId.Back)
	addAtlasBanner("AtlasBanner_RearL",  CFrame.new(-7.4, FLOOR3_Y - 1.0, -11.65), Vector3.new(2.15, 3.8, 0.14), Enum.NormalId.Front)
	addAtlasBanner("AtlasBanner_RearR",  CFrame.new( 7.4, FLOOR3_Y - 1.0, -11.65), Vector3.new(2.15, 3.8, 0.14), Enum.NormalId.Front)

	-- 6 Floating Bioluminescent Jellyfish Lamps & 3rd-Floor Sky Garden Coastal Palms!
	drawJellyfishLantern(lm, "AtlasJelly_3FLeft",   Vector3.new(-15.2, FLOOR3_Y + 3.2,  4.4), C_VIOLET_L, C_AQUA, 1.05)
	drawJellyfishLantern(lm, "AtlasJelly_3FRight",  Vector3.new( 15.2, FLOOR3_Y + 3.2,  4.4), C_VIOLET_L, C_AQUA, 1.05)
	drawJellyfishLantern(lm, "AtlasJelly_2FLeft",   Vector3.new(-10.8, FLOOR2_Y + 4.4,  4.6), C_VIOLET_L, C_AQUA, 0.95)
	drawJellyfishLantern(lm, "AtlasJelly_2FRight",  Vector3.new( 10.8, FLOOR2_Y + 4.4,  4.6), C_VIOLET_L, C_AQUA, 0.95)
	drawJellyfishLantern(lm, "AtlasJelly_1FHall",   Vector3.new(  0.0, FLOOR2_Y - 1.5, -5.2), C_VIOLET_L, C_AQUA, 1.00)
	drawJellyfishLantern(lm, "AtlasJelly_Rear3F",   Vector3.new( -8.6, FLOOR3_Y + 3.2, -9.8), C_VIOLET_L, C_AQUA, 1.00)

	for idx, ps in ipairs({
		{ x = -14.8, y = FLOOR3_Y + 1.8, z = -9.6, lean = 12 },
		{ x = -14.8, y = FLOOR3_Y + 1.8, z =  4.6, lean = 10 },
		{ x =  14.8, y = FLOOR3_Y + 1.8, z =  4.6, lean = -10 },
		{ x = -14.8, y = FLOOR2_Y + 1.8, z = -10.2, lean = 12 },
		{ x =  14.8, y = FLOOR2_Y + 1.8, z = -10.2, lean = -12 },
	}) do
		makeSmoothPart({ name = "AtlasSkyPalmTrunk_" .. tostring(idx), size = Vector3.new(0.46, 3.2, 0.46), cf = CFrame.new(ps.x, ps.y, ps.z) * CFrame.Angles(0, 0, math.rad(ps.lean)), color = theme.woodMid, parent = lm })
		for _, rotY in ipairs({ 0, 90, 180, 270 }) do
			makeSmoothPart({ name = "AtlasSkyPalmLeaf", size = Vector3.new(2.3, 0.20, 0.86), cf = CFrame.new(ps.x, ps.y + 1.65, ps.z) * CFrame.Angles(0, math.rad(rotY), math.rad(22)), color = C_LEAF, parent = lm })
		end
	end

	-- Twin Moored Royal Sailing Skiffs (Front-Left & Front-Right of the Grand Celestial Port!)
	for _, sk in ipairs({ { x = -17.4, z = 6.2, yaw = 16, col = theme.woodMid }, { x = 16.8, z = 6.2, yaw = -16, col = C_VIOLET } }) do
		local scf = CFrame.new(sk.x, -1.05, sk.z) * CFrame.Angles(0, math.rad(sk.yaw), 0)
		makeSmoothPart({ name = "AtlasPortSkiffHull", size = Vector3.new(4.4, 0.86, 1.8), cf = scf, color = sk.col, parent = lm })
		makeSmoothPart({ name = "AtlasPortSkiffGold", size = Vector3.new(4.6, 0.22, 1.98), cf = scf * CFrame.new(0, 0.42, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
		makeSmoothPart({ name = "AtlasPortSkiffMast", size = Vector3.new(0.18, 3.8, 0.18), cf = scf * CFrame.new(0, 2.1, 0), color = C_GOLD, material = Enum.Material.Metal, parent = lm })
		makeSmoothPart({ name = "AtlasPortSkiffSail", size = Vector3.new(2.4, 2.5, 0.12), cf = scf * CFrame.new(0.4, 2.3, 0) * CFrame.Angles(0, math.rad(10), math.rad(-8)), color = C_PEARL, parent = lm })
	end
end

-- Level 10: The Oceanic Atlas (Mythic Craft — Walkable 3-Story Citadel, Colossal Atlas Whale, Mega Dome & Orbital Spire!)
local function buildTheOceanicAtlas(): Model
	local theme = LEVEL_THEMES[10]

	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv10"

	local pivot = makeSmoothPart({
		name = "StallPivot",
		size = Vector3.new(0.4, 0.4, 0.4),
		cf = CFrame.new(0, 0, 0),
		color = Color3.fromRGB(255, 255, 255),
		transparency = 1,
		castShadow = false,
		parent = model,
	})
	model.PrimaryPart = pivot

	-- Colossal 3-Story Mythic Citadel Grid: V = 0.58 studs (~41.6w x ~23.6d!)
	local g = MagicaVoxelKit.createGrid(0.58)

	local pal: MagicaVoxelKit.VoxelPalette = {
		woodWarm = { color = theme.woodWarm },
		woodMid = { color = theme.woodMid },
		woodDark = { color = theme.woodDark },
		woodSeam = { color = theme.woodSeam },
		woodLight = { color = theme.woodLight },
		pearl = { color = Color3.fromRGB(64, 74, 112) },      -- Deep Twilight Slate-Stone (replaces washed-out white!)
		stoneMid = { color = Color3.fromRGB(52, 62, 96) },    -- Rich Abyssal Slate Masonry
		stoneDark = { color = Color3.fromRGB(32, 38, 64) },   -- Deep Shadow Obsidian Stone
		gold = { color = Color3.fromRGB(214, 162, 44), material = Enum.Material.Metal },
		aquaCrystal = { color = Color3.fromRGB(56, 208, 240), material = Enum.Material.Neon, nightLantern = true },
		amethyst = { color = Color3.fromRGB(134, 76, 224), material = Enum.Material.Neon, nightLantern = true },
		violet = { color = Color3.fromRGB(52, 24, 118) },
		coralPink = { color = Color3.fromRGB(212, 66, 140) },
		coralViolet = { color = Color3.fromRGB(122, 54, 208) },
		rope = { color = Color3.fromRGB(214, 172, 66), material = Enum.Material.Metal },
		iceBright = { color = Color3.fromRGB(210, 230, 244) },
		iceMid = { color = Color3.fromRGB(124, 190, 232) },
	}

	local function drawAtlasPillar(px: number, pz: number, yTop: number)
		g:fillBox(px, 3, pz, px + 1, yTop, pz + 1, "pearl", false)
		g:fillBox(px, 3, pz, px + 1, 4, pz + 1, "stoneDark", false)
		g:fillBox(px, 5, pz, px + 1, 5, pz + 1, "gold", false)
		g:fillBox(px, yTop - 1, pz, px + 1, yTop - 1, pz + 1, "gold", false)
		g:fillBox(px, yTop, pz, px + 1, yTop, pz + 1, "violet", false)
		g:fillBox(px, 7, pz + 1, px, yTop - 3, pz + 1, "aquaCrystal", false)
		g:fillBox(px, 7, pz, px, yTop - 3, pz, "amethyst", false)
	end

	-- =========================================================================
	-- 1. GRAND CELESTIAL DOCK (PORT: ix = -35..+35, iz = -23..+15 -> 41.2w x 22.6d!)
	-- =========================================================================
	g:fillBox(-35, 0, -23, 35, 1, -22, "stoneDark", false)
	g:fillBox(-35, 0, 14, 35, 1, 15, "stoneDark", false)
	g:fillBox(-35, 0, -22, -34, 1, 14, "stoneMid", false)
	g:fillBox(34, 0, -22, 35, 1, 14, "stoneMid", false)
	-- Central Royal Port Entrance Steps (ix = -7..+7, iz = +15..+16)
	g:fillBox(-7, 0, 16, 7, 1, 16, "pearl", false)
	g:fillBox(-6, 1, 15, 6, 1, 15, "gold", false)
	-- Deep Rear Port Entry Steps (ix = -9..+9, iz = -24)
	g:fillBox(-9, 0, -24, 9, 1, -24, "pearl", false)
	g:fillBox(-8, 1, -23, 8, 1, -23, "gold", false)

	-- Wide Celestial Port Deck (iy = 2 -> top Y = -0.30!)
	g:fillBox(-35, 2, -23, 35, 2, 15, "woodWarm", false)
	for _, sz in ipairs({ -18, -11, -4, 3, 10 }) do
		g:fillBox(-34, 2, sz, 34, 2, sz, "woodSeam", false)
	end
	g:fillBox(-35, 2, -23, 35, 2, -23, "pearl", false)
	g:fillBox(-35, 2, 15, 35, 2, 15, "pearl", false)
	g:fillBox(-35, 2, -22, -35, 2, 14, "pearl", false)
	g:fillBox(35, 2, -22, 35, 2, 14, "pearl", false)

	-- Glowing Amethyst & Aqua Crystal Bollards + Golden Chains (Front + Deep Rear!)
	for _, bx in ipairs({ -34, -24, -15, -8, 7, 14, 23, 33 }) do
		g:fillBox(bx, 0, 14, bx + 1, 5, 15, "stoneMid", false)
		g:fillBox(bx, 6, 14, bx + 1, 6, 15, "gold", false)
		g:fillBox(bx, 7, 15, bx, 8, 15, if (bx % 2 == 0) then "aquaCrystal" else "amethyst", false)
	end
	for _, bx in ipairs({ -34, -18, 16, 33 }) do
		g:fillBox(bx, 0, -23, bx + 1, 5, -22, "stoneMid", false)
		g:fillBox(bx, 6, -23, bx + 1, 6, -22, "gold", false)
		g:fillBox(bx, 7, -23, bx, 8, -23, "aquaCrystal", false)
	end
	g:fillBox(-32, 4, 15, -25, 4, 15, "rope", false)
	g:fillBox(-22, 4, 15, -16, 4, 15, "rope", false)
	g:fillBox(16, 4, 15, 22, 4, 15, "rope", false)
	g:fillBox(25, 4, 15, 32, 4, 15, "rope", false)

	-- =========================================================================
	-- 2. FRONT-LEFT LUXURY FISH DISPLAY COUNTER + CRUSHED ICE BED
	-- =========================================================================
	-- Counter spans ix: -24..-4, iz: +4..+10 -> crushed ice top at iy = 7 (local Y = +2.60!)
	g:fillBox(-24, 3, 4, -4, 6, 10, "stoneMid", false)
	g:fillBox(-24, 4, 10, -4, 4, 10, "violet", false)
	g:fillBox(-24, 5, 10, -4, 5, 10, "gold", false)
	g:fillBox(-24, 7, 10, -4, 7, 10, "pearl", false)
	g:fillBox(-24, 7, 4, -24, 7, 10, "pearl", false)
	g:fillBox(-4, 7, 4, -4, 7, 10, "pearl", false)
	g:fillBox(-24, 7, 4, -4, 8, 4, "pearl", false)
	for _, bx in ipairs({ -24, -17, -11, -4 }) do
		g:fillBox(bx, 3, 10, bx, 7, 10, "gold", false)
	end
	g:fillBox(-23, 7, 5, -5, 7, 9, "iceBright", false)
	g:fillBox(-20, 7, 6, -12, 7, 8, "iceMid", false)
	g:fillBox(-10, 7, 6, -6, 7, 8, "iceMid", false)

	-- =========================================================================
	-- 3. CITADEL COLONNADE PILLARS (CLEAR OF SYMMETRICAL STAIRCASE BAYS!)
	-- =========================================================================
	drawAtlasPillar(-32, 11, 14)
	drawAtlasPillar(-10, 11, 14)
	drawAtlasPillar(9, 11, 14)
	drawAtlasPillar(31, 11, 14)
	drawAtlasPillar(-32, -20, 14)
	drawAtlasPillar(-12, -20, 14)
	drawAtlasPillar(11, -20, 14)
	drawAtlasPillar(31, -20, 14)
	-- Gilded Archway Lintels (Front & Deep Rear!)
	g:fillBox(-32, 14, 11, 32, 14, 12, "violet", false)
	g:fillBox(-32, 13, 12, 32, 13, 12, "gold", false)
	g:fillBox(-32, 14, -20, 32, 14, -19, "violet", false)
	g:fillBox(-32, 13, -20, 32, 13, -20, "gold", false)

	-- =========================================================================
	-- 4. LUSH MYTHIC CORAL GARDENS FLANKING PORT & REAR TERRACES!
	-- =========================================================================
	for _, gd in ipairs({
		{ -33, -31, 8, 10, "coralPink" },
		{ 31, 33, 8, 10, "coralViolet" },
		{ -14, -11, -23, -21, "coralPink" },
		{ 11, 14, -23, -21, "coralViolet" },
		{ -33, -31, -18, -15, "coralViolet" },
		{ 31, 33, -18, -15, "coralPink" },
	}) do
		g:fillBox(gd[1], 3, gd[3], gd[2], 4, gd[4], "stoneDark", false)
		g:fillBox(gd[1], 5, gd[3], gd[2], 8, gd[4], gd[5], false)
	end

	-- Compile Citadel Voxel Architecture + 1F Royal Portal Glow (#1)
	MagicaVoxelKit.compile(g, pal, {
		name = "StallMainVoxels",
		originCF = CFrame.new(0, -1.75, 0),
		parent = model,
		defaultCanCollide = false,
		defaultCanQuery = false,
		lightColor = Color3.fromRGB(182, 132, 255),
		lightOffset = Vector3.new(0, 3.6, 7.0),
		lightRange = 20,
		lightDayBrightness = 0.10,
		lightNightBrightness = 0.40,
		tagAsRemodel = false,
	})

	-- Seven additional Night-Tide PointLights (8 total!): balanced for rich bioluminescent contrast with zero washout!
	addNightLanternLight(model, "OrbitalApexLight", Vector3.new(1.0, 29.8, -2.4), Color3.fromRGB(148, 92, 244), 32, 0.66, 0.10)
	addNightLanternLight(model, "AquaBeaconLight", Vector3.new(13.8, 28.2, -4.2), Color3.fromRGB(68, 212, 246), 30, 0.64, 0.10)
	addNightLanternLight(model, "MegaDomeLight", Vector3.new(1.0, 18.2, -2.4), Color3.fromRGB(64, 206, 244), 22, 0.46, 0.10)
	addNightLanternLight(model, "MantaAquariumLight", Vector3.new(0, 10.2, 2.2), Color3.fromRGB(64, 208, 244), 18, 0.38, 0.10)
	addNightLanternLight(model, "SkyGardenLight", Vector3.new(-12.0, 17.5, 1.0), Color3.fromRGB(136, 110, 242), 20, 0.38, 0.10)
	addNightLanternLight(model, "AtlasHallLight", Vector3.new(0, 5.2, -5.2), Color3.fromRGB(122, 146, 240), 16, 0.36, 0.10, true)
	addNightLanternLight(model, "RearCascadeLight", Vector3.new(0, 6.2, -11.8), Color3.fromRGB(64, 214, 246), 18, 0.37, 0.10, true)

	-- Build Landmarks (Walkable 3F Sky Garden, Symmetrical Stairs, Mega Manta Aquarium, Orbital Spire, 4 Waterfalls!)
	buildOceanicAtlasLandmarks(model, theme)
	-- Build Colossal 3D Sculpted Celestial Atlas Whale arcing across the 3rd-Floor Sky Garden!
	buildAtlasWhaleSculpture(model, theme)
	-- Chalkboard Menu beside Central Royal Entrance
	buildChalkboardMenu(model, theme, CFrame.new(6.6, -0.25, 7.6) * CFrame.Angles(0, math.rad(-14), 0))

	CollectionService:AddTag(model, "MagicaVoxelArt")
	return model
end

-- =============================================================================
-- 10-TIER PROGRESSIVE PHYSICAL SCALE SYSTEM, DYNAMIC SLOTS & DYNAMIC CASHIER
-- =============================================================================
-- Every tier visibly scales up in width, depth, and height around FLOOR_Y (-1.55);
-- Lv.8–Lv.10 push forward toward Harbor Boulevard (dynamic NpcCounter) AND Lv.9–Lv.10 scale deep rearward (3-story!)
export type TierLayoutSpec = {
	scale: number,
	zShift: number,
	-- Unscaled ice bed geometry (center X/Z, half-width/depth, top Y) before applying scale & zShift:
	iceCenterX: number,
	iceHalfW: number,
	iceTopY: number,
	iceCenterZ: number,
	iceHalfD: number,
	-- Approximate scaled solid collider box (width, height, depth) around (0, FLOOR_Y + h/2, zShift):
	-- (Ignored when hasWalkableInterior == true, since walkable tiers provide precision 1F/2F/3F/stair/counter colliders!)
	colW: number,
	colH: number,
	colD: number,
	-- Dynamic per-tier CashRegister local offset (X, Z) + yaw (0 = front-right Lv.1-7; 180 = Rear Courtyard Lv.8-10!)
	cashX: number,
	cashZ: number,
	cashYawDeg: number?,
	-- Dynamic per-tier NpcCounter local Z offset (stays 6.5 for Lv.1-7, slides toward Harbor Boulevard for Lv.8-10!)
	npcZ: number?,
	-- True for walkable multi-story landmarks (Lv.6–Lv.10) that embed their own walkable floors, stairs & counter collider
	hasWalkableInterior: boolean?,
}

local TIER_SPECS: { [number]: TierLayoutSpec } = {
	[1]  = { scale = 0.76, zShift =  0.00, iceCenterX =  0.0, iceHalfW = 4.9, iceTopY = 1.65, iceCenterZ = 0.00, iceHalfD = 1.10, colW = 10.6, colH = 3.2, colD = 4.2,  cashX = 10.3, cashZ =   1.2, cashYawDeg =   0, npcZ =  6.5 },
	[2]  = { scale = 0.86, zShift =  0.00, iceCenterX = -0.4, iceHalfW = 4.9, iceTopY = 1.65, iceCenterZ = 0.00, iceHalfD = 1.10, colW = 14.0, colH = 3.4, colD = 4.8,  cashX = 12.2, cashZ =   1.6, cashYawDeg =   0, npcZ =  6.5 },
	[3]  = { scale = 0.97, zShift =  0.00, iceCenterX = -0.6, iceHalfW = 4.7, iceTopY = 1.65, iceCenterZ = 0.00, iceHalfD = 1.10, colW = 16.4, colH = 3.6, colD = 5.6,  cashX = 13.6, cashZ =   2.0, cashYawDeg =   0, npcZ =  6.5 },
	[4]  = { scale = 1.10, zShift = -0.35, iceCenterX = -0.6, iceHalfW = 4.7, iceTopY = 1.65, iceCenterZ = 0.00, iceHalfD = 1.10, colW = 19.0, colH = 3.8, colD = 6.4,  cashX = 15.0, cashZ =   2.6, cashYawDeg =   0, npcZ =  6.5 },
	[5]  = { scale = 1.00, zShift = -0.60, iceCenterX = -1.7, iceHalfW = 4.8, iceTopY = 1.99, iceCenterZ = 0.00, iceHalfD = 1.20, colW = 21.6, colH = 4.0, colD = 7.2,  cashX = 16.2, cashZ =   3.4, cashYawDeg =   0, npcZ =  6.5 },
	[6]  = { scale = 1.00, zShift = -0.95, iceCenterX = -2.2, iceHalfW = 5.0, iceTopY = 2.16, iceCenterZ = 0.20, iceHalfD = 1.20, colW = 24.4, colH = 4.2, colD = 8.4,  cashX = 17.5, cashZ =   4.0, cashYawDeg =   0, npcZ =  6.5, hasWalkableInterior = true },
	[7]  = { scale = 1.00, zShift = -1.75, iceCenterX = -2.6, iceHalfW = 5.4, iceTopY = 2.33, iceCenterZ = 0.20, iceHalfD = 1.20, colW = 27.6, colH = 4.4, colD = 9.8,  cashX = 19.0, cashZ =   4.6, cashYawDeg =   0, npcZ =  6.5, hasWalkableInterior = true },
	[8]  = { scale = 1.00, zShift =  0.55, iceCenterX = -3.5, iceHalfW = 6.6, iceTopY = 2.30, iceCenterZ = 2.16, iceHalfD = 1.25, colW = 34.0, colH = 4.8, colD = 14.5, cashX = 11.5, cashZ = -12.0, cashYawDeg = 180, npcZ =  9.6, hasWalkableInterior = true },
	[9]  = { scale = 1.00, zShift = -0.35, iceCenterX = -3.9, iceHalfW = 7.0, iceTopY = 2.45, iceCenterZ = 3.36, iceHalfD = 1.30, colW = 38.0, colH = 5.2, colD = 19.6, cashX = 11.5, cashZ = -16.8, cashYawDeg = 180, npcZ = 10.0, hasWalkableInterior = true },
	[10] = { scale = 1.00, zShift = -0.85, iceCenterX = -8.1, iceHalfW = 5.5, iceTopY = 2.60, iceCenterZ = 4.06, iceHalfD = 1.30, colW = 40.6, colH = 5.5, colD = 22.0, cashX = 11.5, cashZ = -17.6, cashYawDeg = 180, npcZ = 10.4, hasWalkableInterior = true },
}

local function scaleModelAroundFloor(model: Model, spec: TierLayoutSpec)
	local s = spec.scale
	local zShift = spec.zShift
	local pivotPart = model.PrimaryPart
	local anchor = Vector3.new(0, FLOOR_Y, 0)

	if math.abs(s - 1.0) > 0.001 or math.abs(zShift) > 0.001 then
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc ~= pivotPart then
				local cf = desc.CFrame
				local rel = cf.Position - anchor
				local newPos = Vector3.new(
					anchor.X + rel.X * s,
					anchor.Y + rel.Y * s,
					anchor.Z + rel.Z * s + zShift
				)
				desc.Size = desc.Size * s
				desc.CFrame = CFrame.new(newPos) * cf.Rotation
			elseif desc:IsA("PointLight") then
				desc.Range = math.clamp(desc.Range * math.clamp(s, 0.85, 1.35), 14, 56)
			end
		end
	end

	-- Single-story tiers (Lv.1–Lv.5) use a single invisible StallCollider box.
	-- Walkable multi-story landmarks (Lv.6–Lv.10) ship precision WalkableFloor_1F/2F/3F, WalkableStairRamp,
	-- CounterCollider & solid perimeter balustrades so players freely explore every story!
	if not spec.hasWalkableInterior then
		local col = makeSmoothPart({
			name = "StallCollider",
			size = Vector3.new(spec.colW, spec.colH, spec.colD),
			cf = CFrame.new(0, FLOOR_Y + spec.colH * 0.5, zShift),
			color = Color3.fromRGB(255, 255, 255),
			transparency = 1,
			castShadow = false,
			parent = model,
		})
		col.CanCollide = true
		col.CanQuery = false
	end
end

-- Per-tier builder registry (ALL 10 / 10 BESPOKE TIERS COMPLETE!)
local TIER_BUILDERS: { [number]: () -> Model } = {
	[1]  = function() return buildHarborFishStall(1) end,
	[2]  = function() return buildCaptainsWharfStall() end,
	[3]  = function() return buildCommodoresPierStall() end,
	[4]  = function() return buildAdmiralsWatchtowerStall() end,
	[5]  = function() return buildGrandLighthouseMarket() end,
	[6]  = function() return buildOceanicBazaar() end,
	[7]  = function() return buildCelestialAquarium() end,
	[8]  = function() return buildOceanicEmporium() end,
	[9]  = function() return buildEtherealMarineSanctuary() end,
	[10] = function() return buildTheOceanicAtlas() end,
}

function MarketStallBuilder.getTierSpec(customerLevel: number): TierLayoutSpec
	local safeLvl = math.clamp(math.floor(customerLevel or 1), 1, MAX_STALL_LEVEL)
	return TIER_SPECS[safeLvl] or TIER_SPECS[1]
end

-- Returns exact world CFrame for CashRegister (front-right on Lv.1–7, Rear Courtyard facing 180° on Lv.8–10; auto-mirrors Plot5..8!)
function MarketStallBuilder.getCashRegisterCFrame(counterCFrame: CFrame, customerLevel: number): CFrame
	local spec = MarketStallBuilder.getTierSpec(customerLevel)
	return counterCFrame * CFrame.new(spec.cashX, -0.1, spec.cashZ) * CFrame.Angles(0, math.rad(spec.cashYawDeg or 0), 0)
end

-- Returns exact world CFrame for NpcCounter right in front of this tier (slides toward road on Lv.8–10!)
function MarketStallBuilder.getNpcCounterCFrame(counterCFrame: CFrame, customerLevel: number): CFrame
	local spec = MarketStallBuilder.getTierSpec(customerLevel)
	return counterCFrame * CFrame.new(0, -1.6, spec.npcZ or 6.5)
end

-- Returns exact world CFrame on top of this tier's scaled crushed-ice display bed for slotIndex 1..12!
function MarketStallBuilder.getDisplaySlotCFrame(counterCFrame: CFrame, customerLevel: number, slotIndex: number): CFrame
	local spec = MarketStallBuilder.getTierSpec(customerLevel)
	local s = spec.scale
	local idx = math.clamp(math.floor(slotIndex or 1), 1, 12)
	local col = (idx - 1) % 6 -- 0..5 across width
	local row = math.floor((idx - 1) / 6) -- 0 = back row, 1 = front row

	local uX = (col / 5) * 2 - 1 -- -1..+1
	local uZ = if row == 0 then -0.58 else 0.58
	local localX = (spec.iceCenterX + uX * spec.iceHalfW * 0.88) * s
	local localY = FLOOR_Y + (spec.iceTopY - FLOOR_Y) * s + 0.52
	local localZ = (spec.iceCenterZ + uZ * spec.iceHalfD) * s + spec.zShift

	return counterCFrame * CFrame.new(localX, localY, localZ) * CFrame.Angles(0, math.rad(90), 0)
end

function MarketStallBuilder.build(counterCFrame: CFrame, customerLevel: number): Model
	local safeLvl = math.clamp(math.floor(customerLevel or 1), 1, MAX_STALL_LEVEL)
	local template = templateCache[safeLvl]
	if not template then
		local builder = TIER_BUILDERS[safeLvl] or TIER_BUILDERS[1]
		template = builder()
		template.Name = "MarketStall_Lv" .. tostring(safeLvl)
		scaleModelAroundFloor(template, MarketStallBuilder.getTierSpec(safeLvl))
		templateCache[safeLvl] = template
	end

	local clone = template:Clone()
	clone:PivotTo(counterCFrame)
	return clone
end

function MarketStallBuilder.clearCache()
	for lvl, mdl in pairs(templateCache) do
		mdl:Destroy()
		templateCache[lvl] = nil
	end
end

return MarketStallBuilder
