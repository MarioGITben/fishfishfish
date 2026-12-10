--!strict

-- Modular 3D HUD Icon: GraphicIsland (Sand island with palm tree & sun pip on a water tile)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local GraphicIsland = {}

local ROWS = {
	".........SS.",
	"...LLLLL.SS.",
	"..LL.L.LL...",
	".L...T...L..",
	".....T......",
	".....T......",
	"..DDDDDDDD..",
	".DDDDDDDDDD.",
	"WWWWWWWWWWWW",
}

function GraphicIsland.build(): (Model, Vector3, number)
	local palm = IconVoxelKit.ramp(Color3.fromRGB(64, 188, 86))
	local sand = IconVoxelKit.ramp(Color3.fromRGB(238, 206, 134))
	local water = IconVoxelKit.ramp(Color3.fromRGB(52, 168, 232))
	local trunk = IconVoxelKit.ramp(Color3.fromRGB(142, 86, 46))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		S = "sun",
		L = "leaf",
		T = "trunk",
		D = "sand",
		W = "water",
	}, {
		depth = 3,
		depthOf = { S = 2, L = 2, T = 2 },
		zOff = { L = -1, T = -1 },
		rim = { leaf = "leafRim", sand = "sandRim", water = "waterRim" },
	})

	return IconVoxelKit.finish(g, {
		sun = { color = Color3.fromRGB(255, 224, 78), material = Enum.Material.Neon },
		leaf = { color = palm.base },
		leafRim = { color = palm.dark },
		trunk = { color = trunk.base },
		sand = { color = sand.base },
		sandRim = { color = sand.dark },
		water = { color = water.base },
		waterRim = { color = water.dark },
	}, "HudIcon_GraphicIsland")
end

return GraphicIsland
