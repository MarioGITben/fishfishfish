--!strict

-- El Nido Islands Legendary: "BacuitNapoleonWrasse" (Crown Napoleon Wrasse)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local BacuitNapoleonWrasse = {}

local VOXEL_SIZE = 0.145

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	bacuitTeal = { color = Color3.fromRGB(30, 178, 176), material = Enum.Material.SmoothPlastic, studs = false },
	deepTurquoise = { color = Color3.fromRGB(16, 108, 124), material = Enum.Material.SmoothPlastic, studs = false },
	emeraldCrest = { color = Color3.fromRGB(48, 214, 152), material = Enum.Material.SmoothPlastic, studs = false },
	crownGold = { color = Color3.fromRGB(252, 206, 56), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.12 },
	lagoonNeon = { color = Color3.fromRGB(82, 255, 224), material = Enum.Material.Neon, studs = false },
	mintBelly = { color = Color3.fromRGB(196, 246, 236), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(12, 16, 22), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Colossal thick-bodied Napoleon humphead wrasse hull (z = -11..11)
	for z = -11, 11 do
		local f = (z + 11) / 22
		local rx = if z <= -4 then 2.2 + ((z + 11) / 7) * 2.6 else math.max(1.3, 4.8 * (1 - (f - 0.32) * 0.72))
		local ry = if z <= -4 then 2.8 + ((z + 11) / 7) * 3.4 else math.max(1.5, 6.2 * (1 - (f - 0.32) * 0.68))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "bacuitTeal"
					if y >= ry - 1.3 then
						role = "deepTurquoise"
					elseif y <= -ry + 1.4 then
						role = "mintBelly"
					elseif (z % 2 == 0) and math.abs(y) <= 2 and math.abs(x) >= math.floor(rx) - 1 then
						role = "emeraldCrest"
					elseif z >= -9 and z <= -5 and y == 0 and math.abs(x) >= math.floor(rx) - 1 then
						role = "crownGold"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Iconic Napoleon Wrasse towering cephalic hump & golden labyrinth face markings!
	g:fillEllipsoid(0, 6.2, -7.5, 2.8, 3.2, 3.2, "emeraldCrest")
	g:drawLine(0, 8, -9, 0, 9, -6, "crownGold", false)
	g:set(0, 9, -7, "lagoonNeon")
	g:fillBox(-2, -2, -12, 2, 0, -11, "crownGold", false) -- thick golden lips
	g:drawLine(3, 2, -9, 4, -1, -6, "lagoonNeon", true)
	g:setMirrored(3, 2, -8, "eyeBlack")
	g:setMirrored(3, 3, -8, "crownGold")

	-- Long sweeping emerald-and-gold dorsal & anal fins
	g:drawFinBlade(-4, 9, function() return 5 end, function(u) return 8.8 - u * 1.4 end, 0, function(_, v)
		return if v > 0.82 then "crownGold" elseif v > 0.55 then "lagoonNeon" else "deepTurquoise"
	end, false)
	g:drawFinBlade(1, 9, function() return -5 end, function() return -8.0 end, 0, function(_, v)
		return if v > 0.78 then "crownGold" else "deepTurquoise"
	end, false)

	-- Massive golden-edged paddle pectoral fins
	g:drawLine(4, -1, -4, 9, -2, 1, "deepTurquoise", true)
	g:drawLine(4, -2, -3, 9, -3, 2, "bacuitTeal", true)
	g:setMirrored(9, -2, 1, "crownGold")
	g:setMirrored(9, -3, 2, "lagoonNeon")

	-- Broad scalloped royal broom-tail (z = 12..18)
	for z = 12, 18 do
		local h = math.min(6, 2 + math.floor((z - 11) * 0.75))
		for y = -h, h do
			g:set(0, y, z, if z == 18 then "crownGold" elseif z == 17 then "lagoonNeon" elseif math.abs(y) == h then "emeraldCrest" else "deepTurquoise")
		end
	end

	cachedGrid = g
	return g
end

function BacuitNapoleonWrasse.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "BacuitNapoleonWrasse",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 11,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(82, 255, 224),
		glowBrightness = 1.2,
		glowRange = 12,
		sparkleRate = 20,
		sparkleColorA = Color3.fromRGB(82, 255, 224),
		sparkleColorB = Color3.fromRGB(252, 206, 56),
		swimStyle = "Wiggle",
	})
end

return BacuitNapoleonWrasse
