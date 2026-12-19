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
local QuestConfig = require(Shared.Config.Quest)
local RodsConfig = require(Shared.Config.Rods)
local BaitConfig = require(Shared.Config.Bait)
local MazeGenerator = require(Shared.Util.MazeGenerator)

local DataService = require(script.Parent.DataService)
local RodToolService = require(script.Parent.RodToolService)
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
local lavaFloorCooldowns: { [string]: number } = {}
local tripwireCooldowns: { [string]: number } = {}
local cannibalBusyUntil: { [string]: number } = {}
local dartPlateCooldowns: { [Player]: number } = {}
local trapHitCooldowns: { [Player]: number } = {}
local pitRescueCooldowns: { [Player]: number } = {}

local function clearActivePuzzles(s: PlayerMazeSession)
	s.activeMath = nil
	s.activeCrossword = nil
	s.activeUntangle = nil
	s.activeTtt = nil
	s.activeMirrors = nil
	s.activeQuiz = nil
end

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
		if s.activeMath and s.activeMath.mazeId == "Volcano" then s.activeMath = nil end
		if s.activeCrossword and s.activeCrossword.mazeId == "Volcano" then s.activeCrossword = nil end
		if s.activeUntangle and s.activeUntangle.mazeId == "Volcano" then s.activeUntangle = nil end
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

local pendingMazeRespawn: { [Player]: "Volcano" | "Mountain" } = {}

local function isInsideMazeAABB(pos: Vector3, cfg: any): boolean
	local ox, oy, oz = cfg.origin.X, cfg.origin.Y, cfg.origin.Z
	local tw = cfg.cols * cfg.cellSize
	local td = cfg.rows * cfg.cellSize
	return pos.X >= ox - 6 and pos.X <= ox + tw + 6
		and pos.Z >= oz - 6 and pos.Z <= oz + td + 12
		and pos.Y >= oy - 14 and pos.Y <= oy + cfg.wallHeight + 10
end

local function findGateDef(mazeId: "Volcano" | "Mountain", gateId: string): any?
	local cfg = if mazeId == "Volcano" then MazeConfig.Volcano else MazeConfig.Mountain
	for _, gd in ipairs(cfg.GateDefs) do
		if gd.id == gateId then
			return gd
		end
	end
	return nil
end

local function triggerMazeDeath(player: Player, mazeId: "Volcano" | "Mountain", deathPos: Vector3, reason: string, impulseDir: Vector3?)
	if pendingMazeRespawn[player] ~= nil then
		return
	end
	local s = getSession(player)
	clearActivePuzzles(s)

	pendingMazeRespawn[player] = mazeId
	player:SetAttribute("_MazeRespawnPending", mazeId)
	player:SetAttribute("_MazeRespawnGuardUntil", os.clock() + 4.5)

	-- Broadcast Sudden Death VFX + Spectator Skull Ghost to all nearby clients
	Net.fireNear("MazeDeathVfx", deathPos, 180, {
		pos = deathPos,
		reason = reason,
		victimUserId = player.UserId,
		victimName = player.DisplayName,
		impulseDir = impulseDir,
	}, player)

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hrp then
		if reason == "RollingBoulder" then
			local dir = if impulseDir and impulseDir.Magnitude > 0.05 then impulseDir.Unit else -hrp.CFrame.LookVector
			hrp.AssemblyLinearVelocity = dir * 46 + Vector3.new(0, 16, 0)
			hrp.AssemblyAngularVelocity = Vector3.new(12, 8, 12)
		elseif reason == "MagmaGeyser" or reason == "LavaTrap" or reason == "LavaBridge" then
			hrp.AssemblyLinearVelocity = Vector3.new(0, 48, 0)
		else
			hrp.AssemblyLinearVelocity = -hrp.CFrame.LookVector * 36 + Vector3.new(0, 22, 0)
		end
	end
	if hum and hum.Health > 0 then
		hum.Health = 0
	end

	task.delay(1.65, function()
		if player.Parent and pendingMazeRespawn[player] == mazeId then
			player:LoadCharacter()
		end
	end)
end

local function getGateDoorPos(mazeId: "Volcano" | "Mountain", gateId: string): Vector3?
	local bd = builtData
	if bd and bd.doorsByGateId[gateId] then
		return bd.doorsByGateId[gateId].closedCF.Position
	end
	local cfg = if mazeId == "Volcano" then MazeConfig.Volcano else MazeConfig.Mountain
	for _, gd in ipairs(cfg.GateDefs) do
		if gd.id == gateId then
			return MazeConfig.cellToWorld(cfg.origin, cfg.cellSize, gd.cell.col, gd.cell.row, cfg.wallHeight * 0.5)
		end
	end
	return nil
end

local function validatePlayerMazeAction(player: Player, mazeId: "Volcano" | "Mountain", targetPos: Vector3?, maxDist: number?): BasePart?
	if pendingMazeRespawn[player] ~= nil then
		return nil
	end
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp or not hum or hum.Health <= 0 then
		return nil
	end
	local cfg = if mazeId == "Volcano" then MazeConfig.Volcano else MazeConfig.Mountain
	if not isInsideMazeAABB(hrp.Position, cfg) then
		return nil
	end
	if targetPos and maxDist and (hrp.Position - targetPos).Magnitude > maxDist then
		return nil
	end
	return hrp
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
	local gd = findGateDef(mazeId, gateId)
	local radius = math.min(18, MazeConfig.CoopUnlockRadius or 18)
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= solver then
			local oChar = other.Character
			local oHrp = if oChar then oChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if oHrp and (oHrp.Position - gatePos).Magnitude <= radius then
				local oSess = getSession(other)
				local oGates = if mazeId == "Volcano" then oSess.volcanoGates else oSess.mountainGates
				if gd and gd.prereqGateId and not oGates[gd.prereqGateId] then
					continue
				end
				oGates[gateId] = true
				clearActivePuzzles(oSess)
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
	local gatePos = getGateDoorPos(mazeId, gateId)
	if not gatePos or not validatePlayerMazeAction(player, mazeId, gatePos, 20) then
		return
	end
	local s = getSession(player)
	local gatesTbl = if mazeId == "Volcano" then s.volcanoGates else s.mountainGates
	if gatesTbl[gateId] then
		syncSessionToClient(player)
		return
	end
	-- Prevent strike-reset exploit on an active Quiz!
	if s.activeQuiz and s.activeQuiz.gateId == gateId and s.activeQuiz.mazeId == mazeId then
		local qz = s.activeQuiz
		local curQ = qz.questions[qz.currentIdx]
		if curQ then
			Net.get("MazeOpenPuzzle"):FireClient(player, {
				kind = "Quiz",
				mazeId = qz.mazeId,
				gateId = qz.gateId,
				qNum = qz.currentIdx,
				qTotal = #qz.questions,
				strikes = qz.strikes,
				prompt = curQ.prompt,
				choices = curQ.choices,
			})
		end
		return
	end
	local gd = findGateDef(mazeId, gateId)
	if gd and gd.prereqGateId and not gatesTbl[gd.prereqGateId] then
		local preDef = findGateDef(mazeId, gd.prereqGateId)
		local preLabel = if preDef then preDef.label else gd.prereqGateId
		Net.get("ActionError"):FireClient(player, {
			code = "MazePrereq",
			message = "Unlock " .. preLabel .. " first!",
		})
		return
	end
	clearActivePuzzles(s)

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
		local mId = s.activeMath.mazeId :: "Volcano" | "Mountain"
		local gId = s.activeMath.gateId
		local door = bd.doorsByGateId[gId]
		if not door or not validatePlayerMazeAction(player, mId, door.closedCF.Position, 22) then return end
		local gd = findGateDef(mId, gId)
		local gatesTbl = if mId == "Volcano" then s.volcanoGates else s.mountainGates
		if gd and gd.prereqGateId and not gatesTbl[gd.prereqGateId] then return end
		local guess = tonumber(payload.answer)
		if guess and guess == guess and math.floor(guess) == s.activeMath.answer then
			local stage = if gId == "Volcano_Math" then "Stage1" else nil
			s.activeMath = nil
			unlockGateForPlayerAndCoop(player, mId, gId, door.closedCF.Position, stage, true)
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = true, closeModal = true, message = "Conduit lock unsealed!" })
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = "Incorrect calculation — try again!" })
		end
	elseif payload.kind == "Crossword" and s.activeCrossword and type(payload.answers) == "table" then
		local preset = MazeConfig.Volcano.Crosswords[s.activeCrossword.presetIdx]
		local gId = s.activeCrossword.gateId
		local door = bd.doorsByGateId[gId]
		if not preset or not door or not validatePlayerMazeAction(player, "Volcano", door.closedCF.Position, 22) then return end
		local gd = findGateDef("Volcano", gId)
		if gd and gd.prereqGateId and not s.volcanoGates[gd.prereqGateId] then return end
		local allRight = true
		for _, w in ipairs(preset.words) do
			local sub = string.upper(string.gsub(tostring(payload.answers[w.id] or ""), "%s+", ""))
			if sub ~= w.word then
				allRight = false
				break
			end
		end
		if allRight then
			s.activeCrossword = nil
			unlockGateForPlayerAndCoop(player, "Volcano", gId, door.closedCF.Position, "Stage2", true)
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = true, closeModal = true, message = "Harbor Cipher unlocked!" })
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = "Some crossword letters don't match yet!" })
		end
	elseif payload.kind == "Disentangle" and s.activeUntangle and type(payload.nodes) == "table" then
		local preset = MazeConfig.Volcano.DisentanglePresets[s.activeUntangle.presetIdx]
		local gId = s.activeUntangle.gateId
		local door = bd.doorsByGateId[gId]
		if not preset or not door or not validatePlayerMazeAction(player, "Volcano", door.closedCF.Position, 22) then return end
		local gd = findGateDef("Volcano", gId)
		if gd and gd.prereqGateId and not s.volcanoGates[gd.prereqGateId] then return end
		local cleanNodes: { { x: number, y: number } } = {}
		for i = 1, #preset.nodes do
			local np = payload.nodes[i]
			if type(np) ~= "table" then return end
			local nx = tonumber(np.x)
			local ny = tonumber(np.y)
			if not nx or not ny or nx ~= nx or ny ~= ny or math.abs(nx) == math.huge or math.abs(ny) == math.huge then
				return
			end
			table.insert(cleanNodes, {
				x = math.clamp(nx, 0.05, 0.95),
				y = math.clamp(ny, 0.05, 0.95),
			})
		end
		-- Prevent collinear/stacked node exploit
		for i = 1, #cleanNodes do
			for j = i + 1, #cleanNodes do
				local dx = cleanNodes[i].x - cleanNodes[j].x
				local dy = cleanNodes[i].y - cleanNodes[j].y
				if (dx * dx + dy * dy) < (0.08 * 0.08) then
					Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = "Spread the conduit nodes apart!" })
					return
				end
			end
		end
		local crossings = MazeConfig.countEdgeCrossings(cleanNodes, preset.edges)
		if crossings == 0 then
			s.activeUntangle = nil
			unlockGateForPlayerAndCoop(player, "Volcano", gId, door.closedCF.Position, "Stage3", true)
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = true, closeModal = true, message = "Conduit power untangled!" })
		else
			Net.get("MazePuzzleFeedback"):FireClient(player, { ok = false, message = string.format("%d conduit crossings remain!", crossings) })
		end
	elseif payload.kind == "Mirror" and s.activeMirrors and type(payload.angles) == "table" then
		local gId = s.activeMirrors.gateId
		local door = bd.doorsByGateId[gId]
		if not door or not validatePlayerMazeAction(player, "Mountain", door.closedCF.Position, 22) then return end
		local gd = findGateDef("Mountain", gId)
		if gd and gd.prereqGateId and not s.mountainGates[gd.prereqGateId] then return end
		local a1, a2, a3 = tonumber(payload.angles[1]), tonumber(payload.angles[2]), tonumber(payload.angles[3])
		if not a1 or not a2 or not a3 or a1 ~= a1 or a2 ~= a2 or a3 ~= a3 then return end
		local cleanAngles = { a1, a2, a3 }
		if MazeService.computeMirrorBeamHitsSensor(cleanAngles) then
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
	if not qz or type(choiceIdx) ~= "number" or choiceIdx ~= choiceIdx then return end
	local gatePos = getGateDoorPos(qz.mazeId, qz.gateId)
	if not gatePos or not validatePlayerMazeAction(player, qz.mazeId, gatePos, 22) then return end
	local gd = findGateDef(qz.mazeId, qz.gateId)
	local gatesTbl = if qz.mazeId == "Volcano" then s.volcanoGates else s.mountainGates
	if gd and gd.prereqGateId and not gatesTbl[gd.prereqGateId] then return end
	local cIdx = math.floor(choiceIdx)
	if cIdx < 1 or cIdx > 4 then return end
	local q = qz.questions[qz.currentIdx]
	if not q then return end

	if cIdx == q.correctIdx then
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
				triggerMazeDeath(player, "Volcano", if hrp then hrp.Position else Vector3.new(5568, 12, -5606), "Worthiness")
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
	if not ttt or type(cellIdx) ~= "number" or cellIdx ~= cellIdx then return end
	local gatePos = getGateDoorPos("Volcano", ttt.gateId)
	if not gatePos or not validatePlayerMazeAction(player, "Volcano", gatePos, 22) then return end
	local gd = findGateDef("Volcano", ttt.gateId)
	if gd and gd.prereqGateId and not s.volcanoGates[gd.prereqGateId] then return end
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
			status = "VICTORY! Choose your door wisely...",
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
-- VAULT CLAIMS (FUTURE-PROOF + MOUNTAIN POSEIDON ROD ELIGIBILITY)
-- ============================================================================

-- Pure testable evaluator for claiming the secret Mountain Maze Vault rod (PoseidonRod).
-- Requires Messina Trading Co. Chapter completion (all 6 contracts) AND not already owning the rod.
function MazeService.evaluateMountainVaultRodEligibility(data: any): (boolean, string)
	if type(data) ~= "table" then
		return false, "InvalidData"
	end
	local rSpec = MazeConfig.Mountain.Rewards
	if rSpec.firstClearRewardKind ~= "Rod" or type(rSpec.firstClearRewardId) ~= "string" then
		return false, "NoRodConfigured"
	end
	local rodId = rSpec.firstClearRewardId
	if not RodsConfig.ById[rodId] then
		return false, "UnknownRod"
	end
	if type(data.rods) == "table" and data.rods[rodId] == true then
		return false, "AlreadyOwned"
	end
	if rSpec.requireMessinaComplete then
		local companyIdx = tonumber(data.companyQuestIndex) or 1
		if companyIdx < QuestConfig.AllCompanyCompleteIndex then
			return false, "MessinaIncomplete"
		end
	end
	return true, "Eligible"
end

local function handleClaimVault(player: Player, mazeId: any, fromPedestal: boolean?)
	if not RateLimiter.allow(player, "MazeClaimVault", 1.0) then return end
	if mazeId ~= "Volcano" and mazeId ~= "Mountain" then return end
	local cfg = if mazeId == "Volcano" then MazeConfig.Volcano else MazeConfig.Mountain
	local vMeta = if builtData then (if mazeId == "Volcano" then builtData.volcanoVault else builtData.mountainVault) else nil
	local targetPos = if vMeta
		then (if fromPedestal then vMeta.pedestalPos else vMeta.chestPos)
		else MazeConfig.cellToWorld(cfg.origin, cfg.cellSize, cfg.vaultCell.col, cfg.vaultCell.row, 0)
	if not validatePlayerMazeAction(player, mazeId, targetPos, 24) then
		return
	end
	local data = DataService.get(player)
	if not data then return end
	local s = getSession(player)

	if mazeId == "Volcano" then
		for _, gd in ipairs(MazeConfig.Volcano.GateDefs) do
			if not s.volcanoGates[gd.id] then
				Net.get("ActionError"):FireClient(player, { code = "MazeLocked", message = "Unlock " .. gd.label .. " first!" })
				return
			end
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
		if data.acceptedChapters and data.acceptedChapters.Story_AncientVault then
			data.storyQuestProgress = data.storyQuestProgress or {}
			data.storyQuestProgress.Story_AncientVault = 1
		end
		DataService.syncClient(player)
		DataService.saveNow(player)
		if vMeta then
			Net.fireNear("MazeNpcEvent", vMeta.chestPos, 95, {
				kind = "VaultChestOpen",
				mazeId = "Volcano",
				chestModel = vMeta.chestModel,
				pos = vMeta.chestPos,
			}, player)
		end
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Treasure",
			itemId = "VolcanoVault",
			displayName = string.format("🔥 Volcano Grand Vault! +$%d + %d Pearls!", coins, pearls),
		})
	else
		for _, gd in ipairs(MazeConfig.Mountain.GateDefs) do
			if not s.mountainGates[gd.id] then
				Net.get("ActionError"):FireClient(player, { code = "MazeLocked", message = "Unlock " .. gd.label .. " first!" })
				return
			end
		end
		local now = os.time()
		local rem = (MazeConfig.Mountain.VaultCooldownSec or 900) - (now - (data.lastMountainMazeClaim or 0))
		local rSpec = MazeConfig.Mountain.Rewards
		local rodEligible, rodReason = MazeService.evaluateMountainVaultRodEligibility(data)

		-- Interactive Poseidon's Trident Pedestal: let newly-eligible players claim the Trident even while chest cooldown ticks,
		-- and give clear Messina Contract progress when still sealed!
		if fromPedestal then
			if rodReason == "MessinaIncomplete" then
				local totalContracts = math.max(1, (QuestConfig.AllCompanyCompleteIndex or 7) - 1)
				local doneContracts = math.clamp((tonumber(data.companyQuestIndex) or 1) - 1, 0, totalContracts)
				Net.get("ActionError"):FireClient(player, {
					code = "TridentLocked",
					message = string.format("🔱 Sealed Relic! Complete Messina Trading Co. Contracts (%d/%d) to claim Poseidon's Trident!", doneContracts, totalContracts),
				})
				return
			elseif rodEligible and rem > 0 and rSpec.firstClearRewardId then
				-- Standalone Trident unlock while chest cooldown is active!
				local rodId = rSpec.firstClearRewardId
				local rodInfo = RodsConfig.ById[rodId]
				data.mazeFirstClearClaimed = data.mazeFirstClearClaimed or {}
				data.mazeFirstClearClaimed.Mountain = true
				data.rods = data.rods or {}
				data.rods[rodId] = true
				data.rodLevels = data.rodLevels or {}
				data.rodLevels[rodId] = math.max(1, tonumber(data.rodLevels[rodId]) or 1)
				data.equippedRod = rodId
				RodToolService.giveEquippedRod(player)
				DataService.syncClient(player)
				DataService.saveNow(player)
				local rodName = if rodInfo then rodInfo.displayName else "Poseidon's Trident Rod"
				Net.get("RewardClaimed"):FireClient(player, {
					kind = "DailyJackpot",
					title = string.upper(rodName) .. "!",
					rewardText = string.format("Claimed %s from the Mountain Relic Pedestal!", rodName),
					subtitle = "Secret Capo Peloro Vault Mythic Rod equipped & added to Inventory -> RODS!",
					icon = "🔱",
				})
				Net.get("UpgradeFeedback"):FireClient(player, {
					category = "Rod",
					itemId = rodId,
					displayName = string.format("🔱 %s Unlocked!", rodName),
				})
				return
			elseif rodReason == "AlreadyOwned" and rem > 0 then
				Net.get("ActionError"):FireClient(player, {
					code = "MazeCooldown",
					message = string.format("🔱 You already wield Poseidon's Trident! Vault Chest recharges in %d min.", math.ceil(rem / 60)),
				})
				return
			end
		end

		if rem > 0 then
			Net.get("ActionError"):FireClient(player, { code = "MazeCooldown", message = string.format("Mountain Vault recharges in %d min!", math.ceil(rem / 60)) })
			return
		end
		data.lastMountainMazeClaim = now
		data.mountainMazeClears = (data.mountainMazeClears or 0) + 1
		local coins = rng:NextInteger(rSpec.coinsMin, rSpec.coinsMax)
		local pearls = rng:NextInteger(rSpec.pearlsMin, rSpec.pearlsMax)
		local maxStack = BaitConfig.MaxStack or 999
		DataService.addMoney(player, coins)
		DataService.addPearls(player, pearls)
		if rSpec.potionId and (rSpec.potionCount or 0) > 0 then
			data.potions = data.potions or {}
			data.potions[rSpec.potionId] = math.min(maxStack, (data.potions[rSpec.potionId] or 0) + (rSpec.potionCount or 1))
		end
		if rSpec.baitId and (rSpec.baitCount or 0) > 0 then
			data.bait = data.bait or {}
			data.bait[rSpec.baitId] = math.min(maxStack, (data.bait[rSpec.baitId] or 0) + (rSpec.baitCount or 1))
		end

		data.mazeFirstClearClaimed = data.mazeFirstClearClaimed or {}
		if vMeta then
			Net.fireNear("MazeNpcEvent", vMeta.chestPos, 95, {
				kind = "VaultChestOpen",
				mazeId = "Mountain",
				chestModel = vMeta.chestModel,
				pos = vMeta.chestPos,
			}, player)
		end
		if rodEligible and rSpec.firstClearRewardId then
			local rodId = rSpec.firstClearRewardId
			local rodInfo = RodsConfig.ById[rodId]
			data.mazeFirstClearClaimed.Mountain = true
			data.rods = data.rods or {}
			data.rods[rodId] = true
			data.rodLevels = data.rodLevels or {}
			data.rodLevels[rodId] = math.max(1, tonumber(data.rodLevels[rodId]) or 1)
			data.equippedRod = rodId
			RodToolService.giveEquippedRod(player)
			DataService.syncClient(player)
			DataService.saveNow(player)
			local rodName = if rodInfo then rodInfo.displayName else "Poseidon's Trident Rod"
			Net.get("RewardClaimed"):FireClient(player, {
				kind = "DailyJackpot",
				title = string.upper(rodName) .. "!",
				rewardText = string.format("Claimed %s + $%d + %d Pearls + Bait & Potions!", rodName, coins, pearls),
				subtitle = "Secret Capo Peloro Vault Mythic Rod equipped & added to Inventory -> RODS!",
				icon = "🔱",
			})
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "Rod",
				itemId = rodId,
				displayName = string.format("🔱 %s Unlocked! +$%d + %d Pearls!", rodName, coins, pearls),
			})
		else
			if not data.mazeFirstClearClaimed.Mountain and rSpec.firstClearRewardKind == "Relic" and rSpec.firstClearRewardId then
				data.mazeFirstClearClaimed.Mountain = true
				data.mazeRelics = data.mazeRelics or {}
				data.mazeRelics[rSpec.firstClearRewardId] = true
			end
			DataService.syncClient(player)
			DataService.saveNow(player)
			local msg = if rodReason == "MessinaIncomplete"
				then string.format("⛰️ Mountain Vault! +$%d + %d Pearls + Bait & Potions! (Finish Messina Trading Co. to claim the Trident!)", coins, pearls)
				else string.format("⛰️ Mountain Treasure! +$%d + %d Pearls + Bait & Potions!", coins, pearls)
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "Treasure",
				itemId = "MountainVault",
				displayName = msg,
			})
		end
	end
end

-- ============================================================================
-- SHIFT CYCLE & INITIALIZATION
-- ============================================================================

local wireVolcanoBuilt: ((bd: MazeBuilder.BuiltMazeData) -> ())? = nil

local function applyVolcanoShift(skipRebuild: boolean?)
	volcanoShiftEpoch += 1
	nextShiftAt = os.clock() + MazeConfig.VolcanoShiftInterval
	lavaTrapSide = if rng:NextInteger(1, 2) == 1 then "Left" else "Right"
	activeCrosswordIdx = rng:NextInteger(1, #MazeConfig.Volcano.Crosswords)
	activeUntangleIdx = rng:NextInteger(1, #MazeConfig.Volcano.DisentanglePresets)

	table.clear(lavaFloorCooldowns)
	table.clear(tripwireCooldowns)
	table.clear(cannibalBusyUntil)

	local seed = MazeGenerator.getVolcanoShiftSeed(volcanoShiftEpoch)
	if not skipRebuild and builtData then
		for _, plr in ipairs(Players:GetPlayers()) do
			local c = plr.Character
			local h = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if h and isInsideMazeAABB(h.Position, MazeConfig.Volcano) then
				c:PivotTo(MazeConfig.Volcano.entranceReturnCF)
				Net.get("ActionError"):FireClient(plr, {
					code = "VolcanoShift",
					message = "🌋 The Volcano Labyrinth has shifted!",
				})
			end
		end
		local newLayout = MazeGenerator.generate("Volcano", seed)
		MazeConfig.applyLayout("Volcano", newLayout)
		MazeBuilder.buildVolcano(builtData)
		if wireVolcanoBuilt then
			wireVolcanoBuilt(builtData)
		end
	end

	workspace:SetAttribute("VolcanoTrueForkSide", if lavaTrapSide == "Left" then "Right" else "Left")
	workspace:SetAttribute("VolcanoShiftEpoch", volcanoShiftEpoch)
	workspace:SetAttribute("VolcanoMazeSeed", seed)
	for _, plr in ipairs(Players:GetPlayers()) do
		syncSessionToClient(plr)
	end
end

function MazeService.Init()
	Net.get("MazeInteract").OnServerEvent:Connect(function(player, mazeId, gateId)
		if not RateLimiter.allow(player, "MazeInteract", 0.35) then return end
		if (mazeId == "Volcano" or mazeId == "Mountain") and type(gateId) == "string" then
			openGatePuzzle(player, mazeId, gateId)
		end
	end)
	Net.get("MazeSubmitPuzzle").OnServerEvent:Connect(handlePuzzleSubmit)
	Net.get("MazeSubmitQuiz").OnServerEvent:Connect(handleQuizSubmit)
	Net.get("MazeTicTacToeMove").OnServerEvent:Connect(handleTttMove)
	Net.get("MazeClaimVault").OnServerEvent:Connect(handleClaimVault)

	Net.get("MazeWaystoneReturn").OnServerEvent:Connect(function(player, mazeId)
		if not RateLimiter.allow(player, "MazeWaystoneReturn", 1.5) then return end
		if mazeId ~= "Volcano" and mazeId ~= "Mountain" then return end
		local cfg = if mazeId == "Volcano" then MazeConfig.Volcano else MazeConfig.Mountain
		local vMeta = if builtData then (if mazeId == "Volcano" then builtData.volcanoVault else builtData.mountainVault) else nil
		local portalPos = if vMeta
			then vMeta.portalPos
			else MazeConfig.cellToWorld(cfg.origin, cfg.cellSize, cfg.vaultCell.col, cfg.vaultCell.row, 0)
		local hrp = validatePlayerMazeAction(player, mazeId, portalPos, 24)
		local char = player.Character
		if not char or not hrp then return end
		local s = getSession(player)
		clearActivePuzzles(s)
		local returnCF = if mazeId == "Volcano" then MazeConfig.Volcano.entranceReturnCF else MazeConfig.Mountain.entranceReturnCF
		char:PivotTo(returnCF)
		Net.get("MazeNpcEvent"):FireClient(player, {
			kind = "PortalReturnConfirmed",
			mazeId = mazeId,
			fromPos = portalPos,
			toPos = returnCF.Position,
		})
		syncSessionToClient(player)
	end)

	Net.get("MazeMountaineerChoice").OnServerEvent:Connect(function(player, choice)
		if not RateLimiter.allow(player, "MazeMountaineerChoice", 1.5) then return end
		local curBd = builtData
		local mt = if curBd then curBd.mountaineer else nil
		local hrp = if mt then validatePlayerMazeAction(player, "Mountain", mt.spawnCF.Position, 18) else nil
		if not mt or not hrp then
			return
		end
		local npcPos = mt.spawnCF.Position
		if choice == "TrollDirections" then
			Net.fireNear("MazeNpcEvent", npcPos, 90, {
				kind = "BeppeTroll",
				npcModel = mt.model,
				targetUserId = player.UserId,
				bubble = "Hehe! Follow the flickering green lanterns — trust me!",
			}, player)
		elseif choice == "Greedy" then
			Net.fireNear("MazeNpcEvent", npcPos, 90, {
				kind = "BeppeGreedy",
				npcModel = mt.model,
				targetUserId = player.UserId,
				bubble = "BAHAHA! Fool's gold! Enjoy the trip back!",
			}, player)
			task.delay(0.35, function()
				if player.Parent and player.Character and validatePlayerMazeAction(player, "Mountain", nil, nil) then
					local c = MazeConfig.Mountain.Mountaineer.greedyBacktrackCell
					local backPos = MazeConfig.cellToWorld(MazeConfig.Mountain.origin, MazeConfig.Mountain.cellSize, c.col, c.row, 3.0)
					player.Character:PivotTo(CFrame.new(backPos))
				end
			end)
		end
	end)

	local function bindMazePlayer(player: Player)
		local function onChar(char: Model)
			local targetMaze = pendingMazeRespawn[player]
			if targetMaze then
				pendingMazeRespawn[player] = nil
				player:SetAttribute("_MazeRespawnGuardUntil", os.clock() + 1.2)
				DataService.setOnMessinaStraits(player, true)
				task.spawn(function()
					local root = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
					local respawnCF = if targetMaze == "Volcano"
						then MazeConfig.Volcano.deathRespawnCF
						else MazeConfig.Mountain.deathRespawnCF
					if root and char.Parent then
						root.Anchored = true
						pcall(function()
							player:RequestStreamAroundAsync(respawnCF.Position, 2.0)
						end)
						if char.Parent then
							char:PivotTo(respawnCF)
						end
						task.wait(0.12)
						if root.Parent then
							root.Anchored = false
							root.AssemblyLinearVelocity = Vector3.zero
						end
					end
					task.delay(0.6, function()
						if player.Parent and pendingMazeRespawn[player] == nil then
							player:SetAttribute("_MazeRespawnPending", nil)
						end
					end)
				end)
			end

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
					if pendingMazeRespawn[player] == nil then
						local hrpD = char:FindFirstChild("HumanoidRootPart") :: BasePart?
						local mId = if hrpD then MazeConfig.detectMazeAtPos(hrpD.Position) else nil
						if mId then
							pendingMazeRespawn[player] = mId
							player:SetAttribute("_MazeRespawnPending", mId)
							player:SetAttribute("_MazeRespawnGuardUntil", os.clock() + 4.5)
							local dPos = (hrpD :: BasePart).Position
							Net.fireNear("MazeDeathVfx", dPos, 180, {
								pos = dPos,
								reason = "Fallen",
								victimUserId = player.UserId,
								victimName = player.DisplayName,
							}, player)
							task.delay(1.65, function()
								if player.Parent and pendingMazeRespawn[player] == mId then
									player:LoadCharacter()
								end
							end)
						end
					end
				end)
			end
			syncSessionToClient(player)
		end

		player.CharacterAdded:Connect(onChar)
		if player.Character then
			task.spawn(onChar, player.Character)
		end
	end

	Players.PlayerAdded:Connect(bindMazePlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		bindMazePlayer(p)
	end

	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil
		dartPlateCooldowns[player] = nil
		trapHitCooldowns[player] = nil
		pitRescueCooldowns[player] = nil
		pendingMazeRespawn[player] = nil
	end)
end

function MazeService.Start()
	local mSeed = MazeGenerator.getMountainDailySeed()
	MazeConfig.applyLayout("Mountain", MazeGenerator.generate("Mountain", mSeed))
	workspace:SetAttribute("MountainMazeSeed", mSeed)

	local bd = MazeBuilder.buildAll()
	builtData = bd

	local function wireCollapsePit(tile: BasePart, pitSensor: BasePart, telegraphSec: number, onFall: (Player) -> ())
		local busyUntil = 0
		tile.Touched:Connect(function(hit)
			local char = hit.Parent
			local plr = if char then Players:GetPlayerFromCharacter(char) else nil
			if not plr then return end
			local nowT = os.clock()
			if busyUntil > nowT then return end
			busyUntil = nowT + 4.2
			Net.fireNear("MazeTrapTriggered", tile.Position, 90, { kind = "TileCrack", pos = tile.Position, tile = tile }, plr)
			task.delay(telegraphSec, function()
				if tile.Parent then
					tile.CanCollide = false
					tile.Transparency = 0.85
				end
				task.delay(3.0, function()
					if tile.Parent then
						tile.CanCollide = true
						tile.Transparency = 0
					end
				end)
			end)
		end)
		pitSensor.Touched:Connect(function(hit)
			local char = hit.Parent
			local plr = if char then Players:GetPlayerFromCharacter(char) else nil
			if not plr then return end
			local nowT = os.clock()
			if (pitRescueCooldowns[plr] or 0) > nowT then return end
			pitRescueCooldowns[plr] = nowT + 0.65
			onFall(plr)
		end)
	end

	wireVolcanoBuilt = function(targetBd: MazeBuilder.BuiltMazeData)
		for _, door in pairs(targetBd.doorsByGateId) do
			if door.mazeId == "Volcano" then
				door.prompt.Triggered:Connect(function(player)
					openGatePuzzle(player, "Volcano", door.gateId)
				end)
			end
		end

		if targetBd.volcanoFolder then
			local vp = targetBd.volcanoFolder:FindFirstChild("VolcanoVaultPrompt", true)
			if vp and vp:IsA("ProximityPrompt") then
				vp.Triggered:Connect(function(player) handleClaimVault(player, "Volcano") end)
			end
		end

		for _, tw in ipairs(targetBd.tripwires) do
			tw.sensor.Touched:Connect(function(hit)
				local char = hit.Parent
				local plr = if char then Players:GetPlayerFromCharacter(char) else nil
				if not plr then return end
				local nowT = os.clock()
				if (tripwireCooldowns[tw.id] or 0) > nowT then return end
				local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not hrp or hrp.Position.Y > (tw.originCF.Position.Y + 4.8) then
					return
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
						triggerMazeDeath(plr, "Volcano", h2.Position, "Tripwire")
					end
				end)
			end)
		end

		for _, npc in ipairs(targetBd.cannibals) do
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
							triggerMazeDeath(player, "Volcano", h2.Position, "Cannibal")
						end
					end
					npc.model:PivotTo(npc.spawnCF * CFrame.new(0, 3, 0))
				end)
			end)
		end

		for _, pat in ipairs(targetBd.cannibalPatrols) do
			if pat.prompt then
				pat.prompt.Triggered:Connect(function(player)
					if not RateLimiter.allow(player, "PatrolDistract", 1.5) then return end
					local hrp = validatePlayerMazeAction(player, "Volcano", pat.model:GetPivot().Position, 16)
					if not hrp then return end
					local stunUntil = workspace:GetServerTimeNow() + 4.0
					pat.model:SetAttribute("StunnedUntil", stunUntil)
					Net.fireNear("MazeNpcEvent", pat.model:GetPivot().Position, 100, {
						kind = "PatrolAggro",
						pos = pat.model:GetPivot().Position,
						bubble = "WHO THREW THAT?!",
					}, player)
				end)
			end
		end

		for _, lb in ipairs(targetBd.lavaBridges) do
			wireCollapsePit(lb.tile, lb.pitSensor, MazeConfig.Volcano.LavaBridgeTelegraphSec, function(plr)
				triggerMazeDeath(plr, "Volcano", lb.pos + Vector3.new(0, 2, 0), "LavaBridge")
			end)
		end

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
					triggerMazeDeath(plr, "Volcano", tile.Position + Vector3.new(0, 2, 0), "LavaTrap")
					task.delay(3.0, function()
						if tile.Parent then
							tile.CanCollide = true
							tile.Transparency = 0
						end
					end)
				end)
			end
		end
		wireLavaTiles(targetBd.finaleDoors.LeftLavaTiles, "Left")
		wireLavaTiles(targetBd.finaleDoors.RightLavaTiles, "Right")
		if targetBd.volcanoFolder then
			for _, side in ipairs({ "Left", "Right" }) do
				local pitB = targetBd.volcanoFolder:FindFirstChild("FinaleLavaPit_" .. side .. "_Bottom")
				if pitB and pitB:IsA("BasePart") then
					pitB.Touched:Connect(function(hit)
						local char = hit.Parent
						local plr = if char then Players:GetPlayerFromCharacter(char) else nil
						if not plr then return end
						local nowT = os.clock()
						if (pitRescueCooldowns[plr] or 0) > nowT then return end
						pitRescueCooldowns[plr] = nowT + 0.65
						triggerMazeDeath(plr, "Volcano", pitB.Position + Vector3.new(0, 4, 0), "LavaTrap")
					end)
				end
			end
		end
	end

	wireVolcanoBuilt(bd)
	volcanoShiftEpoch = 0
	applyVolcanoShift(true)

	-- Wire Mountain Doors, Vault, IceCollapse, DecoyChests, DartPlates & Mountaineer
	for _, door in pairs(bd.doorsByGateId) do
		if door.mazeId == "Mountain" then
			door.prompt.Triggered:Connect(function(player)
				openGatePuzzle(player, "Mountain", door.gateId)
			end)
		end
	end
	if bd.mountainFolder then
		local mp = bd.mountainFolder:FindFirstChild("MountainVaultPrompt", true)
		if mp and mp:IsA("ProximityPrompt") then
			mp.Triggered:Connect(function(player) handleClaimVault(player, "Mountain", false) end)
		end
		local pedP = bd.mountainFolder:FindFirstChild("MountainPedestalPrompt", true)
		if pedP and pedP:IsA("ProximityPrompt") then
			pedP.Triggered:Connect(function(player) handleClaimVault(player, "Mountain", true) end)
		end
	end
	for _, ic in ipairs(bd.iceCollapseTiles) do
		wireCollapsePit(ic.tile, ic.pitSensor, MazeConfig.Mountain.IceCollapseTelegraphSec, function(plr)
			if plr.Character and ic.returnPos then
				plr.Character:PivotTo(CFrame.new(ic.returnPos))
				Net.get("ActionError"):FireClient(plr, { code = "IceChasm", message = "❄️ The glacier cracked beneath your feet!" })
			end
		end)
	end
	for _, dc in ipairs(bd.decoyChests) do
		dc.prompt.Triggered:Connect(function(player)
			Net.get("ActionError"):FireClient(player, { code = "MimicChest", message = "💎 Trap Chest! Beppe's frost snap warps you back!" })
			if player.Character then
				player.Character:PivotTo(CFrame.new(dc.returnPos))
			end
		end)
	end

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

	-- 0.15s Active-Player-Gated Trap Loop (Boulders, Geysers, Blades, Patrols, Winds, Shift)
	task.spawn(function()
		local lastShiftCheck = os.clock()
		local lastWindGust = os.clock()
		local patrolAggroUntil: { [string]: number } = {}
		while true do
			task.wait(0.15)
			local nowT = os.clock()
			local curBd = builtData
			if not curBd then continue end

			-- Shift & Wind every 2.0s
			if nowT - lastShiftCheck >= 2.0 then
				lastShiftCheck = nowT
				if (nextShiftAt - nowT) <= MazeConfig.VolcanoShiftWarningSec and shiftWarnedEpoch ~= volcanoShiftEpoch then
					shiftWarnedEpoch = volcanoShiftEpoch
					for _, plr in ipairs(Players:GetPlayers()) do
						Net.get("MazeShiftWarning"):FireClient(plr, { seconds = MazeConfig.VolcanoShiftWarningSec })
					end
				end
				if nowT >= nextShiftAt then
					applyVolcanoShift(false)
				end
			end

			local inMountain: { { plr: Player, hrp: BasePart } } = {}
			local inVolcano: { { plr: Player, hrp: BasePart } } = {}
			for _, plr in ipairs(Players:GetPlayers()) do
				local c = plr.Character
				local h = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if h then
					if isInsideMazeAABB(h.Position, MazeConfig.Mountain) then
						table.insert(inMountain, { plr = plr, hrp = h })
					elseif isInsideMazeAABB(h.Position, MazeConfig.Volcano) then
						table.insert(inVolcano, { plr = plr, hrp = h })
					end
				end
			end

			local nowS = workspace:GetServerTimeNow()
			-- Mountain Active Traps (only if >= 1 player inside Mountain)
			if #inMountain > 0 then
				if nowT - lastWindGust >= 2.0 then
					lastWindGust = nowT
					for _, wv in ipairs(curBd.windVents) do
						for _, rec in ipairs(inMountain) do
							if (rec.hrp.Position - wv.pos).Magnitude <= 10.5 then
								Net.get("MazeTrapTriggered"):FireClient(rec.plr, { kind = "WindGust", pos = wv.pos, dir = wv.dir })
							end
						end
					end
				end
				local bPeriod = MazeConfig.Mountain.BoulderPeriodSec or 5.5
				for _, rb in ipairs(curBd.rollingBoulders) do
					local phase = (nowS / bPeriod) * math.pi * 2
					local alpha = 0.5 - 0.5 * math.cos(phase)
					local bPos = rb.startPos:Lerp(rb.endPos, alpha)
					local delta = rb.endPos - rb.startPos
					local rollDir = if delta.Magnitude > 0.05
						then (if math.sin(phase) >= 0 then delta.Unit else -delta.Unit)
						else Vector3.new(1, 0, 0)
					for _, rec in ipairs(inMountain) do
						if (trapHitCooldowns[rec.plr] or 0) <= nowT and (rec.hrp.Position - bPos).Magnitude <= 5.2 and (rec.hrp.Position - rb.dodgePos).Magnitude > 6.5 then
							trapHitCooldowns[rec.plr] = nowT + 2.4
							triggerMazeDeath(rec.plr, "Mountain", rec.hrp.Position, "RollingBoulder", rollDir)
						end
					end
				end
			end

			-- Volcano Active Traps (only if >= 1 player inside Volcano)
			if #inVolcano > 0 then
				local gPeriod = MazeConfig.Volcano.GeyserPeriodSec or 4.6
				local gTele = MazeConfig.Volcano.GeyserTelegraphSec or 1.0
				local gAct = MazeConfig.Volcano.GeyserActiveSec or 1.4
				for _, mg in ipairs(curBd.magmaGeysers) do
					local ph = (nowS + mg.phaseOffset) % gPeriod
					if ph >= gTele and ph < gTele + gAct then
						for _, rec in ipairs(inVolcano) do
							if (trapHitCooldowns[rec.plr] or 0) <= nowT and (rec.hrp.Position - mg.pos).Magnitude <= 4.2 then
								trapHitCooldowns[rec.plr] = nowT + 2.4
								triggerMazeDeath(rec.plr, "Volcano", rec.hrp.Position, "MagmaGeyser")
							end
						end
					end
				end
				local blPeriod = MazeConfig.Volcano.BladePeriodSec or 3.2
				for _, sb in ipairs(curBd.sweepingBlades) do
					local swing = math.sin((nowS + sb.phaseOffset) / blPeriod * math.pi * 2)
					if math.abs(swing) < 0.35 then
						for _, rec in ipairs(inVolcano) do
							if (trapHitCooldowns[rec.plr] or 0) <= nowT and (rec.hrp.Position - sb.pos).Magnitude <= 5.0 and rec.hrp.Position.Y < (sb.pos.Y + 6.5) then
								trapHitCooldowns[rec.plr] = nowT + 2.4
								triggerMazeDeath(rec.plr, "Volcano", rec.hrp.Position, "SweepingBlade")
							end
						end
					end
				end
				for _, pat in ipairs(curBd.cannibalPatrols) do
					local stunUntil = tonumber(pat.model:GetAttribute("StunnedUntil")) or 0
					if #pat.waypoints >= 2 and nowS >= stunUntil then
						local alpha = 0.5 - 0.5 * math.cos(nowS * 0.75)
						local pPos = pat.waypoints[1]:Lerp(pat.waypoints[2], alpha)
						for _, rec in ipairs(inVolcano) do
							if (patrolAggroUntil[pat.id] or 0) <= nowT and (rec.hrp.Position - pPos).Magnitude <= 14.0 then
								patrolAggroUntil[pat.id] = nowT + 2.8
								local targetPlr = rec.plr
								Net.fireNear("MazeNpcEvent", pPos, 100, {
									kind = "PatrolAggro",
									pos = pPos,
									bubble = "INTRUDER!",
								}, targetPlr)
								task.delay(0.55, function()
									if targetPlr.Parent and targetPlr.Character then
										local h2 = targetPlr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
										if h2 and (h2.Position - pPos).Magnitude <= 10.5 and (trapHitCooldowns[targetPlr] or 0) <= os.clock() then
											trapHitCooldowns[targetPlr] = os.clock() + 2.4
											triggerMazeDeath(targetPlr, "Volcano", h2.Position, "CannibalPatrol")
										end
									end
								end)
							end
						end
					end
				end
			end
		end
	end)
end

return MazeService
