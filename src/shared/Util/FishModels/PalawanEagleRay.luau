--!strict

-- El Nido Islands Epic: "PalawanEagleRay" (Palawan Spotted Eagle Ray)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local PalawanEagleRay = {}

local VOXEL_SIZE = 0.145

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	indigoWing = { color = Color3.fromRGB(34, 62, 134), material = Enum.Material.SmoothPlastic, studs = false },
	abyssNavy = { color = Color3.fromRGB(18, 32, 78), material = Enum.Material.SmoothPlastic, studs = false },
	ivoryBelly = { color = Color3.fromRGB(242, 248, 255), material = Enum.Material.SmoothPlastic, studs = false },
	aquaRing = { color = Color3.fromRGB(118, 244, 248), material = Enum.Material.SmoothPlastic, studs = false },
	starNeon = { color = Color3.fromRGB(142, 252, 255), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(10, 14, 20), material = Enum.Material.SmoothPlastic, studs = false },
	eyeCyan = { color = Color3.fromRGB(118, 248, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Swept pointed eagle-ray wingspan (x = -15..15, z = -7..8)
	for x = -15, 15 do
		local ax = math.abs(x)
		local zFront = -6 + ax * 0.72
		local zBack = 8 - ax * 0.22
		if zFront <= zBack then
			local thick = math.max(1, math.floor(2.4 * (1 - ax / 17) + 0.5))
			local glideY = math.floor(math.sin((ax / 15) * math.pi) * 1.4 + 0.5)
			for z = math.ceil(zFront), math.floor(zBack) do
				for y = -thick + glideY, thick + glideY do
					local role = "indigoWing"
					if y == -thick + glideY then
						role = "ivoryBelly"
					elseif ax >= 13 or z == math.ceil(zFront) then
						role = "abyssNavy"
					elseif y == thick + glideY and ((ax * 3 + z * 5) % 7 == 0) and ax >= 2 then
						role = if (ax + z) % 2 == 0 then "starNeon" else "aquaRing"
					elseif math.abs(x) <= 1 and y == thick + glideY then
						role = "abyssNavy"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Iconic duck-bill protruding eagle-ray snout (-Z = -12..-7) & raised eyes
	for z = -12, -7 do
		local w = if z <= -10 then 1 else 2
		for x = -w, w do
			g:set(x, 0, z, "indigoWing")
			g:set(x, -1, z, "ivoryBelly")
			if z >= -9 then
				g:set(x, 1, z, "abyssNavy")
			end
		end
	end
	g:set(0, 0, -12, "starNeon")
	g:setMirrored(2, 2, -7, "eyeBlack")
	g:setMirrored(2, 3, -7, "eyeCyan")

	-- Small dorsal fin behind body center
	g:fillBox(0, 2, 5, 0, 4, 8, "abyssNavy", false)
	g:set(0, 4, 7, "starNeon")

	-- Extra-long elegant eagle-ray whip tail with glowing star spine nodes (z = 9..22)
	for z = 9, 22 do
		local y = math.floor(math.sin((z - 9) * 0.30) * 0.9)
		g:set(0, y, z, if z >= 20 or z % 4 == 0 then "starNeon" else "abyssNavy")
	end

	cachedGrid = g
	return g
end

function PalawanEagleRay.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "PalawanEagleRay",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 8,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(118, 244, 248),
		glowBrightness = 1.0,
		glowRange = 11,
		sparkleRate = 14,
		sparkleColorA = Color3.fromRGB(118, 244, 248),
		sparkleColorB = Color3.fromRGB(168, 198, 255),
		swimStyle = "FlatGlide",
	})
end

return PalawanEagleRay
