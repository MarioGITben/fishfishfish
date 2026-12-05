--!strict

-- MagicaVoxel Fish Model: "TealBarracuda"
-- Razor-sleek turquoise reef torpedo predator:
-- • Elongated hydrodynamic torpedo body with gleaming turquoise-teal back & silver-white belly
-- • Dark teal predator chevron stripes along upper flanks
-- • Pointed pike jaws with projecting fierce underbite, white razor fangs & sharp gold eyes
-- • Dual swept rear dorsal fins & deeply forked high-speed scissor tail!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local TealBarracuda = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	brightTeal = { color = Color3.fromRGB(32, 198, 186), material = Enum.Material.SmoothPlastic, studs = false },
	deepTeal = { color = Color3.fromRGB(16, 98, 108), material = Enum.Material.SmoothPlastic, studs = false },
	silverBelly = { color = Color3.fromRGB(232, 248, 252), material = Enum.Material.SmoothPlastic, studs = false },
	steelFlank = { color = Color3.fromRGB(154, 218, 224), material = Enum.Material.SmoothPlastic, studs = false },
	glowCyan = { color = Color3.fromRGB(92, 252, 242), material = Enum.Material.Neon, studs = false },
	fangWhite = { color = Color3.fromRGB(248, 252, 255), material = Enum.Material.SmoothPlastic, studs = false },
	mouthDark = { color = Color3.fromRGB(18, 28, 36), material = Enum.Material.SmoothPlastic, studs = false },
	eyeGold = { color = Color3.fromRGB(255, 224, 62), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Long torpedo barracuda torso (z = -12 .. +14)
	for z = -12, 14 do
		local t = (z + 12) / 26
		local prof = math.sin(math.clamp(t * 0.90 + 0.08, 0.08, 1) * math.pi)
		local rx = math.max(1.0, 2.65 * (prof ^ 0.55) * (1 - t * 0.30))
		local ry = math.max(1.15, 2.95 * (prof ^ 0.55) * (1 - t * 0.32))

		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				local nx = x / rx
				local ny = y / ry
				if nx * nx + ny * ny <= 1.0 then
					local role = "brightTeal"
					-- Predator chevron stripes down upper flank
					local isChevron = ((z + math.abs(y)) % 4 == 0) and y >= 0
					if y <= -ry + 1.0 then
						role = "silverBelly"
					elseif y <= -0.2 then
						role = "steelFlank"
					elseif isChevron or y >= ry - 0.8 then
						role = "deepTeal"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- 2. Long Razor Pike Snout + Projecting Underbite & Sharp Fangs (z = -20 .. -11)
	for z = -19, -12 do
		local f = (z + 19) / 7
		local rx = math.max(1, math.floor(1 + f * 1.4))
		for x = -rx, rx do
			g:set(x, 1, z, if math.abs(x) == rx then "brightTeal" else "deepTeal")
			g:set(x, 0, z, "mouthDark")
			g:set(x, -1, z, "silverBelly")
		end
	end
	-- Classic projecting lower barracuda jaw tip
	g:fillBox(-1, -1, -20, 1, -1, -19, "steelFlank", false)
	g:set(0, -1, -21, "glowCyan")
	-- Razor white fangs
	g:setMirrored(1, 0, -19, "fangWhite")
	g:setMirrored(1, 0, -17, "fangWhite")
	g:setMirrored(2, 0, -15, "fangWhite")
	-- Sharp fierce yellow-gold eyes
	g:setMirrored(2, 1, -13, "eyeGold")
	g:setMirrored(2, 2, -13, "deepTeal")

	-- 3. Dual Swept Dorsal Fins (classic barracuda rear-set silhouette!)
	for step = 0, 3 do
		g:drawLine(0, 3, -2 + step, 0, 5 + (if step < 2 then 1 else 0), 0 + step, "deepTeal", false)
	end
	g:set(0, 6, 0, "glowCyan")
	for step = 0, 4 do
		local h = if step <= 1 then (3 + step * 2) else math.max(2, 6 - step)
		for y = 2, h do
			g:set(0, y, 6 + step, if y == h then "glowCyan" else "brightTeal")
		end
	end

	-- Sharp swept pectoral, pelvic & rear anal fins
	for i = 0, 4 do
		g:setMirrored(2 + i, -1 - math.floor(i * 0.35), -7 + i, if i == 4 then "glowCyan" else "deepTeal")
	end
	g:drawLine(0, -2, 6, 0, -5, 10, "deepTeal", false)
	g:set(0, -5, 10, "glowCyan")

	-- 4. Deeply Forked High-Speed Scissor Tail (z = +14 .. +22 -> TailSegment)
	g:fillBox(-1, -1, 14, 1, 1, 15, "deepTeal", false)
	for i = 1, 8 do
		local u = i / 8
		local z = 14 + i
		local outerY = math.floor(1 + u * 5.8 + 0.5)
		local innerY = math.floor(math.max(0, (u - 0.12) * 3.8) + 0.5)
		for y = innerY, outerY do
			local role = if y == outerY then "deepTeal" elseif i >= 7 then "glowCyan" else "brightTeal"
			g:set(0, y, z, role)
			g:set(0, -y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function TealBarracuda.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "TealBarracuda",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 14,
		tailPivotY = 0,
		swimStyle = "Dart",
		glowColor = Color3.fromRGB(92, 252, 242),
		glowBrightness = 0.65,
		glowRange = 8,
	})
end

return TealBarracuda
