--!strict

-- El Nido Islands Common: "PalawanFusilier" (Palawan Neon Fusilier)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local PalawanFusilier = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	electricBlue = { color = Color3.fromRGB(36, 146, 242), material = Enum.Material.SmoothPlastic, studs = false },
	cobaltBack = { color = Color3.fromRGB(22, 78, 174), material = Enum.Material.SmoothPlastic, studs = false },
	lemonStripe = { color = Color3.fromRGB(252, 224, 58), material = Enum.Material.SmoothPlastic, studs = false },
	silverBelly = { color = Color3.fromRGB(228, 244, 255), material = Enum.Material.SmoothPlastic, studs = false },
	tailGold = { color = Color3.fromRGB(255, 198, 44), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(12, 16, 22), material = Enum.Material.SmoothPlastic, studs = false },
	eyeWhite = { color = Color3.fromRGB(248, 252, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Sleek torpedo fusilier body (z = -10..9)
	for z = -10, 9 do
		local f = (z + 10) / 19
		local rx = math.max(1.0, 2.7 * math.sin(math.clamp(f, 0.06, 0.94) * math.pi))
		local ry = math.max(1.1, 3.3 * math.sin(math.clamp(f, 0.06, 0.94) * math.pi))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "electricBlue"
					if y >= ry - 0.9 then
						role = "cobaltBack"
					elseif y <= -ry + 1.0 then
						role = "silverBelly"
					elseif y == 1 and math.abs(x) >= math.floor(rx) - 1 then
						role = "lemonStripe"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Eyes & nose
	g:setMirrored(2, 1, -7, "eyeBlack")
	g:setMirrored(2, 2, -7, "eyeWhite")
	g:set(0, 0, -11, "cobaltBack")

	-- Crisp yellow-tipped dorsal & anal fins
	g:drawFinBlade(-4, 6, function() return 3 end, function(u) return 5.4 - u * 1.4 end, 0, function(_, v)
		return if v > 0.65 then "lemonStripe" else "electricBlue"
	end, false)
	g:drawFinBlade(1, 6, function() return -3 end, function() return -4.8 end, 0, function()
		return "silverBelly"
	end, false)

	-- Pectoral fins
	g:drawLine(2, -1, -4, 5, -2, 0, "lemonStripe", true)

	-- Sharp bright yellow forked tail (z = 10..15)
	for z = 10, 15 do
		local sp = math.floor((z - 9) * 0.95)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 11 then
				g:set(0, y, z, if math.abs(y) == sp then "cobaltBack" else "tailGold")
			end
		end
	end

	cachedGrid = g
	return g
end

function PalawanFusilier.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "PalawanFusilier",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 9,
		tailPivotY = 0,
		swimStyle = "Dart",
	})
end

return PalawanFusilier
