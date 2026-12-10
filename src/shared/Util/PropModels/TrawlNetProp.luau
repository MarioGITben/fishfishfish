--!strict

-- Modular 3D Prop: TrawlNetProp (MagicaVoxel Edition)
-- Handcrafted floating wooden & teal mesh trawl cage with woven voxel lattice and golden floats
-- (matching Reference #3). Zero Studs surfaces, non-collidable, CastShadow = false.

local MagicaVoxelKit = require(script.Parent.Parent:WaitForChild("MagicaVoxelKit"))

local TrawlNetProp = {}

local templateCache: { [string]: Model } = {}

local function buildPalette(isTrawl: boolean): MagicaVoxelKit.VoxelPalette
	return {
		wood = { color = Color3.fromRGB(168, 108, 52), material = Enum.Material.SmoothPlastic, castShadow = false },
		woodDark = { color = Color3.fromRGB(118, 72, 34), material = Enum.Material.SmoothPlastic, castShadow = false },
		mesh = {
			color = if isTrawl then Color3.fromRGB(54, 198, 224) else Color3.fromRGB(236, 152, 66),
			material = Enum.Material.SmoothPlastic,
			castShadow = false,
		},
		floatGold = { color = Color3.fromRGB(255, 214, 58), material = Enum.Material.Neon, castShadow = false },
	}
end

local function getTemplate(netId: string): Model
	local cached = templateCache[netId]
	if cached then
		return cached
	end

	local isTrawl = (netId == "HarborTrawlNet")
	local g = MagicaVoxelKit.createGrid(0.20)

	-- Wooden rim frame (top & bottom squares)
	for i = -5, 5 do
		g:set(i, 4, -4, "wood")
		g:set(i, 4, 4, "wood")
		g:set(i, -4, -4, "woodDark")
		g:set(i, -4, 4, "woodDark")
	end
	for k = -4, 4 do
		g:set(-5, 4, k, "wood")
		g:set(5, 4, k, "wood")
		g:set(-5, -4, k, "woodDark")
		g:set(5, -4, k, "woodDark")
	end

	-- Corner wooden posts & bright golden floats
	for _, cx in ipairs({ -5, 5 }) do
		for _, cz in ipairs({ -4, 4 }) do
			g:fillBox(cx, -4, cz, cx, 4, cz, "woodDark")
			g:fillBox(cx, 5, cz, cx, 5, cz, "floatGold")
		end
	end
	g:set(0, 5, -4, "floatGold")
	g:set(0, 5, 4, "floatGold")

	-- Woven voxel lattice on 4 sides + bottom
	for x = -4, 4, 2 do
		for y = -3, 3, 2 do
			g:set(x, y, -4, "mesh")
			g:set(x, y, 4, "mesh")
		end
	end
	for z = -3, 3, 2 do
		for y = -3, 3, 2 do
			g:set(-5, y, z, "mesh")
			g:set(5, y, z, "mesh")
		end
	end
	for x = -4, 4, 2 do
		for z = -3, 3, 2 do
			g:set(x, -4, z, "mesh")
		end
	end

	local built = MagicaVoxelKit.compile(g, buildPalette(isTrawl), {
		name = "TrawlNetProp_" .. netId,
		originCF = CFrame.new(0, 0, 0),
		defaultCanCollide = false,
		defaultCanQuery = false,
	})
	templateCache[netId] = built
	return built
end

function TrawlNetProp.build(netId: string?): Model
	return getTemplate(netId or "HarborTrawlNet"):Clone()
end

return TrawlNetProp
