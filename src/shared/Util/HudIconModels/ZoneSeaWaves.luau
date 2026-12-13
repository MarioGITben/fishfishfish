--!strict

-- Modular 3D HUD Icon: ZoneSeaWaves (Layered curling ocean wave crest with glowing foam tip)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneSeaWaves = {}

local ROWS = {
	"....FFFFF...",
	"..FFBBBBBF..",
	".FBBBBBBBF..",
	".BBBB...F...",
	".BBBB.......",
	"BBBBBBBBBB..",
	"DDDDDDDDDDDD",
	"DDDDDDDDDDDD",
}

function ZoneSeaWaves.build(): (Model, Vector3, number)
	local sea = IconVoxelKit.ramp(Color3.fromRGB(42, 168, 232))
	local deep = IconVoxelKit.ramp(Color3.fromRGB(24, 108, 186))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		F = "foam",
		B = "crest",
		D = "deep",
	}, {
		depth = 3,
		depthOf = { F = 4 },
		zOff = { F = -1 },
		rim = { crest = "crestRim", deep = "deepRim" },
	})

	return IconVoxelKit.finish(g, {
		foam = { color = Color3.fromRGB(232, 250, 255), material = Enum.Material.Neon },
		crest = { color = sea.base },
		crestRim = { color = sea.dark },
		deep = { color = deep.base },
		deepRim = { color = deep.dark },
	}, "HudIcon_ZoneSeaWaves", IconVoxelKit.VIEW, 1.15)
end

return ZoneSeaWaves
