--!strict

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local CalderaScorpionfish = {}

local VOXEL_SIZE = 0.14

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	crimson = { color = Color3.fromRGB(184, 34, 48), material = Enum.Material.SmoothPlastic, studs = false },
	obsidian = { color = Color3.fromRGB(32, 26, 36), material = Enum.Material.SmoothPlastic, studs = false },
	coralOrange = { color = Color3.fromRGB(246, 118, 42), material = Enum.Material.SmoothPlastic, studs = false },
	magmaGlow = { color = Color3.fromRGB(255, 196, 62), material = Enum.Material.Neon, studs = false },
	creamBelly = { color = Color3.fromRGB(238, 212, 194), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 12, 18), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 232, 128), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	for z = -8, 7 do
		local f = (z + 8) / 15
		local rx = if z <= -3 then 1.8 + ((z + 8) / 5) * 1.9 else math.max(1.0, 3.7 * (1 - (f - 0.33) * 0.74))
		local ry = if z <= -3 then 1.9 + ((z + 8) / 5) * 1.9 else math.max(1.1, 3.8 * (1 - (f - 0.33) * 0.72))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "crimson"
					if y <= -ry + 1.0 then
						role = "creamBelly"
					elseif (z + 8) % 3 == 0 then
						role = "obsidian"
					elseif (x + y) % 4 == 0 then
						role = "coralOrange"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Expressive eyes & armored brow ridges
	g:setMirrored(3, 1, -6, "eyeBlack")
	g:setMirrored(3, 2, -6, "eyeSparkle")
	g:setMirrored(2, 3, -6, "obsidian")

	-- Venomous volcanic dorsal & fan-like pectoral quills
	for _, dz in ipairs({ -3, -1, 1, 3, 5 }) do
		g:drawLine(0, 3, dz, 0, 7, dz + 1, "coralOrange", false)
		g:set(0, 7, dz + 1, "magmaGlow")
	end
	g:drawLine(3, -1, -3, 6, -2, 0, "coralOrange", true)
	g:drawLine(3, 0, -2, 5, -1, 0, "crimson", true)
	g:setMirrored(6, -2, 0, "magmaGlow")
	g:setMirrored(5, -1, -1, "obsidian")

	-- Fan tail (z = 8..12)
	for z = 8, 12 do
		local h = math.min(4, z - 6)
		for y = -h, h do
			g:set(0, y, z, if z == 12 then "magmaGlow" elseif (y + z) % 2 == 0 then "coralOrange" else "crimson")
		end
	end

	cachedGrid = g
	return g
end

function CalderaScorpionfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "CalderaScorpionfish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 7,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(255, 138, 48),
		glowBrightness = 1.0,
		glowRange = 9,
		swimStyle = "PuffBob",
	})
end

return CalderaScorpionfish
