--!strict

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local ScyllaFangtooth = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	abyssNavy = { color = Color3.fromRGB(22, 30, 58), material = Enum.Material.SmoothPlastic, studs = false },
	indigoArmor = { color = Color3.fromRGB(44, 62, 114), material = Enum.Material.SmoothPlastic, studs = false },
	fangIvory = { color = Color3.fromRGB(246, 244, 232), material = Enum.Material.SmoothPlastic, studs = false },
	cyanGlow = { color = Color3.fromRGB(68, 240, 255), material = Enum.Material.Neon, studs = false },
	eyeGlow = { color = Color3.fromRGB(118, 252, 255), material = Enum.Material.Neon, studs = false },
	eyeDark = { color = Color3.fromRGB(10, 14, 24), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	for z = -8, 8 do
		local f = (z + 8) / 16
		local rx = if z <= -3 then 1.9 + ((z + 8) / 5) * 1.4 else math.max(0.85, 3.3 * (1 - (f - 0.3) * 0.78))
		local ry = if z <= -3 then 2.2 + ((z + 8) / 5) * 1.5 else math.max(0.95, 3.7 * (1 - (f - 0.3) * 0.76))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "abyssNavy"
					if (x + z) % 3 == 0 and y >= 0 then
						role = "indigoArmor"
					elseif y == 0 and math.abs(x) >= math.floor(rx) and z % 2 == 0 then
						role = "cyanGlow"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Oversized fangtooth lower jaw & razor fangs
	g:fillBox(-2, -3, -10, 2, -2, -7, "indigoArmor")
	g:setMirrored(2, -1, -10, "fangIvory")
	g:setMirrored(1, -1, -10, "fangIvory")
	g:setMirrored(2, 0, -9, "fangIvory")

	-- Bioluminescent eyes & lure crest
	g:setMirrored(3, 1, -6, "eyeDark")
	g:setMirrored(3, 2, -6, "eyeGlow")
	g:drawLine(0, 3, -7, 0, 5, -10, "indigoArmor", false)
	g:set(0, 5, -11, "cyanGlow")

	-- Spined fins & tail (z = 9..13)
	g:drawLine(0, 3, -1, 0, 6, 4, "indigoArmor", false)
	g:drawLine(0, 3, 0, 0, 5, 3, "abyssNavy", false)
	g:set(0, 6, 2, "cyanGlow")
	g:drawLine(2, -1, -2, 5, -2, 1, "indigoArmor", true)

	for z = 9, 13 do
		local sp = z - 8
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 10 then
				g:set(0, y, z, if z == 13 then "cyanGlow" else "indigoArmor")
			end
		end
	end

	cachedGrid = g
	return g
end

function ScyllaFangtooth.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "ScyllaFangtooth",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 8,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(68, 240, 255),
		glowBrightness = 1.0,
		glowRange = 8,
		swimStyle = "Serpent",
	})
end

return ScyllaFangtooth
