--!strict

-- Trading Island Epic: "SaffronManta" (Saffron Trade Manta)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SaffronManta = {}

local VOXEL_SIZE = 0.145

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	saffronOrange = { color = Color3.fromRGB(228, 128, 36), material = Enum.Material.SmoothPlastic, studs = false },
	burntCinnamon = { color = Color3.fromRGB(164, 62, 24), material = Enum.Material.SmoothPlastic, studs = false },
	creamUnderside = { color = Color3.fromRGB(252, 238, 210), material = Enum.Material.SmoothPlastic, studs = false },
	turquoiseTrim = { color = Color3.fromRGB(48, 212, 196), material = Enum.Material.SmoothPlastic, studs = false },
	tealNeon = { color = Color3.fromRGB(82, 248, 234), material = Enum.Material.Neon, studs = false },
	goldAccent = { color = Color3.fromRGB(252, 204, 64), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(12, 16, 22), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Broad diamond gliding manta wings (x = -14..14, z = -8..8)
	for x = -14, 14 do
		local ax = math.abs(x)
		local zFront = -8 + ax * 0.62
		local zBack = 8 - ax * 0.48
		if zFront <= zBack then
			local thick = math.max(1, math.floor(2.6 * (1 - ax / 16) + 0.5))
			local wingArch = math.floor(math.sin((ax / 14) * math.pi) * 1.6 + 0.5)
			for z = math.ceil(zFront), math.floor(zBack) do
				for y = -thick + wingArch, thick + wingArch do
					local role = "saffronOrange"
					if y == -thick + wingArch then
						role = "creamUnderside"
					elseif ax >= 12 or z <= math.ceil(zFront) + 1 then
						role = "turquoiseTrim"
					elseif (ax == 5 or ax == 9) and math.abs(z) <= 2 then
						role = "tealNeon"
					elseif math.abs(x) <= 2 and y >= thick + wingArch - 1 then
						role = "burntCinnamon"
					elseif (ax + z) % 5 == 0 and y >= wingArch then
						role = "goldAccent"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Iconic twin cephalic horns framing mouth at front (-Z)
	g:drawLine(3, 0, -8, 4, -1, -12, "burntCinnamon", true)
	g:drawLine(3, 0, -9, 4, 0, -12, "turquoiseTrim", true)
	g:setMirrored(4, 0, -12, "tealNeon")
	g:setMirrored(4, 1, -7, "eyeBlack")

	-- Small dorsal fin ridge near tail base
	g:fillBox(0, 2, 5, 0, 4, 8, "burntCinnamon", false)
	g:set(0, 4, 7, "goldAccent")

	-- Long whip tail (z = 9..20)
	for z = 9, 20 do
		local y = math.floor(math.sin((z - 9) * 0.35) * 0.8)
		g:set(0, y, z, if z >= 18 then "tealNeon" elseif z % 3 == 0 then "goldAccent" else "burntCinnamon")
	end

	cachedGrid = g
	return g
end

function SaffronManta.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "SaffronManta",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 8,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(82, 248, 234),
		glowBrightness = 1.0,
		glowRange = 10,
		sparkleRate = 12,
		sparkleColorA = Color3.fromRGB(252, 204, 64),
		sparkleColorB = Color3.fromRGB(82, 248, 234),
		swimStyle = "FlatGlide",
	})
end

return SaffronManta
