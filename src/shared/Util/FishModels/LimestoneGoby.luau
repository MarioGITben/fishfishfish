--!strict

-- El Nido Islands Common: "LimestoneGoby" (Limestone Karst Goby)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local LimestoneGoby = {}

local VOXEL_SIZE = 0.135

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	paleJade = { color = Color3.fromRGB(158, 218, 192), material = Enum.Material.SmoothPlastic, studs = false },
	karstSlate = { color = Color3.fromRGB(98, 134, 126), material = Enum.Material.SmoothPlastic, studs = false },
	coralSpot = { color = Color3.fromRGB(246, 128, 92), material = Enum.Material.SmoothPlastic, studs = false },
	sandBelly = { color = Color3.fromRGB(242, 236, 214), material = Enum.Material.SmoothPlastic, studs = false },
	aquaFin = { color = Color3.fromRGB(76, 212, 198), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 18, 22), material = Enum.Material.SmoothPlastic, studs = false },
	eyeWhite = { color = Color3.fromRGB(252, 252, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Chunky broad-headed karst goby body (z = -8..8)
	for z = -8, 8 do
		local f = (z + 8) / 16
		local rx = if z <= -2 then 1.8 + ((z + 8) / 6) * 2.0 else math.max(1.1, 3.8 * (1 - (f - 0.37) * 0.72))
		local ry = if z <= -2 then 1.6 + ((z + 8) / 6) * 1.9 else math.max(1.1, 3.5 * (1 - (f - 0.37) * 0.68))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "paleJade"
					if y >= ry - 1.0 then
						role = "karstSlate"
					elseif y <= -ry + 1.0 then
						role = "sandBelly"
					elseif ((z + x) % 3 == 0) and y == 0 then
						role = "coralSpot"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- High perched goby eyes & cute downturned lips
	g:setMirrored(2, 3, -6, "eyeBlack")
	g:setMirrored(2, 4, -6, "eyeWhite")
	g:fillBox(-2, -1, -9, 2, 0, -9, "coralSpot", false)

	-- Twin-sail spotted goby dorsal fins
	g:drawFinBlade(-4, 0, function() return 3 end, function(u) return 6.2 - u * 1.2 end, 0, function(_, v)
		return if v > 0.72 then "coralSpot" else "aquaFin"
	end, false)
	g:drawFinBlade(2, 7, function() return 2 end, function() return 5.2 end, 0, function(_, v)
		return if v > 0.72 then "coralSpot" else "aquaFin"
	end, false)

	-- Wide rounded paddle pectoral fins
	g:drawLine(3, -1, -3, 6, -2, 0, "aquaFin", true)
	g:drawLine(3, -2, -2, 6, -2, 1, "paleJade", true)

	-- Rounded fan tail (z = 9..13)
	for z = 9, 13 do
		local h = math.min(4, 2 + math.floor((z - 8) * 0.6))
		for y = -h, h do
			if (z < 13) or (math.abs(y) <= h - 1) then
				g:set(0, y, z, if z == 13 or math.abs(y) == h then "coralSpot" else "aquaFin")
			end
		end
	end

	cachedGrid = g
	return g
end

function LimestoneGoby.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "LimestoneGoby",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return LimestoneGoby
