--!strict

-- Flagship Mythic Stud-Voxel Fish Model: "Poseidon's Trident Fish"
-- Faithfully translates all 10 blueprint components into chunky LEGO/stud-voxel geometry:
-- 1. Golden 3-pronged Poseidon Trident Crest + Aqua-Cyan Gem Orb
-- 2. Armored Head Helmet + Fierce Brow + Recessed Neon Cyan Eyes
-- 3. Open Toothed Upper/Lower Jaws + White Voxel Fangs
-- 4. Tapered Layered Armored Body Core + 2 Diagonal Golden Armor Bands
-- 5. Twin-Peaked Swept Dorsal Sail Fin (Gold Leading Spine + Glowing Cyan Rays)
-- 6. Wide Wing-Like Pectoral Side Fins (Gold Shoulder Pauldrons + Neon Veins)
-- 7. Paired Lower Pelvic Fins + Rear Anal Fin Spikes + Tail Peduncle Spines
-- 8. Broad Crescent-Forked Tail Fin (in articulated TailSegment for swimming wag!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local PoseidonsTridentFish = {}

local VOXEL_SIZE = 0.15

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	oceanBlue = { color = Color3.fromRGB(18, 82, 184), material = Enum.Material.SmoothPlastic, studs = false },
	ceruleanLight = { color = Color3.fromRGB(44, 136, 228), material = Enum.Material.SmoothPlastic, studs = false },
	deepNavy = { color = Color3.fromRGB(12, 22, 56), material = Enum.Material.SmoothPlastic, studs = false },
	armorGold = { color = Color3.fromRGB(216, 144, 18), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.08 },
	armorGoldBright = { color = Color3.fromRGB(248, 192, 42), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.12 },
	glowCyan = { color = Color3.fromRGB(48, 226, 255), material = Enum.Material.Neon, studs = false },
	glowWhite = { color = Color3.fromRGB(210, 248, 255), material = Enum.Material.Neon, studs = false },
	teethWhite = { color = Color3.fromRGB(242, 246, 252), material = Enum.Material.SmoothPlastic, studs = false },
	mouthDark = { color = Color3.fromRGB(10, 14, 28), material = Enum.Material.SmoothPlastic, studs = false },
}

type PoseidonRigGrids = {
	body: VoxelFishEngine.VoxelGrid,
	jaw: VoxelFishEngine.VoxelGrid,
	leftWing: VoxelFishEngine.VoxelGrid,
	rightWing: VoxelFishEngine.VoxelGrid,
}

local cachedGrids: PoseidonRigGrids? = nil

local function buildVoxelGrids(): PoseidonRigGrids
	if cachedGrids then
		return cachedGrids
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local jawGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local leftWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local rightWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. BODY CORE (z = -9 .. +11): Tapered armored hydrodynamic torso
	------------------------------------------------------------------------
	for z = -9, 11 do
		local t: number
		local rx: number
		local ry: number
		local cy: number
		if z <= -4 then
			-- Neck / shoulder transition
			t = (z + 9) / 5
			rx = 2.8 + t * 1.4
			ry = 2.8 + t * 1.3
			cy = 0.1
		else
			-- Muscular torso tapering smoothly into tail peduncle
			t = (z + 4) / 15
			local ease = 1 - t * t * 0.25 - t * 0.55
			rx = math.max(1.25, 4.2 * (1 - t * 0.72))
			ry = math.max(1.35, 4.1 * ease)
			cy = 0.1 - t * 0.25
		end

		local maxX = math.ceil(rx)
		local maxY = math.ceil(ry) + 1
		local minY = math.floor(cy - ry) - 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				-- Octagonal-rounded sleek cross-section
				local d2 = nx * nx + ny * ny
				local diamond = math.abs(nx) * 0.35 + math.abs(ny) * 0.35
				if d2 <= 1.0 and diamond <= 0.62 then
					local role = "oceanBlue"
					-- Overlapping stepped armor scale bands every 3 voxels
					local isSeam = ((z + 10) % 3 == 0)
					if y <= cy - ry + 1.1 then
						role = "deepNavy"
					elseif y >= cy + ry - 1.05 then
						role = if isSeam then "oceanBlue" else "ceruleanLight"
					elseif isSeam and math.abs(x) >= rx - 1.2 then
						role = "deepNavy"
					elseif math.abs(x) <= 1 and y >= cy + ry - 1.6 then
						role = "ceruleanLight"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Subtle glowing cyan lateral scale spots along the mid-flank seam
		if z >= -1 and z <= 9 and (z % 3 == 1) then
			local flankX = math.max(2, math.floor(rx + 0.3))
			g:setMirrored(flankX, math.floor(cy + 0.2), z, "glowCyan")
		end
	end

	------------------------------------------------------------------------
	-- 2. TWO DIAGONAL GOLDEN ARMOR BANDS wrapping around torso
	------------------------------------------------------------------------
	local bandCenters = { -2.2, 2.8 }
	for bandIdx, baseZ in ipairs(bandCenters) do
		for y = -4, 4 do
			local zCenter = math.floor(baseZ - y * 0.42 + 0.5)
			local t = math.clamp((zCenter + 4) / 15, 0, 1)
			local rx = if zCenter <= -4 then 4.1 else math.max(1.8, 4.2 * (1 - t * 0.72))
			local ry = if zCenter <= -4 then 4.0 else math.max(1.8, 4.1 * (1 - t * t * 0.25 - t * 0.55))
			local ny = y / ry
			if math.abs(ny) <= 1.02 then
				local shellX = math.max(1, math.floor(rx * math.sqrt(math.max(0.05, 1 - math.min(0.95, ny * ny))) + 0.65))
				local goldRole = if y >= 2 then "armorGoldBright" else "armorGold"
				-- Proud armored collar rib
				g:setMirrored(shellX, y, zCenter, goldRole)
				g:setMirrored(shellX, y, zCenter + 1, "armorGold")
				if math.abs(y) >= math.floor(ry) - 1 then
					for ix = -shellX, shellX do
						g:set(ix, y, zCenter, goldRole)
					end
				end
				-- Glowing cyan energy seam tucked behind the first armor band
				if bandIdx == 1 and y >= -2 and y <= 2 then
					g:setMirrored(shellX, y, zCenter + 2, "glowCyan")
				end
			end
		end
	end

	------------------------------------------------------------------------
	-- 3. HEAD ARMOR (HELMET), EYES, JAW & FANGS (z = -17 .. -8)
	------------------------------------------------------------------------
	-- Upper armored snout & helmet brow
	for z = -17, -9 do
		local frac = (z + 17) / 8 -- 0 at tip, 1 at neck
		local rx = 1.0 + frac * 2.4
		local topY = math.floor(1.2 + frac * 2.6)
		local botY = 0
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = botY, topY do
				if math.abs(x) <= rx then
					local role = "oceanBlue"
					if y == topY then
						role = if math.abs(x) <= 1 then "armorGoldBright" else "ceruleanLight"
					elseif y == topY - 1 and math.abs(x) >= rx - 0.8 then
						role = "deepNavy"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Golden armored helmet brow ridge sweeping back over eyes & cheeks
	g:drawLine(0, 2, -17, 0, 4, -10, "armorGoldBright", false)
	g:drawLine(1, 2, -16, 3, 3, -10, "armorGold", true)
	g:drawLine(2, 1, -15, 4, 2, -9, "armorGold", true)
	g:drawLine(3, 0, -13, 4, -1, -8, "armorGold", true) -- swept cheek plate

	-- Fierce hooded dark-navy brow ridge & recessed glowing Aqua-Cyan Eye Gems
	g:fillBox(2, 2, -14, 3, 2, -11, "deepNavy", true)
	g:setMirrored(3, 1, -13, "glowWhite")
	g:setMirrored(3, 1, -12, "glowCyan")
	g:setMirrored(2, 1, -13, "glowCyan")
	g:setMirrored(3, 0, -12, "deepNavy")

	-- Dark open mouth cavity + articulated armored lower jaw (JawSegment!)
	g:fillBox(-2, -1, -15, 2, 0, -10, "mouthDark", false)
	for z = -16, -9 do
		local frac = (z + 16) / 7
		local rx = 0.8 + frac * 2.2
		local maxX = math.floor(rx + 0.4)
		for x = -maxX, maxX do
			jawGrid:set(x, -2, z, if math.abs(x) == maxX then "oceanBlue" else "deepNavy")
			if z >= -14 then
				jawGrid:set(x, -3, z, "deepNavy")
			end
		end
	end
	-- Lower jaw armored chin tip & articulated fangs!
	jawGrid:set(0, -2, -16, "ceruleanLight")
	jawGrid:setMirrored(1, -2, -16, "oceanBlue")
	jawGrid:setMirrored(1, -1, -16, "teethWhite")
	jawGrid:setMirrored(2, -1, -14, "teethWhite")
	jawGrid:setMirrored(2, -1, -12, "teethWhite")
	jawGrid:set(0, -1, -16, "teethWhite")
	-- Upper sharp fangs mounted on upper helmet snout
	g:setMirrored(1, 0, -16, "teethWhite")
	g:setMirrored(2, 0, -14, "teethWhite")

	------------------------------------------------------------------------
	-- 4. POSEIDON'S GOLDEN TRIDENT CREST (z = -15 .. -10, y = +4 .. +12)
	------------------------------------------------------------------------
	-- Crown base collar seated onto the helmet
	g:fillBox(-2, 4, -13, 2, 5, -11, "armorGold", false)
	g:fillBox(-1, 5, -14, 1, 6, -12, "armorGold", false)

	-- Glowing Aqua-Cyan Center Gem Orb mounted in the trident crown
	g:set(0, 5, -14, "glowWhite")
	g:set(0, 6, -14, "glowCyan")
	g:set(0, 5, -13, "glowCyan")

	-- Wide sculpted golden trident crossbar
	g:fillBox(-4, 6, -13, 4, 6, -12, "armorGold", false)
	g:setMirrored(4, 7, -13, "armorGold")
	g:setMirrored(4, 7, -12, "armorGold")

	-- Tall Center Spear Prong (rises to y = +12!)
	g:fillBox(0, 7, -13, 0, 11, -12, "armorGold", false)
	g:set(0, 11, -13, "armorGoldBright")
	g:set(0, 12, -13, "armorGoldBright")
	g:setMirrored(1, 9, -13, "armorGoldBright") -- center spearhead barbs
	g:setMirrored(1, 10, -13, "armorGold")

	-- Left & Right Curved Outer Trident Prongs (flared outward & hooked upward!)
	g:setMirrored(5, 7, -13, "armorGold")
	g:setMirrored(5, 8, -13, "armorGold")
	g:setMirrored(5, 9, -13, "armorGold")
	g:setMirrored(4, 8, -13, "armorGold")
	g:setMirrored(4, 9, -14, "armorGoldBright")
	g:setMirrored(4, 10, -14, "armorGoldBright")
	g:setMirrored(3, 11, -14, "armorGoldBright") -- inward hooked trident tip!
	g:setMirrored(4, 10, -13, "armorGold")

	------------------------------------------------------------------------
	-- 5. UPPER FIN / TWIN-PEAKED SWEPT DORSAL SAIL (z = -8 .. +9)
	------------------------------------------------------------------------
	-- Forward dorsal crest blade (behind helmet)
	for step = 0, 6 do
		local z = -8 + step
		local h = math.floor(4 + step * 1.05)
		local baseY = 4
		for y = baseY, h do
			local role = "oceanBlue"
			if y == h then
				role = if step <= 4 then "armorGoldBright" else "glowCyan"
			elseif y == h - 1 and step <= 4 then
				role = "armorGold"
			elseif y >= baseY + 2 and step >= 3 then
				role = "glowCyan"
			end
			g:set(0, y, z, role)
			if y <= baseY + 2 then
				g:setMirrored(1, y, z, "deepNavy")
			end
		end
	end

	-- Main sweeping serrated dorsal sail fin (peaking tall & sweeping backward)
	for z = -1, 9 do
		local topY: number
		local minY = 3
		if z <= 5 then
			topY = math.floor(5 + (z + 1) * 1.1) -- climbs steeply from y=5 to y=11
		else
			-- Swept concave trailing edge with jagged fin serrations
			topY = math.max(3, math.floor(11 - (z - 5) * 1.75))
			if z == 7 then topY += 1 end -- sharp fin notch spike
		end
		if z >= 5 then
			minY = math.max(2, 3 - math.floor((z - 4) * 0.35))
		end

		for y = minY, topY do
			local role = "oceanBlue"
			if y == topY then
				role = if z <= 1 then "armorGoldBright" elseif z >= 4 then "glowWhite" else "glowCyan"
			elseif y == topY - 1 then
				role = if z <= 1 then "armorGold" else "glowCyan"
			elseif (y - z) == 3 or (y - z) == 5 then
				-- Diagonal radiant aqua-cyan fin veins!
				role = "glowCyan"
			elseif y == minY then
				role = "deepNavy"
			end
			g:set(0, y, z, role)
			-- Give fin root crisp 3-voxel structural thickness
			if y <= minY + 1 and z <= 4 then
				g:setMirrored(1, y, z, "oceanBlue")
			end
		end
	end

	------------------------------------------------------------------------
	-- 6. WIDE SWEPT PECTORAL WING FINS (Left & Right, x = ±4 .. ±11)
	------------------------------------------------------------------------
	-- Golden shoulder pauldrons anchoring the pectoral wings
	g:fillBox(4, -1, -6, 5, 1, -4, "armorGold", true)
	g:setMirrored(5, 1, -5, "armorGoldBright")

	for ix = 4, 11 do
		local frac = (ix - 4) / 7 -- 0 at body, 1 at wingtip
		local zLead = math.floor(-5 + frac * 7.2)
		local zTrail = math.floor(0 + frac * 4.2)
		local yPos = math.floor(-1 - frac * 2.4)

		-- Serrated wing trailing notches
		if ix == 8 then zTrail -= 1 end
		if ix == 10 then zTrail += 1 end

		for z = zLead, zTrail do
			local role = "oceanBlue"
			if z == zLead and ix <= 6 then
				role = "armorGold"
			elseif ix >= 10 or (z == zTrail and ix >= 7) then
				role = if ix >= 11 then "glowWhite" else "glowCyan"
			elseif z == zLead + 1 and ix >= 6 then
				role = "glowCyan"
			elseif z == zLead then
				role = "ceruleanLight"
			end
			rightWingGrid:set(ix, yPos, z, role)
			leftWingGrid:set(-ix, yPos, z, role)
			-- Extra thickness near shoulder root
			if ix <= 6 then
				local subRole = if ix == 4 then "deepNavy" else "oceanBlue"
				rightWingGrid:set(ix, yPos - 1, z, subRole)
				leftWingGrid:set(-ix, yPos - 1, z, subRole)
			end
		end
	end

	------------------------------------------------------------------------
	-- 7. LOWER PELVIC FINS, REAR ANAL SPIKES & EXTRA TAIL SPINES
	------------------------------------------------------------------------
	-- Paired downward-swept pelvic fins under belly
	for step = 0, 4 do
		local x = 2 + math.floor(step * 0.7)
		local y = -3 - step
		local z0 = -3 + step
		local z1 = z0 + math.max(0, 2 - math.floor(step * 0.5))
		for z = z0, z1 do
			local role = if step >= 3 then "glowCyan" elseif step == 0 then "deepNavy" else "oceanBlue"
			g:setMirrored(x, y, z, role)
		end
	end

	-- Rear Anal Fin Spikes (ventral keel)
	g:drawLine(0, -3, 3, 0, -6, 6, "oceanBlue", false)
	g:set(0, -6, 6, "glowCyan")
	g:drawLine(0, -2, 5, 0, -5, 8, "oceanBlue", false)
	g:set(0, -5, 8, "glowCyan")
	g:drawLine(0, -2, 8, 0, -4, 10, "deepNavy", false)
	g:set(0, -4, 10, "glowCyan")

	-- Extra decorative dorsal peduncle spines leading into the tail
	g:set(0, 3, 8, "armorGold")
	g:set(0, 4, 9, "glowCyan")
	g:set(0, 3, 10, "ceruleanLight")

	------------------------------------------------------------------------
	-- 8. MAJESTIC CRESCENT-FORKED TAIL FIN (z = +11 .. +20 -> TailSegment!)
	------------------------------------------------------------------------
	-- Tail root connector at z = 11
	g:fillBox(-1, -1, 11, 1, 1, 12, "deepNavy", false)
	g:set(0, 0, 12, "oceanBlue")

	for z = 12, 20 do
		local frac = (z - 12) / 8 -- 0 at root, 1 at outer tips
		local maxReachUp = math.floor(1.5 + frac * 7.2)
		local maxReachDown = math.floor(1.5 + frac * 6.2)
		-- Deep crescent V-fork cutout starting past z = 15
		local innerGap = if z >= 15 then math.floor((z - 14.5) * 1.15) else -1

		-- Upper tail lobe
		for y = math.max(0, innerGap), maxReachUp do
			local role = "oceanBlue"
			if y == maxReachUp or z == 20 then
				role = if z >= 18 then "glowWhite" else "glowCyan"
			elseif y == maxReachUp - 1 or (y == math.floor(frac * 4.5 + 1)) then
				role = "glowCyan"
			elseif z <= 14 and y <= 2 then
				role = "deepNavy"
			elseif y >= maxReachUp - 2 then
				role = "ceruleanLight"
			end
			g:set(0, y, z, role)
			if z <= 14 and y <= 2 then
				g:setMirrored(1, y, z, "oceanBlue")
			end
		end

		-- Lower tail lobe
		for y = -maxReachDown, math.min(-1, -innerGap) do
			local ay = -y
			local role = "oceanBlue"
			if ay == maxReachDown or z >= 19 then
				role = if z >= 18 then "glowWhite" else "glowCyan"
			elseif ay == maxReachDown - 1 or (ay == math.floor(frac * 4.0 + 1)) then
				role = "glowCyan"
			elseif z <= 14 and ay <= 2 then
				role = "deepNavy"
			elseif ay >= maxReachDown - 2 then
				role = "ceruleanLight"
			end
			g:set(0, y, z, role)
			if z <= 14 and ay <= 2 then
				g:setMirrored(1, y, z, "oceanBlue")
			end
		end
	end

	cachedGrids = {
		body = g,
		jaw = jawGrid,
		leftWing = leftWingGrid,
		rightWing = rightWingGrid,
	}
	return cachedGrids :: PoseidonRigGrids
end

function PoseidonsTridentFish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grids = buildVoxelGrids()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	local glowColor = Color3.fromRGB(58, 232, 255)
	local sparkleB = Color3.fromRGB(255, 224, 110)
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
		name = "PoseidonsTridentFish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		outlineColor = Color3.fromRGB(10, 14, 26),
		tailSplitZ = 11,
		tailPivotY = 0,
		jaw = { grid = grids.jaw, pivotVoxel = Vector3.new(0, -2, -9) },
		leftWing = { grid = grids.leftWing, pivotVoxel = Vector3.new(-4, -1, -4) },
		rightWing = { grid = grids.rightWing, pivotVoxel = Vector3.new(4, -1, -4) },
		glowColor = glowColor,
		glowBrightness = 1.1,
		glowRange = 11,
		sparkleRate = 28,
		sparkleColorA = glowColor,
		sparkleColorB = sparkleB,
	})
end

return PoseidonsTridentFish
