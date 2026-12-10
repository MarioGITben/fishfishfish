--!strict

-- Modular 3D HUD Icon: PearlShell (Open pink clam shell with glinting white pearl)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local PearlShell = {}

local ROWS = {
	"..SSSSSSSS..",
	".SSSSSSSSSS.",
	"SSLLLLLLLLSS",
	"SSL..GG..LSS",
	"SSL.PPPP.LSS",
	".SS.PPPP.SS.",
	"..SSDDDDSS..",
	"...SSSSSS...",
}

function PearlShell.build(): (Model, Vector3, number)
	local shell = IconVoxelKit.ramp(Color3.fromRGB(242, 136, 182))
	local pearl = IconVoxelKit.ramp(Color3.fromRGB(248, 248, 255))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		S = "shell",
		L = "inner",
		D = "hinge",
		P = "pearl",
		G = "glint",
	}, {
		depth = 2,
		depthOf = { P = 3, G = 3, D = 3 },
		zOff = { P = -1, G = -1 },
		rim = { shell = "shellRim" },
	})

	return IconVoxelKit.finish(g, {
		shell = { color = shell.base },
		shellRim = { color = shell.dark },
		inner = { color = shell.light },
		hinge = { color = shell.dark },
		pearl = { color = pearl.base },
		glint = { color = Color3.fromRGB(255, 255, 255), material = Enum.Material.Neon },
	}, "HudIcon_PearlShell")
end

return PearlShell
