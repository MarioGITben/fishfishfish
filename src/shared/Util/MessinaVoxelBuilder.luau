--!strict

-- True MagicaVoxel Matte Voxel Builder for Messina Straits Port Town, Trading Co. HQ & Coastal Nature Obstacles.
-- Uses MagicaVoxelKit greedy cuboid brick merging (SmoothPlastic, 0 Studs, NightLantern windows/lamps, single colliderBox).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MagicaVoxelKit = require(Shared.Util.MagicaVoxelKit)

local MessinaVoxelBuilder = {}

local TOWN_ARCHETYPES = {
	{
		wall = Color3.fromRGB(108, 204, 180), -- Mint
		wallShade = Color3.fromRGB(86, 174, 152),
		roof = Color3.fromRGB(168, 86, 56), -- Terracotta
		roofRidge = Color3.fromRGB(196, 108, 72),
		awning = Color3.fromRGB(242, 176, 62),
	},
	{
		wall = Color3.fromRGB(116, 198, 218), -- Turquoise
		wallShade = Color3.fromRGB(92, 168, 190),
		roof = Color3.fromRGB(76, 94, 122), -- Slate Navy
		roofRidge = Color3.fromRGB(98, 118, 150),
		awning = Color3.fromRGB(238, 106, 86),
	},
	{
		wall = Color3.fromRGB(242, 210, 134), -- Sunny Ochre
		wallShade = Color3.fromRGB(214, 180, 106),
		roof = Color3.fromRGB(162, 82, 52),
		roofRidge = Color3.fromRGB(188, 104, 68),
		awning = Color3.fromRGB(78, 172, 194),
	},
	{
		wall = Color3.fromRGB(238, 228, 204), -- Warm Cream
		wallShade = Color3.fromRGB(212, 200, 174),
		roof = Color3.fromRGB(142, 82, 54),
		roofRidge = Color3.fromRGB(172, 104, 72),
		awning = Color3.fromRGB(242, 176, 62),
	},
}

local function makeTownPalette(archIdx: number): MagicaVoxelKit.VoxelPalette
	local a = TOWN_ARCHETYPES[((archIdx - 1) % #TOWN_ARCHETYPES) + 1]
	return {
		stone = { color = Color3.fromRGB(192, 176, 152) },
		stoneDark = { color = Color3.fromRGB(156, 140, 118) },
		timber = { color = Color3.fromRGB(118, 78, 46) },
		timberDark = { color = Color3.fromRGB(82, 54, 32) },
		wall = { color = a.wall },
		wallShade = { color = a.wallShade },
		roof = { color = a.roof },
		roofRidge = { color = a.roofRidge },
		awning = { color = a.awning },
		awningWhite = { color = Color3.fromRGB(248, 244, 234) },
		window = {
			color = Color3.fromRGB(255, 224, 146),
			material = Enum.Material.Neon,
			nightLantern = true,
			castShadow = false,
		},
		gold = { color = Color3.fromRGB(236, 192, 72) },
	}
end

function MessinaVoxelBuilder.buildTownhouse(originCF: CFrame, archIdx: number, twoStory: boolean, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(1.4)
	local h = if twoStory then 12 else 8

	-- Foundation stone plinth + timber corners
	g:fillBox(-5, 0, -4, 5, 1, 4, "stone")
	g:fillBox(-4, 2, -3, 4, h, 3, "wall")
	for _, cx in ipairs({ -4, 4 }) do
		for _, cz in ipairs({ -3, 3 }) do
			g:fillBox(cx, 2, cz, cx, h, cz, "timberDark")
		end
	end
	g:fillBox(-4, 5, -3, 4, 5, 3, "timber")
	if twoStory then
		g:fillBox(-4, 9, -3, 4, 9, 3, "timber")
	end

	-- Door + recessed glowing windows + shutters
	g:fillBox(-1, 2, 3, 1, 4, 3, "timberDark")
	g:fillBox(-3, 6, 3, -2, 7, 3, "window")
	g:fillBox(2, 6, 3, 3, 7, 3, "window")
	if twoStory then
		g:fillBox(-3, 10, 3, -2, 11, 3, "window")
		g:fillBox(2, 10, 3, 3, 11, 3, "window")
	end

	-- Striped voxel awning
	for ix = -3, 3 do
		local role = if (ix % 2 == 0) then "awning" else "awningWhite"
		g:set(ix, 5, 4, role)
		g:set(ix, 4, 5, role)
	end

	-- Stepped pitched MagicaVoxel gable roof + chimney
	g:fillPitchedRoof(-5, 5, -4, 4, h + 1, "Z", "roof", "timber", "roofRidge")
	g:fillBox(2, h + 2, -2, 3, h + 6, -1, "stoneDark")

	return MagicaVoxelKit.compile(g, makeTownPalette(archIdx), {
		name = "MV_MessinaTownhouse",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(13.5, (h + 2) * 1.4, 10.5), offset = Vector3.new(0, (h + 2) * 0.7, 0) },
	})
end

function MessinaVoxelBuilder.buildCompanyHQ(originCF: CFrame, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(1.6)
	local pal: MagicaVoxelKit.VoxelPalette = {
		stone = { color = Color3.fromRGB(204, 192, 168) },
		stoneDark = { color = Color3.fromRGB(168, 154, 132) },
		cream = { color = Color3.fromRGB(238, 228, 204) },
		timber = { color = Color3.fromRGB(112, 72, 42) },
		slate = { color = Color3.fromRGB(48, 86, 122) },
		slateRidge = { color = Color3.fromRGB(72, 118, 162) },
		gold = { color = Color3.fromRGB(242, 194, 68) },
		awningBlue = { color = Color3.fromRGB(44, 122, 184) },
		awningWhite = { color = Color3.fromRGB(248, 244, 232) },
		window = {
			color = Color3.fromRGB(255, 226, 148),
			material = Enum.Material.Neon,
			nightLantern = true,
			castShadow = false,
		},
	}

	-- 2-tier stepped terrace
	g:fillBox(-12, 0, -7, 12, 0, 8, "stoneDark")
	g:fillBox(-10, 1, -6, 10, 1, 6, "stone")
	-- Main 3-story cream hall + timber belt
	g:fillBox(-9, 2, -5, 9, 13, 4, "cream")
	g:fillBox(-9, 7, -5, 9, 7, 4, "timber")
	g:fillBox(-9, 13, -5, 9, 13, 4, "timber")
	-- Twin entrance columns & arched doorway
	g:fillBox(-4, 2, 5, -4, 6, 5, "stone")
	g:fillBox(4, 2, 5, 4, 6, 5, "stone")
	g:fillBox(-2, 2, 4, 2, 5, 4, "timber")
	-- Striped maritime awning
	for ix = -5, 5 do
		local role = if (ix % 2 == 0) then "awningBlue" else "awningWhite"
		g:set(ix, 7, 5, role)
		g:set(ix, 6, 6, role)
	end
	-- Multi-floor glowing windows
	for _, wy in ipairs({ 4, 9, 11 }) do
		for _, wx in ipairs({ -7, -6, -3, 3, 6, 7 }) do
			if not (wy == 4 and math.abs(wx) <= 4) then
				g:set(wx, wy, 4, "window")
			end
		end
	end
	-- Pitched slate roof + golden cupola bell tower
	g:fillPitchedRoof(-10, 10, -6, 5, 14, "Z", "slate", "timber", "slateRidge")
	g:fillBox(-2, 18, -2, 2, 21, 2, "cream")
	g:fillBox(-3, 22, -3, 3, 22, 3, "gold")
	g:fillBox(-1, 23, -1, 1, 24, 1, "gold")

	local m = MagicaVoxelKit.compile(g, pal, {
		name = "MV_MessinaTradingCompanyHQ",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(33, 24, 20), offset = Vector3.new(0, 12, 0) },
	})

	-- Crisp Company Signboard
	local sign = Instance.new("Part")
	sign.Name = "HQ_Sign"
	sign.Size = Vector3.new(18, 3.0, 0.8)
	sign.CFrame = originCF * CFrame.new(0, 13.4, 8.0)
	sign.Color = Color3.fromRGB(36, 48, 68)
	sign.Material = Enum.Material.SmoothPlastic
	sign.TopSurface = Enum.SurfaceType.Smooth
	sign.BottomSurface = Enum.SurfaceType.Smooth
	sign.Anchored = true
	sign.CanCollide = false
	sign.CanQuery = false
	sign.Parent = m
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.Parent = sign
	local sl = Instance.new("TextLabel")
	sl.Size = UDim2.fromScale(1, 1)
	sl.BackgroundTransparency = 1
	sl.Text = "⚓ MESSINA TRADING CO."
	sl.TextColor3 = Color3.fromRGB(255, 222, 112)
	sl.TextScaled = true
	sl.Font = Enum.Font.GothamBold
	sl.Parent = sg

	return m
end

function MessinaVoxelBuilder.buildFountain(originCF: CFrame, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(1.2)
	local pal: MagicaVoxelKit.VoxelPalette = {
		stone = { color = Color3.fromRGB(214, 206, 190) },
		marble = { color = Color3.fromRGB(234, 230, 220) },
		water = { color = Color3.fromRGB(64, 188, 228), material = Enum.Material.Glass, transparency = 0.25 },
	}
	g:fillCylinder(0, 0, 0, 1, 4.2, "stone")
	g:fillCylinder(0, 0, 1, 1, 3.2, "water")
	g:fillBox(-1, 2, -1, 1, 4, 1, "marble")
	g:set(0, 5, 0, "water")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_PortFountain",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(10, 4.5, 10), offset = Vector3.new(0, 2.2, 0) },
	})
end

function MessinaVoxelBuilder.buildStreetLamp(originCF: CFrame, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(0.9)
	local pal: MagicaVoxelKit.VoxelPalette = {
		iron = { color = Color3.fromRGB(46, 54, 68) },
		bulb = { color = Color3.fromRGB(255, 224, 148), material = Enum.Material.Neon, nightLantern = true, castShadow = false },
	}
	g:fillBox(-1, 0, -1, 1, 0, 1, "iron")
	g:fillBox(0, 1, 0, 0, 8, 0, "iron")
	g:fillBox(-1, 9, -1, 1, 9, 1, "bulb")
	g:set(0, 10, 0, "iron")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_PortStreetLamp",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		lightColor = Color3.fromRGB(255, 214, 138),
		lightOffset = Vector3.new(0, 8.5, 0),
		lightRange = 26,
		lightDayBrightness = 0,
		lightNightBrightness = 1.6,
	})
end

function MessinaVoxelBuilder.buildCargoStack(originCF: CFrame, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(1.0)
	local pal: MagicaVoxelKit.VoxelPalette = {
		crate = { color = Color3.fromRGB(172, 122, 72) },
		barrel = { color = Color3.fromRGB(138, 88, 48) },
		band = { color = Color3.fromRGB(64, 70, 82) },
	}
	g:fillBox(-2, 0, -1, 0, 2, 1, "crate")
	g:fillBox(1, 0, 0, 2, 1, 1, "barrel")
	g:fillBox(1, 1, 0, 2, 1, 1, "band")
	g:fillBox(-1, 3, -1, 0, 4, 0, "crate")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_CargoStack",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(5.5, 4.5, 3.5), offset = Vector3.new(0, 2.2, 0) },
	})
end

function MessinaVoxelBuilder.buildPalmTree(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.0
	local g = MagicaVoxelKit.createGrid(1.1 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(136, 94, 58) },
		barkDark = { color = Color3.fromRGB(108, 72, 42) },
		leafA = { color = Color3.fromRGB(66, 156, 64), castShadow = false },
		leafB = { color = Color3.fromRGB(84, 178, 74), castShadow = false },
	}
	-- Curved stepped voxel trunk
	for iy = 0, 10 do
		local xOff = math.floor(iy * 0.28)
		local role = if (iy % 2 == 0) then "bark" else "barkDark"
		g:set(xOff, iy, 0, role)
		if iy <= 4 then
			g:set(xOff, iy, 1, role)
		end
	end
	local tx, ty = 3, 11
	-- Stepped voxel palm fronds radiating outward
	local dirs = {
		{ 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
		{ 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 },
	}
	for idx, d in ipairs(dirs) do
		local role = if (idx % 2 == 0) then "leafA" else "leafB"
		for step = 1, 4 do
			local dy = if step <= 2 then 0 else -(step - 2)
			g:set(tx + d[1] * step, ty + dy, d[2] * step, role)
		end
	end
	g:set(tx, ty + 1, 0, "leafB")

	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_CoastalPalmTree",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(2.8 * sc, 11 * sc, 2.8 * sc), offset = Vector3.new(1.2 * sc, 5.5 * sc, 0) },
	})
end

function MessinaVoxelBuilder.buildCypressTree(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.0
	local g = MagicaVoxelKit.createGrid(1.1 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(108, 74, 48) },
		leafA = { color = Color3.fromRGB(48, 112, 54), castShadow = false },
		leafB = { color = Color3.fromRGB(62, 134, 64), castShadow = false },
	}
	g:fillBox(0, 0, 0, 0, 3, 0, "bark")
	g:fillBox(-2, 4, -2, 2, 6, 2, "leafA")
	g:fillBox(-1, 7, -1, 1, 10, 1, "leafB")
	g:fillBox(0, 11, 0, 0, 12, 0, "leafA")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_CoastalCypress",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(3.5 * sc, 11 * sc, 3.5 * sc), offset = Vector3.new(0, 5.5 * sc, 0) },
	})
end

function MessinaVoxelBuilder.buildBoulder(originCF: CFrame, scale: number?, volcanic: boolean?, parent: Instance?): Model
	local sc = scale or 1.0
	local g = MagicaVoxelKit.createGrid(1.4 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = if volcanic
		then {
			rockA = { color = Color3.fromRGB(74, 70, 72) },
			rockB = { color = Color3.fromRGB(56, 52, 54) },
			accent = { color = Color3.fromRGB(238, 118, 42), material = Enum.Material.Neon, castShadow = false },
		}
		else {
			rockA = { color = Color3.fromRGB(152, 148, 138) },
			rockB = { color = Color3.fromRGB(126, 122, 114) },
			accent = { color = Color3.fromRGB(78, 142, 68) },
		}
	g:fillBox(-2, 0, -2, 2, 1, 2, "rockA")
	g:fillBox(-1, 2, -1, 2, 2, 1, "rockB")
	g:set(1, 3, 0, "rockA")
	g:set(-1, 2, 1, "accent")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_CoastalBoulder",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(6.8 * sc, 4.4 * sc, 6.8 * sc), offset = Vector3.new(0, 2.2 * sc, 0) },
	})
end

return MessinaVoxelBuilder
