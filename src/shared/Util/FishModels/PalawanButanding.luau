--!strict

-- El Nido Islands Mythic: "PalawanButanding" (Celestial Palawan Whale Shark)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local PalawanButanding = {}

local VOXEL_SIZE = 0.155

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	oceanSapphire = { color = Color3.fromRGB(22, 68, 128), material = Enum.Material.SmoothPlastic, studs = false },
	midnightBlue = { color = Color3.fromRGB(14, 38, 82), material = Enum.Material.SmoothPlastic, studs = false },
	reefTeal = { color = Color3.fromRGB(32, 146, 168), material = Enum.Material.SmoothPlastic, studs = false },
	cloudBelly = { color = Color3.fromRGB(232, 246, 255), material = Enum.Material.SmoothPlastic, studs = false },
	starSpot = { color = Color3.fromRGB(92, 248, 224), material = Enum.Material.Neon, studs = false },
	starGold = { color = Color3.fromRGB(255, 232, 126), material = Enum.Material.Neon, studs = false },
	mouthDark = { color = Color3.fromRGB(16, 24, 44), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(10, 12, 18), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Colossal broad flat-snouted Butanding (Whale Shark) body (z = -15..14)
	for z = -15, 14 do
		local f = (z + 15) / 29
		local rx = if z <= -9 then 4.4 + ((z + 15) / 6) * 1.6 else math.max(1.2, 6.0 * (1 - (f - 0.21) * 0.84))
		local ry = if z <= -9 then 2.2 + ((z + 15) / 6) * 2.2 else math.max(1.3, 4.4 * (1 - (f - 0.21) * 0.74))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "oceanSapphire"
					if y <= -ry + 1.3 then
						role = "cloudBelly"
					elseif y >= ry - 1.0 then
						role = "midnightBlue"
					end
					-- Iconic checkerboard constellation grid of glowing whale-shark spots & stripes along the back!
					if y >= 0 and math.abs(y) >= math.floor(ry) - 1 then
						if (z % 3 == 0) and (math.abs(x) % 2 == 0) then
							role = if (z + x) % 6 == 0 then "starGold" else "starSpot"
						elseif z % 6 == 1 and math.abs(x) <= math.floor(rx) - 1 then
							role = "reefTeal"
						end
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Wide gentle filter-feeder mouth across blunt snout (-Z = -16) & side-set eyes + 5 gill slits
	g:fillBox(-4, -1, -16, 4, 0, -15, "mouthDark", false)
	g:fillBox(-4, -2, -16, 4, -2, -15, "cloudBelly", false)
	g:setMirrored(5, 0, -13, "eyeBlack")
	g:setMirrored(5, 1, -13, "starSpot")
	for _, gz in ipairs({ -9, -7, -5 }) do
		g:drawLine(5, 1, gz, 5, -1, gz, "reefTeal", true)
	end

	-- Iconic tall sweeping first dorsal fin & smaller second dorsal fin
	g:drawFinBlade(-3, 5, function() return 4 end, function(u) return 10.5 - u * 5.2 end, 0, function(u, v)
		return if v > 0.84 then "starSpot" elseif u < 0.3 then "midnightBlue" else "oceanSapphire"
	end, false)
	g:drawFinBlade(8, 12, function() return 2 end, function(u) return 5.2 - u * 1.8 end, 0, function(_, v)
		return if v > 0.72 then "starSpot" else "midnightBlue"
	end, false)

	-- Massive graceful whale-shark pectoral wings (x out to ±14)
	for step = 0, 9 do
		local x = 5 + step
		local zStart = -8 + math.floor(step * 0.75)
		local zEnd = -1 + math.floor(step * 0.55)
		local y = -1 - math.floor(step * 0.18)
		for z = zStart, zEnd do
			local role = if z == zEnd or step == 9 then "starSpot" elseif (step + z) % 4 == 0 then "starGold" elseif z == zStart then "midnightBlue" else "oceanSapphire"
			g:setMirrored(x, y, z, role)
			if step < 7 then
				g:setMirrored(x, y - 1, z, "cloudBelly")
			end
		end
	end

	-- Pelvic fins
	g:drawLine(3, -3, 3, 6, -4, 7, "oceanSapphire", true)
	g:setMirrored(6, -4, 7, "starSpot")

	-- Towering asymmetric heterocercal whale-shark crescent tail (z = 15..24)
	for z = 15, 24 do
		local d = z - 14
		local topY = math.floor(d * 1.25)
		local botY = -math.floor(d * 0.85)
		for y = botY, topY do
			if y >= topY - 2 or y <= botY + 1 or z <= 17 then
				local role = if y == topY or y == botY then "starSpot" elseif z >= 22 then "starGold" else "midnightBlue"
				g:set(0, y, z, role)
			end
		end
	end

	cachedGrid = g
	return g
end

function PalawanButanding.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "PalawanButanding",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(92, 248, 224),
		glowBrightness = 1.4,
		glowRange = 16,
		sparkleRate = 28,
		sparkleColorA = Color3.fromRGB(92, 248, 224),
		sparkleColorB = Color3.fromRGB(255, 232, 126),
		swimStyle = "Graceful",
	})
end

return PalawanButanding
