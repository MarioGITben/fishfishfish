--!strict

-- Realistic MagicaVoxel Coral Bay Lagoon Basin Builder:
-- Carves an organic recessed cove out of `IslandMainSand`, fills it with genuine shimmering Roblox `Terrain` Water,
-- adds stepped wet-sand shorelines, coastal limestone boulders, submerged coral reefs, glowing pearl clam with bubbles,
-- and timber overhang fishing decks while preserving `CalmLagoonWater` as an invisible `FishingArea` query volume.

local CollectionService = game:GetService("CollectionService")

local CoralLagoonBasin = {}

-- Exact IslandMainSand footprint: X [-236, -64], Z [641, 723], Y [-0.4, 4.0]
local SAND_COLOR = Color3.fromRGB(238, 214, 152)
local WET_SAND_COLOR = Color3.fromRGB(204, 178, 114)
local SEABED_SAND_COLOR = Color3.fromRGB(192, 168, 108)
local ROCK_DARK = Color3.fromRGB(114, 122, 134)
local ROCK_LIGHT = Color3.fromRGB(148, 156, 168)
local WOOD_PLANK = Color3.fromRGB(142, 94, 52)
local WOOD_POST = Color3.fromRGB(102, 66, 36)

local LAGOON_MIN_X = -100
local LAGOON_MAX_X = -70
local LAGOON_MIN_Z = 657
local LAGOON_MAX_Z = 699
local LAGOON_CX = (LAGOON_MIN_X + LAGOON_MAX_X) * 0.5 -- -85
local LAGOON_CZ = (LAGOON_MIN_Z + LAGOON_MAX_Z) * 0.5 -- 678
local WATER_SURFACE_Y = 3.40

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	color: Color3,
	material: Enum.Material,
	collidable: boolean,
	queryable: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = collidable
	p.CanQuery = if queryable ~= nil then queryable else collidable
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function buildBoulders(folder: Folder)
	local boulders = {
		-- NW cove rocks
		{ pos = Vector3.new(-98.8, 3.6, 658.4), size = Vector3.new(4.2, 2.2, 3.8), col = ROCK_DARK, rot = 12 },
		{ pos = Vector3.new(-96.2, 3.2, 657.8), size = Vector3.new(2.8, 1.5, 2.6), col = ROCK_LIGHT, rot = -18 },
		-- NE cove rocks (south of CoralLighthouse)
		{ pos = Vector3.new(-71.2, 3.6, 658.2), size = Vector3.new(3.8, 2.1, 3.4), col = ROCK_DARK, rot = -15 },
		{ pos = Vector3.new(-73.8, 3.1, 657.7), size = Vector3.new(2.4, 1.4, 2.2), col = ROCK_LIGHT, rot = 22 },
		-- SW cove rocks
		{ pos = Vector3.new(-98.6, 3.6, 697.6), size = Vector3.new(4.0, 2.2, 3.6), col = ROCK_LIGHT, rot = -20 },
		{ pos = Vector3.new(-96.0, 3.0, 698.2), size = Vector3.new(2.5, 1.3, 2.4), col = ROCK_DARK, rot = 14 },
		-- SE cove rocks
		{ pos = Vector3.new(-71.4, 3.6, 697.5), size = Vector3.new(3.6, 2.0, 3.4), col = ROCK_DARK, rot = 18 },
		-- West shore stepping pebbles
		{ pos = Vector3.new(-99.4, 3.5, 673.0), size = Vector3.new(2.2, 1.2, 3.4), col = ROCK_LIGHT, rot = 6 },
		{ pos = Vector3.new(-99.2, 3.4, 683.5), size = Vector3.new(2.4, 1.1, 2.8), col = ROCK_DARK, rot = -9 },
	}
	for i, b in ipairs(boulders) do
		local p = makePart(folder, "LagoonRock_" .. tostring(i), b.size, b.pos, b.col, Enum.Material.SmoothPlastic, false, false)
		p.CFrame = CFrame.new(b.pos) * CFrame.Angles(0, math.rad(b.rot), 0)
	end
end

local function buildSubmergedReef(folder: Folder)
	local reefSpecs = {
		{ x = -93.5, z = 665.0, col = Color3.fromRGB(255, 110, 146), tip = Color3.fromRGB(255, 178, 206), h = 2.0 },
		{ x = -77.5, z = 667.5, col = Color3.fromRGB(64, 212, 198), tip = Color3.fromRGB(142, 248, 236), h = 2.2 },
		{ x = -92.0, z = 689.5, col = Color3.fromRGB(246, 174, 62), tip = Color3.fromRGB(255, 222, 132), h = 1.9 },
		{ x = -77.0, z = 688.0, col = Color3.fromRGB(168, 120, 246), tip = Color3.fromRGB(218, 186, 255), h = 2.1 },
		{ x = -84.0, z = 663.0, col = Color3.fromRGB(92, 224, 142), tip = Color3.fromRGB(168, 255, 196), h = 1.7 },
		{ x = -82.5, z = 692.5, col = Color3.fromRGB(255, 126, 98), tip = Color3.fromRGB(255, 192, 168), h = 1.8 },
	}
	for i, sp in ipairs(reefSpecs) do
		-- Base coral mound
		makePart(
			folder,
			"ReefCoralBase_" .. tostring(i),
			Vector3.new(2.2, 0.7, 2.2),
			Vector3.new(sp.x, 0.75, sp.z),
			sp.col,
			Enum.Material.SmoothPlastic,
			false,
			false
		)
		-- Two branching stalks + soft glowing tip
		makePart(
			folder,
			"ReefCoralStalkA_" .. tostring(i),
			Vector3.new(0.65, sp.h, 0.65),
			Vector3.new(sp.x - 0.45, 0.75 + sp.h * 0.5, sp.z - 0.3),
			sp.col,
			Enum.Material.SmoothPlastic,
			false,
			false
		)
		makePart(
			folder,
			"ReefCoralStalkB_" .. tostring(i),
			Vector3.new(0.6, sp.h * 0.78, 0.6),
			Vector3.new(sp.x + 0.5, 0.75 + sp.h * 0.39, sp.z + 0.35),
			sp.col,
			Enum.Material.SmoothPlastic,
			false,
			false
		)
		makePart(
			folder,
			"ReefCoralGlow_" .. tostring(i),
			Vector3.new(0.5, 0.38, 0.5),
			Vector3.new(sp.x - 0.45, 0.75 + sp.h + 0.19, sp.z - 0.3),
			sp.tip,
			Enum.Material.Neon,
			false,
			false
		)
	end

	-- Giant Pearl Clam on center seabed with gentle rising bubbles
	local clamX, clamZ = -86.0, 678.0
	makePart(folder, "PearlClamBottom", Vector3.new(3.2, 0.7, 2.8), Vector3.new(clamX, 0.75, clamZ), Color3.fromRGB(234, 224, 240), Enum.Material.SmoothPlastic, false, false)
	local topShell = makePart(folder, "PearlClamTop", Vector3.new(3.1, 0.55, 2.5), Vector3.new(clamX, 1.65, clamZ - 1.1), Color3.fromRGB(224, 210, 234), Enum.Material.SmoothPlastic, false, false)
	topShell.CFrame = CFrame.new(clamX, 1.65, clamZ - 1.1) * CFrame.Angles(math.rad(-38), 0, 0)
	local pearl = makePart(folder, "LagoonGiantPearl", Vector3.new(0.95, 0.95, 0.95), Vector3.new(clamX, 1.25, clamZ + 0.15), Color3.fromRGB(255, 246, 232), Enum.Material.Neon, false, false)

	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "ClamBubbles"
	bubbles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(214, 248, 255))
	bubbles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	bubbles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(1, 0.32),
	})
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Speed = NumberRange.new(1.5, 2.2)
	bubbles.Lifetime = NumberRange.new(1.1, 1.6)
	bubbles.SpreadAngle = Vector2.new(12, 12)
	bubbles.Rate = 3
	bubbles.Parent = pearl

	-- Two budgeted underwater turquoise caustic PointLights so the lagoon shimmers day & night
	for idx, pz in ipairs({ 669, 687 }) do
		local anchor = makePart(folder, "LagoonCausticLight_" .. tostring(idx), Vector3.new(0.4, 0.4, 0.4), Vector3.new(LAGOON_CX, 2.0, pz), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false)
		anchor.Transparency = 1
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(72, 224, 240)
		pl.Range = 28
		pl.Brightness = 1.05
		pl.Shadows = false
		pl.Parent = anchor
	end
end

local function buildOverhangDecks(folder: Folder)
	-- Two rustic timber fishing ledges along the eastern lagoon edge (matching CoralSpot_5 at Z=664 and CoralSpot_6 at Z=692)
	for idx, dz in ipairs({ 664, 692 }) do
		makePart(folder, "LagoonDeck_" .. tostring(idx), Vector3.new(5.6, 0.45, 5.2), Vector3.new(-71.2, 4.06, dz), WOOD_PLANK, Enum.Material.WoodPlanks, true, true)
		makePart(folder, "LagoonDeckPostA_" .. tostring(idx), Vector3.new(0.65, 4.4, 0.65), Vector3.new(-73.5, 2.1, dz - 2.1), WOOD_POST, Enum.Material.Wood, false, false)
		makePart(folder, "LagoonDeckPostB_" .. tostring(idx), Vector3.new(0.65, 4.4, 0.65), Vector3.new(-73.5, 2.1, dz + 2.1), WOOD_POST, Enum.Material.Wood, false, false)
	end
end

function CoralLagoonBasin.ensure(island: Model)
	if island:FindFirstChild("CoralLagoonBasin") then
		return
	end

	-- 1. Replace flat IslandMainSand (X[-236,-64], Z[641,723], Y[-0.4,4.0]) with 4 cleanly cut non-overlapping sand slabs
	local mainSand = island:FindFirstChild("IslandMainSand")
	local sandCol = if mainSand and mainSand:IsA("BasePart") then mainSand.Color else SAND_COLOR
	if mainSand then
		mainSand:Destroy()
	end

	local sandFolder = Instance.new("Folder")
	sandFolder.Name = "CoralLagoonBasin"
	sandFolder.Parent = island

	-- West Sand [-236, -100] x [641, 723]
	makePart(sandFolder, "IslandSand_West", Vector3.new(136, 4.4, 82), Vector3.new(-168, 1.8, 682), sandCol, Enum.Material.Sand, true, true)
	-- East Sand [-70, -64] x [641, 723]
	makePart(sandFolder, "IslandSand_East", Vector3.new(6, 4.4, 82), Vector3.new(-67, 1.8, 682), sandCol, Enum.Material.Sand, true, true)
	-- North Sand [-100, -70] x [641, 657]
	makePart(sandFolder, "IslandSand_North", Vector3.new(30, 4.4, 16), Vector3.new(-85, 1.8, 649), sandCol, Enum.Material.Sand, true, true)
	-- South Sand [-100, -70] x [699, 723]
	makePart(sandFolder, "IslandSand_South", Vector3.new(30, 4.4, 24), Vector3.new(-85, 1.8, 711), sandCol, Enum.Material.Sand, true, true)

	-- 2. Recessed Seabed Floor (Y = -0.6 .. 0.4)
	makePart(sandFolder, "LagoonSeabedFloor", Vector3.new(36, 1.0, 48), Vector3.new(LAGOON_CX, -0.1, LAGOON_CZ), SEABED_SAND_COLOR, Enum.Material.Sand, true, true)

	-- 3. Stepped Wet-Sand Shoreline Rim & Underwater Terraces (0 Z-fighting via clear Y separation)
	makePart(sandFolder, "LagoonShelf_N", Vector3.new(30.4, 0.7, 2.2), Vector3.new(LAGOON_CX, 3.2, LAGOON_MIN_Z + 1.0), WET_SAND_COLOR, Enum.Material.Sand, false, false)
	makePart(sandFolder, "LagoonShelf_S", Vector3.new(30.4, 0.7, 2.2), Vector3.new(LAGOON_CX, 3.2, LAGOON_MAX_Z - 1.0), WET_SAND_COLOR, Enum.Material.Sand, false, false)
	makePart(sandFolder, "LagoonShelf_W", Vector3.new(2.2, 0.7, 42.4), Vector3.new(LAGOON_MIN_X + 1.0, 3.2, LAGOON_CZ), WET_SAND_COLOR, Enum.Material.Sand, false, false)
	makePart(sandFolder, "LagoonShelf_E", Vector3.new(2.2, 0.7, 42.4), Vector3.new(LAGOON_MAX_X - 1.0, 3.2, LAGOON_CZ), WET_SAND_COLOR, Enum.Material.Sand, false, false)

	makePart(sandFolder, "LagoonStep_N", Vector3.new(26.2, 1.2, 3.6), Vector3.new(LAGOON_CX, 1.0, LAGOON_MIN_Z + 2.4), SEABED_SAND_COLOR, Enum.Material.Sand, true, false)
	makePart(sandFolder, "LagoonStep_S", Vector3.new(26.2, 1.2, 3.6), Vector3.new(LAGOON_CX, 1.0, LAGOON_MAX_Z - 2.4), SEABED_SAND_COLOR, Enum.Material.Sand, true, false)
	makePart(sandFolder, "LagoonStep_W", Vector3.new(3.6, 1.2, 38.2), Vector3.new(LAGOON_MIN_X + 2.4, 1.0, LAGOON_CZ), SEABED_SAND_COLOR, Enum.Material.Sand, true, false)
	makePart(sandFolder, "LagoonStep_E", Vector3.new(3.6, 1.2, 38.2), Vector3.new(LAGOON_MAX_X - 2.4, 1.0, LAGOON_CZ), SEABED_SAND_COLOR, Enum.Material.Sand, true, false)

	-- 4. Fill recessed basin with genuine shimmering Roblox Terrain Water
	workspace.Terrain:FillBlock(
		CFrame.new(LAGOON_CX, 1.85, LAGOON_CZ),
		Vector3.new(31.2, 3.1, 43.2),
		Enum.Material.Water
	)

	-- 5. Keep CalmLagoonWater as an invisible FishingArea query plane for WaterCheck + Trawler +15% bonus
	local lagoonPlane = island:FindFirstChild("CalmLagoonWater")
	if not (lagoonPlane and lagoonPlane:IsA("BasePart")) then
		lagoonPlane = makePart(island, "CalmLagoonWater", Vector3.new(30, 0.25, 42), Vector3.new(LAGOON_CX, WATER_SURFACE_Y - 0.02, LAGOON_CZ), Color3.fromRGB(26, 148, 198), Enum.Material.SmoothPlastic, false, true)
	else
		lagoonPlane.Size = Vector3.new(30, 0.25, 42)
		lagoonPlane.Position = Vector3.new(LAGOON_CX, WATER_SURFACE_Y - 0.02, LAGOON_CZ)
	end
	if lagoonPlane and lagoonPlane:IsA("BasePart") then
		lagoonPlane.Transparency = 1
		lagoonPlane.CanCollide = false
		lagoonPlane.CanQuery = true
		lagoonPlane.CanTouch = false
		lagoonPlane.CastShadow = false
		if not CollectionService:HasTag(lagoonPlane, "FishingArea") then
			CollectionService:AddTag(lagoonPlane, "FishingArea")
		end
	end

	-- 6. Coastal rocks, submerged coral reef, giant pearl clam & timber fishing decks
	buildBoulders(sandFolder)
	buildSubmergedReef(sandFolder)
	buildOverhangDecks(sandFolder)
end

return CoralLagoonBasin
