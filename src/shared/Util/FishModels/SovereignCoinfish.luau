--!strict

-- Trading Island Legendary: "SovereignCoinfish" (Gilded Coin Emperor)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SovereignCoinfish = {}

local VOXEL_SIZE = 0.145

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	royalGold = { color = Color3.fromRGB(252, 196, 44), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.14 },
	deepBrass = { color = Color3.fromRGB(182, 122, 24), material = Enum.Material.SmoothPlastic, studs = false },
	ivoryPearl = { color = Color3.fromRGB(254, 248, 224), material = Enum.Material.SmoothPlastic, studs = false },
	jadeInlay = { color = Color3.fromRGB(42, 196, 174), material = Enum.Material.SmoothPlastic, studs = false },
	coinNeon = { color = Color3.fromRGB(255, 236, 118), material = Enum.Material.Neon, studs = false },
	jadeNeon = { color = Color3.fromRGB(84, 252, 226), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(12, 14, 22), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Regal tall coin-disc emperor body (z = -9..9)
	for z = -9, 9 do
		local f = (z + 9) / 18
		local rx = math.max(1.1, 3.6 * math.sin(math.clamp(f, 0.05, 0.95) * math.pi))
		local ry = math.max(1.5, 7.2 * math.sin(math.clamp(f, 0.06, 0.94) * math.pi))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "royalGold"
					local distCenter = math.sqrt(z * z + y * y)
					if y >= ry - 1.2 then
						role = "deepBrass"
					elseif y <= -ry + 1.3 then
						role = "ivoryPearl"
					elseif math.abs(distCenter - 3.6) <= 0.7 and math.abs(x) >= math.floor(rx) - 1 then
						role = "jadeInlay"
					elseif distCenter <= 1.5 and math.abs(x) >= math.floor(rx) - 1 then
						role = "coinNeon"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Imperial crown crest on forehead & eyes
	g:drawLine(0, 5, -7, 0, 9, -4, "royalGold", false)
	g:set(0, 9, -4, "jadeNeon")
	g:set(0, 8, -6, "coinNeon")
	g:drawLine(3, 2, -5, 3, -2, -4, "deepBrass", true)
	g:setMirrored(3, 1, -7, "eyeBlack")
	g:setMirrored(3, 2, -7, "coinNeon")

	-- Majestic banner-like dorsal & ventral trailing fins
	g:drawFinBlade(-4, 8, function() return 6 end, function(u) return 11.5 - u * 2.8 end, 0, function(u, v)
		return if v > 0.84 then "coinNeon" elseif u > 0.65 then "jadeNeon" else "jadeInlay"
	end, false)
	g:drawFinBlade(-2, 8, function() return -6 end, function(u) return -10.5 + u * 2.5 end, 0, function(_, v)
		return if v > 0.82 then "coinNeon" else "jadeInlay"
	end, false)

	-- Gilded pectoral wings
	g:drawLine(3, -1, -3, 7, -3, 2, "royalGold", true)
	g:setMirrored(7, -3, 2, "jadeNeon")

	-- Ornate split-crescent sovereign tail (z = 10..17)
	for z = 10, 17 do
		local sp = math.floor((z - 9) * 1.15)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 12 then
				g:set(0, y, z, if math.abs(y) == sp then "coinNeon" elseif z >= 15 then "jadeNeon" else "deepBrass")
			end
		end
	end

	cachedGrid = g
	return g
end

function SovereignCoinfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "SovereignCoinfish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 9,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(255, 224, 92),
		glowBrightness = 1.2,
		glowRange = 12,
		sparkleRate = 20,
		sparkleColorA = Color3.fromRGB(255, 232, 96),
		sparkleColorB = Color3.fromRGB(84, 252, 226),
		swimStyle = "Graceful",
	})
end

return SovereignCoinfish
