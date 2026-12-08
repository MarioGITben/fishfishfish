--!strict

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local AeolianBream = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	silverScale = { color = Color3.fromRGB(216, 224, 234), material = Enum.Material.SmoothPlastic, studs = false },
	steelBack = { color = Color3.fromRGB(64, 106, 158), material = Enum.Material.SmoothPlastic, studs = false },
	goldCheek = { color = Color3.fromRGB(248, 194, 52), material = Enum.Material.SmoothPlastic, studs = false },
	bellyCream = { color = Color3.fromRGB(248, 244, 232), material = Enum.Material.SmoothPlastic, studs = false },
	finAzure = { color = Color3.fromRGB(48, 148, 228), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(16, 16, 24), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 255, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	for z = -7, 6 do
		local f = (z + 7) / 13
		local rx = if z <= -3 then 1.3 + ((z + 7) / 4) * 1.2 else math.max(0.9, 2.5 * (1 - (f - 0.3) * 0.72))
		local ry = if z <= -3 then 1.6 + ((z + 7) / 4) * 1.9 else math.max(1.0, 3.5 * (1 - (f - 0.3) * 0.72))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "silverScale"
					if y >= ry - 1.0 then
						role = "steelBack"
					elseif y <= -ry + 1.0 then
						role = "bellyCream"
					elseif z >= -5 and z <= -3 and y == 0 and math.abs(x) >= math.floor(rx) then
						role = "goldCheek"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Golden brow & cheek accents
	g:set(0, 2, -6, "goldCheek")
	g:setMirrored(2, 1, -5, "eyeBlack")
	g:setMirrored(2, 1, -6, "eyeSparkle")

	-- Spiky dorsal & pectoral fins
	g:drawLine(0, 3, -2, 0, 5, 3, "finAzure", false)
	g:drawLine(0, 3, -1, 0, 4, 2, "finAzure", false)
	g:drawLine(2, -1, -2, 4, -2, 0, "goldCheek", true)
	g:drawLine(0, -3, 1, 0, -4, 3, "finAzure", false)

	-- Tail fin (z = 7..10)
	for z = 7, 10 do
		local sp = z - 6
		for y = -sp, sp do
			g:set(0, y, z, if math.abs(y) == sp then "goldCheek" else "finAzure")
		end
	end

	cachedGrid = g
	return g
end

function AeolianBream.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "AeolianBream",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 6,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return AeolianBream
