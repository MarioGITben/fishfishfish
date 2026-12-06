--!strict

-- Handcrafted MagicaVoxel 3D Market Stall Builder (Per-Tier Modular Architecture)
-- • Builds standalone, zero-Studs matte MagicaVoxel stalls anchored local to MarketCounter.CFrame
--   (+Z faces the Harbor Boulevard / NPC customers; Plot5..8 mirror automatically!).
-- • Preserves exact DisplaySlot_1..12 alignment on the crushed-ice bed (local Y ≈ +1.65) and keeps
--   full walkway clearance around CashRegister (+X), NpcCounter (+Z), and rear patio (-Z).
-- • Uses greedy-merge-friendly voxel bands & template caching for lean part counts (< 450 parts)
--   and sub-millisecond :Clone() + :PivotTo() spawning across all 8 plots.
--
-- Tier Remodel Status:
--   • Lv.1 ("Harbor Fish Stall"): Full bespoke MagicaVoxel blueprint matching Lv.1 reference art.
--   • Lv.2 ("Captain's Wharf Stall"): Full bespoke MagicaVoxel blueprint matching Lv.2 reference art.
--   • Lv.3 ("Commodore's Pier Market"): Full bespoke MagicaVoxel blueprint matching Lv.3 reference art.
--   • Lv.4 ("Admiral's Watchtower Market"): Full bespoke MagicaVoxel blueprint matching Lv.4 reference art. (4/4 Complete!)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)

local MarketStallBuilder = {}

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
	p.CastShadow = if props.castShadow ~= nil then props.castShadow else (p.Transparency < 0.5)
	p.Parent = props.parent
	return p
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
		lightDayBrightness = 0.45,
		lightNightBrightness = 2.4,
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
		lightDayBrightness = 0.50,
		lightNightBrightness = 2.6,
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
	rightLight.Brightness = 0.50
	rightLight:SetAttribute("DayBrightness", 0.50)
	rightLight:SetAttribute("NightBrightness", 2.6)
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
local function addNightLanternLight(parent: Instance, name: string, localPos: Vector3, lightColor: Color3, range: number, nightBright: number)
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
	pl.Brightness = 0.55
	pl:SetAttribute("DayBrightness", 0.55)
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
		lightRange = 30,
		lightDayBrightness = 0.55,
		lightNightBrightness = 2.8,
		tagAsRemodel = false,
	})

	-- Two additional Night-Tide warm PointLights (#2 center-front, #3 far-right) for brighter 3-zone glow!
	addNightLanternLight(model, "CenterLanternLightHost", Vector3.new(1.6, 3.6, 2.8), theme.lightColor, 28, 2.8)
	addNightLanternLight(model, "RightLanternLightHost", Vector3.new(9.6, 4.2, 2.4), theme.lightColor, 30, 2.8)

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
		lightRange = 30,
		lightDayBrightness = 0.55,
		lightNightBrightness = 3.0,
		tagAsRemodel = false,
	})

	-- Three additional Night-Tide warm PointLights (#2 Watchtower, #3 Center-Front, #4 Right Eave) = 4 total!
	addNightLanternLight(model, "WatchtowerLightHost", Vector3.new(-5.6, 8.7, -1.65), theme.lightColor, 30, 3.0)
	addNightLanternLight(model, "CenterLanternLightHost", Vector3.new(2.8, 3.6, 2.8), theme.lightColor, 28, 3.0)
	addNightLanternLight(model, "RightLanternLightHost", Vector3.new(9.6, 4.2, 2.4), theme.lightColor, 30, 3.0)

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

-- Per-tier builder registry: All 4/4 bespoke Market Stall tiers complete!
local TIER_BUILDERS: { [number]: () -> Model } = {
	[1] = function()
		return buildHarborFishStall(1)
	end,
	[2] = function()
		return buildCaptainsWharfStall()
	end,
	[3] = function()
		return buildCommodoresPierStall()
	end,
	[4] = function()
		return buildAdmiralsWatchtowerStall()
	end,
}

function MarketStallBuilder.build(counterCFrame: CFrame, customerLevel: number): Model
	local safeLvl = math.clamp(math.floor(customerLevel or 1), 1, 4)
	local template = templateCache[safeLvl]
	if not template then
		local builder = TIER_BUILDERS[safeLvl] or TIER_BUILDERS[1]
		template = builder()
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
