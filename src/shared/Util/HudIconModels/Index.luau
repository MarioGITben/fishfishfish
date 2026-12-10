--!strict

-- Modular 3D HUD Icon: Index (Blue ocean encyclopedia with gold fish emblem & page edges)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Index = {}

local ROWS = {
	".SSBBBBBBBG.",
	".SSBBBBBBBP.",
	".SSBBBBBBBP.",
	".SSBBFFBBBP.",
	".SSBFFFFFBP.",
	".SSBFFFFFBP.",
	".SSBBFFBBBP.",
	".SSBBBBBBBP.",
	".SSBBBBBBBG.",
	"..PPPPPPPP..",
}

function Index.build(): (Model, Vector3, number)
	local cover = IconVoxelKit.ramp(Color3.fromRGB(38, 122, 206))
	local spine = IconVoxelKit.ramp(Color3.fromRGB(24, 78, 148))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 208, 56))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		S = "spine",
		B = "cover",
		G = "clasp",
		F = "fish",
		P = "pages",
	}, {
		depth = 3,
		depthOf = { P = 2, F = 4, G = 4 },
		zOff = { F = -1, G = -1 },
		rim = { cover = "coverRim" },
	})

	return IconVoxelKit.finish(g, {
		spine = { color = spine.base },
		cover = { color = cover.base },
		coverRim = { color = cover.dark },
		clasp = { color = gold.base, material = Enum.Material.Neon },
		fish = { color = Color3.fromRGB(76, 234, 255), material = Enum.Material.Neon },
		pages = { color = Color3.fromRGB(248, 242, 224) },
	}, "HudIcon_Index")
end

return Index
