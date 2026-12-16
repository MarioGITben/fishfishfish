--!strict

-- El Nido Islands Rare: "CadlaoGrouper" (Cadlao Jade Grouper)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local CadlaoGrouper = {}

local VOXEL_SIZE = 0.145

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	jadeDeep = { color = Color3.fromRGB(28, 124, 96), material = Enum.Material.SmoothPlastic, studs = false },
	obsidianMoss = { color = Color3.fromRGB(18, 62, 54), material = Enum.Material.SmoothPlastic, studs = false },
	seafoamSpot = { color = Color3.fromRGB(116, 242, 196), material = Enum.Material.SmoothPlastic, studs = false },
	paleBelly = { color = Color3.fromRGB(214, 242, 230), material = Enum.Material.SmoothPlastic, studs = false },
	jadeNeon = { color = Color3.fromRGB(92, 255, 206), material = Enum.Material.Neon, studs = false },
	eyeBlack = { color = Color3.fromRGB(10, 14, 18), material = Enum.Material.SmoothPlastic, studs = false },
	eyeGold = { color = Color3.fromRGB(252, 214, 72), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Massive heavy-jawed reef grouper hull (z = -10..10)
	for z = -10, 10 do
		local f = (z + 10) / 20
		local rx = if z <= -3 then 2.4 + ((z + 10) / 7) * 2.5 else math.max(1.3, 4.9 * (1 - (f - 0.35) * 0.72))
		local ry = if z <= -3 then 2.6 + ((z + 10) / 7) * 2.7 else math.max(1.4, 5.3 * (1 - (f - 0.35) * 0.68))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "jadeDeep"
					if y >= ry - 1.3 then
						role = "obsidianMoss"
					elseif y <= -ry + 1.4 then
						role = "paleBelly"
					elseif ((z * 3 + y * 2) % 5 == 0) and math.abs(x) >= math.floor(rx) - 1 then
						role = "seafoamSpot"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Jutting heavy lower jaw, brow ridge & fierce golden eyes
	g:fillBox(-3, -2, -12, 3, -1, -10, "obsidianMoss", false)
	g:fillBox(-2, 0, -11, 2, 1, -10, "jadeDeep", false)
	g:setMirrored(4, 2, -7, "eyeBlack")
	g:setMirrored(4, 3, -7, "eyeGold")
	g:drawLine(4, 1, -5, 4, -2, -4, "seafoamSpot", true)

	-- Heavy armored spiny dorsal & rounded rear lobe
	g:drawFinBlade(-5, 8, function() return 4 end, function(u) return 7.8 - math.abs(u - 0.5) * 1.6 end, 0, function(u, v)
		return if v > 0.84 and u < 0.7 then "jadeNeon" elseif v > 0.55 then "seafoamSpot" else "obsidianMoss"
	end, false)
	g:drawFinBlade(2, 8, function() return -4 end, function() return -6.8 end, 0, function(_, v)
		return if v > 0.75 then "seafoamSpot" else "obsidianMoss"
	end, false)

	-- Broad paddle pectoral fins
	g:drawLine(4, -1, -4, 8, -2, 1, "obsidianMoss", true)
	g:drawLine(4, -2, -3, 8, -3, 1, "jadeDeep", true)
	g:setMirrored(8, -2, 1, "jadeNeon")

	-- Broad broomtail paddle (z = 11..16)
	for z = 11, 16 do
		local h = math.min(5, 2 + math.floor((z - 10) * 0.72))
		for y = -h, h do
			g:set(0, y, z, if z == 16 then "jadeNeon" elseif math.abs(y) == h then "seafoamSpot" else "obsidianMoss")
		end
	end

	cachedGrid = g
	return g
end

function CadlaoGrouper.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "CadlaoGrouper",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 10,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(92, 255, 206),
		glowBrightness = 0.8,
		glowRange = 9,
		swimStyle = "Wiggle",
	})
end

return CadlaoGrouper
