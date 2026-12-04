--!strict

-- Client Controller for Coral Bay, Sharks & Boats (updated for design.md):
-- • Fixes stale $600 Rowboat text -> reads live BoatsConfig.ById.Rowboat prices!
-- • One-time Shark tutorial popup persisted via seenHints (re-openable in Settings!) with "WHERE'S THE SHOP?" guide path (NO teleport!)
-- • Big thumb-friendly Auto-Sail controls + Return Home button while on Coral Bay
-- • Routes Achievements & Shark Warnings cleanly to ToastQueue / Overlays layer (DisplayOrder = 35, DeviceSafeInsets)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local BoatsConfig = require(Shared.Config.Boats)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local UIState = require(script.Parent.Parent.UI.UIState)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)
local EffectsController = require(script.Parent.EffectsController)
local QuestController = require(script.Parent.QuestController)

local localPlayer = Players.LocalPlayer

local BoatAndSharkController = {}

local fxFolder: Folder
local overlayGui: ScreenGui

local sharkPopup: Frame
local sharkPopupTitle: TextLabel
local sharkPopupBody: TextLabel

local boatHud: Frame
local boatTitle: TextLabel
local sailBtn: TextButton
local anchorBtn: TextButton
local resetBoatBtn: TextButton
local compassPill: Frame
local compassLabel: TextLabel
local currentBoatLocation = "Home"
local isSeatedInBoat = false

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
	-- Spread circling shark fins across the vast dark-blue Deep Ocean surrounding the harbor & toward distant Coral Bay!
	local orbits = {
		{ center = Vector3.new(-320, 0.75, 190), radius = 28, speed = 0.65, angle = 0 },
		{ center = Vector3.new(-150, 0.75, 290), radius = 34, speed = -0.58, angle = 1.5 },
		{ center = Vector3.new(-40,  0.75, 420), radius = 32, speed = 0.68, angle = 3.1 },
		{ center = Vector3.new(-260, 0.75, 480), radius = 30, speed = -0.62, angle = 4.6 },
		{ center = Vector3.new(-160, 0.75, -240), radius = 36, speed = 0.55, angle = 2.0 },
		{ center = Vector3.new(310,  0.75, 160), radius = 34, speed = -0.60, angle = 0.8 },
		{ center = Vector3.new(-520, 0.75, 80),  radius = 34, speed = 0.60, angle = 3.9 },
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
	local startPos = Vector3.new(targetPos.X + 20, 0.8, targetPos.Z + 18)
	local endPos = Vector3.new(targetPos.X, 1.0, targetPos.Z)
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

local function showOneTimeSharkPopup(hintId: string, title: string, body: string)
	local seen = State.get().seenHints or {}
	if seen[hintId] then
		ToastQueue.push({
			text = title,
			color = Palette.Colors.DangerAlert,
			duration = 2.5,
			priority = "High",
		})
		return
	end
	Net.get("MarkHintSeen"):FireServer(hintId)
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
	bb.Size = UDim2.fromScale(9.0, 3.0)
	bb.StudsOffset = Vector3.new(0, 10, 0)
	bb.MaxDistance = 60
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
		text = "★ HOT SPOT +50% ★",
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

local function wireCoralPrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_CoralWired") then
		return
	end
	prompt:SetAttribute("_CoralWired", true)

	if prompt.Name == "IslandSellPrompt" then
		prompt.Triggered:Connect(function()
			RareSaleGuard.confirmOrExecute("IslandSell", nil, function()
				Net.get("IslandQuickSell"):FireServer()
			end)
		end)
	elseif prompt.Name == "TreasureChestPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("ClaimTreasure"):FireServer()
		end)
	elseif prompt.Name == "ReturnBoatPrompt" then
		-- Return home from Coral Bay is strictly via interacting with your parked Boat!
		prompt.Enabled = false
	end
end

function BoatAndSharkController.Init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientBoatAndSharkFx"
	fxFolder.Parent = workspace

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "HarborBoatSharkGui"
	overlayGui.ResetOnSpawn = false
	overlayGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	overlayGui.DisplayOrder = 33
	overlayGui.Parent = playerGui

	-- 1. One-time Shark Tutorial Popup (with "WHERE'S THE SHOP?" glowing path button — no teleport!)
	sharkPopup = ChunkyUI.createPanel({
		name = "SharkPopup",
		size = UDim2.fromOffset(370, 224),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = overlayGui,
		zIndex = 36,
	})
	sharkPopup.Visible = false

	sharkPopupTitle = ChunkyUI.createLabel({
		name = "Title",
		text = "SHARKS IN DEEP WATER!",
		size = UDim2.new(1, -20, 0, 34),
		position = UDim2.new(0, 10, 0, 14),
		textColor = Palette.Colors.DangerAlert,
		textSize = 22,
		font = Palette.Fonts.Banner,
		parent = sharkPopup,
		zIndex = 37,
		stroke = true,
	})

	sharkPopupBody = ChunkyUI.createLabel({
		name = "Body",
		text = "",
		size = UDim2.new(1, -28, 0, 86),
		position = UDim2.new(0, 14, 0, 52),
		textColor = Color3.fromRGB(232, 238, 248),
		textSize = 15,
		parent = sharkPopup,
		zIndex = 37,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "ShopPathBtn",
		text = "🧭 SHOP PATH",
		size = UDim2.fromOffset(172, 48),
		position = UDim2.new(0, 14, 1, -14),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = sharkPopup,
		zIndex = 37,
		onClick = function()
			sharkPopup.Visible = false
			QuestController.showShopGuide()
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "OkBtn",
		text = "GOT IT",
		size = UDim2.fromOffset(152, 48),
		position = UDim2.new(1, -14, 1, -14),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Water,
		textSize = 17,
		parent = sharkPopup,
		zIndex = 37,
		onClick = function()
			sharkPopup.Visible = false
		end,
	})

	-- 2. Compact Interactive Boat Controls HUD (sits cleanly ABOVE the bottom-center Flex Hotbar!)
	boatHud = ChunkyUI.createPanel({
		name = "BoatControlsHud",
		size = UDim2.fromOffset(424, 90),
		position = UDim2.new(0.5, 0, 1, -78),
		anchorPoint = Vector2.new(0.5, 1),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = overlayGui,
		zIndex = 30,
	})
	boatHud.Visible = false

	-- 2B. Slim Marine Compass Pill (shown ONLY while boating across the vast Deep Ocean!)
	compassPill = ChunkyUI.createPanel({
		name = "MarineCompassPill",
		size = UDim2.fromOffset(390, 32),
		position = UDim2.new(0.5, 0, 0, 12),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = overlayGui,
		zIndex = 30,
	})
	compassPill.Visible = false
	ChunkyUI.addStroke(compassPill, 2.2, Palette.Colors.HeaderSky)

	compassLabel = ChunkyUI.createLabel({
		name = "CompassText",
		text = "🌊 Deep Ocean • Coral Bay: South • Harbor: North",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.new(0, 8, 0, 0),
		textColor = Color3.fromRGB(224, 244, 255),
		textSize = 13,
		parent = compassPill,
		zIndex = 31,
		stroke = true,
	})

	boatTitle = ChunkyUI.createLabel({
		name = "BoatTitle",
		text = "BRICK ROWBOAT  •  WASD to Explore or Auto-Sail!",
		size = UDim2.new(1, -20, 0, 22),
		position = UDim2.new(0, 10, 0, 6),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 14,
		parent = boatHud,
		zIndex = 31,
		stroke = true,
	})

	sailBtn = ChunkyUI.createGlossyButton({
		name = "SailBtn",
		text = "SAIL CORAL BAY",
		size = UDim2.fromOffset(158, 46),
		position = UDim2.new(0, 10, 1, -10),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.Success,
		textSize = 14,
		parent = boatHud,
		zIndex = 31,
		onClick = function()
			if currentBoatLocation == "CoralBay" then
				Net.get("SailBoat"):FireServer("Home")
			else
				Net.get("SailBoat"):FireServer("CoralBay")
			end
		end,
	})

	anchorBtn = ChunkyUI.createGlossyButton({
		name = "AnchorFishBtn",
		text = "⚓ ANCHOR & FISH",
		size = UDim2.fromOffset(146, 46),
		position = UDim2.new(0, 176, 1, -10),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.HeaderSky,
		textSize = 13,
		parent = boatHud,
		zIndex = 31,
		onClick = function()
			Net.get("BoatAnchorToggle"):FireServer()
		end,
	})

	resetBoatBtn = ChunkyUI.createGlossyButton({
		name = "ResetBoatBtn",
		text = "DOCK",
		size = UDim2.fromOffset(82, 46),
		position = UDim2.new(1, -10, 1, -10),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.DockWood,
		textSize = 13,
		parent = boatHud,
		zIndex = 31,
		onClick = function()
			Net.get("ResetBoat"):FireServer()
		end,
	})

	-- Network Listeners
	Net.get("SharkWarning").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Bite")
		ToastQueue.push({
			text = "⚠ SHARK NEARBY! Step back to safe water!",
			color = Palette.Colors.DangerAlert,
			duration = 2.0,
			priority = "High",
		})
		if type(payload) == "table" and payload.pos then
			animateSharkCharge(payload.pos, if payload.isFirstBump then 0.95 else 1.45)
		end
	end)

	Net.get("SharkBump").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Splash")
		if type(payload) == "table" and payload.pos then
			EffectsController.spawnSplash(payload.pos, 2.5)
		end
		local rb = BoatsConfig.ById.Rowboat
		showOneTimeSharkPopup(
			"SharkBump",
			"SHARKS IN DARK WATER!",
			string.format(
				"That shark bumped you back to safety! Walk to the Harbor Shop to buy a %s (%s + %d Pearls) to cross to Coral Bay.",
				rb.displayName,
				Format.money(rb.price),
				rb.pearlCost
			)
		)
	end)

	Net.get("SharkChomp").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Chomp")
		EffectsController.triggerShake(1.0, 0.45)
		if type(payload) == "table" and payload.pos then
			EffectsController.spawnSplash(payload.pos, 3.0)
		end
		task.delay(0.55, function()
			showOneTimeSharkPopup(
				"SharkChomp",
				"CHOMP! EATEN BY A SHARK!",
				"Zero coins or fish lost! Buy a Boat at the Harbor Shop to sail safely across the dark Shark Water."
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
			isSeatedInBoat = false
			boatHud.Visible = false
			compassPill.Visible = false
			return
		end
		isSeatedInBoat = true
		currentBoatLocation = tostring(payload.location or "Home")
		local isAnchored = payload.anchored == true
		boatTitle.Text = string.upper(tostring(payload.boatName or "YOUR BOAT")) .. (if isAnchored then "  •  ⚓ ANCHORED (CAST TO FISH!)" else "  •  WASD to Explore or Auto-Sail!")
		boatHud.Visible = true
		compassPill.Visible = true

		if not payload.isDriver then
			sailBtn.Text = "PASSENGER"
			sailBtn.BackgroundColor3 = Palette.Colors.Water
			anchorBtn.Visible = false
			resetBoatBtn.Visible = false
		else
			anchorBtn.Visible = true
			anchorBtn.Text = if isAnchored then "⛵ RAISE ANCHOR" else "⚓ ANCHOR & FISH"
			anchorBtn.BackgroundColor3 = if isAnchored then Palette.Colors.Highlight else Palette.Colors.HeaderSky
			resetBoatBtn.Visible = true
			if currentBoatLocation == "CoralBay" then
				sailBtn.Text = "SAIL HOME!"
				sailBtn.BackgroundColor3 = Palette.Colors.Water
			elseif currentBoatLocation == "Sailing" then
				sailBtn.Text = "SAILING..."
				sailBtn.BackgroundColor3 = Palette.Colors.Highlight
			else
				sailBtn.Text = "SAIL CORAL BAY!"
				sailBtn.BackgroundColor3 = Palette.Colors.Success
			end
		end
	end)

	Net.get("AchievementUnlocked").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			EffectsController.playSound("RareJingle")
			ToastQueue.push({
				text = string.format("🏆 %s — %s", tostring(payload.title or "BADGE!"), tostring(payload.subtitle or "")),
				color = Palette.Colors.Highlight,
				duration = 3.2,
				priority = "High",
			})
		end
	end)

	Net.get("HotSpotChanged").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.spotIndex then
			updateHotSpotVisual(tonumber(payload.spotIndex) or 1)
		end
	end)

	spawnAmbientSharks()

	-- Live Marine Compass updater while boating
	task.spawn(function()
		local function cardinalDir(dx: number, dz: number): string
			if math.abs(dx) < 25 and math.abs(dz) < 25 then
				return "Here"
			end
			local ns = if dz > 20 then "S" elseif dz < -20 then "N" else ""
			local ew = if dx > 20 then "E" elseif dx < -20 then "W" else ""
			return ns .. ew
		end
		while true do
			task.wait(0.25)
			if isSeatedInBoat and compassPill.Visible then
				local char = localPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp then
					local p = hrp.Position
					local inShallow = (p.X >= -385 and p.X <= 175 and p.Z >= -95 and p.Z <= 95)
					local island = workspace:FindFirstChild("CoralBayIsland")
					local dock = if island then island:FindFirstChild("IslandBoatParking", true) else nil
					local bayPos = if dock and dock:IsA("BasePart") then dock.Position else Vector3.new(-150, 0, 616)
					local bayDelta = bayPos - p
					local bayDist = math.floor(Vector3.new(bayDelta.X, 0, bayDelta.Z).Magnitude)
					local homeDelta = Vector3.new(-140, 0, 0) - p
					local homeDist = math.floor(Vector3.new(homeDelta.X, 0, homeDelta.Z).Magnitude)
					local zoneTag = if bayDist < 120
						then "🏝 Coral Bay"
						elseif inShallow then "⛵ Harbor Waters"
						else "🌊 Deep Ocean"
					compassLabel.Text = string.format(
						"%s  •  Coral Bay: %dm %s  •  Harbor: %dm %s",
						zoneTag,
						bayDist,
						cardinalDir(bayDelta.X, bayDelta.Z),
						homeDist,
						cardinalDir(homeDelta.X, homeDelta.Z)
					)
				end
			end
		end
	end)
	local initSpot = tonumber(workspace:GetAttribute("CoralHotSpotIndex")) or 1
	task.delay(1.0, function()
		updateHotSpotVisual(initSpot)
	end)
	workspace:GetAttributeChangedSignal("CoralHotSpotIndex"):Connect(function()
		updateHotSpotVisual(tonumber(workspace:GetAttribute("CoralHotSpotIndex")) or 1)
	end)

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
