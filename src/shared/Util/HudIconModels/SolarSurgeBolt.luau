--!strict

-- Modular 3D HUD Icon: SolarSurgeBolt (Cyan/yellow Neon bolt inside a solar-panel tile)

local IconVoxelKit = require(script.Parent.Parent:WaitForChild("IconVoxelKit"))

local SolarSurgeBolt = {}

local ROWS = {
	".PPPPPPPPPP.",
	"PPPPPYYPPPPP",
	"PPPPYYPPPPPP",
	"PPPYYPPPPPPP",
	"PPYYYYYYYPPP",
	"PPPPPPYYPPPP",
	"PPPPPYYPPPPP",
	"PPPPYYPPPPPP",
	".PPPPPPPPPP.",
}

function SolarSurgeBolt.build(): (Model, Vector3, number)
	local panel = IconVoxelKit.ramp(Color3.fromRGB(36, 94, 168))

	local g = IconVoxelKit.grid()
	IconVoxelKit.sprite(g, ROWS, {
		P = "panel",
		Y = "bolt",
	}, {
		depth = 2,
		depthOf = { Y = 3 },
		zOff = { Y = -1 },
		rim = { panel = "rim" },
	})

	return IconVoxelKit.finish(g, {
		panel = { color = panel.base },
		rim = { color = panel.dark },
		bolt = { color = Color3.fromRGB(255, 232, 86), material = Enum.Material.Neon },
	}, "HudIcon_SolarSurgeBolt")
end

return SolarSurgeBolt
