--!strict

-- Reusable Modular Prop: ChampionsPodium (3D Top-3 Harbor Champions Stage for Leaderboards Modal)
-- Template-cached once for instant ViewportFrame rendering.

local PropKit = require(script.Parent.PropKit)

local makePart = PropKit.makePart

local ChampionsPodium = {}

local cachedTemplate: Model? = nil

local function part(m: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?)
	return makePart({
		name = name,
		size = size,
		cf = cf,
		color = color,
		mat = mat,
		castShadow = false,
		parent = m,
	})
end

local function buildAnglerFigure(m: Model, prefix: string, basePos: Vector3, shirtCol: Color3, hatCol: Color3, skinCol: Color3, hasTrophy: boolean)
	-- Legs
	part(m, prefix .. "_Legs", Vector3.new(0.68, 0.72, 0.42), CFrame.new(basePos + Vector3.new(0, 0.36, 0)), Color3.fromRGB(38, 56, 86))
	-- Torso
	part(m, prefix .. "_Torso", Vector3.new(0.84, 0.86, 0.48), CFrame.new(basePos + Vector3.new(0, 1.15, 0)), shirtCol)
	-- Arms
	part(m, prefix .. "_ArmL", Vector3.new(0.28, 0.78, 0.36), CFrame.new(basePos + Vector3.new(-0.58, 1.15, 0)), shirtCol)
	part(m, prefix .. "_ArmR", Vector3.new(0.28, 0.78, 0.36), CFrame.new(basePos + Vector3.new(0.58, 1.15, 0)), shirtCol)
	-- Head & Hat
	part(m, prefix .. "_Head", Vector3.new(0.68, 0.68, 0.68), CFrame.new(basePos + Vector3.new(0, 1.94, 0)), skinCol)
	part(m, prefix .. "_Hat", Vector3.new(0.76, 0.30, 0.76), CFrame.new(basePos + Vector3.new(0, 2.36, 0)), hatCol)
	-- Eyes
	part(m, prefix .. "_EyeL", Vector3.new(0.10, 0.14, 0.08), CFrame.new(basePos + Vector3.new(-0.16, 1.96, -0.34)), Color3.fromRGB(20, 26, 36))
	part(m, prefix .. "_EyeR", Vector3.new(0.10, 0.14, 0.08), CFrame.new(basePos + Vector3.new(0.16, 1.96, -0.34)), Color3.fromRGB(20, 26, 36))

	if hasTrophy then
		local gold = Color3.fromRGB(255, 210, 54)
		part(m, prefix .. "_TrophyBase", Vector3.new(0.32, 0.22, 0.32), CFrame.new(basePos + Vector3.new(0.64, 1.24, -0.34)), gold, Enum.Material.Metal)
		part(m, prefix .. "_TrophyCup", Vector3.new(0.44, 0.44, 0.44), CFrame.new(basePos + Vector3.new(0.64, 1.54, -0.34)), gold, Enum.Material.Neon)
	end
end

local function buildTemplate(): Model
	local m = Instance.new("Model")
	m.Name = "ChampionsPodiumStage"

	local wood = Color3.fromRGB(166, 108, 56)
	local woodDark = Color3.fromRGB(112, 68, 32)
	local gold = Color3.fromRGB(248, 198, 54)
	local silver = Color3.fromRGB(196, 210, 226)
	local bronze = Color3.fromRGB(204, 126, 68)

	-- Wooden Harbor Pier Stage
	part(m, "DockDeck", Vector3.new(6.8, 0.42, 3.2), CFrame.new(0, -1.25, 0), wood)
	part(m, "DockBeam", Vector3.new(7.0, 0.26, 3.4), CFrame.new(0, -1.56, 0), woodDark)
	part(m, "PilingL", Vector3.new(0.42, 1.2, 0.42), CFrame.new(-3.0, -1.75, -1.2), woodDark)
	part(m, "PilingR", Vector3.new(0.42, 1.2, 0.42), CFrame.new(3.0, -1.75, -1.2), woodDark)

	-- #1 Center Gold Pedestal (tallest)
	part(m, "Pedestal1", Vector3.new(1.75, 1.45, 1.65), CFrame.new(0, -0.32, 0), gold, Enum.Material.Metal)
	part(m, "Star1", Vector3.new(0.56, 0.56, 0.14), CFrame.new(0, -0.28, -0.84) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 242, 138), Enum.Material.Neon)
	buildAnglerFigure(m, "Champ1", Vector3.new(0, 0.40, 0), Color3.fromRGB(224, 72, 68), Color3.fromRGB(238, 86, 62), Color3.fromRGB(246, 198, 162), true)

	-- #2 Left Silver Pedestal
	part(m, "Pedestal2", Vector3.new(1.65, 1.05, 1.55), CFrame.new(-1.95, -0.52, 0.12), silver, Enum.Material.Metal)
	part(m, "Star2", Vector3.new(0.44, 0.44, 0.14), CFrame.new(-1.95, -0.48, -0.68) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(232, 242, 255), Enum.Material.Neon)
	buildAnglerFigure(m, "Champ2", Vector3.new(-1.95, 0.00, 0.12), Color3.fromRGB(48, 92, 148), Color3.fromRGB(36, 46, 62), Color3.fromRGB(244, 206, 178), false)

	-- #3 Right Bronze Pedestal
	part(m, "Pedestal3", Vector3.new(1.65, 0.78, 1.55), CFrame.new(1.95, -0.65, 0.12), bronze, Enum.Material.Metal)
	part(m, "Star3", Vector3.new(0.44, 0.44, 0.14), CFrame.new(1.95, -0.62, -0.68) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(255, 202, 134), Enum.Material.Neon)
	buildAnglerFigure(m, "Champ3", Vector3.new(1.95, -0.26, 0.12), Color3.fromRGB(38, 44, 58), Color3.fromRGB(28, 34, 46), Color3.fromRGB(242, 198, 166), false)

	return m
end

function ChampionsPodium.build(_metricId: string?): (Model, Vector3, number)
	if not cachedTemplate then
		cachedTemplate = buildTemplate()
	end
	return (cachedTemplate :: Model):Clone(), Vector3.new(0.18, 0.24, -0.95).Unit, 1.15
end

return ChampionsPodium
