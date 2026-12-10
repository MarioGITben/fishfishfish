--!strict

-- Modular 3D HUD Icon: AutoRobot (Boxy grey robot head with cyan Neon eyes & antenna)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local AutoRobot = {}

local ROWS = {
	".....TT.....",
	".....AA.....",
	"..SSSSSSSS..",
	".SSDDDDDDSS.",
	".SSDEEEEDSS.",
	".SSDDDDDDSS.",
	".SSDMMMMDSS.",
	".SSDDDDDDSS.",
	"..SSSSSSSS..",
}

function AutoRobot.build(): (Model, Vector3, number)
	local steel = IconVoxelKit.ramp(Color3.fromRGB(178, 194, 214))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		T = "tip",
		A = "antenna",
		S = "head",
		D = "visor",
		E = "eye",
		M = "mouth",
	}, {
		depth = 3,
		depthOf = { A = 2, T = 2, E = 4 },
		zOff = { E = -1 },
		rim = { head = "rim" },
	})

	return IconVoxelKit.finish(g, {
		tip = { color = Color3.fromRGB(68, 232, 255), material = Enum.Material.Neon },
		antenna = { color = steel.dark },
		head = { color = steel.base },
		rim = { color = steel.dark },
		visor = { color = Color3.fromRGB(28, 42, 64) },
		eye = { color = Color3.fromRGB(68, 232, 255), material = Enum.Material.Neon },
		mouth = { color = Color3.fromRGB(255, 208, 68), material = Enum.Material.Neon },
	}, "HudIcon_AutoRobot")
end

return AutoRobot
