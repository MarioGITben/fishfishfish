--!strict

-- Unified MagicaVoxel Fish Model: "SunnyMinnow"
-- Blueprint-faithful cheerful starter minnow (~1.2m x 0.6m x 0.5m):
-- • Bright Sunny Yellow upper body & Cloud White / Soft Silver underbelly
-- • Sunset Orange sunburst flank markings & curved gill accents
-- • Large expressive Indigo + Sky Blue eyes with crisp white sparkle + smiling Coral mouth
-- • 4-spike Sun-Ray Dorsal Crest glowing at the tips
-- • Lively Pectoral, Pelvic & Anal Fins + Wide Forked Sun-Ray Caudal Tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SunnyMinnow = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	sunnyYellow = { color = Color3.fromRGB(255, 206, 38), material = Enum.Material.SmoothPlastic, studs = false },
	sunsetOrange = { color = Color3.fromRGB(246, 134, 24), material = Enum.Material.SmoothPlastic, studs = false },
	cloudWhite = { color = Color3.fromRGB(248, 250, 255), material = Enum.Material.SmoothPlastic, studs = false },
	softSilver = { color = Color3.fromRGB(214, 224, 238), material = Enum.Material.SmoothPlastic, studs = false },
	skyBlue = { color = Color3.fromRGB(66, 182, 255), material = Enum.Material.SmoothPlastic, studs = false },
	eyeIndigo = { color = Color3.fromRGB(22, 28, 60), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCoral = { color = Color3.fromRGB(204, 68, 56), material = Enum.Material.SmoothPlastic, studs = false },
	glowYellow = { color = Color3.fromRGB(255, 242, 128), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. PLUMP TEARDROP BODY CORE (z = -11 .. +8)
	------------------------------------------------------------------------
	for z = -11, 8 do
		local t = (z + 11) / 19 -- 0 at snout tip -> 1 at tail wrist
		-- Plump rounded minnow curve peaking around z = -3
		local profile = math.sin(math.clamp(t * 0.92 + 0.08, 0.05, 1) * math.pi)
		local rx = math.max(1.15, 4.15 * (profile ^ 0.72) * (1 - t * 0.34))
		local ry = math.max(1.2, 4.35 * (profile ^ 0.68) * (1 - t * 0.32))
		local cy = 0.05 - t * 0.25

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "sunnyYellow"
					-- Diagonal white-cheek / cloud-white belly sweeping smoothly upward toward the tail
					local bellyLine = cy - 0.55 + math.max(0, (z + 5) * 0.04)
					if y <= cy - ry + 1.1 then
						role = "softSilver"
					elseif y <= bellyLine then
						role = "cloudWhite"
					elseif y <= bellyLine + 0.85 and z >= -5 and z <= 4 then
						role = "sunsetOrange"
					elseif y >= cy + ry - 1.05 and z >= -6 and z <= 5 then
						role = "sunsetOrange"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Stylized sunset-orange sunburst flank accents (mid-body cheeks & rear flank)
		if z >= -3 and z <= 5 then
			local flankX = math.max(2, math.floor(rx + 0.3))
			if z == -4 or z == -3 then
				-- Curved warm orange gill accent
				g:setMirrored(flankX, 0, z, "sunsetOrange")
				g:setMirrored(flankX, -1, z + 1, "sunsetOrange")
			elseif z == 0 or z == 2 or z == 4 then
				-- Sunburst flank rays
				g:setMirrored(flankX, 2, z, "glowYellow")
				g:setMirrored(flankX, 1, z, "sunsetOrange")
				g:setMirrored(flankX, 0, z + 1, "sunsetOrange")
			end
		end
	end

	-- Cute rounded snout & open smiling coral mouth (z = -12 .. -10)
	g:fillBox(-1, 0, -12, 1, 1, -11, "sunnyYellow", false)
	g:set(0, 1, -12, "glowYellow")
	g:fillBox(-1, -1, -11, 1, -1, -10, "mouthCoral", false)
	g:fillBox(-1, -2, -11, 1, -2, -10, "cloudWhite", false)
	g:setMirrored(2, -1, -10, "cloudWhite")

	------------------------------------------------------------------------
	-- 2. BIG EXPRESSIVE EYES (Indigo + Sky Blue lower iris + White Sparkle!)
	------------------------------------------------------------------------
	-- Placed on rounded front cheeks (z = -9 .. -7, y = 0 .. +2)
	for _, s in ipairs({ -1, 1 }) do
		local ex = 3 * s
		local exOut = 4 * s
		-- Outer white/orange cheek surround
		g:set(ex, 2, -8, "sunnyYellow")
		g:set(ex, -1, -8, "cloudWhite")
		-- Large glossy indigo orb
		g:set(exOut, 1, -8, "eyeIndigo")
		g:set(exOut, 2, -8, "eyeIndigo")
		g:set(exOut, 1, -7, "eyeIndigo")
		g:set(exOut, 2, -7, "eyeIndigo")
		g:set(exOut, 1, -9, "eyeIndigo")
		-- Bright sky-blue lower iris crescent
		g:set(exOut, 0, -8, "skyBlue")
		g:set(exOut, 0, -7, "skyBlue")
		-- Crisp white upper-front sparkle catchlight!
		g:set(exOut, 2, -9, "cloudWhite")
	end

	------------------------------------------------------------------------
	-- 3. 4-SPIKE SUN-RAY DORSAL CREST (z = -7 .. +6)
	------------------------------------------------------------------------
	local spikes = {
		{ zBase = -6, yBase = 4, height = 3, sweep = 2 },
		{ zBase = -3, yBase = 4, height = 5, sweep = 3 },
		{ zBase = 0, yBase = 4, height = 5, sweep = 3 },
		{ zBase = 3, yBase = 3, height = 4, sweep = 3 },
	}
	for _, sp in ipairs(spikes) do
		for step = 0, sp.height do
			local frac = step / sp.height
			local y = sp.yBase + step
			local z = math.floor(sp.zBase + frac * sp.sweep + 0.5)
			local role = if frac >= 0.78 then "glowYellow" elseif frac <= 0.25 then "sunsetOrange" else "sunnyYellow"
			g:set(0, y, z, role)
			-- Thicker lower blade
			if frac < 0.65 then
				g:set(0, y, z + 1, "sunnyYellow")
				if frac < 0.35 then
					g:setMirrored(1, y, z, "sunsetOrange")
				end
			end
		end
	end

	------------------------------------------------------------------------
	-- 4. OUTWARD-SWEPT PECTORAL FINS, PELVIC FINS & ANAL FIN
	------------------------------------------------------------------------
	-- Pectoral wing fins sweeping gently out & back from lower cheeks
	for i = 0, 5 do
		local frac = i / 5
		local px = 3 + i
		local py = math.floor(-1 - frac * 2.2 + 0.5)
		local pz = math.floor(-4 + frac * 4.2 + 0.5)
		local role = if frac >= 0.8 then "cloudWhite" elseif frac <= 0.3 then "sunsetOrange" else "sunnyYellow"
		g:setMirrored(px, py, pz, role)
		g:setMirrored(px, py, pz + 1, if frac >= 0.7 then "glowYellow" else "sunnyYellow")
		if i <= 3 then
			g:setMirrored(px, py - 1, pz + 1, "sunsetOrange")
		end
	end

	-- Dainty lower pelvic fins
	for i = 0, 3 do
		local frac = i / 3
		g:setMirrored(2, -4 - i, -1 + i, if frac >= 0.75 then "cloudWhite" else "sunnyYellow")
		if i <= 2 then
			g:setMirrored(1, -4 - i, 0 + i, "sunsetOrange")
		end
	end

	-- Small rear anal fin
	g:drawFinBlade(3, 6, function(_)
		return -2
	end, function(u)
		return -3 - u * 2
	end, 0, function(_, v)
		if v >= 0.8 then
			return "cloudWhite"
		elseif v <= 0.3 then
			return "sunsetOrange"
		end
		return "sunnyYellow"
	end, false)

	------------------------------------------------------------------------
	-- 5. WIDE FORKED SUN-RAY CAUDAL TAIL FIN (z = +8 .. +17, TailSegment!)
	------------------------------------------------------------------------
	-- Narrow peduncle collar at z = 8
	g:fillBox(-1, -1, 8, 1, 1, 8, "sunsetOrange", false)
	g:set(0, 0, 8, "cloudWhite")

	-- Upper and lower sweeping sun-ray tail lobes
	for i = 1, 9 do
		local u = i / 9
		local z = 8 + i
		local outerY = math.floor(1 + u * 6.4 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.15) * 3.1) + 0.5)

		for y = innerY, outerY do
			local v = if outerY == innerY then 1 else (y - innerY) / (outerY - innerY)
			local role = "sunnyYellow"
			if v >= 0.86 or u >= 0.88 then
				role = if y == outerY then "glowYellow" else "cloudWhite"
			elseif v <= 0.25 or u <= 0.25 then
				role = "sunsetOrange"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
			-- Slight root thickness near tail base
			if i <= 3 and math.abs(y) <= 2 then
				g:setMirrored(1, y, z, "sunsetOrange")
				g:setMirrored(1, -y, z, "sunsetOrange")
			end
		end
	end

	cachedGrid = g
	return g
end

function SunnyMinnow.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "SunnyMinnow",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(24, 18, 12),
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return SunnyMinnow
