--!strict

-- Client controller for Coral Bay Expansion:
-- 1. Ambient circling shark fins in Shark Water + SharkWarning / SharkBump / SharkChomp effects & tutorial popups
-- 2. Mobile-friendly Boat Controls HUD (SAIL TO CORAL BAY / SAIL HOME / RESET BOAT) + BoatDropped horn/splash
-- 3. Coral Bay Rotating Glowing Hot Spot visual ring & light beam
-- 4. Achievement Unlocked celebration banner ("FISH FOOD!", "ISLAND EXPLORER!")
-- 5. Wires Coral Bay ProximityPrompts (IslandSellPrompt, TreasureChestPrompt, ReturnBoatPrompt)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local EffectsController = require(script.Parent.EffectsController)

local localPlayer = Players.LocalPlayer

local BoatAndSharkController = {}

local fxFolder: Folder
local uiGui: ScreenGui

local sharkWarningBanner: Frame
local sharkPopup: Frame
local sharkPopupTitle: TextLabel
local sharkPopupBody: TextLabel

local boatHud: Frame
local boatTitle: TextLabel
local sailBtn: TextButton
local resetBoatBtn: TextButton
local currentBoatLocation = "Home"

local badgeBanner: Frame
local badgeTitle: TextLabel
local badgeSub: TextLabel

local hotSpotModel: Model? = nil
local ambientFins: { { part: BasePart, center: Vector3, radius: number, speed: number, angle: number } } = {}

local function buildSharkFin(name: string, scale: number, parent: Instance): Part
	local fin = Instance.new("Part")
	fin.Name = name
	fin.Size = Vector3.new(0.65 * scale, 2.6 * scale, 2.4 * scale)
	fin.Color = Color3.fromRGB(78, 92, 112)
	fin.Material = Enum.Material.SmoothPlastic
	fin.Anchored = true
	fin.CanCollide = false
	fin.CanQuery = false
	fin.CanTouch = false
	fin.Parent = parent

	-- Wedge-ish dorsal stripe accent
	local stripe = Instance.new("Part")
	stripe.Name = "FinTip"
	stripe.Size = Vector3.new(0.7 * scale, 0.9 * scale, 1.3 * scale)
	stripe.Color = Color3.fromRGB(112, 128, 150)
	stripe.Material = Enum.Material.SmoothPlastic
	stripe.Anchored = true
	stripe.CanCollide = false
	stripe.CanQuery = false
	stripe.Parent = fin

	return fin
end

local function syncFinAccent(fin: BasePart)
	local tip = fin:FindFirstChild("FinTip")
	if tip and tip:IsA("BasePart") then
		tip.CFrame = fin.CFrame * CFrame.new(0, fin.Size.Y * 0.45, 0.2) * CFrame.Angles(math.rad(-25), 0, 0)
	end
end

local function spawnAmbientSharks()
	-- 4 chunky shark fins circling visibly in the Shark Water channel south of the plots
	local orbits = {
		{ center = Vector3.new(-225, 0.6, 102), radius = 22, speed = 0.75, angle = 0 },
		{ center = Vector3.new(-155, 0.6, 98),  radius = 26, speed = -0.65, angle = 1.5 },
		{ center = Vector3.new(-85,  0.6, 104), radius = 22, speed = 0.8, angle = 3.1 },
		{ center = Vector3.new(-15,  0.6, 96),  radius = 20, speed = -0.7, angle = 4.6 },
	}
	for i, orb in ipairs(orbits) do
		local fin = buildSharkFin("AmbientSharkFin_" .. i, 1.0, fxFolder)
		table.insert(ambientFins, {
			part = fin,
			center = orb.center,
			radius = orb.radius,
			speed = orb.speed,
			angle = orb.angle,
		})
	end

	RunService.RenderStepped:Connect(function(dt)
		for _, f in ipairs(ambientFins) do
			if f.part.Parent then
				f.angle += f.speed * dt
				local x = f.center.X + math.cos(f.angle) * f.radius
				local z = f.center.Z + math.sin(f.angle) * f.radius
				local nx = f.center.X + math.cos(f.angle + (if f.speed > 0 then 0.1 else -0.1)) * f.radius
				local nz = f.center.Z + math.sin(f.angle + (if f.speed > 0 then 0.1 else -0.1)) * f.radius
				local pos = Vector3.new(x, f.center.Y + math.sin(f.angle * 3) * 0.15, z)
				f.part.CFrame = CFrame.lookAt(pos, Vector3.new(nx, pos.Y, nz)) * CFrame.Angles(math.rad(-18), 0, 0)
				syncFinAccent(f.part)
			end
		end
	end)
end

local function animateSharkCharge(targetPos: Vector3, duration: number)
	local fin = buildSharkFin("ChargingSharkFin", 1.35, fxFolder)
	local startPos = Vector3.new(targetPos.X + 20, 0.7, targetPos.Z + 18)
	local endPos = Vector3.new(targetPos.X, 0.9, targetPos.Z)
	local startTime = os.clock()

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - startTime) / duration, 0, 1)
		if t >= 1 or not fin.Parent then
			conn:Disconnect()
			EffectsController.spawnSplash(endPos, 2.2)
			if fin.Parent then
				fin:Destroy()
			end
			return
		end
		local pos = startPos:Lerp(endPos, t)
		fin.CFrame = CFrame.lookAt(pos, endPos) * CFrame.Angles(math.rad(-16), 0, 0)
		syncFinAccent(fin)
	end)
end

local function showSharkPopup(title: string, body: string)
	sharkPopupTitle.Text = title
	sharkPopupBody.Text = body
	sharkPopup.Visible = true
end

local function updateHotSpotVisual(spotIndex: number)
	if hotSpotModel then
		hotSpotModel:Destroy()
		hotSpotModel = nil
	end
	local island = workspace:FindFirstChild("CoralBayIsland")
	if not island then
		return
	end
	local spotPart = island:FindFirstChild("CoralSpot_" .. tostring(spotIndex), true)
	if not spotPart or not spotPart:IsA("BasePart") then
		return
	end

	local m = Instance.new("Model")
	m.Name = "CoralHotSpotVisual"

	local ring = Instance.new("Part")
	ring.Name = "HotSpotRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.25, 16, 16)
	ring.Color = Palette.Colors.Highlight
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.45
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CFrame = CFrame.new(spotPart.Position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = m

	local beam = Instance.new("Part")
	beam.Name = "HotSpotBeam"
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(44, 2.4, 2.4)
	beam.Color = Color3.fromRGB(255, 224, 72)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.72
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CFrame = CFrame.new(spotPart.Position + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Parent = m

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(9.5, 3.2)
	bb.StudsOffset = Vector3.new(0, 10, 0)
	bb.MaxDistance = 160
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = ring

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Palette.Colors.Highlight
	bg.BorderSizePixel = 0
	bg.Parent = bb
	ChunkyUI.addCorner(bg, UDim.new(0, 12))
	ChunkyUI.addStroke(bg, 3, Palette.Colors.OutlineDark)

	local lbl = ChunkyUI.createLabel({
		name = "Label",
		text = "★ HOT SPOT! +50% LUCK ★",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = bg,
		stroke = true,
	})
	lbl.TextScaled = true

	m.Parent = fxFolder
	hotSpotModel = m
end

local function showAchievement(title: string, subtitle: string)
	badgeTitle.Text = "🏆 " .. title
	badgeSub.Text = subtitle
	badgeBanner.Visible = true
	badgeBanner.Position = UDim2.new(0.5, 0, 0, -90)
	TweenService:Create(badgeBanner, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 140),
	}):Play()

	EffectsController.playSound("RareJingle")

	task.delay(4.2, function()
		TweenService:Create(badgeBanner, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 0, -90),
		}):Play()
	end)
end

local function wireCoralPrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_CoralWired") then
		return
	end
	prompt:SetAttribute("_CoralWired", true)

	if prompt.Name == "IslandSellPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("IslandQuickSell"):FireServer()
		end)
	elseif prompt.Name == "TreasureChestPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("ClaimTreasure"):FireServer()
		end)
	elseif prompt.Name == "ReturnBoatPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("TeleportHome"):FireServer()
		end)
	end
end

function BoatAndSharkController.Init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientBoatAndSharkFx"
	fxFolder.Parent = workspace

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	uiGui = Instance.new("ScreenGui")
	uiGui.Name = "HarborBoatSharkGui"
	uiGui.ResetOnSpawn = false
	uiGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	uiGui.DisplayOrder = 18
	uiGui.Parent = playerGui

	-- 1. Shark Warning Banner (works visually even with sound muted)
	sharkWarningBanner = ChunkyUI.createPanel({
		name = "SharkWarningBanner",
		size = UDim2.fromOffset(340, 52),
		position = UDim2.new(0.5, 0, 0.22, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DangerAlert,
		parent = uiGui,
		zIndex = 20,
	})
	sharkWarningBanner.Visible = false

	ChunkyUI.createLabel({
		name = "WarnText",
		text = "⚠ SHARK NEARBY! ⚠",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 26,
		font = Palette.Fonts.Banner,
		parent = sharkWarningBanner,
		zIndex = 21,
		stroke = true,
	})

	-- 2. Shark Tutorial / Respawn Popup
	sharkPopup = ChunkyUI.createPanel({
		name = "SharkPopup",
		size = UDim2.fromOffset(360, 200),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = uiGui,
		zIndex = 24,
	})
	sharkPopup.Visible = false

	sharkPopupTitle = ChunkyUI.createLabel({
		name = "Title",
		text = "SHARK WARNING!",
		size = UDim2.new(1, -20, 0, 36),
		position = UDim2.new(0, 10, 0, 14),
		textColor = Palette.Colors.DangerAlert,
		textSize = 23,
		font = Palette.Fonts.Banner,
		parent = sharkPopup,
		zIndex = 25,
		stroke = true,
	})

	sharkPopupBody = ChunkyUI.createLabel({
		name = "Body",
		text = "Buy a Boat at the Harbor Shop to cross to Coral Bay safely!",
		size = UDim2.new(1, -28, 0, 74),
		position = UDim2.new(0, 14, 0, 56),
		textColor = Palette.Colors.OutlineDark,
		textSize = 16,
		parent = sharkPopup,
		zIndex = 25,
	})

	ChunkyUI.createGlossyButton({
		name = "OkBtn",
		text = "GOT IT!",
		size = UDim2.fromOffset(160, 44),
		position = UDim2.new(0.5, 0, 1, -16),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.Water,
		textSize = 19,
		parent = sharkPopup,
		zIndex = 25,
		onClick = function()
			sharkPopup.Visible = false
		end,
	})

	-- 3. Mobile-Friendly Boat Controls HUD (visible while seated in a boat)
	boatHud = ChunkyUI.createPanel({
		name = "BoatControlsHud",
		size = UDim2.fromOffset(380, 96),
		position = UDim2.new(0.5, 0, 1, -158),
		anchorPoint = Vector2.new(0.5, 1),
		bgColor = Palette.Colors.PanelBg,
		parent = uiGui,
		zIndex = 16,
	})
	boatHud.Visible = false

	boatTitle = ChunkyUI.createLabel({
		name = "BoatTitle",
		text = "BRICK ROWBOAT",
		size = UDim2.new(1, -20, 0, 26),
		position = UDim2.new(0, 10, 0, 6),
		textColor = Palette.Colors.OutlineDark,
		textSize = 18,
		parent = boatHud,
		zIndex = 17,
	})

	sailBtn = ChunkyUI.createGlossyButton({
		name = "SailBtn",
		text = "SAIL TO CORAL BAY!",
		size = UDim2.fromOffset(230, 50),
		position = UDim2.new(0, 12, 1, -10),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.Success,
		textSize = 18,
		parent = boatHud,
		zIndex = 17,
		onClick = function()
			if currentBoatLocation == "Home" then
				Net.get("SailBoat"):FireServer("CoralBay")
			elseif currentBoatLocation == "CoralBay" then
				Net.get("SailBoat"):FireServer("Home")
			end
		end,
	})

	resetBoatBtn = ChunkyUI.createGlossyButton({
		name = "ResetBoatBtn",
		text = "RESET",
		size = UDim2.fromOffset(114, 50),
		position = UDim2.new(1, -12, 1, -10),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.DockWood,
		textSize = 16,
		parent = boatHud,
		zIndex = 17,
		onClick = function()
			Net.get("ResetBoat"):FireServer()
		end,
	})

	-- 4. Achievement Unlocked Banner
	badgeBanner = ChunkyUI.createPanel({
		name = "AchievementBanner",
		size = UDim2.fromOffset(370, 72),
		position = UDim2.new(0.5, 0, 0, -90),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.Highlight,
		parent = uiGui,
		zIndex = 26,
	})
	badgeBanner.Visible = false

	badgeTitle = ChunkyUI.createLabel({
		name = "Title",
		text = "🏆 FISH FOOD!",
		size = UDim2.new(1, -20, 0, 30),
		position = UDim2.new(0, 10, 0, 8),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 21,
		font = Palette.Fonts.Banner,
		parent = badgeBanner,
		zIndex = 27,
		stroke = true,
	})

	badgeSub = ChunkyUI.createLabel({
		name = "Sub",
		text = "",
		size = UDim2.new(1, -20, 0, 26),
		position = UDim2.new(0, 10, 0, 40),
		textColor = Palette.Colors.OutlineDark,
		textSize = 14,
		parent = badgeBanner,
		zIndex = 27,
	})

	-- Network Listeners
	Net.get("SharkWarning").OnClientEvent:Connect(function(payload)
		sharkWarningBanner.Visible = true
		EffectsController.playSound("Bite")
		if type(payload) == "table" and payload.pos then
			animateSharkCharge(payload.pos, if payload.isFirstBump then 0.95 else 1.45)
		end
		task.delay(1.8, function()
			sharkWarningBanner.Visible = false
		end)
	end)

	Net.get("SharkBump").OnClientEvent:Connect(function(payload)
		sharkWarningBanner.Visible = false
		EffectsController.playSound("Splash")
		if type(payload) == "table" and payload.pos then
			EffectsController.spawnSplash(payload.pos, 2.5)
		end
		showSharkPopup(
			"WHOA! SHARKS IN DEEP WATER!",
			"That shark bumped you back to safety! Walk to the Harbor Shop and buy a Brick Rowboat ($600) to cross to Coral Bay!"
		)
	end)

	Net.get("SharkChomp").OnClientEvent:Connect(function(payload)
		sharkWarningBanner.Visible = false
		EffectsController.playSound("Chomp")
		EffectsController.triggerShake(1.0, 0.45)
		if type(payload) == "table" and payload.pos then
			EffectsController.spawnSplash(payload.pos, 3.0)
		end
		task.delay(0.55, function()
			showSharkPopup(
				"CHOMP! EATEN BY A SHARK!",
				"No coins or fish were lost! Buy a Boat at the Harbor Shop to sail across Shark Water safely."
			)
		end)
	end)

	Net.get("BoatDropped").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Horn")
		if type(payload) == "table" and payload.berthPos then
			EffectsController.spawnSplash(payload.berthPos, 2.4)
		end
	end)

	Net.get("BoatStateSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or not payload.seated then
			boatHud.Visible = false
			return
		end
		currentBoatLocation = tostring(payload.location or "Home")
		boatTitle.Text = string.upper(tostring(payload.boatName or "YOUR BOAT"))
		boatHud.Visible = true

		if not payload.isDriver then
			sailBtn.Text = "RIDING AS PASSENGER"
			sailBtn.BackgroundColor3 = Palette.Colors.Water
			resetBoatBtn.Visible = false
		else
			resetBoatBtn.Visible = true
			if currentBoatLocation == "Home" then
				sailBtn.Text = "SAIL TO CORAL BAY!"
				sailBtn.BackgroundColor3 = Palette.Colors.Success
			elseif currentBoatLocation == "CoralBay" then
				sailBtn.Text = "SAIL HOME!"
				sailBtn.BackgroundColor3 = Palette.Colors.Water
			else
				sailBtn.Text = "SAILING..."
				sailBtn.BackgroundColor3 = Palette.Colors.Highlight
			end
		end
	end)

	Net.get("AchievementUnlocked").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			showAchievement(tostring(payload.title or "ACHIEVEMENT!"), tostring(payload.subtitle or ""))
		end
	end)

	Net.get("HotSpotChanged").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.spotIndex then
			updateHotSpotVisual(tonumber(payload.spotIndex) or 1)
		end
	end)

	-- Sync initial Hot Spot & ambient sharks
	spawnAmbientSharks()
	local initSpot = tonumber(workspace:GetAttribute("CoralHotSpotIndex")) or 1
	task.delay(1.0, function()
		updateHotSpotVisual(initSpot)
	end)
	workspace:GetAttributeChangedSignal("CoralHotSpotIndex"):Connect(function()
		updateHotSpotVisual(tonumber(workspace:GetAttribute("CoralHotSpotIndex")) or 1)
	end)

	-- Wire Coral Bay prompts
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			wireCoralPrompt(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			wireCoralPrompt(d)
		end
	end)
end

return BoatAndSharkController
