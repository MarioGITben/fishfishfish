--!strict

-- MagicaVoxel Fish Model: "CoralPufferfish"
-- Spiky pink reef beach-ball pufferfish:
-- • Inflated plump spherical rose-pink upper body & creamy lemon-yellow belly
-- • Radial 3D golden-yellow reef spines poking symmetrically around the sphere
-- • Big adorable glossy wide-set eyes, rosy puffed cheeks, tiny O-shaped pursed lips & paddle fins!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local CoralPufferfish = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	coralPink = { color = Color3.fromRGB(255, 118, 178), material = Enum.Material.SmoothPlastic, studs = false },
	hotCoral = { color = Color3.fromRGB(232, 68, 134), material = Enum.Material.SmoothPlastic, studs = false },
	creamBelly = { color = Color3.fromRGB(255, 244, 212), material = Enum.Material.SmoothPlastic, studs = false },
	sunYellow = { color = Color3.fromRGB(255, 214, 52), material = Enum.Material.SmoothPlastic, studs = false },
	glowGold = { color = Color3.fromRGB(255, 240, 116), material = Enum.Material.Neon, studs = false },
	lipRose = { color = Color3.fromRGB(246, 86, 126), material = Enum.Material.SmoothPlastic, studs = false },
	eyeDark = { color = Color3.fromRGB(18, 20, 34), material = Enum.Material.SmoothPlastic, studs = false },
	eyeWhite = { color = Color3.fromRGB(250, 252, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Puffed-up spherical reef puffer body (radius ~5.6)
	for x = -6, 6 do
		for y = -6, 6 do
			for z = -7, 6 do
				local nx = x / 5.7
				local ny = y / 5.4
				local nz = (z + 0.5) / 6.3
				if nx * nx + ny * ny + nz * nz <= 1.0 then
					local role = "coralPink"
					if y <= -2 then
						role = "creamBelly"
					elseif y >= 4 then
						role = "hotCoral"
					elseif ((x * x + z * z) % 7 == 0) and y >= 0 then
						role = "hotCoral"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- 2. Radial 3D Golden Reef Spines poking symmetrically out of the inflated sphere!
	local spineCoords = {
		{ 0, 6, -3 }, { 0, 6, 0 }, { 0, 6, 3 },
		{ 3, 5, -3 }, { 4, 4, 0 }, { 3, 5, 3 },
		{ 6, 2, -2 }, { 6, 1, 1 }, { 5, 2, 4 },
		{ 6, -1, -2 }, { 6, -2, 1 }, { 4, -4, 0 },
		{ 3, -5, -2 }, { 3, -5, 2 }, { 0, -6, 0 },
	}
	for _, sp in ipairs(spineCoords) do
		local sx, sy, sz = sp[1], sp[2], sp[3]
		local tipX = sx + (if sx > 0 then 1 else 0)
		local tipY = sy + (if sy > 2 then 1 elseif sy < -2 then -1 else 0)
		if sx == 0 then
			g:set(0, sy, sz, "sunYellow")
			g:set(0, tipY, sz, "glowGold")
		else
			g:setMirrored(sx, sy, sz, "sunYellow")
			g:setMirrored(tipX, tipY, sz, "glowGold")
		end
	end

	-- 3. Cute O-shaped puckered puffer lips & rosy cheeks (z = -8 .. -6)
	g:fillBox(-1, -1, -7, 1, 1, -7, "lipRose", false)
	g:set(0, 0, -8, "lipRose")
	g:set(0, -1, -8, "creamBelly")
	g:setMirrored(3, -1, -6, "hotCoral")

	-- Big expressive glossy eyes on upper-front cheeks
	for _, s in ipairs({ -1, 1 }) do
		g:set(4 * s, 2, -5, "eyeWhite")
		g:set(4 * s, 3, -5, "eyeWhite")
		g:set(5 * s, 2, -5, "eyeDark")
		g:set(5 * s, 3, -5, "eyeDark")
		g:set(5 * s, 3, -6, "eyeWhite")
		g:set(4 * s, 1, -5, "sunYellow")
	end

	-- Tiny fluttering golden-yellow side paddle fins & cute top fin
	for i = 0, 3 do
		g:setMirrored(6 + i, 0, -1 + i, if i >= 2 then "glowGold" else "sunYellow")
		g:setMirrored(6 + i, -1, -1 + i, "sunYellow")
	end
	g:fillBox(0, 5, 3, 0, 7, 5, "sunYellow", false)
	g:set(0, 7, 5, "glowGold")

	-- Cute compact fluttering fan tail (z = +6 .. +12 -> TailSegment)
	g:fillBox(-1, -1, 6, 1, 1, 7, "coralPink", false)
	for i = 1, 5 do
		local z = 7 + i
		local h = math.min(4, 1 + i)
		for y = -h, h do
			local role = if math.abs(y) == h or i == 5 then "glowGold" else "sunYellow"
			g:set(0, y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function CoralPufferfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "CoralPufferfish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 6,
		tailPivotY = 0,
		swimStyle = "PuffBob",
	})
end

return CoralPufferfish
