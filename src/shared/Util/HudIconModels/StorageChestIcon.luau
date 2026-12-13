--!strict

-- Modular 3D HUD Icon: StorageChestIcon (Oak & Brass Harbor Storage Vault Chest)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local StorageChestIcon = {}

local ROWS = {
	"..BBBBBBBB..",
	".BWWWWWWWWB.",
	"BWBBBBBBBBWB",
	"BWWWWWWWWWWB",
	"BBBBKKKKBBBB",
	"BWWWBKKBWWWB",
	"BWWWWWWWWWWB",
	"BWWWBWWBWWWB",
	".BBBBBBBBBB.",
}

function StorageChestIcon.build(): (Model, Vector3, number)
	local wood = IconVoxelKit.ramp(Color3.fromRGB(168, 108, 52))
	local brass = IconVoxelKit.ramp(Color3.fromRGB(242, 192, 56))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		W = "wood",
		B = "brass",
		K = "clasp",
	}, {
		depth = 3,
		depthOf = { B = 4, K = 4 },
		zOff = { K = -1 },
		rim = { brass = "brassDark" },
	})

	return IconVoxelKit.finish(g, {
		wood = { color = wood.base },
		brass = { color = brass.base },
		brassDark = { color = brass.dark },
		clasp = { color = Color3.fromRGB(72, 232, 255), material = Enum.Material.Neon },
	}, "HudIcon_StorageChestIcon")
end

return StorageChestIcon
