--!strict

-- Client-side Wood-and-Brass Story NPC Dialogue UI:
-- • Stepped MagicaVoxel pixel borders + brass corners + live 3D NPC portrait with talking bob
-- • Smart auto-pagination for long NPC wording + dedicated NEXT ▶ / ◀ / DONE buttons & [Space] skip/advance
-- • Claim Quest & Messina Export Desk actions + floating quest markers ('!' / '★')

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NpcsConfig = require(Shared.Config.Npcs)
local QuestConfig = require(Shared.Config.Quest)
local Palette = require(Shared.Config.Palette)
local HudIconBuilder = require(Shared.Util.HudIconBuilder)
local Net = require(Shared.Net)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local EffectsController = require(script.Parent.Parent.Controllers.EffectsController)
local QuestController = require(script.Parent.Parent.Controllers.QuestController)

local NpcDialogueController = {}

local dialogueGui: ScreenGui
local modalCard: Frame
local speakerNameLbl: TextLabel
local speakerTitleLbl: TextLabel
local portraitVp: ViewportFrame
local portraitScale: UIScale
local bodyLbl: TextLabel
local questLineLbl: TextLabel
local pagePillLbl: TextLabel
local prevPageBtn: TextButton
local nextBtn: TextButton
local actionBtn: TextButton
local exportBtn: TextButton
local modalScale: UIScale

local activeNpcId: string? = nil
local activeClaimKind: "Story" | "Company" | nil = nil
local activeQuestTarget: string? = nil
local activeQuestPrompt: string? = nil
local activePages: { string } = { "" }
local activePageIdx = 1
local activeBubbleMsg = ""

local npcBaseCFrames: { [string]: CFrame } = {}
local portraitCache: { [string]: Model } = {}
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
	OldExplorerRemo = 0.84,
}

local voiceBlipSound: Sound? = nil
local function playVoiceBlip(npcId: string)
	if SoundService:GetAttribute("_HarborSfxMuted") == true then
		return
	end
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

-- Splits long NPC dialogue into clean sentence/paragraph-aligned pages so text never overflows!
function NpcDialogueController.paginateDialogue(text: string, maxChars: number?): { string }
	local limit = maxChars or 135
	local trimmed = string.gsub(text or "", "^%s*(.-)%s*$", "%1")
	if trimmed == "" then
		return { "" }
	end
	local pages: { string } = {}
	for para in string.gmatch(trimmed .. "\n\n", "(.-)\n\n") do
		local cleanPara = string.gsub(para, "^%s*(.-)%s*$", "%1")
		if cleanPara ~= "" then
			if #cleanPara <= limit then
				table.insert(pages, cleanPara)
			else
				local cur = ""
				local normalized = cleanPara:gsub("([%.%!%?])%s+", "%1\0")
				for sent in string.gmatch(normalized .. "\0", "(.-)\0") do
					local s = string.gsub(sent, "^%s*(.-)%s*$", "%1")
					if s ~= "" then
						if cur == "" then
							if #s <= limit then
								cur = s
							else
								-- Word-wrap oversized single sentence cleanly
								for word in string.gmatch(s, "%S+") do
									if #cur + #word + 1 > limit and cur ~= "" then
										table.insert(pages, cur)
										cur = word
									else
										cur = if cur == "" then word else (cur .. " " .. word)
									end
								end
							end
						elseif #cur + #s + 1 <= limit then
							cur = cur .. " " .. s
						else
							table.insert(pages, cur)
							cur = s
						end
					end
				end
				if cur ~= "" then
					table.insert(pages, cur)
				end
			end
		end
	end
	if #pages == 0 then
		return { trimmed }
	end
	return pages
end

local function mountNpcPortrait(npcId: string)
	if not portraitVp then
		return
	end
	local cached = portraitCache[npcId]
	if not cached then
		local folder = workspace:FindFirstChild("StoryNpcs")
		local rig = if folder then folder:FindFirstChild(npcId) else nil
		if rig and rig:IsA("Model") then
			local clone = rig:Clone()
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("Humanoid") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CastShadow = false
				end
			end
			portraitCache[npcId] = clone
			cached = clone
		end
	end

	if cached then
		local m = cached:Clone()
		ChunkyUI.setViewportModel(portraitVp, m, Vector3.new(0.28, 0.16, -0.94).Unit, 1.45)
		local head = m:FindFirstChild("Head")
		local cam = portraitVp.CurrentCamera
		if head and head:IsA("BasePart") and cam then
			local focus = head.Position - Vector3.new(0, 0.35, 0)
			local look = (head.CFrame.LookVector * 3.1 + head.CFrame.RightVector * 0.85 + Vector3.new(0, 0.45, 0))
			cam.CFrame = CFrame.lookAt(focus + look, focus)
		end
	else
		local m, dir, zoom = HudIconBuilder.build("QuestScroll")
		ChunkyUI.setViewportModel(portraitVp, m, dir, zoom)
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
	bb.Size = UDim2.fromOffset(216, 62)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
	bb.MaxDistance = 64
	bb.AlwaysOnTop = false
	bb.Enabled = false
	bb.Parent = attach

	local bg = Instance.new("Frame")
	bg.Name = "BubbleBox"
	bg.Size = UDim2.new(1, 0, 1, -10)
	bg.BackgroundColor3 = Palette.HarborModal.FrameBg
	bg.BackgroundTransparency = 0.08
	bg.BorderSizePixel = 0
	bg.ZIndex = 2
	bg.Parent = bb
	ChunkyUI.applyPixelChrome(bg, {
		steps = 1,
		pixelSize = 2,
		bgColor = Palette.HarborModal.FrameBg,
		bgTransparency = 0.08,
		borderColor = Palette.Colors.HarborBrass,
	})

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
	tail.ZIndex = 3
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
	lbl.ZIndex = 4
	lbl.Parent = bg

	return bb, lbl
end

function NpcDialogueController.isNpcActiveForPlayer(npcId: string, st: any): (boolean, boolean)
	if type(st) ~= "table" or type(npcId) ~= "string" then
		return false, false
	end
	local tutDone = (tonumber(st.questStep) or 1) > #QuestConfig.Steps
	if tutDone then
		local sqIdx = math.max(1, math.floor(tonumber(st.storyQuestIndex) or 1))
		local sq = QuestConfig.StoryQuests[sqIdx]
		if sq and sq.npcId == npcId then
			local _, _, _, locked = QuestConfig.getStoryProgress(sq, st)
			if not locked then
				return true, false
			end
		end
	end

	local cqIdx = math.max(1, math.floor(tonumber(st.companyQuestIndex) or 1))
	local cq = QuestConfig.CompanyQuests[cqIdx]
	if cq and cq.npcId == npcId then
		local _, _, _, locked = QuestConfig.getCompanyProgress(cq, st)
		if not locked then
			return true, false
		end
	end

	if npcId == "DirectorLorenzo" and cqIdx >= 3 then
		return true, true
	end

	return false, false
end

local function computeQuestStateForNpc(npcId: string, st: any): (string, string?, "Story" | "Company" | nil, string?, string?)
	if type(st) ~= "table" then
		return "", nil, nil, nil, nil
	end
	local tutDone = (tonumber(st.questStep) or 1) > #QuestConfig.Steps
	if tutDone then
		local sqIdx = math.max(1, math.floor(tonumber(st.storyQuestIndex) or 1))
		local sq = QuestConfig.StoryQuests[sqIdx]
		if sq and sq.npcId == npcId then
			local prog, target, ready, locked, needsBriefing = QuestConfig.getStoryProgress(sq, st)
			if ready then
				return "★", string.format("Harbor Ch.%d Ready: %s (%d/%d)", sq.chapter, sq.title, prog, target), "Story", sq.targetName, sq.npcBriefingDialogue
			elseif not locked then
				local pTxt = if needsBriefing and sq.briefingPrompt then sq.briefingPrompt else sq.prompt
				return "!", string.format("Harbor Ch.%d: %s (%d/%d)", sq.chapter, pTxt, prog, target), nil, sq.targetName, sq.npcBriefingDialogue
			end
		end
	end

	local cqIdx = math.max(1, math.floor(tonumber(st.companyQuestIndex) or 1))
	local cq = QuestConfig.CompanyQuests[cqIdx]
	if cq and cq.npcId == npcId then
		local prog, target, ready, locked, needsBriefing = QuestConfig.getCompanyProgress(cq, st)
		if ready then
			return "★", string.format("Company Ch.%d Ready: %s (%d/%d)", cq.chapter, cq.title, prog, target), "Company", cq.targetName, cq.npcBriefingDialogue
		elseif not locked then
			local pTxt = if needsBriefing and cq.briefingPrompt then cq.briefingPrompt else cq.prompt
			return "!", string.format("Company Ch.%d: %s (%d/%d)", cq.chapter, pTxt, prog, target), nil, cq.targetName, cq.npcBriefingDialogue
		end
	end

	return "", nil, nil, nil, nil
end

local function isNpcStoryCompleted(npcId: string, st: any): boolean
	if type(st) ~= "table" then
		return false
	end
	local tutDone = (tonumber(st.questStep) or 1) > #QuestConfig.Steps
	if not tutDone then
		return false
	end
	local sqIdx = math.max(1, math.floor(tonumber(st.storyQuestIndex) or 1))
	local cqIdx = math.max(1, math.floor(tonumber(st.companyQuestIndex) or 1))
	-- Check if this NPC has any remaining story or company quest at or after the player's current index
	for i = sqIdx, #QuestConfig.StoryQuests do
		if QuestConfig.StoryQuests[i].npcId == npcId then
			return false
		end
	end
	for i = cqIdx, #QuestConfig.CompanyQuests do
		if QuestConfig.CompanyQuests[i].npcId == npcId then
			return false
		end
	end
	return true
end

local function pickWeatherSmallTalk(npcId: string): string?
	local wId = tostring(workspace:GetAttribute("WeatherId") or "Clear")
	local isNight = workspace:GetAttribute("IsNightTide") == true
	if wId == "Storm" then
		if npcId == "OldAnglerSal" then
			return "Hear that thunder rolling across the bay? Stormy water wakes up the rarest trophy fish!"
		elseif npcId == "KeeperElena" then
			return "Torre Faro's beam is running at full power through this gale — keep your bow steady!"
		end
		return "Quite a squall blowing in! Mind the swell if you're taking a boat past the breakwater."
	elseif wId == "Rain" then
		if npcId == "HarbormasterBarnaby" then
			return "Harbor lanterns look cozy in the rain — and the fish always bite faster in a drizzle!"
		end
		return "Steady coastal rain out there. Good weather for patient casting off the pier."
	elseif wId == "Windy" then
		if npcId == "CaptainMaris" then
			return "Brisk tailwinds today! Boats slice through the outer channel with extra speed."
		end
		return "Feel that sea breeze! Great wind in the sails if you're heading toward Coral Bay."
	elseif isNight then
		return "Night Tide's settled over the harbor — glowing lanterns and quiet moonlit waters."
	end
	return nil
end

local function refreshNpcMarkers()
	local folder = workspace:FindFirstChild("StoryNpcs")
	if not folder then
		return
	end
	local st = State.get()
	for _, rig in ipairs(folder:GetChildren()) do
		if rig:IsA("Model") then
			local spec = NpcsConfig.ById[rig.Name]
			local isAmbientGuide = spec ~= nil and spec.isAmbientGuide == true
			local canTalk, isExportOnly = NpcDialogueController.isNpcActiveForPlayer(rig.Name, st)
			local hrp = rig:FindFirstChild("HumanoidRootPart")
			local prompt = if hrp then hrp:FindFirstChild("TalkNpcPrompt") else nil
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = true
				prompt.ActionText = if isAmbientGuide
					then (spec.promptActionText or "Chat")
					elseif isExportOnly then "Export Desk"
					elseif canTalk then "Talk"
					else "Chat"
			end
			local bb = if hrp then hrp:FindFirstChild("NpcOverhead") else nil
			local mk = if bb then bb:FindFirstChild("QuestMarker") else nil
			if mk and mk:IsA("TextLabel") then
				if isAmbientGuide then
					mk.Text = spec.ambientMarker or "🧭"
					mk.TextColor3 = Color3.fromRGB(142, 226, 255)
				else
					local symbol = computeQuestStateForNpc(rig.Name, st)
					mk.Text = symbol
					mk.TextColor3 = if symbol == "★" then Color3.fromRGB(92, 255, 138) else Color3.fromRGB(255, 224, 72)
				end
			end
		end
	end
end

local function closeDialogue()
	typeToken += 1
	isTyping = false
	activeNpcId = nil
	activeClaimKind = nil
	activeQuestTarget = nil
	activeQuestPrompt = nil
	if portraitScale then
		portraitScale.Scale = 1
	end
	if activeBubbleGui then
		activeBubbleGui.Enabled = false
		activeBubbleGui = nil
	end
	if modalCard then
		modalCard.Visible = false
	end
end

local function refreshPaginationControls()
	local total = #activePages
	if pagePillLbl then
		pagePillLbl.Visible = (total > 1)
		pagePillLbl.Text = string.format(" %d / %d ", activePageIdx, total)
	end
	if prevPageBtn then
		prevPageBtn.Visible = (activePageIdx > 1)
	end
	if nextBtn then
		if isTyping then
			nextBtn.Text = "SKIP ▶"
			nextBtn.BackgroundColor3 = Palette.Colors.HeaderSky
		elseif activePageIdx < total then
			nextBtn.Text = "NEXT ▶"
			nextBtn.BackgroundColor3 = Palette.Colors.Success
		else
			nextBtn.Text = "DONE"
			nextBtn.BackgroundColor3 = Palette.HarborModal.SlatePanel
		end
	end
end

local function finishTypewriterNow()
	if not isTyping then
		return
	end
	typeToken += 1
	isTyping = false
	if portraitScale then
		portraitScale.Scale = 1
	end
	if bodyLbl then
		bodyLbl.MaxVisibleGraphemes = -1
	end
	if activeBubbleGui then
		local lbl = activeBubbleGui:FindFirstChild("BubbleText", true)
		if lbl and lbl:IsA("TextLabel") then
			lbl.MaxVisibleGraphemes = -1
		end
	end
	refreshPaginationControls()
end

local function showPage(idx: number)
	activePageIdx = math.clamp(idx, 1, math.max(1, #activePages))
	local line = activePages[activePageIdx] or ""
	local npcId = activeNpcId or "HarbormasterBarnaby"

	bodyLbl.Text = line
	bodyLbl.MaxVisibleGraphemes = 0
	typeToken += 1
	local myTypeToken = typeToken
	isTyping = true
	refreshPaginationControls()

	local bbLbl: TextLabel? = if activeBubbleGui then activeBubbleGui:FindFirstChild("BubbleText", true) :: TextLabel? else nil
	task.spawn(function()
		local total = utf8.len(line) or #line
		local bubbleTotal = utf8.len(activeBubbleMsg) or #activeBubbleMsg
		if bbLbl and activePageIdx == 1 then
			bbLbl.Text = "• • •"
			bbLbl.MaxVisibleGraphemes = -1
			task.wait(0.14)
			if typeToken ~= myTypeToken then
				return
			end
			bbLbl.Text = activeBubbleMsg
			bbLbl.MaxVisibleGraphemes = 0
		end
		for i = 1, total do
			if typeToken ~= myTypeToken then
				return
			end
			bodyLbl.MaxVisibleGraphemes = i
			if bbLbl and activePageIdx == 1 and i <= bubbleTotal then
				bbLbl.MaxVisibleGraphemes = i
			end
			if portraitScale then
				portraitScale.Scale = if (i % 6 < 3) then 1.03 else 1.0
			end
			if i % 4 == 1 then
				playVoiceBlip(npcId)
			end
			local ch = line:sub(i, i)
			if ch == "." or ch == "!" or ch == "?" then
				task.wait(0.08)
			elseif ch == "," then
				task.wait(0.04)
			else
				task.wait(0.017)
			end
		end
		if typeToken == myTypeToken then
			isTyping = false
			if portraitScale then
				portraitScale.Scale = 1
			end
			bodyLbl.MaxVisibleGraphemes = -1
			if bbLbl then
				bbLbl.MaxVisibleGraphemes = -1
			end
			refreshPaginationControls()
		end
	end)
end

local function handleNextOrAdvance()
	if not activeNpcId or not modalCard or not modalCard.Visible then
		return
	end
	if isTyping then
		finishTypewriterNow()
	elseif activePageIdx < #activePages then
		EffectsController.playSound("TabSwitch")
		showPage(activePageIdx + 1)
	else
		closeDialogue()
	end
end

local function openDialogue(npcId: string)
	local spec = NpcsConfig.ById[npcId]
	local st = State.get()
	local isAmbientGuide = spec ~= nil and spec.isAmbientGuide == true
	local canTalk = (not isAmbientGuide) and NpcDialogueController.isNpcActiveForPlayer(npcId, st)
	if not spec or not modalCard then
		return
	end
	activeNpcId = npcId
	if canTalk then
		Net.get("TalkToNpc"):FireServer(npcId)
	end
	EffectsController.playSound("SettingsOn")

	local qSymbol, qText, claimKind, qTarget, qBriefingDialogue = computeQuestStateForNpc(npcId, st)
	activeClaimKind = claimKind
	activeQuestTarget = qTarget
	activeQuestPrompt = qText

	speakerNameLbl.Text = string.upper(spec.name)
	speakerTitleLbl.Text = if isAmbientGuide or canTalk
		then ("  " .. string.upper(spec.title) .. "  ")
		else ("  " .. string.upper(spec.title) .. " • CASUAL CHAT  ")
	mountNpcPortrait(npcId)

	activeBubbleMsg = spec.greeting
	local fullLine: string
	if isAmbientGuide then
		local chartedMessina = type(st) == "table" and type(st.discoveredLandmarks) == "table" and st.discoveredLandmarks.Messina == true
		if chartedMessina and #spec.postStoryLines > 0 then
			local ownsTorch = type(st.items) == "table" and st.items.MessinaTorch == true
			local extra = if ownsTorch
				then "Ah, and I see you've earned the Messina Torch too — nothing's keeping you out of those dark caverns now!"
				else spec.postStoryLines[math.random(1, #spec.postStoryLines)]
			fullLine = spec.greeting .. "\n\n" .. extra
		else
			local parts = { spec.greeting }
			for _, lore in ipairs(spec.loreLines) do
				table.insert(parts, lore)
			end
			fullLine = table.concat(parts, "\n\n")
		end
	elseif claimKind ~= nil and qText then
		fullLine = "Splendid work, Captain! Your quest reward is ready — press the Claim button below!"
		activeBubbleMsg = "Quest complete! Claim your reward!"
	elseif qSymbol == "!" and qText then
		local weatherTip = ""
		local sqIdx = math.max(1, math.floor(tonumber(st and st.storyQuestIndex) or 1))
		local activeSq = QuestConfig.StoryQuests[sqIdx]
		if activeSq and activeSq.id == "Story_WeatherHunter" and activeSq.npcId == npcId then
			local curW = tostring(workspace:GetAttribute("WeatherId") or "Clear")
			local nightNote = if workspace:GetAttribute("IsNightTide") == true then " (Night Tide active!)" else ""
			weatherTip = string.format("\n\nCurrent sky: %s%s", curW, nightNote)
		end
		local intro = if type(qBriefingDialogue) == "string" and qBriefingDialogue ~= "" then qBriefingDialogue else spec.greeting
		fullLine = intro .. "\n\n" .. qText .. weatherTip
	elseif not canTalk then
		local finishedStory = isNpcStoryCompleted(npcId, st)
		local pool = if finishedStory and #spec.postStoryLines > 0 then spec.postStoryLines else spec.idleLines
		local weatherNote = pickWeatherSmallTalk(npcId)
		if weatherNote and math.random() < 0.38 then
			fullLine = weatherNote
		elseif #pool > 0 then
			fullLine = pool[math.random(1, #pool)]
		else
			fullLine = spec.greeting
		end
		activeBubbleMsg = fullLine
	else
		fullLine = spec.greeting
		if #spec.loreLines > 0 then
			fullLine ..= "\n\n" .. spec.loreLines[math.random(1, #spec.loreLines)]
		end
	end

	activePages = NpcDialogueController.paginateDialogue(fullLine, 135)
	activePageIdx = 1

	if activeBubbleGui and activeBubbleGui.Parent then
		activeBubbleGui.Enabled = false
	end
	local bb, bbLbl = ensureStorySpeechBubble(npcId)
	if bb and bbLbl then
		bbLbl.Text = activeBubbleMsg
		bbLbl.MaxVisibleGraphemes = 0
		bb.Enabled = true
		activeBubbleGui = bb
	end

	if qText then
		questLineLbl.Text = "📜 " .. qText
		questLineLbl.Visible = true
	else
		questLineLbl.Visible = false
	end

	if claimKind == "Story" then
		actionBtn.Visible = true
		actionBtn.Text = "Claim Harbor!"
		actionBtn.BackgroundColor3 = Palette.Colors.Success
	elseif claimKind == "Company" then
		actionBtn.Visible = true
		actionBtn.Text = "Claim Contract!"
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
		local targetS = math.clamp(math.min(vpW / 600, vpH / 440), 0.68, 1.0)
		modalScale.Scale = targetS * 0.86
		TweenService:Create(modalScale, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = targetS }):Play()
	end

	showPage(1)
end

function NpcDialogueController.Init()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local M = Palette.HarborModal

	dialogueGui = Instance.new("ScreenGui")
	dialogueGui.Name = "HarborNpcDialogueGui"
	dialogueGui.ResetOnSpawn = false
	dialogueGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	dialogueGui.DisplayOrder = 28
	dialogueGui.Parent = pg

	modalCard = Instance.new("Frame")
	modalCard.Name = "NpcDialogueCard"
	modalCard.Size = UDim2.fromOffset(560, 226)
	modalCard.Position = UDim2.new(0.5, 0, 1, -108)
	modalCard.AnchorPoint = Vector2.new(0.5, 1)
	modalCard.BackgroundColor3 = M.FrameBg
	modalCard.BorderSizePixel = 0
	modalCard.ZIndex = 30
	modalCard.Visible = false
	modalCard.Parent = dialogueGui

	local fpUnlock = Instance.new("TextButton")
	fpUnlock.Name = "FirstPersonCursorUnlock"
	fpUnlock.Size = UDim2.fromOffset(1, 1)
	fpUnlock.BackgroundTransparency = 1
	fpUnlock.BorderSizePixel = 0
	fpUnlock.Text = ""
	fpUnlock.AutoButtonColor = false
	fpUnlock.Active = false
	fpUnlock.Selectable = false
	fpUnlock.Modal = true
	fpUnlock.ZIndex = 30
	fpUnlock.Parent = modalCard

	ChunkyUI.applyPixelChrome(modalCard, {
		steps = 2,
		pixelSize = Palette.UI.PixelStepLarge,
		bgColor = M.FrameBg,
		borderColor = M.FrameBorder,
		topInnerHighlight = true,
	})
	ChunkyUI.addBrassCornerBrackets(modalCard, 36)

	modalScale = Instance.new("UIScale")
	modalScale.Scale = 1
	modalScale.Parent = modalCard
	local function updateScale()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		modalScale.Scale = math.clamp(math.min(vpW / 600, vpH / 440), 0.68, 1.0)
	end
	updateScale()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	end

	-- Wood-plank top header bar
	local headerBar = Instance.new("Frame")
	headerBar.Name = "Header"
	headerBar.Size = UDim2.new(1, -6, 0, 40)
	headerBar.Position = UDim2.fromOffset(3, 3)
	headerBar.BackgroundColor3 = M.WoodMid
	headerBar.BorderSizePixel = 0
	headerBar.ZIndex = 31
	headerBar.Parent = modalCard

	local hGrad = Instance.new("UIGradient")
	hGrad.Rotation = 90
	hGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, M.WoodTop),
		ColorSequenceKeypoint.new(0.5, M.WoodMid),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(118, 74, 36)),
	})
	hGrad.Parent = headerBar

	local botTrim = Instance.new("Frame")
	botTrim.Size = UDim2.new(1, 0, 0, 3)
	botTrim.Position = UDim2.new(0, 0, 1, -3)
	botTrim.BackgroundColor3 = M.BrassDark
	botTrim.BorderSizePixel = 0
	botTrim.ZIndex = 32
	botTrim.Parent = headerBar

	speakerNameLbl = ChunkyUI.createLabel({
		name = "SpeakerName",
		text = "HARBORMASTER BARNABY",
		size = UDim2.new(0, 220, 1, -4),
		position = UDim2.fromOffset(14, 0),
		textColor = Color3.fromRGB(255, 252, 244),
		textSize = 16,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = headerBar,
		zIndex = 32,
		stroke = true,
	})
	speakerNameLbl.AutomaticSize = Enum.AutomaticSize.X
	speakerNameLbl.Size = UDim2.new(0, 0, 1, -4)

	speakerTitleLbl = Instance.new("TextLabel")
	speakerTitleLbl.Name = "SpeakerTitle"
	speakerTitleLbl.AutomaticSize = Enum.AutomaticSize.X
	speakerTitleLbl.Size = UDim2.fromOffset(0, 20)
	speakerTitleLbl.Position = UDim2.new(0, 200, 0.5, -1)
	speakerTitleLbl.AnchorPoint = Vector2.new(0, 0.5)
	speakerTitleLbl.BackgroundColor3 = Color3.fromRGB(108, 72, 34)
	speakerTitleLbl.BorderSizePixel = 0
	speakerTitleLbl.FontFace = Palette.Fonts.Body
	speakerTitleLbl.TextSize = 10
	speakerTitleLbl.TextColor3 = Color3.fromRGB(255, 232, 168)
	speakerTitleLbl.Text = "  HARBOR MASTER  "
	speakerTitleLbl.ZIndex = 32
	speakerTitleLbl.Parent = headerBar
	ChunkyUI.applyPixelChrome(speakerTitleLbl, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(108, 72, 34),
		borderColor = M.BrassMid,
		proxyText = true,
	})
	speakerNameLbl:GetPropertyChangedSignal("TextBounds"):Connect(function()
		speakerTitleLbl.Position = UDim2.new(0, 24 + math.max(90, speakerNameLbl.TextBounds.X), 0.5, -1)
	end)

	local headerCloseBtn = ChunkyUI.createGlossyButton({
		name = "CloseDialogueXBtn",
		text = "×",
		size = UDim2.fromOffset(28, 26),
		position = UDim2.new(1, -10, 0.5, -1),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.CloseRed,
		textSize = 18,
		parent = headerBar,
		zIndex = 33,
		onClick = closeDialogue,
	})
	headerCloseBtn.Visible = true

	-- Live 3D NPC Portrait Frame (left side of dialogue body)
	local portraitFrame = Instance.new("Frame")
	portraitFrame.Name = "PortraitFrame"
	portraitFrame.Size = UDim2.fromOffset(88, 88)
	portraitFrame.Position = UDim2.fromOffset(14, 52)
	portraitFrame.BackgroundColor3 = M.CardDark
	portraitFrame.BorderSizePixel = 0
	portraitFrame.ZIndex = 31
	portraitFrame.Parent = modalCard
	ChunkyUI.applyPixelChrome(portraitFrame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		topInnerHighlight = true,
	})

	portraitVp = Instance.new("ViewportFrame")
	portraitVp.Name = "NpcPortraitVp"
	portraitVp.Size = UDim2.new(1, -8, 1, -8)
	portraitVp.Position = UDim2.fromOffset(4, 4)
	portraitVp.BackgroundTransparency = 1
	portraitVp.ZIndex = 32
	portraitVp.Parent = portraitFrame
	portraitScale = Instance.new("UIScale")
	portraitScale.Scale = 1
	portraitScale.Parent = portraitVp

	-- Dialogue body panel
	bodyLbl = ChunkyUI.createLabel({
		name = "DialogueBody",
		text = "",
		size = UDim2.new(1, -128, 0, 88),
		position = UDim2.fromOffset(114, 52),
		textColor = Palette.Colors.SailCream,
		textSize = 14,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = modalCard,
		zIndex = 32,
	})
	bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
	bodyLbl.TextWrapped = true

	-- Click card body to skip typewriter or advance page
	modalCard.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if isTyping then
				finishTypewriterNow()
			end
		end
	end)

	questLineLbl = ChunkyUI.createLabel({
		name = "QuestLine",
		text = "",
		size = UDim2.new(1, -28, 0, 20),
		position = UDim2.fromOffset(14, 146),
		textColor = Color3.fromRGB(130, 248, 172),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = modalCard,
		zIndex = 32,
	})
	questLineLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- Footer Action Row
	prevPageBtn = ChunkyUI.createGlossyButton({
		name = "PrevPageBtn",
		text = "◀",
		size = UDim2.fromOffset(32, 32),
		position = UDim2.new(0, 14, 1, -12),
		anchorPoint = Vector2.new(0, 1),
		color = M.SlatePanel,
		textSize = 13,
		parent = modalCard,
		zIndex = 33,
		onClick = function()
			if activePageIdx > 1 then
				EffectsController.playSound("TabSwitch")
				showPage(activePageIdx - 1)
			end
		end,
	})
	prevPageBtn.Visible = false

	pagePillLbl = Instance.new("TextLabel")
	pagePillLbl.Name = "PageCounterPill"
	pagePillLbl.Size = UDim2.fromOffset(52, 26)
	pagePillLbl.Position = UDim2.new(0, 52, 1, -15)
	pagePillLbl.AnchorPoint = Vector2.new(0, 1)
	pagePillLbl.BackgroundColor3 = M.CardDark
	pagePillLbl.BorderSizePixel = 0
	pagePillLbl.FontFace = Palette.Fonts.Body
	pagePillLbl.TextSize = 11
	pagePillLbl.TextColor3 = M.MutedSlate
	pagePillLbl.Text = " 1 / 2 "
	pagePillLbl.ZIndex = 33
	pagePillLbl.Parent = modalCard
	ChunkyUI.applyPixelChrome(pagePillLbl, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.CardBorder,
		proxyText = true,
	})
	pagePillLbl.Visible = false

	actionBtn = ChunkyUI.createGlossyButton({
		name = "ClaimDialogueQuestBtn",
		text = "Claim Quest!",
		size = UDim2.fromOffset(136, 32),
		position = UDim2.new(1, -244, 1, -12),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Success,
		textSize = 12,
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
		text = "📦 Export (+10%)",
		size = UDim2.fromOffset(136, 32),
		position = UDim2.new(1, -130, 1, -12),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.HeaderGold,
		textSize = 12,
		parent = modalCard,
		zIndex = 33,
		onClick = function()
			Net.get("SellToMessinaCompany"):FireServer()
		end,
	})
	exportBtn.Visible = false

	nextBtn = ChunkyUI.createGlossyButton({
		name = "NextDialogueBtn",
		text = "NEXT ▶",
		size = UDim2.fromOffset(108, 32),
		position = UDim2.new(1, -14, 1, -12),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Success,
		textSize = 13,
		parent = modalCard,
		zIndex = 33,
		onClick = handleNextOrAdvance,
	})

	UserInputService.InputBegan:Connect(function(input, gp)
		if gp or not activeNpcId or not modalCard.Visible then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return then
			handleNextOrAdvance()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			closeDialogue()
		end
	end)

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
			-- Gentle pulse on active Story NPC quest markers ('!' / '★')
			local folder = workspace:FindFirstChild("StoryNpcs")
			if folder then
				local pulse = math.sin(now * 4.5) * 3
				for _, rig in ipairs(folder:GetChildren()) do
					local hrp = rig:FindFirstChild("HumanoidRootPart")
					local bb = if hrp then hrp:FindFirstChild("NpcOverhead") else nil
					local mk = if bb then bb:FindFirstChild("QuestMarker") else nil
					if mk and mk:IsA("TextLabel") and mk.Text ~= "" then
						mk.Position = UDim2.new(0.5, 0, 0, -2 + pulse)
					end
				end
			end

			if now - (lastAmbientByNpc._global or 0) < 10 then
				return
			end
			local st = State.get()
			local closestSpec: any = nil
			local closestDist = 22
			for _, spec in ipairs(NpcsConfig.List) do
				local canTalk = NpcDialogueController.isNpcActiveForPlayer(spec.id, st) or spec.isAmbientGuide == true
				local d = (lpHrp.Position - spec.position).Magnitude
				if canTalk and d <= closestDist and (now - (lastAmbientByNpc[spec.id] or 0)) >= 18 then
					closestDist = d
					closestSpec = spec
				end
			end
			if closestSpec then
				lastAmbientByNpc._global = now
				lastAmbientByNpc[closestSpec.id] = now
				local bb, bbLbl = ensureStorySpeechBubble(closestSpec.id)
				if bb and bbLbl then
					local bubbleText = if closestSpec.isAmbientGuide == true and #closestSpec.idleLines > 0
						then closestSpec.idleLines[math.random(1, #closestSpec.idleLines)]
						else closestSpec.greeting
					bbLbl.Text = bubbleText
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
				questLineLbl.Text = "📜 " .. qText
				questLineLbl.Visible = true
			end
			if claimKind == "Story" then
				actionBtn.Visible = true
				actionBtn.Text = "Claim Harbor!"
				actionBtn.BackgroundColor3 = Palette.Colors.Success
			elseif claimKind == "Company" then
				actionBtn.Visible = true
				actionBtn.Text = "Claim Contract!"
				actionBtn.BackgroundColor3 = Palette.Colors.HeaderSky
			else
				actionBtn.Visible = false
			end
		end
	end)
	task.delay(1.2, refreshNpcMarkers)
end

return NpcDialogueController
