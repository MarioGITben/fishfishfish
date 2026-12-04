--!strict

-- Unified MagicaVoxel Fish Model: "BrickPerch"
-- Blueprint-faithful masonry-armored perch (~1.4m x 0.7m x 0.5m):
-- • Chunky high-backed perch body sculpted in staggered Brick Red / Clay Orange / Sand Beige masonry
-- • Rugged sandstone lower jaw, sloped terracotta brow & glowing Amber eyes
-- • 5 stepped stone-tipped brick dorsal spines + rear stone-brick dorsal tuft
-- • Sturdy Clay Orange / Brick Red fins bordered in weathered Stone Gray capstones
-- • Broad masonry-capped forked perch tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local BrickPerch = {}

local VOXEL_SIZE = 0.115

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	brickRed = { color = Color3.fromRGB(196, 62, 34), material = Enum.Material.SmoothPlastic, studs = false },
	clayOrange = { color = Color3.fromRGB(238, 122, 36), material = Enum.Material.SmoothPlastic, studs = false },
	sandBeige = { color = Color3.fromRGB(224, 192, 148), material = Enum.Material.SmoothPlastic, studs = false },
	stoneGray = { color = Color3.fromRGB(96, 82, 86), material = Enum.Material.SmoothPlastic, studs = false },
	mortarDark = { color = Color3.fromRGB(42, 30, 32), material = Enum.Material.SmoothPlastic, studs = false },
	amberGlow = { color = Color3.fromRGB(255, 194, 48), material = Enum.Material.Neon, studs = false },
	whiteSpark = { color = Color3.fromRGB(252, 248, 240), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. STAGGERED MASONRY-BRICK PERCH TORSO (z = -12 .. +8)
	------------------------------------------------------------------------
	for z = -12, 8 do
		local t = (z + 12) / 20
		-- Chunky high-backed perch profile
		local profile = math.sin(math.clamp(t * 0.90 + 0.08, 0.06, 1) * math.pi)
		local rx = math.max(1.2, 4.1 * (profile ^ 0.70) * (1 - t * 0.34))
		local ry = math.max(1.3, 4.8 * (profile ^ 0.66) * (1 - t * 0.32))
		local cy = 0.1 - t * 0.25

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				-- Slightly squared-off brick-like cross section (superellipse feel)
				local d = (nx * nx + ny * ny) * 0.85 + math.max(math.abs(nx), math.abs(ny)) * 0.20
				if d <= 1.02 then
					-- True staggered running-bond masonry brick pattern!
					local brickRow = math.floor((y + 10) / 2)
					local brickCol = math.floor((z + 16 + (brickRow % 2) * 2) / 3)
					local hash = (brickRow * 7 + brickCol * 13) % 11

					local role = "brickRed"
					if y <= cy - 1.1 then
						-- Rugged sandstone belly blocks
						role = if (hash == 0 or hash == 5) then "clayOrange" else "sandBeige"
					elseif y <= cy + 0.4 then
						-- Transition band: alternating sand beige, clay orange & dark stone blocks
						if hash <= 3 then
							role = "sandBeige"
						elseif hash <= 6 then
							role = "clayOrange"
						elseif hash == 7 then
							role = "stoneGray"
						else
							role = "brickRed"
						end
					else
						-- Upper masonry wall: bold terracotta brickRed + fired clayOrange + stone accents
						if hash <= 4 then
							role = "brickRed"
						elseif hash <= 8 then
							role = "clayOrange"
						else
							role = "stoneGray"
						end
					end

					-- Crisp recessed mortar seam along gill collar (z = -5)
					if z == -5 and y >= -2 and y <= 2 and math.abs(x) >= math.floor(rx) - 1 then
						role = "stoneGray"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Heavy sandstone lower jaw, chunky open mouth & terracotta snout (z = -13 .. -10)
	g:fillBox(-1, 0, -13, 1, 1, -12, "brickRed", false)
	g:set(0, 1, -13, "clayOrange")
	g:fillBox(-1, -1, -12, 1, -1, -11, "mortarDark", false)
	g:fillBox(-2, -2, -12, 2, -2, -10, "sandBeige", false)
	g:fillBox(-1, -2, -13, 1, -2, -12, "sandBeige", false)

	------------------------------------------------------------------------
	-- 2. RUGGED STONE BROW & GLOWING AMBER EYES
	------------------------------------------------------------------------
	for _, s in ipairs({ -1, 1 }) do
		local ex = 4 * s
		-- Heavy dark stone brow above eye
		g:set(ex - s, 3, -9, "stoneGray")
		g:set(ex - s, 3, -8, "stoneGray")
		-- Glowing amber iris + dark pupil + crisp sparkle
		g:set(ex, 1, -9, "mortarDark")
		g:set(ex, 2, -9, "mortarDark")
		g:set(ex, 1, -8, "mortarDark")
		g:set(ex, 0, -9, "amberGlow")
		g:set(ex, 0, -8, "amberGlow")
		g:set(ex, 1, -10, "amberGlow")
		g:set(ex, 2, -8, "amberGlow")
		g:set(ex, 2, -10, "whiteSpark")
	end

	------------------------------------------------------------------------
	-- 3. SPIKY MASONRY-BRICK DORSAL CREST (5 stone-tipped spines + rear tuft)
	------------------------------------------------------------------------
	local dorsalSpines = {
		{ z0 = -6, y0 = 4, len = 3, sweep = 2 },
		{ z0 = -4, y0 = 5, len = 4, sweep = 2 },
		{ z0 = -1, y0 = 5, len = 4, sweep = 3 },
		{ z0 = 2, y0 = 4, len = 4, sweep = 3 },
		{ z0 = 5, y0 = 3, len = 3, sweep = 2 },
	}
	for _, sp in ipairs(dorsalSpines) do
		for step = 0, sp.len do
			local f = step / sp.len
			local y = sp.y0 + step
			local z = math.floor(sp.z0 + f * sp.sweep + 0.5)
			local role = if f >= 0.72 then "stoneGray" elseif f >= 0.35 then "brickRed" else "clayOrange"
			g:set(0, y, z, role)
			if f < 0.7 then
				g:set(0, y, z + 1, if f < 0.35 then "clayOrange" else "brickRed")
			end
		end
	end

	------------------------------------------------------------------------
	-- 4. STURDY STONE-BORDERED PECTORAL, PELVIC & ANAL FINS
	------------------------------------------------------------------------
	for ix = 0, 5 do
		local u = ix / 5
		local px = 3 + ix
		local pz = math.floor(-3 + u * 4.5 + 0.5)
		local pyBase = math.floor(-1 - u * 2.0 + 0.5)
		for dy = -1, 1 do
			local py = pyBase + dy
			local role = if ix >= 4 then "stoneGray" elseif dy == 0 then "clayOrange" else "brickRed"
			g:setMirrored(px, py, pz, role)
			if ix <= 3 then
				g:setMirrored(px, py, pz + 1, "brickRed")
			end
		end
	end

	-- Sturdy lower pelvic fins
	for i = 0, 3 do
		g:setMirrored(2, -4 - i, -1 + i, if i == 3 then "stoneGray" else "clayOrange")
		g:setMirrored(2, -4 - i, 0 + i, if i >= 2 then "stoneGray" else "brickRed")
	end

	-- Sturdy stone-capped anal fin
	g:drawFinBlade(2, 6, function(_)
		return -3
	end, function(u)
		return -3.2 - u * 2.8
	end, 0, function(_, v)
		if v >= 0.72 then
			return "stoneGray"
		elseif v >= 0.38 then
			return "brickRed"
		end
		return "clayOrange"
	end, false)

	------------------------------------------------------------------------
	-- 5. BROAD MASONRY-CAPPED FORKED PERCH TAIL (z = +8 .. +17, TailSegment!)
	------------------------------------------------------------------------
	g:fillBox(-1, -1, 8, 1, 1, 8, "brickRed", false)
	for i = 1, 9 do
		local u = i / 9
		local z = 8 + i
		local outerY = math.floor(1.2 + u * 5.2 + 0.5)
		-- Gentle perch V-notch at the very back
		local notchY = if u > 0.62 then math.floor((u - 0.62) * 5.0) else 0

		for y = notchY, outerY do
			local distEdge = outerY - y
			local isCapstone = (i >= 7) or (distEdge == 0 and i >= 2)
			local role = "clayOrange"
			if isCapstone then
				role = "stoneGray"
			elseif (y % 2 == 0) or i <= 2 then
				role = "brickRed"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
			if i <= 2 and y <= 2 then
				g:setMirrored(1, y, z, "brickRed")
				g:setMirrored(1, -y, z, "brickRed")
			end
		end
	end

	cachedGrid = g
	return g
end

function BrickPerch.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "BrickPerch",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(26, 18, 18),
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return BrickPerch
