--!strict

-- Trading Island Common: "SpicefinDamsel" (Spicefin Damselfish)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local SpicefinDamsel = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	saffronGold = { color = Color3.fromRGB(246, 174, 48), material = Enum.Material.SmoothPlastic, studs = false },
	amberDark = { color = Color3.fromRGB(204, 114, 28), material = Enum.Material.SmoothPlastic, studs = false },
	cinnamonStripe = { color = Color3.fromRGB(162, 54, 28), material = Enum.Material.SmoothPlastic, studs = false },
	creamBelly = { color = Color3.fromRGB(252, 238, 198), material = Enum.Material.SmoothPlastic, studs = false },
	finCoral = { color = Color3.fromRGB(238, 92, 46), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(14, 16, 22), material = Enum.Material.SmoothPlastic, studs = false },
	eyeWhite = { color = Color3.fromRGB(250, 250, 255), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- Plump diamond-oval damselfish body (z = -7..7)
	for z = -7, 7 do
		local f = (z + 7) / 14
		local rx = math.max(1.0, 3.2 * math.sin(math.clamp(f, 0.05, 0.95) * math.pi))
		local ry = math.max(1.3, 5.2 * math.sin(math.clamp(f, 0.06, 0.94) * math.pi))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "saffronGold"
					if z == -3 or z == -2 or z == 2 or z == 3 then
						role = "cinnamonStripe"
					elseif y >= ry - 1.2 then
						role = "amberDark"
					elseif y <= -ry + 1.3 then
						role = "creamBelly"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Snout & expressive eyes
	g:fillBox(-1, -1, -8, 1, 0, -8, "amberDark", false)
	g:setMirrored(2, 1, -5, "eyeBlack")
	g:setMirrored(2, 2, -5, "eyeWhite")

	-- Sweeping spice-coral dorsal & anal fins
	g:drawFinBlade(-4, 5, function() return 4 end, function(u) return 7 - u * 1.6 end, 0, function(u, v)
		return if v > 0.72 then "finCoral" elseif u > 0.5 then "cinnamonStripe" else "amberDark"
	end, false)
	g:drawFinBlade(-1, 5, function() return -4 end, function(u) return -7 + u * 1.4 end, 0, function(_, v)
		return if v > 0.65 then "finCoral" else "amberDark"
	end, false)

	-- Side pectoral fins
	g:drawLine(3, -1, -2, 5, -2, 1, "finCoral", true)
	g:drawLine(3, 0, -1, 5, -1, 1, "saffronGold", true)

	-- Forked swallowtail (z = 8..13)
	for z = 8, 13 do
		local sp = math.floor((z - 7) * 0.95)
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 9 then
				g:set(0, y, z, if math.abs(y) == sp then "cinnamonStripe" else "finCoral")
			end
		end
	end

	cachedGrid = g
	return g
end

function SpicefinDamsel.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "SpicefinDamsel",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 7,
		tailPivotY = 0,
		swimStyle = "Wiggle",
	})
end

return SpicefinDamsel
