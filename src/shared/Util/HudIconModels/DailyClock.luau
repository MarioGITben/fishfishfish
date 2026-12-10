--!strict

-- Modular 3D HUD Icon: DailyClock (Round white clock face, brass rim, 2 hands & top bell)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local DailyClock = {}

local ROWS = {
	"....BBBB....",
	"...RRRRRR...",
	"..RRWWWWWR..",
	".RRWWWHWWWR.",
	".RWWWWHWWWR.",
	".RWWWWHHHWR.",
	".RRWWWWWWWR.",
	"..RRWWWWWR..",
	"...RRRRRR...",
}

function DailyClock.build(): (Model, Vector3, number)
	local brass = IconVoxelKit.ramp(Color3.fromRGB(246, 194, 52))
	local face = IconVoxelKit.ramp(Color3.fromRGB(248, 246, 238))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		B = "bell",
		R = "rim",
		W = "face",
		H = "hand",
	}, {
		depth = 2,
		depthOf = { R = 3, H = 3 },
		zOff = { R = -1, H = -1 },
		rim = { rim = "rimDark" },
	})

	return IconVoxelKit.finish(g, {
		bell = { color = Color3.fromRGB(232, 68, 62) },
		rim = { color = brass.base },
		rimDark = { color = brass.dark },
		face = { color = face.base },
		hand = { color = Color3.fromRGB(32, 42, 62) },
	}, "HudIcon_DailyClock")
end

return DailyClock
