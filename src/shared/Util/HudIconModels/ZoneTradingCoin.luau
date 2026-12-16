--!strict

-- Modular 3D HUD Icon: ZoneTradingCoin (Gilded Trade Coin & Turquoise Gem Emblem for Trading Island)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneTradingCoin = {}

local ROWS = {
	"...GGGGGG...",
	"..GYYYYYYG..",
	".GYGTTTTGYG.",
	".GYTJJJJTYG.",
	".GYTJJJJTYG.",
	".GYGTTTTGYG.",
	"..GYYYYYYG..",
	"...GGGGGG...",
}

function ZoneTradingCoin.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(246, 192, 52))
	local teal = IconVoxelKit.ramp(Color3.fromRGB(54, 214, 198))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "rim",
		Y = "face",
		T = "inlay",
		J = "gem",
	}, {
		depth = 3,
		depthOf = { G = 4, J = 4 },
		zOff = { J = -1 },
		rim = { face = "goldDark" },
	})

	return IconVoxelKit.finish(g, {
		rim = { color = gold.dark },
		face = { color = gold.base },
		goldDark = { color = gold.dark },
		inlay = { color = teal.base },
		gem = { color = teal.glint, material = Enum.Material.Neon },
	}, "HudIcon_ZoneTradingCoin", IconVoxelKit.VIEW, 1.15)
end

return ZoneTradingCoin
