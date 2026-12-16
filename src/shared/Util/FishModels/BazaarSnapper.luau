--!strict

-- Trading Island Common: "BazaarSnapper" (Bazaar Ruby Snapper)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local BazaarSnapper = {}

local VOXEL_SIZE = 0.135

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	rubyRed = { color = Color3.fromRGB(214, 58, 66), material = Enum.Material.SmoothPlastic, studs = false },
	crimsonBack = { color = Color3.fromRGB(154, 30, 44), material = Enum.Material.SmoothPlastic, studs = false },
	roseBelly = { color = Color3.fromRGB(248, 214, 212), material = Enum.Material.SmoothPlastic, studs = false },
	brassGold = { color = Color3.fromRGB(246, 196, 66), material = Enum.Material.SmoothPlastic, studs = false },
	finCoral = { color = Color3.fromRGB(236, 98, 78), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 16, 22), material = Enum.Material.SmoothPlastic, studs = false },
	eyeGold = { color = Color3.fromRGB(255, 228, 128), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Classic deep-bodied ruby snapper torso (z = -9..9)
	for z = -9, 9 do
		local f = (z + 9) / 18
		local rx = math.max(1.1, 3.6 * math.sin(math.clamp(f, 0.06, 0.94) * math.pi))
		local ry = math.max(1.2, 5.0 * math.sin(math.clamp(f, 0.07, 0.95) * math.pi))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "rubyRed"
					if y >= ry - 1.2 then
						role = "crimsonBack"
					elseif y <= -ry + 1.3 then
						role = "roseBelly"
					elseif y == 0 and (z % 2 == 0) then
						role = "brassGold"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Gill arc & expressive snapper eyes
	g:drawLine(3, 2, -4, 3, -2, -3, "brassGold", true)
	g:setMirrored(3, 1, -6, "eyeBlack")
	g:setMirrored(3, 2, -6, "eyeGold")
	g:fillBox(-1, -1, -10, 1, 0, -10, "crimsonBack", false)

	-- Spiny dorsal & golden-edged anal fins
	g:drawFinBlade(-5, 6, function() return 4 end, function(u) return 7.4 - math.abs(u - 0.35) * 3.0 end, 0, function(_, v)
		return if v > 0.78 then "brassGold" elseif v > 0.45 then "finCoral" else "crimsonBack"
	end, false)
	g:drawFinBlade(1, 6, function() return -4 end, function() return -6.5 end, 0, function(_, v)
		return if v > 0.72 then "brassGold" else "finCoral"
	end, false)

	-- Swept pectoral fins
	g:drawLine(3, -1, -3, 6, -2, 1, "finCoral", true)
	g:setMirrored(6, -2, 1, "brassGold")

	-- Broad notched snapper tail (z = 10..15)
	for z = 10, 15 do
		local sp = math.floor((z - 9) * 0.92)
		for y = -sp, sp do
			if math.abs(y) >= sp - 2 or z <= 12 then
				g:set(0, y, z, if z == 15 then "brassGold" elseif math.abs(y) == sp then "crimsonBack" else "finCoral")
			end
		end
	end

	cachedGrid = g
	return g
end

function BazaarSnapper.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "BazaarSnapper",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 9,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return BazaarSnapper
