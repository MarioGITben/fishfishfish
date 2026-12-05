--!strict

-- Night Tide MagicaVoxel Fish Model: "MoonlightJelly"
-- Ethereal bioluminescent violet jellyfish:
-- • Sculpted domed orchid-violet umbrella bell facing -Z with glowing neon-pink scalloped skirt rim!
-- • Radiant starlight constellation spots twinkling across the dome + cute moonlit eyes
-- • 4 undulating neon-magenta & moonlight-white trailing ribbon tentacles (articulated in TailSegment for dreamy pulsing!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local MoonlightJelly = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	orchidViolet = { color = Color3.fromRGB(168, 86, 244), material = Enum.Material.SmoothPlastic, studs = false },
	deepPlum = { color = Color3.fromRGB(92, 42, 168), material = Enum.Material.SmoothPlastic, studs = false },
	softLilac = { color = Color3.fromRGB(218, 168, 255), material = Enum.Material.SmoothPlastic, studs = false },
	glowPink = { color = Color3.fromRGB(255, 118, 224), material = Enum.Material.Neon, studs = false },
	glowMoon = { color = Color3.fromRGB(236, 226, 255), material = Enum.Material.Neon, studs = false },
	glowCyan = { color = Color3.fromRGB(118, 238, 255), material = Enum.Material.Neon, studs = false },
	eyeDark = { color = Color3.fromRGB(22, 14, 42), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Sculpted Domed Jellyfish Umbrella Bell (oriented swimming forward along -Z, z = -10 .. +2)
	for z = -10, 2 do
		local t = (z + 10) / 12 -- 0 at dome apex (-10) -> 1 at open bell rim (+2)
		-- Smooth bell dome curve flaring gently at the rim!
		local rad = math.max(1.2, 5.4 * (math.sin(t * math.pi * 0.62) ^ 0.72) + (if z >= 1 then 0.6 else 0))
		local maxR = math.ceil(rad)

		for x = -maxR, maxR do
			for y = -maxR, maxR do
				local d = math.sqrt(x * x + y * y)
				-- Hollowed umbrella interior near the rim (z >= -2) for authentic translucent-bell depth!
				local innerCut = if z >= -2 then (rad - 1.5) else -1
				if d <= rad and d >= innerCut then
					local role = "orchidViolet"
					if z >= 1 then
						-- Scalloped glowing neon-pink & moonwhite bell skirt rim!
						role = if ((x + y) % 2 == 0) then "glowPink" else "glowMoon"
					elseif z <= -8 then
						role = "softLilac"
					elseif d >= rad - 1.0 and ((x * x + y * y + z) % 7 == 0) then
						role = "glowMoon" -- starlight spots across dome
					elseif z <= -4 and d >= rad - 1.1 and (math.abs(x) == math.abs(y)) then
						role = "glowCyan"
					elseif d <= rad - 1.2 then
						role = "deepPlum"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Glowing central jellyfish oral core tucked inside the bell
	g:fillBox(-1, -1, -3, 1, 1, 2, "glowPink", false)
	g:set(0, 0, -4, "glowMoon")

	-- Cute glowing moonlit eyes on front-upper sides of the bell
	g:setMirrored(3, 1, -7, "eyeDark")
	g:setMirrored(3, 2, -7, "glowMoon")

	-- 2. Four Undulating Bioluminescent Trailing Tentacles (z = +2 .. +16 -> TailSegment!)
	local tentacleOffsets = {
		{ ox = 2,  oy = 2,  colA = "glowPink",  colB = "softLilac" },
		{ ox = -2, oy = 2,  colA = "glowCyan",  colB = "orchidViolet" },
		{ ox = 2,  oy = -2, colA = "glowCyan",  colB = "orchidViolet" },
		{ ox = -2, oy = -2, colA = "glowPink",  colB = "softLilac" },
	}
	for tIdx, tent in ipairs(tentacleOffsets) do
		for z = 2, 16 do
			local u = (z - 2) / 14
			local waveX = math.floor(math.sin(u * math.pi * 2.2 + tIdx * 1.4) * 1.4 + 0.5)
			local waveY = math.floor(math.cos(u * math.pi * 2.0 + tIdx * 1.1) * 1.2 + 0.5)
			local tx = tent.ox + waveX
			local ty = tent.oy + waveY
			local role = if z >= 14 then "glowMoon" elseif z % 2 == 0 then tent.colA else tent.colB
			g:set(tx, ty, z, role)
			if z <= 7 then
				g:set(tx, ty + (if tent.oy > 0 then -1 else 1), z, "orchidViolet")
			end
		end
	end

	-- Central ruffled moon-ribbon oral arm trailing straight down the middle
	for z = 2, 14 do
		local w = math.floor(math.sin(z * 0.7) * 1.0 + 0.5)
		g:set(w, 0, z, if z % 3 == 0 then "glowMoon" else "glowPink")
	end

	cachedGrid = g
	return g
end

function MoonlightJelly.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "MoonlightJelly",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 2,
		tailPivotY = 0,
		swimStyle = "PuffBob",
		glowColor = Color3.fromRGB(204, 118, 255),
		glowBrightness = 1.05,
		glowRange = 11,
		sparkleRate = 16,
		sparkleColorA = Color3.fromRGB(255, 118, 224),
		sparkleColorB = Color3.fromRGB(118, 238, 255),
	})
end

return MoonlightJelly
