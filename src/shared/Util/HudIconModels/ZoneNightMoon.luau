--!strict

-- Modular 3D HUD Icon: ZoneNightMoon (Solid chunky crescent moon with glowing star)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneNightMoon = {}

local ROWS = {
	"....MMMM....",
	"..MMMMMM....",
	".MMMMM......",
	".MMMM....SS.",
	".MMMM....SS.",
	".MMMMM......",
	"..MMMMMM....",
	"....MMMM....",
}

function ZoneNightMoon.build(): (Model, Vector3, number)
	local moon = IconVoxelKit.ramp(Color3.fromRGB(218, 232, 255))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		M = "moon",
		S = "star",
	}, {
		depth = 3,
		depthOf = { S = 4 },
		zOff = { S = -1 },
		rim = { moon = "moonRim" },
	})

	return IconVoxelKit.finish(g, {
		moon = { color = moon.light },
		moonRim = { color = Color3.fromRGB(132, 162, 224) },
		star = { color = Color3.fromRGB(255, 228, 98), material = Enum.Material.Neon },
	}, "HudIcon_ZoneNightMoon", IconVoxelKit.VIEW, 1.15)
end

return ZoneNightMoon
