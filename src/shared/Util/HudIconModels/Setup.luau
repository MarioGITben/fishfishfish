--!strict

-- Modular 3D HUD Icon: Setup (Grey cog wheel with dark hub hole)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Setup = {}

local ROWS = {
	"....SSSS....",
	".SS.SSSS.SS.",
	".SSSSSSSSSS.",
	"..SSDDDDSS..",
	"SSSSD..DSSSS",
	"SSSSD..DSSSS",
	"..SSDDDDSS..",
	".SSSSSSSSSS.",
	".SS.SSSS.SS.",
	"....SSSS....",
}

function Setup.build(): (Model, Vector3, number)
	local steel = IconVoxelKit.ramp(Color3.fromRGB(178, 194, 214))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		S = "steel",
		D = "hub",
	}, {
		depth = 2,
		depthOf = { S = 2, D = 3 },
		rim = { steel = "rim" },
	})

	return IconVoxelKit.finish(g, {
		steel = { color = steel.base },
		rim = { color = steel.dark },
		hub = { color = Color3.fromRGB(48, 58, 76) },
	}, "HudIcon_Setup")
end

return Setup
