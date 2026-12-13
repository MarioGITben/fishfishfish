--!strict

-- Modular 3D HUD Icon: ZoneAllFish (Golden-coral tropical fish with Neon eye — high contrast on both Navy & Cyan tabs)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneAllFish = {}

local ROWS = {
	".....FFF....",
	"...FFRRRR...",
	".TTBBBBBB...",
	"TTBBBBBBBE..",
	"TTBBBBBBBB..",
	".TTBBBBBB...",
	"...BBBBBB...",
	".....FF.....",
}

function ZoneAllFish.build(): (Model, Vector3, number)
	local body = IconVoxelKit.ramp(Color3.fromRGB(255, 148, 52))
	local fin = IconVoxelKit.ramp(Color3.fromRGB(255, 212, 64))
	local tail = IconVoxelKit.ramp(Color3.fromRGB(238, 72, 108))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		B = "body",
		F = "fin",
		R = "stripe",
		T = "tail",
		E = "eye",
	}, {
		depth = 3,
		depthOf = { F = 2, T = 2, E = 4 },
		zOff = { E = -1 },
		rim = { body = "bodyRim", tail = "tailRim" },
	})

	return IconVoxelKit.finish(g, {
		body = { color = body.base },
		bodyRim = { color = body.dark },
		fin = { color = fin.base },
		stripe = { color = Color3.fromRGB(255, 232, 118), material = Enum.Material.Neon },
		tail = { color = tail.base },
		tailRim = { color = tail.dark },
		eye = { color = Color3.fromRGB(248, 252, 255), material = Enum.Material.Neon },
	}, "HudIcon_ZoneAllFish", IconVoxelKit.VIEW, 1.15)
end

return ZoneAllFish
