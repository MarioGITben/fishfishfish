--!strict

-- Trading Island Mythic: "MerchantKoiDragon" (Imperial Silk-Sea Dragon)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local MerchantKoiDragon = {}

local VOXEL_SIZE = 0.145

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	imperialCrimson = { color = Color3.fromRGB(212, 44, 58), material = Enum.Material.SmoothPlastic, studs = false },
	lacquerDark = { color = Color3.fromRGB(124, 20, 34), material = Enum.Material.SmoothPlastic, studs = false },
	silkCream = { color = Color3.fromRGB(252, 242, 224), material = Enum.Material.SmoothPlastic, studs = false },
	imperialGold = { color = Color3.fromRGB(252, 198, 52), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.14 },
	lanternNeon = { color = Color3.fromRGB(255, 224, 96), material = Enum.Material.Neon, studs = false },
	jadeOrb = { color = Color3.fromRGB(72, 248, 212), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 12, 18), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Serpentine imperial koi-dragon body with gentle sinusoidal arch (z = -14..15)
	for z = -14, 15 do
		local f = (z + 14) / 29
		local cy = math.floor(math.sin(f * math.pi * 2.0) * 1.4 + 0.5)
		local rx = if z <= -9 then 2.2 + ((z + 14) / 5) * 1.6 else math.max(1.2, 3.8 * (1 - (f - 0.18) * 0.72))
		local ry = if z <= -9 then 2.2 + ((z + 14) / 5) * 1.7 else math.max(1.2, 3.9 * (1 - (f - 0.18) * 0.72))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "imperialCrimson"
					if y <= -ry + 1.1 then
						role = "silkCream"
					elseif y >= ry - 1.0 then
						role = "lacquerDark"
					elseif (z % 4 == 0) and math.abs(x) >= math.floor(rx) - 1 then
						role = "imperialGold"
					elseif (z == -4 or z == 2 or z == 8) and y == 0 and math.abs(x) >= math.floor(rx) - 1 then
						role = "lanternNeon"
					end
					g:set(x, y + cy, z, role)
				end
			end
		end
	end

	-- Dragon horns, flowing golden whiskers & glowing jade pearl on brow!
	g:drawLine(2, 3, -11, 4, 8, -5, "imperialGold", true)
	g:setMirrored(4, 8, -5, "lanternNeon")
	g:set(0, 4, -12, "jadeOrb")
	g:drawLine(2, 0, -14, 6, -2, -16, "lanternNeon", true)
	g:drawLine(6, -2, -16, 7, 1, -13, "imperialGold", true)
	g:setMirrored(3, 2, -12, "eyeBlack")
	g:setMirrored(3, 3, -12, "jadeOrb")

	-- Flowing mane & dorsal flame-silk ridge
	for z = -10, 14 do
		local cy = math.floor(math.sin(((z + 14) / 29) * math.pi * 2.0) * 1.4 + 0.5)
		local h = if z <= -4 then 5 else 4
		for dy = 2, h do
			g:set(0, cy + dy, z, if dy == h then "lanternNeon" elseif z % 2 == 0 then "imperialGold" else "imperialCrimson")
		end
	end

	-- Broad flowing silk-koi pectoral & pelvic ribbon fins
	g:drawLine(3, 0, -7, 9, -2, -1, "imperialCrimson", true)
	g:drawLine(4, 0, -6, 9, -2, 0, "imperialGold", true)
	g:setMirrored(9, -2, -1, "lanternNeon")
	g:drawLine(2, -1, 4, 6, -3, 8, "imperialGold", true)
	g:setMirrored(6, -3, 8, "jadeOrb")

	-- Dramatic multi-ribbon koi-dragon tail plume (z = 16..24)
	for z = 16, 24 do
		local sp = math.floor((z - 15) * 1.05)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or y == 0 or z <= 18 then
				local role = if math.abs(y) == sp then "lanternNeon" elseif y == 0 then "jadeOrb" elseif z >= 21 then "imperialGold" else "imperialCrimson"
				g:set(0, y, z, role)
			end
		end
	end

	cachedGrid = g
	return g
end

function MerchantKoiDragon.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "MerchantKoiDragon",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 15,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(255, 224, 96),
		glowBrightness = 1.4,
		glowRange = 14,
		sparkleRate = 28,
		sparkleColorA = Color3.fromRGB(255, 224, 96),
		sparkleColorB = Color3.fromRGB(72, 248, 212),
		swimStyle = "Serpent",
	})
end

return MerchantKoiDragon
