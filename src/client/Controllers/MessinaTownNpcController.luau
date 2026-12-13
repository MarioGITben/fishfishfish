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
local CompassLandmarks = require(Shared.Config.CompassLandmarks)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local MessinaTownNpcController = {}

local MESSINA_CENTER = Vector3.new(3780, 9, -4380)
local CULL_RADIUS = 680

type TownNpcRole = "Vendor" | "Talker" | "Kid" | "Beggar" | "Walker" | "Dockworker"

type TownNpcEntry = {
	id: string,
	role: TownNpcRole,
	model: Model,
	baseCF: CFrame,
	phase: number,
	lines: { string },
	bubbleGui: BillboardGui,
	bubbleLbl: TextLabel,
	orbitRadius: number?,
	orbitCenter: Vector3?,
	route: { Vector3 }?,
	routeSpeed: number?,
	routeIdx: number?,
	pauseUntil: number?,
	posNow: Vector3?,
	walkYaw: number?,
	stridePhase: number?,
	strideBlend: number?,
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
	role: TownNpcRole,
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
	local bubbleAccent = if role == "Vendor"
		then Color3.fromRGB(246, 198, 68)
		elseif role == "Beggar" then Color3.fromRGB(168, 218, 148)
		else Color3.fromRGB(118, 198, 238)
	local st = ChunkyUI.applyPixelChrome(bg, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(22, 26, 36),
		bgTransparency = 0.14,
		borderColor = bubbleAccent,
	})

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
		-- 10 Autonomous Street Strollers, Sailors & Shoppers (multi-waypoint city loops!)
		{
			id = "WalkerCorso1", name = "Signor Marco", role = "Walker" :: const,
			pos = Vector3.new(3785, 7.2, -4360), yaw = 180,
			shirt = Color3.fromRGB(224, 178, 96), pants = Color3.fromRGB(58, 66, 84), skin = Color3.fromRGB(232, 192, 158),
			scale = 1.0, routeSpeed = 6.2,
			route = {
				Vector3.new(3785, 7.2, -4360),
				Vector3.new(3785, 7.2, -4438),
				Vector3.new(3785, 11.2, -4458),
				Vector3.new(3785, 11.2, -4590),
				Vector3.new(3764, 11.2, -4625),
				Vector3.new(3785, 11.2, -4655),
				Vector3.new(3785, 11.2, -4458),
				Vector3.new(3785, 7.2, -4438),
			},
			lines = { "Borgo Alto has the finest view of the Strait!", "Fresh bread at the Panificio today!" },
		},
		{
			id = "WalkerCorso2", name = "Elena Rossi", role = "Walker" :: const,
			pos = Vector3.new(3785, 11.2, -4615), yaw = 0,
			shirt = Color3.fromRGB(198, 96, 112), pants = Color3.fromRGB(238, 228, 208), skin = Color3.fromRGB(238, 198, 166),
			scale = 0.96, routeSpeed = 5.8,
			route = {
				Vector3.new(3785, 11.2, -4615),
				Vector3.new(3785, 11.2, -4725),
				Vector3.new(3768, 11.2, -4670),
				Vector3.new(3804, 11.2, -4560),
				Vector3.new(3785, 11.2, -4560),
			},
			lines = { "Have you heard the Campanile bells?", "Gelato weather every afternoon in Messina!" },
		},
		{
			id = "WalkerProm1", name = "Capitano Bruno", role = "Walker" :: const,
			pos = Vector3.new(3620, 6.2, -4042), yaw = -90,
			shirt = Color3.fromRGB(48, 86, 138), pants = Color3.fromRGB(42, 46, 56), skin = Color3.fromRGB(218, 178, 146),
			scale = 1.02, routeSpeed = 6.5,
			route = {
				Vector3.new(3620, 6.2, -4042),
				Vector3.new(3745, 6.2, -4042),
				Vector3.new(3890, 6.2, -4042),
				Vector3.new(3955, 6.2, -4080),
				Vector3.new(3955, 6.2, -4240),
				Vector3.new(3955, 6.2, -4042),
				Vector3.new(3745, 6.2, -4042),
			},
			lines = { "Watch the swells past the Sea Gate!", "Our gozzo skiffs are moored safe by the seawall." },
		},
		{
			id = "WalkerLake1", name = "Sofia Conti", role = "Walker" :: const,
			pos = Vector3.new(3675, 7.2, -4310), yaw = 180,
			shirt = Color3.fromRGB(112, 186, 148), pants = Color3.fromRGB(86, 74, 64), skin = Color3.fromRGB(240, 200, 168),
			scale = 0.96, routeSpeed = 5.5,
			route = {
				Vector3.new(3675, 7.2, -4310),
				Vector3.new(3565, 5.6, -4310),
				Vector3.new(3552, 5.6, -4265),
				Vector3.new(3565, 5.6, -4310),
				Vector3.new(3622, 5.6, -4440),
				Vector3.new(3622, 5.6, -4310),
			},
			lines = { "The lily pads by Peloro Lake are blooming!", "I love strolling through the hillside park to Piazza del Faro." },
		},
		{
			id = "WalkerPlaza1", name = "Mercante Luca", role = "Walker" :: const,
			pos = Vector3.new(3800, 7.2, -4274), yaw = -90,
			shirt = Color3.fromRGB(218, 118, 64), pants = Color3.fromRGB(64, 58, 52), skin = Color3.fromRGB(228, 188, 152),
			scale = 1.0, routeSpeed = 5.6,
			route = {
				Vector3.new(3800, 7.2, -4274),
				Vector3.new(3850, 7.2, -4274),
				Vector3.new(3850, 7.2, -4344),
				Vector3.new(3800, 7.2, -4344),
			},
			lines = { "Checking all the stalls in Piazza del Faro!", "Best swordfish prices this side of Sicily!" },
		},
		{
			id = "WalkerPlaza2", name = "Donna Chiara", role = "Walker" :: const,
			pos = Vector3.new(3855, 7.2, -4352), yaw = 90,
			shirt = Color3.fromRGB(148, 112, 198), pants = Color3.fromRGB(242, 236, 224), skin = Color3.fromRGB(238, 198, 166),
			scale = 0.95, routeSpeed = 5.4,
			route = {
				Vector3.new(3855, 7.2, -4352),
				Vector3.new(3745, 7.2, -4352),
				Vector3.new(3745, 7.2, -4245),
				Vector3.new(3855, 7.2, -4245),
			},
			lines = { "Fresh lemons from the piazza pots!", "Evening lanterns look magical at Night Tide." },
		},
		{
			id = "WalkerBorgoW", name = "Matteo Bellini", role = "Walker" :: const,
			pos = Vector3.new(3764, 11.2, -4490), yaw = 180,
			shirt = Color3.fromRGB(88, 154, 178), pants = Color3.fromRGB(54, 58, 68), skin = Color3.fromRGB(228, 188, 152),
			scale = 1.0, routeSpeed = 5.9,
			route = {
				Vector3.new(3764, 11.2, -4490),
				Vector3.new(3764, 11.2, -4625),
				Vector3.new(3732, 11.2, -4625),
				Vector3.new(3764, 11.2, -4625),
				Vector3.new(3764, 11.2, -4560),
			},
			lines = { "The stone archways keep Borgo Alto cool!", "Vineyards grow right past the west hillside park." },
		},
		{
			id = "WalkerSailor1", name = "Sailor Pietro", role = "Walker" :: const,
			pos = Vector3.new(3765, 6.2, -4042), yaw = 0,
			shirt = Color3.fromRGB(244, 240, 228), pants = Color3.fromRGB(44, 68, 112), skin = Color3.fromRGB(218, 178, 146),
			scale = 1.0, routeSpeed = 6.6,
			route = {
				Vector3.new(3765, 6.2, -4042),
				Vector3.new(3765, 6.6, -4140),
				Vector3.new(3765, 7.2, -4205),
				Vector3.new(3880, 7.2, -4260),
				Vector3.new(3950, 6.2, -4190),
				Vector3.new(3950, 6.2, -4042),
			},
			lines = { "Just docked at Messina Town Quay!", "Careful — Charybdis surges every ten seconds!" },
		},
		{
			id = "WalkerShopper1", name = "Nonna Rosa", role = "Walker" :: const,
			pos = Vector3.new(3770, 11.2, -4482), yaw = 180,
			shirt = Color3.fromRGB(178, 118, 96), pants = Color3.fromRGB(68, 56, 52), skin = Color3.fromRGB(228, 188, 152),
			scale = 0.94, routeSpeed = 4.6,
			route = {
				Vector3.new(3770, 11.2, -4482),
				Vector3.new(3770, 11.2, -4584),
				Vector3.new(3802, 11.2, -4584),
				Vector3.new(3802, 11.2, -4482),
			},
			lines = { "Picking up warm loaves from the Panificio!", "Good day, young captain!" },
		},
		{
			id = "WalkerShopper2", name = "Lorenzo Jr.", role = "Walker" :: const,
			pos = Vector3.new(3900, 6.2, -4220), yaw = 180,
			shirt = Color3.fromRGB(96, 172, 112), pants = Color3.fromRGB(52, 62, 78), skin = Color3.fromRGB(238, 198, 166),
			scale = 0.98, routeSpeed = 6.1,
			route = {
				Vector3.new(3900, 6.2, -4220),
				Vector3.new(3955, 6.2, -4220),
				Vector3.new(3955, 6.2, -4380),
				Vector3.new(3955, 6.2, -4120),
				Vector3.new(3895, 6.2, -4120),
			},
			lines = { "The Lighthouse Bastion overlooks the whole strait!", "See Castello Ruffo across the water?" },
		},
		-- 3 Crate-Carrying Dockworkers on MessinaTownDock & SicilyFishingPier!
		{
			id = "Dockworker1", name = "Dockhand Gianni", role = "Dockworker" :: const,
			pos = Vector3.new(3745, 6.0, -3925), yaw = 180,
			shirt = Color3.fromRGB(168, 118, 68), pants = Color3.fromRGB(54, 62, 74), skin = Color3.fromRGB(218, 178, 146),
			scale = 1.0, routeSpeed = 5.4,
			route = {
				Vector3.new(3745, 6.0, -3918),
				Vector3.new(3745, 6.0, -4022),
				Vector3.new(3720, 6.2, -4042),
				Vector3.new(3745, 6.0, -4022),
			},
			lines = { "Hauling fresh Messina catch to the pavilion!", "Keep the berth clear for incoming trawlers!" },
		},
		{
			id = "Dockworker2", name = "Dockhand Salvo", role = "Dockworker" :: const,
			pos = Vector3.new(3751, 6.0, -4010), yaw = 0,
			shirt = Color3.fromRGB(78, 126, 168), pants = Color3.fromRGB(48, 54, 66), skin = Color3.fromRGB(228, 188, 152),
			scale = 1.0, routeSpeed = 5.2,
			route = {
				Vector3.new(3751, 6.0, -4015),
				Vector3.new(3751, 6.0, -3922),
				Vector3.new(3739, 6.0, -3922),
				Vector3.new(3739, 6.0, -4015),
			},
			lines = { "Ice crates ready for the boats!", "Waves are picking up out in the channel." },
		},
		{
			id = "Dockworker3", name = "Dockhand Nino", role = "Dockworker" :: const,
			pos = Vector3.new(3930, 6.0, -3995), yaw = 0,
			shirt = Color3.fromRGB(198, 146, 74), pants = Color3.fromRGB(52, 58, 68), skin = Color3.fromRGB(218, 178, 146),
			scale = 1.0, routeSpeed = 5.3,
			route = {
				Vector3.new(3930, 6.0, -4018),
				Vector3.new(3930, 6.0, -3912),
			},
			lines = { "Deep blue water right off Sicily Pier!", "Cast your line off the pier head for Messina fish!" },
		},
		-- +4 Borgo Alto Piazza del Belvedere Vendors & West Courtyard Strollers (32 total!)
		{
			id = "VendorBelv1", name = "Grocer Matteo", role = "Vendor" :: const,
			pos = Vector3.new(3856, 11.2, -4485), yaw = 180,
			shirt = Color3.fromRGB(224, 152, 62), pants = Color3.fromRGB(68, 56, 48), skin = Color3.fromRGB(232, 190, 156),
			scale = 1.0,
			lines = { "Fresh Piazza del Belvedere lemons & figs!", "Enjoy the sea breeze by the Wishing Well!" },
			prompt = "Browse Belvedere Produce",
			tip = "🍋 Grocer Matteo: Climb up to the East Seawall balconies for a spyglass view of Stromboli!",
		},
		{
			id = "VendorBelv2", name = "Artisan Clara", role = "Vendor" :: const,
			pos = Vector3.new(3902, 11.2, -4485), yaw = 180,
			shirt = Color3.fromRGB(78, 158, 184), pants = Color3.fromRGB(238, 228, 208), skin = Color3.fromRGB(238, 198, 166),
			scale = 0.96,
			lines = { "Hand-glazed Sicilian majolica ceramics!", "Every tile mural in Borgo Alto tells a story." },
			prompt = "Browse Majolica Ceramics",
			tip = "🏺 Artisan Clara: Our East Belvedere garden fountain stays cool even at midday!",
		},
		{
			id = "WalkerWest1", name = "Signora Lucia", role = "Walker" :: const,
			pos = Vector3.new(3722, 11.2, -4515), yaw = 180,
			shirt = Color3.fromRGB(186, 112, 146), pants = Color3.fromRGB(242, 236, 224), skin = Color3.fromRGB(238, 198, 166),
			scale = 0.96, routeSpeed = 5.2,
			route = {
				Vector3.new(3722, 11.2, -4515),
				Vector3.new(3722, 11.2, -4600),
				Vector3.new(3722, 11.2, -4668),
				Vector3.new(3745, 11.2, -4668),
				Vector3.new(3722, 11.2, -4600),
			},
			lines = { "The lavender in the West Pocket Park smells divine!", "Walk through the stone arches into Piazza dell'Ulivo." },
		},
		{
			id = "WalkerEast1", name = "Capitano Enzo", role = "Walker" :: const,
			pos = Vector3.new(3878, 11.2, -4525), yaw = 0,
			shirt = Color3.fromRGB(56, 98, 148), pants = Color3.fromRGB(44, 48, 58), skin = Color3.fromRGB(218, 178, 146),
			scale = 1.02, routeSpeed = 5.8,
			route = {
				Vector3.new(3878, 11.2, -4525),
				Vector3.new(3878, 11.2, -4476),
				Vector3.new(3948, 11.2, -4510),
				Vector3.new(3922, 11.2, -4600),
				Vector3.new(3948, 11.2, -4675),
				Vector3.new(3878, 11.2, -4600),
			},
			lines = { "Spot Castello Ruffo from the East Balconies!", "Piazza del Belvedere is always lively!" },
		},
		-- +3 Western Foothills Rural R6 NPCs (Olive Miller, Shepherd, Watchtower Lookout -> 35 total!)
		{
			id = "WestOliveMiller", name = "Miller Matteo", role = "Vendor" :: const,
			pos = Vector3.new(2480, 6.8, -4113), yaw = 0,
			shirt = Color3.fromRGB(218, 178, 92), pants = Color3.fromRGB(78, 62, 48), skin = Color3.fromRGB(224, 182, 148),
			scale = 1.0,
			lines = { "Cold-pressed Monte Peloro olive oil!", "Follow the cobblestone path west to Torre di Guardia." },
			prompt = "Chat with Miller Matteo",
			tip = "🫒 Miller Matteo: The ancient Roman aqueduct arches carry cool spring water from the mountain!",
		},
		{
			id = "WestShepherd", name = "Pastore Lorenzo", role = "Walker" :: const,
			pos = Vector3.new(2576, 5.6, -4102), yaw = 90,
			shirt = Color3.fromRGB(134, 108, 76), pants = Color3.fromRGB(64, 54, 44), skin = Color3.fromRGB(218, 176, 142),
			scale = 1.0, routeSpeed = 3.8,
			route = {
				Vector3.new(2576, 5.6, -4102),
				Vector3.new(2602, 5.6, -4102),
				Vector3.new(2596, 5.6, -4124),
			},
			lines = { "Easy now, little flock — fresh spring water by the trough!", "Heard there's a hidden smuggler's cove past the northern olive groves." },
		},
		{
			id = "WestLookout", name = "Vedetta Marco", role = "Lookout" :: const,
			pos = Vector3.new(2245, 34.9, -4075), yaw = 180,
			shirt = Color3.fromRGB(68, 96, 134), pants = Color3.fromRGB(48, 52, 62), skin = Color3.fromRGB(228, 188, 154),
			scale = 1.0,
			lines = { "All clear along the western cliffs!", "Boats can tie up right below at the SW Pocket Cove jetty." },
			prompt = "Ask Lookout Marco",
			tip = "🔭 Vedetta Marco: Watch for circling Alpine Hawks up around the 363m summit of Monte Peloro!",
		},
	}

	for _, sp in ipairs(specs) do
		local entry = buildR6TownNpc(sp.id, sp.name, sp.role, sp.pos, sp.yaw, sp.shirt, sp.pants, sp.skin, sp.scale, sp.lines)
		entry.orbitCenter = (sp :: any).orbitCenter
		entry.orbitRadius = (sp :: any).orbitRadius
		entry.route = (sp :: any).route
		entry.routeSpeed = (sp :: any).routeSpeed
		entry.routeIdx = 1
		entry.pauseUntil = 0
		entry.posNow = sp.pos
		entry.walkYaw = math.rad(sp.yaw)
		if sp.role == "Dockworker" then
			local torso = entry.model:FindFirstChild("Torso") :: BasePart?
			if torso then
				local crate = Instance.new("Part")
				crate.Name = "CarriedFishCrate"
				crate.Size = Vector3.new(1.8, 1.3, 1.5)
				crate.Color = Color3.fromRGB(156, 112, 68)
				crate.Material = Enum.Material.SmoothPlastic
				crate.CanCollide = false
				crate.CanQuery = false
				crate.CanTouch = false
				crate.Massless = true
				crate.CFrame = torso.CFrame * CFrame.new(0, 0.1, -1.35)
				crate.Parent = entry.model
				local w = Instance.new("WeldConstraint")
				w.Part0 = torso
				w.Part1 = crate
				w.Parent = crate
			end
		end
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
	wireWorldLorePrompt(
		"MessinaCastleLorePlaque1",
		"CastleLorePrompt1",
		"Chronicle of the Two Labyrinths",
		"📜 Read Sicilian Chronicle",
		"📜 \"Beneath Capo Peloro's mossy cleft and Stromboli's southern basalt gate lie ancient twisting labyrinths guarding sealed vaults.\""
	)
	wireWorldLorePrompt(
		"MessinaCastleLorePlaque2",
		"CastleLorePrompt2",
		"Admiral's Tide Ledger",
		"📜 Read Tide Ledger",
		"📜 \"Charybdis breathes every ten seconds — ride the calm Lull when crossing the outer ring, and brace your helm when storms raise the Strait!\""
	)
	wireWorldLorePrompt(
		"MontePeloroHermitPlaque",
		"HermitLorePrompt",
		"Hermit's Mountain Shrine",
		"🔔 Read Shrine Inscription",
		"🔔 \"Halfway to the clouds, the mountain remembers those who listen to the waterfall and climb with patience.\""
	)

	-- One-Way Ancient Return Waystones inside the Capo Peloro & Stromboli Secret Labyrinths
	ProximityPromptService.PromptTriggered:Connect(function(prompt, triggerPlayer)
		if triggerPlayer ~= Players.LocalPlayer then
			return
		end
		local char = Players.LocalPlayer.Character
		if not char then
			return
		end
		if prompt.Name == "WaystoneReturnPrompt" then
			Net.get("MazeWaystoneReturn"):FireServer("Mountain")
			ToastQueue.push({
				text = "✨ The Ancient Waystone returns you to the mountain entrance!",
				color = Palette.Colors.HeaderSky,
				duration = 3.5,
				channel = "Center",
			})
		elseif prompt.Name == "VolcanoWaystoneReturnPrompt" then
			Net.get("MazeWaystoneReturn"):FireServer("Volcano")
			ToastQueue.push({
				text = "🔥 The Volcano Waystone returns you to Stromboli's framed basalt portal!",
				color = Palette.Colors.HarborBrass,
				duration = 3.5,
				channel = "Center",
			})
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
		CastleKeep = "🔭 Castello Ruffo Lookout: From the Admiral's Keep you command the full sweep of the Straits of Messina, the Sea Gate, and Stromboli's fiery cone!",
		EastBelvedere = "🔭 East Belvedere Overlook: Across the sparkling strait stand Calabria Cliffs, Castello Ruffo, and the distant smoke of Stromboli Volcano!",
	}
	local spyglassPrompts: { { prompt: ProximityPrompt, landmarkId: string, label: string } } = {}
	local function refreshSpyglassPrompts()
		local st = State.get()
		local discovered = if st and type(st.discoveredLandmarks) == "table" then st.discoveredLandmarks else {}
		for _, entry in ipairs(spyglassPrompts) do
			if entry.prompt.Parent then
				entry.prompt.ActionText = if discovered[entry.landmarkId] == true
					then "🔭 Inspect Strait Panorama"
					else ("🧭 Chart " .. entry.label .. " on Compass")
			end
		end
	end
	State.onChanged(refreshSpyglassPrompts)

	local function attachSpyglassPrompt(inst: Instance)
		if inst:IsA("BasePart") and not inst:FindFirstChild("SummitSpyglassPrompt") then
			local sid = tostring(inst:GetAttribute("SummitId") or "Sicily")
			local lm = CompassLandmarks.BySummitId[sid]
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "SummitSpyglassPrompt"
			pr.ObjectText = "Brass Summit Spyglass"
			pr.ActionText = "🔭 Inspect Strait Panorama"
			pr.MaxActivationDistance = 12
			pr.HoldDuration = 0
			pr.RequiresLineOfSight = false
			pr.Style = Enum.ProximityPromptStyle.Custom
			pr.Parent = inst
			if lm and not lm.unlockedByDefault then
				table.insert(spyglassPrompts, { prompt = pr, landmarkId = lm.id, label = lm.label })
				refreshSpyglassPrompts()
			end
			pr.Triggered:Connect(function()
				if lm and not lm.unlockedByDefault then
					local st = State.get()
					local discovered = if st and type(st.discoveredLandmarks) == "table" then st.discoveredLandmarks else {}
					if not discovered[lm.id] then
						Net.get("UnlockCompassLandmark"):FireServer(lm.id)
					end
				end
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

	-- Lightweight Distance-Culled R6 Animation + Autonomous Waypoint Walking + Proximity-Gated Speech Bubbles
	local lastNpcStep = os.clock()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = math.clamp(now - lastNpcStep, 0.004, 0.05)
		lastNpcStep = now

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

			if (e.role == "Walker" or e.role == "Dockworker") and e.route and #e.route >= 2 then
				local route = e.route
				local idx = e.routeIdx or 1
				local curPos = e.posNow or e.baseCF.Position
				local target = route[idx]
				local isPaused = (e.pauseUntil or 0) > now or isSpeakingNow
				local spd = e.routeSpeed or 5.6

				if not isPaused then
					local delta = target - curPos
					local dist = delta.Magnitude
					if dist <= spd * dt + 0.35 then
						curPos = target
						e.posNow = curPos
						e.routeIdx = (idx % #route) + 1
						-- Pause naturally at corners/stalls/piers before moving on!
						if e.role == "Walker" and (idx % 2 == 1) then
							e.pauseUntil = now + 1.8 + (e.phase % 2.2)
						end
					else
						local dir = delta / dist
						local stepDist = spd * dt
						curPos = curPos + dir * stepDist
						e.posNow = curPos
						e.stridePhase = (e.stridePhase or e.phase) + stepDist * 1.15
						local targetYaw = math.atan2(-dir.X, -dir.Z)
						local curYaw = e.walkYaw or targetYaw
						local diff = ((targetYaw - curYaw + math.pi) % (math.pi * 2)) - math.pi
						e.walkYaw = curYaw + diff * math.min(1, dt * 7.0)
					end
				end

				local targetBlend = if isPaused then 0 else 1
				local sBlend = (e.strideBlend or 0) + (targetBlend - (e.strideBlend or 0)) * math.min(1, dt * 10.0)
				e.strideBlend = sBlend
				local sPhase = e.stridePhase or e.phase
				local walkBob = math.abs(math.sin(sPhase)) * 0.12 * sBlend
				local yawNow = e.walkYaw or 0
				e.model:PivotTo(CFrame.new(curPos.X, curPos.Y + 3.0 + walkBob, curPos.Z) * CFrame.Angles(0, yawNow, 0))

				-- R6 Motor6D C0 is rotated ±90° around Y, so local Z rotation swings legs/arms forward & backward!
				local swing = math.sin(sPhase) * 0.62 * sBlend
				if e.rootJoint then
					e.rootJoint.Transform = CFrame.Angles(0, math.sin(sPhase) * 0.04 * sBlend, 0)
				end
				if e.rHip then e.rHip.Transform = CFrame.Angles(0, 0, swing) end
				if e.lHip then e.lHip.Transform = CFrame.Angles(0, 0, swing) end
				if isPaused then
					if e.neck then e.neck.Transform = CFrame.Angles(0, math.sin(t * 1.4) * 0.28, 0) end
					if e.role == "Dockworker" then
						if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(0, 0, math.rad(68)) end
						if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(0, 0, math.rad(-68)) end
					else
						if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(0, 0, -swing * 0.65) end
						if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(0, 0, -swing * 0.65) end
					end
				else
					if e.neck then e.neck.Transform = CFrame.Angles(0, math.sin(t * 0.9) * 0.08, 0) end
					if e.role == "Dockworker" then
						-- Arms holding CarriedFishCrate steady while legs stride naturally!
						if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(0, 0, math.rad(72)) end
						if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(0, 0, math.rad(-72)) end
					else
						if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(0, 0, -swing * 0.68) end
						if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(0, 0, -swing * 0.68) end
					end
				end
			elseif e.role == "Kid" and e.orbitCenter and e.orbitRadius then
				local dir = if e.id == "KidFountain1" then 1 else -1
				local ang = t * 0.9 * dir + (if e.id == "KidFountain2" then 0.9 else 0)
				local ox = e.orbitCenter.X + math.cos(ang) * e.orbitRadius
				local oz = e.orbitCenter.Z + math.sin(ang) * e.orbitRadius
				local yaw = math.atan2(-math.sin(ang) * dir, math.cos(ang) * dir)
				e.model:PivotTo(CFrame.new(ox, e.baseCF.Y + math.abs(math.sin(t * 7)) * 0.35, oz) * CFrame.Angles(0, yaw, 0))
				local swing = math.sin(t * 7) * 0.72
				if e.rShoulder then e.rShoulder.Transform = CFrame.Angles(0, 0, -swing * 0.75) end
				if e.lShoulder then e.lShoulder.Transform = CFrame.Angles(0, 0, -swing * 0.75) end
				if e.rHip then e.rHip.Transform = CFrame.Angles(0, 0, swing) end
				if e.lHip then e.lHip.Transform = CFrame.Angles(0, 0, swing) end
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
