--!strict

-- Unified MagicaVoxel Fish Model: "LagoonTrigger"
-- Blueprint-faithful futuristic speed-predator (~2.2m x 0.8m x 0.7m):
-- • Razor-pointed Ice White & Deep Ocean Blue armored head + glowing Neon Cyan chin spike
-- • 3 angled glowing Neon Cyan gill slits + signature circular glowing Neon Cyan Flank Ring Accent!
-- • Forward dorsal trigger spikes sweeping into a long Lilac-edged Aqua Cyan dorsal blade
-- • Swept armored wing Pectoral, Pelvic & Anal fins trimmed in Lilac Purple & Neon Cyan tips
-- • Dramatic deep-forked Scythe Caudal Tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local LagoonTrigger = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	deepOceanBlue = { color = Color3.fromRGB(18, 36, 86), material = Enum.Material.SmoothPlastic, studs = false },
	darkNavy = { color = Color3.fromRGB(10, 18, 42), material = Enum.Material.SmoothPlastic, studs = false },
	iceWhite = { color = Color3.fromRGB(228, 238, 250), material = Enum.Material.SmoothPlastic, studs = false },
	aquaCyan = { color = Color3.fromRGB(42, 178, 232), material = Enum.Material.SmoothPlastic, studs = false },
	lilacPurple = { color = Color3.fromRGB(142, 114, 242), material = Enum.Material.SmoothPlastic, studs = false },
	neonCyan = { color = Color3.fromRGB(46, 234, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. SLEEK ARMORED HYDRO-BODY CORE (z = -14 .. +10)
	------------------------------------------------------------------------
	for z = -14, 10 do
		local t = (z + 14) / 24
		-- Sleek predator diamond-torpedo silhouette (sharp nose, angular shoulders, narrow tail wrist)
		local rx: number
		local ry: number
		if z <= -5 then
			local f = (z + 14) / 9
			rx = 0.9 + f * 3.1
			ry = 0.9 + f * 3.4
		else
			local f = (z + 5) / 15
			rx = math.max(1.1, 4.0 * (1 - f * 0.72))
			ry = math.max(1.15, 4.3 * (1 - f * 0.70))
		end
		local cy = 0.05 - t * 0.15

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				-- Sleek angular faceted diamond armor cross-section!
				local d = nx * nx + ny * ny + math.abs(nx) * math.abs(ny) * 0.35
				if d <= 1.0 then
					local role = "deepOceanBlue"
					-- Angular ice-white armor plates framing upper snout, mid-flank & belly spine
					if y >= cy + ry - 1.05 and z <= 2 then
						role = if (z % 4 == 0) then "lilacPurple" else "iceWhite"
					elseif y <= cy - ry + 1.05 then
						role = if z >= -2 and z <= 6 then "iceWhite" else "deepOceanBlue"
					elseif z >= -11 and z <= -6 and y >= 0 and math.abs(x) >= math.floor(rx) - 1 then
						role = "iceWhite"
					elseif z >= 1 and z <= 8 and y == 0 and math.abs(x) >= math.floor(rx) - 1 then
						role = "iceWhite"
					elseif (z == -4 or z == 2 or z == 7) and math.abs(x) >= math.floor(rx) - 1 then
						role = "darkNavy"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Razor-pointed armored nose tip + glowing Neon Cyan chin spike!
	g:set(0, 0, -16, "iceWhite")
	g:fillBox(-1, 0, -15, 1, 0, -14, "iceWhite", false)
	g:set(0, 1, -15, "neonCyan")
	-- Glowing chin spike under lower jaw (z = -12)
	g:drawConeSpike(0, -1.5, -11, 0, -1, -0.4, 2.2, 0.7, "iceWhite", "neonCyan", false)
	-- Swept Ice-White helmet crown ridge above eyes
	g:drawLine(0, 2, -13, 0, 5, -5, "iceWhite", false)
	g:drawLine(0, 3, -12, 0, 5, -6, "lilacPurple", false)

	------------------------------------------------------------------------
	-- 2. BLAZING NEON CYAN EYES, 3 GLOWING GILL SLITS & CIRCULAR FLANK RING!
	------------------------------------------------------------------------
	-- Fierce angular glowing cyan eyes set into dark navy visor
	for _, s in ipairs({ -1, 1 }) do
		local ex = 3 * s
		g:set(ex, 1, -11, "darkNavy")
		g:set(ex, 1, -10, "darkNavy")
		g:set(ex, 0, -11, "neonCyan")
		g:set(ex, 0, -10, "neonCyan")
		g:set(ex, 1, -12, "iceWhite")
		g:set(ex, -1, -10, "iceWhite")
	end

	-- 3 angled glowing Neon Cyan gill slits behind cheeks (z = -7, -6, -5)
	for idx, gz in ipairs({ -7, -5, -3 }) do
		local gx = 4
		g:setMirrored(gx, 1, gz, "neonCyan")
		g:setMirrored(gx, 0, gz, "neonCyan")
		g:setMirrored(gx, -1, gz + 1, "aquaCyan")
		if idx < 3 then
			g:setMirrored(gx, 1, gz + 1, "darkNavy")
		end
	end

	-- SIGNATURE CIRCULAR GLOWING NEON CYAN FLANK RING (centered around z = 0, y = 0)!
	local ringPts = {
		{ dy = 2, dz = 0 },
		{ dy = 1, dz = -1 },
		{ dy = 1, dz = 1 },
		{ dy = 0, dz = -2 },
		{ dy = 0, dz = 2 },
		{ dy = -1, dz = -1 },
		{ dy = -1, dz = 1 },
		{ dy = -2, dz = 0 },
	}
	-- Recessed dark navy socket behind the glowing ring
	for dy = -1, 1 do
		for dz = -1, 1 do
			g:setMirrored(4, dy, dz, "darkNavy")
		end
	end
	for _, pt in ipairs(ringPts) do
		g:setMirrored(4, pt.dy, pt.dz, "neonCyan")
	end

	------------------------------------------------------------------------
	-- 3. TRIGGER SPIKES & LONG SWEPT LILAC-EDGED DORSAL FIN (z = -6 .. +8)
	------------------------------------------------------------------------
	-- Forward dorsal trigger spines
	g:drawConeSpike(0, 4, -5, 0, 1, 0.85, 3.0, 0.6, "iceWhite", "lilacPurple", false)

	-- Sweeping razor dorsal blade (Lilac Purple leading spine -> Aqua Cyan web -> Neon Cyan tip!)
	g:drawFinBlade(-3, 7, function(u)
		return 3.5 - u * 2.2
	end, function(u)
		-- Long dramatic swept sail peaking near rear
		return 4.5 + u * 5.2 - (if u > 0.72 then (u - 0.72) * 14 else 0)
	end, 0, function(u, v)
		if u <= 0.16 then
			return "lilacPurple"
		elseif v >= 0.82 then
			return "neonCyan"
		elseif v >= 0.45 then
			return "aquaCyan"
		elseif u >= 0.78 then
			return "neonCyan"
		end
		return "deepOceanBlue"
	end, false)

	------------------------------------------------------------------------
	-- 4. SWEPT WING PECTORAL, PELVIC & ANAL FINS
	------------------------------------------------------------------------
	-- Long swept razor pectoral wings
	for i = 0, 6 do
		local u = i / 6
		local px = 3 + i
		local py = math.floor(-1 - u * 3.6 + 0.5)
		local pz = math.floor(-4 + u * 6.2 + 0.5)
		g:setMirrored(px, py, pz, if u >= 0.72 then "neonCyan" else "lilacPurple")
		g:setMirrored(px, py, pz + 1, if u >= 0.6 then "neonCyan" else "aquaCyan")
		if i <= 4 then
			g:setMirrored(px, py + 1, pz + 1, "deepOceanBlue")
		end
	end

	-- Sharp swept pelvic fins
	for i = 0, 3 do
		g:setMirrored(2, -4 - i, -1 + i, if i == 3 then "neonCyan" else "lilacPurple")
		g:setMirrored(2, -4 - i, 0 + i, if i >= 2 then "aquaCyan" else "deepOceanBlue")
	end

	-- Sharp swept rear anal fin
	g:drawFinBlade(3, 8, function(_)
		return -2
	end, function(u)
		return -2.5 - u * 3.2 + (if u > 0.7 then (u - 0.7) * 6 else 0)
	end, 0, function(u, v)
		if u <= 0.2 then
			return "lilacPurple"
		elseif v >= 0.78 then
			return "neonCyan"
		end
		return "aquaCyan"
	end, false)

	------------------------------------------------------------------------
	-- 5. SCYTHE-FORKED CAUDAL TAIL FIN (z = +10 .. +21, TailSegment!)
	------------------------------------------------------------------------
	g:fillBox(-1, -1, 10, 1, 1, 10, "iceWhite", false)
	g:set(0, 0, 10, "darkNavy")

	for i = 1, 11 do
		local u = i / 11
		local z = 10 + i
		local outerY = math.floor(1.0 + u * 7.8 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.14) * 5.2) + 0.5)

		for y = innerY, outerY do
			local distOuter = outerY - y
			local role = "deepOceanBlue"
			if u >= 0.84 or y == outerY and u >= 0.62 then
				role = "neonCyan"
			elseif distOuter == 0 then
				role = "lilacPurple"
			elseif distOuter == 1 or y == innerY then
				role = "aquaCyan"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
			if i <= 3 and y <= 2 then
				g:setMirrored(1, y, z, "lilacPurple")
				g:setMirrored(1, -y, z, "lilacPurple")
			end
		end
	end

	cachedGrid = g
	return g
end

function LagoonTrigger.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "LagoonTrigger",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(10, 16, 36),
		tailSplitZ = 10,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(46, 234, 255),
		glowBrightness = 0.75,
		glowRange = 8,
		swimStyle = "Dart",
	})
end

return LagoonTrigger
