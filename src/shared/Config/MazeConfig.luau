--!strict

-- Declarative Configuration for the Volcano Maze (StromboliSecretCavern, Hard Lv.30+ Endgame)
-- and Mountain Maze (SicilySecretMaze, Moderate Lv.12-20 Companion Dungeon).
-- Server-authoritative: trivia answers, crossword solutions, disentanglement geometry, and rewards
-- are validated exclusively on the server via MazeService.

local MazeGenerator = require(script.Parent.Parent.Util.MazeGenerator)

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
	requireMessinaComplete: boolean?,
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

local defaultVolcanoLayout = MazeGenerator.generate("Volcano", MazeGenerator.getVolcanoShiftSeed(1))
local vData = defaultVolcanoLayout.volcano :: MazeGenerator.VolcanoTrapLayout

MazeConfig.Volcano = {
	id = "Volcano",
	displayName = "Stromboli Volcano Labyrinth",
	cols = defaultVolcanoLayout.cols,
	rows = defaultVolcanoLayout.rows,
	cellSize = 14,
	wallHeight = 14,
	origin = Vector3.new(5521.0, 8.6, -5612.0),
	entranceReturnCF = CFrame.new(5640, 11.0, -5004),
	deathRespawnCF = CFrame.new(5640, 11.6, -5362),
	entranceCell = defaultVolcanoLayout.entranceCell,
	vaultCell = defaultVolcanoLayout.vaultCell,
	conduitCoreCell = vData.ConduitCoreCell,
	grid = defaultVolcanoLayout.grid,
	layout = defaultVolcanoLayout,

	StrictPerfectionAfterLastChance = false,
	EnableDynamicPersonalQuestion = true,
	VaultCooldownSec = 900,
	TripwireTelegraphSec = 0.18,
	TripwireCooldownSec = 3.5,
	GeyserPeriodSec = 4.6,
	GeyserTelegraphSec = 1.0,
	GeyserActiveSec = 1.4,
	BladePeriodSec = 3.2,
	LavaBridgeTelegraphSec = 0.45,

	ConduitSegments = vData.ConduitSegments,
	DeadEndStubs = vData.DeadEndStubs,
	GateDefs = defaultVolcanoLayout.gateDefs,
	CannibalSpawns = vData.CannibalSpawns,
	CannibalPatrols = vData.CannibalPatrols,
	Tripwires = vData.Tripwires,
	MagmaGeysers = vData.MagmaGeysers,
	LavaBridges = vData.LavaBridges,
	SweepingBlades = vData.SweepingBlades,
	FinaleForkDoors = vData.FinaleForkDoors,
	FinaleLavaCells = vData.FinaleLavaCells,
	PitCells = vData.PitCells,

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

local defaultMountainLayout = MazeGenerator.generate("Mountain", MazeGenerator.getMountainDailySeed())
local mData = defaultMountainLayout.mountain :: MazeGenerator.MountainTrapLayout

MazeConfig.Mountain = {
	id = "Mountain",
	displayName = "Capo Peloro Mountain Labyrinth",
	cols = defaultMountainLayout.cols,
	rows = defaultMountainLayout.rows,
	cellSize = 18,
	wallHeight = 14,
	origin = Vector3.new(2985.0, 6.0, -4657.4),
	entranceReturnCF = CFrame.new(3120, 8.8, -4370),
	deathRespawnCF = CFrame.new(3120, 8.8, -4370),
	entranceCell = defaultMountainLayout.entranceCell,
	vaultCell = defaultMountainLayout.vaultCell,
	grid = defaultMountainLayout.grid,
	layout = defaultMountainLayout,

	VaultCooldownSec = 900,
	BoulderPeriodSec = 5.5,
	IceCollapseTelegraphSec = 0.55,
	WindPeriodSec = 4.0,
	WindTelegraphSec = 0.8,

	LanternTrail = mData.LanternTrail,
	DecoyLanterns = mData.DecoyLanterns,
	GateDefs = defaultMountainLayout.gateDefs,
	Mountaineer = {
		id = "LostMountaineer",
		name = "Beppe the Mountaineer",
		cell = mData.MountaineerCell,
		yawDeg = mData.MountaineerYaw,
		greedyBacktrackCell = mData.GreedyBacktrackCell,
	},
	WindVents = mData.WindVents,
	DartPlates = mData.DartPlates,
	FrostPatches = mData.FrostPatches,
	IceCollapseTiles = mData.IceCollapseTiles,
	RollingBoulders = mData.RollingBoulders,
	DecoyChests = mData.DecoyChests,
	PitCells = mData.PitCells,

	Rewards = {
		coinsMin = 15000,
		coinsMax = 25000,
		pearlsMin = 5,
		pearlsMax = 5,
		potionId = "LuckPotion",
		potionCount = 2,
		baitId = "GoldenLure",
		baitCount = 15,
		firstClearRewardKind = "Rod",
		firstClearRewardId = "PoseidonRod",
		requireMessinaComplete = true,
		customPedestalModelId = "PoseidonRod",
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

function MazeConfig.applyLayout(kind: "Volcano" | "Mountain", layout: MazeGenerator.GeneratedLayout)
	if kind == "Volcano" and layout.volcano then
		local vd = layout.volcano
		MazeConfig.Volcano.cols = layout.cols
		MazeConfig.Volcano.rows = layout.rows
		MazeConfig.Volcano.entranceCell = layout.entranceCell
		MazeConfig.Volcano.vaultCell = layout.vaultCell
		MazeConfig.Volcano.conduitCoreCell = vd.ConduitCoreCell
		MazeConfig.Volcano.grid = layout.grid
		MazeConfig.Volcano.layout = layout
		MazeConfig.Volcano.ConduitSegments = vd.ConduitSegments
		MazeConfig.Volcano.DeadEndStubs = vd.DeadEndStubs
		MazeConfig.Volcano.GateDefs = layout.gateDefs
		MazeConfig.Volcano.CannibalSpawns = vd.CannibalSpawns
		MazeConfig.Volcano.CannibalPatrols = vd.CannibalPatrols
		MazeConfig.Volcano.Tripwires = vd.Tripwires
		MazeConfig.Volcano.MagmaGeysers = vd.MagmaGeysers
		MazeConfig.Volcano.LavaBridges = vd.LavaBridges
		MazeConfig.Volcano.SweepingBlades = vd.SweepingBlades
		MazeConfig.Volcano.FinaleForkDoors = vd.FinaleForkDoors
		MazeConfig.Volcano.FinaleLavaCells = vd.FinaleLavaCells
		MazeConfig.Volcano.PitCells = vd.PitCells
	elseif kind == "Mountain" and layout.mountain then
		local md = layout.mountain
		MazeConfig.Mountain.cols = layout.cols
		MazeConfig.Mountain.rows = layout.rows
		MazeConfig.Mountain.entranceCell = layout.entranceCell
		MazeConfig.Mountain.vaultCell = layout.vaultCell
		MazeConfig.Mountain.grid = layout.grid
		MazeConfig.Mountain.layout = layout
		MazeConfig.Mountain.LanternTrail = md.LanternTrail
		MazeConfig.Mountain.DecoyLanterns = md.DecoyLanterns
		MazeConfig.Mountain.GateDefs = layout.gateDefs
		MazeConfig.Mountain.Mountaineer.cell = md.MountaineerCell
		MazeConfig.Mountain.Mountaineer.yawDeg = md.MountaineerYaw
		MazeConfig.Mountain.Mountaineer.greedyBacktrackCell = md.GreedyBacktrackCell
		MazeConfig.Mountain.WindVents = md.WindVents
		MazeConfig.Mountain.DartPlates = md.DartPlates
		MazeConfig.Mountain.FrostPatches = md.FrostPatches
		MazeConfig.Mountain.IceCollapseTiles = md.IceCollapseTiles
		MazeConfig.Mountain.RollingBoulders = md.RollingBoulders
		MazeConfig.Mountain.DecoyChests = md.DecoyChests
		MazeConfig.Mountain.PitCells = md.PitCells
	end
end

function MazeConfig.detectMazeAtPos(pos: Vector3): ("Volcano" | "Mountain")?
	local v = MazeConfig.Volcano
	local vx0, vy0, vz0 = v.origin.X, v.origin.Y, v.origin.Z
	local vx1, vz1 = vx0 + v.cols * v.cellSize, vz0 + v.rows * v.cellSize
	if pos.X >= vx0 - 6 and pos.X <= vx1 + 6 and pos.Z >= vz0 - 6 and pos.Z <= vz1 + 28 and pos.Y >= vy0 - 14 and pos.Y <= vy0 + v.wallHeight + 10 then
		return "Volcano"
	end
	local m = MazeConfig.Mountain
	local mx0, my0, mz0 = m.origin.X, m.origin.Y, m.origin.Z
	local mx1, mz1 = mx0 + m.cols * m.cellSize, mz0 + m.rows * m.cellSize
	if pos.X >= mx0 - 6 and pos.X <= mx1 + 6 and pos.Z >= mz0 - 6 and pos.Z <= mz1 + 14 and pos.Y >= my0 - 14 and pos.Y <= my0 + m.wallHeight + 10 then
		return "Mountain"
	end
	return nil
end

return MazeConfig
