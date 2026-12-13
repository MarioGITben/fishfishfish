--!strict

-- Modular 3D HUD Icon: ZoneMessinaAnchor (Steel maritime anchor with glowing brass-gold ring)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local ZoneMessinaAnchor = {}

local ROWS = {
	"....RRRR....",
	"....R..R....",
	".....SS.....",
	"..SSSSSSSS..",
	".....SS.....",
	".A...SS...A.",
	".AA..SS..AA.",
	"..AAAAAAAA..",
	"....AAAA....",
}

function ZoneMessinaAnchor.build(): (Model, Vector3, number)
	local steel = IconVoxelKit.ramp(Color3.fromRGB(182, 202, 224))
	local gold = IconVoxelKit.ramp(Color3.fromRGB(255, 208, 62))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		R = "ring",
		S = "shank",
		A = "fluke",
	}, {
		depth = 3,
		depthOf = { R = 4 },
		zOff = { R = -1 },
		rim = { shank = "steelRim", fluke = "steelRim" },
	})

	return IconVoxelKit.finish(g, {
		ring = { color = gold.glint, material = Enum.Material.Neon },
		shank = { color = steel.base },
		fluke = { color = steel.light },
		steelRim = { color = steel.dark },
	}, "HudIcon_ZoneMessinaAnchor", IconVoxelKit.VIEW, 1.15)
end

return ZoneMessinaAnchor
