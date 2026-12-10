--!strict

-- Modular 3D HUD Icon: GearToolbox (Red metal toolbox with grey handle & brass latch)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local GearToolbox = {}

local ROWS = {
	"....HHHH....",
	"...H....H...",
	".TTTTTTTTTT.",
	"TTTTTTTTTTTT",
	"RRRRRLLRRRRR",
	"RRRRRLLRRRRR",
	"RRRRRRRRRRRR",
	"RRRRRRRRRRRR",
	".RRRRRRRRRR.",
}

function GearToolbox.build(): (Model, Vector3, number)
	local red = IconVoxelKit.ramp(Color3.fromRGB(224, 58, 54))
	local steel = IconVoxelKit.ramp(Color3.fromRGB(186, 198, 214))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		H = "handle",
		T = "lid",
		R = "body",
		L = "latch",
	}, {
		depth = 3,
		depthOf = { H = 2, L = 4 },
		zOff = { L = -1 },
		rim = { body = "rim", lid = "lidRim" },
	})

	return IconVoxelKit.finish(g, {
		handle = { color = steel.base },
		lid = { color = red.light },
		lidRim = { color = red.dark },
		body = { color = red.base },
		rim = { color = red.dark },
		latch = { color = Color3.fromRGB(255, 208, 56), material = Enum.Material.Neon },
	}, "HudIcon_GearToolbox")
end

return GearToolbox
