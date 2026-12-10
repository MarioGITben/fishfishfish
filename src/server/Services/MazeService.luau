--!strict

-- Server-Authoritative Dungeon Service for Volcano Maze & Mountain Maze:
-- • Manages 1-Hour Volcano Shift (3600s) with 30s warning, gate resets, puzzle rerolls & randomized Trap/True fork.
-- • Enforces Nearby Co-op Unlocks (45 studs) on shared puzzle gates while keeping Finale Worthiness & Vaults individual.
-- • Validates Math Locks, Harbor Crosswords, Conduit Disentanglement (0 crossings), Tic-Tac-Toe, Crystal Mirrors,
--   and the 3-Question Worthiness Gate (10-Q Lv.30+ pool + dynamic Market Stall level question, 1 Last Chance rule).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local MazeConfig = require(Shared.Config.MazeConfig)

local DataService = require(script.Parent.DataService)
local MazeBuilder = require(script.Parent.Parent.Util.MazeBuilder)
local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local MazeService = {}

local rng = Random.new()
local builtData: MazeBuilder.BuiltMazeData? = nil

-- Global 1-Hour Volcano Shift state
local volcanoShiftEpoch = 1
local nextShiftAt = os.clock() + MazeConfig.VolcanoShiftInterval
local shiftWarnedEpoch = 0
local lavaTrapSide: "Left" | "Right" = "Left"
local activeCrosswordIdx = 1
local activeUntangleIdx = 1

type ActiveQuiz = {
	mazeId: "Volcano" | "Mountain",
	gateId: string,
	questions: { { prompt: string, choices: { string }, correctIdx: number } },
	currentIdx: number,
	strikes: number,
	maxStrikes: number,
}

type PlayerMazeSession = {
	volcanoShiftEpoch: number,
	volcanoGates: { [string]: boolean },
	mountainGates: { [string]: boolean },
	passedOneWay: boolean,
	activeMath: { mazeId: string, gateId: string, answer: number }?,
	activeCrossword: { mazeId: string, gateId: string, presetIdx: number }?,
	activeUntangle: { mazeId: string, gateId: string, presetIdx: number }?,
	activeTtt: { board: { number }, gateId: string }?,
	activeMirrors: { gateId: string, angles: { number } }?,
	activeQuiz: ActiveQuiz?,
}

local sessions: { [Player]: PlayerMazeSession } = {}
local tripwireCooldowns: { [string]: number } = {}
local cannibalBusyUntil: { [string]: number } = {}
local lavaFloorCooldowns: { [string]: number } = {}
local dartPlateCooldowns: { [Player]: number } = {}

local function getSession(player: Player): PlayerMazeSession
	local s = sessions[player]
	if not s then
		s = {
			volcanoShiftEpoch = volcanoShiftEpoch,
			volcanoGates = {},
			mountainGates = {},
			passedOneWay = false,
		}
		sessions[player] = s
	elseif s.volcanoShiftEpoch ~= volcanoShiftEpoch then
		s.volcanoShiftEpoch = volcanoShiftEpoch
		s.volcanoGates = {}
		s.passedOneWay = false
		s.activeTtt = nil
		if s.activeQuiz and s.activeQuiz.mazeId == "Volcano" then
			s.activeQuiz = nil
		end
	end
	return s
end

local function syncSessionToClient(player: Player, surgeStage: string?)
	local s = getSession(player)
	Net.get("MazeStateSync"):FireClient(player, {
		volcanoShiftEpoch = s.volcanoShiftEpoch,
		nextShiftIn = math.max(0, math.floor(nextShiftAt - os.clock())),
		lavaTrapSide = lavaTrapSide,
		volcanoGates = s.volcanoGates,
		mountainGates = s.mountainGates,
		passedOneWay = s.passedOneWay,
		surgeStage = surgeStage,
	})
end

-- ============================================================================
-- PURE TESTABLE PUZZLE HELPERS
-- ============================================================================

local TTT_LINES = {
	{ 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 },
	{ 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 },
	{ 1, 5, 9 }, { 3, 5, 7 },
}

-- Returns 0 (ongoing), 1 (player win), 2 (AI win), 3 (draw)
function MazeService.evaluateTttBoard(board: { number }): number
	for _, line in ipairs(TTT_LINES) do
		local a, b, c = board[line[1]], board[line[2]], board[line[3]]
		if a ~= 0 and a == b and b == c then
			return a
		end
	end
	for i = 1, 9 do
		if board[i] == 0 then
			return 0
		end
	end
	return 3
end

function MazeService.pickTttAiMove(board: { number }, rand: Random?): number?
	local r = rand or rng
	-- 1. Win if possible
	for i = 1, 9 do
		if board[i] == 0 then
			board[i] = 2
			local w = MazeService.evaluateTttBoard(board)
			board[i] = 0
			if w == 2 then return i end
		end
	end
	-- 2. Block immediate player win 70% of the time (smart but beatable!)
	if r:NextNumber() < 0.72 then
		for i = 1, 9 do
			if board[i] == 0 then
				board[i] = 1
				local w = MazeService.evaluateTttBoard(board)
				board[i] = 0
				if w == 1 then return i end
			end
		end
	end
	-- 3. Center or random open cell
	if board[5] == 0 and r:NextNumber() < 0.6 then
		return 5
	end
	local open = {}
	for i = 1, 9 do
		if board[i] == 0 then table.insert(open, i) end
	end
	if #open == 0 then return nil end
	return open[r:NextInteger(1, #open)]
end

-- Mountain Crystal Mirror Alignment: target angles { 45, 135, 45 } (mod 180) bounce Sun -> Sensor
function MazeService.computeMirrorBeamHitsSensor(angles: { number }): boolean
	if #angles < 3 then return false end
	local a1 = ((math.floor(angles[1] or 0) % 180) + 180) % 180
	local a2 = ((math.floor(angles[2] or 0) % 180) + 180) % 180
	local a3 = ((math.floor(angles[3] or 0) % 180) + 180) % 180
	return (a1 == 45) and (a2 == 135) and (a3 == 45)
end

function MazeService.prepareQuizSet(
	pool: { MazeConfig.TriviaQuestion },
	count: number,
	stallLevel: number?,
	includeDynamicStall: boolean?,
	rand: Random?
): { { prompt: string, choices: { string }, correctIdx: number } }
	local r = rand or rng
	local candidates: { MazeConfig.TriviaQuestion } = {}
	for _, q in ipairs(pool) do
		table.insert(candidates, q)
	end
	if includeDynamicStall and stallLevel then
		table.insert(candidates, MazeConfig.buildDynamicStallQuestion(stallLevel))
	end
	for i = #candidates, 2, -1 do
		local j = r:NextInteger(1, i)
		candidates[i], candidates[j] = candidates[j], candidates[i]
	end

	local out = {}
	for i = 1, math.min(count, #candidates) do
		local q = candidates[i]
		local allChoices = { q.correct }
		for _, w in ipairs(q.wrong) do
			table.insert(allChoices, w)
		end
		for a = #allChoices, 2, -1 do
			local b = r:NextInteger(1, a)
			allChoices[a], allChoices[b] = allChoices[b], allChoices[a]
		end
		local correctIdx = 1
		for idx, txt in ipairs(allChoices) do
			if txt == q.correct then
				correctIdx = idx
				break
			end
		end
		table.insert(out, {
			prompt = q.prompt,
			choices = allChoices,
			correctIdx = correctIdx,
		})
	end
	return out
end

-- ============================================================================
-- DEATH VFX & RESPAWN / CO-OP GATE UNLOCKS
-- ============================================================================

local function triggerVolcanoDeath(player: Player, deathPos: Vector3, reason: string)
	local s = getSession(player)
	s.activeMath = nil
	s.activeCrossword = nil
	s.activeUntangle = nil
	s.activeTtt = nil
	s.activeQuiz = nil

	-- Broadcast Floating Skull Ghost VFX to nearby clients
	Net.fireNear("MazeDeathVfx", deathPos, 180, {
		pos = deathPos,
		reason = reason,
		victimUserId = player.UserId,
	}, player)

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.Anchored = true
	end

	task.delay(1.8, function()
		if not player.Parent then return end
		local c = player.Character
		local root = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root then
			root.Anchored = false
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if c and (not hum or hum.Health > 0) then
			c:PivotTo(MazeConfig.Volcano.entranceReturnCF)
		end
		syncSessionToClient(player)
	end)
end

local function unlockGateForPlayerAndCoop(solver: Player, mazeId: "Volcano" | "Mountain", gateId: string, gatePos: Vector3, surgeStage: string?, allowCoop: boolean)
	local solverSess = getSession(solver)
	if mazeId == "Volcano" then
		solverSess.volcanoGates[gateId] = true
	else
		solverSess.mountainGates[gateId] = true
	end
	syncSessionToClient(solver, surgeStage)

	if not allowCoop then
		return
	end
	local radius = MazeConfig.CoopUnlockRadius or 45
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= solver then
			local oChar = other.Character
			local oHrp = if oChar then oChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if oHrp and (oHrp.Position - gatePos).Magnitude <= radius then
				local oSess = getSession(other)
				if mazeId == "Volcano" then
					oSess.volcanoGates[gateId] = true
				else
					oSess.mountainGates[gateId] = true
				end
				syncSessionToClient(other, surgeStage)
				Net.get("MazePuzzleFeedback"):FireClient(other, {
					ok = true,
					coop = true,
					message = "⚡ Nearby teammate unlocked " .. gateId .. "!",
				})
			end
		end
	end
end

-- ============================================================================
-- PUZZLE OPEN & SUBMISSION HANDLERS
-- ============================================================================

local function openGatePuzzle(player: Player, mazeId: "Volcano" | "Mountain", gateId: string)
	local s = getSession(player)
	local unlocked = if mazeId == "Volcano" then s.volcanoGates[gateId] else s.mountainGates[gateId]
	if unlocked then
		syncSessionToClient(player)
		return
	end

	if gateId == "Volcano_Math" then
		local a = rng:NextInteger(6, 14)
		local b = rng:NextInteger(3, 8)
		local c = rng:NextInteger(5, 18)
		local ans = a * b + c
		s.activeMath = { mazeId = mazeId, gateId = gateId, answer = ans }
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "Math",
			mazeId = mazeId,
			gateId = gateId,
			title = "BASALT MATH LOCK",
			equation = string.format("(%d × %d) + %d = ?", a, b, c),
		})
	elseif gateId == "Mountain_Math" then
		local qty = rng:NextInteger(3, 7)
		local price = rng:NextInteger(12, 24)
		local ans = qty * price
		s.activeMath = { mazeId = mazeId, gateId = gateId, answer = ans }
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "Math",
			mazeId = mazeId,
			gateId = gateId,
			title = "ALPINE MATH PAD",
			equation = string.format("%d Harbor Fish × $%d = ?", qty, price),
		})
	elseif gateId == "Volcano_Crossword" then
		local preset = MazeConfig.Volcano.Crosswords[activeCrosswordIdx] or MazeConfig.Volcano.Crosswords[1]
		s.activeCrossword = { mazeId = mazeId, gateId = gateId, presetIdx = activeCrosswordIdx }
		local clientWords = {}
		for _, w in ipairs(preset.words) do
			table.insert(clientWords, {
				id = w.id,
				len = #w.word,
				row = w.row,
				col = w.col,
				dir = w.dir,
				clue = w.clue,
			})
		end
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "Crossword",
			mazeId = mazeId,
			gateId = gateId,
			rows = preset.rows,
			cols = preset.cols,
			words = clientWords,
		})
	elseif gateId == "Volcano_Untangle" then
		local preset = MazeConfig.Volcano.DisentanglePresets[activeUntangleIdx] or MazeConfig.Volcano.DisentanglePresets[1]
		s.activeUntangle = { mazeId = mazeId, gateId = gateId, presetIdx = activeUntangleIdx }
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "Disentangle",
			mazeId = mazeId,
			gateId = gateId,
			title = preset.title,
			nodes = preset.nodes,
			edges = preset.edges,
		})
	elseif gateId == "Volcano_TTT" then
		local board = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
		s.activeTtt = { board = board, gateId = gateId }
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "TicTacToe",
			mazeId = mazeId,
			gateId = gateId,
			board = board,
			status = "Your turn (X) — defeat the Caldera Rune!",
		})
	elseif gateId == "Volcano_Worthiness" then
		local data = DataService.get(player)
		local stallLvl = if data then data.customerLevel else 1
		local qList = MazeService.prepareQuizSet(
			MazeConfig.Volcano.TriviaPool,
			3,
			stallLvl,
			MazeConfig.Volcano.EnableDynamicPersonalQuestion,
			rng
		)
		s.activeQuiz = {
			mazeId = "Volcano",
			gateId = gateId,
			questions = qList,
			currentIdx = 1,
			strikes = 0,
			maxStrikes = if MazeConfig.Volcano.StrictPerfectionAfterLastChance then 1 else 2,
		}
		local firstQ = qList[1]
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "Quiz",
			mazeId = "Volcano",
			gateId = gateId,
			qNum = 1,
			qTotal = #qList,
			strikes = 0,
			prompt = firstQ.prompt,
			choices = firstQ.choices,
		})
	elseif gateId == "Mountain_Mirrors" then
		local initAngles = { 0, 45, 90 }
		s.activeMirrors = { gateId = gateId, angles = initAngles }
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "Mirror",
			mazeId = "Mountain",
			gateId = gateId,
			angles = initAngles,
		})
	elseif gateId == "Mountain_Quiz" then
		local qList = MazeService.prepareQuizSet(MazeConfig.Mountain.MiniQuizPool, 1, nil, false, rng)
		s.activeQuiz = {
			mazeId = "Mountain",
			gateId = gateId,
			questions = qList,
			currentIdx = 1,
			strikes = 0,
			maxStrikes = 2,
		}
		local firstQ = qList[1]
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "Quiz",
			mazeId = "Mountain",
			gateId = gateId,
			qNum = 1,
			qTotal = 1,
			strikes = 0,
			prompt = firstQ.prompt,
			choices = firstQ.choices,
		})
	end
end

local function handlePuzzleSubmit(player: Player, payload: any)
	if not RateLimiter.allow(player, "MazeSubmitPuzzle", 0.35) then return end
	if type(payload) ~= "table" then return end
	local s = getSession(player)
	local bd = builtData
	if not bd then return end

	if payload.kind == "Math" and s.activeMath then
		local guess = tonumber(payload.answer)
		local door = bd.doorsByGateId[s.activeMath.gateId]
		if guess and math.floor(guess) == s.activeMath.answer and door then
			local mId = s.activeMath.mazeId :: "Volcano" | "Mountain"
			local gId = s.activeMath.gateId
			local stage = if gId == "Volcano_Math" then "Stage1" else nil
			s.activeMath = nil
			unlockGateForPlayerAndCoop(player, mId, gId, door.closedCF.Position, stage, true)
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = true, closeModal = true, message = "Conduit lock unsealed!" })
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = "Incorrect calculation — try again!" })
		end
	elseif payload.kind == "Crossword" and s.activeCrossword and type(payload.answers) == "table" then
		local preset = MazeConfig.Volcano.Crosswords[s.activeCrossword.presetIdx]
		local door = bd.doorsByGateId[s.activeCrossword.gateId]
		if not preset or not door then return end
		local allRight = true
		for _, w in ipairs(preset.words) do
			local sub = string.upper(string.gsub(tostring(payload.answers[w.id] or ""), "%s+", ""))
			if sub ~= w.word then
				allRight = false
				break
			end
		end
		if allRight then
			local gId = s.activeCrossword.gateId
			s.activeCrossword = nil
			unlockGateForPlayerAndCoop(player, "Volcano", gId, door.closedCF.Position, "Stage2", true)
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = true, closeModal = true, message = "Harbor Cipher unlocked!" })
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = "Some crossword letters don't match yet!" })
		end
	elseif payload.kind == "Disentangle" and s.activeUntangle and type(payload.nodes) == "table" then
		local preset = MazeConfig.Volcano.DisentanglePresets[s.activeUntangle.presetIdx]
		local door = bd.doorsByGateId[s.activeUntangle.gateId]
		if not preset or not door then return end
		local cleanNodes: { { x: number, y: number } } = {}
		for i = 1, #preset.nodes do
			local np = payload.nodes[i]
			if type(np) ~= "table" then return end
			table.insert(cleanNodes, {
				x = math.clamp(tonumber(np.x) or 0.5, 0.05, 0.95),
				y = math.clamp(tonumber(np.y) or 0.5, 0.05, 0.95),
			})
		end
		local crossings = MazeConfig.countEdgeCrossings(cleanNodes, preset.edges)
		if crossings == 0 then
			local gId = s.activeUntangle.gateId
			s.activeUntangle = nil
			unlockGateForPlayerAndCoop(player, "Volcano", gId, door.closedCF.Position, "Stage3", true)
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = true, closeModal = true, message = "Conduit power untangled!" })
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = string.format("%d conduit crossings remain!", crossings) })
		end
	elseif payload.kind == "Mirror" and s.activeMirrors and type(payload.angles) == "table" then
		local door = bd.doorsByGateId[s.activeMirrors.gateId]
		if not door then return end
		local cleanAngles = {
			tonumber(payload.angles[1]) or 0,
			tonumber(payload.angles[2]) or 0,
			tonumber(payload.angles[3]) or 0,
		}
		if MazeService.computeMirrorBeamHitsSensor(cleanAngles) then
			local gId = s.activeMirrors.gateId
			s.activeMirrors = nil
			unlockGateForPlayerAndCoop(player, "Mountain", gId, door.closedCF.Position, nil, true)
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = true, closeModal = true, message = "Sunlight crystal aligned!" })
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = "The light beam missed the crystal sensor!" })
		end
	end
end

local function handleQuizSubmit(player: Player, choiceIdx: any)
	if not RateLimiter.allow(player, "MazeSubmitQuiz", 0.35) then return end
	local s = getSession(player)
	local qz = s.activeQuiz
	if not qz or type(choiceIdx) ~= "number" then return end
	local q = qz.questions[qz.currentIdx]
	if not q then return end

	if math.floor(choiceIdx) == q.correctIdx then
		if qz.currentIdx >= #qz.questions then
			local mazeId = qz.mazeId
			local gateId = qz.gateId
			s.activeQuiz = nil
			local bd = builtData
			local door = if bd then bd.doorsByGateId[gateId] else nil
			local pos = if door then door.closedCF.Position else Vector3.zero
			-- Strictly individual finale! (allowCoop = false)
			unlockGateForPlayerAndCoop(player, mazeId, gateId, pos, nil, false)
			Net.get("MazePuzzleFeedback"):FireClient(player, {
				ok = true,
				closeModal = true,
				worthy = true,
				message = if mazeId == "Volcano" then "WORTHY! The 1-Way Obsidian Seal opens!" else "Correct! The Mountain Vault opens!",
			})
		else
			qz.currentIdx += 1
			local nextQ = qz.questions[qz.currentIdx]
			Net.get("MazeOpenPuzzle"):FireClient(player, {
				kind = "Quiz",
				mazeId = qz.mazeId,
				gateId = qz.gateId,
				qNum = qz.currentIdx,
				qTotal = #qz.questions,
				strikes = qz.strikes,
				prompt = nextQ.prompt,
				choices = nextQ.choices,
			})
		end
	else
		qz.strikes += 1
		if qz.strikes >= qz.maxStrikes then
			local mazeId = qz.mazeId
			s.activeQuiz = nil
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, closeModal = true, message = "Trial failed!" })
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if mazeId == "Volcano" then
				triggerVolcanoDeath(player, if hrp then hrp.Position else Vector3.new(5568, 12, -5606), "Unworthy")
			else
				-- Mountain non-lethal: warp 1 room back!
				if char then
					local backPos = MazeConfig.cellToWorld(MazeConfig.Mountain.origin, MazeConfig.Mountain.cellSize, 6, 2, 3.0)
					char:PivotTo(CFrame.new(backPos))
				end
			end
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, {
				ok = false,
				lastChance = true,
				strikes = qz.strikes,
				message = if qz.mazeId == "Volcano" then "One final chance remains..." else "Not quite! Try once more.",
			})
		end
	end
end

local function handleTttMove(player: Player, cellIdx: any)
	if not RateLimiter.allow(player, "MazeTicTacToeMove", 0.25) then return end
	local s = getSession(player)
	local ttt = s.activeTtt
	if not ttt or type(cellIdx) ~= "number" then return end
	local idx = math.floor(cellIdx)
	if idx < 1 or idx > 9 or ttt.board[idx] ~= 0 then return end

	ttt.board[idx] = 1
	local res = MazeService.evaluateTttBoard(ttt.board)
	if res == 0 then
		local aiIdx = MazeService.pickTttAiMove(ttt.board, rng)
		if aiIdx then
			ttt.board[aiIdx] = 2
		end
		res = MazeService.evaluateTttBoard(ttt.board)
	end

	if res == 1 then
		local gId = ttt.gateId
		s.activeTtt = nil
		local bd = builtData
		local door = if bd then bd.doorsByGateId[gId] else nil
		local pos = if door then door.closedCF.Position else Vector3.zero
		unlockGateForPlayerAndCoop(player, "Volcano", gId, pos, nil, true)
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "TicTacToe",
			mazeId = "Volcano",
			gateId = gId,
			board = ttt.board,
			done = true,
			status = "VICTORY! Choose your door — follow the faint conduit glow!",
		})
	elseif res == 2 or res == 3 then
		-- Reset board cleanly for immediate rematch
		ttt.board = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "TicTacToe",
			mazeId = "Volcano",
			gateId = ttt.gateId,
			board = ttt.board,
			status = if res == 2 then "Caldera Rune won — board reset!" else "Draw — board reset!",
		})
	else
		Net.get("MazeOpenPuzzle"):FireClient(player, {
			kind = "TicTacToe",
			mazeId = "Volcano",
			gateId = ttt.gateId,
			board = ttt.board,
			status = "Your turn (X)",
		})
	end
end

-- ============================================================================
-- VAULT CLAIMS (FUTURE-PROOF)
-- ============================================================================

local function handleClaimVault(player: Player, mazeId: any)
	if not RateLimiter.allow(player, "MazeClaimVault", 1.0) then return end
	if mazeId ~= "Volcano" and mazeId ~= "Mountain" then return end
	local data = DataService.get(player)
	if not data then return end
	local s = getSession(player)

	if mazeId == "Volcano" then
		if not s.volcanoGates.Volcano_Worthiness then
			Net.get("ActionError"):FireClient(player, { code = "MazeLocked", message = "Pass the Worthiness Trial first!" })
			return
		end
		local now = os.time()
		local rem = (MazeConfig.Volcano.VaultCooldownSec or 900) - (now - (data.lastVolcanoMazeClaim or 0))
		if rem > 0 then
			Net.get("ActionError"):FireClient(player, { code = "MazeCooldown", message = string.format("Volcano Vault recharges in %d min!", math.ceil(rem / 60)) })
			return
		end
		data.lastVolcanoMazeClaim = now
		data.volcanoMazeClears = (data.volcanoMazeClears or 0) + 1
		local rSpec = MazeConfig.Volcano.Rewards
		local coins = rng:NextInteger(rSpec.coinsMin, rSpec.coinsMax)
		local pearls = rng:NextInteger(rSpec.pearlsMin, rSpec.pearlsMax)
		DataService.addMoney(player, coins)
		DataService.addPearls(player, pearls)
		if rSpec.potionId and (rSpec.potionCount or 0) > 0 then
			data.potions = data.potions or {}
			data.potions[rSpec.potionId] = (data.potions[rSpec.potionId] or 0) + (rSpec.potionCount or 1)
		end
		-- Future-proof first-clear drop-in hook
		data.mazeFirstClearClaimed = data.mazeFirstClearClaimed or {}
		if not data.mazeFirstClearClaimed.Volcano and rSpec.firstClearRewardKind and rSpec.firstClearRewardId then
			data.mazeFirstClearClaimed.Volcano = true
			if rSpec.firstClearRewardKind == "Rod" then
				data.rods[rSpec.firstClearRewardId] = true
			elseif rSpec.firstClearRewardKind == "Relic" then
				data.mazeRelics = data.mazeRelics or {}
				data.mazeRelics[rSpec.firstClearRewardId] = true
			end
		end
		data.storyQuestProgress = data.storyQuestProgress or {}
		data.storyQuestProgress.Story_AncientVault = 1
		DataService.syncClient(player)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Treasure",
			itemId = "VolcanoVault",
			displayName = string.format("🔥 Volcano Grand Vault! +$%d + %d Pearls!", coins, pearls),
		})
	else
		if not s.mountainGates.Mountain_Quiz then
			Net.get("ActionError"):FireClient(player, { code = "MazeLocked", message = "Solve the Mountaineer's Check first!" })
			return
		end
		local now = os.time()
		local rem = (MazeConfig.Mountain.VaultCooldownSec or 900) - (now - (data.lastMountainMazeClaim or 0))
		if rem > 0 then
			Net.get("ActionError"):FireClient(player, { code = "MazeCooldown", message = string.format("Mountain Vault recharges in %d min!", math.ceil(rem / 60)) })
			return
		end
		data.lastMountainMazeClaim = now
		data.mountainMazeClears = (data.mountainMazeClears or 0) + 1
		local rSpec = MazeConfig.Mountain.Rewards
		local coins = rng:NextInteger(rSpec.coinsMin, rSpec.coinsMax)
		local pearls = rng:NextInteger(rSpec.pearlsMin, rSpec.pearlsMax)
		DataService.addMoney(player, coins)
		DataService.addPearls(player, pearls)
		if rSpec.potionId and (rSpec.potionCount or 0) > 0 then
			data.potions = data.potions or {}
			data.potions[rSpec.potionId] = (data.potions[rSpec.potionId] or 0) + (rSpec.potionCount or 1)
		end
		if rSpec.baitId and (rSpec.baitCount or 0) > 0 then
			data.bait = data.bait or {}
			data.bait[rSpec.baitId] = (data.bait[rSpec.baitId] or 0) + (rSpec.baitCount or 1)
		end
		data.mazeFirstClearClaimed = data.mazeFirstClearClaimed or {}
		if not data.mazeFirstClearClaimed.Mountain and rSpec.firstClearRewardKind and rSpec.firstClearRewardId then
			data.mazeFirstClearClaimed.Mountain = true
			if rSpec.firstClearRewardKind == "Relic" then
				data.mazeRelics = data.mazeRelics or {}
				data.mazeRelics[rSpec.firstClearRewardId] = true
			end
		end
		DataService.syncClient(player)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Treasure",
			itemId = "MountainVault",
			displayName = string.format("⛰️ Mountain Treasure! +$%d + %d Pearls!", coins, pearls),
		})
	end
end

-- ============================================================================
-- SHIFT CYCLE & INITIALIZATION
-- ============================================================================

local function applyVolcanoShift()
	volcanoShiftEpoch += 1
	nextShiftAt = os.clock() + MazeConfig.VolcanoShiftInterval
	lavaTrapSide = if rng:NextInteger(1, 2) == 1 then "Left" else "Right"
	activeCrosswordIdx = rng:NextInteger(1, #MazeConfig.Volcano.Crosswords)
	activeUntangleIdx = rng:NextInteger(1, #MazeConfig.Volcano.DisentanglePresets)
	workspace:SetAttribute("VolcanoTrueForkSide", if lavaTrapSide == "Left" then "Right" else "Left")
	workspace:SetAttribute("VolcanoShiftEpoch", volcanoShiftEpoch)
	for _, plr in ipairs(Players:GetPlayers()) do
		syncSessionToClient(plr)
	end
end

function MazeService.Init()
	Net.get("MazeInteract").OnServerEvent:Connect(function(player, mazeId, gateId)
		if (mazeId == "Volcano" or mazeId == "Mountain") and type(gateId) == "string" then
			openGatePuzzle(player, mazeId, gateId)
		end
	end)
	Net.get("MazeSubmitPuzzle").OnServerEvent:Connect(handlePuzzleSubmit)
	Net.get("MazeSubmitQuiz").OnServerEvent:Connect(handleQuizSubmit)
	Net.get("MazeTicTacToeMove").OnServerEvent:Connect(handleTttMove)
	Net.get("MazeClaimVault").OnServerEvent:Connect(handleClaimVault)

	Net.get("MazeWaystoneReturn").OnServerEvent:Connect(function(player, mazeId)
		if not RateLimiter.allow(player, "MazeWaystoneReturn", 1.0) then return end
		local char = player.Character
		if not char then return end
		local s = getSession(player)
		s.activeQuiz = nil
		s.activeTtt = nil
		if mazeId == "Volcano" then
			char:PivotTo(MazeConfig.Volcano.entranceReturnCF)
		elseif mazeId == "Mountain" then
			char:PivotTo(MazeConfig.Mountain.entranceReturnCF)
		end
		syncSessionToClient(player)
	end)

	Net.get("MazeMountaineerChoice").OnServerEvent:Connect(function(player, choice)
		if not RateLimiter.allow(player, "MazeMountaineerChoice", 0.5) then return end
		if choice == "Greedy" then
			local char = player.Character
			if char then
				local c = MazeConfig.Mountain.Mountaineer.greedyBacktrackCell
				local backPos = MazeConfig.cellToWorld(MazeConfig.Mountain.origin, MazeConfig.Mountain.cellSize, c.col, c.row, 3.0)
				char:PivotTo(CFrame.new(backPos))
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
			if hum then
				hum.Died:Connect(function()
					local s = sessions[player]
					if s then
						s.activeMath = nil
						s.activeCrossword = nil
						s.activeUntangle = nil
						s.activeTtt = nil
						s.activeQuiz = nil
					end
				end)
			end
			syncSessionToClient(player)
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
		dartPlateCooldowns[player] = nil
	end)
end

function MazeService.Start()
	local bd = MazeBuilder.buildAll()
	builtData = bd
	applyVolcanoShift()

	-- Wire all Puzzle Gate Prompts
	for _, door in pairs(bd.doorsByGateId) do
		door.prompt.Triggered:Connect(function(player)
			openGatePuzzle(player, door.mazeId :: "Volcano" | "Mountain", door.gateId)
		end)
	end

	-- Wire Vault Prompts
	if bd.volcanoFolder then
		local vp = bd.volcanoFolder:FindFirstChild("VolcanoVaultPrompt", true)
		if vp and vp:IsA("ProximityPrompt") then
			vp.Triggered:Connect(function(player) handleClaimVault(player, "Volcano") end)
		end
	end
	if bd.mountainFolder then
		local mp = bd.mountainFolder:FindFirstChild("MountainVaultPrompt", true)
		if mp and mp:IsA("ProximityPrompt") then
			mp.Triggered:Connect(function(player) handleClaimVault(player, "Mountain") end)
		end
	end

	-- Wire Tripwire Arrow Booby Traps (jumpable, 0.15s telegraph -> dart volley -> lethal hit)
	for _, tw in ipairs(bd.tripwires) do
		tw.sensor.Touched:Connect(function(hit)
			local char = hit.Parent
			local plr = if char then Players:GetPlayerFromCharacter(char) else nil
			if not plr then return end
			local nowT = os.clock()
			if (tripwireCooldowns[tw.id] or 0) > nowT then return end
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hrp or hrp.Position.Y > (tw.originCF.Position.Y + 2.4) then
				return -- Jumped cleanly over tripwire!
			end
			tripwireCooldowns[tw.id] = nowT + MazeConfig.Volcano.TripwireCooldownSec
			Net.fireNear("MazeTrapTriggered", tw.originCF.Position, 120, {
				kind = "Tripwire",
				cf = tw.originCF,
				width = tw.corridorWidth,
			}, plr)
			task.delay(MazeConfig.Volcano.TripwireTelegraphSec, function()
				if not plr.Parent or not plr.Character then return end
				local h2 = plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if h2 and (h2.Position - tw.originCF.Position).Magnitude <= 10.5 then
					triggerVolcanoDeath(plr, h2.Position, "Tripwire")
				end
			end)
		end)
	end

	-- Wire Stranded Castaway Cannibal NPCs
	for _, npc in ipairs(bd.cannibals) do
		npc.prompt.Triggered:Connect(function(player)
			local nowT = os.clock()
			if (cannibalBusyUntil[npc.id] or 0) > nowT then return end
			cannibalBusyUntil[npc.id] = nowT + 2.4
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if not hrp then return end
			Net.fireNear("MazeNpcEvent", npc.spawnCF.Position, 140, {
				kind = "CannibalAttack",
				npcModel = npc.model,
				spawnCF = npc.spawnCF,
				targetPos = hrp.Position,
				bubble = "Human... human... eat... EAT!",
			}, player)
			task.delay(0.65, function()
				if player.Parent and player.Character then
					local h2 = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if h2 and (h2.Position - npc.spawnCF.Position).Magnitude <= 22 then
						triggerVolcanoDeath(player, h2.Position, "Cannibal")
					end
				end
				npc.model:PivotTo(npc.spawnCF * CFrame.new(0, 3, 0))
			end)
		end)
	end

	-- Wire Lava Pit Collapse Tiles (active only on current hour's lavaTrapSide!)
	local function wireLavaTiles(tiles: { BasePart }, side: "Left" | "Right")
		for _, tile in ipairs(tiles) do
			tile.Touched:Connect(function(hit)
				if lavaTrapSide ~= side then return end
				local char = hit.Parent
				local plr = if char then Players:GetPlayerFromCharacter(char) else nil
				if not plr then return end
				local key = side .. "_" .. tile.Name
				local nowT = os.clock()
				if (lavaFloorCooldowns[key] or 0) > nowT then return end
				lavaFloorCooldowns[key] = nowT + 3.0
				tile.CanCollide = false
				tile.Transparency = 0.85
				Net.fireNear("MazeTrapTriggered", tile.Position, 120, { kind = "LavaCollapse", pos = tile.Position }, plr)
				triggerVolcanoDeath(plr, tile.Position + Vector3.new(0, 2, 0), "LavaTrap")
				task.delay(3.0, function()
					if tile.Parent then
						tile.CanCollide = true
						tile.Transparency = 0
					end
				end)
			end)
		end
	end
	wireLavaTiles(bd.finaleDoors.LeftLavaTiles, "Left")
	wireLavaTiles(bd.finaleDoors.RightLavaTiles, "Right")

	-- Wire Mountain Pressure-Plate Dart Traps (non-lethal pushback to corridor start)
	for _, dp in ipairs(bd.dartPlates) do
		dp.sensor.Touched:Connect(function(hit)
			local char = hit.Parent
			local plr = if char then Players:GetPlayerFromCharacter(char) else nil
			if not plr then return end
			local nowT = os.clock()
			if (dartPlateCooldowns[plr] or 0) > nowT then return end
			dartPlateCooldowns[plr] = nowT + 2.5
			Net.fireNear("MazeTrapTriggered", dp.sensor.Position, 100, { kind = "MountainDart", pos = dp.sensor.Position }, plr)
			task.delay(0.25, function()
				if plr.Parent and plr.Character then
					plr.Character:PivotTo(CFrame.new(dp.pushBackPos))
				end
			end)
		end)
	end

	-- Wire Lost Mountaineer Dialogue Prompt
	if bd.mountaineer then
		bd.mountaineer.prompt.Triggered:Connect(function(player)
			Net.get("MazeOpenPuzzle"):FireClient(player, {
				kind = "Mountaineer",
				mazeId = "Mountain",
			})
		end)
	end

	-- 1-Hour Volcano Shift & Periodic Mountain Wind-Gust Loop
	task.spawn(function()
		while true do
			task.wait(2.0)
			local nowT = os.clock()
			if (nextShiftAt - nowT) <= MazeConfig.VolcanoShiftWarningSec and shiftWarnedEpoch ~= volcanoShiftEpoch then
				shiftWarnedEpoch = volcanoShiftEpoch
				for _, plr in ipairs(Players:GetPlayers()) do
					Net.get("MazeShiftWarning"):FireClient(plr, { seconds = MazeConfig.VolcanoShiftWarningSec })
				end
			end
			if nowT >= nextShiftAt then
				applyVolcanoShift()
			end
			-- Periodic Mountain Wind-Gust pushback
			for _, wv in ipairs(bd.windVents) do
				for _, plr in ipairs(Players:GetPlayers()) do
					local c = plr.Character
					local h = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if h and (h.Position - wv.pos).Magnitude <= 9.0 then
						h.AssemblyLinearVelocity = wv.dir * 38 + Vector3.new(0, 14, 0)
						Net.get("MazeTrapTriggered"):FireClient(plr, { kind = "WindGust", pos = wv.pos })
					end
				end
			end
		end
	end)
end

return MazeService
