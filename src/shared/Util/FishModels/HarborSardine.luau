--!strict

-- MagicaVoxel Fish Model: "HarborSardine"
-- Sleek silver-blue schooling sardine:
-- • Streamlined torpedo profile with steel-blue dorsal back & shimmering pearl-silver flanks
-- • Crisp ice-blue lateral shimmer stripe + dark navy gill slash & bright expressive eyes
-- • Swept compact dorsal fin, delicate pectoral & anal fins, and sharp forked V-tail (TailSegment)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local HarborSardine = {}

local VOXEL_SIZE = 0.11

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	steelBlue = { color = Color3.fromRGB(54, 108, 174), material = Enum.Material.SmoothPlastic, studs = false },
	skySilver = { color = Color3.fromRGB(162, 206, 236), material = Enum.Material.SmoothPlastic, studs = false },
	brightSilver = { color = Color3.fromRGB(224, 240, 252), material = Enum.Material.SmoothPlastic, studs = false },
	pearlBelly = { color = Color3.fromRGB(244, 248, 255), material = Enum.Material.SmoothPlastic, studs = false },
	deepNavy = { color = Color3.fromRGB(22, 42, 78), material = Enum.Material.SmoothPlastic, studs = false },
	finBlue = { color = Color3.fromRGB(116, 174, 224), material = Enum.Material.SmoothPlastic, studs = false },
	eyeDark = { color = Color3.fromRGB(16, 22, 36), material = Enum.Material.SmoothPlastic, studs = false },
	shimmerCyan = { color = Color3.fromRGB(148, 236, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Sleek streamlined sardine torpedo body (z = -12 .. +10)
	for z = -12, 10 do
		local t = (z + 12) / 22
		local prof = math.sin(math.clamp(t * 0.94 + 0.06, 0.06, 1) * math.pi)
		local rx = math.max(1.0, 2.75 * (prof ^ 0.65) * (1 - t * 0.28))
		local ry = math.max(1.1, 3.25 * (prof ^ 0.68) * (1 - t * 0.30))
		local cy = 0.05

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = math.floor(cy - ry) - 1, math.ceil(cy + ry) + 1 do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "skySilver"
					if y >= cy + ry - 1.1 then
						role = "steelBlue"
					elseif y >= cy + 0.6 and z >= -8 and z <= 7 and (z % 2 == 0) then
						role = "shimmerCyan"
					elseif y <= cy - ry + 1.0 then
						role = "pearlBelly"
					elseif y <= cy - 0.2 then
						role = "brightSilver"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Subtle schooling spots along upper flank
		if z >= -4 and z <= 5 and (z % 3 == 0) then
			local fx = math.max(2, math.floor(rx + 0.2))
			g:setMirrored(fx, 1, z, "deepNavy")
		end
	end

	-- Tapered snout & mouth
	g:fillBox(-1, 0, -14, 1, 1, -12, "steelBlue", false)
	g:fillBox(-1, -1, -13, 1, -1, -12, "brightSilver", false)
	g:set(0, 0, -14, "deepNavy")

	-- Curved gill plate slash
	g:setMirrored(3, 1, -6, "deepNavy")
	g:setMirrored(3, 0, -6, "deepNavy")
	g:setMirrored(3, -1, -7, "deepNavy")

	-- Expressive sardine eyes (z = -10 .. -9)
	for _, s in ipairs({ -1, 1 }) do
		g:set(2 * s, 1, -10, "eyeDark")
		g:set(2 * s, 0, -10, "brightSilver")
		g:set(2 * s, 1, -9, "eyeDark")
		g:set(2 * s, 1, -11, "pearlBelly")
	end

	-- Compact swept dorsal fin (z = -2 .. +4)
	for step = 0, 5 do
		local z = -2 + step
		local h = if step <= 2 then (3 + step) else math.max(2, 6 - step)
		for y = 3, h do
			local role = if y == h then "deepNavy" else "finBlue"
			g:set(0, y, z, role)
		end
	end

	-- Pectoral & ventral fins
	for i = 0, 3 do
		g:setMirrored(2 + i, -1 - math.floor(i * 0.4), -4 + i, if i == 3 then "brightSilver" else "finBlue")
		g:setMirrored(2 + i, -1 - math.floor(i * 0.4), -3 + i, "finBlue")
	end
	g:drawLine(0, -2, 3, 0, -4, 6, "finBlue", false)
	g:set(0, -4, 6, "brightSilver")

	-- Sharp forked V-tail (z = +10 .. +17 -> TailSegment)
	g:fillBox(-1, -1, 10, 1, 1, 11, "skySilver", false)
	for i = 1, 7 do
		local u = i / 7
		local z = 10 + i
		local outerY = math.floor(1 + u * 4.8 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.15) * 2.8) + 0.5)
		for y = innerY, outerY do
			local role = if y == outerY then "deepNavy" elseif i >= 6 then "brightSilver" else "finBlue"
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function HarborSardine.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "HarborSardine",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 10,
		tailPivotY = 0,
		swimStyle = "Dart",
	})
end

return HarborSardine
