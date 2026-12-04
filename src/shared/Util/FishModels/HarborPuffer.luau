--!strict

-- Unified MagicaVoxel Fish Model: "HarborPuffer"
-- Blueprint-faithful inflated spiky puffer orb (~0.8m x 0.6m x 0.5m):
-- • Round inflated spherical body: spotted Harbor Navy upper dome -> Sand Cream flanks -> Belly Cream underside
-- • 3D radial golden & sandy-cream conical voxel spikes protruding across crown, cheeks & belly!
-- • Huge forward-facing glowing Amber eyes + adorable surprised little open Coral puffer beak
-- • Navy-rimmed Golden fan pectoral fins & broad rounded Navy-rimmed Golden fan tail (articulated TailSegment!)
-- • Subtle floating water bubble particles matching the blueprint's Bubble Effects callout!

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local HarborPuffer = {}

local VOXEL_SIZE = 0.115

local BASE_PALETTE: VoxelFishEngine.PaletteMap = {
	harborNavy = { color = Color3.fromRGB(38, 48, 76), material = Enum.Material.SmoothPlastic, studs = false },
	deepNavy = { color = Color3.fromRGB(18, 22, 36), material = Enum.Material.SmoothPlastic, studs = false },
	sandCream = { color = Color3.fromRGB(224, 198, 146), material = Enum.Material.SmoothPlastic, studs = false },
	bellyCream = { color = Color3.fromRGB(244, 232, 206), material = Enum.Material.SmoothPlastic, studs = false },
	spikeGold = { color = Color3.fromRGB(252, 196, 48), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCoral = { color = Color3.fromRGB(194, 72, 62), material = Enum.Material.SmoothPlastic, studs = false },
	eyeGold = { color = Color3.fromRGB(255, 214, 78), material = Enum.Material.Neon, studs = false },
	whiteSpark = { color = Color3.fromRGB(252, 250, 246), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(VOXEL_SIZE)

	------------------------------------------------------------------------
	-- 1. INFLATED SPHERICAL SPOTTED PUFFER ORB (center = (0, 0, -2), R ≈ 6.2 x 6.0 x 7.2)
	------------------------------------------------------------------------
	g:fillEllipsoid(0, 0, -2, 6.2, 6.0, 7.2, "harborNavy", function(x, y, z, _dist2)
		-- Clean 2x2 MagicaVoxel spot clusters for crisp puffer spots & low greedy-meshed part count!
		local bx = math.floor(math.abs(x) / 2)
		local by = math.floor((y + 8) / 2)
		local bz = math.floor((z + 12) / 2)
		local spotHash = (bx * 7 + by * 11 + bz * 5) % 9
		if y <= -2 then
			return "bellyCream"
		elseif y <= 0 then
			return "sandCream"
		elseif y == 1 then
			return if spotHash <= 3 then "harborNavy" else "sandCream"
		else
			if spotHash == 1 or spotHash == 6 then
				return "deepNavy"
			elseif spotHash == 3 then
				return "sandCream"
			end
			return "harborNavy"
		end
	end)

	------------------------------------------------------------------------
	-- 2. ADORABLE SURPRISED FACE (Big glowing Amber eyes + open Coral beak)
	------------------------------------------------------------------------
	-- Cute pursed puffer lips & open mouth at snout (z = -10 .. -9)
	g:fillBox(-1, -1, -10, 1, -1, -9, "bellyCream", false)
	g:fillBox(-1, 0, -10, 1, 0, -9, "mouthCoral", false)
	g:set(0, 1, -10, "sandCream")

	-- Huge forward-angled expressive golden-ringed puffer eyes
	for _, s in ipairs({ -1, 1 }) do
		local ex = 4 * s
		local exOut = 5 * s
		-- Dark navy eye socket ring
		g:fillBox(ex, 0, -8, ex, 2, -6, "deepNavy", false)
		-- Bright golden-amber iris + glossy dark pupil + crisp upper-front sparkle!
		g:set(exOut, 1, -7, "deepNavy")
		g:set(exOut, 2, -7, "deepNavy")
		g:set(exOut, 1, -8, "deepNavy")
		g:set(exOut, 0, -7, "eyeGold")
		g:set(exOut, 0, -8, "eyeGold")
		g:set(exOut, 1, -6, "eyeGold")
		g:set(exOut, 2, -6, "eyeGold")
		g:set(exOut, 2, -8, "whiteSpark")
	end

	------------------------------------------------------------------------
	-- 3. 3D RADIAL PUFFER SPIKES ALL AROUND THE SPHERE!
	------------------------------------------------------------------------
	-- Center-line dorsal crown spikes (golden tips in dark sockets)
	g:drawConeSpike(0, 5.4, -6, 0, 1, -0.35, 2.5, 0.8, "deepNavy", "spikeGold", false)
	g:drawConeSpike(0, 5.8, -2, 0, 1, 0, 2.8, 0.85, "deepNavy", "spikeGold", false)
	g:drawConeSpike(0, 5.2, 2, 0, 1, 0.4, 2.5, 0.8, "deepNavy", "spikeGold", false)

	-- Mirrored upper-diagonal golden spikes
	g:drawConeSpike(3.4, 4.4, -5, 0.7, 0.85, -0.3, 2.4, 0.75, "deepNavy", "spikeGold", true)
	g:drawConeSpike(4.2, 4.2, -1, 0.8, 0.8, 0.05, 2.5, 0.8, "deepNavy", "spikeGold", true)
	g:drawConeSpike(3.4, 3.8, 3, 0.7, 0.75, 0.45, 2.4, 0.75, "deepNavy", "spikeGold", true)

	-- Mirrored mid-flank spikes
	g:drawConeSpike(5.6, 1.5, -4, 1, 0.25, -0.25, 2.3, 0.75, "deepNavy", "spikeGold", true)
	g:drawConeSpike(5.2, 1.0, 2, 1, 0.2, 0.35, 2.2, 0.75, "deepNavy", "spikeGold", true)

	-- Mirrored lower-flank & belly cream/sandy spikes!
	g:drawConeSpike(4.8, -2.2, -4, 0.85, -0.55, -0.2, 2.2, 0.75, "sandCream", "bellyCream", true)
	g:drawConeSpike(4.6, -2.5, 1, 0.85, -0.55, 0.3, 2.2, 0.75, "sandCream", "bellyCream", true)
	g:drawConeSpike(2.2, -5.0, -3, 0.4, -1, -0.15, 2.2, 0.75, "sandCream", "bellyCream", true)
	g:drawConeSpike(2.0, -4.8, 1, 0.4, -1, 0.25, 2.1, 0.75, "sandCream", "bellyCream", true)
	g:drawConeSpike(0, -5.6, -1, 0, -1, 0, 2.3, 0.8, "sandCream", "bellyCream", false)

	------------------------------------------------------------------------
	-- 4. NAVY-RIMMED GOLDEN PADDLE PECTORAL FINS + SMALL DORSAL/ANAL TUFTS
	------------------------------------------------------------------------
	-- Cute fluttering golden fan pectorals sticking out mid-sides
	for ix = 0, 4 do
		local u = ix / 4
		local px = 6 + ix
		local halfH = math.floor(1.1 + u * 1.4 + 0.5)
		local pz = math.floor(-2 + u * 2.5 + 0.5)
		for dy = -halfH, halfH do
			local py = -1 + dy
			local isRim = (ix == 4) or (math.abs(dy) == halfH)
			local role = if isRim then "harborNavy" elseif (dy % 2 == 0) then "spikeGold" else "sandCream"
			g:setMirrored(px, py, pz, role)
		end
	end

	-- Small rear dorsal & anal tufts near tail wrist
	g:drawFinBlade(4, 6, function(_)
		return 3
	end, function(u)
		return 4 + u * 1.5
	end, 0, function(_, v)
		return if v >= 0.65 then "harborNavy" else "spikeGold"
	end, false)

	g:drawFinBlade(4, 6, function(_)
		return -3
	end, function(u)
		return -4 - u * 1.5
	end, 0, function(_, v)
		return if v >= 0.65 then "harborNavy" else "spikeGold"
	end, false)

	------------------------------------------------------------------------
	-- 5. ROUNDED NAVY-RIMMED GOLDEN FAN CAUDAL TAIL (z = +7 .. +14, TailSegment!)
	------------------------------------------------------------------------
	-- Stubby tail wrist
	g:fillBox(-1, -1, 6, 1, 1, 7, "harborNavy", false)
	g:set(0, 0, 6, "sandCream")

	for i = 1, 7 do
		local u = i / 7
		local z = 7 + i
		local maxY = math.floor(1.2 + u * 4.2 + 0.5)
		if i == 7 then
			maxY = math.max(2, maxY - 1)
		end
		for y = -maxY, maxY do
			local distEdge = maxY - math.abs(y)
			local isOuterRim = (i == 7) or (distEdge == 0)
			local role = if isOuterRim then "harborNavy" elseif (y % 2 == 0) then "spikeGold" else "sandCream"
			g:set(0, y, z, role)
			if i <= 2 and math.abs(y) <= 1 then
				g:setMirrored(1, y, z, "harborNavy")
			end
		end
	end

	cachedGrid = g
	return g
end

function HarborPuffer.build(scale: number?, mutationId: string?, includeHighlight: boolean?): Model
	local s = scale or 1.0
	local grid = buildVoxelGrid()
	local palette = VoxelFishEngine.applyMutationPalette(BASE_PALETTE, mutationId)

	return VoxelFishEngine.compile(grid, palette, {
		name = "HarborPuffer",
		scale = s,
		includeHighlight = includeHighlight ~= false,
		outlineColor = Color3.fromRGB(16, 20, 34),
		tailSplitZ = 7,
		tailPivotY = 0,
		bubbleRate = 5,
		swimStyle = "PuffBob",
	})
end

return HarborPuffer
