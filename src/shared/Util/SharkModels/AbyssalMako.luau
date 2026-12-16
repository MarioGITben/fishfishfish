--!strict

-- MagicaVoxel Ocean Predator: Abyssal Shortfin Mako ("AbyssalMako")
-- Territory: Far Deep Ocean (R >= 1,350 studs) high-speed pelagic apex predator.
-- • Razor-sleek hydrodynamic torpedo in obsidian-indigo & cobalt armor + silver-ice belly
-- • Needle-pointed conical snout, protruding fangs, electric sapphire-cyan lateral racing stripes & gill vents
-- • Stiff high-speed crescent tuna-like caudal tail (TailSegment!) built for open-sea pursuit

local VoxelFishEngine = require(script.Parent.Parent.VoxelFishEngine)

local AbyssalMako = {}

local OCEAN_VOXEL_SIZE = 0.25 -- ~12.0 studs long!

local MAKO_PALETTE: VoxelFishEngine.PaletteMap = {
	cobaltArmor = { color = Color3.fromRGB(28, 64, 142), material = Enum.Material.SmoothPlastic, studs = false },
	obsidianIndigo = { color = Color3.fromRGB(16, 22, 54), material = Enum.Material.SmoothPlastic, studs = false },
	abyssalViolet = { color = Color3.fromRGB(52, 34, 108), material = Enum.Material.SmoothPlastic, studs = false },
	silverBelly = { color = Color3.fromRGB(216, 232, 248), material = Enum.Material.SmoothPlastic, studs = false },
	electricBlue = { color = Color3.fromRGB(48, 212, 255), material = Enum.Material.Neon, studs = false },
	plasmaWhite = { color = Color3.fromRGB(204, 248, 255), material = Enum.Material.Neon, studs = false },
	teethWhite = { color = Color3.fromRGB(246, 250, 255), material = Enum.Material.SmoothPlastic, studs = false },
	mouthCrimson = { color = Color3.fromRGB(112, 18, 48), material = Enum.Material.SmoothPlastic, studs = false },
}

local cachedGrid: VoxelFishEngine.VoxelGrid? = nil

local function buildVoxelGrid(): VoxelFishEngine.VoxelGrid
	if cachedGrid then
		return cachedGrid
	end

	local g = VoxelFishEngine.createGrid(OCEAN_VOXEL_SIZE)

	-- 1. RAZOR-SLEEK HYDRODYNAMIC TORPEDO CORE (z = -12 .. +14)
	for z = -12, 14 do
		local rx: number
		local ry: number
		local cy: number
		if z <= -4 then
			local t = (z + 12) / 8
			rx = 2.4 + t * 1.8
			ry = 2.4 + t * 1.5
			cy = 0.0
		else
			local t = (z + 4) / 18
			rx = math.max(1.0, 4.2 * (1 - t * 0.78))
			ry = math.max(1.1, 3.9 * (1 - t * 0.72))
			cy = -t * 0.12
		end

		local maxX = math.ceil(rx)
		local maxY = math.ceil(ry) + 1
		local minY = math.floor(cy - ry) - 1
		for x = -maxX, maxX do
			for y = minY, maxY do
				local nx = x / rx
				local ny = (y - cy) / ry
				if nx * nx + ny * ny <= 1.0 then
					local role: string
					if y <= cy - 0.55 then
						role = "silverBelly"
					elseif y == math.floor(cy) and math.abs(x) >= rx - 0.7 and z >= -6 and z <= 12 then
						-- Electric sapphire lateral racing stripe!
						role = if (z % 2 == 0) then "electricBlue" else "cobaltArmor"
					elseif y >= cy + ry - 1.05 then
						role = if (z % 3 == 0) then "abyssalViolet" else "obsidianIndigo"
					elseif y >= cy + 0.35 then
						role = "cobaltArmor"
					else
						role = "obsidianIndigo"
					end
					g:set(x, y, z, role)
				end
			end
		end

		-- Glowing dorsal speed ridge along spine
		if z >= -7 and z <= 11 and (z % 3 == 0) then
			local topY = math.floor(cy + ry + 0.2)
			g:set(0, topY, z, "electricBlue")
		end
	end

	-- 2. FIVE SLEEK GLOWING GILL VENTS (grouped as 3 bright arcs)
	for _, gz in ipairs({ -10, -8, -6 }) do
		local rx = 2.4 + ((gz + 12) / 8) * 1.8
		local gx = math.floor(rx + 0.45)
		g:setMirrored(gx, 1, gz, "electricBlue")
		g:setMirrored(gx, 0, gz, "plasmaWhite")
		g:setMirrored(gx, -1, gz + 1, "electricBlue")
		g:setMirrored(gx, 1, gz - 1, "obsidianIndigo")
	end

	-- 3. NEEDLE-POINTED CONICAL MAKO SNOUT & PROTRUDING FANGS (z = -23 .. -12)
	for z = -23, -12 do
		local frac = (z + 23) / 11
		local rx = 0.4 + frac * 2.5
		local topY = math.floor(0.6 + frac * 2.4)
		for x = -math.ceil(rx), math.ceil(rx) do
			for y = 0, topY do
				if math.abs(x) <= rx then
					local role = "cobaltArmor"
					if y == topY then
						role = if math.abs(x) <= 0.8 then "obsidianIndigo" else "abyssalViolet"
					elseif y == 0 and z <= -18 then
						role = "silverBelly"
					end
					g:set(x, y, z, role)
				end
			end
		end
	end

	-- Blazing plasma-blue mako eyes
	g:fillBox(2, 2, -16, 3, 2, -13, "obsidianIndigo", true)
	g:setMirrored(3, 1, -15, "plasmaWhite")
	g:setMirrored(3, 1, -14, "electricBlue")

	-- Open maw & protruding curved mako fangs
	g:fillBox(-2, -2, -18, 2, 0, -12, "mouthCrimson", false)
	for z = -19, -11 do
		local frac = (z + 19) / 8
		local maxX = math.floor(0.7 + frac * 2.0)
		local jawY = math.floor(-3 + frac * 0.6)
		for x = -maxX, maxX do
			g:set(x, jawY, z, if math.abs(x) == maxX then "cobaltArmor" else "silverBelly")
		end
	end
	g:set(0, -1, -19, "teethWhite")
	g:setMirrored(1, -1, -18, "teethWhite")
	g:setMirrored(2, -1, -16, "teethWhite")
	g:setMirrored(2, -1, -14, "teethWhite")
	g:set(0, -2, -18, "teethWhite")
	g:setMirrored(1, -2, -17, "teethWhite")
	g:setMirrored(2, -2, -15, "teethWhite")

	-- 4. RAZOR-SWEPT DORSAL FIN + KEEL SPINES
	for z = -4, 4 do
		local topY = if z <= 1 then math.floor(4.4 + (z + 4) * 1.25) else math.max(3, math.floor(11.2 - (z - 1) * 2.5))
		for y = 3, topY do
			local role = "obsidianIndigo"
			if y == topY then
				role = if z >= 0 then "plasmaWhite" else "electricBlue"
			elseif y == topY - 1 then
				role = "cobaltArmor"
			elseif (y - z) == 7 then
				role = "electricBlue"
			end
			g:set(0, y, z, role)
			if y <= 5 and z <= 1 then
				g:setMirrored(1, y, z, "cobaltArmor")
			end
		end
	end
	g:drawLine(0, 2, 8, 0, 4, 10, "abyssalViolet", false)
	g:set(0, 4, 10, "electricBlue")
	-- Caudal speed keels along peduncle!
	g:fillBox(2, 0, 10, 2, 0, 14, "electricBlue", true)

	-- 5. SWEPT HYDROFOIL PECTORAL WINGS (x = ±4 .. ±13)
	for ix = 4, 13 do
		local frac = (ix - 4) / 9
		local zLead = math.floor(-6 + frac * 8.6)
		local zTrail = math.floor(-2 + frac * 5.2)
		local yPos = math.floor(-1 - frac * 2.2)
		for z = zLead, zTrail do
			local role = "obsidianIndigo"
			if ix >= 12 then
				role = "plasmaWhite"
			elseif z == zLead then
				role = if ix >= 8 then "electricBlue" else "cobaltArmor"
			elseif z == zTrail and ix >= 7 then
				role = "abyssalViolet"
			end
			g:setMirrored(ix, yPos, z, role)
		end
	end

	for step = 0, 3 do
		g:setMirrored(2 + step, -3 - step, 3 + step, if step >= 2 then "electricBlue" else "obsidianIndigo")
	end
	g:drawLine(0, -2, 8, 0, -4, 10, "obsidianIndigo", false)

	-- 6. SYMMETRICAL HIGH-SPEED CRESCENT MAKO TAIL (z = +14 .. +25 -> TailSegment!)
	g:fillBox(-1, -1, 14, 1, 1, 15, "obsidianIndigo", false)
	for z = 15, 25 do
		local frac = (z - 15) / 10
		local upMax = math.floor(1.5 + frac * 8.8)
		local downMax = math.floor(1.5 + frac * 8.0) -- near-symmetrical high-speed crescent like a real Shortfin Mako!
		local innerGap = if z >= 18 then math.floor((z - 17.5) * 1.25) else -1
		for y = math.max(0, innerGap), upMax do
			local role = if y == upMax or z >= 24 then "plasmaWhite" elseif y == upMax - 1 then "electricBlue" else "cobaltArmor"
			g:set(0, y, z, role)
		end
		if z <= 24 then
			for y = -downMax, math.min(-1, -innerGap) do
				local ay = -y
				local role = if ay == downMax or z >= 23 then "plasmaWhite" elseif ay == downMax - 1 then "electricBlue" else "cobaltArmor"
				g:set(0, y, z, role)
			end
		end
	end

	cachedGrid = g
	return g
end

function AbyssalMako.buildOceanShark(scale: number?): Model
	local grid = buildVoxelGrid()
	return VoxelFishEngine.compile(grid, MAKO_PALETTE, {
		name = "AbyssalMako",
		scale = scale or 1.0,
		includeHighlight = false,
		tailSplitZ = 14,
		tailPivotY = 0,
		glowColor = Color3.fromRGB(48, 212, 255),
		glowBrightness = 0.80,
		glowRange = 12,
	})
end

return AbyssalMako
