--!strict

-- Mythic Straits of Messina Sovereign: "CharybdisLeviathan" (Charybdis Whirlpool Leviathan)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local CharybdisLeviathan = {}

local VOXEL_SIZE = 0.16

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	abyssScale = { color = Color3.fromRGB(18, 34, 82), material = Enum.Material.SmoothPlastic, studs = false },
	maelstromTeal = { color = Color3.fromRGB(26, 118, 168), material = Enum.Material.SmoothPlastic, studs = false },
	obsidianPlate = { color = Color3.fromRGB(22, 20, 32), material = Enum.Material.SmoothPlastic, studs = false },
	imperialGold = { color = Color3.fromRGB(248, 196, 56), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.12 },
	whirlpoolCyan = { color = Color3.fromRGB(72, 244, 255), material = Enum.Material.Neon, studs = false },
	bellyPearl = { color = Color3.fromRGB(198, 228, 242), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(10, 12, 20), material = Enum.Material.SmoothPlastic, studs = false },
	eyeGlow = { color = Color3.fromRGB(255, 224, 92), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Sinous undulating leviathan serpent body (z = -14..14)
	for z = -14, 14 do
		local waveY = math.sin(z * 0.25) * 0.85
		local f = (z + 14) / 28
		local rx = if z <= -8 then 2.2 + ((z + 14) / 6) * 2.0 else math.max(1.1, 4.2 * (1 - (f - 0.21) * 0.72))
		local ry = if z <= -8 then 2.2 + ((z + 14) / 6) * 1.9 else math.max(1.1, 4.1 * (1 - (f - 0.21) * 0.70))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = math.floor(waveY - ry) - 1, math.ceil(waveY + ry) + 1 do
				if (x / rx) ^ 2 + ((y - waveY) / ry) ^ 2 <= 1.0 then
					local role = "abyssScale"
					if y <= waveY - ry + 1.1 then
						role = "bellyPearl"
					elseif (z + 14) % 4 == 0 and y >= waveY then
						role = "obsidianPlate"
					elseif (z + 14) % 2 == 0 and math.abs(x) >= math.floor(rx) then
						role = "maelstromTeal"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Glowing whirlpool lateral energy nodes along flanks
		if z >= -6 and z <= 10 and z % 4 == 0 then
			g:setMirrored(math.max(1, math.floor(rx)), math.floor(waveY + 0.5), z, "whirlpoolCyan")
		end
	end

	-- Crowned dragon-serpent head, golden horns & glowing eyes
	g:fillBox(-2, -2, -16, 2, 1, -14, "obsidianPlate")
	g:drawLine(2, 2, -13, 4, 6, -8, "imperialGold", true)
	g:setMirrored(4, 6, -8, "whirlpoolCyan")
	g:setMirrored(3, 1, -12, "eyeBlack")
	g:setMirrored(3, 1, -13, "eyeGlow")

	-- Flowing dorsal maelstrom crest & wing-like pectoral fins
	for dz = -8, 12, 3 do
		local wy = math.floor(math.sin(dz * 0.25) * 0.85)
		g:drawLine(0, wy + 3, dz, 0, wy + 7, dz + 2, "maelstromTeal", false)
		g:set(0, wy + 7, dz + 2, if dz % 6 == 0 then "imperialGold" else "whirlpoolCyan")
	end
	g:drawLine(3, -1, -7, 8, -3, -2, "maelstromTeal", true)
	g:drawLine(3, -1, -6, 7, -2, -2, "abyssScale", true)
	g:setMirrored(8, -3, -2, "whirlpoolCyan")
	g:drawLine(3, -1, 2, 6, -2, 5, "obsidianPlate", true)

	-- Trident-like swirling vortex tail (z = 15..22)
	for z = 15, 22 do
		local sp = math.floor((z - 14) * 1.15)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or y == 0 or z <= 16 then
				local role = if z >= 20 then "whirlpoolCyan" elseif math.abs(y) == sp then "imperialGold" else "maelstromTeal"
				g:set(0, y, z, role)
			end
		end
	end

	cachedGrid = g
	return g
end

function CharybdisLeviathan.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "CharybdisLeviathan",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(72, 244, 255),
		glowBrightness = 1.35,
		glowRange = 14,
		sparkleRate = 28,
		sparkleColorA = Color3.fromRGB(72, 244, 255),
		sparkleColorB = Color3.fromRGB(248, 196, 56),
		swimStyle = "Serpent",
	})
end

return CharybdisLeviathan
