--!strict

-- Stud-Voxel Mediterranean Hammerhead Shark Model ("MessinaHammerhead")
-- Exclusive predator & catchable Epic species of the Straits of Messina:
-- • Wide iconic T-shaped Hammerhead cephalofoil with glowing amber-gold eyes on the outer wingtips
-- • Volcanic Bronze-Slate armored hull + Mediterranean Cream underbelly + Dark Charcoal seams
-- • 3 diagonal glowing Volcanic Amber-Crimson gill slits carved into each flank
-- • Tall scythe-shaped Dorsal Fin, wide swept Pectoral Wings, open toothed jaws & whip caudal tail (TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local MessinaHammerhead = {}

local OCEAN_VOXEL_SIZE = 0.24 -- ~11 studs long x ~5.5 studs tall x ~6.5 studs cephalofoil/pectoral span!
local FISH_VOXEL_SIZE = 0.13  -- Catchable Epic trophy scale!

local HAMMERHEAD_PALETTE: VoxelFishEngine.PaletteMap = {
	bronzeSlate = { color = Color3.fromRGB(64, 76, 94), material = Enum.Material.SmoothPlastic, studs = false },
	deepBasalt = { color = Color3.fromRGB(32, 40, 54), material = Enum.Material.SmoothPlastic, studs = false },
	darkSeam = { color = Color3.fromRGB(16, 20, 28), material = Enum.Material.SmoothPlastic, studs = false },
	creamBelly = { color = Color3.fromRGB(228, 221, 208), material = Enum.Material.SmoothPlastic, studs = false },
	emberGlow = { color = Color3.fromRGB(255, 122, 47), material = Enum.Material.Neon, studs = false },
	goldEye = { color = Color3.fromRGB(255, 212, 68), material = Enum.Material.Neon, studs = false },
	teethWhite = { color = Color3.fromRGB(246, 248, 252), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCrimson = { color = Color3.fromRGB(128, 24, 36), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGridBySize: { [number]: VoxelFishEngine.VoxelGrid } = {}

local function buildVoxelGrid(voxelSize: number): VoxelFishEngine.VoxelGrid
	if cachedGridBySize[voxelSize] then
		return cachedGridBySize[voxelSize]
	end

	local g = VoxelFishEngine.createGrid(voxelSize)

	------------------------------------------------------------------------
	-- 1. SLEEK TORPEDO BODY CORE (z = -11 .. +14)
	------------------------------------------------------------------------
	for z = -11, 14 do
		local rx: number
		local ry: number
		local cy: number
		if z <= -4 then
			local t = (z + 11) / 7
			rx = 2.4 + t * 1.6
			ry = 2.4 + t * 1.4
			cy = 0.0
		else
			local t = (z + 4) / 18
			rx = math.max(1.0, 4.0 * (1 - t * 0.76))
			ry = math.max(1.1, 3.8 * (1 - t * 0.70))
			cy = -t * 0.15
		end

		local maxX = math.ceil(rx)
		local maxY = math.ceil(ry) + 1
		local minY = math.floor(cy - ry) - 1

		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local isSeam = (z == -4 or z == 2 or z == 8) and y >= cy + 0.2
					local role: string
					if y <= cy - 0.55 then
						role = "creamBelly"
					elseif y >= cy + ry - 1.1 then
						role = if isSeam then "darkSeam" else "deepBasalt"
					elseif isSeam and math.abs(x) >= rx - 1.0 then
						role = "darkSeam"
					elseif y >= cy + 0.4 then
						role = "bronzeSlate"
					else
						role = "deepBasalt"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Dorsal volcanic ridge accents
		if z >= -7 and z <= 10 and (z % 4 == 2) then
			local topY = math.floor(cy + ry + 0.2)
			g:set(0, topY, z, "bronzeSlate")
			g:setMirrored(1, topY, z, "deepBasalt")
		end
	end

	------------------------------------------------------------------------
	-- 2. THREE GLOWING VOLCANIC AMBER GILL SLITS PER SIDE (z = -9 .. -5)
	------------------------------------------------------------------------
	for _, gz in ipairs({ -9, -7, -5 }) do
		local rx = 2.4 + ((gz + 11) / 7) * 1.6
		local gx = math.floor(rx + 0.4)
		g:setMirrored(gx, 1, gz, "emberGlow")
		g:setMirrored(gx, 0, gz, "emberGlow")
		g:setMirrored(gx, -1, gz + 1, "emberGlow")
		g:setMirrored(gx, 1, gz - 1, "darkSeam")
		g:setMirrored(gx, 0, gz - 1, "darkSeam")
	end

	------------------------------------------------------------------------
	-- 3. WIDE T-SHAPED HAMMERHEAD CEPHALOFOIL + WINGTIP AMBER EYES (z = -19 .. -12)
	------------------------------------------------------------------------
	for z = -19, -12 do
		local t = (z + 19) / 7
		-- Broad hammerhead blade across X = -9..+9 at the front, tapering smoothly into the neck
		local halfSpan = if z <= -14 then math.floor(8.5 - math.abs(z + 16.5) * 0.7) else math.floor(4.5 - (z + 14) * 0.6)
		halfSpan = math.max(3, halfSpan)

		for x = -halfSpan, halfSpan do
			-- Thin sculpted hydrofoil cross-section (y = -1..+1)
			local yMin = if math.abs(x) <= 3 then -1 else 0
			local yMax = if math.abs(x) <= 3 then 1 else 1
			for y = yMin, yMax do
				local role = if y == yMin and math.abs(x) <= 4 then "creamBelly" elseif y == yMax then "deepBasalt" else "bronzeSlate"
				if z == -19 and math.abs(x) >= 4 then
					role = "darkSeam"
				end
				g:set(x, y, z, role)
			end
		end

		-- Glowing amber-gold eyes & dark sockets mounted on the outer hammer tips!
		if z == -17 or z == -16 then
			g:setMirrored(halfSpan, 1, z, "darkSeam")
			g:setMirrored(halfSpan, 0, z, "goldEye")
		end
	end

	-- Open lower jaw & crimson maw tucked underneath the hammerhead (z = -15 .. -11)
	for z = -15, -11 do
		local jawW = if z <= -13 then 2 else 3
		for x = -jawW, jawW do
			g:set(x, -2, z, "creamBelly")
			if z <= -13 and math.abs(x) >= jawW - 1 then
				g:set(x, -1, z, "teethWhite")
			else
				g:set(x, -1, z, "mouthCrimson")
			end
		end
	end

	------------------------------------------------------------------------
	-- 4. TALL SCYTHE DORSAL FIN (z = -2 .. +6, y = +3 .. +11)
	------------------------------------------------------------------------
	for y = 3, 11 do
		local h = (y - 3) / 8
		local zStart = math.floor(-2 + h * 5.2)
		local zEnd = math.floor(6 - h * 2.2)
		for z = zStart, zEnd do
			local role = if z == zStart then "darkSeam" elseif z == zEnd and y >= 7 then "emberGlow" else "deepBasalt"
			g:set(0, y, z, role)
			if y <= 5 then
				g:setMirrored(1, y, z, "bronzeSlate")
			end
		end
	end

	-- Secondary Dorsal Fin (z = 9 .. 12)
	g:set(0, 3, 9, "deepBasalt")
	g:set(0, 4, 10, "deepBasalt")
	g:set(0, 4, 11, "emberGlow")
	g:set(0, 3, 11, "bronzeSlate")

	------------------------------------------------------------------------
	-- 5. SWEPT ARMORED PECTORAL WINGS (z = -5 .. +4)
	------------------------------------------------------------------------
	for x = 4, 12 do
		local w = (x - 4) / 8
		local zStart = math.floor(-5 + w * 4.5)
		local zEnd = math.floor(2 + w * 2.5)
		local yLevel = math.floor(-1 - w * 1.4)
		for z = zStart, zEnd do
			local role = if x >= 11 or z == zStart then "darkSeam" elseif z == zEnd then "emberGlow" else "bronzeSlate"
			g:setMirrored(x, yLevel, z, role)
			if x <= 7 then
				g:setMirrored(x, yLevel + 1, z, "deepBasalt")
			end
		end
	end

	-- Pelvic & Anal Fins
	for x = 2, 4 do
		g:setMirrored(x, -3, 6 + (x - 2), "deepBasalt")
	end
	g:set(0, -3, 10, "deepBasalt")
	g:set(0, -4, 11, "emberGlow")

	------------------------------------------------------------------------
	-- 6. WHIP-LIKE HAMMERHEAD CAUDAL TAIL (z = 15 .. 26 -> TailSegment!)
	------------------------------------------------------------------------
	for z = 15, 26 do
		local frac = (z - 15) / 11
		-- Signature Hammerhead: very long sweeping upper lobe + compact lower lobe
		local upMax = math.floor(1.5 + frac * 9.8)
		local innerGap = if z >= 18 then math.floor((z - 17.5) * 1.15) else -1

		for y = math.max(0, innerGap), upMax do
			local role = "deepBasalt"
			if y == upMax or z >= 25 then
				role = "emberGlow"
			elseif y == upMax - 1 then
				role = "bronzeSlate"
			elseif z <= 17 and y <= 2 then
				role = "darkSeam"
			end
			g:set(0, y, z, role)
		end

		if z <= 21 then
			local lFrac = (z - 15) / 6
			local lDown = math.floor(1.4 + lFrac * 4.2)
			for y = -lDown, math.min(-1, -innerGap) do
				local role = if -y == lDown then "bronzeSlate" else "deepBasalt"
				g:set(0, y, z, role)
			end
		end
	end

	cachedGridBySize[voxelSize] = g
	return g
end

function MessinaHammerhead.buildOceanShark(scale: number?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid(OCEAN_VOXEL_SIZE)
	return VoxelFishEngine.compile(grid, HAMMERHEAD_PALETTE, {
		name = "MessinaHammerhead",
		scale = scale or 1.0,
		includeHighlight = includeHighlight == true,
		outlineColor = Color3.fromRGB(14, 14, 20),
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(255, 132, 52),
		glowBrightness = 0.65,
		glowRange = 10,
	})
end

function MessinaHammerhead.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid(FISH_VOXEL_SIZE)
	local palette = VoxelFishEngine.applyMutationPalette(HAMMERHEAD_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "MessinaHammerhead",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		outlineColor = Color3.fromRGB(14, 14, 20),
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(255, 132, 52),
		glowBrightness = 0.9,
		glowRange = 8,
		sparkleRate = 10,
		sparkleColorA = Color3.fromRGB(255, 132, 52),
		sparkleColorB = Color3.fromRGB(255, 220, 120),
	})
end

return MessinaHammerhead
