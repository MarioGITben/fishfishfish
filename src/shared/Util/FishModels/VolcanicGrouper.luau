--!strict

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local VolcanicGrouper = {}

local VOXEL_SIZE = 0.14

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	basalt = { color = Color3.fromRGB(46, 44, 54), material = Enum.Material.SmoothPlastic, studs = false },
	slateDark = { color = Color3.fromRGB(28, 26, 34), material = Enum.Material.SmoothPlastic, studs = false },
	emberOrange = { color = Color3.fromRGB(246, 108, 32), material = Enum.Material.SmoothPlastic, studs = false },
	magmaGlow = { color = Color3.fromRGB(255, 168, 56), material = Enum.Material.Neon, studs = false },
	ashBelly = { color = Color3.fromRGB(118, 108, 114), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(12, 12, 18), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 224, 150), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	for z = -8, 7 do
		local f = (z + 8) / 15
		local rx = if z <= -3 then 1.8 + ((z + 8) / 5) * 1.8 else math.max(1.1, 3.6 * (1 - (f - 0.33) * 0.72))
		local ry = if z <= -3 then 1.9 + ((z + 8) / 5) * 1.9 else math.max(1.2, 3.8 * (1 - (f - 0.33) * 0.68))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "basalt"
					if y <= -ry + 1.1 then
						role = "ashBelly"
					elseif (x + y + z) % 5 == 0 then
						role = "emberOrange"
					elseif (z + 8) % 3 == 0 and y > 0 then
						role = "slateDark"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Chunky grouper jaw & eyes
	g:fillBox(-2, -2, -9, 2, -1, -8, "slateDark")
	g:setMirrored(3, 1, -6, "eyeBlack")
	g:setMirrored(3, 1, -7, "eyeSparkle")

	-- Ember-tipped dorsal crest & broad pectoral fins
	g:drawLine(0, 3, -2, 0, 5, 4, "emberOrange", false)
	g:drawLine(0, 3, -1, 0, 4, 3, "basalt", false)
	g:set(0, 5, 0, "magmaGlow")
	g:set(0, 5, 2, "magmaGlow")
	g:drawLine(3, -1, -2, 5, -2, 1, "emberOrange", true)

	-- Rounded paddle tail (z = 8..11)
	for z = 8, 11 do
		local h = if z == 11 then 2 else 3
		for y = -h, h do
			g:set(0, y, z, if z == 11 then "magmaGlow" elseif math.abs(y) == h then "emberOrange" else "basalt")
		end
	end

	cachedGrid = g
	return g
end

function VolcanicGrouper.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "VolcanicGrouper",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 7,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return VolcanicGrouper
