--!strict

-- Game Feel ("Juice") & Pooled VFX/SFX (doc Part 1 §7, Part 2 §8 & §9):
-- Cast splash + bobber + line, Bite "!" + camera shake, Catch jumping brick fish + confetti,
-- Sell coin burst + pooled floating text, Rare catch screen flash + light beam + server banner,
-- Upgrade pop + sparkles.

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RarityConfig = require(Shared.Config.Rarity)
local Pool = require(Shared.Util.Pool)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local localPlayer = Players.LocalPlayer

-- Distinct, crisp SFX library strictly separating WATER sounds from UI/Error/Gameplay sounds!
-- Water sounds (Splash, WaterAmbience) play ONLY on water events — NEVER on UI errors or land actions!
local SFX = {
	-- Fishing / Water-Only SFX
	Cast = { id = "rbxasset://sounds/swordslash.wav", pitch = 1.48, volume = 0.36, jitter = 0.06 },
	Splash = { id = "rbxasset://sounds/impact_water.mp3", pitch = 1.05, volume = 0.62, jitter = 0.08, waterOnly = true },
	BiteSplash = { id = "rbxasset://sounds/impact_water.mp3", pitch = 1.32, volume = 0.36, jitter = 0.06, waterOnly = true },
	Bite = { id = "rbxasset://sounds/electronicpingshort.wav", pitch = 1.65, volume = 0.62, jitter = 0.04 },
	Catch = { id = "rbxassetid://4612375233", pitch = 1.05, volume = 0.56, jitter = 0.05 },
	RareJingle = { id = "rbxassetid://4612375233", pitch = 1.30, volume = 0.78, jitter = 0.02 },
	RareHarmonic = { id = "rbxassetid://4612375233", pitch = 1.58, volume = 0.62, jitter = 0.02 },
	-- Non-Water Gameplay & UI SFX
	UiClick = { id = "rbxasset://sounds/button.wav", pitch = 1.18, volume = 0.24, jitter = 0.04 },
	UiError = { id = "rbxasset://sounds/electronicpingshort.wav", pitch = 0.52, volume = 0.48, jitter = 0.03 },
	Stock = { id = "rbxasset://sounds/action_footsteps_plastic.mp3", pitch = 1.28, volume = 0.50, jitter = 0.06 },
	Coin = { id = "rbxassetid://131323304", pitch = 1.12, volume = 0.62, jitter = 0.05 },
	Upgrade = { id = "rbxassetid://4612375233", pitch = 1.15, volume = 0.65, jitter = 0.02 },
	UpgradeTop = { id = "rbxassetid://4612375233", pitch = 1.44, volume = 0.55, jitter = 0.02 },
	Escape = { id = "rbxasset://sounds/electronicpingshort.wav", pitch = 0.62, volume = 0.44, jitter = 0.03 },
	Horn = { id = "rbxassetid://12222200", pitch = 0.52, volume = 0.68, jitter = 0.02 },
	Chomp = { id = "rbxassetid://12222058", pitch = 0.85, volume = 0.80, jitter = 0.04 },
}

local EffectsController = {}

local effectsFolder: Folder
local fxGui: ScreenGui
local flashFrame: Frame
local announceBanner: Frame
local announceLabel: TextLabel

local activeBobber: Part? = nil
local activeLine: Beam? = nil
local activeBiteGui: BillboardGui? = nil
local isMuted = false
local isMusicMuted = false
local shakeEnabled = true
local waterAmbienceSounds: { Sound } = {}

local splashPool: Pool.Pool<Part>
local floatTextPool: Pool.Pool<Part>

function EffectsController.playSound(key: string)
	if isMuted then
		return
	end
	local def = SFX[key]
	if not def then
		return
	end
	pcall(function()
		local sound = Instance.new("Sound")
		sound.SoundId = def.id
		sound.Volume = def.volume
		local jit = def.jitter or 0
		local delta = if jit > 0 then ((math.random() - 0.5) * 2 * jit) else 0
		sound.PlaybackSpeed = math.max(0.25, def.pitch + delta)
		sound.Parent = SoundService
		sound:Play()
		task.delay(3, function()
			if sound.Parent then
				sound:Destroy()
			end
		end)
	end)
end

local playSound = EffectsController.playSound

function EffectsController.triggerShake(intensity: number, duration: number)
	if not shakeEnabled then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - start) / duration
		if t >= 1 then
			conn:Disconnect()
			return
		end
		local decay = (1 - t) * intensity
		local offset = Vector3.new(
			(math.random() - 0.5) * 2 * decay,
			(math.random() - 0.5) * 2 * decay,
			0
		)
		camera.CFrame = camera.CFrame * CFrame.new(offset)
	end)
end

local shakeCamera = EffectsController.triggerShake

function EffectsController.spawnSplash(position: Vector3, scale: number?)
	local s = scale or 1
	local ring = splashPool:Get()
	ring.Size = Vector3.new(1.5 * s, 0.25, 1.5 * s)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.15, 0))
	ring.Transparency = 0.15
	ring.Parent = effectsFolder

	local tween = TweenService:Create(
		ring,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(7 * s, 0.1, 7 * s),
			Transparency = 1,
		}
	)
	tween:Play()
	tween.Completed:Connect(function()
		splashPool:Release(ring)
	end)
end

local spawnSplash = EffectsController.spawnSplash

function EffectsController.spawnFloatingText(position: Vector3, text: string, color: Color3)
	local anchor = floatTextPool:Get()
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = effectsFolder

	local bb = anchor:FindFirstChildOfClass("BillboardGui")
	local lbl = if bb then bb:FindFirstChildOfClass("TextLabel") else nil
	if lbl then
		lbl.Text = text
		lbl.TextColor3 = color
		lbl.TextTransparency = 0
	end

	local tween = TweenService:Create(
		anchor,
		TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.new(position + Vector3.new(0, 4.5, 0)) }
	)
	tween:Play()
	if lbl then
		TweenService:Create(lbl, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TextTransparency = 1,
		}):Play()
	end
	tween.Completed:Connect(function()
		floatTextPool:Release(anchor)
	end)
end

local function clearBobber()
	if activeLine then
		activeLine:Destroy()
		activeLine = nil
	end
	if activeBiteGui then
		activeBiteGui:Destroy()
		activeBiteGui = nil
	end
	if activeBobber then
		activeBobber:Destroy()
		activeBobber = nil
	end
end

local function getRodTipAttachment(): Attachment?
	local char = localPlayer.Character
	if not char then
		return nil
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			local tip = child:FindFirstChild("Tip", true)
			if tip then
				local att = tip:FindFirstChild("RodTip")
				if att and att:IsA("Attachment") then
					return att
				end
			end
		end
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp then
		return hrp:FindFirstChildOfClass("Attachment")
	end
	return nil
end

local function spawnJumpingFish(fishId: string, mutation: string?, startPos: Vector3)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return
	end

	local fishModel = BrickFishBuilder.build(fishId, mutation)
	fishModel.Parent = effectsFolder

	local endPos = hrp.Position + Vector3.new(0, 2.5, 0)
	local startTime = os.clock()
	local duration = 0.65

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - startTime) / duration
		if t >= 1 or not fishModel.Parent then
			conn:Disconnect()
			if fishModel.Parent then
				fishModel:Destroy()
			end
			return
		end
		local pos = startPos:Lerp(endPos, t)
		local arcHeight = 8 * t * (1 - t) * 4 * 0.25 + 6 * math.sin(t * math.pi)
		pos = Vector3.new(pos.X, pos.Y + arcHeight, pos.Z)
		local spin = CFrame.Angles(t * math.pi * 2, t * math.pi * 1.5, 0)
		fishModel:PivotTo(CFrame.new(pos) * spin)
	end)
end

local function spawnBurstParticles(position: Vector3, colors: ColorSequence, count: number, size: number)
	local host = Instance.new("Part")
	host.Anchored = true
	host.CanCollide = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.CFrame = CFrame.new(position)
	host.Parent = effectsFolder

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = colors
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.7, 1.3)
	emitter.Speed = NumberRange.new(10, 20)
	emitter.SpreadAngle = Vector2.new(75, 75)
	emitter.Acceleration = Vector3.new(0, -28, 0)
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Rate = 0
	emitter.Parent = host

	emitter:Emit(count)
	task.delay(1.6, function()
		if host.Parent then
			host:Destroy()
		end
	end)
end

local function spawnRareBeam(position: Vector3, color: Color3)
	local beamPart = Instance.new("Part")
	beamPart.Anchored = true
	beamPart.CanCollide = false
	beamPart.Material = Enum.Material.Neon
	beamPart.Color = color
	beamPart.Shape = Enum.PartType.Cylinder
	beamPart.Size = Vector3.new(60, 4.5, 4.5)
	beamPart.CFrame = CFrame.new(position + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beamPart.Transparency = 0.25
	beamPart.Parent = effectsFolder

	local tween = TweenService:Create(
		beamPart,
		TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(60, 0.2, 0.2),
			Transparency = 1,
		}
	)
	tween:Play()
	tween.Completed:Connect(function()
		beamPart:Destroy()
	end)
end

local function flashScreen(color: Color3)
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = 0.45
	flashFrame.Visible = true
	TweenService:Create(flashFrame, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
end

local function showRareAnnouncement(data: any)
	local tier = RarityConfig.Tiers[data.rarity] or RarityConfig.Tiers.Legendary
	local mutText = if data.mutation then (data.mutation .. " ") else ""
	local msg = string.format(
		"★ %s caught a %s %s%s (%.1f kg)! ★",
		tostring(data.playerName),
		string.upper(tostring(data.rarity)),
		mutText,
		tostring(data.fishName),
		tonumber(data.weight) or 0
	)

	announceBanner.BackgroundColor3 = tier.color
	announceLabel.Text = msg
	announceBanner.Visible = true
	announceBanner.Position = UDim2.new(0.5, 0, 0, -60)

	TweenService:Create(announceBanner, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 74),
	}):Play()

	task.delay(4.5, function()
		TweenService:Create(announceBanner, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 0, -60),
		}):Play()
	end)

	-- Also post in chat via TextChatService if available
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = if channels then channels:FindFirstChild("RBXGeneral") else nil
		if general and general:IsA("TextChannel") then
			general:DisplaySystemMessage(msg)
		end
	end)
end

function EffectsController.onCastAccepted(splashPos: Vector3)
	clearBobber()
	playSound("Cast")
	task.delay(0.18, function()
		playSound("Splash")
		spawnSplash(splashPos, 1.0)
	end)

	local bobber = Instance.new("Part")
	bobber.Name = "FishingBobber"
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(1.1, 1.1, 1.1)
	bobber.Color = Palette.Colors.DangerAlert
	bobber.Material = Enum.Material.SmoothPlastic
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.2, 0))
	bobber.Parent = effectsFolder
	activeBobber = bobber

	local bobberAtt = Instance.new("Attachment")
	bobberAtt.Parent = bobber

	local tipAtt = getRodTipAttachment()
	if tipAtt then
		local line = Instance.new("Beam")
		line.Attachment0 = tipAtt
		line.Attachment1 = bobberAtt
		line.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
		line.Width0 = 0.08
		line.Width1 = 0.08
		line.FaceCamera = true
		line.CurveSize0 = -1.5
		line.CurveSize1 = 1.5
		line.Parent = bobber
		activeLine = line
	end
end

function EffectsController.onBite(splashPos: Vector3)
	playSound("Bite")
	playSound("BiteSplash")
	shakeCamera(0.45, 0.25)
	spawnSplash(splashPos, 1.4)

	if activeBobber then
		-- Dip bobber into water
		TweenService:Create(activeBobber, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Position = splashPos - Vector3.new(0, 0.45, 0),
		}):Play()

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(90, 90)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
		bb.AlwaysOnTop = true
		bb.Parent = activeBobber
		activeBiteGui = bb

		local excl = ChunkyUI.createLabel({
			name = "Exclamation",
			text = "!",
			size = UDim2.fromScale(1, 1),
			textColor = Palette.Colors.Highlight,
			textSize = 72,
			font = Palette.Fonts.Banner,
			parent = bb,
			stroke = true,
		})
		excl.TextScaled = true
	end
end

function EffectsController.onCatch(result: any)
	if result.source == "Rod" then
		clearBobber()
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local splashPos = result.splashPos or (if hrp then hrp.Position + hrp.CFrame.LookVector * 8 else Vector3.new(0, 2, 0))
	local tier = RarityConfig.Tiers[result.rarity] or RarityConfig.Tiers.Common

	if result.source == "Rod" then
		spawnSplash(splashPos, 1.5)
		playSound("BiteSplash")
		spawnJumpingFish(result.fishId, result.mutation, splashPos)

		if result.rarity == "Legendary" or result.rarity == "Mythic" then
			playSound("RareJingle")
			task.delay(0.11, function()
				playSound("RareHarmonic")
			end)
			shakeCamera(0.8, 0.45)
			flashScreen(tier.color)
			spawnRareBeam(splashPos, tier.color)
		elseif result.rarity == "Rare" or result.rarity == "Epic" then
			playSound("RareJingle")
		else
			playSound("Catch")
		end

		if result.isFirstCatch or result.rarity == "Epic" or result.rarity == "Legendary" or result.rarity == "Mythic" then
			local confettiColors = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Palette.Colors.Highlight),
				ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 96, 178)),
				ColorSequenceKeypoint.new(0.7, Palette.Colors.Water),
				ColorSequenceKeypoint.new(1, Palette.Colors.Success),
			})
			local burstPos = if hrp then hrp.Position + Vector3.new(0, 3.5, 0) else splashPos
			spawnBurstParticles(burstPos, confettiColors, 48, 0.55)
		end
	elseif hrp then
		-- Subtle floating text for Auto Rod / Net catches
		local prefix = if result.source == "AutoRod" then "Auto: " else "Net: "
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(math.random(-2, 2), 4.2, math.random(-2, 2)),
			prefix .. tostring(result.displayName),
			tier.color
		)
	end
end

function EffectsController.onEscape(wasInWater: boolean?)
	clearBobber()
	if wasInWater then
		playSound("Escape")
		playSound("BiteSplash")
	else
		playSound("UiError")
	end
end

function EffectsController.onSell(earned: number)
	playSound("Coin")
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		spawnBurstParticles(
			hrp.Position + Vector3.new(0, 2, 0),
			ColorSequence.new(Palette.Colors.Highlight, Color3.fromRGB(255, 168, 28)),
			28,
			0.45
		)
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(0, 3.8, 0),
			"+" .. Format.money(earned),
			Palette.Colors.Highlight
		)
	end
end

function EffectsController.onUpgrade(displayName: string, soundKey: string?)
	if soundKey then
		playSound(soundKey)
	else
		playSound("Upgrade")
		task.delay(0.10, function()
			playSound("UpgradeTop")
		end)
	end
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		spawnBurstParticles(
			hrp.Position + Vector3.new(0, 2.5, 0),
			ColorSequence.new(Color3.fromRGB(255, 232, 92), Color3.fromRGB(92, 242, 255)),
			34,
			0.5
		)
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(0, 4.5, 0),
			displayName,
			Palette.Colors.Success
		)
	end
end

function EffectsController.setMuted(muted: boolean)
	isMuted = muted
	SoundService:SetAttribute("_HarborSfxMuted", muted)
end

function EffectsController.setMusicMuted(muted: boolean)
	isMusicMuted = muted
	for _, s in ipairs(waterAmbienceSounds) do
		if s.Parent then
			s.Volume = if muted then 0 else 0.14
		end
	end
end

function EffectsController.setShakeEnabled(enabled: boolean)
	shakeEnabled = enabled
end

function EffectsController.isMuted(): boolean
	return isMuted
end

function EffectsController.Init()
	effectsFolder = Instance.new("Folder")
	effectsFolder.Name = "ClientEffects"
	effectsFolder.Parent = workspace

	-- Prewarm object pools (doc Part 1 §7)
	splashPool = Pool.new(function()
		local p = Instance.new("Part")
		p.Name = "SplashRing"
		p.Shape = Enum.PartType.Cylinder
		p.Color = Color3.fromRGB(240, 252, 255)
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Orientation = Vector3.new(0, 0, 90)
		return p
	end, function(p)
		p.Parent = nil
	end, 8)

	floatTextPool = Pool.new(function()
		local p = Instance.new("Part")
		p.Name = "FloatTextAnchor"
		p.Transparency = 1
		p.Size = Vector3.new(0.5, 0.5, 0.5)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(220, 48)
		bb.AlwaysOnTop = true
		bb.Parent = p

		ChunkyUI.createLabel({
			name = "Text",
			text = "",
			size = UDim2.fromScale(1, 1),
			textColor = Palette.Colors.Highlight,
			textSize = 26,
			parent = bb,
			stroke = true,
		})
		return p
	end, function(p)
		p.Parent = nil
	end, 8)

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	fxGui = Instance.new("ScreenGui")
	fxGui.Name = "HarborEffectsGui"
	fxGui.ResetOnSpawn = false
	fxGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	fxGui.DisplayOrder = 30
	fxGui.Parent = playerGui

	flashFrame = Instance.new("Frame")
	flashFrame.Name = "RareFlash"
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.Visible = false
	flashFrame.Parent = fxGui

	announceBanner = ChunkyUI.createPanel({
		name = "RareAnnouncement",
		size = UDim2.fromOffset(460, 46),
		position = UDim2.new(0.5, 0, 0, -60),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.Highlight,
		parent = fxGui,
		zIndex = 20,
	})
	announceBanner.Visible = false

	announceLabel = ChunkyUI.createLabel({
		name = "Msg",
		text = "",
		size = UDim2.new(1, -20, 1, 0),
		position = UDim2.new(0, 10, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = announceBanner,
		zIndex = 21,
		stroke = true,
	})

	Net.get("SellFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.earned then
			EffectsController.onSell(payload.earned)
			local amt = math.floor(tonumber(payload.earned) or 0)
			if amt > 0 then
				ToastQueue.push({
					text = "Cashed out " .. Format.money(amt) .. "!",
					color = Palette.Colors.Success,
					duration = 2.3,
					mergeKey = "Cashout",
					count = amt,
					formatMerged = function(total)
						return "Cashed out " .. Format.money(total) .. "!"
					end,
				})
			end
		end
	end)

	Net.get("UpgradeFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.displayName then
			local cat = tostring(payload.category or "Upgrade")
			local sfxOverride = if cat == "Market" then "Stock" else nil
			EffectsController.onUpgrade(payload.displayName, sfxOverride)
			ToastQueue.push({
				text = tostring(payload.displayName),
				color = if cat == "Bucket" then Palette.Colors.Water else Palette.Colors.Success,
				duration = 2.5,
				mergeKey = "Feedback_" .. cat,
				priority = if cat == "IndexMilestone" then "High" else "Normal",
			})
		end
	end)

	Net.get("RareAnnouncement").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			showRareAnnouncement(payload)
		end
	end)

	Net.get("BountyCompleted").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			local pTxt = if (payload.pearls or 0) > 0 then (" +" .. tostring(payload.pearls) .. "🦪") else ""
			local msg = "🏆 BOUNTY! +" .. Format.money(payload.reward or 0) .. pTxt
			EffectsController.onUpgrade(msg)
			ToastQueue.push({
				text = msg,
				color = Palette.Colors.Highlight,
				duration = 3.0,
				priority = "High",
			})
		end
	end)

	Net.get("PearlDropped").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			local amt = tonumber(payload.amount) or 1
			EffectsController.onUpgrade(string.format("+%d PEARL!", amt))
			ToastQueue.push({
				text = string.format("🦪 +%d Pearl!", amt),
				color = Color3.fromRGB(168, 92, 248),
				duration = 2.5,
				mergeKey = "PearlDrop",
				count = amt,
				formatMerged = function(total)
					return string.format("🦪 +%d Pearls!", total)
				end,
				priority = "High",
			})
		end
	end)

	-- Unified server-authoritative Error Toast (uses crisp non-water UiError tone — ZERO water splash!)
	Net.get("ActionError").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or type(payload.message) ~= "string" then
			return
		end
		playSound("UiError")
		ToastQueue.push({
			text = "⚠ " .. payload.message,
			color = Palette.Colors.DangerAlert,
			duration = 2.7,
			mergeKey = "Err_" .. tostring(payload.code or "General"),
		})
	end)

	-- 3D Spatial Water Ambience attached strictly to shoreline FishingArea water parts (silent inland!)
	local function attachShoreAmbience(part: Instance)
		if not part:IsA("BasePart") or part:FindFirstChild("HarborWaterAmbience") then
			return
		end
		local amb = Instance.new("Sound")
		amb.Name = "HarborWaterAmbience"
		amb.SoundId = "rbxasset://sounds/action_swim.mp3"
		amb.Looped = true
		amb.PlaybackSpeed = 0.58
		amb.Volume = if isMusicMuted then 0 else 0.14
		amb.RollOffMode = Enum.RollOffMode.Linear
		amb.RollOffMinDistance = 10
		amb.RollOffMaxDistance = 40
		amb.Parent = part
		pcall(function()
			amb:Play()
		end)
		table.insert(waterAmbienceSounds, amb)
	end
	for _, area in ipairs(CollectionService:GetTagged("FishingArea")) do
		attachShoreAmbience(area)
	end
	CollectionService:GetInstanceAddedSignal("FishingArea"):Connect(attachShoreAmbience)

	-- Server-approved Robux Checkout Prompts (VIP Dev Product & Extra Counter Slot Game Pass)
	Net.get("PromptProductPurchase").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and tonumber(payload.productId) and payload.productId > 0 then
			pcall(function()
				MarketplaceService:PromptProductPurchase(localPlayer, payload.productId)
			end)
		end
	end)

	Net.get("PromptPassPurchase").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and tonumber(payload.passId) and payload.passId > 0 then
			pcall(function()
				MarketplaceService:PromptGamePassPurchase(localPlayer, payload.passId)
			end)
		end
	end)
end

return EffectsController
