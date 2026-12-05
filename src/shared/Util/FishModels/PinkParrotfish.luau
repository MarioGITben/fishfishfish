--!strict

-- MagicaVoxel Fish Model: "PinkParrotfish"
-- Colorful tropical reef parrotfish:
-- • Plump rounded reef cruiser with rose-pink & coral-magenta flanks
-- • Signature fused turquoise-teal parrot beak & glowing aqua cheek warpaint stripes
-- • Long continuous dorsal & anal fins edged in bright turquoise + crescent fan tail!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local PinkParrotfish = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	rosePink = { color = Color3.fromRGB(252, 102, 162), material = Enum.Material.SmoothPlastic, studs = false },
	deepMagenta = { color = Color3.fromRGB(204, 52, 118), material = Enum.Material.SmoothPlastic, studs = false },
	softBlush = { color = Color3.fromRGB(255, 178, 206), material = Enum.Material.SmoothPlastic, studs = false },
	reefTeal = { color = Color3.fromRGB(48, 214, 198), material = Enum.Material.SmoothPlastic, studs = false },
	glowAqua = { color = Color3.fromRGB(92, 246, 232), material = Enum.Material.Neon, studs = false },
	sunnyAccent = { color = Color3.fromRGB(255, 216, 76), material = Enum.Material.SmoothPlastic, studs = false },
	eyeDark = { color = Color3.fromRGB(20, 22, 38), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Plump rounded parrotfish body (z = -11 .. +9)
	for z = -11, 9 do
		local t = (z + 11) / 20
		local prof = math.sin(math.clamp(t * 0.92 + 0.08, 0.08, 1) * math.pi)
		local rx = math.max(1.2, 3.85 * (prof ^ 0.68) * (1 - t * 0.28))
		local ry = math.max(1.3, 4.45 * (prof ^ 0.64) * (1 - t * 0.28))
		local cy = 0.0

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = math.floor(cy - ry) - 1, math.ceil(cy + ry) + 1 do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "rosePink"
					if y >= cy + ry - 1.1 then
						role = "deepMagenta"
					elseif y <= cy - ry + 1.2 then
						role = "softBlush"
					elseif (z % 4 == 0) and math.abs(x) >= rx - 1.0 and y >= -1 and y <= 2 then
						role = "reefTeal" -- decorative tropical scale flecks
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Signature rounded turquoise Parrot Beak (z = -13 .. -10)
	g:fillBox(-1, 0, -13, 1, 1, -11, "reefTeal", false)
	g:set(0, 0, -14, "glowAqua")
	g:fillBox(-1, -1, -13, 1, -1, -11, "glowAqua", false)

	-- Turquoise cheek stripes & golden-ringed tropical eyes
	g:drawLine(3, 1, -9, 4, 0, -5, "reefTeal", true)
	g:drawLine(3, -1, -8, 4, -2, -5, "glowAqua", true)
	for _, s in ipairs({ -1, 1 }) do
		g:set(3 * s, 2, -8, "sunnyAccent")
		g:set(3 * s, 1, -8, "eyeDark")
		g:set(3 * s, 1, -7, "eyeDark")
		g:set(3 * s, 2, -7, "softBlush")
	end

	-- Long ribbon dorsal fin (pink core + glowing aqua crest!)
	for z = -6, 7 do
		local topY = math.floor(4.5 + math.sin(((z + 6) / 13) * math.pi) * 2.2)
		for y = 4, topY do
			local role = if y == topY then "glowAqua" elseif y == topY - 1 then "reefTeal" else "deepMagenta"
			g:set(0, y, z, role)
		end
	end

	-- Swept turquoise-trimmed pectoral & anal fins
	for i = 0, 4 do
		g:setMirrored(3 + i, -1 - math.floor(i * 0.4), -4 + i, if i >= 3 then "glowAqua" else "reefTeal")
		g:setMirrored(3 + i, -2 - math.floor(i * 0.4), -3 + i, "rosePink")
	end
	for z = 0, 7 do
		g:set(0, -4, z, "deepMagenta")
		g:set(0, -5, z, "reefTeal")
	end

	-- Broad crescent-tipped fan tail (z = +9 .. +17 -> TailSegment)
	g:fillBox(-1, -1, 9, 1, 1, 10, "deepMagenta", false)
	for i = 1, 8 do
		local u = i / 8
		local z = 9 + i
		local outerY = math.floor(1.5 + u * 4.8 + 0.5)
		local innerY = if i >= 6 then math.floor((i - 5) * 1.1) else 0
		for y = innerY, outerY do
			local role = "rosePink"
			if y == outerY or i == 8 then
				role = "glowAqua"
			elseif y == outerY - 1 then
				role = "reefTeal"
			elseif i >= 6 then
				role = "sunnyAccent"
			end
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function PinkParrotfish.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "PinkParrotfish",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 9,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return PinkParrotfish
