--!strict

-- MagicaVoxel Fish Model: "StarlightSeahorse"
-- Glowing jewel-like reef seahorse:
-- • Iconic upright S-curved seahorse posture with segmented lavender-violet armor plates
-- • Sculpted coronet head crest + slender tubular seahorse snout facing -Z
-- • Luminous neon-cyan starlight belly ribs & fluttering starlight back dorsal fan
-- • Gracefully coiled prehensile tail (articulated TailSegment behind tailSplitZ = 2!)

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local StarlightSeahorse = {}

local VOXEL_SIZE = 0.12

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	royalViolet = { color = Color3.fromRGB(148, 72, 242), material = Enum.Material.SmoothPlastic, studs = false },
	deepIndigo = { color = Color3.fromRGB(78, 34, 162), material = Enum.Material.SmoothPlastic, studs = false },
	softLavender = { color = Color3.fromRGB(204, 152, 255), material = Enum.Material.SmoothPlastic, studs = false },
	starCyan = { color = Color3.fromRGB(82, 244, 255), material = Enum.Material.Neon, studs = false },
	starGold = { color = Color3.fromRGB(255, 232, 108), material = Enum.Material.Neon, studs = false },
	eyeDark = { color = Color3.fromRGB(16, 18, 36), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Iconic Upright S-Curved Armored Seahorse Torso (y = -5 .. +10)
	for y = -5, 9 do
		local u = (y + 5) / 14 -- 0 at waist -> 1 at neck
		-- Proud protruding seahorse chest peaking near y = +1, curving back into neck
		local cz = math.floor(-math.sin(u * math.pi) * 2.4 + 0.5)
		local rx = math.max(1.2, 2.55 * (math.sin(u * math.pi) ^ 0.55) + 0.6)
		local rz = math.max(1.3, 3.15 * (math.sin(u * math.pi) ^ 0.50) + 0.6)
		local isRib = (y % 2 == 0)

		for dx = -math.ceil(rx), math.ceil(rx) do
			for dz = -math.ceil(rz), math.ceil(rz) do
				local nx = dx / rx
				local nz = dz / rz
				if nx * nx + nz * nz <= 1.0 then
					local z = cz + dz
					local role = "royalViolet"
					if dz <= -rz + 1.0 then
						role = if isRib then "starCyan" else "softLavender"
					elseif dz >= rz - 0.9 then
						role = "deepIndigo"
					elseif isRib and math.abs(dx) >= rx - 0.8 then
						role = "softLavender"
					end
					g:set(dx, y, z, role)
				end
			end
		end

		-- Dorsal starlight ridge spines down the back!
		if y >= -2 and y <= 7 and (y % 2 == 1) then
			g:set(0, y, cz + math.ceil(rz) + 1, "starGold")
		end
	end

	-- 2. Sculpted Seahorse Head, Coronet Crown & Tubular Snout (facing -Z, y = +8 .. +13)
	g:fillBox(-2, 8, -5, 2, 11, -1, "royalViolet", false)
	g:fillBox(-1, 9, -6, 1, 11, -5, "royalViolet", false)
	-- Slender tubular seahorse snout extending forward to z = -10!
	g:fillBox(-1, 9, -10, 1, 10, -6, "softLavender", false)
	g:set(0, 9, -11, "starCyan")
	g:set(0, 10, -11, "royalViolet")
	-- Regal 3-spike seahorse coronet crown on top of head!
	g:fillBox(-1, 12, -4, 1, 12, -2, "deepIndigo", false)
	g:set(0, 13, -4, "starGold")
	g:set(0, 14, -3, "starCyan")
	g:setMirrored(2, 12, -3, "starGold")
	-- Glowing cheek spines & sparkling eyes
	g:setMirrored(3, 10, -4, "starCyan")
	for _, s in ipairs({ -1, 1 }) do
		g:set(2 * s, 10, -5, "eyeDark")
		g:set(2 * s, 11, -5, "starGold")
		g:set(2 * s, 10, -4, "starCyan")
	end

	-- 3. Fluttering Translucent Starlight Back Dorsal Fan (z = +2 .. +7, y = 0 .. +5)
	for z = 2, 6 do
		local h = math.min(3, z - 1)
		for y = 1 - h, 4 + math.floor(h * 0.5) do
			local role = if z == 6 then "starCyan" elseif y % 2 == 0 then "softLavender" else "starGold"
			g:set(0, y, z, role)
		end
	end

	-- Delicate cheek pectoral ear-fins
	g:setMirrored(3, 8, -2, "starCyan")
	g:setMirrored(4, 8, -1, "softLavender")

	-- 4. Curled Prehensile Tail extending rearward & coiling gracefully (z >= +2 -> TailSegment!)
	-- Tapered tail stem curving down and back, then curling into a starlight spiral
	local tailPts = {
		{ y = -5, z = 2 }, { y = -6, z = 3 }, { y = -7, z = 4 }, { y = -8, z = 5 },
		{ y = -9, z = 6 }, { y = -10, z = 6 }, { y = -11, z = 5 }, { y = -11, z = 4 },
		{ y = -10, z = 3 }, { y = -9, z = 3 },
	}
	for idx, pt in ipairs(tailPts) do
		local thick = if idx <= 3 then 1 else 0
		for dx = -thick, thick do
			local role = if idx >= 8 then "starCyan"
				elseif idx % 2 == 0 then "softLavender"
				else "deepIndigo"
			g:set(dx, pt.y, pt.z, role)
			if idx <= 5 then
				g:set(dx, pt.y + 1, pt.z, "royalViolet")
			end
		end
		if idx == 5 or idx == 7 then
			g:set(0, pt.y - 1, pt.z, "starGold")
		end
	end

	cachedGrid = g
	return g
end

function StarlightSeahorse.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "StarlightSeahorse",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 2,
		tailPivotY = -5,
		swimStyle = "Graceful",
		glowColor = Color3.fromRGB(142, 168, 255),
		glowBrightness = 0.9,
		glowRange = 9,
		sparkleRate = 16,
		sparkleColorA = Color3.fromRGB(82, 244, 255),
		sparkleColorB = Color3.fromRGB(255, 232, 108),
	})
end

return StarlightSeahorse
