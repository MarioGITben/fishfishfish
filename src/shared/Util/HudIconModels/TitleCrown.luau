--!strict

-- Modular 3D HUD Icon: TitleCrown (Gold 5-point crown with red/blue gem pips)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local TitleCrown = {}

local ROWS = {
	"P....P....P",
	"G..P.G.P..G",
	"G..G.G.G..G",
	"GGGGGGGGGGG",
	"GGRGBGBGRGG",
	"GGGGGGGGGGG",
	".DDDDDDDDD.",
}

function TitleCrown.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 204, 54))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		P = "pip",
		G = "gold",
		D = "band",
		R = "ruby",
		B = "sapphire",
	}, {
		depth = 2,
		depthOf = { R = 3, B = 3, P = 3 },
		zOff = { R = -1, B = -1 },
		rim = { gold = "goldRim" },
	})

	return IconVoxelKit.finish(g, {
		gold = { color = gold.base },
		goldRim = { color = gold.dark },
		band = { color = gold.dark },
		pip = { color = gold.glint, material = Enum.Material.Neon },
		ruby = { color = Color3.fromRGB(242, 64, 78), material = Enum.Material.Neon },
		sapphire = { color = Color3.fromRGB(68, 186, 255), material = Enum.Material.Neon },
	}, "HudIcon_TitleCrown")
end

return TitleCrown
