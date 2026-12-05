--!strict

-- MagicaVoxel Fish Model: "SapphireLionfish"
-- Show-stopping striped reef lionfish:
-- • Royal sapphire-blue & pearl-white zebra vertical bands wrapping a sculpted torso
-- • 7 dramatic fanned feather-like dorsal venom spines tipped with glowing rose-pink neon
-- • Wide regal fanned wing-plume pectoral rays sweeping outward in both directions
-- • Intricate spotted translucent-look fan tail (articulated TailSegment!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SapphireLionfish = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	sapphireBlue = { color = Color3.fromRGB(36, 108, 232), material = Enum.Material.SmoothPlastic, studs = false },
	deepCobalt = { color = Color3.fromRGB(20, 44, 118), material = Enum.Material.SmoothPlastic, studs = false },
	pearlStripe = { color = Color3.fromRGB(242, 248, 255), material = Enum.Material.SmoothPlastic, studs = false },
	skyAqua = { color = Color3.fromRGB(92, 206, 255), material = Enum.Material.SmoothPlastic, studs = false },
	rosePlume = { color = Color3.fromRGB(255, 92, 168), material = Enum.Material.SmoothPlastic, studs = false },
	glowRose = { color = Color3.fromRGB(255, 134, 212), material = Enum.Material.Neon, studs = false },
	glowCyan = { color = Color3.fromRGB(98, 238, 255), material = Enum.Material.Neon, studs = false },
	eyeDark = { color = Color3.fromRGB(14, 18, 34), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Zebra-striped sculpted lionfish torso (z = -10 .. +8)
	for z = -10, 8 do
		local t = (z + 10) / 18
		local prof = math.sin(math.clamp(t * 0.92 + 0.08, 0.08, 1) * math.pi)
		local rx = math.max(1.1, 3.35 * (prof ^ 0.65) * (1 - t * 0.34))
		local ry = math.max(1.2, 3.85 * (prof ^ 0.65) * (1 - t * 0.32))
		local isWhiteBand = ((z + 12) % 3 == 0)

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				local nx = x / rx
				local ny = y / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = if isWhiteBand then "pearlStripe" elseif y >= 2 then "deepCobalt" else "sapphireBlue"
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Proud head brow horns + mouth + dark eyes
	g:fillBox(-2, -1, -12, 2, 1, -10, "sapphireBlue", false)
	g:fillBox(-1, -1, -13, 1, 0, -12, "pearlStripe", false)
	g:drawLine(2, 3, -9, 3, 6, -10, "rosePlume", true)
	g:setMirrored(3, 6, -10, "glowRose")
	for _, s in ipairs({ -1, 1 }) do
		g:set(3 * s, 1, -9, "eyeDark")
		g:set(3 * s, 2, -9, "glowCyan")
	end

	-- 2. Iconic 7 Dramatic Fanned Venomous Dorsal Plume Spines!
	local dorsalQuills = {
		{ z0 = -7, z1 = -9, topY = 9 },
		{ z0 = -5, z1 = -6, topY = 11 },
		{ z0 = -3, z1 = -3, topY = 12 },
		{ z0 = -1, z1 = 0,  topY = 11 },
		{ z0 = 1,  z1 = 3,  topY = 10 },
		{ z0 = 3,  z1 = 5,  topY = 8 },
		{ z0 = 5,  z1 = 7,  topY = 7 },
	}
	for idx, q in ipairs(dorsalQuills) do
		local steps = q.topY - 3
		for s = 0, steps do
			local f = s / math.max(1, steps)
			local y = 3 + s
			local z = math.floor(q.z0 + (q.z1 - q.z0) * f + 0.5)
			local role = if s == steps then "glowRose"
				elseif s == steps - 1 then "rosePlume"
				elseif s % 2 == 0 then "pearlStripe"
				else (if idx % 2 == 0 then "sapphireBlue" else "deepCobalt")
			g:set(0, y, z, role)
		end
	end

	-- 3. Wide Dramatic Wing-Plume Pectoral Rays (Left & Right fan plumes x = ±3 .. ±11!)
	local pecRays = {
		{ dz = -5, dy = 2,  len = 7 },
		{ dz = -2, dy = 1,  len = 8 },
		{ dz = 1,  dy = 0,  len = 8 },
		{ dz = 4,  dy = -1, len = 7 },
		{ dz = 7,  dy = -2, len = 6 },
	}
	for rIdx, ray in ipairs(pecRays) do
		for step = 0, ray.len do
			local f = step / ray.len
			local px = 3 + step
			local py = math.floor(ray.dy * f - 0.5 + 0.5)
			local pz = math.floor(-4 + ray.dz * f + 0.5)
			local role = if step == ray.len then "glowRose"
				elseif step == ray.len - 1 then "rosePlume"
				elseif step % 2 == 0 then "pearlStripe"
				else (if rIdx % 2 == 0 then "skyAqua" else "sapphireBlue")
			g:setMirrored(px, py, pz, role)
		end
	end

	-- Lower fanned ventral & anal spines
	g:drawLine(0, -3, 0, 0, -7, 2, "sapphireBlue", false)
	g:set(0, -7, 2, "glowRose")
	g:drawLine(0, -3, 3, 0, -7, 5, "pearlStripe", false)
	g:set(0, -7, 5, "glowRose")
	g:drawLine(0, -2, 6, 0, -5, 8, "sapphireBlue", false)
	g:set(0, -5, 8, "glowCyan")

	-- 4. Spotted Plume Fan Tail (z = +8 .. +16 -> TailSegment)
	g:fillBox(-1, -1, 8, 1, 1, 9, "deepCobalt", false)
	for i = 1, 7 do
		local u = i / 7
		local z = 8 + i
		local outerY = math.floor(1 + u * 5.2 + 0.5)
		for y = -outerY, outerY do
			local role = "skyAqua"
			if i == 7 or math.abs(y) == outerY then
				role = "glowRose"
			elseif ((y + i) % 3 == 0) then
				role = "pearlStripe"
			elseif ((y * 2 + i) % 4 == 0) then
				role = "deepCobalt"
			end
			g:set(0, y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function SapphireLionfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "SapphireLionfish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Graceful",
		glowColor = Color3.fromRGB(98, 214, 255),
		glowBrightness = 0.75,
		glowRange = 8,
		sparkleRate = 10,
		sparkleColorA = Color3.fromRGB(98, 238, 255),
		sparkleColorB = Color3.fromRGB(255, 134, 212),
	})
end

return SapphireLionfish
