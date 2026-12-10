--!strict

-- Modular 3D HUD Icon: CashStack (Emerald banknote bundle with gold currency band & seal)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local CashStack = {}

local ROWS = {
	"............",
	".GGGGWWGGGG.",
	".GGGGSSGGGG.",
	".GGGGWWGGGG.",
	".BBBBWWBBBB.",
	".DDDDWWDDDD.",
	".BBBBWWBBBB.",
	".DDDDWWDDDD.",
}

function CashStack.build(): (Model, Vector3, number)
	local bill = IconVoxelKit.ramp(Color3.fromRGB(56, 198, 102))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 208, 62))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		G = "topBill",
		B = "midBill",
		D = "creamEdge",
		W = "strap",
		S = "seal",
	}, {
		depth = 4,
		depthOf = { W = 5, S = 5 },
		zOff = { W = -1, S = -1 },
		rim = { topBill = "billRim", midBill = "billRim" },
	})

	return IconVoxelKit.finish(g, {
		topBill = { color = bill.light },
		midBill = { color = bill.base },
		billRim = { color = bill.dark },
		creamEdge = { color = Color3.fromRGB(242, 236, 208) },
		strap = { color = gold.base },
		seal = { color = gold.glint, material = Enum.Material.Neon },
	}, "HudIcon_CashStack", Vector3.new(0.46, 0.44, -0.76).Unit, 1.15)
end

return CashStack
