--!strict

-- Modular 3D HUD Icon: SovereignElixirFlask (Tier 3 azure-gold Sovereign Luck Elixir)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local SovereignElixirFlask = {}

local ROWS = {
	"....GG....",
	"...GGGG...",
	"....BB....",
	"..BGGGGGB.",
	".GLLLLLLG.",
	".GLLHHLLG.",
	".GLLLLLLG.",
	"..GLLLLG..",
	"...GGGG...",
	"..PPPPPP..",
}

function SovereignElixirFlask.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(248, 198, 56))
	local glass = IconVoxelKit.ramp(Color3.fromRGB(196, 240, 255))
	local liq = IconVoxelKit.ramp(Color3.fromRGB(52, 214, 255))
	local ped = IconVoxelKit.ramp(Color3.fromRGB(56, 84, 128))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "gold",
		B = "glass",
		L = "liquid",
		H = "glint",
		P = "base",
	}, {
		depth = 3,
		depthOf = { L = 4, H = 4, P = 4 },
		zOff = { H = -1 },
		rim = { liquid = "liqRim", gold = "goldRim", base = "baseRim" },
	})

	return IconVoxelKit.finish(g, {
		gold = { color = gold.base, material = Enum.Material.Metal },
		goldRim = { color = gold.dark, material = Enum.Material.Metal },
		glass = { color = glass.light },
		liquid = { color = liq.base, material = Enum.Material.Neon },
		liqRim = { color = liq.dark },
		glint = { color = Color3.fromRGB(244, 255, 255), material = Enum.Material.Neon },
		base = { color = ped.base },
		baseRim = { color = ped.dark },
	}, "HudIcon_SovereignElixirFlask")
end

return SovereignElixirFlask
