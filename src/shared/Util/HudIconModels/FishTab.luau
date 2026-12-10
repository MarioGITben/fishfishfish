--!strict

-- Modular 3D HUD Icon: FishTab (Chunky sky-blue harbor fish with eye pip & fins)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local FishTab = {}

local ROWS = {
	".....FFF......",
	"....FFFFF.....",
	"..BBBBBBBB...T",
	".BBBEBBBBBB.TT",
	"BBBBBBBBBBBBTT",
	"BBLLLLLLLLBBTT",
	".BLLLLLLLLB.TT",
	"..BBBBBBBB...T",
	"....FFFF......",
}

function FishTab.build(): (Model, Vector3, number)
	local blue = IconVoxelKit.ramp(Color3.fromRGB(56, 174, 244))
	local fin = IconVoxelKit.ramp(Color3.fromRGB(36, 118, 204))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		B = "body",
		L = "belly",
		F = "fin",
		T = "tail",
		E = "eye",
	}, {
		depth = 2,
		depthOf = { B = 3, L = 3, E = 3, F = 1, T = 1 },
		zOff = { F = -1, T = -1 },
		rim = { body = "rim" },
	})

	return IconVoxelKit.finish(g, {
		body = { color = blue.base },
		belly = { color = blue.light },
		rim = { color = blue.dark },
		fin = { color = fin.base },
		tail = { color = Color3.fromRGB(255, 198, 68) },
		eye = { color = Color3.fromRGB(18, 24, 34) },
	}, "HudIcon_FishTab")
end

return FishTab
