--!strict

-- Game Feel ("Juice") & Pooled VFX/SFX (doc Part 1 §7, Part 2 §8 & §9):
-- Cast splash + bobber + line, Bite "!" + camera shake, Catch jumping brick fish + confetti,
-- Sell coin burst + pooled floating text, Rare catch screen flash + light beam + server banner,
-- Upgrade pop + sparkles.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.Audio)
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RarityConfig = require(Shared.Config.Rarity)
local SizeTiers = require(Shared.Config.SizeTiers)
local PerfConfig = require(Shared.Config.PerfConfig)
local Pool = require(Shared.Util.Pool)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
local RodModelBuilder = require(Shared.Util.RodModelBuilder)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local localPlayer = Players.LocalPlayer

-- Distinct, rich 35+ cue unique SFX library with DSP layers, per-cue spam guards & 3D spatial falloff!
-- Water sounds (Splash, BiteSplash, AquariumSplash, WhirlpoolRoar) play ONLY on water events — NEVER on UI errors!
type SfxSequenceStep = {
	delay: number,
	key: string,
	pitchMult: number?,
	volumeScale: number?,
}

type SfxDef = {
	id: string,
	pitch: number,
	volume: number,
	jitter: number?,
	minGap: number?,
	waterOnly: boolean?,
	reverb: boolean?,
	chorus: boolean?,
	lowPass: boolean?,
	rollOffMax: number?,
	tailDelay: number?,
	tailKey: string?,
	startOffset: number?,
	sequence: { SfxSequenceStep }?,
}

local SFX: { [string]: SfxDef } = {
	-- 1. Rod-Tier Unique Casts
	CastWindup = { id = AudioConfig.Sfx.ReelClick, pitch = 1.04, volume = 0.24, jitter = 0.03, minGap = 0.12 },
	Cast = { id = "rbxassetid://9125959472", pitch = 1.48, volume = 0.40, jitter = 0.06, minGap = 0.12 },
	CastSpinner = { id = "rbxassetid://9125959494", pitch = 1.32, volume = 0.44, jitter = 0.05, minGap = 0.12 },
	CastPower = { id = "rbxassetid://9125959352", pitch = 0.94, volume = 0.52, jitter = 0.04, lowPass = true, minGap = 0.12 },
	CastRadiant = { id = "rbxassetid://9125960206", pitch = 1.16, volume = 0.48, jitter = 0.03, reverb = true, tailDelay = 0.09, tailKey = "PearlDrop", minGap = 0.12, startOffset = 0.09 },
	CastPrismatic = { id = "rbxassetid://9125960015", pitch = 1.24, volume = 0.50, jitter = 0.03, reverb = true, chorus = true, tailDelay = 0.08, tailKey = "CatchRare", minGap = 0.12, startOffset = 0.09 },
	RodDraw = { id = "rbxassetid://9125959472", pitch = 1.72, volume = 0.24, jitter = 0.05, minGap = 0.14 },
	RodSheathe = { id = "rbxasset://sounds/action_footsteps_plastic.mp3", pitch = 1.38, volume = 0.24, jitter = 0.04, minGap = 0.14, startOffset = 0.05 },

	-- 2. Water, Splashes, Aquarium & Poseidon's Whirlpool
	Splash = { id = "rbxassetid://9117822127", pitch = 1.05, volume = 0.56, jitter = 0.08, waterOnly = true, minGap = 0.08, rollOffMax = 110 },
	CastSplash = { id = "rbxassetid://9120588875", pitch = 1.22, volume = 0.52, jitter = 0.08, waterOnly = true, minGap = 0.08, rollOffMax = 95, startOffset = 0.05 },
	BiteSplash = { id = "rbxassetid://9114455247", pitch = 1.16, volume = 0.44, jitter = 0.07, waterOnly = true, minGap = 0.08, rollOffMax = 90, startOffset = 0.17 },
	AquariumSplash = { id = "rbxassetid://9114455247", pitch = 1.42, volume = 0.36, jitter = 0.06, waterOnly = true, minGap = 0.10, rollOffMax = 65, startOffset = 0.17 },
	AutoRodPlop = { id = "rbxassetid://9114455247", pitch = 1.52, volume = 0.24, jitter = 0.08, waterOnly = true, minGap = 0.14, rollOffMax = 55, startOffset = 0.17 },
	VortexSurge = { id = "rbxassetid://9126194638", pitch = 0.92, volume = 0.56, jitter = 0.04, waterOnly = true, lowPass = true, minGap = 0.18, startOffset = 0.36 },
	WhirlpoolRoar = { id = "rbxassetid://9126194638", pitch = 0.72, volume = 0.78, jitter = 0.03, waterOnly = true, lowPass = true, reverb = true, minGap = 0.35, rollOffMax = 160, startOffset = 0.36 },
	WhirlpoolKill = { id = "rbxassetid://9125513296", pitch = 0.80, volume = 0.82, jitter = 0.03, waterOnly = true, reverb = true, minGap = 0.35, rollOffMax = 160 },

	-- 3. Rarity-Escalating Bite Alerts & Tactile Reel Struggling
	Bite = { id = AudioConfig.Sfx.Bite, pitch = 1.32, volume = 0.44, jitter = 0.04, minGap = 0.12, startOffset = 0.15 },
	BiteRare = { id = AudioConfig.Sfx.Bite, pitch = 1.48, volume = 0.54, jitter = 0.03, minGap = 0.12, startOffset = 0.15 },
	BiteEpic = { id = AudioConfig.Sfx.Bite, pitch = 1.66, volume = 0.62, jitter = 0.02, reverb = true, minGap = 0.12, startOffset = 0.15 },
	BiteBoss = { id = AudioConfig.Sfx.CatchLegendary, pitch = 1.0, volume = 0.68, jitter = 0.01, reverb = true, tailDelay = 0.08, tailKey = "Horn", minGap = 0.20, startOffset = 0.09 },
	ReelClick = { id = AudioConfig.Sfx.ReelClick, pitch = 1.0, volume = 0.34, jitter = 0.02, minGap = 0.045 },
	ReelTapManual = { id = AudioConfig.Sfx.ReelClick, pitch = 1.0, volume = 0.36, jitter = 0.015, minGap = 0.045 },
	ReelTapAuto = { id = AudioConfig.Sfx.TabSwitch, pitch = 1.05, volume = 0.18, jitter = 0.02, minGap = 0.08 },
	DragStrain = { id = "rbxassetid://9125412528", pitch = 1.45, volume = 0.32, jitter = 0.05, minGap = 0.16 },
	EarlyPull = { id = "rbxassetid://9113611449", pitch = 1.62, volume = 0.34, jitter = 0.05, minGap = 0.12 },
	LineSnap = { id = "rbxassetid://9113612424", pitch = 1.38, volume = 0.56, jitter = 0.04, tailDelay = 0.03, tailKey = "LineSnapCrack", minGap = 0.15 },
	LineSnapCrack = { id = "rbxassetid://9117818797", pitch = 1.65, volume = 0.34, jitter = 0.04, minGap = 0.05 },
	Escape = { id = AudioConfig.Sfx.UiError, pitch = 0.94, volume = 0.36, jitter = 0.02, minGap = 0.15 },

	-- 4. Distinct Per-Rarity Catch Signatures + Giant Bass Impact
	Catch = { id = AudioConfig.Sfx.CatchCommon, pitch = 1.28, volume = 0.46, jitter = 0.05, minGap = 0.08 },
	CatchCommon = { id = AudioConfig.Sfx.CatchCommon, pitch = 1.28, volume = 0.46, jitter = 0.05, minGap = 0.08 },
	UncommonChime = { id = AudioConfig.Sfx.CatchUncommon, pitch = 1.12, volume = 0.50, jitter = 0.03, minGap = 0.08, startOffset = 0.15 },
	CatchUncommon = { id = AudioConfig.Sfx.CatchUncommon, pitch = 1.12, volume = 0.52, jitter = 0.03, minGap = 0.08, startOffset = 0.15 },
	RareJingle = { id = AudioConfig.Sfx.CatchRare, pitch = 1.0, volume = 0.58, jitter = 0.015, minGap = 0.10, startOffset = 0.09 },
	CatchRare = { id = AudioConfig.Sfx.CatchRare, pitch = 1.0, volume = 0.58, jitter = 0.015, minGap = 0.10, startOffset = 0.09 },
	RareHarmonic = { id = AudioConfig.Sfx.CatchEpic, pitch = 1.0, volume = 0.62, jitter = 0.015, minGap = 0.10 },
	CatchEpic = { id = AudioConfig.Sfx.CatchEpic, pitch = 1.0, volume = 0.64, jitter = 0.015, minGap = 0.12 },
	LegendaryBell = { id = AudioConfig.Sfx.CatchLegendary, pitch = 1.0, volume = 0.68, jitter = 0.01, minGap = 0.15, startOffset = 0.09 },
	CatchLegendary = { id = AudioConfig.Sfx.CatchLegendary, pitch = 1.0, volume = 0.68, jitter = 0.01, minGap = 0.15, startOffset = 0.09 },
	MythicChord = { id = AudioConfig.Sfx.CatchMythic, pitch = 1.0, volume = 0.66, jitter = 0.01, minGap = 0.20 },
	CatchMythic = { id = AudioConfig.Sfx.CatchMythic, pitch = 1.0, volume = 0.68, jitter = 0.01, minGap = 0.20 },
	GiantImpact = { id = "rbxassetid://9125513296", pitch = 0.78, volume = 0.72, jitter = 0.03, lowPass = true, reverb = true, minGap = 0.20 },

	-- 5. Economy, Shop, Quartermaster, Claiming, Potions, Level-Up & World
	Coin = { id = AudioConfig.Sfx.Coin, pitch = 1.0, volume = 0.46, jitter = 0.03, minGap = 0.06, startOffset = 0.05 },
	CoinCascade = { id = AudioConfig.Sfx.CoinCascade, pitch = 1.0, volume = 0.68, jitter = 0.02, minGap = 0.12 },
	CashRegister = { id = AudioConfig.Sfx.CashRegister, pitch = 1.0, volume = 0.56, jitter = 0.015, minGap = 0.14 },
	ShopBuy = { id = AudioConfig.Sfx.ShopBuy, pitch = 1.0, volume = 0.56, jitter = 0.015, minGap = 0.12, startOffset = 0.07 },
	PearlDrop = { id = AudioConfig.Sfx.PearlDrop, pitch = 1.42, volume = 0.46, jitter = 0.03, reverb = true, minGap = 0.10 },
	Upgrade = { id = AudioConfig.Sfx.Upgrade, pitch = 1.0, volume = 0.56, jitter = 0.015, minGap = 0.10 },
	UpgradeTop = { id = AudioConfig.Sfx.CatchEpic, pitch = 1.06, volume = 0.48, jitter = 0.015, minGap = 0.10 },
	LevelUp = { id = AudioConfig.Sfx.LevelUp, pitch = 1.0, volume = 0.64, jitter = 0.01, minGap = 0.30 },
	RewardSparkle = { id = AudioConfig.Sfx.PearlDrop, pitch = 1.56, volume = 0.36, jitter = 0.05, reverb = true, minGap = 0.08 },
	PotionGlug = { id = AudioConfig.Sfx.PotionGlug, pitch = 1.0, volume = 0.44, jitter = 0.02, minGap = 0.08 },
	PotionDrink = {
		id = AudioConfig.Sfx.PotionDrink,
		pitch = 1.0,
		volume = 0.50,
		jitter = 0.015,
		minGap = 0.15,
		startOffset = 0.11,
		sequence = {
			{ delay = 0.14, key = "PotionGlug", pitchMult = 1.0, volumeScale = 0.95 },
		},
	},
	MegaPotionDrink = {
		id = AudioConfig.Sfx.MegaPotionDrink,
		pitch = 0.94,
		volume = 0.54,
		jitter = 0.015,
		chorus = true,
		minGap = 0.15,
		startOffset = 0.11,
		sequence = {
			{ delay = 0.14, key = "PotionGlug", pitchMult = 0.94, volumeScale = 1.0 },
		},
	},
	DailyClaim = { id = AudioConfig.Sfx.DailyClaim, pitch = 1.0, volume = 0.56, jitter = 0.015, minGap = 0.15 },
	DailyJackpotClaim = { id = AudioConfig.Sfx.DailyJackpotClaim, pitch = 1.0, volume = 0.60, jitter = 0.01, minGap = 0.25 },
	MilestoneClaim = { id = AudioConfig.Sfx.MilestoneClaim, pitch = 1.0, volume = 0.58, jitter = 0.015, minGap = 0.15 },
	OfflineClaim = { id = AudioConfig.Sfx.OfflineClaim, pitch = 1.0, volume = 0.58, jitter = 0.015, minGap = 0.20, startOffset = 0.07 },
	FusionMutated = { id = AudioConfig.Sfx.CatchMythic, pitch = 1.02, volume = 0.64, jitter = 0.01, chorus = true, minGap = 0.25 },
	FusionNormal = { id = AudioConfig.Sfx.CatchUncommon, pitch = 0.96, volume = 0.56, jitter = 0.03, reverb = true, minGap = 0.20, startOffset = 0.15 },
	TeleportWhoosh = { id = "rbxassetid://9126015484", pitch = 1.22, volume = 0.54, jitter = 0.03, reverb = true, tailDelay = 0.10, tailKey = "PearlDrop", minGap = 0.25 },
	Stock = { id = "rbxasset://sounds/action_footsteps_plastic.mp3", pitch = 1.24, volume = 0.48, jitter = 0.06, minGap = 0.08 },
	Horn = { id = "rbxassetid://12222200", pitch = 0.52, volume = 0.62, jitter = 0.02, reverb = true, minGap = 0.30, rollOffMax = 180 },
	Chomp = { id = "rbxassetid://12222058", pitch = 0.85, volume = 0.78, jitter = 0.04, minGap = 0.25, rollOffMax = 120 },
	BoulderCrush = { id = AudioConfig.Sfx.BoulderCrush, pitch = 1.0, volume = 0.84, jitter = 0.02, reverb = true, minGap = 0.30, rollOffMax = 150, startOffset = 0.07 },

	-- 6. Crisp Distinct UI Interaction Audio Palette
	UiClick = { id = AudioConfig.Sfx.UiClick, pitch = 1.0, volume = 0.28, jitter = 0.02, minGap = 0.04 },
	UiHover = { id = AudioConfig.Sfx.UiHover, pitch = 1.0, volume = 0.12, jitter = 0.02, minGap = 0.055 },
	TabSwitch = { id = AudioConfig.Sfx.TabSwitch, pitch = 1.0, volume = 0.26, jitter = 0.02, minGap = 0.05 },
	MenuOpen = { id = "rbxassetid://9126015484", pitch = 1.58, volume = 0.18, jitter = 0.03, minGap = 0.08 },
	MenuClose = { id = "rbxassetid://9126015484", pitch = 1.02, volume = 0.16, jitter = 0.03, minGap = 0.08 },
	ToggleOn = { id = AudioConfig.Sfx.CatchCommon, pitch = 1.42, volume = 0.30, jitter = 0.02, minGap = 0.06 },
	ToggleOff = { id = AudioConfig.Sfx.CatchCommon, pitch = 0.90, volume = 0.26, jitter = 0.02, minGap = 0.06 },
	AutoFishOn = { id = "rbxassetid://9119717523", pitch = 1.18, volume = 0.44, jitter = 0.02, minGap = 0.06, tailDelay = 0.065, tailKey = "AutoFishEngageTail" },
	AutoFishEngageTail = { id = AudioConfig.Sfx.PearlDrop, pitch = 1.38, volume = 0.24, jitter = 0.02, reverb = true, minGap = 0.06 },
	AutoFishOff = { id = "rbxassetid://9119717523", pitch = 0.78, volume = 0.36, jitter = 0.02, lowPass = true, minGap = 0.06, tailDelay = 0.055, tailKey = "AutoFishDisengageTail" },
	AutoFishDisengageTail = { id = "rbxassetid://9125478705", pitch = 0.86, volume = 0.16, jitter = 0.02, minGap = 0.06 },
	SettingsOn = { id = AudioConfig.Sfx.UiHover, pitch = 1.06, volume = 0.22, jitter = 0.02, minGap = 0.05 },
	SettingsOff = { id = AudioConfig.Sfx.UiHover, pitch = 0.94, volume = 0.20, jitter = 0.02, minGap = 0.05 },
	FishLock = { id = "rbxassetid://9125478705", pitch = 1.38, volume = 0.38, jitter = 0.03, minGap = 0.06 },
	FishUnlock = { id = "rbxassetid://9125478705", pitch = 0.88, volume = 0.34, jitter = 0.03, minGap = 0.06 },
	UiError = { id = AudioConfig.Sfx.UiError, pitch = 1.0, volume = 0.36, jitter = 0.015, minGap = 0.12 },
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
local activeCastRodLevel: number = 1
local activeBiteGui: BillboardGui? = nil
local activeBobberConn: RBXScriptConnection? = nil
local activePoseidonWhirlpool: Part? = nil
local activePoseidonStormWrap: MeshPart? = nil
local activeAquaTideRing: Part? = nil
local activeBobberLight: PointLight? = nil
local activeLineBaseW0: number = 0.12
local activeLineBaseW1: number = 0.095
local activeLineBaseTexSpeed: number = 3.0
local reelTapSurge: number = 0
local lastReelTapSparkAt: number = 0
local bobberLandPos: Vector3 = Vector3.zero
local bobberPullFrac = 0
local bobberIsBiting = false
local bobberIsThrashing = false
local bobberIsTelegraph = false
local bobberBiteRarity = "Common"
local bobberLastRipple = 0
local bobberLastLineSpray = 0
local hooksetStartedAt = 0

-- Verified zero-warning VFX Studio plugin textures shared across Rod Models, Hook Caster, Cast Lines & Water Vortexes!
local POSEIDON_VFX_TEX = {
	WaterRibbonBeam = "rbxassetid://12402893521",
	EnergyCoreBeam = "rbxassetid://74970414136395",
	WaterSlash = "rbxassetid://13189665112",
	SeafoamPuff = "rbxassetid://131917326401050",
	BubbleRing = "rbxassetid://86803327592449",
	WaterDroplet = "rbxassetid://79998832137235",
	SwirlVortexRing = "rbxassetid://12386390257",
	SwirlSeafoamCloud = "rbxassetid://12402864591",
	SwirlWhirlpool = "rbxassetid://14186707980",
	SwirlMaelstrom = "rbxassetid://243432382",
	DiamondSparkle = "rbxasset://textures/particles/sparkles_main.dds",
}

local function getPoseidonPerfTier(): number
	return PerfConfig.getTier(localPlayer)
end

local function setBobberFlightVfxEnabled(bobberRoot: Part?, enabled: boolean)
	if not bobberRoot or not bobberRoot.Parent then
		return
	end
	for _, child in ipairs(bobberRoot:GetChildren()) do
		if child:IsA("Trail") then
			child.Enabled = enabled
		elseif child:IsA("ParticleEmitter") then
			if child.Name == "BaitCometSparks" or child.Name == "BaitCometSparksSub" or child.Name == "HookFlightSlipstream" then
				child.Enabled = enabled
			end
		end
	end
end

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
	phase: "None" | "Cast" | "Hold" | "Biting" | "Land" | "Escape" | "DrawRod" | "SheatheRod",
	castStyle: "Classic" | "Power" | "Prismatic",
	rodId: string?,
	phaseStart: number,
	yankImpulse: number,
	crankPhase: number,
	curPose: RigPoseAngles,
	celebrateRarity: string,
	escapeReason: string?,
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

local sfxLastPlayedAt: { [string]: number } = {}
local sfxPoolFolder: Folder? = nil
local sfxVoicePool: { [string]: { voices: { Sound }, cursor: number } } = {}
local rareSparkleVoices: { Sound } = {}
local rareSparkleCursor = 0
local spatialSfxHosts: { { part: Part, sound: Sound } } = {}
local spatialSfxCursor = 0
local coinComboCount = 0
local lastCoinComboAt = 0

local RAPID_SFX_KEYS: { [string]: boolean } = {
	UiClick = true,
	UiHover = true,
	TabSwitch = true,
	ReelClick = true,
	ReelTapManual = true,
	ReelTapAuto = true,
	Coin = true,
	CoinCascade = true,
	Bite = true,
	Catch = true,
	CatchCommon = true,
}

local function getSfxGroup(): SoundGroup
	local existing = SoundService:FindFirstChild("HarborSfxGroup")
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local g = Instance.new("SoundGroup")
	g.Name = "HarborSfxGroup"
	g.Volume = 1.0
	g.Parent = SoundService
	return g
end

local function attachSfxDsp(sound: Sound, def: SfxDef)
	if def.reverb then
		local rev = Instance.new("ReverbSoundEffect")
		rev.DecayTime = 1.35
		rev.Density = 0.72
		rev.Diffusion = 0.8
		rev.WetLevel = -9
		rev.DryLevel = 0
		rev.Parent = sound
	end
	if def.chorus then
		local ch = Instance.new("ChorusSoundEffect")
		ch.Depth = 0.25
		ch.Mix = 0.35
		ch.Rate = 1.2
		ch.Parent = sound
	end
	if def.lowPass then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain = -9
		eq.MidGain = -1.5
		eq.LowGain = 5
		eq.Parent = sound
	end
end

local function getOrCreateSfxPoolFolder(): Folder
	if sfxPoolFolder and sfxPoolFolder.Parent then
		return sfxPoolFolder
	end
	local existing = SoundService:FindFirstChild("_HarborSfxPool")
	if existing and existing:IsA("Folder") then
		sfxPoolFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "_HarborSfxPool"
	f.Parent = SoundService
	sfxPoolFolder = f
	return f
end

local function createPooledVoice(key: string, def: SfxDef, idx: number, poolFolder: Folder, group: SoundGroup): Sound
	local s = Instance.new("Sound")
	s.Name = key .. "_" .. tostring(idx)
	s.SoundId = def.id
	s.SoundGroup = group
	s.Volume = def.volume
	s.PlaybackSpeed = def.pitch
	attachSfxDsp(s, def)
	s.Parent = poolFolder
	return s
end

local function ensureKeyPool(key: string, def: SfxDef): { voices: { Sound }, cursor: number }
	local entry = sfxVoicePool[key]
	if entry and #entry.voices > 0 and entry.voices[1].Parent ~= nil then
		return entry
	end
	local poolFolder = getOrCreateSfxPoolFolder()
	local group = getSfxGroup()
	local voiceCount = if RAPID_SFX_KEYS[key] then 3 else 2
	local voices: { Sound } = {}
	for i = 1, voiceCount do
		table.insert(voices, createPooledVoice(key, def, i, poolFolder, group))
	end
	local created = { voices = voices, cursor = 0 }
	sfxVoicePool[key] = created
	return created
end

local function initSfxPools()
	local poolFolder = getOrCreateSfxPoolFolder()
	local group = getSfxGroup()
	local uniqueIds: { string } = {}
	local seenIds: { [string]: boolean } = {}

	for key, def in pairs(SFX) do
		ensureKeyPool(key, def)
		if type(def.id) == "string" and def.id ~= "" and not seenIds[def.id] then
			seenIds[def.id] = true
			table.insert(uniqueIds, def.id)
		end
	end

	-- Pre-warm 4-voice RareSparkle arpeggio pool
	table.clear(rareSparkleVoices)
	local sparkleId = "rbxassetid://106443875576213"
	for i = 1, 4 do
		local s = Instance.new("Sound")
		s.Name = "RareSparkle_" .. tostring(i)
		s.SoundId = sparkleId
		s.SoundGroup = group
		s.Volume = 0.28
		s.Parent = poolFolder
		table.insert(rareSparkleVoices, s)
	end
	if not seenIds[sparkleId] then
		seenIds[sparkleId] = true
		table.insert(uniqueIds, sparkleId)
	end

	-- Pre-warm 10 reusable 3D spatial audio host parts inside effectsFolder
	table.clear(spatialSfxHosts)
	local spatialParent: Instance = if effectsFolder and effectsFolder.Parent then effectsFolder else workspace
	for i = 1, 10 do
		local host = Instance.new("Part")
		host.Name = "SpatialSfxHost_" .. tostring(i)
		host.Size = Vector3.new(0.2, 0.2, 0.2)
		host.Transparency = 1
		host.Anchored = true
		host.CanCollide = false
		host.CanQuery = false
		host.CanTouch = false
		host.CastShadow = false
		host.CFrame = CFrame.new(0, -500, 0)
		host.Parent = spatialParent

		local snd = Instance.new("Sound")
		snd.Name = "SpatialVoice"
		snd.SoundGroup = group
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.RollOffMinDistance = 16
		snd.RollOffMaxDistance = 95
		snd.Parent = host
		table.insert(spatialSfxHosts, { part = host, sound = snd })
	end

	-- Dedicated audio-only PreloadAsync using ephemeral dummy Sound probes so persistent pool voices remain untouched
	task.spawn(function()
		local probeFolder = Instance.new("Folder")
		probeFolder.Name = "_HarborSfxPreloadTmp"
		probeFolder.Parent = SoundService
		local probes: { Instance } = {}
		for idx, soundId in ipairs(uniqueIds) do
			local p = Instance.new("Sound")
			p.Name = "Probe_" .. tostring(idx)
			p.SoundId = soundId
			p.Volume = 0
			p.Parent = probeFolder
			table.insert(probes, p)
		end
		pcall(function()
			ContentProvider:PreloadAsync(probes)
		end)
		if probeFolder.Parent then
			probeFolder:Destroy()
		end
	end)
end

function EffectsController.getSfxRegistry(): { [string]: SfxDef }
	return SFX
end

export type PlaySoundOpts = {
	pitchOverride: number?,
	pitchMult: number?,
	volumeScale: number?,
}

-- Unified UI click/tab/toggle sound group: shares _HarborLastUiClickAt debounce with ChunkyUI.playUiClick()
-- so clicking any tab, card, or toggle button NEVER plays double click SFX!
local UI_CLICK_GROUP: { [string]: boolean } = {
	UiClick = true,
	TabSwitch = true,
	ToggleOn = true,
	ToggleOff = true,
	SettingsOn = true,
	SettingsOff = true,
}

function EffectsController.playSound(key: string, opts: PlaySoundOpts?)
	if isMuted then
		return
	end
	local def = SFX[key]
	if not def then
		return
	end
	local now = os.clock()
	if UI_CLICK_GROUP[key] then
		local globalLast = tonumber(SoundService:GetAttribute("_HarborLastUiClickAt")) or 0
		if (now - globalLast) < 0.09 then
			return
		end
		SoundService:SetAttribute("_HarborLastUiClickAt", now)
	end
	local gap = def.minGap or 0
	if gap > 0 and (now - (sfxLastPlayedAt[key] or 0)) < gap then
		return
	end
	sfxLastPlayedAt[key] = now

	pcall(function()
		local entry = ensureKeyPool(key, def)
		entry.cursor = (entry.cursor % #entry.voices) + 1
		local sound = entry.voices[entry.cursor]
		sound:Stop()
		sound.Volume = def.volume * (if opts and opts.volumeScale then opts.volumeScale else 1)
		local jit = def.jitter or 0
		local delta = if jit > 0 then ((math.random() - 0.5) * 2 * jit) else 0
		local basePitch = if opts and opts.pitchOverride then opts.pitchOverride else (def.pitch * (if opts and opts.pitchMult then opts.pitchMult else 1))
		sound.PlaybackSpeed = math.clamp(basePitch + delta, 0.25, 3.0)
		sound.TimePosition = def.startOffset or 0
		sound:Play()
	end)

	if def.sequence then
		for _, step in ipairs(def.sequence) do
			task.delay(step.delay, function()
				EffectsController.playSound(step.key, {
					pitchMult = step.pitchMult,
					volumeScale = step.volumeScale,
				})
			end)
		end
	elseif def.tailKey and def.tailDelay then
		local tKey = def.tailKey
		task.delay(def.tailDelay, function()
			EffectsController.playSound(tKey)
		end)
	end
end

-- True 3D Spatial World Audio (reuses pre-warmed SpatialSfxHost ring buffer for zero-latency playback!)
function EffectsController.playSoundAt(key: string, worldPos: Vector3, opts: PlaySoundOpts?)
	if isMuted then
		return
	end
	local def = SFX[key]
	if not def then
		return
	end
	local now = os.clock()
	local gap = def.minGap or 0
	local spatialKey = "3D:" .. key
	if gap > 0 and (now - (sfxLastPlayedAt[spatialKey] or 0)) < gap then
		return
	end
	sfxLastPlayedAt[spatialKey] = now

	pcall(function()
		if #spatialSfxHosts == 0 then
			initSfxPools()
		end
		spatialSfxCursor = (spatialSfxCursor % #spatialSfxHosts) + 1
		local slot = spatialSfxHosts[spatialSfxCursor]
		if not slot or not slot.part.Parent then
			return
		end
		slot.part.CFrame = CFrame.new(worldPos)
		local sound = slot.sound
		sound:Stop()
		if sound.SoundId ~= def.id then
			sound.SoundId = def.id
		end
		sound.SoundGroup = getSfxGroup()
		sound.Volume = def.volume * (if opts and opts.volumeScale then opts.volumeScale else 1)
		sound.RollOffMaxDistance = def.rollOffMax or 95
		local jit = def.jitter or 0
		local delta = if jit > 0 then ((math.random() - 0.5) * 2 * jit) else 0
		local basePitch = if opts and opts.pitchOverride then opts.pitchOverride else (def.pitch * (if opts and opts.pitchMult then opts.pitchMult else 1))
		sound.PlaybackSpeed = math.clamp(basePitch + delta, 0.25, 3.0)
		sound.TimePosition = def.startOffset or 0
		sound:Play()
	end)
end

-- Plays a unique cast whoosh tailored to the player's equipped rod tier!
function EffectsController.playRodCastSound(rodId: string?)
	if rodId == "PoseidonRod" then
		EffectsController.playSound("CastPower", { pitchOverride = 0.78 })
		EffectsController.playSound("BiteSplash", { pitchOverride = 1.22 })
	elseif rodId == "AquaRod" then
		EffectsController.playSound("CastPower", { pitchOverride = 0.94 })
		EffectsController.playSound("BiteSplash", { pitchOverride = 1.38 })
	elseif rodId == "PrismaticIndexRod" then
		EffectsController.playSound("CastPrismatic")
	elseif rodId == "GoldenBrickRod" then
		EffectsController.playSound("CastRadiant")
	elseif rodId == "CaptainRod" or rodId == "CoralStriker" then
		EffectsController.playSound("CastPower")
	elseif rodId == "TealSpinner" then
		EffectsController.playSound("CastSpinner")
	else
		EffectsController.playSound("Cast")
	end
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

-- Stylized Dual-Layer Sweeping Energy Slash off the RodTip during the overhead whip throw!
-- (Ref: high-contrast white-hot razor core + vibrant outer energy arc + sparkling whip motes)
local function flashRodThrowTrail(char: Model?): boolean
	if not char then
		return false
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("RodId") == nil then
		return false
	end
	local tip = tool:FindFirstChild("Tip", true)
	if not (tip and tip:IsA("BasePart")) then
		return false
	end
	local rodId = tostring(tool:GetAttribute("RodId") or "StarterRod")
	local rodLvl = math.clamp(math.floor(tonumber(tool:GetAttribute("RodLevel")) or 1), 1, 5)
	local ep = RodModelBuilder.getEnergyPalette(rodId)
	local isPrism = (rodId == "PrismaticIndexRod")
	local outerHalfW = 0.34 + (rodLvl - 1) * 0.065 + (if isPrism then 0.14 else 0)
	local coreHalfW = outerHalfW * 0.36

	local aOuter0 = Instance.new("Attachment")
	aOuter0.Name = "SlashOuter0"
	aOuter0.Position = Vector3.new(0, outerHalfW, 0)
	aOuter0.Parent = tip
	local aOuter1 = Instance.new("Attachment")
	aOuter1.Name = "SlashOuter1"
	aOuter1.Position = Vector3.new(0, -outerHalfW, 0)
	aOuter1.Parent = tip

	local aCore0 = Instance.new("Attachment")
	aCore0.Name = "SlashCore0"
	aCore0.Position = Vector3.new(0, coreHalfW, 0)
	aCore0.Parent = tip
	local aCore1 = Instance.new("Attachment")
	aCore1.Name = "SlashCore1"
	aCore1.Position = Vector3.new(0, -coreHalfW, 0)
	aCore1.Parent = tip

	local outerTrail = Instance.new("Trail")
	outerTrail.Name = "RodCastWhoosh"
	outerTrail.Attachment0 = aOuter0
	outerTrail.Attachment1 = aOuter1
	if isPrism then
		outerTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ep.mid),
			ColorSequenceKeypoint.new(0.35, ep.midB),
			ColorSequenceKeypoint.new(0.70, ep.accent),
			ColorSequenceKeypoint.new(1, ep.outer),
		})
	else
		outerTrail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, ep.mid),
			ColorSequenceKeypoint.new(0.55, ep.midB),
			ColorSequenceKeypoint.new(1, ep.outer),
		})
	end
	outerTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.55, 0.32),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	outerTrail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.65, 0.62),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	outerTrail.Lifetime = 0.26 + (rodLvl - 1) * 0.025
	outerTrail.LightEmission = 0.95
	outerTrail.LightInfluence = 0
	outerTrail.FaceCamera = true
	outerTrail.Parent = tip

	local coreTrail = Instance.new("Trail")
	coreTrail.Name = "RodCastWhooshCore"
	coreTrail.Attachment0 = aCore0
	coreTrail.Attachment1 = aCore1
	coreTrail.Color = ColorSequence.new(ep.core, ep.accent)
	coreTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(0.5, 0.22),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	coreTrail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	coreTrail.Lifetime = 0.20 + (rodLvl - 1) * 0.02
	coreTrail.LightEmission = 1
	coreTrail.LightInfluence = 0
	coreTrail.FaceCamera = true
	coreTrail.Parent = tip

	local whipSparks = Instance.new("ParticleEmitter")
	whipSparks.Name = "RodCastWhipSparks"
	whipSparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, ep.core),
		ColorSequenceKeypoint.new(0.4, ep.mid),
		ColorSequenceKeypoint.new(1, ep.outer),
	})
	whipSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	whipSparks.Squash = NumberSequence.new(0.45)
	whipSparks.Lifetime = NumberRange.new(0.20, 0.42)
	whipSparks.Speed = NumberRange.new(2.0, 5.5)
	whipSparks.Drag = 4.0
	whipSparks.SpreadAngle = Vector2.new(180, 180)
	whipSparks.LightEmission = 1
	whipSparks.Rate = if isPrism then 42 elseif rodLvl >= 4 then 30 else 20
	whipSparks.Parent = tip

	task.delay(0.40, function()
		if outerTrail.Parent then outerTrail.Enabled = false end
		if coreTrail.Parent then coreTrail.Enabled = false end
		if whipSparks.Parent then whipSparks.Enabled = false end
	end)
	task.delay(0.85, function()
		if outerTrail.Parent then outerTrail:Destroy() end
		if coreTrail.Parent then coreTrail:Destroy() end
		if whipSparks.Parent then whipSparks:Destroy() end
		if aOuter0.Parent then aOuter0:Destroy() end
		if aOuter1.Parent then aOuter1:Destroy() end
		if aCore0.Parent then aCore0:Destroy() end
		if aCore1.Parent then aCore1:Destroy() end
	end)
	return true
end

-- Rarity-tinted stylized Bite-Charge plasma aura + crackling arc on the held rod tip while struggling with a fish!
local BITE_CHARGE_NAMES = {
	"RodBiteChargeFx",
	"RodBiteChargeLight",
	"RodBitePlasmaArc",
	"RodBiteArcA",
	"RodBiteArcB",
}

local function scrubBiteChargeOnTool(tool: Instance)
	if not tool:IsA("Tool") then
		return
	end
	local tip = tool:FindFirstChild("Tip", true)
	if not tip then
		return
	end
	for _, n in ipairs(BITE_CHARGE_NAMES) do
		local old = tip:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
end

local function clearRodBiteCharge(char: Model?)
	if not char then
		return
	end
	for _, child in ipairs(char:GetChildren()) do
		scrubBiteChargeOnTool(child)
	end
	local plr = Players:GetPlayerFromCharacter(char)
	local bp = if plr then plr:FindFirstChildOfClass("Backpack") else nil
	if bp then
		for _, child in ipairs(bp:GetChildren()) do
			scrubBiteChargeOnTool(child)
		end
	end
end

local function attachRodBiteCharge(char: Model?, rarity: string)
	clearRodBiteCharge(char)
	if not char then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("RodId") == nil then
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
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.35, tier.color),
		ColorSequenceKeypoint.new(1, tier.color:Lerp(Color3.fromRGB(16, 18, 48), 0.55)),
	})
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.25, if isHigh then 0.34 else 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.20, 0.02),
		NumberSequenceKeypoint.new(0.75, 0.40),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.Squash = NumberSequence.new(0.45)
	em.Lifetime = NumberRange.new(0.24, 0.52)
	em.Rate = if rarity == "Mythic" then 36 elseif rarity == "Legendary" then 28 elseif isHigh then 20 else 12
	em.Speed = NumberRange.new(2.2, if isHigh then 5.6 else 3.4)
	em.Drag = 3.2
	em.Acceleration = Vector3.new(0, 2.8, 0)
	em.SpreadAngle = Vector2.new(180, 180)
	em.LightEmission = 1
	em.LightInfluence = 0
	em.Parent = tip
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
	if isMuted or SoundService:GetAttribute("_HarborSfxMuted") == true then
		return
	end
	local rawVol = SoundService:GetAttribute("_HarborSfxVolume")
	local userMult = if type(rawVol) == "number" then math.clamp(rawVol, 0, 1) else 1.0
	local pitches = if rarity == "Mythic"
		then { 1.45, 1.72, 2.05, 2.38 }
		elseif rarity == "Legendary" then { 1.42, 1.75, 2.12 }
		elseif rarity == "Epic" then { 1.38, 1.72, 2.04 }
		else { 1.35, 1.68 }
	for i, pitch in ipairs(pitches) do
		task.delay((i - 1) * 0.085, function()
			pcall(function()
				if #rareSparkleVoices > 0 then
					rareSparkleCursor = (rareSparkleCursor % #rareSparkleVoices) + 1
					local s = rareSparkleVoices[rareSparkleCursor]
					if s and s.Parent then
						s:Stop()
						s.Volume = 0.28 * userMult
						s.PlaybackSpeed = pitch
						s.TimePosition = 0
						s:Play()
					end
				end
			end)
		end)
	end
end

-- Sleek streaking plasma bolt zipping from RodTip down the line on each reel tap!
local function spawnLineTensionSpark(startPos: Vector3, endPos: Vector3, color: Color3)
	local orb = Instance.new("Part")
	orb.Name = "ReelLineSpark"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(0.28, 0.28, 0.28)
	orb.Color = Color3.fromRGB(255, 255, 255)
	orb.Material = Enum.Material.Neon
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.CastShadow = false
	orb.CFrame = CFrame.new(startPos)
	orb.Parent = effectsFolder

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.22, 0)
	a0.Parent = orb
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.22, 0)
	a1.Parent = orb
	local bolt = Instance.new("Trail")
	bolt.Attachment0 = a0
	bolt.Attachment1 = a1
	bolt.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.45, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.fromRGB(24, 18, 64), 0.5)),
	})
	bolt.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	bolt.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	bolt.Lifetime = 0.14
	bolt.LightEmission = 1
	bolt.LightInfluence = 0
	bolt.FaceCamera = true
	bolt.Parent = orb

	local tw = TweenService:Create(orb, TweenInfo.new(0.17, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(endPos),
		Size = Vector3.new(0.06, 0.06, 0.06),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		bolt.Enabled = false
		task.delay(0.16, function()
			if orb.Parent then
				orb:Destroy()
			end
		end)
	end)
end

local function resetRodFlex(char: Model?)
	if not char or not char.Parent then
		return
	end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("RodId") == nil then
		return
	end
	local idCF = CFrame.new()
	for _, jName in ipairs({ "RodFlex_1", "RodFlex_2", "RodFlex_3", "RodFlex_4", "ReelCrankJoint" }) do
		local j = tool:FindFirstChild(jName, true)
		if j and j:IsA("Motor6D") then
			j.Transform = idCF
		end
	end
end

local function updateRodFlex(rig: FishingRigState, now: number)
	local tool = rig.character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("RodId") == nil then
		return
	end
	local f1 = tool:FindFirstChild("RodFlex_1", true)
	local f2 = tool:FindFirstChild("RodFlex_2", true)
	local f3 = tool:FindFirstChild("RodFlex_3", true)
	local f4 = tool:FindFirstChild("RodFlex_4", true)
	local crank = tool:FindFirstChild("ReelCrankJoint", true)

	local totalPitchDeg = 0
	local totalYawDeg = 0
	local elapsed = now - rig.phaseStart
	local rid = rig.rodId or tostring(tool:GetAttribute("RodId") or "")
	local isAquaRod = (rid == "AquaRod")
	local isPoseidonRod = (rid == "PoseidonRod")

	if rig.phase == "Cast" then
		local style = rig.castStyle or "Classic"
		local isHeavy = (style == "Power" or style == "Prismatic" or rid == "CoralStriker")
		local loadAmp = if isPoseidonRod then 26 elseif isAquaRod then 22 elseif isHeavy then 24 else 18
		local whipAmp = if isPoseidonRod then 27 elseif isAquaRod then 25 else 24
		local ringFreq = if isAquaRod then 25 elseif isPoseidonRod then 19 else 21
		if elapsed < 0.22 then
			local f = elapsed / 0.22
			totalPitchDeg = loadAmp * math.sin(f * math.pi * 0.5)
		elseif elapsed < 0.34 then
			local f = (elapsed - 0.22) / 0.12
			totalPitchDeg = loadAmp - (loadAmp + whipAmp) * math.sin(f * math.pi * 0.5)
		else
			local tRing = elapsed - 0.34
			totalPitchDeg = -whipAmp * math.exp(-6.2 * tRing) * math.cos(ringFreq * tRing)
		end
	elseif rig.phase == "Escape" then
		local tEsc = elapsed
		totalPitchDeg = (if isPoseidonRod then 32 else 28) * math.exp(-5.2 * tEsc) * math.cos((if isAquaRod then 29 else 26) * tEsc)
	elseif rig.phase == "DrawRod" then
		local f = math.clamp(elapsed / 0.38, 0, 1)
		totalPitchDeg = (if isAquaRod then -13 else -10) * math.sin(f * math.pi)
	elseif rig.phase == "Hold" then
		if isAquaRod then
			totalPitchDeg = -3.6 + math.sin(now * 3.0) * 2.5
			totalYawDeg = math.cos(now * 2.0) * 1.7
		elseif isPoseidonRod then
			totalPitchDeg = -3.8 + math.sin(now * 2.3) * 2.1
			totalYawDeg = math.cos(now * 1.5) * 1.3
		else
			totalPitchDeg = -3.0 + math.sin(now * 2.6) * 2.2
			totalYawDeg = math.cos(now * 1.7) * 1.4
		end
	elseif rig.phase == "Biting" then
		local rar = rig.biteRarity or bobberBiteRarity
		local baseBend = if rar == "Mythic" then 54
			elseif rar == "Legendary" then 48
			elseif rar == "Epic" then 42
			elseif rar == "Rare" then 36
			elseif rar == "Uncommon" then 30
			else 26
		if isPoseidonRod then
			baseBend += 5
		elseif isAquaRod then
			baseBend += 3
		end
		local thrashExtra = if (rig.character == localPlayer.Character and bobberIsThrashing) then (10 + math.sin(now * 34) * 5.5) else 0
		local hooksetKick = if (rig.character == localPlayer.Character and (now - hooksetStartedAt) < 0.20) then 10 else 0
		totalPitchDeg = -(baseBend + bobberPullFrac * 10 + rig.yankImpulse * 8 + thrashExtra + hooksetKick)

		if rig.character == localPlayer.Character and activeBobberRoot and activeBobberRoot.Parent then
			local handle = tool:FindFirstChild("Handle") :: BasePart?
			if handle then
				local toBobber = activeBobberRoot.Position - handle.Position
				local flatBobber = Vector3.new(toBobber.X, 0, toBobber.Z)
				local flatFwd = Vector3.new(handle.CFrame.LookVector.X, 0, handle.CFrame.LookVector.Z)
				if flatBobber.Magnitude > 0.5 and flatFwd.Magnitude > 0.1 then
					local rightVec = Vector3.new(-flatFwd.Unit.Z, 0, flatFwd.Unit.X)
					local sideDot = math.clamp(flatBobber.Unit:Dot(rightVec), -0.65, 0.65)
					totalYawDeg = -sideDot * 22
				end
			end
		end
	end

	-- 4-joint progressive parabolic whip curve for new articulated PoseidonRod & AquaRod, 3-joint fallback for standard rods
	if f4 and f4:IsA("Motor6D") then
		local weights4 = { 0.10, 0.20, 0.31, 0.39 }
		local joints4 = { f1, f2, f3, f4 }
		for idx, j in ipairs(joints4) do
			if j and j:IsA("Motor6D") then
				local w = weights4[idx]
				j.Transform = CFrame.Angles(math.rad(totalPitchDeg * w), math.rad(totalYawDeg * w), 0)
			end
		end
	else
		local weights = { 0.20, 0.35, 0.45 }
		local joints = { f1, f2, f3 }
		for idx, j in ipairs(joints) do
			if j and j:IsA("Motor6D") then
				local w = weights[idx]
				j.Transform = CFrame.Angles(math.rad(totalPitchDeg * w), math.rad(totalYawDeg * w), 0)
			end
		end
	end
	if crank and crank:IsA("Motor6D") then
		if rig.phase == "Biting" then
			crank.Transform = CFrame.Angles(rig.crankPhase, 0, 0)
		else
			crank.Transform = CFrame.new()
		end
	end
end

local function stepFishingRig(rig: FishingRigState, dt: number): boolean
	local m = rig.motors
	if not rig.character.Parent or not m.rShoulder or not m.rShoulder.Parent then
		restoreRigMotors(m)
		resetRodFlex(rig.character)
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

	-- Walk-safe, seat-safe & swim-safe check: bail out immediately while swimming so R6SwimController owns the rig!
	local hum = rig.character:FindFirstChildOfClass("Humanoid")
	if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then
		return
	end
	local allowLowerBody = (hum == nil) or (not hum.Sit and hum.MoveDirection.Magnitude < 0.15)

	if rig.phase == "Cast" then
		-- Realistic 4-Stage Angler Cast:
		-- 1) Two-handed backswing rod load (0.00-0.22s) -> 2) Hip-to-wrist whip + crisp 11-o'clock stop (0.22-0.34s) ->
		-- 3) Tip follow-through & left hand to reel (0.34-0.58s) -> 4) Living Hold stance!
		local style = rig.castStyle or "Classic"
		local isHeavy = (style == "Power" or style == "Prismatic" or rig.rodId == "CoralStriker")
		local loadScale = if isHeavy then 1.12 else 0.96
		blendRate = 28
		if elapsed < 0.22 then
			-- Stage 1: Backswing load with two-handed butt brace & back-foot weight shift
			local f = math.sin((elapsed / 0.22) * math.pi * 0.5)
			tRootY = -0.22 * f * loadScale
			tRootZ = 0.38 * f
			tRootPitch = -10 * f * loadScale
			tRootYaw = 30 * f * loadScale
			tRootRoll = 5 * f
			tLHipPitch = 18 * f; tLKnee = -18 * f; tLAnkle = 8 * f
			tRHipPitch = -16 * f; tRKnee = -28 * f; tRAnkle = 14 * f

			tRPitch = 122 * f * (if isHeavy then 1.05 else 0.98)
			tRYaw = -16 * f
			tRRoll = 14 * f
			tRElbow = 56 * f
			tRWrist = 34 * f
			tLPitch = 82 * f
			tLYaw = 34 * f
			tLElbow = 52 * f
			tWaistYaw = 28 * f * loadScale
			tWaistPitch = -11 * f
			tNeckPitch = 12 * f
			tNeckYaw = -12 * f
		elseif elapsed < 0.34 then
			-- Stage 2: Progressive hip-to-wrist whip halting cleanly at 11 o'clock (48 deg)!
			local f = (elapsed - 0.22) / 0.12
			local ease = 1 - (1 - f) ^ 3
			local startRPitch = 122 * (if isHeavy then 1.05 else 0.98)
			if style == "Prismatic" then
				local hopArc = math.sin(f * math.pi)
				tRootY = -0.24 * (1 - ease) + hopArc * 0.36
				tRootZ = 0.38 - 0.82 * ease
				tRootPitch = -11 + 24 * ease
				tRootYaw = 32 - 54 * ease
			else
				tRootY = -0.22 + 0.10 * math.sin(f * math.pi) + 0.08 * ease
				tRootZ = 0.38 - 0.78 * ease
				tRootPitch = -10 + 22 * ease
				tRootYaw = 30 - 50 * ease
			end
			tLHipPitch = 18 + 10 * ease; tLKnee = -18 - 14 * ease; tLAnkle = 12 * ease
			tRHipPitch = -16 - 10 * ease; tRKnee = -28 + 14 * ease; tRAnkle = -14 * ease

			-- Crisp 11-o'clock arm stop (48 deg) + wrist snap (+34 -> -28)
			tRPitch = startRPitch - (startRPitch - 48) * ease
			tRYaw = -16 * (1 - ease)
			tRRoll = 14 * (1 - ease)
			tRElbow = 56 * (1 - ease) + 14 * ease
			tRWrist = 34 - 62 * ease
			tLPitch = 82 - 34 * ease
			tLYaw = 34 - 8 * ease
			tLElbow = 52
			tWaistYaw = 28 - 44 * ease
			tWaistPitch = -11 + 21 * ease
			tNeckPitch = 12 - 18 * ease
		elseif elapsed < 0.58 then
			-- Stage 3: Natural follow-through lowering tip toward bobber while left hand glides onto reel crank
			local f = (elapsed - 0.34) / 0.24
			local ease = 1 - (1 - f) ^ 2
			tRootY = -0.10 * math.sin(f * math.pi) - 0.06 * ease
			tRootZ = -0.40 * (1 - ease)
			tRootPitch = 12 * (1 - ease)
			tRootYaw = -20 * (1 - ease) + 8 * ease
			tLHipPitch = 28 * (1 - ease) + 8 * ease; tLKnee = -32 * (1 - ease) - 12 * ease
			tRHipPitch = -26 * (1 - ease) - 6 * ease; tRKnee = -14 * (1 - ease) - 10 * ease

			tRPitch = 48 + 8 * ease + math.sin(f * math.pi) * 4
			tRElbow = 14 + 4 * ease
			tRWrist = -28 * (1 - ease)
			tLPitch = 48 - 6 * ease
			tLYaw = 28
			tLElbow = 52
			tWaistYaw = -16 * (1 - ease)
			tWaistPitch = 10 * (1 - ease)
			tNeckPitch = -8
		else
			rig.phase = "Hold"
			rig.phaseStart = now
			tRPitch = 56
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
		-- Realistic Hookset Snap (first 0.20s) -> Dynamic Pump-and-Reel Tug-of-War!
		blendRate = 24
		local isLocal = (rig.character == localPlayer.Character)
		local isHookset = isLocal and ((now - hooksetStartedAt) < 0.20)
		local thrashPull = if isLocal and bobberIsThrashing then 1.0 elseif isLocal and bobberIsTelegraph then 0.35 else 0.0
		rig.crankPhase += safeDt * (if isHookset then 4.0 else (10.5 + rig.yankImpulse * 20.0 - thrashPull * 3.5))
		local struggle = math.sin(now * (if thrashPull > 0.5 then 28 else 20)) * (5.0 + thrashPull * 4.5)

		if isHookset then
			local hf = math.sin(math.clamp((now - hooksetStartedAt) / 0.20, 0, 1) * math.pi)
			tRootY = -0.28 * hf
			tRootZ = 0.42 * hf
			tRootPitch = -16 * hf
			tRPitch = 92 + 34 * hf
			tRElbow = 36
			tRWrist = -20
			tLPitch = 62
			tLYaw = 24
			tLElbow = 48
			tWaistPitch = -18 * hf
			tNeckPitch = 10 * hf
		else
			tRootY = -0.24 - rig.yankImpulse * 0.12 - thrashPull * 0.06
			tRootZ = 0.30 + rig.yankImpulse * 0.28 - thrashPull * 0.18
			tRootPitch = -11 - rig.yankImpulse * 10 + thrashPull * 6
			tRootYaw = 10 + rig.yankImpulse * 10 - thrashPull * 6
			tLHipPitch = 24 + rig.yankImpulse * 8; tLHipRoll = -7; tLKnee = -34 - rig.yankImpulse * 10; tLAnkle = 16
			tRHipPitch = -18 - rig.yankImpulse * 6; tRHipRoll = 7; tRKnee = -30 - rig.yankImpulse * 8; tRAnkle = 16

			tRPitch = 62 + struggle + rig.yankImpulse * 48 - thrashPull * 12
			tRRoll = math.cos(now * 19) * 5.5 + (if isPrism then 10 else 0)
			tRElbow = 22 + rig.yankImpulse * 34 - thrashPull * 8
			tRWrist = -12 + rig.yankImpulse * 26
			tWaistYaw = math.sin(now * 16) * 4.5 + rig.yankImpulse * 14
			tWaistPitch = -8 - rig.yankImpulse * 14 + thrashPull * 7
			tNeckPitch = -6 + rig.yankImpulse * 12
		end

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
			resetRodFlex(rig.character)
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
	elseif rig.phase == "Escape" then
		-- Tension-release rod recoil + stumble back + defeated tip drop!
		local escDur = 0.76
		if elapsed >= escDur then
			restoreRigMotors(m)
			resetRodFlex(rig.character)
			clearPrismaticPalmAura(rig.character)
			return false
		end
		blendRate = 30
		local isTooEarly = (rig.escapeReason == "TooEarly")
		if elapsed < 0.22 then
			local f = math.sin((elapsed / 0.22) * math.pi * 0.5)
			if isTooEarly then
				tRPitch = 104 * f
				tRElbow = 36 * f
				tRWrist = 20 * f
				tWaistPitch = -8 * f
			else
				tRootY = -0.18 * f
				tRootZ = 0.42 * f
				tRootPitch = -14 * f
				tRPitch = 118 * f
				tRRoll = 12 * f
				tRElbow = 44 * f
				tRWrist = 28 * f
				tLPitch = 40 * (1 - f)
				tWaistPitch = -16 * f
				tWaistYaw = 12 * f
				tNeckPitch = 14 * f
			end
		else
			local f = (elapsed - 0.22) / (escDur - 0.22)
			local fade = 1 - f
			tRootZ = 0.42 * fade
			tRootPitch = -14 * fade
			tRPitch = (if isTooEarly then 46 else 28) * fade
			tRElbow = 16 * fade
			tWaistPitch = 8 * math.sin(f * math.pi)
			tNeckPitch = -22 * math.sin(f * math.pi)
		end
	elseif rig.phase == "DrawRod" or rig.phase == "SheatheRod" then
		-- Upper-body safe over-the-shoulder Draw / Sheathe animation (works while walking or standing!)
		local dur = 0.38
		if elapsed >= dur then
			restoreRigMotors(m)
			resetRodFlex(rig.character)
			return false
		end
		blendRate = 28
		local isDraw = (rig.phase == "DrawRod")
		local reach = math.sin(math.clamp(elapsed / dur, 0, 1) * math.pi)
		tRPitch = 152 * reach + (if isDraw and elapsed >= 0.16 then (1 - (elapsed - 0.16) / 0.22) * 32 else 0)
		tRYaw = -18 * reach
		tRRoll = 16 * reach
		tRElbow = 72 * reach
		tRWrist = 14 * reach
		tWaistYaw = 14 * reach
		tNeckYaw = -8 * reach
	else
		restoreRigMotors(m)
		resetRodFlex(rig.character)
		clearPrismaticPalmAura(rig.character)
		return false
	end

	updateRodFlex(rig, now)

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

local function getRodTipAttachmentForChar(char: Model?, allowFallback: boolean?): Attachment?
	if not char then
		return nil
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("RodId") ~= nil then
			local tip = child:FindFirstChild("Tip", true)
			if tip then
				local att = tip:FindFirstChild("RodTip")
				if att and att:IsA("Attachment") then
					return att
				end
			end
		end
	end
	if allowFallback == true then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then
			return hrp:FindFirstChildOfClass("Attachment")
		end
	end
	return nil
end

local function getRodTipAttachment(allowFallback: boolean?): Attachment?
	return getRodTipAttachmentForChar(localPlayer.Character, allowFallback)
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
					local tipAtt = getRodTipAttachmentForChar(rf.character, false)
					-- Lazily attach or re-bind remote fishing line if rod replicated 1-2 frames after Cast!
					if tipAtt then
						if rf.line and rf.line.Parent then
							if rf.line.Attachment0 ~= tipAtt then
								rf.line.Attachment0 = tipAtt
							end
						elseif rf.bobberRoot then
							local bobAtt = rf.bobberRoot.Parent and rf.bobberRoot.Parent:FindFirstChild("LineAttach", true)
							if bobAtt and bobAtt:IsA("Attachment") then
								local rId = rf.rodId or "StarterRod"
								local isRPos = (rId == "PoseidonRod")
								local isRAqua = (rId == "AquaRod")
								local isRPrism = (rId == "PrismaticIndexRod")
								local isRGold = (rId == "GoldenBrickRod")
								local b = Instance.new("Beam")
								b.Name = "RemoteFishingLine"
								b.Attachment0 = tipAtt
								b.Attachment1 = bobAtt
								if isRPos then
									b.Color = ColorSequence.new({
										ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 132, 232)),
										ColorSequenceKeypoint.new(0.45, Color3.fromRGB(64, 242, 255)),
										ColorSequenceKeypoint.new(0.85, Color3.fromRGB(248, 210, 84)),
										ColorSequenceKeypoint.new(1, Color3.fromRGB(182, 252, 255)),
									})
									b.Texture = POSEIDON_VFX_TEX.WaterRibbonBeam
									b.TextureMode = Enum.TextureMode.Wrap
									b.TextureLength = 3.2
									b.TextureSpeed = 3.2
								elseif isRAqua then
									b.Color = ColorSequence.new({
										ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 224, 255)),
										ColorSequenceKeypoint.new(0.50, Color3.fromRGB(142, 255, 184)),
										ColorSequenceKeypoint.new(1, Color3.fromRGB(236, 255, 255)),
									})
									b.Texture = POSEIDON_VFX_TEX.EnergyCoreBeam
									b.TextureMode = Enum.TextureMode.Wrap
									b.TextureLength = 2.8
									b.TextureSpeed = 3.4
								else
									b.Color = ColorSequence.new(RodModelBuilder.getEnergyPalette(rId).core, RodModelBuilder.getEnergyPalette(rId).mid)
								end
								b.Width0 = if isRPos then 0.18 elseif isRAqua then 0.16 elseif isRPrism then 0.14 elseif isRGold then 0.12 else 0.10
								b.Width1 = if isRPos then 0.14 elseif isRAqua then 0.13 elseif isRPrism then 0.11 elseif isRGold then 0.095 else 0.08
								b.LightEmission = if isRPos or isRAqua or isRPrism or isRGold then 1.0 else 0.65
								b.LightInfluence = if isRPos or isRAqua or isRPrism or isRGold then 0 else 0.2
								b.FaceCamera = true
								b.CurveSize0 = -0.35
								b.CurveSize1 = 0.35
								b.Parent = rf.bobberRoot
								rf.line = b
							end
						end
					end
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
							setBobberFlightVfxEnabled(rf.bobberRoot, true)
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
							setBobberFlightVfxEnabled(rf.bobberRoot, false)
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
	elseif rodId == "CaptainRod" or rodId == "GoldenBrickRod" or rodId == "AquaRod" or rodId == "PoseidonRod" then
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
	if activePoseidonWhirlpool then
		activePoseidonWhirlpool:Destroy()
		activePoseidonWhirlpool = nil
	end
	if activePoseidonStormWrap then
		activePoseidonStormWrap:Destroy()
		activePoseidonStormWrap = nil
	end
	if activeAquaTideRing then
		activeAquaTideRing:Destroy()
		activeAquaTideRing = nil
	end
	activeBobberLight = nil
	activeBobberRoot = nil
	bobberIsBiting = false
	bobberIsThrashing = false
	bobberIsTelegraph = false
	bobberPullFrac = 0
	reelTapSurge = 0
end

-- Bold, clearly visible MagicaVoxel Float Bobber + Per-Rod 3D MagicaVoxel Bait Lure + Flight Comet Trail!
local function buildMagicaVoxelBobber(startCF: CFrame, rodId: string?): (Model, Part, Attachment, Trail?, ParticleEmitter?)
	local rid = rodId or "StarterRod"
	local theme = RodModelBuilder.getTheme(rid)
	local isPoseidon = (rid == "PoseidonRod")
	local isAqua = (rid == "AquaRod")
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

	-- ~1.4x larger, clearly visible stepped MagicaVoxel Float (Poseidon / Aqua Tide / Prismatic Crystal / Gold / Classic Red-White!)
	local topCol = if isPoseidon then Color3.fromRGB(48, 228, 255) elseif isAqua then Color3.fromRGB(46, 246, 218) elseif isPrismatic then Color3.fromRGB(112, 240, 255) elseif isGold then Color3.fromRGB(255, 206, 48) elseif isCaptain then Color3.fromRGB(44, 98, 214) else Color3.fromRGB(238, 54, 48)
	local topMat = if isPoseidon or isAqua or isPrismatic then Enum.Material.Neon elseif isGold then Enum.Material.Metal else Enum.Material.SmoothPlastic
	local botCol = if isPoseidon then Color3.fromRGB(244, 198, 68) elseif isAqua then Color3.fromRGB(22, 30, 38) elseif isPrismatic then Color3.fromRGB(214, 146, 255) else Color3.fromRGB(246, 250, 255)
	local botMat = if isPoseidon then Enum.Material.Metal elseif isPrismatic then Enum.Material.Neon else Enum.Material.SmoothPlastic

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

	-- Leader line, sinker & curved metallic J-Hook (Gilded Royal-Gold hook & glowing cyan/emerald leader for Poseidon/Aqua!)
	local leaderCol = if isPoseidon then Color3.fromRGB(96, 244, 255) elseif isAqua then Color3.fromRGB(54, 248, 222) else Color3.fromRGB(218, 238, 255)
	local leaderMat = if isPoseidon or isAqua then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local hookCol = if isPoseidon or isAqua then Color3.fromRGB(244, 198, 68) else Color3.fromRGB(214, 224, 238)
	local hookTipCol = if isPoseidon or isAqua then Color3.fromRGB(255, 232, 128) else Color3.fromRGB(238, 246, 255)
	part("LeaderLine", Vector3.new(0.07, 0.78, 0.07), leaderCol, leaderMat, CFrame.new(0, -0.94, 0))
	part("SinkerBead", Vector3.new(0.24, 0.24, 0.24), if isPoseidon or isAqua then Color3.fromRGB(238, 188, 62) else Color3.fromRGB(108, 118, 134), Enum.Material.Metal, CFrame.new(0, -0.84, 0))
	part("HookShank", Vector3.new(0.10, 0.42, 0.10), hookCol, Enum.Material.Metal, CFrame.new(0, -1.46, 0))
	part("HookBend", Vector3.new(0.10, 0.10, 0.30), hookCol, Enum.Material.Metal, CFrame.new(0, -1.68, -0.12))
	part("HookPoint", Vector3.new(0.10, 0.28, 0.10), hookTipCol, Enum.Material.Metal, CFrame.new(0, -1.52, -0.26))

	-- VISIBLE 3D MAGICAVOXEL BAIT LURE hooked onto the J-Hook (unique per rod!)
	if isPoseidon then
		-- Bespoke Mini Sculpted Golden-Crystal Atlantean Trident Lure!
		part("BaitPoseidonShaft", Vector3.new(0.14, 0.56, 0.14), Color3.fromRGB(18, 52, 94), Enum.Material.SmoothPlastic, CFrame.new(0, -1.78, -0.16))
		part("BaitPoseidonGuard", Vector3.new(0.68, 0.16, 0.18), Color3.fromRGB(244, 198, 68), Enum.Material.Metal, CFrame.new(0, -1.96, -0.16))
		part("BaitPoseidonProngL", Vector3.new(0.13, 0.40, 0.13), Color3.fromRGB(244, 198, 68), Enum.Material.Metal, CFrame.new(-0.30, -2.14, -0.16) * CFrame.Angles(0, 0, math.rad(12)))
		part("BaitPoseidonProngR", Vector3.new(0.13, 0.40, 0.13), Color3.fromRGB(244, 198, 68), Enum.Material.Metal, CFrame.new(0.30, -2.14, -0.16) * CFrame.Angles(0, 0, math.rad(-12)))
		part("BaitPoseidonSpear", Vector3.new(0.20, 0.56, 0.18), Color3.fromRGB(72, 244, 255), Enum.Material.Neon, CFrame.new(0, -2.24, -0.16))
		part("BaitPoseidonGem", Vector3.new(0.24, 0.24, 0.24), Color3.fromRGB(196, 252, 255), Enum.Material.Neon, CFrame.new(0, -1.96, -0.16) * CFrame.Angles(0, math.rad(45), math.rad(45)))
	elseif isAqua then
		-- Bespoke Mini Sculpted Obsidian-Crescent & Electric-Cyan Aqua Tide Lure!
		part("BaitAquaCore", Vector3.new(0.26, 0.56, 0.24), Color3.fromRGB(48, 250, 255), Enum.Material.Neon, CFrame.new(0, -1.92, -0.16) * CFrame.Angles(0, math.rad(45), 0))
		part("BaitAquaCollar", Vector3.new(0.56, 0.15, 0.20), Color3.fromRGB(162, 255, 142), Enum.Material.Neon, CFrame.new(0, -1.68, -0.16))
		part("BaitAquaCrescentL", Vector3.new(0.14, 0.50, 0.20), Color3.fromRGB(18, 24, 30), Enum.Material.SmoothPlastic, CFrame.new(-0.26, -1.96, -0.16) * CFrame.Angles(0, 0, math.rad(22)))
		part("BaitAquaCrescentR", Vector3.new(0.14, 0.50, 0.20), Color3.fromRGB(18, 24, 30), Enum.Material.SmoothPlastic, CFrame.new(0.26, -1.96, -0.16) * CFrame.Angles(0, 0, math.rad(-22)))
		part("BaitAquaGem", Vector3.new(0.22, 0.22, 0.22), Color3.fromRGB(232, 255, 255), Enum.Material.Neon, CFrame.new(0, -1.92, -0.16) * CFrame.Angles(0, math.rad(45), math.rad(45)))
	elseif isPrismatic then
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

	-- Bold VFX-Studio-Textured In-Flight Hook-Caster Comet Trail, Volumetric Cross-Ribbon, Slipstream Vortex & Dynamic Light!
	local perf = getPoseidonPerfTier()
	local isEndgame = isPoseidon or isAqua
	local trailHalf = if isEndgame then 0.62 elseif isPrismatic then 0.50 else 0.40
	local c0 = Instance.new("Attachment")
	c0.Name = "TrailTop"
	c0.Position = Vector3.new(0, trailHalf, 0)
	c0.Parent = root
	local c1 = Instance.new("Attachment")
	c1.Name = "TrailBot"
	c1.Position = Vector3.new(0, -trailHalf, 0)
	c1.Parent = root

	local trailColor: ColorSequence
	if isPoseidon then
		trailColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.32, Color3.fromRGB(68, 244, 255)),
			ColorSequenceKeypoint.new(0.72, Color3.fromRGB(255, 214, 72)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 148, 244)),
		})
	elseif isAqua then
		trailColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(54, 252, 255)),
			ColorSequenceKeypoint.new(0.74, Color3.fromRGB(148, 255, 184)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 188, 232)),
		})
	elseif isPrismatic then
		trailColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 240, 255)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(216, 132, 255)),
			ColorSequenceKeypoint.new(0.70, Color3.fromRGB(128, 252, 214)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 88)),
		})
	else
		trailColor = ColorSequence.new(theme.trailColorA or Color3.fromRGB(255, 255, 255), theme.trailColorB or theme.glowColor)
	end

	local cometTrail = Instance.new("Trail")
	cometTrail.Name = "BaitCometTrail"
	cometTrail.Attachment0 = c0
	cometTrail.Attachment1 = c1
	cometTrail.Texture = if isAqua or isPrismatic then POSEIDON_VFX_TEX.EnergyCoreBeam else POSEIDON_VFX_TEX.WaterRibbonBeam
	cometTrail.TextureMode = Enum.TextureMode.Wrap
	cometTrail.TextureLength = if isEndgame then 2.8 else 2.2
	cometTrail.Color = trailColor
	cometTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.65, 0.36),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	cometTrail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.65, 0.65),
		NumberSequenceKeypoint.new(1, 0.08),
	})
	cometTrail.Lifetime = if isEndgame then 0.44 elseif isPrismatic then 0.40 else 0.28
	cometTrail.LightEmission = 1.0
	cometTrail.LightInfluence = 0
	cometTrail.Enabled = false
	cometTrail.Parent = root

	-- Second perpendicular cross-plane trail on AquaRod & PoseidonRod (PerfTier <= 2) for 3D volumetric comet from every camera angle!
	if isEndgame and perf <= 2 then
		local cx0 = Instance.new("Attachment")
		cx0.Name = "TrailLeft"
		cx0.Position = Vector3.new(-trailHalf * 0.90, 0, 0)
		cx0.Parent = root
		local cx1 = Instance.new("Attachment")
		cx1.Name = "TrailRight"
		cx1.Position = Vector3.new(trailHalf * 0.90, 0, 0)
		cx1.Parent = root
		local crossTrail = Instance.new("Trail")
		crossTrail.Name = "BaitCometTrailCross"
		crossTrail.Attachment0 = cx0
		crossTrail.Attachment1 = cx1
		crossTrail.Texture = if isPoseidon then POSEIDON_VFX_TEX.EnergyCoreBeam else POSEIDON_VFX_TEX.WaterRibbonBeam
		crossTrail.TextureMode = Enum.TextureMode.Wrap
		crossTrail.TextureLength = 2.4
		crossTrail.Color = trailColor
		crossTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.68, 0.48),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		crossTrail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		crossTrail.Lifetime = 0.36
		crossTrail.LightEmission = 1.0
		crossTrail.LightInfluence = 0
		crossTrail.Enabled = false
		crossTrail.Parent = root
	end

	-- VFX-Studio-Textured In-Flight Spark / Water-Slash Wake!
	local rateScale = if perf >= 3 then 0.32 elseif perf == 2 then 0.65 else 1.0
	local cometSparks = Instance.new("ParticleEmitter")
	cometSparks.Name = "BaitCometSparks"
	cometSparks.Texture = if isPoseidon
		then POSEIDON_VFX_TEX.WaterSlash
		elseif isAqua or isPrismatic then POSEIDON_VFX_TEX.DiamondSparkle
		else POSEIDON_VFX_TEX.WaterDroplet
	cometSparks.Color = trailColor
	cometSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isPoseidon then 0.72 elseif isAqua then 0.42 elseif isPrismatic then 0.38 else 0.26),
		NumberSequenceKeypoint.new(0.55, if isPoseidon then 0.46 else 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	cometSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(0.75, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	cometSparks.Lifetime = NumberRange.new(0.28, 0.54)
	cometSparks.Speed = NumberRange.new(1.8, 5.2)
	cometSparks.Drag = 3.0
	cometSparks.RotSpeed = NumberRange.new(-240, 240)
	cometSparks.Rotation = NumberRange.new(0, 360)
	cometSparks.SpreadAngle = Vector2.new(180, 180)
	cometSparks.LightEmission = 1.0
	cometSparks.LightInfluence = 0
	cometSparks.Rate = math.max(5, math.floor((if isEndgame then 36 elseif isPrismatic then 34 elseif isGold then 22 else 14) * rateScale))
	cometSparks.Enabled = false
	cometSparks.Parent = root

	-- Secondary High/Ultra wake (BubbleRing on PoseidonRod, stretched VelocityParallel energy droplets on AquaRod!)
	if isEndgame and perf <= 1 then
		local subSparks = Instance.new("ParticleEmitter")
		subSparks.Name = "BaitCometSparksSub"
		subSparks.Texture = if isPoseidon then POSEIDON_VFX_TEX.BubbleRing else POSEIDON_VFX_TEX.WaterDroplet
		if isAqua then
			subSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
			subSparks.Squash = NumberSequence.new(1.1)
		end
		subSparks.Color = if isPoseidon
			then ColorSequence.new(Color3.fromRGB(238, 255, 255), Color3.fromRGB(68, 242, 255))
			else ColorSequence.new(Color3.fromRGB(246, 255, 255), Color3.fromRGB(54, 252, 255))
		subSparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.24),
			NumberSequenceKeypoint.new(0.5, 0.18),
			NumberSequenceKeypoint.new(1, 0),
		})
		subSparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.75, 0.50),
			NumberSequenceKeypoint.new(1, 1),
		})
		subSparks.Lifetime = NumberRange.new(0.24, 0.46)
		subSparks.Speed = NumberRange.new(3.0, 7.5)
		subSparks.Drag = 3.5
		subSparks.SpreadAngle = Vector2.new(120, 120)
		subSparks.LightEmission = 1.0
		subSparks.LightInfluence = 0
		subSparks.Rate = 24
		subSparks.Enabled = false
		subSparks.Parent = root
	end

	-- 3D Perpendicular Slipstream Vortex Ring pulsing around the speeding hook lure during parabolic flight (PerfTier <= 2)!
	if isEndgame and perf <= 2 then
		local slip = Instance.new("ParticleEmitter")
		slip.Name = "HookFlightSlipstream"
		slip.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
		slip.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		slip.EmissionDirection = Enum.NormalId.Back
		slip.Color = if isPoseidon
			then ColorSequence.new(Color3.fromRGB(255, 232, 128), Color3.fromRGB(56, 242, 255))
			else ColorSequence.new(Color3.fromRGB(224, 255, 252), Color3.fromRGB(48, 252, 224))
		slip.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.5, 1.85),
			NumberSequenceKeypoint.new(1, 2.35),
		})
		slip.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.20),
			NumberSequenceKeypoint.new(0.65, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		slip.Lifetime = NumberRange.new(0.20, 0.26)
		slip.Speed = NumberRange.new(0.05, 0.08)
		slip.RotSpeed = NumberRange.new(260, 320)
		slip.Rotation = NumberRange.new(0, 360)
		slip.LockedToPart = true
		slip.LightEmission = 1.0
		slip.LightInfluence = 0
		slip.Rate = if perf == 2 then 8 else 14
		slip.Enabled = false
		slip.Parent = root
	end

	-- Shadowless dynamic Hook-Caster PointLight on AquaRod & PoseidonRod (lights up the pier & night ocean as the hook arcs and floats!)
	if isEndgame and perf <= 2 then
		local bobLight = Instance.new("PointLight")
		bobLight.Name = "BobberVfxLight"
		bobLight.Color = if isPoseidon then Color3.fromRGB(72, 238, 255) else Color3.fromRGB(54, 252, 232)
		bobLight.Range = if perf == 2 then 11 else 15
		bobLight.Brightness = if perf == 2 then 1.55 else 2.10
		bobLight.Shadows = false
		bobLight.Parent = root
	end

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
	if rarity == "Legendary" or rarity == "Mythic" then
		SoundService:SetAttribute("_MusicDuckLevel", 0.42)
		SoundService:SetAttribute("_MusicDuckUntil", os.clock() + cfg.inDur + cfg.holdDur + 0.5)
	end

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

	local bloomPeak = if rarity == "Mythic" then 1.75 elseif rarity == "Legendary" then 1.38 elseif rarity == "Epic" then 0.72 else 0.42
	local satPeak = if rarity == "Mythic" then 0.30 elseif rarity == "Legendary" then 0.20 elseif rarity == "Epic" then 0.10 else 0.04
	local tintBlend = if rarity == "Mythic" then 0.24 elseif rarity == "Legendary" then 0.16 elseif rarity == "Epic" then 0.10 else 0.05
	local targetTint = Color3.fromRGB(255, 255, 255):Lerp(tintColor, tintBlend)
	local holdDur = if rarity == "Mythic" then 1.50 elseif rarity == "Legendary" then 1.15 elseif rarity == "Epic" then 0.55 else 0.35

	TweenService:Create(catchBloom :: BloomEffect, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Intensity = bloomPeak,
		Size = if rarity == "Mythic" then 46 elseif rarity == "Legendary" then 36 else 26,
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

-- True Hollow Stylized Circular Energy Ring (2 curved half-circle Beams, ZERO opaque flat solid cylinder disks!)
-- Builds a crisp white-hot inner ring + vibrant outer energy ring in the XZ plane of `centerCF`!
local function spawnHollowEnergyRing(
	centerCF: CFrame,
	colorCore: Color3,
	colorOuter: Color3,
	startDiam: number,
	endDiam: number,
	thickness: number,
	duration: number,
	driftVec: Vector3?
)
	local host = Instance.new("Part")
	host.Name = "StylizedEnergyRing"
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.CFrame = centerCF
	host.Parent = effectsFolder

	local aL = Instance.new("Attachment")
	aL.Name = "RingL"
	aL.CFrame = CFrame.new(-startDiam * 0.5, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	aL.Parent = host
	local aR = Instance.new("Attachment")
	aR.Name = "RingR"
	aR.CFrame = CFrame.new(startDiam * 0.5, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	aR.Parent = host

	local function makeHalfBeam(sign: number, col: ColorSequence, w: number): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = aL
		b.Attachment1 = aR
		b.Color = col
		b.Width0 = w
		b.Width1 = w
		b.Segments = 16
		b.CurveSize0 = sign * (startDiam * 0.5) * 1.333
		b.CurveSize1 = -sign * (startDiam * 0.5) * 1.333
		b.LightEmission = 1
		b.LightInfluence = 0
		b.FaceCamera = true
		b.Transparency = NumberSequence.new(0.06)
		b.Parent = host
		return b
	end

	local outerCol = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colorOuter),
		ColorSequenceKeypoint.new(0.5, colorCore),
		ColorSequenceKeypoint.new(1, colorOuter),
	})
	local coreCol = ColorSequence.new(Color3.fromRGB(255, 255, 255), colorCore)
	local bOuterA = makeHalfBeam(1, outerCol, thickness)
	local bOuterB = makeHalfBeam(-1, outerCol, thickness)
	local bCoreA = makeHalfBeam(1, coreCol, thickness * 0.42)
	local bCoreB = makeHalfBeam(-1, coreCol, thickness * 0.42)

	local startT = os.clock()
	local safeDur = math.max(0.08, duration)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local u = (os.clock() - startT) / safeDur
		if u >= 1 or not host.Parent then
			conn:Disconnect()
			if host.Parent then
				host:Destroy()
			end
			return
		end
		local ease = 1 - (1 - u) * (1 - u)
		local r = (startDiam + (endDiam - startDiam) * ease) * 0.5
		local curve = r * 1.333
		aL.Position = Vector3.new(-r, 0, 0)
		aR.Position = Vector3.new(r, 0, 0)
		bOuterA.CurveSize0 = curve; bOuterA.CurveSize1 = -curve
		bOuterB.CurveSize0 = -curve; bOuterB.CurveSize1 = curve
		bCoreA.CurveSize0 = curve; bCoreA.CurveSize1 = -curve
		bCoreB.CurveSize0 = -curve; bCoreB.CurveSize1 = curve

		local wOuter = thickness * (1 - ease * 0.65)
		local wCore = wOuter * 0.42
		bOuterA.Width0 = wOuter; bOuterA.Width1 = wOuter
		bOuterB.Width0 = wOuter; bOuterB.Width1 = wOuter
		bCoreA.Width0 = wCore; bCoreA.Width1 = wCore
		bCoreB.Width0 = wCore; bCoreB.Width1 = wCore

		local alpha = math.clamp(0.06 + (u * u) * 0.94, 0, 1)
		local ns = NumberSequence.new(alpha)
		bOuterA.Transparency = ns; bOuterB.Transparency = ns
		bCoreA.Transparency = ns; bCoreB.Transparency = ns

		if driftVec then
			host.CFrame = centerCF + driftVec * ease
		end
	end)
end

local function spawnShockwaveRing(position: Vector3, color: Color3, startRadius: number, endRadius: number, duration: number)
	local outer = color:Lerp(Color3.fromRGB(24, 18, 64), 0.35)
	local thick = math.clamp((endRadius - startRadius) * 0.065, 0.24, 0.62)
	spawnHollowEnergyRing(CFrame.new(position), color, outer, startRadius, endRadius, thick, duration, nil)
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

-- Uniformly scales a newly-built leaping fish model to match rarity trophy scale & Giant size tiers!
local function scaleFishModelForCatch(fishModel: Model, fishId: string, rarity: string, weight: number?): SizeTiers.SizeTier?
	local giantTier = SizeTiers.classify(fishId, weight)
	local s = if rarity == "Mythic" then 1.45 elseif rarity == "Legendary" then 1.38 elseif rarity == "Epic" then 1.28 elseif rarity == "Rare" then 1.20 else 1.12
	if giantTier then
		local ratio = SizeTiers.ratio(fishId, weight) or 1
		s *= SizeTiers.visualScale(ratio, "held")
	end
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
	-- Scale BEFORE captureTailWagState & GetBoundingBox so tail pivot and orbit camera auto-frame the trophy cleanly!
	local giantTier = scaleFishModelForCatch(fishModel, fishId, rarity, weight)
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
		ribbon.Lifetime = if isCinematic then 0.55 else 0.30
		ribbon.LightEmission = 1
		ribbon.LightInfluence = 0
		ribbon.Parent = fishModel.PrimaryPart
	end

	if isEpicPlus then
		local haloB = if rarity == "Mythic"
			then Color3.fromRGB(218, 146, 255)
			elseif rarity == "Legendary" then Color3.fromRGB(255, 244, 150)
			else Color3.fromRGB(255, 108, 92)
		local haloCount = if rarity == "Mythic" then 4 elseif rarity == "Legendary" then 3 else 1
		spawnOrbitHalos(function()
			return currentFocusPos
		end, tier.color, haloB, math.max(3.8, fishMaxDim * 1.20), duration * 0.88, haloCount)

		if isCinematic then
			spawnSunburstRays(function()
				return currentFocusPos
			end, tier.color, haloB, math.max(7.2, fishMaxDim * 2.4), duration * 0.88, if rarity == "Mythic" then 10 else 6)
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

local function spawnBurstParticles(position: Vector3, colors: ColorSequence, count: number, size: number, additiveGlow: boolean?)
	local host = Instance.new("Part")
	host.Anchored = true
	host.CanCollide = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.CFrame = CFrame.new(position)
	host.Parent = effectsFolder

	local emitter = Instance.new("ParticleEmitter")
	if additiveGlow then
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.70, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
	emitter.Color = colors
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.75, 1.45)
	emitter.Speed = NumberRange.new(10, 22)
	emitter.SpreadAngle = Vector2.new(80, 80)
	emitter.Acceleration = Vector3.new(0, if additiveGlow then -16 else -28, 0)
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Rate = 0
	emitter.Parent = host

	emitter:Emit(count)
	task.delay(1.8, function()
		if host.Parent then
			host:Destroy()
		end
	end)
end

-- Spiraling luminous glow-gradient wisp ribbon rising skyward on Legendary & Mythic catches (Reference #1 style!)
local function spawnCatchGlowWispHelix(originPos: Vector3, colSeq: ColorSequence, maxHeight: number, duration: number, phaseOff: number)
	local orb = Instance.new("Part")
	orb.Name = "CatchGlowWispOrb"
	orb.Size = Vector3.new(0.35, 0.35, 0.35)
	orb.Transparency = 1
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.CastShadow = false
	orb.CFrame = CFrame.new(originPos)
	orb.Parent = effectsFolder

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.55, 0)
	a0.Parent = orb
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.55, 0)
	a1.Parent = orb

	local tr = Instance.new("Trail")
	tr.Name = "CatchGlowWispRibbon"
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	tr.TextureMode = Enum.TextureMode.Wrap
	tr.TextureLength = 3.5
	tr.Color = colSeq
	tr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.02),
		NumberSequenceKeypoint.new(0.55, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	tr.Lifetime = 0.65
	tr.LightEmission = 1
	tr.LightInfluence = 0
	tr.Parent = orb

	local tStart = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local u = (os.clock() - tStart) / duration
		if u >= 1 or not orb.Parent then
			conn:Disconnect()
			if tr.Parent then tr.Enabled = false end
			task.delay(0.75, function()
				if orb.Parent then orb:Destroy() end
			end)
			return
		end
		local ang = phaseOff + u * math.pi * 5.2
		local rad = (2.0 + u * 3.0) * (1 - u * 0.32)
		orb.CFrame = CFrame.new(originPos + Vector3.new(math.cos(ang) * rad, u * maxHeight, math.sin(ang) * rad))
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

local function escapeRichText(raw: string): string
	return (raw:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function rgbToHex(c: Color3): string
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local CHAT_RARITY_HEX: { [string]: { tag: string, accent: string, label: string } } = {
	Common    = { tag = "#B8C6D6", accent = "#DCE6F2", label = "CATCH" },
	Uncommon  = { tag = "#4BE87A", accent = "#98F5B6", label = "UNCOMMON" },
	Rare      = { tag = "#3DB8FF", accent = "#8AD8FF", label = "RARE CATCH" },
	Epic      = { tag = "#EE3E48", accent = "#FF8E94", label = "EPIC CATCH" },
	Legendary = { tag = "#FFD044", accent = "#FFE98A", label = "★ LEGENDARY ★" },
	Mythic    = { tag = "#B05CFF", accent = "#DDA6FF", label = "✦ MYTHIC ✦" },
}

-- Pure, unit-tested RichText chat formatter: colors every system announcement dynamically by type & rarity!
function EffectsController.formatColoredChatAnnouncement(kind: string, data: any): string
	local d = if type(data) == "table" then data else {}

	if kind == "RareCatch" then
		local rarity = tostring(d.rarity or "Legendary")
		local rStyle = CHAT_RARITY_HEX[rarity] or CHAT_RARITY_HEX.Legendary
		local giantTier = if type(d.sizeTier) == "string" then SizeTiers.ById[d.sizeTier] else nil
		local tagHex = if giantTier then rgbToHex(giantTier.color) else rStyle.tag
		local tagText = if giantTier
			then string.format("🐋 %s %s", string.upper(giantTier.displayName), string.upper(rarity))
			else rStyle.label
		local playerStr = escapeRichText(tostring(d.playerName or "Angler"))
		local mutStr = if type(d.mutation) == "string" and d.mutation ~= "" then (escapeRichText(d.mutation) .. " ") else ""
		local fishStr = escapeRichText(tostring(d.fishName or "Fish"))
		local weightStr = escapeRichText(Format.weight(tonumber(d.weight) or 0))
		local leadWord = if giantTier then giantTier.displayName else rarity
		local article = if leadWord:match("^[AEIOUaeiou]") then "an" else "a"

		local oddsTag = if type(d.catchOdds) == "string" and d.catchOdds ~= "" and d.catchOdds ~= "—"
			then (" • " .. escapeRichText(d.catchOdds))
			else ""

		if rarity == "Mythic" then
			return string.format(
				'<font color="%s"><b>[%s]</b></font> <font color="#FFFFFF"><b>%s</b></font> <font color="#E6D8FF">caught %s</font> <font color="#DDA6FF"><b>%s%s</b></font> <font color="#FFE066">(%s%s)</font><font color="#B05CFF">!</font>',
				tagHex,
				tagText,
				playerStr,
				article,
				mutStr,
				fishStr,
				weightStr,
				oddsTag
			)
		end

		return string.format(
			'<font color="%s"><b>[%s]</b></font> <font color="#FFFFFF"><b>%s</b></font> <font color="#DCE8F8">caught %s</font> <font color="%s"><b>%s%s</b></font> <font color="#FFE088">(%s%s)</font>!',
			tagHex,
			tagText,
			playerStr,
			article,
			rStyle.accent,
			mutStr,
			fishStr,
			weightStr,
			oddsTag
		)
	elseif kind == "Bounty" then
		local cashStr = escapeRichText(Format.money(tonumber(d.reward) or 0))
		local xpVal = tonumber(d.xp) or 0
		local pearlVal = tonumber(d.pearls) or 0
		local extras = ""
		if xpVal > 0 then
			extras ..= string.format(' <font color="#90A8C2">|</font> <font color="#58D2FF"><b>+%dXP</b></font>', xpVal)
		end
		if pearlVal > 0 then
			extras ..= string.format(' <font color="#90A8C2">|</font> <font color="#F4B8FF"><b>+%d🦪</b></font>', pearlVal)
		end
		return string.format(
			'<font color="#4BE87A"><b>[🏆 BOUNTY]</b></font> <font color="#E6F4EC">Completed! Earned</font> <font color="#FFE066"><b>+%s</b></font>%s',
			cashStr,
			extras
		)
	elseif kind == "LevelUp" then
		local lvl = math.max(1, math.floor(tonumber(d.level) or 2))
		return string.format(
			'<font color="#FFE052"><b>[⭐ LEVEL UP]</b></font> <font color="#FFF5CC">You reached</font> <font color="#58D2FF"><b>Level %d</b></font>!',
			lvl
		)
	elseif kind == "NightTideStart" then
		return '<font color="#86A6FF"><b>[🌙 NIGHT TIDE]</b></font> <font color="#CBD8FF">Moonlit waters have risen — rare nocturnal fish are biting!</font>'
	elseif kind == "NightTideEnd" then
		return '<font color="#FFB84D"><b>[☀ DAYLIGHT]</b></font> <font color="#FFE7C2">Morning sun returns to the Harbor!</font>'
	elseif kind == "HotSpot" then
		local txt = escapeRichText(tostring(d.text or "Deep-Sea & Coral Bay Hotspots have shifted!"))
		return string.format('<font color="#FFAE42"><b>[🌟 HOTSPOT]</b></font> <font color="#FFE4B5">%s</font>', txt)
	elseif kind == "Whirlpool" then
		local pName = escapeRichText(tostring(d.playerName or "An angler"))
		return string.format(
			'<font color="#3CE4FF"><b>[🌀 POSEIDON]</b></font> <font color="#CBEFFF"><b>%s</b> was pulled under by Poseidon\'s Whirlpool!</font>',
			pName
		)
	elseif kind == "Achievement" then
		local title = escapeRichText(tostring(d.title or "Badge Unlocked"))
		local sub = escapeRichText(tostring(d.subtitle or ""))
		local sep = if sub ~= "" then (" — " .. sub) else ""
		return string.format(
			'<font color="#FFD858"><b>[🏆 ACHIEVEMENT]</b></font> <font color="#FFFFFF"><b>%s</b></font><font color="#DCE8F8">%s</font>',
			title,
			sep
		)
	end

	local fallback = escapeRichText(tostring(d.text or ""))
	return string.format('<font color="#7CD4FF"><b>[⚓ HARBOR]</b></font> <font color="#EDF5FF">%s</font>', fallback)
end

function EffectsController.postChatAnnouncement(kind: string, data: any)
	local richMsg = EffectsController.formatColoredChatAnnouncement(kind, data)
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = if channels then channels:FindFirstChild("RBXGeneral") else nil
		if general and general:IsA("TextChannel") then
			general:DisplaySystemMessage(richMsg)
		end
	end)
end

local function showRareAnnouncement(data: any)
	local tier = RarityConfig.Tiers[data.rarity] or RarityConfig.Tiers.Legendary
	local mutText = if data.mutation then (data.mutation .. " ") else ""
	local giantTier = if type(data.sizeTier) == "string" then SizeTiers.ById[data.sizeTier] else nil
	local sizeText = if giantTier then (string.upper(giantTier.displayName) .. " ") else ""
	local leadWord = if giantTier then giantTier.displayName else tostring(data.rarity)
	local article = if leadWord:match("^[AEIOUaeiou]") then "an" else "a"
	local valText = if tonumber(data.value) and (tonumber(data.value) :: number) > 0 then (" • " .. Format.money(tonumber(data.value) :: number)) else ""
	local oddsBannerTag = if type(data.catchOdds) == "string" and data.catchOdds ~= "" and data.catchOdds ~= "—"
		then (" • " .. tostring(data.catchOdds))
		else ""
	local msg = string.format(
		"★ %s caught %s %s%s %s%s (%s%s%s)! ★",
		tostring(data.playerName),
		article,
		sizeText,
		string.upper(tostring(data.rarity)),
		mutText,
		tostring(data.fishName),
		Format.weight(tonumber(data.weight) or 0),
		valText,
		oddsBannerTag
	)

	ChunkyUI.clearMutationGradient(announceBanner)
	if type(data.mutation) == "string" and data.mutation ~= "" then
		announceBanner.BackgroundColor3 = Color3.new(1, 1, 1)
		ChunkyUI.applyMutationGradient(announceBanner, data.mutation, { rotation = 14, speed = 1.45 })
	else
		announceBanner.BackgroundColor3 = if giantTier then giantTier.color else tier.color
	end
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

	-- Post color-coded RichText announcement in TextChatService based on rarity / giant tier!
	EffectsController.postChatAnnouncement("RareCatch", data)
end

local function getRodLineColorSequence(rodId: string): ColorSequence
	if rodId == "PoseidonRod" then
		-- Abyssal ocean-sapphire -> neon aqua -> gilded trident gold current!
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 132, 232)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(64, 242, 255)),
			ColorSequenceKeypoint.new(0.82, Color3.fromRGB(248, 210, 84)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(182, 252, 255)),
		})
	elseif rodId == "AquaRod" then
		-- Electric Cyan -> Bioluminescent Mint-Lime -> Crisp White-Cyan!
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 214, 255)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(68, 254, 255)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(152, 255, 182)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(242, 255, 255)),
		})
	elseif rodId == "PrismaticIndexRod" then
		-- Blueprint rainbow-gradient cast line: Gold -> Coral -> Magenta -> Cyan!
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 224, 82)),
			ColorSequenceKeypoint.new(0.32, Color3.fromRGB(255, 118, 92)),
			ColorSequenceKeypoint.new(0.64, Color3.fromRGB(238, 88, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(78, 242, 255)),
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

-- ============================================================================
-- POSEIDON'S TRIDENT ROD & AQUA TIDE ROD — BESPOKE VFX STUDIO HOOK-CASTER SUITE
-- Powered by sculpted 3D meshes pre-baked from VFX Studio (ReplicatedStorage.Assets.VfxMeshes.Poseidon)
-- and hoisted verified VFX Studio textures (`POSEIDON_VFX_TEX`). Shares ZERO effects with PrismaticIndexRod!
-- ============================================================================

local function clonePoseidonVfxMesh(meshName: string): MeshPart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local vfxFolder = assets and assets:FindFirstChild("VfxMeshes")
	local poseidonFolder = vfxFolder and vfxFolder:FindFirstChild("Poseidon")
	local template = poseidonFolder and poseidonFolder:FindFirstChild(meshName)
	if not (template and template:IsA("MeshPart")) then
		return nil
	end
	local clone = template:Clone()
	clone.Anchored = true
	clone.CanCollide = false
	clone.CanQuery = false
	clone.CanTouch = false
	clone.CastShadow = false
	clone.Massless = true
	clone.Material = Enum.Material.Neon
	clone.Parent = effectsFolder
	return clone
end

local function playPoseidonTideChime(rarity: string)
	local baseNotes = if rarity == "Mythic"
		then { 0.72, 0.96, 1.18, 1.44 }
		elseif rarity == "Legendary" then { 0.76, 1.02, 1.28 }
		else { 0.84, 1.12 }
	for i, pitch in ipairs(baseNotes) do
		task.delay((i - 1) * 0.09, function()
			EffectsController.playSound("CatchRare", { pitchOverride = pitch })
		end)
	end
end

-- 1. Cast Ground Maelstrom under angler's boots using VFX Studio horizontal whirlpool + radial vortex textures!
local function spawnPoseidonGroundMaelstrom(char: Model?)
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local perf = getPoseidonPerfTier()
	local basePos = hrp.Position - Vector3.new(0, 2.68, 0)

	local host = Instance.new("Part")
	host.Name = "PoseidonBootMaelstrom"
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.CFrame = CFrame.new(basePos)
	host.Parent = effectsFolder

	local swirlEm = Instance.new("ParticleEmitter")
	swirlEm.Texture = POSEIDON_VFX_TEX.SwirlWhirlpool
	swirlEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	swirlEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 254, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(56, 236, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(24, 114, 212)),
	})
	swirlEm.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.55, 5.2),
		NumberSequenceKeypoint.new(1, 7.6),
	})
	swirlEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.65, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	swirlEm.Lifetime = NumberRange.new(0.48, 0.58)
	swirlEm.Speed = NumberRange.new(0.05, 0.08)
	swirlEm.EmissionDirection = Enum.NormalId.Top
	swirlEm.RotSpeed = NumberRange.new(260, 340)
	swirlEm.Rotation = NumberRange.new(0, 360)
	swirlEm.LightEmission = 1
	swirlEm.LightInfluence = 0
	swirlEm.Rate = 0
	swirlEm.Parent = host
	swirlEm:Emit(1)

	if perf <= 2 and activeCastRodLevel >= 2 then
		local vortexRing = Instance.new("ParticleEmitter")
		vortexRing.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
		vortexRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		vortexRing.Color = if activeCastRodLevel >= 4
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 82)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(182, 254, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 224, 255)),
			})
			else ColorSequence.new(Color3.fromRGB(72, 242, 255), Color3.fromRGB(28, 128, 228))
		vortexRing.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.1),
			NumberSequenceKeypoint.new(1, 6.8),
		})
		vortexRing.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.7, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		vortexRing.Lifetime = NumberRange.new(0.42, 0.48)
		vortexRing.Speed = NumberRange.new(0.05, 0.08)
		vortexRing.EmissionDirection = Enum.NormalId.Top
		vortexRing.RotSpeed = NumberRange.new(-220, -160)
		vortexRing.LightEmission = 1
		vortexRing.LightInfluence = 0
		vortexRing.Rate = 0
		vortexRing.Parent = host
		vortexRing:Emit(1)
	end

	task.delay(0.75, function()
		if host.Parent then host:Destroy() end
	end)
end

-- 2. Cast Whip Release — Sculpted 3D TridentLanceMesh piercing slash + VFX Studio curved water arcs & bubble rings!
local function spawnPoseidonLanceCast(tipPos: Vector3, castDir: Vector3)
	local dir = if castDir.Magnitude > 0.05 then castDir.Unit else Vector3.new(0, 0, -1)
	local perf = getPoseidonPerfTier()
	local baseCF = CFrame.lookAt(tipPos, tipPos + dir)

	if perf <= 2 then
		local lance = clonePoseidonVfxMesh("TridentLanceMesh")
		if lance then
			lance.Name = "PoseidonCastLance"
			lance.Color = if activeCastRodLevel >= 5
				then Color3.fromRGB(168, 252, 255)
				elseif activeCastRodLevel >= 3 then Color3.fromRGB(78, 246, 255)
				else Color3.fromRGB(52, 224, 252)
			lance.Transparency = 0.14
			lance.Size = Vector3.new(1.6, 0.18, 2.2)
			lance.CFrame = baseCF * CFrame.Angles(math.rad(90), 0, math.rad(18))
			local startT = os.clock()
			local dur = 0.36
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				if not lance.Parent then
					conn:Disconnect()
					return
				end
				local a = math.clamp((os.clock() - startT) / dur, 0, 1)
				local ease = 1 - (1 - a) ^ 3
				lance.Size = Vector3.new(1.6 + ease * 3.8, 0.18 + ease * 0.45, 2.2 + ease * 7.4)
				lance.CFrame = CFrame.lookAt(tipPos + dir * (ease * 5.8), tipPos + dir * (ease * 5.8 + 1))
					* CFrame.Angles(math.rad(90), 0, math.rad(18) + ease * math.rad(220))
				lance.Transparency = 0.12 + a * 0.88
				if a >= 1 then
					conn:Disconnect()
					lance:Destroy()
				end
			end)
		end
	end

	local host = Instance.new("Part")
	host.Name = "PoseidonCastWaterSlashHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.CFrame = baseCF
	host.Parent = effectsFolder

	-- 3D Perpendicular Maelstrom Launch Portal bursting off the spearhead tip along castDir!
	local portalEm = Instance.new("ParticleEmitter")
	portalEm.Texture = POSEIDON_VFX_TEX.SwirlWhirlpool
	portalEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	portalEm.EmissionDirection = Enum.NormalId.Front
	portalEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(68, 244, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 72)),
	})
	portalEm.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(0.55, 3.8),
		NumberSequenceKeypoint.new(1, 5.2),
	})
	portalEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.68, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	portalEm.Lifetime = NumberRange.new(0.30, 0.36)
	portalEm.Speed = NumberRange.new(5.5, 7.5)
	portalEm.Drag = 4.5
	portalEm.RotSpeed = NumberRange.new(260, 320)
	portalEm.Rotation = NumberRange.new(0, 360)
	portalEm.LightEmission = 1
	portalEm.LightInfluence = 0
	portalEm.Rate = 0
	portalEm.Parent = host
	portalEm:Emit(if perf >= 3 then 1 else 2)

	local slashEm = Instance.new("ParticleEmitter")
	slashEm.Texture = POSEIDON_VFX_TEX.WaterSlash
	slashEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(238, 255, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(64, 242, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 76)),
	})
	slashEm.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.5, 1.45),
		NumberSequenceKeypoint.new(1, 0.20),
	})
	slashEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.10),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	slashEm.Lifetime = NumberRange.new(0.32, 0.52)
	slashEm.Speed = NumberRange.new(9, 18)
	slashEm.Drag = 4.2
	slashEm.RotSpeed = NumberRange.new(-320, 320)
	slashEm.Rotation = NumberRange.new(0, 360)
	slashEm.SpreadAngle = Vector2.new(38, 38)
	slashEm.EmissionDirection = Enum.NormalId.Front
	slashEm.LightEmission = 1
	slashEm.LightInfluence = 0
	slashEm.Rate = 0
	slashEm.Parent = host
	slashEm:Emit(if perf >= 3 then 4 elseif perf == 2 then 8 else 14)

	local bubbleEm = Instance.new("ParticleEmitter")
	bubbleEm.Texture = POSEIDON_VFX_TEX.BubbleRing
	bubbleEm.Color = ColorSequence.new(Color3.fromRGB(224, 254, 255), Color3.fromRGB(68, 238, 255))
	bubbleEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	bubbleEm.Lifetime = NumberRange.new(0.35, 0.65)
	bubbleEm.Speed = NumberRange.new(6, 14)
	bubbleEm.Drag = 3.8
	bubbleEm.SpreadAngle = Vector2.new(50, 50)
	bubbleEm.EmissionDirection = Enum.NormalId.Front
	bubbleEm.LightEmission = 1
	bubbleEm.Rate = 0
	bubbleEm.Parent = host
	bubbleEm:Emit(if perf >= 3 then 4 elseif perf == 2 then 8 else 14)

	task.delay(0.85, function()
		if host.Parent then host:Destroy() end
	end)
end

-- 3. Splashdown — Sculpted 3D WaveCrownMesh erupting from the sea + VFX Studio seafoam clouds & water slashes!
local function spawnPoseidonSplashCrown(splashPos: Vector3)
	local perf = getPoseidonPerfTier()

	if perf <= 2 then
		local crown = clonePoseidonVfxMesh("WaveCrownMesh")
		if crown then
			crown.Name = "PoseidonSplashWaveCrown"
			crown.Color = if activeCastRodLevel >= 5
				then Color3.fromRGB(112, 248, 255)
				elseif activeCastRodLevel >= 3 then Color3.fromRGB(64, 238, 255)
				else Color3.fromRGB(44, 212, 248)
			crown.Transparency = 0.16
			crown.Size = Vector3.new(2.2, 1.0, 2.2)
			crown.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.3, 0))
			local startT = os.clock()
			local dur = 0.64
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				if not crown.Parent then
					conn:Disconnect()
					return
				end
				local a = math.clamp((os.clock() - startT) / dur, 0, 1)
				local ease = 1 - (1 - a) ^ 3
				local horiz = 2.2 + ease * 6.8
				local vert = 1.0 + math.sin(a * math.pi) * 2.8
				crown.Size = Vector3.new(horiz, vert, horiz)
				crown.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.25 + math.sin(a * math.pi) * 1.1, 0))
					* CFrame.Angles(0, ease * math.rad(160), 0)
				crown.Transparency = 0.14 + a * 0.86
				if a >= 1 then
					conn:Disconnect()
					crown:Destroy()
				end
			end)
		end
	end

	local host = Instance.new("Part")
	host.Name = "PoseidonSplashFoamHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.35, 0))
	host.Parent = effectsFolder

	local foamEm = Instance.new("ParticleEmitter")
	foamEm.Texture = POSEIDON_VFX_TEX.SeafoamPuff
	foamEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(236, 255, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(72, 238, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(28, 128, 218)),
	})
	foamEm.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.45, 2.2),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	foamEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.7, 0.62),
		NumberSequenceKeypoint.new(1, 1),
	})
	foamEm.Lifetime = NumberRange.new(0.55, 0.92)
	foamEm.Speed = NumberRange.new(6, 15)
	foamEm.Drag = 3.6
	foamEm.Acceleration = Vector3.new(0, -12, 0)
	foamEm.RotSpeed = NumberRange.new(-160, 160)
	foamEm.Rotation = NumberRange.new(0, 360)
	foamEm.SpreadAngle = Vector2.new(65, 65)
	foamEm.EmissionDirection = Enum.NormalId.Top
	foamEm.LightEmission = 0.85
	foamEm.Rate = 0
	foamEm.Parent = host
	foamEm:Emit(if perf >= 3 then 6 elseif perf == 2 then 12 else 20)

	local swirlBurst = Instance.new("ParticleEmitter")
	swirlBurst.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
	swirlBurst.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	swirlBurst.Color = ColorSequence.new(Color3.fromRGB(248, 218, 96), Color3.fromRGB(56, 236, 255))
	swirlBurst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 8.2) })
	swirlBurst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	swirlBurst.Lifetime = NumberRange.new(0.52, 0.58)
	swirlBurst.Speed = NumberRange.new(0.05, 0.08)
	swirlBurst.EmissionDirection = Enum.NormalId.Top
	swirlBurst.RotSpeed = NumberRange.new(200, 260)
	swirlBurst.LightEmission = 1
	swirlBurst.Rate = 0
	swirlBurst.Parent = host
	swirlBurst:Emit(1)

	-- Radial golden-cyan WaterSlash impact eruption + brief shadowless water flash!
	if perf <= 2 then
		local slashImpact = Instance.new("ParticleEmitter")
		slashImpact.Texture = POSEIDON_VFX_TEX.WaterSlash
		slashImpact.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(68, 244, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 72)),
		})
		slashImpact.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.45, 1.95),
			NumberSequenceKeypoint.new(1, 0.25),
		})
		slashImpact.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.70, 0.50),
			NumberSequenceKeypoint.new(1, 1),
		})
		slashImpact.Lifetime = NumberRange.new(0.32, 0.52)
		slashImpact.Speed = NumberRange.new(7, 15)
		slashImpact.Drag = 4.2
		slashImpact.RotSpeed = NumberRange.new(-260, 260)
		slashImpact.Rotation = NumberRange.new(0, 360)
		slashImpact.SpreadAngle = Vector2.new(68, 68)
		slashImpact.EmissionDirection = Enum.NormalId.Top
		slashImpact.LightEmission = 1
		slashImpact.LightInfluence = 0
		slashImpact.Rate = 0
		slashImpact.Parent = host
		slashImpact:Emit(if perf == 2 then 6 else 12)

		local flashLight = Instance.new("PointLight")
		flashLight.Color = Color3.fromRGB(72, 244, 255)
		flashLight.Range = 20
		flashLight.Brightness = 3.2
		flashLight.Shadows = false
		flashLight.Parent = host
		TweenService:Create(flashLight, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 0,
		}):Play()
	end

	task.delay(1.1, function()
		if host.Parent then host:Destroy() end
	end)
end

-- 4. Live Spinning Ocean-Surface Whirlpool beneath PoseidonRod's bobber!
local function attachPoseidonBobberWhirlpool(waterPos: Vector3)
	if activePoseidonWhirlpool then
		activePoseidonWhirlpool:Destroy()
		activePoseidonWhirlpool = nil
	end
	local perf = getPoseidonPerfTier()
	local disc = Instance.new("Part")
	disc.Name = "PoseidonBobberWhirlpool"
	disc.Size = Vector3.new(6.8, 0.06, 6.8)
	disc.Transparency = 1
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.CFrame = CFrame.new(waterPos + Vector3.new(0, 0.08, 0))
	disc.Parent = effectsFolder

	local dSpiral = Instance.new("Decal")
	dSpiral.Name = "WhirlpoolTop"
	dSpiral.Face = Enum.NormalId.Top
	dSpiral.Texture = POSEIDON_VFX_TEX.SwirlWhirlpool
	dSpiral.Color3 = Color3.fromRGB(78, 242, 255)
	dSpiral.Transparency = 0.24
	dSpiral.Parent = disc

	local inner = Instance.new("Part")
	inner.Name = "MaelstromCore"
	inner.Size = Vector3.new(4.2, 0.05, 4.2)
	inner.Transparency = 1
	inner.Anchored = true
	inner.CanCollide = false
	inner.CanQuery = false
	inner.CanTouch = false
	inner.CastShadow = false
	inner.CFrame = CFrame.new(waterPos + Vector3.new(0, 0.06, 0))
	inner.Parent = disc

	local dCore = Instance.new("Decal")
	dCore.Name = "MaelstromDecal"
	dCore.Face = Enum.NormalId.Top
	dCore.Texture = POSEIDON_VFX_TEX.SwirlMaelstrom
	dCore.Color3 = Color3.fromRGB(16, 86, 178)
	dCore.Transparency = 0.36
	dCore.Parent = inner

	-- Subtle rising golden-cyan bubbles & 4-point stars from the whirlpool (High/Ultra; surges during bites!)
	if perf <= 1 then
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "PoseidonWhirlpoolMist"
		mist.Texture = POSEIDON_VFX_TEX.BubbleRing
		mist.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 255)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(72, 244, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 220, 88)),
		})
		mist.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.45, 0.30),
			NumberSequenceKeypoint.new(1, 0),
		})
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.75, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.Lifetime = NumberRange.new(0.55, 1.05)
		mist.Speed = NumberRange.new(1.8, 4.2)
		mist.Drag = 2.4
		mist.SpreadAngle = Vector2.new(40, 40)
		mist.EmissionDirection = Enum.NormalId.Top
		mist.LightEmission = 1
		mist.LightInfluence = 0
		mist.Rate = 8
		mist.Parent = disc
	end

	activePoseidonWhirlpool = disc
end

-- 5. High-Rarity Catch Finisher ("Poseidon's Waterspout Ascension") — Colossal 3D TidalFunnelMesh + Dual WaveCrownMesh + Sea-Thunder!
local function spawnPoseidonWaterspoutCatch(char: Model?, splashPos: Vector3, rarity: string, isLocal: boolean)
	local perf = getPoseidonPerfTier()
	local isMythic = (rarity == "Mythic")
	local isLegend = (rarity == "Legendary")
	local isEpic = (rarity == "Epic")

	if isLocal then
		playPoseidonTideChime(rarity)
	end

	-- A. Colossal Sculpted 3D Spiraling Waterspout Funnel (VFX Studio TidalFunnelMesh)
	local spoutHeight = if isMythic then 25.0 elseif isLegend then 19.5 elseif isEpic then 14.5 else 10.5
	local spoutWidth = if isMythic then 12.5 elseif isLegend then 9.8 elseif isEpic then 7.6 else 5.8
	local spoutDur = if isMythic then 1.65 elseif isLegend then 1.38 else 1.12

	local funnel = clonePoseidonVfxMesh("TidalFunnelMesh")
	if funnel then
		funnel.Name = "PoseidonCatchWaterspout"
		funnel.Color = if activeCastRodLevel >= 5
			then Color3.fromRGB(118, 248, 255)
			elseif activeCastRodLevel >= 3 then Color3.fromRGB(62, 238, 255)
			else Color3.fromRGB(42, 212, 248)
		funnel.Transparency = 0.16
		funnel.Size = Vector3.new(2.2, 2.0, 2.2)
		funnel.CFrame = CFrame.new(splashPos + Vector3.new(0, 1.0, 0))
		local startT = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if not funnel.Parent then
				conn:Disconnect()
				return
			end
			local a = math.clamp((os.clock() - startT) / spoutDur, 0, 1)
			local grow = math.sin(math.min(1, a * 1.45) * (math.pi * 0.5))
			local curH = 2.0 + grow * spoutHeight
			local curW = 2.2 + grow * spoutWidth * (1 + a * 0.25)
			funnel.Size = Vector3.new(curW, curH, curW)
			funnel.CFrame = CFrame.new(splashPos + Vector3.new(0, curH * 0.46, 0))
				* CFrame.Angles(0, a * math.rad(720), 0)
			local fade = if a > 0.62 then ((a - 0.62) / 0.38) else 0
			funnel.Transparency = 0.16 + fade * 0.84
			if a >= 1 then
				conn:Disconnect()
				funnel:Destroy()
			end
		end)
	end

	-- B. Dual Counter-Spinning Sculpted 3D WaveCrownMesh Surge (Aqua + Royal Gold!)
	if perf <= 2 then
		local crownSpecs = {
			{ col = Color3.fromRGB(64, 242, 255), endW = spoutWidth * 1.45, peakH = 4.6, spin = 190, delaySec = 0 },
			{ col = Color3.fromRGB(248, 206, 68), endW = spoutWidth * 1.15, peakH = 3.4, spin = -230, delaySec = 0.08 },
		}
		for _, cs in ipairs(crownSpecs) do
			task.delay(cs.delaySec, function()
				local crown = clonePoseidonVfxMesh("WaveCrownMesh")
				if not crown then return end
				crown.Name = "PoseidonCatchWaveCrown"
				crown.Color = cs.col
				crown.Transparency = 0.12
				crown.Size = Vector3.new(2.6, 1.2, 2.6)
				crown.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.4, 0))
				local st = os.clock()
				local dur = 0.82
				local cConn: RBXScriptConnection
				cConn = RunService.RenderStepped:Connect(function()
					if not crown.Parent then
						cConn:Disconnect()
						return
					end
					local a = math.clamp((os.clock() - st) / dur, 0, 1)
					local ease = 1 - (1 - a) ^ 3
					local w = 2.6 + ease * cs.endW
					local h = 1.2 + math.sin(a * math.pi) * cs.peakH
					crown.Size = Vector3.new(w, h, w)
					crown.CFrame = CFrame.new(splashPos + Vector3.new(0, h * 0.42, 0)) * CFrame.Angles(0, ease * math.rad(cs.spin), 0)
					crown.Transparency = 0.12 + a * 0.88
					if a >= 1 then
						cConn:Disconnect()
						crown:Destroy()
					end
				end)
			end)
		end
	end

	-- C. Abyssal Sea-Thunder Strike on Legendary & Mythic catches (VFX Studio StormWrapMesh vertical lightning pillar!)
	if (isLegend or isMythic) and perf <= 2 then
		local stormBolt = clonePoseidonVfxMesh("StormWrapMesh")
		if stormBolt then
			stormBolt.Name = "PoseidonSeaThunderBolt"
			stormBolt.Color = Color3.fromRGB(255, 224, 96)
			stormBolt.Transparency = 0.05
			local boltH = if isMythic then 34 else 24
			stormBolt.Size = Vector3.new(3.8, boltH, 3.8)
			stormBolt.CFrame = CFrame.new(splashPos + Vector3.new(0, boltH * 0.5, 0))
			local st = os.clock()
			local bDur = 0.58
			local bConn: RBXScriptConnection
			bConn = RunService.RenderStepped:Connect(function()
				if not stormBolt.Parent then
					bConn:Disconnect()
					return
				end
				local a = math.clamp((os.clock() - st) / bDur, 0, 1)
				local flicker = if (math.floor(a * 14) % 2 == 0) then 0.06 else 0.34
				stormBolt.Size = Vector3.new(3.8 * (1 + a * 0.9), boltH, 3.8 * (1 + a * 0.9))
				stormBolt.CFrame = CFrame.new(splashPos + Vector3.new(0, boltH * 0.5, 0)) * CFrame.Angles(0, a * math.rad(540), 0)
				stormBolt.Transparency = math.clamp(flicker + a * 0.85, 0, 1)
				if a >= 1 then
					bConn:Disconnect()
					stormBolt:Destroy()
				end
			end)
		end
	end

	-- D. VFX Studio Abyssal Seafoam Cloud + Curved Water Slash + Bubble Ring Explosion
	local burstHost = Instance.new("Part")
	burstHost.Name = "PoseidonCatchBurstHost"
	burstHost.Anchored = true
	burstHost.CanCollide = false
	burstHost.CanQuery = false
	burstHost.CanTouch = false
	burstHost.CastShadow = false
	burstHost.Transparency = 1
	burstHost.Size = Vector3.new(0.5, 0.5, 0.5)
	burstHost.CFrame = CFrame.new(splashPos + Vector3.new(0, 1.2, 0))
	burstHost.Parent = effectsFolder

	local slashBurst = Instance.new("ParticleEmitter")
	slashBurst.Texture = POSEIDON_VFX_TEX.WaterSlash
	slashBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 255, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(58, 238, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 72)),
	})
	slashBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.4, 3.4),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	slashBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.75, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	slashBurst.Lifetime = NumberRange.new(0.55, 0.95)
	slashBurst.Speed = NumberRange.new(12, 26)
	slashBurst.Drag = 3.2
	slashBurst.RotSpeed = NumberRange.new(-360, 360)
	slashBurst.Rotation = NumberRange.new(0, 360)
	slashBurst.SpreadAngle = Vector2.new(80, 80)
	slashBurst.EmissionDirection = Enum.NormalId.Top
	slashBurst.LightEmission = 1
	slashBurst.Rate = 0
	slashBurst.Parent = burstHost
	local slashCount = if perf >= 3 then 8 elseif perf == 2 then 16 else (if isMythic then 34 elseif isLegend then 26 else 18)
	slashBurst:Emit(slashCount)

	local cloudBurst = Instance.new("ParticleEmitter")
	cloudBurst.Texture = POSEIDON_VFX_TEX.SwirlSeafoamCloud
	cloudBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(218, 254, 255)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(48, 214, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 86, 186)),
	})
	cloudBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.5, 4.2),
		NumberSequenceKeypoint.new(1, 5.4),
	})
	cloudBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	cloudBurst.Lifetime = NumberRange.new(0.75, 1.25)
	cloudBurst.Speed = NumberRange.new(6, 16)
	cloudBurst.Drag = 3.6
	cloudBurst.RotSpeed = NumberRange.new(-140, 140)
	cloudBurst.Rotation = NumberRange.new(0, 360)
	cloudBurst.SpreadAngle = Vector2.new(120, 120)
	cloudBurst.EmissionDirection = Enum.NormalId.Top
	cloudBurst.LightEmission = 0.8
	cloudBurst.Rate = 0
	cloudBurst.Parent = burstHost
	cloudBurst:Emit(if perf >= 3 then 5 elseif perf == 2 then 10 else 18)

	task.delay(1.5, function()
		if burstHost.Parent then burstHost:Destroy() end
	end)

	-- E. World-space Atlantean callout for local Epic+ catches!
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if isLocal and hrp and (isEpic or isLegend or isMythic) then
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(0, 5.2, 0),
			string.format("🔱 POSEIDON'S %s! 🔱", string.upper(rarity)),
			Color3.fromRGB(72, 242, 255)
		)
	end
end

-- Bespoke Deep-Spring Bioluminescent Catch Bloom for AquaRod (Rare+, strictly PerfTier-scaled!)
local function spawnAquaTideCatchBloom(char: Model?, splashPos: Vector3, rarity: string, isLocal: boolean)
	local perf = getPoseidonPerfTier()
	local isMythic = (rarity == "Mythic")
	local isLegend = (rarity == "Legendary")
	local isEpic = (rarity == "Epic")

	-- A. Expanding Emerald-Pearl Deep-Spring Shockwave Rings on water surface
	local ringEnd = if isMythic then 17 elseif isLegend then 13.5 elseif isEpic then 10.5 else 8.2
	spawnShockwaveRing(splashPos + Vector3.new(0, 0.16, 0), Color3.fromRGB(44, 254, 220), 1.4, ringEnd, 0.54)
	if perf <= 2 then
		task.delay(0.08, function()
			spawnShockwaveRing(splashPos + Vector3.new(0, 0.24, 0), Color3.fromRGB(236, 255, 252), 1.0, ringEnd * 0.78, 0.48)
		end)
	end

	-- B. Bioluminescent Lotus Vortex + Shimmering Pearl-Bubble & Diamond Sparkle Fountain
	local host = Instance.new("Part")
	host.Name = "AquaCatchBloomHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.5, 0.5, 0.5)
	host.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.6, 0))
	host.Parent = effectsFolder

	local lotusEm = Instance.new("ParticleEmitter")
	lotusEm.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
	lotusEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	lotusEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 255, 254)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(44, 254, 220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 134, 128)),
	})
	lotusEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.8), NumberSequenceKeypoint.new(1, ringEnd * 0.92) })
	lotusEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.65, 0.45), NumberSequenceKeypoint.new(1, 1) })
	lotusEm.Lifetime = NumberRange.new(0.65, 0.78)
	lotusEm.Speed = NumberRange.new(0.05, 0.08)
	lotusEm.EmissionDirection = Enum.NormalId.Top
	lotusEm.RotSpeed = NumberRange.new(150, 210)
	lotusEm.LightEmission = 1
	lotusEm.LightInfluence = 0
	lotusEm.Rate = 0
	lotusEm.Parent = host
	lotusEm:Emit(if perf >= 3 then 1 elseif perf == 2 then 2 else 3)

	local pearlEm = Instance.new("ParticleEmitter")
	pearlEm.Texture = POSEIDON_VFX_TEX.BubbleRing
	pearlEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(248, 255, 254)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(48, 254, 220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(252, 230, 128)),
	})
	pearlEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.20), NumberSequenceKeypoint.new(0.35, 0.56), NumberSequenceKeypoint.new(1, 0) })
	pearlEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(0.75, 0.52), NumberSequenceKeypoint.new(1, 1) })
	pearlEm.Lifetime = NumberRange.new(0.65, 1.15)
	pearlEm.Speed = NumberRange.new(10, 22)
	pearlEm.Drag = 3.2
	pearlEm.Acceleration = Vector3.new(0, -10, 0)
	pearlEm.SpreadAngle = Vector2.new(58, 58)
	pearlEm.EmissionDirection = Enum.NormalId.Top
	pearlEm.LightEmission = 1
	pearlEm.LightInfluence = 0
	pearlEm.Rate = 0
	pearlEm.Parent = host
	pearlEm:Emit(if perf >= 3 then 5 elseif perf == 2 then 12 else (if isMythic then 28 elseif isLegend then 22 else 16))

	if perf <= 2 then
		local starEm = Instance.new("ParticleEmitter")
		starEm.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		starEm.Color = ColorSequence.new(Color3.fromRGB(252, 255, 254), Color3.fromRGB(48, 254, 222))
		starEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.30, 0.72), NumberSequenceKeypoint.new(1, 0) })
		starEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.76, 0.45), NumberSequenceKeypoint.new(1, 1) })
		starEm.Lifetime = NumberRange.new(0.55, 1.05)
		starEm.Speed = NumberRange.new(7, 17)
		starEm.Drag = 3.0
		starEm.RotSpeed = NumberRange.new(-180, 180)
		starEm.SpreadAngle = Vector2.new(70, 70)
		starEm.EmissionDirection = Enum.NormalId.Top
		starEm.LightEmission = 1
		starEm.LightInfluence = 0
		starEm.Rate = 0
		starEm.Parent = host
		starEm:Emit(if perf == 2 then 8 else (if isMythic then 20 else 14))
	end

	task.delay(1.35, function()
		if host.Parent then host:Destroy() end
	end)

	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if isLocal and hrp and (isEpic or isLegend or isMythic) then
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(0, 5.0, 0),
			string.format("🌊 AQUA TIDE %s! 🌊", string.upper(rarity)),
			Color3.fromRGB(48, 254, 220)
		)
	end
end

-- Dedicated Deep-Spring Bioluminescent Cast Vortex & Liquid Wave Release for AquaRod!
local function spawnAquaSpringGroundAura(char: Model?)
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end
	local perf = getPoseidonPerfTier()
	local basePos = hrp.Position - Vector3.new(0, 2.7, 0)

	local host = Instance.new("Part")
	host.Name = "AquaSpringGroundHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.new(basePos)
	host.Parent = effectsFolder

	local ringEm = Instance.new("ParticleEmitter")
	ringEm.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
	ringEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ringEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 255, 248)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(44, 248, 218)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 134, 118)),
	})
	ringEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 9.6) })
	ringEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(0.7, 0.46), NumberSequenceKeypoint.new(1, 1) })
	ringEm.Lifetime = NumberRange.new(0.58, 0.66)
	ringEm.Speed = NumberRange.new(0.05, 0.08)
	ringEm.EmissionDirection = Enum.NormalId.Top
	ringEm.RotSpeed = NumberRange.new(-190, -140)
	ringEm.LightEmission = 1
	ringEm.LightInfluence = 0
	ringEm.Rate = 0
	ringEm.Parent = host
	ringEm:Emit(if perf >= 3 then 1 else 2)

	local dewEm = Instance.new("ParticleEmitter")
	dewEm.Texture = POSEIDON_VFX_TEX.BubbleRing
	dewEm.Color = ColorSequence.new(Color3.fromRGB(236, 255, 252), Color3.fromRGB(48, 246, 216))
	dewEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(0.4, 0.34), NumberSequenceKeypoint.new(1, 0) })
	dewEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	dewEm.Lifetime = NumberRange.new(0.45, 0.78)
	dewEm.Speed = NumberRange.new(4, 10)
	dewEm.Drag = 3.2
	dewEm.SpreadAngle = Vector2.new(75, 75)
	dewEm.EmissionDirection = Enum.NormalId.Top
	dewEm.LightEmission = 1
	dewEm.LightInfluence = 0
	dewEm.Rate = 0
	dewEm.Parent = host
	dewEm:Emit(if perf >= 3 then 5 elseif perf == 2 then 10 else 16)

	spawnShockwaveRing(basePos + Vector3.new(0, 0.08, 0), Color3.fromRGB(48, 248, 218), 1.6, 9.8, 0.48)
	task.delay(0.95, function()
		if host.Parent then host:Destroy() end
	end)
end

local function spawnAquaSpringCastRelease(tipPos: Vector3, castDir: Vector3)
	local perf = getPoseidonPerfTier()
	local dir = if castDir.Magnitude > 0.05 then castDir.Unit else Vector3.new(0, 0, -1)
	local ringCF = CFrame.lookAt(tipPos, tipPos + dir) * CFrame.Angles(math.rad(90), 0, 0)

	-- Twin liquid-emerald & moon-pearl tide rings pulsing forward off the obsidian crescent!
	spawnHollowEnergyRing(ringCF, Color3.fromRGB(46, 250, 218), Color3.fromRGB(14, 108, 106), 0.75, 6.2, 0.32, 0.38, dir * 2.6)
	task.delay(0.06, function()
		spawnHollowEnergyRing(ringCF + dir * 0.75, Color3.fromRGB(224, 255, 248), Color3.fromRGB(36, 214, 178), 0.55, 4.9, 0.24, 0.40, dir * 3.6)
	end)

	local host = Instance.new("Part")
	host.Name = "AquaCastBurstHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.lookAt(tipPos, tipPos + dir)
	host.Parent = effectsFolder

	local bubbleEm = Instance.new("ParticleEmitter")
	bubbleEm.Texture = POSEIDON_VFX_TEX.BubbleRing
	bubbleEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 255, 252)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(48, 248, 218)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(248, 214, 96)),
	})
	bubbleEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(0.35, 0.34), NumberSequenceKeypoint.new(1, 0) })
	bubbleEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.75, 0.55), NumberSequenceKeypoint.new(1, 1) })
	bubbleEm.Lifetime = NumberRange.new(0.38, 0.68)
	bubbleEm.Speed = NumberRange.new(7, 16)
	bubbleEm.Drag = 3.6
	bubbleEm.SpreadAngle = Vector2.new(44, 44)
	bubbleEm.EmissionDirection = Enum.NormalId.Front
	bubbleEm.LightEmission = 1
	bubbleEm.LightInfluence = 0
	bubbleEm.Rate = 0
	bubbleEm.Parent = host
	bubbleEm:Emit(if perf >= 3 then 5 elseif perf == 2 then 10 else 18)

	local mistEm = Instance.new("ParticleEmitter")
	mistEm.Texture = POSEIDON_VFX_TEX.SeafoamPuff
	mistEm.Color = ColorSequence.new(Color3.fromRGB(186, 255, 244), Color3.fromRGB(32, 214, 182))
	mistEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.5, 1.45), NumberSequenceKeypoint.new(1, 0.2) })
	mistEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.72), NumberSequenceKeypoint.new(1, 1) })
	mistEm.Lifetime = NumberRange.new(0.35, 0.60)
	mistEm.Speed = NumberRange.new(4, 10)
	mistEm.Drag = 4.0
	mistEm.RotSpeed = NumberRange.new(-160, 160)
	mistEm.SpreadAngle = Vector2.new(48, 48)
	mistEm.EmissionDirection = Enum.NormalId.Front
	mistEm.LightEmission = 0.85
	mistEm.LightInfluence = 0
	mistEm.Rate = 0
	mistEm.Parent = host
	mistEm:Emit(if perf >= 3 then 3 elseif perf == 2 then 6 else 10)

	-- 3D Perpendicular Vortex Cast Portal + Crescent WaterSlash + Stretched Energy Needles shooting forward off AquaRod!
	local portalEm = Instance.new("ParticleEmitter")
	portalEm.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
	portalEm.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	portalEm.EmissionDirection = Enum.NormalId.Front
	portalEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(54, 252, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(148, 255, 182)),
	})
	portalEm.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(0.55, 3.6),
		NumberSequenceKeypoint.new(1, 4.9),
	})
	portalEm.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.68, 0.44),
		NumberSequenceKeypoint.new(1, 1),
	})
	portalEm.Lifetime = NumberRange.new(0.28, 0.34)
	portalEm.Speed = NumberRange.new(5.5, 7.5)
	portalEm.Drag = 4.4
	portalEm.RotSpeed = NumberRange.new(-280, -220)
	portalEm.Rotation = NumberRange.new(0, 360)
	portalEm.LightEmission = 1
	portalEm.LightInfluence = 0
	portalEm.Rate = 0
	portalEm.Parent = host
	portalEm:Emit(if perf >= 3 then 1 else 2)

	if perf <= 2 then
		local slashEm = Instance.new("ParticleEmitter")
		slashEm.Texture = POSEIDON_VFX_TEX.WaterSlash
		slashEm.Color = ColorSequence.new(Color3.fromRGB(236, 255, 255), Color3.fromRGB(54, 252, 224))
		slashEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.50), NumberSequenceKeypoint.new(0.5, 1.35), NumberSequenceKeypoint.new(1, 0.2) })
		slashEm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.7, 0.50), NumberSequenceKeypoint.new(1, 1) })
		slashEm.Lifetime = NumberRange.new(0.28, 0.46)
		slashEm.Speed = NumberRange.new(10, 18)
		slashEm.Drag = 4.2
		slashEm.RotSpeed = NumberRange.new(-300, 300)
		slashEm.Rotation = NumberRange.new(0, 360)
		slashEm.SpreadAngle = Vector2.new(34, 34)
		slashEm.EmissionDirection = Enum.NormalId.Front
		slashEm.LightEmission = 1
		slashEm.LightInfluence = 0
		slashEm.Rate = 0
		slashEm.Parent = host
		slashEm:Emit(if perf == 2 then 6 else 12)

		local needleEm = Instance.new("ParticleEmitter")
		needleEm.Texture = POSEIDON_VFX_TEX.WaterDroplet
		needleEm.Orientation = Enum.ParticleOrientation.VelocityParallel
		needleEm.Squash = NumberSequence.new(1.35)
		needleEm.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(142, 255, 198))
		needleEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.24), NumberSequenceKeypoint.new(1, 0) })
		needleEm.Lifetime = NumberRange.new(0.22, 0.40)
		needleEm.Speed = NumberRange.new(12, 22)
		needleEm.Drag = 4.5
		needleEm.SpreadAngle = Vector2.new(28, 28)
		needleEm.EmissionDirection = Enum.NormalId.Front
		needleEm.LightEmission = 1
		needleEm.LightInfluence = 0
		needleEm.Rate = 0
		needleEm.Parent = host
		needleEm:Emit(if perf == 2 then 6 else 14)
	end

	task.delay(0.85, function()
		if host.Parent then host:Destroy() end
	end)
end

-- Stage 1 Hook-Caster Wind-Up Charge Halo directly on the swinging 3D hook beneath the drawn-back rod tip!
local function emitHookWindupCharge(bobberRoot: Part?, rodId: string)
	if not bobberRoot or not bobberRoot.Parent then
		return
	end
	local perf = getPoseidonPerfTier()
	if perf >= 3 then
		return
	end
	local isPos = (rodId == "PoseidonRod")
	local isAqua = (rodId == "AquaRod")
	local isPrism = (rodId == "PrismaticIndexRod")
	if not (isPos or isAqua or isPrism) then
		return
	end

	local ring = Instance.new("ParticleEmitter")
	ring.Name = "HookWindupChargeRing"
	ring.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
	ring.Color = if isPos
		then ColorSequence.new(Color3.fromRGB(255, 226, 108), Color3.fromRGB(64, 244, 255))
		elseif isAqua then ColorSequence.new(Color3.fromRGB(168, 255, 196), Color3.fromRGB(48, 252, 255))
		else ColorSequence.new(Color3.fromRGB(255, 132, 248), Color3.fromRGB(92, 242, 255))
	ring.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.35),
		NumberSequenceKeypoint.new(0.65, 1.05),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	ring.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.35, 0.12),
		NumberSequenceKeypoint.new(1, 1),
	})
	ring.Lifetime = NumberRange.new(0.20, 0.24)
	ring.Speed = NumberRange.new(0, 0)
	ring.RotSpeed = NumberRange.new(320, 380)
	ring.Rotation = NumberRange.new(0, 360)
	ring.LockedToPart = true
	ring.LightEmission = 1
	ring.LightInfluence = 0
	ring.Rate = 0
	ring.Parent = bobberRoot
	ring:Emit(2)

	local spk = Instance.new("ParticleEmitter")
	spk.Name = "HookWindupChargeSparks"
	spk.Texture = POSEIDON_VFX_TEX.DiamondSparkle
	spk.Color = ring.Color
	spk.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(1, 0) })
	spk.Lifetime = NumberRange.new(0.20, 0.30)
	spk.Speed = NumberRange.new(1.5, 4.5)
	spk.SpreadAngle = Vector2.new(180, 180)
	spk.LockedToPart = true
	spk.LightEmission = 1
	spk.LightInfluence = 0
	spk.Rate = 0
	spk.Parent = bobberRoot
	spk:Emit(if perf == 2 then 4 else 8)

	task.delay(0.45, function()
		if ring.Parent then ring:Destroy() end
		if spk.Parent then spk:Destroy() end
	end)
end

-- Stage 4 AquaRod Bespoke Splashdown Eruption (Sculpted VFX Studio WaveCrownMesh + Electric-Cyan/Mint Vortex + Slash Petals!)
local function spawnAquaSplashBloom(splashPos: Vector3)
	local perf = getPoseidonPerfTier()

	if perf <= 2 then
		local crown = clonePoseidonVfxMesh("WaveCrownMesh")
		if crown then
			crown.Name = "AquaSplashWaveCrown"
			crown.Color = Color3.fromRGB(54, 252, 232)
			crown.Transparency = 0.14
			crown.Size = Vector3.new(2.0, 0.9, 2.0)
			crown.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.28, 0))
			local startT = os.clock()
			local dur = 0.58
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				if not crown.Parent then
					conn:Disconnect()
					return
				end
				local a = math.clamp((os.clock() - startT) / dur, 0, 1)
				local ease = 1 - (1 - a) ^ 3
				local horiz = 2.0 + ease * 6.2
				local vert = 0.9 + math.sin(a * math.pi) * 2.5
				crown.Size = Vector3.new(horiz, vert, horiz)
				crown.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.22 + math.sin(a * math.pi) * 1.0, 0))
					* CFrame.Angles(0, -ease * math.rad(175), 0)
				crown.Transparency = 0.14 + a * 0.86
				if a >= 1 then
					conn:Disconnect()
					crown:Destroy()
				end
			end)
		end
	end

	local host = Instance.new("Part")
	host.Name = "AquaSplashHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.30, 0))
	host.Parent = effectsFolder

	local vortexRing = Instance.new("ParticleEmitter")
	vortexRing.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
	vortexRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	vortexRing.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(244, 255, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(54, 252, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(148, 255, 182)),
	})
	vortexRing.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 7.6) })
	vortexRing.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
	vortexRing.Lifetime = NumberRange.new(0.48, 0.56)
	vortexRing.Speed = NumberRange.new(0.05, 0.08)
	vortexRing.EmissionDirection = Enum.NormalId.Top
	vortexRing.RotSpeed = NumberRange.new(-240, -180)
	vortexRing.LightEmission = 1
	vortexRing.LightInfluence = 0
	vortexRing.Rate = 0
	vortexRing.Parent = host
	vortexRing:Emit(1)

	local foam = Instance.new("ParticleEmitter")
	foam.Texture = POSEIDON_VFX_TEX.SeafoamPuff
	foam.Color = ColorSequence.new(Color3.fromRGB(236, 255, 252), Color3.fromRGB(48, 248, 224))
	foam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.45, 2.0), NumberSequenceKeypoint.new(1, 0.35) })
	foam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(0.7, 0.62), NumberSequenceKeypoint.new(1, 1) })
	foam.Lifetime = NumberRange.new(0.50, 0.85)
	foam.Speed = NumberRange.new(5, 13)
	foam.Drag = 3.6
	foam.Acceleration = Vector3.new(0, -11, 0)
	foam.SpreadAngle = Vector2.new(62, 62)
	foam.EmissionDirection = Enum.NormalId.Top
	foam.LightEmission = 0.9
	foam.Rate = 0
	foam.Parent = host
	foam:Emit(if perf >= 3 then 5 elseif perf == 2 then 10 else 18)

	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = POSEIDON_VFX_TEX.BubbleRing
	bubbles.Color = ColorSequence.new(Color3.fromRGB(246, 255, 255), Color3.fromRGB(142, 255, 198))
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(0.4, 0.36), NumberSequenceKeypoint.new(1, 0) })
	bubbles.Lifetime = NumberRange.new(0.45, 0.80)
	bubbles.Speed = NumberRange.new(6, 14)
	bubbles.Drag = 3.2
	bubbles.SpreadAngle = Vector2.new(55, 55)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.LightEmission = 1
	bubbles.Rate = 0
	bubbles.Parent = host
	bubbles:Emit(if perf >= 3 then 4 elseif perf == 2 then 10 else 16)

	if perf <= 2 then
		local slash = Instance.new("ParticleEmitter")
		slash.Texture = POSEIDON_VFX_TEX.WaterSlash
		slash.Color = ColorSequence.new(Color3.fromRGB(248, 255, 255), Color3.fromRGB(54, 252, 242))
		slash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(0.45, 1.75), NumberSequenceKeypoint.new(1, 0.20) })
		slash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.7, 0.50), NumberSequenceKeypoint.new(1, 1) })
		slash.Lifetime = NumberRange.new(0.30, 0.48)
		slash.Speed = NumberRange.new(6, 14)
		slash.Drag = 4.2
		slash.RotSpeed = NumberRange.new(-260, 260)
		slash.Rotation = NumberRange.new(0, 360)
		slash.SpreadAngle = Vector2.new(65, 65)
		slash.EmissionDirection = Enum.NormalId.Top
		slash.LightEmission = 1
		slash.Rate = 0
		slash.Parent = host
		slash:Emit(if perf == 2 then 6 else 12)

		local flashLight = Instance.new("PointLight")
		flashLight.Color = Color3.fromRGB(54, 252, 232)
		flashLight.Range = 18
		flashLight.Brightness = 3.0
		flashLight.Shadows = false
		flashLight.Parent = host
		TweenService:Create(flashLight, TweenInfo.new(0.40, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 0,
		}):Play()
	end

	task.delay(1.05, function()
		if host.Parent then host:Destroy() end
	end)
end

-- Live Spinning Bioluminescent Tide Vortex beneath AquaRod's floating bobber!
local function attachAquaBobberTideRing(waterPos: Vector3)
	if activeAquaTideRing then
		activeAquaTideRing:Destroy()
		activeAquaTideRing = nil
	end
	local perf = getPoseidonPerfTier()
	local disc = Instance.new("Part")
	disc.Name = "AquaBobberTideRing"
	disc.Size = Vector3.new(6.0, 0.06, 6.0)
	disc.Transparency = 1
	disc.Anchored = true
	disc.CanCollide = false
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false
	disc.CFrame = CFrame.new(waterPos + Vector3.new(0, 0.08, 0))
	disc.Parent = effectsFolder

	local dOuter = Instance.new("Decal")
	dOuter.Name = "AquaRingOuter"
	dOuter.Face = Enum.NormalId.Top
	dOuter.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
	dOuter.Color3 = Color3.fromRGB(56, 252, 242)
	dOuter.Transparency = 0.22
	dOuter.Parent = disc

	local inner = Instance.new("Part")
	inner.Name = "AquaRingCore"
	inner.Size = Vector3.new(3.8, 0.05, 3.8)
	inner.Transparency = 1
	inner.Anchored = true
	inner.CanCollide = false
	inner.CanQuery = false
	inner.CanTouch = false
	inner.CastShadow = false
	inner.CFrame = CFrame.new(waterPos + Vector3.new(0, 0.06, 0))
	inner.Parent = disc

	local dCore = Instance.new("Decal")
	dCore.Name = "AquaCoreDecal"
	dCore.Face = Enum.NormalId.Top
	dCore.Texture = POSEIDON_VFX_TEX.SwirlWhirlpool
	dCore.Color3 = Color3.fromRGB(142, 255, 194)
	dCore.Transparency = 0.34
	dCore.Parent = inner

	if perf <= 1 then
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "AquaTideRingMist"
		mist.Texture = POSEIDON_VFX_TEX.DiamondSparkle
		mist.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 255)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(56, 252, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(152, 255, 184)),
		})
		mist.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.45, 0.32),
			NumberSequenceKeypoint.new(1, 0),
		})
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.75, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.Lifetime = NumberRange.new(0.50, 0.95)
		mist.Speed = NumberRange.new(1.6, 3.8)
		mist.Drag = 2.6
		mist.RotSpeed = NumberRange.new(-150, 150)
		mist.SpreadAngle = Vector2.new(42, 42)
		mist.EmissionDirection = Enum.NormalId.Top
		mist.LightEmission = 1
		mist.LightInfluence = 0
		mist.Rate = 8
		mist.Parent = disc
	end

	activeAquaTideRing = disc
end

-- Rod-Signature Bite Hookset Snap VFX right on the water bobber the instant a fish strikes!
local function spawnRodBiteHooksetSnap(splashPos: Vector3, rodId: string, isHigh: boolean, giantBite: boolean)
	local isPos = (rodId == "PoseidonRod")
	local isAqua = (rodId == "AquaRod")
	if not (isPos or isAqua) then
		return
	end
	local perf = getPoseidonPerfTier()
	local host = Instance.new("Part")
	host.Name = if isPos then "PoseidonBiteSnapHost" else "AquaBiteSnapHost"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.25, 0))
	host.Parent = effectsFolder

	if isPos then
		-- PoseidonRod: Vertical 3-segment jagged golden-cyan sea-lightning snap + radial WaterSlash eruption!
		if perf <= 2 then
			local boltH = if giantBite then 10.5 elseif isHigh then 8.0 else 6.2
			local pts = {
				Vector3.new(0, 0, 0),
				Vector3.new(0.85, boltH * 0.34, -0.55),
				Vector3.new(-0.75, boltH * 0.68, 0.45),
				Vector3.new(0.15, boltH, 0),
			}
			local atts: { Attachment } = {}
			for i, pt in ipairs(pts) do
				local a = Instance.new("Attachment")
				a.Position = pt
				a.Parent = host
				table.insert(atts, a)
			end
			for i = 1, #atts - 1 do
				local b = Instance.new("Beam")
				b.Attachment0 = atts[i]
				b.Attachment1 = atts[i + 1]
				b.Texture = POSEIDON_VFX_TEX.EnergyCoreBeam
				b.TextureMode = Enum.TextureMode.Stretch
				b.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(78, 248, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 218, 72)),
				})
				b.Width0 = if giantBite then 0.56 else 0.42
				b.Width1 = if giantBite then 0.44 else 0.32
				b.Segments = 1
				b.LightEmission = 1
				b.LightInfluence = 0
				b.FaceCamera = true
				b.Parent = host
			end
		end

		local slash = Instance.new("ParticleEmitter")
		slash.Texture = POSEIDON_VFX_TEX.WaterSlash
		slash.Color = ColorSequence.new(Color3.fromRGB(255, 224, 88), Color3.fromRGB(64, 244, 255))
		slash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.5, 2.2), NumberSequenceKeypoint.new(1, 0.2) })
		slash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.7, 0.45), NumberSequenceKeypoint.new(1, 1) })
		slash.Lifetime = NumberRange.new(0.26, 0.42)
		slash.Speed = NumberRange.new(8, 16)
		slash.Drag = 4.2
		slash.RotSpeed = NumberRange.new(-300, 300)
		slash.Rotation = NumberRange.new(0, 360)
		slash.SpreadAngle = Vector2.new(65, 65)
		slash.EmissionDirection = Enum.NormalId.Top
		slash.LightEmission = 1
		slash.Rate = 0
		slash.Parent = host
		slash:Emit(if perf >= 3 then 3 elseif perf == 2 then 7 else 12)
	else
		-- AquaRod: Ascending electric-cyan & mint-lime spiral tide ring + DiamondSparkle pop!
		if perf <= 2 then
			local tideRing = Instance.new("ParticleEmitter")
			tideRing.Texture = POSEIDON_VFX_TEX.SwirlVortexRing
			tideRing.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			tideRing.EmissionDirection = Enum.NormalId.Top
			tideRing.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 255, 255)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(54, 252, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(152, 255, 184)),
			})
			tideRing.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.5),
				NumberSequenceKeypoint.new(0.55, if giantBite then 5.2 else 3.8),
				NumberSequenceKeypoint.new(1, if giantBite then 6.4 else 4.6),
			})
			tideRing.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.7, 0.48), NumberSequenceKeypoint.new(1, 1) })
			tideRing.Lifetime = NumberRange.new(0.36, 0.44)
			tideRing.Speed = NumberRange.new(6.0, 8.5)
			tideRing.Drag = 2.2
			tideRing.RotSpeed = NumberRange.new(-280, -210)
			tideRing.Rotation = NumberRange.new(0, 360)
			tideRing.LightEmission = 1
			tideRing.LightInfluence = 0
			tideRing.Rate = 0
			tideRing.Parent = host
			tideRing:Emit(if perf == 2 then 2 else 3)
		end

		local stars = Instance.new("ParticleEmitter")
		stars.Texture = POSEIDON_VFX_TEX.DiamondSparkle
		stars.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(148, 255, 198))
		stars.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.45, 0.65), NumberSequenceKeypoint.new(1, 0) })
		stars.Lifetime = NumberRange.new(0.34, 0.58)
		stars.Speed = NumberRange.new(7, 15)
		stars.Drag = 3.6
		stars.RotSpeed = NumberRange.new(-200, 200)
		stars.SpreadAngle = Vector2.new(55, 55)
		stars.EmissionDirection = Enum.NormalId.Top
		stars.LightEmission = 1
		stars.Rate = 0
		stars.Parent = host
		stars:Emit(if perf >= 3 then 4 elseif perf == 2 then 8 else 14)
	end

	task.delay(0.32, function()
		if host.Parent then
			for _, c in ipairs(host:GetChildren()) do
				if c:IsA("Beam") then c.Enabled = false end
			end
		end
	end)
	task.delay(0.75, function()
		if host.Parent then host:Destroy() end
	end)
end

-- Ground Cast-Aura Ring under angler's feet for GoldenBrickRod, PrismaticIndexRod, AquaRod & PoseidonRod!
local function spawnCastGroundAura(char: Model?, rodId: string)
	if rodId == "PoseidonRod" then
		spawnPoseidonGroundMaelstrom(char)
		return
	end
	if rodId == "AquaRod" then
		spawnAquaSpringGroundAura(char)
		return
	end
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
	local isAqua = (rodId == "AquaRod")
	local basePos = hrp.Position - Vector3.new(0, 2.7, 0)
	local colA = if isAqua then Color3.fromRGB(48, 246, 220) elseif isPrism then Color3.fromRGB(104, 238, 255) else Color3.fromRGB(255, 212, 62)
	spawnShockwaveRing(basePos, colA, 1.8, if isPrism or isAqua then 9.2 else 7.4, 0.44)
	if isPrism or isAqua then
		task.delay(0.08, function()
			local colB = if isAqua then Color3.fromRGB(246, 208, 86) else Color3.fromRGB(214, 138, 255)
			spawnShockwaveRing(basePos + Vector3.new(0, 0.12, 0), colB, 1.4, 7.6, 0.40)
		end)
	end
end

-- Explosive Piercing Air-Cut Hollow Energy Ring(s) + White-Hot Star Flash + Directional Plasma Streaks on Whip Release!
local function spawnCastReleaseBurst(tipPos: Vector3, castDir: Vector3, rodId: string)
	if rodId == "PoseidonRod" then
		spawnPoseidonLanceCast(tipPos, castDir)
		return
	end
	if rodId == "AquaRod" then
		spawnAquaSpringCastRelease(tipPos, castDir)
		return
	end
	local ep = RodModelBuilder.getEnergyPalette(rodId)
	local isPrism = (rodId == "PrismaticIndexRod")
	local isAqua = (rodId == "AquaRod")
	local isGold = (rodId == "GoldenBrickRod")
	local dir = if castDir.Magnitude > 0.05 then castDir.Unit else Vector3.new(0, 0, -1)

	-- Hollow tilted circular Air-Cut Energy Ring perpendicular to throw vector (Ref: piercing spear concentric rings!)
	local ringCF = CFrame.lookAt(tipPos, tipPos + dir) * CFrame.Angles(math.rad(90), 0, 0)
	local endDiam = if isPrism or isAqua then 5.8 elseif isGold then 4.8 else 3.8
	spawnHollowEnergyRing(ringCF, ep.mid, ep.outer, 0.85, endDiam, if isPrism or isAqua then 0.36 else 0.26, 0.34, dir * 2.2)

	-- Second staggered counter-ring for GoldenBrickRod, PrismaticIndexRod & AquaRod!
	if isPrism or isGold or isAqua then
		task.delay(0.05, function()
			spawnHollowEnergyRing(ringCF + dir * 0.65, if isAqua then ep.accent else ep.midB, ep.outer, 0.65, endDiam * 0.82, 0.28, 0.36, dir * 3.2)
		end)
	end

	-- Brief white-hot plasma star flash right at whip snap!
	local flashOrb = Instance.new("Part")
	flashOrb.Name = "CastReleaseFlash"
	flashOrb.Shape = Enum.PartType.Ball
	flashOrb.Size = Vector3.new(0.45, 0.45, 0.45)
	flashOrb.Color = ep.core
	flashOrb.Material = Enum.Material.Neon
	flashOrb.Transparency = 0.05
	flashOrb.Anchored = true
	flashOrb.CanCollide = false
	flashOrb.CanQuery = false
	flashOrb.CanTouch = false
	flashOrb.CastShadow = false
	flashOrb.CFrame = CFrame.new(tipPos)
	flashOrb.Parent = effectsFolder
	local flashPeak = if isPrism then 2.1 elseif isGold then 1.7 else 1.25
	local tw = TweenService:Create(flashOrb, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(flashPeak, flashPeak, flashPeak),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if flashOrb.Parent then flashOrb:Destroy() end
	end)

	-- Directional stretched VFX-Studio water/plasma spark burst (upgraded for all standard & mid-tier rods!)
	local host = Instance.new("Part")
	host.Anchored = true
	host.CanCollide = false
	host.Transparency = 1
	host.Size = Vector3.new(0.4, 0.4, 0.4)
	host.CFrame = CFrame.lookAt(tipPos, tipPos + dir)
	host.Parent = effectsFolder
	local em = Instance.new("ParticleEmitter")
	em.Texture = POSEIDON_VFX_TEX.WaterDroplet
	em.Orientation = Enum.ParticleOrientation.VelocityParallel
	em.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, ep.core),
		ColorSequenceKeypoint.new(0.35, ep.mid),
		ColorSequenceKeypoint.new(0.75, ep.midB),
		ColorSequenceKeypoint.new(1, ep.outer),
	})
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isPrism then 0.38 else 0.28),
		NumberSequenceKeypoint.new(1, 0),
	})
	em.Squash = NumberSequence.new(1.15)
	em.Lifetime = NumberRange.new(0.28, 0.56)
	em.Speed = NumberRange.new(8, 18)
	em.Drag = 4.5
	em.SpreadAngle = Vector2.new(45, 45)
	em.EmissionDirection = Enum.NormalId.Front
	em.LightEmission = 1
	em.Rate = 0
	em.Parent = host
	local stdPerf = getPoseidonPerfTier()
	local stdCount = if isPrism then 24 elseif isGold then 18 else 12
	em:Emit(if stdPerf >= 3 then math.max(4, math.floor(stdCount * 0.35)) elseif stdPerf == 2 then math.floor(stdCount * 0.65) else stdCount)
	task.delay(0.7, function()
		if host.Parent then host:Destroy() end
	end)
end

-- Rod-Tiered Splashdown Bloom (Poseidon 3D Wave Crown / Aqua 3D Wave Crown / Prismatic 3-Ring Ripple Bloom / Gold Shimmer / Standard Foam)!
local function spawnCastSplashdownFx(splashPos: Vector3, rodId: string)
	if rodId == "PoseidonRod" then
		spawnPoseidonSplashCrown(splashPos)
		return
	end
	if rodId == "AquaRod" then
		spawnAquaSplashBloom(splashPos)
		return
	end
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
		-- 3 staggered luminous rainbow ripple rings + radiant golden-white core + hovering faceted Prismatic Crystal Shards (Blueprint In-Game Effect!)
		local prismRings = {
			Color3.fromRGB(255, 232, 98),
			Color3.fromRGB(98, 240, 255),
			Color3.fromRGB(228, 108, 255),
		}
		for i, col in ipairs(prismRings) do
			task.delay((i - 1) * 0.08, function()
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.16 + i * 0.04, 0), col, 1.4, 7.8 + i * 2.2, 0.62)
			end)
		end
		-- 5 floating faceted rainbow diamond shards erupting & hovering briefly out of the splash!
		local shardCols = {
			Color3.fromRGB(92, 242, 255),
			Color3.fromRGB(255, 102, 214),
			Color3.fromRGB(255, 228, 86),
			Color3.fromRGB(168, 106, 255),
			Color3.fromRGB(88, 246, 198),
		}
		for sIdx = 1, 5 do
			local ang = (sIdx - 1) * (math.pi * 2 / 5) + math.random() * 0.35
			local dist = 1.6 + math.random() * 1.4
			local peakY = 1.8 + math.random() * 1.6
			local sz = 0.28 + (sIdx % 2) * 0.12
			local shard = Instance.new("Part")
			shard.Name = "PrismaticSplashCrystal"
			shard.Size = Vector3.new(sz, sz * 1.9, sz)
			shard.Color = shardCols[sIdx]
			shard.Material = Enum.Material.Neon
			shard.Transparency = 0.08
			shard.Anchored = true
			shard.CanCollide = false
			shard.CanQuery = false
			shard.CanTouch = false
			shard.CastShadow = false
			shard.CFrame = CFrame.new(splashPos + Vector3.new(math.cos(ang) * 0.4, 0.2, math.sin(ang) * 0.4)) * CFrame.Angles(math.rad(18), ang, math.rad(45))
			shard.Parent = effectsFolder
			local riseTw = TweenService:Create(shard, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(splashPos + Vector3.new(math.cos(ang) * dist, peakY, math.sin(ang) * dist)) * CFrame.Angles(math.rad(12), ang + 1.1, math.rad(45)),
			})
			riseTw:Play()
			task.delay(0.55, function()
				if shard.Parent then
					local fadeTw = TweenService:Create(shard, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						Transparency = 1,
						Size = Vector3.new(0.05, 0.08, 0.05),
					})
					fadeTw:Play()
					fadeTw.Completed:Connect(function()
						if shard.Parent then shard:Destroy() end
					end)
				end
			end)
		end
	elseif isGold then
		-- 3 staggered smooth glowing golden ripple rings + 5 floating miniature golden bricks erupting from splash!
		local goldRings = {
			Color3.fromRGB(255, 224, 92),
			Color3.fromRGB(248, 186, 42),
			Color3.fromRGB(255, 242, 168),
		}
		for i, col in ipairs(goldRings) do
			task.delay((i - 1) * 0.08, function()
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.16 + i * 0.04, 0), col, 1.3, 7.6 + i * 1.9, 0.56)
			end)
		end
		for bIdx = 1, 5 do
			local ang = (bIdx - 1) * (math.pi * 2 / 5) + math.random() * 0.35
			local dist = 1.5 + math.random() * 1.3
			local peakY = 1.6 + math.random() * 1.4
			local brick = Instance.new("Part")
			brick.Name = "GoldenSplashBrick"
			brick.Size = Vector3.new(0.42, 0.22, 0.62)
			brick.Color = Color3.fromRGB(255, 208, 56)
			brick.Material = Enum.Material.Neon
			brick.Transparency = 0.06
			brick.Anchored = true
			brick.CanCollide = false
			brick.CanQuery = false
			brick.CanTouch = false
			brick.CastShadow = false
			brick.CFrame = CFrame.new(splashPos + Vector3.new(math.cos(ang) * 0.4, 0.2, math.sin(ang) * 0.4)) * CFrame.Angles(math.rad(14), ang, math.rad(20))
			brick.Parent = effectsFolder
			TweenService:Create(brick, TweenInfo.new(0.44, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(splashPos + Vector3.new(math.cos(ang) * dist, peakY, math.sin(ang) * dist)) * CFrame.Angles(math.rad(10), ang + 0.9, math.rad(15)),
			}):Play()
			task.delay(0.54, function()
				if brick.Parent then
					local fadeTw = TweenService:Create(brick, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						Transparency = 1,
						Size = Vector3.new(0.10, 0.06, 0.14),
					})
					fadeTw:Play()
					fadeTw.Completed:Connect(function()
						if brick.Parent then brick:Destroy() end
					end)
				end
			end)
		end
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

function EffectsController.onCastAccepted(splashPos: Vector3, rodId: string?, rodLevel: number?)
	clearBobber()
	local rid = rodId
	local charNow = localPlayer.Character
	local toolNow = if charNow then charNow:FindFirstChildOfClass("Tool") else nil
	if not rid or rid == "" then
		local attr = if toolNow then toolNow:GetAttribute("RodId") else nil
		rid = if type(attr) == "string" and attr ~= "" then attr else "StarterRod"
	end
	activeCastRodId = rid :: string
	local resolvedLvl = tonumber(rodLevel) or (if toolNow then tonumber(toolNow:GetAttribute("RodLevel")) else nil) or 1
	activeCastRodLevel = math.clamp(math.floor(resolvedLvl), 1, 5)

	local isPoseidon = (activeCastRodId == "PoseidonRod")
	local isAqua = (activeCastRodId == "AquaRod")
	local isPrism = (activeCastRodId == "PrismaticIndexRod")
	local isGold = (activeCastRodId == "GoldenBrickRod")
	local isPower = (activeCastRodId == "CaptainRod" or isGold or isPoseidon or isAqua)

	playSound("CastWindup")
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

	local realTipAtt = getRodTipAttachment(false)
	local posAtt = realTipAtt or getRodTipAttachment(true)
	local startPos = if posAtt then posAtt.WorldPosition else (splashPos + Vector3.new(0, 6, 0))
	local rig, root, bobberAtt, cometTrail, cometSparks = buildMagicaVoxelBobber(CFrame.new(startPos), activeCastRodId)
	activeBobber = rig
	activeBobberRoot = root
	local bobLightInst = root:FindFirstChild("BobberVfxLight")
	activeBobberLight = if bobLightInst and bobLightInst:IsA("PointLight") then bobLightInst else nil
	bobberLandPos = splashPos
	bobberPullFrac = 0
	bobberIsBiting = false
	bobberBiteRarity = "Common"
	bobberLastRipple = 0
	reelTapSurge = 0
	local throwTrailFired = (realTipAtt ~= nil)

	-- Stage 1 Wind-Up Charge Halo directly on the swinging 3D hook beneath the drawn-back rod tip!
	emitHookWindupCharge(root, activeCastRodId)

	local function attachFishingLine(tipA: Attachment?)
		if not tipA then
			return
		end
		if activeLine and activeLine.Parent then
			if activeLine.Attachment0 ~= tipA then
				activeLine.Attachment0 = tipA
			end
			return
		end
		local line = Instance.new("Beam")
		line.Name = "FishingCastString"
		line.Attachment0 = tipA
		line.Attachment1 = bobberAtt
		line.Color = getRodLineColorSequence(activeCastRodId)
		local baseTexSpeed = 0
		if isPoseidon then
			line.Texture = POSEIDON_VFX_TEX.WaterRibbonBeam
			line.TextureMode = Enum.TextureMode.Wrap
			line.TextureLength = 3.2
			baseTexSpeed = 3.4
			line.TextureSpeed = baseTexSpeed
		elseif isAqua then
			line.Texture = POSEIDON_VFX_TEX.EnergyCoreBeam
			line.TextureMode = Enum.TextureMode.Wrap
			line.TextureLength = 2.8
			baseTexSpeed = 3.6
			line.TextureSpeed = baseTexSpeed
		end
		local lw0 = if isPoseidon then 0.20 elseif isAqua then 0.18 elseif isPrism then 0.16 elseif isGold then 0.14 else 0.12
		local lw1 = if isPoseidon then 0.16 elseif isAqua then 0.14 elseif isPrism then 0.13 elseif isGold then 0.11 else 0.095
		activeLineBaseW0 = lw0
		activeLineBaseW1 = lw1
		activeLineBaseTexSpeed = baseTexSpeed
		line.Width0 = lw0
		line.Width1 = lw1
		line.LightEmission = if isPoseidon or isAqua or isPrism or isGold then 1.0 else 0.72
		line.LightInfluence = if isPoseidon or isAqua or isPrism or isGold then 0 else 0.18
		line.FaceCamera = true
		line.CurveSize0 = -0.35
		line.CurveSize1 = 0.35
		line.Parent = root
		activeLine = line
	end
	attachFishingLine(realTipAtt)

	-- 4-Stage Choreographed Cast (aligned with 0.22s wind-up -> 0.42s parabolic flight):
	local castStart = os.clock()
	local windupDur = 0.22
	local flightDur = 0.42
	local released = false
	local landed = false
	local launchPos = startPos
	local landTime = 0
	local lastPrismIdleRing = 0
	local lastRenderClock = castStart

	activeBobberConn = RunService.RenderStepped:Connect(function()
		if not activeBobber or not activeBobber.Parent or not activeBobberRoot then
			clearBobber()
			return
		end
		-- Strictly bind/re-bind fishing line to live RodTip (NEVER HumanoidRootPart!) once Rod Tool replicates after Flex Fish auto-swap!
		local liveTip = getRodTipAttachment(false)
		if liveTip then
			if not activeLine or not activeLine.Parent or activeLine.Attachment0 ~= liveTip then
				attachFishingLine(liveTip)
			end
			if not throwTrailFired then
				throwTrailFired = flashRodThrowTrail(localPlayer.Character)
			end
		end
		local now = os.clock()
		local frameDt = math.clamp(now - lastRenderClock, 0, 0.1)
		lastRenderClock = now
		local elapsed = now - castStart

		-- Smooth decaying Reel-Tap Line Surge (spikes TextureSpeed, line width & BobberVfxLight brightness on every tap!)
		if reelTapSurge > 0.001 then
			reelTapSurge = math.max(0, reelTapSurge - frameDt * 4.5)
		end
		if activeLine and activeLine.Parent then
			local biteMult = if bobberIsBiting then 1.85 else 1.0
			if activeLineBaseTexSpeed > 0 then
				activeLine.TextureSpeed = activeLineBaseTexSpeed * biteMult + reelTapSurge * 7.5
			end
			local widthMult = 1.0 + reelTapSurge * 0.28 + (if bobberIsThrashing then 0.15 else 0)
			activeLine.Width0 = activeLineBaseW0 * widthMult
			activeLine.Width1 = activeLineBaseW1 * widthMult
		end
		if activeBobberLight and activeBobberLight.Parent then
			local baseB = if getPoseidonPerfTier() == 2 then 1.55 else 2.10
			local biteGlow = if bobberIsBiting then (0.45 + math.sin(now * 16) * 0.25) else (math.sin(now * 3.4) * 0.18)
			activeBobberLight.Brightness = baseB + biteGlow + reelTapSurge * 1.15
		end

		-- Stage 1: Wind-up — oversized 3D bait visibly swings directly beneath the drawn-back RodTip!
		if elapsed < windupDur then
			local curTip = liveTip or getRodTipAttachment(true)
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
			EffectsController.playRodCastSound(activeCastRodId)
			local curTip = liveTip or getRodTipAttachment(true)
			if curTip then
				launchPos = curTip.WorldPosition
			end
			local launchDir = (splashPos + Vector3.new(0, 2.5, 0)) - launchPos
			spawnCastReleaseBurst(launchPos, launchDir, activeCastRodId)
			setBobberFlightVfxEnabled(activeBobberRoot, true)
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
			setBobberFlightVfxEnabled(activeBobberRoot, false)
			if cometTrail then
				cometTrail.Enabled = false
			end
			if cometSparks then
				cometSparks.Enabled = false
			end
			spawnCastSplashdownFx(splashPos, activeCastRodId)
			if isPoseidon then
				attachPoseidonBobberWhirlpool(splashPos)
			elseif isAqua then
				attachAquaBobberTideRing(splashPos)
			end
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

		if isPoseidon and activePoseidonWhirlpool and activePoseidonWhirlpool.Parent then
			local spinRate = if bobberIsBiting then 3.8 else 1.55
			local wScale = if bobberIsBiting then (7.6 + math.sin(now * 9) * 0.6) else 6.8
			activePoseidonWhirlpool.Size = Vector3.new(wScale, 0.06, wScale)
			activePoseidonWhirlpool.CFrame = CFrame.new(targetWater + Vector3.new(0, 0.09, 0)) * CFrame.Angles(0, now * spinRate, 0)
			local core = activePoseidonWhirlpool:FindFirstChild("MaelstromCore") :: Part?
			if core then
				core.CFrame = CFrame.new(targetWater + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, -now * (spinRate * 1.45), 0)
			end
			local pMist = activePoseidonWhirlpool:FindFirstChild("PoseidonWhirlpoolMist")
			if pMist and pMist:IsA("ParticleEmitter") then
				pMist.Rate = if bobberIsBiting then 20 else 8
			end
			if bobberIsBiting and getPoseidonPerfTier() <= 2 then
				if not activePoseidonStormWrap or not activePoseidonStormWrap.Parent then
					local sw = clonePoseidonVfxMesh("StormWrapMesh")
					if sw then
						sw.Name = "PoseidonReelingStormWrap"
						sw.Color = Color3.fromRGB(64, 242, 255)
						sw.Transparency = 0.24
						activePoseidonStormWrap = sw
					end
				end
				if activePoseidonStormWrap and activePoseidonStormWrap.Parent then
					local swSize = 3.2 + (if bobberIsThrashing then 1.5 else 0) + math.sin(now * 14) * 0.35
					activePoseidonStormWrap.Size = Vector3.new(swSize, swSize * 0.85, swSize)
					activePoseidonStormWrap.CFrame = CFrame.new(targetWater + Vector3.new(0, 1.0, 0)) * CFrame.Angles(0, now * 6.4, 0)
				end
			elseif activePoseidonStormWrap then
				activePoseidonStormWrap:Destroy()
				activePoseidonStormWrap = nil
			end
		elseif isAqua and activeAquaTideRing and activeAquaTideRing.Parent then
			local spinRate = if bobberIsBiting then 4.2 else 1.45
			local aScale = if bobberIsBiting then (6.8 + math.sin(now * 10) * 0.55) else 6.0
			activeAquaTideRing.Size = Vector3.new(aScale, 0.06, aScale)
			activeAquaTideRing.CFrame = CFrame.new(targetWater + Vector3.new(0, 0.09, 0)) * CFrame.Angles(0, -now * spinRate, 0)
			local aCore = activeAquaTideRing:FindFirstChild("AquaRingCore") :: Part?
			if aCore then
				aCore.CFrame = CFrame.new(targetWater + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, now * (spinRate * 1.5), 0)
			end
			local aMist = activeAquaTideRing:FindFirstChild("AquaTideRingMist")
			if aMist and aMist:IsA("ParticleEmitter") then
				aMist.Rate = if bobberIsBiting then 20 else 8
			end
		end

		if bobberIsBiting then
			-- Realistic fighting fish sprint: curved side-to-side darts, deep plunges, foaming V-wake & line-slice spray!
			local thrashBoost = if bobberIsThrashing then 1.85 elseif bobberIsTelegraph then 1.25 else 1.0
			local sprintAmp = (1.15 - bobberPullFrac * 0.45) * thrashBoost
			local dartX = math.sin(now * 5.2) * 1.45 * sprintAmp + math.sin(now * 19) * 0.32
			local dartZ = math.sin(now * 10.4) * 0.85 * sprintAmp + math.cos(now * 17) * 0.25
			local plungeY = -0.34 - (if bobberIsThrashing then 0.34 else 0) + math.sin(now * 14) * 0.26
			local pos = targetWater + Vector3.new(dartX, plungeY, dartZ)
			local headYaw = math.atan2(math.cos(now * 5.2), math.cos(now * 10.4))
			activeBobber:PivotTo(CFrame.new(pos) * CFrame.Angles(math.sin(now * 20) * math.rad(26), headYaw, math.cos(now * 18) * math.rad(22)))
			if activeLine then
				local vib = math.sin(now * (if bobberIsThrashing then 56 else 42)) * (if bobberIsThrashing then 0.42 else 0.24)
				activeLine.CurveSize0 = vib
				activeLine.CurveSize1 = -vib
			end
			-- Periodic V-wake splash ripples + taut line surface-slice spray!
			local rippleGap = if bobberIsThrashing then 0.16 else 0.28
			if now - bobberLastRipple >= rippleGap then
				bobberLastRipple = now
				local isHigh = RarityConfig.RareOrBetter[bobberBiteRarity] == true
				spawnSplash(pos, if bobberIsThrashing then 1.55 elseif isHigh then 1.30 else 0.95)
				if bobberIsThrashing and isHigh then
					local tier = RarityConfig.Tiers[bobberBiteRarity]
					spawnShockwaveRing(Vector3.new(pos.X, targetWater.Y + 0.15, pos.Z), if tier then tier.color else Color3.fromRGB(220, 246, 255), 0.7, 3.8, 0.36)
				end
			end
			if now - bobberLastLineSpray >= 0.14 then
				bobberLastLineSpray = now
				spawnBurstParticles(Vector3.new(pos.X, targetWater.Y + 0.18, pos.Z), ColorSequence.new(Color3.fromRGB(224, 246, 255), Color3.fromRGB(255, 255, 255)), if bobberIsThrashing then 7 else 4, 0.22)
			end
		else
			-- Damped plunge-and-pop right after splashdown, then natural ocean wave bobbing!
			local landElapsed = now - landTime
			local plungeOffset = if landElapsed < 0.42 then (-0.65 * math.exp(-5.5 * landElapsed) * math.cos(landElapsed * 15)) else 0
			local waveSample = WhirlpoolMath.sampleOceanWave(targetWater, workspace:GetServerTimeNow())
			local heave = math.sin(now * 3.1) * 0.13 + waveSample.height * 0.45 + plungeOffset
			local tiltX = math.sin(now * 2.3) * math.rad(7) + waveSample.slopeZ * 0.25
			local tiltZ = math.cos(now * 1.9) * math.rad(6) - waveSample.slopeX * 0.25
			activeBobber:PivotTo(CFrame.new(targetWater + Vector3.new(0, 0.16 + heave, 0)) * CFrame.Angles(tiltX, math.sin(now * 0.9) * 0.3, tiltZ))
			if activeLine then
				activeLine.CurveSize0 = -1.35 + math.sin(now * 3.1) * 0.14
				activeLine.CurveSize1 = 1.35 - math.sin(now * 3.1) * 0.14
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

function EffectsController.setReelingThrash(isThrashing: boolean, isTelegraph: boolean)
	if isThrashing and not bobberIsThrashing and bobberIsBiting then
		local strainPitch = 1.35 + math.clamp(bobberPullFrac, 0, 1) * 0.47
		playSound("DragStrain", { pitchOverride = strainPitch })
	end
	bobberIsThrashing = isThrashing
	bobberIsTelegraph = isTelegraph
end

function EffectsController.onBite(splashPos: Vector3, rarity: string?, isGiant: boolean?)
	local rar = rarity or "Common"
	local tier = RarityConfig.Tiers[rar] or RarityConfig.Tiers.Common
	local isHigh = RarityConfig.RareOrBetter[rar] == true
	local giantBite = (isGiant == true)

	bobberIsBiting = true
	bobberIsThrashing = false
	bobberIsTelegraph = false
	bobberBiteRarity = rar
	bobberLastRipple = os.clock()
	hooksetStartedAt = os.clock()
	setFishingArmPhase("Biting", rar, activeCastRodId)
	attachRodBiteCharge(localPlayer.Character, rar)

	if giantBite or rar == "Mythic" or rar == "Legendary" then
		playSound("BiteBoss")
	elseif rar == "Epic" then
		playSound("BiteEpic")
	elseif rar == "Rare" then
		playSound("BiteRare")
	else
		playSound("Bite")
	end
	EffectsController.playSoundAt("BiteSplash", splashPos)
	shakeCamera(if giantBite then 0.85 elseif isHigh then 0.62 else 0.40, if giantBite then 0.42 else 0.28)
	spawnSplash(splashPos, if giantBite then 2.6 elseif isHigh then 1.75 else 1.35)

	-- Rod-Signature Bite Hookset Snap (Poseidon golden-cyan lightning snap / Aqua ascending spiral tide!)
	spawnRodBiteHooksetSnap(splashPos, activeCastRodId, isHigh, giantBite)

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
			activeLineBaseW0 = math.max(activeLineBaseW0, if giantBite then 0.22 else 0.16)
			activeLineBaseW1 = math.max(activeLineBaseW1, if giantBite then 0.18 else 0.13)
			activeLine.Width0 = activeLineBaseW0
			activeLine.Width1 = activeLineBaseW1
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
	reelTapSurge = math.max(reelTapSurge, if isAuto then 0.58 else 1.0)
	if localRigState then
		localRigState.yankImpulse = if isAuto then 0.52 else 1.0
	end

	-- Escalating tactile wheel-crank reel click climbing in musical pitch as struggle fills 0% -> 100%!
	if isAuto then
		playSound("ReelTapAuto", { pitchOverride = 1.08 + bobberPullFrac * 0.42 })
	else
		playSound("ReelTapManual", { pitchOverride = 0.94 + bobberPullFrac * 0.54 })
	end

	shakeCamera(if isAuto then 0.06 else 0.16, 0.09)
	local pos = if activeBobberRoot then activeBobberRoot.Position else splashPos
	if pos then
		local tier = if rarity then RarityConfig.Tiers[rarity] else nil
		local col = if isAuto
			then Color3.fromRGB(116, 224, 255)
			elseif tier and RarityConfig.RareOrBetter[rarity or ""] then tier.color
			elseif activeCastRodId == "AquaRod" then Color3.fromRGB(54, 252, 232)
			elseif activeCastRodId == "PoseidonRod" then Color3.fromRGB(72, 242, 255)
			else Color3.fromRGB(204, 244, 255)
		spawnBurstParticles(pos + Vector3.new(0, 0.3, 0), ColorSequence.new(col, Color3.fromRGB(255, 255, 255)), if isAuto then 5 else 10, if isAuto then 0.22 else 0.28)
		local tipAtt = getRodTipAttachment()
		if tipAtt then
			spawnLineTensionSpark(tipAtt.WorldPosition, pos + Vector3.new(0, 0.2, 0), col)
		end

		-- Tactile Reel-Tap VFX-Studio WaterDroplet spray off the bobber (PerfTier <= 2, rate-capped >= 0.09s for Auto-Fish safety!)
		local nowTap = os.clock()
		local perf = getPoseidonPerfTier()
		if perf <= 2 and (nowTap - lastReelTapSparkAt) >= 0.09 then
			lastReelTapSparkAt = nowTap
			local sprayHost = Instance.new("Part")
			sprayHost.Name = "ReelTapSprayHost"
			sprayHost.Anchored = true
			sprayHost.CanCollide = false
			sprayHost.CanQuery = false
			sprayHost.CanTouch = false
			sprayHost.CastShadow = false
			sprayHost.Transparency = 1
			sprayHost.Size = Vector3.new(0.2, 0.2, 0.2)
			sprayHost.CFrame = CFrame.new(pos + Vector3.new(0, 0.25, 0))
			sprayHost.Parent = effectsFolder
			local drop = Instance.new("ParticleEmitter")
			drop.Texture = POSEIDON_VFX_TEX.WaterDroplet
			drop.Orientation = Enum.ParticleOrientation.VelocityParallel
			drop.Squash = NumberSequence.new(0.95)
			drop.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), col)
			drop.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
			drop.Lifetime = NumberRange.new(0.18, 0.34)
			drop.Speed = NumberRange.new(6, 13)
			drop.Drag = 3.4
			drop.Acceleration = Vector3.new(0, -14, 0)
			drop.SpreadAngle = Vector2.new(58, 58)
			drop.EmissionDirection = Enum.NormalId.Top
			drop.LightEmission = 1
			drop.Rate = 0
			drop.Parent = sprayHost
			drop:Emit(if isAuto then 2 elseif perf == 2 then 3 else 4)
			task.delay(0.45, function()
				if sprayHost.Parent then sprayHost:Destroy() end
			end)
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

	-- 3. Stylized Bursting Cosmic Star-Streaks erupting outward around the angler (non-voxel!)
	local burstHost = Instance.new("Part")
	burstHost.Name = "PrismaticCosmicBurst"
	burstHost.Size = Vector3.new(0.4, 0.4, 0.4)
	burstHost.Transparency = 1
	burstHost.Anchored = true
	burstHost.CanCollide = false
	burstHost.CanQuery = false
	burstHost.CanTouch = false
	burstHost.CastShadow = false
	burstHost.CFrame = CFrame.new(centerPos + Vector3.new(0, 1.4, 0))
	burstHost.Parent = effectsFolder

	local starBurst = Instance.new("ParticleEmitter")
	starBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.28, Color3.fromRGB(96, 244, 255)),
		ColorSequenceKeypoint.new(0.62, Color3.fromRGB(224, 132, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 228, 92)),
	})
	starBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.48),
		NumberSequenceKeypoint.new(0.55, 0.26),
		NumberSequenceKeypoint.new(1, 0),
	})
	starBurst.Squash = NumberSequence.new(0.55)
	starBurst.Lifetime = NumberRange.new(0.55, 1.05)
	starBurst.Speed = NumberRange.new(10, 22)
	starBurst.Drag = 3.8
	starBurst.SpreadAngle = Vector2.new(180, 180)
	starBurst.LightEmission = 1
	starBurst.Rate = 0
	starBurst.Parent = burstHost
	starBurst:Emit(shardCount * 5)
	task.delay(1.3, function()
		if burstHost.Parent then burstHost:Destroy() end
	end)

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
	local isPoseidonCatch = (catchRodId == "PoseidonRod")
	local isAquaCatch = (catchRodId == "AquaRod")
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
			spawnShockwaveRing(splashPos + Vector3.new(0, 0.14, 0), Color3.fromRGB(224, 248, 255), 0.9, 4.6 * splashMult, 0.42)
			EffectsController.playSoundAt("Splash", splashPos, { volumeScale = if isGiantCatch then 1.2 else 0.9 })
			if isGiantCatch then
				playSound("GiantImpact")
			end
			if isPoseidonCatch and RarityConfig.RareOrBetter[rarity] then
				spawnPoseidonWaterspoutCatch(char, splashPos, rarity, true)
			elseif isAquaCatch and RarityConfig.RareOrBetter[rarity] then
				spawnAquaTideCatchBloom(char, splashPos, rarity, true)
			elseif isPrismaticCatch and RarityConfig.RareOrBetter[rarity] then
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
				-- PINNACLE MYTHIC COSMIC VIOLET ERUPTION: Triple-core violet pillar + twin rising wisp helices + 4 violet shockwaves!
				playSound("CatchMythic")
				shakeCamera(1.12, 0.72)
				flashScreen(Color3.fromRGB(168, 82, 255), 0.24, 0.92)
				pulseRarityLighting("Mythic", Color3.fromRGB(168, 82, 255))
				spawnRareBeam(splashPos, Color3.fromRGB(168, 82, 255), 11.5, 138, 2.15)
				spawnRareBeam(splashPos, Color3.fromRGB(218, 146, 255), 6.8, 146, 1.95)
				spawnRareBeam(splashPos, Color3.fromRGB(246, 232, 255), 3.0, 155, 1.75)
				local mythicWispCol = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(252, 240, 255)),
					ColorSequenceKeypoint.new(0.32, Color3.fromRGB(218, 142, 255)),
					ColorSequenceKeypoint.new(0.68, Color3.fromRGB(168, 82, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(112, 42, 214)),
				})
				spawnCatchGlowWispHelix(splashPos, mythicWispCol, 28, 1.75, 0)
				spawnCatchGlowWispHelix(splashPos, mythicWispCol, 28, 1.75, math.pi)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.3, 0), Color3.fromRGB(168, 82, 255), 2.8, 30, 0.78)
				task.delay(0.12, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.45, 0), Color3.fromRGB(218, 146, 255), 2.4, 25, 0.72)
				end)
				task.delay(0.24, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.6, 0), Color3.fromRGB(134, 58, 234), 2.0, 20, 0.66)
				end)
				task.delay(0.36, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.75, 0), Color3.fromRGB(240, 194, 255), 1.8, 16, 0.60)
				end)
				spawnBurstParticles(burstPos, mythicWispCol, 190, 0.86, true)

			elseif rarity == "Legendary" then
				-- LEGENDARY SOLAR GLOW-GRADIENT ERUPTION: Dual-core golden pillar + rising solar wisp helix + 3 radiant shockwaves!
				playSound("CatchLegendary")
				shakeCamera(0.88, 0.56)
				flashScreen(tier.color, 0.32, 0.78)
				pulseRarityLighting("Legendary", tier.color)
				spawnRareBeam(splashPos, Color3.fromRGB(255, 186, 38), 8.2, 108, 1.80)
				spawnRareBeam(splashPos, Color3.fromRGB(255, 250, 214), 3.2, 118, 1.55)
				local legWispCol = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 240)),
					ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 224, 74)),
					ColorSequenceKeypoint.new(0.75, Color3.fromRGB(255, 148, 42)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(234, 86, 28)),
				})
				spawnCatchGlowWispHelix(splashPos, legWispCol, 22, 1.45, 0)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.25, 0), Color3.fromRGB(255, 208, 52), 2.4, 24, 0.65)
				task.delay(0.12, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.4, 0), Color3.fromRGB(255, 248, 174), 1.9, 19, 0.58)
				end)
				task.delay(0.24, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.55, 0), Color3.fromRGB(255, 152, 46), 1.6, 15, 0.52)
				end)
				spawnBurstParticles(burstPos, legWispCol, 135, 0.74, true)

			elseif rarity == "Epic" then
				-- EPIC CRIMSON SPIRAL: rich crystal arpeggio + beam + shockwaves!
				playSound("CatchEpic")
				shakeCamera(0.55, 0.36)
				flashScreen(tier.color, 0.52, 0.55)
				pulseRarityLighting("Epic", tier.color)
				spawnRareBeam(splashPos, tier.color, 3.8, 52, 1.05)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.25, 0), tier.color, 1.8, 13.5, 0.48)
				task.delay(0.12, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.35, 0), Color3.fromRGB(255, 110, 96), 1.4, 10.5, 0.44)
				end)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, tier.color),
					ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 118, 98)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 240, 232)),
				}), 55, 0.52)

			elseif rarity == "Rare" then
				-- RARE SAPPHIRE SURGE: sparkling sapphire chime + beam!
				playSound("CatchRare")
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
				-- UNCOMMON EMERALD POP: bright double-collect chime + emerald sparkles
				playSound("CatchUncommon")
				shakeCamera(0.16, 0.18)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.18, 0), tier.color, 1.2, 7.2, 0.36)
				spawnBurstParticles(burstPos, ColorSequence.new(tier.color, Color3.fromRGB(224, 255, 164)), 24, 0.36)

			else
				-- COMMON CRISP SPLASH: cheerful pop + water droplets
				playSound("CatchCommon")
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
			local vortexB = if rarity == "Mythic" then Color3.fromRGB(224, 156, 255) else Color3.fromRGB(255, 255, 255)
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

function EffectsController.onEscape(wasInWater: boolean?, reason: string?, splashPosOverride: Vector3?, rarityHint: string?, isGiant: boolean?)
	local escPos = splashPosOverride or (if activeBobberRoot then activeBobberRoot.Position else bobberLandPos)
	local char = localPlayer.Character
	local tipAtt = getRodTipAttachment(false)
	local tipPos = if tipAtt then tipAtt.WorldPosition else nil

	clearBobber()
	clearRodBiteCharge(char)
	clearPrismaticPalmAura(char)

	local r = reason or ""
	local isWaterEscape = wasInWater or r == "LostTension" or r == "TooSlow" or r == "LineSnapped" or r == "TooEarly"
	if isWaterEscape and escPos ~= Vector3.zero then
		setFishingArmPhase("Escape", rarityHint, activeCastRodId)
		if localRigState then
			localRigState.escapeReason = r
		end

		if r == "LineSnapped" then
			playSound("LineSnap")
			EffectsController.triggerShake(0.48, 0.26)
		elseif r == "TooEarly" then
			playSound("EarlyPull")
			EffectsController.playSoundAt("BiteSplash", escPos, { volumeScale = 0.25, pitchOverride = 1.48 })
		else
			playSound("Escape")
			EffectsController.playSoundAt("BiteSplash", escPos)
			EffectsController.triggerShake(0.32, 0.20)
		end

		-- Snapping slack line whip-back from water to rod tip (including crisp EarlyPull retract arc)!
		if tipPos then
			local sparkCol = if r == "TooEarly" then Color3.fromRGB(255, 224, 128) else Color3.fromRGB(255, 112, 92)
			spawnLineTensionSpark(escPos, tipPos, sparkCol)
		end

		-- Escaping fish tail-slap splash + swim-away wake + world callout!
		if r == "TooEarly" then
			spawnSplash(escPos, 0.85)
			EffectsController.spawnFloatingText(escPos + Vector3.new(0, 2.2, 0), "⚡ TOO EARLY!", Color3.fromRGB(255, 214, 92))
		else
			local wakeScale = if isGiant then 2.2 else 1.5
			spawnSplash(escPos, wakeScale)
			spawnShockwaveRing(escPos + Vector3.new(0, 0.16, 0), Color3.fromRGB(255, 118, 92), 1.0, 6.2, 0.45)
			local labelTxt = if r == "LineSnapped" then "💥 LINE SNAPPED!" else "🐟 GOT AWAY!"
			EffectsController.spawnFloatingText(escPos + Vector3.new(0, 2.6, 0), labelTxt, Color3.fromRGB(255, 118, 96))

			-- Animate escaping fish swim-away wake streaking outward into open water
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local outDir = if hrp then Vector3.new(escPos.X - hrp.Position.X, 0, escPos.Z - hrp.Position.Z) else Vector3.new(0, 0, -1)
			local dirUnit = if outDir.Magnitude > 0.2 then outDir.Unit else Vector3.new(0, 0, -1)
			for stepIdx = 1, 3 do
				task.delay(stepIdx * 0.18, function()
					local wakeP = escPos + dirUnit * (stepIdx * 3.8)
					spawnSplash(wakeP, math.max(0.65, wakeScale - stepIdx * 0.25))
				end)
			end
		end
	else
		setFishingArmPhase("None")
		playSound("UiError")
	end
end

function EffectsController.playCashCascade(amount: number)
	if amount >= 25000 then
		playSound("CashRegister")
		task.delay(0.10, function() playSound("Coin", { pitchOverride = 1.18 }) end)
		task.delay(0.19, function() playSound("Coin", { pitchOverride = 1.32 }) end)
		task.delay(0.28, function() playSound("PearlDrop", { pitchOverride = 1.22 }) end)
	elseif amount >= 1000 then
		playSound("CashRegister")
		task.delay(0.10, function() playSound("Coin", { pitchOverride = 1.16 }) end)
		task.delay(0.19, function() playSound("Coin", { pitchOverride = 1.28 }) end)
	elseif amount >= 150 then
		playSound("CashRegister")
	else
		playSound("Coin", { pitchMult = 1 + coinComboCount * 0.045 })
	end
end

function EffectsController.onSell(earned: number)
	local now = os.clock()
	if (now - lastCoinComboAt) <= 0.9 then
		coinComboCount = math.min(coinComboCount + 1, 8)
	else
		coinComboCount = 0
	end
	lastCoinComboAt = now
	EffectsController.playCashCascade(earned)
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

-- Celebratory world-space Level-Up burst (golden ring + sky beam + star fountain + dedicated LevelUp fanfare!)
function EffectsController.onLevelUp(newLevel: number)
	playSound("LevelUp")
	EffectsController.postChatAnnouncement("LevelUp", { level = newLevel })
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

function EffectsController.onUpgrade(displayName: string, soundKey: string?, silent: boolean?)
	if not silent then
		if soundKey then
			playSound(soundKey)
		else
			playSound("Upgrade")
			task.delay(0.10, function()
				playSound("UpgradeTop")
			end)
		end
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
	local grp = SoundService:FindFirstChild("HarborSfxGroup")
	if grp and grp:IsA("SoundGroup") then
		local curVol = tonumber(SoundService:GetAttribute("_HarborSfxVolume")) or 1.0
		grp.Volume = if muted then 0 else math.clamp(curVol, 0, 1)
	end
end

function EffectsController.setSfxVolume(vol: number)
	local clamped = math.clamp(vol, 0, 1)
	isMuted = clamped <= 0.005
	SoundService:SetAttribute("_HarborSfxVolume", clamped)
	SoundService:SetAttribute("_HarborSfxMuted", isMuted)
	local grp = SoundService:FindFirstChild("HarborSfxGroup")
	if grp and grp:IsA("SoundGroup") then
		grp.Volume = clamped
	end
end

function EffectsController.setMusicMuted(muted: boolean)
	isMusicMuted = muted
	SoundService:SetAttribute("_HarborMusicMuted", muted)
end

function EffectsController.setMusicVolume(vol: number)
	SoundService:SetAttribute("_HarborMusicVolume", math.clamp(vol, 0, 1))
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
	initSfxPools()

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
	local annScale = Instance.new("UIScale")
	annScale.Scale = 1
	annScale.Parent = announceBanner
	local function updateAnnScale()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		annScale.Scale = math.clamp(vpW / 760, 0.70, 1.0)
	end
	local function hookAnnCam()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateAnnScale)
		end
		updateAnnScale()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookAnnCam)
	hookAnnCam()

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
				local is2x = payload.isDoubleCash == true
				ToastQueue.push({
					text = if is2x
						then ("💰 Cashed out " .. Format.money(amt) .. " (2× CASH!)")
						else ("💵 Cashed out " .. Format.money(amt) .. "!"),
					color = if is2x then Palette.Colors.HeaderGold else Palette.Colors.Success,
					duration = if is2x then 2.8 else 2.4,
					channel = "Center",
					priority = "High",
				})
			end
		end
	end)

	Net.get("UpgradeFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.displayName then
			local cat = tostring(payload.category or "Upgrade")
			local sfxOverride: string? = if cat == "Market"
				then "Stock"
				elseif cat == "Teleport" then "TeleportWhoosh"
				elseif cat == "Rod" or cat == "Bag" or cat == "Boat" or cat == "Net" or cat == "Bait" or cat == "AutoCollectPass" or cat == "DoubleCashPass" or cat == "OfflineCap" or cat == "GamePass" or cat == "VipBuyer" then "ShopBuy"
				elseif cat == "Bucket" or cat == "Aquarium" then "AquariumSplash"
				elseif cat == "Offline" then "OfflineClaim"
				elseif cat == "Daily" or cat == "DailyReward" then "DailyClaim"
				elseif cat == "Potion" then (if string.sub(tostring(payload.displayName), 1, 6) == "Bought" then "ShopBuy" elseif payload.itemId == "LuckPotion" then "PotionDrink" else "MegaPotionDrink")
				elseif cat == "Index" or cat == "Mission" or cat == "Quest" or cat == "Treasure" or cat == "Title" then "MilestoneClaim"
				else nil
			EffectsController.onUpgrade(payload.displayName, sfxOverride, payload.silent == true)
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
				color = if cat == "BaitEmpty"
					then Palette.HarborModal.BrassGold
					elseif cat == "Bucket" or cat == "Teleport" then Palette.Colors.Water
					else Palette.Colors.Success,
				duration = if cat == "BaitEmpty" then 3.2 else 2.4,
				channel = if cat == "BaitEmpty" then "Side" else "Center",
				priority = if cat == "BaitEmpty" then "Normal" else "High",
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
			local xpTxt = if (payload.xp or 0) > 0 then (" +" .. tostring(payload.xp) .. "XP") else ""
			local pTxt = if (payload.pearls or 0) > 0 then (" +" .. tostring(payload.pearls) .. "🦪") else ""
			local msg = "🏆 BOUNTY! +" .. Format.money(payload.reward or 0) .. xpTxt .. pTxt
			EffectsController.onUpgrade(msg, "MilestoneClaim")
			EffectsController.postChatAnnouncement("Bounty", payload)
			ToastQueue.push({
				text = msg,
				color = Palette.Colors.Highlight,
				duration = 3.0,
				priority = "High",
			})
		end
	end)

	-- Color-coded Night Tide / Daylight chat announcements on cycle shifts
	local lastNightAnnounced: boolean? = workspace:GetAttribute("IsNightTide") == true
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(function()
		local nowNight = workspace:GetAttribute("IsNightTide") == true
		if nowNight ~= lastNightAnnounced then
			lastNightAnnounced = nowNight
			EffectsController.postChatAnnouncement(if nowNight then "NightTideStart" else "NightTideEnd", {})
		end
	end)

	Net.get("PearlDropped").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			local amt = tonumber(payload.amount) or 1
			EffectsController.onUpgrade(string.format("+%d PEARL!", amt), "PearlDrop")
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
			scaleFishModelForCatch(fishModel, fishId, rarity, weight)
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
				ring.Color = if rarity == "Mythic" and r == 2 then Color3.fromRGB(224, 156, 255) else tier.color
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
			local tipAtt = getRodTipAttachmentForChar(char, false)
			local posAtt = tipAtt or getRodTipAttachmentForChar(char, true)
			local startPos = if posAtt then posAtt.WorldPosition else (hrp.Position + Vector3.new(0, 2, 0))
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
					local lpChar = localPlayer.Character
					local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if lpHrp and (lpHrp.Position - tipP).Magnitude <= 85 then
						EffectsController.playSoundAt("Cast", tipP, { volumeScale = 0.55 })
					end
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
		elseif ph == "Escape" then
			local rf = remoteFishers[uid]
			local rSplash = if typeof(payload.splashPos) == "Vector3" then payload.splashPos else (hrp.Position + hrp.CFrame.LookVector * 10)
			if rf then
				if rf.line then rf.line:Destroy(); rf.line = nil end
				if rf.bobber then rf.bobber:Destroy(); rf.bobber = nil end
				rf.phase = "Escape"
				rf.phaseStart = os.clock()
				rf.escapeReason = tostring(payload.reason or "LostTension")
			end
			spawnSplash(rSplash, 1.35)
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
			if remoteCatchRod == "PoseidonRod" and RarityConfig.RareOrBetter[rar] then
				spawnPoseidonWaterspoutCatch(char, splash, rar, false)
			elseif remoteCatchRod == "AquaRod" and RarityConfig.RareOrBetter[rar] then
				spawnAquaTideCatchBloom(char, splash, rar, false)
			elseif remoteCatchRod == "PrismaticIndexRod" and RarityConfig.RareOrBetter[rar] then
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

	-- Diagonal Back-Holster Draw/Sheathe Animation Watcher + Living Footstep Sway
	local function setClientHolsterHidden(char: Model, hide: boolean)
		local holster = char:FindFirstChild("BackHolsteredRod")
		if not holster or not holster:IsA("Model") then
			return
		end
		local shouldShow = (holster:GetAttribute("ShouldShow") ~= false) and (not hide)
		for _, d in ipairs(holster:GetDescendants()) do
			if d:IsA("BasePart") then
				if d.Name == "Handle" then
					d.Transparency = 1
				else
					local baseT = d:GetAttribute("_BaseTrans")
					d.Transparency = if shouldShow then (if type(baseT) == "number" then baseT else 0) else 1
				end
			elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("PointLight") or d:IsA("BillboardGui") then
				d.Enabled = shouldShow
			end
		end
	end

	local function watchCharacterRodHolster(plr: Player, char: Model)
		local armedAt = os.clock() + 1.0
		char.ChildAdded:Connect(function(ch)
			if os.clock() < armedAt or not ch:IsA("Tool") or ch:GetAttribute("RodId") == nil then
				return
			end
			local rid = tostring(ch:GetAttribute("RodId"))
			local chHum = char:FindFirstChildOfClass("Humanoid")
			if chHum and chHum:GetState() == Enum.HumanoidStateType.Swimming then
				return
			end
			if plr == localPlayer then
				if localRigState and (localRigState.phase == "Cast" or localRigState.phase == "Biting" or localRigState.phase == "Escape") then
					return
				end
				playSound("RodDraw")
				setFishingArmPhase("DrawRod", nil, rid)
				setClientHolsterHidden(char, false)
				task.delay(0.16, function()
					if char.Parent then
						setClientHolsterHidden(char, false)
					end
				end)
			else
				local rf = remoteFishers[plr.UserId]
				if not rf then
					local m = captureRigMotors(char)
					if m then
						remoteFishers[plr.UserId] = {
							character = char,
							motors = m,
							phase = "DrawRod",
							castStyle = resolveCastStyle(rid),
							rodId = rid,
							phaseStart = os.clock(),
							yankImpulse = 0,
							crankPhase = 0,
							curPose = makeZeroPose(),
							celebrateRarity = "Common",
							landPos = Vector3.zero,
							pullFrac = 0,
							isBiting = false,
							biteRarity = "Common",
							castStartTime = os.clock(),
							castStartPos = Vector3.zero,
						}
						ensureRigAnimLoop()
					end
				end
			end
		end)
		char.ChildRemoved:Connect(function(ch)
			if os.clock() < armedAt or not ch:IsA("Tool") or ch:GetAttribute("RodId") == nil then
				return
			end
			local rid = tostring(ch:GetAttribute("RodId"))
			local chHum = char:FindFirstChildOfClass("Humanoid")
			if chHum and chHum:GetState() == Enum.HumanoidStateType.Swimming then
				return
			end
			if plr == localPlayer then
				if localRigState and (localRigState.phase == "Cast" or localRigState.phase == "Biting" or localRigState.phase == "Escape" or localRigState.phase == "Land") then
					return
				end
				playSound("RodSheathe")
				setFishingArmPhase("SheatheRod", nil, rid)
				setClientHolsterHidden(char, true)
				task.delay(0.16, function()
					if char.Parent then
						setClientHolsterHidden(char, false)
					end
				end)
			else
				local rf = remoteFishers[plr.UserId]
				if not rf then
					local m = captureRigMotors(char)
					if m then
						remoteFishers[plr.UserId] = {
							character = char,
							motors = m,
							phase = "SheatheRod",
							castStyle = resolveCastStyle(rid),
							rodId = rid,
							phaseStart = os.clock(),
							yankImpulse = 0,
							crankPhase = 0,
							curPose = makeZeroPose(),
							celebrateRarity = "Common",
							landPos = Vector3.zero,
							pullFrac = 0,
							isBiting = false,
							biteRarity = "Common",
							castStartTime = os.clock(),
							castStartPos = Vector3.zero,
						}
						ensureRigAnimLoop()
					end
				end
			end
		end)
	end

	local function bindPlayerHolster(plr: Player)
		if plr.Character then
			watchCharacterRodHolster(plr, plr.Character)
		end
		plr.CharacterAdded:Connect(function(ch)
			watchCharacterRodHolster(plr, ch)
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		bindPlayerHolster(p)
	end
	Players.PlayerAdded:Connect(bindPlayerHolster)

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local tNow = os.clock()
		for _, plr in ipairs(Players:GetPlayers()) do
			local ch = plr.Character
			if ch and ch.Parent then
				local holster = ch:FindFirstChild("BackHolsteredRod")
				if holster and holster:GetAttribute("ShouldShow") ~= false then
					local torso = ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso")
					local joint = if torso then torso:FindFirstChild("BackRodJoint") else nil
					local hrp = ch:FindFirstChild("HumanoidRootPart") :: BasePart?
					if joint and joint:IsA("Motor6D") and hrp and (not camPos or (camPos - hrp.Position).Magnitude <= 90) then
						local hum = ch:FindFirstChildOfClass("Humanoid")
						local isSeated = hum ~= nil and hum.Sit == true
						local moving = hum ~= nil and (not isSeated) and hum.MoveDirection.Magnitude > 0.1
						if isSeated then
							local seatPush = (joint.C0 - joint.C0.Position):VectorToObjectSpace(Vector3.new(0, 0, 0.18))
							joint.Transform = CFrame.new(seatPush)
						elseif moving then
							local swayX = math.sin(tNow * 10.5) * 3.2
							local swayZ = math.cos(tNow * 5.25) * 2.4
							joint.Transform = CFrame.Angles(math.rad(swayX), 0, math.rad(swayZ))
						else
							joint.Transform = CFrame.new()
						end
					end
				end
			end
		end
	end)

	-- Active Luck Potion Rod-Tip Shimmer (strictly on Rod Tools only; cleans both Character & Backpack when expired!)
	local function removePotionShimmerOnContainer(container: Instance?)
		if not container then
			return
		end
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("Tool") then
				local tip = child:FindFirstChild("Tip", true)
				local existing = if tip then tip:FindFirstChild("LuckPotionShimmer") else nil
				if existing then
					existing:Destroy()
				end
			end
		end
	end

	local function syncPlayerPotionShimmer(plr: Player)
		local active = plr:GetAttribute("ActiveLuckBoost") == true
		local char = plr.Character
		local bp = plr:FindFirstChildOfClass("Backpack")
		removePotionShimmerOnContainer(bp)
		if not active then
			removePotionShimmerOnContainer(char)
			return
		end
		if not char then
			return
		end
		local tool = char:FindFirstChildOfClass("Tool")
		if not tool or tool:GetAttribute("RodId") == nil then
			return
		end
		local tip = tool:FindFirstChild("Tip", true)
		if not (tip and tip:IsA("BasePart")) then
			return
		end
		local existing = tip:FindFirstChild("LuckPotionShimmer") :: ParticleEmitter?
		if not existing then
			local em = Instance.new("ParticleEmitter")
			em.Name = "LuckPotionShimmer"
			em.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 240)),
				ColorSequenceKeypoint.new(0.4, Color3.fromRGB(72, 244, 148)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 68)),
			})
			em.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.3, 0.26),
				NumberSequenceKeypoint.new(1, 0),
			})
			em.Squash = NumberSequence.new(0.35)
			em.Lifetime = NumberRange.new(0.45, 0.85)
			em.Rate = 10
			em.Speed = NumberRange.new(0.8, 1.8)
			em.Drag = 3.2
			em.Acceleration = Vector3.new(0, 2.2, 0)
			em.SpreadAngle = Vector2.new(180, 180)
			em.LightEmission = 0.95
			em.Parent = tip
		end
	end
	local function hookCharTools(plr: Player, ch: Model)
		ch.ChildAdded:Connect(function(child)
			if child:IsA("Tool") then
				task.defer(syncPlayerPotionShimmer, plr)
			end
		end)
		ch.ChildRemoved:Connect(function(child)
			if child:IsA("Tool") then
				scrubBiteChargeOnTool(child)
				if plr == localPlayer and not bobberIsBiting then
					clearPrismaticPalmAura(ch)
				end
				task.defer(syncPlayerPotionShimmer, plr)
			end
		end)
	end
	local function watchPlayerPotion(plr: Player)
		plr:GetAttributeChangedSignal("ActiveLuckBoost"):Connect(function()
			syncPlayerPotionShimmer(plr)
		end)
		plr.CharacterAdded:Connect(function(ch)
			hookCharTools(plr, ch)
			task.delay(0.5, syncPlayerPotionShimmer, plr)
		end)
		if plr.Character then
			hookCharTools(plr, plr.Character)
			syncPlayerPotionShimmer(plr)
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		watchPlayerPotion(p)
	end
	Players.PlayerAdded:Connect(watchPlayerPotion)

	-- Event-Cached O(1) Tag Sets for Stylized Non-Voxel Rod FX & Live Held Flex Fish Articulation!
	local prismNeonSet: { [BasePart]: number } = {}
	local prismLightSet: { [PointLight]: boolean } = {}
	local rodRibbonSet: { [Beam]: { pPart: BasePart?, phase: number, amp: number, w0: number, w1: number, isPrismatic: boolean } } = {}
	local prismCrystalSet: { [BasePart]: { weld: Weld?, z: number, y: number, rad: number, phase: number, speed: number } } = {}
	local highTierWispSet: { [Beam]: { pPart: BasePart?, amp: number, phase: number, w0: number, w1: number, isMythic: boolean } } = {}
	local rodArcSet: { [Beam]: { pPart: BasePart?, idx: number, radius: number, isPrismatic: boolean, isBite: boolean, nextSnap: number } } = {}
	local rodFlareSet: { [BillboardGui]: { pPart: BasePart?, starRoot: Frame?, baseSize: number, isPrismatic: boolean, phase: number } } = {}
	local rodCoreSet: { [BasePart]: { baseDiam: number, isHalo: boolean, phase: number } } = {}
	local heldTailSet: { [Motor6D]: { baseC0: CFrame, phase: number, amp: number, speed: number, isPitch: boolean } } = {}
	local heldJawSet: { [Motor6D]: { baseC0: CFrame, phase: number, isPitch: boolean } } = {}
	local heldWingSet: { [Motor6D]: { baseC0: CFrame, phase: number, side: number, isPitch: boolean } } = {}
	local titleBillboardSet: { [BillboardGui]: { grad: UIGradient?, glowStroke: UIStroke?, baseOffsetY: number, vfxStyle: string, phase: number } } = {}
	local rodBodyGlowSet: { [BasePart]: { segFrac: number, baseTrans: number, isPrismatic: boolean, phase: number } } = {}
	local rodPulseRingSet: { [BasePart]: { weld: Weld?, startPos: Vector3, endPos: Vector3, baseRad: number, phase: number, speed: number, isPrismatic: boolean } } = {}
	local rodBodyArcSet: { [Beam]: { pPart: BasePart?, amp: number, isPrismatic: boolean, nextSnap: number } } = {}
	local ambientLightSet: { [PointLight]: number } = {}
	local titleBadgeSet: { [Frame]: boolean } = {}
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
	local function trackRodRibbon(inst: Instance)
		if inst:IsA("Beam") then
			local p = inst.Parent
			rodRibbonSet[inst] = {
				pPart = if p and p:IsA("BasePart") then p else nil,
				phase = tonumber(inst:GetAttribute("RibbonPhase")) or 0,
				amp = tonumber(inst:GetAttribute("RibbonAmp")) or 0.38,
				w0 = tonumber(inst:GetAttribute("BaseWidth0")) or inst.Width0,
				w1 = tonumber(inst:GetAttribute("BaseWidth1")) or inst.Width1,
				isPrismatic = inst:GetAttribute("IsPrismatic") == true,
			}
		end
	end
	local function trackPrismCrystal(inst: Instance)
		if inst:IsA("BasePart") then
			local w = inst:FindFirstChild("OrbitCrystalWeld")
			prismCrystalSet[inst] = {
				weld = if w and w:IsA("Weld") then w else nil,
				z = tonumber(inst:GetAttribute("OrbitZ")) or -3.0,
				y = tonumber(inst:GetAttribute("OrbitY")) or 0,
				rad = tonumber(inst:GetAttribute("OrbitRad")) or 0.62,
				phase = tonumber(inst:GetAttribute("OrbitPhase")) or 0,
				speed = tonumber(inst:GetAttribute("OrbitSpeed")) or 2.0,
			}
		end
	end
	local function trackHighTierWisp(inst: Instance)
		if inst:IsA("Beam") then
			local p = inst.Parent
			highTierWispSet[inst] = {
				pPart = if p and p:IsA("BasePart") then p else nil,
				amp = tonumber(inst:GetAttribute("WispAmp")) or 0.9,
				phase = tonumber(inst:GetAttribute("WispPhase")) or 0,
				w0 = inst.Width0,
				w1 = inst.Width1,
				isMythic = inst:GetAttribute("IsMythic") == true,
			}
		end
	end
	local function trackRodArc(inst: Instance)
		if inst:IsA("Beam") then
			local idx = tonumber(inst:GetAttribute("ArcIndex")) or 1
			local p = inst.Parent
			rodArcSet[inst] = {
				pPart = if p and p:IsA("BasePart") then p else nil,
				idx = idx,
				radius = tonumber(inst:GetAttribute("ArcRadius")) or 0.62,
				isPrismatic = inst:GetAttribute("IsPrismatic") == true,
				isBite = inst:GetAttribute("IsBiteArc") == true,
				nextSnap = 0,
			}
		end
	end
	local function trackRodFlare(inst: Instance)
		if inst:IsA("BillboardGui") then
			prismSeedCounter += 1
			local p = inst.Parent
			local sr = inst:FindFirstChild("StarRoot")
			rodFlareSet[inst] = {
				pPart = if p and p:IsA("BasePart") then p else nil,
				starRoot = if sr and sr:IsA("Frame") then sr else nil,
				baseSize = tonumber(inst:GetAttribute("BaseSize")) or 2.0,
				isPrismatic = inst:GetAttribute("IsPrismatic") == true,
				phase = prismSeedCounter * 0.73,
			}
		end
	end
	local function trackRodCore(isHalo: boolean)
		return function(inst: Instance)
			if inst:IsA("BasePart") then
				prismSeedCounter += 1
				rodCoreSet[inst] = {
					baseDiam = tonumber(inst:GetAttribute("BaseDiam")) or inst.Size.X,
					isHalo = isHalo,
					phase = prismSeedCounter * 0.55,
				}
			end
		end
	end
	local trackRodCoreInner = trackRodCore(false)
	local trackRodCoreHalo = trackRodCore(true)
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
	local function trackTitleBillboard(inst: Instance)
		if inst:IsA("BillboardGui") then
			local titleText = inst:FindFirstChild("TitleText")
			local grad = if titleText then titleText:FindFirstChild("TitleGradient") else nil
			local glowLbl = inst:FindFirstChild("TitleGlow")
			local glowStroke = if glowLbl then glowLbl:FindFirstChild("GlowStroke") else nil
			local baseY = tonumber(inst:GetAttribute("BaseOffsetY")) or 2.75
			local style = tostring(inst:GetAttribute("VfxStyle") or "Archivist")
			titleBillboardSet[inst] = {
				grad = if grad and grad:IsA("UIGradient") then grad else nil,
				glowStroke = if glowStroke and glowStroke:IsA("UIStroke") then glowStroke else nil,
				baseOffsetY = baseY,
				vfxStyle = style,
				phase = math.random() * 6.283,
			}
		end
	end
	local function trackRodBodyGlow(inst: Instance)
		if inst:IsA("BasePart") then
			rodBodyGlowSet[inst] = {
				segFrac = tonumber(inst:GetAttribute("SegmentFrac")) or 0.5,
				baseTrans = tonumber(inst:GetAttribute("BaseTrans")) or 0.55,
				isPrismatic = inst:GetAttribute("IsPrismatic") == true,
				phase = math.random() * 1.2,
			}
		end
	end
	local function trackRodPulseRing(inst: Instance)
		if inst:IsA("BasePart") then
			local w = inst:FindFirstChild("PulseRingWeld")
			local sp = inst:GetAttribute("StartPos")
			local ep = inst:GetAttribute("EndPos")
			rodPulseRingSet[inst] = {
				weld = if w and w:IsA("Weld") then w else nil,
				startPos = if typeof(sp) == "Vector3" then sp else Vector3.new(0, 0, -1),
				endPos = if typeof(ep) == "Vector3" then ep else Vector3.new(0, 0, -7),
				baseRad = tonumber(inst:GetAttribute("BaseRad")) or 0.42,
				phase = tonumber(inst:GetAttribute("RingPhase")) or 0,
				speed = tonumber(inst:GetAttribute("RingSpeed")) or 0.75,
				isPrismatic = inst:GetAttribute("IsPrismatic") == true,
			}
		end
	end
	local function trackRodBodyArc(inst: Instance)
		if inst:IsA("Beam") then
			local p = inst.Parent
			rodBodyArcSet[inst] = {
				pPart = if p and p:IsA("BasePart") then p else nil,
				amp = tonumber(inst:GetAttribute("ArcAmp")) or 0.55,
				isPrismatic = inst:GetAttribute("IsPrismatic") == true,
				nextSnap = 0,
			}
		end
	end

	for _, inst in ipairs(CollectionService:GetTagged("PrismaticRodNeon")) do trackPrismNeon(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("PrismaticRodLight")) do trackPrismLight(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodEnergyRibbon")) do trackRodRibbon(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("PrismaticOrbitCrystal")) do trackPrismCrystal(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("GoldenOrbitBrick")) do trackPrismCrystal(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HighTierFishWisp")) do trackHighTierWisp(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodPlasmaArc")) do trackRodArc(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodStarFlare")) do trackRodFlare(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodTipCore")) do trackRodCoreInner(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodTipHalo")) do trackRodCoreHalo(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishTailJoint")) do trackHeldTail(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishJawJoint")) do trackHeldJaw(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishWingLJoint")) do trackHeldWingL(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldFishWingRJoint")) do trackHeldWingR(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HarborTitleBillboard")) do trackTitleBillboard(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodBodyGlow")) do trackRodBodyGlow(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodBodyPulseRing")) do trackRodPulseRing(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("RodBodyArc")) do trackRodBodyArc(inst) end

	local torchLightSet: { [PointLight]: { part: BasePart, baseB: number, baseRange: number, mazeRange: number, phase: number } } = {}
	local torchEmberSet: { [ParticleEmitter]: { part: BasePart } } = {}
	local torchFlameTipSet: { [Motor6D]: { baseC0: CFrame, phase: number } } = {}

	local function trackTorchLight(inst: Instance)
		if inst:IsA("PointLight") and inst.Parent and inst.Parent:IsA("BasePart") then
			torchLightSet[inst] = {
				part = inst.Parent,
				baseB = tonumber(inst:GetAttribute("BaseBrightness")) or inst.Brightness,
				baseRange = tonumber(inst:GetAttribute("BaseRange")) or inst.Range,
				mazeRange = tonumber(inst:GetAttribute("MazeRange")) or 38,
				phase = math.random() * math.pi * 2,
			}
		end
	end
	local function trackTorchEmbers(inst: Instance)
		if inst:IsA("ParticleEmitter") then
			local p = inst:FindFirstAncestorWhichIsA("BasePart")
			if p then
				torchEmberSet[inst] = { part = p }
			end
		end
	end
	local function trackTorchFlameTip(inst: Instance)
		if inst:IsA("Motor6D") then
			torchFlameTipSet[inst] = { baseC0 = inst.C0, phase = math.random() * math.pi * 2 }
		end
	end

	for _, inst in ipairs(CollectionService:GetTagged("HeldTorchLight")) do trackTorchLight(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldTorchEmbers")) do trackTorchEmbers(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HeldTorchFlameTip")) do trackTorchFlameTip(inst) end

	CollectionService:GetInstanceAddedSignal("HeldTorchLight"):Connect(trackTorchLight)
	CollectionService:GetInstanceRemovedSignal("HeldTorchLight"):Connect(function(inst)
		if inst:IsA("PointLight") then torchLightSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("HeldTorchEmbers"):Connect(trackTorchEmbers)
	CollectionService:GetInstanceRemovedSignal("HeldTorchEmbers"):Connect(function(inst)
		if inst:IsA("ParticleEmitter") then torchEmberSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("HeldTorchFlameTip"):Connect(trackTorchFlameTip)
	CollectionService:GetInstanceRemovedSignal("HeldTorchFlameTip"):Connect(function(inst)
		if inst:IsA("Motor6D") then torchFlameTipSet[inst] = nil end
	end)

	CollectionService:GetInstanceAddedSignal("PrismaticRodNeon"):Connect(trackPrismNeon)
	CollectionService:GetInstanceRemovedSignal("PrismaticRodNeon"):Connect(function(inst)
		if inst:IsA("BasePart") then prismNeonSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("PrismaticRodLight"):Connect(trackPrismLight)
	CollectionService:GetInstanceRemovedSignal("PrismaticRodLight"):Connect(function(inst)
		if inst:IsA("PointLight") then prismLightSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodEnergyRibbon"):Connect(trackRodRibbon)
	CollectionService:GetInstanceRemovedSignal("RodEnergyRibbon"):Connect(function(inst)
		if inst:IsA("Beam") then rodRibbonSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodPlasmaArc"):Connect(trackRodArc)
	CollectionService:GetInstanceRemovedSignal("RodPlasmaArc"):Connect(function(inst)
		if inst:IsA("Beam") then rodArcSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodStarFlare"):Connect(trackRodFlare)
	CollectionService:GetInstanceRemovedSignal("RodStarFlare"):Connect(function(inst)
		if inst:IsA("BillboardGui") then rodFlareSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodTipCore"):Connect(trackRodCoreInner)
	CollectionService:GetInstanceRemovedSignal("RodTipCore"):Connect(function(inst)
		if inst:IsA("BasePart") then rodCoreSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodTipHalo"):Connect(trackRodCoreHalo)
	CollectionService:GetInstanceRemovedSignal("RodTipHalo"):Connect(function(inst)
		if inst:IsA("BasePart") then rodCoreSet[inst] = nil end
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
	CollectionService:GetInstanceAddedSignal("HarborTitleBillboard"):Connect(trackTitleBillboard)
	CollectionService:GetInstanceRemovedSignal("HarborTitleBillboard"):Connect(function(inst)
		if inst:IsA("BillboardGui") then titleBillboardSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodBodyGlow"):Connect(trackRodBodyGlow)
	CollectionService:GetInstanceRemovedSignal("RodBodyGlow"):Connect(function(inst)
		if inst:IsA("BasePart") then rodBodyGlowSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodBodyPulseRing"):Connect(trackRodPulseRing)
	CollectionService:GetInstanceRemovedSignal("RodBodyPulseRing"):Connect(function(inst)
		if inst:IsA("BasePart") then rodPulseRingSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("RodBodyArc"):Connect(trackRodBodyArc)
	CollectionService:GetInstanceRemovedSignal("RodBodyArc"):Connect(function(inst)
		if inst:IsA("Beam") then rodBodyArcSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("PrismaticOrbitCrystal"):Connect(trackPrismCrystal)
	CollectionService:GetInstanceRemovedSignal("PrismaticOrbitCrystal"):Connect(function(inst)
		if inst:IsA("BasePart") then prismCrystalSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("GoldenOrbitBrick"):Connect(trackPrismCrystal)
	CollectionService:GetInstanceRemovedSignal("GoldenOrbitBrick"):Connect(function(inst)
		if inst:IsA("BasePart") then prismCrystalSet[inst] = nil end
	end)
	CollectionService:GetInstanceAddedSignal("HighTierFishWisp"):Connect(trackHighTierWisp)
	CollectionService:GetInstanceRemovedSignal("HighTierFishWisp"):Connect(function(inst)
		if inst:IsA("Beam") then highTierWispSet[inst] = nil end
	end)

	local function trackAmbientLight(inst: Instance)
		if inst:IsA("PointLight") then
			ambientLightSet[inst] = tonumber(inst:GetAttribute("BaseBrightness")) or 1.6
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("HighTierAmbientLight")) do trackAmbientLight(inst) end
	CollectionService:GetInstanceAddedSignal("HighTierAmbientLight"):Connect(trackAmbientLight)
	CollectionService:GetInstanceRemovedSignal("HighTierAmbientLight"):Connect(function(inst)
		if inst:IsA("PointLight") then ambientLightSet[inst] = nil end
	end)

	local function trackTitleBadge(inst: Instance)
		if inst:IsA("Frame") then titleBadgeSet[inst] = true end
	end
	for _, inst in ipairs(CollectionService:GetTagged("AnimatedTitleBadge")) do trackTitleBadge(inst) end
	CollectionService:GetInstanceAddedSignal("AnimatedTitleBadge"):Connect(trackTitleBadge)
	CollectionService:GetInstanceRemovedSignal("AnimatedTitleBadge"):Connect(function(inst)
		if inst:IsA("Frame") then titleBadgeSet[inst] = nil end
	end)

	-- Track PoseidonRod & AquaRod live spiraling water ribbons, prong/crescent arcs & collar overdrive sparks!
	local poseidonSpiralSet: { [BasePart]: { { att: Attachment, baseAngle: number, radius: number, zPos: number, dThetaPerZ: number, drPerZ: number, strand: number } } } = {}
	local poseidonProngArcSet: { [Beam]: { baseSign: number, rodLevel: number, isAqua: boolean, baseWidth0: number, baseWidth1: number } } = {}
	local rodCollarSparkSet: { [ParticleEmitter]: { baseRate: number, rodId: string } } = {}
	local function trackPoseidonSpiral(inst: Instance)
		if inst:IsA("BasePart") then
			local function scan()
				if not inst.Parent then return end
				local list = {}
				for _, child in ipairs(inst:GetChildren()) do
					if child:IsA("Attachment") and string.sub(child.Name, 1, 11) == "SpiralNode_" then
						table.insert(list, {
							att = child,
							baseAngle = tonumber(child:GetAttribute("BaseAngle")) or 0,
							radius = tonumber(child:GetAttribute("Radius")) or 0.5,
							zPos = tonumber(child:GetAttribute("ZPos")) or 0,
							dThetaPerZ = tonumber(child:GetAttribute("DThetaPerZ")) or 1.8,
							drPerZ = tonumber(child:GetAttribute("DrPerZ")) or 0,
							strand = tonumber(child:GetAttribute("Strand")) or 1,
						})
					end
				end
				if #list > 0 then
					poseidonSpiralSet[inst] = list
				end
			end
			scan()
			if not poseidonSpiralSet[inst] then
				task.delay(0.15, scan)
			end
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("PoseidonSpiralVfx")) do trackPoseidonSpiral(inst) end
	CollectionService:GetInstanceAddedSignal("PoseidonSpiralVfx"):Connect(trackPoseidonSpiral)
	CollectionService:GetInstanceRemovedSignal("PoseidonSpiralVfx"):Connect(function(inst)
		if inst:IsA("BasePart") then poseidonSpiralSet[inst] = nil end
	end)

	local function trackPoseidonProngArc(inst: Instance)
		if inst:IsA("Beam") then
			poseidonProngArcSet[inst] = {
				baseSign = tonumber(inst:GetAttribute("BaseSign")) or 1,
				rodLevel = tonumber(inst:GetAttribute("RodLevel")) or 3,
				isAqua = (tostring(inst:GetAttribute("ArcStyle") or "") == "AquaCrescent"),
				baseWidth0 = inst.Width0,
				baseWidth1 = inst.Width1,
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("PoseidonProngArc")) do trackPoseidonProngArc(inst) end
	CollectionService:GetInstanceAddedSignal("PoseidonProngArc"):Connect(trackPoseidonProngArc)
	CollectionService:GetInstanceRemovedSignal("PoseidonProngArc"):Connect(function(inst)
		if inst:IsA("Beam") then poseidonProngArcSet[inst] = nil end
	end)

	local function trackRodCollarSpark(inst: Instance)
		if inst:IsA("ParticleEmitter") then
			rodCollarSparkSet[inst] = {
				baseRate = tonumber(inst:GetAttribute("BaseRate")) or inst.Rate,
				rodId = tostring(inst:GetAttribute("RodId") or "PoseidonRod"),
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("RodCollarSpark")) do trackRodCollarSpark(inst) end
	CollectionService:GetInstanceAddedSignal("RodCollarSpark"):Connect(trackRodCollarSpark)
	CollectionService:GetInstanceRemovedSignal("RodCollarSpark"):Connect(function(inst)
		if inst:IsA("ParticleEmitter") then rodCollarSparkSet[inst] = nil end
	end)

	-- 4-Tier Potato-Device Rod VFX Budgeter (event-tracked Beams, Emitters, Jagged Lightning, Tip Plumes & Dynamic Rod Lights!)
	local managedRodBeams: { [Beam]: { tier: number, baseSegs: number, host: BasePart? } } = {}
	local managedRodEmitters: { [ParticleEmitter]: { tier: number, baseRate: number, host: BasePart?, isHalo: boolean } } = {}
	local rodDynamicLightSet: { [PointLight]: { tier: number, rodId: string, baseRange: number, baseBright: number, baseCol: Color3, biteCol: Color3, host: BasePart?, phase: number } } = {}
	local jaggedLightningSet: { [Attachment]: { basePos: Vector3, amp: number, seed: number, host: BasePart? } } = {}
	local rodTipPlumeSet: { [Beam]: { style: string, phase: number, w0: number, w1: number, host: BasePart? } } = {}

	local function resolveVfxHostPart(inst: Instance): BasePart?
		local p: Instance? = inst.Parent
		while p and p ~= workspace do
			if p:IsA("BasePart") then
				return p
			end
			p = p.Parent
		end
		return nil
	end

	local function trackManagedRodVfx(inst: Instance)
		local tier = math.clamp(math.floor(tonumber(inst:GetAttribute("VfxTier")) or 2), 1, 3)
		if inst:IsA("Beam") then
			managedRodBeams[inst] = {
				tier = tier,
				baseSegs = math.clamp(math.floor(tonumber(inst:GetAttribute("BaseSegments")) or inst.Segments), 1, 24),
				host = resolveVfxHostPart(inst),
			}
		elseif inst:IsA("ParticleEmitter") then
			local n = inst.Name
			local isHalo = (
				string.find(n, "Portal", 1, true) ~= nil
				or string.find(n, "Halo", 1, true) ~= nil
				or string.find(n, "Maelstrom", 1, true) ~= nil
				or string.find(n, "Vortex", 1, true) ~= nil
			)
			managedRodEmitters[inst] = {
				tier = tier,
				baseRate = tonumber(inst:GetAttribute("BaseRate")) or inst.Rate,
				host = resolveVfxHostPart(inst),
				isHalo = isHalo,
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("RodVfxManaged")) do trackManagedRodVfx(inst) end
	CollectionService:GetInstanceAddedSignal("RodVfxManaged"):Connect(trackManagedRodVfx)
	CollectionService:GetInstanceRemovedSignal("RodVfxManaged"):Connect(function(inst)
		if inst:IsA("Beam") then managedRodBeams[inst] = nil
		elseif inst:IsA("ParticleEmitter") then managedRodEmitters[inst] = nil end
	end)

	local function trackJaggedLightning(inst: Instance)
		if inst:IsA("Attachment") then
			jaggedLightningSet[inst] = {
				basePos = (inst:GetAttribute("BasePos") :: Vector3?) or inst.Position,
				amp = tonumber(inst:GetAttribute("JitterAmp")) or 0.24,
				seed = tonumber(inst:GetAttribute("BoltSeed")) or 1.0,
				host = resolveVfxHostPart(inst),
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("RodJaggedLightning")) do trackJaggedLightning(inst) end
	CollectionService:GetInstanceAddedSignal("RodJaggedLightning"):Connect(trackJaggedLightning)
	CollectionService:GetInstanceRemovedSignal("RodJaggedLightning"):Connect(function(inst)
		if inst:IsA("Attachment") then jaggedLightningSet[inst] = nil end
	end)

	local function trackRodTipPlume(inst: Instance)
		if inst:IsA("Beam") then
			rodTipPlumeSet[inst] = {
				style = tostring(inst:GetAttribute("PlumeStyle") or "PoseidonTorrent"),
				phase = tonumber(inst:GetAttribute("PlumePhase")) or 0,
				w0 = tonumber(inst:GetAttribute("BaseWidth0")) or inst.Width0,
				w1 = tonumber(inst:GetAttribute("BaseWidth1")) or inst.Width1,
				host = resolveVfxHostPart(inst),
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("RodTipPlume")) do trackRodTipPlume(inst) end
	CollectionService:GetInstanceAddedSignal("RodTipPlume"):Connect(trackRodTipPlume)
	CollectionService:GetInstanceRemovedSignal("RodTipPlume"):Connect(function(inst)
		if inst:IsA("Beam") then rodTipPlumeSet[inst] = nil end
	end)

	local function trackRodDynamicLight(inst: Instance)
		if inst:IsA("PointLight") then
			rodDynamicLightSet[inst] = {
				tier = math.clamp(math.floor(tonumber(inst:GetAttribute("VfxTier")) or 1), 1, 3),
				rodId = tostring(inst:GetAttribute("RodId") or "PoseidonRod"),
				baseRange = tonumber(inst:GetAttribute("BaseRange")) or inst.Range,
				baseBright = tonumber(inst:GetAttribute("BaseBrightness")) or inst.Brightness,
				baseCol = (inst:GetAttribute("BaseColor") :: Color3?) or inst.Color,
				biteCol = (inst:GetAttribute("BiteColor") :: Color3?) or inst.Color,
				host = resolveVfxHostPart(inst),
				phase = math.random() * math.pi * 2,
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("RodDynamicLight")) do trackRodDynamicLight(inst) end
	CollectionService:GetInstanceAddedSignal("RodDynamicLight"):Connect(trackRodDynamicLight)
	CollectionService:GetInstanceRemovedSignal("RodDynamicLight"):Connect(function(inst)
		if inst:IsA("PointLight") then rodDynamicLightSet[inst] = nil end
	end)

	local lastBudgetPassAt = 0
	local function applyRodVfxPerfBudget()
		local perfTier = PerfConfig.getTier(localPlayer)
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local localChar = localPlayer.Character
		local isFP = Lighting:GetAttribute("_FirstPersonView") == true
		local otherCullDist = if perfTier >= 3 then 28 elseif perfTier == 2 then 45 elseif perfTier == 1 then 85 else 110
		local localMaxTier = if perfTier >= 3 then 1 elseif perfTier == 2 then 2 else 3
		local otherMaxTier = if perfTier >= 2 then 1 else 2
		local localSegCap = if perfTier >= 3 then 4 elseif perfTier == 2 then 6 elseif perfTier == 1 then 8 else 14
		local otherSegCap = if perfTier >= 2 then 4 else 6
		local localRateScale = if perfTier >= 3 then 0.25 elseif perfTier == 2 then 0.55 elseif perfTier == 1 then 0.85 else 1.0
		local otherRateScale = if perfTier >= 3 then 0.0 elseif perfTier == 2 then 0.35 else 0.65

		for beam, info in pairs(managedRodBeams) do
			if not beam.Parent then
				managedRodBeams[beam] = nil
			elseif beam:IsDescendantOf(workspace) then
				local host = info.host
				if not host or not host.Parent then
					host = resolveVfxHostPart(beam)
					info.host = host
				end
				local isLocal = localChar ~= nil and beam:IsDescendantOf(localChar)
				local holsterAnc = beam:FindFirstAncestor("BackHolsteredRod")
				local isHolster = holsterAnc ~= nil
				local isHiddenHolster = isHolster and holsterAnc:GetAttribute("ShouldShow") == false
				local inRange = isLocal or (host ~= nil and (not camPos or (camPos - host.Position).Magnitude <= otherCullDist))
				local allowed = (not isHiddenHolster) and inRange and (info.tier <= (if isLocal and not isHolster then localMaxTier else otherMaxTier))
				if isHolster and perfTier >= 3 then
					allowed = false
				end
				if beam.Enabled ~= allowed then
					beam.Enabled = allowed
				end
				if allowed then
					local targetSegs = math.min(info.baseSegs, if isLocal then localSegCap else otherSegCap)
					if beam.Segments ~= targetSegs then
						beam.Segments = targetSegs
					end
				end
			end
		end

		for em, info in pairs(managedRodEmitters) do
			if not em.Parent then
				managedRodEmitters[em] = nil
			elseif em:IsDescendantOf(workspace) then
				local host = info.host
				if not host or not host.Parent then
					host = resolveVfxHostPart(em)
					info.host = host
				end
				local isLocal = localChar ~= nil and em:IsDescendantOf(localChar)
				local holsterAnc = em:FindFirstAncestor("BackHolsteredRod")
				local isHolster = holsterAnc ~= nil
				local isHiddenHolster = isHolster and holsterAnc:GetAttribute("ShouldShow") == false
				local inRange = isLocal or (host ~= nil and (not camPos or (camPos - host.Position).Magnitude <= otherCullDist))
				local rateScale = if isLocal and not isHolster then localRateScale else otherRateScale
				local allowed = (not isHiddenHolster)
					and inRange
					and rateScale > 0
					and (info.tier <= (if isLocal and not isHolster then localMaxTier else otherMaxTier))
					and not (isLocal and isFP and info.isHalo)
				if isHolster and perfTier >= 2 then
					allowed = false
				end
				if em.Enabled ~= allowed then
					em.Enabled = allowed
				end
				if allowed then
					local newRate = math.max(1, math.floor(info.baseRate * rateScale + 0.5))
					-- Preserve RodCollarSpark bite overdrive when actively biting!
					if not (isLocal and bobberIsBiting and rodCollarSparkSet[em] ~= nil) and em.Rate ~= newRate then
						em.Rate = newRate
					end
				end
			end
		end
	end

	localPlayer:GetAttributeChangedSignal("PerfTier"):Connect(function()
		lastBudgetPassAt = 0
		applyRodVfxPerfBudget()
	end)
	localPlayer:GetAttributeChangedSignal("PerfMode"):Connect(function()
		lastBudgetPassAt = 0
		applyRodVfxPerfBudget()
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
				local chHum = ch:FindFirstChildOfClass("Humanoid")
				local isSwimming = chHum ~= nil and chHum:GetState() == Enum.HumanoidStateType.Swimming
				local isFishing = (plr == localPlayer and localRigState ~= nil) or (remoteFishers[plr.UserId] ~= nil)
				local tool = if (not isFishing and not isSwimming) then ch:FindFirstChildOfClass("Tool") else nil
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
						local flexScale = tonumber(tool and tool:GetAttribute("FlexFishScale")) or 1.65
						local wideSpread = math.clamp((flexScale - 1.6) * 14, 0, 22)
						if m.isR6 then
							if m.rShoulder and m.rShoulder.Parent then
								m.rShoulder.Transform = CFrame.Angles(0, math.rad(-wideSpread * 0.5), math.rad(76 + sway + wideSpread * 0.3))
							end
							if m.lShoulder and m.lShoulder.Parent then
								m.lShoulder.Transform = CFrame.Angles(0, math.rad(wideSpread * 0.5), math.rad(-(68 - sway + wideSpread * 0.3)))
							end
						else
							if m.rShoulder and m.rShoulder.Parent then
								m.rShoulder.Transform = CFrame.Angles(math.rad(76 + sway + wideSpread * 0.25), math.rad(-10 - wideSpread * 0.6), math.rad(8 + wideSpread * 0.45))
							end
							if m.rElbow and m.rElbow.Parent then
								m.rElbow.Transform = CFrame.Angles(math.rad(math.max(12, 28 - wideSpread * 0.45)), 0, 0)
							end
							if m.lShoulder and m.lShoulder.Parent then
								m.lShoulder.Transform = CFrame.Angles(math.rad(68 - sway + wideSpread * 0.25), math.rad(28 - wideSpread * 0.7), math.rad(-10 - wideSpread * 0.45))
							end
							if m.lElbow and m.lElbow.Parent then
								m.lElbow.Transform = CFrame.Angles(math.rad(math.max(24, 56 - wideSpread * 0.75)), 0, 0)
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
	local fxFrame = 0
	RunService.Heartbeat:Connect(function(dt)
		fxFrame += 1
		local perfTier = PerfConfig.getTier(localPlayer)
		local perfSpec = PerfConfig.getSpec(perfTier)
		local stepDiv = if perfTier >= 3 then 4 elseif perfTier == 2 then 3 elseif perfTier == 1 then 2 else 1
		local halfRatePass = (fxFrame % stepDiv == 0)
		local lowVfx = perfTier >= 2
		local maxFxDist = perfSpec.effectsMaxDist
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local tNow = os.clock()

		-- 1. Stylized Curved Rod Shaft Glow-Gradient Ribbons (silky wave flow + dynamic width/intensity surge during bites!)
		local localChar = localPlayer.Character
		local localTension = if bobberIsBiting then (0.45 + bobberPullFrac * 0.95) else 0
		for beam, info in pairs(rodRibbonSet) do
			if not beam.Parent then
				rodRibbonSet[beam] = nil
			elseif beam:IsDescendantOf(workspace) then
				local pPart = info.pPart
				if pPart and pPart.Parent then
					local isLocalRod = localChar ~= nil and beam:IsDescendantOf(localChar)
					local d = if camPos and not isLocalRod then (camPos - pPart.Position).Magnitude else 0
					if isLocalRod or (d <= maxFxDist and (d <= 60 or halfRatePass)) then
						local boost = if isLocalRod then (1 + localTension * 0.85) else 1
						local w = math.sin(tNow * (3.0 * boost) + info.phase) * (info.amp * boost)
						local w2 = math.cos(tNow * (2.5 * boost) + info.phase) * (info.amp * 0.88 * boost)
						beam.CurveSize0 = w
						beam.CurveSize1 = -w2
						beam.Width0 = info.w0 * (1 + (boost - 1) * 0.55)
						beam.Width1 = info.w1 * (1 + (boost - 1) * 0.55)
					end
				end
			end
		end

		-- 1B. Floating Orbiting Faceted Diamond Crystals along PrismaticIndexRod (speeds up & widens subtly during bites!)
		for shard, info in pairs(prismCrystalSet) do
			if not shard.Parent then
				prismCrystalSet[shard] = nil
			elseif shard:IsDescendantOf(workspace) and info.weld and info.weld.Parent then
				local isLocalRod = localChar ~= nil and shard:IsDescendantOf(localChar)
				local d = if camPos and not isLocalRod then (camPos - shard.Position).Magnitude else 0
				if isLocalRod or (d <= maxFxDist and (d <= 60 or halfRatePass)) then
					local surge = if isLocalRod and bobberIsBiting then (1 + localTension * 0.90) else 1
					local ang = tNow * info.speed * surge + info.phase
					local rad = info.rad * (if isLocalRod and bobberIsBiting then (1.06 + bobberPullFrac * 0.20) else 1.0)
					local bobZ = math.sin(tNow * 2.4 + info.phase) * 0.16
					info.weld.C0 = CFrame.new(math.cos(ang) * rad, info.y + math.sin(ang) * rad, info.z + bobZ)
						* CFrame.Angles(tNow * 1.4 + info.phase, ang, math.rad(45))
				end
			end
		end

		-- 1B-0. Periodic 4-tier potato-device Rod VFX distance/tier budget pass (~3 Hz, negligible CPU!)
		if (tNow - lastBudgetPassAt) >= 0.35 then
			lastBudgetPassAt = tNow
			applyRodVfxPerfBudget()
		end

		-- 1B-2. Distinct Live Stick-Rod VFX with Exact Analytic 3D Helix Tangent Rotation (Zero-Kink Smooth Coils!)
		if perfTier <= 2 then
			for handlePart, nodes in pairs(poseidonSpiralSet) do
				if not handlePart.Parent then
					poseidonSpiralSet[handlePart] = nil
				elseif handlePart:IsDescendantOf(workspace) then
					local isLocalRod = localChar ~= nil and handlePart:IsDescendantOf(localChar)
					local d = if camPos and not isLocalRod then (camPos - handlePart.Position).Magnitude else 0
					if isLocalRod or (d <= maxFxDist and (d <= 60 or halfRatePass)) then
						local pLvl = math.clamp(tonumber(handlePart:GetAttribute("PoseidonRodLevel")) or 1, 1, 5)
						local isAquaSpiral = (tostring(handlePart:GetAttribute("SpiralRodId") or "") == "AquaRod")
						if isAquaSpiral then
							-- AquaRod: silky phase-locked laminar 3D helix ribbons with analytic tangent alignment!
							local baseSpin = 1.45 + (pLvl - 1) * 0.16
							local spinSpeed = if isLocalRod and bobberIsBiting then (baseSpin * 2.0 + localTension * 1.8) else baseSpin
							for _, node in ipairs(nodes) do
								if node.att.Parent then
									local waveBreath = 1.0 + math.sin(tNow * 3.4 - node.zPos * 1.2 + node.strand * math.pi) * 0.08
									local ang = node.baseAngle + tNow * spinSpeed * (if node.strand == 1 then 1 else 0.94)
									local r = node.radius * waveBreath
									local cosA = math.cos(ang)
									local sinA = math.sin(ang)
									local pos = Vector3.new(cosA * r, sinA * r, node.zPos)
									local tx = -r * node.dThetaPerZ * sinA + node.drPerZ * cosA
									local ty = r * node.dThetaPerZ * cosA + node.drPerZ * sinA
									local tangent = Vector3.new(tx, ty, -1.0).Unit
									local up = tangent:Cross(Vector3.new(cosA, sinA, 0))
									up = if up.Magnitude < 1e-4 then Vector3.new(0, 1, 0) else up.Unit
									node.att.CFrame = CFrame.fromMatrix(pos, tangent, up, tangent:Cross(up).Unit)
								end
							end
						else
							-- PoseidonRod: counter-rotating Atlantean storm current + radiant gold 3D helix with analytic tangent alignment!
							local baseSpin = 1.75 + (pLvl - 1) * 0.20
							local spinSpeed = if isLocalRod and bobberIsBiting then (baseSpin * 1.95 + localTension * 2.4) else baseSpin
							local radPulse = 1.0 + math.sin(tNow * (if isLocalRod and bobberIsBiting then 8.5 else 3.2)) * 0.05
							for _, node in ipairs(nodes) do
								if node.att.Parent then
									local ang = node.baseAngle + tNow * spinSpeed * (if node.strand == 1 then 1 else -1.12)
									local r = node.radius * radPulse
									local cosA = math.cos(ang)
									local sinA = math.sin(ang)
									local pos = Vector3.new(cosA * r, sinA * r, node.zPos)
									local tx = -r * node.dThetaPerZ * sinA + node.drPerZ * cosA
									local ty = r * node.dThetaPerZ * cosA + node.drPerZ * sinA
									local tangent = Vector3.new(tx, ty, -1.0).Unit
									local up = tangent:Cross(Vector3.new(cosA, sinA, 0))
									up = if up.Magnitude < 1e-4 then Vector3.new(0, 1, 0) else up.Unit
									node.att.CFrame = CFrame.fromMatrix(pos, tangent, up, tangent:Cross(up).Unit)
								end
							end
						end
					end
				end
			end
			for arcBeam, info in pairs(poseidonProngArcSet) do
				if not arcBeam.Parent then
					poseidonProngArcSet[arcBeam] = nil
				elseif arcBeam:IsDescendantOf(workspace) then
					local isLocalRod = localChar ~= nil and arcBeam:IsDescendantOf(localChar)
					local biteBoost = if isLocalRod and bobberIsBiting then (1 + localTension * 0.75) else 1
					if info.isAqua then
						-- AquaRod: silky harmonic crescent moon-tide breathing!
						local breath = math.sin(tNow * (3.8 * biteBoost) + info.baseSign * 1.5) * 0.11
						arcBeam.CurveSize0 = (0.30 + breath) * info.baseSign
						arcBeam.CurveSize1 = -(0.22 - breath * 0.6) * info.baseSign
						arcBeam.Width0 = info.baseWidth0 * (1 + (biteBoost - 1) * 0.45)
						arcBeam.Width1 = info.baseWidth1 * (1 + (biteBoost - 1) * 0.45)
					else
						-- PoseidonRod: crackling high-voltage Atlantean sea-lightning!
						local freq = 24 * biteBoost
						local jitter = math.sin(tNow * freq + info.baseSign * 3.1) * (0.18 * biteBoost) + math.cos(tNow * 41) * 0.10
						arcBeam.CurveSize0 = (0.30 + jitter) * info.baseSign
						arcBeam.CurveSize1 = -(0.24 - jitter * 0.8) * info.baseSign
						arcBeam.Width0 = info.baseWidth0 * (1 + (biteBoost - 1) * 0.55)
						arcBeam.Width1 = info.baseWidth1 * (1 + (biteBoost - 1) * 0.55)
					end
				end
			end
			for sparkEm, info in pairs(rodCollarSparkSet) do
				if not sparkEm.Parent then
					rodCollarSparkSet[sparkEm] = nil
				elseif sparkEm:IsDescendantOf(workspace) then
					local isLocalRod = localChar ~= nil and sparkEm:IsDescendantOf(localChar)
					if isLocalRod and bobberIsBiting then
						sparkEm.Rate = math.min(24, info.baseRate * (2.2 + localTension * 1.5))
					else
						sparkEm.Rate = info.baseRate
					end
				end
			end
			-- 3D Jagged Head Lightning Bolts (~20 Hz snappy electric vertex jitter!)
			local boltTick = math.floor(tNow * 20)
			for att, info in pairs(jaggedLightningSet) do
				if not att.Parent then
					jaggedLightningSet[att] = nil
				elseif att:IsDescendantOf(workspace) then
					local isLocalRod = localChar ~= nil and att:IsDescendantOf(localChar)
					local host = info.host
					local d = if camPos and not isLocalRod and host then (camPos - host.Position).Magnitude else 0
					if isLocalRod or (d <= maxFxDist and (d <= 55 or halfRatePass)) then
						local surge = if isLocalRod and bobberIsBiting then (1.35 + localTension * 0.55) else 1.0
						local s = boltTick * 1.37 + info.seed
						local jx = math.sin(s * 7.3) * info.amp * surge
						local jy = math.cos(s * 11.1 + 1.4) * info.amp * 0.85 * surge
						local jz = math.sin(s * 5.9 + 2.6) * info.amp * 0.40 * surge
						att.Position = info.basePos + Vector3.new(jx, jy, jz)
					end
				end
			end
			-- Forward Tip Plumes (Poseidon surging dual ocean torrent & Aqua cyan energy jet — 1.6x wider during bites!)
			for plume, info in pairs(rodTipPlumeSet) do
				if not plume.Parent then
					rodTipPlumeSet[plume] = nil
				elseif plume:IsDescendantOf(workspace) and plume.Enabled then
					local isLocalRod = localChar ~= nil and plume:IsDescendantOf(localChar)
					local host = info.host
					local d = if camPos and not isLocalRod and host then (camPos - host.Position).Magnitude else 0
					if isLocalRod or (d <= maxFxDist and (d <= 55 or halfRatePass)) then
						local biteBoost = if isLocalRod and bobberIsBiting then (1.0 + 0.60 * math.clamp(0.4 + localTension, 0, 1)) else 1.0
						if info.style == "AquaJet" then
							local pulse = 1.0 + math.sin(tNow * 9.5) * 0.14
							plume.Width0 = info.w0 * pulse * biteBoost
							plume.Width1 = info.w1 * pulse * biteBoost
							plume.CurveSize0 = math.sin(tNow * 6.2) * 0.24 * biteBoost
							plume.CurveSize1 = -math.cos(tNow * 5.4) * 0.28 * biteBoost
						else
							local w0 = math.sin(tNow * 4.2 + info.phase) * 1.05 * biteBoost
							local w1 = math.cos(tNow * 3.6 + info.phase) * 1.25 * biteBoost
							plume.CurveSize0 = w0
							plume.CurveSize1 = -w1
							plume.Width0 = info.w0 * biteBoost
							plume.Width1 = info.w1 * biteBoost
						end
					end
				end
			end
		end

		-- 1C. Bioluminescent Flowing Glow-Gradient Wisps on Legendary & Mythic Fish (paused on Low!)
		if perfTier < 3 then
			local isNightGlow = workspace:GetAttribute("IsNightTide") == true
			local srBoost = tonumber(workspace:GetAttribute("SunriseBlend")) or 0
			local skyGlowMult = if isNightGlow then 1.24 elseif srBoost > 0.1 then (1 + 0.18 * srBoost) else 1.0
			local maxWispDist = if perfTier >= 2 then 55 elseif perfTier == 1 then 85 else 135
			for wisp, info in pairs(highTierWispSet) do
				if not wisp.Parent then
					highTierWispSet[wisp] = nil
				elseif wisp:IsDescendantOf(workspace) then
					local pPart = info.pPart
					if pPart and pPart.Parent then
						local d = if camPos then (camPos - pPart.Position).Magnitude else 0
						if d <= maxWispDist and (d <= 60 or halfRatePass) then
							local spd = if info.isMythic then 2.6 else 2.1
							wisp.CurveSize0 = math.sin(tNow * spd + info.phase) * info.amp
							wisp.CurveSize1 = -math.cos(tNow * (spd * 0.84) + info.phase) * info.amp * 0.92
							wisp.Width0 = info.w0 * skyGlowMult
							wisp.Width1 = info.w1 * skyGlowMult
						end
					end
				end
			end
		end

		-- 1D. Breathing Glow Pulse on Ambient Lights & Living Pixel Title Badges (event-tracked!)
		if perfTier < 3 then
			for light, baseB in pairs(ambientLightSet) do
				if not light.Parent then
					ambientLightSet[light] = nil
				elseif light:IsDescendantOf(workspace) then
					local mult = if lowVfx then 0.65 else (1.0 + 0.18 * math.sin(tNow * 2.6))
					light.Brightness = baseB * mult
				end
			end
		end
		if perfTier < 2 and halfRatePass then
			for badge in pairs(titleBadgeSet) do
				if not badge.Parent then
					titleBadgeSet[badge] = nil
				else
					if badge:GetAttribute("SwayBadge") == true then
						badge.Rotation = math.sin(tNow * 1.8) * 1.5
					end
					local lure = badge:FindFirstChild("LureHalo")
					if lure and lure:IsA("Frame") then
						lure.BackgroundTransparency = 0.50 + 0.25 * math.sin(tNow * 3.4)
					end
				end
			end
		end

		-- 2. Crackling Electric / Plasma Tip Arcs (snappy electric tendril jitter like the reference plasma spheres!)
		for arc, info in pairs(rodArcSet) do
			if not arc.Parent then
				rodArcSet[arc] = nil
			elseif arc:IsDescendantOf(workspace) then
				local pPart = info.pPart
				if pPart and pPart.Parent and (not camPos or (camPos - pPart.Position).Magnitude <= maxFxDist) then
					local isLocalRod = localChar ~= nil and arc:IsDescendantOf(localChar)
					local snapInterval = if info.isBite or (isLocalRod and bobberIsBiting) then math.max(0.045, 0.08 - bobberPullFrac * 0.03) else 0.095
					if tNow >= info.nextSnap then
						info.nextSnap = tNow + snapInterval + math.random() * 0.03
						local a0 = arc.Attachment0
						local a1 = arc.Attachment1
						local r = info.radius * (if info.isBite or (isLocalRod and bobberIsBiting) then (1.05 + bobberPullFrac * 0.35) else 1.0)
						local ang0 = math.random() * math.pi * 2
						local ang1 = ang0 + math.rad(100 + math.random(0, 120))
						if a0 then
							a0.Position = Vector3.new(math.cos(ang0) * r, math.sin(ang0) * r, -0.05 + (math.random() - 0.5) * 0.25)
						end
						if a1 then
							a1.Position = Vector3.new(math.cos(ang1) * r, math.sin(ang1) * r, -0.10 + (math.random() - 0.5) * 0.25)
						end
						local curveMag = r * (0.7 + math.random() * 0.75)
						arc.CurveSize0 = if math.random() > 0.5 then curveMag else -curveMag
						arc.CurveSize1 = if math.random() > 0.5 then curveMag else -curveMag
					end
				end
			end
		end

		-- 2B. Rotating Stylized 4-Point/6-Point Star Flares & Breathing Tip Plasma Cores!
		local isFPNow = Lighting:GetAttribute("_FirstPersonView") == true
		local otherFlareCullDist = if perfTier >= 3 then 28 elseif perfTier == 2 then 48 else maxFxDist
		for flare, info in pairs(rodFlareSet) do
			if not flare.Parent then
				rodFlareSet[flare] = nil
			elseif flare:IsDescendantOf(workspace) then
				local pPart = info.pPart
				if pPart and pPart.Parent then
					local holsterAncestor = flare:FindFirstAncestor("BackHolsteredRod")
					local isLocalRod = localChar ~= nil and flare:IsDescendantOf(localChar)
					local d = if camPos and not isLocalRod then (camPos - pPart.Position).Magnitude else 0
					-- Allow invisible Tip anchors on custom modular rods (PoseidonRod/AquaRod) while still hiding stowed holsters & First-Person lens glare!
					local isHidden = (holsterAncestor ~= nil and holsterAncestor:GetAttribute("ShouldShow") == false)
						or (isLocalRod and isFPNow)
						or (not isLocalRod and d > otherFlareCullDist)
						or (pPart.Transparency >= 0.99 and pPart.Name ~= "Handle" and pPart.Name ~= "Tip")
					if isHidden then
						if flare.Enabled then
							flare.Enabled = false
						end
						continue
					end
					if not flare.Enabled then
						flare.Enabled = true
					end
					if isLocalRod or (d <= 60 or halfRatePass) then
						local surge = if isLocalRod and bobberIsBiting then (1.22 + bobberPullFrac * 0.45) else 1.0
						local pulse = (0.90 + 0.14 * math.sin(tNow * 4.2 + info.phase)) * surge
						local sz = info.baseSize * pulse
						flare.Size = UDim2.fromScale(sz, sz)
						if info.starRoot and info.starRoot.Parent then
							info.starRoot.Rotation = (tNow * (if isLocalRod and bobberIsBiting then 86 else 30) + info.phase * 40) % 360
						end
					end
				end
			end
		end

		-- 2B-2. Day/Night & Bite-Reactive Dynamic Rod Lighting (Shadows=false, strictly 4-tier potato budgeted!)
		local rodInMaze = tostring(Lighting:GetAttribute("_ActiveMaze") or "") ~= ""
		local rodIsNight = workspace:GetAttribute("IsNightTide") == true
		local rodEnvBrightMult = if rodInMaze then 1.24 elseif rodIsNight then 1.18 else 0.58
		local rodLightRangeScale = if perfTier >= 3 then 0.65 elseif perfTier == 2 then 0.85 else 1.0
		local otherRodLightDist = if perfTier >= 3 then 0 elseif perfTier == 2 then 25 else 55
		for light, info in pairs(rodDynamicLightSet) do
			if not light.Parent then
				rodDynamicLightSet[light] = nil
			elseif light:IsDescendantOf(workspace) then
				local host = info.host
				if not host or not host.Parent then
					host = resolveVfxHostPart(light)
					info.host = host
				end
				local isLocal = localChar ~= nil and light:IsDescendantOf(localChar)
				local isHolster = light:FindFirstAncestor("BackHolsteredRod") ~= nil
				local d = if camPos and not isLocal and host then (camPos - host.Position).Magnitude else 0
				local allow = false
				if not isHolster then
					if isLocal then
						allow = (info.tier == 1) or (perfTier <= 1)
					elseif info.tier == 1 and otherRodLightDist > 0 and d <= otherRodLightDist then
						allow = true
					end
				end
				if light.Enabled ~= allow then
					light.Enabled = allow
				end
				if allow and (isLocal or d <= 40 or halfRatePass) then
					local biteFrac = if isLocal and bobberIsBiting then math.clamp(0.45 + bobberPullFrac * 0.55, 0, 1) else 0
					local maxRange = if perfTier >= 3 then 12 else 26
					local tgtRange = math.min(maxRange, info.baseRange * rodLightRangeScale * (1 + biteFrac * 0.22))
					local pulse: number
					if info.rodId == "PoseidonRod" then
						-- PoseidonRod: subtle storm pulse at idle, rapid electric crackle during bites!
						local crackle = if biteFrac > 0 then (math.sin(tNow * 28 + info.phase) * 0.16 + math.cos(tNow * 43) * 0.08) else (math.sin(tNow * 4.2 + info.phase) * 0.08)
						pulse = 1 + crackle + biteFrac * 0.42
					else
						-- AquaRod: silky deep-spring bioluminescent harmonic breathing!
						pulse = 1 + math.sin(tNow * 2.8 + info.phase) * 0.11 + biteFrac * 0.34
					end
					light.Range = tgtRange
					light.Brightness = info.baseBright * rodEnvBrightMult * pulse
					light.Color = info.baseCol:Lerp(info.biteCol, if biteFrac > 0 then math.clamp(biteFrac * 0.85, 0, 1) else (0.12 * (0.5 + 0.5 * math.sin(tNow * 2.4 + info.phase))))
				end
			end
		end

		-- 2C. Optimized PerfTier-Scaled Held Torch Lighting, Flicker & Embers
		local inMaze = tostring(Lighting:GetAttribute("_ActiveMaze") or "") ~= ""
		local isNight = workspace:GetAttribute("IsNightTide") == true
		local isFP = Lighting:GetAttribute("_FirstPersonView") == true
		local lightMaxDist = perfSpec.lightMaxDist or 145
		local rangeScale = if perfTier >= 3 then 0.75 elseif perfTier == 2 then 0.88 else 1.0
		local emberRate = if perfTier >= 3 then 0 elseif perfTier == 2 then 3 elseif perfTier == 1 then 6 else 8

		for light, info in pairs(torchLightSet) do
			if not light.Parent or not info.part.Parent then
				torchLightSet[light] = nil
			elseif light:IsDescendantOf(workspace) then
				local isLocal = localChar ~= nil and light:IsDescendantOf(localChar)
				local d = if camPos and not isLocal then (camPos - info.part.Position).Magnitude else 0
				if not isLocal and d > lightMaxDist then
					if light.Enabled then
						light.Enabled = false
					end
				else
					if not light.Enabled then
						light.Enabled = true
					end
					if isLocal or d <= 60 or halfRatePass then
						local tgtRange = (if inMaze or isNight then info.mazeRange else info.baseRange) * rangeScale
						local tgtBright = info.baseB * (if inMaze then 1.18 elseif isNight then 1.08 else 0.92)
						if perfTier < 3 then
							local flicker = 1 + math.sin(tNow * 11.5 + info.phase) * 0.05 + math.sin(tNow * 19.3 + info.phase * 1.7) * 0.03
							tgtBright *= flicker
						end
						light.Range = tgtRange
						light.Brightness = tgtBright
					end
				end
			end
		end

		for emitter, info in pairs(torchEmberSet) do
			if not emitter.Parent or not info.part.Parent then
				torchEmberSet[emitter] = nil
			elseif emitter:IsDescendantOf(workspace) then
				local isLocal = localChar ~= nil and emitter:IsDescendantOf(localChar)
				local d = if camPos and not isLocal then (camPos - info.part.Position).Magnitude else 0
				if (isLocal and isFP) or (not isLocal and d > maxFxDist) then
					if emitter.Rate ~= 0 then
						emitter.Rate = 0
					end
				elseif emitter.Rate ~= emberRate then
					emitter.Rate = emberRate
				end
			end
		end

		if perfTier < 3 then
			for joint, info in pairs(torchFlameTipSet) do
				if not joint.Parent then
					torchFlameTipSet[joint] = nil
				elseif joint:IsDescendantOf(workspace) then
					local isLocal = localChar ~= nil and joint:IsDescendantOf(localChar)
					local p0 = joint.Part0
					local d = if camPos and p0 and not isLocal then (camPos - p0.Position).Magnitude else 0
					if isLocal or (d <= maxFxDist and (d <= 60 or halfRatePass)) then
						joint.C0 = info.baseC0
							* CFrame.new(
								math.sin(tNow * 9 + info.phase) * 0.025,
								math.sin(tNow * 13 + info.phase) * 0.04,
								math.cos(tNow * 8 + info.phase) * 0.025
							)
							* CFrame.Angles(0, tNow * 2.2 + info.phase, 0)
					end
				end
			end
		end

		for part, info in pairs(rodCoreSet) do
			if not part.Parent then
				rodCoreSet[part] = nil
			elseif part:IsDescendantOf(workspace) and (not camPos or (camPos - part.Position).Magnitude <= 105) then
				local isLocalRod = localChar ~= nil and part:IsDescendantOf(localChar)
				local surge = if isLocalRod and bobberIsBiting then (1.15 + bobberPullFrac * 0.45) else 1.0
				local breathe = (0.92 + 0.12 * math.sin(tNow * 4.8 + info.phase)) * surge
				local d = info.baseDiam * breathe
				part.Size = Vector3.new(d, d, d)
				if info.isHalo then
					part.Transparency = math.clamp((if isLocalRod and bobberIsBiting then 0.40 else 0.58) - 0.08 * math.sin(tNow * 4.8 + info.phase), 0.25, 0.78)
				end
			end
		end

		-- 2b. Full-Body Anime Rod Glow Wave + Traveling Energy Rings + Shaft Lightning Arcs (surges 2.2x on Fish Bite!)
		for part, info in pairs(rodBodyGlowSet) do
			if not part.Parent then
				rodBodyGlowSet[part] = nil
			elseif part:IsDescendantOf(workspace) and (not camPos or (camPos - part.Position).Magnitude <= 120) then
				local isLocalRod = localChar ~= nil and part:IsDescendantOf(localChar)
				local speedMult = if isLocalRod and bobberIsBiting then 2.2 else 1.0
				local wave = 0.5 + 0.5 * math.sin(tNow * 3.8 * speedMult - info.segFrac * 4.8)
				local surgeLift = if isLocalRod and bobberIsBiting then 0.22 else 0
				part.Transparency = math.clamp(info.baseTrans - wave * 0.24 - surgeLift, 0.14, 0.88)
				if info.isPrismatic then
					local hue = (tNow * 0.34 - info.segFrac * 0.65) % 1
					part.Color = Color3.fromHSV(hue, 0.78, 1.0)
				end
			end
		end
		for ring, info in pairs(rodPulseRingSet) do
			if not ring.Parent then
				rodPulseRingSet[ring] = nil
			elseif ring:IsDescendantOf(workspace) and info.weld and info.weld.Parent and (not camPos or (camPos - ring.Position).Magnitude <= 120) then
				local isLocalRod = localChar ~= nil and ring:IsDescendantOf(localChar)
				local spd = info.speed * (if isLocalRod and bobberIsBiting then 2.2 else 1.0)
				local prog = (tNow * spd + info.phase) % 1
				local pos = info.startPos:Lerp(info.endPos, prog)
				info.weld.C0 = CFrame.new(pos) * CFrame.Angles(0, math.rad(90), 0)
				local rad = info.baseRad * (0.72 + prog * 0.62)
				ring.Size = Vector3.new(0.08, rad, rad)
				local fade = math.sin(prog * math.pi)
				ring.Transparency = math.clamp(1 - fade * (if isLocalRod and bobberIsBiting then 0.85 else 0.65), 0.14, 0.96)
				if info.isPrismatic then
					ring.Color = Color3.fromHSV((tNow * 0.38 + info.phase) % 1, 0.80, 1.0)
				end
			end
		end
		for bolt, info in pairs(rodBodyArcSet) do
			if not bolt.Parent then
				rodBodyArcSet[bolt] = nil
			elseif bolt:IsDescendantOf(workspace) then
				local pPart = bolt.Parent
				if pPart and pPart:IsA("BasePart") and (not camPos or (camPos - pPart.Position).Magnitude <= 120) then
					local isLocalRod = localChar ~= nil and bolt:IsDescendantOf(localChar)
					local snapDt = if isLocalRod and bobberIsBiting then 0.045 else 0.085
					if tNow >= info.nextSnap then
						info.nextSnap = tNow + snapDt + math.random() * 0.025
						local amp = info.amp * (if isLocalRod and bobberIsBiting then 1.55 else 1.0)
						bolt.CurveSize0 = (math.random() * 2 - 1) * amp
						bolt.CurveSize1 = (math.random() * 2 - 1) * amp
						if info.isPrismatic then
							local h = (tNow * 0.42 + math.random() * 0.25) % 1
							bolt.Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0, Color3.fromHSV(h, 0.82, 1.0)),
								ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
								ColorSequenceKeypoint.new(1, Color3.fromHSV((h + 0.35) % 1, 0.82, 1.0)),
							})
						end
					end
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

		-- 3b. Floating Prestige Overhead Titles (gentle hover + shimmering letter gradient + glow breath!)
		for bb, info in pairs(titleBillboardSet) do
			if not bb.Parent then
				titleBillboardSet[bb] = nil
			else
				local ad = bb.Adornee
				if ad and ad:IsA("BasePart") and ad:IsDescendantOf(workspace) and (not camPos or (camPos - ad.Position).Magnitude <= 80) then
					bb.StudsOffset = Vector3.new(0, info.baseOffsetY + math.sin(tNow * 2.4 + info.phase) * 0.08, 0)
					if info.grad and info.grad.Parent then
						info.grad.Offset = Vector2.new(math.sin(tNow * 1.7 + info.phase) * 0.34, 0)
					end
					if info.glowStroke and info.glowStroke.Parent then
						info.glowStroke.Transparency = 0.52 + 0.16 * math.sin(tNow * 3.0 + info.phase)
					end
				end
			end
		end

		-- 4. Rainbow Hue Shimmer (30Hz High, 15Hz Medium, 10Hz Max!)
		local colorInterval = if perfTier >= 2 then 0.10 elseif perfTier == 1 then 0.066 else 0.033
		colorAccum += dt
		if colorAccum < colorInterval then
			return
		end
		colorAccum = 0

		for part, offset in pairs(prismNeonSet) do
			if not part.Parent then
				prismNeonSet[part] = nil
			elseif part:IsDescendantOf(workspace) and (not camPos or (camPos - part.Position).Magnitude <= 130) then
				local hue = (tNow * 0.28 + offset) % 1
				part.Color = Color3.fromHSV(hue, 0.74, 1.0)
			end
		end
		for pl in pairs(prismLightSet) do
			if not pl.Parent then
				prismLightSet[pl] = nil
			else
				local parentPart = pl.Parent
				if parentPart and parentPart:IsA("BasePart") and parentPart:IsDescendantOf(workspace) and (not camPos or (camPos - parentPart.Position).Magnitude <= 130) then
					pl.Color = Color3.fromHSV((tNow * 0.26) % 1, 0.65, 1.0)
				end
			end
		end
		for beam, info in pairs(rodRibbonSet) do
			if info.isPrismatic and beam.Parent and beam:IsDescendantOf(workspace) then
				local pPart = beam.Parent
				if pPart and pPart:IsA("BasePart") and (not camPos or (camPos - pPart.Position).Magnitude <= 125) then
					local h0 = (tNow * 0.30 + info.phase * 0.15) % 1
					local h1 = (h0 + 0.30) % 1
					local h2 = (h0 + 0.62) % 1
					beam.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromHSV(h0, 0.86, 0.95)),
						ColorSequenceKeypoint.new(0.5, Color3.fromHSV(h1, 0.84, 1.0)),
						ColorSequenceKeypoint.new(1, Color3.fromHSV(h2, 0.82, 1.0)),
					})
				end
			end
		end
		for flare, info in pairs(rodFlareSet) do
			if info.isPrismatic and flare.Parent and flare:IsDescendantOf(workspace) then
				local rootF = flare:FindFirstChild("StarRoot")
				if rootF then
					local hA = (tNow * 0.30) % 1
					local hB = (hA + 0.38) % 1
					local auraH = rootF:FindFirstChild("AuraH")
					local auraV = rootF:FindFirstChild("AuraV")
					if auraH and auraH:IsA("Frame") then auraH.BackgroundColor3 = Color3.fromHSV(hA, 0.78, 1.0) end
					if auraV and auraV:IsA("Frame") then auraV.BackgroundColor3 = Color3.fromHSV(hB, 0.78, 1.0) end
				end
			end
		end
		for bb, info in pairs(titleBillboardSet) do
			if info.vfxStyle == "Prism" and info.grad and info.grad.Parent and bb.Parent and bb:IsDescendantOf(workspace) then
				local h0 = (tNow * 0.28 + info.phase * 0.1) % 1
				local h1 = (h0 + 0.28) % 1
				local h2 = (h0 + 0.56) % 1
				local h3 = (h0 + 0.84) % 1
				info.grad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromHSV(h0, 0.72, 1.0)),
					ColorSequenceKeypoint.new(0.33, Color3.fromHSV(h1, 0.72, 1.0)),
					ColorSequenceKeypoint.new(0.66, Color3.fromHSV(h2, 0.72, 1.0)),
					ColorSequenceKeypoint.new(1, Color3.fromHSV(h3, 0.72, 1.0)),
				})
				if info.glowStroke and info.glowStroke.Parent then
					info.glowStroke.Color = Color3.fromHSV(h1, 0.72, 1.0)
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
