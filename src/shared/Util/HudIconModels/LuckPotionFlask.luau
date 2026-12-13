--!strict

-- Modular 3D HUD Icon: LuckPotionFlask (Corked glass flask with glowing cyan Luck elixir)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local LuckPotionFlask = {}

local ROWS = {
	"....CC....",
	"....CC....",
	"...GGGG...",
	"....GG....",
	"..GGGGGG..",
	".GLLLLLLG.",
	".GLLHHLLG.",
	".GLLLLLLG.",
	"..GLLLLG..",
	"..PPPPPP..",
}

function LuckPotionFlask.build(): (Model, Vector3, number)
	local cork = IconVoxelKit.ramp(Color3.fromRGB(184, 126, 70))
	local glass = IconVoxelKit.ramp(Color3.fromRGB(196, 238, 255))
	local liq = IconVoxelKit.ramp(Color3.fromRGB(34, 228, 255))
	local ped = IconVoxelKit.ramp(Color3.fromRGB(72, 92, 120))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		C = "cork",
		G = "glass",
		L = "liquid",
		H = "glint",
		P = "base",
	}, {
		depth = 3,
		depthOf = { L = 4, H = 4, P = 4 },
		zOff = { H = -1 },
		rim = { liquid = "liqRim", glass = "glassRim", base = "baseRim" },
	})

	return IconVoxelKit.finish(g, {
		cork = { color = cork.base },
		glass = { color = glass.light },
		glassRim = { color = glass.dark },
		liquid = { color = liq.base, material = Enum.Material.Neon },
		liqRim = { color = liq.dark },
		glint = { color = Color3.fromRGB(242, 255, 255), material = Enum.Material.Neon },
		base = { color = ped.base },
		baseRim = { color = ped.dark },
	}, "HudIcon_LuckPotionFlask")
end

return LuckPotionFlask
