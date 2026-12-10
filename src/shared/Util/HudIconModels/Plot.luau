--!strict

-- Modular 3D HUD Icon: Plot (Little harbor house with red roof, door & window on a grass tile)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Plot = {}

local ROWS = {
	".....RR.....",
	"...RRRRRR...",
	"..RRRRRRRR..",
	".RRRRRRRRRR.",
	"..WWWWWWWW..",
	"..WWYWWDDW..",
	"..WWYWWDDW..",
	"..WWWWWWWW..",
	"GGGGGGGGGGGG",
}

function Plot.build(): (Model, Vector3, number)
	local roof = IconVoxelKit.ramp(Color3.fromRGB(224, 64, 58))
	local wall = IconVoxelKit.ramp(Color3.fromRGB(246, 236, 212))
	local grass = IconVoxelKit.ramp(Color3.fromRGB(76, 192, 92))
	local wood = IconVoxelKit.ramp(Color3.fromRGB(132, 78, 42))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		R = "roof",
		W = "wall",
		Y = "window",
		D = "door",
		G = "grass",
	}, {
		depth = 3,
		depthOf = { R = 4, Y = 4, D = 4, G = 4 },
		zOff = { R = -1 },
		rim = { roof = "roofRim", wall = "wallRim", grass = "grassRim" },
	})

	return IconVoxelKit.finish(g, {
		roof = { color = roof.base },
		roofRim = { color = roof.dark },
		wall = { color = wall.base },
		wallRim = { color = wall.dark },
		window = { color = Color3.fromRGB(255, 224, 112), material = Enum.Material.Neon },
		door = { color = wood.base },
		grass = { color = grass.base },
		grassRim = { color = grass.dark },
	}, "HudIcon_Plot")
end

return Plot
