--!strict

-- Trading Island Rare: "GildedNautilus" (Gilded Merchant Nautilus)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local GildedNautilus = {}

local VOXEL_SIZE = 0.135

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	pearlShell = { color = Color3.fromRGB(244, 232, 206), material = Enum.Material.SmoothPlastic, studs = false },
	amberBand = { color = Color3.fromRGB(196, 114, 42), material = Enum.Material.SmoothPlastic, studs = false },
	gildedBrass = { color = Color3.fromRGB(246, 194, 54), material = Enum.Material.SmoothPlastic, studs = false, reflectance = 0.12 },
	hoodCoral = { color = Color3.fromRGB(166, 62, 54), material = Enum.Material.SmoothPlastic, studs = false },
	tentacleCream = { color = Color3.fromRGB(238, 188, 146), material = Enum.Material.SmoothPlastic, studs = false },
	gemGlow = { color = Color3.fromRGB(76, 236, 214), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 16, 22), material = Enum.Material.SmoothPlastic, studs = false },
	eyeWhite = { color = Color3.fromRGB(248, 250, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Iconic spiral chambered nautilus shell (centered around z = 1, y = 1)
	for z = -6, 8 do
		for y = -6, 8 do
			local dz = z - 1
			local dy = y - 1
			local r = math.sqrt(dz * dz + dy * dy)
			if r <= 6.8 then
				local rx = math.max(1.2, 4.0 * math.sqrt(math.max(0.05, 1 - (r / 7.2) ^ 2)))
				local ang = math.atan2(dy, dz)
				local stripe = math.floor((ang + math.pi) / 0.58) % 2 == 0
				for x = -math.ceil(rx), math.ceil(rx) do
					if math.abs(x) <= rx then
						local role = "pearlShell"
						if r < 2.2 then
							role = "gildedBrass"
						elseif r >= 6.0 then
							role = "gildedBrass"
						elseif stripe then
							role = "amberBand"
						end
						g:set(x, y, z, role)
					end
				end
			end
		end
	end

	-- Center inlaid turquoise jewel on both shell flanks
	g:setMirrored(4, 1, 1, "gemGlow")
	g:setMirrored(4, 1, 0, "gildedBrass")
	g:setMirrored(4, 2, 1, "gildedBrass")

	-- Hooded head emerging at front (-Z)
	g:fillBox(-3, 0, -9, 3, 4, -6, "hoodCoral", false)
	g:fillBox(-2, -3, -9, 2, 0, -6, "tentacleCream", false)
	g:setMirrored(3, 1, -7, "eyeBlack")
	g:setMirrored(3, 2, -7, "eyeWhite")

	-- Trailing fan of tentacles at front-bottom (-Z)
	for _, tx in ipairs({ -2, -1, 0, 1, 2 }) do
		g:drawLine(tx, -2, -9, tx * 1.4, -4 - math.abs(tx) * 0.4, -13, "tentacleCream", false)
		g:set(math.floor(tx * 1.4), math.floor(-4 - math.abs(tx) * 0.4), -13, "gildedBrass")
	end

	-- Articulated trailing rudder-fin crest at back (+Z = 9..13) for TailPivot/TailSegment swim bob!
	for z = 9, 13 do
		local h = math.max(1, 4 - (z - 9))
		for y = -h, h do
			g:set(0, y, z, if math.abs(y) == h then "gildedBrass" elseif z >= 12 then "gemGlow" else "amberBand")
		end
	end

	cachedGrid = g
	return g
end

function GildedNautilus.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "GildedNautilus",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 8,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(76, 236, 214),
		glowBrightness = 0.7,
		glowRange = 8,
		swimStyle = "PuffBob",
	})
end

return GildedNautilus
