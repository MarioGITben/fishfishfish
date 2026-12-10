--!strict

-- Declarative Configuration for the Volcano Maze (StromboliSecretCavern, Hard Lv.30+ Endgame)
-- and Mountain Maze (SicilySecretMaze, Moderate Lv.12-20 Companion Dungeon).
-- Server-authoritative: trivia answers, crossword solutions, disentanglement geometry, and rewards
-- are validated exclusively on the server via MazeService.

export type GridCoord = { col: number, row: number }

export type TriviaQuestion = {
	id: string,
	prompt: string,
	correct: string,
	wrong: { string },
}

export type CrosswordWord = {
	id: string,
	word: string,
	row: number, -- 1-based within crossword grid
	col: number,
	dir: "Across" | "Down",
	clue: string,
}

export type CrosswordPreset = {
	id: string,
	rows: number,
	cols: number,
	words: { CrosswordWord },
}

export type DisentanglePreset = {
	id: string,
	title: string,
	-- Initial tangled node coordinates in normalized [0..1] canvas space
	nodes: { { x: number, y: number } },
	-- Pairs of 1-based node indices forming conduit lines
	edges: { { number } },
}

export type FutureRewardSpec = {
	coinsMin: number,
	coinsMax: number,
	pearlsMin: number,
	pearlsMax: number,
	potionId: string?,
	potionCount: number?,
	baitId: string?,
	baitCount: number?,
	firstClearRewardKind: ("Rod" | "Relic" | "Title" | "Custom")?,
	firstClearRewardId: string?,
	customPedestalModelId: string?,
}

local MazeConfig = {}

MazeConfig.CoopUnlockRadius = 45
MazeConfig.VolcanoShiftInterval = 3600 -- 60 minutes
MazeConfig.VolcanoShiftWarningSec = 30

-- 2D cell-center helper
function MazeConfig.cellToWorld(origin: Vector3, cellSize: number, col: number, row: number, yOffset: number?): Vector3
	return Vector3.new(
		origin.X + (col - 0.5) * cellSize,
		origin.Y + (yOffset or 0),
		origin.Z + (row - 0.5) * cellSize
	)
end

-- Pure 2D segment intersection test (excludes shared endpoints) for Conduit Disentanglement validation
local function orient(ax: number, ay: number, bx: number, by: number, cx: number, cy: number): number
	return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
end

function MazeConfig.segmentsIntersect(
	ax: number, ay: number, bx: number, by: number,
	cx: number, cy: number, dx: number, dy: number
): boolean
	local d1 = orient(ax, ay, bx, by, cx, cy)
	local d2 = orient(ax, ay, bx, by, dx, dy)
	local d3 = orient(cx, cy, dx, dy, ax, ay)
	local d4 = orient(cx, cy, dx, dy, bx, by)
	if ((d1 > 1e-6 and d2 < -1e-6) or (d1 < -1e-6 and d2 > 1e-6))
		and ((d3 > 1e-6 and d4 < -1e-6) or (d3 < -1e-6 and d4 > 1e-6)) then
		return true
	end
	return false
end

function MazeConfig.countEdgeCrossings(nodes: { { x: number, y: number } }, edges: { { number } }): number
	local crossings = 0
	for i = 1, #edges do
		local e1 = edges[i]
		local a1, b1 = e1[1], e1[2]
		local p1, p2 = nodes[a1], nodes[b1]
		if p1 and p2 then
			for j = i + 1, #edges do
				local e2 = edges[j]
				local a2, b2 = e2[1], e2[2]
				if a1 ~= a2 and a1 ~= b2 and b1 ~= a2 and b1 ~= b2 then
					local q1, q2 = nodes[a2], nodes[b2]
					if q1 and q2 and MazeConfig.segmentsIntersect(p1.x, p1.y, p2.x, p2.y, q1.x, q1.y, q2.x, q2.y) then
						crossings += 1
					end
				end
			end
		end
	end
	return crossings
end

-- ============================================================================
-- PART 1: VOLCANO MAZE (Hard Endgame Dungeon — StromboliSecretCavern)
-- ============================================================================
-- Legend:
--   '#' = Solid Basalt Wall
--   '.' = Open Floor (lower cavern Y)
--   '+' = Elevated Basalt Ledge (+2.2 studs with stair/ramp transitions)
--   'E' = South Entry (joins VolcanoEntryTunnel @ X=5640, Z=-5374)
--   'C' = Central Volcano Conduit Reactor (8, 8)
--   '1' = Gate 1 (Math Lock)
--   '2' = Gate 2 (Harbor Crossword)
--   '3' = Gate 3 (Conduit Disentanglement)
--   'T' = Finale Stage A: Tic-Tac-Toe Trial Room
--   'L' / 'R' = Finale Two-Door Choice (Hourly randomized Trap Lava vs True Path)
--   'Q' = Finale Stage B: 3-Question Worthiness 1-Way Door
--   'V' = Outer NW Corner Vault Room (Volcano Chest + Future Relic Pedestal + Waystone)
--   'A' = Stranded Castaway Cannibal Alcove
--   'W' = Tripwire Arrow Booby Trap Corridor

local VOLCANO_GRID: { string } = {
	"VV.Q...........",
	"VV.###.#.#.###.",
	"#.##.AL#R#.#A#.",
	"#....#.T.#.#.#.",
	"####.#3###.#.#.",
	"#.W..+.....#.#.",
	"#.##+#.###.###.",
	"#.#.+..C...+#W#",
	"#.#.+###+#.#.#.",
	"#1#......#2#.#.",
	"#.######.#.#.#.",
	"#....W.#.#...#.",
	"###.##.#.###.#.",
	"#A..#....W...#.",
	"#######E#######",
}

MazeConfig.Volcano = {
	id = "Volcano",
	displayName = "Stromboli Volcano Labyrinth",
	cols = 15,
	rows = 15,
	cellSize = 16,
	wallHeight = 14,
	origin = Vector3.new(5520, 8.6, -5614), -- North-West corner @ (5520, 8.6, -5614), South @ -5374
	entranceReturnCF = CFrame.new(5640, 11.0, -5004),
	vaultCell = { col = 1, row = 1 }, -- Outer NW corner (never center!)
	conduitCoreCell = { col = 8, row = 8 },
	grid = VOLCANO_GRID,

	StrictPerfectionAfterLastChance = false,
	EnableDynamicPersonalQuestion = true, -- Market Stall level only (never active Bounty fish)
	VaultCooldownSec = 900,
	TripwireTelegraphSec = 0.15,
	TripwireCooldownSec = 3.5,

	-- True-path conduit pipe waypoints segmented by gate stage (bright/pulsing -> surges on unlock!)
	ConduitSegments = {
		Stage0 = {
			{ col = 8, row = 8 }, { col = 8, row = 9 }, { col = 7, row = 9 }, { col = 6, row = 9 },
			{ col = 5, row = 9 }, { col = 4, row = 9 }, { col = 3, row = 9 }, { col = 2, row = 9 },
			{ col = 2, row = 10 },
		},
		Stage1 = {
			{ col = 2, row = 10 }, { col = 2, row = 9 }, { col = 2, row = 8 }, { col = 2, row = 7 },
			{ col = 2, row = 6 }, { col = 5, row = 6 }, { col = 5, row = 5 }, { col = 7, row = 5 },
		},
		Stage2 = {
			{ col = 10, row = 9 }, { col = 10, row = 8 }, { col = 10, row = 7 }, { col = 9, row = 7 },
			{ col = 8, row = 7 },
		},
		Stage3 = {
			{ col = 7, row = 5 }, { col = 6, row = 5 }, { col = 5, row = 5 }, { col = 4, row = 4 },
			{ col = 4, row = 1 },
		},
	},
	-- Fractured dead-end conduit stubs (dim/cracked — warn players off wrong branches)
	DeadEndStubs = {
		{ { col = 8, row = 14 }, { col = 10, row = 14 }, { col = 12, row = 14 } },
		{ { col = 12, row = 9 }, { col = 14, row = 9 }, { col = 14, row = 6 } },
		{ { col = 12, row = 3 }, { col = 14, row = 3 } },
	},

	GateDefs = {
		{ id = "Volcano_Math", label = "Basalt Math Lock", kind = "Math", cell = { col = 2, row = 10 }, stage = 1 },
		{ id = "Volcano_Crossword", label = "Harbor Cipher Lock", kind = "Crossword", cell = { col = 10, row = 10 }, stage = 2 },
		{ id = "Volcano_Untangle", label = "Conduit Alignment", kind = "Disentangle", cell = { col = 7, row = 5 }, stage = 3 },
		{ id = "Volcano_TTT", label = "Trial of the Two Doors", kind = "TicTacToe", cell = { col = 8, row = 4 }, stage = 4 },
		{ id = "Volcano_Worthiness", label = "Worthiness Seal", kind = "Worthiness", cell = { col = 4, row = 1 }, stage = 5 },
	},

	CannibalSpawns = {
		{ id = "Castaway_SW", name = "Stranded Castaway", cell = { col = 2, row = 14 }, yawDeg = 90 },
		{ id = "Castaway_NW", name = "Stranded Castaway", cell = { col = 6, row = 3 }, yawDeg = 180 },
		{ id = "Castaway_NE", name = "Stranded Castaway", cell = { col = 14, row = 3 }, yawDeg = -90 },
	},

	Tripwires = {
		{ id = "Trip_1", cell = { col = 4, row = 12 }, axis = "X" },
		{ id = "Trip_2", cell = { col = 10, row = 14 }, axis = "Z" },
		{ id = "Trip_3", cell = { col = 3, row = 6 }, axis = "X" },
		{ id = "Trip_4", cell = { col = 14, row = 8 }, axis = "Z" },
	},

	Rewards = {
		coinsMin = 65000,
		coinsMax = 120000,
		pearlsMin = 4,
		pearlsMax = 6,
		potionId = "MegaLuckPotion",
		potionCount = 2,
		firstClearRewardKind = nil,
		firstClearRewardId = nil,
		customPedestalModelId = nil,
	} :: FutureRewardSpec,

	-- Exact 10 Lv.30+ Harbor & Messina Lore Questions
	TriviaPool = {
		{
			id = "Q1_CanvasSack",
			prompt = "What was the exact name and cost of the very first bag upgrade you bought from the Harbor Quartermaster?",
			correct = "Canvas Sack ($200)",
			wrong = { "Burlap Pouch ($150)", "Sailor's Tote ($250)", "Harbor Pack ($100)" },
		},
		{
			id = "Q2_MessinaDir",
			prompt = "From the main Harbor, which direction do you sail to reach Messina Trading Co. headquarters at Capo Peloro?",
			correct = "Northeast",
			wrong = { "Northwest", "Southeast", "Southwest" },
		},
		{
			id = "Q3_MessinaCharterNpc",
			prompt = "Before you ever meet Director Lorenzo, which NPC at the Harbor East Dock officially starts your Messina Charter?",
			correct = "Captain Maris",
			wrong = { "Harbormaster Barnaby", "Old Angler Sal", "Keeper Elena" },
		},
		{
			id = "Q4_ExportBonus",
			prompt = "Once you advance to Contract 3 with Messina Trading Co., what permanent sell bonus does Director Lorenzo's Export Desk unlock?",
			correct = "+10%",
			wrong = { "+5%", "+15%", "+20%" },
		},
		{
			id = "Q5_CoralBayCount",
			prompt = "During Captain Maris's Coral Bay expedition, how many Coral Bay fish did you need to catch to finish the chapter?",
			correct = "8 fish",
			wrong = { "5 fish", "10 fish", "12 fish" },
		},
		{
			id = "Q6_MinPartnerBoat",
			prompt = "What is the minimum boat you must own to become an official Messina Company Partner under Director Lorenzo?",
			correct = "Trawler",
			wrong = { "Speedboat", "Fishing Sloop", "Solar Yacht" },
		},
		{
			id = "Q7_HarborLegendNpc",
			prompt = "Which NPC tasked you with both discovering 10 unique species in your Fish Index and earning the 'Harbor Legend' chapter at Level 30?",
			correct = "Old Angler Sal",
			wrong = { "Harbormaster Barnaby", "Captain Maris", "Explorer Sofia" },
		},
		{
			id = "Q8_OceanicBazaarStall",
			prompt = "To complete Harbormaster Barnaby's 'Oceanic Bazaar' chapter at Level 20, what level did your Market Stall have to reach?",
			correct = "Level 6",
			wrong = { "Level 4", "Level 5", "Level 7" },
		},
		{
			id = "Q9_StraitAndMythicCounts",
			prompt = "How many fish were required to complete 'Taming the Strait' for Keeper Elena, and how many for 'Enter the Mythic Zone' for Captain Maris?",
			correct = "5 and 5",
			wrong = { "3 and 5", "5 and 8", "8 and 5" },
		},
		{
			id = "Q10_DailyAndHotDemand",
			prompt = "How many total daily mission rounds must you complete in a single day to claim the Daily Mastery Bonus, and what bonus does Hot Market Demand pay?",
			correct = "12 rounds / +50%",
			wrong = { "9 rounds / +25%", "12 rounds / +25%", "15 rounds / +50%" },
		},
	} :: { TriviaQuestion },

	-- 3 Rotating Harbor Crossword Presets (strictly Run a Fishing Harbor words!)
	Crosswords = {
		{
			id = "CW_HarborCast",
			rows = 7,
			cols = 8,
			words = {
				{ id = "1A", word = "BARNABY", row = 2, col = 1, dir = "Across", clue = "Harbormaster who briefs new captains at Ch.1" },
				{ id = "2D", word = "MARIS", row = 1, col = 4, dir = "Down", clue = "East Dock Captain who leads Coral Bay & Messina Charter" },
				{ id = "3A", word = "PEARL", row = 4, col = 2, dir = "Across", clue = "Rare glowing currency used for upgrades & potions" },
				{ id = "4D", word = "SAL", row = 3, col = 6, dir = "Down", clue = "Old Angler who guides your Fish Index mastery" },
			},
		},
		{
			id = "CW_MessinaRun",
			rows = 7,
			cols = 8,
			words = {
				{ id = "1A", word = "MESSINA", row = 2, col = 1, dir = "Across", clue = "Northeastern trading strait across Charybdis" },
				{ id = "2D", word = "ELENA", row = 1, col = 2, dir = "Down", clue = "Torre Faro Keeper guarding the strait" },
				{ id = "3A", word = "TRAWLER", row = 4, col = 2, dir = "Across", clue = "Minimum boat required for Messina Partner status" },
				{ id = "4D", word = "STALL", row = 2, col = 3, dir = "Down", clue = "Your waterfront market stand that sells catches" },
			},
		},
		{
			id = "CW_AeolianQuest",
			rows = 8,
			cols = 8,
			words = {
				{ id = "1A", word = "AEOLIAN", row = 2, col = 1, dir = "Across", clue = "Volcanic island hiding relic chests & Stromboli" },
				{ id = "2D", word = "LORENZO", row = 1, col = 4, dir = "Down", clue = "Messina Trading Co. Director offering +10% Export" },
				{ id = "3A", word = "CORALBAY", row = 4, col = 1, dir = "Across", clue = "Tropical reef island unlocked with your first boat" },
				{ id = "4D", word = "BAIT", row = 4, col = 5, dir = "Down", clue = "Pier Worms & Golden Lure boosts per cast" },
			},
		},
	} :: { CrosswordPreset },

	-- 3 Rotating Conduit Disentanglement Planar Graphs (guaranteed >0 crossings initially, planar 0-crossing solution!)
	DisentanglePresets = {
		{
			id = "Conduit_Hex",
			title = "Volcano Reactor Ring",
			nodes = {
				{ x = 0.22, y = 0.24 },
				{ x = 0.78, y = 0.76 },
				{ x = 0.78, y = 0.24 },
				{ x = 0.22, y = 0.76 },
				{ x = 0.50, y = 0.16 },
				{ x = 0.50, y = 0.84 },
			},
			edges = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 1 }, { 1, 5 }, { 5, 3 }, { 2, 6 }, { 6, 4 } },
		},
		{
			id = "Conduit_Prism",
			title = "Caldera Magma Prism",
			nodes = {
				{ x = 0.18, y = 0.50 },
				{ x = 0.82, y = 0.50 },
				{ x = 0.36, y = 0.18 },
				{ x = 0.64, y = 0.82 },
				{ x = 0.64, y = 0.18 },
				{ x = 0.36, y = 0.82 },
			},
			edges = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 1 }, { 3, 5 }, { 4, 6 } },
		},
		{
			id = "Conduit_Cross",
			title = "Stromboli Core Junction",
			nodes = {
				{ x = 0.20, y = 0.22 },
				{ x = 0.20, y = 0.78 },
				{ x = 0.80, y = 0.78 },
				{ x = 0.80, y = 0.22 },
				{ x = 0.50, y = 0.42 },
				{ x = 0.50, y = 0.60 },
			},
			edges = { { 1, 3 }, { 3, 2 }, { 2, 4 }, { 4, 1 }, { 1, 5 }, { 5, 3 }, { 4, 6 }, { 6, 2 }, { 5, 6 } },
		},
	} :: { DisentanglePreset },
}

-- ============================================================================
-- PART 2: MOUNTAIN MAZE (Moderate Companion Dungeon — SicilySecretMaze)
-- ============================================================================
-- Legend:
--   '#' = Limestone / Pine Cliff Wall
--   '.' = Open Stone Corridor
--   'E' = South Entry (joins SicilyFramedEntrance @ X=3120, Z=-4387.4)
--   '1' = Gate 1 (1-Step Harbor Math Pad)
--   '2' = Gate 2 (Crystal Mirror Alignment)
--   'Q' = Gate 3 (Mini 1-Question Gate — Early Ch.1-5, 2 Retries)
--   'V' = Outer NE Corner Treasure Room (Mountain Chest + Future Relic Pedestal + Waystone)
--   'M' = Lost Mountaineer NPC Alcove
--   'G' = Periodic Wind-Gust Vent (non-lethal pushback delay)
--   'D' = Visible Pressure-Plate Dart Trap (pushes back to corridor start)
--   'I' = Slick Moss / Frost Patch (low-friction momentum slide)

local MOUNTAIN_GRID: { string } = {
	"#.###....VV",
	"#.....##QVV",
	"#2#.I.##.##",
	"#.#......##",
	"#.##.###M##",
	"#..G....D.#",
	"###.###.#.#",
	"#D..I...#.#",
	"#.#.###1#.#",
	"#.#..G....#",
	"#####E#####",
}

MazeConfig.Mountain = {
	id = "Mountain",
	displayName = "Capo Peloro Mountain Labyrinth",
	cols = 11,
	rows = 11,
	cellSize = 24,
	wallHeight = 14,
	origin = Vector3.new(2988, 6.0, -4651.4), -- South edge @ Z=-4387.4 aligned to SicilyFramedEntrance (X=3120)
	entranceReturnCF = CFrame.new(3120, 9.5, -4374),
	vaultCell = { col = 10, row = 1 }, -- Outer NE corner (never center!)
	grid = MOUNTAIN_GRID,

	VaultCooldownSec = 900,

	-- True-path swaying Sea-Crystal Lantern trail leading to NE Corner Treasure Room
	LanternTrail = {
		{ col = 6, row = 10 }, { col = 8, row = 10 }, { col = 8, row = 8 }, { col = 6, row = 8 },
		{ col = 4, row = 8 }, { col = 2, row = 8 }, { col = 2, row = 6 }, { col = 4, row = 6 },
		{ col = 6, row = 6 }, { col = 8, row = 6 }, { col = 8, row = 4 }, { col = 6, row = 4 },
		{ col = 4, row = 4 }, { col = 2, row = 4 }, { col = 2, row = 2 }, { col = 4, row = 2 },
		{ col = 6, row = 2 }, { col = 9, row = 2 },
	},

	GateDefs = {
		{ id = "Mountain_Math", label = "Alpine Math Pad", kind = "Math", cell = { col = 8, row = 9 }, stage = 1 },
		{ id = "Mountain_Mirrors", label = "Crystal Mirror Seal", kind = "Mirror", cell = { col = 2, row = 3 }, stage = 2 },
		{ id = "Mountain_Quiz", label = "Mountaineer's Check", kind = "MiniQuiz", cell = { col = 9, row = 2 }, stage = 3 },
	},

	Mountaineer = {
		id = "LostMountaineer",
		name = "Beppe the Mountaineer",
		cell = { col = 9, row = 5 },
		yawDeg = -90,
		greedyBacktrackCell = { col = 6, row = 6 },
	},

	WindVents = {
		{ id = "Wind_1", cell = { col = 6, row = 10 }, dir = Vector3.new(-1, 0, 0) },
		{ id = "Wind_2", cell = { col = 4, row = 6 }, dir = Vector3.new(0, 0, 1) },
	},

	DartPlates = {
		{ id = "Dart_1", cell = { col = 2, row = 8 }, pushBackCell = { col = 6, row = 8 } },
		{ id = "Dart_2", cell = { col = 9, row = 6 }, pushBackCell = { col = 6, row = 6 } },
	},

	FrostPatches = {
		{ id = "Frost_1", cell = { col = 5, row = 8 } },
		{ id = "Frost_2", cell = { col = 5, row = 3 } },
	},

	Rewards = {
		coinsMin = 15000,
		coinsMax = 25000,
		pearlsMin = 5,
		pearlsMax = 5,
		potionId = "LuckPotion",
		potionCount = 2,
		baitId = "GoldenLure",
		baitCount = 15,
		firstClearRewardKind = nil,
		firstClearRewardId = nil,
		customPedestalModelId = nil,
	} :: FutureRewardSpec,

	-- Early Harbor Story (Chapters 1-5) Mini-Quiz Pool
	MiniQuizPool = {
		{
			id = "M1_Ch1Npc",
			prompt = "Which NPC greets you in Chapter 1 for your Harbor Briefing & first Rod Upgrade?",
			correct = "Harbormaster Barnaby",
			wrong = { "Captain Maris", "Director Lorenzo", "Explorer Sofia" },
		},
		{
			id = "M2_Ch2Rare",
			prompt = "How many Rare or better fish did Old Angler Sal ask you to catch in Chapter 2?",
			correct = "3 fish",
			wrong = { "1 fish", "5 fish", "8 fish" },
		},
		{
			id = "M3_Ch3Stall",
			prompt = "In Chapter 3 ('Growing Harbor Market'), what level did your Market Stall need to reach?",
			correct = "Level 3",
			wrong = { "Level 2", "Level 5", "Level 6" },
		},
		{
			id = "M4_Ch4Boat",
			prompt = "Which Captain helps you set sail with your very first Boat in Chapter 4?",
			correct = "Captain Maris",
			wrong = { "Keeper Elena", "Old Angler Sal", "Harbormaster Barnaby" },
		},
		{
			id = "M5_Ch5Coral",
			prompt = "In Chapter 5, where did Captain Maris send you to catch 8 tropical reef fish?",
			correct = "Coral Bay Island",
			wrong = { "Mythic Zone", "Aeolian Island", "Messina Trench" },
		},
	} :: { TriviaQuestion },
}

function MazeConfig.buildDynamicStallQuestion(stallLevel: number?): TriviaQuestion
	local lvl = math.clamp(math.floor(tonumber(stallLevel) or 1), 1, 10)
	local candidates = {}
	for n = 1, 10 do
		if n ~= lvl then
			table.insert(candidates, n)
		end
	end
	local wrong = {}
	-- Deterministic pick of 3 distinct plausible levels close to lvl
	table.sort(candidates, function(a, b)
		return math.abs(a - lvl) < math.abs(b - lvl)
	end)
	for i = 1, 3 do
		table.insert(wrong, "Level " .. tostring(candidates[i]))
	end
	return {
		id = "Q11_DynamicStallLevel",
		prompt = "Personal Trial: What level is your Harbor Market Stall currently upgraded to?",
		correct = "Level " .. tostring(lvl),
		wrong = wrong,
	}
end

return MazeConfig
