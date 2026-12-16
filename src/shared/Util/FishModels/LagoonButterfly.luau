--!strict

-- El Nido Islands Uncommon: "LagoonButterfly" (El Nido Butterflyfish)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local LagoonButterfly = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	sunYellow = { color = Color3.fromRGB(255, 214, 54), material = Enum.Material.SmoothPlastic, studs = false },
	warmGold = { color = Color3.fromRGB(238, 158, 34), material = Enum.Material.SmoothPlastic, studs = false },
	lagoonTeal = { color = Color3.fromRGB(34, 196, 192), material = Enum.Material.SmoothPlastic, studs = false },
	midnightMask = { color = Color3.fromRGB(24, 34, 58), material = Enum.Material.SmoothPlastic, studs = false },
	pearlCream = { color = Color3.fromRGB(252, 250, 236), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(168, 252, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Tall wafer-thin butterflyfish disc (z = -8..8)
	for z = -8, 8 do
		local f = (z + 8) / 16
		local rx = math.max(1.0, 2.3 * math.sin(math.clamp(f, 0.06, 0.94) * math.pi))
		local ry = math.max(1.5, 6.8 * math.sin(math.clamp(f, 0.06, 0.94) * math.pi))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "sunYellow"
					if z >= -6 and z <= -4 then
						role = "midnightMask"
					elseif z >= 3 and z <= 5 then
						role = "lagoonTeal"
					elseif y >= ry - 1.2 then
						role = "warmGold"
					elseif y <= -ry + 1.2 then
						role = "pearlCream"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Iconic dainty protruding butterfly snout & masked eye
	g:drawLine(0, 0, -8, 0, -1, -11, "warmGold", false)
	g:setMirrored(2, 1, -5, "eyeSparkle")

	-- Trailing threadfin dorsal banner & turquoise anal fan
	g:drawFinBlade(-3, 7, function() return 5 end, function(u) return 8.2 + u * 2.8 end, 0, function(u, v)
		return if v > 0.78 then "pearlCream" elseif u > 0.55 then "lagoonTeal" else "sunYellow"
	end, false)
	g:drawFinBlade(-1, 7, function() return -5 end, function(u) return -7.5 - u * 1.4 end, 0, function(_, v)
		return if v > 0.76 then "lagoonTeal" else "warmGold"
	end, false)

	-- Delicate side fins
	g:drawLine(2, -1, -3, 5, -2, 0, "pearlCream", true)

	-- Graceful fanned tail (z = 9..14)
	for z = 9, 14 do
		local sp = math.floor((z - 8) * 0.9)
		for y = -sp, sp do
			g:set(0, y, z, if z == 14 then "midnightMask" elseif math.abs(y) == sp then "lagoonTeal" else "sunYellow")
		end
	end

	cachedGrid = g
	return g
end

function LagoonButterfly.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "LagoonButterfly",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Graceful",
	})
end

return LagoonButterfly
