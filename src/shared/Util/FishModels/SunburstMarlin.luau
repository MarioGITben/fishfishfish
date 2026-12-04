--!strict

-- Unified MagicaVoxel Legendary Fish Model: "SunburstMarlin"
-- Faithfully sculpted from the Sunburst Marlin Legendary concept sheet (~1.3m x 0.7m x 0.5m):
-- 1. Long razor-sharp Sunlight Gold Spear Bill + Azure Navy crown & golden forehead diamond
-- 2. Open V-Mouth with Coral interior/tongue + sharp golden-tipped Lower Jaw
-- 3. Huge expressive glossy dark Eyes framed by bold Sunlight Gold rings & warm solar catchlights
-- 4. Sleek Azure Navy, Sky Blue & Pearl White aerodynamic body with radiant scales & glow orbs
-- 5. Iconic 8-ray glowing Sunburst Crest Medallion embossed on both flanks!
-- 6. Tall sweeping ribbed Solar Yellow Dorsal Sail crowned with 6 protruding Golden Sun Spines
-- 7. Swept Azure/Pearl/Gold Pectoral Wings, Pelvic Fins, and ventral golden keel spines
-- 8. Dramatic Crescent-Forked Sunburst Tail Fin in articulated TailSegment for swimming wag!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SunburstMarlin = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	azureNavy = { color = Color3.fromRGB(22, 54, 138), material = Enum.Material.SmoothPlastic, studs = false },
	deepNavy = { color = Color3.fromRGB(12, 26, 68), material = Enum.Material.SmoothPlastic, studs = false },
	skyBlue = { color = Color3.fromRGB(38, 178, 248), material = Enum.Material.SmoothPlastic, studs = false },
	pearlWhite = { color = Color3.fromRGB(246, 236, 218), material = Enum.Material.SmoothPlastic, studs = false },
	pearlShade = { color = Color3.fromRGB(218, 204, 184), material = Enum.Material.SmoothPlastic, studs = false },
	armorGold = { color = Color3.fromRGB(238, 158, 24), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.08 },
	armorGoldBright = { color = Color3.fromRGB(255, 218, 52), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.10 },
	solarGlow = { color = Color3.fromRGB(255, 234, 108), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 14, 22), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 252, 238), material = Enum.Material.Neon, studs = false },
	mouthCoral = { color = Color3.fromRGB(206, 108, 104), material = Enum.Material.SmoothPlastic, studs = false },
	mouthDark = { color = Color3.fromRGB(38, 18, 28), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. SLEEK AERODYNAMIC MARLIN BODY CORE (z = -10 .. +10)
	------------------------------------------------------------------------
	for z = -10, 10 do
		local rx: number
		local ry: number
		local cy: number
		if z <= -5 then
			-- Expressive rounded marlin head/shoulders
			local f = (z + 10) / 5
			rx = 2.0 + (f ^ 0.72) * 2.2
			ry = 2.1 + (f ^ 0.70) * 2.1
			cy = 0.25
		else
			-- Sleek hydrodynamic torso tapering sharply into narrow tail wrist
			local f = (z + 5) / 15
			rx = math.max(1.05, 4.2 * (1 - f * 0.75))
			ry = math.max(1.15, 4.2 * (1 - f * 0.68 - f * f * 0.08))
			cy = 0.25 - f * 0.35
		end

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry) - 1
		local maxY = math.ceil(cy + ry) + 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "azureNavy"
					local bellySplitY = cy - 0.55 + math.max(0, (z + 4) * 0.05)

					if y <= bellySplitY - 1.1 then
						role = "pearlShade"
					elseif y <= bellySplitY then
						role = "pearlWhite"
					elseif y >= cy + ry - 0.95 then
						role = if (z % 4 == 0) then "deepNavy" else "azureNavy"
					elseif z >= -4 and z <= 4 and y >= bellySplitY and y <= bellySplitY + 1.25 and math.abs(x) >= math.floor(rx) - 1 then
						-- Vivid Sky-Blue lateral flash right above the pearl belly!
						role = "skyBlue"
					elseif (z + 10) % 4 == 0 and math.abs(x) >= rx - 1.1 then
						role = "deepNavy"
					end

					g:set(x, y, z, role)
				end
			end
		end

		-- Radiant pearl/solar scale flecks & small golden glow orbs along lower-mid azure flank
		if z == 4 or z == 6 or z == 8 then
			local flankX = math.max(1, math.floor(rx + 0.25))
			g:setMirrored(flankX, math.floor(cy + 0.4), z, if z == 6 then "solarGlow" else "pearlWhite")
			if z == 4 then
				g:setMirrored(flankX, math.floor(cy - 1.1), z, "armorGoldBright")
			end
		end
	end

	-- Golden dorsal spine ridge & forehead solar diamond crest!
	g:drawLine(0, 2, -12, 0, 4, -7, "armorGoldBright", false)
	g:set(0, 3, -10, "solarGlow")
	g:setMirrored(1, 3, -9, "armorGold")
	g:set(0, 4, -8, "armorGoldBright")

	-- Swept golden cheek gill accent lines on both sides
	g:drawLine(3, 2, -5, 4, -1, -4, "armorGold", true)
	g:setMirrored(4, 0, -5, "armorGoldBright")

	------------------------------------------------------------------------
	-- 2. LONG GOLDEN SPEAR BILL (UPPER JAW, z = -23 .. -10) & OPEN V-MOUTH
	------------------------------------------------------------------------
	-- Razor-tapered Sunlight Gold marlin spear shooting forward
	for z = -23, -11 do
		local frac = (z + 23) / 12 -- 0 at spear tip, 1 at face root
		local halfW = math.floor(frac * 1.65)
		local topY = math.floor(0.2 + frac * 2.1)
		local botY = math.floor(0.0 - frac * 0.4)

		for x = -halfW, halfW do
			for y = botY, topY do
				local role = "armorGold"
				if z <= -19 then
					role = if z <= -21 then "solarGlow" else "armorGoldBright"
				elseif y == topY and z >= -16 and math.abs(x) <= 1 then
					role = if math.abs(x) == 0 and z >= -13 then "armorGoldBright" else "azureNavy"
				elseif y == botY then
					role = "armorGoldBright"
				end
				g:set(x, y, z, role)
			end
		end
	end

	-- Open triangular marlin mouth cavity (dark throat + warm coral tongue!)
	g:fillBox(-2, -2, -13, 2, -1, -10, "mouthDark", false)
	g:fillBox(-1, -2, -14, 1, -2, -11, "mouthCoral", false)
	g:set(0, -1, -11, "mouthDark")

	-- Sharp lower jaw beak angled cleanly down-forward with golden tip & pearl chin
	for z = -17, -10 do
		local frac = (z + 17) / 7
		local halfW = math.floor(frac * 2.0)
		local jawY = math.floor(-3.1 + frac * 0.5)
		for x = -halfW, halfW do
			local role = if z <= -15 then "armorGoldBright" elseif math.abs(x) == halfW then "armorGold" else "pearlWhite"
			g:set(x, jawY, z, role)
			if z >= -13 and math.abs(x) <= math.max(0, halfW - 1) then
				g:set(x, jawY - 1, z, "pearlShade")
			end
		end
	end
	g:set(0, -3, -17, "solarGlow")

	------------------------------------------------------------------------
	-- 3. HUGE EXPRESSIVE GOLD-RIMMED EYES (Both Cheeks, z = -9 .. -6)
	------------------------------------------------------------------------
	for _, side in ipairs({ -1, 1 }) do
		local baseX = 4 * side
		local outX = 5 * side
		-- Rounded 4x4 outer Sunlight Gold eye ring seated cleanly on cheek
		for dy = -1, 2 do
			for dz = -9, -6 do
				local onCorner = (dy == -1 or dy == 2) and (dz == -9 or dz == -6)
				if not onCorner then
					g:set(baseX, dy, dz, "armorGold")
				end
			end
		end
		-- Bold protruding glossy black iris/pupil with warm amber lower glow & bright catchlight!
		g:set(outX, 0, -8, "eyeBlack")
		g:set(outX, 1, -8, "eyeBlack")
		g:set(outX, 0, -7, "eyeBlack")
		g:set(outX, 1, -7, "eyeBlack")
		-- Warm sunlit amber rim & glowing lower crescent
		g:set(outX, -1, -8, "armorGoldBright")
		g:set(outX, -1, -7, "solarGlow")
		g:set(outX, 2, -8, "armorGold")
		g:set(outX, 2, -7, "armorGold")
		g:set(outX, 0, -9, "armorGold")
		g:set(outX, 1, -9, "armorGold")
		g:set(outX, 0, -6, "armorGold")
		g:set(outX, 1, -6, "armorGold")
		-- Crisp upper-front white catchlight!
		g:set(outX, 1, -8, "eyeSparkle")
	end

	------------------------------------------------------------------------
	-- 4. ICONIC 8-RAY SUNBURST FLANK CREST MEDALLION (Mirrored ±X, z = -3..+2)
	------------------------------------------------------------------------
	-- Sculpted 1 voxel proud on the mid-upper flank matching the Sun Crest Detail!
	local sunY = 2
	local sunZ = -1
	for _, side in ipairs({ -1, 1 }) do
		local sx = 4 * side
		local sxProud = 5 * side
		-- Glowing 2x2 solar core orb
		g:set(sxProud, sunY, sunZ, "solarGlow")
		g:set(sxProud, sunY + 1, sunZ, "solarGlow")
		g:set(sxProud, sunY, sunZ + 1, "solarGlow")
		g:set(sxProud, sunY + 1, sunZ + 1, "armorGoldBright")

		-- Golden ring backing
		g:fillBox(sx, sunY - 1, sunZ - 1, sx, sunY + 2, sunZ + 2, "armorGold", false)

		-- 8 radiating triangular Sunburst Crest rays (N, S, E, W + 4 diagonals!)
		g:set(sx, sunY + 3, sunZ, "armorGoldBright") -- North ray
		g:set(sx, sunY + 3, sunZ + 1, "armorGold")
		g:set(sx, sunY - 2, sunZ, "armorGoldBright") -- South ray
		g:set(sx, sunY - 2, sunZ + 1, "armorGold")
		g:set(sx, sunY, sunZ - 2, "armorGoldBright") -- Front ray
		g:set(sx, sunY + 1, sunZ - 2, "armorGold")
		g:set(sx, sunY, sunZ + 3, "armorGoldBright") -- Back ray
		g:set(sx, sunY + 1, sunZ + 3, "armorGold")
		-- Diagonal tips
		g:set(sx, sunY + 2, sunZ - 2, "solarGlow")
		g:set(sx, sunY + 2, sunZ + 3, "solarGlow")
		g:set(sx, sunY - 1, sunZ - 2, "armorGold")
		g:set(sx, sunY - 1, sunZ + 3, "armorGold")
	end

	------------------------------------------------------------------------
	-- 5. TALL SWEEPING SOLAR DORSAL SAIL + 6 PROTRUDING GOLDEN SUN SPINES (z = -7..+7)
	------------------------------------------------------------------------
	for z = -7, 7 do
		local u = (z + 7) / 14 -- 0 at front crest, 1 at trailing edge
		local baseY = math.floor(4.0 - u * 2.2)
		-- Majestic sweeping sail arch peaking tall near the mid-back
		local arch = math.sin(math.min(1, u * 1.05) * math.pi)
		local sailTopY = math.floor(4.8 + arch * 5.6 + (if u > 0.35 and u < 0.85 then 1.0 else 0))

		for y = baseY, sailTopY do
			local v = (y - baseY) / math.max(1, sailTopY - baseY)
			local role = "armorGoldBright"
			if y <= baseY + 1 then
				role = "azureNavy"
			elseif v <= 0.30 then
				role = if (z % 2 == 0) then "azureNavy" else "skyBlue"
			elseif (z % 2 == 0) then
				-- Crisp golden solar ribs fanning through the radiant yellow sail!
				role = if v >= 0.82 then "solarGlow" else "armorGold"
			elseif v >= 0.86 then
				role = "solarGlow"
			end
			g:set(0, y, z, role)
			-- 3-voxel thick root for sturdy MagicaVoxel silhouette
			if y <= baseY + 1 and z >= -5 and z <= 4 then
				g:setMirrored(1, y, z, "azureNavy")
			end
		end
	end

	-- 6 Distinct Tall Protruding Golden Sun Spines rising cleanly above the scalloped sail edge!
	local sunSpines = {
		{ z = -6, y0 = 5, dz = 1, dy = 4 },
		{ z = -4, y0 = 7, dz = 1, dy = 4 },
		{ z = -1, y0 = 9, dz = 1, dy = 4 },
		{ z = 1,  y0 = 10, dz = 2, dy = 4 },
		{ z = 3,  y0 = 10, dz = 2, dy = 4 },
		{ z = 5,  y0 = 8,  dz = 2, dy = 4 },
	}
	for _, sp in ipairs(sunSpines) do
		g:drawLine(0, sp.y0, sp.z, 0, sp.y0 + sp.dy - 1, sp.z + sp.dz, "armorGold", false)
		g:set(0, sp.y0 + sp.dy, sp.z + sp.dz, "solarGlow")
	end

	-- Small rear dorsal peduncle golden sun spikes leading into the tail
	g:drawLine(0, 2, 7, 0, 4, 8, "armorGold", false)
	g:set(0, 4, 8, "solarGlow")
	g:set(0, 3, 9, "armorGoldBright")

	------------------------------------------------------------------------
	-- 6. SWEPT AZURE/PEARL/GOLD PECTORAL WINGS, PELVIC FINS & VENTRAL SPIKES
	------------------------------------------------------------------------
	-- Swept-back aerodynamic pectoral wing blades (Left & Right, x = ±4..±11)
	for i = 0, 7 do
		local u = i / 7
		local px = 4 + i
		local py = math.floor(-1 - u * 3.2 + 0.5)
		local zLead = math.floor(-4 + u * 6.5)
		local zTrail = math.floor(-1 + u * 5.2)

		for z = zLead, zTrail do
			local role = "azureNavy"
			if z == zLead then
				role = if u >= 0.72 then "solarGlow" else "armorGoldBright"
			elseif u >= 0.65 then
				role = if u >= 0.9 then "solarGlow" else "armorGold"
			elseif z == zTrail then
				role = "pearlWhite"
			elseif i >= 2 and i <= 4 and z == zLead + 1 then
				role = "pearlWhite"
			elseif i <= 2 then
				role = "skyBlue"
			end
			g:setMirrored(px, py, z, role)
			if i <= 3 then
				g:setMirrored(px, py - 1, z, if i == 0 then "deepNavy" else "azureNavy")
			end
		end
	end

	-- Paired downward-swept Pelvic Fins (Pearl White & Sunlight Gold!)
	for step = 0, 4 do
		local u = step / 4
		local x = 2 + math.floor(u * 1.4)
		local y = -3 - step
		local z0 = -5 + step
		local z1 = z0 + math.max(0, 2 - math.floor(step * 0.5))
		for z = z0, z1 do
			local role = if step >= 3 then "solarGlow" elseif z == z0 then "armorGoldBright" else "pearlWhite"
			g:setMirrored(x, y, z, role)
		end
	end

	-- Rear Anal / Ventral Golden Keel Spikes
	g:drawLine(0, -3, 2, 0, -6, 5, "armorGold", false)
	g:set(0, -6, 5, "solarGlow")
	g:set(0, -4, 4, "pearlWhite")
	g:drawLine(0, -2, 6, 0, -4, 8, "armorGoldBright", false)
	g:set(0, -4, 8, "solarGlow")

	------------------------------------------------------------------------
	-- 7. CRESCENT-FORKED SUNBURST TAIL FIN (z = +10 .. +21 -> TailSegment!)
	------------------------------------------------------------------------
	-- Azure-navy & gold tail wrist collar
	g:fillBox(-1, -1, 10, 1, 1, 11, "azureNavy", false)
	g:set(0, 2, 10, "armorGoldBright")
	g:set(0, -2, 10, "armorGoldBright")

	for z = 11, 21 do
		local u = (z - 11) / 10 -- 0 at wrist, 1 at crescent tips
		local outerUp = math.floor(1.4 + u * 8.6 + 0.5)
		local outerDown = math.floor(1.4 + u * 7.8 + 0.5)
		-- Deep radiant crescent V-fork cutout starting past z = 14
		local innerGap = if z >= 14 then math.floor((z - 13.5) * 1.18) else -1

		-- Upper tail crescent lobe
		for y = math.max(0, innerGap), outerUp do
			local distEdge = outerUp - y
			local role = "armorGoldBright"
			if distEdge == 0 and u <= 0.78 then
				role = "pearlWhite" -- crisp pearl-white outer tail trim from concept art!
			elseif u >= 0.84 or (distEdge == 0 and u > 0.78) then
				role = "solarGlow"
			elseif z <= 15 and y <= 2 then
				role = "azureNavy"
			elseif y == math.max(0, innerGap) and z >= 15 then
				role = "azureNavy"
			elseif ((y + z) % 3 == 0) then
				role = "armorGold" -- radiating solar sunbeam ribs!
			elseif z <= 13 and y <= 3 then
				role = "skyBlue"
			end
			g:set(0, y, z, role)
			if z <= 13 and y <= 2 then
				g:setMirrored(1, y, z, "azureNavy")
			end
		end

		-- Lower tail crescent lobe
		for y = -outerDown, math.min(-1, -innerGap) do
			local ay = -y
			local distEdge = outerDown - ay
			local role = "armorGoldBright"
			if distEdge == 0 and u <= 0.78 then
				role = "pearlWhite"
			elseif u >= 0.84 or (distEdge == 0 and u > 0.78) then
				role = "solarGlow"
			elseif z <= 15 and ay <= 2 then
				role = "azureNavy"
			elseif ay == math.max(1, innerGap) and z >= 15 then
				role = "azureNavy"
			elseif ((ay + z) % 3 == 0) then
				role = "armorGold"
			elseif z <= 13 and ay <= 3 then
				role = "skyBlue"
			end
			g:set(0, y, z, role)
			if z <= 13 and ay <= 2 then
				g:setMirrored(1, y, z, "azureNavy")
			end
		end
	end

	cachedGrid = g
	return g
end

function SunburstMarlin.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	local glowColor = Color3.fromRGB(255, 206, 56)
	local sparkleB = Color3.fromRGB(72, 198, 255)
	if mutationId == "Golden" then
		glowColor = Color3.fromRGB(255, 224, 68)
		sparkleB = Color3.fromRGB(255, 250, 196)
	elseif mutationId == "Rainbow" then
		glowColor = Color3.fromRGB(255, 108, 224)
		sparkleB = Color3.fromRGB(72, 242, 255)
	elseif mutationId == "Glitched" then
		glowColor = Color3.fromRGB(0, 255, 224)
		sparkleB = Color3.fromRGB(255, 42, 180)
	end

	return VoxelFishEngine.compile(grid, palette, {
		name = "SunburstMarlin",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(12, 20, 48),
		tailSplitZ = 10,
		tailPivotY = 0,
		glowColor = glowColor,
		glowBrightness = 1.2,
		glowRange = 11,
		sparkleRate = 20,
		sparkleColorA = glowColor,
		sparkleColorB = sparkleB,
		swimStyle = "Dart",
	})
end

return SunburstMarlin
