--!strict

-- Modular 3D HUD Icon: DailyGiftBox (Crimson & gold ribbon-wrapped gift box with neon bow)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local DailyGiftBox = {}

local ROWS = {
	"..BBB..BBB..",
	".BBBBKKBBBB.",
	".LLLLGGLLLL.",
	".LLLLGGLLLL.",
	"..RRRGGRRR..",
	"..GGGGGGGG..",
	"..RRRGGRRR..",
	"..RRRGGRRR..",
	"..RRRGGRRR..",
}

function DailyGiftBox.build(): (Model, Vector3, number)
	local box = IconVoxelKit.ramp(Color3.fromRGB(216, 52, 62))
	local lid = IconVoxelKit.ramp(Color3.fromRGB(242, 72, 82))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 200, 61))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		B = "bow",
		K = "knot",
		L = "lid",
		R = "box",
		G = "ribbon",
	}, {
		depth = 4,
		depthOf = { B = 3, K = 5, G = 5 },
		zOff = { K = -1, G = -1 },
		rim = { box = "boxRim", lid = "lidRim" },
	})

	return IconVoxelKit.finish(g, {
		box = { color = box.base },
		boxRim = { color = box.dark },
		lid = { color = lid.light },
		lidRim = { color = lid.base },
		ribbon = { color = gold.base },
		knot = { color = gold.light },
		bow = { color = gold.glint, material = Enum.Material.Neon },
	}, "HudIcon_DailyGiftBox", Vector3.new(0.42, 0.34, -0.84).Unit, 1.15)
end

return DailyGiftBox
