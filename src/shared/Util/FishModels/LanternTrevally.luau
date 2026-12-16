--!strict

-- Trading Island Rare: "LanternTrevally" (Festival Lantern Trevally)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local LanternTrevally = {}

local VOXEL_SIZE = 0.14

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	silverSteel = { color = Color3.fromRGB(184, 206, 224), material = Enum.Material.SmoothPlastic, studs = false },
	slateBlue = { color = Color3.fromRGB(58, 86, 126), material = Enum.Material.SmoothPlastic, studs = false },
	pearlBelly = { color = Color3.fromRGB(242, 246, 252), material = Enum.Material.SmoothPlastic, studs = false },
	brassTrim = { color = Color3.fromRGB(238, 178, 52), material = Enum.Material.SmoothPlastic, studs = false },
	lanternGlow = { color = Color3.fromRGB(255, 212, 82), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(12, 16, 24), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 240, 172), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Muscular high-forehead trevally torso (z = -10..10)
	for z = -10, 10 do
		local f = (z + 10) / 20
		local rx = if z <= -4 then 1.6 + ((z + 10) / 6) * 2.4 else math.max(1.0, 4.0 * (1 - (f - 0.30) * 0.85))
		local ry = if z <= -4 then 2.4 + ((z + 10) / 6) * 3.0 else math.max(1.1, 5.4 * (1 - (f - 0.30) * 0.82))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "silverSteel"
					if y >= ry - 1.2 then
						role = "slateBlue"
					elseif y <= -ry + 1.3 then
						role = "pearlBelly"
					elseif y == 0 and math.abs(x) >= math.floor(rx) and z >= -6 and z <= 7 and (z % 2 == 0) then
						role = "lanternGlow"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Steep brow crest, brass gill plates & luminous eyes
	g:drawLine(0, 3, -9, 0, 5, -5, "brassTrim", false)
	g:drawLine(3, 2, -5, 3, -2, -3, "brassTrim", true)
	g:setMirrored(3, 1, -7, "eyeBlack")
	g:setMirrored(3, 2, -7, "eyeSparkle")

	-- Scythe-shaped dorsal & anal fins with glowing festival lantern tips
	g:drawFinBlade(-4, 6, function() return 4 end, function(u) return 9.2 - u * 4.6 end, 0, function(u, v)
		return if v > 0.82 then "lanternGlow" elseif u < 0.35 then "brassTrim" else "slateBlue"
	end, false)
	g:drawFinBlade(0, 6, function() return -4 end, function(u) return -8.0 + u * 3.6 end, 0, function(_, v)
		return if v > 0.80 then "lanternGlow" else "brassTrim"
	end, false)

	-- Long sickle pectoral fins
	g:drawLine(3, -1, -4, 8, -3, 2, "slateBlue", true)
	g:drawLine(4, -1, -3, 8, -3, 3, "brassTrim", true)
	g:setMirrored(8, -3, 2, "lanternGlow")

	-- Deep crescent pelagic tail (z = 11..17)
	for z = 11, 17 do
		local sp = math.floor((z - 10) * 1.18)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 12 then
				g:set(0, y, z, if math.abs(y) == sp then "lanternGlow" elseif z >= 15 then "brassTrim" else "slateBlue")
			end
		end
	end

	cachedGrid = g
	return g
end

function LanternTrevally.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "LanternTrevally",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 10,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(255, 212, 82),
		glowBrightness = 0.8,
		glowRange = 8,
		swimStyle = "Dart",
	})
end

return LanternTrevally
