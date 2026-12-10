--!strict

-- Modular 3D HUD Icon: TravelMap (Folded parchment map with dotted path & red X)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local TravelMap = {}

local ROWS = {
	"..PPP..PPP..",
	".PPPPPPPPP..",
	".PP.P..PXP..",
	".PPD..PPXP..",
	".PPP.DPPP...",
	".PP.D.PP....",
	".PPDDDDPPPP.",
	".PPPPPPPPPP.",
	"..PPP..PPP..",
}

function TravelMap.build(): (Model, Vector3, number)
	local paper = IconVoxelKit.ramp(Color3.fromRGB(244, 224, 178))
	local red = IconVoxelKit.ramp(Color3.fromRGB(232, 62, 58))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		P = "paper",
		D = "path",
		X = "mark",
	}, {
		depth = 2,
		depthOf = { X = 3, D = 3 },
		zOff = { X = -1 },
		rim = { paper = "paperRim" },
	})

	return IconVoxelKit.finish(g, {
		paper = { color = paper.base },
		paperRim = { color = paper.dark },
		path = { color = Color3.fromRGB(58, 138, 214) },
		mark = { color = red.base, material = Enum.Material.Neon },
	}, "HudIcon_TravelMap")
end

return TravelMap
