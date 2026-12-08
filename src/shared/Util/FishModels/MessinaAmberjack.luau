--!strict

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local MessinaAmberjack = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	bronzeBack = { color = Color3.fromRGB(142, 108, 52), material = Enum.Material.SmoothPlastic, studs = false },
	silverFlank = { color = Color3.fromRGB(216, 224, 232), material = Enum.Material.SmoothPlastic, studs = false },
	amberStripe = { color = Color3.fromRGB(248, 198, 62), material = Enum.Material.SmoothPlastic, studs = false },
	bellyWhite = { color = Color3.fromRGB(246, 244, 238), material = Enum.Material.SmoothPlastic, studs = false },
	finGold = { color = Color3.fromRGB(232, 168, 42), material = Enum.Material.SmoothPlastic, studs = false },
	eyeBlack = { color = Color3.fromRGB(16, 16, 24), material = Enum.Material.SmoothPlastic, studs = false },
	eyeSparkle = { color = Color3.fromRGB(255, 255, 255), material = Enum.Material.Neon, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end
	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	for z = -10, 8 do
		local f = (z + 10) / 18
		local rx = if z <= -5 then 1.4 + ((z + 10) / 5) * 1.5 else math.max(0.9, 2.9 * (1 - (f - 0.28) * 0.72))
		local ry = if z <= -5 then 1.6 + ((z + 10) / 5) * 1.8 else math.max(1.0, 3.4 * (1 - (f - 0.28) * 0.70))
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = -math.ceil(ry), math.ceil(ry) do
				if (x / rx) ^ 2 + (y / ry) ^ 2 <= 1.0 then
					local role = "silverFlank"
					if y >= ry - 1.1 then
						role = "bronzeBack"
					elseif y <= -ry + 1.0 then
						role = "bellyWhite"
					elseif y == 0 and math.abs(x) >= math.floor(rx) then
						role = "amberStripe"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Characteristic diagonal amberjack eye-stripe
	g:drawLine(2, 2, -8, 2, 0, -5, "amberStripe", true)
	g:setMirrored(2, 1, -7, "eyeBlack")
	g:setMirrored(2, 1, -8, "eyeSparkle")

	-- Swept sickle fins
	g:drawLine(0, 3, -2, 0, 6, 3, "finGold", false)
	g:drawLine(0, 3, -1, 0, 5, 2, "bronzeBack", false)
	g:drawLine(2, -1, -3, 5, -2, 0, "finGold", true)
	g:drawLine(0, -3, 2, 0, -5, 4, "amberStripe", false)

	-- Crescent forked tail (z = 9..13)
	for z = 9, 13 do
		local sp = z - 8
		for y = -sp, sp do
			if math.abs(y) >= sp - 1 or z <= 10 then
				g:set(0, y, z, if math.abs(y) >= sp - 1 then "finGold" else "bronzeBack")
			end
		end
	end

	cachedGrid = g
	return g
end

function MessinaAmberjack.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "MessinaAmberjack",
		scale = scale or 1.0,
		includeHighlight = includeHighlight ~= false,
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "Dart",
	})
end

return MessinaAmberjack
