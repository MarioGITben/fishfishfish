--!strict

-- MagicaVoxel Fish Model: "EmeraldMoray"
-- Undulating tropical reef moray eel:
-- • Long sinuous S-curved emerald-green & jade body with mottled lime reef spots
-- • Continuous glowing chartreuse dorsal fin crest sweeping from nape to tail tip
-- • Fierce open-jawed moray head with sharp white needle fangs & bright neon yellow eyes!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local EmeraldMoray = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	emeraldMain = { color = Color3.fromRGB(36, 178, 92), material = Enum.Material.SmoothPlastic, studs = false },
	deepJade = { color = Color3.fromRGB(18, 108, 62), material = Enum.Material.SmoothPlastic, studs = false },
	limeMottle = { color = Color3.fromRGB(152, 236, 98), material = Enum.Material.SmoothPlastic, studs = false },
	bellyMint = { color = Color3.fromRGB(184, 242, 174), material = Enum.Material.SmoothPlastic, studs = false },
	glowChartreuse = { color = Color3.fromRGB(196, 255, 92), material = Enum.Material.Neon, studs = false },
	mouthDark = { color = Color3.fromRGB(22, 34, 28), material = Enum.Material.SmoothPlastic, studs = false },
	fangWhite = { color = Color3.fromRGB(246, 250, 252), material = Enum.Material.SmoothPlastic, studs = false },
	eyeYellow = { color = Color3.fromRGB(255, 234, 48), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Sinuous S-curved moray eel torso (z = -12 .. +12)
	for z = -12, 12 do
		local t = (z + 12) / 24
		-- Subtle natural serpent S-curve along X & Y!
		local cx = math.floor(math.sin((z + 6) * 0.28) * 1.45 + 0.5)
		local cy = math.floor(math.cos((z + 8) * 0.22) * 0.65 + 0.5)
		local rx = math.max(1.15, 2.55 * (1 - t * 0.42))
		local ry = math.max(1.35, 2.95 * (1 - t * 0.40))

		for dx = -math.ceil(rx), math.ceil(rx) do
			for dy = -math.ceil(ry), math.ceil(ry) do
				local nx = dx / rx
				local ny = dy / ry
				if nx * nx + ny * ny <= 1.0 then
					local x = cx + dx
					local y = cy + dy
					local role = "emeraldMain"
					if dy <= -ry + 0.9 then
						role = "bellyMint"
					elseif dy >= ry - 0.9 then
						role = "deepJade"
					elseif ((z + dx * 2 + dy) % 5 == 0) then
						role = "limeMottle"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Continuous sweeping reef-moray dorsal ridge fin along the entire spine!
		if z >= -9 then
			local ridgeH = math.max(2, math.floor(3.5 - t * 1.4))
			for r = 1, ridgeH do
				local fy = cy + math.ceil(ry) + r - 1
				local role = if r == ridgeH then "glowChartreuse" elseif r == 1 then "deepJade" else "limeMottle"
				g:set(cx, fy, z, role)
			end
		end
	end

	-- 2. Open toothed moray head & jaw (z = -18 .. -12)
	-- Upper snout
	g:fillBox(-2, 0, -16, 2, 2, -12, "emeraldMain", false)
	g:fillBox(-1, 1, -18, 1, 2, -16, "deepJade", false)
	-- Mouth interior & lower jaw angled slightly open
	g:fillBox(-1, -1, -16, 1, 0, -12, "mouthDark", false)
	g:fillBox(-2, -3, -15, 2, -2, -12, "emeraldMain", false)
	g:fillBox(-1, -3, -17, 1, -2, -15, "bellyMint", false)
	-- Sharp white moray fangs
	g:set(0, 0, -18, "fangWhite")
	g:setMirrored(1, 0, -17, "fangWhite")
	g:setMirrored(1, -2, -17, "fangWhite")
	g:setMirrored(2, -1, -15, "fangWhite")
	-- Fierce neon yellow moray eyes
	g:setMirrored(2, 2, -14, "eyeYellow")
	g:setMirrored(2, 2, -13, "deepJade")

	-- 3. Ribbon-like undulating eel tail (z = +12 .. +22 -> TailSegment)
	for z = 12, 22 do
		local u = (z - 12) / 10
		local cx = math.floor(math.sin((z + 6) * 0.28) * 1.45 + 0.5)
		local halfH = math.max(1, math.floor(2.6 * (1 - u * 0.55) + 0.5))
		for y = -halfH, halfH do
			local role = if math.abs(y) == halfH then "glowChartreuse" elseif y == 0 then "emeraldMain" else "limeMottle"
			g:set(cx, y, z, role)
		end
	end

	cachedGrid = g
	return g
end

function EmeraldMoray.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "EmeraldMoray",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 12,
		tailPivotY = 0,
		swimStyle = "Serpent",
	})
end

return EmeraldMoray
