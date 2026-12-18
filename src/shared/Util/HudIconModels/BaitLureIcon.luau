--!strict

-- Modular 3D HUD Icon: BaitLureIcon (Chunky voxel fishing lure & brass hook)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local BaitLureIcon = {}

local ROWS = {
	"....GG....",
	"....GG....",
	"...CCCC...",
	"..CCWWCC..",
	"..CCEECC..",
	"..CCCCCC..",
	"...CCCC...",
	"....GG....",
	"...G..G...",
	"....GG....",
}

function BaitLureIcon.build(): (Model, Vector3, number)
	local body = IconVoxelKit.ramp(Color3.fromRGB(246, 126, 72))
	local stripe = IconVoxelKit.ramp(Color3.fromRGB(255, 224, 118))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(238, 194, 68))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		C = "body",
		W = "stripe",
		E = "eye",
		G = "gold",
	}, {
		depth = 3,
		depthOf = { C = 4, W = 4, E = 4 },
		zOff = { E = -1 },
		rim = { body = "bodyRim", stripe = "stripeRim", gold = "goldRim" },
	})

	return IconVoxelKit.finish(g, {
		body = { color = body.base },
		bodyRim = { color = body.dark },
		stripe = { color = stripe.light, material = Enum.Material.Neon },
		stripeRim = { color = stripe.base },
		eye = { color = Color3.fromRGB(26, 36, 52) },
		gold = { color = gold.base, material = Enum.Material.Metal },
		goldRim = { color = gold.dark, material = Enum.Material.Metal },
	}, "HudIcon_BaitLureIcon")
end

return BaitLureIcon
