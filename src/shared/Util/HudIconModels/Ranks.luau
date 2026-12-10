--!strict

-- Modular 3D HUD Icon: Ranks (Gold trophy cup with handles & wood base)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local Ranks = {}

local ROWS = {
	"..GGGGGGGG..",
	"HGGGGGGGGGGH",
	"H.GGGGGGGG.H",
	"H..GGGGGG..H",
	".HH.GGGG.HH.",
	"....GGGG....",
	".....GG.....",
	"....GGGG....",
	"..WWWWWWWW..",
}

function Ranks.build(): (Model, Vector3, number)
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 204, 48))
	local wood = IconVoxelKit.ramp(Color3.fromRGB(122, 66, 34))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "gold",
		H = "handle",
		W = "base",
	}, {
		depth = 3,
		depthOf = { H = 2, W = 4 },
		rim = { gold = "goldRim", base = "baseRim" },
	})
	-- Center shine pip
	g:set(0, 7, -3, "glint")

	return IconVoxelKit.finish(g, {
		gold = { color = gold.base },
		goldRim = { color = gold.dark },
		handle = { color = gold.light },
		base = { color = wood.base },
		baseRim = { color = wood.dark },
		glint = { color = gold.glint, material = Enum.Material.Neon },
	}, "HudIcon_Ranks")
end

return Ranks
