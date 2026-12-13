--!strict

-- Modular 3D HUD Icon: ZoneMythicTrident (Golden trident head with glowing violet Mythic gem)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneMythicTrident = {}

local ROWS = {
	".G...GG...G.",
	".G...GG...G.",
	".G..GGGG..G.",
	".GGGGVVGGGG.",
	"..GGGGGGGG..",
	".....GG.....",
	".....GG.....",
	".....GG.....",
	".....GG.....",
}

function ZoneMythicTrident.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 206, 54))
	local violet = IconVoxelKit.ramp(Color3.fromRGB(168, 82, 255))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "gold",
		V = "gem",
	}, {
		depth = 3,
		depthOf = { V = 4 },
		zOff = { V = -1 },
		rim = { gold = "goldRim" },
	})

	return IconVoxelKit.finish(g, {
		gold = { color = gold.base },
		goldRim = { color = gold.dark },
		gem = { color = violet.light, material = Enum.Material.Neon },
	}, "HudIcon_ZoneMythicTrident", IconVoxelKit.VIEW, 1.15)
end

return ZoneMythicTrident
