--!strict

-- Modular 3D HUD Icon: WarningTriangle (Golden-Amber Caution Triangle with Dark Rim & Exclamation)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local WarningTriangle = {}

local ROWS = {
	".....OO.....",
	"....OYYO....",
	"....OYYO....",
	"...OYYYYO...",
	"...OYEEYO...",
	"..OYYEEYYO..",
	"..OYYEEYYO..",
	".OYYYEEYYYO.",
	".OYYYYYYYYO.",
	"OYYYYEEYYYYO",
	"OYYYYYYYYYYO",
	"OOOOOOOOOOOO",
}

function WarningTriangle.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(246, 186, 48))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		O = "rim",
		Y = "face",
		E = "exclaim",
	}, {
		depth = 2,
		depthOf = { O = 3, E = 3 },
		zOff = { O = -1, E = -1 },
	})

	return IconVoxelKit.finish(g, {
		rim = { color = Color3.fromRGB(168, 92, 18) },
		face = { color = gold.base },
		exclaim = { color = Color3.fromRGB(28, 22, 18) },
	}, "HudIcon_WarningTriangle")
end

return WarningTriangle
