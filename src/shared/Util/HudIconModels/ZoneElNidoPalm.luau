--!strict

-- Modular 3D HUD Icon: ZoneElNidoPalm (Limestone Karst Peak & Turquoise Lagoon Emblem for El Nido Islands)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneElNidoPalm = {}

local ROWS = {
	".....LL.....",
	"...LLLLLL...",
	"....KKKK....",
	"...KKSSKK...",
	"..KKSKKSSK..",
	".KKSSKKSSKK.",
	".WWWWWWWWWW.",
	".TTTTTTTTTT.",
}

function ZoneElNidoPalm.build(): (Model, Vector3, number)
	local leaf = IconVoxelKit.ramp(Color3.fromRGB(56, 206, 134))
	local karst = IconVoxelKit.ramp(Color3.fromRGB(132, 146, 144))
	local lagoon = IconVoxelKit.ramp(Color3.fromRGB(48, 224, 210))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		L = "canopy",
		K = "rock",
		S = "rockShade",
		W = "foam",
		T = "water",
	}, {
		depth = 3,
		depthOf = { K = 4, W = 4 },
		zOff = { W = -1 },
	})

	return IconVoxelKit.finish(g, {
		canopy = { color = leaf.base },
		rock = { color = karst.light },
		rockShade = { color = karst.dark },
		foam = { color = lagoon.glint, material = Enum.Material.Neon },
		water = { color = lagoon.base },
	}, "HudIcon_ZoneElNidoPalm", IconVoxelKit.VIEW, 1.15)
end

return ZoneElNidoPalm
