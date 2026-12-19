--!strict

-- MazeGenerator: Deterministic, stage-partitioned procedural maze generator
-- with built-in BFS zero-bypass verification for Mountain (15x15) and Volcano (17x17).

local MazeGenerator = {}

export type CellPos = { col: number, row: number }

export type GateDef = {
	id: string,
	label: string,
	kind: string,
	cell: CellPos,
	stage: number,
	prereqGateId: string?,
}

export type MountainTrapLayout = {
	LanternTrail: { CellPos },
	DecoyLanterns: { CellPos },
	MountaineerCell: CellPos,
	MountaineerYaw: number,
	GreedyBacktrackCell: CellPos,
	WindVents: { { id: string, cell: CellPos, dir: Vector3 } },
	DartPlates: { { id: string, cell: CellPos, pushBackCell: CellPos } },
	FrostPatches: { { id: string, cell: CellPos } },
	IceCollapseTiles: { { id: string, cell: CellPos, returnCell: CellPos } },
	RollingBoulders: { { id: string, startCell: CellPos, endCell: CellPos, dodgeCell: CellPos } },
	DecoyChests: { { id: string, cell: CellPos, returnCell: CellPos } },
	PitCells: { [string]: boolean },
}

export type VolcanoTrapLayout = {
	ConduitCoreCell: CellPos,
	ConduitSegments: { [string]: { CellPos } },
	DeadEndStubs: { { CellPos } },
	FinaleForkDoors: { Left: CellPos, Right: CellPos },
	FinaleLavaCells: { Left: CellPos, Right: CellPos },
	Tripwires: { { id: string, cell: CellPos, axis: "X" | "Z" } },
	MagmaGeysers: { { id: string, cell: CellPos, phaseOffset: number } },
	LavaBridges: { { id: string, cell: CellPos } },
	SweepingBlades: { { id: string, cell: CellPos, axis: "X" | "Z", phaseOffset: number } },
	CannibalPatrols: { { id: string, name: string, waypoints: { CellPos } } },
	CannibalSpawns: { { id: string, name: string, cell: CellPos, yawDeg: number } },
	PitCells: { [string]: boolean },
}

export type GeneratedLayout = {
	kind: "Mountain" | "Volcano",
	seed: number,
	cols: number,
	rows: number,
	grid: { string },
	entranceCell: CellPos,
	vaultCell: CellPos,
	gateDefs: { GateDef },
	truePath: { CellPos },
	shortestPathLen: number,
	mountain: MountainTrapLayout?,
	volcano: VolcanoTrapLayout?,
}

local function key(c: number, r: number): string
	return tostring(c) .. "," .. tostring(r)
end

local function makeGrid(cols: number, rows: number): { { string } }
	local g: { { string } } = table.create(rows)
	for r = 1, rows do
		local row = table.create(cols, "#")
		g[r] = row
	end
	return g
end

local function gridToStrings(g: { { string } }): { string }
	local out: { string } = table.create(#g)
	for r = 1, #g do
		out[r] = table.concat(g[r])
	end
	return out
end

local function isOpenChar(ch: string): boolean
	return ch ~= "#"
end

-- Carves a 2-step maze inside [cMin..cMax, rMin..rMax] on even coordinates (c, r).
local function carveRegion(
	g: { { string } },
	cMin: number,
	cMax: number,
	rMin: number,
	rMax: number,
	startC: number,
	startR: number,
	rng: Random
)
	local visited: { [string]: boolean } = {}
	local stack: { { number } } = { { startC, startR } }
	g[startR][startC] = "."
	visited[key(startC, startR)] = true

	local dirs = { { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 } }
	while #stack > 0 do
		local cur = stack[#stack]
		local cx, cy = cur[1], cur[2]
		local candidates: { { number } } = {}
		for _, d in ipairs(dirs) do
			local nx, ny = cx + d[1], cy + d[2]
			if nx >= cMin and nx <= cMax and ny >= rMin and ny <= rMax and not visited[key(nx, ny)] then
				table.insert(candidates, { nx, ny, cx + d[1] / 2, cy + d[2] / 2 })
			end
		end
		if #candidates > 0 then
			local pick = candidates[rng:NextInteger(1, #candidates)]
			local nx, ny, mx, my = pick[1], pick[2], pick[3], pick[4]
			g[my][mx] = "."
			g[ny][nx] = "."
			visited[key(nx, ny)] = true
			table.insert(stack, { nx, ny })
		else
			table.remove(stack)
		end
	end

	-- Add ~14% controlled loops inside the wing so corridors have tempting crossroads & stealth routes
	for r = rMin, rMax, 2 do
		for c = cMin, cMax, 2 do
			if c + 2 <= cMax and g[r][c + 1] == "#" and rng:NextNumber() < 0.14 then
				g[r][c + 1] = "."
			end
			if r + 2 <= rMax and g[r + 1][c] == "#" and rng:NextNumber() < 0.14 then
				g[r + 1][c] = "."
			end
		end
	end
end

-- BFS shortest path on string grid, optionally treating blockedCells as '#'
function MazeGenerator.findPath(
	grid: { string },
	startCell: CellPos,
	goalCell: CellPos,
	blockedCells: { [string]: boolean }?
): { CellPos }?
	local rows = #grid
	local cols = #grid[1]
	local sKey = key(startCell.col, startCell.row)
	local gKey = key(goalCell.col, goalCell.row)
	if blockedCells and (blockedCells[sKey] or blockedCells[gKey]) then
		return nil
	end
	local q: { CellPos } = { startCell }
	local head = 1
	local parent: { [string]: CellPos } = {}
	local seen: { [string]: boolean } = { [sKey] = true }
	local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

	while head <= #q do
		local cur = q[head]
		head += 1
		local ck = key(cur.col, cur.row)
		if ck == gKey then
			local path: { CellPos } = {}
			local trace: CellPos? = cur
			while trace do
				table.insert(path, 1, trace)
				local tk = key(trace.col, trace.row)
				if tk == sKey then break end
				trace = parent[tk]
			end
			return path
		end
		for _, d in ipairs(dirs) do
			local nc, nr = cur.col + d[1], cur.row + d[2]
			if nc >= 1 and nc <= cols and nr >= 1 and nr <= rows then
				local nk = key(nc, nr)
				if not seen[nk] and (not blockedCells or not blockedCells[nk]) then
					local ch = string.sub(grid[nr], nc, nc)
					if isOpenChar(ch) then
						seen[nk] = true
						parent[nk] = cur
						table.insert(q, { col = nc, row = nr })
					end
				end
			end
		end
	end
	return nil
end

function MazeGenerator.verifyLayout(layout: GeneratedLayout): (boolean, string?)
	local grid = layout.grid
	local rows, cols = layout.rows, layout.cols
	-- 1. Perimeter check: only entranceCell may be open on row 1, row rows, col 1, col cols
	local entKey = key(layout.entranceCell.col, layout.entranceCell.row)
	for r = 1, rows do
		for c = 1, cols do
			if r == 1 or r == rows or c == 1 or c == cols then
				local ch = string.sub(grid[r], c, c)
				if key(c, r) == entKey then
					if not isOpenChar(ch) then
						return false, "Entrance cell is blocked"
					end
				elseif isOpenChar(ch) then
					return false, string.format("Open perimeter leak at (%d,%d)", c, r)
				end
			end
		end
	end

	-- 2. Full unlocked path check
	local fullPath = MazeGenerator.findPath(grid, layout.entranceCell, layout.vaultCell, nil)
	if not fullPath then
		return false, "No unlocked path from entrance to vault"
	end

	-- 3. Every gate must sit on an open cell AND blocking it must sever Entrance -> Vault
	for _, gd in ipairs(layout.gateDefs) do
		local ch = string.sub(grid[gd.cell.row], gd.cell.col, gd.cell.col)
		if not isOpenChar(ch) then
			return false, "Gate on wall: " .. gd.id
		end
		local blocked = { [key(gd.cell.col, gd.cell.row)] = true }
		local bypass = MazeGenerator.findPath(grid, layout.entranceCell, layout.vaultCell, blocked)
		if bypass ~= nil then
			return false, "Gate bypass exists for: " .. gd.id
		end
	end

	return true, nil
end

local function isDeadEnd(g: { { string } }, c: number, r: number): boolean
	if not isOpenChar(g[r][c]) then return false end
	local openNeighbors = 0
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		if isOpenChar(g[r + d[2]][c + d[1]]) then
			openNeighbors += 1
		end
	end
	return openNeighbors == 1
end

local function findOpenNeighbors(g: { { string } }, c: number, r: number): { CellPos }
	local out: { CellPos } = {}
	for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		local nc, nr = c + d[1], r + d[2]
		if g[nr] and g[nr][nc] and isOpenChar(g[nr][nc]) then
			table.insert(out, { col = nc, row = nr })
		end
	end
	return out
end

local function tryBuildMountain(seed: number): GeneratedLayout?
	local cols, rows = 15, 15
	local rng = Random.new(seed)
	local g = makeGrid(cols, rows)

	-- Stage 0 (rows 10..14, cols 2..14), Stage 1 (rows 6..8, cols 2..14), Stage 2 (rows 2..4, cols 2..10)
	carveRegion(g, 2, 14, 10, 14, 8, 14, rng)
	carveRegion(g, 2, 14, 6, 8, 2, 8, rng)
	carveRegion(g, 2, 10, 2, 4, 10, 2, rng)

	-- Entrance (8, 15)
	g[15][8] = "E"

	-- Gate 1 on row 9 (far from entrance col 8: pick 2, 4, 12, or 14)
	local g1Opts = { 2, 4, 12, 14 }
	local g1Col = g1Opts[rng:NextInteger(1, #g1Opts)]
	g[9][g1Col] = "1"

	-- Gate 2 on row 5 (opposite side from Gate 1, in cols 2..10 so it enters Stage 2)
	local g2Opts = if g1Col <= 6 then { 8, 10 } else { 2, 4 }
	local g2Col = g2Opts[rng:NextInteger(1, #g2Opts)]
	g[5][g2Col] = "2"

	-- Enclosed NE Vault chamber (cols 12..14, rows 2..3), separated by col 11 & row 4
	for r = 2, 3 do
		for c = 12, 14 do
			g[r][c] = "V"
		end
	end
	g[2][11] = "Q" -- Gate 3 (Mountaineer's Check)

	-- Place Beppe on a Stage 2 junction near col 8..10, row 4
	local beppeCell: CellPos = { col = 10, row = 4 }
	g[beppeCell.row][beppeCell.col] = "M"

	-- Carve 1-tile dodge alcoves for 2 Rolling Boulders (one in Stage 0 row 12, one in Stage 2 row 4)
	local boulder1Dodge: CellPos = { col = 6, row = 11 }
	g[12][4] = "."; g[12][5] = "."; g[12][6] = "."; g[12][7] = "."; g[12][8] = "."
	g[boulder1Dodge.row][boulder1Dodge.col] = "."
	local boulder2Dodge: CellPos = { col = 6, row = 3 }
	g[4][4] = "."; g[4][5] = "."; g[4][6] = "."; g[4][7] = "."; g[4][8] = "."
	g[boulder2Dodge.row][boulder2Dodge.col] = "."

	local gridStr = gridToStrings(g)
	local ent: CellPos = { col = 8, row = 15 }
	local vault: CellPos = { col = 13, row = 2 }
	local gateDefs: { GateDef } = {
		{ id = "Mountain_Math", label = "Alpine Math Pad", kind = "Math", cell = { col = g1Col, row = 9 }, stage = 1, prereqGateId = nil },
		{ id = "Mountain_Mirrors", label = "Crystal Mirror Seal", kind = "Mirror", cell = { col = g2Col, row = 5 }, stage = 2, prereqGateId = "Mountain_Math" },
		{ id = "Mountain_Quiz", label = "Mountaineer's Check", kind = "MiniQuiz", cell = { col = 11, row = 2 }, stage = 3, prereqGateId = "Mountain_Mirrors" },
	}

	local fullPath = MazeGenerator.findPath(gridStr, ent, vault, nil)
	if not fullPath or #fullPath < 48 then
		return nil
	end

	-- Reserved cells where floor traps cannot spawn (includes Mountain boulder tracks & Quiz fail cell!)
	local reserved: { [string]: boolean } = {
		[key(ent.col, ent.row)] = true,
		[key(8, 14)] = true,
		[key(beppeCell.col, beppeCell.row)] = true,
		[key(6, 2)] = true, -- Mountain_Quiz fail warp cell
	}
	for c = 4, 8 do
		reserved[key(c, 12)] = true
		reserved[key(c, 4)] = true
	end
	reserved[key(boulder1Dodge.col, boulder1Dodge.row)] = true
	reserved[key(boulder2Dodge.col, boulder2Dodge.row)] = true
	for _, gd in ipairs(gateDefs) do
		reserved[key(gd.cell.col, gd.cell.row)] = true
	end
	for r = 2, 3 do
		for c = 12, 14 do reserved[key(c, r)] = true end
	end

	local pitCells: { [string]: boolean } = {}
	local gateSet: { [string]: boolean } = {}
	for _, gd in ipairs(gateDefs) do
		gateSet[key(gd.cell.col, gd.cell.row)] = true
	end
	local function pickSafeReturnCell(pi: number, backSteps: number): CellPos
		for idx = math.max(2, pi - backSteps), 2, -1 do
			local cand = fullPath[idx]
			local k = key(cand.col, cand.row)
			if not pitCells[k] and not gateSet[k] and cand.row ~= 12 and cand.row ~= 4 then
				return cand
			end
		end
		return { col = 8, row = 14 }
	end

	-- 3 IceCollapseTiles placed along true path in Stage 1 & Stage 2 (away from gates/boulders)
	local iceTiles: { { id: string, cell: CellPos, returnCell: CellPos } } = {}
	local pathLen = #fullPath
	for idx, frac in ipairs({ 0.42, 0.58, 0.74 }) do
		local pi = math.clamp(math.floor(pathLen * frac), 5, pathLen - 5)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			reserved[key(p.col, p.row)] = true
			pitCells[key(p.col, p.row)] = true
			local ret = pickSafeReturnCell(pi, 4)
			table.insert(iceTiles, { id = "Ice_" .. idx, cell = p, returnCell = ret })
		end
	end

	-- 4 WindVents + 4 DartPlates + 5 FrostPatches
	local windVents: { { id: string, cell: CellPos, dir: Vector3 } } = {}
	local dartPlates: { { id: string, cell: CellPos, pushBackCell: CellPos } } = {}
	local frostPatches: { { id: string, cell: CellPos } } = {}

	local windFracs = { 0.14, 0.34, 0.52, 0.68 }
	for i, frac in ipairs(windFracs) do
		local pi = math.clamp(math.floor(pathLen * frac), 3, pathLen - 4)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			reserved[key(p.col, p.row)] = true
			local prev = fullPath[pi - 1]
			local pushDir = Vector3.new(prev.col - p.col, 0, prev.row - p.row)
			if pushDir.Magnitude < 0.1 then pushDir = Vector3.new(-1, 0, 0) end
			table.insert(windVents, { id = "Wind_" .. i, cell = p, dir = pushDir.Unit })
			-- Frost right next to wind vent
			if #frostPatches < 5 and not reserved[key(prev.col, prev.row)] then
				reserved[key(prev.col, prev.row)] = true
				table.insert(frostPatches, { id = "Frost_" .. (#frostPatches + 1), cell = prev })
			end
		end
	end

	local dartFracs = { 0.24, 0.47, 0.64, 0.80 }
	for i, frac in ipairs(dartFracs) do
		local pi = math.clamp(math.floor(pathLen * frac), 4, pathLen - 4)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			reserved[key(p.col, p.row)] = true
			local ret = pickSafeReturnCell(pi, 5)
			table.insert(dartPlates, { id = "Dart_" .. i, cell = p, pushBackCell = ret })
			if #frostPatches < 5 then
				local pre = fullPath[pi - 1]
				if not reserved[key(pre.col, pre.row)] then
					reserved[key(pre.col, pre.row)] = true
					table.insert(frostPatches, { id = "Frost_" .. (#frostPatches + 1), cell = pre })
				end
			end
		end
	end

	-- Dead ends for DecoyLanterns & 1 DecoyMimicChest
	local deadEnds: { CellPos } = {}
	for r = 2, rows - 1 do
		for c = 2, cols - 1 do
			if isDeadEnd(g, c, r) and not reserved[key(c, r)] then
				table.insert(deadEnds, { col = c, row = r })
			end
		end
	end
	local decoyChests: { { id: string, cell: CellPos, returnCell: CellPos } } = {}
	local decoyLanterns: { CellPos } = {}
	for i, de in ipairs(deadEnds) do
		if i == 1 then
			table.insert(decoyChests, { id = "Mimic_1", cell = de, returnCell = { col = 8, row = 14 } })
		elseif #decoyLanterns < 6 then
			table.insert(decoyLanterns, de)
		end
	end

	-- True LanternTrail along every 3rd step of fullPath
	local lanternTrail: { CellPos } = {}
	for i = 2, #fullPath - 3, 3 do
		table.insert(lanternTrail, fullPath[i])
	end

	local layout: GeneratedLayout = {
		kind = "Mountain",
		seed = seed,
		cols = cols,
		rows = rows,
		grid = gridStr,
		entranceCell = ent,
		vaultCell = vault,
		gateDefs = gateDefs,
		truePath = fullPath,
		shortestPathLen = #fullPath,
		mountain = {
			LanternTrail = lanternTrail,
			DecoyLanterns = decoyLanterns,
			MountaineerCell = beppeCell,
			MountaineerYaw = -90,
			GreedyBacktrackCell = { col = 8, row = 14 },
			WindVents = windVents,
			DartPlates = dartPlates,
			FrostPatches = frostPatches,
			IceCollapseTiles = iceTiles,
			RollingBoulders = {
				{ id = "Boulder_1", startCell = { col = 4, row = 12 }, endCell = { col = 8, row = 12 }, dodgeCell = boulder1Dodge },
				{ id = "Boulder_2", startCell = { col = 4, row = 4 }, endCell = { col = 8, row = 4 }, dodgeCell = boulder2Dodge },
			},
			DecoyChests = decoyChests,
			PitCells = pitCells,
		},
	}

	local ok = MazeGenerator.verifyLayout(layout)
	if not ok then return nil end
	return layout
end

local function tryBuildVolcano(seed: number): GeneratedLayout?
	local cols, rows = 17, 17
	local rng = Random.new(seed)
	local g = makeGrid(cols, rows)

	-- Stage 0 (rows 14..16, cols 2..16)
	-- Stage 1 (rows 10..12, cols 2..16)
	-- Stage 2 (rows 6..8, cols 2..16) with Central Conduit Core at (9, 7)
	-- Stage 3 (rows 2..4, cols 8..16)
	carveRegion(g, 2, 16, 14, 16, 8, 16, rng)
	carveRegion(g, 2, 16, 10, 12, 2, 10, rng)
	carveRegion(g, 2, 16, 6, 8, 8, 6, rng)
	carveRegion(g, 8, 16, 2, 4, 8, 2, rng)

	g[17][9] = "E"
	g[16][9] = "."

	-- Gate 1 on row 13 (Math)
	local g1Opts = { 2, 4, 14, 16 }
	local g1Col = g1Opts[rng:NextInteger(1, #g1Opts)]
	g[13][g1Col] = "1"

	-- Gate 2 on row 9 (Crossword, opposite side from Gate 1)
	local g2Opts = if g1Col <= 8 then { 14, 16 } else { 2, 4 }
	local g2Col = g2Opts[rng:NextInteger(1, #g2Opts)]
	g[9][g2Col] = "2"

	-- Conduit core at (9, 7) -> ensure open around it
	local coreCell: CellPos = { col = 9, row = 7 }
	g[coreCell.row][coreCell.col] = "C"
	g[7][8] = "."; g[7][10] = "."; g[6][9] = "."; g[8][9] = "."

	-- Gate 3 on row 5 (Untangle, in cols 8..16)
	local g3Opts = { 10, 12, 14, 16 }
	local g3Col = g3Opts[rng:NextInteger(1, #g3Opts)]
	g[5][g3Col] = "3"

	-- Finale Chamber: Stage 3 connects at (8,3) -> Gate 4 TTT at (7,3) -> (6,3) -> Twin Fork L(6,2)/R(6,4) -> lava bridges (5,2)/(5,4) -> (4,2..4) -> Gate 5 Worthiness (3,3) -> Vault (2, 2..3)
	-- Center cell (5,3) is sealed '#' so players CANNOT bypass the Twin Fork & lava bridges!
	g[3][8] = "."
	g[2][7] = "#"; g[3][7] = "T"; g[4][7] = "#"
	g[2][6] = "L"; g[3][6] = "."; g[4][6] = "R"
	g[2][5] = "."; g[3][5] = "#"; g[4][5] = "."
	g[2][4] = "."; g[3][4] = "."; g[4][4] = "."
	g[2][3] = "#"; g[3][3] = "Q"; g[4][3] = "#"
	g[2][2] = "V"; g[3][2] = "V"; g[4][2] = "V"

	local gridStr = gridToStrings(g)
	local ent: CellPos = { col = 9, row = 17 }
	local vault: CellPos = { col = 2, row = 2 }
	local gateDefs: { GateDef } = {
		{ id = "Volcano_Math", label = "Basalt Math Lock", kind = "Math", cell = { col = g1Col, row = 13 }, stage = 1, prereqGateId = nil },
		{ id = "Volcano_Crossword", label = "Harbor Cipher Lock", kind = "Crossword", cell = { col = g2Col, row = 9 }, stage = 2, prereqGateId = "Volcano_Math" },
		{ id = "Volcano_Untangle", label = "Conduit Alignment", kind = "Disentangle", cell = { col = g3Col, row = 5 }, stage = 3, prereqGateId = "Volcano_Crossword" },
		{ id = "Volcano_TTT", label = "Trial of the Two Doors", kind = "TicTacToe", cell = { col = 7, row = 3 }, stage = 4, prereqGateId = "Volcano_Untangle" },
		{ id = "Volcano_Worthiness", label = "Worthiness Seal", kind = "Worthiness", cell = { col = 3, row = 3 }, stage = 5, prereqGateId = "Volcano_TTT" },
	}

	local fullPath = MazeGenerator.findPath(gridStr, ent, vault, nil)
	if not fullPath or #fullPath < 56 then
		return nil
	end

	local reserved: { [string]: boolean } = {
		[key(ent.col, ent.row)] = true,
		[key(9, 16)] = true,
		[key(coreCell.col, coreCell.row)] = true,
		[key(6, 2)] = true, [key(6, 4)] = true,
		[key(5, 2)] = true, [key(5, 4)] = true, [key(6, 3)] = true,
		[key(4, 2)] = true, [key(4, 3)] = true, [key(4, 4)] = true,
	}
	for _, gd in ipairs(gateDefs) do
		reserved[key(gd.cell.col, gd.cell.row)] = true
	end
	for r = 2, 4 do
		reserved[key(2, r)] = true
	end

	local pitCells: { [string]: boolean } = {
		[key(5, 2)] = true,
		[key(5, 4)] = true,
	}

	-- Conduit segments along true path split by stage (overlap boundary anchors so pipes have 0 gaps!)
	local pLen = #fullPath
	local s1 = math.floor(pLen * 0.25)
	local s2 = math.floor(pLen * 0.50)
	local s3 = math.floor(pLen * 0.75)
	local conduitSegments: { [string]: { CellPos } } = {
		Stage0 = {},
		Stage1 = {},
		Stage2 = {},
		Stage3 = {},
	}
	for i = 1, pLen do
		if i <= s1 then
			table.insert(conduitSegments.Stage0, fullPath[i])
			if i == s1 then table.insert(conduitSegments.Stage1, fullPath[i]) end
		elseif i <= s2 then
			table.insert(conduitSegments.Stage1, fullPath[i])
			if i == s2 then table.insert(conduitSegments.Stage2, fullPath[i]) end
		elseif i <= s3 then
			table.insert(conduitSegments.Stage2, fullPath[i])
			if i == s3 then table.insert(conduitSegments.Stage3, fullPath[i]) end
		else
			table.insert(conduitSegments.Stage3, fullPath[i])
		end
	end

	-- Dead end stubs
	local deadEnds: { CellPos } = {}
	for r = 2, rows - 1 do
		for c = 2, cols - 1 do
			if isDeadEnd(g, c, r) and not reserved[key(c, r)] then
				table.insert(deadEnds, { col = c, row = r })
			end
		end
	end
	local deadEndStubs: { { CellPos } } = {}
	for i = 1, math.min(4, #deadEnds) do
		local de = deadEnds[i]
		local nbrs = findOpenNeighbors(g, de.col, de.row)
		if #nbrs > 0 then
			table.insert(deadEndStubs, { nbrs[1], de })
		end
	end

	-- 6 Tripwires + 5 MagmaGeysers + 4 LavaBridges + 2 SweepingBlades along true path
	local tripwires: { { id: string, cell: CellPos, axis: "X" | "Z" } } = {}
	local magmaGeysers: { { id: string, cell: CellPos, phaseOffset: number } } = {}
	local lavaBridges: { { id: string, cell: CellPos } } = {}
	local sweepingBlades: { { id: string, cell: CellPos, axis: "X" | "Z", phaseOffset: number } } = {}

	local function getAxisAt(idx: number): "X" | "Z"
		local p = fullPath[idx]
		local nxt = fullPath[math.min(pLen, idx + 1)]
		return if math.abs(nxt.col - p.col) > 0 then "Z" else "X"
	end

	for i, frac in ipairs({ 0.08, 0.20, 0.36, 0.52, 0.66, 0.79 }) do
		local pi = math.clamp(math.floor(pLen * frac), 3, pLen - 7)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			reserved[key(p.col, p.row)] = true
			table.insert(tripwires, { id = "Trip_" .. i, cell = p, axis = getAxisAt(pi) })
		end
	end

	for i, frac in ipairs({ 0.13, 0.29, 0.44, 0.61, 0.74 }) do
		local pi = math.clamp(math.floor(pLen * frac), 4, pLen - 7)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			reserved[key(p.col, p.row)] = true
			table.insert(magmaGeysers, { id = "Geyser_" .. i, cell = p, phaseOffset = (i - 1) * 0.9 })
		end
	end

	for i, frac in ipairs({ 0.17, 0.40, 0.57, 0.71 }) do
		local pi = math.clamp(math.floor(pLen * frac), 4, pLen - 7)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			reserved[key(p.col, p.row)] = true
			pitCells[key(p.col, p.row)] = true
			table.insert(lavaBridges, { id = "LavaBridge_" .. i, cell = p })
		end
	end

	for i, frac in ipairs({ 0.33, 0.69 }) do
		local pi = math.clamp(math.floor(pLen * frac), 4, pLen - 7)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			reserved[key(p.col, p.row)] = true
			table.insert(sweepingBlades, { id = "Blade_" .. i, cell = p, axis = getAxisAt(pi), phaseOffset = (i - 1) * 1.5 })
		end
	end

	-- 3 Patrolling Cannibals (straight axis-aligned 2-cell runs, avoiding reserved traps/pits) + 1 stationary decoy sailor
	local cannibalPatrols: { { id: string, name: string, waypoints: { CellPos } } } = {}
	for i, frac in ipairs({ 0.11, 0.38, 0.63 }) do
		local pi = math.clamp(math.floor(pLen * frac), 3, pLen - 8)
		local p = fullPath[pi]
		if not reserved[key(p.col, p.row)] then
			local p2 = fullPath[math.min(pLen - 7, pi + 1)]
			local p3 = fullPath[math.min(pLen - 7, pi + 2)]
			local endWp = if (p3.col == p.col or p3.row == p.row) and not reserved[key(p3.col, p3.row)] then p3 else p2
			if not reserved[key(endWp.col, endWp.row)] then
				reserved[key(p.col, p.row)] = true
				reserved[key(endWp.col, endWp.row)] = true
				table.insert(cannibalPatrols, {
					id = "Patrol_" .. i,
					name = "Ravenous Castaway",
					waypoints = { p, endWp },
				})
			end
		end
	end

	local decoySpawn: { { id: string, name: string, cell: CellPos, yawDeg: number } } = {}
	if #deadEnds > 0 then
		table.insert(decoySpawn, { id = "Castaway_Decoy", name = "Stranded Castaway", cell = deadEnds[1], yawDeg = 0 })
	end

	local layout: GeneratedLayout = {
		kind = "Volcano",
		seed = seed,
		cols = cols,
		rows = rows,
		grid = gridStr,
		entranceCell = ent,
		vaultCell = vault,
		gateDefs = gateDefs,
		truePath = fullPath,
		shortestPathLen = #fullPath,
		volcano = {
			ConduitCoreCell = coreCell,
			ConduitSegments = conduitSegments,
			DeadEndStubs = deadEndStubs,
			FinaleForkDoors = { Left = { col = 6, row = 2 }, Right = { col = 6, row = 4 } },
			FinaleLavaCells = { Left = { col = 5, row = 2 }, Right = { col = 5, row = 4 } },
			Tripwires = tripwires,
			MagmaGeysers = magmaGeysers,
			LavaBridges = lavaBridges,
			SweepingBlades = sweepingBlades,
			CannibalPatrols = cannibalPatrols,
			CannibalSpawns = decoySpawn,
			PitCells = pitCells,
		},
	}

	local ok = MazeGenerator.verifyLayout(layout)
	if not ok then return nil end
	return layout
end

function MazeGenerator.getMountainDailySeed(utcTimeSec: number?): number
	local t = utcTimeSec or os.time()
	local dayIdx = math.floor(t / 86400)
	return dayIdx * 7919 + 1337
end

function MazeGenerator.getVolcanoShiftSeed(shiftEpoch: number): number
	return math.max(1, shiftEpoch) * 104729 + 31337
end

function MazeGenerator.generate(kind: "Mountain" | "Volcano", seed: number): GeneratedLayout
	for attempt = 0, 64 do
		local trySeed = seed + attempt
		local layout = if kind == "Mountain" then tryBuildMountain(trySeed) else tryBuildVolcano(trySeed)
		if layout then
			return layout
		end
	end
	error("MazeGenerator.generate failed to produce verified layout for " .. kind .. " seed=" .. tostring(seed))
end

return MazeGenerator
