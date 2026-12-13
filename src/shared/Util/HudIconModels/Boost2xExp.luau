--!strict

-- Modular 3D HUD Icon: Boost2xExp (Balanced violet-gold star crystal with Neon cyan core)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Boost2xExp = {}

local ROWS = {
	".....GG.....",
	"....GGGG....",
	"...VVGGVV...",
	"GGGVVCCVVGGG",
	".GVVVCCVVVG.",
	"..VVVVVVVV..",
	"...VVVVVV...",
	"..GG.VV.GG..",
	".GG..VV..GG.",
}

function Boost2xExp.build(): (Model, Vector3, number)
	local violet = IconVoxelKit.ramp(Color3.fromRGB(168, 82, 255))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 212, 62))
	local cyan = IconVoxelKit.ramp(Color3.fromRGB(82, 236, 255))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		V = "crystal",
		G = "gold",
		C = "core",
	}, {
		depth = 3,
		depthOf = { C = 4 },
		zOff = { C = -1 },
		rim = { crystal = "crystalRim", gold = "goldRim" },
	})

	return IconVoxelKit.finish(g, {
		crystal = { color = violet.base },
		crystalRim = { color = violet.dark },
		gold = { color = gold.base },
		goldRim = { color = gold.dark },
		core = { color = cyan.glint, material = Enum.Material.Neon },
	}, "HudIcon_Boost2xExp", IconVoxelKit.VIEW, 1.15)
end

return Boost2xExp
