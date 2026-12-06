--!strict

-- Flagship Mythic MagicaVoxel Fish Model: "PrismaticLeviathan" ("Prismatic Coral Dragon")
-- Mythic rainbow guardian of Coral Bay:
-- • Majestic undulating sea-dragon serpent torso with alternating prismatic magenta, cyan, violet & gold scale bands
-- • Sculpted Horned Coral Dragon Head with twin swept crystal horns, flowing neon cyan dragon whiskers & glowing eyes
-- • Sweeping crystalline coral dorsal mane running the length of the spine + broad scalloped dragon wing-fins
-- • Radiant twin-plumed forked crystal dragon tail (articulated TailSegment!) + Mythic prismatic sparkle aura!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local PrismaticLeviathan = {}

local VOXEL_SIZE = 0.14

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	prismMagenta = { color = Color3.fromRGB(246, 72, 188), material = Enum.Material.SmoothPlastic, studs = false },
	prismViolet = { color = Color3.fromRGB(134, 62, 242), material = Enum.Material.SmoothPlastic, studs = false },
	prismTeal = { color = Color3.fromRGB(36, 198, 212), material = Enum.Material.SmoothPlastic, studs = false },
	deepCoral = { color = Color3.fromRGB(74, 24, 118), material = Enum.Material.SmoothPlastic, studs = false },
	pearlBelly = { color = Color3.fromRGB(244, 238, 255), material = Enum.Material.SmoothPlastic, studs = false },
	glowCyan = { color = Color3.fromRGB(88, 246, 255), material = Enum.Material.Neon, studs = false },
	glowPink = { color = Color3.fromRGB(255, 112, 224), material = Enum.Material.Neon, studs = false },
	glowGold = { color = Color3.fromRGB(255, 228, 86), material = Enum.Material.Neon, studs = false },
	fangWhite = { color = Color3.fromRGB(250, 252, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

type DragonRigGrids = {
	body: VoxelFishEngine.VoxelGrid,
	jaw: VoxelFishEngine.VoxelGrid,
	leftWing: VoxelFishEngine.VoxelGrid,
	rightWing: VoxelFishEngine.VoxelGrid,
}

local cachedGrids: DragonRigGrids? = nil

local function buildVoxelGrids(): DragonRigGrids
	if cachedGrids then
		return cachedGrids
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local jawGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local leftWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)
	local rightWingGrid = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Majestic Undulating Prismatic Dragon Torso (z = -12 .. +14)
	for z = -12, 14 do
		local t = (z + 12) / 26
		local cx = math.floor(math.sin((z + 4) * 0.24) * 1.4 + 0.5)
		local cy = math.floor(math.cos((z + 6) * 0.22) * 1.1 + 0.5)
		local rx = math.max(1.3, 3.45 * (1 - t * 0.45))
		local ry = math.max(1.4, 3.65 * (1 - t * 0.42))

		for dx = -math.ceil(rx), math.ceil(rx) do
			for dy = -math.ceil(ry), math.ceil(ry) do
				local nx = dx / rx
				local ny = dy / ry
				if nx * nx + ny * ny <= 1.0 then
					local x = cx + dx
					local y = cy + dy
					local role = "prismMagenta"
					if dy <= -ry + 1.0 then
						role = "pearlBelly"
					elseif dy >= ry - 0.9 then
						role = "deepCoral"
					else
						local band = math.floor((z + 14) / 3) % 3
						if band == 0 then
							role = "prismMagenta"
						elseif band == 1 then
							role = "prismViolet"
						else
							role = "prismTeal"
						end
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Luminous prismatic diamond ridge jewels down both flanks
		if z >= -8 and z <= 10 and (z % 4 == 0) then
			local fx = math.max(2, math.floor(rx + 0.35))
			g:set(cx + fx, cy, z, "glowCyan")
			g:set(cx - fx, cy, z, "glowCyan")
		end

		-- Sweeping Crystalline Coral Dorsal Mane & Spines running full length!
		if z >= -10 and z <= 12 then
			local maneH = math.max(2, math.floor(4.6 - t * 2.0 + (if z % 2 == 0 then 1 else 0)))
			for r = 1, maneH do
				local fy = cy + math.ceil(ry) + r - 1
				local role = if r == maneH then (if z % 3 == 0 then "glowGold" elseif z % 3 == 1 then "glowCyan" else "glowPink")
					elseif r == maneH - 1 then "prismMagenta"
					else "deepCoral"
				g:set(cx, fy, z, role)
			end
		end
	end

	-- 2. Horned Crystalline Coral Dragon Head (z = -20 .. -12)
	g:fillBox(-3, 0, -16, 3, 3, -12, "prismViolet", false)
	g:fillBox(-2, 1, -19, 2, 3, -16, "prismMagenta", false)
	g:fillBox(-1, 1, -20, 1, 2, -19, "glowGold", false) -- crowned nose ridge
	-- Articulated open dragon jaw + sharp fangs (JawSegment!)
	g:fillBox(-2, 0, -17, 2, 0, -13, "deepCoral", false) -- dark upper palate inside snout
	g:setMirrored(1, 0, -19, "fangWhite")
	g:setMirrored(2, 0, -17, "fangWhite")
	jawGrid:fillBox(-2, -2, -18, 2, -1, -12, "deepCoral", false)
	jawGrid:fillBox(-1, -2, -19, 1, -2, -18, "pearlBelly", false)
	jawGrid:setMirrored(2, -1, -15, "fangWhite")
	jawGrid:setMirrored(1, -1, -18, "fangWhite")

	-- Twin Swept Crystal Dragon Horns curving majestically upward & backward!
	g:drawLine(2, 3, -15, 4, 7, -11, "glowGold", true)
	g:drawLine(4, 7, -11, 5, 9, -9, "glowCyan", true)
	g:drawLine(3, 2, -14, 5, 4, -10, "prismMagenta", true)
	g:setMirrored(5, 4, -10, "glowPink")

	-- Flowing Luminous Dragon Whiskers sweeping back along cheeks!
	g:drawLine(2, 0, -19, 5, -1, -16, "glowCyan", true)
	g:drawLine(5, -1, -16, 7, -2, -11, "glowPink", true)

	-- Piercing Luminous Dragon Eyes
	g:setMirrored(3, 2, -16, "glowGold")
	g:setMirrored(3, 2, -15, "glowCyan")
	g:setMirrored(3, 3, -16, "deepCoral")

	-- 3. Articulated Scalloped Dragon Pectoral Wing-Fins (LeftWing & RightWing!)
	for ix = 4, 11 do
		local frac = (ix - 4) / 7
		local zLead = math.floor(-8 + frac * 6.5)
		local zTrail = math.floor(-2 + frac * 6.2)
		local yPos = math.floor(0 - frac * 2.2)
		for z = zLead, zTrail do
			local role = "prismTeal"
			if ix >= 10 or z == zTrail then
				role = if ix % 2 == 0 then "glowCyan" else "glowPink"
			elseif z == zLead then
				role = "glowGold"
			elseif ix <= 6 then
				role = "prismViolet"
			end
			rightWingGrid:set(ix, yPos, z, role)
			leftWingGrid:set(-ix, yPos, z, role)
		end
	end

	-- Rear dragon pelvic fins
	for step = 0, 4 do
		g:setMirrored(3 + step, -2 - math.floor(step * 0.5), 4 + step, if step >= 3 then "glowPink" else "prismMagenta")
	end

	-- 4. Radiant Twin-Plumed Forked Crystal Dragon Tail (z = +14 .. +24 -> TailSegment!)
	g:fillBox(-1, -1, 14, 1, 1, 15, "deepCoral", false)
	for i = 1, 10 do
		local u = i / 10
		local z = 14 + i
		local outerY = math.floor(1.5 + u * 7.2 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.18) * 3.8) + 0.5)
		for y = innerY, outerY do
			local role = "prismViolet"
			if y == outerY or i >= 9 then
				role = if (i + y) % 2 == 0 then "glowCyan" else "glowGold"
			elseif y == outerY - 1 then
				role = "glowPink"
			elseif i >= 5 then
				role = "prismTeal"
			else
				role = "prismMagenta"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
		end
	end

	cachedGrids = {
		body = g,
		jaw = jawGrid,
		leftWing = leftWingGrid,
		rightWing = rightWingGrid,
	}
	return cachedGrids :: DragonRigGrids
end

function PrismaticLeviathan.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grids = buildVoxelGrids()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grids.body, palette, {
		name = "PrismaticLeviathan",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 14,
		tailPivotY = 0,
		swimStyle = "Serpent",
		jaw = { grid = grids.jaw, pivotVoxel = Vector3.new(0, -1, -12) },
		leftWing = { grid = grids.leftWing, pivotVoxel = Vector3.new(-4, 0, -6) },
		rightWing = { grid = grids.rightWing, pivotVoxel = Vector3.new(4, 0, -6) },
		glowColor = Color3.fromRGB(112, 238, 255),
		glowBrightness = 1.25,
		glowRange = 12,
		sparkleRate = 28,
		sparkleColorA = Color3.fromRGB(88, 246, 255),
		sparkleColorB = Color3.fromRGB(255, 112, 224),
	})
end

return PrismaticLeviathan
