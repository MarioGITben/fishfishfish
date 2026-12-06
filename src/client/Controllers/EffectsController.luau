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
local SizeTiers = require(Shared.Config.SizeTiers)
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
local activeCastRodId: string = "StarterRod"
local activeBiteGui: BillboardGui? = nil
local activeBobberConn: RBXScriptConnection? = nil
local bobberLandPos: Vector3 = Vector3.zero
local bobberPullFrac = 0
local bobberIsBiting = false
local bobberBiteRarity = "Common"
local bobberLastRipple = 0

-- Full-Body 15-Joint Procedural R15/R6 Fishing Rig Animator (supports BOTH Motor6D AND modern R15 AnimationConstraint joints!):
type RigJoint = Motor6D | AnimationConstraint

type RigMotorMap = {
	root: RigJoint?,
	rShoulder: RigJoint?,
	rElbow: RigJoint?,
	rWrist: RigJoint?,
	lShoulder: RigJoint?,
	lElbow: RigJoint?,
	lWrist: RigJoint?,
	waist: RigJoint?,
	neck: RigJoint?,
	lHip: RigJoint?,
	lKnee: RigJoint?,
	lAnkle: RigJoint?,
	rHip: RigJoint?,
	rKnee: RigJoint?,
	rAnkle: RigJoint?,
	isR6: boolean,
}

type RigPoseAngles = {
	rootY: number,
	rootZ: number,
	rootPitch: number,
	rootYaw: number,
	rootRoll: number,
	rPitch: number,
	rYaw: number,
	rRoll: number,
	rElbow: number,
	rWrist: number,
	lPitch: number,
	lYaw: number,
	lRoll: number,
	lElbow: number,
	lWrist: number,
	waistPitch: number,
	waistYaw: number,
	waistRoll: number,
	neckPitch: number,
	neckYaw: number,
	lHipPitch: number,
	lHipRoll: number,
	lKnee: number,
	lAnkle: number,
	rHipPitch: number,
	rHipRoll: number,
	rKnee: number,
	rAnkle: number,
}

type FishingRigState = {
	character: Model,
	motors: RigMotorMap,
	phase: "None" | "Cast" | "Hold" | "Biting" | "Land",
	castStyle: "Classic" | "Power" | "Prismatic",
	rodId: string?,
	phaseStart: number,
	yankImpulse: number,
	crankPhase: number,
	curPose: RigPoseAngles,
	celebrateRarity: string,
	bobber: Model?,
	bobberRoot: Part?,
	line: Beam?,
	cometTrail: Trail?,
	cometSparks: ParticleEmitter?,
	landPos: Vector3,
	pullFrac: number,
	isBiting: boolean,
	biteRarity: string,
	castStartTime: number,
	castStartPos: Vector3,
	released: boolean?,
	landed: boolean?,
}

local function makeZeroPose(): RigPoseAngles
	return {
		rootY = 0, rootZ = 0, rootPitch = 0, rootYaw = 0, rootRoll = 0,
		rPitch = 0, rYaw = 0, rRoll = 0, rElbow = 0, rWrist = 0,
		lPitch = 0, lYaw = 0, lRoll = 0, lElbow = 0, lWrist = 0,
		waistPitch = 0, waistYaw = 0, waistRoll = 0,
		neckPitch = 0, neckYaw = 0,
		lHipPitch = 0, lHipRoll = 0, lKnee = 0, lAnkle = 0,
		rHipPitch = 0, rHipRoll = 0, rKnee = 0, rAnkle = 0,
	}
end

local localRigState: FishingRigState? = nil
local remoteFishers: { [number]: FishingRigState } = {}
local rigAnimConn: RBXScriptConnection? = nil
local rigBobberConn: RBXScriptConnection? = nil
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

local function findRigJoint(parent: Instance?, name: string): RigJoint?
	if not parent then
		return nil
	end
	local j = parent:FindFirstChild(name)
	if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
		return j :: RigJoint
	end
	return nil
end

local function captureRigMotors(char: Model?): RigMotorMap?
	if not char then
		return nil
	end
	local rua = char:FindFirstChild("RightUpperArm")
	if rua then
		local rs = findRigJoint(rua, "RightShoulder")
		if rs then
			return {
				root = findRigJoint(char:FindFirstChild("LowerTorso"), "Root"),
				rShoulder = rs,
				rElbow = findRigJoint(char:FindFirstChild("RightLowerArm"), "RightElbow"),
				rWrist = findRigJoint(char:FindFirstChild("RightHand"), "RightWrist"),
				lShoulder = findRigJoint(char:FindFirstChild("LeftUpperArm"), "LeftShoulder"),
				lElbow = findRigJoint(char:FindFirstChild("LeftLowerArm"), "LeftElbow"),
				lWrist = findRigJoint(char:FindFirstChild("LeftHand"), "LeftWrist"),
				waist = findRigJoint(char:FindFirstChild("UpperTorso"), "Waist"),
				neck = findRigJoint(char:FindFirstChild("Head"), "Neck"),
				lHip = findRigJoint(char:FindFirstChild("LeftUpperLeg"), "LeftHip"),
				lKnee = findRigJoint(char:FindFirstChild("LeftLowerLeg"), "LeftKnee"),
				lAnkle = findRigJoint(char:FindFirstChild("LeftFoot"), "LeftAnkle"),
				rHip = findRigJoint(char:FindFirstChild("RightUpperLeg"), "RightHip"),
				rKnee = findRigJoint(char:FindFirstChild("RightLowerLeg"), "RightKnee"),
				rAnkle = findRigJoint(char:FindFirstChild("RightFoot"), "RightAnkle"),
				isR6 = false,
			}
		end
	end
	local torso = char:FindFirstChild("Torso")
	if torso then
		local rs = findRigJoint(torso, "Right Shoulder")
		if rs then
			local rj = findRigJoint(char:FindFirstChild("HumanoidRootPart"), "RootJoint")
			return {
				root = rj,
				rShoulder = rs,
				rElbow = nil,
				rWrist = nil,
				lShoulder = findRigJoint(torso, "Left Shoulder"),
				lElbow = nil,
				lWrist = nil,
				waist = rj,
				neck = findRigJoint(torso, "Neck"),
				lHip = findRigJoint(torso, "Left Hip"),
				lKnee = nil,
				lAnkle = nil,
				rHip = findRigJoint(torso, "Right Hip"),
				rKnee = nil,
				rAnkle = nil,
				isR6 = true,
			}
		end
	end
	return nil
end

local function restoreRigMotors(m: RigMotorMap)
	local idCF = CFrame.new()
	if m.root and m.root.Parent then m.root.Transform = idCF end
	if m.rShoulder and m.rShoulder.Parent then m.rShoulder.Transform = idCF end
	if m.rElbow and m.rElbow.Parent then m.rElbow.Transform = idCF end
	if m.rWrist and m.rWrist.Parent then m.rWrist.Transform = idCF end
	if m.lShoulder and m.lShoulder.Parent then m.lShoulder.Transform = idCF end
	if m.lElbow and m.lElbow.Parent then m.lElbow.Transform = idCF end
	if m.lWrist and m.lWrist.Parent then m.lWrist.Transform = idCF end
	if m.waist and m.waist.Parent then m.waist.Transform = idCF end
	if m.neck and m.neck.Parent then m.neck.Transform = idCF end
	if m.lHip and m.lHip.Parent then m.lHip.Transform = idCF end
	if m.lKnee and m.lKnee.Parent then m.lKnee.Transform = idCF end
	if m.lAnkle and m.lAnkle.Parent then m.lAnkle.Transform = idCF end
	if m.rHip and m.rHip.Parent then m.rHip.Transform = idCF end
	if m.rKnee and m.rKnee.Parent then m.rKnee.Transform = idCF end
	if m.rAnkle and m.rAnkle.Parent then m.rAnkle.Transform = idCF end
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

-- Tier 4 (PrismaticIndexRod) Left-Hand Arcane Channeling Aura while reeling & celebrating high-tier catches!
local function clearPrismaticPalmAura(char: Model?)
	if not char then
		return
	end
	local lh = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	if not lh then
		return
	end
	for _, n in ipairs({ "PrismaticPalmAura", "PrismaticPalmLight" }) do
		local old = lh:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
end

local function attachPrismaticPalmAura(char: Model?)
	clearPrismaticPalmAura(char)
	if not char then
		return
	end
	local lh = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	if not (lh and lh:IsA("BasePart")) then
		return
	end
	local em = Instance.new("ParticleEmitter")
	em.Name = "PrismaticPalmAura"
	em.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 244, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(224, 132, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 228, 92)),
	})
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34),
		NumberSequenceKeypoint.new(0.6, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	em.Lifetime = NumberRange.new(0.32, 0.62)
	em.Rate = 24
	em.Speed = NumberRange.new(1.5, 4.2)
	em.SpreadAngle = Vector2.new(180, 180)
	em.LightEmission = 1
	em.Parent = lh

	local pl = Instance.new("PointLight")
	pl.Name = "PrismaticPalmLight"
	pl.Color = Color3.fromRGB(118, 240, 255)
	pl.Brightness = 1.8
	pl.Range = 10
	pl.Parent = lh
	CollectionService:AddTag(pl, "PrismaticRodLight")
end

-- Luminous Dual-Hand Rainbow Ribbons sweeping off BOTH LeftHand & RodTip during Tier 4 catch flourishes!
local function flashDualHandPrismaticTrails(char: Model?, duration: number?)
	if not char then
		return
	end
	flashRodThrowTrail(char)
	local lh = char:FindFirstChild("LeftHand") or char:FindFirstChild("Left Arm")
	if not (lh and lh:IsA("BasePart")) then
		return
	end
	local dur = duration or 0.95
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.42, 0)
	a0.Parent = lh
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.42, 0)
	a1.Parent = lh
	local tr = Instance.new("Trail")
	tr.Name = "PrismaticHandTrail"
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 244, 255)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(224, 132, 255)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(128, 252, 214)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 228, 92)),
	})
	tr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	tr.Lifetime = 0.44
	tr.LightEmission = 1
	tr.Parent = lh

	task.delay(dur, function()
		if tr.Parent then tr.Enabled = false end
	end)
	task.delay(dur + 0.52, function()
		if tr.Parent then tr:Destroy() end
		if a0.Parent then a0:Destroy() end
		if a1.Parent then a1:Destroy() end
	end)
end

-- Signature shimmering crystalline bell arpeggio for Tier 4 (PrismaticIndexRod) high-tier catches!
local function playPrismaticChime(rarity: string)
	if isMuted then
		return
	end
	local pitches = if rarity == "Mythic"
		then { 1.45, 1.72, 2.05, 2.38 }
		elseif rarity == "Legendary" then { 1.42, 1.75, 2.12 }
		elseif rarity == "Epic" then { 1.38, 1.72, 2.04 }
		else { 1.35, 1.68 }
	for i, pitch in ipairs(pitches) do
		task.delay((i - 1) * 0.085, function()
			pcall(function()
				local s = Instance.new("Sound")
				s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
				s.Volume = 0.28
				s.PlaybackSpeed = pitch
				s.Parent = SoundService
				s:Play()
				task.delay(0.8, function()
					if s.Parent then s:Destroy() end
				end)
			end)
		end)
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
		clearPrismaticPalmAura(rig.character)
		return false
	end

	local now = os.clock()
	local elapsed = now - rig.phaseStart
	local safeDt = math.min(dt, 0.05)
	rig.yankImpulse = math.max(0, rig.yankImpulse - safeDt * 5.2)

	local isPrism = (rig.rodId == "PrismaticIndexRod" or rig.castStyle == "Prismatic")

	-- Target joint angles (degrees) & root offsets (studs) for full-body choreography!
	local tRootY, tRootZ, tRootPitch, tRootYaw, tRootRoll = 0, 0, 0, 0, 0
	local tRPitch, tRYaw, tRRoll, tRElbow, tRWrist = 0, 0, 0, 0, 0
	local tLPitch, tLYaw, tLRoll, tLElbow, tLWrist = 0, 0, 0, 0, 0
	local tWaistPitch, tWaistYaw, tWaistRoll = 0, 0, 0
	local tNeckPitch, tNeckYaw = 0, 0
	local tLHipPitch, tLHipRoll, tLKnee, tLAnkle = 0, 0, 0, 0
	local tRHipPitch, tRHipRoll, tRKnee, tRAnkle = 0, 0, 0, 0
	local blendRate = 20

	-- Walk-safe & seat-safe check: only drive LowerTorso.Root + legs when standing still and unseated!
	local hum = rig.character:FindFirstChildOfClass("Humanoid")
	local allowLowerBody = (hum == nil) or (not hum.Sit and hum.MoveDirection.Magnitude < 0.15)

	if rig.phase == "Cast" then
		-- Choreographed Full-Body Athletic Rod Throw (Back-Foot Coil -> Explosive Forward Lunge / Tier 4 Hop-Twist -> Cushioned Recovery)!
		local style = rig.castStyle or "Classic"
		blendRate = 28
		if elapsed < 0.16 then
			-- Stage 1: Full-body back-foot weight coil, knee drop & open hip load!
			local f = math.sin((elapsed / 0.16) * math.pi * 0.5)
			if style == "Prismatic" then
				-- Tier 4 Signature: Deep 45-deg side-coiled celestial wind-up!
				tRootY = -0.42 * f
				tRootZ = 0.58 * f
				tRootPitch = -16 * f
				tRootYaw = 44 * f
				tRootRoll = 10 * f
				tLHipPitch = 28 * f; tLHipRoll = -8 * f; tLKnee = -26 * f; tLAnkle = 14 * f
				tRHipPitch = -24 * f; tRHipRoll = 10 * f; tRKnee = -42 * f; tRAnkle = 20 * f

				tRPitch = 138 * f
				tRYaw = -32 * f
				tRRoll = 40 * f
				tRElbow = 50 * f
				tRWrist = 30 * f
				tLPitch = 66 * f
				tLYaw = -14 * f
				tLRoll = -28 * f
				tLElbow = 36 * f
				tWaistYaw = 42 * f
				tWaistPitch = -16 * f
				tNeckPitch = 18 * f
				tNeckYaw = -16 * f
			elseif style == "Power" then
				-- Heavy athletic two-hand overhead power coil
				tRootY = -0.38 * f
				tRootZ = 0.54 * f
				tRootPitch = -15 * f
				tRootYaw = 32 * f
				tRootRoll = 8 * f
				tLHipPitch = 26 * f; tLHipRoll = -6 * f; tLKnee = -24 * f; tLAnkle = 12 * f
				tRHipPitch = -22 * f; tRHipRoll = 8 * f; tRKnee = -38 * f; tRAnkle = 18 * f

				tRPitch = 152 * f
				tRElbow = 54 * f
				tRWrist = 28 * f
				tLPitch = 86 * f
				tLYaw = 22 * f
				tLElbow = 42 * f
				tWaistYaw = 30 * f
				tWaistPitch = -15 * f
				tNeckPitch = 16 * f
			else
				-- Crisp athletic pier overhead coil
				tRootY = -0.30 * f
				tRootZ = 0.44 * f
				tRootPitch = -12 * f
				tRootYaw = 28 * f
				tRootRoll = 6 * f
				tLHipPitch = 22 * f; tLHipRoll = -5 * f; tLKnee = -20 * f; tLAnkle = 10 * f
				tRHipPitch = -18 * f; tRHipRoll = 6 * f; tRKnee = -34 * f; tRAnkle = 16 * f

				tRPitch = 142 * f
				tRElbow = 48 * f
				tRWrist = 26 * f
				tLPitch = 48 * f
				tLElbow = 30 * f
				tWaistYaw = 28 * f
				tWaistPitch = -12 * f
				tNeckPitch = 14 * f
			end
		elseif elapsed < 0.30 then
			-- Stage 2: Explosive forward body lunge & hip snap (Tier 4 performs a buoyant Celestial Hop-Twist Whip!)
			local f = (elapsed - 0.16) / 0.14
			local ease = 1 - (1 - f) ^ 3
			local startPitch = if style == "Power" then 152 elseif style == "Prismatic" then 138 else 142
			local startYaw = if style == "Prismatic" then 42 elseif style == "Power" then 30 else 28
			local startLPitch = if style == "Power" then 86 elseif style == "Prismatic" then 66 else 48

			if style == "Prismatic" then
				-- Tier 4 Celestial Hop-Twist Whip: launches +0.58 studs off the deck while twisting hips through 74 deg!
				local hopArc = math.sin(f * math.pi)
				tRootY = -0.42 * (1 - ease) + hopArc * 0.58
				tRootZ = 0.58 - 1.18 * ease
				tRootPitch = -16 + 34 * ease
				tRootYaw = 44 - 74 * ease
				tRootRoll = 10 - 22 * ease
				tLHipPitch = 28 + 14 * ease; tLKnee = -26 - 24 * hopArc; tLAnkle = -14 * hopArc
				tRHipPitch = -24 - 16 * ease; tRKnee = -42 + 12 * ease; tRAnkle = -22 * ease
			else
				-- Classic & Power: Grounded athletic forward lunge pouring full body momentum into the rod!
				local lungeZ = if style == "Power" then 0.68 else 0.56
				tRootY = -0.34 + 0.14 * math.sin(f * math.pi) + 0.12 * ease
				tRootZ = 0.48 - (0.48 + lungeZ) * ease
				tRootPitch = -13 + 31 * ease
				tRootYaw = startYaw - (startYaw + 26) * ease
				tRootRoll = 7 - 15 * ease
				tLHipPitch = 24 + 14 * ease; tLHipRoll = -6; tLKnee = -22 - 22 * ease; tLAnkle = 16 * ease
				tRHipPitch = -20 - 16 * ease; tRHipRoll = 6; tRKnee = -36 + 22 * ease; tRAnkle = -20 * ease
			end

			tRPitch = startPitch - (startPitch - 32) * ease
			tRYaw = if style == "Prismatic" then (-32 + 56 * ease) else 0
			tRRoll = if style == "Prismatic" then (40 - 68 * ease) else 0
			tRElbow = 48 * (1 - ease) + 8 * ease
			tRWrist = 28 - 70 * ease
			tLPitch = startLPitch - (startLPitch + 18) * ease
			tLElbow = 34 * (1 - ease) + 18 * ease
			tWaistYaw = startYaw - (startYaw + 24) * ease
			tWaistPitch = -14 + 28 * ease
			tNeckPitch = 14 - 22 * ease
		elseif elapsed < 0.56 then
			-- Stage 3: Cushioned knee-absorption recovery gliding smoothly back upright into fishing Hold!
			local f = (elapsed - 0.30) / 0.26
			local bounce = math.sin(f * math.pi) * 7
			local absorbDip = -math.sin(f * math.pi) * (if style == "Prismatic" then 0.24 else 0.16)
			tRootY = absorbDip
			tRootZ = -0.58 * (1 - f)
			tRootPitch = 18 * (1 - f)
			tRootYaw = -26 * (1 - f)
			tRootRoll = -8 * (1 - f)
			tLHipPitch = 36 * (1 - f); tLKnee = (-42 + absorbDip * 80) * (1 - f); tLAnkle = 14 * (1 - f)
			tRHipPitch = -34 * (1 - f); tRKnee = (-14 + absorbDip * 80) * (1 - f); tRAnkle = -18 * (1 - f)

			tRPitch = 32 + 28 * f + bounce
			tRYaw = if style == "Prismatic" then (24 * (1 - f)) else 0
			tRRoll = if style == "Prismatic" then (-28 * (1 - f)) else 0
			tRElbow = 8 + 10 * f
			tRWrist = -42 * (1 - f)
			tLPitch = -18 + 60 * f
			tLYaw = 28 * f
			tLElbow = 18 + 34 * f
			tWaistYaw = -24 * (1 - f)
			tWaistPitch = 14 * (1 - f)
			tNeckPitch = -8
		else
			rig.phase = "Hold"
			rig.phaseStart = now
			tRPitch = 60
			tRElbow = 18
			tLPitch = 42
			tLYaw = 28
			tLElbow = 52
			tNeckPitch = -8
		end
	elseif rig.phase == "Hold" then
		-- Living balanced two-hand fishing hold: subtle knee softness & breathing weight shift!
		blendRate = 12
		local sway = math.sin(now * 2.3)
		tRootY = -0.06 + sway * 0.03
		tRootYaw = 8 + sway * 2.5
		tLHipPitch = 8; tLKnee = -12; tLAnkle = 6
		tRHipPitch = -6; tRKnee = -10; tRAnkle = 5

		tRPitch = 60 + sway * 4.5
		tRElbow = 18 + sway * 2.5
		tRWrist = sway * 3
		tLPitch = 42 - sway * 2.5
		tLYaw = 28
		tLElbow = 52 + sway * 3
		tWaistYaw = sway * 3
		tNeckPitch = -8 + sway * 2
	elseif rig.phase == "Biting" then
		-- Tug-of-war body brace leaning back against the hooked fish + circular left-arm cranking / Tier 4 Palm Channeling!
		blendRate = 24
		rig.crankPhase += safeDt * (9.5 + rig.yankImpulse * 18.0)
		local struggle = math.sin(now * 22) * 5.5

		tRootY = -0.24 - rig.yankImpulse * 0.12
		tRootZ = 0.30 + rig.yankImpulse * 0.26
		tRootPitch = -11 - rig.yankImpulse * 9
		tRootYaw = 10 + rig.yankImpulse * 10
		tLHipPitch = 24 + rig.yankImpulse * 8; tLHipRoll = -7; tLKnee = -34 - rig.yankImpulse * 10; tLAnkle = 16
		tRHipPitch = -18 - rig.yankImpulse * 6; tRHipRoll = 7; tRKnee = -30 - rig.yankImpulse * 8; tRAnkle = 16

		tRPitch = 62 + struggle + rig.yankImpulse * 46
		tRRoll = math.cos(now * 19) * 5.5 + (if isPrism then 10 else 0)
		tRElbow = 22 + rig.yankImpulse * 34
		tRWrist = -12 + rig.yankImpulse * 26
		tWaistYaw = math.sin(now * 16) * 4.5 + rig.yankImpulse * 14
		tWaistPitch = -8 - rig.yankImpulse * 13
		tNeckPitch = -6 + rig.yankImpulse * 12

		if isPrism then
			-- Tier 4 PrismaticIndexRod: Left hand extends boldly forward palm-out channeling prismatic energy!
			local pulse = math.sin(now * 8.5)
			tLPitch = 88 + pulse * 6 + rig.yankImpulse * 10
			tLYaw = -8 + math.cos(now * 6.5) * 6
			tLRoll = -14 - pulse * 5
			tLElbow = 16 + rig.yankImpulse * 8
			tLWrist = -30 + pulse * 8
		else
			-- Standard Rods: Visible circular left-arm cranking right in front of the reel seat!
			local c = rig.crankPhase
			tLPitch = 46 + math.sin(c) * 24 + rig.yankImpulse * 10
			tLYaw = 32 + math.cos(c) * 14
			tLRoll = 6 + math.sin(c) * 8
			tLElbow = 58 + math.cos(c) * 26
			tLWrist = math.sin(c) * 22
		end
	elseif rig.phase == "Land" then
		local rar = rig.celebrateRarity
		local isRarePlus = RarityConfig.RareOrBetter[rar] == true
		local holdEnd = if rar == "Mythic" then 1.98
			elseif rar == "Legendary" then 1.62
			elseif rar == "Epic" then 1.32
			elseif rar == "Rare" then 1.02
			elseif rar == "Uncommon" then 0.72
			else 0.50

		if elapsed >= holdEnd then
			restoreRigMotors(m)
			clearPrismaticPalmAura(rig.character)
			return false
		end

		local fadeOutStart = holdEnd - 0.18
		local fadeMult = if elapsed > fadeOutStart then math.clamp((holdEnd - elapsed) / 0.18, 0, 1) else 1
		blendRate = 22

		-- Full-body crouch-to-victory hop on Rare / Epic / Legendary / Mythic celebrations!
		if isRarePlus then
			local hopStart = if rar == "Rare" then 0.08 else 0.22
			local hopDur = if rar == "Mythic" then 0.55 elseif rar == "Legendary" then 0.48 elseif rar == "Epic" then 0.44 else 0.36
			local hopPeak = if rar == "Mythic" then 0.95 elseif rar == "Legendary" then 0.85 elseif rar == "Epic" then 0.72 else 0.48
			if elapsed < hopStart then
				local c = elapsed / hopStart
				tRootY = -0.34 * c
				tLHipPitch = 20 * c; tLKnee = -38 * c; tLAnkle = 18 * c
				tRHipPitch = 20 * c; tRKnee = -38 * c; tRAnkle = 18 * c
			elseif elapsed < hopStart + hopDur then
				local h = (elapsed - hopStart) / hopDur
				local arc = math.sin(h * math.pi)
				tRootY = arc * hopPeak
				tLHipPitch = -14 * arc; tLKnee = -32 * arc; tLAnkle = -18 * arc
				tRHipPitch = -14 * arc; tRKnee = -32 * arc; tRAnkle = -18 * arc
			else
				local landBounce = math.max(0, 1 - (elapsed - (hopStart + hopDur)) / 0.22)
				tRootY = -0.18 * math.sin(landBounce * math.pi)
				tLHipPitch = 10 * landBounce; tLKnee = -18 * landBounce
				tRHipPitch = 10 * landBounce; tRKnee = -18 * landBounce
			end
		end

		if isPrism and isRarePlus then
			-- === EXCLUSIVE TIER 4 (PRISMATIC INDEX ROD) CATCH CHOREOGRAPHY! ===
			if rar == "Rare" then
				-- Tier 4 Rare: Prismatic Wrist-Flourish + Left-Arm Horizontal Energy Sweep!
				local u = math.clamp(elapsed / 0.78, 0, 1)
				local sweep = math.sin(u * math.pi * 0.5)
				tRPitch = 138
				tRRoll = -22 + 58 * sweep
				tRElbow = 20
				tRWrist = math.sin(u * math.pi * 2.5) * 42
				tLPitch = 96
				tLYaw = 24 - 58 * sweep
				tLRoll = 16 - 58 * sweep
				tLElbow = 18
				tLWrist = -24
				tWaistYaw = 18 - 34 * sweep
				tWaistPitch = -10
				tNeckPitch = 16
			elseif rar == "Epic" then
				-- Tier 4 Epic: Signature "PRISM NOVA SALUTE" (Crossed X-Charge -> Explosive Wide Rainbow Arc Slash!)
				if elapsed < 0.28 then
					local f = elapsed / 0.28
					tRPitch = 82 * f + 30
					tRYaw = -42 * f
					tRRoll = -18 * f
					tRElbow = 74 * f
					tLPitch = 82 * f + 24
					tLYaw = 42 * f
					tLRoll = 18 * f
					tLElbow = 74 * f
					tWaistPitch = 12 * f
					tWaistYaw = 20 * f
					tNeckPitch = -10 * f
				else
					local u = math.clamp((elapsed - 0.28) / 0.78, 0, 1)
					local ease = 1 - (1 - u) ^ 3
					local pulse = math.sin(elapsed * 12) * 5
					tRPitch = 152 + pulse
					tRYaw = -42 + 74 * ease
					tRRoll = -22 + 70 * ease
					tRElbow = 74 * (1 - ease) + 14 * ease
					tRWrist = -28 * ease
					tLPitch = 136 - pulse
					tLYaw = 42 - 76 * ease
					tLRoll = 18 - 68 * ease
					tLElbow = 74 * (1 - ease) + 14 * ease
					tLWrist = -28 * ease
					tWaistYaw = 22 - 42 * ease
					tWaistPitch = -16 * ease
					tNeckPitch = 24 * ease
				end
			else
				-- Tier 4 Legendary & Mythic: "CELESTIAL PRISM SOVEREIGN" (Coil -> Twin-Arc Conductor Ascension!)
				if elapsed < 0.26 then
					local f = elapsed / 0.26
					tRPitch = 78
					tRYaw = -44 * f
					tRElbow = 78 * f
					tLPitch = 78
					tLYaw = 44 * f
					tLElbow = 78 * f
					tWaistPitch = 16 * f
					tNeckPitch = -14 * f
				else
					local u = math.clamp((elapsed - 0.26) / 1.15, 0, 1)
					local ease = 1 - (1 - u) ^ 3
					local sway = math.sin(elapsed * 7.5) * 8
					local wave = math.sin(elapsed * 13) * 6
					tRPitch = 164 + wave
					tRYaw = -30 + 52 * ease
					tRRoll = 36 + sway * 0.6
					tRElbow = 16
					tRWrist = -24 + wave
					tLPitch = 160 - wave
					tLYaw = 30 - 52 * ease
					tLRoll = -36 + sway * 0.6
					tLElbow = 16
					tLWrist = -24 - wave
					tWaistYaw = sway
					tWaistPitch = -18 * ease
					tNeckPitch = 26 * ease
				end
			end
		elseif rar == "Mythic" then
			-- Standard Mythic: Sovereign Ascension (Low coil -> Explosive skyward salute!)
			if elapsed < 0.24 then
				local f = elapsed / 0.24
				tRPitch = 68
				tRElbow = 62 * f
				tLPitch = 68
				tLElbow = 62 * f
				tWaistPitch = 14 * f
				tNeckPitch = -10 * f
			else
				local sway = math.sin(elapsed * 7.2) * 7
				local cheer = math.sin(elapsed * 14) * 6
				tRPitch = 164 + cheer
				tRRoll = 30 + sway * 0.4
				tRElbow = 18
				tLPitch = 160 - cheer
				tLRoll = -30 + sway * 0.4
				tLElbow = 18
				tWaistYaw = sway
				tWaistPitch = -16
				tNeckPitch = 24
			end
		elseif rar == "Legendary" then
			-- Standard Legendary: Heroic Golden Trophy Hoist!
			local sway = math.sin(elapsed * 7.5) * 6
			local cheer = math.sin(elapsed * 14) * 5
			tRPitch = 156 + cheer
			tRRoll = 26 + sway * 0.4
			tRElbow = 22
			tLPitch = 152 - cheer
			tLRoll = -26 + sway * 0.4
			tLElbow = 22
			tWaistYaw = sway
			tWaistPitch = -14
			tNeckPitch = 22
		elseif rar == "Epic" then
			-- Standard Epic: Signature "VIOLET POWER FLEX" (Distinct from Rare! X-Cross -> Wide 90-deg Champion Flex!)
			if elapsed < 0.24 then
				local f = elapsed / 0.24
				tRPitch = 92
				tRYaw = -34 * f
				tRElbow = 64 * f
				tLPitch = 92
				tLYaw = 34 * f
				tLElbow = 64 * f
				tWaistPitch = 10 * f
			else
				local pump = math.sin(elapsed * 15) * 9
				tRPitch = 116 + pump
				tRRoll = 44
				tRElbow = 86 + pump * 0.5
				tLPitch = 116 - pump
				tLRoll = -44
				tLElbow = 86 - pump * 0.5
				tWaistPitch = -14
				tWaistYaw = math.sin(elapsed * 8) * 6
				tNeckPitch = 22
			end
		elseif rar == "Rare" then
			-- Standard Rare: "SAPPHIRE SALUTE" (Diagonal rod raise + proud left-hand chest salute!)
			local cheer = math.sin(elapsed * 12) * 6
			tRPitch = 132 + cheer
			tRRoll = 24
			tRElbow = 18
			tLPitch = 52
			tLYaw = 36
			tLElbow = 78
			tWaistPitch = -10
			tWaistYaw = -12
			tNeckPitch = 18
		elseif rar == "Uncommon" then
			-- Uncommon: Snappy rod lift + crisp left-arm fist pump!
			local pump = math.sin(elapsed * 16) * 8
			tRPitch = 114
			tRElbow = 20
			tLPitch = 108 + pump
			tLRoll = -14
			tLElbow = 62
			tWaistPitch = -7
			tNeckPitch = 10
		else
			-- Common: Snappy single-arm upward flick + quick nod!
			tRPitch = 106
			tRElbow = 22
			tLPitch = 26
			tLElbow = 26
			tWaistPitch = -5
			tNeckPitch = 6
		end

		tRootY *= fadeMult; tRootZ *= fadeMult; tRootPitch *= fadeMult; tRootYaw *= fadeMult; tRootRoll *= fadeMult
		tLHipPitch *= fadeMult; tLHipRoll *= fadeMult; tLKnee *= fadeMult; tLAnkle *= fadeMult
		tRHipPitch *= fadeMult; tRHipRoll *= fadeMult; tRKnee *= fadeMult; tRAnkle *= fadeMult
		tRPitch *= fadeMult; tRYaw *= fadeMult; tRRoll *= fadeMult; tRElbow *= fadeMult; tRWrist *= fadeMult
		tLPitch *= fadeMult; tLYaw *= fadeMult; tLRoll *= fadeMult; tLElbow *= fadeMult; tLWrist *= fadeMult
		tWaistPitch *= fadeMult; tWaistYaw *= fadeMult; tWaistRoll *= fadeMult
		tNeckPitch *= fadeMult; tNeckYaw *= fadeMult
	else
		restoreRigMotors(m)
		clearPrismaticPalmAura(rig.character)
		return false
	end

	-- Walk-safe & seat-safe fade: zero lower-body targets when player is walking or seated in a boat!
	if not allowLowerBody then
		tRootY, tRootZ, tRootPitch, tRootYaw, tRootRoll = 0, 0, 0, 0, 0
		tLHipPitch, tLHipRoll, tLKnee, tLAnkle = 0, 0, 0, 0
		tRHipPitch, tRHipRoll, tRKnee, tRAnkle = 0, 0, 0, 0
	end

	-- Smooth exponential joint blending across all 15 joints (zero snapping across transitions!)
	local alpha = 1 - math.exp(-safeDt * blendRate)
	local p = rig.curPose
	p.rootY += (tRootY - p.rootY) * alpha
	p.rootZ += (tRootZ - p.rootZ) * alpha
	p.rootPitch += (tRootPitch - p.rootPitch) * alpha
	p.rootYaw += (tRootYaw - p.rootYaw) * alpha
	p.rootRoll += (tRootRoll - p.rootRoll) * alpha
	p.rPitch += (tRPitch - p.rPitch) * alpha
	p.rYaw += (tRYaw - p.rYaw) * alpha
	p.rRoll += (tRRoll - p.rRoll) * alpha
	p.rElbow += (tRElbow - p.rElbow) * alpha
	p.rWrist += (tRWrist - p.rWrist) * alpha
	p.lPitch += (tLPitch - p.lPitch) * alpha
	p.lYaw += (tLYaw - p.lYaw) * alpha
	p.lRoll += (tLRoll - p.lRoll) * alpha
	p.lElbow += (tLElbow - p.lElbow) * alpha
	p.lWrist += (tLWrist - p.lWrist) * alpha
	p.waistPitch += (tWaistPitch - p.waistPitch) * alpha
	p.waistYaw += (tWaistYaw - p.waistYaw) * alpha
	p.waistRoll += (tWaistRoll - p.waistRoll) * alpha
	p.neckPitch += (tNeckPitch - p.neckPitch) * alpha
	p.neckYaw += (tNeckYaw - p.neckYaw) * alpha
	p.lHipPitch += (tLHipPitch - p.lHipPitch) * alpha
	p.lHipRoll += (tLHipRoll - p.lHipRoll) * alpha
	p.lKnee += (tLKnee - p.lKnee) * alpha
	p.lAnkle += (tLAnkle - p.lAnkle) * alpha
	p.rHipPitch += (tRHipPitch - p.rHipPitch) * alpha
	p.rHipRoll += (tRHipRoll - p.rHipRoll) * alpha
	p.rKnee += (tRKnee - p.rKnee) * alpha
	p.rAnkle += (tRAnkle - p.rAnkle) * alpha

	if m.isR6 then
		if m.root and m.root.Parent and allowLowerBody then
			m.root.Transform = CFrame.new(0, p.rootZ, p.rootY) * CFrame.Angles(math.rad(p.waistPitch + p.rootPitch), 0, math.rad(p.waistYaw + p.rootYaw))
		elseif m.waist and m.waist.Parent then
			m.waist.Transform = CFrame.Angles(math.rad(p.waistPitch), 0, math.rad(p.waistYaw))
		end
		if m.rShoulder and m.rShoulder.Parent then
			m.rShoulder.Transform = CFrame.Angles(0, math.rad(p.rYaw), math.rad(p.rPitch))
		end
		if m.lShoulder and m.lShoulder.Parent then
			m.lShoulder.Transform = CFrame.Angles(0, math.rad(-p.lYaw), math.rad(-p.lPitch))
		end
		if m.neck and m.neck.Parent then
			m.neck.Transform = CFrame.Angles(math.rad(-p.neckPitch), 0, math.rad(p.neckYaw))
		end
		if allowLowerBody then
			if m.lHip and m.lHip.Parent then
				m.lHip.Transform = CFrame.Angles(0, 0, math.rad(-p.lHipPitch))
			end
			if m.rHip and m.rHip.Parent then
				m.rHip.Transform = CFrame.Angles(0, 0, math.rad(p.rHipPitch))
			end
		end
	else
		if m.root and m.root.Parent and allowLowerBody then
			m.root.Transform = CFrame.new(0, p.rootY, p.rootZ) * CFrame.Angles(math.rad(p.rootPitch), math.rad(p.rootYaw), math.rad(p.rootRoll))
		end
		if m.rShoulder and m.rShoulder.Parent then
			m.rShoulder.Transform = CFrame.Angles(math.rad(p.rPitch), math.rad(p.rYaw), math.rad(p.rRoll))
		end
		if m.rElbow and m.rElbow.Parent then
			m.rElbow.Transform = CFrame.Angles(math.rad(p.rElbow), 0, 0)
		end
		if m.rWrist and m.rWrist.Parent then
			m.rWrist.Transform = CFrame.Angles(math.rad(p.rWrist), 0, 0)
		end
		if m.lShoulder and m.lShoulder.Parent then
			m.lShoulder.Transform = CFrame.Angles(math.rad(p.lPitch), math.rad(p.lYaw), math.rad(p.lRoll))
		end
		if m.lElbow and m.lElbow.Parent then
			m.lElbow.Transform = CFrame.Angles(math.rad(p.lElbow), 0, 0)
		end
		if m.lWrist and m.lWrist.Parent then
			m.lWrist.Transform = CFrame.Angles(math.rad(p.lWrist), 0, 0)
		end
		if m.waist and m.waist.Parent then
			m.waist.Transform = CFrame.Angles(math.rad(p.waistPitch), math.rad(p.waistYaw), math.rad(p.waistRoll))
		end
		if m.neck and m.neck.Parent then
			m.neck.Transform = CFrame.Angles(math.rad(p.neckPitch), math.rad(p.neckYaw), 0)
		end
		if allowLowerBody then
			if m.lHip and m.lHip.Parent then
				m.lHip.Transform = CFrame.Angles(math.rad(p.lHipPitch), 0, math.rad(p.lHipRoll))
			end
			if m.lKnee and m.lKnee.Parent then
				m.lKnee.Transform = CFrame.Angles(math.rad(p.lKnee), 0, 0)
			end
			if m.lAnkle and m.lAnkle.Parent then
				m.lAnkle.Transform = CFrame.Angles(math.rad(p.lAnkle), 0, 0)
			end
			if m.rHip and m.rHip.Parent then
				m.rHip.Transform = CFrame.Angles(math.rad(p.rHipPitch), 0, math.rad(p.rHipRoll))
			end
			if m.rKnee and m.rKnee.Parent then
				m.rKnee.Transform = CFrame.Angles(math.rad(p.rKnee), 0, 0)
			end
			if m.rAnkle and m.rAnkle.Parent then
				m.rAnkle.Transform = CFrame.Angles(math.rad(p.rAnkle), 0, 0)
			end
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
	clearPrismaticPalmAura(rf.character)
	if rf.line then rf.line:Destroy() end
	if rf.bobber then rf.bobber:Destroy() end
	remoteFishers[userId] = nil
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

local function ensureRigAnimLoop()
	-- Run Motor6D.Transform overrides on RunService.Stepped (after Animator!) so R15 ToolNone never fights our arm poses!
	if not rigAnimConn then
		rigAnimConn = RunService.Stepped:Connect(function(_, dt)
			local anyActive = false
			if localRigState then
				if stepFishingRig(localRigState, dt) then
					anyActive = true
				else
					localRigState = nil
				end
			end
			for uid, rf in pairs(remoteFishers) do
				if not stepFishingRig(rf, dt) then
					cleanupRemoteFisher(uid)
				else
					anyActive = true
				end
			end
			if not anyActive then
				if rigAnimConn then
					rigAnimConn:Disconnect()
					rigAnimConn = nil
				end
				if rigBobberConn then
					rigBobberConn:Disconnect()
					rigBobberConn = nil
				end
			end
		end)
	end

	-- Keep remote angler bobbers smoothly animated on RenderStepped!
	if not rigBobberConn then
		rigBobberConn = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			for uid, rf in pairs(remoteFishers) do
				if rf.bobber and rf.bobberRoot then
					local castElapsed = now - rf.castStartTime
					local windupDur = 0.16
					local flightDur = 0.40
					local tipAtt = getRodTipAttachmentForChar(rf.character)
					if castElapsed < windupDur then
						local anchor = if tipAtt then tipAtt.WorldPosition else rf.castStartPos
						local sway = math.sin(castElapsed * 24) * 0.35
						rf.bobber:PivotTo(CFrame.new(anchor + Vector3.new(sway, -1.75, 0)) * CFrame.Angles(0, 0, sway * 0.5))
						if rf.line then
							rf.line.CurveSize0 = -0.25
							rf.line.CurveSize1 = 0.25
						end
					elseif castElapsed < windupDur + flightDur then
						if not rf.released then
							rf.released = true
							if tipAtt then
								rf.castStartPos = tipAtt.WorldPosition
							end
							if rf.cometTrail then rf.cometTrail.Enabled = true end
							if rf.cometSparks then rf.cometSparks.Enabled = true end
						end
						local f = math.clamp((castElapsed - windupDur) / flightDur, 0, 1)
						local dist = (rf.landPos - rf.castStartPos).Magnitude
						local arcH = math.clamp(4.2 + dist * 0.16, 4.4, 11.0)
						local p = rf.castStartPos:Lerp(rf.landPos + Vector3.new(0, 0.25, 0), f) + Vector3.new(0, math.sin(f * math.pi) * arcH, 0)
						local fNext = math.min(1, f + 0.03)
						local pNext = rf.castStartPos:Lerp(rf.landPos + Vector3.new(0, 0.25, 0), fNext) + Vector3.new(0, math.sin(fNext * math.pi) * arcH, 0)
						local dir = pNext - p
						if dir.Magnitude > 0.001 then
							rf.bobber:PivotTo(CFrame.lookAt(p, p + dir) * CFrame.Angles(0, 0, f * math.rad(300)))
						else
							rf.bobber:PivotTo(CFrame.new(p))
						end
						if rf.line then
							local whipAmp = (1 - f) * 2.4 * math.sin(f * math.pi * 3.5)
							rf.line.CurveSize0 = -1.4 + whipAmp
							rf.line.CurveSize1 = 1.4 - whipAmp * 0.85
						end
					else
						if not rf.landed then
							rf.landed = true
							if rf.cometTrail then rf.cometTrail.Enabled = false end
							if rf.cometSparks then rf.cometSparks.Enabled = false end
						end
						local hrp = rf.character:FindFirstChild("HumanoidRootPart") :: BasePart?
						local basePos = rf.landPos
						if hrp and rf.pullFrac > 0 then
							local pullDir = Vector3.new(hrp.Position.X - rf.landPos.X, 0, hrp.Position.Z - rf.landPos.Z)
							if pullDir.Magnitude > 0.5 then
								basePos = rf.landPos + pullDir * math.min(0.60, rf.pullFrac * 0.60)
							end
						end
						local landElapsed = castElapsed - (windupDur + flightDur)
						local plunge = if landElapsed < 0.36 then (-0.58 * math.exp(-5.5 * landElapsed) * math.cos(landElapsed * 15)) else 0
						local bobY = if rf.isBiting then (-0.42 + math.sin(now * 20) * 0.24) else (math.sin(now * 3.1 + uid) * 0.14 + plunge)
						rf.bobber:PivotTo(CFrame.new(basePos + Vector3.new(0, 0.16 + bobY, 0)))
						if rf.line then
							rf.line.CurveSize0 = -1.3
							rf.line.CurveSize1 = 1.3
						end
					end
				end
			end
		end)
	end
end

local function restoreFishingArm()
	if localRigState then
		restoreRigMotors(localRigState.motors)
		clearPrismaticPalmAura(localRigState.character)
		localRigState = nil
	end
end

local function resolveCastStyle(rodId: string?): "Classic" | "Power" | "Prismatic"
	if rodId == "PrismaticIndexRod" then
		return "Prismatic"
	elseif rodId == "CaptainRod" or rodId == "GoldenBrickRod" then
		return "Power"
	end
	return "Classic"
end

local function setFishingArmPhase(nextPhase: "None" | "Cast" | "Hold" | "Biting" | "Land", rarityHint: string?, rodIdHint: string?)
	if nextPhase == "None" then
		restoreFishingArm()
		return
	end
	local char = localPlayer.Character
	if not char then
		return
	end
	local resolvedRodId = rodIdHint
	if not resolvedRodId or resolvedRodId == "" then
		local tool = char:FindFirstChildOfClass("Tool")
		local attr = if tool then tool:GetAttribute("RodId") else nil
		resolvedRodId = if type(attr) == "string" and attr ~= "" then attr else activeCastRodId
	end
	local style = resolveCastStyle(resolvedRodId)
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
			castStyle = style,
			rodId = resolvedRodId,
			phaseStart = os.clock(),
			yankImpulse = 0,
			crankPhase = 0,
			curPose = makeZeroPose(),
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
		localRigState.rodId = resolvedRodId
		localRigState.castStyle = style
		if rarityHint then
			localRigState.celebrateRarity = rarityHint
		end
	end
	if nextPhase == "Cast" then
		flashRodThrowTrail(char)
	end
	if nextPhase == "Biting" and resolvedRodId == "PrismaticIndexRod" then
		attachPrismaticPalmAura(char)
	elseif nextPhase ~= "Biting" and nextPhase ~= "Land" then
		clearPrismaticPalmAura(char)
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

-- Bold, clearly visible MagicaVoxel Float Bobber + Per-Rod 3D MagicaVoxel Bait Lure + Flight Comet Trail!
local function buildMagicaVoxelBobber(startCF: CFrame, rodId: string?): (Model, Part, Attachment, Trail?, ParticleEmitter?)
	local rid = rodId or "StarterRod"
	local theme = RodModelBuilder.getTheme(rid)
	local isPrismatic = (rid == "PrismaticIndexRod")
	local isGold = (rid == "GoldenBrickRod")
	local isCaptain = (rid == "CaptainRod")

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
	local root = part("BobberCore", Vector3.new(0.25, 0.25, 0.25), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, CFrame.new())
	root.Transparency = 1
	rig.PrimaryPart = root

	-- ~1.4x larger, clearly visible stepped MagicaVoxel Float (Prismatic Crystal / Gold / Classic Red-White!)
	local topCol = if isPrismatic then Color3.fromRGB(112, 240, 255) elseif isGold then Color3.fromRGB(255, 206, 48) elseif isCaptain then Color3.fromRGB(44, 98, 214) else Color3.fromRGB(238, 54, 48)
	local topMat = if isPrismatic then Enum.Material.Neon elseif isGold then Enum.Material.Metal else Enum.Material.SmoothPlastic
	local botCol = if isPrismatic then Color3.fromRGB(214, 146, 255) else Color3.fromRGB(246, 250, 255)
	local botMat = if isPrismatic then Enum.Material.Neon else Enum.Material.SmoothPlastic

	local topBody = part("FloatTop", Vector3.new(0.78, 0.50, 0.78), topCol, topMat, CFrame.new(0, 0.26, 0))
	local topCap = part("FloatCap", Vector3.new(0.54, 0.20, 0.54), topCol, topMat, CFrame.new(0, 0.58, 0))
	local botBody = part("FloatBot", Vector3.new(0.78, 0.46, 0.78), botCol, botMat, CFrame.new(0, -0.20, 0))
	part("FloatBase", Vector3.new(0.50, 0.16, 0.50), Color3.fromRGB(224, 232, 244), Enum.Material.SmoothPlastic, CFrame.new(0, -0.50, 0))

	if isPrismatic then
		CollectionService:AddTag(topBody, "PrismaticRodNeon")
		CollectionService:AddTag(topCap, "PrismaticRodNeon")
		CollectionService:AddTag(botBody, "PrismaticRodNeon")
	end

	-- Brass antenna mast & bright luminous tip bead
	part("AntennaStem", Vector3.new(0.14, 0.62, 0.14), Color3.fromRGB(232, 184, 72), Enum.Material.Metal, CFrame.new(0, 0.92, 0))
	local tipBead = part("AntennaTip", Vector3.new(0.28, 0.28, 0.28), if isPrismatic then Color3.fromRGB(118, 244, 255) else Color3.fromRGB(255, 236, 118), Enum.Material.Neon, CFrame.new(0, 1.30, 0))
	if isPrismatic then
		CollectionService:AddTag(tipBead, "PrismaticRodNeon")
		local pl = Instance.new("PointLight")
		pl.Name = "PrismaticBobberLight"
		pl.Color = Color3.fromRGB(118, 242, 255)
		pl.Brightness = 2.0
		pl.Range = 14
		pl.Parent = tipBead
		CollectionService:AddTag(pl, "PrismaticRodLight")
	end

	-- Leader line, sinker & curved metallic J-Hook
	part("LeaderLine", Vector3.new(0.07, 0.78, 0.07), Color3.fromRGB(218, 238, 255), Enum.Material.SmoothPlastic, CFrame.new(0, -0.94, 0))
	part("SinkerBead", Vector3.new(0.24, 0.24, 0.24), Color3.fromRGB(108, 118, 134), Enum.Material.Metal, CFrame.new(0, -0.84, 0))
	part("HookShank", Vector3.new(0.10, 0.42, 0.10), Color3.fromRGB(214, 224, 238), Enum.Material.Metal, CFrame.new(0, -1.46, 0))
	part("HookBend", Vector3.new(0.10, 0.10, 0.30), Color3.fromRGB(214, 224, 238), Enum.Material.Metal, CFrame.new(0, -1.68, -0.12))
	part("HookPoint", Vector3.new(0.10, 0.28, 0.10), Color3.fromRGB(238, 246, 255), Enum.Material.Metal, CFrame.new(0, -1.52, -0.26))

	-- VISIBLE 3D MAGICAVOXEL BAIT LURE hooked onto the J-Hook (unique per rod!)
	if isPrismatic then
		-- Glowing faceted Prismatic Star Crystal Lure!
		local core = part("BaitPrismCore", Vector3.new(0.44, 0.62, 0.44), Color3.fromRGB(112, 240, 255), Enum.Material.Neon, CFrame.new(0, -1.78, -0.16) * CFrame.Angles(0, math.rad(45), math.rad(14)))
		local wing = part("BaitPrismWing", Vector3.new(0.76, 0.22, 0.22), Color3.fromRGB(216, 148, 255), Enum.Material.Neon, CFrame.new(0, -1.78, -0.16))
		CollectionService:AddTag(core, "PrismaticRodNeon")
		CollectionService:AddTag(wing, "PrismaticRodNeon")
	elseif isGold then
		-- Gleaming Golden Minnow Lure!
		part("BaitGoldBody", Vector3.new(0.32, 0.36, 0.86), Color3.fromRGB(255, 204, 42), Enum.Material.Metal, CFrame.new(0, -1.72, -0.18))
		part("BaitGoldTail", Vector3.new(0.16, 0.44, 0.34), Color3.fromRGB(255, 244, 152), Enum.Material.Neon, CFrame.new(0, -1.72, 0.32))
	elseif isCaptain then
		-- Navy & Gold Captain Spinner Spoon!
		part("BaitSpoon", Vector3.new(0.42, 0.56, 0.18), Color3.fromRGB(246, 198, 56), Enum.Material.Metal, CFrame.new(0, -1.74, -0.16) * CFrame.Angles(math.rad(18), 0, 0))
		part("BaitTassel", Vector3.new(0.28, 0.36, 0.28), Color3.fromRGB(54, 118, 232), Enum.Material.Neon, CFrame.new(0, -2.06, -0.10))
	elseif rid == "CoralStriker" then
		-- Glowing Coral Reef Grub!
		part("BaitCoralA", Vector3.new(0.36, 0.34, 0.52), Color3.fromRGB(255, 108, 166), Enum.Material.SmoothPlastic, CFrame.new(0, -1.70, -0.14))
		part("BaitCoralB", Vector3.new(0.28, 0.28, 0.42), Color3.fromRGB(255, 168, 62), Enum.Material.Neon, CFrame.new(0.08, -1.90, -0.24))
	elseif rid == "TealSpinner" then
		-- Cyan Reef Shrimp Lure!
		part("BaitShrimpA", Vector3.new(0.34, 0.32, 0.64), Color3.fromRGB(64, 224, 244), Enum.Material.SmoothPlastic, CFrame.new(0, -1.72, -0.16))
		part("BaitShrimpGlow", Vector3.new(0.26, 0.24, 0.28), Color3.fromRGB(168, 255, 246), Enum.Material.Neon, CFrame.new(0, -1.78, -0.48))
	else
		-- Classic Segmented Pink Pier Worm curled on hook!
		part("BaitWormA", Vector3.new(0.26, 0.26, 0.44), Color3.fromRGB(244, 134, 148), Enum.Material.SmoothPlastic, CFrame.new(0, -1.68, -0.14) * CFrame.Angles(0, math.rad(18), 0))
		part("BaitWormB", Vector3.new(0.24, 0.24, 0.40), Color3.fromRGB(232, 108, 126), Enum.Material.SmoothPlastic, CFrame.new(0.10, -1.86, -0.26) * CFrame.Angles(math.rad(25), math.rad(-22), 0))
	end

	-- Bold In-Flight Bait Comet Trail & Sparkle Emitter (turned ON at Whip Release, OFF on Water Impact!)
	local c0 = Instance.new("Attachment")
	c0.Position = Vector3.new(0, 0.42, 0)
	c0.Parent = root
	local c1 = Instance.new("Attachment")
	c1.Position = Vector3.new(0, -0.42, 0)
	c1.Parent = root
	local cometTrail = Instance.new("Trail")
	cometTrail.Name = "BaitCometTrail"
	cometTrail.Attachment0 = c0
	cometTrail.Attachment1 = c1
	if isPrismatic then
		cometTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 240, 255)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(216, 132, 255)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(128, 252, 214)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 88)),
		})
	else
		cometTrail.Color = ColorSequence.new(theme.trailColorA or Color3.fromRGB(255, 255, 255), theme.trailColorB or theme.glowColor)
	end
	cometTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	cometTrail.Lifetime = if isPrismatic then 0.42 else 0.28
	cometTrail.LightEmission = 0.95
	cometTrail.Enabled = false
	cometTrail.Parent = root

	local cometSparks = Instance.new("ParticleEmitter")
	cometSparks.Name = "BaitCometSparks"
	cometSparks.Color = cometTrail.Color
	cometSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isPrismatic then 0.36 else 0.24),
		NumberSequenceKeypoint.new(1, 0),
	})
	cometSparks.Lifetime = NumberRange.new(0.28, 0.55)
	cometSparks.Speed = NumberRange.new(1.5, 4.0)
	cometSparks.SpreadAngle = Vector2.new(180, 180)
	cometSparks.LightEmission = 0.95
	cometSparks.Rate = if isPrismatic then 38 elseif isGold then 24 else 14
	cometSparks.Enabled = false
	cometSparks.Parent = root

	local att = Instance.new("Attachment")
	att.Name = "LineAttach"
	att.Parent = tipBead

	rig.Parent = effectsFolder
	return rig, root, att, cometTrail, cometSparks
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
local function playCatchZoom(rarity: string, focusGetter: () -> (Vector3?, number), forceCinematic: boolean?)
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

	if cfg.cinematic or forceCinematic then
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

-- Uniformly scales a newly-built leaping fish model when it is a Giant (Colossal / Titanic / Unbelievable)
local function scaleFishModelForGiant(fishModel: Model, fishId: string, weight: number?): SizeTiers.SizeTier?
	local giantTier = SizeTiers.classify(fishId, weight)
	if not giantTier then
		return nil
	end
	local ratio = SizeTiers.ratio(fishId, weight) or 1
	local s = SizeTiers.visualScale(ratio, "held")
	local primary = fishModel.PrimaryPart or fishModel:FindFirstChildWhichIsA("BasePart", true)
	if primary and s > 1.01 then
		local origin = primary.CFrame
		for _, d in ipairs(fishModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Size *= s
				local rel = origin:ToObjectSpace(d.CFrame)
				d.CFrame = origin * CFrame.new(rel.Position * s) * (rel - rel.Position)
			end
		end
	end
	return giantTier
end

-- 6-Tier Escalating Fish Leap & Showcase Animation (with live articulated tail wag & Giant scaling!)
local function spawnJumpingFish(fishId: string, mutation: string?, startPos: Vector3, rarity: string, weight: number?)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return
	end

	local fishModel = BrickFishBuilder.build(fishId, mutation)
	-- Scale BEFORE captureTailWagState & GetBoundingBox so tail pivot and orbit camera auto-frame the Giant cleanly!
	local giantTier = scaleFishModelForGiant(fishModel, fishId, weight)
	local tailWag = VoxelFishEngine.captureTailWagState(fishModel)
	fishModel.Parent = effectsFolder

	local _, bboxSize = fishModel:GetBoundingBox()
	local fishMaxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 2.0)

	local isHighRarity = RarityConfig.RareOrBetter[rarity] == true
	local isEpicPlus = (rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic")
	local isCinematic = (rarity == "Legendary" or rarity == "Mythic" or giantTier ~= nil)

	local duration = if rarity == "Mythic"
		then 1.90
		elseif rarity == "Legendary" then 1.45
		elseif giantTier ~= nil then 1.35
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
	end, giantTier ~= nil)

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
			VoxelFishEngine.applyFishAnimation(tailWag, t * 4.5, 0, math.pi * 2.2, math.rad(22))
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
	local giantTier = if type(data.sizeTier) == "string" then SizeTiers.ById[data.sizeTier] else nil
	local sizeText = if giantTier then (string.upper(giantTier.displayName) .. " ") else ""
	local leadWord = if giantTier then giantTier.displayName else tostring(data.rarity)
	local article = if leadWord:match("^[AEIOUaeiou]") then "an" else "a"
	local msg = string.format(
		"★ %s caught %s %s%s %s%s (%s)! ★",
		tostring(data.playerName),
		article,
		sizeText,
		string.upper(tostring(data.rarity)),
		mutText,
		tostring(data.fishName),
		Format.weight(tonumber(data.weight) or 0)
	)

	announceBanner.BackgroundColor3 = if giantTier then giantTier.color else tier.color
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

local function getRodLineColorSequence(rodId: string): ColorSequence
	if rodId == "PrismaticIndexRod" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 240, 255)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(218, 134, 255)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(128, 252, 214)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 92)),
		})
	elseif rodId == "GoldenBrickRod" then
		return ColorSequence.new(Color3.fromRGB(255, 212, 64), Color3.fromRGB(255, 248, 200))
	elseif rodId == "CaptainRod" then
		return ColorSequence.new(Color3.fromRGB(108, 186, 255), Color3.fromRGB(255, 224, 118))
	elseif rodId == "CoralStriker" then
		return ColorSequence.new(Color3.fromRGB(255, 136, 178), Color3.fromRGB(255, 232, 188))
	elseif rodId == "TealSpinner" then
		return ColorSequence.new(Color3.fromRGB(98, 242, 248), Color3.fromRGB(238, 255, 255))
	end
	return ColorSequence.new(Color3.fromRGB(238, 250, 255), Color3.fromRGB(255, 255, 255))
end

-- Ground Cast-Aura Ring under angler's feet for GoldenBrickRod & PrismaticIndexRod!
local function spawnCastGroundAura(char: Model?, rodId: string)
	if rodId ~= "GoldenBrickRod" and rodId ~= "PrismaticIndexRod" then
		return
	end
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local isPrism = (rodId == "PrismaticIndexRod")
	local basePos = hrp.Position - Vector3.new(0, 2.7, 0)
	local colA = if isPrism then Color3.fromRGB(104, 238, 255) else Color3.fromRGB(255, 212, 62)
	spawnShockwaveRing(basePos, colA, 1.8, if isPrism then 9.2 else 7.4, 0.44)
	if isPrism then
		task.delay(0.08, function()
			spawnShockwaveRing(basePos + Vector3.new(0, 0.12, 0), Color3.fromRGB(214, 138, 255), 1.4, 7.6, 0.40)
		end)
	end
end

-- Explosive Air-Cut Shock Ring + Spark Burst right at the RodTip on Whip Release!
local function spawnCastReleaseBurst(tipPos: Vector3, castDir: Vector3, rodId: string)
	local theme = RodModelBuilder.getTheme(rodId)
	local isPrism = (rodId == "PrismaticIndexRod")
	local isGold = (rodId == "GoldenBrickRod")
	local dir = if castDir.Magnitude > 0.05 then castDir.Unit else Vector3.new(0, 0, -1)

	-- Tilted neon Air-Cut Shock Ring perpendicular to throw vector!
	local ring = Instance.new("Part")
	ring.Name = "CastAirCutRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.16, 1.1, 1.1)
	ring.Color = if isPrism then Color3.fromRGB(112, 244, 255) elseif isGold then Color3.fromRGB(255, 214, 68) else (theme.trailColorA or Color3.fromRGB(238, 250, 255))
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.15
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	-- Cylinder's axis is its X axis, so align X axis along cast direction!
	ring.CFrame = CFrame.lookAt(tipPos, tipPos + dir) * CFrame.Angles(0, math.rad(90), 0)
	ring.Parent = effectsFolder

	local endDiam = if isPrism then 5.6 elseif isGold then 4.8 else 3.6
	TweenService:Create(ring, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.06, endDiam, endDiam),
		Transparency = 1,
		CFrame = ring.CFrame + dir * 2.2,
	}):Play()
	task.delay(0.36, function()
		if ring.Parent then ring:Destroy() end
	end)

	-- Second magenta counter-ring for PrismaticIndexRod!
	if isPrism then
		local ring2 = ring:Clone()
		ring2.Color = Color3.fromRGB(224, 136, 255)
		ring2.Size = Vector3.new(0.14, 0.8, 0.8)
		ring2.Parent = effectsFolder
		TweenService:Create(ring2, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.05, 4.4, 4.4),
			Transparency = 1,
			CFrame = ring2.CFrame + dir * 3.4,
		}):Play()
		task.delay(0.42, function()
			if ring2.Parent then ring2:Destroy() end
		end)
	end

	-- Directional wind/sparkle burst at whip snap!
	spawnBurstParticles(
		tipPos,
		getRodLineColorSequence(rodId),
		if isPrism then 22 elseif isGold then 16 else 10,
		if isPrism then 0.34 else 0.24
	)
end

-- Rod-Tiered Splashdown Bloom (Prismatic 3-Ring Ripple Bloom / Gold Shimmer / Standard Foam)!
local function spawnCastSplashdownFx(splashPos: Vector3, rodId: string)
	local isPrism = (rodId == "PrismaticIndexRod")
	local isGold = (rodId == "GoldenBrickRod")
	local isCaptain = (rodId == "CaptainRod")

	spawnSplash(splashPos, if isPrism then 1.48 elseif isGold then 1.32 else 1.15)
	spawnBurstParticles(
		splashPos + Vector3.new(0, 0.35, 0),
		if isPrism then getRodLineColorSequence(rodId)
			elseif isGold then ColorSequence.new(Color3.fromRGB(255, 224, 96), Color3.fromRGB(255, 255, 255))
			else ColorSequence.new(Color3.fromRGB(214, 246, 255), Color3.fromRGB(255, 255, 255)),
		if isPrism then 26 elseif isGold then 18 else 14,
		if isPrism then 0.40 else 0.32
	)

	if isPrism then
		-- 3 staggered luminous rainbow ripple rings!
		local prismRings = {
			Color3.fromRGB(98, 240, 255),
			Color3.fromRGB(218, 134, 255),
			Color3.fromRGB(255, 224, 92),
		}
		for i, col in ipairs(prismRings) do
			task.delay((i - 1) * 0.08, function()
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.16 + i * 0.04, 0), col, 1.4, 7.6 + i * 2.0, 0.56)
			end)
		end
	elseif isGold then
		spawnShockwaveRing(splashPos + Vector3.new(0, 0.18, 0), Color3.fromRGB(255, 212, 62), 1.3, 8.2, 0.48)
	elseif isCaptain then
		spawnShockwaveRing(splashPos + Vector3.new(0, 0.16, 0), Color3.fromRGB(108, 186, 255), 1.2, 6.8, 0.44)
	elseif rodId == "CoralStriker" then
		spawnShockwaveRing(splashPos + Vector3.new(0, 0.16, 0), Color3.fromRGB(255, 132, 174), 1.1, 6.0, 0.40)
	elseif rodId == "TealSpinner" then
		spawnShockwaveRing(splashPos + Vector3.new(0, 0.16, 0), Color3.fromRGB(88, 238, 244), 1.1, 5.8, 0.40)
	end
end

-- Grounded foot-plant dust puff (or prismatic landing spark for Tier 4 hop-twist cast!)
local function spawnFootPlantPuff(char: Model?, rodId: string)
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and (hum.Sit or hum.MoveDirection.Magnitude >= 0.15) then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local footPos = hrp.Position + hrp.CFrame.LookVector * 0.7 - Vector3.new(0, 2.55, 0)
	if rodId == "PrismaticIndexRod" then
		spawnBurstParticles(footPos, getRodLineColorSequence(rodId), 12, 0.24)
		spawnShockwaveRing(footPos, Color3.fromRGB(112, 244, 255), 0.7, 3.8, 0.34)
	else
		spawnBurstParticles(
			footPos,
			ColorSequence.new(Color3.fromRGB(238, 224, 198), Color3.fromRGB(255, 252, 244)),
			8,
			0.22
		)
	end
end

-- Smoothly align angler's flat XZ yaw toward aimed water target during the 0.16s cast wind-up (skipped if seated/moving!)
local function smoothFaceCastTarget(char: Model?, targetPos: Vector3)
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or (hum and (hum.Sit or hum.MoveDirection.Magnitude >= 0.15)) then
		return
	end
	local flatDir = Vector3.new(targetPos.X - hrp.Position.X, 0, targetPos.Z - hrp.Position.Z)
	if flatDir.Magnitude < 1.0 then
		return
	end
	local targetYawCF = CFrame.lookAt(Vector3.zero, flatDir.Unit)
	local startT = os.clock()
	local dur = 0.16
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		if not hrp.Parent or (hum and (hum.Sit or hum.MoveDirection.Magnitude >= 0.15)) then
			conn:Disconnect()
			return
		end
		local elapsed = os.clock() - startT
		local curPos = hrp.Position
		local curRot = hrp.CFrame - curPos
		local alpha = math.clamp(dt * 18, 0, 1)
		hrp.CFrame = CFrame.new(curPos) * curRot:Lerp(targetYawCF, alpha)
		if elapsed >= dur then
			conn:Disconnect()
		end
	end)
end

function EffectsController.onCastAccepted(splashPos: Vector3, rodId: string?, _rodLevel: number?)
	clearBobber()
	local rid = rodId
	if not rid or rid == "" then
		local char = localPlayer.Character
		local tool = if char then char:FindFirstChildOfClass("Tool") else nil
		local attr = if tool then tool:GetAttribute("RodId") else nil
		rid = if type(attr) == "string" and attr ~= "" then attr else "StarterRod"
	end
	activeCastRodId = rid :: string

	local isPrism = (activeCastRodId == "PrismaticIndexRod")
	local isGold = (activeCastRodId == "GoldenBrickRod")
	local isPower = (activeCastRodId == "CaptainRod" or isGold)

	playSound("Cast")
	smoothFaceCastTarget(localPlayer.Character, splashPos)
	setFishingArmPhase("Cast", nil, activeCastRodId)
	spawnCastGroundAura(localPlayer.Character, activeCastRodId)

	-- Boot-level lunge dust puff on forward plant (and prism touchdown spark for Tier 4 hop-twist cast!)
	task.delay(if isPrism then 0.31 else 0.22, function()
		spawnFootPlantPuff(localPlayer.Character, activeCastRodId)
	end)
	-- Subtle throw-momentum camera punch synced to Stage 2 whip-lunge release!
	if isPrism or isPower then
		task.delay(0.16, function()
			shakeCamera(if isPrism then 0.16 else 0.12, 0.14)
		end)
	end

	local tipAtt = getRodTipAttachment()
	local startPos = if tipAtt then tipAtt.WorldPosition else (splashPos + Vector3.new(0, 6, 0))
	local rig, root, bobberAtt, cometTrail, cometSparks = buildMagicaVoxelBobber(CFrame.new(startPos), activeCastRodId)
	activeBobber = rig
	activeBobberRoot = root
	bobberLandPos = splashPos
	bobberPullFrac = 0
	bobberIsBiting = false
	bobberBiteRarity = "Common"
	bobberLastRipple = 0

	local function attachFishingLine(tipA: Attachment?)
		if activeLine or not tipA then
			return
		end
		local line = Instance.new("Beam")
		line.Name = "FishingCastString"
		line.Attachment0 = tipA
		line.Attachment1 = bobberAtt
		line.Color = getRodLineColorSequence(activeCastRodId)
		line.Width0 = if isPrism then 0.16 elseif isGold then 0.14 else 0.12
		line.Width1 = if isPrism then 0.13 elseif isGold then 0.11 else 0.095
		line.LightEmission = if isPrism or isGold then 1.0 else 0.72
		line.LightInfluence = if isPrism or isGold then 0 else 0.18
		line.FaceCamera = true
		line.CurveSize0 = -0.35
		line.CurveSize1 = 0.35
		line.Parent = root
		activeLine = line
	end
	attachFishingLine(tipAtt)

	-- 4-Stage Choreographed Cast:
	-- 1) Wind-Up Dangle (0.00-0.16s) -> 2) Whip Release Air-Cut Ring (0.16s) ->
	-- 3) Velocity-Aligned Flight Arc + Whipping S-Wave String (0.16-0.56s) ->
	-- 4) Damped Plunge + Rod-Tiered Splashdown Bloom + Continuous Living Wave Bobbing!
	local castStart = os.clock()
	local windupDur = 0.16
	local flightDur = 0.40
	local released = false
	local landed = false
	local launchPos = startPos
	local landTime = 0
	local lastPrismIdleRing = 0

	activeBobberConn = RunService.RenderStepped:Connect(function()
		if not activeBobber or not activeBobber.Parent or not activeBobberRoot then
			clearBobber()
			return
		end
		-- Lazy attach if player auto-swapped from a Flex Fish and Rod Tool replicated 1-2 frames after CastAccepted!
		if not activeLine then
			attachFishingLine(getRodTipAttachment())
		end
		local now = os.clock()
		local elapsed = now - castStart

		-- Stage 1: Wind-up — oversized 3D bait visibly swings directly beneath the drawn-back RodTip!
		if elapsed < windupDur then
			local curTip = getRodTipAttachment()
			local anchor = if curTip then curTip.WorldPosition else startPos
			local sway = math.sin(elapsed * 26) * 0.42
			activeBobber:PivotTo(CFrame.new(anchor + Vector3.new(sway, -1.85, 0)) * CFrame.Angles(0, 0, sway * 0.55))
			if activeLine then
				activeLine.CurveSize0 = -0.25
				activeLine.CurveSize1 = 0.25
			end
			return
		end

		-- Stage 2: Explosive Whip Release right off the forward-snapping RodTip!
		if not released then
			released = true
			local curTip = getRodTipAttachment()
			if curTip then
				launchPos = curTip.WorldPosition
			end
			local launchDir = (splashPos + Vector3.new(0, 2.5, 0)) - launchPos
			spawnCastReleaseBurst(launchPos, launchDir, activeCastRodId)
			if cometTrail then
				cometTrail.Enabled = true
			end
			if cometSparks then
				cometSparks.Enabled = true
			end
		end

		-- Stage 3: High-Visibility Velocity-Aligned Parabolic Flight + Whipping S-Wave String!
		local flyElapsed = elapsed - windupDur
		if flyElapsed < flightDur then
			local f = flyElapsed / flightDur
			local dist = (splashPos - launchPos).Magnitude
			local arcH = math.clamp(4.4 + dist * 0.17, 4.6, 11.5)
			local targetPos = splashPos + Vector3.new(0, 0.25, 0)
			local p = launchPos:Lerp(targetPos, f) + Vector3.new(0, math.sin(f * math.pi) * arcH, 0)
			local fNext = math.min(1, f + 0.03)
			local pNext = launchPos:Lerp(targetPos, fNext) + Vector3.new(0, math.sin(fNext * math.pi) * arcH, 0)
			local velDir = pNext - p
			if velDir.Magnitude > 0.001 then
				activeBobber:PivotTo(CFrame.lookAt(p, p + velDir) * CFrame.Angles(0, 0, f * math.rad(360)))
			else
				activeBobber:PivotTo(CFrame.new(p) * CFrame.Angles(f * math.rad(220), 0, 0))
			end
			if activeLine then
				local whipAmp = (1 - f) * (if isPrism then 3.2 else 2.6) * math.sin(f * math.pi * 3.5)
				activeLine.CurveSize0 = -1.6 + whipAmp
				activeLine.CurveSize1 = 1.6 - whipAmp * 0.85
			end
			return
		end

		-- Stage 4: Damped Water Plunge & Rod-Tiered Splashdown Bloom!
		if not landed then
			landed = true
			landTime = now
			lastPrismIdleRing = now
			if cometTrail then
				cometTrail.Enabled = false
			end
			if cometSparks then
				cometSparks.Enabled = false
			end
			playSound("Splash")
			spawnCastSplashdownFx(splashPos, activeCastRodId)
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
			-- Damped plunge-and-pop right after splashdown, then calm living ocean wave bobbing!
			local landElapsed = now - landTime
			local plungeOffset = if landElapsed < 0.42 then (-0.65 * math.exp(-5.5 * landElapsed) * math.cos(landElapsed * 15)) else 0
			local heave = math.sin(now * 3.4) * 0.14 + plungeOffset
			local tiltX = math.sin(now * 2.3) * math.rad(8)
			local tiltZ = math.cos(now * 1.9) * math.rad(7)
			activeBobber:PivotTo(CFrame.new(targetWater + Vector3.new(0, 0.16 + heave, 0)) * CFrame.Angles(tiltX, math.sin(now * 0.9) * 0.3, tiltZ))
			if activeLine then
				activeLine.CurveSize0 = -1.35 + math.sin(now * 3.4) * 0.15
				activeLine.CurveSize1 = 1.35 - math.sin(now * 3.4) * 0.15
			end
			-- Subtle prismatic water shimmer rings every 1.5s while waiting with PrismaticIndexRod!
			if isPrism and now - lastPrismIdleRing >= 1.5 then
				lastPrismIdleRing = now
				local col = Color3.fromHSV((now * 0.28) % 1, 0.72, 1.0)
				spawnShockwaveRing(targetWater + Vector3.new(0, 0.12, 0), col, 0.9, 4.4, 0.62)
			end
		end
	end)
end

function EffectsController.onBite(splashPos: Vector3, rarity: string?, isGiant: boolean?)
	local rar = rarity or "Common"
	local tier = RarityConfig.Tiers[rar] or RarityConfig.Tiers.Common
	local isHigh = RarityConfig.RareOrBetter[rar] == true
	local giantBite = (isGiant == true)

	bobberIsBiting = true
	bobberBiteRarity = rar
	bobberLastRipple = os.clock()
	setFishingArmPhase("Biting", rar, activeCastRodId)
	attachRodBiteCharge(localPlayer.Character, rar)

	playSound("Bite")
	playSound("BiteSplash")
	shakeCamera(if giantBite then 0.85 elseif isHigh then 0.62 else 0.40, if giantBite then 0.42 else 0.28)
	spawnSplash(splashPos, if giantBite then 2.6 elseif isHigh then 1.75 else 1.35)

	-- Rarity-colored water telegraph ring & tinted taut line for Rare/Epic/Legendary/Mythic bites (plus Giant double-ring!)
	if isHigh or giantBite then
		local ringCol = if giantBite then Color3.fromRGB(255, 214, 72) else tier.color
		spawnShockwaveRing(splashPos + Vector3.new(0, 0.2, 0), ringCol, if giantBite then 2.0 else 1.4, if giantBite then 15 elseif rar == "Mythic" then 11 else 8, 0.52)
		if giantBite then
			task.delay(0.16, function()
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.3, 0), Color3.fromRGB(96, 240, 255), 1.6, 12.5, 0.50)
				spawnSplash(splashPos, 2.0)
			end)
		end
		if activeLine then
			activeLine.Color = ColorSequence.new(ringCol, Color3.fromRGB(255, 255, 255))
			activeLine.Width0 = if giantBite then 0.16 else 0.12
			activeLine.Width1 = if giantBite then 0.13 else 0.10
		end
	end

	if activeBobberRoot then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(if giantBite then 128 else 104, 104)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
		bb.AlwaysOnTop = true
		bb.Parent = activeBobberRoot
		activeBiteGui = bb

		local excl = ChunkyUI.createLabel({
			name = "Exclamation",
			text = if giantBite then "!!!" elseif isHigh then "!!" else "!",
			size = UDim2.fromScale(1, 1),
			textColor = if giantBite then Color3.fromRGB(255, 214, 72) elseif isHigh then tier.color else Palette.Colors.Highlight,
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

-- Exclusive Tier 4 (PrismaticIndexRod) High-Rarity Catch Spectacle (Rare / Epic / Legendary / Mythic)!
-- Fires Prismatic Helix Ribbons, orbiting faceted Neon Crystal Burst Shards, Rainbow Ground Nova Ring & Dual-Hand Trails!
local function spawnPrismaticCatchFlourish(char: Model?, splashPos: Vector3, rarity: string, isLocal: boolean)
	if not RarityConfig.RareOrBetter[rarity] then
		return
	end
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local centerPos = if hrp then hrp.Position else (splashPos + Vector3.new(0, 3.0, 0))
	local shardCount = if rarity == "Mythic" then 10 elseif rarity == "Legendary" then 8 elseif rarity == "Epic" then 6 else 3
	local burstRadius = if rarity == "Mythic" then 7.2 elseif rarity == "Legendary" then 6.2 elseif rarity == "Epic" then 5.2 else 3.8
	local holdDur = if rarity == "Mythic" then 1.35 elseif rarity == "Legendary" then 1.15 elseif rarity == "Epic" then 0.95 else 0.72

	if char then
		flashDualHandPrismaticTrails(char, holdDur)
	end
	if isLocal then
		playPrismaticChime(rarity)
	end

	-- 1. Rainbow Ground Nova Ring(s) under the angler!
	local groundY = centerPos.Y - 2.65
	spawnShockwaveRing(Vector3.new(centerPos.X, groundY, centerPos.Z), Color3.fromRGB(96, 244, 255), 1.6, burstRadius * 2.1, 0.62)
	if rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic" then
		task.delay(0.10, function()
			spawnShockwaveRing(Vector3.new(centerPos.X, groundY + 0.14, centerPos.Z), Color3.fromRGB(224, 132, 255), 1.4, burstRadius * 1.85, 0.58)
		end)
	end
	if rarity == "Legendary" or rarity == "Mythic" then
		task.delay(0.20, function()
			spawnShockwaveRing(Vector3.new(centerPos.X, groundY + 0.28, centerPos.Z), Color3.fromRGB(255, 228, 92), 1.2, burstRadius * 1.65, 0.54)
		end)
	end

	-- 2. Spiraling Prismatic Helix Ribbon(s) rising from the splash up toward the sky!
	local helixCount = if rarity == "Rare" then 1 else 2
	for hIdx = 1, helixCount do
		local orb = Instance.new("Part")
		orb.Name = "PrismaticHelixOrb"
		orb.Size = Vector3.new(0.45, 0.45, 0.45)
		orb.Shape = Enum.PartType.Ball
		orb.Color = if hIdx == 1 then Color3.fromRGB(96, 244, 255) else Color3.fromRGB(224, 132, 255)
		orb.Material = Enum.Material.Neon
		orb.Anchored = true
		orb.CanCollide = false
		orb.CanQuery = false
		orb.CanTouch = false
		orb.CastShadow = false
		orb.CFrame = CFrame.new(splashPos)
		orb.Parent = effectsFolder

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.38, 0)
		a0.Parent = orb
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.38, 0)
		a1.Parent = orb
		local tr = Instance.new("Trail")
		tr.Name = "PrismaticHelixRibbon"
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 244, 255)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(224, 132, 255)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(128, 252, 214)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 228, 92)),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		tr.Lifetime = 0.48
		tr.LightEmission = 1
		tr.Parent = orb

		local tStart = os.clock()
		local riseDur = holdDur
		local baseAng = (hIdx - 1) * math.pi
		local maxH = if rarity == "Mythic" then 18 elseif rarity == "Legendary" then 15 elseif rarity == "Epic" then 12 else 8.5
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local u = (os.clock() - tStart) / riseDur
			if u >= 1 or not orb.Parent then
				conn:Disconnect()
				if tr.Parent then tr.Enabled = false end
				orb.Transparency = 1
				task.delay(0.55, function()
					if orb.Parent then orb:Destroy() end
				end)
				return
			end
			local ang = baseAng + u * math.pi * 4.5
			local rad = (1.6 + u * 2.2) * (1 - u * 0.35)
			local pos = splashPos + Vector3.new(math.cos(ang) * rad, u * maxH, math.sin(ang) * rad)
			orb.CFrame = CFrame.new(pos)
			orb.Color = Color3.fromHSV((u * 0.9 + hIdx * 0.4) % 1, 0.72, 1.0)
		end)
	end

	-- 3. Orbiting Faceted Neon Prism Crystal Shards erupting outward in a ring around the angler!
	local shardColors = {
		Color3.fromRGB(96, 244, 255),
		Color3.fromRGB(224, 132, 255),
		Color3.fromRGB(255, 228, 92),
		Color3.fromRGB(124, 252, 210),
	}
	for sIdx = 1, shardCount do
		local shard = Instance.new("Part")
		shard.Name = "PrismaticCrystalShard"
		shard.Size = Vector3.new(0.36, 0.92, 0.36)
		shard.Color = shardColors[((sIdx - 1) % #shardColors) + 1]
		shard.Material = Enum.Material.Neon
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CastShadow = false
		local baseAng = (sIdx - 1) * (math.pi * 2 / shardCount)
		shard.CFrame = CFrame.new(centerPos) * CFrame.Angles(math.rad(35), baseAng, math.rad(45))
		shard.Parent = effectsFolder

		local tStart = os.clock()
		local sConn: RBXScriptConnection
		sConn = RunService.RenderStepped:Connect(function()
			local u = (os.clock() - tStart) / holdDur
			if u >= 1 or not shard.Parent then
				sConn:Disconnect()
				if shard.Parent then shard:Destroy() end
				return
			end
			local ease = 1 - (1 - u) ^ 3
			local ang = baseAng + u * math.pi * 2.4
			local r = 1.2 + burstRadius * ease
			local yOff = 0.6 + math.sin(u * math.pi) * (if rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic" then 3.2 else 1.8)
			local anchor = if hrp and hrp.Parent then hrp.Position else centerPos
			shard.CFrame = CFrame.new(anchor + Vector3.new(math.cos(ang) * r, yOff, math.sin(ang) * r))
				* CFrame.Angles(u * 6 + sIdx, ang, u * 4.5)
			shard.Transparency = if u > 0.65 then ((u - 0.65) / 0.35) else 0
		end)
	end

	-- 4. World-space Prismatic prestige callout for Epic+ catches!
	if isLocal and hrp and (rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic") then
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(0, 5.2, 0),
			string.format("🌈 PRISMATIC %s! 🌈", string.upper(rarity)),
			Color3.fromRGB(112, 244, 255)
		)
	end
end

function EffectsController.onCatch(result: any)
	local catchRodId = if type(result.rodId) == "string" and result.rodId ~= "" then result.rodId else activeCastRodId
	local isPrismaticCatch = (catchRodId == "PrismaticIndexRod")
	if result.source == "Rod" then
		clearBobber()
		clearRodBiteCharge(localPlayer.Character)
		setFishingArmPhase("Land", tostring(result.rarity or "Common"), catchRodId)
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local splashPos = result.splashPos or (if hrp then hrp.Position + hrp.CFrame.LookVector * 8 else Vector3.new(0, 2, 0))
	local tier = RarityConfig.Tiers[result.rarity] or RarityConfig.Tiers.Common

	if result.source == "Rod" then
		local rarity = tostring(result.rarity or "Common")
		local catchWeight = tonumber(result.weight)
		local isGiantCatch = SizeTiers.classify(tostring(result.fishId), catchWeight) ~= nil
		local burstPos = if hrp then hrp.Position + Vector3.new(0, 3.6, 0) else splashPos

		local function launchFishAndTierFx()
			local splashMult = if isGiantCatch then 1.35 else 1.0
			spawnSplash(splashPos, (if rarity == "Mythic" then 3.2 elseif rarity == "Legendary" then 2.5 elseif rarity == "Epic" then 2.0 elseif rarity == "Rare" then 1.7 else 1.4) * splashMult)
			playSound("BiteSplash")
			if isPrismaticCatch and RarityConfig.RareOrBetter[rarity] then
				spawnPrismaticCatchFlourish(char, splashPos, rarity, true)
			end
			if rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic" then
				local gScale = (if rarity == "Mythic" then 1.35 elseif rarity == "Legendary" then 1.1 else 0.85) * splashMult
				spawnWaterGeyser(splashPos, tier.color, gScale, if rarity == "Mythic" then 1.05 else 0.78)
				if hrp then
					spawnGroundAuraRing(hrp.Position - Vector3.new(0, 2.7, 0), tier.color, (if rarity == "Mythic" then 1.55 else 1.05) * splashMult)
				end
			end
			spawnJumpingFish(result.fishId, result.mutation, splashPos, rarity, catchWeight)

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
			local vortexScale = (if rarity == "Mythic" then 1.5 elseif rarity == "Legendary" then 1.25 elseif rarity == "Epic" then 1.05 else 0.85) * (if isGiantCatch then 1.35 else 1.0)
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
	clearPrismaticPalmAura(localPlayer.Character)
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

-- World-space XP pop mirroring onSell (skips tiny < 5 XP idle AutoRod/Net ticks so AFK doesn't spam overhead text)
function EffectsController.onXpGain(amount: number)
	if type(amount) ~= "number" or amount < 5 then
		return
	end
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return
	end
	local count = math.clamp(math.floor(10 + amount * 0.08), 10, 28)
	spawnBurstParticles(
		hrp.Position + Vector3.new(0, 2.2, 0),
		ColorSequence.new(Color3.fromRGB(255, 236, 112), Color3.fromRGB(255, 178, 36)),
		count,
		0.42
	)
	-- Slight lateral offset (+1.2 X) so "+XX XP" never collides directly with "+$X" or catch text overhead
	EffectsController.spawnFloatingText(
		hrp.Position + Vector3.new(1.2, 3.6, 0),
		string.format("+%d XP", math.floor(amount + 0.5)),
		Color3.fromRGB(255, 224, 78)
	)
end

-- Celebratory world-space Level-Up burst (golden ring + sky beam + star fountain + floating "⭐ LEVEL N!")
function EffectsController.onLevelUp(newLevel: number)
	playSound("Upgrade")
	task.delay(0.11, function()
		playSound("UpgradeTop")
	end)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return
	end
	local feetPos = hrp.Position - Vector3.new(0, 2.6, 0)
	spawnShockwaveRing(feetPos, Palette.Colors.HeaderGold, 1.8, 15.0, 0.58)
	task.delay(0.14, function()
		spawnShockwaveRing(feetPos + Vector3.new(0, 0.3, 0), Color3.fromRGB(255, 246, 168), 1.4, 11.5, 0.52)
	end)
	spawnRareBeam(feetPos, Palette.Colors.HeaderGold, 3.2, 42, 0.95)
	spawnBurstParticles(
		hrp.Position + Vector3.new(0, 2.6, 0),
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 242, 128)),
			ColorSequenceKeypoint.new(0.5, Palette.Colors.HeaderGold),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
		}),
		44,
		0.65
	)
	EffectsController.spawnFloatingText(
		hrp.Position + Vector3.new(0, 4.8, 0),
		string.format("⭐ LEVEL %d!", math.max(2, math.floor(newLevel))),
		Palette.Colors.HeaderGold
	)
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
	local function spawnRemoteCatchSpectacle(char: Model, splashPos: Vector3, fishId: string, displayName: string, rarity: string, mutation: string?, weight: number?)
		local tier = RarityConfig.Tiers[rarity] or RarityConfig.Tiers.Common
		local isRarePlus = RarityConfig.RareOrBetter[rarity] == true
		local isGiantRemote = SizeTiers.classify(fishId, weight) ~= nil
		local giantMult = if isGiantRemote then 1.35 else 1.0
		spawnSplash(splashPos, (if rarity == "Mythic" then 2.4 elseif rarity == "Legendary" then 2.0 elseif isRarePlus then 1.5 else 1.0) * giantMult)
		if rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic" then
			spawnWaterGeyser(splashPos, tier.color, (if rarity == "Mythic" then 1.15 else 0.85) * giantMult, 0.75)
		end

		-- Jumping 3D fish arc from the water toward the angler (scaled up when Giant so onlookers see the monster!)
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local endPos = if hrp then (hrp.Position + Vector3.new(0, 3.4, 0)) else (splashPos + Vector3.new(0, 5.5, 0))
		local okBuild, fishModel = pcall(BrickFishBuilder.build, fishId, mutation)
		if okBuild and fishModel then
			scaleFishModelForGiant(fishModel, fishId, weight)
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
			local remoteRodId = if type(payload.rodId) == "string" and payload.rodId ~= "" then payload.rodId else "StarterRod"
			local isRemotePrism = (remoteRodId == "PrismaticIndexRod")
			local isRemoteGold = (remoteRodId == "GoldenBrickRod")
			local splashPos = if typeof(payload.splashPos) == "Vector3" then payload.splashPos else (hrp.Position + hrp.CFrame.LookVector * 12)
			local tipAtt = getRodTipAttachmentForChar(char)
			local startPos = if tipAtt then tipAtt.WorldPosition else (hrp.Position + Vector3.new(0, 2, 0))
			local bobRig, bobRoot, bobAtt, cTrail, cSparks = buildMagicaVoxelBobber(CFrame.new(startPos), remoteRodId)
			local beam: Beam? = nil
			if tipAtt then
				local b = Instance.new("Beam")
				b.Name = "RemoteFishingLine"
				b.Attachment0 = tipAtt
				b.Attachment1 = bobAtt
				b.Color = getRodLineColorSequence(remoteRodId)
				b.Width0 = if isRemotePrism then 0.14 elseif isRemoteGold then 0.12 else 0.10
				b.Width1 = if isRemotePrism then 0.11 elseif isRemoteGold then 0.095 else 0.08
				b.LightEmission = if isRemotePrism or isRemoteGold then 1.0 else 0.65
				b.LightInfluence = if isRemotePrism or isRemoteGold then 0 else 0.2
				b.FaceCamera = true
				b.CurveSize0 = -0.35
				b.CurveSize1 = 0.35
				b.Parent = bobRoot
				beam = b
			end
			local thisRf: FishingRigState = {
				character = char,
				motors = motors,
				phase = "Cast",
				castStyle = resolveCastStyle(remoteRodId),
				rodId = remoteRodId,
				phaseStart = os.clock(),
				yankImpulse = 0,
				crankPhase = 0,
				curPose = makeZeroPose(),
				celebrateRarity = "Common",
				bobber = bobRig,
				bobberRoot = bobRoot,
				line = beam,
				cometTrail = cTrail,
				cometSparks = cSparks,
				landPos = splashPos,
				pullFrac = 0,
				isBiting = false,
				biteRarity = "Common",
				castStartTime = os.clock(),
				castStartPos = startPos,
				released = false,
				landed = false,
			}
			remoteFishers[uid] = thisRf
			spawnCastGroundAura(char, remoteRodId)
			flashRodThrowTrail(char)
			ensureRigAnimLoop()
			task.delay(0.16, function()
				if remoteFishers[uid] == thisRf then
					local curTip = getRodTipAttachmentForChar(char)
					local tipP = if curTip then curTip.WorldPosition else startPos
					spawnCastReleaseBurst(tipP, (splashPos + Vector3.new(0, 2.5, 0)) - tipP, remoteRodId)
				end
			end)
			task.delay(0.56, function()
				if remoteFishers[uid] == thisRf then
					spawnCastSplashdownFx(splashPos, remoteRodId)
				end
			end)
		elseif ph == "Bite" then
			local rf = remoteFishers[uid]
			if rf then
				rf.phase = "Biting"
				rf.phaseStart = os.clock()
				rf.isBiting = true
				rf.biteRarity = tostring(payload.rarity or "Common")
				if type(payload.rodId) == "string" and payload.rodId ~= "" then
					rf.rodId = payload.rodId
					rf.castStyle = resolveCastStyle(payload.rodId)
				end
				if rf.rodId == "PrismaticIndexRod" then
					attachPrismaticPalmAura(char)
				end
				if rf.line then
					local tier = RarityConfig.Tiers[rf.biteRarity] or RarityConfig.Tiers.Common
					local isGiantBite = (payload.isGiant == true)
					rf.line.Color = ColorSequence.new(if isGiantBite then Color3.fromRGB(255, 214, 72) else tier.color)
					rf.line.Width0 = if isGiantBite then 0.14 else 0.09
					rf.line.Width1 = if isGiantBite then 0.12 else 0.09
					if isGiantBite and typeof(payload.splashPos) == "Vector3" then
						spawnShockwaveRing(payload.splashPos + Vector3.new(0, 0.25, 0), Color3.fromRGB(255, 214, 72), 1.8, 13.5, 0.50)
						spawnSplash(payload.splashPos, 2.2)
					end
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
			local remoteCatchRod = if type(payload.rodId) == "string" and payload.rodId ~= ""
				then payload.rodId
				elseif rf then rf.rodId
				else nil
			local splash = if typeof(payload.splashPos) == "Vector3" then payload.splashPos else (hrp.Position + hrp.CFrame.LookVector * 10)
			if rf then
				if rf.line then rf.line:Destroy(); rf.line = nil end
				if rf.bobber then rf.bobber:Destroy(); rf.bobber = nil end
				rf.phase = "Land"
				rf.phaseStart = os.clock()
				rf.celebrateRarity = rar
				if remoteCatchRod then
					rf.rodId = remoteCatchRod
					rf.castStyle = resolveCastStyle(remoteCatchRod)
				end
			end
			if remoteCatchRod == "PrismaticIndexRod" and RarityConfig.RareOrBetter[rar] then
				spawnPrismaticCatchFlourish(char, splash, rar, false)
			end
			spawnRemoteCatchSpectacle(
				char,
				splash,
				tostring(payload.fishId or "SunnyMinnow"),
				tostring(payload.displayName or "Fish"),
				rar,
				if type(payload.mutation) == "string" then payload.mutation else nil,
				tonumber(payload.weight)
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

	-- Event-Cached O(1) Tag Sets for Prismatic Index Rod FX & Live Held Flex Fish Tail Wiggle!
	local prismNeonSet: { [BasePart]: number } = {}
	local prismLightSet: { [PointLight]: boolean } = {}
	local prismOrbitSet: { [Motor6D]: { baseZ: number, baseY: number, idx: number } } = {}
	local prismHaloSet: { [Motor6D]: CFrame } = {}
	local heldTailSet: { [Motor6D]: { baseC0: CFrame, phase: number, amp: number, speed: number, isPitch: boolean } } = {}
	local heldJawSet: { [Motor6D]: { baseC0: CFrame, phase: number, isPitch: boolean } } = {}
	local heldWingSet: { [Motor6D]: { baseC0: CFrame, phase: number, side: number, isPitch: boolean } } = {}
	local handlePhaseMap: { [Instance]: number } = {}
	local prismSeedCounter = 0

	local function getHandlePhase(handleInst: Instance?): number
		if not handleInst then
			return 0
		end
		local existing = handlePhaseMap[handleInst]
		if existing then
			return existing
		end
		local p = math.random() * math.pi * 2
		handlePhaseMap[handleInst] = p
		return p
	end

	local function trackPrismNeon(inst: Instance)
		if inst:IsA("BasePart") then
			prismSeedCounter += 1
			prismNeonSet[inst] = prismSeedCounter * 0.11
		end
	end
	local function trackPrismLight(inst: Instance)
		if inst:IsA("PointLight") then
			prismLightSet[inst] = true
		end
	end
	local function trackPrismOrbit(inst: Instance)
		if inst:IsA("Motor6D") then
			local idx = tonumber(inst:GetAttribute("ShardIndex")) or 1
			local baseZ = tonumber(inst:GetAttribute("BaseZ")) or -(2.8 + idx * 2.15)
			local baseY = tonumber(inst:GetAttribute("BaseY")) or (0.15 * idx)
			prismOrbitSet[inst] = { baseZ = baseZ, baseY = baseY, idx = idx }
		end
	end
	local function trackPrismHalo(inst: Instance)
		if inst:IsA("Motor6D") then
			prismHaloSet[inst] = inst.C0
		end
	end
	local function trackHeldTail(inst: Instance)
		if inst:IsA("Motor6D") then
			local style = tostring(inst:GetAttribute("SwimStyle") or "Standard")
			local isPitch = tostring(inst:GetAttribute("TailAxis") or "Yaw") == "Pitch"
			local speed = if isPitch then 3.4 elseif style == "Dart" or style == "Serpent" then 11.5 elseif style == "Graceful" then 6.2 else 8.8
			local amp = if isPitch then math.rad(20) elseif style == "Serpent" then math.rad(28) elseif style == "Graceful" then math.rad(16) else math.rad(22)
			heldTailSet[inst] = {
				baseC0 = inst.C0,
				phase = getHandlePhase(inst.Part0),
				amp = amp,
				speed = speed,
				isPitch = isPitch,
			}
		end
	end
	local function trackHeldJaw(inst: Instance)
		if inst:IsA("Motor6D") then
			heldJawSet[inst] = {
				baseC0 = inst.C0,
				phase = getHandlePhase(inst.Part0),
				isPitch = tostring(inst:GetAttribute("TailAxis") or "Yaw") == "Pitch",
			}
		end
	end
	local function trackHeldWing(side: number)
		return function(inst: Instance)
			if inst:IsA("Motor6D") then
				heldWingSet[inst] = {
					baseC0 = inst.C0,
					phase = getHandlePhase(inst.Part0),
					side = side,
					isPitch = tostring(inst:GetAttribute("TailAxis") or "Yaw") == "Pitch",
				}
			end
		end
	end
	local trackHeldWingL = trackHeldWing(-1)
	local trackHeldWingR = trackHeldWing(1)

	for _, inst in ipairs(CollectionService:GetTagged("PrismaticRodNeon")) do trackPrismNeon(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("PrismaticRodLight")) do trackPrismLight(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("PrismaticOrbitShard")) do trackPrismOrbit(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("PrismaticTipHalo")) do trackPrismHalo(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishTailJoint")) do trackHeldTail(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishJawJoint")) do trackHeldJaw(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishWingLJoint")) do trackHeldWingL(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishWingRJoint")) do trackHeldWingR(inst) end

	CollectionService:GetInstanceAddedSignal("PrismaticRodNeon"):Connect(trackPrismNeon)
	CollectionService:GetInstanceRemovedSignal("PrismaticRodNeon"):Connect(function(inst)
		if inst:IsA("BasePart") then prismNeonSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("PrismaticRodLight"):Connect(trackPrismLight)
	CollectionService:GetInstanceRemovedSignal("PrismaticRodLight"):Connect(function(inst)
		if inst:IsA("PointLight") then prismLightSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("PrismaticOrbitShard"):Connect(trackPrismOrbit)
	CollectionService:GetInstanceRemovedSignal("PrismaticOrbitShard"):Connect(function(inst)
		if inst:IsA("Motor6D") then prismOrbitSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("PrismaticTipHalo"):Connect(trackPrismHalo)
	CollectionService:GetInstanceRemovedSignal("PrismaticTipHalo"):Connect(function(inst)
		if inst:IsA("Motor6D") then prismHaloSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("HeldFishTailJoint"):Connect(trackHeldTail)
	CollectionService:GetInstanceRemovedSignal("HeldFishTailJoint"):Connect(function(inst)
		if inst:IsA("Motor6D") then
			if inst.Part0 then handlePhaseMap[inst.Part0] = nil end
			heldTailSet[inst] = nil
		end
	end)
	CollectionService:GetInstanceAddedSignal("HeldFishJawJoint"):Connect(trackHeldJaw)
	CollectionService:GetInstanceRemovedSignal("HeldFishJawJoint"):Connect(function(inst)
		if inst:IsA("Motor6D") then heldJawSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("HeldFishWingLJoint"):Connect(trackHeldWingL)
	CollectionService:GetInstanceRemovedSignal("HeldFishWingLJoint"):Connect(function(inst)
		if inst:IsA("Motor6D") then heldWingSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("HeldFishWingRJoint"):Connect(trackHeldWingR)
	CollectionService:GetInstanceRemovedSignal("HeldFishWingRJoint"):Connect(function(inst)
		if inst:IsA("Motor6D") then heldWingSet[inst] = nil end
	end)

	-- Proud Two-Hand Showcase Arm Pose whenever holding a Flex Fish Tool (leaves legs 100% free for walking!)
	local flexHoldMotors: { [Model]: RigMotorMap } = {}
	RunService.Stepped:Connect(function()
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local tNow = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			local ch = plr.Character
			if ch and ch.Parent then
				local isFishing = (plr == localPlayer and localRigState ~= nil) or (remoteFishers[plr.UserId] ~= nil)
				local tool = if not isFishing then ch:FindFirstChildOfClass("Tool") else nil
				local isFlex = (tool ~= nil and tool:GetAttribute("FlexFishUid") ~= nil)
				local hrp = if isFlex then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if isFlex and hrp and (not camPos or (camPos - hrp.Position).Magnitude <= 75) then
					local m = flexHoldMotors[ch]
					if not m then
						m = captureRigMotors(ch)
						if m then
							flexHoldMotors[ch] = m
						end
					end
					if m then
						local sway = math.sin(tNow * 2.4 + plr.UserId) * 3.5
						if m.isR6 then
							if m.rShoulder and m.rShoulder.Parent then
								m.rShoulder.Transform = CFrame.Angles(0, 0, math.rad(76 + sway))
							end
							if m.lShoulder and m.lShoulder.Parent then
								m.lShoulder.Transform = CFrame.Angles(0, 0, math.rad(-(68 - sway)))
							end
						else
							if m.rShoulder and m.rShoulder.Parent then
								m.rShoulder.Transform = CFrame.Angles(math.rad(76 + sway), math.rad(-10), math.rad(8))
							end
							if m.rElbow and m.rElbow.Parent then
								m.rElbow.Transform = CFrame.Angles(math.rad(28), 0, 0)
							end
							if m.lShoulder and m.lShoulder.Parent then
								m.lShoulder.Transform = CFrame.Angles(math.rad(68 - sway), math.rad(28), math.rad(-10))
							end
							if m.lElbow and m.lElbow.Parent then
								m.lElbow.Transform = CFrame.Angles(math.rad(56), 0, 0)
							end
						end
					end
				elseif flexHoldMotors[ch] then
					if not isFishing then
						restoreRigMotors(flexHoldMotors[ch])
					end
					flexHoldMotors[ch] = nil
				end
			end
		end
		-- Prune destroyed characters
		for ch in pairs(flexHoldMotors) do
			if not ch.Parent then
				flexHoldMotors[ch] = nil
			end
		end
	end)

	-- 60Hz smooth orbital crystals, spinning tip halo & held-fish tail wiggle + 30Hz rainbow hue cycling!
	local colorAccum = 0
	RunService.Heartbeat:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local tNow = os.clock()

		-- 1. Orbiting 3D Prismatic Crystal Shards (smooth 3D helix wrapping around the -Z rod shaft!)
		for joint, info in pairs(prismOrbitSet) do
			if not joint.Parent then
				prismOrbitSet[joint] = nil
			else
				local p0 = joint.Part0
				if p0 and (not camPos or (camPos - p0.Position).Magnitude <= 140) then
					local ang = tNow * 3.0 + (info.idx - 1) * (math.pi * 2 / 3)
					local radius = 0.88 + math.sin(tNow * 2.4 + info.idx) * 0.10
					local zSlide = info.baseZ + math.sin(tNow * 1.9 + info.idx * 2.1) * 0.55
					local offset = Vector3.new(math.cos(ang) * radius, info.baseY + math.sin(ang) * radius, zSlide)
					joint.C0 = CFrame.new(offset) * CFrame.Angles(tNow * 2.4 + info.idx, tNow * 1.8, -ang)
				end
			end
		end

		-- 2. Spinning 4-Gem Prismatic Tip Halo (rotates in XY plane around -Z rod tip!)
		for joint, baseC0 in pairs(prismHaloSet) do
			if not joint.Parent then
				prismHaloSet[joint] = nil
			else
				local p0 = joint.Part0
				if p0 and (not camPos or (camPos - p0.Position).Magnitude <= 140) then
					joint.C0 = baseC0 * CFrame.Angles(0, 0, tNow * 3.8)
				end
			end
		end

		-- 3. Live Articulated Tail (Up/Down Pitch on Whales, Yaw on Fish!) + Mythic Mouth/Jaw + Pectoral Wings!
		for joint, info in pairs(heldTailSet) do
			if not joint.Parent then
				heldTailSet[joint] = nil
			else
				local p0 = joint.Part0
				if p0 and p0:IsDescendantOf(workspace) and (not camPos or (camPos - p0.Position).Magnitude <= 125) then
					local wag = math.sin(tNow * info.speed + info.phase) * info.amp
					joint.C0 = info.baseC0 * (if info.isPitch then CFrame.Angles(wag, 0, 0) else CFrame.Angles(0, wag, 0))
				end
			end
		end
		for joint, info in pairs(heldJawSet) do
			if not joint.Parent then
				heldJawSet[joint] = nil
			else
				local p0 = joint.Part0
				if p0 and p0:IsDescendantOf(workspace) and (not camPos or (camPos - p0.Position).Magnitude <= 125) then
					local breath = (0.5 - 0.5 * math.cos(tNow * 1.9 + info.phase * 1.3)) ^ 1.65
					local jawOpen = breath * math.rad(if info.isPitch then 22 else 25)
					joint.C0 = info.baseC0 * CFrame.Angles(-jawOpen, 0, 0)
				end
			end
		end
		for joint, info in pairs(heldWingSet) do
			if not joint.Parent then
				heldWingSet[joint] = nil
			else
				local p0 = joint.Part0
				if p0 and p0:IsDescendantOf(workspace) and (not camPos or (camPos - p0.Position).Magnitude <= 125) then
					local wFreq = if info.isPitch then 2.5 else 3.8
					local wAmp = math.rad(if info.isPitch then 22 else 26)
					local flap = math.sin(tNow * wFreq + info.phase - 0.75) * wAmp
					local feather = math.cos(tNow * wFreq + info.phase - 0.75) * math.rad(8)
					joint.C0 = info.baseC0 * CFrame.Angles(feather, 0, flap * info.side)
				end
			end
		end

		-- 4. 30Hz Rainbow Hue Shimmer on Prismatic Rod Neon Parts, Lights & Active Prismatic String!
		colorAccum += dt
		if colorAccum < 0.033 then
			return
		end
		colorAccum = 0

		for part, offset in pairs(prismNeonSet) do
			if not part.Parent then
				prismNeonSet[part] = nil
			elseif not camPos or (camPos - part.Position).Magnitude <= 140 then
				local hue = (tNow * 0.28 + offset) % 1
				part.Color = Color3.fromHSV(hue, 0.72, 1.0)
			end
		end
		for pl in pairs(prismLightSet) do
			if not pl.Parent then
				prismLightSet[pl] = nil
			else
				local parentPart = pl.Parent
				if parentPart and parentPart:IsA("BasePart") and (not camPos or (camPos - parentPart.Position).Magnitude <= 140) then
					pl.Color = Color3.fromHSV((tNow * 0.26) % 1, 0.65, 1.0)
				end
			end
		end
		if activeLine and activeLine.Parent and activeCastRodId == "PrismaticIndexRod" and not bobberIsBiting then
			local h0 = (tNow * 0.34) % 1
			local h1 = (h0 + 0.33) % 1
			local h2 = (h0 + 0.66) % 1
			activeLine.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHSV(h0, 0.72, 1.0)),
				ColorSequenceKeypoint.new(0.5, Color3.fromHSV(h1, 0.72, 1.0)),
				ColorSequenceKeypoint.new(1, Color3.fromHSV(h2, 0.72, 1.0)),
			})
		end
	end)
end

return EffectsController
