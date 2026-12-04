--!strict

-- Unified MagicaVoxel Fish Model: "AzureSnapper"
-- Blueprint-faithful royal azure snapper (~1.8m x 0.7m x 0.6m):
-- • High-backed Azure Blue armored torso + pearl Ice White underbelly & lower cheeks
-- • Gold Accent head visor, angled shoulder armor plates & dorsal/pectoral leading edges
-- • Glowing Ocean Cyan eyes & luminous water-ridge streaks across the upper flanks
-- • Gold-trimmed Dorsal Sail, Pectoral, Pelvic & Anal Fins
-- • Signature Twin Gold-Bordered Forked Crescent Tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local AzureSnapper = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	azureBlue = { color = Color3.fromRGB(22, 102, 224), material = Enum.Material.SmoothPlastic, studs = false },
	deepNavy = { color = Color3.fromRGB(14, 26, 64), material = Enum.Material.SmoothPlastic, studs = false },
	iceWhite = { color = Color3.fromRGB(232, 240, 250), material = Enum.Material.SmoothPlastic, studs = false },
	goldAccent = { color = Color3.fromRGB(226, 174, 62), material = Enum.Material.SmoothPlastic, studs = false },
	oceanCyan = { color = Color3.fromRGB(56, 224, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. HIGH-BACKED ROYAL SNAPPER TORSO (z = -13 .. +9)
	------------------------------------------------------------------------
	for z = -13, 9 do
		local t = (z + 13) / 22
		local profile = math.sin(math.clamp(t * 0.90 + 0.08, 0.06, 1) * math.pi)
		local rx = math.max(1.15, 4.0 * (profile ^ 0.70) * (1 - t * 0.36))
		local ry = math.max(1.2, 4.65 * (profile ^ 0.66) * (1 - t * 0.36))
		local cy = 0.12 - t * 0.22

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "azureBlue"
					-- Clean pearl-white underbelly meeting royal azure upper armor along an elegant gold-trimmed seam
					local seamY = cy - 0.45 + math.max(0, (z + 4) * 0.05)
					if y <= seamY then
						role = "iceWhite"
					elseif y >= cy + ry - 1.0 then
						role = if (z % 3 == 0) then "deepNavy" else "azureBlue"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Gold Accent angled shoulder armor border & glowing cyan water-ridge flank streaks!
		if z >= -7 and z <= 5 then
			local flankX = math.max(2, math.floor(rx + 0.35))
			if z >= -7 and z <= -2 then
				-- Diagonal gold shoulder trim sweeping up & back from gill collar
				local gy = math.floor(-1 + (z + 7) * 0.55)
				g:setMirrored(flankX, gy, z, "goldAccent")
				g:setMirrored(flankX, gy + 1, z, "deepNavy")
			end
			if z >= -4 and z <= 4 and (z % 2 == 0) then
				-- Luminous glowing Ocean Cyan water-ridge streaks across upper azure flank
				g:setMirrored(flankX, 2, z, "oceanCyan")
				g:setMirrored(flankX, 1, z + 1, "oceanCyan")
			end
		end
	end

	-- Pointed royal snout, pearl-white lower jaw & Gold-rimmed head visor (z = -14 .. -10)
	g:set(0, 0, -15, "goldAccent")
	g:fillBox(-1, 0, -14, 1, 1, -13, "azureBlue", false)
	g:fillBox(-1, -1, -13, 1, -1, -12, "deepNavy", false)
	g:fillBox(-2, -2, -13, 2, -2, -11, "iceWhite", false)
	g:fillBox(-1, -2, -14, 1, -2, -13, "iceWhite", false)
	-- Swept Gold Accent brow crest & cheek rim framing the eye visor
	g:drawLine(0, 1, -14, 0, 4, -8, "goldAccent", false)
	g:drawLine(2, 2, -12, 4, 3, -7, "goldAccent", true)
	g:drawLine(2, -1, -12, 4, 0, -7, "goldAccent", true)

	------------------------------------------------------------------------
	-- 2. GLOWING OCEAN CYAN VISOR EYES
	------------------------------------------------------------------------
	for _, s in ipairs({ -1, 1 }) do
		local ex = 3 * s
		local exOut = 4 * s
		g:set(ex, 1, -11, "deepNavy")
		g:set(ex, 0, -11, "deepNavy")
		g:set(exOut, 1, -10, "deepNavy")
		g:set(exOut, 0, -10, "oceanCyan")
		g:set(exOut, 0, -11, "oceanCyan")
		g:set(exOut, 1, -11, "oceanCyan")
	end

	------------------------------------------------------------------------
	-- 3. GOLD-EDGED DORSAL SAIL & FORWARD SPINES (z = -6 .. +6)
	------------------------------------------------------------------------
	-- Forward angled royal dorsal fin spikes
	g:drawConeSpike(0, 4, -6, 0, 1, 0.8, 3.0, 0.65, "goldAccent", "azureBlue", false)

	g:drawFinBlade(-4, 6, function(u)
		return 4.2 - u * 2.2
	end, function(u)
		return 5.0 + math.sin(math.clamp(u * 0.85 + 0.1, 0.1, 0.96) * math.pi) * 4.4 - u * 1.4
	end, 0, function(u, v)
		if u <= 0.14 or (v >= 0.85 and u <= 0.55) then
			return "goldAccent"
		elseif v >= 0.72 or (u >= 0.35 and u <= 0.75 and (math.floor(u * 10) % 2 == 0) and v >= 0.45) then
			return "oceanCyan"
		elseif v <= 0.25 then
			return "deepNavy"
		end
		return "azureBlue"
	end, false)

	------------------------------------------------------------------------
	-- 4. GOLD-TRIMMED PECTORAL, PELVIC & ANAL FINS
	------------------------------------------------------------------------
	for i = 0, 5 do
		local u = i / 5
		local px = 3 + i
		local py = math.floor(-1 - u * 2.8 + 0.5)
		local pz = math.floor(-4 + u * 5.2 + 0.5)
		-- Gold leading spine + glowing oceanCyan / azureBlue blade
		g:setMirrored(px, py, pz, "goldAccent")
		g:setMirrored(px, py, pz + 1, if u >= 0.6 then "oceanCyan" else "azureBlue")
		if i <= 3 then
			g:setMirrored(px, py - 1, pz + 1, "azureBlue")
		end
	end

	-- Gold-trimmed lower pelvic fins
	for i = 0, 3 do
		g:setMirrored(2, -4 - i, -1 + i, "goldAccent")
		g:setMirrored(2, -4 - i, 0 + i, if i >= 2 then "oceanCyan" else "azureBlue")
	end

	-- Gold-bordered rear anal fin
	g:drawFinBlade(2, 7, function(_)
		return -2
	end, function(u)
		return -2.5 - u * 3.0 + (if u > 0.72 then (u - 0.72) * 5 else 0)
	end, 0, function(u, v)
		if u <= 0.18 then
			return "goldAccent"
		elseif v >= 0.75 then
			return "oceanCyan"
		end
		return "azureBlue"
	end, false)

	------------------------------------------------------------------------
	-- 5. SIGNATURE TWIN GOLD-BORDERED FORKED CRESCENT TAIL (z = +9 .. +19, TailSegment!)
	------------------------------------------------------------------------
	-- Gold chevron tail collar at z = 9
	g:fillBox(-1, -1, 9, 1, 1, 9, "goldAccent", false)
	g:set(0, 0, 9, "azureBlue")

	for i = 1, 10 do
		local u = i / 10
		local z = 9 + i
		local outerY = math.floor(1.1 + u * 6.8 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.18) * 4.5) + 0.5)

		for y = innerY, outerY do
			local distOuter = outerY - y
			local role = "azureBlue"
			if distOuter == 0 then
				-- Crisp signature Gold Accent borders along top and bottom tail sweeps!
				role = "goldAccent"
			elseif u >= 0.82 or (distOuter == 1 and u >= 0.45) then
				role = "oceanCyan"
			elseif i <= 2 then
				role = "deepNavy"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
			if i <= 2 and y <= 2 then
				g:setMirrored(1, y, z, "goldAccent")
				g:setMirrored(1, -y, z, "goldAccent")
			end
		end
	end

	cachedGrid = g
	return g
end

function AzureSnapper.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "AzureSnapper",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(12, 20, 46),
		tailSplitZ = 9,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(56, 224, 255),
		glowBrightness = 0.85,
		glowRange = 8,
		swimStyle = "Dart",
	})
end

return AzureSnapper
