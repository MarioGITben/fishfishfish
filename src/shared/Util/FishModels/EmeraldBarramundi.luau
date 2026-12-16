--!strict

-- El Nido Islands Rare: "EmeraldBarramundi" (Matinloc Barramundi)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local EmeraldBarramundi = {}

local VOXEL_SIZE = 0.14

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	silverMint = { color = Color3.fromRGB(168, 214, 204), material = Enum.Material.SmoothPlastic, studs = false },
	seaGreen = { color = Color3.fromRGB(42, 138, 114), material = Enum.Material.SmoothPlastic, studs = false },
	darkPine = { color = Color3.fromRGB(22, 74, 68), material = Enum.Material.SmoothPlastic, studs = false },
	pearlBelly = { color = Color3.fromRGB(238, 250, 246), material = Enum.Material.SmoothPlastic, studs = false },
	emeraldNeon = { color = Color3.fromRGB(64, 248, 184), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 16, 20), material = Enum.Material.SmoothPlastic, studs = false },
	eyeRuby = { color = Color3.fromRGB(255, 114, 86), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Long concave-brow ambush predator body (z = -12..11)
	for z = -12, 11 do
		local f = (z + 12) / 23
		local rx = if z <= -5 then 1.4 + ((z + 12) / 7) * 2.2 else math.max(1.0, 3.6 * (1 - (f - 0.30) * 0.76))
		local ry = if z <= -6 then 1.4 + ((z + 12) / 6) * 2.2 elseif z <= -2 then 3.6 + ((z + 6) / 4) * 1.2 else math.max(1.2, 4.8 * (1 - (f - 0.43) * 0.76))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "silverMint"
					if y >= ry - 1.2 then
						role = "darkPine"
					elseif y >= 1 then
						role = "seaGreen"
					elseif y <= -ry + 1.2 then
						role = "pearlBelly"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Iconic barramundi upturned jaw & glowing ruby ambush eyes!
	g:fillBox(-1, -1, -13, 1, 0, -12, "darkPine", false)
	g:setMirrored(2, 1, -9, "eyeBlack")
	g:setMirrored(2, 2, -9, "eyeRuby")
	g:drawLine(3, 1, -6, 3, -2, -5, "emeraldNeon", true)

	-- Twin dorsal fins & emerald-tipped ventral fins
	g:drawFinBlade(-3, 2, function() return 4 end, function(u) return 7.6 - u * 2.4 end, 0, function(_, v)
		return if v > 0.80 then "emeraldNeon" else "darkPine"
	end, false)
	g:drawFinBlade(4, 9, function() return 3 end, function() return 6.2 end, 0, function(_, v)
		return if v > 0.78 then "emeraldNeon" else "seaGreen"
	end, false)
	g:drawFinBlade(3, 9, function() return -3 end, function() return -5.8 end, 0, function(_, v)
		return if v > 0.78 then "emeraldNeon" else "seaGreen"
	end, false)

	-- Pectoral blades
	g:drawLine(3, -1, -5, 6, -2, 0, "seaGreen", true)
	g:setMirrored(6, -2, 0, "emeraldNeon")

	-- Broad fan-wedge ambush tail (z = 12..17)
	for z = 12, 17 do
		local h = math.min(5, 2 + math.floor((z - 11) * 0.75))
		for y = -h, h do
			g:set(0, y, z, if z == 17 then "emeraldNeon" elseif math.abs(y) == h then "darkPine" else "seaGreen")
		end
	end

	cachedGrid = g
	return g
end

function EmeraldBarramundi.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "EmeraldBarramundi",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 11,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(64, 248, 184),
		glowBrightness = 0.85,
		glowRange = 9,
		swimStyle = "Dart",
	})
end

return EmeraldBarramundi
