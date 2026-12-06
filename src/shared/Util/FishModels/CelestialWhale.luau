--!strict

-- Flagship Colossal Mythic MagicaVoxel Fish Model: "Celestial Whale" (50m Sovereign Leviathan!)
-- Faithfully translates all 4 blueprint orthographic views (Side, Front, Top, Rear):
-- 1. Massive Hydrodynamic Baleen-Whale Torso (Deep Midnight Sapphire + Nebula Violet back)
-- 2. Iconic Pleated Pearl-White & Ice-Cyan Grooved Baleen Throat Belly
-- 3. Ornate Mythic Gold Filigree Jaw Rim, Scrollwork Ribbing & Crown Crest
-- 4. Glowing Sapphire-Crystal Eye Sockets framed in Golden Filigree
-- 5. Radiant Bioluminescent Aqua & Starlight Constellation Veins across back & flanks
-- 6. Broad Sweeping Wing-Like Pectoral Flippers (Gold Leading Spine + Glowing Aqua Membranes)
-- 7. Swept Gold-Tipped Rear Dorsal Fin
-- 8. Colossal Horizontal Crescent Whale Flukes (articulated TailSegment at z >= 13!)
-- Base native length ~12.6 studs (2.4x larger than Poseidon's Trident Fish!) & ultra-lean < 380 parts!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local CelestialWhale = {}

local VOXEL_SIZE = 0.28 -- Colossal native scale (~12.6 studs long base; scales up even larger on hand!)

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	abyssSapphire = { color = Color3.fromRGB(16, 46, 152), material = Enum.Material.SmoothPlastic, studs = false },
	celestialBlue = { color = Color3.fromRGB(32, 112, 224), material = Enum.Material.SmoothPlastic, studs = false },
	nebulaViolet  = { color = Color3.fromRGB(98, 46, 198), material = Enum.Material.SmoothPlastic, studs = false },
	pearlBelly    = { color = Color3.fromRGB(234, 242, 254), material = Enum.Material.SmoothPlastic, studs = false },
	pearlGroove   = { color = Color3.fromRGB(172, 206, 240), material = Enum.Material.SmoothPlastic, studs = false },
	mythicGold    = { color = Color3.fromRGB(246, 198, 66), material = Enum.Material.Metal, studs = false, reflectance = 0.14 },
	mythicGoldD   = { color = Color3.fromRGB(196, 138, 32), material = Enum.Material.Metal, studs = false, reflectance = 0.08 },
	glowAqua      = { color = Color3.fromRGB(78, 238, 255), material = Enum.Material.Neon, studs = false },
	glowStar      = { color = Color3.fromRGB(224, 248, 255), material = Enum.Material.Neon, studs = false },
	glowViolet    = { color = Color3.fromRGB(184, 116, 255), material = Enum.Material.Neon, studs = false },
	mouthDark     = { color = Color3.fromRGB(12, 16, 42), material = Enum.Material.SmoothPlastic, studs = false },
}

type WhaleRigGrids = {
	body: VoxelFishEngine.VoxelGrid,
	jaw: VoxelFishEngine.VoxelGrid,
	leftWing: VoxelFishEngine.VoxelGrid,
	rightWing: VoxelFishEngine.VoxelGrid,
}

local cachedGrids: WhaleRigGrids? = nil

local function buildVoxelGrids(): WhaleRigGrids
	if cachedGrids then
		return cachedGrids
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local jawGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local leftWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local rightWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. COLOSSAL BALEEN-WHALE TORSO (z = -20 snout -> +14 tail peduncle)
	--    Smooth contiguous bands so greedy meshing stays lean (< 380 parts)!
	------------------------------------------------------------------------
	for z = -20, 14 do
		local t = (z + 20) / 34 -- 0 = front snout, 1 = tail peduncle
		local rx: number
		local ry: number
		local cy: number
		if t < 0.22 then
			-- Broad rounded baleen whale snout & jaw swell
			local u = t / 0.22
			local s = math.sqrt(math.max(0.06, u))
			rx = 1.6 + s * 4.2
			ry = 1.3 + s * 3.7
			cy = 0.35 - u * 0.20
		elseif t < 0.56 then
			-- Massive barrel torso
			local u = (t - 0.22) / 0.34
			rx = 5.8 - u * 1.1
			ry = 5.0 - u * 0.9
			cy = 0.15 - u * 0.25
		else
			-- Graceful sweeping taper into the muscular tail stock
			local u = (t - 0.56) / 0.44
			rx = math.max(1.2, 4.7 * (1 - u * 0.74))
			ry = math.max(1.2, 4.1 * (1 - u * 0.70))
			cy = -0.10 - u * 0.35
		end

		local maxX = math.ceil(rx)
		local minY = math.floor(cy - ry)
		local maxY = math.ceil(ry + cy)
		local jawLineY = math.floor(cy - ry * 0.08)

		for y = minY, maxY do
			local ny = (y - cy) / math.max(0.6, ry)
			if math.abs(ny) <= 1.02 then
				local spanX = math.floor(rx * math.sqrt(math.max(0.02, 1 - math.min(0.98, ny * ny))) + 0.35)
				if spanX >= 0 then
					if y < jawLineY and z <= -4 then
						-- Articulated Lower Baleen Jaw (compiled into JawSegment so mouth opens/closes smoothly!)
						local bellyRole = if (y % 2 == 0) then "pearlBelly" else "pearlGroove"
						jawGrid:fillBox(-spanX, y, z, spanX, y, z, bellyRole, false)
						if y == jawLineY - 1 then
							jawGrid:setMirrored(spanX, y, z, "glowAqua")
							if spanX >= 2 and z >= -18 then
								-- Dark abyssal tongue/throat interior inside jaw
								jawGrid:fillBox(-(spanX - 1), y, z, spanX - 1, y, z, "mouthDark", false)
							end
						end
					elseif y < jawLineY and z <= 2 then
						-- Aft Pleated Baleen Throat Belly attached seamlessly to torso
						local bellyRole = if (y % 2 == 0) then "pearlBelly" else "pearlGroove"
						g:fillBox(-spanX, y, z, spanX, y, z, bellyRole, false)
						if y == jawLineY - 1 then
							g:setMirrored(spanX, y, z, "glowAqua")
						end
					elseif y == jawLineY and z <= -4 then
						-- Sweeping Golden Filigree Upper Jaw Rim + Dark Abyssal Palate Ceiling!
						g:fillBox(-spanX, y, z, spanX, y, z, "mouthDark", false)
						g:setMirrored(spanX, y, z, "mythicGold")
						if z <= -17 then
							g:fillBox(-spanX, y, z, spanX, y, z, "mythicGold", false)
						end
					else
						-- Deep Cosmic Midnight-Sapphire & Nebula-Violet Back + Celestial Blue Flanks
						local role = if ny > 0.52
							then (if (z >= -6 and z <= 6) then "nebulaViolet" else "abyssSapphire")
							elseif ny > 0.05 then "celestialBlue"
							else "abyssSapphire"
						g:fillBox(-spanX, y, z, spanX, y, z, role, false)
					end
				end
			end
		end

		-- Radiant Bioluminescent Aqua & Starlight Constellation Veins along upper back & flanks!
		if z >= -14 and z <= 11 and (z % 4 == 0) then
			local crestY = math.floor(cy + ry * 0.92)
			local flankX = math.max(1, math.floor(rx * 0.95))
			g:set(0, crestY, z, if (z % 8 == 0) then "glowStar" else "glowAqua")
			g:setMirrored(flankX, math.floor(cy + ry * 0.25), z, "glowAqua")
			if z >= -4 and z <= 6 then
				g:setMirrored(math.max(1, flankX - 1), math.floor(cy + ry * 0.58), z, "glowViolet")
			end
		end
	end

	------------------------------------------------------------------------
	-- 2. ORNATE MYTHIC GOLD FILIGREE ARMOR RIBS & SAPPHIRE-CRYSTAL EYES
	------------------------------------------------------------------------
	-- Sweeping Golden Eye-Frame Scrollwork + Glowing Sapphire Crystal Eyes (z = -11..-8)
	g:fillBox(-5, 1, -12, -5, 2, -8, "mythicGold", false)
	g:fillBox(5, 1, -12, 5, 2, -8, "mythicGold", false)
	g:setMirrored(6, 1, -10, "glowAqua")
	g:setMirrored(6, 1, -11, "glowStar")
	-- Golden Crown Crest Ribbing on the whale's brow (Front & Top View!)
	g:fillBox(-3, 4, -14, 3, 4, -13, "mythicGold", false)
	g:set(0, 5, -13, "glowViolet")
	-- Diagonal Golden Mythic Alloy Harness Ribs wrapping torso & tail peduncle!
	for _, bandZ in ipairs({ -3, 5, 11 }) do
		local t = (bandZ + 20) / 34
		local rx = if t < 0.56 then 5.8 - ((t - 0.22) / 0.34) * 1.1 else math.max(1.5, 4.7 * (1 - ((t - 0.56) / 0.44) * 0.74))
		local ry = if t < 0.56 then 5.0 - ((t - 0.22) / 0.34) * 0.9 else math.max(1.5, 4.1 * (1 - ((t - 0.56) / 0.44) * 0.70))
		local sx = math.max(1, math.floor(rx + 0.4))
		local sy = math.max(1, math.floor(ry + 0.3))
		g:fillBox(-sx, 0, bandZ, -sx, sy - 1, bandZ, "mythicGold", false)
		g:fillBox(sx, 0, bandZ, sx, sy - 1, bandZ, "mythicGold", false)
		g:fillBox(-sx + 1, sy, bandZ, sx - 1, sy, bandZ, "mythicGold", false)
	end

	------------------------------------------------------------------------
	-- 3. SWEPT GOLD-TIPPED REAR DORSAL FIN (z = +4 .. +9)
	------------------------------------------------------------------------
	g:fillBox(0, 4, 4, 0, 5, 8, "abyssSapphire", false)
	g:fillBox(0, 6, 6, 0, 6, 9, "mythicGold", false)
	g:set(0, 7, 8, "glowAqua")

	------------------------------------------------------------------------
	-- 4. ARTICULATED SWEEPING WING-LIKE PECTORAL FLIPPERS (LeftWing & RightWing!)
	--    Gold Leading Armor Spine + Glowing Aqua & Violet Crystal Membrane
	------------------------------------------------------------------------
	for step = 0, 9 do
		local frac = step / 9
		local fx = 5 + step
		local fy = math.floor(-1.2 - frac * 3.4)
		local zLead = math.floor(-7 + frac * 11.5)
		local chord = math.max(2, math.floor(4.8 - frac * 2.8))
		local zBack = zLead + chord

		-- Leading Mythic Gold Fin Spine
		rightWingGrid:set(fx, fy, zLead, "mythicGold")
		leftWingGrid:set(-fx, fy, zLead, "mythicGold")
		local subLead = if step % 2 == 0 then "glowAqua" else "celestialBlue"
		rightWingGrid:set(fx, fy, zLead + 1, subLead)
		leftWingGrid:set(-fx, fy, zLead + 1, subLead)
		if zBack >= zLead + 2 then
			local memCol = if frac > 0.65 then "glowViolet" elseif frac > 0.35 then "glowAqua" else "celestialBlue"
			rightWingGrid:fillBox(fx, fy, zLead + 2, fx, fy, zBack, memCol, false)
			leftWingGrid:fillBox(-fx, fy, zLead + 2, -fx, fy, zBack, memCol, false)
		end
		-- Gleaming Gold Trailing Rim along flipper tips
		rightWingGrid:set(fx, fy, zBack, "mythicGoldD")
		leftWingGrid:set(-fx, fy, zBack, "mythicGoldD")
	end

	------------------------------------------------------------------------
	-- 5. COLOSSAL HORIZONTAL CRESCENT WHALE FLUKES (z = +14 .. +24, TailSegment!)
	--    Articulated at tailSplitZ = 14 for majestic live tail swimming!
	------------------------------------------------------------------------
	for z = 14, 24 do
		local frac = (z - 14) / 10 -- 0 = peduncle root, 1 = sweeping fluke tips
		local span = math.floor(1.4 + frac * 10.5)
		local innerNotch = if z >= 20 then math.floor((z - 19) * 1.45) else 0
		local ty = math.floor(-0.4 + frac * 1.6)

		-- Central tail stock keel + gold crest
		if innerNotch == 0 then
			g:fillBox(-1, ty, z, 1, ty, z, if z <= 16 then "abyssSapphire" else "mythicGold", false)
		end
		-- Broad left & right horizontal whale flukes with gold outer edge & glowing crystal veins!
		local xStart = math.max(1, innerNotch)
		if span >= xStart then
			local bodyCol = if frac > 0.68 then "glowAqua" elseif frac > 0.35 then "celestialBlue" else "abyssSapphire"
			g:fillBox(xStart, ty, z, span, ty, z, bodyCol, false)
			g:fillBox(-span, ty, z, -xStart, ty, z, bodyCol, false)
			-- Gold trailing/leading scrollwork edge & glowing aqua star tips
			g:setMirrored(span, ty, z, if z >= 22 then "glowStar" else "mythicGold")
			if span - 1 >= xStart and (z % 2 == 0) then
				g:setMirrored(span - 1, ty, z, "glowViolet")
			end
		end
	end

	cachedGrids = {
		body = g,
		jaw = jawGrid,
		leftWing = leftWingGrid,
		rightWing = rightWingGrid,
	}
	return cachedGrids :: WhaleRigGrids
end

function CelestialWhale.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grids = buildVoxelGrids()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	local glowColor = Color3.fromRGB(92, 236, 255)
	local sparkleB = Color3.fromRGB(186, 122, 255)
	if mutationId == "Golden" then
		glowColor = Color3.fromRGB(255, 214, 52)
		sparkleB = Color3.fromRGB(255, 248, 190)
	elseif mutationId == "Rainbow" then
		glowColor = Color3.fromRGB(255, 108, 224)
		sparkleB = Color3.fromRGB(72, 242, 255)
	elseif mutationId == "Glitched" then
		glowColor = Color3.fromRGB(0, 255, 224)
		sparkleB = Color3.fromRGB(255, 42, 180)
	end

	return VoxelFishEngine.compile(grids.body, palette, {
		name = "CelestialWhale",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		outlineColor = Color3.fromRGB(10, 14, 28),
		tailSplitZ = 14,
		tailPivotY = 0,
		tailAxis = "Pitch", -- Authentic vertical up/down whale fluke propulsion!
		swimStyle = "Graceful",
		jaw = { grid = grids.jaw, pivotVoxel = Vector3.new(0, -1, -4) },
		leftWing = { grid = grids.leftWing, pivotVoxel = Vector3.new(-5, -1, -6) },
		rightWing = { grid = grids.rightWing, pivotVoxel = Vector3.new(5, -1, -6) },
		glowColor = glowColor,
		glowBrightness = 1.4,
		glowRange = 16,
		sparkleRate = 36,
		sparkleColorA = glowColor,
		sparkleColorB = sparkleB,
	})
end

return CelestialWhale
