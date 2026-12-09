--!strict

-- Client-side Living R6 Port Town Crowd for Messina Straits:
-- • 4 Stall Vendors (with merchant calls + Browse Stall tips)
-- • 6 Talking Townsfolk (3 animated conversational pairs)
-- • 4 Playing Kids (0.68x scale: 2 chasing around Piazza Fontana, 1 by Bakery, 1 at Harbor Quay)
-- • 1 Interactive Beggar ("Old Matteo") with $50 Coin Toss -> +35 XP & 3rd-tip Secret Maze clue!
-- • Tavern Rumor Board & Castello Ruffo Map Table lore prompts
-- • Distance-culled beyond 450 studs from Messina Piazza for zero Harbor FPS impact!

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)

local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local MessinaTownNpcController = {}

local MESSINA_CENTER = Vector3.new(3825, 7, -4310)
local CULL_RADIUS = 450

type TownNpcEntry = {
	id: string,
	role: "Vendor" | "Talker" | "Kid" | "Beggar",
	model: Model,
	baseCF: CFrame,
	phase: number,
	lines: { string },
	bubbleGui: BillboardGui,
	bubbleLbl: TextLabel,
	orbitRadius: number?,
	orbitCenter: Vector3?,
	lineStartedAt: number,
	currentLine: string,
	rootJoint: Motor6D?,
	neck: Motor6D?,
	rShoulder: Motor6D?,
	lShoulder: Motor6D?,
	rHip: Motor6D?,
	lHip: Motor6D?,
}

local npcsFolder: Folder? = nil
local npcEntries: { TownNpcEntry } = {}
local matteoEntry: TownNpcEntry? = nil
local matteoOverrideUntil = 0
local activeSpeaker: TownNpcEntry? = nil
local speakerExpiresAt = 0
local nextTurnAt = 0
local pairTurnState: { [string]: boolean } = {}

local function buildR6TownNpc(
	id: string,
	displayName: string,
	role: "Vendor" | "Talker" | "Kid" | "Beggar",
	pos: Vector3,
	yawDeg: number,
	shirtCol: Color3,
	pantsCol: Color3,
	skinCol: Color3,
	scaleMult: number,
	lines: { string }
): TownNpcEntry
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = skinCol
	desc.TorsoColor = shirtCol
	desc.LeftArmColor = shirtCol
	desc.RightArmColor = shirtCol
	desc.LeftLegColor = pantsCol
	desc.RightLegColor = pantsCol

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	end)
	desc:Destroy()

	local rig: Model
	if ok and model and model:IsA("Model") then
		rig = model
	else
		rig = Instance.new("Model")
		local hrpFallback = Instance.new("Part")
		hrpFallback.Name = "HumanoidRootPart"
		hrpFallback.Size = Vector3.new(2, 2, 1)
		hrpFallback.Transparency = 1
		hrpFallback.Anchored = true
		hrpFallback.Parent = rig
		rig.PrimaryPart = hrpFallback
	end

	rig.Name = "TownNpc_" .. id
	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = (d == hrp)
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = (d == hrp)
			d.Massless = (d ~= hrp)
			d.CastShadow = false
		end
	end

	if scaleMult ~= 1.0 then
		rig:ScaleTo(scaleMult)
	end

	local hum = rig:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.EvaluateStateMachine = false
	end

	local yOffset = if role == "Beggar" then 1.35 * scaleMult else 3.0 * scaleMult
	local baseCF = CFrame.new(pos + Vector3.new(0, yOffset, 0)) * CFrame.Angles(0, math.rad(yawDeg), 0)
	if hrp then
		rig.PrimaryPart = hrp
	end
	rig:PivotTo(baseCF)

	-- Speech Bubble + Name Overhead
	local head = rig:FindFirstChild("Head") :: BasePart?
	local bbParent = head or hrp
	local bb = Instance.new("BillboardGui")
	bb.Name = "TownNpcBubble"
	bb.Size = UDim2.fromOffset(182, 60)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.MaxDistance = 58
	bb.AlwaysOnTop = false
	bb.Enabled = false
	bb.Parent = bbParent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, -8)
	bg.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
	bg.BackgroundTransparency = 0.16
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 8)
	cr.Parent = bg
	local st = Instance.new("UIStroke")
	st.Thickness = 1.6
	st.Color = if role == "Vendor"
		then Color3.fromRGB(246, 198, 68)
		elseif role == "Beggar" then Color3.fromRGB(168, 218, 148)
		else Color3.fromRGB(118, 198, 238)
	st.Parent = bg

	local tail = Instance.new("TextLabel")
	tail.Name = "BubbleTail"
	tail.Size = UDim2.fromOffset(14, 10)
	tail.Position = UDim2.new(0.5, 0, 1, -9)
	tail.AnchorPoint = Vector2.new(0.5, 0)
	tail.BackgroundTransparency = 1
	tail.Text = "▼"
	tail.TextColor3 = st.Color
	tail.TextScaled = true
	tail.Font = Enum.Font.GothamBold
	tail.Parent = bb

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -8, 0, 15)
	nameLbl.Position = UDim2.new(0, 4, 0, 2)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.Text = displayName
	nameLbl.TextColor3 = st.Color
	nameLbl.TextScaled = true
	nameLbl.Parent = bg

	local bubbleLbl = Instance.new("TextLabel")
	bubbleLbl.Name = "BubbleText"
	bubbleLbl.Size = UDim2.new(1, -10, 0, 30)
	bubbleLbl.Position = UDim2.new(0, 5, 0, 18)
	bubbleLbl.BackgroundTransparency = 1
	bubbleLbl.Font = Enum.Font.Gotham
	bubbleLbl.Text = lines[1] or "..."
	bubbleLbl.TextColor3 = Color3.fromRGB(244, 246, 250)
	bubbleLbl.TextWrapped = true
	bubbleLbl.TextScaled = true
	bubbleLbl.Parent = bg

	local torso = rig:FindFirstChild("Torso")
	return {
		id = id,
		role = role,
		model = rig,
		baseCF = baseCF,
		phase = math.random() * math.pi * 2,
		lines = lines,
		bubbleGui = bb,
		bubbleLbl = bubbleLbl,
		lineStartedAt = os.clock(),
		currentLine = lines[1] or "...",
		rootJoint = if hrp then hrp:FindFirstChild("RootJoint") :: Motor6D? else nil,
		neck = if torso then torso:FindFirstChild("Neck") :: Motor6D? else nil,
		rShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		lShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		rHip = if torso then torso:FindFirstChild("Right Hip") :: Motor6D? else nil,
		lHip = if torso then torso:FindFirstChild("Left Hip") :: Motor6D? else nil,
	}
end

local function wireWorldLorePrompt(tagName: string, promptName: string, objText: string, actText: string, msgText: string)
	local function attach(inst: Instance)
		if inst:IsA("BasePart") and not inst:FindFirstChild(promptName) then
			local pr = Instance.new("ProximityPrompt")
			pr.Name = promptName
			pr.ObjectText = objText
			pr.ActionText = actText
			pr.MaxActivationDistance = 12
			pr.HoldDuration = 0
			pr.RequiresLineOfSight = false
			pr.Style = Enum.ProximityPromptStyle.Custom
			pr.Parent = inst
			pr.Triggered:Connect(function()
				ToastQueue.push({
					text = msgText,
					color = Palette.Colors.HeaderSky,
					duration = 4.5,
					channel = "Center",
				})
			end)
		end
	end
	for _, i in ipairs(CollectionService:GetTagged(tagName)) do
		attach(i)
	end
	CollectionService:GetInstanceAddedSignal(tagName):Connect(attach)
end

function MessinaTownNpcController.Init()
	local folder = Instance.new("Folder")
	folder.Name = "MessinaTownNpcs"
	folder.Parent = workspace
	npcsFolder = folder

	local specs = {
		-- 4 Stall Vendors
		{
			id = "VendorFish", name = "Fishmonger Marco", role = "Vendor" :: const,
			pos = Vector3.new(3790, 7.2, -4336), yaw = 35,
			shirt = Color3.fromRGB(48, 128, 184), pants = Color3.fromRGB(42, 48, 62), skin = Color3.fromRGB(232, 188, 152),
			scale = 1.0,
			lines = { "Fresh Swordfish straight from the Strait!", "Best catch prices at the Trading Co.!" },
			prompt = "Browse Fish Stall",
			tip = "🐟 Fishmonger Marco: Swordfish & Amberjack bite fiercely near the Boiling Current!",
		},
		{
			id = "VendorCitrus", name = "Citrus Seller Rosa", role = "Vendor" :: const,
			pos = Vector3.new(3860, 7.2, -4336), yaw = -35,
			shirt = Color3.fromRGB(234, 148, 48), pants = Color3.fromRGB(78, 56, 42), skin = Color3.fromRGB(238, 198, 168),
			scale = 1.0,
			lines = { "Sweet Sicilian blood oranges!", "Sun-ripened right on Capo Peloro!" },
			prompt = "Browse Citrus Stall",
			tip = "🍊 Rosa: Our hills stay green year-round thanks to the sea breeze!",
		},
		{
			id = "VendorBread", name = "Baker Giulia", role = "Vendor" :: const,
			pos = Vector3.new(3790, 7.2, -4288), yaw = 145,
			shirt = Color3.fromRGB(242, 234, 214), pants = Color3.fromRGB(128, 72, 46), skin = Color3.fromRGB(238, 196, 166),
			scale = 1.0,
			lines = { "Warm focaccia from Forno di Messina!", "Come inside the Bakery by the square!" },
			prompt = "Browse Bread Stall",
			tip = "🥖 Baker Giulia: Step inside Forno di Messina anytime — the hearth is always warm!",
		},
		{
			id = "VendorCeramics", name = "Potter Luca", role = "Vendor" :: const,
			pos = Vector3.new(3860, 7.2, -4288), yaw = -145,
			shirt = Color3.fromRGB(134, 86, 178), pants = Color3.fromRGB(52, 56, 72), skin = Color3.fromRGB(228, 182, 148),
			scale = 1.0,
			lines = { "Hand-painted Messina amphorae!", "Fit for any Captain's cabin!" },
			prompt = "Browse Ceramics Stall",
			tip = "🏺 Potter Luca: Castello Ruffo across the Strait holds ancient war maps in its Keep!",
		},
		-- 6 Talking Townsfolk (3 pairs)
		{
			id = "Talker1A", name = "Mateo", role = "Talker" :: const,
			pos = Vector3.new(3814, 7.2, -4348), yaw = 90,
			shirt = Color3.fromRGB(82, 142, 92), pants = Color3.fromRGB(54, 58, 72), skin = Color3.fromRGB(232, 192, 158),
			scale = 1.0,
			lines = { "Did you see that Pirate Schooner at the quay?", "Tallest sails I've seen all season!" },
		},
		{
			id = "Talker1B", name = "Chiara", role = "Talker" :: const,
			pos = Vector3.new(3820, 7.2, -4348), yaw = -90,
			shirt = Color3.fromRGB(198, 92, 112), pants = Color3.fromRGB(48, 52, 68), skin = Color3.fromRGB(242, 204, 176),
			scale = 1.0,
			lines = { "Aye! Even Torre Faro looks small next to her!", "Heard Charybdis's lull lasts ten seconds." },
		},
		{
			id = "Talker2A", name = "Captain Vito", role = "Talker" :: const,
			pos = Vector3.new(3748, 7.2, -4316), yaw = 75,
			shirt = Color3.fromRGB(44, 78, 128), pants = Color3.fromRGB(36, 42, 54), skin = Color3.fromRGB(224, 178, 142),
			scale = 1.0,
			lines = { "Wait for the lull before crossing the vortex!", "And check Il Delfino Tavern for rumors." },
		},
		{
			id = "Talker2B", name = "Tomas", role = "Talker" :: const,
			pos = Vector3.new(3754, 7.2, -4314), yaw = -105,
			shirt = Color3.fromRGB(178, 134, 62), pants = Color3.fromRGB(64, 52, 42), skin = Color3.fromRGB(236, 194, 162),
			scale = 1.0,
			lines = { "Some say a hidden tunnel lies in the west cliffs!", "Have you tossed a coin to Old Matteo?" },
		},
		{
			id = "Talker3A", name = "Enzo", role = "Talker" :: const,
			pos = Vector3.new(3892, 7.2, -4274), yaw = 120,
			shirt = Color3.fromRGB(72, 158, 152), pants = Color3.fromRGB(48, 52, 64), skin = Color3.fromRGB(234, 192, 156),
			scale = 1.0,
			lines = { "Director Lorenzo pays +10% on exports!", "Messina is booming!" },
		},
		{
			id = "Talker3B", name = "Sofia", role = "Talker" :: const,
			pos = Vector3.new(3898, 7.2, -4277), yaw = -60,
			shirt = Color3.fromRGB(218, 164, 68), pants = Color3.fromRGB(58, 50, 62), skin = Color3.fromRGB(240, 202, 174),
			scale = 1.0,
			lines = { "The festival bunting looks lovely at night!", "Let's visit Piazza Fontana later." },
		},
		-- 4 Kids NPCs (0.68x compact R6 scale)
		{
			id = "KidFountain1", name = "Leo", role = "Kid" :: const,
			pos = Vector3.new(3825, 7.2, -4295), yaw = 0,
			shirt = Color3.fromRGB(64, 178, 236), pants = Color3.fromRGB(48, 62, 92), skin = Color3.fromRGB(240, 200, 170),
			scale = 0.68,
			orbitCenter = Vector3.new(3825, 7.2, -4312), orbitRadius = 15,
			lines = { "Catch me if you can!", "Wheee!" },
		},
		{
			id = "KidFountain2", name = "Mia", role = "Kid" :: const,
			pos = Vector3.new(3825, 7.2, -4329), yaw = 180,
			shirt = Color3.fromRGB(242, 112, 156), pants = Color3.fromRGB(52, 58, 78), skin = Color3.fromRGB(242, 206, 178),
			scale = 0.68,
			orbitCenter = Vector3.new(3825, 7.2, -4312), orbitRadius = 15,
			lines = { "I'm gonna tag you!", "Haha!" },
		},
		{
			id = "KidBakery", name = "Nico", role = "Kid" :: const,
			pos = Vector3.new(3764, 7.2, -4260), yaw = -20,
			shirt = Color3.fromRGB(88, 192, 96), pants = Color3.fromRGB(62, 54, 44), skin = Color3.fromRGB(236, 194, 160),
			scale = 0.68,
			lines = { "Mmm, fresh bread smells so good!", "One day I'll captain a big ship!" },
		},
		{
			id = "KidQuay", name = "Gina", role = "Kid" :: const,
			pos = Vector3.new(3924, 6.0, -4126), yaw = 180,
			shirt = Color3.fromRGB(246, 198, 68), pants = Color3.fromRGB(46, 68, 102), skin = Color3.fromRGB(238, 198, 166),
			scale = 0.68,
			lines = { "Whoa, look at the Pirate Ship!", "It's huge!!" },
		},
		-- 1 Interactive Beggar NPC ("Old Matteo")
		{
			id = "BeggarMatteo", name = "Old Matteo", role = "Beggar" :: const,
			pos = Vector3.new(3744, 7.35, -4270), yaw = 0,
			shirt = Color3.fromRGB(118, 96, 76), pants = Color3.fromRGB(76, 64, 52), skin = Color3.fromRGB(218, 178, 146),
			scale = 1.0,
			lines = { "Spare a coin for an old sailor?", "May fair winds bless your voyage..." },
		},
	}

	for _, sp in ipairs(specs) do
		local entry = buildR6TownNpc(sp.id, sp.name, sp.role, sp.pos, sp.yaw, sp.shirt, sp.pants, sp.skin, sp.scale, sp.lines)
		entry.orbitCenter = (sp :: any).orbitCenter
		entry.orbitRadius = (sp :: any).orbitRadius
		entry.model.Parent = folder
		table.insert(npcEntries, entry)

		if (sp :: any).prompt and (sp :: any).tip then
			local hrp = entry.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local pr = Instance.new("ProximityPrompt")
				pr.Name = "VendorTipPrompt"
				pr.ObjectText = sp.name
				pr.ActionText = (sp :: any).prompt
				pr.MaxActivationDistance = 10
				pr.HoldDuration = 0
				pr.RequiresLineOfSight = false
				pr.Style = Enum.ProximityPromptStyle.Custom
				pr.Parent = hrp
				pr.Triggered:Connect(function()
					ToastQueue.push({
						text = (sp :: any).tip,
						color = Palette.Colors.HarborBrass,
						duration = 4.0,
						channel = "Center",
					})
				end)
			end
		end

		if sp.role == "Beggar" then
			matteoEntry = entry
			local hrp = entry.model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local pr = Instance.new("ProximityPrompt")
				pr.Name = "BeggarTipPrompt"
				pr.ObjectText = "Old Matteo"
				pr.ActionText = "🪙 Toss $50 Coin"
				pr.MaxActivationDistance = 11
				pr.HoldDuration = 0
				pr.RequiresLineOfSight = false
				pr.Style = Enum.ProximityPromptStyle.Custom
				pr.Parent = hrp
				pr.Triggered:Connect(function()
					Net.get("TipMessinaBeggar"):FireServer()
				end)
			end
		end
	end

	-- Server feedback when tipping Old Matteo
	Net.get("SellFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or payload.source ~= "MessinaBeggarTip" then
			return
		end
		local tipCount = tonumber(payload.tipCount) or 1
		local xp = tonumber(payload.xp) or 35
		local msg = if tipCount == 3
			then "Grazie, kind captain! Whisper: check the SW mountain rocks for a hidden maze crevice!"
			else "Bless your kind heart, sailor! May the Strait spare your hull!"
		if matteoEntry then
			matteoOverrideUntil = os.clock() + 5.5
			activeSpeaker = matteoEntry
			speakerExpiresAt = matteoOverrideUntil
			matteoEntry.currentLine = msg
			matteoEntry.lineStartedAt = os.clock()
			matteoEntry.bubbleLbl.Text = msg
			matteoEntry.bubbleLbl.MaxVisibleGraphemes = 0
			matteoEntry.bubbleGui.Enabled = true
		end
		ToastQueue.push({
			text = string.format("🪙 Old Matteo: \"%s\" (+%d XP)", msg, xp),
			color = Palette.Colors.Success,
			duration = 4.5,
			channel = "Center",
		})
	end)

	-- Wire Tavern Rumor Board & Castello Ruffo Keep Map Table
	wireWorldLorePrompt(
		"MessinaRumorBoard",
		"RumorBoardPrompt",
		"Tavern Rumor Board",
		"📜 Read Sailors' Rumors",
		"📜 Rumor: \"Every 10s Charybdis's vortex calms into a Lull — AND Old Matteo knows a mountain secret!\""
	)
	wireWorldLorePrompt(
		"MessinaCastleMapTable",
		"CastleMapPrompt",
		"Ancient Strait Map",
		"🗺 Inspect War Map",
		"🗺 War Map: \"Aeolian Treasure Island rotates 3 chests across 12 spots — brave Stromboli's cliffs to claim them!\""
	)

	-- One-Way Ancient Return Waystone inside the 21x21 Secret Mountain Maze
	ProximityPromptService.PromptTriggered:Connect(function(prompt, triggerPlayer)
		if triggerPlayer == Players.LocalPlayer and prompt.Name == "WaystoneReturnPrompt" then
			local char = Players.LocalPlayer.Character
			if char then
				char:PivotTo(CFrame.new(3120, 9.5, -4374))
				ToastQueue.push({
					text = "✨ The Ancient Waystone returns you to the mountain entrance!",
					color = Palette.Colors.HeaderSky,
					duration = 3.5,
					channel = "Center",
				})
			end
		end
	end)

	-- Wire Mysterious Sealed Chest & Summit Spyglass Panorama Prompts
	wireWorldLorePrompt(
		"MessinaSealedChest",
		"SealedChestPrompt",
		"Mysterious Sealed Chest",
		"🔒 Inspect Ancient Seal",
		"🔒 Bound by ancient Capo Peloro runes — this legendary treasure unlocks in a future update!"
	)
	local SUMMIT_LORE: { [string]: string } = {
		Sicily = "🔭 Capo Peloro Summit: From this peak you can see Messina Port City, Torre Faro, and the Charybdis whirlpools!",
		Calabria = "🔭 Calabria Summit: Castello Ruffo stands guard below, watching every vessel crossing the Strait!",
		Stromboli = "🔭 Stromboli Caldera: Smoke rises from the volcanic rim above Aeolian Treasure Island's 12 hidden vaults!",
	}
	local function attachSpyglassPrompt(inst: Instance)
		if inst:IsA("BasePart") and not inst:FindFirstChild("SummitSpyglassPrompt") then
			local sid = tostring(inst:GetAttribute("SummitId") or "Sicily")
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "SummitSpyglassPrompt"
			pr.ObjectText = "Brass Summit Spyglass"
			pr.ActionText = "🔭 Inspect Strait Panorama"
			pr.MaxActivationDistance = 12
			pr.HoldDuration = 0
			pr.RequiresLineOfSight = false
			pr.Style = Enum.ProximityPromptStyle.Custom
			pr.Parent = inst
			pr.Triggered:Connect(function()
				ToastQueue.push({
					text = SUMMIT_LORE[sid] or SUMMIT_LORE.Sicily,
					color = Palette.Colors.HarborBrass,
					duration = 5.0,
					channel = "Center",
				})
			end)
		end
	end
	for _, sInst in ipairs(CollectionService:GetTagged("MessinaSummitViewpoint")) do
		attachSpyglassPrompt(sInst)
	end
	CollectionService:GetInstanceAddedSignal("MessinaSummitViewpoint"):Connect(attachSpyglassPrompt)

	-- Lightweight Distance-Culled R6 Animation + Proximity-Gated Turn-Taking Speech Bubbles
	RunService.Heartbeat:Connect(function()
		local player = Players.LocalPlayer
		local char = player and player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp or (hrp.Position - MESSINA_CENTER).Magnitude > CULL_RADIUS then
			for _, e in ipairs(npcEntries) do
				e.bubbleGui.Enabled = false
			end
			activeSpeaker = nil
			return
		end

		local now = os.clock()
		local playerPos = hrp.Position

		-- Check if current active speaker moved out of range or finished their turn
		if activeSpeaker then
			local spPos = activeSpeaker.model:GetPivot().Position
			if (playerPos - spPos).Magnitude > 26 or (now >= speakerExpiresAt and not (activeSpeaker == matteoEntry and now < matteoOverrideUntil)) then
				activeSpeaker.bubbleGui.Enabled = false
				activeSpeaker = nil
				nextTurnAt = now + 0.55
			end
		end

		-- Pick ONE closest nearby NPC to take the next turn speaking (never simultaneous!)
		if not activeSpeaker and now >= nextTurnAt then
			local closest: TownNpcEntry? = nil
			local closestDist = 24
			for _, e in ipairs(npcEntries) do
				local d = (playerPos - e.model:GetPivot().Position).Magnitude
				local maxR = if e.role == "Talker" then 25 else 20
				if d <= maxR and d < closestDist then
					closestDist = d
					closest = e
				end
			end
			if closest then
				-- If closest is a Talking Pair (e.g. Talker1A / Talker1B), alternate A -> B!
				local pairKey = closest.id:match("^(Talker%d+)[AB]$")
				if pairKey then
					local wantB = pairTurnState[pairKey] == true
					pairTurnState[pairKey] = not wantB
					local targetId = pairKey .. (if wantB then "B" else "A")
					for _, e in ipairs(npcEntries) do
						if e.id == targetId then
							closest = e
							break
						end
					end
				end
				activeSpeaker = closest
				speakerExpiresAt = now + 3.4
				if #closest.lines > 0 then
					local idx = (math.floor(now / 3.4) % #closest.lines) + 1
					closest.currentLine = closest.lines[idx]
				end
				closest.lineStartedAt = now
				closest.bubbleLbl.Text = "• • •"
				closest.bubbleLbl.MaxVisibleGraphemes = -1
				closest.bubbleGui.Enabled = true
			end
		end

		for _, e in ipairs(npcEntries) do
			local t = now + e.phase
			local isSpeakingNow = (e == activeSpeaker)
			e.bubbleGui.Enabled = isSpeakingNow

			if isSpeakingNow then
				local elapsedLine = now - e.lineStartedAt
				if elapsedLine < 0.22 then
					e.bubbleLbl.Text = "• • •"
					e.bubbleLbl.MaxVisibleGraphemes = -1
				else
					if e.bubbleLbl.Text ~= e.currentLine then
						e.bubbleLbl.Text = e.currentLine
					end
					local vis = math.floor((elapsedLine - 0.22) * 42)
					local totalChars = utf8.len(e.currentLine) or #e.currentLine
					e.bubbleLbl.MaxVisibleGraphemes = if vis >= totalChars then -1 else math.max(1, vis)
				end
			end

			-- Natural head glance toward player when a Vendor/Beggar/Stationary Kid speaks!
			local glanceYaw = 0
			if isSpeakingNow and e.role ~= "Talker" and not e.orbitCenter then
				local npcPos = e.model:GetPivot().Position
				local toPlayer = Vector3.new(playerPos.X - npcPos.X, 0, playerPos.Z - npcPos.Z)
				if toPlayer.Magnitude > 0.5 then
					local lookCF = CFrame.lookAt(Vector3.zero, toPlayer.Unit)
					local localLook = e.baseCF:ToObjectSpace(CFrame.new(e.baseCF.Position) * lookCF.Rotation)
					local _, ry, _ = localLook:ToEulerAnglesYXZ()
					glanceYaw = math.clamp(ry, -math.rad(42), math.rad(42))
				end
			end

			if e.role == "Kid" and e.orbitCenter and e.orbitRadius then
				local dir = if e.id == "KidFountain1" then 1 else -1
				local ang = t * 0.9 * dir + (if e.id == "KidFountain2" then 0.9 else 0)
				local ox = e.orbitCenter.X + math.cos(ang) * e.orbitRadius
				local oz = e.orbitCenter.Z + math.sin(ang) * e.orbitRadius
				local yaw = math.atan2(-math.sin(ang) * dir, math.cos(ang) * dir)
				e.model:PivotTo(CFrame.new(ox, e.baseCF.Y + math.abs(math.sin(t * 7)) * 0.35, oz) * CFrame.Angles(0, yaw, 0))
				local swing = math.sin(t * 7) * 0.75
				if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(swing, 0, 0) end
				if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(-swing, 0, 0) end
				if e.rHip then e.rHip.Transform = CFrame.Angles(-swing, 0, 0) end
				if e.lHip then e.lHip.Transform = CFrame.Angles(swing, 0, 0) end
			elseif e.role == "Beggar" then
				if e.neck then e.neck.Transform = CFrame.Angles(0, glanceYaw, 0) end
				if e.rootJoint then e.rootJoint.Transform = CFrame.Angles(math.rad(14), 0, math.sin(t * 1.4) * 0.04) end
				if e.rHip then e.rHip.Transform = CFrame.Angles(math.rad(-75), math.rad(-14), 0) end
				if e.lHip then e.lHip.Transform = CFrame.Angles(math.rad(-75), math.rad(14), 0) end
				if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(math.rad(38) + math.sin(t * 2.2) * 0.14, 0, math.rad(10)) end
				if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(math.rad(24), 0, math.rad(-10)) end
			elseif e.role == "Vendor" then
				if e.neck then e.neck.Transform = CFrame.Angles(0, if isSpeakingNow then glanceYaw else math.sin(t * 1.2) * 0.22, 0) end
				if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(math.rad(25) + math.sin(t * 3.0) * 0.25, 0, math.rad(18)) end
			else
				-- Talkers & stationary Kids
				local nod = math.sin(t * 2.4) * 0.12
				if e.neck then e.neck.Transform = CFrame.Angles(nod, if isSpeakingNow and not e.orbitCenter and e.role ~= "Talker" then glanceYaw else math.sin(t * 1.1) * 0.14, 0) end
				if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(math.rad(18) + math.max(0, math.sin(t * 2.8)) * 0.35, 0, math.rad(8)) end
				if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(math.rad(12), 0, math.rad(-8)) end
			end
		end
	end)
end

return MessinaTownNpcController
