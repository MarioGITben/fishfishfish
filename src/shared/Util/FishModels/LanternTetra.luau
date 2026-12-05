--!strict

-- Night Tide MagicaVoxel Fish Model: "LanternTetra"
-- Bioluminescent midnight harbor beacon fish:
-- • Sleek nocturnal deep-indigo silhouette slashed end-to-end by a blazing neon-cyan lantern stripe!
-- • Overhead glowing lantern lure antenna bobbing gently above its snout
-- • Luminous ice-white & neon-cyan translucent-look fins + crisp glowing forked tail!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local LanternTetra = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	nightIndigo = { color = Color3.fromRGB(22, 30, 68), material = Enum.Material.SmoothPlastic, studs = false },
	abyssBlue = { color = Color3.fromRGB(36, 62, 128), material = Enum.Material.SmoothPlastic, studs = false },
	silverBelly = { color = Color3.fromRGB(196, 228, 248), material = Enum.Material.SmoothPlastic, studs = false },
	lanternCyan = { color = Color3.fromRGB(64, 248, 255), material = Enum.Material.Neon, studs = false },
	lanternWhite = { color = Color3.fromRGB(222, 254, 255), material = Enum.Material.Neon, studs = false },
	lanternGold = { color = Color3.fromRGB(255, 236, 112), material = Enum.Material.Neon, studs = false },
	eyeDark = { color = Color3.fromRGB(10, 14, 28), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Compact sleek neon-tetra body (z = -10 .. +8)
	for z = -10, 8 do
		local t = (z + 10) / 18
		local prof = math.sin(math.clamp(t * 0.92 + 0.08, 0.08, 1) * math.pi)
		local rx = math.max(1.1, 3.15 * (prof ^ 0.65) * (1 - t * 0.30))
		local ry = math.max(1.2, 3.75 * (prof ^ 0.65) * (1 - t * 0.30))

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				local nx = x / rx
				local ny = (y) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "abyssBlue"
					-- Signature blazing horizontal neon-cyan lantern stripe!
					if y == 0 or y == 1 then
						role = if math.abs(x) >= rx - 1.0 then "lanternCyan" else "abyssBlue"
					elseif y >= ry - 1.1 then
						role = "nightIndigo"
					elseif y <= -ry + 1.2 then
						role = "silverBelly"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Cute snout + glowing overhead harbor lantern lure!
	g:fillBox(-1, -1, -11, 1, 1, -10, "nightIndigo", false)
	g:set(0, 0, -12, "lanternCyan")
	-- Curved glowing lantern stalk arched over brow!
	g:set(0, 4, -8, "abyssBlue")
	g:set(0, 5, -9, "abyssBlue")
	g:set(0, 5, -10, "lanternCyan")
	g:set(0, 4, -11, "lanternGold")
	g:set(0, 3, -11, "lanternWhite")

	-- Bright glowing cyan-ringed nocturnal eyes
	for _, s in ipairs({ -1, 1 }) do
		g:set(3 * s, 1, -8, "lanternWhite")
		g:set(3 * s, 0, -8, "eyeDark")
		g:set(3 * s, 1, -7, "lanternCyan")
	end

	-- Tall luminous sail dorsal fin + glowing pectoral & ventral fins
	for step = 0, 5 do
		local z = -3 + step
		local h = if step <= 2 then (4 + step * 2) else math.max(3, 9 - step)
		for y = 3, h do
			local role = if y == h then "lanternWhite" elseif y >= h - 1 then "lanternCyan" else "abyssBlue"
			g:set(0, y, z, role)
		end
	end
	for i = 0, 3 do
		g:setMirrored(3 + i, -1 - math.floor(i * 0.4), -4 + i, if i >= 2 then "lanternCyan" else "abyssBlue")
	end
	g:drawLine(0, -3, 2, 0, -6, 6, "lanternCyan", false)
	g:set(0, -6, 6, "lanternWhite")

	-- Blazing luminous forked lantern tail (z = +8 .. +16 -> TailSegment)
	g:fillBox(-1, -1, 8, 1, 1, 9, "nightIndigo", false)
	for i = 1, 7 do
		local u = i / 7
		local z = 8 + i
		local outerY = math.floor(1 + u * 5.0 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.15) * 2.8) + 0.5)
		for y = innerY, outerY do
			local role = if y == outerY or i == 7 then "lanternWhite" elseif i >= 4 then "lanternCyan" else "abyssBlue"
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function LanternTetra.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "LanternTetra",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Dart",
		glowColor = Color3.fromRGB(64, 248, 255),
		glowBrightness = 1.0,
		glowRange = 10,
		sparkleRate = 12,
		sparkleColorA = Color3.fromRGB(64, 248, 255),
		sparkleColorB = Color3.fromRGB(255, 236, 112),
	})
end

return LanternTetra
