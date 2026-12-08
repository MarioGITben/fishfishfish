--!strict

-- Client-side Story NPC Dialogue UI + Floating Quest Markers ('!' / '★') + Smooth Facing & Messina Export Desk button.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
local questLineLbl: TextLabel
local actionBtn: TextButton
local exportBtn: TextButton
local closeBtn: TextButton

local activeNpcId: string? = nil
local activeClaimKind: "Story" | "Company" | nil = nil
local npcBaseCFrames: { [string]: CFrame } = {}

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
	activeNpcId = nil
	activeClaimKind = nil
	if modalCard then
		modalCard.Visible = false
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
	local _, qText, claimKind = computeQuestStateForNpc(npcId, st)
	activeClaimKind = claimKind

	speakerNameLbl.Text = spec.name
	speakerTitleLbl.Text = spec.title
	local line = spec.greeting
	if #spec.loreLines > 0 then
		line ..= "\n\n" .. spec.loreLines[math.random(1, #spec.loreLines)]
	end
	bodyLbl.Text = line

	if qText then
		questLineLbl.Text = qText
		questLineLbl.Visible = true
	else
		questLineLbl.Visible = false
	end

	if claimKind == "Story" then
		actionBtn.Visible = true
		actionBtn.Text = "✅ Claim Harbor Quest"
		actionBtn.BackgroundColor3 = Palette.Colors.Success
	elseif claimKind == "Company" then
		actionBtn.Visible = true
		actionBtn.Text = "✅ Claim Company Contract"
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

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = modalCard
	local function updateScale()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		scale.Scale = math.clamp(math.min(vpW / 540, vpH / 420), 0.70, 1.0)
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

	-- Auto-close dialogue if player walks away
	RunService.Heartbeat:Connect(function()
		if not activeNpcId or not modalCard.Visible then
			return
		end
		local spec = NpcsConfig.ById[activeNpcId]
		local lpChar = Players.LocalPlayer.Character
		local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") else nil
		if not spec or not lpHrp or not lpHrp:IsA("BasePart") or (lpHrp.Position - spec.position).Magnitude > 22 then
			closeDialogue()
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
