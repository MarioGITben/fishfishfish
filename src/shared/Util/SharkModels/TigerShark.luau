--!strict

-- MagicaVoxel Ocean Predator: Tropical Tiger Shark ("TigerShark")
-- Territory: El Nido Islands outer deep channels & western tropical sea.
-- • Broad blunt-snout apex hull in olive-bronze with vertical dark-charcoal tiger stripes & sand-cream belly
-- • Glowing emerald-lime eyes & 3 diagonal emerald gill slits per flank
-- • Swept tropical pectoral wings, open serrated jaws, and a long whip-tip heterocercal tail (TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local TigerShark = {}

local OCEAN_VOXEL_SIZE = 0.24 -- ~11.2 studs long

local TIGER_PALETTE: VoxelFishEngine.PaletteMap = {
	oliveBronze = { color = Color3.fromRGB(98, 108, 72), material = Enum.Material.SmoothPlastic, studs = false },
	deepOlive = { color = Color3.fromRGB(54, 66, 46), material = Enum.Material.SmoothPlastic, studs = false },
	tigerStripe = { color = Color3.fromRGB(24, 30, 26), material = Enum.Material.SmoothPlastic, studs = false },
	sandBelly = { color = Color3.fromRGB(232, 224, 198), material = Enum.Material.SmoothPlastic, studs = false },
	emeraldGlow = { color = Color3.fromRGB(58, 242, 168), material = Enum.Material.Neon, studs = false },
	limeEye = { color = Color3.fromRGB(196, 255, 112), material = Enum.Material.Neon, studs = false },
	teethWhite = { color = Color3.fromRGB(248, 248, 242), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCrimson = { color = Color3.fromRGB(122, 26, 36), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(OCEAN_VOXEL_SIZE)

	-- 1. BROAD TIGER-STRIPED BODY CORE (z = -12 .. +14)
	for z = -12, 14 do
		local rx: number
		local ry: number
		local cy: number
		if z <= -4 then
			local t = (z + 12) / 8
			rx = 3.0 + t * 1.8
			ry = 2.6 + t * 1.6
			cy = 0.05
		else
			local t = (z + 4) / 18
			rx = math.max(1.1, 4.8 * (1 - t * 0.76))
			ry = math.max(1.2, 4.2 * (1 - t * 0.70))
			cy = 0.05 - t * 0.16
		end

		-- Signature vertical dark tiger stripes along upper flanks (every 3 voxels)
		local isStripeZ = (z >= -8 and z <= 12) and ((z + 10) % 3 == 0)

		local maxX = math.ceil(rx)
		local maxY = math.ceil(ry) + 1
		local minY = math.floor(cy - ry) - 1
		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role: string
					if y <= cy - 0.55 then
						role = "sandBelly"
					elseif isStripeZ and y >= cy - 0.2 then
						role = "tigerStripe"
					elseif y >= cy + ry - 1.1 then
						role = "deepOlive"
					elseif y >= cy + 0.35 then
						role = "oliveBronze"
					else
						role = "deepOlive"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- 2. THREE GLOWING EMERALD GILL SLITS PER SIDE (z = -10 .. -6)
	for _, gz in ipairs({ -10, -8, -6 }) do
		local rx = 3.0 + ((gz + 12) / 8) * 1.8
		local gx = math.floor(rx + 0.45)
		g:setMirrored(gx, 1, gz, "emeraldGlow")
		g:setMirrored(gx, 0, gz, "emeraldGlow")
		g:setMirrored(gx, -1, gz + 1, "emeraldGlow")
		g:setMirrored(gx, 1, gz - 1, "tigerStripe")
		g:setMirrored(gx, 0, gz - 1, "tigerStripe")
	end

	-- 3. BROAD BLUNT TIGER SNOUT, GLOWING LIME EYES & SERRATED OPEN JAWS (z = -19 .. -12)
	for z = -19, -12 do
		local frac = (z + 19) / 7
		-- Real Tiger Sharks have a wider, blunter squared-off snout than Great Whites!
		local rx = 1.6 + frac * 1.8
		local topY = math.floor(1.1 + frac * 2.0)
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = 0, topY do
				if math.abs(x) <= rx then
					local role = "oliveBronze"
					if y == topY then
						role = if z == -17 or z == -14 then "tigerStripe" else "deepOlive"
					elseif y == 0 and z <= -16 then
						role = "sandBelly"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Fierce brow ridge & glowing emerald-lime eyes
	g:fillBox(2, 2, -16, 3, 2, -13, "tigerStripe", true)
	g:setMirrored(3, 1, -15, "limeEye")
	g:setMirrored(3, 1, -14, "emeraldGlow")

	-- Open Crimson Maw & Lower Jaw
	g:fillBox(-2, -2, -17, 2, 0, -12, "mouthCrimson", false)
	for z = -17, -11 do
		local frac = (z + 17) / 6
		local rx = 1.3 + frac * 1.7
		local jawY = math.floor(-3 + frac * 0.5)
		local maxX = math.floor(rx + 0.3)
		for x = -maxX, maxX do
			g:set(x, jawY, z, if math.abs(x) == maxX then "oliveBronze" else "sandBelly")
		end
	end
	g:set(0, -1, -17, "teethWhite")
	g:setMirrored(1, -1, -17, "teethWhite")
	g:setMirrored(2, -1, -15, "teethWhite")
	g:setMirrored(2, -1, -13, "teethWhite")
	g:setMirrored(1, -2, -16, "teethWhite")
	g:setMirrored(2, -2, -14, "teethWhite")

	-- 4. SWEPT STRIPED DORSAL FIN & SECONDARY FIN
	for z = -4, 4 do
		local topY = if z <= 1 then math.floor(4.4 + (z + 4) * 1.15) else math.max(3, math.floor(10.2 - (z - 1) * 2.2))
		for y = 3, topY do
			local role = "deepOlive"
			if y == topY then
				role = if z >= 0 then "emeraldGlow" else "oliveBronze"
			elseif (y + z) % 3 == 0 then
				role = "tigerStripe"
			end
			g:set(0, y, z, role)
			if y <= 5 and z <= 1 then
				g:setMirrored(1, y, z, "deepOlive")
			end
		end
	end
	g:drawLine(0, 2, 8, 0, 5, 10, "deepOlive", false)
	g:set(0, 5, 10, "emeraldGlow")

	-- 5. BROAD SWEPT PECTORAL WINGS (x = ±4 .. ±12)
	for ix = 4, 12 do
		local frac = (ix - 4) / 8
		local zLead = math.floor(-6 + frac * 7.2)
		local zTrail = math.floor(-1 + frac * 4.5)
		local yPos = math.floor(-1 - frac * 2.0)
		for z = zLead, zTrail do
			local role = "deepOlive"
			if ix >= 11 then
				role = "emeraldGlow"
			elseif z == zLead then
				role = "oliveBronze"
			elseif (ix + z) % 3 == 0 then
				role = "tigerStripe"
			end
			g:setMirrored(ix, yPos, z, role)
		end
	end

	-- Pelvic & Anal fins
	for step = 0, 3 do
		g:setMirrored(2 + step, -3 - step, 2 + step, if step >= 2 then "emeraldGlow" else "deepOlive")
	end
	g:drawLine(0, -2, 8, 0, -4, 10, "deepOlive", false)

	-- 6. LONG WHIP-TIP TIGER SHARK HETEROCERCAL TAIL (z = +14 .. +26 -> TailSegment!)
	g:fillBox(-1, -1, 14, 1, 1, 15, "tigerStripe", false)
	for z = 15, 26 do
		local frac = (z - 15) / 11
		local upMax = math.floor(1.5 + frac * 9.5)
		local innerGap = if z >= 18 then math.floor((z - 17.5) * 1.15) else -1
		for y = math.max(0, innerGap), upMax do
			local role = "deepOlive"
			if y == upMax or z >= 25 then
				role = "emeraldGlow"
			elseif (y + z) % 3 == 0 then
				role = "tigerStripe"
			elseif y == upMax - 1 then
				role = "oliveBronze"
			end
			g:set(0, y, z, role)
		end
		if z <= 21 then
			local lFrac = (z - 15) / 6
			local lDown = math.floor(1.4 + lFrac * 4.4)
			for y = -lDown, math.min(-1, -innerGap) do
				g:set(0, y, z, if -y == lDown then "oliveBronze" else "deepOlive")
			end
		end
	end

	cachedGrid = g
	return g
end

function TigerShark.buildOceanShark(scale: number?): Model
	local grid = buildVoxelGrid()
	return VoxelFishEngine.compile(grid, TIGER_PALETTE, {
		name = "TigerShark",
		scale = scale or 1.0,
		includeHighlight = false,
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(58, 242, 168),
		glowBrightness = 0.65,
		glowRange = 10,
	})
end

return TigerShark
