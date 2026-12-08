--!strict

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SicilianAnchovy = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	silverBody = { color = Color3.fromRGB(196, 224, 246), material = Enum.Material.SmoothPlastic, studs = false },
	cobaltBack = { color = Color3.fromRGB(32, 98, 192), material = Enum.Material.SmoothPlastic, studs = false },
	cyanStripe = { color = Color3.fromRGB(78, 214, 248), material = Enum.Material.SmoothPlastic, studs = false },
	bellyWhite = { color = Color3.fromRGB(244, 248, 252), material = Enum.Material.SmoothPlastic, studs = false },
	finBlue = { color = Color3.fromRGB(74, 152, 224), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(16, 18, 26), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 255, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	for z = -8, 6 do
		local f = (z + 8) / 14
		local rx = if z <= -4 then 1.2 + ((z + 8) / 4) * 0.9 else math.max(0.85, 2.1 * (1 - (f - 0.28) * 0.68))
		local ry = if z <= -4 then 1.3 + ((z + 8) / 4) * 1.1 else math.max(0.95, 2.4 * (1 - (f - 0.28) * 0.65))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "silverBody"
					if y >= ry - 0.85 then
						role = "cobaltBack"
					elseif y <= -ry + 0.85 then
						role = "bellyWhite"
					elseif y == 0 and math.abs(x) >= math.floor(rx) then
						role = "cyanStripe"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Expressive eyes
	g:setMirrored(2, 1, -6, "eyeBlack")
	g:setMirrored(2, 1, -7, "eyeSparkle")

	-- Dorsal & pectoral fins
	g:drawLine(0, 2, -1, 0, 4, 2, "finBlue", false)
	g:drawLine(0, 2, 0, 0, 3, 2, "finBlue", false)
	g:drawLine(2, -1, -3, 4, -2, -1, "finBlue", true)

	-- Forked tail (z = 7..10)
	for z = 7, 10 do
		local spread = z - 6
		for y = -spread, spread do
			if math.abs(y) >= spread - 1 or z == 7 then
				g:set(0, y, z, if z >= 9 then "cobaltBack" else "finBlue")
			end
		end
	end

	cachedGrid = g
	return g
end

function SicilianAnchovy.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "SicilianAnchovy",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 6,
		tailPivotY = 0,
		swimStyle = "Dart",
	})
end

return SicilianAnchovy
