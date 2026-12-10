--!strict

-- Modular 3D HUD Icon: RodTab (Diagonal wood rod with brass reel, line & bobber)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local RodTab = {}

local ROWS = {
	"..........TT",
	".........TT.",
	"........WW..",
	".......W.L..",
	"......W..L..",
	".....W...L..",
	"....W....L..",
	"...WR...BB..",
	"..WRR...RR..",
	".GG.....WW..",
	"GG..........",
	"G...........",
}

function RodTab.build(): (Model, Vector3, number)
	local wood = IconVoxelKit.ramp(Color3.fromRGB(186, 118, 56))
	local brass = IconVoxelKit.ramp(Color3.fromRGB(246, 198, 62))
	local red = IconVoxelKit.ramp(Color3.fromRGB(236, 68, 68))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		T = "tip",
		W = "wood",
		G = "grip",
		R = "reel",
		L = "line",
		B = "bobTop",
	}, {
		depth = 2,
		depthOf = { L = 1, R = 3 },
		zOff = { R = -1, B = -1 },
		rim = { wood = "woodRim", reel = "reelRim" },
	})
	-- Red/white bobber lower half
	g:set(4, 3, -1, "bobBot")
	g:set(5, 3, -1, "bobBot")

	return IconVoxelKit.finish(g, {
		tip = { color = brass.glint, material = Enum.Material.Neon },
		wood = { color = wood.base },
		woodRim = { color = wood.dark },
		grip = { color = Color3.fromRGB(72, 46, 28) },
		reel = { color = brass.base },
		reelRim = { color = brass.dark },
		line = { color = Color3.fromRGB(232, 244, 255) },
		bobTop = { color = red.base },
		bobBot = { color = Color3.fromRGB(248, 248, 252) },
	}, "HudIcon_RodTab")
end

return RodTab
