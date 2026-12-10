--!strict

-- Modular 3D HUD Icon: Bag (Harbor leather satchel/backpack with flap, brass buckle & straps)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Bag = {}

local ROWS = {
	"....HHHH....",
	"...H....H...",
	"..FFFFFFFF..",
	".FFFFFFFFFF.",
	".FFFBBBBFFF.",
	".LLLLLLLLLL.",
	".LLPPPPPPPL.",
	".LLPPPPPPPL.",
	".LLLLLLLLLL.",
	"..LLLLLLLL..",
}

function Bag.build(): (Model, Vector3, number)
	local leather = IconVoxelKit.ramp(Color3.fromRGB(192, 118, 56))
	local flap = IconVoxelKit.ramp(Color3.fromRGB(142, 82, 38))
	local cream = IconVoxelKit.ramp(Color3.fromRGB(244, 230, 198))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		H = "strap",
		F = "flap",
		B = "buckle",
		L = "body",
		P = "pocket",
	}, {
		depth = 3,
		depthOf = { H = 2, B = 4, P = 4 },
		zOff = { B = -1, P = -1 },
		rim = { body = "bodyRim", flap = "flapRim" },
	})

	return IconVoxelKit.finish(g, {
		strap = { color = cream.dark },
		flap = { color = flap.base },
		flapRim = { color = flap.dark },
		buckle = { color = Color3.fromRGB(255, 208, 60), material = Enum.Material.Neon },
		body = { color = leather.base },
		bodyRim = { color = leather.dark },
		pocket = { color = cream.base },
	}, "HudIcon_Bag")
end

return Bag
