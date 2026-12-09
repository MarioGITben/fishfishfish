--!strict

-- True MagicaVoxel Matte Voxel Builder for Messina Straits Port City, Grand Trading Co. HQ,
-- Walkable Furnished Interiors, Market Stalls, Street Arches & Mediterranean Flora.

local CollectionService = game:GetService("CollectionService")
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
		shutter = Color3.fromRGB(54, 118, 96),
	},
	{
		wall = Color3.fromRGB(116, 198, 218), -- Turquoise
		wallShade = Color3.fromRGB(92, 168, 190),
		roof = Color3.fromRGB(76, 94, 122), -- Slate Navy
		roofRidge = Color3.fromRGB(98, 118, 150),
		awning = Color3.fromRGB(238, 106, 86),
		shutter = Color3.fromRGB(48, 78, 112),
	},
	{
		wall = Color3.fromRGB(242, 210, 134), -- Sunny Ochre
		wallShade = Color3.fromRGB(214, 180, 106),
		roof = Color3.fromRGB(162, 82, 52),
		roofRidge = Color3.fromRGB(188, 104, 68),
		awning = Color3.fromRGB(78, 172, 194),
		shutter = Color3.fromRGB(124, 68, 42),
	},
	{
		wall = Color3.fromRGB(238, 228, 204), -- Warm Cream
		wallShade = Color3.fromRGB(212, 200, 174),
		roof = Color3.fromRGB(142, 82, 54),
		roofRidge = Color3.fromRGB(172, 104, 72),
		awning = Color3.fromRGB(242, 176, 62),
		shutter = Color3.fromRGB(64, 112, 74),
	},
	{
		wall = Color3.fromRGB(234, 164, 146), -- Coral Terracotta Pastel
		wallShade = Color3.fromRGB(208, 138, 120),
		roof = Color3.fromRGB(84, 96, 124),
		roofRidge = Color3.fromRGB(108, 122, 154),
		awning = Color3.fromRGB(246, 214, 112),
		shutter = Color3.fromRGB(62, 76, 104),
	},
}

local function mkPart(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	parent: Instance,
	collide: boolean?,
	decorOnly: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.CanTouch = false
	p.CanQuery = if decorOnly then false else (if collide == nil then true else collide)
	p.CastShadow = not decorOnly
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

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
		shutter = { color = a.shutter, castShadow = false },
		flower = { color = Color3.fromRGB(236, 84, 112), castShadow = false },
		leaf = { color = Color3.fromRGB(68, 158, 74), castShadow = false },
		window = {
			color = Color3.fromRGB(255, 224, 146),
			material = Enum.Material.Neon,
			nightLantern = true,
			castShadow = false,
		},
		gold = { color = Color3.fromRGB(236, 192, 72) },
	}
end

local function addWallSign(parent: Instance, cf: CFrame, w: number, h: number, text: string, bgCol: Color3, txtCol: Color3)
	local sign = mkPart("WallSign", Vector3.new(w, h, 0.5), cf, bgCol, Enum.Material.Wood, parent, false, true)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 48
	sg.Parent = sign
	local sl = Instance.new("TextLabel")
	sl.Size = UDim2.fromScale(1, 1)
	sl.BackgroundTransparency = 1
	sl.Text = text
	sl.TextColor3 = txtCol
	sl.TextScaled = true
	sl.Font = Enum.Font.GothamBold
	sl.Parent = sg
end

-- Scaled 4-sided Mediterranean Townhouse (2.0 studs/voxel -> 26w x 34..46h x 22d).
-- When `walkableInterior == true`, builds an open-doorway furnished ground-floor room!
function MessinaVoxelBuilder.buildTownhouse(
	originCF: CFrame,
	archIdx: number,
	twoStory: boolean,
	parent: Instance?,
	walkableInterior: boolean?
): Model
	if walkableInterior then
		local a = TOWN_ARCHETYPES[((archIdx - 1) % #TOWN_ARCHETYPES) + 1]
		local m = Instance.new("Model")
		m.Name = "MV_MessinaWalkableHouse"
		local W, D = 26, 22
		local H1 = 14
		local H2 = if twoStory then 13 else 0
		local totalWallH = H1 + H2

		-- Stone plinth + tiled interior floor
		mkPart("Plinth", Vector3.new(W + 2, 2.0, D + 2), originCF * CFrame.new(0, 1.0, 0), Color3.fromRGB(168, 154, 132), Enum.Material.SmoothPlastic, m, true)
		mkPart("InteriorFloor", Vector3.new(W - 2.2, 0.4, D - 2.2), originCF * CFrame.new(0, 2.1, 0), Color3.fromRGB(216, 196, 166), Enum.Material.SmoothPlastic, m, true)

		-- Ground floor walls with 7x10 open front doorway
		local wallThick = 1.4
		local frontSideW = (W - 7) * 0.5
		mkPart("WallFrontL", Vector3.new(frontSideW, H1, wallThick), originCF * CFrame.new(-(3.5 + frontSideW * 0.5), 2 + H1 * 0.5, D * 0.5 - wallThick * 0.5), a.wall, Enum.Material.SmoothPlastic, m, true)
		mkPart("WallFrontR", Vector3.new(frontSideW, H1, wallThick), originCF * CFrame.new((3.5 + frontSideW * 0.5), 2 + H1 * 0.5, D * 0.5 - wallThick * 0.5), a.wall, Enum.Material.SmoothPlastic, m, true)
		mkPart("WallFrontHeader", Vector3.new(7.2, 4.0, wallThick), originCF * CFrame.new(0, 12.0 + 2.0, D * 0.5 - wallThick * 0.5), a.wall, Enum.Material.SmoothPlastic, m, true)
		mkPart("DoorFrameL", Vector3.new(0.8, 10.0, 1.8), originCF * CFrame.new(-3.6, 7.0, D * 0.5 - 0.6), Color3.fromRGB(82, 54, 32), Enum.Material.Wood, m, false, true)
		mkPart("DoorFrameR", Vector3.new(0.8, 10.0, 1.8), originCF * CFrame.new(3.6, 7.0, D * 0.5 - 0.6), Color3.fromRGB(82, 54, 32), Enum.Material.Wood, m, false, true)

		mkPart("WallBack", Vector3.new(W, H1, wallThick), originCF * CFrame.new(0, 2 + H1 * 0.5, -D * 0.5 + wallThick * 0.5), a.wallShade, Enum.Material.SmoothPlastic, m, true)
		mkPart("WallLeft", Vector3.new(wallThick, H1, D - 2 * wallThick), originCF * CFrame.new(-W * 0.5 + wallThick * 0.5, 2 + H1 * 0.5, 0), a.wallShade, Enum.Material.SmoothPlastic, m, true)
		mkPart("WallRight", Vector3.new(wallThick, H1, D - 2 * wallThick), originCF * CFrame.new(W * 0.5 - wallThick * 0.5, 2 + H1 * 0.5, 0), a.wallShade, Enum.Material.SmoothPlastic, m, true)

		-- Ceiling / Upper Story
		mkPart("Floor2Slab", Vector3.new(W + 0.6, 1.2, D + 0.6), originCF * CFrame.new(0, 2 + H1, 0), Color3.fromRGB(118, 78, 46), Enum.Material.Wood, m, true)
		if twoStory then
			mkPart("UpperBox", Vector3.new(W - 0.4, H2, D - 0.4), originCF * CFrame.new(0, 2 + H1 + H2 * 0.5, 0), a.wall, Enum.Material.SmoothPlastic, m, true)
		end

		-- Corner stone quoins & 4-sided windows + shutters
		for _, cx in ipairs({ -W * 0.5, W * 0.5 }) do
			for _, cz in ipairs({ -D * 0.5, D * 0.5 }) do
				mkPart("Quoin", Vector3.new(1.8, totalWallH, 1.8), originCF * CFrame.new(cx, 2 + totalWallH * 0.5, cz), Color3.fromRGB(192, 176, 152), Enum.Material.SmoothPlastic, m, false, true)
			end
		end
		for _, wx in ipairs({ -7.5, 7.5 }) do
			local wy = if twoStory then 2 + H1 + 6.5 else 9.0
			CollectionService:AddTag(mkPart("WinF", Vector3.new(3.4, 4.0, 0.5), originCF * CFrame.new(wx, wy, D * 0.5 + 0.1), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true), "NightLantern")
			CollectionService:AddTag(mkPart("WinB", Vector3.new(3.4, 4.0, 0.5), originCF * CFrame.new(wx, wy, -D * 0.5 - 0.1), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true), "NightLantern")
			mkPart("ShutFL", Vector3.new(1.1, 4.0, 0.4), originCF * CFrame.new(wx - 2.3, wy, D * 0.5 + 0.1), a.shutter, Enum.Material.Wood, m, false, true)
			mkPart("ShutFR", Vector3.new(1.1, 4.0, 0.4), originCF * CFrame.new(wx + 2.3, wy, D * 0.5 + 0.1), a.shutter, Enum.Material.Wood, m, false, true)
		end
		for _, wz in ipairs({ -5.0, 5.0 }) do
			CollectionService:AddTag(mkPart("WinL", Vector3.new(0.5, 4.0, 3.4), originCF * CFrame.new(-W * 0.5 - 0.1, 9.0, wz), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true), "NightLantern")
			CollectionService:AddTag(mkPart("WinR", Vector3.new(0.5, 4.0, 3.4), originCF * CFrame.new(W * 0.5 + 0.1, 9.0, wz), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true), "NightLantern")
		end

		-- Striped awning + Pitched Roof + Chimney
		for ix = -3, 3 do
			local col = if (ix % 2 == 0) then a.awning else Color3.fromRGB(248, 244, 234)
			mkPart("Awning", Vector3.new(2.0, 0.6, 3.8), originCF * CFrame.new(ix * 2.0, 12.2, D * 0.5 + 1.8) * CFrame.Angles(math.rad(18), 0, 0), col, Enum.Material.Fabric, m, false, true)
		end
		local roofBaseY = 2 + totalWallH + 0.8
		for step = 0, 4 do
			local rw = W + 2.6 - step * 4.4
			mkPart("Roof_" .. step, Vector3.new(rw, 1.8, D + 2.6), originCF * CFrame.new(0, roofBaseY + step * 1.7, 0), if step == 4 then a.roofRidge else a.roof, Enum.Material.SmoothPlastic, m, false)
		end
		mkPart("Chimney", Vector3.new(3.2, 6.5, 3.2), originCF * CFrame.new(6.5, roofBaseY + 6.0, -4.5), Color3.fromRGB(156, 140, 118), Enum.Material.SmoothPlastic, m, false, true)

		-- Furnished Walkable Interior (Rug, Table, Chairs, Hearth, Sideboard, Hanging Lantern)
		mkPart("Rug", Vector3.new(10.0, 0.16, 7.5), originCF * CFrame.new(0, 2.38, 0), a.awning, Enum.Material.Fabric, m, false, true)
		mkPart("TableTop", Vector3.new(6.2, 0.5, 4.0), originCF * CFrame.new(0, 5.2, 0), Color3.fromRGB(128, 82, 44), Enum.Material.Wood, m, true)
		mkPart("TableLeg", Vector3.new(1.2, 2.8, 1.2), originCF * CFrame.new(0, 3.6, 0), Color3.fromRGB(82, 54, 32), Enum.Material.Wood, m, true)
		for _, cx in ipairs({ -3.8, 3.8 }) do
			mkPart("ChairSeat", Vector3.new(1.8, 1.6, 1.8), originCF * CFrame.new(cx, 3.1, 0), Color3.fromRGB(118, 78, 46), Enum.Material.Wood, m, true)
		end
		mkPart("Hearth", Vector3.new(5.5, 7.0, 2.6), originCF * CFrame.new(6.5, 5.7, -D * 0.5 + 2.5), Color3.fromRGB(142, 132, 122), Enum.Material.SmoothPlastic, m, true)
		mkPart("HearthFire", Vector3.new(2.6, 2.0, 1.2), originCF * CFrame.new(6.5, 3.3, -D * 0.5 + 2.7), Color3.fromRGB(255, 148, 48), Enum.Material.Neon, m, false, true)
		mkPart("Sideboard", Vector3.new(6.5, 3.2, 2.2), originCF * CFrame.new(-7.0, 3.8, -D * 0.5 + 2.4), Color3.fromRGB(98, 64, 38), Enum.Material.Wood, m, true)
		local lamp = mkPart("CeilingLamp", Vector3.new(1.8, 1.2, 1.8), originCF * CFrame.new(0, 2 + H1 - 1.5, 0), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true)
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 212, 138)
		pl.Range = 13
		pl.Brightness = 0
		pl.Enabled = false
		pl:SetAttribute("NightBrightness", 0.62)
		pl.Parent = lamp
		CollectionService:AddTag(lamp, "NightLantern")
		CollectionService:AddTag(pl, "NightLanternLight")

		m.PrimaryPart = m:FindFirstChild("Plinth") :: BasePart
		m.Parent = parent
		return m
	end

	-- Exterior-Detailed Voxel Townhouse (2.0 studs/voxel -> 26w x 34..46h x 22d, zero blank sides!)
	local g = MagicaVoxelKit.createGrid(2.0)
	local h = if twoStory then 13 else 9

	g:fillBox(-6, 0, -5, 6, 1, 5, "stone")
	g:fillBox(-5, 2, -4, 5, h, 4, "wall")
	for _, cx in ipairs({ -5, 5 }) do
		for _, cz in ipairs({ -4, 4 }) do
			g:fillBox(cx, 2, cz, cx, h, cz, "stoneDark")
		end
	end
	g:fillBox(-5, 6, -4, 5, 6, 4, "timber")
	if twoStory then
		g:fillBox(-5, 10, -4, 5, 10, 4, "timber")
	end

	-- Front Door + 4-Sided Windows & Colored Shutters + Flower Boxes
	g:fillBox(-1, 2, 4, 1, 4, 4, "timberDark")
	for _, wy in ipairs(if twoStory then { 7, 11 } else { 7 }) do
		-- Front & Back
		for _, wx in ipairs({ -3, 3 }) do
			g:fillBox(wx, wy, 4, wx, wy + 1, 4, "window")
			g:fillBox(wx, wy, -4, wx, wy + 1, -4, "window")
		end
		g:set(-4, wy, 5, "shutter")
		g:set(4, wy, 5, "shutter")
		g:set(-3, wy - 1, 5, "flower")
		g:set(3, wy - 1, 5, "leaf")
		-- Left & Right sides
		for _, wz in ipairs({ -2, 2 }) do
			g:fillBox(-5, wy, wz, -5, wy + 1, wz, "window")
			g:fillBox(5, wy, wz, 5, wy + 1, wz, "window")
		end
	end

	-- Projecting Balcony on 2-story homes
	if twoStory then
		g:fillBox(-2, 9, 5, 2, 9, 5, "timberDark")
		g:set(-2, 10, 5, "timber")
		g:set(2, 10, 5, "timber")
	end

	-- Striped voxel awning
	for ix = -4, 4 do
		local role = if (ix % 2 == 0) then "awning" else "awningWhite"
		g:set(ix, 5, 5, role)
		g:set(ix, 4, 6, role)
	end

	-- Pitched gable roof + chimney
	g:fillPitchedRoof(-6, 6, -5, 5, h + 1, "Z", "roof", "timber", "roofRidge")
	g:fillBox(3, h + 2, -2, 4, h + 6, -1, "stoneDark")

	return MagicaVoxelKit.compile(g, makeTownPalette(archIdx), {
		name = "MV_MessinaTownhouse",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(23, (h + 2) * 2.0, 19), offset = Vector3.new(0, (h + 2) * 1.0, 0) },
	})
end

-- Grand Pirate-Ship-Scale Messina Trading Co. HQ (64w x 62h x 40d) WITH Walkable Interior Foyer!
function MessinaVoxelBuilder.buildCompanyHQ(originCF: CFrame, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "MV_MessinaTradingCompanyHQ"
	local W, D, H = 60, 38, 34
	local wallCol = Color3.fromRGB(238, 228, 204)
	local timberCol = Color3.fromRGB(112, 72, 42)
	local stoneCol = Color3.fromRGB(204, 192, 168)
	local slateCol = Color3.fromRGB(48, 86, 122)

	-- 2-Tier Stepped Marble Terrace + Checkered Interior Floor
	mkPart("TerraceBase", Vector3.new(W + 10, 2.0, D + 14), originCF * CFrame.new(0, 1.0, 2), Color3.fromRGB(168, 154, 132), Enum.Material.SmoothPlastic, m, true)
	mkPart("TerraceTop", Vector3.new(W + 4, 1.6, D + 8), originCF * CFrame.new(0, 2.8, 1), stoneCol, Enum.Material.SmoothPlastic, m, true)
	mkPart("MarbleFloor", Vector3.new(W - 3, 0.4, D - 3), originCF * CFrame.new(0, 3.7, 0), Color3.fromRGB(228, 222, 206), Enum.Material.Marble, m, true)

	-- Ground-Floor Walls with 10x12 Grand Arched Entrance
	local groundH = 15
	local frontWingW = (W - 10) * 0.5
	mkPart("FrontL", Vector3.new(frontWingW, groundH, 2.0), originCF * CFrame.new(-(5 + frontWingW * 0.5), 3.6 + groundH * 0.5, D * 0.5 - 1.0), wallCol, Enum.Material.SmoothPlastic, m, true)
	mkPart("FrontR", Vector3.new(frontWingW, groundH, 2.0), originCF * CFrame.new((5 + frontWingW * 0.5), 3.6 + groundH * 0.5, D * 0.5 - 1.0), wallCol, Enum.Material.SmoothPlastic, m, true)
	mkPart("FrontHeader", Vector3.new(10.4, 3.5, 2.0), originCF * CFrame.new(0, 3.6 + groundH - 1.75, D * 0.5 - 1.0), wallCol, Enum.Material.SmoothPlastic, m, true)
	mkPart("BackWall", Vector3.new(W, groundH, 2.0), originCF * CFrame.new(0, 3.6 + groundH * 0.5, -D * 0.5 + 1.0), wallCol, Enum.Material.SmoothPlastic, m, true)
	mkPart("LeftWall", Vector3.new(2.0, groundH, D - 4), originCF * CFrame.new(-W * 0.5 + 1.0, 3.6 + groundH * 0.5, 0), wallCol, Enum.Material.SmoothPlastic, m, true)
	mkPart("RightWall", Vector3.new(2.0, groundH, D - 4), originCF * CFrame.new(W * 0.5 - 1.0, 3.6 + groundH * 0.5, 0), wallCol, Enum.Material.SmoothPlastic, m, true)

	-- Twin Entrance Stone Columns & Striped Maritime Awning
	for _, cx in ipairs({ -7.5, 7.5 }) do
		mkPart("PorticoCol", Vector3.new(2.6, groundH, 2.6), originCF * CFrame.new(cx, 3.6 + groundH * 0.5, D * 0.5 + 2.2), stoneCol, Enum.Material.SmoothPlastic, m, true)
	end
	for ix = -7, 7 do
		local col = if (ix % 2 == 0) then Color3.fromRGB(44, 122, 184) else Color3.fromRGB(248, 244, 232)
		mkPart("HQAwn", Vector3.new(2.4, 0.7, 5.2), originCF * CFrame.new(ix * 2.4, 16.5, D * 0.5 + 2.4) * CFrame.Angles(math.rad(16), 0, 0), col, Enum.Material.Fabric, m, false, true)
	end

	-- Upper Stories (Floors 2 & 3) + Timber Belts + 4-Sided Windows
	mkPart("Belt1", Vector3.new(W + 1.2, 1.4, D + 1.2), originCF * CFrame.new(0, 3.6 + groundH, 0), timberCol, Enum.Material.Wood, m, true)
	mkPart("UpperBody", Vector3.new(W, H - groundH, D), originCF * CFrame.new(0, 3.6 + groundH + (H - groundH) * 0.5, 0), wallCol, Enum.Material.SmoothPlastic, m, true)
	mkPart("Belt2", Vector3.new(W + 1.2, 1.4, D + 1.2), originCF * CFrame.new(0, 3.6 + H, 0), timberCol, Enum.Material.Wood, m, true)

	for _, wy in ipairs({ 25.0, 32.5 }) do
		for _, wx in ipairs({ -22, -13, -4, 4, 13, 22 }) do
			CollectionService:AddTag(mkPart("WinF", Vector3.new(3.8, 4.4, 0.5), originCF * CFrame.new(wx, wy, D * 0.5 + 0.1), Color3.fromRGB(255, 226, 148), Enum.Material.Neon, m, false, true), "NightLantern")
			CollectionService:AddTag(mkPart("WinB", Vector3.new(3.8, 4.4, 0.5), originCF * CFrame.new(wx, wy, -D * 0.5 - 0.1), Color3.fromRGB(255, 226, 148), Enum.Material.Neon, m, false, true), "NightLantern")
		end
		for _, wz in ipairs({ -10, 0, 10 }) do
			CollectionService:AddTag(mkPart("WinL", Vector3.new(0.5, 4.4, 3.8), originCF * CFrame.new(-W * 0.5 - 0.1, wy, wz), Color3.fromRGB(255, 226, 148), Enum.Material.Neon, m, false, true), "NightLantern")
			CollectionService:AddTag(mkPart("WinR", Vector3.new(0.5, 4.4, 3.8), originCF * CFrame.new(W * 0.5 + 0.1, wy, wz), Color3.fromRGB(255, 226, 148), Enum.Material.Neon, m, false, true), "NightLantern")
		end
	end

	-- Pitched Slate Roof + Golden Cupola Bell Tower (peaks ~62 studs!)
	local roofY = 3.6 + H + 1.0
	for step = 0, 5 do
		mkPart("SlateRoof_" .. step, Vector3.new(W + 4 - step * 6, 2.4, D + 4 - step * 2.2), originCF * CFrame.new(0, roofY + step * 2.2, 0), slateCol, Enum.Material.SmoothPlastic, m, false)
	end
	local cupolaY = roofY + 13.0
	mkPart("CupolaBase", Vector3.new(10, 8, 10), originCF * CFrame.new(0, cupolaY, 0), wallCol, Enum.Material.SmoothPlastic, m, false)
	mkPart("CupolaDome", Vector3.new(12, 2.6, 12), originCF * CFrame.new(0, cupolaY + 5.2, 0), Color3.fromRGB(242, 194, 68), Enum.Material.Metal, m, false)
	mkPart("CupolaSpire", Vector3.new(3.6, 4.5, 3.6), originCF * CFrame.new(0, cupolaY + 8.5, 0), Color3.fromRGB(242, 194, 68), Enum.Material.Metal, m, false)

	addWallSign(m, originCF * CFrame.new(0, 19.8, D * 0.5 + 0.6), 28, 4.2, "⚓ MESSINA TRADING CO.", Color3.fromRGB(36, 48, 68), Color3.fromRGB(255, 222, 112))

	-- Walkable Interior Furniture: Export Ledger Counter, Maritime Wall Map, Bookshelves, Chandelier
	mkPart("ExportCounter", Vector3.new(18, 3.8, 3.2), originCF * CFrame.new(0, 5.7, -8.5), timberCol, Enum.Material.Wood, m, true)
	mkPart("LedgerBook", Vector3.new(3.2, 0.4, 2.2), originCF * CFrame.new(0, 7.8, -8.2), Color3.fromRGB(242, 232, 206), Enum.Material.SmoothPlastic, m, false, true)
	mkPart("MapFrame", Vector3.new(14, 7.5, 0.5), originCF * CFrame.new(0, 11.5, -D * 0.5 + 2.2), Color3.fromRGB(224, 206, 168), Enum.Material.SmoothPlastic, m, false, true)
	for _, bx in ipairs({ -20, 20 }) do
		mkPart("Bookshelf", Vector3.new(4.0, 9.5, 10.0), originCF * CFrame.new(bx, 8.6, -4.0), Color3.fromRGB(92, 58, 34), Enum.Material.Wood, m, true)
	end
	local chand = mkPart("Chandelier", Vector3.new(5.5, 1.4, 5.5), originCF * CFrame.new(0, 16.4, 0), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true)
	local cpl = Instance.new("PointLight")
	cpl.Color = Color3.fromRGB(255, 214, 142)
	cpl.Range = 18
	cpl.Brightness = 0
	cpl.Enabled = false
	cpl:SetAttribute("NightBrightness", 0.72)
	cpl.Parent = chand
	CollectionService:AddTag(chand, "NightLantern")
	CollectionService:AddTag(cpl, "NightLanternLight")

	m.PrimaryPart = m:FindFirstChild("TerraceBase") :: BasePart
	m.Parent = parent
	return m
end

-- Walkable Specialty Shops: "Tavern" (Il Delfino), "Bakery" (Forno di Messina), "Chandlery" (Ship's Chandlery)
function MessinaVoxelBuilder.buildWalkableShop(originCF: CFrame, kind: "Tavern" | "Bakery" | "Chandlery", parent: Instance?): Model
	local cfg = if kind == "Tavern"
		then { name = "MV_MessinaTavern", title = "🍺 IL DELFINO TAVERN", arch = 3, signBg = Color3.fromRGB(72, 42, 28) }
		elseif kind == "Bakery" then { name = "MV_MessinaBakery", title = "🥖 FORNO DI MESSINA", arch = 4, signBg = Color3.fromRGB(148, 72, 42) }
		else { name = "MV_MessinaChandlery", title = "⚓ SHIP'S CHANDLERY", arch = 2, signBg = Color3.fromRGB(36, 62, 92) }

	local m = MessinaVoxelBuilder.buildTownhouse(originCF, cfg.arch, true, parent, true)
	m.Name = cfg.name
	addWallSign(m, originCF * CFrame.new(0, 14.6, 11.4), 16, 2.8, cfg.title, cfg.signBg, Color3.fromRGB(255, 234, 152))

	if kind == "Tavern" then
		-- Bar Counter, Wine Barrels & Rumor Board PromptAnchor
		mkPart("TavernBar", Vector3.new(12, 3.6, 2.6), originCF * CFrame.new(-4.5, 4.0, -7.2), Color3.fromRGB(96, 58, 32), Enum.Material.Wood, m, true)
		mkPart("WineBarrel", Vector3.new(2.4, 3.2, 2.4), originCF * CFrame.new(-9.5, 3.8, -8.0), Color3.fromRGB(132, 82, 42), Enum.Material.Wood, m, true)
		local board = mkPart("RumorBoard", Vector3.new(5.5, 3.8, 0.5), originCF * CFrame.new(-12.2, 8.2, 2.0), Color3.fromRGB(124, 82, 46), Enum.Material.Wood, m, false, true)
		CollectionService:AddTag(board, "MessinaRumorBoard")
	elseif kind == "Bakery" then
		-- Glowing Brick Bread Oven & Pastry Counter
		mkPart("BreadOven", Vector3.new(6.8, 6.8, 4.2), originCF * CFrame.new(-6.5, 5.6, -7.8), Color3.fromRGB(158, 86, 58), Enum.Material.SmoothPlastic, m, true)
		mkPart("OvenEmbers", Vector3.new(3.2, 2.0, 1.0), originCF * CFrame.new(-6.5, 4.2, -5.8), Color3.fromRGB(255, 134, 42), Enum.Material.Neon, m, false, true)
		mkPart("BakeryCounter", Vector3.new(10, 3.4, 2.6), originCF * CFrame.new(3.5, 3.9, -6.0), Color3.fromRGB(178, 132, 84), Enum.Material.Wood, m, true)
	else
		-- Chandlery Gear Counter & Rope Coils
		mkPart("GearCounter", Vector3.new(11, 3.5, 2.6), originCF * CFrame.new(0, 3.9, -7.2), Color3.fromRGB(76, 98, 128), Enum.Material.Wood, m, true)
		mkPart("RopeCoil", Vector3.new(2.6, 1.4, 2.6), originCF * CFrame.new(-8.5, 2.9, -4.5), Color3.fromRGB(196, 168, 118), Enum.Material.Fabric, m, true)
	end

	return m
end

-- Detailed Street Market Stall with Striped Awning & Themed Wares
function MessinaVoxelBuilder.buildMarketStall(originCF: CFrame, theme: "Fish" | "Citrus" | "Bread" | "Ceramics", parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "MV_MarketStall_" .. theme
	local awningCol = if theme == "Fish"
		then Color3.fromRGB(52, 148, 214)
		elseif theme == "Citrus" then Color3.fromRGB(238, 148, 44)
		elseif theme == "Bread" then Color3.fromRGB(198, 92, 54)
		else Color3.fromRGB(142, 88, 186)

	local counter = mkPart("StallCounter", Vector3.new(9.5, 3.0, 4.2), originCF * CFrame.new(0, 1.5, 0), Color3.fromRGB(132, 88, 50), Enum.Material.WoodPlanks, m, true)
	for _, px in ipairs({ -4.2, 4.2 }) do
		mkPart("StallPost", Vector3.new(0.6, 7.6, 0.6), originCF * CFrame.new(px, 3.8, -1.7), Color3.fromRGB(86, 56, 34), Enum.Material.Wood, m, true)
		mkPart("StallPostF", Vector3.new(0.5, 7.0, 0.5), originCF * CFrame.new(px, 3.5, 1.7), Color3.fromRGB(86, 56, 34), Enum.Material.Wood, m, false, true)
	end
	for ix = -2, 2 do
		local c = if (ix % 2 == 0) then awningCol else Color3.fromRGB(248, 244, 234)
		mkPart("StallAwning", Vector3.new(2.0, 0.45, 5.6), originCF * CFrame.new(ix * 2.0, 7.4, 0.2) * CFrame.Angles(math.rad(12), 0, 0), c, Enum.Material.Fabric, m, false, true)
	end
	-- Themed wares atop the counter
	local wareCol = if theme == "Fish"
		then Color3.fromRGB(122, 206, 238)
		elseif theme == "Citrus" then Color3.fromRGB(255, 186, 42)
		elseif theme == "Bread" then Color3.fromRGB(218, 162, 88)
		else Color3.fromRGB(78, 182, 168)
	for wx = -2.8, 2.8, 2.8 do
		mkPart("WareCrate", Vector3.new(2.0, 1.0, 1.8), originCF * CFrame.new(wx, 3.5, 0.2), wareCol, Enum.Material.SmoothPlastic, m, false, true)
	end
	local lnt = mkPart("StallLantern", Vector3.new(0.7, 0.8, 0.7), originCF * CFrame.new(3.6, 6.5, 1.8), Color3.fromRGB(255, 222, 138), Enum.Material.Neon, m, false, true)
	CollectionService:AddTag(lnt, "NightLantern")

	m.PrimaryPart = counter
	m.Parent = parent
	return m
end

-- Enlarged Grand Piazza Fountain (20 x 14 x 20 studs)
function MessinaVoxelBuilder.buildFountain(originCF: CFrame, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(1.6)
	local pal: MagicaVoxelKit.VoxelPalette = {
		stone = { color = Color3.fromRGB(214, 206, 190) },
		marble = { color = Color3.fromRGB(234, 230, 220) },
		water = { color = Color3.fromRGB(64, 188, 228), material = Enum.Material.Glass, transparency = 0.25 },
	}
	g:fillCylinder(0, 0, 0, 1, 6.0, "stone")
	g:fillCylinder(0, 0, 1, 1, 4.8, "water")
	g:fillBox(-1, 2, -1, 1, 5, 1, "marble")
	g:fillCylinder(0, 5, 5, 1, 2.6, "marble")
	g:set(0, 7, 0, "water")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_PortFountain",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(18, 7.5, 18), offset = Vector3.new(0, 3.7, 0) },
	})
end

-- Overhead Street Bunting + Warm NightLantern Cafe String Bulbs linking facing townhouses
function MessinaVoxelBuilder.buildStreetBunting(pA: Vector3, pB: Vector3, parent: Instance?): Model
	local m = Instance.new("Model")
	m.Name = "MV_StreetBunting"
	local span = (pB - pA).Magnitude
	local mid = (pA + pB) * 0.5
	local look = CFrame.lookAt(mid, Vector3.new(pB.X, mid.Y, pB.Z))
	mkPart("Cord", Vector3.new(0.18, 0.18, span), look, Color3.fromRGB(68, 52, 38), Enum.Material.Fabric, m, false, true)
	local colors = {
		Color3.fromRGB(224, 68, 68),
		Color3.fromRGB(246, 198, 58),
		Color3.fromRGB(64, 178, 212),
		Color3.fromRGB(78, 186, 102),
	}
	local count = math.max(3, math.floor(span / 5.5))
	for i = 1, count do
		local t = i / (count + 1)
		local pos = pA:Lerp(pB, t) - Vector3.new(0, math.sin(t * math.pi) * 1.4, 0)
		mkPart("Flag_" .. i, Vector3.new(0.2, 1.4, 1.1), CFrame.new(pos - Vector3.new(0, 0.7, 0)) * look.Rotation, colors[((i - 1) % #colors) + 1], Enum.Material.Fabric, m, false, true)
		if i % 2 == 0 then
			local bulb = mkPart("Bulb_" .. i, Vector3.new(0.55, 0.55, 0.55), CFrame.new(pos - Vector3.new(0, 0.3, 0)), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true)
			CollectionService:AddTag(bulb, "NightLantern")
		end
	end
	m.Parent = parent
	return m
end

function MessinaVoxelBuilder.buildStreetLamp(originCF: CFrame, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(1.1)
	local pal: MagicaVoxelKit.VoxelPalette = {
		iron = { color = Color3.fromRGB(46, 54, 68) },
		bulb = { color = Color3.fromRGB(255, 224, 148), material = Enum.Material.Neon, nightLantern = true, castShadow = false },
	}
	g:fillBox(-1, 0, -1, 1, 0, 1, "iron")
	g:fillBox(0, 1, 0, 0, 9, 0, "iron")
	g:fillBox(-1, 10, -1, 1, 10, 1, "bulb")
	g:set(0, 11, 0, "iron")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_PortStreetLamp",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		lightColor = Color3.fromRGB(255, 214, 138),
		lightOffset = Vector3.new(0, 10.5, 0),
		lightRange = 30,
		lightDayBrightness = 0,
		lightNightBrightness = 1.6,
	})
end

function MessinaVoxelBuilder.buildCargoStack(originCF: CFrame, parent: Instance?): Model
	local g = MagicaVoxelKit.createGrid(1.25)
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
		colliderBox = { size = Vector3.new(6.8, 5.5, 4.4), offset = Vector3.new(0, 2.7, 0) },
	})
end

function MessinaVoxelBuilder.buildPalmTree(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.4
	local g = MagicaVoxelKit.createGrid(1.2 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(136, 94, 58) },
		barkDark = { color = Color3.fromRGB(108, 72, 42) },
		leafA = { color = Color3.fromRGB(66, 156, 64), castShadow = false },
		leafB = { color = Color3.fromRGB(84, 178, 74), castShadow = false },
	}
	for iy = 0, 10 do
		local xOff = math.floor(iy * 0.28)
		local role = if (iy % 2 == 0) then "bark" else "barkDark"
		g:set(xOff, iy, 0, role)
		if iy <= 4 then
			g:set(xOff, iy, 1, role)
		end
	end
	local tx, ty = 3, 11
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
		colliderBox = { size = Vector3.new(3.0 * sc, 12 * sc, 3.0 * sc), offset = Vector3.new(1.2 * sc, 6.0 * sc, 0) },
	})
end

function MessinaVoxelBuilder.buildCypressTree(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.4
	local g = MagicaVoxelKit.createGrid(1.2 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(108, 74, 48) },
		leafA = { color = Color3.fromRGB(48, 112, 54), castShadow = false },
		leafB = { color = Color3.fromRGB(62, 134, 64), castShadow = false },
	}
	g:fillBox(0, 0, 0, 0, 3, 0, "bark")
	g:fillBox(-2, 4, -2, 2, 7, 2, "leafA")
	g:fillBox(-1, 8, -1, 1, 12, 1, "leafB")
	g:fillBox(0, 13, 0, 0, 14, 0, "leafA")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_CoastalCypress",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(3.8 * sc, 12 * sc, 3.8 * sc), offset = Vector3.new(0, 6.0 * sc, 0) },
	})
end

-- Lush Mediterranean Olive / Shade Tree for Grass Meadows
function MessinaVoxelBuilder.buildOliveTree(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.35
	local g = MagicaVoxelKit.createGrid(1.3 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(102, 74, 52) },
		leafA = { color = Color3.fromRGB(84, 148, 76), castShadow = false },
		leafB = { color = Color3.fromRGB(106, 172, 92), castShadow = false },
	}
	g:fillBox(0, 0, 0, 0, 4, 0, "bark")
	g:fillBox(-3, 5, -3, 3, 7, 3, "leafA")
	g:fillBox(-2, 8, -2, 2, 9, 2, "leafB")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_OliveTree",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(3.2 * sc, 10 * sc, 3.2 * sc), offset = Vector3.new(0, 5.0 * sc, 0) },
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

-- Attached MagicaVoxel Townhouse with an Open Walk-Through Stone Archway at ground level!
function MessinaVoxelBuilder.buildAttachedArchwayHouse(
	originCF: CFrame,
	archIdx: number,
	twoStory: boolean,
	parent: Instance?
): Model
	local a = TOWN_ARCHETYPES[((archIdx - 1) % #TOWN_ARCHETYPES) + 1]
	local m = Instance.new("Model")
	m.Name = "MV_MessinaArchwayHouse"
	local W, D = 26, 22
	local H1 = 14
	local H2 = if twoStory then 13 else 8
	local totalWallH = H1 + H2
	local archW = 11.0
	local pierW = (W - archW) * 0.5

	-- Left & Right ground stone piers with 11x11 walk-through passage
	mkPart("ArchPierL", Vector3.new(pierW, H1, D), originCF * CFrame.new(-(archW * 0.5 + pierW * 0.5), H1 * 0.5, 0), Color3.fromRGB(168, 154, 132), Enum.Material.SmoothPlastic, m, true)
	mkPart("ArchPierR", Vector3.new(pierW, H1, D), originCF * CFrame.new((archW * 0.5 + pierW * 0.5), H1 * 0.5, 0), Color3.fromRGB(168, 154, 132), Enum.Material.SmoothPlastic, m, true)
	mkPart("ArchHeader", Vector3.new(archW + 0.4, 3.2, D), originCF * CFrame.new(0, H1 - 1.6, 0), Color3.fromRGB(192, 176, 152), Enum.Material.SmoothPlastic, m, true)
	mkPart("ArchKeyF", Vector3.new(2.8, 2.2, 0.8), originCF * CFrame.new(0, H1 - 2.6, D * 0.5 + 0.1), Color3.fromRGB(204, 194, 174), Enum.Material.SmoothPlastic, m, false, true)
	mkPart("ArchKeyB", Vector3.new(2.8, 2.2, 0.8), originCF * CFrame.new(0, H1 - 2.6, -D * 0.5 - 0.1), Color3.fromRGB(204, 194, 174), Enum.Material.SmoothPlastic, m, false, true)
	-- Hanging NightLantern inside the vaulted archway
	local archLamp = mkPart("ArchLamp", Vector3.new(1.4, 1.4, 1.4), originCF * CFrame.new(0, H1 - 4.2, 0), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true)
	CollectionService:AddTag(archLamp, "NightLantern")

	-- Upper floor volume matching MessinaVoxelBuilder townhouses
	mkPart("TimberBelt", Vector3.new(W + 0.8, 1.2, D + 0.8), originCF * CFrame.new(0, H1 + 0.6, 0), Color3.fromRGB(118, 78, 46), Enum.Material.Wood, m, true)
	mkPart("UpperBody", Vector3.new(W - 0.2, H2, D - 0.2), originCF * CFrame.new(0, H1 + 1.2 + H2 * 0.5, 0), a.wall, Enum.Material.SmoothPlastic, m, true)
	for _, cx in ipairs({ -W * 0.5, W * 0.5 }) do
		for _, cz in ipairs({ -D * 0.5, D * 0.5 }) do
			mkPart("Quoin", Vector3.new(1.8, H2, 1.8), originCF * CFrame.new(cx, H1 + 1.2 + H2 * 0.5, cz), Color3.fromRGB(156, 140, 118), Enum.Material.SmoothPlastic, m, false, true)
		end
	end
	for _, wx in ipairs({ -7.0, 7.0 }) do
		local wy = H1 + 1.2 + H2 * 0.5
		CollectionService:AddTag(mkPart("WinF", Vector3.new(3.2, 3.8, 0.5), originCF * CFrame.new(wx, wy, D * 0.5 + 0.1), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true), "NightLantern")
		CollectionService:AddTag(mkPart("WinB", Vector3.new(3.2, 3.8, 0.5), originCF * CFrame.new(wx, wy, -D * 0.5 - 0.1), Color3.fromRGB(255, 224, 146), Enum.Material.Neon, m, false, true), "NightLantern")
		mkPart("ShutFL", Vector3.new(1.0, 3.8, 0.4), originCF * CFrame.new(wx - 2.1, wy, D * 0.5 + 0.1), a.shutter, Enum.Material.Wood, m, false, true)
		mkPart("ShutFR", Vector3.new(1.0, 3.8, 0.4), originCF * CFrame.new(wx + 2.1, wy, D * 0.5 + 0.1), a.shutter, Enum.Material.Wood, m, false, true)
	end
	local roofBaseY = H1 + 1.2 + H2 + 0.8
	for step = 0, 4 do
		local rw = W + 2.6 - step * 4.4
		mkPart("Roof_" .. step, Vector3.new(rw, 1.8, D + 2.6), originCF * CFrame.new(0, roofBaseY + step * 1.7, 0), if step == 4 then a.roofRidge else a.roof, Enum.Material.SmoothPlastic, m, false)
	end
	mkPart("Chimney", Vector3.new(3.2, 6.0, 3.2), originCF * CFrame.new(6.2, roofBaseY + 5.8, -4.2), Color3.fromRGB(156, 140, 118), Enum.Material.SmoothPlastic, m, false, true)
	m.PrimaryPart = m:FindFirstChild("ArchHeader") :: BasePart
	m.Parent = parent
	return m
end

-- 1. Sculpted Multi-Voxel Italian Cypress (fluted roots + 6 asymmetrical stepped spire tiers)
function MessinaVoxelBuilder.buildDetailedCypress(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.25
	local g = MagicaVoxelKit.createGrid(1.15 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(98, 68, 44) },
		barkDark = { color = Color3.fromRGB(76, 52, 34) },
		leafA = { color = Color3.fromRGB(42, 104, 48), castShadow = false },
		leafB = { color = Color3.fromRGB(56, 128, 58), castShadow = false },
		leafC = { color = Color3.fromRGB(72, 148, 68), castShadow = false },
	}
	g:fillBox(-1, 0, 0, 1, 0, 0, "barkDark")
	g:fillBox(0, 0, -1, 0, 0, 1, "barkDark")
	g:fillBox(0, 0, 0, 0, 4, 0, "bark")
	g:fillBox(-2, 4, -2, 2, 7, 2, "leafA")
	g:set(-2, 5, -2, "leafB"); g:set(2, 6, 2, "leafC")
	g:fillBox(-2, 8, -1, 2, 10, 1, "leafB")
	g:fillBox(-1, 8, -2, 1, 11, 2, "leafA")
	g:fillBox(-1, 12, -1, 1, 15, 1, "leafB")
	g:set(1, 13, 0, "leafC"); g:set(-1, 14, 1, "leafC")
	g:fillBox(0, 16, 0, 0, 18, 0, "leafC")
	g:set(0, 19, 0, "leafB")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_DetailedCypress",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(3.4 * sc, 14 * sc, 3.4 * sc), offset = Vector3.new(0, 7 * sc, 0) },
	})
end

-- 2. Spreading Mediterranean Stone Pine (curved trunk + forked boughs + wide umbrella canopy)
function MessinaVoxelBuilder.buildDetailedStonePine(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.2
	local g = MagicaVoxelKit.createGrid(1.25 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(118, 82, 54) },
		barkDark = { color = Color3.fromRGB(88, 60, 38) },
		leafDark = { color = Color3.fromRGB(44, 96, 50), castShadow = false },
		leafMid = { color = Color3.fromRGB(62, 122, 62), castShadow = false },
		leafTop = { color = Color3.fromRGB(84, 146, 74), castShadow = false },
	}
	g:fillBox(-1, 0, -1, 1, 0, 1, "barkDark")
	g:fillBox(0, 0, 0, 0, 5, 0, "bark")
	g:fillBox(0, 6, 0, 1, 9, 0, "bark")
	g:fillBox(-2, 9, 0, 2, 10, 0, "barkDark")
	g:fillBox(0, 9, -2, 1, 10, 2, "barkDark")
	-- Wide asymmetrical umbrella foliage crown
	g:fillBox(-4, 11, -4, 4, 12, 4, "leafDark")
	g:fillBox(-5, 12, -2, 5, 12, 2, "leafMid")
	g:fillBox(-2, 12, -5, 2, 12, 5, "leafMid")
	g:fillBox(-3, 13, -3, 3, 13, 3, "leafTop")
	g:fillBox(-1, 14, -2, 2, 14, 1, "leafTop")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_DetailedStonePine",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(3.2 * sc, 12 * sc, 3.2 * sc), offset = Vector3.new(0, 6 * sc, 0) },
	})
end

-- 3. Gnarled Ancient Sicilian Olive (twisted 3-limb pale-bark trunk + airy silver-sage leaf clouds)
function MessinaVoxelBuilder.buildDetailedOlive(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.25
	local g = MagicaVoxelKit.createGrid(1.15 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		bark = { color = Color3.fromRGB(122, 106, 88) },
		barkDark = { color = Color3.fromRGB(94, 80, 66) },
		sageA = { color = Color3.fromRGB(114, 146, 92), castShadow = false },
		sageB = { color = Color3.fromRGB(138, 168, 112), castShadow = false },
		sageC = { color = Color3.fromRGB(156, 184, 130), castShadow = false },
	}
	g:fillBox(-1, 0, 0, 1, 1, 1, "barkDark")
	g:fillBox(0, 0, 0, 0, 4, 0, "bark")
	g:fillBox(-2, 4, -1, 0, 6, 0, "bark")
	g:fillBox(0, 4, 0, 2, 6, 1, "bark")
	g:fillBox(-4, 6, -3, 0, 8, 1, "sageA")
	g:fillBox(-1, 7, -2, 4, 9, 3, "sageB")
	g:fillBox(-2, 9, -2, 2, 10, 2, "sageC")
	g:set(-3, 9, 0, "sageC"); g:set(3, 10, 1, "sageC")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_DetailedOlive",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(3.6 * sc, 9 * sc, 3.6 * sc), offset = Vector3.new(0, 4.5 * sc, 0) },
	})
end

-- 4. Arched Canary Coastal Palm (curved ring-bark trunk + 8 two-segment arching fronds + coconuts)
function MessinaVoxelBuilder.buildDetailedPalm(originCF: CFrame, scale: number?, parent: Instance?): Model
	local sc = scale or 1.25
	local g = MagicaVoxelKit.createGrid(1.1 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		barkA = { color = Color3.fromRGB(134, 94, 58) },
		barkB = { color = Color3.fromRGB(108, 74, 44) },
		nut = { color = Color3.fromRGB(82, 52, 28), castShadow = false },
		leafA = { color = Color3.fromRGB(72, 154, 62), castShadow = false },
		leafB = { color = Color3.fromRGB(96, 178, 76), castShadow = false },
	}
	g:fillBox(-1, 0, -1, 1, 0, 1, "barkB")
	for y = 0, 11 do
		local ox = if y >= 9 then 3 elseif y >= 5 then 2 elseif y >= 2 then 1 else 0
		g:set(ox, y, 0, if (y % 2 == 0) then "barkA" else "barkB")
	end
	local tx, ty = 3, 12
	g:set(tx - 1, ty - 1, 0, "nut"); g:set(tx, ty - 1, 1, "nut")
	local dirs = {
		{ 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
		{ 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 },
	}
	for idx, d in ipairs(dirs) do
		local role = if (idx % 2 == 0) then "leafA" else "leafB"
		for step = 1, 5 do
			local dy = if step <= 2 then 1 elseif step == 3 then 0 else -(step - 3)
			g:set(tx + d[1] * step, ty + dy, d[2] * step, role)
		end
	end
	g:fillBox(tx - 1, ty + 1, -1, tx + 1, ty + 1, 1, "leafB")
	return MagicaVoxelKit.compile(g, pal, {
		name = "MV_DetailedPalm",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(3.0 * sc, 12 * sc, 3.0 * sc), offset = Vector3.new(1.2 * sc, 6 * sc, 0) },
	})
end

-- 5. Ornate Terracotta Planter w/ Multi-Voxel Sicilian Lemon OR Magenta Bougainvillea Crown
function MessinaVoxelBuilder.buildCitrusOrBougainvilleaPlanter(originCF: CFrame, isBougainvillea: boolean, scale: number?, parent: Instance?): Model
	local sc = scale or 1.0
	local g = MagicaVoxelKit.createGrid(0.75 * sc)
	local pal: MagicaVoxelKit.VoxelPalette = {
		pot = { color = Color3.fromRGB(178, 92, 56) },
		potRim = { color = Color3.fromRGB(198, 112, 72) },
		soil = { color = Color3.fromRGB(78, 56, 38), castShadow = false },
		wood = { color = Color3.fromRGB(102, 68, 42) },
		leafA = { color = Color3.fromRGB(58, 138, 54), castShadow = false },
		leafB = { color = Color3.fromRGB(78, 162, 68), castShadow = false },
		bloom = {
			color = if isBougainvillea then Color3.fromRGB(224, 58, 138) else Color3.fromRGB(250, 218, 52),
			castShadow = false,
		},
	}
	g:fillBox(-1, 0, -1, 1, 1, 1, "pot")
	g:fillBox(-2, 2, -2, 2, 2, 2, "potRim")
	g:fillBox(-1, 2, -1, 1, 2, 1, "soil")
	g:fillBox(0, 3, 0, 0, 5, 0, "wood")
	g:fillBox(-2, 6, -2, 2, 7, 2, "leafA")
	g:fillBox(-1, 8, -1, 1, 8, 1, "leafB")
	g:set(-2, 7, 1, "bloom"); g:set(2, 6, -1, "bloom"); g:set(0, 8, 1, "bloom"); g:set(-1, 6, -2, "bloom"); g:set(1, 7, 2, "bloom")
	return MagicaVoxelKit.compile(g, pal, {
		name = if isBougainvillea then "MV_BougainvilleaPlanter" else "MV_SicilianLemonPlanter",
		originCF = originCF,
		parent = parent,
		defaultCanCollide = false,
		colliderBox = { size = Vector3.new(2.8 * sc, 4.5 * sc, 2.8 * sc), offset = Vector3.new(0, 2.2 * sc, 0) },
	})
end

return MessinaVoxelBuilder
