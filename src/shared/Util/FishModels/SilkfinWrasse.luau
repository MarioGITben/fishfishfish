--!strict

-- Trading Island Uncommon: "SilkfinWrasse" (Silkfin Wrasse)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SilkfinWrasse = {}

local VOXEL_SIZE = 0.135

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	emeraldTeal = { color = Color3.fromRGB(36, 184, 152), material = Enum.Material.SmoothPlastic, studs = false },
	deepJade = { color = Color3.fromRGB(18, 108, 96), material = Enum.Material.SmoothPlastic, studs = false },
	indigoSilk = { color = Color3.fromRGB(108, 84, 224), material = Enum.Material.SmoothPlastic, studs = false },
	lavenderEdge = { color = Color3.fromRGB(186, 162, 255), material = Enum.Material.SmoothPlastic, studs = false },
	mintBelly = { color = Color3.fromRGB(198, 246, 232), material = Enum.Material.SmoothPlastic, studs = false },
	goldPiping = { color = Color3.fromRGB(252, 206, 72), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 16, 24), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(232, 252, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Sleek elongated wrasse body (z = -11..10)
	for z = -11, 10 do
		local f = (z + 11) / 21
		local rx = math.max(1.0, 3.0 * math.sin(math.clamp(f, 0.05, 0.95) * math.pi))
		local ry = math.max(1.1, 3.6 * math.sin(math.clamp(f, 0.06, 0.95) * math.pi))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "emeraldTeal"
					if y >= ry - 1.0 then
						role = "deepJade"
					elseif y <= -ry + 1.1 then
						role = "mintBelly"
					elseif math.abs(y) <= 0.6 and z >= -7 and z <= 7 then
						role = "indigoSilk"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Pointed snout, golden cheek filigree & eyes
	g:fillBox(-1, 0, -12, 1, 0, -12, "goldPiping", false)
	g:drawLine(2, 1, -9, 3, -1, -5, "goldPiping", true)
	g:setMirrored(2, 1, -8, "eyeBlack")
	g:setMirrored(2, 2, -8, "eyeSparkle")

	-- Long flowing ribbon dorsal & ventral silk fins
	g:drawFinBlade(-6, 9, function() return 3 end, function(u) return 5.5 + u * 2.4 end, 0, function(u, v)
		return if v > 0.80 then "lavenderEdge" elseif u > 0.55 then "indigoSilk" else "emeraldTeal"
	end, false)
	g:drawFinBlade(-2, 9, function() return -3 end, function(u) return -5.0 - u * 1.8 end, 0, function(_, v)
		return if v > 0.78 then "lavenderEdge" else "indigoSilk"
	end, false)

	-- Trailing silk pectoral streamers
	g:drawLine(3, -1, -5, 6, -2, 1, "indigoSilk", true)
	g:drawLine(4, -2, -2, 7, -3, 3, "lavenderEdge", true)

	-- Lyre-shaped streaming silk tail (z = 11..18)
	for z = 11, 18 do
		local sp = math.floor((z - 10) * 0.85)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 13 then
				g:set(0, y, z, if math.abs(y) == sp then "goldPiping" elseif z >= 16 then "lavenderEdge" else "indigoSilk")
			end
		end
	end

	cachedGrid = g
	return g
end

function SilkfinWrasse.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "SilkfinWrasse",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 10,
		tailPivotY = 0,
		swimStyle = "Graceful",
	})
end

return SilkfinWrasse
