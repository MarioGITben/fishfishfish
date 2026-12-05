--!strict

-- MagicaVoxel Fish Model: "CoralTang"
-- Vibrant blue reef surgeonfish / coral tang:
-- • Tall, laterally compressed tropical oval disc silhouette
-- • Bright royal-turquoise body with sweeping obsidian-navy upper saddle & eye mask
-- • Sunny lemon-yellow wedge tail, yellow pectoral tips & signature yellow tail scalpel spine!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local CoralTang = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	coralBlue = { color = Color3.fromRGB(36, 164, 236), material = Enum.Material.SmoothPlastic, studs = false },
	skyAqua = { color = Color3.fromRGB(78, 212, 248), material = Enum.Material.SmoothPlastic, studs = false },
	deepMask = { color = Color3.fromRGB(16, 26, 56), material = Enum.Material.SmoothPlastic, studs = false },
	sunnyYellow = { color = Color3.fromRGB(255, 222, 48), material = Enum.Material.SmoothPlastic, studs = false },
	glowYellow = { color = Color3.fromRGB(255, 244, 116), material = Enum.Material.Neon, studs = false },
	eyeWhite = { color = Color3.fromRGB(246, 250, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Tall laterally compressed disc tang body (z = -10 .. +8)
	for z = -10, 8 do
		local t = (z + 10) / 18
		local prof = math.sin(math.clamp(t * 0.94 + 0.06, 0.06, 1) * math.pi)
		local rx = math.max(1.0, 2.35 * (prof ^ 0.65))
		local ry = math.max(1.3, 5.45 * (prof ^ 0.62))
		local cy = 0.0

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = math.floor(cy - ry) - 1, math.ceil(cy + ry) + 1 do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "coralBlue"
					-- Iconic dark-navy palette tang sweeping saddle + eye mask!
					local inMask = (y >= 1 and z >= -8 and z <= 6) and not (z >= -2 and z <= 2 and y <= 2)
					if inMask and y >= 2 then
						role = "deepMask"
					elseif y <= -3 then
						role = "skyAqua"
					elseif z >= 5 and math.abs(y) <= 1 then
						role = "sunnyYellow" -- yellow wedge bleeding into tail root!
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Cute pointed coral-nibbling snout
	g:fillBox(-1, -1, -11, 1, 1, -10, "coralBlue", false)
	g:set(0, 0, -12, "skyAqua")
	g:set(0, -1, -11, "deepMask")

	-- Bright expressive eyes tucked into dark mask
	for _, s in ipairs({ -1, 1 }) do
		g:set(2 * s, 2, -7, "eyeWhite")
		g:set(2 * s, 2, -6, "deepMask")
		g:set(2 * s, 1, -7, "sunnyYellow")
	end

	-- Continuous sweeping dorsal & anal fins framing the disc silhouette
	for z = -6, 6 do
		local u = (z + 6) / 12
		local topH = math.floor(5 + math.sin(u * math.pi) * 2.2)
		for y = 4, topH do
			g:set(0, y, z, if y == topH then "skyAqua" else "deepMask")
		end
		local botH = math.floor(4.5 + math.sin(u * math.pi) * 1.8)
		for y = 4, botH do
			g:set(0, -y, z, if y == botH then "sunnyYellow" else "coralBlue")
		end
	end

	-- Yellow-tipped fluttering pectoral fins
	for i = 0, 3 do
		g:setMirrored(2 + i, -1, -3 + i, if i >= 2 then "sunnyYellow" else "coralBlue")
		g:setMirrored(2 + i, -2, -2 + i, if i >= 2 then "glowYellow" else "skyAqua")
	end

	-- Signature glowing yellow surgeonfish tail spine!
	g:setMirrored(2, 0, 7, "glowYellow")
	g:setMirrored(2, 0, 8, "sunnyYellow")

	-- Broad sunny lemon-yellow wedge tail with crisp dark top/bottom borders (z = +8 .. +15)
	g:fillBox(-1, -1, 8, 1, 1, 9, "sunnyYellow", false)
	for i = 1, 7 do
		local u = i / 7
		local z = 8 + i
		local outerY = math.floor(1 + u * 4.4 + 0.5)
		for y = -outerY, outerY do
			local role = "sunnyYellow"
			if math.abs(y) == outerY then
				role = "deepMask"
			elseif i >= 6 then
				role = "glowYellow"
			end
			g:set(0, y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function CoralTang.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "CoralTang",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return CoralTang
