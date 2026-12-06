--!strict

-- Flagship Mythic MagicaVoxel Fish Model: "HarborKingKoi"
-- Crowned ruler of the Shallow Dock waters:
-- • Plump imperial Koi body with pearl-white silk base + bold rose-magenta & crimson-gold Kohaku patches
-- • Sculpted 3-Point Golden Royal Crown perched on brow with glowing pink jewel
-- • Long flowing golden Koi whisker barbels curving gracefully off the snout
-- • Flowing veil-like pectoral fins, radiant gold-trimmed dorsal crest, and majestic fan-forked veil tail!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local HarborKingKoi = {}

local VOXEL_SIZE = 0.14

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	pearlWhite = { color = Color3.fromRGB(248, 246, 242), material = Enum.Material.SmoothPlastic, studs = false },
	softCream = { color = Color3.fromRGB(234, 224, 208), material = Enum.Material.SmoothPlastic, studs = false },
	royalRose = { color = Color3.fromRGB(244, 66, 148), material = Enum.Material.SmoothPlastic, studs = false },
	crimsonKoi = { color = Color3.fromRGB(218, 42, 92), material = Enum.Material.SmoothPlastic, studs = false },
	royalGold = { color = Color3.fromRGB(242, 188, 38), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.12 },
	deepGold = { color = Color3.fromRGB(196, 132, 22), material = Enum.Material.SmoothPlastic, studs = false },
	glowGold = { color = Color3.fromRGB(255, 232, 96), material = Enum.Material.Neon, studs = false },
	glowPink = { color = Color3.fromRGB(255, 118, 214), material = Enum.Material.Neon, studs = false },
	eyeObsidian = { color = Color3.fromRGB(22, 18, 32), material = Enum.Material.SmoothPlastic, studs = false },
}

type KoiRigGrids = {
	body: VoxelFishEngine.VoxelGrid,
	jaw: VoxelFishEngine.VoxelGrid,
	leftWing: VoxelFishEngine.VoxelGrid,
	rightWing: VoxelFishEngine.VoxelGrid,
}

local cachedGrids: KoiRigGrids? = nil

local function buildVoxelGrids(): KoiRigGrids
	if cachedGrids then
		return cachedGrids
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local jawGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local leftWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local rightWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Plump imperial Koi torso (z = -12 .. +10)
	for z = -12, 10 do
		local t = (z + 12) / 22
		local prof = math.sin(math.clamp(t * 0.92 + 0.08, 0.08, 1) * math.pi)
		local rx = math.max(1.3, 4.65 * (prof ^ 0.68) * (1 - t * 0.32))
		local ry = math.max(1.4, 4.45 * (prof ^ 0.66) * (1 - t * 0.30))
		local cy = 0.0 - t * 0.15

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = math.floor(cy - ry) - 1, math.ceil(cy + ry) + 1 do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "pearlWhite"
					-- Artistic Kohaku koi saddle markings (royal rose, crimson, and gold trim!)
					local patch1 = (z >= -9 and z <= -2 and y >= 0)
					local patch2 = (z >= 1 and z <= 7 and y >= -1 and math.abs(x) <= rx * 0.85)
					local goldBand = (z == -1 or z == 0) and y >= 1
					if y <= cy - ry + 1.1 then
						role = "softCream"
					elseif goldBand then
						role = "royalGold"
					elseif patch1 then
						role = if z == -9 or z == -2 or y == 0 then "crimsonKoi" else "royalRose"
					elseif patch2 then
						role = if z == 1 or z == 7 then "royalGold" else "royalRose"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Luminous gold lateral koi accents
		if z >= -4 and z <= 6 and (z % 3 == 0) then
			local fx = math.max(2, math.floor(rx + 0.25))
			g:setMirrored(fx, 0, z, "glowGold")
		end
	end

	-- Broad gentle Koi upper snout + dark inner mouth + articulated lower lip (JawSegment!)
	g:fillBox(-2, 0, -13, 2, 1, -11, "pearlWhite", false)
	g:fillBox(-1, 0, -14, 1, 1, -13, "royalRose", false)
	g:fillBox(-1, 0, -13, 1, 0, -12, "eyeObsidian", false)
	jawGrid:fillBox(-2, -1, -13, 2, -1, -11, "softCream", false)
	jawGrid:fillBox(-1, -1, -14, 1, -1, -13, "pearlWhite", false)
	jawGrid:fillBox(-1, -2, -13, 1, -2, -11, "softCream", false)

	-- Iconic flowing golden Koi Whisker Barbels sweeping outward & backward!
	g:drawLine(2, -1, -13, 5, -2, -11, "royalGold", true)
	g:drawLine(5, -2, -11, 6, -3, -8, "glowGold", true)
	g:drawLine(2, 0, -13, 4, -1, -12, "deepGold", true)

	-- Expressive noble Koi eyes (z = -10 .. -9)
	for _, s in ipairs({ -1, 1 }) do
		g:set(3 * s, 1, -10, "eyeObsidian")
		g:set(3 * s, 2, -10, "eyeObsidian")
		g:set(3 * s, 1, -9, "eyeObsidian")
		g:set(3 * s, 2, -11, "glowGold")
		g:set(3 * s, 0, -10, "royalGold")
	end

	-- 2. ROYAL 3-POINT GOLDEN CROWN perched atop brow (z = -11 .. -6, y = +4 .. +9)
	g:fillBox(-3, 4, -10, 3, 5, -7, "royalGold", false)
	g:fillBox(-2, 5, -10, 2, 5, -7, "deepGold", false)
	-- Center tall crown spire + radiant pink jewel
	g:fillBox(0, 6, -10, 0, 8, -8, "royalGold", false)
	g:set(0, 9, -9, "glowGold")
	g:set(0, 6, -10, "glowPink")
	g:set(0, 7, -10, "glowPink")
	-- Left & right flared crown prongs
	g:fillBox(2, 6, -10, 3, 7, -8, "royalGold", true)
	g:setMirrored(3, 8, -9, "glowGold")
	g:setMirrored(2, 6, -10, "glowPink")

	-- 3. Flowing Regal Dorsal Sail Fin (z = -4 .. +8)
	for z = -4, 8 do
		local u = (z + 4) / 12
		local topY = math.floor(4 + math.sin(u * math.pi * 0.85 + 0.2) * 5.2 + 0.5)
		for y = 3, topY do
			local role = "pearlWhite"
			if y == topY then
				role = "glowGold"
			elseif y == topY - 1 then
				role = "royalRose"
			elseif (z % 2 == 0) and y >= 5 then
				role = "glowPink"
			end
			g:set(0, y, z, role)
			if y <= 4 then
				g:setMirrored(1, y, z, "royalRose")
			end
		end
	end

	-- 4. Articulated Flowing Veil Pectoral Wing-Fins (LeftWing & RightWing!)
	for ix = 4, 10 do
		local frac = (ix - 4) / 6
		local zLead = math.floor(-6 + frac * 5.5)
		local zTrail = math.floor(0 + frac * 5.0)
		local yPos = math.floor(-1 - frac * 2.0)
		for z = zLead, zTrail do
			local role = "pearlWhite"
			if ix >= 9 or z == zTrail then
				role = "glowGold"
			elseif z == zLead then
				role = "royalRose"
			elseif ix >= 7 then
				role = "glowPink"
			end
			rightWingGrid:set(ix, yPos, z, role)
			leftWingGrid:set(-ix, yPos, z, role)
		end
	end

	-- Lower pelvic & anal veil fins
	for step = 0, 3 do
		g:setMirrored(2 + step, -3 - step, -2 + step, if step == 3 then "glowGold" else "pearlWhite")
		g:setMirrored(2 + step, -3 - step, -1 + step, "royalRose")
	end
	g:drawLine(0, -3, 3, 0, -6, 7, "royalRose", false)
	g:drawLine(0, -3, 4, 0, -6, 8, "pearlWhite", false)
	g:set(0, -6, 8, "glowGold")

	-- 5. Majestic Flowing Veil-Forked Koi Tail (z = +10 .. +20 -> TailSegment)
	g:fillBox(-1, -1, 10, 1, 1, 11, "royalRose", false)
	for i = 1, 10 do
		local u = i / 10
		local z = 10 + i
		local outerY = math.floor(1.5 + u * 6.8 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.22) * 3.0) + 0.5)
		for y = innerY, outerY do
			local v = if outerY == innerY then 1 else (y - innerY) / (outerY - innerY)
			local role = "pearlWhite"
			if y == outerY or i >= 9 then
				role = "glowGold"
			elseif v >= 0.72 then
				role = "glowPink"
			elseif i <= 4 or v <= 0.30 then
				role = "royalRose"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
			if i <= 3 and y <= 2 then
				g:setMirrored(1, y, z, "pearlWhite")
				g:setMirrored(1, -y, z, "pearlWhite")
			end
		end
	end

	cachedGrids = {
		body = g,
		jaw = jawGrid,
		leftWing = leftWingGrid,
		rightWing = rightWingGrid,
	}
	return cachedGrids :: KoiRigGrids
end

function HarborKingKoi.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grids = buildVoxelGrids()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grids.body, palette, {
		name = "HarborKingKoi",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 10,
		tailPivotY = 0,
		swimStyle = "Graceful",
		jaw = { grid = grids.jaw, pivotVoxel = Vector3.new(0, -1, -11) },
		leftWing = { grid = grids.leftWing, pivotVoxel = Vector3.new(-4, -1, -4) },
		rightWing = { grid = grids.rightWing, pivotVoxel = Vector3.new(4, -1, -4) },
		glowColor = Color3.fromRGB(255, 168, 224),
		glowBrightness = 1.05,
		glowRange = 10,
		sparkleRate = 24,
		sparkleColorA = Color3.fromRGB(255, 118, 214),
		sparkleColorB = Color3.fromRGB(255, 232, 96),
	})
end

return HarborKingKoi
