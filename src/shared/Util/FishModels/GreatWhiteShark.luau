--!strict

-- Armored Stud-Voxel Great White Shark Model
-- Translates all 15 components of the Great White Shark blueprint into chunky LEGO/stud-voxel geometry:
-- • Armored Shark Gray / Deep Blue upper hull + Ice White underbelly + Dark Navy structural seams
-- • Pointed armored torpedo snout, recessed Neon Cyan glowing eyes, open crimson toothed jaws & white fangs
-- • 3 diagonal glowing Neon Cyan gill slits carved into each flank
-- • Tall iconic swept Dorsal Fin with Neon Cyan vein + Secondary Dorsal & Tail Peduncle Spikes
-- • Wide swept armored Pectoral Wings, Pelvic Fins, Anal Fin & Asymmetric Crescent Caudal Tail (TailSegment!)
-- Includes both Full Ocean Shark (patrols + breaching charge) and Scaled GoldenReefShark presets!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local GreatWhiteShark = {}

local OCEAN_VOXEL_SIZE = 0.24 -- ~10.8 studs long x ~5.0 studs tall x ~6.0 studs pectoral span!
local FISH_VOXEL_SIZE = 0.13  -- ~5.8 studs long for catchable GoldenReefShark trophy!

local GREAT_WHITE_PALETTE: VoxelFishEngine.PaletteMap = {
	sharkGray = { color = Color3.fromRGB(78, 94, 118), material = Enum.Material.SmoothPlastic, studs = false },
	iceWhite = { color = Color3.fromRGB(218, 230, 242), material = Enum.Material.SmoothPlastic, studs = false },
	deepBlue = { color = Color3.fromRGB(22, 44, 88), material = Enum.Material.SmoothPlastic, studs = false },
	darkNavy = { color = Color3.fromRGB(12, 20, 42), material = Enum.Material.SmoothPlastic, studs = false },
	neonCyan = { color = Color3.fromRGB(36, 222, 255), material = Enum.Material.Neon, studs = false },
	glowWhite = { color = Color3.fromRGB(214, 248, 255), material = Enum.Material.Neon, studs = false },
	teethWhite = { color = Color3.fromRGB(246, 248, 252), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCrimson = { color = Color3.fromRGB(118, 22, 34), material = Enum.Material.SmoothPlastic, studs = false },
}

local GOLDEN_SHARK_PALETTE: VoxelFishEngine.PaletteMap = {
	sharkGray = { color = Color3.fromRGB(252, 188, 44), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.12 },
	iceWhite = { color = Color3.fromRGB(255, 244, 182), material = Enum.Material.SmoothPlastic, studs = false },
	deepBlue = { color = Color3.fromRGB(198, 126, 22), material = Enum.Material.SmoothPlastic, studs = false },
	darkNavy = { color = Color3.fromRGB(92, 54, 14), material = Enum.Material.SmoothPlastic, studs = false },
	neonCyan = { color = Color3.fromRGB(255, 238, 120), material = Enum.Material.Neon, studs = false },
	glowWhite = { color = Color3.fromRGB(255, 252, 224), material = Enum.Material.Neon, studs = false },
	teethWhite = { color = Color3.fromRGB(250, 250, 252), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCrimson = { color = Color3.fromRGB(132, 32, 42), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGridBySize: { [number]: VoxelFishEngine.VoxelGrid } = {}

local function buildVoxelGrid(voxelSize: number): VoxelFishEngine.VoxelGrid
	if cachedGridBySize[voxelSize] then
		return cachedGridBySize[voxelSize]
	end

	local g = VoxelFishEngine.createGrid(voxelSize)

	------------------------------------------------------------------------
	-- 1. TORPEDO ARMORED BODY CORE (z = -12 .. +14)
	------------------------------------------------------------------------
	for z = -12, 14 do
		local rx: number
		local ry: number
		local cy: number
		if z <= -4 then
			-- Broad powerful shoulders behind head
			local t = (z + 12) / 8
			rx = 2.8 + t * 1.9
			ry = 2.7 + t * 1.6
			cy = 0.1
		else
			-- Sleek predator taper back to tail peduncle
			local t = (z + 4) / 18
			rx = math.max(1.2, 4.7 * (1 - t * 0.74))
			ry = math.max(1.3, 4.3 * (1 - t * 0.68))
			cy = 0.1 - t * 0.15
		end

		local maxX = math.ceil(rx)
		local maxY = math.ceil(ry) + 1
		local minY = math.floor(cy - ry) - 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role: string
					-- Sleek Great White counter-shading: steel-gray armored shoulders, deep-blue dorsal armor, crisp ice-white belly!
					local isArmorJoint = (z == -4 or z == 2 or z == 8) and y >= cy + 0.3
					if y <= cy - 0.55 then
						role = "iceWhite"
					elseif y >= cy + ry - 1.15 then
						role = if isArmorJoint then "darkNavy" else "deepBlue"
					elseif isArmorJoint and math.abs(x) >= rx - 1.0 then
						role = "darkNavy"
					elseif y >= cy + 0.5 then
						role = "sharkGray"
					else
						role = "deepBlue"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Interlocking angular dorsal armor plates & subtle cyan energy accents along spine
		if z >= -8 and z <= 10 and (z % 4 == 2) then
			local topY = math.floor(cy + ry + 0.2)
			g:set(0, topY, z, "sharkGray")
			g:setMirrored(1, topY, z, "deepBlue")
			if z == -6 or z == 2 then
				g:setMirrored(2, topY - 1, z, "neonCyan")
			end
		end
	end

	------------------------------------------------------------------------
	-- 2. THREE GLOWING NEON CYAN GILL SLITS PER SIDE (z = -10 .. -6)
	------------------------------------------------------------------------
	local gillZs = { -10, -8, -6 }
	for _, gz in ipairs(gillZs) do
		local rx = 2.8 + ((gz + 12) / 8) * 1.9
		local gx = math.floor(rx + 0.45)
		g:setMirrored(gx, 1, gz, "neonCyan")
		g:setMirrored(gx, 0, gz, "neonCyan")
		g:setMirrored(gx, -1, gz + 1, "neonCyan")
		-- Dark armored gill rib framing each glowing slit
		g:setMirrored(gx, 1, gz - 1, "darkNavy")
		g:setMirrored(gx, 0, gz - 1, "darkNavy")
	end

	------------------------------------------------------------------------
	-- 3. POINTED ARMORED SNOUT, GLOWING EYES & OPEN TOOTHED JAWS (z = -21 .. -11)
	------------------------------------------------------------------------
	-- Upper torpedo snout (extends forward past lower jaw like a real Great White!)
	for z = -21, -12 do
		local frac = (z + 21) / 9 -- 0 at snout tip, 1 at gill base
		local rx = 0.6 + frac * 2.7
		local topY = math.floor(0.8 + frac * 2.4)
		local botY = if z <= -18 then 0 else 0
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = botY, topY do
				if math.abs(x) <= rx then
					local role = "sharkGray"
					if y == topY then
						role = if math.abs(x) <= 1 then "deepBlue" else "sharkGray"
					elseif y == botY and z <= -17 then
						role = "iceWhite"
					elseif math.abs(x) >= rx - 0.7 and y == 1 then
						role = "darkNavy"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Armored brow plates & blazing Neon Cyan Shark Eyes
	g:fillBox(2, 2, -16, 3, 2, -13, "darkNavy", true)
	g:setMirrored(3, 1, -15, "glowWhite")
	g:setMirrored(3, 1, -14, "neonCyan")
	g:setMirrored(2, 1, -15, "neonCyan")
	g:setMirrored(3, 2, -14, "sharkGray")

	-- Open Crimson Predator Mouth Cavity (z = -18 .. -12)
	g:fillBox(-2, -2, -17, 2, 0, -12, "mouthCrimson", false)

	-- Armored Lower Jaw (angled open!)
	for z = -18, -11 do
		local frac = (z + 18) / 7
		local rx = 0.8 + frac * 2.2
		local jawY = math.floor(-3 + frac * 0.6)
		local maxX = math.floor(rx + 0.35)
		for x = -maxX, maxX do
			g:set(x, jawY, z, if math.abs(x) == maxX then "sharkGray" else "iceWhite")
			if z >= -16 then
				g:set(x, jawY - 1, z, "iceWhite")
			end
		end
	end

	-- Razor-Sharp Interlocking Upper & Lower Voxel Teeth!
	-- Upper teeth hanging down from snout edge
	g:set(0, -1, -18, "teethWhite")
	g:setMirrored(1, -1, -17, "teethWhite")
	g:setMirrored(2, -1, -15, "teethWhite")
	g:setMirrored(2, -1, -13, "teethWhite")
	-- Lower teeth pointing up from open jaw
	g:setMirrored(1, -2, -17, "teethWhite")
	g:setMirrored(2, -2, -16, "teethWhite")
	g:setMirrored(2, -2, -14, "teethWhite")

	------------------------------------------------------------------------
	-- 4. TALL ICONIC SWEPT DORSAL FIN + SECONDARY DORSAL & SPINES
	------------------------------------------------------------------------
	-- Main Dorsal Fin (z = -5 .. +4, rises dramatically up to y = +11!)
	for z = -5, 4 do
		local topY: number
		if z <= 1 then
			topY = math.floor(4.5 + (z + 5) * 1.15) -- sharp swept leading edge to y = +11
		else
			topY = math.max(3, math.floor(11 - (z - 1) * 2.4)) -- curved shark trailing edge
		end
		for y = 3, topY do
			local role = "deepBlue"
			if y == topY then
				role = if z >= 0 then "glowWhite" else "sharkGray"
			elseif y == topY - 1 and z <= 1 then
				role = "sharkGray"
			elseif (y - z) == 7 or (z == 0 and y >= 6 and y <= 9) then
				-- Iconic Neon Cyan energy vein inside dorsal fin!
				role = "neonCyan"
			elseif y <= 4 then
				role = "darkNavy"
			end
			g:set(0, y, z, role)
			if y <= 5 and z <= 1 then
				g:setMirrored(1, y, z, "deepBlue")
			end
		end
	end

	-- Forward armored brow spine (between eyes and main dorsal)
	g:drawLine(0, 4, -10, 0, 5, -8, "sharkGray", false)

	-- Secondary Dorsal Fin & Tail Peduncle Spikes
	g:drawLine(0, 2, 7, 0, 5, 9, "deepBlue", false)
	g:set(0, 5, 9, "neonCyan")
	g:set(0, 4, 8, "sharkGray")
	g:drawLine(0, 2, 11, 0, 3, 13, "sharkGray", false)
	g:set(0, 3, 13, "neonCyan")

	-- Side armor spikes along mid-rear flanks (from blueprint!)
	g:drawLine(4, 0, -2, 5, 0, 0, "sharkGray", true)
	g:setMirrored(5, 0, 0, "neonCyan")
	g:drawLine(3, 0, 4, 4, 0, 6, "deepBlue", true)
	g:setMirrored(4, 0, 6, "neonCyan")

	------------------------------------------------------------------------
	-- 5. WIDE SWEPT ARMORED PECTORAL WINGS (x = ±4 .. ±12, z = -7 .. +3)
	------------------------------------------------------------------------
	for ix = 4, 12 do
		local frac = (ix - 4) / 8
		local zLead = math.floor(-6 + frac * 7.8)
		local zTrail = math.floor(-1 + frac * 4.2)
		local yPos = math.floor(-1 - frac * 2.2)

		for z = zLead, zTrail do
			local role = "deepBlue"
			if ix >= 11 then
				role = "glowWhite"
			elseif z == zLead then
				role = if ix >= 9 then "neonCyan" else "sharkGray"
			elseif z == zTrail and ix >= 7 then
				role = "neonCyan"
			elseif ix <= 6 and z == zLead + 1 then
				role = "sharkGray"
			end
			g:setMirrored(ix, yPos, z, role)
			if ix <= 6 then
				g:setMirrored(ix, yPos - 1, z, "darkNavy")
			end
		end
	end

	------------------------------------------------------------------------
	-- 6. PELVIC FINS & ANAL FIN
	------------------------------------------------------------------------
	for step = 0, 3 do
		local x = 2 + step
		local y = -3 - step
		local z0 = 2 + step
		g:setMirrored(x, y, z0, if step >= 2 then "neonCyan" else "deepBlue")
		g:setMirrored(x, y, z0 + 1, "sharkGray")
	end

	-- Anal fin
	g:drawLine(0, -2, 8, 0, -4, 10, "deepBlue", false)
	g:set(0, -4, 10, "neonCyan")

	------------------------------------------------------------------------
	-- 7. ASYMMETRIC CRESCENT GREAT WHITE TAIL FIN (z = +14 .. +24 -> TailSegment!)
	------------------------------------------------------------------------
	g:fillBox(-1, -1, 14, 1, 1, 15, "darkNavy", false)
	g:set(0, 0, 15, "deepBlue")

	for z = 15, 24 do
		local frac = (z - 15) / 9
		-- Classic Great White: taller, sweeping upper lobe + sharper lower lobe
		local upMax = math.floor(1.5 + frac * 8.4)
		local downMax = math.floor(1.5 + frac * 6.2)
		local innerGap = if z >= 18 then math.floor((z - 17.5) * 1.2) else -1

		-- Upper crescent lobe (reaches y = +9, z = +24!)
		for y = math.max(0, innerGap), upMax do
			local role = "deepBlue"
			if y == upMax or z >= 23 then
				role = if z >= 21 then "glowWhite" else "neonCyan"
			elseif y == upMax - 1 then
				role = if z <= 18 then "sharkGray" else "neonCyan"
			elseif z <= 17 and y <= 2 then
				role = "darkNavy"
			end
			g:set(0, y, z, role)
			if z <= 17 and y <= 2 then
				g:setMirrored(1, y, z, "deepBlue")
			end
		end

		-- Lower crescent lobe (reaches y = -6, z = +22)
		if z <= 22 then
			local lFrac = (z - 15) / 7
			local lDown = math.floor(1.5 + lFrac * 5.2)
			for y = -lDown, math.min(-1, -innerGap) do
				local ay = -y
				local role = "deepBlue"
				if ay == lDown or z >= 21 then
					role = if z >= 20 then "glowWhite" else "neonCyan"
				elseif ay == lDown - 1 then
					role = "sharkGray"
				elseif z <= 17 and ay <= 2 then
					role = "darkNavy"
				end
				g:set(0, y, z, role)
				if z <= 17 and ay <= 2 then
					g:setMirrored(1, y, z, "deepBlue")
				end
			end
		end
	end

	cachedGridBySize[voxelSize] = g
	return g
end

-- Full Ocean Predator Great White Shark (patrols & breaching attacks!)
function GreatWhiteShark.buildOceanShark(scale: number?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid(OCEAN_VOXEL_SIZE)
	return VoxelFishEngine.compile(grid, GREAT_WHITE_PALETTE, {
		name = "GreatWhiteShark",
		scale = scale or 1.0,
		includeHighlight = includeHighlight == true,
		outlineColor = Color3.fromRGB(10, 14, 24),
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(44, 228, 255),
		glowBrightness = 0.75,
		glowRange = 12,
	})
end

-- Catchable Legendary Golden Reef Shark (scaled golden armored variant of the Great White sculpt!)
function GreatWhiteShark.buildGoldenReefShark(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid(FISH_VOXEL_SIZE)
	local palette = VoxelFishEngine.applyMutationPalette(GOLDEN_SHARK_PALETTE, mutationId)

	local glowColor = Color3.fromRGB(255, 206, 56)
	local sparkleB = Color3.fromRGB(255, 248, 178)
	if mutationId == "Rainbow" then
		glowColor = Color3.fromRGB(255, 108, 224)
		sparkleB = Color3.fromRGB(72, 242, 255)
	elseif mutationId == "Glitched" then
		glowColor = Color3.fromRGB(0, 255, 224)
		sparkleB = Color3.fromRGB(255, 42, 180)
	end

	return VoxelFishEngine.compile(grid, palette, {
		name = "GoldenReefShark",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		outlineColor = Color3.fromRGB(14, 14, 20),
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = glowColor,
		glowBrightness = 2.2,
		glowRange = 10,
		sparkleRate = 18,
		sparkleColorA = glowColor,
		sparkleColorB = sparkleB,
	})
end

return GreatWhiteShark
