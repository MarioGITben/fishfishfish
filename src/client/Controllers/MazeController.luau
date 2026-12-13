--!strict

-- Client Controller for Volcano Maze & Mountain Maze:
-- • Per-player door opens/closes, Traveling Conduit Pulse Wave, swaying Sea-Crystal Lanterns,
--   and Smooth Cavern Atmosphere Shift (_ActiveMazeZone).
-- • Floating Skull Ghost Death VFX, Tripwire Dart & Stranded Castaway Cannibal lunge animations.
-- • Compact In-Maze Wood-and-Brass Progress Pill & 6 Interactive Wood-and-Brass Puzzle Modals.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local MazeConfig = require(Shared.Config.MazeConfig)
local PerfConfig = require(Shared.Config.PerfConfig)
local PropModels = Shared.Util:WaitForChild("PropModels")
local MazeProps = require(PropModels:WaitForChild("MazeProps"))

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local localPlayer = Players.LocalPlayer

local MazeController = {}

local mazeGui: ScreenGui
local activePopup: any = nil
local progressPill: Frame
local progressTitleLbl: TextLabel
local progressDotsLbl: TextLabel
local progressShiftLbl: TextLabel

local currentSync: {
	volcanoShiftEpoch: number,
	nextShiftIn: number,
	lavaTrapSide: string,
	volcanoGates: { [string]: boolean },
	mountainGates: { [string]: boolean },
	passedOneWay: boolean,
} = {
	volcanoShiftEpoch = 1,
	nextShiftIn = 3600,
	lavaTrapSide = "Left",
	volcanoGates = {},
	mountainGates = {},
	passedOneWay = false,
}
local syncReceivedAt = os.clock()

local function getPerfTier(): number
	return PerfConfig.getTier(localPlayer)
end

local function closeActivePopup()
	if activePopup then
		pcall(function() activePopup.root:Destroy() end)
		activePopup = nil
	end
end

local function applyPerPlayerDoors()
	local messina = workspace:FindFirstChild("MessinaStraitsZone")
	if not messina then return end
	local trueForkSide = tostring(workspace:GetAttribute("VolcanoTrueForkSide") or "Right")

	for _, desc in ipairs(messina:GetDescendants()) do
		if desc:IsA("BasePart") then
			local gateId = desc:GetAttribute("GateId")
			local mazeId = desc:GetAttribute("MazeId")
			local closedY = tonumber(desc:GetAttribute("ClosedY"))
			if type(gateId) == "string" and type(mazeId) == "string" and closedY then
				local unlocked = if mazeId == "Volcano"
					then (currentSync.volcanoGates[gateId] == true)
					else (currentSync.mountainGates[gateId] == true)
				local forkSide = desc:GetAttribute("ForkSide")
				local openY = tonumber(desc:GetAttribute("OpenY")) or (closedY - 13.5)
				local targetY = if unlocked then openY else closedY
				local targetPos = Vector3.new(desc.Position.X, targetY, desc.Position.Z)
				if (desc.Position - targetPos).Magnitude > 0.25 then
					TweenService:Create(desc, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Position = targetPos,
					}):Play()
				end
				desc.CanCollide = not unlocked
				-- Subtle diegetic conduit tint on True Fork door once TTT is won
				if type(forkSide) == "string" and unlocked then
					local rune = desc:FindFirstChild("DoorRune") :: BasePart?
					if rune then
						rune.Color = if forkSide == trueForkSide
							then Color3.fromRGB(255, 198, 68)
							else Color3.fromRGB(118, 52, 42)
					end
				end
			end
		end
	end
end

local function detectInsideMaze(): "Volcano" | "Mountain" | ""
	local char = localPlayer and localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then return "" end
	local p = hrp.Position

	local v = MazeConfig.Volcano
	local vx0, vz0 = v.origin.X, v.origin.Z
	local vx1, vz1 = vx0 + v.cols * v.cellSize, vz0 + v.rows * v.cellSize
	if p.X >= vx0 - 8 and p.X <= vx1 + 8 and p.Z >= vz0 - 8 and p.Z <= vz1 + 28 and p.Y <= v.origin.Y + v.wallHeight + 6 then
		return "Volcano"
	end

	local m = MazeConfig.Mountain
	local mx0, mz0 = m.origin.X, m.origin.Z
	local mx1, mz1 = mx0 + m.cols * m.cellSize, mz0 + m.rows * m.cellSize
	if p.X >= mx0 - 8 and p.X <= mx1 + 8 and p.Z >= mz0 - 8 and p.Z <= mz1 + 20 and p.Y <= m.origin.Y + m.wallHeight + 6 then
		return "Mountain"
	end
	return ""
end

local function updateProgressPill(zone: "Volcano" | "Mountain" | "")
	if not progressPill then return end
	if zone == "" or UIState.get().hudHidden then
		progressPill.Visible = false
		return
	end
	progressPill.Visible = true
	if zone == "Volcano" then
		progressTitleLbl.Text = "🔥 VOLCANO LABYRINTH"
		local gIds = { "Volcano_Math", "Volcano_Crossword", "Volcano_Untangle", "Volcano_TTT", "Volcano_Worthiness" }
		local dots = {}
		for _, id in ipairs(gIds) do
			table.insert(dots, if currentSync.volcanoGates[id] then "●" else "○")
		end
		progressDotsLbl.Text = "Conduit Gates: " .. table.concat(dots, " ")
		local rem = math.max(0, math.floor(currentSync.nextShiftIn - (os.clock() - syncReceivedAt)))
		if rem <= 300 then
			progressShiftLbl.Visible = true
			progressShiftLbl.Text = string.format("Shift in %d:%02d", math.floor(rem / 60), rem % 60)
		else
			progressShiftLbl.Visible = false
		end
	else
		progressTitleLbl.Text = "⛰️ MOUNTAIN LABYRINTH"
		local gIds = { "Mountain_Math", "Mountain_Mirrors", "Mountain_Quiz" }
		local dots = {}
		for _, id in ipairs(gIds) do
			table.insert(dots, if currentSync.mountainGates[id] then "●" else "○")
		end
		progressDotsLbl.Text = "Seals: " .. table.concat(dots, " ")
		progressShiftLbl.Visible = false
	end
end

-- ============================================================================
-- SKULL GHOST DEATH VFX, TRAPS & CANNIBAL ATTACK ANIMATION
-- ============================================================================

local function spawnSkullGhostVfx(deathPos: Vector3)
	EffectsController.playSound("Escape")
	local ghost = MazeProps.buildSkullGhostModel()
	local startCF = CFrame.new(deathPos + Vector3.new(0, 1.5, 0))
	ghost:PivotTo(startCF)
	ghost.Parent = workspace

	local t0 = os.clock()
	local dur = 1.8
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local frac = math.clamp(elapsed / dur, 0, 1)
		if not ghost.Parent or frac >= 1 then
			conn:Disconnect()
			if ghost.Parent then ghost:Destroy() end
			return
		end
		local sway = math.sin(elapsed * 6.5) * 0.65
		local rise = frac * 9.0
		ghost:PivotTo(startCF * CFrame.new(sway, rise, 0) * CFrame.Angles(0, elapsed * 1.4, 0))
		if frac > 0.55 then
			local fade = (frac - 0.55) / 0.45
			for _, d in ipairs(ghost:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Transparency = math.clamp(0.25 + fade * 0.75, 0, 1)
				end
			end
		end
	end)
end

local function playTrapVfx(payload: any)
	if type(payload) ~= "table" then return end
	if payload.kind == "Tripwire" and typeof(payload.cf) == "CFrame" then
		EffectsController.playSound("UiClick")
		local cf: CFrame = payload.cf
		local w = tonumber(payload.width) or 16
		task.delay(0.15, function()
			EffectsController.playSound("Cast")
			for i = -1, 1, 2 do
				local dart = Instance.new("Part")
				dart.Name = "VolcanoTrapDart"
				dart.Size = Vector3.new(1.8, 0.16, 0.16)
				dart.Color = Color3.fromRGB(255, 118, 42)
				dart.Material = Enum.Material.Neon
				dart.Anchored = true
				dart.CanCollide = false
				dart.CanQuery = false
				dart.CanTouch = false
				dart.CastShadow = false
				local startCF = cf * CFrame.new(-w * 0.45 * i, 2.2, 0)
				local endCF = cf * CFrame.new(w * 0.45 * i, 2.2, 0)
				dart.CFrame = startCF
				dart.Parent = workspace
				TweenService:Create(dart, TweenInfo.new(0.16, Enum.EasingStyle.Linear), { CFrame = endCF }):Play()
				task.delay(0.20, function() if dart.Parent then dart:Destroy() end end)
			end
		end)
	elseif payload.kind == "WindGust" then
		EffectsController.playSound("TeleportWhoosh")
		local char = localPlayer and localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp and typeof(payload.dir) == "Vector3" then
			hrp.AssemblyLinearVelocity = payload.dir * 42 + Vector3.new(0, 14, 0)
		end
		ToastQueue.push({ text = "💨 Mountain wind gust pushed you back!", color = Palette.Colors.HeaderSky, duration = 2.0, channel = "Center" })
	elseif payload.kind == "TileCrack" then
		EffectsController.playSound("UiError")
		local tile = payload.tile
		if tile and tile:IsA("BasePart") then
			tile.Color = Color3.fromRGB(255, 168, 84)
		end
	elseif payload.kind == "MountainDart" then
		EffectsController.playSound("UiError")
		ToastQueue.push({ text = "⚠️ Pressure-plate dart! Sent back to corridor start.", color = Palette.Colors.HarborBrass, duration = 2.4, channel = "Center" })
	end
end

local function playCannibalEvent(payload: any)
	if type(payload) ~= "table" then return end
	local npcModel = payload.npcModel
	local spawnCF = payload.spawnCF
	local targetPos = payload.targetPos
	if not (npcModel and npcModel:IsA("Model") and typeof(spawnCF) == "CFrame" and typeof(targetPos) == "Vector3") then
		return
	end
	EffectsController.playSound("Chomp")

	local head = npcModel:FindFirstChild("Head") :: BasePart?
	if head then
		local bb = Instance.new("BillboardGui")
		bb.Name = "CannibalBubble"
		bb.Size = UDim2.fromOffset(220, 52)
		bb.StudsOffset = Vector3.new(0, 2.8, 0)
		bb.AlwaysOnTop = true
		bb.Parent = head
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(48, 16, 18)
		lbl.BackgroundTransparency = 0.1
		lbl.BorderSizePixel = 0
		lbl.FontFace = Palette.Fonts.Body
		lbl.TextSize = 15
		lbl.TextColor3 = Color3.fromRGB(255, 118, 98)
		lbl.Text = tostring(payload.bubble or "Human... human... eat... EAT!")
		lbl.Parent = bb
		ChunkyUI.addStroke(lbl, 2, Color3.fromRGB(255, 86, 68))
		task.delay(1.8, function() if bb.Parent then bb:Destroy() end end)
	end

	local dir = Vector3.new(targetPos.X - spawnCF.Position.X, 0, targetPos.Z - spawnCF.Position.Z)
	local lungePos = if dir.Magnitude > 0.5 then spawnCF.Position + dir.Unit * math.min(dir.Magnitude, 7.5) else spawnCF.Position
	local lookCF = CFrame.lookAt(Vector3.new(lungePos.X, spawnCF.Position.Y + 3, lungePos.Z), Vector3.new(targetPos.X, spawnCF.Position.Y + 3, targetPos.Z))
	npcModel:PivotTo(lookCF)
	task.delay(0.85, function()
		if npcModel.Parent then
			npcModel:PivotTo(spawnCF * CFrame.new(0, 3, 0))
		end
	end)
end

local function playNpcMazeEvent(payload: any)
	if type(payload) ~= "table" then return end
	if payload.kind == "PatrolAggro" then
		EffectsController.playSound("Chomp")
		ToastQueue.push({ text = "⚠️ Castaway spotted you — RUN!", color = Palette.Colors.DangerAlert, duration = 1.6, channel = "Center" })
		return
	end
	playCannibalEvent(payload)
end

-- ============================================================================
-- 6 INTERACTIVE WOOD-AND-BRASS PUZZLE MODALS
-- ============================================================================

local function openMathModal(data: any)
	closeActivePopup()
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "MazeMathPopup",
		size = UDim2.fromOffset(390, 250),
		title = tostring(data.title or "CONDUIT MATH LOCK"),
		icon3D = "QuestScroll",
		badgeText = string.upper(tostring(data.mazeId or "MAZE")),
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = closeActivePopup,
	})
	activePopup = pop
	pop.popIn(1)

	ChunkyUI.createLabel({
		name = "EqLbl",
		text = tostring(data.equation or "1 + 1 = ?"),
		size = UDim2.new(1, -24, 0, 44),
		position = UDim2.new(0.5, 0, 0, 14),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.fromRGB(255, 224, 136),
		textSize = 24,
		font = Palette.Fonts.Body,
		parent = pop.body,
		zIndex = 36,
	})

	local box = Instance.new("TextBox")
	box.Name = "MathInput"
	box.Size = UDim2.new(0.76, 0, 0, 38)
	box.Position = UDim2.new(0.5, 0, 0, 70)
	box.AnchorPoint = Vector2.new(0.5, 0)
	box.BackgroundColor3 = Palette.HarborModal.CardDark
	box.BorderSizePixel = 0
	box.Text = ""
	box.PlaceholderText = "Enter number..."
	box.PlaceholderColor3 = Palette.HarborModal.MutedSlate
	box.TextColor3 = Color3.new(1, 1, 1)
	box.FontFace = Palette.Fonts.Body
	box.TextSize = 18
	box.ClearTextOnFocus = false
	box.ZIndex = 36
	box.Parent = pop.body
	ChunkyUI.addStroke(box, 1.5, Palette.HarborModal.BrassGold)

	ChunkyUI.createActionButton({
		name = "SubmitMathBtn",
		text = "UNLOCK SEAL",
		variant = "Primary",
		size = UDim2.fromOffset(180, 40),
		position = UDim2.new(0.5, 0, 1, -14),
		anchorPoint = Vector2.new(0.5, 1),
		parent = pop.body,
		zIndex = 36,
		onClick = function()
			EffectsController.playSound("UiClick")
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Math", answer = tonumber(box.Text) })
		end,
	})
end

local function openCrosswordModal(data: any)
	closeActivePopup()
	local words = data.words or {}
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "MazeCrosswordPopup",
		size = UDim2.fromOffset(540, 390),
		title = "HARBOR CIPHER CROSSWORD",
		icon3D = "QuestScroll",
		badgeText = "VOLCANO GATE",
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = closeActivePopup,
	})
	activePopup = pop
	pop.popIn(1)

	local inputs: { [string]: TextBox } = {}
	local y = 8
	for _, w in ipairs(words) do
		local clueLbl = ChunkyUI.createLabel({
			name = "Clue_" .. w.id,
			text = string.format("[%s • %s (%d)] %s", w.id, w.dir, w.len, w.clue),
			size = UDim2.new(1, -180, 0, 44),
			position = UDim2.fromOffset(12, y),
			textColor = Color3.fromRGB(228, 236, 248),
			textSize = 12,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = pop.body,
			zIndex = 36,
		})
		clueLbl.TextWrapped = true

		local tb = Instance.new("TextBox")
		tb.Name = "WordBox_" .. w.id
		tb.Size = UDim2.fromOffset(146, 34)
		tb.Position = UDim2.new(1, -12, 0, y + 5)
		tb.AnchorPoint = Vector2.new(1, 0)
		tb.BackgroundColor3 = Palette.HarborModal.CardDark
		tb.BorderSizePixel = 0
		tb.Text = ""
		tb.PlaceholderText = string.rep("_", w.len)
		tb.PlaceholderColor3 = Palette.HarborModal.MutedSlate
		tb.TextColor3 = Color3.fromRGB(255, 224, 132)
		tb.FontFace = Palette.Fonts.Body
		tb.TextSize = 14
		tb.ZIndex = 36
		tb.Parent = pop.body
		ChunkyUI.addStroke(tb, 1.5, Palette.HarborModal.BrassGold)
		inputs[w.id] = tb
		y += 58
	end

	ChunkyUI.createActionButton({
		name = "SubmitCrosswordBtn",
		text = "VERIFY CIPHER",
		variant = "Gold",
		size = UDim2.fromOffset(196, 40),
		position = UDim2.new(0.5, 0, 1, -12),
		anchorPoint = Vector2.new(0.5, 1),
		parent = pop.body,
		zIndex = 36,
		onClick = function()
			EffectsController.playSound("UiClick")
			local ans: { [string]: string } = {}
			for id, tb in pairs(inputs) do
				ans[id] = tb.Text
			end
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Crossword", answers = ans })
		end,
	})
end

local function openDisentangleModal(data: any)
	closeActivePopup()
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "MazeUntanglePopup",
		size = UDim2.fromOffset(460, 410),
		title = "CONDUIT DISENTANGLEMENT",
		icon3D = "QuestScroll",
		badgeText = "0 CROSSINGS",
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = closeActivePopup,
	})
	activePopup = pop
	pop.popIn(1)

	local nodes: { { x: number, y: number } } = {}
	for _, n in ipairs(data.nodes or {}) do
		table.insert(nodes, { x = n.x, y = n.y })
	end
	local edges: { { number } } = data.edges or {}

	local statusLbl = ChunkyUI.createLabel({
		name = "CrossingsLbl",
		text = "Tap any 2 nodes to swap until 0 lines cross!",
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.new(0.5, 0, 0, 6),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.fromRGB(255, 224, 136),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = pop.body,
		zIndex = 36,
	})

	local canvas = Instance.new("Frame")
	canvas.Name = "UntangleCanvas"
	canvas.Size = UDim2.new(1, -24, 0, 260)
	canvas.Position = UDim2.new(0.5, 0, 0, 34)
	canvas.AnchorPoint = Vector2.new(0.5, 0)
	canvas.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	canvas.BorderSizePixel = 0
	canvas.ZIndex = 35
	canvas.Parent = pop.body
	ChunkyUI.addStroke(canvas, 2, Palette.HarborModal.CardBorder)

	local selectedIdx: number? = nil
	local nodeBtns: { TextButton } = {}
	local lineFrames: { Frame } = {}

	local function redraw()
		for _, lf in ipairs(lineFrames) do lf:Destroy() end
		table.clear(lineFrames)
		local crossings = MazeConfig.countEdgeCrossings(nodes, edges)
		statusLbl.Text = if crossings == 0
			then "✨ 0 Crossings! Click ALIGN CONDUIT!"
			else string.format("Crossings remaining: %d (tap 2 nodes to swap)", crossings)
		statusLbl.TextColor3 = if crossings == 0 then Color3.fromRGB(116, 238, 152) else Color3.fromRGB(255, 198, 108)

		local cW, cH = 412, 260
		for _, e in ipairs(edges) do
			local a, b = nodes[e[1]], nodes[e[2]]
			if a and b then
				local p1 = Vector2.new(a.x * cW, a.y * cH)
				local p2 = Vector2.new(b.x * cW, b.y * cH)
				local mid = (p1 + p2) * 0.5
				local len = (p2 - p1).Magnitude
				local ang = math.deg(math.atan2(p2.Y - p1.Y, p2.X - p1.X))
				local line = Instance.new("Frame")
				line.Size = UDim2.fromOffset(math.max(2, len), 3)
				line.Position = UDim2.fromOffset(mid.X, mid.Y)
				line.AnchorPoint = Vector2.new(0.5, 0.5)
				line.Rotation = ang
				line.BorderSizePixel = 0
				line.BackgroundColor3 = if crossings == 0 then Color3.fromRGB(98, 238, 255) else Color3.fromRGB(255, 118, 52)
				line.ZIndex = 36
				line.Parent = canvas
				table.insert(lineFrames, line)
			end
		end
		for idx, btn in ipairs(nodeBtns) do
			local np = nodes[idx]
			btn.Position = UDim2.fromScale(np.x, np.y)
			btn.BackgroundColor3 = if selectedIdx == idx then Palette.HarborModal.BrassGold else Color3.fromRGB(52, 138, 206)
		end
	end

	for idx, np in ipairs(nodes) do
		local btn = Instance.new("TextButton")
		btn.Name = "Node_" .. tostring(idx)
		btn.Size = UDim2.fromOffset(26, 26)
		btn.Position = UDim2.fromScale(np.x, np.y)
		btn.AnchorPoint = Vector2.new(0.5, 0.5)
		btn.BackgroundColor3 = Color3.fromRGB(52, 138, 206)
		btn.BorderSizePixel = 0
		btn.Text = tostring(idx)
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.FontFace = Palette.Fonts.Body
		btn.TextSize = 12
		btn.ZIndex = 38
		btn.Parent = canvas
		ChunkyUI.addStroke(btn, 2, Color3.new(1, 1, 1))
		btn.MouseButton1Click:Connect(function()
			EffectsController.playSound("UiClick")
			if not selectedIdx then
				selectedIdx = idx
			elseif selectedIdx == idx then
				selectedIdx = nil
			else
				local a = nodes[selectedIdx]
				local b = nodes[idx]
				nodes[selectedIdx], nodes[idx] = b, a
				selectedIdx = nil
			end
			redraw()
		end)
		table.insert(nodeBtns, btn)
	end
	redraw()

	ChunkyUI.createActionButton({
		name = "SubmitUntangleBtn",
		text = "ALIGN CONDUIT",
		variant = "Primary",
		size = UDim2.fromOffset(186, 40),
		position = UDim2.new(0.5, 0, 1, -10),
		anchorPoint = Vector2.new(0.5, 1),
		parent = pop.body,
		zIndex = 36,
		onClick = function()
			EffectsController.playSound("UiClick")
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Disentangle", nodes = nodes })
		end,
	})
end

local function openTicTacToeModal(data: any)
	closeActivePopup()
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "MazeTttPopup",
		size = UDim2.fromOffset(360, 360),
		title = "TRIAL OF THE TWO DOORS",
		icon3D = "QuestScroll",
		badgeText = "TIC-TAC-TOE",
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = closeActivePopup,
	})
	activePopup = pop
	pop.popIn(1)

	ChunkyUI.createLabel({
		name = "TttStatus",
		text = tostring(data.status or "Your turn (X)"),
		size = UDim2.new(1, -24, 0, 28),
		position = UDim2.new(0.5, 0, 0, 6),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.fromRGB(255, 224, 136),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = pop.body,
		zIndex = 36,
	})

	local board: { number } = data.board or { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
	local grid = Instance.new("Frame")
	grid.Size = UDim2.fromOffset(222, 222)
	grid.Position = UDim2.new(0.5, 0, 0, 44)
	grid.AnchorPoint = Vector2.new(0.5, 0)
	grid.BackgroundTransparency = 1
	grid.ZIndex = 35
	grid.Parent = pop.body

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(68, 68)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.Parent = grid

	for idx = 1, 9 do
		local v = board[idx]
		local txt = if v == 1 then "X" elseif v == 2 then "O" else ""
		local col = if v == 1 then Color3.fromRGB(98, 232, 255) elseif v == 2 then Color3.fromRGB(255, 112, 72) else Palette.HarborModal.CardDark
		local cell = Instance.new("TextButton")
		cell.Size = UDim2.fromOffset(68, 68)
		cell.BackgroundColor3 = col
		cell.BorderSizePixel = 0
		cell.Text = txt
		cell.FontFace = Palette.Fonts.Body
		cell.TextSize = 26
		cell.TextColor3 = Color3.new(1, 1, 1)
		cell.ZIndex = 36
		cell.Parent = grid
		ChunkyUI.addStroke(cell, 2, Palette.HarborModal.BrassGold)
		cell.MouseButton1Click:Connect(function()
			if v == 0 and not data.done then
				EffectsController.playSound("UiClick")
				Net.get("MazeTicTacToeMove"):FireServer(idx)
			end
		end)
	end
	if data.done then
		task.delay(1.8, closeActivePopup)
	end
end

local function openQuizModal(data: any)
	closeActivePopup()
	local isVolcano = data.mazeId == "Volcano"
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "MazeQuizPopup",
		size = UDim2.fromOffset(500, 370),
		title = if isVolcano then "WORTHINESS TRIAL" else "MOUNTAINEER'S CHECK",
		icon3D = "QuestScroll",
		badgeText = string.format("QUESTION %d/%d", tonumber(data.qNum) or 1, tonumber(data.qTotal) or 1),
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = closeActivePopup,
	})
	activePopup = pop
	pop.popIn(1)

	local strikes = tonumber(data.strikes) or 0
	local qLbl = ChunkyUI.createLabel({
		name = "QuizPrompt",
		text = tostring(data.prompt or ""),
		size = UDim2.new(1, -28, 0, 74),
		position = UDim2.new(0.5, 0, 0, 10),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.new(1, 1, 1),
		textSize = 14,
		font = Palette.Fonts.Body,
		parent = pop.body,
		zIndex = 36,
	})
	qLbl.TextWrapped = true

	if strikes > 0 then
		ChunkyUI.createLabel({
			name = "LastChanceWarn",
			text = "⚠️ One final chance remains!",
			size = UDim2.new(1, -28, 0, 20),
			position = UDim2.new(0.5, 0, 0, 84),
			anchorPoint = Vector2.new(0.5, 0),
			textColor = Color3.fromRGB(255, 118, 92),
			textSize = 12,
			font = Palette.Fonts.Body,
			parent = pop.body,
			zIndex = 36,
		})
	end

	local letters = { "A", "B", "C", "D" }
	for idx, choiceText in ipairs(data.choices or {}) do
		ChunkyUI.createActionButton({
			name = "Choice_" .. tostring(idx),
			text = string.format("%s)  %s", letters[idx] or "?", tostring(choiceText)),
			variant = "Secondary",
			size = UDim2.new(1, -32, 0, 42),
			position = UDim2.new(0.5, 0, 0, 110 + (idx - 1) * 48),
			anchorPoint = Vector2.new(0.5, 0),
			parent = pop.body,
			zIndex = 36,
			onClick = function()
				EffectsController.playSound("UiClick")
				Net.get("MazeSubmitQuiz"):FireServer(idx)
			end,
		})
	end
end

local function openMirrorModal(data: any)
	closeActivePopup()
	local angles = {
		tonumber((data.angles or {})[1]) or 0,
		tonumber((data.angles or {})[2]) or 45,
		tonumber((data.angles or {})[3]) or 90,
	}
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "MazeMirrorPopup",
		size = UDim2.fromOffset(420, 290),
		title = "CRYSTAL MIRROR ALIGNMENT",
		icon3D = "QuestScroll",
		badgeText = "MOUNTAIN GATE",
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = closeActivePopup,
	})
	activePopup = pop
	pop.popIn(1)

	local infoLbl = ChunkyUI.createLabel({
		name = "MirrorHint",
		text = "Rotate Mirrors 1, 2 & 3 until the Sunlight Beam hits the Sensor!",
		size = UDim2.new(1, -24, 0, 36),
		position = UDim2.new(0.5, 0, 0, 10),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.fromRGB(168, 232, 255),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = pop.body,
		zIndex = 36,
	})
	infoLbl.TextWrapped = true

	local btns: { TextButton } = {}
	for i = 1, 3 do
		local b, lbl = ChunkyUI.createActionButton({
			name = "MirrorBtn_" .. tostring(i),
			text = string.format("Mirror %d: %d°", i, angles[i]),
			variant = "Secondary",
			size = UDim2.fromOffset(112, 76),
			position = UDim2.new(0, 26 + (i - 1) * 124, 0, 74),
			parent = pop.body,
			zIndex = 36,
			onClick = function()
				EffectsController.playSound("UiClick")
				angles[i] = (angles[i] + 45) % 180
				lbl.Text = string.format("Mirror %d: %d°", i, angles[i])
			end,
		})
		table.insert(btns, b)
	end

	ChunkyUI.createActionButton({
		name = "SubmitMirrorsBtn",
		text = "TEST SUNLIGHT BEAM",
		variant = "Primary",
		size = UDim2.fromOffset(200, 40),
		position = UDim2.new(0.5, 0, 1, -14),
		anchorPoint = Vector2.new(0.5, 1),
		parent = pop.body,
		zIndex = 36,
		onClick = function()
			EffectsController.playSound("UiClick")
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Mirror", angles = angles })
		end,
	})
end

local function openMountaineerModal()
	closeActivePopup()
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "MountaineerModal",
		size = UDim2.fromOffset(440, 250),
		title = "BEPPE THE MOUNTAINEER",
		icon3D = "QuestScroll",
		badgeText = "MOUNTAIN RIDDLE",
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = closeActivePopup,
	})
	activePopup = pop
	pop.popIn(1)

	local bodyLbl = ChunkyUI.createLabel({
		name = "RiddleText",
		text = "\"Hehe! Follow the swaying sea-crystal lanterns toward the rising northeast sun — or grab my shortcut gold if you dare!\"",
		size = UDim2.new(1, -24, 0, 78),
		position = UDim2.new(0.5, 0, 0, 12),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.new(1, 1, 1),
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = pop.body,
		zIndex = 36,
	})
	bodyLbl.TextWrapped = true

	ChunkyUI.createActionButton({
		name = "ThanksBtn",
		text = "Follow Lanterns (Thanks!)",
		variant = "Primary",
		size = UDim2.fromOffset(186, 40),
		position = UDim2.new(0, 18, 1, -14),
		anchorPoint = Vector2.new(0, 1),
		parent = pop.body,
		zIndex = 36,
		onClick = function()
			closeActivePopup()
			ToastQueue.push({ text = "💡 Beppe: Follow the swaying blue lanterns to the NE corner!", color = Palette.Colors.HeaderSky, duration = 3.5, channel = "Center" })
		end,
	})
	ChunkyUI.createActionButton({
		name = "GreedyBtn",
		text = "Take Shortcut Gold",
		variant = "Gold",
		size = UDim2.fromOffset(172, 40),
		position = UDim2.new(1, -18, 1, -14),
		anchorPoint = Vector2.new(1, 1),
		parent = pop.body,
		zIndex = 36,
		onClick = function()
			closeActivePopup()
			EffectsController.playSound("TeleportWhoosh")
			Net.get("MazeMountaineerChoice"):FireServer("Greedy")
			ToastQueue.push({ text = "😜 Beppe's prank! Warped 1 hallway back!", color = Palette.Colors.HarborBrass, duration = 3.0, channel = "Center" })
		end,
	})
end

function MazeController.Init()
	local pgui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	mazeGui = Instance.new("ScreenGui")
	mazeGui.Name = "HarborMazeGui"
	mazeGui.ResetOnSpawn = false
	mazeGui.IgnoreGuiInset = true
	mazeGui.DisplayOrder = 26
	mazeGui.Parent = pgui

	progressPill = Instance.new("Frame")
	progressPill.Name = "MazeProgressPill"
	progressPill.Size = UDim2.fromOffset(276, 52)
	progressPill.Position = UDim2.new(0.5, 0, 0, 76)
	progressPill.AnchorPoint = Vector2.new(0.5, 0)
	progressPill.BackgroundColor3 = Palette.HarborModal.FrameBg
	progressPill.BorderSizePixel = 0
	progressPill.Visible = false
	progressPill.ZIndex = 20
	progressPill.Parent = mazeGui
	ChunkyUI.applyPixelChrome(progressPill, {
		steps = 1,
		pixelSize = 2,
		bgColor = Palette.HarborModal.FrameBg,
		borderColor = Palette.HarborModal.BrassGold,
	})

	progressTitleLbl = ChunkyUI.createLabel({
		name = "Title",
		text = "VOLCANO LABYRINTH",
		size = UDim2.new(1, -12, 0, 20),
		position = UDim2.fromOffset(6, 4),
		textColor = Color3.fromRGB(255, 224, 142),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = progressPill,
		zIndex = 22,
	})
	progressDotsLbl = ChunkyUI.createLabel({
		name = "Dots",
		text = "Conduit Gates: ○ ○ ○ ○ ○",
		size = UDim2.new(1, -12, 0, 16),
		position = UDim2.fromOffset(6, 24),
		textColor = Color3.new(1, 1, 1),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = progressPill,
		zIndex = 22,
	})
	progressShiftLbl = ChunkyUI.createLabel({
		name = "ShiftTimer",
		text = "",
		size = UDim2.new(1, -12, 0, 14),
		position = UDim2.fromOffset(6, 38),
		textColor = Color3.fromRGB(255, 132, 92),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = progressPill,
		zIndex = 22,
	})

	Net.get("MazeStateSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		currentSync = payload
		syncReceivedAt = os.clock()
		applyPerPlayerDoors()
		if payload.surgeStage then
			EffectsController.playSound("Upgrade")
		end
	end)

	Net.get("MazeOpenPuzzle").OnClientEvent:Connect(function(data)
		if type(data) ~= "table" then return end
		if data.kind == "Math" then openMathModal(data)
		elseif data.kind == "Crossword" then openCrosswordModal(data)
		elseif data.kind == "Disentangle" then openDisentangleModal(data)
		elseif data.kind == "TicTacToe" then openTicTacToeModal(data)
		elseif data.kind == "Quiz" then openQuizModal(data)
		elseif data.kind == "Mirror" then openMirrorModal(data)
		elseif data.kind == "Mountaineer" then openMountaineerModal()
		end
	end)

	Net.get("MazePuzzleFeedback").OnClientEvent:Connect(function(fb)
		if type(fb) ~= "table" then return end
		if fb.closeModal then closeActivePopup() end
		EffectsController.playSound(if fb.ok then (if fb.worthy then "LevelUp" else "Upgrade") else "UiError")
		if fb.message and fb.message ~= "" then
			ToastQueue.push({
				text = tostring(fb.message),
				color = if fb.ok then Palette.Colors.Success else Palette.Colors.DangerAlert,
				duration = 3.0,
				channel = "Center",
			})
		end
	end)

	Net.get("MazeDeathVfx").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and typeof(payload.pos) == "Vector3" then
			spawnSkullGhostVfx(payload.pos)
		end
	end)

	Net.get("MazeTrapTriggered").OnClientEvent:Connect(playTrapVfx)
	Net.get("MazeNpcEvent").OnClientEvent:Connect(playNpcMazeEvent)

	Net.get("MazeShiftWarning").OnClientEvent:Connect(function(payload)
		local sec = if type(payload) == "table" then tonumber(payload.seconds) or 30 else 30
		if detectInsideMaze() == "Volcano" then
			EffectsController.playSound("Horn")
			ToastQueue.push({
				text = string.format("🌋 Volcano Shift in %ds! Gates & doors will reset!", sec),
				color = Palette.Colors.DangerAlert,
				duration = 5.0,
				channel = "Center",
			})
		end
	end)

	local cachedVLab: Instance? = nil
	local cachedMagmaVeins: { BasePart } = {}
	local cachedGeysers: { Model } = {}
	local cachedBlades: { Model } = {}
	local cachedPatrols: { Model } = {}
	local cachedMLab: Instance? = nil
	local cachedLanternRibbons: { BasePart } = {}
	local cachedBoulders: { Model } = {}
	local cachedFrosts: { BasePart } = {}
	local prevMaxZoom: number? = nil
	local lastMazeZone: string = ""
	local frostSlideVel = Vector3.zero

	workspace:GetAttributeChangedSignal("VolcanoShiftEpoch"):Connect(function()
		cachedVLab = nil
		table.clear(cachedMagmaVeins)
		table.clear(cachedGeysers)
		table.clear(cachedBlades)
		table.clear(cachedPatrols)
		task.delay(0.35, applyPerPlayerDoors)
	end)

	-- Cavern atmosphere detection + MazeLight culling + Client Trap Motion + Frost Physics
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		local zone = detectInsideMaze()

		-- Smooth slick FrostPatch momentum slide (every frame while in Mountain)
		if zone == "Mountain" and localPlayer and localPlayer.Character then
			local hrp = localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local onFrost = false
				for _, fp in ipairs(cachedFrosts) do
					if fp.Parent and math.abs(hrp.Position.X - fp.Position.X) <= fp.Size.X * 0.5 and math.abs(hrp.Position.Z - fp.Position.Z) <= fp.Size.Z * 0.5 and math.abs(hrp.Position.Y - fp.Position.Y) <= 5.5 then
						onFrost = true
						break
					end
				end
				if onFrost then
					local vel = hrp.AssemblyLinearVelocity
					local horiz = Vector3.new(vel.X, 0, vel.Z)
					if frostSlideVel.Magnitude > horiz.Magnitude then
						local blended = frostSlideVel:Lerp(horiz, math.clamp(dt * 1.4, 0, 1))
						hrp.AssemblyLinearVelocity = Vector3.new(blended.X, vel.Y, blended.Z)
					end
					frostSlideVel = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
				else
					frostSlideVel = Vector3.zero
				end
			end
		end

		if accum < 0.08 then return end
		accum = 0
		if Lighting:GetAttribute("_ActiveMazeZone") ~= zone then
			Lighting:SetAttribute("_ActiveMazeZone", zone)
		end
		updateProgressPill(zone)

		-- Camera zoom cap inside mazes (prevents wall/ceiling sky clipping, preserves First-Person 0.5)
		if zone ~= lastMazeZone then
			if zone ~= "" and lastMazeZone == "" and localPlayer then
				prevMaxZoom = localPlayer.CameraMaxZoomDistance
				localPlayer.CameraMaxZoomDistance = 14
			elseif zone == "" and lastMazeZone ~= "" and localPlayer and prevMaxZoom then
				localPlayer.CameraMaxZoomDistance = prevMaxZoom
				prevMaxZoom = nil
			end
			lastMazeZone = zone
		end

		-- Cull MazeLights strictly to active maze & PerfTier distance
		local tier = getPerfTier()
		local lightMaxDist = if tier == 0 then 75 elseif tier == 1 then 60 elseif tier == 2 then 45 else 30
		local lpChar = if localPlayer then localPlayer.Character else nil
		local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		for _, inst in ipairs(CollectionService:GetTagged("MazeLight")) do
			if inst:IsA("PointLight") then
				if zone == "" or inst:GetAttribute("MazeId") ~= zone or not lpHrp then
					inst.Enabled = false
				else
					local par = inst.Parent
					local pos = if par and par:IsA("BasePart") then par.Position else nil
					inst.Enabled = pos ~= nil and (pos - lpHrp.Position).Magnitude <= lightMaxDist
				end
			end
		end

		local t = os.clock()
		if zone == "Volcano" then
			local messina = workspace:FindFirstChild("MessinaStraitsZone")
			local vLab = if messina then messina:FindFirstChild("VolcanoLabyrinth", true) else nil
			if vLab then
				if cachedVLab ~= vLab then
					cachedVLab = vLab
					table.clear(cachedMagmaVeins)
					table.clear(cachedGeysers)
					table.clear(cachedBlades)
					table.clear(cachedPatrols)
					for _, d in ipairs(vLab:GetDescendants()) do
						if d:IsA("BasePart") and d.Name == "MagmaVein" then
							table.insert(cachedMagmaVeins, d)
						elseif d:IsA("Model") and d.Name == "MagmaGeyserVent" then
							table.insert(cachedGeysers, d)
						elseif d:IsA("Model") and d.Name == "ObsidianSweeperBlade" then
							table.insert(cachedBlades, d)
						elseif d:IsA("Model") and string.sub(d.Name, 1, 15) == "CannibalPatrol_" then
							table.insert(cachedPatrols, d)
						end
					end
				end
				if tier < 3 then
					local pulseWave = (t * 0.4) % 1
					for _, d in ipairs(cachedMagmaVeins) do
						if d.Parent then
							local b = 0.5 + 0.5 * math.sin((pulseWave * math.pi * 2) - (d.Position.X + d.Position.Z) * 0.04)
							d.Color = Color3.fromRGB(255, math.floor(105 + b * 110), math.floor(24 + b * 64))
						end
					end
				end
				-- Magma Geysers
				local gPeriod = MazeConfig.Volcano.GeyserPeriodSec or 4.6
				local gTele = MazeConfig.Volcano.GeyserTelegraphSec or 1.0
				local gAct = MazeConfig.Volcano.GeyserActiveSec or 1.4
				for _, gm in ipairs(cachedGeysers) do
					local ph = (t + (tonumber(gm:GetAttribute("PhaseOffset")) or 0)) % gPeriod
					local core = gm:FindFirstChild("GeyserCore") :: BasePart?
					local plume = gm:FindFirstChild("GeyserPlume") :: BasePart?
					if ph < gTele then
						if core then core.Color = Color3.fromRGB(255, 196, 62) end
						if plume then plume.Transparency = 0.85 end
					elseif ph < gTele + gAct then
						if core then core.Color = Color3.fromRGB(255, 72, 20) end
						if plume then plume.Transparency = 0.12 end
					else
						if core then core.Color = Color3.fromRGB(168, 62, 24) end
						if plume then plume.Transparency = 1.0 end
					end
				end
				-- Sweeping Blades
				local blPeriod = MazeConfig.Volcano.BladePeriodSec or 3.2
				for _, bm in ipairs(cachedBlades) do
					local baseCF = bm:GetAttribute("BaseCF")
					local off = tonumber(bm:GetAttribute("PhaseOffset")) or 0
					if typeof(baseCF) == "CFrame" then
						local ang = math.sin((t + off) / blPeriod * math.pi * 2) * math.rad(48)
						bm:PivotTo(baseCF * CFrame.new(0, 13.0, 0) * CFrame.Angles(0, 0, ang) * CFrame.new(0, -13.0, 0))
					end
				end
				-- Patrolling Cannibals
				for _, pm in ipairs(cachedPatrols) do
					local wpA = pm:GetAttribute("WpA")
					local wpB = pm:GetAttribute("WpB")
					if typeof(wpA) == "Vector3" and typeof(wpB) == "Vector3" then
						local alpha = 0.5 - 0.5 * math.cos(t * 0.75)
						local curPos = wpA:Lerp(wpB, alpha)
						local dir = if math.sin(t * 0.75) >= 0 then (wpB - wpA) else (wpA - wpB)
						if dir.Magnitude > 0.1 then
							pm:PivotTo(CFrame.lookAt(curPos + Vector3.new(0, 3, 0), curPos + Vector3.new(0, 3, 0) + dir.Unit))
						end
					end
				end
			end
		elseif zone == "Mountain" then
			local messina = workspace:FindFirstChild("MessinaStraitsZone")
			local mLab = if messina then messina:FindFirstChild("MountainLabyrinth", true) else nil
			if mLab then
				if cachedMLab ~= mLab then
					cachedMLab = mLab
					table.clear(cachedLanternRibbons)
					table.clear(cachedBoulders)
					table.clear(cachedFrosts)
					for _, d in ipairs(mLab:GetDescendants()) do
						if d:IsA("BasePart") and d:GetAttribute("IsLanternRibbon") == true then
							table.insert(cachedLanternRibbons, d)
						elseif d:IsA("Model") and d.Name == "RollingBoulder" then
							table.insert(cachedBoulders, d)
						elseif d:IsA("BasePart") and d:GetAttribute("IsFrostPatch") == true then
							table.insert(cachedFrosts, d)
						end
					end
				end
				if tier < 3 then
					for _, d in ipairs(cachedLanternRibbons) do
						if d.Parent then
							local sway = math.sin(t * 2.2 + d.Position.X * 0.1) * math.rad(14)
							d.CFrame = CFrame.new(d.Position) * CFrame.Angles(sway, 0, sway * 0.6)
						end
					end
				end
				-- Rolling Boulders
				local bPeriod = MazeConfig.Mountain.BoulderPeriodSec or 5.5
				for _, bm in ipairs(cachedBoulders) do
					local sPos = bm:GetAttribute("StartPos")
					local ePos = bm:GetAttribute("EndPos")
					if typeof(sPos) == "Vector3" and typeof(ePos) == "Vector3" then
						local alpha = 0.5 - 0.5 * math.cos((t / bPeriod) * math.pi * 2)
						local pos = sPos:Lerp(ePos, alpha)
						bm:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, -alpha * math.pi * 4))
					end
				end
			end
		end
	end)
end

return MazeController
