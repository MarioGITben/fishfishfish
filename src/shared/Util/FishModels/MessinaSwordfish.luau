--!strict

-- Legendary Straits of Messina Sovereign: "MessinaSwordfish" (Imperial Messina Swordfish)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local MessinaSwordfish = {}

local VOXEL_SIZE = 0.14

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	royalCobalt = { color = Color3.fromRGB(24, 68, 162), material = Enum.Material.SmoothPlastic, studs = false },
	deepIndigo = { color = Color3.fromRGB(14, 28, 78), material = Enum.Material.SmoothPlastic, studs = false },
	silverFlank = { color = Color3.fromRGB(204, 224, 242), material = Enum.Material.SmoothPlastic, studs = false },
	pearlBelly = { color = Color3.fromRGB(244, 246, 250), material = Enum.Material.SmoothPlastic, studs = false },
	imperialGold = { color = Color3.fromRGB(246, 194, 54), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.10 },
	swordNeon = { color = Color3.fromRGB(98, 228, 255), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(12, 14, 22), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 250, 220), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Aerodynamic swordfish torso (z = -10..11)
	for z = -10, 11 do
		local f = (z + 10) / 21
		local rx = if z <= -5 then 1.8 + ((z + 10) / 5) * 2.2 else math.max(1.0, 4.0 * (1 - (f - 0.24) * 0.78))
		local ry = if z <= -5 then 2.0 + ((z + 10) / 5) * 2.3 else math.max(1.1, 4.3 * (1 - (f - 0.24) * 0.74))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "royalCobalt"
					if y >= ry - 1.1 then
						role = "deepIndigo"
					elseif y <= -ry + 1.1 then
						role = "pearlBelly"
					elseif y <= 0 and math.abs(x) >= math.floor(rx) - 1 then
						role = "silverFlank"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Iconic long razor-bill sword (z = -26..-11)
	for z = -26, -11 do
		local w = if z >= -15 then 1 else 0
		for x = -w, w do
			g:set(x, 0, z, if z <= -23 then "swordNeon" elseif x == 0 then "imperialGold" else "deepIndigo")
		end
		if z >= -16 then
			g:set(0, 1, z, "deepIndigo")
		end
	end

	-- Imperial golden forehead crown & gill accents
	g:drawLine(0, 2, -11, 0, 4, -7, "imperialGold", false)
	g:set(0, 4, -8, "swordNeon")
	g:drawLine(3, 1, -6, 3, -1, -4, "imperialGold", true)
	g:setMirrored(3, 1, -8, "eyeBlack")
	g:setMirrored(3, 2, -8, "eyeSparkle")

	-- Towering curved cobalt sail dorsal fin
	g:drawFinBlade(-5, 4, function() return 4 end, function(u) return 11 - u * 5 end, 0, function(u, v)
		return if v > 0.85 then "imperialGold" elseif u > 0.6 then "deepIndigo" else "royalCobalt"
	end, false)

	-- Swept pectoral wings & pelvic fins
	g:drawLine(3, -1, -4, 7, -3, 0, "royalCobalt", true)
	g:drawLine(3, -1, -3, 6, -2, 0, "deepIndigo", true)
	g:setMirrored(7, -3, 0, "imperialGold")
	g:drawLine(0, -4, 3, 0, -6, 6, "deepIndigo", false)

	-- Dramatic crescent-forked tail (z = 12..18)
	for z = 12, 18 do
		local sp = math.floor((z - 11) * 1.25)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 13 then
				g:set(0, y, z, if math.abs(y) == sp then "imperialGold" elseif z >= 16 then "swordNeon" else "deepIndigo")
			end
		end
	end

	cachedGrid = g
	return g
end

function MessinaSwordfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "MessinaSwordfish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 11,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(98, 228, 255),
		glowBrightness = 1.2,
		glowRange = 12,
		sparkleRate = 22,
		sparkleColorA = Color3.fromRGB(98, 228, 255),
		sparkleColorB = Color3.fromRGB(246, 194, 54),
		swimStyle = "Dart",
	})
end

return MessinaSwordfish
