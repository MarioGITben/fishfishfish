--!strict

-- Game Feel ("Juice") & Pooled VFX/SFX (doc Part 1 §7, Part 2 §8 & §9):
-- Cast splash + bobber + line, Bite "!" + camera shake, Catch jumping brick fish + confetti,
-- Sell coin burst + pooled floating text, Rare catch screen flash + light beam + server banner,
-- Upgrade pop + sparkles.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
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
local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)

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
	UncommonChime = { id = "rbxassetid://4612375233", pitch = 1.22, volume = 0.50, jitter = 0.03 },
	RareJingle = { id = "rbxassetid://4612375233", pitch = 1.30, volume = 0.78, jitter = 0.02 },
	RareHarmonic = { id = "rbxassetid://4612375233", pitch = 1.58, volume = 0.62, jitter = 0.02 },
	LegendaryBell = { id = "rbxassetid://4612375233", pitch = 1.88, volume = 0.68, jitter = 0.01 },
	MythicChord = { id = "rbxassetid://4612375233", pitch = 2.15, volume = 0.74, jitter = 0.01 },
	VortexSurge = { id = "rbxasset://sounds/impact_water.mp3", pitch = 0.72, volume = 0.72, jitter = 0.04, waterOnly = true },
	ReelClick = { id = "rbxasset://sounds/button.wav", pitch = 1.25, volume = 0.36, jitter = 0.03 },
	LineSnap = { id = "rbxasset://sounds/swordslash.wav", pitch = 2.1, volume = 0.52, jitter = 0.04 },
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

local activeBobber: Model? = nil
local activeBobberRoot: Part? = nil
local activeLine: Beam? = nil
local activeBiteGui: BillboardGui? = nil
local activeBobberConn: RBXScriptConnection? = nil
local bobberLandPos: Vector3 = Vector3.zero
local bobberPullFrac = 0
local bobberIsBiting = false
local bobberBiteRarity = "Common"
local bobberLastRipple = 0

-- Multi-Joint Procedural R15/R6 Fishing Rig Animator (works for BOTH local player AND all nearby remote players!):
type RigMotorMap = {
	rShoulder: Motor6D?,
	rShoulderC0: CFrame?,
	rElbow: Motor6D?,
	rElbowC0: CFrame?,
	rWrist: Motor6D?,
	rWristC0: CFrame?,
	lShoulder: Motor6D?,
	lShoulderC0: CFrame?,
	waist: Motor6D?,
	waistC0: CFrame?,
	isR6: boolean,
}

type FishingRigState = {
	character: Model,
	motors: RigMotorMap,
	phase: "None" | "Cast" | "Hold" | "Biting" | "Land",
	phaseStart: number,
	yankImpulse: number,
	celebrateRarity: string,
	bobber: Model?,
	bobberRoot: Part?,
	line: Beam?,
	landPos: Vector3,
	pullFrac: number,
	isBiting: boolean,
	biteRarity: string,
	castStartTime: number,
	castStartPos: Vector3,
}

local localRigState: FishingRigState? = nil
local remoteFishers: { [number]: FishingRigState } = {}
local rigAnimConn: RBXScriptConnection? = nil
local isMuted = false
local isMusicMuted = false
local shakeEnabled = true
local waterAmbienceSounds: { Sound } = {}

local splashPool: Pool.Pool<Part>
local floatTextPool: Pool.Pool<Part>

-- Token-safe catch zoom & lighting state so rapid catches NEVER leave camera/FOV stuck!
local BASE_CAMERA_FOV = 70
local catchZoomToken = 0
local activeZoomTween: Tween? = nil
local activeDollyConn: RBXScriptConnection? = nil
local activeLightingToken = 0
local catchBloom: BloomEffect? = nil
local catchColorCorr: ColorCorrectionEffect? = nil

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

local function captureRigMotors(char: Model?): RigMotorMap?
	if not char then
		return nil
	end
	local rua = char:FindFirstChild("RightUpperArm")
	if rua then
		local rs = rua:FindFirstChild("RightShoulder")
		if rs and rs:IsA("Motor6D") then
			local rla = char:FindFirstChild("RightLowerArm")
			local re = if rla then rla:FindFirstChild("RightElbow") else nil
			local rh = char:FindFirstChild("RightHand")
			local rw = if rh then rh:FindFirstChild("RightWrist") else nil
			local lua = char:FindFirstChild("LeftUpperArm")
			local ls = if lua then lua:FindFirstChild("LeftShoulder") else nil
			local ut = char:FindFirstChild("UpperTorso")
			local waist = if ut then ut:FindFirstChild("Waist") else nil
			return {
				rShoulder = rs,
				rShoulderC0 = rs.C0,
				rElbow = if re and re:IsA("Motor6D") then re else nil,
				rElbowC0 = if re and re:IsA("Motor6D") then re.C0 else nil,
				rWrist = if rw and rw:IsA("Motor6D") then rw else nil,
				rWristC0 = if rw and rw:IsA("Motor6D") then rw.C0 else nil,
				lShoulder = if ls and ls:IsA("Motor6D") then ls else nil,
				lShoulderC0 = if ls and ls:IsA("Motor6D") then ls.C0 else nil,
				waist = if waist and waist:IsA("Motor6D") then waist else nil,
				waistC0 = if waist and waist:IsA("Motor6D") then waist.C0 else nil,
				isR6 = false,
			}
		end
	end
	local torso = char:FindFirstChild("Torso")
	if torso then
		local rs = torso:FindFirstChild("Right Shoulder")
		if rs and rs:IsA("Motor6D") then
			local ls = torso:FindFirstChild("Left Shoulder")
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local rj = if hrp then hrp:FindFirstChild("RootJoint") else nil
			return {
				rShoulder = rs,
				rShoulderC0 = rs.C0,
				rElbow = nil,
				rElbowC0 = nil,
				rWrist = nil,
				rWristC0 = nil,
				lShoulder = if ls and ls:IsA("Motor6D") then ls else nil,
				lShoulderC0 = if ls and ls:IsA("Motor6D") then ls.C0 else nil,
				waist = if rj and rj:IsA("Motor6D") then rj else nil,
				waistC0 = if rj and rj:IsA("Motor6D") then rj.C0 else nil,
				isR6 = true,
			}
		end
	end
	return nil
end

local function restoreRigMotors(m: RigMotorMap)
	if m.rShoulder and m.rShoulder.Parent and m.rShoulderC0 then
		m.rShoulder.C0 = m.rShoulderC0
	end
	if m.rElbow and m.rElbow.Parent and m.rElbowC0 then
		m.rElbow.C0 = m.rElbowC0
	end
	if m.rWrist and m.rWrist.Parent and m.rWristC0 then
		m.rWrist.C0 = m.rWristC0
	end
	if m.lShoulder and m.lShoulder.Parent and m.lShoulderC0 then
		m.lShoulder.C0 = m.lShoulderC0
	end
	if m.waist and m.waist.Parent and m.waistC0 then
		m.waist.C0 = m.waistC0
	end
end

-- Rod-themed glowing air-whoosh Trail off the RodTip during the overhead whip throw!
local function flashRodThrowTrail(char: Model?)
	if not char then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool then
		return
	end
	local tip = tool:FindFirstChild("Tip", true)
	if not (tip and tip:IsA("BasePart")) then
		return
	end
	local rodId = tostring(tool:GetAttribute("RodId") or "StarterRod")
	local rodLvl = math.clamp(math.floor(tonumber(tool:GetAttribute("RodLevel")) or 1), 1, 5)
	local theme = RodModelBuilder.getTheme(rodId)
	local halfW = 0.22 + (rodLvl - 1) * 0.055 + (if theme.prismaticBlank then 0.08 else 0)

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, halfW, 0)
	a0.Parent = tip
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -halfW, 0)
	a1.Parent = tip
	local trail = Instance.new("Trail")
	trail.Name = "RodCastWhoosh"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	if theme.prismaticBlank then
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(112, 240, 255)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(216, 148, 255)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(142, 248, 224)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 92)),
		})
	else
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, theme.trailColorA or Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, theme.trailColorB or theme.glowColor),
		})
	end
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	trail.Lifetime = 0.22 + (rodLvl - 1) * 0.025
	trail.LightEmission = 0.85
	trail.Parent = tip
	task.delay(0.44, function()
		if trail.Parent then
			trail.Enabled = false
		end
	end)
	task.delay(0.75, function()
		if trail.Parent then trail:Destroy() end
		if a0.Parent then a0:Destroy() end
		if a1.Parent then a1:Destroy() end
	end)
end

-- Rarity-tinted active Bite-Charge aura on the held rod tip while struggling with a fish!
local function clearRodBiteCharge(char: Model?)
	if not char then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool then
		return
	end
	local tip = tool:FindFirstChild("Tip", true)
	if not tip then
		return
	end
	for _, n in ipairs({ "RodBiteChargeFx", "RodBiteChargeLight" }) do
		local old = tip:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
end

local function attachRodBiteCharge(char: Model?, rarity: string)
	clearRodBiteCharge(char)
	if not char then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool then
		return
	end
	local tip = tool:FindFirstChild("Tip", true)
	if not (tip and tip:IsA("BasePart")) then
		return
	end
	local tier = RarityConfig.Tiers[rarity] or RarityConfig.Tiers.Common
	local isHigh = RarityConfig.RareOrBetter[rarity] == true

	local em = Instance.new("ParticleEmitter")
	em.Name = "RodBiteChargeFx"
	em.Color = ColorSequence.new(tier.color, Color3.fromRGB(255, 255, 255))
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isHigh then 0.34 else 0.20),
		NumberSequenceKeypoint.new(1, 0),
	})
	em.Lifetime = NumberRange.new(0.25, 0.55)
	em.Rate = if rarity == "Mythic" then 36 elseif rarity == "Legendary" then 28 elseif isHigh then 18 else 8
	em.Speed = NumberRange.new(2.0, if isHigh then 5.5 else 3.2)
	em.SpreadAngle = Vector2.new(180, 180)
	em.LightEmission = 1
	em.Parent = tip

	if isHigh then
		local pl = Instance.new("PointLight")
		pl.Name = "RodBiteChargeLight"
		pl.Color = tier.color
		pl.Brightness = if rarity == "Mythic" then 2.6 elseif rarity == "Legendary" then 2.2 else 1.5
		pl.Range = if rarity == "Mythic" then 16 else 12
		pl.Parent = tip
	end
end

-- Brief luminous energy bead zipping from RodTip down the line on each reel tap!
local function spawnLineTensionSpark(startPos: Vector3, endPos: Vector3, color: Color3)
	local orb = Instance.new("Part")
	orb.Name = "ReelLineSpark"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(0.32, 0.32, 0.32)
	orb.Color = color
	orb.Material = Enum.Material.Neon
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.CastShadow = false
	orb.CFrame = CFrame.new(startPos)
	orb.Parent = effectsFolder

	local tw = TweenService:Create(orb, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(endPos),
		Size = Vector3.new(0.08, 0.08, 0.08),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if orb.Parent then
			orb:Destroy()
		end
	end)
end

local function stepFishingRig(rig: FishingRigState, dt: number): boolean
	local m = rig.motors
	if not rig.character.Parent or not m.rShoulder or not m.rShoulder.Parent then
		restoreRigMotors(m)
		return false
	end

	local now = os.clock()
	local elapsed = now - rig.phaseStart
	rig.yankImpulse = math.max(0, rig.yankImpulse - dt * 5.2)

	local rPitch = 0
	local rRoll = 0
	local elbowPitch = 0
	local wristPitch = 0
	local lPitch = 0
	local lRoll = 0
	local torsoYaw = 0
	local torsoLean = 0

	if rig.phase == "Cast" then
		-- Expressive 3-stage full upper-body overhead rod throw animation!
		if elapsed < 0.14 then
			-- Stage 1: Coil torso back & raise rod high overhead!
			local f = math.sin((elapsed / 0.14) * math.pi * 0.5)
			rPitch = math.rad(132 * f)
			elbowPitch = math.rad(42 * f)
			wristPitch = math.rad(22 * f)
			lPitch = math.rad(34 * f)
			torsoYaw = math.rad(24 * f)
			torsoLean = math.rad(-10 * f)
		elseif elapsed < 0.28 then
			-- Stage 2: Explosive forward whip throw + wrist snap!
			local f = (elapsed - 0.14) / 0.14
			local ease = 1 - (1 - f) ^ 3
			rPitch = math.rad(132 - 96 * ease)
			elbowPitch = math.rad(42 * (1 - ease))
			wristPitch = math.rad(22 - 52 * ease)
			lPitch = math.rad(34 - 50 * ease)
			torsoYaw = math.rad(24 - 42 * ease)
			torsoLean = math.rad(-10 + 22 * ease)
		elseif elapsed < 0.46 then
			-- Stage 3: Smooth spring follow-through into natural fishing hold!
			local f = (elapsed - 0.28) / 0.18
			rPitch = math.rad(36 + 24 * f)
			wristPitch = math.rad(-30 * (1 - f))
			lPitch = math.rad(-16 + 24 * f)
			torsoYaw = math.rad(-18 * (1 - f))
			torsoLean = math.rad(12 * (1 - f))
		else
			rig.phase = "Hold"
			rig.phaseStart = now
			rPitch = math.rad(60)
			lPitch = math.rad(8)
		end
	elseif rig.phase == "Hold" then
		local sway = math.sin(now * 2.4)
		rPitch = math.rad(60 + sway * 4)
		elbowPitch = math.rad(10 + sway * 2)
		lPitch = math.rad(8 - sway * 2)
		torsoYaw = math.rad(sway * 2.5)
	elseif rig.phase == "Biting" then
		-- Tense fight struggle tremor + dramatic upward yank pulse on every reel tap!
		local struggle = math.sin(now * 22) * 5.5
		rPitch = math.rad(56 + struggle + rig.yankImpulse * 44)
		rRoll = math.rad(math.cos(now * 19) * 4.5)
		elbowPitch = math.rad(18 + rig.yankImpulse * 28)
		lPitch = math.rad(24 + rig.yankImpulse * 24)
		torsoYaw = math.rad(math.sin(now * 16) * 4 + rig.yankImpulse * 12)
		torsoLean = math.rad(-6 - rig.yankImpulse * 10)
	elseif rig.phase == "Land" then
		local rar = rig.celebrateRarity
		local isBigCatch = RarityConfig.RareOrBetter[rar] == true
		local isCinematic = (rar == "Legendary" or rar == "Mythic")
		local holdEnd = if rar == "Mythic" then 1.85 elseif rar == "Legendary" then 1.45 elseif rar == "Epic" then 1.05 elseif isBigCatch then 0.85 else 0.42
		if elapsed < 0.18 then
			local f = elapsed / 0.18
			rPitch = math.rad(60 + (if isCinematic then 98 else 76) * f)
			lPitch = if isCinematic then math.rad(154 * f) elseif isBigCatch then math.rad(128 * f) else math.rad(30 * f)
			lRoll = if isCinematic then math.rad(-26 * f) elseif isBigCatch then math.rad(-18 * f) else 0
			rRoll = if isCinematic then math.rad(26 * f) elseif isBigCatch then math.rad(18 * f) else 0
			elbowPitch = if isCinematic then math.rad(22 * f) else 0
			torsoLean = math.rad((if isCinematic then -16 else -12) * f)
		elseif elapsed < holdEnd then
			local f = (elapsed - 0.18) / math.max(0.05, holdEnd - 0.18)
			if isCinematic and f < 0.78 then
				-- Legendary / Mythic Heroic Trophy Hoist Pose (skyward arms + proud chest sway!)
				local sway = math.sin(elapsed * 7.5) * 6
				local cheer = math.sin(elapsed * 14) * 5
				rPitch = math.rad(158 + cheer)
				lPitch = math.rad(154 - cheer)
				rRoll = math.rad(26 + sway * 0.4)
				lRoll = math.rad(-26 + sway * 0.4)
				elbowPitch = math.rad(22)
				torsoYaw = math.rad(sway)
				torsoLean = math.rad(-14)
			elseif isBigCatch and f < 0.68 then
				-- Rare / Epic Celebratory double-arm victory cheer pump!
				local pump = math.sin(elapsed * 16) * 11
				rPitch = math.rad(136 + pump)
				lPitch = math.rad(128 - pump)
				rRoll = math.rad(18)
				lRoll = math.rad(-18)
				torsoLean = math.rad(-10)
			else
				local decStart = if isCinematic then 0.78 elseif isBigCatch then 0.68 else 0
				local dec = math.clamp((f - decStart) / math.max(0.05, 1 - decStart), 0, 1)
				rPitch = math.rad((if isCinematic then 158 else 136) * (1 - dec))
				lPitch = math.rad((if isCinematic then 154 elseif isBigCatch then 128 else 30) * (1 - dec))
				torsoLean = math.rad(-12 * (1 - dec))
			end
		else
			restoreRigMotors(m)
			return false
		end
	else
		restoreRigMotors(m)
		return false
	end

	if m.isR6 then
		if m.rShoulder and m.rShoulderC0 then
			m.rShoulder.C0 = m.rShoulderC0 * CFrame.Angles(0, 0, rPitch)
		end
		if m.lShoulder and m.lShoulderC0 then
			m.lShoulder.C0 = m.lShoulderC0 * CFrame.Angles(0, 0, -lPitch)
		end
		if m.waist and m.waistC0 then
			m.waist.C0 = m.waistC0 * CFrame.Angles(torsoLean, 0, torsoYaw)
		end
	else
		if m.rShoulder and m.rShoulderC0 then
			m.rShoulder.C0 = m.rShoulderC0 * CFrame.Angles(rPitch, 0, rRoll)
		end
		if m.rElbow and m.rElbowC0 then
			m.rElbow.C0 = m.rElbowC0 * CFrame.Angles(elbowPitch, 0, 0)
		end
		if m.rWrist and m.rWristC0 then
			m.rWrist.C0 = m.rWristC0 * CFrame.Angles(wristPitch, 0, 0)
		end
		if m.lShoulder and m.lShoulderC0 then
			m.lShoulder.C0 = m.lShoulderC0 * CFrame.Angles(lPitch, 0, lRoll)
		end
		if m.waist and m.waistC0 then
			m.waist.C0 = m.waistC0 * CFrame.Angles(torsoLean, torsoYaw, 0)
		end
	end

	return true
end

local function cleanupRemoteFisher(userId: number)
	local rf = remoteFishers[userId]
	if not rf then
		return
	end
	restoreRigMotors(rf.motors)
	if rf.line then rf.line:Destroy() end
	if rf.bobber then rf.bobber:Destroy() end
	remoteFishers[userId] = nil
end

local function ensureRigAnimLoop()
	if rigAnimConn then
		return
	end
	rigAnimConn = RunService.RenderStepped:Connect(function(dt)
		local anyActive = false
		if localRigState then
			if stepFishingRig(localRigState, dt) then
				anyActive = true
			else
				localRigState = nil
			end
		end
		local now = os.clock()
		for uid, rf in pairs(remoteFishers) do
			if not stepFishingRig(rf, dt) then
				cleanupRemoteFisher(uid)
			else
				anyActive = true
				-- Animate remote angler's MagicaVoxel bobber in the water!
				if rf.bobber and rf.bobberRoot then
					local flyT = math.clamp((now - rf.castStartTime) / 0.30, 0, 1)
					local curPos: Vector3
					if flyT < 1 then
						local arcY = math.sin(flyT * math.pi) * 4.5
						curPos = rf.castStartPos:Lerp(rf.landPos, flyT) + Vector3.new(0, arcY, 0)
					else
						local hrp = rf.character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local basePos = rf.landPos
						if hrp and rf.pullFrac > 0 then
							local pullDir = Vector3.new(hrp.Position.X - rf.landPos.X, 0, hrp.Position.Z - rf.landPos.Z)
							if pullDir.Magnitude > 0.5 then
								basePos = rf.landPos + pullDir * math.min(0.60, rf.pullFrac * 0.60)
							end
						end
						local bobY = if rf.isBiting then (-0.42 + math.sin(now * 20) * 0.24) else (math.sin(now * 3.1 + uid) * 0.14)
						curPos = basePos + Vector3.new(0, 0.16 + bobY, 0)
					end
					rf.bobber:PivotTo(CFrame.new(curPos))
				end
			end
		end
		if not anyActive and rigAnimConn then
			rigAnimConn:Disconnect()
			rigAnimConn = nil
		end
	end)
end

local function restoreFishingArm()
	if localRigState then
		restoreRigMotors(localRigState.motors)
		localRigState = nil
	end
end

local function setFishingArmPhase(nextPhase: "None" | "Cast" | "Hold" | "Biting" | "Land", rarityHint: string?)
	if nextPhase == "None" then
		restoreFishingArm()
		return
	end
	local char = localPlayer.Character
	if not char then
		return
	end
	if not localRigState or localRigState.character ~= char then
		restoreFishingArm()
		local motors = captureRigMotors(char)
		if not motors then
			return
		end
		localRigState = {
			character = char,
			motors = motors,
			phase = nextPhase,
			phaseStart = os.clock(),
			yankImpulse = 0,
			celebrateRarity = rarityHint or "Common",
			bobber = nil,
			bobberRoot = nil,
			line = nil,
			landPos = Vector3.zero,
			pullFrac = 0,
			isBiting = false,
			biteRarity = "Common",
			castStartTime = os.clock(),
			castStartPos = Vector3.zero,
		}
	else
		localRigState.phase = nextPhase
		localRigState.phaseStart = os.clock()
		if rarityHint then
			localRigState.celebrateRarity = rarityHint
		end
	end
	if nextPhase == "Cast" then
		flashRodThrowTrail(char)
	end
	ensureRigAnimLoop()
end

local function clearBobber()
	if activeBobberConn then
		activeBobberConn:Disconnect()
		activeBobberConn = nil
	end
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
	activeBobberRoot = nil
	bobberIsBiting = false
	bobberPullFrac = 0
end

-- Handcrafted MagicaVoxel Red/White Float Bobber + Brass Antenna + Submerged Metallic J-Hook!
local function buildMagicaVoxelBobber(startCF: CFrame): (Model, Part, Attachment)
	local rig = Instance.new("Model")
	rig.Name = "MagicaVoxelBobber"

	local function part(name: string, size: Vector3, color: Color3, mat: Enum.Material, relCF: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.FrontSurface = Enum.SurfaceType.Smooth
		p.BackSurface = Enum.SurfaceType.Smooth
		p.LeftSurface = Enum.SurfaceType.Smooth
		p.RightSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = startCF * relCF
		p.Parent = rig
		return p
	end

	-- Core center float (invisible pivot anchor)
	local root = part("BobberCore", Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, CFrame.new())
	root.Transparency = 1
	rig.PrimaryPart = root

	-- Classic two-tone red-top / cloud-white-bottom stepped voxel float!
	part("FloatRedTop", Vector3.new(0.56, 0.36, 0.56), Color3.fromRGB(234, 52, 48), Enum.Material.SmoothPlastic, CFrame.new(0, 0.20, 0))
	part("FloatRedCap", Vector3.new(0.38, 0.14, 0.38), Color3.fromRGB(246, 76, 68), Enum.Material.SmoothPlastic, CFrame.new(0, 0.44, 0))
	part("FloatWhiteBot", Vector3.new(0.56, 0.34, 0.56), Color3.fromRGB(244, 248, 255), Enum.Material.SmoothPlastic, CFrame.new(0, -0.15, 0))
	part("FloatWhiteBase", Vector3.new(0.36, 0.12, 0.36), Color3.fromRGB(224, 232, 244), Enum.Material.SmoothPlastic, CFrame.new(0, -0.37, 0))
	-- Brass antenna mast & luminous tip bead
	part("AntennaStem", Vector3.new(0.10, 0.44, 0.10), Color3.fromRGB(218, 172, 72), Enum.Material.Metal, CFrame.new(0, 0.68, 0))
	local tipBead = part("AntennaTip", Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(255, 236, 118), Enum.Material.Neon, CFrame.new(0, 0.94, 0))

	-- Underwater leader line + lead sinker bead + curved metallic MagicaVoxel J-Hook!
	part("LeaderLine", Vector3.new(0.05, 0.64, 0.05), Color3.fromRGB(212, 234, 248), Enum.Material.SmoothPlastic, CFrame.new(0, -0.74, 0))
	part("SinkerBead", Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(96, 104, 118), Enum.Material.Metal, CFrame.new(0, -0.66, 0))
	part("HookShank", Vector3.new(0.08, 0.34, 0.08), Color3.fromRGB(204, 214, 228), Enum.Material.Metal, CFrame.new(0, -1.18, 0))
	part("HookBend", Vector3.new(0.08, 0.08, 0.24), Color3.fromRGB(204, 214, 228), Enum.Material.Metal, CFrame.new(0, -1.35, -0.10))
	part("HookPoint", Vector3.new(0.08, 0.22, 0.08), Color3.fromRGB(232, 242, 255), Enum.Material.Metal, CFrame.new(0, -1.24, -0.22))

	local att = Instance.new("Attachment")
	att.Name = "LineAttach"
	att.Parent = tipBead

	rig.Parent = effectsFolder
	return rig, root, att
end

local function getRodTipAttachmentForChar(char: Model?): Attachment?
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

local function getRodTipAttachment(): Attachment?
	return getRodTipAttachmentForChar(localPlayer.Character)
end

local function restoreCatchCamera(expectedToken: number?)
	if expectedToken ~= nil and catchZoomToken ~= expectedToken then
		return
	end
	if activeDollyConn then
		activeDollyConn:Disconnect()
		activeDollyConn = nil
	end
	if activeZoomTween then
		activeZoomTween:Cancel()
		activeZoomTween = nil
	end
	local cam = workspace.CurrentCamera
	if cam then
		if cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
		end
		local restore = TweenService:Create(
			cam,
			TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ FieldOfView = BASE_CAMERA_FOV }
		)
		activeZoomTween = restore
		restore:Play()
		restore.Completed:Connect(function()
			if expectedToken == nil or catchZoomToken == expectedToken then
				cam:SetAttribute("CatchZoomActive", false)
			end
		end)
	end
end

-- Smooth collision-safe & size-aware catch zoom on EVERY manual catch!
-- Common..Epic: crisp FOV punch-in keeping normal player camera control.
-- Legendary/Mythic: cinematic hero close-up orbit framing the hovering 3D fish cleanly!
local function playCatchZoom(rarity: string, focusGetter: () -> (Vector3?, number))
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	catchZoomToken += 1
	local myToken = catchZoomToken

	if activeDollyConn then
		activeDollyConn:Disconnect()
		activeDollyConn = nil
	end
	if activeZoomTween then
		activeZoomTween:Cancel()
		activeZoomTween = nil
	end
	if cam.CameraType == Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Custom
	end

	local zoomConfig: { [string]: { fov: number, inDur: number, holdDur: number, outDur: number, cinematic: boolean } } = {
		Common = { fov = 62, inDur = 0.16, holdDur = 0.28, outDur = 0.30, cinematic = false },
		Uncommon = { fov = 59, inDur = 0.18, holdDur = 0.36, outDur = 0.34, cinematic = false },
		Rare = { fov = 55, inDur = 0.20, holdDur = 0.55, outDur = 0.40, cinematic = false },
		Epic = { fov = 51, inDur = 0.22, holdDur = 0.72, outDur = 0.45, cinematic = false },
		Legendary = { fov = 46, inDur = 0.26, holdDur = 1.05, outDur = 0.50, cinematic = true },
		Mythic = { fov = 40, inDur = 0.28, holdDur = 1.45, outDur = 0.60, cinematic = true },
	}
	local cfg = zoomConfig[rarity] or zoomConfig.Common
	cam:SetAttribute("CatchZoomActive", true)

	local zoomIn = TweenService:Create(
		cam,
		TweenInfo.new(cfg.inDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
		{ FieldOfView = cfg.fov }
	)
	activeZoomTween = zoomIn
	zoomIn:Play()

	if cfg.cinematic then
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			local startCF = cam.CFrame
			local startClock = os.clock()
			local totalDur = cfg.inDur + cfg.holdDur
			cam.CameraType = Enum.CameraType.Scriptable

			local excludeList: { Instance } = { effectsFolder }
			if char then
				table.insert(excludeList, char)
			end
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = excludeList
			rayParams.IgnoreWater = true

			activeDollyConn = RunService.RenderStepped:Connect(function()
				if catchZoomToken ~= myToken then
					if activeDollyConn then
						activeDollyConn:Disconnect()
						activeDollyConn = nil
					end
					return
				end
				local elapsed = os.clock() - startClock
				if elapsed >= totalDur then
					restoreCatchCamera(myToken)
					return
				end

				local focusPos, fishMaxDim = focusGetter()
				if not focusPos then
					restoreCatchCamera(myToken)
					return
				end

				-- Size-aware distance (frames 2x Giant Mythics cleanly without clipping!)
				local orbitDist = math.clamp(fishMaxDim * 1.65 + 2.4, 5.2, 14.5)
				local pFrac = math.clamp(elapsed / totalDur, 0, 1)
				local orbitAngle = -0.35 + pFrac * (if rarity == "Mythic" then 1.05 else 0.7)
				local baseFwd = hrp.CFrame.LookVector
				local flatFwd = Vector3.new(baseFwd.X, 0, baseFwd.Z)
				if flatFwd.Magnitude < 0.01 then
					flatFwd = Vector3.new(0, 0, -1)
				else
					flatFwd = flatFwd.Unit
				end
				local c, s = math.cos(orbitAngle), math.sin(orbitAngle)
				local orbitDir = Vector3.new(
					-flatFwd.X * c + flatFwd.Z * s,
					0.28,
					-flatFwd.X * s - flatFwd.Z * c
				).Unit

				local desiredCamPos = focusPos + orbitDir * orbitDist
				-- Collision-safe camera raycast so pillars/railings/cabins NEVER block the hero shot!
				local delta = desiredCamPos - focusPos
				local hit = workspace:Raycast(focusPos, delta, rayParams)
				if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.9 then
					desiredCamPos = focusPos + delta.Unit * math.max(3.2, hit.Distance - 0.8)
				end

				local targetCF = CFrame.lookAt(desiredCamPos, focusPos)
				local blend = math.clamp(elapsed / cfg.inDur, 0, 1)
				blend = 1 - (1 - blend) * (1 - blend)
				cam.CFrame = startCF:Lerp(targetCF, blend)
			end)
			return
		end
	end

	-- Non-cinematic FOV zoom hold -> smooth restore to BASE_CAMERA_FOV
	task.delay(cfg.inDur + cfg.holdDur, function()
		if catchZoomToken ~= myToken then
			return
		end
		local c = workspace.CurrentCamera
		if c then
			local zoomOut = TweenService:Create(
				c,
				TweenInfo.new(cfg.outDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ FieldOfView = BASE_CAMERA_FOV }
			)
			activeZoomTween = zoomOut
			zoomOut:Play()
			zoomOut.Completed:Connect(function()
				if catchZoomToken == myToken then
					c:SetAttribute("CatchZoomActive", false)
				end
			end)
		end
	end)
end

local function pulseRarityLighting(rarity: string, tintColor: Color3)
	if not RarityConfig.RareOrBetter[rarity] then
		return
	end
	activeLightingToken += 1
	local myToken = activeLightingToken

	if not catchBloom or not catchBloom.Parent then
		local b = Instance.new("BloomEffect")
		b.Name = "HarborCatchBloom"
		b.Intensity = 0
		b.Size = 24
		b.Threshold = 0.85
		b.Parent = Lighting
		catchBloom = b
	end
	if not catchColorCorr or not catchColorCorr.Parent then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "HarborCatchColor"
		cc.Brightness = 0
		cc.Contrast = 0
		cc.Saturation = 0
		cc.TintColor = Color3.fromRGB(255, 255, 255)
		cc.Parent = Lighting
		catchColorCorr = cc
	end

	local bloomPeak = if rarity == "Mythic" then 1.35 elseif rarity == "Legendary" then 1.05 elseif rarity == "Epic" then 0.72 else 0.42
	local satPeak = if rarity == "Mythic" then 0.28 elseif rarity == "Legendary" then 0.18 elseif rarity == "Epic" then 0.10 else 0.04
	local tintBlend = if rarity == "Mythic" then 0.24 elseif rarity == "Legendary" then 0.16 elseif rarity == "Epic" then 0.10 else 0.05
	local targetTint = Color3.fromRGB(255, 255, 255):Lerp(tintColor, tintBlend)
	local holdDur = if rarity == "Mythic" then 1.25 elseif rarity == "Legendary" then 0.90 elseif rarity == "Epic" then 0.55 else 0.35

	TweenService:Create(catchBloom :: BloomEffect, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Intensity = bloomPeak,
		Size = if rarity == "Mythic" then 38 else 26,
	}):Play()
	TweenService:Create(catchColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Saturation = satPeak,
		TintColor = targetTint,
	}):Play()

	task.delay(holdDur, function()
		if activeLightingToken ~= myToken then
			return
		end
		if catchBloom and catchBloom.Parent then
			TweenService:Create(catchBloom, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Intensity = 0,
			}):Play()
		end
		if catchColorCorr and catchColorCorr.Parent then
			TweenService:Create(catchColorCorr, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Saturation = 0,
				TintColor = Color3.fromRGB(255, 255, 255),
			}):Play()
		end
	end)
end

local function spawnShockwaveRing(position: Vector3, color: Color3, startRadius: number, endRadius: number, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "RarityShockwave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.28, startRadius, startRadius)
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.15
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = effectsFolder

	local tw = TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, endRadius, endRadius),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

-- Suspenseful swirling water-vortex buildup before High-Rarity catches (Rare, Epic, Legendary, Mythic) erupt!
local function spawnWaterVortex(splashPos: Vector3, colorA: Color3, colorB: Color3, duration: number, scale: number)
	playSound("VortexSurge")
	local rings: { Part } = {}
	for i = 1, 2 do
		local r = Instance.new("Part")
		r.Name = "WaterVortexRing"
		r.Shape = Enum.PartType.Cylinder
		r.Size = Vector3.new(0.22, (7.5 - i * 2.2) * scale, (7.5 - i * 2.2) * scale)
		r.Color = if i == 1 then colorA else colorB
		r.Material = Enum.Material.Neon
		r.Transparency = 0.25
		r.Anchored = true
		r.CanCollide = false
		r.CanQuery = false
		r.CanTouch = false
		r.CastShadow = false
		r.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.18 * i, 0)) * CFrame.Angles(0, 0, math.rad(90))
		r.Parent = effectsFolder
		table.insert(rings, r)
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - startT) / math.max(0.05, duration), 0, 1)
		if t >= 1 then
			conn:Disconnect()
			for _, r in ipairs(rings) do
				if r.Parent then
					r:Destroy()
				end
			end
			return
		end
		for idx, r in ipairs(rings) do
			if r.Parent then
				local shrink = (1 - t * 0.62) * (7.5 - idx * 2.2) * scale
				local lift = t * 0.9 * idx
				r.Size = Vector3.new(0.24 + t * 0.35, math.max(1.2, shrink), math.max(1.2, shrink))
				r.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.18 * idx + lift, 0))
					* CFrame.Angles(0, t * math.pi * (if idx == 1 then 4 else -5), math.rad(90))
				r.Transparency = 0.2 + t * 0.45
			end
		end
	end)
end

-- Swirling vertical energy halos orbiting a hovering Epic / Legendary / Mythic fish showcase!
local function spawnOrbitHalos(focusGetter: () -> Vector3?, colorA: Color3, colorB: Color3, radius: number, duration: number, count: number)
	local halos: { Part } = {}
	for i = 1, count do
		local h = Instance.new("Part")
		h.Name = "OrbitHalo_" .. tostring(i)
		h.Shape = Enum.PartType.Cylinder
		h.Size = Vector3.new(0.16, radius * (0.85 + i * 0.22), radius * (0.85 + i * 0.22))
		h.Color = if i % 2 == 1 then colorA else colorB
		h.Material = Enum.Material.Neon
		h.Transparency = 0.35
		h.Anchored = true
		h.CanCollide = false
		h.CanQuery = false
		h.CanTouch = false
		h.CastShadow = false
		h.Parent = effectsFolder
		table.insert(halos, h)
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - startT) / math.max(0.1, duration), 0, 1)
		local center = focusGetter()
		if t >= 1 or not center then
			conn:Disconnect()
			for _, h in ipairs(halos) do
				if h.Parent then
					h:Destroy()
				end
			end
			return
		end
		local fade = if t > 0.75 then (t - 0.75) / 0.25 else 0
		for i, h in ipairs(halos) do
			if h.Parent then
				local tiltX = math.rad(28 + i * 24) * math.sin(t * math.pi * 2.5 + i)
				local spinY = t * math.pi * (3.2 + i * 1.1) * (if i % 2 == 0 then -1 else 1)
				h.CFrame = CFrame.new(center) * CFrame.Angles(tiltX, spinY, math.rad(90))
				h.Transparency = 0.32 + fade * 0.68
			end
		end
	end)
end

-- Dramatic 3-layer Water Geyser eruption for Epic / Legendary / Mythic fish breaches!
local function spawnWaterGeyser(splashPos: Vector3, tierColor: Color3, scale: number, duration: number)
	local cols = {
		{ r = 2.8 * scale, h = 11.5 * scale, col = Color3.fromRGB(224, 248, 255), trans = 0.35 },
		{ r = 1.9 * scale, h = 15.0 * scale, col = tierColor, trans = 0.42 },
		{ r = 4.2 * scale, h = 4.5 * scale, col = Color3.fromRGB(255, 255, 255), trans = 0.28 },
	}
	for idx, spec in ipairs(cols) do
		local cyl = Instance.new("Part")
		cyl.Name = "CatchGeyser_" .. tostring(idx)
		cyl.Shape = Enum.PartType.Cylinder
		cyl.Size = Vector3.new(0.4, spec.r, spec.r)
		cyl.Color = spec.col
		cyl.Material = Enum.Material.Neon
		cyl.Transparency = spec.trans
		cyl.Anchored = true
		cyl.CanCollide = false
		cyl.CanQuery = false
		cyl.CanTouch = false
		cyl.CastShadow = false
		cyl.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		cyl.Parent = effectsFolder

		local riseDur = duration * 0.38
		local fallDur = duration * 0.62
		local rise = TweenService:Create(cyl, TweenInfo.new(riseDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
			Size = Vector3.new(spec.h, spec.r * 1.15, spec.r * 1.15),
			CFrame = CFrame.new(splashPos + Vector3.new(0, spec.h * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		})
		rise:Play()
		rise.Completed:Connect(function()
			if not cyl.Parent then
				return
			end
			local fade = TweenService:Create(cyl, TweenInfo.new(fallDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = Vector3.new(spec.h * 0.6, spec.r * 0.25, spec.r * 0.25),
				CFrame = CFrame.new(splashPos + Vector3.new(0, spec.h * 0.22, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Transparency = 1,
			})
			fade:Play()
			fade.Completed:Connect(function()
				if cyl.Parent then
					cyl:Destroy()
				end
			end)
		end)
	end
end

-- Rotating 3D Neon Sunburst Rays behind hovering Legendary & Mythic fish!
local function spawnSunburstRays(focusGetter: () -> Vector3?, colorA: Color3, colorB: Color3, rayLen: number, duration: number, count: number)
	local rays: { Part } = {}
	for i = 1, count do
		local r = Instance.new("Part")
		r.Name = "SunburstRay_" .. tostring(i)
		r.Size = Vector3.new(0.24, rayLen, 0.24)
		r.Color = if i % 2 == 1 then colorA else colorB
		r.Material = Enum.Material.Neon
		r.Transparency = 0.28
		r.Anchored = true
		r.CanCollide = false
		r.CanQuery = false
		r.CanTouch = false
		r.CastShadow = false
		r.Parent = effectsFolder
		table.insert(rays, r)
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - startT) / math.max(0.1, duration), 0, 1)
		local center = focusGetter()
		local cam = workspace.CurrentCamera
		if t >= 1 or not center or not cam then
			conn:Disconnect()
			for _, r in ipairs(rays) do
				if r.Parent then
					r:Destroy()
				end
			end
			return
		end
		local fade = if t > 0.72 then (t - 0.72) / 0.28 else 0
		local pop = math.clamp(t / 0.16, 0, 1)
		local faceCam = CFrame.lookAt(center, cam.CFrame.Position)
		for i, r in ipairs(rays) do
			if r.Parent then
				local ang = ((i - 1) / count) * math.pi + t * math.pi * 1.4
				r.Size = Vector3.new(0.22, math.max(0.5, rayLen * pop), 0.22)
				r.CFrame = faceCam * CFrame.Angles(0, 0, ang)
				r.Transparency = 0.28 + fade * 0.72
			end
		end
	end)
end

-- Glowing concentric ground aura ring beneath the angler during Epic+ trophy hoists!
local function spawnGroundAuraRing(pos: Vector3, color: Color3, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "CatchGroundAura"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.16, 2.5, 2.5)
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.22
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = effectsFolder

	local expand = TweenService:Create(ring, TweenInfo.new(duration * 0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.16, 10.5, 10.5),
		Transparency = 0.35,
	})
	expand:Play()
	expand.Completed:Connect(function()
		if not ring.Parent then
			return
		end
		local fade = TweenService:Create(ring, TweenInfo.new(duration * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.10, 14.0, 14.0),
			Transparency = 1,
		})
		fade:Play()
		fade.Completed:Connect(function()
			if ring.Parent then
				ring:Destroy()
			end
		end)
	end)
end

-- 6-Tier Escalating Fish Leap & Showcase Animation (with live articulated tail wag!)
local function spawnJumpingFish(fishId: string, mutation: string?, startPos: Vector3, rarity: string)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return
	end

	local fishModel = BrickFishBuilder.build(fishId, mutation)
	local tailWag = VoxelFishEngine.captureTailWagState(fishModel)
	fishModel.Parent = effectsFolder

	local _, bboxSize = fishModel:GetBoundingBox()
	local fishMaxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 2.0)

	local isHighRarity = RarityConfig.RareOrBetter[rarity] == true
	local isEpicPlus = (rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic")
	local isCinematic = (rarity == "Legendary" or rarity == "Mythic")

	local duration = if rarity == "Mythic"
		then 1.90
		elseif rarity == "Legendary" then 1.45
		elseif rarity == "Epic" then 1.15
		elseif rarity == "Rare" then 0.95
		elseif rarity == "Uncommon" then 0.72
		else 0.55

	local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	-- Showcase hover position cleanly in front of the player so the close-up zoom frames it heroically!
	local hoverDist = if isCinematic then math.clamp(fishMaxDim * 0.9 + 4.0, 5.2, 8.5) else 4.5
	local hoverHeight = if rarity == "Mythic" then 4.8 elseif rarity == "Legendary" then 4.2 elseif isHighRarity then 3.6 else 2.8
	local showcasePos = hrp.Position + flatLook * hoverDist + Vector3.new(0, hoverHeight, 0)
	local bagPos = hrp.Position + Vector3.new(0, 2.2, 0)

	local currentFocusPos: Vector3? = showcasePos
	playCatchZoom(rarity, function()
		return currentFocusPos, fishMaxDim
	end)

	local tier = RarityConfig.Tiers[rarity] or RarityConfig.Tiers.Common
	-- Attach a glowing motion-ribbon Trail to Rare+ leaping fish during their breach!
	if isHighRarity and fishModel.PrimaryPart then
		local t0 = Instance.new("Attachment")
		t0.Position = Vector3.new(0, 0.55, 0)
		t0.Parent = fishModel.PrimaryPart
		local t1 = Instance.new("Attachment")
		t1.Position = Vector3.new(0, -0.55, 0)
		t1.Parent = fishModel.PrimaryPart
		local ribbon = Instance.new("Trail")
		ribbon.Name = "FishLeapRibbon"
		ribbon.Attachment0 = t0
		ribbon.Attachment1 = t1
		ribbon.Color = ColorSequence.new(tier.color, Color3.fromRGB(255, 255, 255))
		ribbon.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		ribbon.Lifetime = if isCinematic then 0.45 else 0.30
		ribbon.LightEmission = 0.9
		ribbon.Parent = fishModel.PrimaryPart
	end

	if isEpicPlus then
		local haloB = if rarity == "Mythic"
			then Color3.fromRGB(58, 232, 255)
			elseif rarity == "Legendary" then Color3.fromRGB(255, 244, 150)
			else Color3.fromRGB(238, 150, 255)
		local haloCount = if rarity == "Mythic" then 3 elseif rarity == "Legendary" then 2 else 1
		spawnOrbitHalos(function()
			return currentFocusPos
		end, tier.color, haloB, math.max(3.6, fishMaxDim * 1.15), duration * 0.85, haloCount)

		if isCinematic then
			spawnSunburstRays(function()
				return currentFocusPos
			end, tier.color, haloB, math.max(6.5, fishMaxDim * 2.2), duration * 0.86, if rarity == "Mythic" then 6 else 4)
		end
	end

	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - startTime) / duration
		if t >= 1 or not fishModel.Parent then
			conn:Disconnect()
			currentFocusPos = nil
			if fishModel.Parent then
				fishModel:Destroy()
			end
			return
		end

		local pos: Vector3
		local orient: CFrame

		if not isHighRarity then
			-- Common & Uncommon: crisp arc from water directly toward player (Uncommon adds a playful hover wiggle)
			local arcEnd = if rarity == "Uncommon" then showcasePos:Lerp(bagPos, math.clamp((t - 0.55) / 0.45, 0, 1)) else bagPos
			pos = startPos:Lerp(arcEnd, t)
			local arcH = (if rarity == "Uncommon" then 7.2 else 5.4) * math.sin(t * math.pi)
			pos = Vector3.new(pos.X, pos.Y + arcH, pos.Z)
			local wiggle = if rarity == "Uncommon" then math.sin(t * math.pi * 6) * math.rad(14) else 0
			orient = CFrame.Angles(t * math.pi * 1.6, t * math.pi * 1.5 + wiggle, 0)
		else
			-- Rare / Epic / Legendary / Mythic: Erupt upward -> Regal Hover Showcase -> Zip into player!
			local riseEnd = 0.24
			local holdEnd = if isCinematic then 0.86 else 0.78

			if t < riseEnd then
				local rt = t / riseEnd
				local ease = 1 - (1 - rt) * (1 - rt) * (1 - rt)
				pos = startPos:Lerp(showcasePos, ease)
				local extraArc = (if rarity == "Mythic" then 3.2 elseif rarity == "Legendary" then 2.4 else 1.8) * math.sin(rt * math.pi)
				local spiralX = if rarity == "Epic" or rarity == "Mythic" then math.cos(rt * math.pi * 3) * (1 - rt) * 1.6 else 0
				local spiralZ = if rarity == "Epic" or rarity == "Mythic" then math.sin(rt * math.pi * 3) * (1 - rt) * 1.6 else 0
				pos += Vector3.new(spiralX, extraArc, spiralZ)
				orient = CFrame.Angles(math.rad(35 * (1 - rt)), rt * math.pi * 2.2, 0)
			elseif t < holdEnd then
				local ht = (t - riseEnd) / (holdEnd - riseEnd)
				local bob = math.sin(ht * math.pi * (if rarity == "Mythic" then 3 else 4)) * 0.35
				pos = showcasePos + Vector3.new(0, bob, 0)
				-- Face toward player then smoothly perform a regal 360-degree trophy showcase spin!
				local baseYaw = math.atan2(-flatLook.X, -flatLook.Z)
				local spinYaw = baseYaw + ht * math.pi * 2
				local heroPitch = math.sin(ht * math.pi * 2) * math.rad(8)
				orient = CFrame.Angles(heroPitch, spinYaw, 0)
			else
				local zt = (t - holdEnd) / (1 - holdEnd)
				local ease = zt * zt
				pos = showcasePos:Lerp(bagPos, ease)
				orient = CFrame.Angles(0, zt * math.pi * 3, 0)
			end
		end

		currentFocusPos = pos
		fishModel:PivotTo(CFrame.new(pos) * orient)
		if tailWag then
			VoxelFishEngine.applyTailWag(tailWag, math.sin(t * math.pi * 10) * math.rad(22))
		end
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

local function spawnRareBeam(position: Vector3, color: Color3, width: number?, height: number?, duration: number?)
	local w = width or 4.5
	local h = height or 60
	local dur = duration or 1.2
	local beamPart = Instance.new("Part")
	beamPart.Anchored = true
	beamPart.CanCollide = false
	beamPart.CanQuery = false
	beamPart.CanTouch = false
	beamPart.CastShadow = false
	beamPart.Material = Enum.Material.Neon
	beamPart.Color = color
	beamPart.Shape = Enum.PartType.Cylinder
	beamPart.Size = Vector3.new(h, w, w)
	beamPart.CFrame = CFrame.new(position + Vector3.new(0, h * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beamPart.Transparency = 0.22
	beamPart.Parent = effectsFolder

	local tween = TweenService:Create(
		beamPart,
		TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(h, 0.2, 0.2),
			Transparency = 1,
		}
	)
	tween:Play()
	tween.Completed:Connect(function()
		beamPart:Destroy()
	end)
end

local function flashScreen(color: Color3, startAlpha: number?, duration: number?)
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = startAlpha or 0.45
	flashFrame.Visible = true
	TweenService:Create(flashFrame, TweenInfo.new(duration or 0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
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
	setFishingArmPhase("Cast")

	local tipAtt = getRodTipAttachment()
	local startPos = if tipAtt then tipAtt.WorldPosition else (splashPos + Vector3.new(0, 6, 0))
	local rig, root, bobberAtt = buildMagicaVoxelBobber(CFrame.new(startPos))
	activeBobber = rig
	activeBobberRoot = root
	bobberLandPos = splashPos
	bobberPullFrac = 0
	bobberIsBiting = false
	bobberBiteRarity = "Common"
	bobberLastRipple = 0

	if tipAtt then
		local line = Instance.new("Beam")
		line.Attachment0 = tipAtt
		line.Attachment1 = bobberAtt
		line.Color = ColorSequence.new(Color3.fromRGB(238, 248, 255))
		line.Width0 = 0.075
		line.Width1 = 0.065
		line.FaceCamera = true
		line.CurveSize0 = -1.2
		line.CurveSize1 = 1.2
		line.Parent = root
		activeLine = line
	end

	-- Parabolic cast flight arc (0.30s) -> water splash -> continuous living wave bobbing & struggle thrash!
	local castStart = os.clock()
	local flightDur = 0.30
	local landed = false
	local dist = (splashPos - startPos).Magnitude
	local arcH = math.clamp(3.2 + dist * 0.14, 3.5, 9.5)

	activeBobberConn = RunService.RenderStepped:Connect(function()
		if not activeBobber or not activeBobber.Parent or not activeBobberRoot then
			clearBobber()
			return
		end
		local now = os.clock()
		local elapsed = now - castStart

		if elapsed < flightDur then
			local f = elapsed / flightDur
			local p = startPos:Lerp(splashPos + Vector3.new(0, 0.25, 0), f)
			p += Vector3.new(0, math.sin(f * math.pi) * arcH, 0)
			activeBobber:PivotTo(CFrame.new(p) * CFrame.Angles(f * math.rad(160), 0, 0))
			if activeLine then
				activeLine.CurveSize0 = -0.6
				activeLine.CurveSize1 = 0.6
			end
			return
		end

		if not landed then
			landed = true
			playSound("Splash")
			spawnSplash(splashPos, 1.05)
			spawnBurstParticles(
				splashPos + Vector3.new(0, 0.25, 0),
				ColorSequence.new(Color3.fromRGB(214, 246, 255), Color3.fromRGB(255, 255, 255)),
				12,
				0.32
			)
		end

		-- Compute bobber water center (progressively reeled closer toward angler as player taps!)
		local targetWater = bobberLandPos
		if bobberPullFrac > 0.01 then
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				local towardPlayer = Vector3.new(hrp.Position.X, bobberLandPos.Y, hrp.Position.Z)
				targetWater = bobberLandPos:Lerp(towardPlayer, math.clamp(bobberPullFrac * 0.62, 0, 0.62))
			end
		end

		if bobberIsBiting then
			-- Intense bite plunge + side-to-side thrashing struggle + vibrating taut line!
			local thrashX = math.sin(now * 26) * 0.52
			local thrashZ = math.cos(now * 21) * 0.42
			local plungeY = -0.32 + math.sin(now * 18) * 0.22
			local pos = targetWater + Vector3.new(thrashX, plungeY, thrashZ)
			activeBobber:PivotTo(CFrame.new(pos) * CFrame.Angles(math.sin(now * 24) * math.rad(28), now * 3.5, math.cos(now * 22) * math.rad(24)))
			if activeLine then
				local vib = math.sin(now * 44) * 0.35
				activeLine.CurveSize0 = vib
				activeLine.CurveSize1 = -vib
			end
			-- Periodic rarity-colored splash ripples while struggling!
			if now - bobberLastRipple >= 0.32 then
				bobberLastRipple = now
				spawnSplash(targetWater, if RarityConfig.RareOrBetter[bobberBiteRarity] then 1.35 else 0.95)
			end
		else
			-- Calm living ocean wave bobbing & gentle tilt
			local heave = math.sin(now * 3.4) * 0.14
			local tiltX = math.sin(now * 2.3) * math.rad(8)
			local tiltZ = math.cos(now * 1.9) * math.rad(7)
			activeBobber:PivotTo(CFrame.new(targetWater + Vector3.new(0, 0.16 + heave, 0)) * CFrame.Angles(tiltX, math.sin(now * 0.9) * 0.3, tiltZ))
			if activeLine then
				activeLine.CurveSize0 = -1.35 + math.sin(now * 3.4) * 0.15
				activeLine.CurveSize1 = 1.35 - math.sin(now * 3.4) * 0.15
			end
		end
	end)
end

function EffectsController.onBite(splashPos: Vector3, rarity: string?)
	local rar = rarity or "Common"
	local tier = RarityConfig.Tiers[rar] or RarityConfig.Tiers.Common
	local isHigh = RarityConfig.RareOrBetter[rar] == true

	bobberIsBiting = true
	bobberBiteRarity = rar
	bobberLastRipple = os.clock()
	setFishingArmPhase("Biting")
	attachRodBiteCharge(localPlayer.Character, rar)

	playSound("Bite")
	playSound("BiteSplash")
	shakeCamera(if isHigh then 0.62 else 0.40, 0.28)
	spawnSplash(splashPos, if isHigh then 1.75 else 1.35)

	-- Rarity-colored water telegraph ring & tinted taut line for Rare/Epic/Legendary/Mythic bites!
	if isHigh then
		spawnShockwaveRing(splashPos + Vector3.new(0, 0.2, 0), tier.color, 1.4, if rar == "Mythic" then 11 else 8, 0.48)
		if activeLine then
			activeLine.Color = ColorSequence.new(tier.color, Color3.fromRGB(255, 255, 255))
			activeLine.Width0 = 0.12
			activeLine.Width1 = 0.10
		end
	end

	if activeBobberRoot then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(104, 104)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
		bb.AlwaysOnTop = true
		bb.Parent = activeBobberRoot
		activeBiteGui = bb

		local excl = ChunkyUI.createLabel({
			name = "Exclamation",
			text = if isHigh then "!!" else "!",
			size = UDim2.fromScale(1, 1),
			textColor = if isHigh then tier.color else Palette.Colors.Highlight,
			textSize = 74,
			font = Palette.Fonts.Banner,
			parent = bb,
			stroke = true,
		})
		excl.TextScaled = true
	end
end

-- Called on every tap during a multi-tap struggle: yanks rod arm, pulls bobber closer & plays escalating ratchet click!
function EffectsController.onReelTap(progressFrac: number, splashPos: Vector3?, rarity: string?, isAuto: boolean?)
	bobberPullFrac = math.clamp(progressFrac, 0, 1)
	if localRigState then
		localRigState.yankImpulse = if isAuto then 0.52 else 1.0
	end

	-- Escalating reel click pitch so rapid manual tapping builds real tension (softer click on Auto-Tap)!
	if not isMuted then
		pcall(function()
			local s = Instance.new("Sound")
			s.SoundId = "rbxasset://sounds/button.wav"
			s.Volume = if isAuto then 0.18 else 0.34
			s.PlaybackSpeed = (if isAuto then 0.95 else 1.05) + bobberPullFrac * 0.68
			s.Parent = SoundService
			s:Play()
			task.delay(0.5, function()
				if s.Parent then s:Destroy() end
			end)
		end)
	end

	shakeCamera(if isAuto then 0.06 else 0.16, 0.09)
	local pos = if activeBobberRoot then activeBobberRoot.Position else splashPos
	if pos then
		local tier = if rarity then RarityConfig.Tiers[rarity] else nil
		local col = if isAuto
			then Color3.fromRGB(116, 224, 255)
			elseif tier and RarityConfig.RareOrBetter[rarity or ""] then tier.color
			else Color3.fromRGB(204, 244, 255)
		spawnBurstParticles(pos + Vector3.new(0, 0.3, 0), ColorSequence.new(col, Color3.fromRGB(255, 255, 255)), if isAuto then 5 else 10, if isAuto then 0.22 else 0.28)
		local tipAtt = getRodTipAttachment()
		if tipAtt then
			spawnLineTensionSpark(tipAtt.WorldPosition, pos + Vector3.new(0, 0.2, 0), col)
		end
	end
end

function EffectsController.onCatch(result: any)
	if result.source == "Rod" then
		clearBobber()
		clearRodBiteCharge(localPlayer.Character)
		setFishingArmPhase("Land", tostring(result.rarity or "Common"))
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local splashPos = result.splashPos or (if hrp then hrp.Position + hrp.CFrame.LookVector * 8 else Vector3.new(0, 2, 0))
	local tier = RarityConfig.Tiers[result.rarity] or RarityConfig.Tiers.Common

	if result.source == "Rod" then
		local rarity = tostring(result.rarity or "Common")
		local burstPos = if hrp then hrp.Position + Vector3.new(0, 3.6, 0) else splashPos

		local function launchFishAndTierFx()
			spawnSplash(splashPos, if rarity == "Mythic" then 3.2 elseif rarity == "Legendary" then 2.5 elseif rarity == "Epic" then 2.0 elseif rarity == "Rare" then 1.7 else 1.4)
			playSound("BiteSplash")
			if rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic" then
				local gScale = if rarity == "Mythic" then 1.35 elseif rarity == "Legendary" then 1.1 else 0.85
				spawnWaterGeyser(splashPos, tier.color, gScale, if rarity == "Mythic" then 1.05 else 0.78)
				if hrp then
					spawnGroundAuraRing(hrp.Position - Vector3.new(0, 2.7, 0), tier.color, if rarity == "Mythic" then 1.55 else 1.05)
				end
			end
			spawnJumpingFish(result.fishId, result.mutation, splashPos, rarity)

			if rarity == "Mythic" then
				-- PINNACLE MYTHIC ERUPTION: 4-note fanfare, prismatic dual sky-beams, triple shockwaves, 125 stars, bloom surge!
				playSound("RareJingle")
				task.delay(0.10, function() playSound("RareHarmonic") end)
				task.delay(0.20, function() playSound("LegendaryBell") end)
				task.delay(0.32, function() playSound("MythicChord") end)
				shakeCamera(1.05, 0.65)
				flashScreen(Color3.fromRGB(92, 236, 255), 0.28, 0.85)
				pulseRarityLighting("Mythic", Color3.fromRGB(72, 232, 255))
				spawnRareBeam(splashPos, Color3.fromRGB(58, 232, 255), 7.0, 95, 1.7)
				spawnRareBeam(splashPos, Color3.fromRGB(255, 214, 72), 3.6, 105, 1.45)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.3, 0), Color3.fromRGB(58, 232, 255), 2.5, 22, 0.65)
				task.delay(0.14, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.45, 0), Color3.fromRGB(255, 214, 72), 2.0, 18, 0.60)
				end)
				task.delay(0.28, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.6, 0), Color3.fromRGB(255, 96, 206), 1.8, 15, 0.55)
				end)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 232, 255)),
					ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 220, 78)),
					ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 96, 206)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 125, 0.72)

			elseif rarity == "Legendary" then
				-- LEGENDARY GOLDEN GEYSER: 3-note golden fanfare, sky beam, 3 golden shockwaves, 85 sparkles, warm bloom!
				playSound("RareJingle")
				task.delay(0.11, function() playSound("RareHarmonic") end)
				task.delay(0.22, function() playSound("LegendaryBell") end)
				shakeCamera(0.80, 0.48)
				flashScreen(tier.color, 0.38, 0.72)
				pulseRarityLighting("Legendary", tier.color)
				spawnRareBeam(splashPos, tier.color, 5.4, 75, 1.35)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.25, 0), tier.color, 2.2, 17, 0.55)
				task.delay(0.14, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.4, 0), Color3.fromRGB(255, 248, 168), 1.6, 13, 0.50)
				end)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 198, 42)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 246, 158)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 85, 0.62)

			elseif rarity == "Epic" then
				-- EPIC VIOLET SPIRAL: dual chord, violet pillar, double shockwaves, 55 glowing stars, violet bloom!
				playSound("RareJingle")
				task.delay(0.12, function() playSound("RareHarmonic") end)
				shakeCamera(0.55, 0.36)
				flashScreen(tier.color, 0.52, 0.55)
				pulseRarityLighting("Epic", tier.color)
				spawnRareBeam(splashPos, tier.color, 3.8, 52, 1.05)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.25, 0), tier.color, 1.8, 13.5, 0.48)
				task.delay(0.12, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.35, 0), Color3.fromRGB(232, 164, 255), 1.4, 10.5, 0.44)
				end)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, tier.color),
					ColorSequenceKeypoint.new(0.55, Color3.fromRGB(240, 146, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 55, 0.52)

			elseif rarity == "Rare" then
				-- RARE SAPPHIRE SURGE: jingle, sapphire shimmer beam, neon halo, 38 aqua-blue stars, subtle bloom!
				playSound("RareJingle")
				shakeCamera(0.35, 0.28)
				flashScreen(tier.color, 0.65, 0.45)
				pulseRarityLighting("Rare", tier.color)
				spawnRareBeam(splashPos, tier.color, 2.6, 36, 0.85)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.22, 0), tier.color, 1.6, 10.5, 0.42)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, tier.color),
					ColorSequenceKeypoint.new(0.6, Color3.fromRGB(116, 232, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 38, 0.44)

			elseif rarity == "Uncommon" then
				-- UNCOMMON EMERALD POP: catch + light harmonic, emerald sparkles, micro-shake
				playSound("Catch")
				task.delay(0.09, function() playSound("UncommonChime") end)
				shakeCamera(0.16, 0.18)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.18, 0), tier.color, 1.2, 7.2, 0.36)
				spawnBurstParticles(burstPos, ColorSequence.new(tier.color, Color3.fromRGB(224, 255, 164)), 24, 0.36)

			else
				-- COMMON CRISP SPLASH: snappy catch chime + water droplets
				playSound("Catch")
				spawnBurstParticles(splashPos + Vector3.new(0, 1.2, 0), ColorSequence.new(Color3.fromRGB(150, 232, 255), Color3.fromRGB(255, 255, 255)), 14, 0.28)
			end

			if result.isFirstCatch and not RarityConfig.RareOrBetter[rarity] then
				spawnBurstParticles(burstPos, ColorSequence.new(Palette.Colors.Highlight, Palette.Colors.Success), 42, 0.5)
			end
		end

		-- Suspenseful swirling water-vortex buildup before ALL High-Rarity catches (Rare, Epic, Legendary, Mythic)!
		if RarityConfig.RareOrBetter[rarity] then
			local vortexDur = if rarity == "Mythic" then 0.28 elseif rarity == "Legendary" then 0.22 elseif rarity == "Epic" then 0.18 else 0.12
			local vortexScale = if rarity == "Mythic" then 1.5 elseif rarity == "Legendary" then 1.25 elseif rarity == "Epic" then 1.05 else 0.85
			local vortexB = if rarity == "Mythic" then Color3.fromRGB(255, 220, 78) else Color3.fromRGB(255, 255, 255)
			spawnWaterVortex(splashPos, tier.color, vortexB, vortexDur, vortexScale)
			task.delay(vortexDur, launchFishAndTierFx)
		else
			launchFishAndTierFx()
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
	clearRodBiteCharge(localPlayer.Character)
	setFishingArmPhase("None")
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
	fxGui.DisplayOrder = 29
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

	localPlayer.CharacterAdded:Connect(function()
		restoreCatchCamera(nil)
	end)

	Net.get("SellFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.earned then
			EffectsController.onSell(payload.earned)
			local amt = math.floor(tonumber(payload.earned) or 0)
			if amt > 0 then
				ToastQueue.push({
					text = "💵 Cashed out " .. Format.money(amt) .. "!",
					color = Palette.Colors.Success,
					duration = 2.4,
					channel = "Center",
					priority = "High",
				})
			end
		end
	end)

	Net.get("UpgradeFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.displayName then
			local cat = tostring(payload.category or "Upgrade")
			local sfxOverride = if cat == "Market" then "Stock" else nil
			EffectsController.onUpgrade(payload.displayName, sfxOverride)
			if cat == "Teleport" then
				local ch = localPlayer.Character
				local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp then
					local feetPos = hrp.Position - Vector3.new(0, 2.5, 0)
					spawnShockwaveRing(feetPos, Color3.fromRGB(72, 224, 255), 1.6, 11.5, 0.55)
					task.delay(0.10, function()
						spawnShockwaveRing(feetPos + Vector3.new(0, 0.25, 0), Color3.fromRGB(255, 214, 72), 1.2, 8.5, 0.48)
					end)
				end
			end
			ToastQueue.push({
				text = tostring(payload.displayName),
				color = if cat == "Bucket" or cat == "Teleport" then Palette.Colors.Water else Palette.Colors.Success,
				duration = 2.4,
				channel = "Center",
				priority = "High",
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
		local code = tostring(payload.code or "Err")
		ToastQueue.push({
			text = "⚠ " .. payload.message,
			color = Palette.Colors.DangerAlert,
			duration = if code == "CastCooldown" then 1.4 else 2.5,
			channel = "Center",
			priority = if code == "CastCooldown" then "Normal" else "High",
			mergeKey = "ActionErr_" .. code,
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

	-- World-space High-Rarity Catch Spectacle for remote anglers (and celebratory aura around the angler!)
	local function spawnRemoteCatchSpectacle(char: Model, splashPos: Vector3, fishId: string, displayName: string, rarity: string, mutation: string?)
		local tier = RarityConfig.Tiers[rarity] or RarityConfig.Tiers.Common
		local isRarePlus = RarityConfig.RareOrBetter[rarity] == true
		spawnSplash(splashPos, if rarity == "Mythic" then 2.4 elseif rarity == "Legendary" then 2.0 elseif isRarePlus then 1.5 else 1.0)
		if rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic" then
			spawnWaterGeyser(splashPos, tier.color, if rarity == "Mythic" then 1.15 else 0.85, 0.75)
		end

		-- Jumping 3D fish arc from the water toward the angler!
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local endPos = if hrp then (hrp.Position + Vector3.new(0, 3.4, 0)) else (splashPos + Vector3.new(0, 5.5, 0))
		local okBuild, fishModel = pcall(BrickFishBuilder.build, fishId, mutation)
		if okBuild and fishModel then
			fishModel.Name = "RemoteCaughtFish"
			fishModel.Parent = effectsFolder
			local tStart = os.clock()
			local arcDur = if rarity == "Mythic" then 1.35 elseif rarity == "Legendary" then 1.15 else 0.80
			local peakH = if rarity == "Mythic" then 9.5 elseif rarity == "Legendary" then 8.0 elseif isRarePlus then 6.2 else 4.2
			local c: RBXScriptConnection
			c = RunService.RenderStepped:Connect(function()
				local u = (os.clock() - tStart) / arcDur
				if u >= 1 or not fishModel.Parent then
					c:Disconnect()
					if fishModel.Parent then fishModel:Destroy() end
					return
				end
				local p = splashPos:Lerp(endPos, u) + Vector3.new(0, math.sin(u * math.pi) * peakH, 0)
				fishModel:PivotTo(CFrame.new(p) * CFrame.Angles(0, u * math.pi * 2.5, math.sin(u * math.pi) * 0.4))
			end)
		end

		if not isRarePlus then
			return
		end

		-- Dramatic Sky-Pillar Beam + Expanding Shockwave Rings + Angler Aura for Rare / Epic / Legendary / Mythic!
		local pillarH = if rarity == "Mythic" then 48 elseif rarity == "Legendary" then 36 elseif rarity == "Epic" then 24 else 16
		local pillarW = if rarity == "Mythic" then 3.2 elseif rarity == "Legendary" then 2.4 else 1.6
		local pillar = Instance.new("Part")
		pillar.Name = "RaritySkyPillar"
		pillar.Shape = Enum.PartType.Cylinder
		pillar.Size = Vector3.new(pillarH, pillarW, pillarW)
		pillar.CFrame = CFrame.new(splashPos + Vector3.new(0, pillarH * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
		pillar.Color = tier.color
		pillar.Material = Enum.Material.Neon
		pillar.Transparency = 0.25
		pillar.Anchored = true
		pillar.CanCollide = false
		pillar.CanQuery = false
		pillar.CastShadow = false
		pillar.Parent = effectsFolder
		TweenService:Create(pillar, TweenInfo.new(if rarity == "Mythic" then 1.6 else 1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(pillarH * 1.15, pillarW * 2.2, pillarW * 2.2),
			Transparency = 1,
		}):Play()
		task.delay(1.7, function()
			if pillar.Parent then pillar:Destroy() end
		end)

		local ringCount = if rarity == "Mythic" then 3 elseif rarity == "Legendary" then 2 else 1
		for r = 1, ringCount do
			task.delay((r - 1) * 0.14, function()
				local ring = Instance.new("Part")
				ring.Name = "RarityShockRing"
				ring.Shape = Enum.PartType.Cylinder
				ring.Size = Vector3.new(0.28, 2.5, 2.5)
				ring.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.35 + (r - 1) * 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
				ring.Color = if rarity == "Mythic" and r == 2 then Color3.fromRGB(116, 242, 255) else tier.color
				ring.Material = Enum.Material.Neon
				ring.Transparency = 0.15
				ring.Anchored = true
				ring.CanCollide = false
				ring.CanQuery = false
				ring.CastShadow = false
				ring.Parent = effectsFolder
				TweenService:Create(ring, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = Vector3.new(0.12, 14 + r * 5, 14 + r * 5),
					Transparency = 1,
				}):Play()
				task.delay(0.95, function()
					if ring.Parent then ring:Destroy() end
				end)
			end)
		end

		if hrp then
			spawnFloatingText(hrp.Position + Vector3.new(0, 4.6, 0), string.format("★ %s %s!", string.upper(rarity), displayName), tier.color)
			-- Celebratory particle burst around the angler!
			local aura = Instance.new("ParticleEmitter")
			aura.Color = ColorSequence.new(tier.color, Color3.fromRGB(255, 255, 255))
			aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
			aura.Lifetime = NumberRange.new(0.6, 1.1)
			aura.Speed = NumberRange.new(6, 13)
			aura.SpreadAngle = Vector2.new(180, 180)
			aura.LightEmission = 0.9
			aura.Rate = 0
			aura.Parent = hrp
			aura:Emit(if rarity == "Mythic" then 36 elseif rarity == "Legendary" then 26 else 16)
			task.delay(1.3, function()
				if aura.Parent then aura:Destroy() end
			end)
		end
	end

	-- Multiplayer Fishing Animation & High-Rarity VFX Listener (all nearby anglers visible to each other!)
	Net.get("PlayerFishingFx").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		local uid = tonumber(payload.userId)
		if not uid or uid == localPlayer.UserId then
			return
		end
		local otherPlayer = Players:GetPlayerByUserId(uid)
		local char = if otherPlayer then otherPlayer.Character else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local cam = workspace.CurrentCamera
		if not char or not hrp then
			cleanupRemoteFisher(uid)
			return
		end
		if cam and (cam.CFrame.Position - hrp.Position).Magnitude > 180 then
			cleanupRemoteFisher(uid)
			return
		end

		local ph = tostring(payload.phase or "")
		if ph == "End" then
			cleanupRemoteFisher(uid)
			return
		elseif ph == "Cast" then
			cleanupRemoteFisher(uid)
			local motors = captureRigMotors(char)
			if not motors then
				return
			end
			local splashPos = if typeof(payload.splashPos) == "Vector3" then payload.splashPos else (hrp.Position + hrp.CFrame.LookVector * 12)
			local tipAtt = getRodTipAttachmentForChar(char)
			local startPos = if tipAtt then tipAtt.WorldPosition else (hrp.Position + Vector3.new(0, 2, 0))
			local bobRig, bobRoot, bobAtt = buildMagicaVoxelBobber(CFrame.new(startPos))
			local beam: Beam? = nil
			if tipAtt then
				local b = Instance.new("Beam")
				b.Name = "RemoteFishingLine"
				b.Attachment0 = tipAtt
				b.Attachment1 = bobAtt
				b.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
				b.Width0 = 0.055
				b.Width1 = 0.055
				b.FaceCamera = true
				b.CurveSize0 = -1.2
				b.CurveSize1 = 1.2
				b.Parent = bobRoot
				beam = b
			end
			remoteFishers[uid] = {
				character = char,
				motors = motors,
				phase = "Cast",
				phaseStart = os.clock(),
				yankImpulse = 0,
				celebrateRarity = "Common",
				bobber = bobRig,
				bobberRoot = bobRoot,
				line = beam,
				landPos = splashPos,
				pullFrac = 0,
				isBiting = false,
				biteRarity = "Common",
				castStartTime = os.clock(),
				castStartPos = startPos,
			}
			flashRodThrowTrail(char)
			ensureRigAnimLoop()
			task.delay(0.30, function()
				if remoteFishers[uid] then
					spawnSplash(splashPos, 0.9)
				end
			end)
		elseif ph == "Bite" then
			local rf = remoteFishers[uid]
			if rf then
				rf.phase = "Biting"
				rf.phaseStart = os.clock()
				rf.isBiting = true
				rf.biteRarity = tostring(payload.rarity or "Common")
				if rf.line then
					local tier = RarityConfig.Tiers[rf.biteRarity] or RarityConfig.Tiers.Common
					rf.line.Color = ColorSequence.new(tier.color)
					rf.line.Width0 = 0.09
					rf.line.Width1 = 0.09
				end
			end
		elseif ph == "ReelTap" then
			local rf = remoteFishers[uid]
			if rf then
				rf.yankImpulse = 1.0
				rf.pullFrac = math.clamp(tonumber(payload.progressFrac) or 0, 0, 1)
			end
		elseif ph == "Catch" then
			local rf = remoteFishers[uid]
			local rar = tostring(payload.rarity or "Common")
			local splash = if typeof(payload.splashPos) == "Vector3" then payload.splashPos else (hrp.Position + hrp.CFrame.LookVector * 10)
			if rf then
				if rf.line then rf.line:Destroy(); rf.line = nil end
				if rf.bobber then rf.bobber:Destroy(); rf.bobber = nil end
				rf.phase = "Land"
				rf.phaseStart = os.clock()
				rf.celebrateRarity = rar
			end
			spawnRemoteCatchSpectacle(
				char,
				splash,
				tostring(payload.fishId or "SunnyMinnow"),
				tostring(payload.displayName or "Fish"),
				rar,
				if type(payload.mutation) == "string" then payload.mutation else nil
			)
		end
	end)

	Players.PlayerRemoving:Connect(function(plr)
		cleanupRemoteFisher(plr.UserId)
	end)

	-- Active Luck Potion Rod-Tip Shimmer (visible on your own rod AND other players' rods!)
	local function syncPlayerPotionShimmer(plr: Player)
		local active = plr:GetAttribute("ActiveLuckBoost") == true
		local char = plr.Character
		if not char then
			return
		end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool then
			return
		end
		local tip = tool:FindFirstChild("Tip", true)
		if not (tip and tip:IsA("BasePart")) then
			return
		end
		local existing = tip:FindFirstChild("LuckPotionShimmer") :: ParticleEmitter?
		if active and not existing then
			local em = Instance.new("ParticleEmitter")
			em.Name = "LuckPotionShimmer"
			em.Color = ColorSequence.new(Color3.fromRGB(72, 244, 148), Color3.fromRGB(255, 224, 88))
			em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.24), NumberSequenceKeypoint.new(1, 0) })
			em.Lifetime = NumberRange.new(0.45, 0.85)
			em.Rate = 10
			em.Speed = NumberRange.new(0.8, 1.8)
			em.SpreadAngle = Vector2.new(180, 180)
			em.LightEmission = 0.85
			em.Parent = tip
		elseif not active and existing then
			existing:Destroy()
		end
	end
	local function watchPlayerPotion(plr: Player)
		plr:GetAttributeChangedSignal("ActiveLuckBoost"):Connect(function()
			syncPlayerPotionShimmer(plr)
		end)
		plr.CharacterAdded:Connect(function(ch)
			ch.ChildAdded:Connect(function(child)
				if child:IsA("Tool") then
					task.defer(syncPlayerPotionShimmer, plr)
				end
			end)
			task.delay(0.5, syncPlayerPotionShimmer, plr)
		end)
		if plr.Character then
			plr.Character.ChildAdded:Connect(function(child)
				if child:IsA("Tool") then
					task.defer(syncPlayerPotionShimmer, plr)
				end
			end)
			syncPlayerPotionShimmer(plr)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayerPotion(p)
	end
	Players.PlayerAdded:Connect(watchPlayerPotion)

	-- Live iridescent rainbow shimmer on all Prismatic Index Rod neon segments (~20Hz throttled)!
	local prismAccum = 0
	RunService.Heartbeat:Connect(function(dt)
		prismAccum += dt
		if prismAccum < 0.05 then
			return
		end
		prismAccum = 0
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local tNow = os.clock()
		for idx, inst in ipairs(CollectionService:GetTagged("PrismaticRodNeon")) do
			if inst:IsA("BasePart") and inst.Parent then
				if not camPos or (camPos - inst.Position).Magnitude <= 140 then
					local hue = (tNow * 0.24 + idx * 0.11) % 1
					inst.Color = Color3.fromHSV(hue, 0.68, 1.0)
				end
			end
		end
	end)
end

return EffectsController
