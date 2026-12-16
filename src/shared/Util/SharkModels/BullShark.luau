--!strict

-- MagicaVoxel Ocean Predator: Heavy Bull Shark ("BullShark")
-- Territory: Trading Island outer sea approaches & southern tropical shoals.
-- • Stocky, heavy-shouldered muscular torpedo silhouette in slate-taupe & russet-bronze plating
-- • Scarred short snout, fierce amber-orange glowing eyes & 3 glowing amber gill slits per flank
-- • Broad triangular dorsal fin, stout pectoral wings, and powerful caudal tail (TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local BullShark = {}

local OCEAN_VOXEL_SIZE = 0.23 -- ~10.2 studs long, extra-broad muscular shoulders!

local BULL_PALETTE: VoxelFishEngine.PaletteMap = {
	slateTaupe = { color = Color3.fromRGB(108, 102, 96), material = Enum.Material.SmoothPlastic, studs = false },
	russetBronze = { color = Color3.fromRGB(122, 86, 62), material = Enum.Material.SmoothPlastic, studs = false },
	darkIron = { color = Color3.fromRGB(46, 42, 42), material = Enum.Material.SmoothPlastic, studs = false },
	warmBelly = { color = Color3.fromRGB(234, 228, 218), material = Enum.Material.SmoothPlastic, studs = false },
	amberGlow = { color = Color3.fromRGB(255, 148, 42), material = Enum.Material.Neon, studs = false },
	goldEye = { color = Color3.fromRGB(255, 224, 96), material = Enum.Material.Neon, studs = false },
	teethWhite = { color = Color3.fromRGB(250, 248, 244), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCrimson = { color = Color3.fromRGB(132, 24, 34), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(OCEAN_VOXEL_SIZE)

	-- 1. HEAVY MUSCULAR TORPEDO BODY (z = -11 .. +14)
	for z = -11, 14 do
		local rx: number
		local ry: number
		local cy: number
		if z <= -3 then
			local t = (z + 11) / 8
			rx = 3.2 + t * 2.2 -- extra wide bull-shark shoulders!
			ry = 2.9 + t * 1.9
			cy = 0.15
		else
			local t = (z + 3) / 17
			rx = math.max(1.3, 5.4 * (1 - t * 0.76))
			ry = math.max(1.4, 4.8 * (1 - t * 0.70))
			cy = 0.15 - t * 0.2
		end

		local maxX = math.ceil(rx)
		local maxY = math.ceil(ry) + 1
		local minY = math.floor(cy - ry) - 1
		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local isSeam = (z == -3 or z == 3 or z == 9) and y >= cy + 0.2
					local role: string
					if y <= cy - 0.6 then
						role = "warmBelly"
					elseif isSeam then
						role = "darkIron"
					elseif y >= cy + ry - 1.2 then
						role = "russetBronze"
					elseif y >= cy + 0.4 then
						role = "slateTaupe"
					else
						role = "russetBronze"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- 2. THREE GLOWING AMBER-ORANGE GILL SLITS PER SIDE
	for _, gz in ipairs({ -9, -7, -5 }) do
		local rx = 3.2 + ((gz + 11) / 8) * 2.2
		local gx = math.floor(rx + 0.4)
		g:setMirrored(gx, 1, gz, "amberGlow")
		g:setMirrored(gx, 0, gz, "amberGlow")
		g:setMirrored(gx, -1, gz + 1, "amberGlow")
		g:setMirrored(gx, 1, gz - 1, "darkIron")
		g:setMirrored(gx, 0, gz - 1, "darkIron")
	end

	-- 3. SHORT STOUT BULL SNOUT, GLOWING AMBER EYES & CRUSHING JAWS (z = -18 .. -11)
	for z = -18, -11 do
		local frac = (z + 18) / 7
		local rx = 1.8 + frac * 1.8
		local topY = math.floor(1.2 + frac * 2.3)
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = 0, topY do
				if math.abs(x) <= rx then
					local role = if y == topY then "russetBronze" elseif y == 0 and z <= -15 then "warmBelly" else "slateTaupe"
					if z == -15 and x == 2 and y == topY - 1 then
						role = "darkIron" -- battle-scar notch
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Armored brow & glowing amber-gold eyes
	g:fillBox(2, 2, -15, 3, 2, -12, "darkIron", true)
	g:setMirrored(3, 1, -14, "goldEye")
	g:setMirrored(3, 1, -13, "amberGlow")

	-- Crushing jaw & crimson maw
	g:fillBox(-2, -2, -16, 2, 0, -11, "mouthCrimson", false)
	for z = -16, -10 do
		local frac = (z + 16) / 6
		local maxX = math.floor(1.5 + frac * 1.7)
		local jawY = math.floor(-3 + frac * 0.5)
		for x = -maxX, maxX do
			g:set(x, jawY, z, if math.abs(x) == maxX then "slateTaupe" else "warmBelly")
		end
	end
	g:set(0, -1, -16, "teethWhite")
	g:setMirrored(1, -1, -16, "teethWhite")
	g:setMirrored(2, -1, -14, "teethWhite")
	g:setMirrored(2, -1, -12, "teethWhite")
	g:setMirrored(1, -2, -15, "teethWhite")
	g:setMirrored(2, -2, -13, "teethWhite")

	-- 4. BROAD TRIANGULAR BULL-SHARK DORSAL FIN (z = -5 .. +4)
	for z = -5, 4 do
		local topY = if z <= 0 then math.floor(5.0 + (z + 5) * 1.15) else math.max(3, math.floor(10.8 - z * 1.95))
		for y = 3, topY do
			local role = "russetBronze"
			if y == topY then
				role = if z >= 0 then "amberGlow" else "slateTaupe"
			elseif y <= 5 then
				role = "darkIron"
			end
			g:set(0, y, z, role)
			if y <= 6 and z <= 1 then
				g:setMirrored(1, y, z, "slateTaupe")
			end
		end
	end
	g:drawLine(0, 2, 8, 0, 5, 10, "russetBronze", false)
	g:set(0, 5, 10, "amberGlow")

	-- 5. STOUT PECTORAL WINGS (x = ±5 .. ±12)
	for ix = 5, 12 do
		local frac = (ix - 5) / 7
		local zLead = math.floor(-5 + frac * 6.0)
		local zTrail = math.floor(0 + frac * 3.8)
		local yPos = math.floor(-1 - frac * 1.8)
		for z = zLead, zTrail do
			local role = if ix >= 11 then "amberGlow" elseif z == zLead then "slateTaupe" else "russetBronze"
			g:setMirrored(ix, yPos, z, role)
			if ix <= 7 then
				g:setMirrored(ix, yPos - 1, z, "darkIron")
			end
		end
	end

	for step = 0, 3 do
		g:setMirrored(2 + step, -3 - step, 2 + step, "russetBronze")
	end
	g:drawLine(0, -2, 8, 0, -4, 10, "darkIron", false)

	-- 6. BROAD POWERFUL CAUDAL FIN (z = +14 .. +23 -> TailSegment!)
	g:fillBox(-1, -1, 14, 1, 1, 15, "darkIron", false)
	for z = 15, 23 do
		local frac = (z - 15) / 8
		local upMax = math.floor(1.8 + frac * 7.6)
		local downMax = math.floor(1.6 + frac * 5.8)
		local innerGap = if z >= 18 then math.floor((z - 17.5) * 1.2) else -1
		for y = math.max(0, innerGap), upMax do
			local role = if y == upMax or z >= 22 then "amberGlow" elseif y == upMax - 1 then "slateTaupe" else "russetBronze"
			g:set(0, y, z, role)
		end
		if z <= 22 then
			for y = -downMax, math.min(-1, -innerGap) do
				local role = if -y == downMax or z >= 21 then "amberGlow" else "russetBronze"
				g:set(0, y, z, role)
			end
		end
	end

	cachedGrid = g
	return g
end

function BullShark.buildOceanShark(scale: number?): Model
	local grid = buildVoxelGrid()
	return VoxelFishEngine.compile(grid, BULL_PALETTE, {
		name = "BullShark",
		scale = scale or 1.0,
		includeHighlight = false,
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(255, 148, 42),
		glowBrightness = 0.65,
		glowRange = 10,
	})
end

return BullShark
