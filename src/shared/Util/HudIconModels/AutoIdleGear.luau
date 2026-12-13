--!strict

-- Modular 3D HUD Icon: AutoIdleGear (Chunky brass cog with dark hub & Neon yellow lightning bolt, <= 48 parts)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local AutoIdleGear = {}

local ROWS = {
	"....CCCC....",
	"..C.CCCC.C..",
	"..CCCCCCCC..",
	".CCCGGGGCCC.",
	"CCCGGGBGCCCC",
	"CCCGGBBBGCCC",
	"CCCCGBGGCCCC",
	".CCCGGGGCCC.",
	"..CCCCCCCC..",
	"..C.CCCC.C..",
	"....CCCC....",
}

function AutoIdleGear.build(): (Model, Vector3, number)
	local brass = IconVoxelKit.ramp(Color3.fromRGB(238, 182, 54))
	local hub = IconVoxelKit.ramp(Color3.fromRGB(28, 42, 66))
	local bolt = IconVoxelKit.ramp(Color3.fromRGB(255, 224, 68))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		C = "cog",
		G = "hub",
		B = "bolt",
	}, {
		depth = 3,
		depthOf = { G = 2, B = 4 },
		zOff = { B = -1 },
		rim = { cog = "cogRim" },
	})

	return IconVoxelKit.finish(g, {
		cog = { color = brass.base },
		cogRim = { color = brass.dark },
		hub = { color = hub.dark },
		bolt = { color = bolt.glint, material = Enum.Material.Neon },
	}, "HudIcon_AutoIdleGear", IconVoxelKit.VIEW, 1.15)
end

return AutoIdleGear
