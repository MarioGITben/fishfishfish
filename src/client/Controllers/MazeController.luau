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
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local MazeConfig = require(Shared.Config.MazeConfig)
local PerfConfig = require(Shared.Config.PerfConfig)
local PropModels = Shared.Util:WaitForChild("PropModels")
local MazeProps = require(PropModels:WaitForChild("MazeProps"))

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local localPlayer = Players.LocalPlayer

local MazeController = {}

local mazeGui: ScreenGui -- Modal ScreenGui (DisplayOrder = 20, strictly below ToastQueue at 22!)
local mazeHudGui: ScreenGui -- Progress Pill ScreenGui (DisplayOrder = 18, DeviceSafeInsets)
local mazeDeathGui: ScreenGui -- Death Flash & Banner ScreenGui (DisplayOrder = 46, above all HUD)
local activePopup: any = nil
local activeNpcAnchorPos: Vector3? = nil
local activeNpcDismissCb: (() -> ())? = nil
local beppePrankUntil = 0
local deathBannerGen = 0
local lastPillTitle = ""
local lastPillDots = ""
local lastPillShift = ""
local activeTttCells: { TextButton }? = nil
local activeTttStatusLbl: TextLabel? = nil
local activeTttDone = false
local activeQuizPopup: any = nil
local activeQuizWarnLbl: TextLabel? = nil
local progressPill: Frame
local progressPillScale: UIScale
local progressTitleLbl: TextLabel
local progressDotsLbl: TextLabel
local progressShiftLbl: TextLabel
local deathFlashOverlay: Frame
local deathBannerFrame: Frame
local deathBannerLbl: TextLabel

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

local function closeActivePopup(fromUserDismiss: boolean?)
	local dismissCb = if fromUserDismiss then activeNpcDismissCb else nil
	activeNpcAnchorPos = nil
	activeNpcDismissCb = nil
	activeTttCells = nil
	activeTttStatusLbl = nil
	activeTttDone = false
	activeQuizPopup = nil
	activeQuizWarnLbl = nil
	if activePopup then
		local target = activePopup.frame or activePopup.root
		pcall(function() if target then target:Destroy() end end)
		activePopup = nil
	end
	if UIState.get().activeMenu == "MazePuzzle" then
		UIState.closeMenu()
	end
	if dismissCb then
		task.spawn(dismissCb)
	end
end

local function registerMazeModalOpen()
	if UIState.get().activeMenu ~= "MazePuzzle" then
		UIState.openMenu("MazePuzzle")
	end
end

local function scalePopupForViewport(pop: any, baseW: number, baseH: number)
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	local sc = math.clamp(math.min((vpW - 28) / (baseW + 20), (vpH - 28) / (baseH + 20)), 0.64, 1.0)
	pop.popIn(sc)
end

local function applyPerPlayerDoors()
	local trueForkSide = tostring(workspace:GetAttribute("VolcanoTrueForkSide") or "Right")

	for _, desc in ipairs(CollectionService:GetTagged("MazeDoor")) do
		if desc:IsA("BasePart") then
			local gateId = desc:GetAttribute("GateId")
			local mazeId = desc:GetAttribute("MazeId")
			local closedY = tonumber(desc:GetAttribute("ClosedY"))
			if type(gateId) == "string" and type(mazeId) == "string" and closedY then
				local unlocked = if mazeId == "Volcano"
					then (currentSync.volcanoGates[gateId] == true)
					else (currentSync.mountainGates[gateId] == true)
				local forkSide = desc:GetAttribute("ForkSide")
				local openY = tonumber(desc:GetAttribute("OpenY")) or (closedY - 15.2)
				local targetY = if unlocked then openY else closedY
				local targetPos = Vector3.new(desc.Position.X, targetY, desc.Position.Z)
				if (desc.Position - targetPos).Magnitude > 0.25 then
					TweenService:Create(desc, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Position = targetPos,
					}):Play()
				end
				desc.CanCollide = not unlocked

				-- Move & fade DoorRune simultaneously with door so it NEVER floats mid-air!
				local rune = desc:FindFirstChild("DoorRune")
				if rune and rune:IsA("BasePart") then
					local runeClosedY = tonumber(rune:GetAttribute("ClosedY")) or (closedY - 1.2)
					local runeOpenY = tonumber(rune:GetAttribute("OpenY")) or (openY - 1.2)
					local runeTargetPos = Vector3.new(desc.Position.X, if unlocked then runeOpenY else runeClosedY, desc.Position.Z)
					if type(forkSide) == "string" and unlocked then
						rune.Color = if forkSide == trueForkSide
							then Color3.fromRGB(255, 198, 68)
							else Color3.fromRGB(118, 52, 42)
					end
					TweenService:Create(rune, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Position = runeTargetPos,
						Transparency = if unlocked then 1 else 0,
					}):Play()
				end

				-- Disable ProximityPrompt locally once unlocked so prompt never lingers on open doorways!
				for _, child in ipairs(desc:GetChildren()) do
					if child:IsA("ProximityPrompt") then
						child.Enabled = not unlocked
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
	if p.X >= mx0 - 8 and p.X <= mx1 + 8 and p.Z >= mz0 - 8 and p.Z <= mz1 + 4 and p.Y <= m.origin.Y + m.wallHeight + 6 then
		return "Mountain"
	end
	return ""
end

local VOLCANO_GATE_IDS = { "Volcano_Math", "Volcano_Crossword", "Volcano_Untangle", "Volcano_TTT", "Volcano_Worthiness" }
local MOUNTAIN_GATE_IDS = { "Mountain_Math", "Mountain_Mirrors", "Mountain_Quiz" }

local function updateProgressPill(zone: "Volcano" | "Mountain" | "")
	if not progressPill then return end
	if zone == "" or UIState.get().hudHidden then
		progressPill.Visible = false
		return
	end
	progressPill.Visible = true
	if zone == "Volcano" then
		local tTxt = "🔥 VOLCANO LABYRINTH"
		if lastPillTitle ~= tTxt then
			lastPillTitle = tTxt
			progressTitleLbl.Text = tTxt
		end
		local dStr = "Conduit Gates:"
		for _, id in ipairs(VOLCANO_GATE_IDS) do
			dStr ..= (if currentSync.volcanoGates[id] then " ●" else " ○")
		end
		if lastPillDots ~= dStr then
			lastPillDots = dStr
			progressDotsLbl.Text = dStr
		end
		local rem = math.max(0, math.floor(currentSync.nextShiftIn - (os.clock() - syncReceivedAt)))
		if rem <= 300 then
			progressShiftLbl.Visible = true
			local sTxt = string.format("Shift in %d:%02d", math.floor(rem / 60), rem % 60)
			if lastPillShift ~= sTxt then
				lastPillShift = sTxt
				progressShiftLbl.Text = sTxt
			end
		else
			progressShiftLbl.Visible = false
		end
	else
		local tTxt = "⛰️ MOUNTAIN LABYRINTH"
		if lastPillTitle ~= tTxt then
			lastPillTitle = tTxt
			progressTitleLbl.Text = tTxt
		end
		local dStr = "Seals:"
		for _, id in ipairs(MOUNTAIN_GATE_IDS) do
			dStr ..= (if currentSync.mountainGates[id] then " ●" else " ○")
		end
		if lastPillDots ~= dStr then
			lastPillDots = dStr
			progressDotsLbl.Text = dStr
		end
		progressShiftLbl.Visible = false
	end
end

-- ============================================================================
-- SKULL GHOST DEATH VFX, TRAPS & CANNIBAL ATTACK ANIMATION
-- ============================================================================

local function spawnFloatingBubble(model: Model?, text: string, bgCol: Color3, strokeCol: Color3, duration: number?)
	if not model or not model.Parent then return end
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then return end
	local old = head:FindFirstChild("MazeNpcBubble")
	if old then old:Destroy() end

	local bb = Instance.new("BillboardGui")
	bb.Name = "MazeNpcBubble"
	bb.Size = UDim2.fromOffset(230, 54)
	bb.StudsOffset = Vector3.new(0, 2.9, 0)
	bb.AlwaysOnTop = true
	bb.Parent = head
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = bgCol
	lbl.BackgroundTransparency = 0.08
	lbl.BorderSizePixel = 0
	lbl.FontFace = Palette.Fonts.Body
	lbl.TextSize = 13
	lbl.TextWrapped = true
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Text = text
	lbl.Parent = bb
	ChunkyUI.addStroke(lbl, 2, strokeCol)
	task.delay(duration or 2.6, function()
		if bb.Parent then bb:Destroy() end
	end)
end

local DEATH_BANNER_TEXT: { [string]: string } = {
	Tripwire = "☠️ IMPALED BY TRIPWIRE DARTS!",
	MagmaGeyser = "🔥 INCINERATED BY MAGMA GEYSER!",
	LavaBridge = "🌋 SWALLOWED BY THE LAVA CHASM!",
	LavaTrap = "🌋 CRUMBLED INTO MOLTEN LAVA!",
	SweepingBlade = "⚔️ SLICED BY OBSIDIAN BLADE!",
	Cannibal = "🦴 AMBUSHED BY A CASTAWAY!",
	CannibalPatrol = "🦴 CAUGHT BY A RAVENOUS CASTAWAY!",
	Worthiness = "⚡ STRUCK DOWN BY THE WORTHINESS SEAL!",
	RollingBoulder = "🪨 CRUSHED BY A ROLLING BOULDER!",
	Fallen = "☠️ YOU FELL INSIDE THE LABYRINTH!",
}

local function spawnDeathBurstVfx(deathPos: Vector3, reason: string, impulseDir: Vector3?)
	if reason == "RollingBoulder" then
		-- Stone dust shockwave ring + flattened impact mark + flying voxel limestone debris
		local dustRing = Instance.new("Part")
		dustRing.Name = "BoulderCrushRing"
		dustRing.Size = Vector3.new(2.2, 0.35, 2.2)
		dustRing.CFrame = CFrame.new(deathPos + Vector3.new(0, -1.8, 0))
		dustRing.Color = Color3.fromRGB(204, 212, 222)
		dustRing.Material = Enum.Material.SmoothPlastic
		dustRing.Transparency = 0.15
		dustRing.Anchored = true
		dustRing.CanCollide = false
		dustRing.CanQuery = false
		dustRing.CanTouch = false
		dustRing.CastShadow = false
		dustRing.Parent = workspace
		TweenService:Create(dustRing, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(15.0, 0.18, 15.0),
			Transparency = 1.0,
		}):Play()
		task.delay(0.62, function() if dustRing.Parent then dustRing:Destroy() end end)

		local crushMark = Instance.new("Part")
		crushMark.Name = "BoulderCrushMark"
		crushMark.Size = Vector3.new(7.4, 0.14, 7.4)
		crushMark.CFrame = CFrame.new(deathPos + Vector3.new(0, -2.6, 0))
		crushMark.Color = Color3.fromRGB(68, 76, 88)
		crushMark.Material = Enum.Material.SmoothPlastic
		crushMark.Transparency = 0.25
		crushMark.Anchored = true
		crushMark.CanCollide = false
		crushMark.CanQuery = false
		crushMark.CanTouch = false
		crushMark.CastShadow = false
		crushMark.Parent = workspace
		TweenService:Create(crushMark, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Transparency = 1.0,
		}):Play()
		task.delay(1.25, function() if crushMark.Parent then crushMark:Destroy() end end)

		local tier = getPerfTier()
		local chunkCount = if tier == 0 then 8 elseif tier == 1 then 5 else 2
		local fwd = if typeof(impulseDir) == "Vector3" and impulseDir.Magnitude > 0.05 then impulseDir.Unit else Vector3.new(1, 0, 0)
		for i = 1, chunkCount do
			local chunk = Instance.new("Part")
			chunk.Name = "BoulderDebris_" .. tostring(i)
			local sz = 0.55 + (i % 3) * 0.35
			chunk.Size = Vector3.new(sz, sz * 0.8, sz * 0.9)
			chunk.Color = if i % 2 == 0 then Color3.fromRGB(118, 126, 136) else Color3.fromRGB(168, 178, 190)
			chunk.Material = Enum.Material.SmoothPlastic
			chunk.Anchored = true
			chunk.CanCollide = false
			chunk.CanQuery = false
			chunk.CanTouch = false
			chunk.CastShadow = false
			local startPos = deathPos + Vector3.new((i % 3 - 1) * 1.1, 0.4, ((i + 1) % 3 - 1) * 1.1)
			chunk.CFrame = CFrame.new(startPos)
			chunk.Parent = workspace
			local spread = Vector3.new((i - chunkCount * 0.5) * 2.2, 3.2 + (i % 3) * 1.6, ((i * 3) % 5 - 2) * 2.0)
			local endPos = startPos + fwd * (6 + (i % 4) * 2.5) + spread
			TweenService:Create(chunk, TweenInfo.new(0.62, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(endPos) * CFrame.Angles(i * 1.3, i * 2.1, i * 0.9),
				Transparency = 1.0,
			}):Play()
			task.delay(0.7, function() if chunk.Parent then chunk:Destroy() end end)
		end
		return
	end

	local col = if reason == "Tripwire" or reason == "SweepingBlade"
		then Color3.fromRGB(255, 68, 56)
		elseif reason == "Worthiness" then Color3.fromRGB(196, 88, 255)
		else Color3.fromRGB(255, 118, 28)

	local ring = Instance.new("Part")
	ring.Name = "MazeDeathBurst"
	ring.Size = Vector3.new(2.0, 0.35, 2.0)
	ring.CFrame = CFrame.new(deathPos + Vector3.new(0, 0.25, 0))
	ring.Color = col
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.15
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(12.0, 0.2, 12.0),
		Transparency = 1.0,
	}):Play()
	task.delay(0.75, function() if ring.Parent then ring:Destroy() end end)

	if reason == "MagmaGeyser" or reason == "LavaBridge" or reason == "LavaTrap" or reason == "Worthiness" then
		local colm = Instance.new("Part")
		colm.Name = "MazeDeathPillar"
		colm.Size = Vector3.new(3.0, 2.0, 3.0)
		colm.CFrame = CFrame.new(deathPos + Vector3.new(0, 6.0, 0))
		colm.Color = col
		colm.Material = Enum.Material.Neon
		colm.Transparency = 0.18
		colm.Anchored = true
		colm.CanCollide = false
		colm.CanQuery = false
		colm.CanTouch = false
		colm.CastShadow = false
		colm.Parent = workspace
		TweenService:Create(colm, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(1.2, 16.0, 1.2),
			Transparency = 1.0,
		}):Play()
		task.delay(0.65, function() if colm.Parent then colm:Destroy() end end)
	end
end

local function spawnSkullGhostVfx(deathPos: Vector3, victimName: string?)
	EffectsController.playSound("Escape")
	local ghost = MazeProps.buildSkullGhostModel()
	local startCF = CFrame.new(deathPos + Vector3.new(0, 1.5, 0))
	ghost:PivotTo(startCF)
	ghost.Parent = workspace

	if type(victimName) == "string" and victimName ~= "" and ghost.PrimaryPart then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(150, 28)
		bb.StudsOffset = Vector3.new(0, 2.4, 0)
		bb.AlwaysOnTop = true
		bb.Parent = ghost.PrimaryPart
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = Palette.Fonts.Body
		lbl.TextSize = 12
		lbl.TextColor3 = Color3.fromRGB(255, 132, 122)
		lbl.Text = "☠️ " .. victimName
		lbl.Parent = bb
		ChunkyUI.addTextStroke(lbl, 1.4, Color3.fromRGB(16, 8, 12))
	end

	local ghostParts: { BasePart } = {}
	for _, d in ipairs(ghost:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(ghostParts, d)
		end
	end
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
			for _, d in ipairs(ghostParts) do
				if d.Parent then
					d.Transparency = math.clamp(0.25 + fade * 0.75, 0, 1)
				end
			end
		end
	end)
end

local function playDeathVfx(payload: any)
	if type(payload) ~= "table" or typeof(payload.pos) ~= "Vector3" then return end
	local reason = tostring(payload.reason or "Fallen")
	local victimName = if type(payload.victimName) == "string" then payload.victimName else nil
	local impulseDir = if typeof(payload.impulseDir) == "Vector3" then payload.impulseDir else nil
	spawnDeathBurstVfx(payload.pos, reason, impulseDir)
	spawnSkullGhostVfx(payload.pos, victimName)

	if localPlayer and tonumber(payload.victimUserId) == localPlayer.UserId then
		closeActivePopup(false)
		if reason == "RollingBoulder" then
			EffectsController.playSound("BoulderCrush")
			pcall(function() EffectsController.triggerScreenShake(1.0, 0.45) end)
		else
			EffectsController.playSound("UiError")
			pcall(function() EffectsController.triggerScreenShake(0.65, 0.35) end)
		end
		if deathFlashOverlay then
			deathFlashOverlay.Visible = true
			deathFlashOverlay.BackgroundTransparency = 0.42
			local tw = TweenService:Create(deathFlashOverlay, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1.0,
			})
			tw.Completed:Connect(function()
				if deathFlashOverlay and deathFlashOverlay.BackgroundTransparency >= 0.99 then
					deathFlashOverlay.Visible = false
				end
			end)
			tw:Play()
		end
		if deathBannerFrame and deathBannerLbl then
			deathBannerGen += 1
			local myGen = deathBannerGen
			deathBannerLbl.Text = DEATH_BANNER_TEXT[reason] or DEATH_BANNER_TEXT.Fallen
			deathBannerFrame.Visible = true
			task.delay(1.85, function()
				if deathBannerGen == myGen and deathBannerFrame then
					deathBannerFrame.Visible = false
				end
			end)
		end
	end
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
			local origCol = tile:GetAttribute("OrigColor")
			local restoreCol = if typeof(origCol) == "Color3" then origCol else tile.Color
			tile.Color = Color3.fromRGB(255, 168, 84)
			task.delay(3.1, function()
				if tile.Parent then
					tile.Color = restoreCol
				end
			end)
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

local VAULT_FX_TEX = {
	SwirlVortexRing = "rbxassetid://12386390257",
	BubbleRing = "rbxassetid://86803327592449",
	DiamondSparkle = "rbxasset://textures/particles/sparkles_main.dds",
}

local chestLidOpenGen: { [Model]: number } = {}

local function playVaultChestCelebration(chestModel: Model?, fallbackPos: Vector3?, mazeId: string)
	local isVolc = (mazeId == "Volcano")
	local glowCol = if isVolc then Color3.fromRGB(255, 132, 38) else Color3.fromRGB(72, 242, 255)
	local goldCol = Color3.fromRGB(255, 218, 76)
	local perf = getPerfTier()

	EffectsController.playSound("CashRegister")
	local pos = if chestModel and chestModel.PrimaryPart then chestModel.PrimaryPart.Position else fallbackPos
	if pos then
		local host = Instance.new("Part")
		host.Name = "VaultClaimFountainVfx"
		host.Anchored = true
		host.CanCollide = false
		host.CanQuery = false
		host.CanTouch = false
		host.CastShadow = false
		host.Transparency = 1
		host.Size = Vector3.new(0.4, 0.4, 0.4)
		host.CFrame = CFrame.new(pos + Vector3.new(0, 1.35, 0))
		host.Parent = workspace

		local ring = Instance.new("ParticleEmitter")
		ring.Texture = VAULT_FX_TEX.SwirlVortexRing
		ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		ring.EmissionDirection = Enum.NormalId.Top
		ring.Color = ColorSequence.new(Color3.fromRGB(255, 255, 240), glowCol)
		ring.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 7.2) })
		ring.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
		ring.Lifetime = NumberRange.new(0.55, 0.65)
		ring.Speed = NumberRange.new(1.5, 2.2)
		ring.RotSpeed = NumberRange.new(180, 240)
		ring.LightEmission = 1
		ring.Rate = 0
		ring.Parent = host
		ring:Emit(if perf >= 3 then 1 else 2)

		local fountain = Instance.new("ParticleEmitter")
		fountain.Texture = VAULT_FX_TEX.DiamondSparkle
		fountain.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.45, goldCol),
			ColorSequenceKeypoint.new(1, glowCol),
		})
		fountain.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.35, 0.58),
			NumberSequenceKeypoint.new(1, 0),
		})
		fountain.Lifetime = NumberRange.new(0.7, 1.3)
		fountain.Speed = NumberRange.new(9, 18)
		fountain.Drag = 2.6
		fountain.Acceleration = Vector3.new(0, -14, 0)
		fountain.RotSpeed = NumberRange.new(-180, 180)
		fountain.SpreadAngle = Vector2.new(42, 42)
		fountain.EmissionDirection = Enum.NormalId.Top
		fountain.LightEmission = 1
		fountain.Rate = 0
		fountain.Parent = host
		fountain:Emit(if perf >= 3 then 10 elseif perf == 2 then 22 else 38)

		task.delay(1.8, function()
			if host.Parent then host:Destroy() end
		end)
	end

	-- Smoothly swing the hinged ChestLidModel open +65 deg (revealing treasure pile), hold 5.5s, then gently close!
	local lidModel = if chestModel then chestModel:FindFirstChild("ChestLidModel") else nil
	if lidModel and lidModel:IsA("Model") then
		local closedAttr = lidModel:GetAttribute("ClosedPivotCF")
		if typeof(closedAttr) == "CFrame" then
			local closedCF = closedAttr :: CFrame
			local nextGen = (chestLidOpenGen[lidModel] or 0) + 1
			chestLidOpenGen[lidModel] = nextGen
			task.spawn(function()
				local openDur = 0.42
				local t0 = os.clock()
				while lidModel.Parent and chestLidOpenGen[lidModel] == nextGen do
					local a = math.clamp((os.clock() - t0) / openDur, 0, 1)
					-- Overshoot spring bounce easing
					local ease = 1 - ((1 - a) ^ 3) + math.sin(a * math.pi) * 0.12 * (1 - a)
					lidModel:PivotTo(closedCF * CFrame.Angles(math.rad(65 * ease), 0, 0))
					if a >= 1 then break end
					RunService.Heartbeat:Wait()
				end
				task.wait(5.5)
				if not lidModel.Parent or chestLidOpenGen[lidModel] ~= nextGen then return end
				local closeDur = 0.50
				local t1 = os.clock()
				while lidModel.Parent and chestLidOpenGen[lidModel] == nextGen do
					local a = math.clamp((os.clock() - t1) / closeDur, 0, 1)
					local ease = 1 - (1 - a) * (1 - a)
					lidModel:PivotTo(closedCF * CFrame.Angles(math.rad(65 * (1 - ease)), 0, 0))
					if a >= 1 then break end
					RunService.Heartbeat:Wait()
				end
				if lidModel.Parent and chestLidOpenGen[lidModel] == nextGen then
					lidModel:PivotTo(closedCF)
				end
			end)
		end
	end
end

local function playPortalReturnArrival(mazeId: string, toPos: Vector3?)
	local isVolc = (mazeId == "Volcano")
	EffectsController.playSound("TeleportWhoosh")
	ToastQueue.push({
		text = if isVolc
			then "🔥 The Volcano Return Portal warps you back to Stromboli's framed entrance!"
			else "✨ The Atlantean Return Portal returns you to Capo Peloro's entrance!",
		color = if isVolc then Palette.Colors.HarborBrass else Palette.Colors.HeaderSky,
		duration = 3.5,
		channel = "Center",
	})

	local pos = toPos
	if not pos and localPlayer and localPlayer.Character then
		local hrp = localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then pos = hrp.Position end
	end
	if not pos then return end

	local perf = getPerfTier()
	local runeCol = if isVolc then Color3.fromRGB(255, 132, 38) else Color3.fromRGB(72, 242, 255)
	local host = Instance.new("Part")
	host.Name = "PortalArrivalRingVfx"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.new(pos)
	host.Parent = workspace

	local ring = Instance.new("ParticleEmitter")
	ring.Texture = VAULT_FX_TEX.SwirlVortexRing
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), runeCol)
	ring.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.0), NumberSequenceKeypoint.new(1, 8.6) })
	ring.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(1, 1) })
	ring.Lifetime = NumberRange.new(0.50, 0.60)
	ring.Speed = NumberRange.new(0.4, 0.8)
	ring.RotSpeed = NumberRange.new(200, 260)
	ring.LightEmission = 1
	ring.Rate = 0
	ring.Parent = host
	ring:Emit(if perf >= 3 then 1 else 2)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = VAULT_FX_TEX.DiamondSparkle
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), runeCol)
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.45, 0.85)
	sparks.Speed = NumberRange.new(5, 12)
	sparks.Drag = 3.2
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.LightEmission = 1
	sparks.Rate = 0
	sparks.Parent = host
	sparks:Emit(if perf >= 3 then 6 elseif perf == 2 then 14 else 24)

	task.delay(1.2, function()
		if host.Parent then host:Destroy() end
	end)
end

local function playNpcMazeEvent(payload: any)
	if type(payload) ~= "table" then return end
	if payload.kind == "VaultChestOpen" then
		local mId = tostring(payload.mazeId or "Mountain")
		local cm = if typeof(payload.chestModel) == "Instance" and payload.chestModel:IsA("Model") then payload.chestModel else nil
		if not cm then
			-- StreamingEnabled fallback: resolve VaultChest deterministically by mazeId!
			local messina = workspace:FindFirstChild("MessinaStraitsZone")
			local targetName = if mId == "Volcano" then "VolcanoVaultChest" else "MountainVaultChest"
			local found = if messina then messina:FindFirstChild(targetName, true) else nil
			if found and found:IsA("Model") then
				cm = found
			end
		end
		local pos = if typeof(payload.pos) == "Vector3" then payload.pos else nil
		playVaultChestCelebration(cm, pos, mId)
		return
	elseif payload.kind == "PortalReturnConfirmed" then
		local toPos = if typeof(payload.toPos) == "Vector3" then payload.toPos else nil
		playPortalReturnArrival(tostring(payload.mazeId or "Mountain"), toPos)
		return
	elseif payload.kind == "PatrolAggro" then
		EffectsController.playSound("Chomp")
		ToastQueue.push({ text = "⚠️ Castaway spotted you — RUN!", color = Palette.Colors.DangerAlert, duration = 1.6, channel = "Center" })
		return
	elseif payload.kind == "BeppeTroll" or payload.kind == "BeppeGreedy" then
		local npcM = if typeof(payload.npcModel) == "Instance" and payload.npcModel:IsA("Model") then payload.npcModel else nil
		spawnFloatingBubble(npcM, tostring(payload.bubble or "Hehe!"), Color3.fromRGB(32, 62, 54), Palette.HarborModal.BrassGold, 3.0)
		EffectsController.playSound(if payload.kind == "BeppeGreedy" then "TeleportWhoosh" else "UiError")
		if localPlayer and tonumber(payload.targetUserId) == localPlayer.UserId then
			if payload.kind == "BeppeTroll" then
				beppePrankUntil = os.clock() + 4.0
				ToastQueue.push({ text = "😜 Beppe: 'Follow the green lanterns!' (Wait... why is he laughing?)", color = Palette.HarborModal.BrassGold, duration = 3.2, channel = "Center" })
			else
				ToastQueue.push({ text = "💰 TRICKED! Beppe's 'shortcut gold' warped you back!", color = Palette.Colors.DangerAlert, duration = 3.0, channel = "Center" })
			end
		end
		return
	end
	playCannibalEvent(payload)
end

-- ============================================================================
-- 6 INTERACTIVE WOOD-AND-BRASS PUZZLE MODALS
-- ============================================================================

local function openMathModal(data: any)
	closeActivePopup()
	registerMazeModalOpen()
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
	scalePopupForViewport(pop, 390, 250)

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

	box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			EffectsController.playSound("UiClick")
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Math", answer = tonumber(box.Text) })
		end
	end)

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
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Math", answer = tonumber(box.Text) })
		end,
	})
end

local function openCrosswordModal(data: any)
	closeActivePopup()
	registerMazeModalOpen()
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
	scalePopupForViewport(pop, 540, 390)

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
		tb.ClearTextOnFocus = false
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
	registerMazeModalOpen()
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
	scalePopupForViewport(pop, 460, 410)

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

		local cW = if canvas.AbsoluteSize.X > 10 then canvas.AbsoluteSize.X else 420
		local cH = if canvas.AbsoluteSize.Y > 10 then canvas.AbsoluteSize.Y else 260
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
	canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(redraw)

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
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Disentangle", nodes = nodes })
		end,
	})
end

local function openTicTacToeModal(data: any)
	local board: { number } = data.board or { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
	activeTttDone = (data.done == true)
	-- Update existing board in-place without rebuilding & re-bouncing modal!
	if activePopup and activeTttCells and activeTttStatusLbl then
		activeTttStatusLbl.Text = tostring(data.status or "Your turn (X)")
		for idx = 1, 9 do
			local v = board[idx]
			local cell = activeTttCells[idx]
			if cell then
				cell.Text = if v == 1 then "X" elseif v == 2 then "O" else ""
				cell.BackgroundColor3 = if v == 1 then Color3.fromRGB(98, 232, 255) elseif v == 2 then Color3.fromRGB(255, 112, 72) else Palette.HarborModal.CardDark
			end
		end
		if activeTttDone then
			local thisPop = activePopup
			task.delay(1.8, function()
				if activePopup == thisPop then
					closeActivePopup(false)
				end
			end)
		end
		return
	end

	closeActivePopup()
	registerMazeModalOpen()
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
	scalePopupForViewport(pop, 360, 360)

	activeTttStatusLbl = ChunkyUI.createLabel({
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

	local cells: { TextButton } = {}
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
			if cell.Text == "" and not activeTttDone then
				EffectsController.playSound("UiClick")
				Net.get("MazeTicTacToeMove"):FireServer(idx)
			end
		end)
		cells[idx] = cell
	end
	activeTttCells = cells
	activeTttDone = (data.done == true)
	if activeTttDone then
		local thisPop = pop
		task.delay(1.8, function()
			if activePopup == thisPop then
				closeActivePopup(false)
			end
		end)
	end
end

local function openQuizModal(data: any)
	closeActivePopup()
	registerMazeModalOpen()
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
	scalePopupForViewport(pop, 500, 370)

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

	local warnLbl = ChunkyUI.createLabel({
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
	warnLbl.Visible = (strikes > 0)
	activeQuizPopup = pop
	activeQuizWarnLbl = warnLbl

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
				Net.get("MazeSubmitQuiz"):FireServer(idx)
			end,
		})
	end
end

local function openMirrorModal(data: any)
	closeActivePopup()
	registerMazeModalOpen()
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
	scalePopupForViewport(pop, 420, 290)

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
			position = UDim2.new(0, 22 + (i - 1) * 124, 0, 74),
			parent = pop.body,
			zIndex = 36,
			onClick = function()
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
			Net.get("MazeSubmitPuzzle"):FireServer({ kind = "Mirror", angles = angles })
		end,
	})
end

type NpcChoiceSpec = {
	text: string,
	variant: "Primary" | "Gold" | "Secondary",
	onClick: () -> (),
}

local function mountLiveNpcPortrait(parent: Instance, npcModel: Model?, z: number)
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.new(1, -6, 1, -18)
	vp.Position = UDim2.fromOffset(3, 3)
	vp.BackgroundColor3 = Color3.fromRGB(16, 26, 42)
	vp.BackgroundTransparency = 0
	vp.Ambient = Color3.fromRGB(165, 196, 224)
	vp.LightColor = Color3.fromRGB(255, 240, 214)
	vp.LightDirection = Vector3.new(-0.4, -0.5, -0.8)
	vp.ZIndex = z
	vp.Parent = parent

	local world = Instance.new("WorldModel")
	world.Parent = vp
	if npcModel and npcModel.Parent then
		local clone = npcModel:Clone()
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("ProximityPrompt") or d:IsA("BillboardGui") or d:IsA("Script") then
				d:Destroy()
			end
		end
		clone:PivotTo(CFrame.new(0, 0, 0))
		clone.Parent = world
		local head = clone:FindFirstChild("Head") :: BasePart?
		local focusPos = if head then head.Position + Vector3.new(0, -0.25, 0) else Vector3.new(0, 4.1, 0)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 34
		cam.CFrame = CFrame.lookAt(focusPos + Vector3.new(0.85, 0.35, -3.55), focusPos)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end
end

local function openMazeNpcDialogue(spec: {
	name: string,
	title: string,
	badgeText: string,
	shortName: string,
	quote: string,
	dividerText: string,
	npcModel: Model?,
	anchorPos: Vector3?,
	choices: { NpcChoiceSpec },
	onDismiss: (() -> ())?,
})
	closeActivePopup(false)
	registerMazeModalOpen()
	local M = Palette.HarborModal
	local W, H = 500, 276
	local pop = ChunkyUI.createWoodBrassPopup({
		name = spec.name,
		size = UDim2.fromOffset(W, H),
		title = spec.title,
		icon3D = "QuestScroll",
		badgeText = spec.badgeText,
		showClose = true,
		parent = mazeGui,
		zIndex = 34,
		onClose = function()
			closeActivePopup(true)
		end,
	})
	activePopup = pop
	activeNpcAnchorPos = spec.anchorPos
	activeNpcDismissCb = spec.onDismiss

	-- Left-side 3D Portrait Card + Nameplate
	local portBox = Instance.new("Frame")
	portBox.Name = "PortraitFrame"
	portBox.Size = UDim2.fromOffset(124, 134)
	portBox.Position = UDim2.fromOffset(16, 14)
	portBox.BackgroundColor3 = Color3.fromRGB(16, 26, 42)
	portBox.BorderSizePixel = 0
	portBox.ZIndex = 35
	portBox.Parent = pop.body
	ChunkyUI.applyPixelChrome(portBox, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(16, 26, 42),
		borderColor = M.BrassGold,
	})
	mountLiveNpcPortrait(portBox, spec.npcModel, 38)

	local plate = Instance.new("TextLabel")
	plate.Name = "Nameplate"
	plate.Size = UDim2.fromOffset(92, 22)
	plate.Position = UDim2.new(0.5, 0, 1, -8)
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.BackgroundColor3 = M.WoodMid
	plate.BorderSizePixel = 0
	plate.FontFace = Palette.Fonts.Body
	plate.TextSize = 11
	plate.TextColor3 = Color3.fromRGB(255, 226, 136)
	plate.Text = spec.shortName
	plate.ZIndex = 39
	plate.Parent = portBox
	ChunkyUI.addStroke(plate, 1.5, M.BrassGold)

	-- Right-side Brass-Inset Quote Panel + Diamond Divider Pill
	local quoteBox = Instance.new("Frame")
	quoteBox.Name = "QuoteInset"
	quoteBox.Size = UDim2.fromOffset(316, 124)
	quoteBox.Position = UDim2.fromOffset(152, 14)
	quoteBox.BackgroundColor3 = Color3.fromRGB(20, 32, 52)
	quoteBox.BorderSizePixel = 0
	quoteBox.ZIndex = 35
	quoteBox.Parent = pop.body
	ChunkyUI.addStroke(quoteBox, 1.5, M.BrassGold)

	local bodyLbl = ChunkyUI.createLabel({
		name = "QuoteText",
		text = spec.quote,
		size = UDim2.new(1, -24, 1, -24),
		position = UDim2.new(0.5, 0, 0.5, -4),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Color3.new(1, 1, 1),
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = quoteBox,
		zIndex = 36,
	})
	bodyLbl.TextWrapped = true

	local divPill = Instance.new("TextLabel")
	divPill.Name = "DividerPill"
	divPill.Size = UDim2.fromOffset(230, 20)
	divPill.Position = UDim2.new(0.5, 0, 1, 0)
	divPill.AnchorPoint = Vector2.new(0.5, 0.5)
	divPill.BackgroundColor3 = Color3.fromRGB(24, 38, 60)
	divPill.BorderSizePixel = 0
	divPill.FontFace = Palette.Fonts.Body
	divPill.TextSize = 10
	divPill.TextColor3 = Color3.fromRGB(224, 212, 174)
	divPill.Text = spec.dividerText
	divPill.ZIndex = 37
	divPill.Parent = quoteBox
	ChunkyUI.addStroke(divPill, 1.2, M.BrassDark)

	-- Bottom Glossy Choice Buttons
	local nChoices = #spec.choices
	local btnW = if nChoices == 1 then 240 else 222
	for i, ch in ipairs(spec.choices) do
		local xPos = if nChoices == 1 then UDim2.new(0.5, 0, 1, -14)
			elseif i == 1 then UDim2.new(0, 16, 1, -14)
			else UDim2.new(1, -16, 1, -14)
		local anc = if nChoices == 1 then Vector2.new(0.5, 1)
			elseif i == 1 then Vector2.new(0, 1)
			else Vector2.new(1, 1)
		ChunkyUI.createActionButton({
			name = "ChoiceBtn_" .. tostring(i),
			text = ch.text,
			variant = ch.variant,
			size = UDim2.fromOffset(btnW, 44),
			position = xPos,
			anchorPoint = anc,
			parent = pop.body,
			zIndex = 36,
			onClick = ch.onClick,
		})
	end

	scalePopupForViewport(pop, W, H)
end

local function openMountaineerModal()
	local messina = workspace:FindFirstChild("MessinaStraitsZone")
	local capo = if messina then messina:FindFirstChild("CapoPeloro") else nil
	local mLab = if capo then capo:FindFirstChild("MountainLabyrinth", true) else nil
	local npcModel = if mLab then mLab:FindFirstChild("MountaineerNpc") :: Model? else nil
	local anchorPos = if npcModel and npcModel.PrimaryPart then npcModel.PrimaryPart.Position else nil

	openMazeNpcDialogue({
		name = "MountaineerModal",
		title = "BEPPE THE MOUNTAINEER",
		badgeText = "MOUNTAIN TRICKSTER",
		shortName = "BEPPE",
		quote = "\"Hehe! Lost already, sailor? Ask me for my secret lantern shortcut — or grab my spare shortcut gold if you're brave!\"",
		dividerText = "◆ Choice Required • Trick or Trap ◆",
		npcModel = npcModel,
		anchorPos = anchorPos,
		choices = {
			{
				text = "🧭 Follow Beppe's Tip",
				variant = "Primary",
				onClick = function()
					closeActivePopup(false)
					Net.get("MazeMountaineerChoice"):FireServer("TrollDirections")
				end,
			},
			{
				text = "💰 Take Shortcut Gold",
				variant = "Gold",
				onClick = function()
					closeActivePopup(false)
					EffectsController.playSound("TeleportWhoosh")
					Net.get("MazeMountaineerChoice"):FireServer("Greedy")
				end,
			},
		},
		onDismiss = function()
			spawnFloatingBubble(npcModel, "Hmph! Too smart for my tricks today...", Color3.fromRGB(32, 62, 54), Palette.HarborModal.BrassGold, 2.4)
		end,
	})
end

function MazeController.Init()
	local pgui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui
	mazeHudGui = Instance.new("ScreenGui")
	mazeHudGui.Name = "HarborMazeHudGui"
	mazeHudGui.ResetOnSpawn = false
	mazeHudGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	mazeHudGui.DisplayOrder = 18
	mazeHudGui.Parent = pgui

	mazeGui = Instance.new("ScreenGui")
	mazeGui.Name = "HarborMazeModalGui"
	mazeGui.ResetOnSpawn = false
	mazeGui.IgnoreGuiInset = true
	mazeGui.DisplayOrder = 20 -- Strictly below ToastQueue (22) so puzzle feedback toasts render on top!
	mazeGui.Parent = pgui

	mazeDeathGui = Instance.new("ScreenGui")
	mazeDeathGui.Name = "HarborMazeDeathGui"
	mazeDeathGui.ResetOnSpawn = false
	mazeDeathGui.IgnoreGuiInset = true
	mazeDeathGui.DisplayOrder = 46 -- Above all HUD/menus/dialogues
	mazeDeathGui.Parent = pgui

	progressPill = Instance.new("Frame")
	progressPill.Name = "MazeProgressPill"
	progressPill.Size = UDim2.fromOffset(284, 64)
	progressPill.Position = UDim2.new(0.5, 0, 0, 6)
	progressPill.AnchorPoint = Vector2.new(0.5, 0)
	progressPill.BackgroundColor3 = Palette.HarborModal.FrameBg
	progressPill.BorderSizePixel = 0
	progressPill.Visible = false
	progressPill.ZIndex = 20
	progressPill.Parent = mazeHudGui
	progressPillScale = Instance.new("UIScale")
	progressPillScale.Scale = 1
	progressPillScale.Parent = progressPill

	-- Sudden Death Crimson Vignette Flash & Top-Center Cause Banner
	deathFlashOverlay = Instance.new("Frame")
	deathFlashOverlay.Name = "MazeDeathFlash"
	deathFlashOverlay.Size = UDim2.fromScale(1, 1)
	deathFlashOverlay.BackgroundColor3 = Color3.fromRGB(196, 24, 24)
	deathFlashOverlay.BackgroundTransparency = 1
	deathFlashOverlay.BorderSizePixel = 0
	deathFlashOverlay.Visible = false
	deathFlashOverlay.ZIndex = 45
	deathFlashOverlay.Parent = mazeDeathGui

	deathBannerFrame = Instance.new("Frame")
	deathBannerFrame.Name = "MazeDeathBanner"
	deathBannerFrame.Size = UDim2.fromOffset(380, 44)
	deathBannerFrame.Position = UDim2.new(0.5, 0, 0.22, 0)
	deathBannerFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	deathBannerFrame.BackgroundColor3 = Color3.fromRGB(48, 14, 18)
	deathBannerFrame.BorderSizePixel = 0
	deathBannerFrame.Visible = false
	deathBannerFrame.ZIndex = 46
	deathBannerFrame.Parent = mazeDeathGui
	ChunkyUI.applyPixelChrome(deathBannerFrame, {
		steps = 2,
		pixelSize = 2,
		bgColor = Color3.fromRGB(48, 14, 18),
		borderColor = Color3.fromRGB(255, 78, 68),
	})
	deathBannerLbl = ChunkyUI.createLabel({
		name = "DeathText",
		text = "☠️ YOU DIED!",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Color3.fromRGB(255, 224, 218),
		textSize = 14,
		font = Palette.Fonts.Heading,
		parent = deathBannerFrame,
		zIndex = 47,
	})

	UserInputService.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.KeyCode == Enum.KeyCode.Escape and activePopup ~= nil then
			closeActivePopup(true)
		end
	end)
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
		position = UDim2.fromOffset(6, 5),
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
		position = UDim2.fromOffset(6, 26),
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
		position = UDim2.fromOffset(6, 44),
		textColor = Color3.fromRGB(255, 132, 92),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = progressPill,
		zIndex = 22,
	})

	UIState.onChanged(function(snap)
		if snap.activeMenu ~= "MazePuzzle" and activePopup ~= nil then
			closeActivePopup(false)
		end
	end)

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
		if fb.lastChance and activeQuizPopup and activeQuizWarnLbl then
			activeQuizWarnLbl.Visible = true
		end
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

	Net.get("MazeDeathVfx").OnClientEvent:Connect(playDeathVfx)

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
	local cachedMagmaVeins: { { part: BasePart, stageNum: number } } = {}
	local cachedGeysers: { { model: Model, core: BasePart?, plume: BasePart?, pos: Vector3, offset: number } } = {}
	local cachedBlades: { { model: Model, baseCF: CFrame, offset: number } } = {}
	local cachedPatrols: { { model: Model, wpA: Vector3, wpB: Vector3 } } = {}
	local cachedMLab: Instance? = nil
	local cachedLanternRibbons: { { part: BasePart, topPivot: Vector3 } } = {}
	local cachedBoulders: { { model: Model, startPos: Vector3, endPos: Vector3 } } = {}
	local cachedFrosts: { BasePart } = {}
	local prevMaxZoom: number? = nil
	local lastMazeZone: string = ""
	local lightsDisabledForOutside = false
	local frostSlideVel = Vector3.zero

	workspace:GetAttributeChangedSignal("VolcanoShiftEpoch"):Connect(function()
		cachedVLab = nil
		table.clear(cachedMagmaVeins)
		table.clear(cachedGeysers)
		table.clear(cachedBlades)
		table.clear(cachedPatrols)
		task.delay(0.35, applyPerPlayerDoors)
	end)

	-- Zero-allocation event-tracked sets for MazeLight culling & Vault Sanctuary animations (StreamingEnabled-safe)!
	local mazeLightSet: { [PointLight]: string } = {}
	local mazeAmbientEmitterSet: { [ParticleEmitter]: { mazeId: string, baseRate: number, tier: number } } = {}
	local vaultPedestalSet: { [Model]: { mazeId: string, targetName: string, relic: Model?, baseCF: CFrame?, spinAnchor: Vector3?, halo: ParticleEmitter?, motes: ParticleEmitter?, conn: RBXScriptConnection? } } = {}
	local vaultPortalSet: { [Model]: { mazeId: string, core: BasePart?, emitters: { { em: ParticleEmitter, baseRate: number, tier: number } }, seenEm: { [ParticleEmitter]: boolean }, conn: RBXScriptConnection? } } = {}
	local vaultChestSet: { [Model]: { mazeId: string, shimmer: ParticleEmitter?, conn: RBXScriptConnection? } } = {}

	local function trackMazeLight(inst: Instance)
		if inst:IsA("PointLight") then
			mazeLightSet[inst] = tostring(inst:GetAttribute("MazeId") or "")
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MazeLight")) do trackMazeLight(inst) end
	CollectionService:GetInstanceAddedSignal("MazeLight"):Connect(trackMazeLight)
	CollectionService:GetInstanceRemovedSignal("MazeLight"):Connect(function(inst)
		if inst:IsA("PointLight") then mazeLightSet[inst] = nil end
	end)

	local function trackAmbientEmitter(inst: Instance)
		if inst:IsA("ParticleEmitter") then
			mazeAmbientEmitterSet[inst] = {
				mazeId = tostring(inst:GetAttribute("MazeId") or ""),
				baseRate = tonumber(inst:GetAttribute("BaseRate")) or inst.Rate,
				tier = tonumber(inst:GetAttribute("VfxTier")) or 2,
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MazeAmbientEmitter")) do trackAmbientEmitter(inst) end
	CollectionService:GetInstanceAddedSignal("MazeAmbientEmitter"):Connect(trackAmbientEmitter)
	CollectionService:GetInstanceRemovedSignal("MazeAmbientEmitter"):Connect(function(inst)
		if inst:IsA("ParticleEmitter") then mazeAmbientEmitterSet[inst] = nil end
	end)

	local function bindPedestalDescendant(info: any, d: Instance)
		if d.Name == info.targetName and d:IsA("Model") then
			info.relic = d
			local baseCF = d:GetAttribute("BasePivotCF")
			local spinAnchor = d:GetAttribute("SpinAnchorPos")
			if typeof(baseCF) == "CFrame" then info.baseCF = baseCF end
			if typeof(spinAnchor) == "Vector3" then
				info.spinAnchor = spinAnchor
			elseif typeof(baseCF) == "CFrame" then
				info.spinAnchor = (baseCF :: CFrame).Position
			end
		elseif d.Name == "PedestalAuraHalo" and d:IsA("ParticleEmitter") then
			info.halo = d
		elseif d.Name == "PedestalMotes" and d:IsA("ParticleEmitter") then
			info.motes = d
		end
	end

	local function trackVaultPedestal(inst: Instance)
		if inst:IsA("Model") then
			local prev = vaultPedestalSet[inst]
			if prev and prev.conn then prev.conn:Disconnect() end
			local info = {
				mazeId = tostring(inst:GetAttribute("MazeId") or ""),
				targetName = tostring(inst:GetAttribute("RelicTargetName") or "RelicFloatGroup"),
				relic = nil :: Model?,
				baseCF = nil :: CFrame?,
				spinAnchor = nil :: Vector3?,
				halo = nil :: ParticleEmitter?,
				motes = nil :: ParticleEmitter?,
				conn = nil :: RBXScriptConnection?,
			}
			for _, d in ipairs(inst:GetDescendants()) do
				bindPedestalDescendant(info, d)
			end
			info.conn = inst.DescendantAdded:Connect(function(d)
				bindPedestalDescendant(info, d)
			end)
			vaultPedestalSet[inst] = info
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MazeVaultPedestal")) do trackVaultPedestal(inst) end
	CollectionService:GetInstanceAddedSignal("MazeVaultPedestal"):Connect(trackVaultPedestal)
	CollectionService:GetInstanceRemovedSignal("MazeVaultPedestal"):Connect(function(inst)
		if inst:IsA("Model") then
			local prev = vaultPedestalSet[inst]
			if prev and prev.conn then prev.conn:Disconnect() end
			vaultPedestalSet[inst] = nil
		end
	end)

	local function bindPortalDescendant(info: any, d: Instance)
		if d.Name == "PortalVortexCore" and d:IsA("BasePart") then
			info.core = d
		elseif d:IsA("ParticleEmitter") and not info.seenEm[d] then
			info.seenEm[d] = true
			table.insert(info.emitters, {
				em = d,
				baseRate = tonumber(d:GetAttribute("BaseRate")) or d.Rate,
				tier = tonumber(d:GetAttribute("VfxTier")) or 2,
			})
		end
	end

	local function trackVaultPortal(inst: Instance)
		if inst:IsA("Model") then
			local prev = vaultPortalSet[inst]
			if prev and prev.conn then prev.conn:Disconnect() end
			local info = {
				mazeId = tostring(inst:GetAttribute("MazeId") or ""),
				core = nil :: BasePart?,
				emitters = {} :: { { em: ParticleEmitter, baseRate: number, tier: number } },
				seenEm = {} :: { [ParticleEmitter]: boolean },
				conn = nil :: RBXScriptConnection?,
			}
			for _, d in ipairs(inst:GetDescendants()) do
				bindPortalDescendant(info, d)
			end
			info.conn = inst.DescendantAdded:Connect(function(d)
				bindPortalDescendant(info, d)
			end)
			vaultPortalSet[inst] = info
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MazeVaultPortal")) do trackVaultPortal(inst) end
	CollectionService:GetInstanceAddedSignal("MazeVaultPortal"):Connect(trackVaultPortal)
	CollectionService:GetInstanceRemovedSignal("MazeVaultPortal"):Connect(function(inst)
		if inst:IsA("Model") then
			local prev = vaultPortalSet[inst]
			if prev and prev.conn then prev.conn:Disconnect() end
			vaultPortalSet[inst] = nil
		end
	end)

	local function trackVaultChest(inst: Instance)
		if inst:IsA("Model") then
			local prev = vaultChestSet[inst]
			if prev and prev.conn then prev.conn:Disconnect() end
			local sh = inst:FindFirstChild("VaultChestShimmer", true)
			local info = {
				mazeId = tostring(inst:GetAttribute("MazeId") or ""),
				shimmer = if sh and sh:IsA("ParticleEmitter") then sh else nil,
				conn = nil :: RBXScriptConnection?,
			}
			info.conn = inst.DescendantAdded:Connect(function(d)
				if d.Name == "VaultChestShimmer" and d:IsA("ParticleEmitter") then
					info.shimmer = d
				end
			end)
			vaultChestSet[inst] = info
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MazeVaultChest")) do trackVaultChest(inst) end
	CollectionService:GetInstanceAddedSignal("MazeVaultChest"):Connect(trackVaultChest)
	CollectionService:GetInstanceRemovedSignal("MazeVaultChest"):Connect(function(inst)
		if inst:IsA("Model") then
			local prev = vaultChestSet[inst]
			if prev and prev.conn then prev.conn:Disconnect() end
			vaultChestSet[inst] = nil
		end
	end)

	-- Cavern atmosphere detection + Zero-Alloc MazeLight culling + Client Trap & Vault Motion + Frost Physics
	local accum = 0
	RunService.Heartbeat:Connect(function(dt)
		accum += dt
		local zone = detectInsideMaze()

		-- Smooth slick FrostPatch or Beppe frost-prank momentum slide (every frame while in Mountain)
		if zone == "Mountain" and localPlayer and localPlayer.Character then
			local hrp = localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local onFrost = os.clock() < beppePrankUntil
				if not onFrost then
					for _, fp in ipairs(cachedFrosts) do
						if fp.Parent and math.abs(hrp.Position.X - fp.Position.X) <= fp.Size.X * 0.5 and math.abs(hrp.Position.Z - fp.Position.Z) <= fp.Size.Z * 0.5 and math.abs(hrp.Position.Y - fp.Position.Y) <= 5.5 then
							onFrost = true
							break
						end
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
		if activePopup and activeNpcAnchorPos and localPlayer and localPlayer.Character then
			local hrpNpc = localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hrpNpc or (hrpNpc.Position - activeNpcAnchorPos).Magnitude > 18 then
				closeActivePopup(true)
			end
		end
		if progressPillScale then
			local cam = workspace.CurrentCamera
			local vpW = if cam then cam.ViewportSize.X else 1280
			local vpH = if cam then cam.ViewportSize.Y else 720
			progressPillScale.Scale = math.clamp(math.min(vpW / 960, vpH / 500), 0.64, 1.0)
		end
		if Lighting:GetAttribute("_ActiveMazeZone") ~= zone then
			Lighting:SetAttribute("_ActiveMazeZone", zone)
		end
		updateProgressPill(zone)

		-- Maze camera zoom cap (14 studs) is enforced by DioramaMotionController via _ActiveMazeZone
		if zone ~= lastMazeZone then
			lastMazeZone = zone
		end

		-- Zero-allocation MazeLight culling strictly to active maze & PerfTier distance (zero work when outside mazes!)
		local tier = getPerfTier()
		local lightMaxDist = if tier == 0 then 75 elseif tier == 1 then 60 else 42
		local trapMaxDist = if tier == 0 then 120 elseif tier == 1 then 85 else 55
		local lpChar = if localPlayer then localPlayer.Character else nil
		local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local t = workspace:GetServerTimeNow()
		local playerPos = if lpHrp then lpHrp.Position else nil

		if zone ~= "" or not lightsDisabledForOutside then
			lightsDisabledForOutside = (zone == "")
			for pl, mId in pairs(mazeLightSet) do
				if not pl.Parent then
					mazeLightSet[pl] = nil
				elseif zone == "" or mId ~= zone or not playerPos then
					pl.Enabled = false
				else
					local par = pl.Parent
					local pos = if par and par:IsA("BasePart") then par.Position else nil
					pl.Enabled = pos ~= nil and (pos - playerPos).Magnitude <= lightMaxDist
				end
			end

			-- Scale Vault Portal, Pedestal & Chest ambient emitters strictly to active maze & PerfTier (OFF outside mazes!)
			local emScale = if tier >= 3 then 0.0 elseif tier == 2 then 0.55 elseif tier == 1 then 0.85 else 1.0
			for pModel, info in pairs(vaultPortalSet) do
				if not pModel.Parent then
					vaultPortalSet[pModel] = nil
				else
					local inZone = (zone ~= "" and info.mazeId == zone and playerPos ~= nil)
					local nearPortal = inZone and info.core ~= nil and (info.core.Position - (playerPos :: Vector3)).Magnitude <= trapMaxDist
					if info.core and info.core.Parent then
						info.core.Transparency = if nearPortal then (0.48 + math.sin(t * 2.6) * 0.08) else 0.56
					end
					for _, rec in ipairs(info.emitters) do
						if rec.em.Parent then
							if not nearPortal then
								rec.em.Enabled = false
							elseif tier >= 3 then
								-- Potato Low keeps single primary 3D vortex ring (VfxTier=1) at gentle rate!
								rec.em.Enabled = (rec.tier <= 1)
								rec.em.Rate = if rec.tier <= 1 then math.max(1.2, rec.baseRate * 0.55) else 0
							else
								rec.em.Enabled = true
								rec.em.Rate = rec.baseRate * emScale
							end
						end
					end
				end
			end

			for pedModel, info in pairs(vaultPedestalSet) do
				if not pedModel.Parent then
					vaultPedestalSet[pedModel] = nil
				else
					local inZone = (zone ~= "" and info.mazeId == zone and playerPos ~= nil)
					local anchorPos = if pedModel.PrimaryPart then pedModel.PrimaryPart.Position else nil
					local nearPed = inZone and anchorPos ~= nil and (anchorPos - (playerPos :: Vector3)).Magnitude <= trapMaxDist
					if info.halo and info.halo.Parent then
						info.halo.Enabled = nearPed and tier <= 2
						if nearPed and tier <= 2 then
							info.halo.Rate = (tonumber(info.halo:GetAttribute("BaseRate")) or 2.0) * emScale
						end
					end
					if info.motes and info.motes.Parent then
						info.motes.Enabled = nearPed and tier <= 2
						if nearPed and tier <= 2 then
							info.motes.Rate = (tonumber(info.motes:GetAttribute("BaseRate")) or 7) * emScale
						end
					end
					-- Smooth ceremonial levitation (+-0.32 st) & true center-axis 360-deg turntable rotation (PerfTier <= 2)!
					if nearPed and tier <= 2 and info.relic and info.relic.Parent and info.baseCF then
						local bobY = math.sin(t * 2.1) * 0.32
						local spinY = (t * 0.52) % (math.pi * 2)
						local anchor = info.spinAnchor or info.baseCF.Position
						local offset = info.baseCF.Position - anchor
						local baseRot = info.baseCF - info.baseCF.Position
						info.relic:PivotTo(CFrame.new(anchor + Vector3.new(0, bobY, 0)) * CFrame.Angles(0, spinY, 0) * CFrame.new(offset) * baseRot)
					end
				end
			end

			for chModel, info in pairs(vaultChestSet) do
				if not chModel.Parent then
					vaultChestSet[chModel] = nil
				elseif info.shimmer and info.shimmer.Parent then
					local inZone = (zone ~= "" and info.mazeId == zone and playerPos ~= nil)
					local anchorPos = if chModel.PrimaryPart then chModel.PrimaryPart.Position else nil
					local nearCh = inZone and anchorPos ~= nil and (anchorPos - (playerPos :: Vector3)).Magnitude <= trapMaxDist
					info.shimmer.Enabled = nearCh and tier <= 2
					if nearCh and tier <= 2 then
						info.shimmer.Rate = (tonumber(info.shimmer:GetAttribute("BaseRate")) or 6) * emScale
					end
				end
			end

			for em, info in pairs(mazeAmbientEmitterSet) do
				if not em.Parent then
					mazeAmbientEmitterSet[em] = nil
				else
					local par = em.Parent
					local pos = if par and par:IsA("BasePart") then par.Position else nil
					local active = (zone ~= "" and info.mazeId == zone and playerPos ~= nil and pos ~= nil and (pos - playerPos).Magnitude <= trapMaxDist and tier <= info.tier)
					em.Enabled = active
					if active then
						em.Rate = info.baseRate * emScale
					end
				end
			end
		end
		if zone == "Volcano" then
			local vLab = cachedVLab
			if not vLab or not vLab.Parent then
				local messina = workspace:FindFirstChild("MessinaStraitsZone")
				vLab = if messina then messina:FindFirstChild("VolcanoLabyrinth", true) else nil
			end
			if vLab then
				if cachedVLab ~= vLab then
					cachedVLab = vLab
					table.clear(cachedMagmaVeins)
					table.clear(cachedGeysers)
					table.clear(cachedBlades)
					table.clear(cachedPatrols)
					for _, d in ipairs(vLab:GetDescendants()) do
						if d:IsA("BasePart") and d.Name == "MagmaVein" then
							local stFolder = d.Parent and d.Parent.Parent
							local stName = if stFolder then tostring(stFolder:GetAttribute("ConduitStage") or "Stage0") else "Stage0"
							local stNum = tonumber(string.match(stName, "%d+")) or 0
							table.insert(cachedMagmaVeins, { part = d, stageNum = stNum })
						elseif d:IsA("Model") and d.Name == "MagmaGeyserVent" then
							table.insert(cachedGeysers, {
								model = d,
								core = d:FindFirstChild("GeyserCore") :: BasePart?,
								plume = d:FindFirstChild("GeyserPlume") :: BasePart?,
								pos = d:GetPivot().Position,
								offset = tonumber(d:GetAttribute("PhaseOffset")) or 0,
							})
						elseif d:IsA("Model") and d.Name == "ObsidianSweeperBlade" then
							local baseCF = d:GetAttribute("BaseCF")
							if typeof(baseCF) == "CFrame" then
								table.insert(cachedBlades, {
									model = d,
									baseCF = baseCF,
									offset = tonumber(d:GetAttribute("PhaseOffset")) or 0,
								})
							end
						elseif d:IsA("Model") and string.sub(d.Name, 1, 15) == "CannibalPatrol_" then
							local wpA = d:GetAttribute("WpA")
							local wpB = d:GetAttribute("WpB")
							if typeof(wpA) == "Vector3" and typeof(wpB) == "Vector3" then
								table.insert(cachedPatrols, { model = d, wpA = wpA, wpB = wpB })
							end
						end
					end
				end
				if tier <= 1 then
					local unlockedStage = 0
					if currentSync.volcanoGates.Volcano_Math then unlockedStage = 1 end
					if currentSync.volcanoGates.Volcano_Crossword then unlockedStage = 2 end
					if currentSync.volcanoGates.Volcano_Untangle then unlockedStage = 3 end
					local pulseWave = (t * 0.4) % 1
					for _, vRec in ipairs(cachedMagmaVeins) do
						local d = vRec.part
						if d.Parent then
							if vRec.stageNum <= unlockedStage then
								local b = 0.5 + 0.5 * math.sin((pulseWave * math.pi * 2) - (d.Position.X + d.Position.Z) * 0.04)
								d.Color = Color3.fromRGB(255, math.floor(105 + b * 110), math.floor(24 + b * 64))
							else
								d.Color = Color3.fromRGB(96, 42, 22)
							end
						end
					end
				end
				-- Magma Geysers (synced to ServerTimeNow)
				local gPeriod = MazeConfig.Volcano.GeyserPeriodSec or 4.6
				local gTele = MazeConfig.Volcano.GeyserTelegraphSec or 1.0
				local gAct = MazeConfig.Volcano.GeyserActiveSec or 1.4
				for _, gm in ipairs(cachedGeysers) do
					if playerPos and (gm.pos - playerPos).Magnitude > trapMaxDist then continue end
					local ph = (t + gm.offset) % gPeriod
					if ph < gTele then
						if gm.core then gm.core.Color = Color3.fromRGB(255, 196, 62) end
						if gm.plume then gm.plume.Transparency = 0.85 end
					elseif ph < gTele + gAct then
						if gm.core then gm.core.Color = Color3.fromRGB(255, 72, 20) end
						if gm.plume then gm.plume.Transparency = 0.12 end
					else
						if gm.core then gm.core.Color = Color3.fromRGB(168, 62, 24) end
						if gm.plume then gm.plume.Transparency = 1.0 end
					end
				end
				-- Sweeping Blades (pivoted at ceiling Y = 13.7, synced to ServerTimeNow)
				local blPeriod = MazeConfig.Volcano.BladePeriodSec or 3.2
				for _, bm in ipairs(cachedBlades) do
					if playerPos and (bm.baseCF.Position - playerPos).Magnitude > trapMaxDist then continue end
					local ang = math.sin((t + bm.offset) / blPeriod * math.pi * 2) * math.rad(48)
					bm.model:PivotTo(bm.baseCF * CFrame.new(0, 13.7, 0) * CFrame.Angles(0, 0, ang))
				end
				-- Patrolling Cannibals (respects Distract StunnedUntil, synced to ServerTimeNow)
				for _, pm in ipairs(cachedPatrols) do
					local stunUntil = tonumber(pm.model:GetAttribute("StunnedUntil")) or 0
					if t >= stunUntil then
						local alpha = 0.5 - 0.5 * math.cos(t * 0.75)
						local curPos = pm.wpA:Lerp(pm.wpB, alpha)
						if playerPos and (curPos - playerPos).Magnitude > trapMaxDist then continue end
						local dir = if math.sin(t * 0.75) >= 0 then (pm.wpB - pm.wpA) else (pm.wpA - pm.wpB)
						if dir.Magnitude > 0.1 then
							pm.model:PivotTo(CFrame.lookAt(curPos + Vector3.new(0, 3, 0), curPos + Vector3.new(0, 3, 0) + dir.Unit))
						end
					end
				end
			end
		elseif zone == "Mountain" then
			local mLab = cachedMLab
			if not mLab or not mLab.Parent then
				local messina = workspace:FindFirstChild("MessinaStraitsZone")
				mLab = if messina then messina:FindFirstChild("MountainLabyrinth", true) else nil
			end
			if mLab then
				if cachedMLab ~= mLab then
					cachedMLab = mLab
					table.clear(cachedLanternRibbons)
					table.clear(cachedBoulders)
					table.clear(cachedFrosts)
					for _, d in ipairs(mLab:GetDescendants()) do
						if d:IsA("BasePart") and d:GetAttribute("IsLanternRibbon") == true then
							table.insert(cachedLanternRibbons, {
								part = d,
								topPivot = d.Position + Vector3.new(0, d.Size.Y * 0.5, 0),
							})
						elseif d:IsA("Model") and d.Name == "RollingBoulder" then
							local sPos = d:GetAttribute("StartPos")
							local ePos = d:GetAttribute("EndPos")
							if typeof(sPos) == "Vector3" and typeof(ePos) == "Vector3" then
								table.insert(cachedBoulders, { model = d, startPos = sPos, endPos = ePos })
							end
						elseif d:IsA("BasePart") and d:GetAttribute("IsFrostPatch") == true then
							table.insert(cachedFrosts, d)
						end
					end
				end
				if tier <= 1 then
					for _, rec in ipairs(cachedLanternRibbons) do
						local d = rec.part
						if d.Parent then
							if playerPos and (rec.topPivot - playerPos).Magnitude > trapMaxDist then continue end
							local sway = math.sin(t * 2.2 + rec.topPivot.X * 0.1) * math.rad(14)
							d.CFrame = CFrame.new(rec.topPivot) * CFrame.Angles(sway, 0, sway * 0.6) * CFrame.new(0, -d.Size.Y * 0.5, 0)
						end
					end
				end
				-- Rolling Boulders (on floor, synced to ServerTimeNow)
				local bPeriod = MazeConfig.Mountain.BoulderPeriodSec or 5.5
				local bRad = (MazeConfig.Mountain.BoulderDiameter or 10.08) * 0.5
				for _, bm in ipairs(cachedBoulders) do
					local alpha = 0.5 - 0.5 * math.cos((t / bPeriod) * math.pi * 2)
					local pos = bm.startPos:Lerp(bm.endPos, alpha) + Vector3.new(0, bRad, 0)
					if playerPos and (pos - playerPos).Magnitude > trapMaxDist then continue end
					bm.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, -alpha * math.pi * 4))
				end
			end
		end
	end)
end

return MazeController
