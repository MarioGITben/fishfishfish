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
--   • Lv.1 ("Harbor Fish Stall"): Full bespoke MagicaVoxel blueprint matching reference art.
--   • Lv.2–4: Temporary themed palette variants on the new architecture until each tier's bespoke
--     reference blueprint is added to `TIER_BUILDERS[2..4]`.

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
	-- Temporary clean themed variants for Lv.2–4 until each tier's bespoke reference remodel is added
	[2] = {
		awningA = Color3.fromRGB(34, 174, 198),
		awningAShade = Color3.fromRGB(24, 132, 156),
		awningB = Color3.fromRGB(244, 246, 248),
		awningBShade = Color3.fromRGB(214, 222, 232),
		woodWarm = Color3.fromRGB(192, 146, 98),
		woodMid = Color3.fromRGB(154, 112, 72),
		woodDark = Color3.fromRGB(98, 72, 48),
		woodSeam = Color3.fromRGB(72, 52, 36),
		woodLight = Color3.fromRGB(224, 182, 132),
		crateAccent = Color3.fromRGB(48, 198, 222),
		crateAccentDark = Color3.fromRGB(30, 146, 172),
		fishMain = Color3.fromRGB(32, 168, 204),
		fishLight = Color3.fromRGB(92, 222, 242),
		fishBelly = Color3.fromRGB(234, 248, 255),
		lanternColor = Color3.fromRGB(132, 242, 255),
		lightColor = Color3.fromRGB(122, 228, 255),
		chalkTitle = "ICE MARKET",
		chalkSub = "CHILLED FRESH",
		chalkAccent = Color3.fromRGB(118, 238, 255),
	},
	[3] = {
		awningA = Color3.fromRGB(24, 144, 142),
		awningAShade = Color3.fromRGB(18, 106, 106),
		awningB = Color3.fromRGB(238, 194, 68),
		awningBShade = Color3.fromRGB(198, 154, 46),
		woodWarm = Color3.fromRGB(128, 74, 44),
		woodMid = Color3.fromRGB(96, 52, 30),
		woodDark = Color3.fromRGB(68, 36, 22),
		woodSeam = Color3.fromRGB(48, 24, 14),
		woodLight = Color3.fromRGB(168, 104, 62),
		crateAccent = Color3.fromRGB(28, 138, 136),
		crateAccentDark = Color3.fromRGB(18, 96, 96),
		fishMain = Color3.fromRGB(28, 148, 148),
		fishLight = Color3.fromRGB(76, 206, 198),
		fishBelly = Color3.fromRGB(246, 232, 186),
		lanternColor = Color3.fromRGB(255, 220, 114),
		lightColor = Color3.fromRGB(255, 206, 98),
		chalkTitle = "HARBOR BISTRO",
		chalkSub = "CHEF SPECIAL",
		chalkAccent = Color3.fromRGB(255, 214, 96),
	},
	[4] = {
		awningA = Color3.fromRGB(28, 56, 128),
		awningAShade = Color3.fromRGB(20, 38, 92),
		awningB = Color3.fromRGB(244, 196, 52),
		awningBShade = Color3.fromRGB(204, 156, 36),
		woodWarm = Color3.fromRGB(232, 236, 244),
		woodMid = Color3.fromRGB(196, 204, 218),
		woodDark = Color3.fromRGB(36, 58, 118),
		woodSeam = Color3.fromRGB(24, 38, 82),
		woodLight = Color3.fromRGB(248, 206, 72),
		crateAccent = Color3.fromRGB(32, 62, 138),
		crateAccentDark = Color3.fromRGB(20, 40, 96),
		fishMain = Color3.fromRGB(248, 198, 46),
		fishLight = Color3.fromRGB(255, 228, 108),
		fishBelly = Color3.fromRGB(255, 248, 208),
		lanternColor = Color3.fromRGB(255, 228, 124),
		lightColor = Color3.fromRGB(255, 216, 108),
		chalkTitle = "ADMIRAL CATCH",
		chalkSub = "ROYAL EMPORIUM",
		chalkAccent = Color3.fromRGB(255, 218, 78),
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

-- Helper: builds the freestanding angled A-Frame Wooden Chalkboard Menu on the right-front deck
local function buildChalkboardMenu(parent: Model, theme: TierTheme)
	local boardCF = CFrame.new(5.65, -0.75, 2.95) * CFrame.Angles(0, math.rad(-18), 0)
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

-- Per-tier builder registry: drop in bespoke buildLevel2 / buildLevel3 / buildLevel4 as references arrive!
local TIER_BUILDERS: { [number]: () -> Model } = {
	[1] = function()
		return buildHarborFishStall(1)
	end,
	[2] = function()
		return buildHarborFishStall(2)
	end,
	[3] = function()
		return buildHarborFishStall(3)
	end,
	[4] = function()
		return buildHarborFishStall(4)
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
