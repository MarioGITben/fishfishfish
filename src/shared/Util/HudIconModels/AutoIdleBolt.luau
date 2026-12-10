--!strict

-- Modular 3D HUD Icon: AutoIdleBolt (Chunky yellow lightning bolt with orange rim & Neon core)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local AutoIdleBolt = {}

local ROWS = {
	".....OOOO..",
	"....OOYYO..",
	"...OOYYO...",
	"..OOYYO....",
	".OOYYYYOOO.",
	"..OOOOYYOO.",
	"....OOYYO..",
	"...OOYYO...",
	"..OOYO.....",
	".OOO.......",
}

function AutoIdleBolt.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 198, 44))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		O = "outer",
		Y = "core",
	}, {
		depth = 2,
		depthOf = { Y = 3 },
		zOff = { Y = -1 },
		rim = { outer = "rim" },
	})

	return IconVoxelKit.finish(g, {
		outer = { color = gold.base },
		rim = { color = Color3.fromRGB(218, 112, 24) },
		core = { color = gold.glint, material = Enum.Material.Neon },
	}, "HudIcon_AutoIdleBolt")
end

return AutoIdleBolt
