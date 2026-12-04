--!strict

-- Unified MagicaVoxel Fish Model: "VioletTuna"
-- Blueprint-faithful majestic athletic tuna (~2.0m x 0.8m x 0.7m):
-- • Muscular Purple Accent & Violet Primary upper torpedo hull + sleek Silver Belly underbody
-- • Champagne Gold Trim V-brow crown, cheek rim & gold-edged swept dorsal/pectoral blades
-- • Blazing Neon Violet eyes & horizontal luminous speed-stripes along the armored flanks
-- • Iconic row of Gold-tipped Violet Tuna Finlets along the upper & lower tail peduncle!
-- • Twin Gold-chevron root collar fanning into a wide Scythe-Crescent Tuna Tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local VioletTuna = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	violetPrimary = { color = Color3.fromRGB(134, 48, 224), material = Enum.Material.SmoothPlastic, studs = false },
	purpleAccent = { color = Color3.fromRGB(78, 30, 144), material = Enum.Material.SmoothPlastic, studs = false },
	goldTrim = { color = Color3.fromRGB(232, 178, 66), material = Enum.Material.SmoothPlastic, studs = false },
	silverBelly = { color = Color3.fromRGB(224, 218, 242), material = Enum.Material.SmoothPlastic, studs = false },
	deepNavy = { color = Color3.fromRGB(16, 14, 42), material = Enum.Material.SmoothPlastic, studs = false },
	neonViolet = { color = Color3.fromRGB(218, 86, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. ATHLETIC TORPEDO TUNA TORSO (z = -14 .. +9)
	------------------------------------------------------------------------
	for z = -14, 9 do
		local t = (z + 14) / 23
		-- Muscular athletic tuna curve: thick powerful mid-shoulders tapering cleanly to narrow tail wrist
		local rx: number
		local ry: number
		if z <= -4 then
			local f = (z + 14) / 10
			rx = 1.0 + (f ^ 0.72) * 3.4
			ry = 1.1 + (f ^ 0.68) * 3.6
		else
			local f = (z + 4) / 13
			rx = math.max(1.05, 4.4 * (1 - f * 0.75))
			ry = math.max(1.1, 4.7 * (1 - f * 0.76))
		end
		local cy = 0.05 - t * 0.1

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "purpleAccent"
					local bellyY = cy - 0.55 + math.max(0, (z + 3) * 0.04)
					if y <= bellyY then
						role = "silverBelly"
					elseif y >= cy + ry - 1.15 then
						role = if (z % 3 == 0) then "deepNavy" else "violetPrimary"
					elseif y >= cy + 0.5 and y <= cy + 1.4 and math.abs(x) >= math.floor(rx) - 1 and z >= -6 and z <= 5 then
						-- Sleek dark-indigo speed-stripe panel housing luminous neon violet accents
						role = if (z % 2 == 0) then "neonViolet" else "deepNavy"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Iconic Tuna Finlets along upper and lower rear peduncle (z = +3, +5, +7)!
		if z == 3 or z == 5 or z == 7 then
			local topY = math.floor(cy + ry + 0.4)
			local botY = math.floor(cy - ry - 0.4)
			g:set(0, topY, z, "violetPrimary")
			g:set(0, topY + 1, z, "goldTrim")
			g:set(0, botY, z, "violetPrimary")
			g:set(0, botY - 1, z, "goldTrim")
		end
	end

	-- Pointed armored tuna snout, silver lower jaw & Champagne-Gold V-brow crown!
	g:set(0, 0, -15, "goldTrim")
	g:fillBox(-1, 0, -14, 1, 1, -13, "deepNavy", false)
	g:fillBox(-1, -1, -13, 1, -1, -12, "deepNavy", false)
	g:fillBox(-2, -2, -13, 2, -2, -11, "silverBelly", false)
	g:fillBox(-1, -2, -14, 1, -2, -13, "silverBelly", false)

	-- Bold V-shaped champagne-gold head crown & cheek armor rim
	g:drawLine(0, 1, -14, 0, 5, -7, "goldTrim", false)
	g:drawLine(1, 2, -13, 4, 3, -7, "goldTrim", true)
	g:drawLine(2, -1, -12, 4, 0, -7, "goldTrim", true)
	-- Armored violet-purple cheek gill crest
	g:drawLine(4, 2, -7, 4, -2, -6, "purpleAccent", true)

	------------------------------------------------------------------------
	-- 2. BLAZING NEON VIOLET-MAGENTA EYES
	------------------------------------------------------------------------
	for _, s in ipairs({ -1, 1 }) do
		local ex = 3 * s
		local exOut = 4 * s
		g:set(ex, 1, -11, "deepNavy")
		g:set(ex, 0, -11, "deepNavy")
		g:set(exOut, 1, -10, "deepNavy")
		g:set(exOut, 0, -10, "neonViolet")
		g:set(exOut, 0, -11, "neonViolet")
		g:set(exOut, 1, -11, "neonViolet")
	end

	------------------------------------------------------------------------
	-- 3. SWEPT ROYAL VIOLET DORSAL FIN + FORWARD CROWN SPIKE (z = -6 .. +2)
	------------------------------------------------------------------------
	g:drawConeSpike(0, 4, -6, 0, 1, 0.75, 3.0, 0.65, "goldTrim", "violetPrimary", false)

	g:drawFinBlade(-4, 2, function(u)
		return 4.4 - u * 1.4
	end, function(u)
		return 5.4 + u * 4.8 - (if u > 0.75 then (u - 0.75) * 14 else 0)
	end, 0, function(u, v)
		if u <= 0.16 then
			return "goldTrim"
		elseif v >= 0.78 then
			return "neonViolet"
		elseif v >= 0.38 then
			return "violetPrimary"
		end
		return "purpleAccent"
	end, false)

	------------------------------------------------------------------------
	-- 4. SWORD-LIKE PECTORALS, PELVICS & ANAL FIN (GOLD-TRIMMED!)
	------------------------------------------------------------------------
	for i = 0, 6 do
		local u = i / 6
		local px = 3 + i
		local py = math.floor(-1 - u * 3.0 + 0.5)
		local pz = math.floor(-4 + u * 6.0 + 0.5)
		g:setMirrored(px, py, pz, if u <= 0.65 then "goldTrim" else "neonViolet")
		g:setMirrored(px, py, pz + 1, if u >= 0.62 then "neonViolet" else "violetPrimary")
		if i <= 4 then
			g:setMirrored(px, py - 1, pz + 1, "purpleAccent")
		end
	end

	-- Sharp violet pelvic fins
	for i = 0, 3 do
		g:setMirrored(2, -4 - i, -1 + i, if i == 0 then "goldTrim" else "violetPrimary")
		g:setMirrored(2, -4 - i, 0 + i, if i >= 2 then "neonViolet" else "purpleAccent")
	end

	-- Swept anal fin
	g:drawFinBlade(1, 5, function(_)
		return -2
	end, function(u)
		return -2.6 - u * 3.2 + (if u > 0.72 then (u - 0.72) * 7 else 0)
	end, 0, function(u, v)
		if u <= 0.2 then
			return "goldTrim"
		elseif v >= 0.76 then
			return "neonViolet"
		end
		return "violetPrimary"
	end, false)

	------------------------------------------------------------------------
	-- 5. WIDE SCYTHE-CRESCENT TUNA TAIL WITH GOLD-CHEVRON ROOT (z = +9 .. +20, TailSegment!)
	------------------------------------------------------------------------
	-- Signature gold chevron collar at tail root!
	g:fillBox(-1, -1, 9, 1, 1, 9, "goldTrim", false)
	g:set(0, 0, 9, "deepNavy")
	g:set(0, 2, 10, "goldTrim")
	g:set(0, -2, 10, "goldTrim")

	for i = 1, 11 do
		local u = i / 11
		local z = 9 + i
		-- Classic tall narrow tuna crescent scythe!
		local outerY = math.floor(1.0 + u * 8.2 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.12) * 5.8) + 0.5)

		for y = innerY, outerY do
			local distOuter = outerY - y
			local role = "violetPrimary"
			if distOuter == 0 and u <= 0.62 then
				role = "goldTrim"
			elseif u >= 0.78 or distOuter == 0 then
				role = "neonViolet"
			elseif y == innerY or i <= 2 then
				role = "purpleAccent"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
			if i <= 2 and y <= 2 then
				g:setMirrored(1, y, z, "goldTrim")
				g:setMirrored(1, -y, z, "goldTrim")
			end
		end
	end

	cachedGrid = g
	return g
end

function VioletTuna.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "VioletTuna",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(20, 10, 38),
		tailSplitZ = 9,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(218, 86, 255),
		glowBrightness = 0.9,
		glowRange = 9,
		sparkleRate = 8,
		sparkleColorA = Color3.fromRGB(218, 86, 255),
		sparkleColorB = Color3.fromRGB(244, 198, 96),
		swimStyle = "Dart",
	})
end

return VioletTuna
