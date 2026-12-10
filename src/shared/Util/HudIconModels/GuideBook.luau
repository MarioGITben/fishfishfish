--!strict

-- Modular 3D HUD Icon: GuideBook (Open green harbor guidebook with pages & bookmark ribbon)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local GuideBook = {}

local ROWS = {
	".PPPP..PPPP.",
	"GPPPP..PPPPG",
	"GPPPP..PPPPG",
	"GPPLP..PPLPG",
	"GPPLP..PPLPG",
	"GPPPP..PPPPG",
	"GPPPP..PPRPG",
	"GGGGGGGGGGGG",
	"....G..R....",
}

function GuideBook.build(): (Model, Vector3, number)
	local cover = IconVoxelKit.ramp(Color3.fromRGB(48, 178, 96))
	local paper = IconVoxelKit.ramp(Color3.fromRGB(248, 242, 224))
	local ribbon = IconVoxelKit.ramp(Color3.fromRGB(232, 68, 64))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "cover",
		P = "paper",
		L = "ink",
		R = "ribbon",
	}, {
		depth = 2,
		depthOf = { G = 3, R = 3 },
		zOff = { R = -1 },
		rim = { cover = "coverRim", paper = "paperRim" },
	})

	return IconVoxelKit.finish(g, {
		cover = { color = cover.base },
		coverRim = { color = cover.dark },
		paper = { color = paper.base },
		paperRim = { color = paper.dark },
		ink = { color = Color3.fromRGB(82, 98, 122) },
		ribbon = { color = ribbon.base },
	}, "HudIcon_GuideBook")
end

return GuideBook
