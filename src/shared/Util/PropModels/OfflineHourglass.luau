--!strict

-- Modular 3D Prop: OfflineHourglass (MagicaVoxel Edition)
-- Turquoise-and-gold framed hourglass with translucent glass chambers and glowing golden sand
-- (matching Reference #3). Zero Studs surfaces, non-collidable, CastShadow = false.

local MagicaVoxelKit = require(script.Parent.Parent:WaitForChild("MagicaVoxelKit"))

local OfflineHourglass = {}

local template: Model? = nil

local PALETTE: MagicaVoxelKit.VoxelPalette = {
	frameTeal = { color = Color3.fromRGB(48, 178, 198), material = Enum.Material.SmoothPlastic, castShadow = false },
	frameDark = { color = Color3.fromRGB(32, 126, 148), material = Enum.Material.SmoothPlastic, castShadow = false },
	gold = { color = Color3.fromRGB(246, 198, 56), material = Enum.Material.Metal, castShadow = false },
	glass = { color = Color3.fromRGB(164, 242, 255), material = Enum.Material.Glass, transparency = 0.56, castShadow = false },
	sandGold = { color = Color3.fromRGB(255, 214, 72), material = Enum.Material.Neon, castShadow = false },
	sandGlow = { color = Color3.fromRGB(255, 242, 154), material = Enum.Material.Neon, castShadow = false },
}

local function getTemplate(): Model
	if template then
		return template
	end

	local g = MagicaVoxelKit.createGrid(0.20)

	-- Stepped top & bottom turquoise caps with brass corner trims
	g:fillBox(-4, -6, -4, 4, -6, 4, "frameDark")
	g:fillBox(-3, -5, -3, 3, -5, 3, "frameTeal")
	g:fillBox(-4, 6, -4, 4, 6, 4, "frameDark")
	g:fillBox(-3, 5, -3, 3, 5, 3, "frameTeal")

	-- 4 corner pillars
	for _, cx in ipairs({ -3, 3 }) do
		for _, cz in ipairs({ -3, 3 }) do
			g:fillBox(cx, -5, cz, cx, 5, cz, "gold")
		end
	end

	-- Upper & lower tapered glass bulbs
	g:fillBox(-2, 2, -2, 2, 4, 2, "glass")
	g:fillBox(-1, 1, -1, 1, 1, 1, "glass")
	g:fillBox(-1, -1, -1, 1, -1, 1, "glass")
	g:fillBox(-2, -4, -2, 2, -2, 2, "glass")

	-- Glowing golden sand pyramid at bottom + falling grain stream + remaining upper sand
	g:fillBox(-2, -4, -2, 2, -4, 2, "sandGold")
	g:fillBox(-1, -3, -1, 1, -3, 1, "sandGold")
	g:set(0, -2, 0, "sandGlow")
	g:set(0, -1, 0, "sandGlow")
	g:set(0, 0, 0, "sandGlow")
	g:fillBox(-1, 2, -1, 1, 2, 1, "sandGold")

	local built = MagicaVoxelKit.compile(g, PALETTE, {
		name = "OfflineHourglassProp",
		originCF = CFrame.new(0, 0, 0),
		defaultCanCollide = false,
		defaultCanQuery = false,
	})
	template = built
	return built
end

function OfflineHourglass.build(): Model
	return getTemplate():Clone()
end

return OfflineHourglass
