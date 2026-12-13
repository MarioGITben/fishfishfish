--!strict

-- Modular 3D HUD Icon: JackpotChestCrown (Open golden treasure chest topped with royal crown)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local JackpotChestCrown = {}

local ROWS = {
	"..K..KK..K..",
	"..KKKKKKKK..",
	"..KKKRKKKK..",
	"..CCCCCCCC..",
	".GCCCCCCCCG.",
	".WWWWGGWWWW.",
	".WWWWGGWWWW.",
	".GWWWWWWWWG.",
	".GGGGGGGGGG.",
}

function JackpotChestCrown.build(): (Model, Vector3, number)
	local wood = IconVoxelKit.ramp(Color3.fromRGB(138, 78, 36))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 198, 58))
	local ruby = Color3.fromRGB(244, 56, 76)

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		K = "crown",
		R = "ruby",
		C = "coins",
		G = "gold",
		W = "wood",
	}, {
		depth = 4,
		depthOf = { K = 3, R = 4, C = 5, G = 5 },
		zOff = { R = -1, C = -1, G = -1 },
		rim = { wood = "woodRim" },
	})

	return IconVoxelKit.finish(g, {
		crown = { color = gold.light },
		ruby = { color = ruby, material = Enum.Material.Neon },
		coins = { color = gold.glint, material = Enum.Material.Neon },
		gold = { color = gold.base },
		wood = { color = wood.base },
		woodRim = { color = wood.dark },
	}, "HudIcon_JackpotChestCrown", Vector3.new(0.40, 0.30, -0.87).Unit, 1.15)
end

return JackpotChestCrown
