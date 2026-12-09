--!strict

-- Client-side Story NPC Dialogue UI + Floating Quest Markers ('!' / '★') + Smooth Facing & Messina Export Desk button.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NpcsConfig = require(Shared.Config.Npcs)
local QuestConfig = require(Shared.Config.Quest)
local Palette = require(Shared.Config.Palette)
local Net = require(Shared.Net)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local EffectsController = require(script.Parent.Parent.Controllers.EffectsController)

local NpcDialogueController = {}

local dialogueGui: ScreenGui
local modalCard: Frame
local speakerNameLbl: TextLabel
local speakerTitleLbl: TextLabel
local bodyLbl: TextLabel
local continueArrowLbl: TextLabel
local questLineLbl: TextLabel
local actionBtn: TextButton
local exportBtn: TextButton
local closeBtn: TextButton
local modalScale: UIScale

local activeNpcId: string? = nil
local activeClaimKind: "Story" | "Company" | nil = nil
local npcBaseCFrames: { [string]: CFrame } = {}
local typeToken = 0
local isTyping = false
local activeBubbleGui: BillboardGui? = nil
local lastAmbientByNpc: { [string]: number } = {}

local NPC_VOICE_PITCH: { [string]: number } = {
	CaptainMaris = 0.86,
	OldAnglerSal = 0.82,
	HarbormasterBarnaby = 1.0,
	DirectorLorenzo = 0.96,
	KeeperElena = 1.18,
	ExplorerSofia = 1.22,
}

local voiceBlipSound: Sound? = nil
local function playVoiceBlip(npcId: string)
	if not voiceBlipSound then
		local s = Instance.new("Sound")
		s.Name = "NpcVoiceBlip"
		s.SoundId = "rbxassetid://6895079853"
		s.Volume = 0.12
		s.Parent = SoundService
		voiceBlipSound = s
	end
	if voiceBlipSound then
		voiceBlipSound.PlaybackSpeed = (NPC_VOICE_PITCH[npcId] or 1.0) + (math.random() - 0.5) * 0.06
		voiceBlipSound:Play()
	end
end

local function ensureStorySpeechBubble(npcId: string): (BillboardGui?, TextLabel?)
	local folder = workspace:FindFirstChild("StoryNpcs")
	local rig = if folder then folder:FindFirstChild(npcId) else nil
	local head = if rig then rig:FindFirstChild("Head") else nil
	local attach = if head and head:IsA("BasePart") then head elseif rig and rig:IsA("Model") then rig.PrimaryPart else nil
	if not attach or not attach:IsA("BasePart") then
		return nil, nil
	end
	local existing = attach:FindFirstChild("StoryNpcSpeechBubble")
	if existing and existing:IsA("BillboardGui") then
		local lbl = existing:FindFirstChild("BubbleText", true)
		return existing, if lbl and lbl:IsA("TextLabel") then lbl else nil
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "StoryNpcSpeechBubble"
	bb.Size = UDim2.fromOffset(210, 62)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.MaxDistance = 64
	bb.AlwaysOnTop = false
	bb.Enabled = false
	bb.Parent = attach

	local bg = Instance.new("Frame")
	bg.Name = "BubbleBox"
	bg.Size = UDim2.new(1, 0, 1, -10)
	bg.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
	bg.BackgroundTransparency = 0.12
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 10)
	cr.Parent = bg
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = Palette.Colors.HarborBrass
	st.Parent = bg

	local tail = Instance.new("TextLabel")
	tail.Name = "BubbleTail"
	tail.Size = UDim2.fromOffset(18, 12)
	tail.Position = UDim2.new(0.5, 0, 1, -11)
	tail.AnchorPoint = Vector2.new(0.5, 0)
	tail.BackgroundTransparency = 1
	tail.Text = "▼"
	tail.TextColor3 = Palette.Colors.HarborBrass
	tail.TextScaled = true
	tail.Font = Enum.Font.GothamBold
	tail.Parent = bb

	local lbl = Instance.new("TextLabel")
	lbl.Name = "BubbleText"
	lbl.Size = UDim2.new(1, -14, 1, -8)
	lbl.Position = UDim2.new(0, 7, 0, 4)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamMedium
	lbl.Text = ""
	lbl.TextColor3 = Palette.Colors.SailCream
	lbl.TextWrapped = true
	lbl.TextScaled = true
	lbl.Parent = bg

	return bb, lbl
end

local function computeQuestStateForNpc(npcId: string, st: any): (string, string?, "Story" | "Company" | nil)
	if type(st) ~= "table" then
		return "", nil, nil
	end
	-- Check active StoryQuest
	local sqIdx = math.max(1, math.floor(tonumber(st.storyQuestIndex) or 1))
	local sq = QuestConfig.StoryQuests[sqIdx]
	if sq and sq.npcId == npcId then
		local prog, target, ready, locked = QuestConfig.getStoryProgress(sq, st)
		if ready then
			return "★", string.format("📜 Harbor Ch.%d Ready: %s (%d/%d)", sq.chapter, sq.title, prog, target), "Story"
		elseif not locked then
			return "!", string.format("📜 Harbor Ch.%d: %s (%d/%d)", sq.chapter, sq.prompt, prog, target), nil
		end
	end

	-- Check active Messina Company Quest
	local cqIdx = math.max(1, math.floor(tonumber(st.companyQuestIndex) or 1))
	local cq = QuestConfig.CompanyQuests[cqIdx]
	if cq and cq.npcId == npcId then
		local prog, target, ready, locked = QuestConfig.getCompanyProgress(cq, st)
		if ready then
			return "★", string.format("⚓ Company Ch.%d Ready: %s (%d/%d)", cq.chapter, cq.title, prog, target), "Company"
		elseif not locked then
			return "!", string.format("⚓ Company Ch.%d: %s (%d/%d)", cq.chapter, cq.prompt, prog, target), nil
		end
	end

	return "", nil, nil
end

local function refreshNpcMarkers()
	local folder = workspace:FindFirstChild("StoryNpcs")
	if not folder then
		return
	end
	local st = State.get()
	for _, rig in ipairs(folder:GetChildren()) do
		if rig:IsA("Model") then
			local hrp = rig:FindFirstChild("HumanoidRootPart")
			local bb = if hrp then hrp:FindFirstChild("NpcOverhead") else nil
			local mk = if bb then bb:FindFirstChild("QuestMarker") else nil
			if mk and mk:IsA("TextLabel") then
				local symbol = computeQuestStateForNpc(rig.Name, st)
				mk.Text = symbol
				mk.TextColor3 = if symbol == "★" then Color3.fromRGB(92, 255, 138) else Color3.fromRGB(255, 224, 72)
			end
		end
	end
end

local function closeDialogue()
	typeToken += 1
	isTyping = false
	activeNpcId = nil
	activeClaimKind = nil
	if activeBubbleGui then
		activeBubbleGui.Enabled = false
		activeBubbleGui = nil
	end
	if modalCard then
		modalCard.Visible = false
	end
end

local function finishTypewriterNow()
	if not isTyping then
		return
	end
	typeToken += 1
	isTyping = false
	if bodyLbl then
		bodyLbl.MaxVisibleGraphemes = -1
	end
	if continueArrowLbl then
		continueArrowLbl.Visible = true
	end
	if activeBubbleGui then
		local lbl = activeBubbleGui:FindFirstChild("BubbleText", true)
		if lbl and lbl:IsA("TextLabel") then
			lbl.MaxVisibleGraphemes = -1
		end
	end
end

local function openDialogue(npcId: string)
	local spec = NpcsConfig.ById[npcId]
	if not spec or not modalCard then
		return
	end
	activeNpcId = npcId
	Net.get("TalkToNpc"):FireServer(npcId)
	EffectsController.playSound("SettingsOn")

	local st = State.get()
	local qSymbol, qText, claimKind = computeQuestStateForNpc(npcId, st)
	activeClaimKind = claimKind

	speakerNameLbl.Text = spec.name
	speakerTitleLbl.Text = spec.title
	local bubbleMsg = spec.greeting
	local line: string
	if claimKind ~= nil and qText then
		line = "Splendid work, Captain! Your quest reward is ready — press the Claim button below!"
		bubbleMsg = "Quest complete! Claim your reward!"
	elseif qSymbol == "!" and qText then
		local weatherTip = ""
		local sqIdx = math.max(1, math.floor(tonumber(st and st.storyQuestIndex) or 1))
		local activeSq = QuestConfig.StoryQuests[sqIdx]
		if activeSq and activeSq.id == "Story_WeatherHunter" and activeSq.npcId == npcId then
			local curW = tostring(workspace:GetAttribute("WeatherId") or "Clear")
			local nightNote = if workspace:GetAttribute("IsNightTide") == true then " (Night Tide active!)" else ""
			weatherTip = string.format("\n\nCurrent sky: %s%s", curW, nightNote)
		end
		line = spec.greeting .. "\n\n" .. qText .. weatherTip
	else
		line = spec.greeting
		if #spec.loreLines > 0 then
			line ..= "\n\n" .. spec.loreLines[math.random(1, #spec.loreLines)]
		end
	end
	bodyLbl.Text = line
	bodyLbl.MaxVisibleGraphemes = 0
	if continueArrowLbl then
		continueArrowLbl.Visible = false
	end

	-- Pop-in spring + typewriter text & overhead speech bubble!
	if activeBubbleGui and activeBubbleGui.Parent then
		activeBubbleGui.Enabled = false
	end
	local bb, bbLbl = ensureStorySpeechBubble(npcId)
	if bb and bbLbl then
		bbLbl.Text = bubbleMsg
		bbLbl.MaxVisibleGraphemes = 0
		bb.Enabled = true
		activeBubbleGui = bb
	end

	typeToken += 1
	local myTypeToken = typeToken
	isTyping = true
	task.spawn(function()
		local total = utf8.len(line) or #line
		local bubbleTotal = utf8.len(bubbleMsg) or #bubbleMsg
		if bbLbl then
			bbLbl.Text = "• • •"
			bbLbl.MaxVisibleGraphemes = -1
			task.wait(0.16)
			if typeToken ~= myTypeToken then
				return
			end
			bbLbl.Text = bubbleMsg
			bbLbl.MaxVisibleGraphemes = 0
		end
		for i = 1, total do
			if typeToken ~= myTypeToken then
				return
			end
			bodyLbl.MaxVisibleGraphemes = i
			if bbLbl and i <= bubbleTotal then
				bbLbl.MaxVisibleGraphemes = i
			end
			if i % 4 == 1 then
				playVoiceBlip(npcId)
			end
			local ch = line:sub(i, i)
			if ch == "." or ch == "!" or ch == "?" then
				task.wait(0.085)
			elseif ch == "," then
				task.wait(0.045)
			else
				task.wait(0.019)
			end
		end
		if typeToken == myTypeToken then
			isTyping = false
			bodyLbl.MaxVisibleGraphemes = -1
			if bbLbl then
				bbLbl.MaxVisibleGraphemes = -1
			end
			if continueArrowLbl then
				continueArrowLbl.Visible = true
			end
		end
	end)

	if qText then
		questLineLbl.Text = qText
		questLineLbl.Visible = true
	else
		questLineLbl.Visible = false
	end

	if claimKind == "Story" then
		actionBtn.Visible = true
		actionBtn.Text = "🎁 Claim Harbor Quest!"
		actionBtn.BackgroundColor3 = Palette.Colors.Success
	elseif claimKind == "Company" then
		actionBtn.Visible = true
		actionBtn.Text = "🎁 Claim Company Contract!"
		actionBtn.BackgroundColor3 = Palette.Colors.HeaderSky
	else
		actionBtn.Visible = false
	end

	local cqIdx = math.max(1, math.floor(tonumber(st and st.companyQuestIndex) or 1))
	exportBtn.Visible = (npcId == "DirectorLorenzo") and (cqIdx >= 3)

	-- Turn NPC smoothly toward local player
	local folder = workspace:FindFirstChild("StoryNpcs")
	local rig = if folder then folder:FindFirstChild(npcId) else nil
	local lpChar = Players.LocalPlayer.Character
	local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") else nil
	if rig and rig:IsA("Model") and rig.PrimaryPart and lpHrp and lpHrp:IsA("BasePart") then
		if not npcBaseCFrames[npcId] then
			npcBaseCFrames[npcId] = rig:GetPivot()
		end
		local pos = rig:GetPivot().Position
		local target = Vector3.new(lpHrp.Position.X, pos.Y, lpHrp.Position.Z)
		if (target - pos).Magnitude > 0.5 then
			rig:PivotTo(CFrame.lookAt(pos, target))
		end
	end

	modalCard.Visible = true
	if modalScale then
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		local targetS = math.clamp(math.min(vpW / 540, vpH / 420), 0.70, 1.0)
		modalScale.Scale = targetS * 0.84
		TweenService:Create(modalScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetS }):Play()
	end
end

function NpcDialogueController.Init()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")

	dialogueGui = Instance.new("ScreenGui")
	dialogueGui.Name = "HarborNpcDialogueGui"
	dialogueGui.ResetOnSpawn = false
	dialogueGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	dialogueGui.DisplayOrder = 28
	dialogueGui.Parent = pg

	modalCard = ChunkyUI.createPanel({
		name = "NpcDialogueCard",
		size = UDim2.fromOffset(480, 210),
		position = UDim2.new(0.5, 0, 1, -110),
		anchorPoint = Vector2.new(0.5, 1),
		bgColor = Palette.Colors.DarkPanelBg,
		cornerDots = true,
		parent = dialogueGui,
		zIndex = 30,
	})
	modalCard.Visible = false

	modalScale = Instance.new("UIScale")
	modalScale.Scale = 1
	modalScale.Parent = modalCard
	local function updateScale()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		modalScale.Scale = math.clamp(math.min(vpW / 540, vpH / 420), 0.70, 1.0)
	end
	updateScale()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	speakerNameLbl = ChunkyUI.createLabel({
		name = "SpeakerName",
		text = "Harbormaster Barnaby",
		size = UDim2.new(1, -140, 0, 24),
		position = UDim2.fromOffset(14, 10),
		textColor = Palette.Colors.HarborBrass,
		textSize = 18,
		font = Palette.Fonts.Heading,
		parent = modalCard,
		zIndex = 32,
		stroke = true,
	})
	speakerNameLbl.TextXAlignment = Enum.TextXAlignment.Left

	speakerTitleLbl = ChunkyUI.createLabel({
		name = "SpeakerTitle",
		text = "Harbor Master",
		size = UDim2.new(1, -140, 0, 16),
		position = UDim2.fromOffset(14, 34),
		textColor = Palette.Colors.SeafoamRim,
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = modalCard,
		zIndex = 32,
	})
	speakerTitleLbl.TextXAlignment = Enum.TextXAlignment.Left

	bodyLbl = ChunkyUI.createLabel({
		name = "DialogueBody",
		text = "",
		size = UDim2.new(1, -28, 0, 74),
		position = UDim2.fromOffset(14, 54),
		textColor = Palette.Colors.SailCream,
		textSize = 14,
		font = Palette.Fonts.Body,
		parent = modalCard,
		zIndex = 32,
	})
	bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
	bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
	bodyLbl.TextWrapped = true

	continueArrowLbl = ChunkyUI.createLabel({
		name = "ContinueArrow",
		text = "▼",
		size = UDim2.fromOffset(18, 18),
		position = UDim2.new(1, -18, 0, 112),
		textColor = Palette.Colors.HarborBrass,
		textSize = 13,
		font = Palette.Fonts.Heading,
		parent = modalCard,
		zIndex = 33,
	})
	continueArrowLbl.Visible = false

	-- Click dialogue body to skip typewriter animation immediately
	modalCard.InputBegan:Connect(function(input)
		if isTyping and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			finishTypewriterNow()
		end
	end)

	questLineLbl = ChunkyUI.createLabel({
		name = "QuestLine",
		text = "",
		size = UDim2.new(1, -28, 0, 22),
		position = UDim2.fromOffset(14, 130),
		textColor = Color3.fromRGB(130, 248, 172),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = modalCard,
		zIndex = 32,
	})
	questLineLbl.TextXAlignment = Enum.TextXAlignment.Left
	questLineLbl.TextTruncate = Enum.TextTruncate.AtEnd

	actionBtn = ChunkyUI.createGlossyButton({
		name = "ClaimDialogueQuestBtn",
		text = "✅ Claim Quest",
		size = UDim2.fromOffset(180, 34),
		position = UDim2.new(0, 14, 1, -12),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.Success,
		textSize = 13,
		parent = modalCard,
		zIndex = 33,
		onClick = function()
			if activeClaimKind == "Story" then
				Net.get("ClaimStoryQuest"):FireServer()
			elseif activeClaimKind == "Company" then
				Net.get("ClaimCompanyQuest"):FireServer()
			end
			closeDialogue()
		end,
	})
	actionBtn.Visible = false

	exportBtn = ChunkyUI.createGlossyButton({
		name = "MessinaExportBtn",
		text = "📦 Export Bag (+10%)",
		size = UDim2.fromOffset(170, 34),
		position = UDim2.new(0, 202, 1, -12),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.HeaderGold,
		textSize = 13,
		parent = modalCard,
		zIndex = 33,
		onClick = function()
			Net.get("SellToMessinaCompany"):FireServer()
		end,
	})
	exportBtn.Visible = false

	closeBtn = ChunkyUI.createGlossyButton({
		name = "CloseDialogueBtn",
		text = "Close",
		size = UDim2.fromOffset(88, 34),
		position = UDim2.new(1, -14, 1, -12),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.PanelDark,
		textSize = 13,
		parent = modalCard,
		zIndex = 33,
		onClick = closeDialogue,
	})

	ProximityPromptService.PromptTriggered:Connect(function(prompt, triggerPlayer)
		if triggerPlayer ~= Players.LocalPlayer or prompt.Name ~= "TalkNpcPrompt" then
			return
		end
		local npcId = prompt:GetAttribute("NpcId")
		if type(npcId) == "string" then
			openDialogue(npcId)
		end
	end)

	-- Auto-close dialogue if player walks away + ambient greeting bubbles when walking near idle Story NPCs
	RunService.Heartbeat:Connect(function()
		local lpChar = Players.LocalPlayer.Character
		local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") else nil
		if activeNpcId and modalCard.Visible then
			local spec = NpcsConfig.ById[activeNpcId]
			if not spec or not lpHrp or not lpHrp:IsA("BasePart") or (lpHrp.Position - spec.position).Magnitude > 22 then
				closeDialogue()
			end
			return
		end
		if lpHrp and lpHrp:IsA("BasePart") then
			local now = os.clock()
			if now - (lastAmbientByNpc._global or 0) < 10 then
				return
			end
			local closestSpec: any = nil
			local closestDist = 22
			for _, spec in ipairs(NpcsConfig.List) do
				local d = (lpHrp.Position - spec.position).Magnitude
				if d <= closestDist and (now - (lastAmbientByNpc[spec.id] or 0)) >= 18 then
					closestDist = d
					closestSpec = spec
				end
			end
			if closestSpec then
				lastAmbientByNpc._global = now
				lastAmbientByNpc[closestSpec.id] = now
				local bb, bbLbl = ensureStorySpeechBubble(closestSpec.id)
				if bb and bbLbl then
					bbLbl.Text = closestSpec.greeting
					bbLbl.MaxVisibleGraphemes = -1
					bb.Enabled = true
					task.delay(3.4, function()
						if activeNpcId ~= closestSpec.id and bb.Parent then
							bb.Enabled = false
						end
					end)
				end
			end
		end
	end)

	State.onChanged(function()
		refreshNpcMarkers()
		if activeNpcId and modalCard.Visible then
			local _, qText, claimKind = computeQuestStateForNpc(activeNpcId, State.get())
			activeClaimKind = claimKind
			if qText then
				questLineLbl.Text = qText
				questLineLbl.Visible = true
			end
		end
	end)
	task.delay(1.2, refreshNpcMarkers)
end

return NpcDialogueController
