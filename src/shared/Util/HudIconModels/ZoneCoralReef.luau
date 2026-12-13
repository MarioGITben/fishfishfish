--!strict

-- Modular 3D HUD Icon: ZoneCoralReef (Branching pink & cyan reef fans on sandy seabed)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneCoralReef = {}

local ROWS = {
	".P.P...C.C..",
	".PPP..CC.CC.",
	"..PP.PP.CCC.",
	"..PPPP..CC..",
	"...PP...CC..",
	"...PP...CC..",
	".SSSSSSSSSS.",
	"SSSSSSSSSSSS",
}

function ZoneCoralReef.build(): (Model, Vector3, number)
	local pink = IconVoxelKit.ramp(Color3.fromRGB(255, 104, 168))
	local cyan = IconVoxelKit.ramp(Color3.fromRGB(54, 218, 224))
	local sand = IconVoxelKit.ramp(Color3.fromRGB(242, 212, 132))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		P = "pink",
		C = "cyan",
		S = "sand",
	}, {
		depth = 3,
		depthOf = { C = 2 },
		rim = { pink = "pinkRim", cyan = "cyanRim", sand = "sandRim" },
	})

	-- Add two glowing reef polyp tips
	g:set(-4, 7, -1, "polyp")
	g:set(2, 7, -1, "polyp")

	return IconVoxelKit.finish(g, {
		pink = { color = pink.base },
		pinkRim = { color = pink.dark },
		cyan = { color = cyan.base },
		cyanRim = { color = cyan.dark },
		sand = { color = sand.base },
		sandRim = { color = sand.dark },
		polyp = { color = Color3.fromRGB(255, 232, 142), material = Enum.Material.Neon },
	}, "HudIcon_ZoneCoralReef", IconVoxelKit.VIEW, 1.15)
end

return ZoneCoralReef
