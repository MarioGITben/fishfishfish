--!strict

-- Unified MagicaVoxel Fish Model: "DockFlounder"
-- Blueprint-faithful wide flatfish (~1.3m x 0.5m x 0.7m):
-- • Broad flattened diamond flatfish torso (wider than tall!) with sandy-brown camouflage & dark spots
-- • Crisp pale cream lateral camouflage stripe & smooth pale flat belly
-- • High-set protruding golden-amber periscope flounder eyes & quirky downturned mouth
-- • Continuous gold-rimmed ribbon dorsal & anal fin fringes
-- • Compact tan pectoral paddles & broad sunburst gold-edged fan tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local DockFlounder = {}

local VOXEL_SIZE = 0.115

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	flounderBrown = { color = Color3.fromRGB(116, 76, 44), material = Enum.Material.SmoothPlastic, studs = false },
	sandyTan = { color = Color3.fromRGB(184, 134, 78), material = Enum.Material.SmoothPlastic, studs = false },
	creamBelly = { color = Color3.fromRGB(232, 206, 162), material = Enum.Material.SmoothPlastic, studs = false },
	darkSpots = { color = Color3.fromRGB(38, 28, 22), material = Enum.Material.SmoothPlastic, studs = false },
	goldRim = { color = Color3.fromRGB(246, 186, 62), material = Enum.Material.SmoothPlastic, studs = false },
	eyeAmber = { color = Color3.fromRGB(255, 206, 66), material = Enum.Material.Neon, studs = false },
	whiteSpark = { color = Color3.fromRGB(252, 248, 240), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. WIDE FLATTENED DIAMOND FLATFISH TORSO (z = -12 .. +8)
	------------------------------------------------------------------------
	for z = -12, 8 do
		local t = (z + 12) / 20
		-- Broad diamond flatfish width peaking sharply around mid-body (wider in X than Y!)
		local diamondW = math.sin(math.clamp(t * 0.94 + 0.06, 0.05, 1) * math.pi)
		local rx = math.max(1.2, 6.8 * (diamondW ^ 0.72) * (1 - t * 0.24))
		local ry = math.max(1.0, 3.3 * (diamondW ^ 0.78) * (1 - t * 0.26))
		local cy = 0.0

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				-- Flattened diamond-oval cross-section (flat belly, domed central ridge, thin outer wings!)
				local d = nx * nx + ny * ny + math.abs(nx) * math.abs(ny) * 0.65
				if d <= 1.0 then
					local role = "flounderBrown"
					-- Deterministic organic camouflage spots across upper flatfish skin
					local spotHash = ((math.abs(x) * 11 + z * 7 + y * 5) % 13)
					local isSpot = (spotHash == 0 or spotHash == 4 or spotHash == 9) and (math.abs(x) + math.abs(z)) % 2 == 0

					if y <= -1 and math.abs(nx) < 0.72 then
						role = "creamBelly"
					elseif math.abs(nx) >= 0.86 then
						-- Gold-edged outer flatfish lateral fin rim!
						role = if math.abs(nx) >= 0.94 then "goldRim" else "sandyTan"
					elseif math.abs(y) == 0 and math.abs(nx) >= 0.45 and math.abs(nx) <= 0.78 then
						-- Signature pale cream lateral camouflage stripe along each flank
						role = if (z % 2 == 0) then "creamBelly" else "sandyTan"
					elseif isSpot then
						role = "darkSpots"
					elseif math.abs(x) <= 1 and y >= math.floor(ry) - 1 then
						role = "sandyTan"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Wide charming grumpy-cute flatfish mouth & sandy lips (z = -13 .. -10)
	g:fillBox(-2, -1, -12, 2, -1, -11, "darkSpots", false)
	g:fillBox(-2, 0, -13, 2, 0, -12, "sandyTan", false)
	g:fillBox(-2, -2, -12, 2, -2, -11, "creamBelly", false)
	g:set(0, 0, -13, "goldRim")

	------------------------------------------------------------------------
	-- 2. HIGH-SET PROTRUDING GOLDEN-AMBER PERISCOPE EYES (z = -10 .. -8)
	------------------------------------------------------------------------
	for _, s in ipairs({ -1, 1 }) do
		local ex = 2 * s
		local exOut = 3 * s
		-- Domed eye turret perched high on the sloped forehead
		g:set(ex, 2, -9, "flounderBrown")
		g:set(ex, 3, -9, "sandyTan")
		g:set(ex, 2, -8, "flounderBrown")
		-- Bright glowing golden-amber eye ring + glossy dark pupil + crisp sparkle
		g:set(exOut, 2, -9, "darkSpots")
		g:set(exOut, 3, -9, "eyeAmber")
		g:set(exOut, 1, -9, "eyeAmber")
		g:set(exOut, 2, -8, "eyeAmber")
		g:set(exOut, 2, -10, "eyeAmber")
		g:set(exOut, 3, -10, "whiteSpark")
	end

	------------------------------------------------------------------------
	-- 3. CONTINUOUS GOLD-RIMMED RIBBON DORSAL & ANAL FIN FRINGES
	------------------------------------------------------------------------
	-- Continuous arched upper dorsal ribbon fin (z = -7 .. +7)
	g:drawFinBlade(-7, 7, function(u)
		return 2.6 * math.sin(math.clamp(u * 0.88 + 0.08, 0.08, 0.95) * math.pi)
	end, function(u)
		return 2.6 + math.sin(math.clamp(u * 0.92 + 0.04, 0.05, 0.96) * math.pi) * 3.1
	end, 0, function(_, v, _, z)
		if v >= 0.82 then
			return "goldRim"
		elseif v <= 0.28 then
			return "darkSpots"
		elseif z % 2 == 0 then
			return "sandyTan"
		end
		return "flounderBrown"
	end, false)

	-- Continuous arched lower anal ribbon fin (z = -5 .. +7)
	g:drawFinBlade(-5, 7, function(u)
		return -2.2 * math.sin(math.clamp(u * 0.85 + 0.1, 0.1, 0.95) * math.pi)
	end, function(u)
		return -2.2 - math.sin(math.clamp(u * 0.90 + 0.05, 0.06, 0.95) * math.pi) * 2.5
	end, 0, function(_, v, _, z)
		if v >= 0.80 then
			return "goldRim"
		elseif v <= 0.28 then
			return "flounderBrown"
		elseif z % 2 == 0 then
			return "sandyTan"
		end
		return "flounderBrown"
	end, false)

	------------------------------------------------------------------------
	-- 4. COMPACT FANNED SIDE PECTORAL PADDLES
	------------------------------------------------------------------------
	for i = 0, 3 do
		local u = i / 3
		local px = 5 + i
		local pz = math.floor(-5 + u * 3.5 + 0.5)
		local role = if i == 3 then "goldRim" elseif i == 2 then "sandyTan" else "flounderBrown"
		g:setMirrored(px, 0, pz, role)
		g:setMirrored(px, -1, pz + 1, if i == 3 then "goldRim" else "sandyTan")
	end

	------------------------------------------------------------------------
	-- 5. BROAD SUNBURST GOLD-EDGED FAN CAUDAL TAIL (z = +8 .. +16, TailSegment!)
	------------------------------------------------------------------------
	g:fillBox(-1, -1, 8, 1, 1, 8, "flounderBrown", false)
	for i = 1, 8 do
		local u = i / 8
		local z = 8 + i
		local maxY = math.floor(1.0 + u * 4.2 + 0.5)
		if i == 8 then
			maxY = math.max(2, maxY - 1)
		end
		for y = -maxY, maxY do
			local distEdge = maxY - math.abs(y)
			local isGoldEdge = (i == 8) or (distEdge == 0 and i >= 2)
			local role = "sandyTan"
			if isGoldEdge then
				role = "goldRim"
			elseif i <= 2 or (y % 2 == 0 and i <= 5) then
				role = "darkSpots"
			elseif i <= 4 then
				role = "flounderBrown"
			end
			g:set(0, y, z, role)
			-- Slight flat horizontal width at the tail root
			if i <= 2 and math.abs(y) <= 1 then
				g:setMirrored(1, y, z, "flounderBrown")
			end
		end
	end

	cachedGrid = g
	return g
end

function DockFlounder.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "DockFlounder",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(28, 20, 14),
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "FlatGlide",
	})
end

return DockFlounder
