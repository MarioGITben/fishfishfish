--!strict

-- Modular 3D HUD Icon: MegaLuckFlask (Gold-collared faceted flask with neon Mythic violet elixir)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local MegaLuckFlask = {}

local ROWS = {
	".....CC.....",
	".....CC.....",
	"....MMMM....",
	"....MMMM....",
	"..S.GGGG.S..",
	"..GVVVVVVG..",
	".GVVVHHVVVG.",
	".GVVVVVVVVG.",
	"..GVVVVVVG..",
	"...PPPPPP...",
}

function MegaLuckFlask.build(): (Model, Vector3, number)
	local cork = IconVoxelKit.ramp(Color3.fromRGB(184, 126, 70))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 202, 66))
	local glass = IconVoxelKit.ramp(Color3.fromRGB(234, 212, 255))
	local violet = IconVoxelKit.ramp(Color3.fromRGB(184, 82, 255))
	local ped = IconVoxelKit.ramp(Color3.fromRGB(72, 86, 114))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		C = "cork",
		M = "collar",
		S = "sparkle",
		G = "glass",
		V = "violet",
		H = "glint",
		P = "base",
	}, {
		depth = 3,
		depthOf = { M = 4, V = 4, H = 4, P = 4 },
		zOff = { M = -1, H = -1 },
		rim = { violet = "violetRim" },
	})

	return IconVoxelKit.finish(g, {
		cork = { color = cork.base },
		collar = { color = gold.base },
		sparkle = { color = gold.glint, material = Enum.Material.Neon },
		glass = { color = glass.light },
		violet = { color = violet.base, material = Enum.Material.Neon },
		violetRim = { color = violet.dark },
		glint = { color = Color3.fromRGB(255, 224, 255), material = Enum.Material.Neon },
		base = { color = ped.base },
	}, "HudIcon_MegaLuckFlask")
end

return MegaLuckFlask
