--!strict

-- Modular 3D HUD Icon: BoatTab (Red/white hull sailboat with cream sail & brown mast)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local BoatTab = {}

local ROWS = {
	"......M.....",
	".....MM.....",
	".....MSS....",
	"....MMSSS...",
	"...MMMSSSS..",
	"..MMMMSSSSS.",
	"......M.....",
	".WWWWWWWWWW.",
	"..RRRRRRRR..",
	"...RRRRRR...",
}

function BoatTab.build(): (Model, Vector3, number)
	local hull = IconVoxelKit.ramp(Color3.fromRGB(218, 62, 58))
	local sail = IconVoxelKit.ramp(Color3.fromRGB(248, 242, 222))
	local wood = IconVoxelKit.ramp(Color3.fromRGB(132, 78, 42))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		M = "mast",
		S = "sail",
		W = "trim",
		R = "hull",
	}, {
		depth = 2,
		depthOf = { R = 3, W = 3 },
		zOff = { S = -1 },
		rim = { hull = "hullRim", sail = "sailRim" },
	})

	return IconVoxelKit.finish(g, {
		mast = { color = wood.base },
		sail = { color = sail.base },
		sailRim = { color = sail.dark },
		trim = { color = Color3.fromRGB(248, 248, 252) },
		hull = { color = hull.base },
		hullRim = { color = hull.dark },
	}, "HudIcon_BoatTab")
end

return BoatTab
