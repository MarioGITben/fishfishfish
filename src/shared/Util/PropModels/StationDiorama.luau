--!strict

-- Reusable Modular Prop: StationDiorama (Isometric 3D MagicaVoxel Harbor Station Dioramas)
-- Template-cached once per stationId for instant ViewportFrame rendering in Station Travel.

local PropKit = require(script.Parent.PropKit)

local makePart = PropKit.makePart

local StationDiorama = {}

type CachedDiorama = {
	model: Model,
	viewDir: Vector3,
	zoomMult: number,
}

local cache: { [string]: CachedDiorama } = {}

local function part(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, transparency: number?)
	return makePart({
		name = name,
		size = size,
		cf = cf,
		color = color,
		mat = mat,
		transparency = transparency,
		castShadow = false,
		parent = m,
	})
end

local function buildMiniPalm(m: Model, prefix: string, basePos: Vector3, leanDeg: number)
	local trunkCol = Color3.fromRGB(142, 92, 48)
	local leafA = Color3.fromRGB(64, 178, 86)
	local leafB = Color3.fromRGB(84, 206, 98)
	local lean = CFrame.Angles(0, 0, math.rad(leanDeg))
	local topPos = basePos + (lean * Vector3.new(0, 1.15, 0))
	part(m, prefix .. "_Trunk", Vector3.new(0.22, 1.18, 0.22), CFrame.new(basePos + Vector3.new(0, 0.56, 0)) * lean, trunkCol)
	for i = 0, 3 do
		local yaw = math.rad(i * 90 + 22)
		part(m, prefix .. "_Frond_" .. tostring(i), Vector3.new(0.82, 0.14, 0.34), CFrame.new(topPos) * CFrame.Angles(0, yaw, math.rad(-14)) * CFrame.new(0.34, 0, 0), if i % 2 == 0 then leafA else leafB)
	end
	part(m, prefix .. "_Crown", Vector3.new(0.36, 0.22, 0.36), CFrame.new(topPos + Vector3.new(0, 0.08, 0)), leafB)
end

local function buildMyPlotDiorama(): Model
	local m = Instance.new("Model")
	m.Name = "Diorama_MyPlot"

	local slate = Color3.fromRGB(46, 56, 72)
	local slateTrim = Color3.fromRGB(72, 86, 108)
	local sand = Color3.fromRGB(238, 212, 144)
	local sandLight = Color3.fromRGB(248, 226, 168)
	local waterDeep = Color3.fromRGB(36, 152, 206)
	local waterShallow = Color3.fromRGB(72, 214, 238)
	local foam = Color3.fromRGB(232, 250, 255)
	local wood = Color3.fromRGB(168, 108, 54)
	local woodLight = Color3.fromRGB(194, 134, 74)
	local woodDark = Color3.fromRGB(108, 66, 32)
	local wallCream = Color3.fromRGB(244, 238, 222)
	local roofBlue = Color3.fromRGB(46, 122, 206)
	local roofBlueDark = Color3.fromRGB(34, 96, 168)
	local awningOrange = Color3.fromRGB(244, 148, 46)
	local gold = Color3.fromRGB(250, 202, 68)
	local amberGlow = Color3.fromRGB(255, 216, 114)

	-- Beveled tabletop plinth + terraced shoreline & layered water
	part(m, "PlinthBase", Vector3.new(6.6, 0.44, 6.6), CFrame.new(0, -1.56, 0), slate)
	part(m, "PlinthBevel", Vector3.new(6.25, 0.22, 6.25), CFrame.new(0, -1.23, 0), slateTrim)
	part(m, "SandTerrace", Vector3.new(5.95, 0.44, 3.35), CFrame.new(0, -0.90, 1.32), sand)
	part(m, "SandStep", Vector3.new(5.55, 0.14, 2.85), CFrame.new(0, -0.61, 1.48), sandLight)

	part(m, "WaterDeep", Vector3.new(5.95, 0.30, 2.75), CFrame.new(0, -0.97, -1.62), waterDeep)
	part(m, "WaterSurface", Vector3.new(5.90, 0.16, 2.70), CFrame.new(0, -0.74, -1.62), waterShallow, Enum.Material.SmoothPlastic, 0.22)
	part(m, "ShoreFoamA", Vector3.new(5.85, 0.08, 0.22), CFrame.new(0, -0.64, -0.34), foam)
	part(m, "ShoreFoamB", Vector3.new(1.10, 0.06, 0.16), CFrame.new(-1.8, -0.64, -1.55), foam)
	part(m, "MiniSwimFish", Vector3.new(0.46, 0.16, 0.18), CFrame.new(-1.45, -0.78, -1.95) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(255, 168, 56))

	-- Layered Oak Dock Pier + Mooring Bollards + Brass Dock Lantern + Planted Auto-Rod
	for p = 0, 5 do
		local zPos = -0.35 - p * 0.40
		local col = if p % 2 == 0 then wood else woodLight
		part(m, "PierPlank_" .. tostring(p), Vector3.new(2.26, 0.16, 0.34), CFrame.new(0.35, -0.56, zPos), col)
	end
	part(m, "PierBeamL", Vector3.new(0.18, 0.14, 2.38), CFrame.new(-0.62, -0.70, -1.35), woodDark)
	part(m, "PierBeamR", Vector3.new(0.18, 0.14, 2.38), CFrame.new(1.32, -0.70, -1.35), woodDark)
	for idx, pPos in ipairs({
		Vector3.new(-0.64, -0.52, -2.38),
		Vector3.new(1.34, -0.52, -2.38),
		Vector3.new(-0.64, -0.52, -0.36),
		Vector3.new(1.34, -0.52, -0.36),
	}) do
		part(m, "PierPost_" .. tostring(idx), Vector3.new(0.24, 0.88, 0.24), CFrame.new(pPos), woodDark)
		part(m, "BollardCap_" .. tostring(idx), Vector3.new(0.28, 0.08, 0.28), CFrame.new(pPos + Vector3.new(0, 0.48, 0)), gold, Enum.Material.Metal)
	end
	-- Brass Dock Lantern on front-left bollard
	part(m, "LanternPost", Vector3.new(0.10, 0.56, 0.10), CFrame.new(-0.64, 0.24, -2.38), woodDark)
	part(m, "LanternGlow", Vector3.new(0.24, 0.24, 0.24), CFrame.new(-0.64, 0.60, -2.38), amberGlow, Enum.Material.Neon)
	-- Planted Auto-Rod with cyan tip
	part(m, "AutoRodBase", Vector3.new(0.34, 0.24, 0.34), CFrame.new(0.68, -0.36, -2.18), slateTrim, Enum.Material.Metal)
	part(m, "AutoRodShaft", Vector3.new(0.12, 1.92, 0.12), CFrame.new(0.68, 0.32, -2.48) * CFrame.Angles(math.rad(-32), 0, 0), Color3.fromRGB(78, 224, 248))

	-- Mini Market Stall (left) with ice tray, fish & striped orange-cream awning
	part(m, "StallCounter", Vector3.new(1.85, 0.72, 1.24), CFrame.new(-1.72, -0.18, 1.05), wood)
	part(m, "StallIceTray", Vector3.new(1.24, 0.12, 0.56), CFrame.new(-1.72, 0.24, 0.92), Color3.fromRGB(196, 238, 255))
	part(m, "StallFish", Vector3.new(0.42, 0.14, 0.18), CFrame.new(-1.75, 0.36, 0.92), Color3.fromRGB(255, 142, 68))
	part(m, "StallPostL", Vector3.new(0.14, 0.96, 0.14), CFrame.new(-2.52, 0.24, 0.52), woodDark)
	part(m, "StallPostR", Vector3.new(0.14, 0.96, 0.14), CFrame.new(-0.92, 0.24, 0.52), woodDark)
	for i = -1, 1 do
		part(m, "Awning_" .. tostring(i), Vector3.new(0.64, 0.18, 1.52), CFrame.new(-1.72 + i * 0.64, 0.78, 1.02) * CFrame.Angles(math.rad(14), 0, 0), if i % 2 == 0 then awningOrange else wallCream)
	end

	-- Mini Harbor Cottage (center-back) with timber framing, shingle roof, glowing window & chimney
	part(m, "HouseWalls", Vector3.new(2.14, 1.38, 1.66), CFrame.new(0.42, 0.14, 1.62), wallCream)
	part(m, "HouseTrimBase", Vector3.new(2.24, 0.18, 1.76), CFrame.new(0.42, -0.46, 1.62), woodDark)
	part(m, "HouseDoor", Vector3.new(0.48, 0.76, 0.10), CFrame.new(0.08, -0.14, 0.74), wood)
	part(m, "HouseWindow", Vector3.new(0.56, 0.52, 0.10), CFrame.new(0.84, 0.16, 0.74), amberGlow, Enum.Material.Neon)
	part(m, "HouseRoofL", Vector3.new(2.42, 0.24, 1.18), CFrame.new(0.42, 1.04, 1.16) * CFrame.Angles(math.rad(28), 0, 0), roofBlue)
	part(m, "HouseRoofR", Vector3.new(2.42, 0.24, 1.18), CFrame.new(0.42, 1.04, 2.08) * CFrame.Angles(math.rad(-28), 0, 0), roofBlueDark)
	part(m, "HouseRidge", Vector3.new(2.46, 0.18, 0.26), CFrame.new(0.42, 1.32, 1.62), gold, Enum.Material.Metal)
	part(m, "HouseChimney", Vector3.new(0.36, 0.62, 0.36), CFrame.new(1.06, 1.36, 1.98), Color3.fromRGB(168, 78, 66))

	-- Mini Aquarium Tank (right) with glowing cyan interior + brass rim
	part(m, "AqBase", Vector3.new(1.32, 0.32, 1.78), CFrame.new(2.14, -0.38, -0.02), woodDark)
	part(m, "AqWater", Vector3.new(1.14, 0.92, 1.58), CFrame.new(2.14, 0.24, -0.02), Color3.fromRGB(72, 230, 255), Enum.Material.Neon, 0.34)
	part(m, "AqRim", Vector3.new(1.32, 0.16, 1.78), CFrame.new(2.14, 0.78, -0.02), gold, Enum.Material.Metal)

	-- Mini Palm & Cargo Crate accent
	buildMiniPalm(m, "PlotPalm", Vector3.new(-2.36, -0.54, 2.24), 10)
	part(m, "PlotCrate", Vector3.new(0.46, 0.42, 0.46), CFrame.new(2.12, -0.34, 1.72), woodLight)

	PropKit.sanitizeForPreview(m)
	return m
end

local function buildHarborPlazaDiorama(): Model
	local m = Instance.new("Model")
	m.Name = "Diorama_HarborPlaza"

	local slate = Color3.fromRGB(46, 56, 72)
	local slateTrim = Color3.fromRGB(72, 86, 108)
	local cobbleA = Color3.fromRGB(172, 182, 198)
	local cobbleB = Color3.fromRGB(136, 148, 168)
	local sand = Color3.fromRGB(238, 212, 144)
	local waterShallow = Color3.fromRGB(64, 206, 232)
	local gold = Color3.fromRGB(250, 202, 68)
	local wood = Color3.fromRGB(168, 108, 54)
	local woodDark = Color3.fromRGB(108, 66, 32)
	local shopBlue = Color3.fromRGB(44, 138, 222)
	local shopRed = Color3.fromRGB(218, 72, 68)
	local cream = Color3.fromRGB(246, 242, 226)
	local amberGlow = Color3.fromRGB(255, 220, 118)

	-- Stepped cobblestone plaza plinth + shallow harbor edge
	part(m, "PlinthBase", Vector3.new(6.6, 0.44, 6.6), CFrame.new(0, -1.56, 0), slate)
	part(m, "PlinthBevel", Vector3.new(6.25, 0.22, 6.25), CFrame.new(0, -1.23, 0), slateTrim)
	part(m, "PlazaFloor", Vector3.new(5.90, 0.40, 5.20), CFrame.new(0, -0.92, 0.35), cobbleA)
	part(m, "HarborTrim", Vector3.new(5.90, 0.30, 0.90), CFrame.new(0, -0.96, -2.45), waterShallow, Enum.Material.SmoothPlastic, 0.20)
	part(m, "QuayEdge", Vector3.new(5.94, 0.18, 0.26), CFrame.new(0, -0.70, -2.14), sand)
	part(m, "CenterCircle", Vector3.new(2.55, 0.12, 2.55), CFrame.new(0, -0.66, -0.25), cobbleB)

	-- Central Plaza Fountain & Golden Anchor Monument
	part(m, "FountainRim", Vector3.new(1.88, 0.28, 1.88), CFrame.new(0, -0.46, -0.25), slateTrim)
	part(m, "FountainWater", Vector3.new(1.52, 0.20, 1.52), CFrame.new(0, -0.34, -0.25), Color3.fromRGB(82, 224, 250), Enum.Material.SmoothPlastic, 0.24)
	part(m, "AnchorPedestal", Vector3.new(0.76, 0.56, 0.76), CFrame.new(0, -0.14, -0.25), slate)
	part(m, "AnchorShaft", Vector3.new(0.22, 1.48, 0.22), CFrame.new(0, 0.84, -0.25), gold, Enum.Material.Metal)
	part(m, "AnchorCross", Vector3.new(0.96, 0.18, 0.18), CFrame.new(0, 1.18, -0.25), gold, Enum.Material.Metal)
	part(m, "AnchorFluke", Vector3.new(1.18, 0.24, 0.22), CFrame.new(0, 0.24, -0.25), gold, Enum.Material.Metal)

	-- Flagship Harbor Shop Pavilion (back-left) with pitched roof, striped red-cream awning & warm windows
	part(m, "ShopBody", Vector3.new(2.26, 1.30, 1.52), CFrame.new(-1.58, -0.06, 1.78), cream)
	part(m, "ShopBaseTrim", Vector3.new(2.36, 0.20, 1.62), CFrame.new(-1.58, -0.62, 1.78), woodDark)
	part(m, "ShopWindowL", Vector3.new(0.56, 0.52, 0.10), CFrame.new(-2.06, -0.02, 0.98), amberGlow, Enum.Material.Neon)
	part(m, "ShopWindowR", Vector3.new(0.56, 0.52, 0.10), CFrame.new(-1.10, -0.02, 0.98), amberGlow, Enum.Material.Neon)
	part(m, "ShopRoofL", Vector3.new(2.48, 0.24, 1.06), CFrame.new(-1.58, 0.82, 1.38) * CFrame.Angles(math.rad(26), 0, 0), shopBlue)
	part(m, "ShopRoofR", Vector3.new(2.48, 0.24, 1.06), CFrame.new(-1.58, 0.82, 2.18) * CFrame.Angles(math.rad(-26), 0, 0), Color3.fromRGB(32, 102, 174))
	part(m, "ShopRidge", Vector3.new(2.52, 0.16, 0.22), CFrame.new(-1.58, 1.08, 1.78), gold, Enum.Material.Metal)
	for i = -1, 1 do
		part(m, "ShopAwning_" .. tostring(i), Vector3.new(0.76, 0.16, 0.68), CFrame.new(-1.58 + i * 0.76, 0.38, 0.78) * CFrame.Angles(math.rad(18), 0, 0), if i % 2 == 0 then shopRed else cream)
	end

	-- Leaderboard & Quest Pavilion (back-right) with glowing sky screen + brass frame
	part(m, "BoardBase", Vector3.new(2.04, 1.46, 0.36), CFrame.new(1.66, 0.02, 1.82), woodDark)
	part(m, "BoardFrame", Vector3.new(1.88, 1.18, 0.14), CFrame.new(1.66, 0.12, 1.62), gold, Enum.Material.Metal)
	part(m, "BoardScreen", Vector3.new(1.64, 0.96, 0.10), CFrame.new(1.66, 0.12, 1.54), Color3.fromRGB(68, 212, 248), Enum.Material.Neon)

	-- Twin Warm Brass Street Lanterns + Cargo Crate Cluster + Two MagicaVoxel Palms
	for idx, lPos in ipairs({ Vector3.new(-2.36, -0.22, -1.68), Vector3.new(2.36, -0.22, -1.68) }) do
		part(m, "StreetLampPost_" .. tostring(idx), Vector3.new(0.14, 1.02, 0.14), CFrame.new(lPos), slate)
		part(m, "StreetLampGlow_" .. tostring(idx), Vector3.new(0.28, 0.28, 0.28), CFrame.new(lPos + Vector3.new(0, 0.58, 0)), amberGlow, Enum.Material.Neon)
	end
	part(m, "PlazaCrateA", Vector3.new(0.48, 0.44, 0.48), CFrame.new(2.14, -0.48, -0.18), wood)
	part(m, "PlazaCrateB", Vector3.new(0.36, 0.36, 0.36), CFrame.new(2.44, -0.52, 0.32), Color3.fromRGB(194, 134, 74))
	buildMiniPalm(m, "PlazaPalmL", Vector3.new(-2.46, -0.68, 0.08), 8)
	buildMiniPalm(m, "PlazaPalmR", Vector3.new(2.48, -0.68, 0.94), -9)

	PropKit.sanitizeForPreview(m)
	return m
end

local function buildCapoPeloroDiorama(): Model
	local m = Instance.new("Model")
	m.Name = "Diorama_CapoPeloroDock"

	local water = Color3.fromRGB(38, 168, 214)
	local wood = Color3.fromRGB(168, 108, 54)
	local woodDark = Color3.fromRGB(108, 66, 32)
	local cream = Color3.fromRGB(246, 242, 226)
	local gold = Color3.fromRGB(250, 202, 68)
	local beacon = Color3.fromRGB(255, 226, 128)

	part(m, "BaseWater", Vector3.new(6.4, 0.45, 6.4), CFrame.new(0, -1.5, 0), water, Enum.Material.SmoothPlastic, 0.16)
	part(m, "CobbleQuay", Vector3.new(5.4, 0.72, 2.2), CFrame.new(0, -0.92, 1.8), Color3.fromRGB(164, 174, 188))
	part(m, "PierDeck", Vector3.new(2.2, 0.24, 3.6), CFrame.new(0, -0.78, -0.9), wood)
	part(m, "PierTrimL", Vector3.new(0.24, 0.80, 0.24), CFrame.new(-0.96, -0.58, -2.5), woodDark)
	part(m, "PierTrimR", Vector3.new(0.24, 0.80, 0.24), CFrame.new(0.96, -0.58, -2.5), woodDark)
	-- Torre Faro mini lighthouse
	part(m, "TowerBase", Vector3.new(1.5, 0.9, 1.5), CFrame.new(1.55, -0.1, 1.75), Color3.fromRGB(128, 138, 152))
	part(m, "TowerShaft", Vector3.new(1.05, 1.8, 1.05), CFrame.new(1.55, 1.25, 1.75), cream)
	part(m, "TowerBeacon", Vector3.new(0.75, 0.55, 0.75), CFrame.new(1.55, 2.42, 1.75), beacon, Enum.Material.Neon)
	part(m, "TowerCap", Vector3.new(1.15, 0.24, 1.15), CFrame.new(1.55, 2.82, 1.75), gold, Enum.Material.Metal)
	-- Harbor House
	part(m, "TownHouse", Vector3.new(2.0, 1.2, 1.4), CFrame.new(-1.35, 0.04, 1.75), cream)
	part(m, "TownRoof", Vector3.new(2.15, 0.30, 1.55), CFrame.new(-1.35, 0.78, 1.75), Color3.fromRGB(196, 86, 62))

	PropKit.sanitizeForPreview(m)
	return m
end

local function buildAeolianPierDiorama(): Model
	local m = Instance.new("Model")
	m.Name = "Diorama_AeolianPier"

	local water = Color3.fromRGB(36, 154, 198)
	local basalt = Color3.fromRGB(48, 44, 52)
	local lava = Color3.fromRGB(255, 114, 34)
	local wood = Color3.fromRGB(158, 98, 48)
	local sand = Color3.fromRGB(234, 204, 136)

	part(m, "BaseWater", Vector3.new(6.4, 0.45, 6.4), CFrame.new(0, -1.5, 0), water, Enum.Material.SmoothPlastic, 0.16)
	part(m, "SandBank", Vector3.new(4.6, 0.52, 2.6), CFrame.new(0.6, -1.0, 1.4), sand)
	part(m, "AeolianPier", Vector3.new(3.4, 0.24, 1.8), CFrame.new(-1.3, -0.78, 0.4), wood)
	-- Mini Stromboli Volcano
	part(m, "VolcanoBase", Vector3.new(2.8, 1.1, 2.8), CFrame.new(1.1, -0.22, 1.2), basalt)
	part(m, "VolcanoMid", Vector3.new(2.0, 1.0, 2.0), CFrame.new(1.1, 0.82, 1.2), basalt)
	part(m, "VolcanoPeak", Vector3.new(1.2, 0.7, 1.2), CFrame.new(1.1, 1.66, 1.2), Color3.fromRGB(62, 54, 62))
	part(m, "CraterGlow", Vector3.new(0.75, 0.18, 0.75), CFrame.new(1.1, 2.06, 1.2), lava, Enum.Material.Neon)
	buildMiniPalm(m, "AeolianPalm", Vector3.new(-1.0, -0.74, 2.0), 12)

	PropKit.sanitizeForPreview(m)
	return m
end

local function buildCalabriaPierDiorama(): Model
	local m = Instance.new("Model")
	m.Name = "Diorama_CalabriaPier"

	local water = Color3.fromRGB(42, 174, 222)
	local cliff = Color3.fromRGB(122, 112, 98)
	local grass = Color3.fromRGB(96, 168, 86)
	local wood = Color3.fromRGB(162, 104, 52)
	local sand = Color3.fromRGB(236, 214, 158)

	part(m, "BaseWater", Vector3.new(6.4, 0.45, 6.4), CFrame.new(0, -1.5, 0), water, Enum.Material.SmoothPlastic, 0.16)
	part(m, "SandShore", Vector3.new(3.2, 0.48, 4.4), CFrame.new(1.2, -1.04, 0.4), sand)
	part(m, "CalabriaPier", Vector3.new(3.4, 0.24, 1.8), CFrame.new(-1.2, -0.78, 0), wood)
	part(m, "CliffTier1", Vector3.new(2.4, 1.4, 3.6), CFrame.new(1.6, -0.1, 0.6), cliff)
	part(m, "CliffTier2", Vector3.new(1.8, 1.3, 2.6), CFrame.new(1.85, 1.25, 0.8), cliff)
	part(m, "CliffGrass", Vector3.new(1.84, 0.22, 2.64), CFrame.new(1.85, 1.98, 0.8), grass)

	PropKit.sanitizeForPreview(m)
	return m
end

local BUILDERS: { [string]: () -> Model } = {
	MyPlot = buildMyPlotDiorama,
	HarborPlaza = buildHarborPlazaDiorama,
	CapoPeloroDock = buildCapoPeloroDiorama,
	AeolianPier = buildAeolianPierDiorama,
	CalabriaPier = buildCalabriaPierDiorama,
}

function StationDiorama.build(stationId: string): (Model, Vector3, number)
	local cached = cache[stationId]
	if cached then
		return cached.model:Clone(), cached.viewDir, cached.zoomMult
	end
	local fn = BUILDERS[stationId] or buildMyPlotDiorama
	local model = fn()
	local viewDir = Vector3.new(0.66, 0.54, -0.58).Unit
	local zoomMult = 1.18
	cache[stationId] = {
		model = model,
		viewDir = viewDir,
		zoomMult = zoomMult,
	}
	return model:Clone(), viewDir, zoomMult
end

return StationDiorama
