--!strict

-- Modular 3D HUD Icon: Boost2xCash (Gold coin stack with front-facing emerald 2x plaque)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Boost2xCash = {}

local ROWS = {
	"....GGGG....",
	"..GGGGGGGG..",
	".GGGSSSSGGG.",
	".REEEEEEEER.",
	".RPPPPPPPPR.",
	".RPXXPPXPRR.",
	".RPPXPPXPRR.",
	".RPXXPXXPPR.",
	".RPPPPPPPPR.",
	"..RRRRRRRR..",
}

function Boost2xCash.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 206, 56))
	local emerald = IconVoxelKit.ramp(Color3.fromRGB(48, 192, 98))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "coinTop",
		E = "coinEdge",
		R = "coinRim",
		S = "shine",
		P = "plaque",
		X = "glyph",
	}, {
		depth = 3,
		depthOf = { P = 4, X = 5, S = 4 },
		zOff = { P = -1, X = -1 },
		rim = { coinTop = "coinRim", plaque = "plaqueRim" },
	})

	return IconVoxelKit.finish(g, {
		coinTop = { color = gold.light },
		coinEdge = { color = gold.base },
		coinRim = { color = gold.dark },
		shine = { color = gold.glint, material = Enum.Material.Neon },
		plaque = { color = emerald.base },
		plaqueRim = { color = emerald.dark },
		glyph = { color = Color3.fromRGB(248, 255, 224), material = Enum.Material.Neon },
	}, "HudIcon_Boost2xCash", IconVoxelKit.VIEW, 1.15)
end

return Boost2xCash
