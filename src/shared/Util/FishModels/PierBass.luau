--!strict

-- Unified MagicaVoxel Fish Model: "PierBass"
-- Blueprint-faithful sporty pier bass (~1.4m x 0.6m x 0.5m):
-- • Streamlined Ocean Blue & Deep Navy mottled upper hull + jagged dark mid-flank bar + Silver-White belly
-- • Gold-rimmed Steel Gray gill plates & dashed Gold Accent lateral flank stripe
-- • Prominent sporty open bass jaw & bright glowing Golden-Amber eyes
-- • Two-stage spiky dorsal crest (6 Gold-tipped spines + rounded rear dorsal fin)
-- • Gold-bordered Pectorals, Pelvics, Anal Fin & athletic Forked Gold-Edged Tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local PierBass = {}

local VOXEL_SIZE = 0.115

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	oceanBlue = { color = Color3.fromRGB(42, 78, 128), material = Enum.Material.SmoothPlastic, studs = false },
	deepNavy = { color = Color3.fromRGB(22, 32, 54), material = Enum.Material.SmoothPlastic, studs = false },
	steelGray = { color = Color3.fromRGB(108, 124, 152), material = Enum.Material.SmoothPlastic, studs = false },
	whiteBelly = { color = Color3.fromRGB(228, 234, 244), material = Enum.Material.SmoothPlastic, studs = false },
	goldAccent = { color = Color3.fromRGB(238, 182, 62), material = Enum.Material.SmoothPlastic, studs = false },
	mouthDark = { color = Color3.fromRGB(36, 22, 28), material = Enum.Material.SmoothPlastic, studs = false },
	eyeGold = { color = Color3.fromRGB(255, 206, 68), material = Enum.Material.Neon, studs = false },
	whiteSpark = { color = Color3.fromRGB(252, 250, 246), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. STREAMLINED SPORT-BASS TORSO (z = -13 .. +9)
	------------------------------------------------------------------------
	for z = -13, 9 do
		local t = (z + 13) / 22
		local profile = math.sin(math.clamp(t * 0.90 + 0.08, 0.06, 1) * math.pi)
		local rx = math.max(1.15, 3.85 * (profile ^ 0.72) * (1 - t * 0.36))
		local ry = math.max(1.25, 4.35 * (profile ^ 0.68) * (1 - t * 0.34))
		local cy = 0.05 - t * 0.18

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "oceanBlue"
					-- Jagged dark-navy lateral bar running horizontally along mid-flank
					local jag = ((z + 14) % 3 == 0) and 1 or 0
					if y <= cy - 0.65 then
						role = if y <= cy - 1.5 then "whiteBelly" else "steelGray"
					elseif y <= cy + 0.45 + jag * 0.4 and math.abs(x) >= math.floor(rx) - 1 then
						role = "deepNavy"
					elseif y == math.floor(cy + 1.35) and z >= -5 and z <= 7 and (z % 2 == 0) and math.abs(x) >= math.floor(rx) - 1 then
						-- Signature dashed gold flank line!
						role = "goldAccent"
					elseif y >= cy + ry - 1.15 then
						role = if ((z + x) % 3 == 0) then "deepNavy" else "oceanBlue"
					else
						role = if ((z + y) % 4 == 0) then "steelGray" else "oceanBlue"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Gold-rimmed steel gill cover collar (z = -6 .. -5)
		if z == -6 or z == -5 then
			local gx = math.max(2, math.floor(rx + 0.35))
			g:setMirrored(gx, 1, z, if z == -5 then "goldAccent" else "steelGray")
			g:setMirrored(gx, 0, z, if z == -5 then "goldAccent" else "whiteBelly")
			g:setMirrored(gx, -1, z, if z == -5 then "goldAccent" else "whiteBelly")
		end
	end

	-- Prominent sporty open bass jaw & cheek plates (z = -14 .. -11)
	g:fillBox(-1, 0, -14, 1, 1, -13, "oceanBlue", false)
	g:set(0, 1, -14, "steelGray")
	g:fillBox(-1, -1, -13, 1, -1, -12, "mouthDark", false)
	g:fillBox(-2, -2, -13, 2, -2, -11, "whiteBelly", false)
	g:fillBox(-1, -2, -14, 1, -2, -13, "whiteBelly", false)

	------------------------------------------------------------------------
	-- 2. SHARP GOLDEN-AMBER BASS EYES
	------------------------------------------------------------------------
	for _, s in ipairs({ -1, 1 }) do
		local ex = 3 * s
		local exOut = 4 * s
		g:set(ex, 2, -10, "deepNavy")
		g:set(exOut, 1, -10, "deepNavy")
		g:set(exOut, 2, -10, "deepNavy")
		g:set(exOut, 0, -10, "eyeGold")
		g:set(exOut, 1, -11, "eyeGold")
		g:set(exOut, 1, -9, "eyeGold")
		g:set(exOut, 2, -9, "eyeGold")
		g:set(exOut, 2, -11, "whiteSpark")
	end

	------------------------------------------------------------------------
	-- 3. TWO-STAGE SPIKY DORSAL CREST (6 Gold-tipped spines + rear dorsal)
	------------------------------------------------------------------------
	local frontSpines = {
		{ z0 = -6, y0 = 4, len = 3, sweep = 2 },
		{ z0 = -4, y0 = 4, len = 4, sweep = 2 },
		{ z0 = -2, y0 = 4, len = 5, sweep = 2 },
		{ z0 = 0, y0 = 4, len = 4, sweep = 2 },
		{ z0 = 2, y0 = 3, len = 3, sweep = 2 },
	}
	for _, sp in ipairs(frontSpines) do
		for step = 0, sp.len do
			local f = step / sp.len
			local y = sp.y0 + step
			local z = math.floor(sp.z0 + f * sp.sweep + 0.5)
			local role = if f >= 0.78 then "goldAccent" elseif f <= 0.35 then "oceanBlue" else "deepNavy"
			g:set(0, y, z, role)
			if f < 0.72 then
				g:set(0, y, z + 1, "oceanBlue")
			end
		end
	end

	-- Rear soft dorsal fin with crisp gold border (z = +4 .. +8)
	g:drawFinBlade(4, 8, function(_)
		return 2
	end, function(u)
		return 3.5 + math.sin(math.clamp(u, 0.05, 0.95) * math.pi) * 2.4
	end, 0, function(_, v)
		if v >= 0.76 then
			return "goldAccent"
		elseif v <= 0.32 then
			return "oceanBlue"
		end
		return "deepNavy"
	end, false)

	------------------------------------------------------------------------
	-- 4. GOLD-EDGED PECTORAL, PELVIC & ANAL FINS
	------------------------------------------------------------------------
	for ix = 0, 5 do
		local u = ix / 5
		local px = 3 + ix
		local pz = math.floor(-4 + u * 4.5 + 0.5)
		local pyBase = math.floor(-1 - u * 1.8 + 0.5)
		for dy = -1, 1 do
			local py = pyBase + dy
			local role = if ix >= 4 then "goldAccent" elseif dy == 0 then "oceanBlue" else "deepNavy"
			g:setMirrored(px, py, pz, role)
			if ix <= 3 then
				g:setMirrored(px, py, pz + 1, "deepNavy")
			end
		end
	end

	-- Sporty gold-tipped lower pelvic fins
	for i = 0, 3 do
		g:setMirrored(2, -4 - i, -2 + i, if i == 3 then "goldAccent" else "oceanBlue")
		g:setMirrored(2, -4 - i, -1 + i, if i >= 2 then "goldAccent" else "deepNavy")
	end

	-- Gold-trimmed rear anal fin
	g:drawFinBlade(2, 7, function(_)
		return -2
	end, function(u)
		return -2.8 - math.sin(math.clamp(u, 0.08, 0.92) * math.pi) * 2.8
	end, 0, function(_, v)
		if v >= 0.74 then
			return "goldAccent"
		elseif v <= 0.35 then
			return "oceanBlue"
		end
		return "deepNavy"
	end, false)

	------------------------------------------------------------------------
	-- 5. ATHLETIC FORKED GOLD-BORDERED CAUDAL TAIL (z = +9 .. +18, TailSegment!)
	------------------------------------------------------------------------
	g:fillBox(-1, -1, 9, 1, 1, 9, "steelGray", false)
	g:set(0, 0, 9, "deepNavy")

	for i = 1, 9 do
		local u = i / 9
		local z = 9 + i
		local outerY = math.floor(1.1 + u * 5.6 + 0.5)
		local innerY = if u > 0.35 then math.floor((u - 0.35) * 4.2) else 0

		for y = innerY, outerY do
			local distOuter = outerY - y
			local isGoldEdge = (distOuter == 0) or (i == 9) or (y == innerY and u > 0.55)
			local role = "deepNavy"
			if isGoldEdge then
				role = "goldAccent"
			elseif (y % 2 == 0) then
				role = "oceanBlue"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
			if i <= 2 and y <= 2 then
				g:setMirrored(1, y, z, "oceanBlue")
				g:setMirrored(1, -y, z, "oceanBlue")
			end
		end
	end

	cachedGrid = g
	return g
end

function PierBass.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "PierBass",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(14, 18, 30),
		tailSplitZ = 9,
		tailPivotY = 0,
		swimStyle = "Dart",
	})
end

return PierBass
