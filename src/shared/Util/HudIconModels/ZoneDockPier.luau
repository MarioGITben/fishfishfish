--!strict

-- Modular 3D HUD Icon: ZoneDockPier (Wooden pier deck on twin pilings with glowing harbor lantern)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneDockPier = {}

local ROWS = {
	".........L..",
	"........PPP.",
	"..WWWWWWWW..",
	".WWWWWWWWWW.",
	".DDDDDDDDDD.",
	"..PP....PP..",
	"..PP....PP..",
	"WWWWWWWWWWWW",
	".WWWWWWWWWW.",
}

function ZoneDockPier.build(): (Model, Vector3, number)
	local wood = IconVoxelKit.ramp(Color3.fromRGB(192, 126, 62))
	local post = IconVoxelKit.ramp(Color3.fromRGB(118, 72, 34))
	local water = IconVoxelKit.ramp(Color3.fromRGB(48, 198, 232))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		W = "plank",
		D = "beam",
		P = "post",
		L = "lamp",
	}, {
		depth = 3,
		depthOf = { P = 2, L = 3 },
		zOff = { L = -1 },
		rim = { plank = "plankRim" },
	})

	-- Replace bottom water rows cleanly with translucent-feel bright water ramp
	for x = -5, 5 do
		g:set(x, 0, 0, "water")
		g:set(x, 0, -1, "water")
		g:set(x, 1, 0, "water")
		g:set(x, 1, -1, "water")
	end

	return IconVoxelKit.finish(g, {
		plank = { color = wood.base },
		plankRim = { color = wood.dark },
		beam = { color = post.base },
		post = { color = post.dark },
		water = { color = water.base },
		lamp = { color = Color3.fromRGB(255, 224, 92), material = Enum.Material.Neon },
	}, "HudIcon_ZoneDockPier", IconVoxelKit.VIEW, 1.15)
end

return ZoneDockPier
