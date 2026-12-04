--!strict

-- Unified MagicaVoxel Fish Model: "ReefClownfish"
-- Blueprint-faithful vibrant reef clownfish (~1.2m x 0.6m x 0.5m):
-- • Plump vibrant Clownfish Orange torso shaded with Deep Orange
-- • 3 iconic crisp Black-bordered White vertical stripes (Head Collar, Mid Saddle, Tail Wrist)
-- • Large friendly dark eyes with glowing Gold-Amber rim & bright white catchlight + cute open mouth
-- • Two-lobe rounded Dorsal Fin, broad rounded Paddle Pectorals, Pelvic & Anal Fins — all Black-rimmed
-- • Broad rounded Fan Caudal Tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local ReefClownfish = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	clownOrange = { color = Color3.fromRGB(252, 114, 18), material = Enum.Material.SmoothPlastic, studs = false },
	deepOrange = { color = Color3.fromRGB(186, 62, 14), material = Enum.Material.SmoothPlastic, studs = false },
	stripeWhite = { color = Color3.fromRGB(246, 248, 252), material = Enum.Material.SmoothPlastic, studs = false },
	blackAccent = { color = Color3.fromRGB(18, 20, 28), material = Enum.Material.SmoothPlastic, studs = false },
	mouthDark = { color = Color3.fromRGB(84, 24, 18), material = Enum.Material.SmoothPlastic, studs = false },
	goldGlow = { color = Color3.fromRGB(255, 206, 66), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. PLUMP CLOWNFISH BODY & 3 BLACK-BORDERED WHITE STRIPES (z = -11 .. +8)
	------------------------------------------------------------------------
	for z = -11, 8 do
		local t = (z + 11) / 19
		-- Chunky rounded reef-clownfish profile (wider & rounder than minnow)
		local profile = math.sin(math.clamp(t * 0.9 + 0.1, 0.08, 1) * math.pi)
		local rx = math.max(1.3, 4.4 * (profile ^ 0.65) * (1 - t * 0.30))
		local ry = math.max(1.4, 4.7 * (profile ^ 0.62) * (1 - t * 0.28))
		local cy = 0.05 - t * 0.15

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					-- Compute curved stripe coordinates for all 3 iconic clownfish bands
					local headCurve = -5.4 + math.abs(y) * 0.25
					local midCurve = 0.6 - math.max(0, 1.5 - math.abs(y)) * 0.55
					local tailCurve = 6.2

					local dHead = math.abs(z - headCurve)
					local dMid = math.abs(z - midCurve)
					local dTail = math.abs(z - tailCurve)

					local role = "clownOrange"
					if dHead <= 0.95 or dMid <= 1.15 or dTail <= 0.85 then
						role = "stripeWhite"
					elseif dHead <= 1.85 or dMid <= 2.05 or dTail <= 1.65 then
						role = "blackAccent"
					elseif y >= cy + ry - 1.1 or y <= cy - ry + 1.1 then
						role = "deepOrange"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Plump rounded orange nose & friendly little smiling mouth (z = -12 .. -10)
	g:fillBox(-1, 0, -12, 1, 1, -11, "clownOrange", false)
	g:fillBox(-1, -1, -11, 1, -1, -10, "mouthDark", false)
	g:fillBox(-1, -2, -11, 1, -2, -10, "deepOrange", false)

	------------------------------------------------------------------------
	-- 2. BIG CUTE EYES (Black pupil + Warm Gold-Amber ring + White Sparkle!)
	------------------------------------------------------------------------
	for _, s in ipairs({ -1, 1 }) do
		local ex = 4 * s
		g:set(ex, 1, -8, "blackAccent")
		g:set(ex, 2, -8, "blackAccent")
		g:set(ex, 1, -9, "blackAccent")
		g:set(ex, 0, -8, "goldGlow")
		g:set(ex, 1, -7, "goldGlow")
		g:set(ex, 2, -7, "stripeWhite")
		g:set(ex, 2, -9, "stripeWhite")
	end

	------------------------------------------------------------------------
	-- 3. TWO-LOBE ROUNDED DORSAL FIN WITH BLACK OUTER RIM (z = -5 .. +6)
	------------------------------------------------------------------------
	g:drawFinBlade(-5, 6, function(u)
		return 4 - u * 1.4
	end, function(u)
		-- Classic clownfish double-arch dorsal silhouette (dip near u = 0.56)
		local arch1 = math.sin(math.clamp(u / 0.58, 0, 1) * math.pi) * 3.8
		local arch2 = math.sin(math.clamp((u - 0.50) / 0.50, 0, 1) * math.pi) * 3.1
		return 4 + math.max(arch1, arch2) - u * 1.1
	end, 0, function(u, v)
		if v >= 0.80 or u <= 0.06 or u >= 0.94 then
			return "blackAccent"
		elseif u >= 0.36 and u <= 0.52 and v <= 0.45 then
			return "stripeWhite"
		elseif v >= 0.58 then
			return "deepOrange"
		elseif v <= 0.22 and u >= 0.15 and u <= 0.4 then
			return "goldGlow"
		end
		return "clownOrange"
	end, false)

	------------------------------------------------------------------------
	-- 4. BROAD ROUNDED PADDLE PECTORAL, PELVIC & ANAL FINS (BLACK-RIMMED)
	------------------------------------------------------------------------
	-- Classic wide rounded clownfish paddle pectorals
	for ix = 0, 5 do
		local u = ix / 5
		local px = 3 + ix
		local halfH = math.floor(1.4 + math.sin(u * math.pi) * 2.1 + 0.5)
		local pzBase = math.floor(-2 + u * 4.0 + 0.5)
		for dy = -halfH, halfH do
			local py = -1 + dy
			local isRim = (ix == 5) or (math.abs(dy) == halfH)
			local role = if isRim then "blackAccent" elseif ix >= 3 then "deepOrange" else "clownOrange"
			g:setMirrored(px, py, pzBase, role)
			if ix <= 3 then
				g:setMirrored(px, py, pzBase + 1, if isRim then "blackAccent" else "clownOrange")
			end
		end
	end

	-- Rounded black-trimmed lower pelvic fins
	for i = 0, 3 do
		local u = i / 3
		g:setMirrored(2, -4 - i, -1 + i, if i == 3 then "blackAccent" else "clownOrange")
		g:setMirrored(2, -4 - i, 0 + i, if i >= 2 then "blackAccent" else "deepOrange")
		if u < 0.7 then
			g:setMirrored(1, -4 - i, 0 + i, "clownOrange")
		end
	end

	-- Rounded black-rimmed rear anal fin
	g:drawFinBlade(2, 6, function(_)
		return -3
	end, function(u)
		return -3.5 - math.sin(math.clamp(u, 0.05, 0.95) * math.pi) * 2.8
	end, 0, function(u, v)
		if v >= 0.78 or u <= 0.08 or u >= 0.92 then
			return "blackAccent"
		elseif v >= 0.52 then
			return "deepOrange"
		end
		return "clownOrange"
	end, false)

	------------------------------------------------------------------------
	-- 5. BROAD ROUNDED FAN CAUDAL TAIL (z = +8 .. +16, TailSegment!)
	------------------------------------------------------------------------
	-- Rounded paddle tail (NOT forked — true clownfish silhouette!)
	for i = 0, 8 do
		local u = i / 8
		local z = 8 + i
		local maxY = math.floor(1.4 + math.sin(math.clamp(u * 0.72 + 0.14, 0.1, 0.96) * math.pi) * 4.4 + 0.5)
		-- Slightly round off the trailing arc at the very back
		if i == 8 then
			maxY = math.max(2, maxY - 2)
		elseif i == 7 then
			maxY = math.max(3, maxY - 1)
		end

		for y = -maxY, maxY do
			local distEdge = maxY - math.abs(y)
			local isOuterRim = (i >= 7) or (distEdge == 0)
			local role = "clownOrange"
			if i == 0 and math.abs(y) <= 2 then
				role = "blackAccent"
			elseif isOuterRim then
				role = "blackAccent"
			elseif i == 6 or distEdge == 1 then
				role = "deepOrange"
			elseif (y % 2 == 0) and i >= 2 and i <= 5 then
				role = "clownOrange"
			end
			g:set(0, y, z, role)
			if i <= 2 and math.abs(y) <= 2 then
				g:setMirrored(1, y, z, if i == 0 then "blackAccent" else "clownOrange")
			end
		end
	end

	cachedGrid = g
	return g
end

function ReefClownfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "ReefClownfish",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(16, 16, 22),
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return ReefClownfish
