--!strict

-- Modular 3D HUD Icon: Quests (Parchment quest scroll with wood rollers & red wax seal)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Quests = {}

local ROWS = {
	"WWWWWWWWWWWW",
	".WPPPPPPPPW.",
	"..PPPLLLPP..",
	"..PPPPPPPP..",
	"..PPLLLLPP..",
	"..PPPPRRPP..",
	"..PPPRRRRP..",
	"..PPPPRRPP..",
	".WPPPPPPPPW.",
	"WWWWWWWWWWWW",
}

function Quests.build(): (Model, Vector3, number)
	local paper = IconVoxelKit.ramp(Color3.fromRGB(244, 224, 178))
	local wood = IconVoxelKit.ramp(Color3.fromRGB(146, 86, 42))
	local wax = IconVoxelKit.ramp(Color3.fromRGB(224, 52, 56))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		W = "wood",
		P = "paper",
		L = "ink",
		R = "wax",
	}, {
		depth = 2,
		depthOf = { W = 3, R = 3 },
		zOff = { W = -1, R = -1 },
		rim = { paper = "paperRim" },
	})

	return IconVoxelKit.finish(g, {
		wood = { color = wood.base },
		paper = { color = paper.base },
		paperRim = { color = paper.dark },
		ink = { color = Color3.fromRGB(98, 72, 46) },
		wax = { color = wax.base },
	}, "HudIcon_Quests")
end

return Quests
