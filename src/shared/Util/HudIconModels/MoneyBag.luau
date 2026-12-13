--!strict

-- Modular 3D HUD Icon: MoneyBag (Tied canvas coin sack with embossed $ crest & gold coins)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local MoneyBag = {}

local ROWS = {
	"....TTTT....",
	"...TTTTTT...",
	"....KKKK....",
	"..SSSSSSSS..",
	".SSSDDDSSSS.",
	".SSSDSSSSSS.",
	".SSSDDDSSSS.",
	".SSSSSSDSSS.",
	".SSSDDDSSCC.",
	"..SSSSSSCCC.",
}

function MoneyBag.build(): (Model, Vector3, number)
	local sack = IconVoxelKit.ramp(Color3.fromRGB(218, 174, 92))
	local cord = IconVoxelKit.ramp(Color3.fromRGB(122, 74, 34))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 212, 68))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		T = "ruffle",
		K = "cord",
		S = "sack",
		D = "emblem",
		C = "coins",
	}, {
		depth = 3,
		depthOf = { S = 4, K = 4, D = 5, C = 4 },
		zOff = { K = -1, D = -1, C = -1 },
		rim = { sack = "sackRim" },
	})

	return IconVoxelKit.finish(g, {
		ruffle = { color = sack.light },
		cord = { color = cord.base },
		sack = { color = sack.base },
		sackRim = { color = sack.dark },
		emblem = { color = cord.dark },
		coins = { color = gold.glint, material = Enum.Material.Neon },
	}, "HudIcon_MoneyBag", Vector3.new(0.36, 0.24, -0.90).Unit, 1.15)
end

return MoneyBag
