--!strict

-- Night Tide MagicaVoxel Fish Model: "AbyssalStarfin"
-- Nocturnal star-speckled legend of the Night Tide:
-- • Sleek abyssal midnight-teal & obsidian-navy serpent-fin body dusted with glowing golden star constellations!
-- • Sweeping ethereal emerald-turquoise & gold star-crested ribbon dorsal and ventral fins
-- • Luminous golden starlight forehead crest + radiant winged pectoral ribbons + crescent star-tail!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local AbyssalStarfin = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	abyssNavy = { color = Color3.fromRGB(14, 28, 54), material = Enum.Material.SmoothPlastic, studs = false },
	deepTeal = { color = Color3.fromRGB(22, 92, 108), material = Enum.Material.SmoothPlastic, studs = false },
	seaEmerald = { color = Color3.fromRGB(38, 192, 168), material = Enum.Material.SmoothPlastic, studs = false },
	glowEmerald = { color = Color3.fromRGB(64, 248, 210), material = Enum.Material.Neon, studs = false },
	starGold = { color = Color3.fromRGB(255, 228, 86), material = Enum.Material.Neon, studs = false },
	starWhite = { color = Color3.fromRGB(246, 252, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Sleek nocturnal star-speckled abyssal body (z = -12 .. +12)
	for z = -12, 12 do
		local t = (z + 12) / 24
		local prof = math.sin(math.clamp(t * 0.92 + 0.08, 0.08, 1) * math.pi)
		local rx = math.max(1.15, 3.0 * (prof ^ 0.62) * (1 - t * 0.34))
		local ry = math.max(1.3, 3.85 * (prof ^ 0.60) * (1 - t * 0.36))

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				local nx = x / rx
				local ny = y / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "abyssNavy"
					if y <= -ry + 1.0 then
						role = "deepTeal"
					elseif math.abs(x) >= rx - 1.0 and ((z * 3 + y * 5) % 11 == 0) then
						role = "starGold" -- constellation stars along dark flank!
					elseif math.abs(x) >= rx - 1.0 and ((z * 2 + y * 3) % 9 == 0) then
						role = "glowEmerald"
					elseif y >= ry - 1.0 then
						role = "deepTeal"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Sculpted sleek nocturnal head, glowing starlight brow gem & golden eyes (z = -16 .. -11)
	g:fillBox(-2, -1, -14, 2, 2, -12, "abyssNavy", false)
	g:fillBox(-1, 0, -16, 1, 1, -14, "deepTeal", false)
	g:set(0, 1, -16, "glowEmerald")
	-- Glowing starlight brow crown!
	g:set(0, 3, -13, "starGold")
	g:set(0, 4, -12, "starWhite")
	g:set(0, 3, -11, "glowEmerald")
	for _, s in ipairs({ -1, 1 }) do
		g:set(2 * s, 1, -13, "starGold")
		g:set(2 * s, 1, -12, "starWhite")
	end

	-- 2. Sweeping Ethereal Star-Crested Dorsal & Ventral Ribbon Fins (z = -8 .. +10)
	for z = -8, 10 do
		local u = (z + 8) / 18
		local topH = math.floor(4 + math.sin(u * math.pi * 0.9 + 0.15) * 5.2 + 0.5)
		for y = 3, topH do
			local role = "seaEmerald"
			if y == topH then
				role = if z % 2 == 0 then "starGold" else "glowEmerald"
			elseif y == topH - 1 then
				role = "glowEmerald"
			elseif y == 3 then
				role = "deepTeal"
			end
			g:set(0, y, z, role)
		end

		if z >= -1 then
			local botH = math.floor(3 + math.sin(((z + 1) / 11) * math.pi) * 3.4)
			for y = 3, botH do
				local role = if y == botH then "starGold" elseif y == botH - 1 then "glowEmerald" else "deepTeal"
				g:set(0, -y, z, role)
			end
		end
	end

	-- 3. Flowing Luminous Ribbon Pectoral Wing Fins (x = ±3 .. ±10)
	for ix = 3, 10 do
		local frac = (ix - 3) / 7
		local zLead = math.floor(-7 + frac * 6.5)
		local zTrail = math.floor(-2 + frac * 6.0)
		local yPos = math.floor(-1 - frac * 1.8)
		for z = zLead, zTrail do
			local role = "seaEmerald"
			if ix >= 9 or z == zTrail then
				role = if (ix + z) % 2 == 0 then "starGold" else "glowEmerald"
			elseif ix <= 5 then
				role = "deepTeal"
			end
			g:setMirrored(ix, yPos, z, role)
		end
	end

	-- 4. Radiant Crescent Star-Tail (z = +12 .. +21 -> TailSegment!)
	g:fillBox(-1, -1, 12, 1, 1, 13, "deepTeal", false)
	for i = 1, 9 do
		local u = i / 9
		local z = 12 + i
		local outerY = math.floor(1.5 + u * 6.6 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.16) * 3.8) + 0.5)
		for y = innerY, outerY do
			local role = "seaEmerald"
			if y == outerY or i == 9 then
				role = if i >= 7 then "starWhite" else "starGold"
			elseif y == outerY - 1 or i >= 6 then
				role = "glowEmerald"
			elseif i <= 3 then
				role = "abyssNavy"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function AbyssalStarfin.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "AbyssalStarfin",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 12,
		tailPivotY = 0,
		swimStyle = "Graceful",
		glowColor = Color3.fromRGB(64, 248, 210),
		glowBrightness = 1.05,
		glowRange = 11,
		sparkleRate = 18,
		sparkleColorA = Color3.fromRGB(64, 248, 210),
		sparkleColorB = Color3.fromRGB(255, 228, 86),
	})
end

return AbyssalStarfin
