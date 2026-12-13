--!strict

-- Modular 3D HUD Icon: DualLuckPotions (Twin glowing cyan Luck Potion flasks for Day 4)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local DualLuckPotions = {}

local BOTTLE = {
	"..CC..",
	".GGGG.",
	"..GG..",
	".GLLG.",
	"GLLHLG",
	"GLLLLG",
	".GLLG.",
	".PPPP.",
}

function DualLuckPotions.build(): (Model, Vector3, number)
	local cork = IconVoxelKit.ramp(Color3.fromRGB(184, 126, 70))
	local glass = IconVoxelKit.ramp(Color3.fromRGB(196, 238, 255))
	local liq = IconVoxelKit.ramp(Color3.fromRGB(34, 228, 255))
	local ped = IconVoxelKit.ramp(Color3.fromRGB(72, 92, 120))

	local g = IconVoxelKit.grid()
	local legend = {
		C = "cork",
		G = "glass",
		L = "liquid",
		H = "glint",
		P = "base",
	}
	IconVoxelKit.sprite(g, BOTTLE, legend, {
		depth = 3,
		xOff = -3,
		yOff = 1,
		z = 0,
		zOff = { H = -1 },
		rim = { glass = "glassRim" },
	})
	IconVoxelKit.sprite(g, BOTTLE, legend, {
		depth = 3,
		xOff = 3,
		yOff = 0,
		z = -1,
		zOff = { H = -1 },
		rim = { glass = "glassRim" },
	})

	return IconVoxelKit.finish(g, {
		cork = { color = cork.base },
		glass = { color = glass.light },
		glassRim = { color = glass.dark },
		liquid = { color = liq.base, material = Enum.Material.Neon },
		glint = { color = Color3.fromRGB(242, 255, 255), material = Enum.Material.Neon },
		base = { color = ped.base },
	}, "HudIcon_DualLuckPotions", Vector3.new(0.32, 0.24, -0.92).Unit, 1.12)
end

return DualLuckPotions
