--!strict

-- MagicaVoxel Fish Model: "AmethystManta"
-- Majestic wide-winged reef manta ray:
-- • Broad sculpted diamond wingspan (x = -12 .. +12) in rich amethyst-purple & royal indigo
-- • Glowing neon-cyan starlight chevron markings sweeping across both wings
-- • Signature curved cephalic head-horn lobes flanking a wide filter mouth + bright side eyes
-- • Sleek streamlined pearl-lavender underbelly & long slender neon-tipped whip tail!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local AmethystManta = {}

local VOXEL_SIZE = 0.13

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	amethystMain = { color = Color3.fromRGB(164, 68, 242), material = Enum.Material.SmoothPlastic, studs = false },
	deepIndigo = { color = Color3.fromRGB(78, 32, 152), material = Enum.Material.SmoothPlastic, studs = false },
	lavenderBelly = { color = Color3.fromRGB(234, 218, 255), material = Enum.Material.SmoothPlastic, studs = false },
	softLilac = { color = Color3.fromRGB(204, 152, 252), material = Enum.Material.SmoothPlastic, studs = false },
	glowCyan = { color = Color3.fromRGB(84, 238, 255), material = Enum.Material.Neon, studs = false },
	glowMagenta = { color = Color3.fromRGB(246, 128, 255), material = Enum.Material.Neon, studs = false },
	mouthDark = { color = Color3.fromRGB(36, 18, 66), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	-- 1. Broad diamond-winged manta body (x = -12 .. +12, z = -9 .. +9)
	for x = -12, 12 do
		local ax = math.abs(x)
		local wingFrac = ax / 12 -- 0 at spine -> 1 at wingtips
		-- Swept diamond leading & trailing edges
		local zLead = math.floor(-8 + wingFrac * 10.5 + 0.5)
		local zTrail = math.floor(8 - wingFrac * 3.8 + 0.5)
		-- Slight graceful wingtip upward curl!
		local wingLift = if ax >= 8 then math.floor((ax - 7) * 0.45) else 0
		local thickUp = if ax <= 2 then 2 elseif ax <= 5 then 1 else 0
		local thickDown = if ax <= 3 then -1 else 0

		for z = zLead, zTrail do
			for y = thickDown + wingLift, thickUp + wingLift do
				local role = "amethystMain"
				if y == thickDown + wingLift and ax <= 7 and y < wingLift then
					role = "lavenderBelly"
				elseif z == zLead or ax >= 11 then
					role = "deepIndigo"
				elseif ax <= 1 and y == thickUp + wingLift then
					role = "deepIndigo"
				elseif y == thickUp + wingLift then
					-- Glowing cyan manta shoulder chevrons & wing constellations!
					local isStripe = (ax >= 3 and ax <= 9 and math.abs((z - ax) + 4) <= 0)
					local isDot = (ax >= 4 and ax <= 10 and (ax % 3 == 1) and (z == 1 or z == 4))
					if isStripe then
						role = "glowCyan"
					elseif isDot then
						role = "glowMagenta"
					elseif z >= zTrail - 1 then
						role = "softLilac"
					end
				end
				g:set(x, y, z, role)
			end
		end
	end

	-- 2. Sculpted Cephalic Horn Lobes & Wide Filter Mouth (z = -12 .. -8)
	g:fillBox(-2, -1, -9, 2, 0, -8, "mouthDark", false)
	for step = 0, 3 do
		local z = -9 - step
		local x = 3 + math.floor(step * 0.35)
		g:setMirrored(x, 0, z, "deepIndigo")
		g:setMirrored(x, 1, z, if step == 3 then "glowCyan" else "amethystMain")
	end
	-- Bright side-set manta eyes near lobe roots
	g:setMirrored(4, 1, -8, "glowCyan")
	g:setMirrored(4, 1, -7, "deepIndigo")

	-- Small dorsal fin crest at tail base
	g:fillBox(0, 2, 6, 0, 3, 8, "deepIndigo", false)
	g:set(0, 4, 8, "glowCyan")

	-- 3. Slender Graceful Whip Tail (z = +8 .. +21 -> TailSegment)
	g:fillBox(-1, 0, 8, 1, 1, 9, "deepIndigo", false)
	for z = 9, 21 do
		local u = (z - 9) / 12
		local y = math.floor(math.sin(u * math.pi) * 0.8)
		local role = if z >= 19 then "glowCyan" elseif z % 3 == 0 then "glowMagenta" else "deepIndigo"
		g:set(0, y, z, role)
		if z <= 12 then
			g:set(0, y + 1, z, "amethystMain")
		end
	end

	cachedGrid = g
	return g
end

function AmethystManta.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)
	return VoxelFishEngine.compile(grid, palette, {
		name = "AmethystManta",
		scale = scale or 1.0,
		includeHighlight = includeHighlight,
		tailSplitZ = 8,
		tailPivotY = 0,
		swimStyle = "FlatGlide",
		glowColor = Color3.fromRGB(168, 92, 255),
		glowBrightness = 0.85,
		glowRange = 9,
		sparkleRate = 14,
		sparkleColorA = Color3.fromRGB(84, 238, 255),
		sparkleColorB = Color3.fromRGB(246, 128, 255),
	})
end

return AmethystManta
