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

local function buildMyPlotDiorama(): Model
	local m = Instance.new("Model")
	m.Name = "Diorama_MyPlot"

	local slate = Color3.fromRGB(52, 62, 78)
	local sand = Color3.fromRGB(238, 210, 138)
	local water = Color3.fromRGB(48, 194, 224)
	local wood = Color3.fromRGB(168, 108, 54)
	local woodDark = Color3.fromRGB(116, 70, 34)
	local wallCream = Color3.fromRGB(242, 236, 218)
	local roofBlue = Color3.fromRGB(46, 118, 198)
	local awningOrange = Color3.fromRGB(242, 148, 48)
	local gold = Color3.fromRGB(248, 198, 62)

	-- Plinth base + sand & water split
	part(m, "Plinth", Vector3.new(6.2, 0.55, 6.2), CFrame.new(0, -1.45, 0), slate)
	part(m, "SandBed", Vector3.new(5.8, 0.45, 3.2), CFrame.new(0, -0.98, 1.3), sand)
	part(m, "WaterBed", Vector3.new(5.8, 0.36, 2.7), CFrame.new(0, -1.04, -1.55), water, Enum.Material.SmoothPlastic, 0.16)

	-- Pier deck + posts + Auto-Rod
	part(m, "PierDeck", Vector3.new(2.2, 0.24, 2.5), CFrame.new(0.4, -0.70, -1.1), wood)
	part(m, "PierPostL", Vector3.new(0.24, 0.86, 0.24), CFrame.new(-0.55, -0.60, -2.2), woodDark)
	part(m, "PierPostR", Vector3.new(0.24, 0.86, 0.24), CFrame.new(1.35, -0.60, -2.2), woodDark)
	part(m, "AutoRodShaft", Vector3.new(0.14, 1.85, 0.14), CFrame.new(0.7, 0.12, -2.2) * CFrame.Angles(math.rad(-32), 0, 0), Color3.fromRGB(78, 224, 248))

	-- Market Stall (left) w/ striped orange-cream awning
	part(m, "StallBase", Vector3.new(1.75, 0.92, 1.35), CFrame.new(-1.65, -0.32, 1.1), wood)
	for i = -1, 1 do
		part(m, "Awning_" .. tostring(i), Vector3.new(0.58, 0.18, 1.55), CFrame.new(-1.65 + i * 0.58, 0.56, 1.06) * CFrame.Angles(math.rad(14), 0, 0), if i % 2 == 0 then awningOrange else wallCream)
	end
	part(m, "PostL", Vector3.new(0.14, 0.92, 0.14), CFrame.new(-2.38, 0.16, 0.54), woodDark)
	part(m, "PostR", Vector3.new(0.14, 0.92, 0.14), CFrame.new(-0.92, 0.16, 0.54), woodDark)

	-- Plot Cottage (center-back)
	part(m, "HouseWalls", Vector3.new(2.1, 1.35, 1.65), CFrame.new(0.45, -0.08, 1.45), wallCream)
	part(m, "HouseRoofL", Vector3.new(2.35, 0.68, 1.05), CFrame.new(0.45, 0.86, 1.05) * CFrame.Angles(math.rad(24), 0, 0), roofBlue)
	part(m, "HouseRoofR", Vector3.new(2.35, 0.68, 1.05), CFrame.new(0.45, 0.86, 1.85) * CFrame.Angles(math.rad(-24), 0, 0), roofBlue)
	part(m, "HouseWindow", Vector3.new(0.54, 0.54, 0.14), CFrame.new(0.45, 0.02, 0.60), gold, Enum.Material.Neon)

	-- Mini Aquarium (right)
	part(m, "AqBase", Vector3.new(1.25, 0.36, 1.75), CFrame.new(2.1, -0.58, -0.15), woodDark)
	part(m, "AqWater", Vector3.new(1.08, 0.92, 1.56), CFrame.new(2.1, 0.06, -0.15), Color3.fromRGB(74, 232, 255), Enum.Material.Neon, 0.36)
	part(m, "AqRim", Vector3.new(1.25, 0.18, 1.75), CFrame.new(2.1, 0.58, -0.15), gold, Enum.Material.Metal)

	return m
end

local function buildHarborPlazaDiorama(): Model
	local m = Instance.new("Model")
	m.Name = "Diorama_HarborPlaza"

	local slate = Color3.fromRGB(52, 62, 78)
	local cobbleA = Color3.fromRGB(168, 178, 194)
	local cobbleB = Color3.fromRGB(134, 146, 166)
	local gold = Color3.fromRGB(248, 198, 62)
	local wood = Color3.fromRGB(168, 108, 54)
	local shopBlue = Color3.fromRGB(48, 142, 224)
	local cream = Color3.fromRGB(246, 242, 226)

	part(m, "Plinth", Vector3.new(6.2, 0.55, 6.2), CFrame.new(0, -1.45, 0), slate)
	part(m, "PlazaFloor", Vector3.new(5.8, 0.42, 5.8), CFrame.new(0, -0.98, 0), cobbleA)
	part(m, "CenterCircle", Vector3.new(2.8, 0.14, 2.8), CFrame.new(0, -0.72, 0), cobbleB)

	-- Golden Anchor Monument in center
	part(m, "Pedestal", Vector3.new(1.35, 0.64, 1.35), CFrame.new(0, -0.34, 0), slate)
	part(m, "AnchorShaft", Vector3.new(0.28, 1.75, 0.28), CFrame.new(0, 0.85, 0), gold, Enum.Material.Metal)
	part(m, "AnchorCross", Vector3.new(1.15, 0.24, 0.24), CFrame.new(0, 1.25, 0), gold, Enum.Material.Metal)
	part(m, "AnchorFluke", Vector3.new(1.45, 0.34, 0.28), CFrame.new(0, 0.18, 0), gold, Enum.Material.Metal)

	-- Harbor Shop Stall (back-left)
	part(m, "ShopBody", Vector3.new(2.0, 1.25, 1.4), CFrame.new(-1.5, -0.14, 1.7), wood)
	for i = -1, 1 do
		part(m, "ShopAwning_" .. tostring(i), Vector3.new(0.68, 0.22, 1.65), CFrame.new(-1.5 + i * 0.68, 0.68, 1.65) * CFrame.Angles(math.rad(14), 0, 0), if i % 2 == 0 then shopBlue else cream)
	end

	-- Leaderboard Pavilion (back-right)
	part(m, "BoardBase", Vector3.new(1.85, 1.35, 0.36), CFrame.new(1.6, -0.06, 1.7), slate)
	part(m, "BoardScreen", Vector3.new(1.55, 0.96, 0.14), CFrame.new(1.6, 0.02, 1.50), Color3.fromRGB(68, 212, 248), Enum.Material.Neon)

	return m
end

local BUILDERS: { [string]: () -> Model } = {
	MyPlot = buildMyPlotDiorama,
	HarborPlaza = buildHarborPlazaDiorama,
}

function StationDiorama.build(stationId: string): (Model, Vector3, number)
	local cached = cache[stationId]
	if cached then
		return cached.model:Clone(), cached.viewDir, cached.zoomMult
	end
	local fn = BUILDERS[stationId] or buildMyPlotDiorama
	local model = fn()
	local viewDir = Vector3.new(0.64, 0.52, -0.56).Unit
	local zoomMult = 1.18
	cache[stationId] = {
		model = model,
		viewDir = viewDir,
		zoomMult = zoomMult,
	}
	return model:Clone(), viewDir, zoomMult
end

return StationDiorama
