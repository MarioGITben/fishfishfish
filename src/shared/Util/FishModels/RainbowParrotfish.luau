--!strict

-- MagicaVoxel Fish Model: "RainbowParrotfish"
-- Dazzling tropical prism-banded reef parrotfish:
-- • Smooth rainbow scale transition across body: Turquoise -> Emerald Mint -> Sunny Gold -> Coral Orange -> Hot Magenta!
-- • Signature glowing turquoise fused parrot beak + bright electric-blue cheek patterns
-- • Sweeping rainbow-crested dorsal fin, coral-gold pectorals & radiant crescent tail!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local RainbowParrotfish = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	reefTurquoise = { color = Color3.fromRGB(46, 218, 212), material = Enum.Material.SmoothPlastic, studs = false },
	mintGreen = { color = Color3.fromRGB(72, 232, 152), material = Enum.Material.SmoothPlastic, studs = false },
	sunGold = { color = Color3.fromRGB(255, 214, 58), material = Enum.Material.SmoothPlastic, studs = false },
	coralOrange = { color = Color3.fromRGB(255, 134, 62), material = Enum.Material.SmoothPlastic, studs = false },
	hotMagenta = { color = Color3.fromRGB(248, 86, 178), material = Enum.Material.SmoothPlastic, studs = false },
	royalViolet = { color = Color3.fromRGB(156, 82, 244), material = Enum.Material.SmoothPlastic, studs = false },
	glowAqua = { color = Color3.fromRGB(92, 248, 244), material = Enum.Material.Neon, studs = false },
	glowPink = { color = Color3.fromRGB(255, 128, 224), material = Enum.Material.Neon, studs = false },
	eyeDark = { color = Color3.fromRGB(18, 20, 38), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Plump rainbow-banded parrotfish torso (z = -11 .. +9)
	for z = -11, 9 do
		local t = (z + 11) / 20
		local prof = math.sin(math.clamp(t * 0.92 + 0.08, 0.08, 1) * math.pi)
		local rx = math.max(1.2, 4.0 * (prof ^ 0.68) * (1 - t * 0.28))
		local ry = math.max(1.3, 4.6 * (prof ^ 0.64) * (1 - t * 0.28))

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				local nx = x / rx
				local ny = y / ry
				if nx * nx + ny * ny <= 1.0 then
					-- Diagonal tropical rainbow wave bands!
					local band = z + math.floor(y * 0.65)
					local role = "reefTurquoise"
					if band < -6 then
						role = "reefTurquoise"
					elseif band < -2 then
						role = "mintGreen"
					elseif band < 2 then
						role = "sunGold"
					elseif band < 6 then
						role = "coralOrange"
					elseif band < 9 then
						role = "hotMagenta"
					else
						role = "royalViolet"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Signature glowing turquoise Parrot Beak & rainbow cheek flares
	g:fillBox(-1, 0, -13, 1, 1, -11, "reefTurquoise", false)
	g:set(0, 0, -14, "glowAqua")
	g:fillBox(-1, -1, -13, 1, -1, -11, "glowAqua", false)
	g:drawLine(3, 1, -9, 4, 0, -5, "glowPink", true)
	g:drawLine(3, -1, -8, 4, -2, -5, "sunGold", true)

	-- Bright reef eyes ringed in gold
	for _, s in ipairs({ -1, 1 }) do
		g:set(3 * s, 2, -8, "sunGold")
		g:set(3 * s, 1, -8, "eyeDark")
		g:set(3 * s, 1, -7, "eyeDark")
		g:set(3 * s, 2, -7, "glowAqua")
	end

	-- Sweeping rainbow ribbon dorsal & anal fins
	for z = -6, 7 do
		local u = (z + 6) / 13
		local topH = math.floor(4.5 + math.sin(u * math.pi) * 2.8)
		for y = 4, topH do
			local role = if y == topH then (if z % 2 == 0 then "glowAqua" else "glowPink")
				elseif z < -1 then "mintGreen"
				elseif z < 3 then "sunGold"
				else "hotMagenta"
			g:set(0, y, z, role)
		end
		if z >= 0 then
			g:set(0, -4, z, "coralOrange")
			g:set(0, -5, z, "glowPink")
		end
	end

	-- Vibrant swept pectoral fins
	for i = 0, 4 do
		g:setMirrored(3 + i, -1 - math.floor(i * 0.4), -4 + i, if i >= 3 then "glowPink" else "sunGold")
		g:setMirrored(3 + i, -2 - math.floor(i * 0.4), -3 + i, "reefTurquoise")
	end

	-- Radiant multi-hue crescent tail (z = +9 .. +17 -> TailSegment)
	g:fillBox(-1, -1, 9, 1, 1, 10, "royalViolet", false)
	for i = 1, 8 do
		local u = i / 8
		local z = 9 + i
		local outerY = math.floor(1.5 + u * 5.4 + 0.5)
		local innerY = if i >= 5 then math.floor((i - 4.5) * 1.25) else 0
		for y = innerY, outerY do
			local role = if y == outerY then "glowAqua"
				elseif i == 8 then "glowPink"
				elseif y >= outerY - 1 then "sunGold"
				elseif i <= 4 then "royalViolet"
				else "hotMagenta"
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function RainbowParrotfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "RainbowParrotfish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 9,
		tailPivotY = 0,
		swimStyle = "Wiggle",
		glowColor = Color3.fromRGB(92, 248, 244),
		glowBrightness = 0.75,
		glowRange = 8,
		sparkleRate = 12,
		sparkleColorA = Color3.fromRGB(92, 248, 244),
		sparkleColorB = Color3.fromRGB(255, 128, 224),
	})
end

return RainbowParrotfish
