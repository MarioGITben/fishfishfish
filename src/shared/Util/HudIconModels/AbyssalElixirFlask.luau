--!strict

-- Modular 3D HUD Icon: AbyssalElixirFlask (Tier 4 violet-cyan Abyssal Mythic Elixir)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local AbyssalElixirFlask = {}

local ROWS = {
	"...G..G...",
	"...GGGG...",
	"....GG....",
	"..GGGGGG..",
	".GVVCCVVG.",
	".GVVHHVVG.",
	".GVVVVVVG.",
	"..GVVVVG..",
	"...GGGG...",
	"..PPPPPP..",
}

function AbyssalElixirFlask.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(252, 206, 68))
	local violet = IconVoxelKit.ramp(Color3.fromRGB(184, 86, 255))
	local cyan = IconVoxelKit.ramp(Color3.fromRGB(82, 242, 255))
	local ped = IconVoxelKit.ramp(Color3.fromRGB(64, 44, 108))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "gold",
		V = "violet",
		C = "cyan",
		H = "glint",
		P = "base",
	}, {
		depth = 3,
		depthOf = { V = 4, C = 4, H = 4, P = 4 },
		zOff = { H = -1 },
		rim = { violet = "violetRim", gold = "goldRim", base = "baseRim" },
	})

	return IconVoxelKit.finish(g, {
		gold = { color = gold.base, material = Enum.Material.Metal },
		goldRim = { color = gold.dark, material = Enum.Material.Metal },
		violet = { color = violet.base, material = Enum.Material.Neon },
		violetRim = { color = violet.dark },
		cyan = { color = cyan.base, material = Enum.Material.Neon },
		glint = { color = Color3.fromRGB(246, 242, 255), material = Enum.Material.Neon },
		base = { color = ped.base },
		baseRim = { color = ped.dark },
	}, "HudIcon_AbyssalElixirFlask")
end

return AbyssalElixirFlask
