--!strict

-- Modular 3D Prop: VipCrown (MagicaVoxel Edition)
-- Royal gold crown with deep velvet-purple cushion, stepped gold arches, top orb finial,
-- and glowing cyan/magenta/ruby gem inlays (matching Reference #1).
-- Zero Studs surfaces, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false.

local MagicaVoxelKit = require(script.Parent.Parent:WaitForChild("MagicaVoxelKit"))

local VipCrown = {}

local template: Model? = nil

local PALETTE: MagicaVoxelKit.VoxelPalette = {
	gold = { color = Color3.fromRGB(255, 206, 48), material = Enum.Material.Metal, castShadow = false },
	goldBright = { color = Color3.fromRGB(255, 232, 108), material = Enum.Material.SmoothPlastic, castShadow = false },
	goldDark = { color = Color3.fromRGB(198, 138, 28), material = Enum.Material.Metal, castShadow = false },
	velvet = { color = Color3.fromRGB(122, 34, 178), material = Enum.Material.SmoothPlastic, castShadow = false },
	velvetHighlight = { color = Color3.fromRGB(158, 52, 218), material = Enum.Material.SmoothPlastic, castShadow = false },
	gemCyan = { color = Color3.fromRGB(72, 240, 255), material = Enum.Material.Neon, castShadow = false },
	gemRuby = { color = Color3.fromRGB(255, 72, 118), material = Enum.Material.Neon, castShadow = false },
	gemGold = { color = Color3.fromRGB(255, 238, 128), material = Enum.Material.Neon, castShadow = false },
}

local function getTemplate(): Model
	if template then
		return template
	end

	local g = MagicaVoxelKit.createGrid(0.22)

	-- Stepped circular gold base band (y = -3..-1)
	g:fillCylinder(0, 0, -3, -3, 5, "goldDark", 4)
	g:fillCylinder(0, 0, -2, -1, 5, "gold", 4)

	-- Deep purple velvet cushion core (y = -2..2)
	g:fillEllipsoid(0, 0, 0, 4.2, 2.8, 4.2, "velvet", function(_x, y, _z)
		return if y >= 1 then "velvetHighlight" else "velvet"
	end)

	-- 4 golden crown arches meeting at top finial (y = 0..4)
	for i = -5, 5 do
		local archY = math.clamp(4 - math.floor(math.abs(i) * 0.72), 0, 4)
		g:set(i, archY, 0, "goldBright")
		g:set(0, archY, i, "goldBright")
	end

	-- Crown rim points & spikes
	for _, pt in ipairs({
		{ -5, 0, 0 }, { 5, 0, 0 }, { 0, 0, -5 }, { 0, 0, 5 },
		{ -4, 0, -4 }, { 4, 0, -4 }, { -4, 0, 4 }, { 4, 0, 4 },
	}) do
		g:set(pt[1], 0, pt[2], "goldBright")
		g:set(pt[1], 1, pt[2], "goldBright")
	end

	-- Top royal orb finial
	g:fillBox(-1, 4, -1, 1, 5, 1, "gold")
	g:set(0, 6, 0, "gemGold")

	-- Cardinal & diagonal gems around band
	g:set(0, -1, -5, "gemCyan")
	g:set(0, -1, 5, "gemCyan")
	g:set(-5, -1, 0, "gemRuby")
	g:set(5, -1, 0, "gemRuby")
	g:set(-4, -2, -4, "gemGold")
	g:set(4, -2, -4, "gemGold")
	g:set(-4, -2, 4, "gemGold")
	g:set(4, -2, 4, "gemGold")

	local built = MagicaVoxelKit.compile(g, PALETTE, {
		name = "VipCrownProp",
		originCF = CFrame.new(0, 0, 0),
		defaultCanCollide = false,
		defaultCanQuery = false,
	})
	template = built
	return built
end

function VipCrown.build(): Model
	return getTemplate():Clone()
end

return VipCrown
