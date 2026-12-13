--!strict

-- Modular 3D HUD Icon: ItemsTab (Blazing brass & oak Messina Torch emblem)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ItemsTab = {}

local ROWS = {
	".....FF.....",
	"....FFFF....",
	"...FFCCFF...",
	"...FFCCFF...",
	"....FFFF....",
	"...BBBBBB...",
	"....BBBB....",
	".....WW.....",
	".....WW.....",
	".....WW.....",
	".....BB.....",
}

function ItemsTab.build(): (Model, Vector3, number)
	local wood = IconVoxelKit.ramp(Color3.fromRGB(132, 80, 44))
	local brass = IconVoxelKit.ramp(Color3.fromRGB(228, 180, 62))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		F = "flame",
		C = "core",
		B = "brass",
		W = "wood",
	}, {
		depth = 3,
		depthOf = { F = 2, C = 3, B = 4, W = 2 },
		zOff = { C = -1 },
		rim = { brass = "brassRim", wood = "woodRim" },
	})

	return IconVoxelKit.finish(g, {
		flame = { color = Color3.fromRGB(255, 134, 34), material = Enum.Material.Neon },
		core = { color = Color3.fromRGB(255, 242, 168), material = Enum.Material.Neon },
		brass = { color = brass.base },
		brassRim = { color = brass.dark },
		wood = { color = wood.base },
		woodRim = { color = wood.dark },
	}, "HudIcon_ItemsTab")
end

return ItemsTab
