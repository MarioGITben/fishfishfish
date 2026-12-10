--!strict

-- Modular 3D HUD Icon: SoundSpeaker (Grey speaker cone with 2 white/cyan sound wave arcs)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local SoundSpeaker = {}

local ROWS = {
	".....CC...WW",
	"....CCC....W",
	"...CCCC.W..W",
	".BBCCCC..W.W",
	".BBCCCC..W.W",
	".BBCCCC.W..W",
	"...CCCC....W",
	"....CCC...WW",
	".....CC.....",
}

function SoundSpeaker.build(): (Model, Vector3, number)
	local steel = IconVoxelKit.ramp(Color3.fromRGB(168, 186, 210))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		B = "box",
		C = "cone",
		W = "wave",
	}, {
		depth = 3,
		depthOf = { W = 2 },
		zOff = { W = -1 },
		rim = { box = "rim", cone = "rim" },
	})

	return IconVoxelKit.finish(g, {
		box = { color = steel.base },
		cone = { color = steel.light },
		rim = { color = steel.dark },
		wave = { color = Color3.fromRGB(112, 232, 255), material = Enum.Material.Neon },
	}, "HudIcon_SoundSpeaker")
end

return SoundSpeaker
