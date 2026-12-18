--!strict

-- Trading Island Hidden Laying-Down Beggar NPC ("Old Tideo") & Mystery-First Talking + Secret Shop Controller:
-- • Builds the secluded laying-down beggar rig & cozy camp behind Custom House beside Spring Cascade
-- • Zero spoilers before unlocking: never reveals a reward, rod, shop, or 15-Pearl threshold!
-- • Always opens a polished RPG Talking Interaction first (typewriter text, old-sailor voice blips,
--   animated hooded-bearded bust portrait, Story lore, and optional Kindness Pearl sharing tray)
-- • Plays a dramatic 2-page Surprise Reveal when the hidden threshold is met, then unlocks the
--   gleaming "Open Secret Shop" interaction button leading to the 360° Water Pedestal AquaRod Shop!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local PerfConfig = require(Shared.Config.PerfConfig)
local RodsConfig = require(Shared.Config.Rods)
local TradingBeggarConfig = require(Shared.Config.TradingBeggar)
local Format = require(Shared.Util.Format)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local Client = script.Parent.Parent
local State = require(Client.State)
local ChunkyUI = require(Client.UI.ChunkyUI)
local SidePanel = require(Client.UI.SidePanel)
local UIState = require(Client.UI.UIState)
local ToastQueue = require(Client.UI.ToastQueue)
local EffectsController = require(Client.Controllers.EffectsController)

local M = Palette.HarborModal

local TradingBeggarController = {}

local localPlayer = Players.LocalPlayer

-- World visual refs
local campModel: Model? = nil
local beggarRig: Model? = nil
local beggarHrp: BasePart? = nil
local beggarPrompt: ProximityPrompt? = nil
local beggarRootJoint: Motor6D? = nil
local beggarNeck: Motor6D? = nil
local beggarRShoulder: Motor6D? = nil
local beggarLShoulder: Motor6D? = nil
local beggarRHip: Motor6D? = nil
local beggarLHip: Motor6D? = nil
local overheadTitleLbl: TextLabel? = nil
local whisperGui: BillboardGui? = nil
local whisperLbl: TextLabel? = nil
local lanternLight: PointLight? = nil
local almsBowlPearls: { BasePart } = {}
local almsBowlGlow: ParticleEmitter? = nil
local secretChestGlow: BasePart? = nil

-- UI state
local panelHandle: SidePanel.SidePanelHandle
local mounted = false
local activeView: "Talk" | "Shop" = "Talk"
local kindnessTrayOpen = false
local revealPageIdx: number? = nil -- 1 or 2 during surprise unlock cutscene!
local storyIdx = 0
local postChatIdx = 0
local previewRodLevel = 5
local lastPreviewKey = ""
local lastActionAt = 0
local confirmingBuy = false

-- Typewriter & voice blip state
local typeToken = 0
local isTyping = false
local currentFullBody = ""
local voiceBlipSound: Sound? = nil

-- Talk View refs
local talkContainer: Frame
local talkPortraitVp: ViewportFrame
local talkPortraitScale: UIScale
local talkRoleLbl: TextLabel
local talkWarmthBadge: Frame
local talkWarmthLbl: TextLabel
local talkStageTitleLbl: TextLabel
local talkDialogueCard: Frame
local talkDialogueLbl: TextLabel
local talkSkipHintLbl: TextLabel
local kindnessTray: Frame
local kindnessWalletLbl: TextLabel
local kindnessSharedLbl: TextLabel
local kindnessGiveOneBtn: TextButton
local kindnessGiveFiveBtn: TextButton
local choiceRowLocked: Frame
local choiceStoryBtn: TextButton
local choiceKindnessBtn: TextButton
local choiceLeaveBtn: TextButton
local choiceRowReveal: Frame
local revealNextBtn: TextButton
local choiceRowUnlocked: Frame
local choiceOpenShopBtn: TextButton
local choiceChatBtn: TextButton
local choiceFarewellBtn: TextButton

-- Secret Shop View refs
local shopContainer: Frame
local shopTurntableVp: ViewportFrame
local shopLevelBtns: { [number]: TextButton } = {}
local shopBalanceCashLbl: TextLabel
local shopBalancePearlLbl: TextLabel
local shopStatLuck: { frame: Frame, labelLbl: TextLabel, valueLbl: TextLabel }
local shopStatBite: { frame: Frame, labelLbl: TextLabel, valueLbl: TextLabel }
local shopStatAuto: { frame: Frame, labelLbl: TextLabel, valueLbl: TextLabel }
local shopStatCraft: { frame: Frame, labelLbl: TextLabel, valueLbl: TextLabel }
local shopDescLbl: TextLabel
local shopBuyBtn: TextButton
local shopUpgradeBtn: TextButton
local shopBackTalkBtn: TextButton

local function playVoiceBlip()
	if SoundService:GetAttribute("_HarborSfxMuted") == true then
		return
	end
	if not voiceBlipSound then
		local s = Instance.new("Sound")
		s.Name = "OldTideoVoiceBlip"
		s.SoundId = "rbxassetid://6895079853"
		s.Volume = 0.11
		local grp = SoundService:FindFirstChild("HarborSfxGroup")
		if grp and grp:IsA("SoundGroup") then
			s.SoundGroup = grp
		end
		s.Parent = SoundService
		voiceBlipSound = s
	end
	if voiceBlipSound then
		voiceBlipSound.PlaybackSpeed = 0.78 + (math.random() - 0.5) * 0.06
		voiceBlipSound:Play()
	end
end

local function finishTypewriterImmediately()
	if not isTyping then
		return
	end
	typeToken += 1
	isTyping = false
	if talkDialogueLbl then
		talkDialogueLbl.Text = currentFullBody
		talkDialogueLbl.MaxVisibleGraphemes = -1
	end
	if talkSkipHintLbl then
		talkSkipHintLbl.Visible = false
	end
	if talkPortraitScale then
		talkPortraitScale.Scale = 1
	end
end

local function showDialogueLine(title: string, body: string, animate: boolean?)
	currentFullBody = body
	if talkStageTitleLbl then
		talkStageTitleLbl.Text = title
	end
	if not talkDialogueLbl then
		return
	end

	typeToken += 1
	local myToken = typeToken
	talkDialogueLbl.Text = body

	if animate == false then
		isTyping = false
		talkDialogueLbl.MaxVisibleGraphemes = -1
		if talkSkipHintLbl then
			talkSkipHintLbl.Visible = false
		end
		return
	end

	isTyping = true
	talkDialogueLbl.MaxVisibleGraphemes = 0
	if talkSkipHintLbl then
		talkSkipHintLbl.Visible = true
	end

	task.spawn(function()
		local len = utf8.len(body) or #body
		local i = 0
		while i < len do
			if typeToken ~= myToken or not UIState.isMenuOpen("TradingBeggar") then
				return
			end
			i += 2
			talkDialogueLbl.MaxVisibleGraphemes = math.min(len, i)
			if i % 6 == 0 then
				playVoiceBlip()
				if talkPortraitScale then
					talkPortraitScale.Scale = 1.035
					TweenService:Create(talkPortraitScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Scale = 1.0,
					}):Play()
				end
			end
			task.wait(0.022)
		end
		if typeToken == myToken then
			isTyping = false
			talkDialogueLbl.MaxVisibleGraphemes = -1
			if talkSkipHintLbl then
				talkSkipHintLbl.Visible = false
			end
		end
	end)
end

local function tryAction(fn: () -> ())
	local now = os.clock()
	if (now - lastActionAt) < 0.35 then
		return
	end
	lastActionAt = now
	fn()
end

local function makePropPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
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
	p.Parent = parent
	return p
end

local function makeRigLimb(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function weldDecor(host: BasePart, part: BasePart, relCF: CFrame)
	part.CFrame = host.CFrame * relCF
	part.Anchored = false
	part.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0 = host
	w.Part1 = part
	w.Parent = part
end

-- Builds the secluded camp + true laying-down Beggar NPC ("Old Tideo") behind Custom House beside Spring Cascade!
local function buildHiddenBeggarCamp()
	if campModel and campModel.Parent then
		campModel:Destroy()
	end
	table.clear(almsBowlPearls)

	local basePos = TradingBeggarConfig.Position
	local baseYaw = math.rad(TradingBeggarConfig.YawDeg)
	local baseCF = CFrame.new(basePos) * CFrame.Angles(0, baseYaw, 0)

	local camp = Instance.new("Model")
	camp.Name = "TradingBeggarCamp"
	camp:SetAttribute("NpcId", TradingBeggarConfig.NpcId)
	campModel = camp

	-- 1. Tattered Woven Straw Mat flat on the shaded sand (Y = +0.05 to avoid Z-fighting!)
	local C_STRAW_A = Color3.fromRGB(178, 152, 98)
	local C_STRAW_B = Color3.fromRGB(146, 122, 74)
	local C_WOOD = Color3.fromRGB(108, 76, 48)
	local C_WOOD_DARK = Color3.fromRGB(76, 52, 34)
	local C_AQUA = Color3.fromRGB(48, 244, 218)
	local C_GOLD = Color3.fromRGB(228, 174, 56)

	makePropPart(camp, "TatteredMatBase", Vector3.new(3.4, 0.08, 5.4), baseCF * CFrame.new(0, 0.05, 0.2), C_STRAW_A)
	for i = -2, 2 do
		makePropPart(camp, "MatStripe_" .. tostring(i), Vector3.new(3.32, 0.03, 0.24), baseCF * CFrame.new(0, 0.10, 0.2 + i * 0.95), C_STRAW_B)
	end

	-- 2. Driftwood Log Pillow behind Old Tideo's shoulders/head
	makePropPart(camp, "DriftwoodPillow", Vector3.new(2.1, 0.56, 0.92), baseCF * CFrame.new(0, 0.34, 2.05) * CFrame.Angles(0, math.rad(5), 0), C_WOOD)
	makePropPart(camp, "PillowCloth", Vector3.new(1.55, 0.18, 0.72), baseCF * CFrame.new(0, 0.64, 2.02) * CFrame.Angles(0, math.rad(5), 0), Color3.fromRGB(62, 86, 94))

	-- 3. Driftwood Crate & Dim Aqua-Glass Bottle Lantern
	local crateCF = baseCF * CFrame.new(-1.85, 0.65, 1.35) * CFrame.Angles(0, math.rad(18), 0)
	makePropPart(camp, "DriftwoodCrate", Vector3.new(1.55, 1.30, 1.55), crateCF, C_WOOD_DARK)
	makePropPart(camp, "CrateSlats", Vector3.new(1.62, 0.22, 1.62), crateCF * CFrame.new(0, 0.36, 0), C_WOOD)
	makePropPart(camp, "CrateSlatsBot", Vector3.new(1.62, 0.22, 1.62), crateCF * CFrame.new(0, -0.36, 0), C_WOOD)

	local lanternBaseCF = crateCF * CFrame.new(0.08, 0.92, -0.05)
	makePropPart(camp, "LanternBase", Vector3.new(0.56, 0.14, 0.56), lanternBaseCF * CFrame.new(0, -0.22, 0), C_GOLD, Enum.Material.Metal)
	makePropPart(camp, "LanternCap", Vector3.new(0.60, 0.14, 0.60), lanternBaseCF * CFrame.new(0, 0.34, 0), C_GOLD, Enum.Material.Metal)
	local lanternCore = makePropPart(camp, "LanternAquaCore", Vector3.new(0.38, 0.44, 0.38), lanternBaseCF * CFrame.new(0, 0.06, 0), C_AQUA, Enum.Material.Neon)
	local pl = Instance.new("PointLight")
	pl.Name = "BeggarLanternLight"
	pl.Color = Color3.fromRGB(76, 246, 224)
	pl.Brightness = 1.25
	pl.Range = 9
	pl.Shadows = false
	pl.Parent = lanternCore
	lanternLight = pl

	-- 4. Half-Hidden Relic Chest tucked beside the driftwood crate (unassuming wood until unlocked!)
	local chestCF = baseCF * CFrame.new(-1.80, 0.46, -0.45) * CFrame.Angles(0, math.rad(-24), 0)
	makePropPart(camp, "SecretChestBody", Vector3.new(1.85, 0.92, 1.18), chestCF, Color3.fromRGB(48, 36, 28))
	makePropPart(camp, "SecretChestBandL", Vector3.new(0.18, 0.98, 1.24), chestCF * CFrame.new(-0.58, 0, 0), C_GOLD, Enum.Material.Metal)
	makePropPart(camp, "SecretChestBandR", Vector3.new(0.18, 0.98, 1.24), chestCF * CFrame.new(0.58, 0, 0), C_GOLD, Enum.Material.Metal)
	local chestSeam = makePropPart(camp, "SecretChestGlow", Vector3.new(1.55, 0.12, 1.12), chestCF * CFrame.new(0, 0.44, 0), Color3.fromRGB(38, 30, 24), Enum.Material.SmoothPlastic)
	secretChestGlow = chestSeam

	-- 5. Wooden Alms Bowl right beside his reaching right hand — silently fills with glowing 3D Pearls as you share!
	local bowlCF = baseCF * CFrame.new(1.55, 0.24, -0.35)
	makePropPart(camp, "AlmsBowlBase", Vector3.new(1.18, 0.18, 1.18), bowlCF * CFrame.new(0, -0.14, 0), C_WOOD_DARK)
	makePropPart(camp, "AlmsBowlRimN", Vector3.new(1.26, 0.36, 0.14), bowlCF * CFrame.new(0, 0.04, -0.56), C_WOOD)
	makePropPart(camp, "AlmsBowlRimS", Vector3.new(1.26, 0.36, 0.14), bowlCF * CFrame.new(0, 0.04, 0.56), C_WOOD)
	makePropPart(camp, "AlmsBowlRimE", Vector3.new(0.14, 0.36, 1.12), bowlCF * CFrame.new(0.56, 0.04, 0), C_WOOD)
	makePropPart(camp, "AlmsBowlRimW", Vector3.new(0.14, 0.36, 1.12), bowlCF * CFrame.new(-0.56, 0.04, 0), C_WOOD)

	local bowlEmitterHost = makePropPart(camp, "AlmsBowlEmitterHost", Vector3.new(0.2, 0.2, 0.2), bowlCF * CFrame.new(0, 0.24, 0), C_AQUA)
	bowlEmitterHost.Transparency = 1
	local bowlEmitter = Instance.new("ParticleEmitter")
	bowlEmitter.Name = "AlmsBowlShimmer"
	bowlEmitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	bowlEmitter.Color = ColorSequence.new(Color3.fromRGB(240, 255, 252), C_AQUA)
	bowlEmitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.4, 0.20), NumberSequenceKeypoint.new(1, 0) })
	bowlEmitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.3, 0.15), NumberSequenceKeypoint.new(1, 1) })
	bowlEmitter.Lifetime = NumberRange.new(0.55, 0.95)
	bowlEmitter.Speed = NumberRange.new(0.5, 1.4)
	bowlEmitter.Acceleration = Vector3.new(0, 1.5, 0)
	bowlEmitter.SpreadAngle = Vector2.new(180, 180)
	bowlEmitter.LightEmission = 1
	bowlEmitter.Rate = 0
	bowlEmitter.Parent = bowlEmitterHost
	almsBowlGlow = bowlEmitter

	local pearlOffsets = {
		Vector3.new(0.00, 0.02, 0.00),
		Vector3.new(0.26, 0.02, 0.10),
		Vector3.new(-0.24, 0.02, 0.14),
		Vector3.new(0.12, 0.02, -0.26),
		Vector3.new(-0.20, 0.02, -0.20),
		Vector3.new(0.30, 0.03, -0.18),
		Vector3.new(-0.32, 0.03, -0.02),
		Vector3.new(0.02, 0.03, 0.30),
		Vector3.new(-0.08, 0.16, 0.06),
		Vector3.new(0.16, 0.16, -0.06),
		Vector3.new(-0.14, 0.16, -0.14),
		Vector3.new(0.14, 0.16, 0.18),
		Vector3.new(0.00, 0.28, 0.00),
		Vector3.new(-0.12, 0.28, 0.10),
		Vector3.new(0.10, 0.30, -0.08),
	}
	for i = 1, #pearlOffsets do
		local orb = makePropPart(
			camp,
			"AlmsPearl_" .. tostring(i),
			Vector3.new(0.24, 0.24, 0.24),
			bowlCF * CFrame.new(pearlOffsets[i]),
			if i % 3 == 0 then Color3.fromRGB(168, 252, 244) else Color3.fromRGB(244, 248, 255),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		orb.Transparency = 1
		table.insert(almsBowlPearls, orb)
	end

	-- 6. True Laying-Down / Reclining Beggar NPC Rig ("Old Tideo") — clean identity-aligned Motor6D joints!
	local rig = Instance.new("Model")
	rig.Name = TradingBeggarConfig.NpcId
	rig:SetAttribute("NpcId", TradingBeggarConfig.NpcId)
	beggarRig = rig

	local C_SKIN = Color3.fromRGB(214, 176, 146)
	local C_RAGS_TOP = Color3.fromRGB(58, 78, 86)
	local C_RAGS_PATCH = Color3.fromRGB(84, 72, 58)
	local C_PANTS = Color3.fromRGB(48, 52, 58)

	local hrp = makeRigLimb(rig, "HumanoidRootPart", Vector3.new(2.2, 1.2, 3.6), C_RAGS_TOP)
	hrp.Transparency = 1
	hrp.Anchored = true
	hrp.CanQuery = true
	hrp.CFrame = baseCF * CFrame.new(0, 0.56, 0.35)
	rig.PrimaryPart = hrp
	beggarHrp = hrp

	local torso = makeRigLimb(rig, "Torso", Vector3.new(1.9, 1.9, 0.95), C_RAGS_TOP)
	local head = makeRigLimb(rig, "Head", Vector3.new(1.18, 1.18, 1.18), C_SKIN)
	local headMesh = Instance.new("SpecialMesh")
	headMesh.MeshType = Enum.MeshType.Head
	headMesh.Scale = Vector3.new(1.22, 1.22, 1.22)
	headMesh.Parent = head

	local face = Instance.new("Decal")
	face.Name = "face"
	face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head

	local lArm = makeRigLimb(rig, "Left Arm", Vector3.new(0.86, 1.85, 0.86), C_RAGS_PATCH)
	local rArm = makeRigLimb(rig, "Right Arm", Vector3.new(0.86, 1.85, 0.86), C_RAGS_TOP)
	local lLeg = makeRigLimb(rig, "Left Leg", Vector3.new(0.88, 1.95, 0.88), C_PANTS)
	local rLeg = makeRigLimb(rig, "Right Leg", Vector3.new(0.88, 1.95, 0.88), C_PANTS)

	local function makeJoint(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame): Motor6D
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = c0
		m.C1 = c1
		m.Parent = p0
		return m
	end

	local rj = makeJoint("RootJoint", hrp, torso, CFrame.new(0, 0.10, 0.30) * CFrame.Angles(math.rad(66), 0, 0), CFrame.new())
	local nk = makeJoint("Neck", torso, head, CFrame.new(0, 0.98, 0.02) * CFrame.Angles(math.rad(-46), 0, 0), CFrame.new(0, -0.56, 0))
	local rs = makeJoint("Right Shoulder", torso, rArm, CFrame.new(1.06, 0.56, -0.05) * CFrame.Angles(math.rad(16), math.rad(12), math.rad(28)), CFrame.new(-0.32, 0.68, 0))
	local ls = makeJoint("Left Shoulder", torso, lArm, CFrame.new(-1.02, 0.68, 0.14) * CFrame.Angles(math.rad(-14), 0, math.rad(-142)), CFrame.new(0.32, 0.68, 0))
	local rh = makeJoint("Right Hip", torso, rLeg, CFrame.new(0.48, -0.96, -0.04) * CFrame.Angles(math.rad(18), math.rad(8), math.rad(8)), CFrame.new(0, 0.92, 0))
	local lh = makeJoint("Left Hip", torso, lLeg, CFrame.new(-0.48, -0.96, -0.04) * CFrame.Angles(math.rad(8), math.rad(-10), math.rad(-10)), CFrame.new(0, 0.92, 0))

	beggarRootJoint = rj
	beggarNeck = nk
	beggarRShoulder = rs
	beggarLShoulder = ls
	beggarRHip = rh
	beggarLHip = lh

	local beard = makeRigLimb(rig, "HermitBeard", Vector3.new(1.02, 0.56, 0.36), Color3.fromRGB(204, 208, 214))
	weldDecor(head, beard, CFrame.new(0, -0.34, -0.46))

	local hoodTop = makeRigLimb(rig, "HermitHoodTop", Vector3.new(1.48, 0.34, 1.52), Color3.fromRGB(44, 62, 70))
	weldDecor(head, hoodTop, CFrame.new(0, 0.62, 0.08))
	local hoodBack = makeRigLimb(rig, "HermitHoodBack", Vector3.new(1.48, 1.24, 0.34), Color3.fromRGB(44, 62, 70))
	weldDecor(head, hoodBack, CFrame.new(0, 0.02, 0.68))

	local scarf = makeRigLimb(rig, "HermitScarf", Vector3.new(2.04, 0.38, 1.08), Color3.fromRGB(118, 92, 64))
	weldDecor(torso, scarf, CFrame.new(0, 0.80, 0))
	local patch = makeRigLimb(rig, "HermitPatch", Vector3.new(0.72, 0.68, 0.08), Color3.fromRGB(96, 82, 64))
	weldDecor(torso, patch, CFrame.new(-0.42, -0.18, -0.50))
	local charm = makeRigLimb(rig, "HermitAquaCharm", Vector3.new(0.24, 0.32, 0.14), C_AQUA)
	charm.Material = Enum.Material.Neon
	weldDecor(torso, charm, CFrame.new(0.28, 0.40, -0.52) * CFrame.Angles(0, 0, math.rad(20)))

	local hatCF = baseCF * CFrame.new(1.18, 0.22, -1.75) * CFrame.Angles(math.rad(8), math.rad(-25), math.rad(12))
	makePropPart(camp, "BeggarHatBrim", Vector3.new(1.75, 0.12, 1.75), hatCF, Color3.fromRGB(186, 156, 94))
	makePropPart(camp, "BeggarHatCrown", Vector3.new(1.06, 0.38, 1.06), hatCF * CFrame.new(0, 0.22, 0), Color3.fromRGB(168, 138, 80))
	makePropPart(camp, "BeggarHatBand", Vector3.new(1.10, 0.10, 1.10), hatCF * CFrame.new(0, 0.10, 0), Color3.fromRGB(44, 96, 102))

	rj.Transform = CFrame.new()
	nk.Transform = CFrame.new()
	rs.Transform = CFrame.new()
	ls.Transform = CFrame.new()
	rh.Transform = CFrame.new()
	lh.Transform = CFrame.new()

	-- Short-range stealth Overhead Nameplate (MaxDistance = 20 so he stays genuinely hidden!)
	local bb = Instance.new("BillboardGui")
	bb.Name = "BeggarOverhead"
	bb.Size = UDim2.fromOffset(180, 40)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.MaxDistance = 20
	bb.AlwaysOnTop = false
	bb.Parent = hrp

	local nLbl = Instance.new("TextLabel")
	nLbl.Name = "NpcName"
	nLbl.Size = UDim2.new(1, 0, 0, 20)
	nLbl.BackgroundTransparency = 1
	nLbl.Text = TradingBeggarConfig.Name
	nLbl.TextColor3 = Color3.fromRGB(246, 238, 214)
	nLbl.TextStrokeTransparency = 0.2
	nLbl.TextScaled = true
	nLbl.Font = Enum.Font.GothamBold
	nLbl.Parent = bb

	local tLbl = Instance.new("TextLabel")
	tLbl.Name = "NpcTitle"
	tLbl.Size = UDim2.new(1, 0, 0, 14)
	tLbl.Position = UDim2.fromOffset(0, 20)
	tLbl.BackgroundTransparency = 1
	tLbl.Text = TradingBeggarConfig.Title
	tLbl.TextColor3 = Color3.fromRGB(178, 206, 214)
	tLbl.TextStrokeTransparency = 0.25
	tLbl.TextScaled = true
	tLbl.Font = Enum.Font.Gotham
	tLbl.Parent = bb
	overheadTitleLbl = tLbl

	-- Quiet close-range Whisper Speech Bubble
	local wbb = Instance.new("BillboardGui")
	wbb.Name = "BeggarWhisperBubble"
	wbb.Size = UDim2.fromOffset(216, 54)
	wbb.StudsOffset = Vector3.new(0, 4.3, 0)
	wbb.MaxDistance = TradingBeggarConfig.AmbientRange + 2
	wbb.AlwaysOnTop = false
	wbb.Enabled = false
	wbb.Parent = hrp
	whisperGui = wbb

	local wFrame = Instance.new("Frame")
	wFrame.Size = UDim2.fromScale(1, 1)
	wFrame.BackgroundColor3 = Color3.fromRGB(20, 28, 36)
	wFrame.BackgroundTransparency = 0.14
	wFrame.BorderSizePixel = 0
	wFrame.Parent = wbb
	ChunkyUI.applyPixelChrome(wFrame, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(20, 28, 36),
		borderColor = Color3.fromRGB(118, 152, 164),
	})

	local wLbl = Instance.new("TextLabel")
	wLbl.Size = UDim2.new(1, -12, 1, -8)
	wLbl.Position = UDim2.fromOffset(6, 4)
	wLbl.BackgroundTransparency = 1
	wLbl.Text = ""
	wLbl.TextColor3 = Color3.fromRGB(234, 246, 248)
	wLbl.TextSize = 11
	wLbl.TextWrapped = true
	wLbl.Font = Enum.Font.GothamMedium
	wLbl.Parent = wFrame
	whisperLbl = wLbl

	-- Single World ProximityPrompt — ALWAYS opens Talk interaction first (zero spoilers!)
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "TradingBeggarPrompt"
	pr.ObjectText = TradingBeggarConfig.Name
	pr.ActionText = "Talk"
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 13
	pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Custom
	pr.Parent = hrp
	beggarPrompt = pr

	pr.Triggered:Connect(function()
		activeView = "Talk"
		kindnessTrayOpen = false
		revealPageIdx = nil
		confirmingBuy = false
		TradingBeggarController.open()
	end)

	rig.Parent = camp
	camp.Parent = workspace
end

local function updateWorldCampVisuals(state: any)
	local given = math.clamp(math.floor(tonumber(state.tradingBeggarPearls) or 0), 0, TradingBeggarConfig.RequiredPearls)
	local unlocked = TradingBeggarConfig.isUnlocked(given, state.tradingBeggarUnlocked == true)

	for i, orb in ipairs(almsBowlPearls) do
		if orb and orb.Parent then
			orb.Transparency = if i <= given then 0 else 1
		end
	end
	if almsBowlGlow and almsBowlGlow.Parent then
		almsBowlGlow.Rate = if unlocked then 9 elseif given > 0 then math.min(4, 1 + math.floor(given / 5)) else 0
	end
	if secretChestGlow and secretChestGlow.Parent then
		secretChestGlow.Color = if unlocked then Color3.fromRGB(48, 246, 220) else Color3.fromRGB(38, 30, 24)
		secretChestGlow.Material = if unlocked then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	if overheadTitleLbl and overheadTitleLbl.Parent then
		overheadTitleLbl.Text = if unlocked then TradingBeggarConfig.UnlockedTitle else TradingBeggarConfig.Title
		overheadTitleLbl.TextColor3 = if unlocked then Color3.fromRGB(255, 224, 102) else Color3.fromRGB(178, 206, 214)
	end
	if beggarPrompt and beggarPrompt.Parent then
		beggarPrompt.ObjectText = TradingBeggarConfig.Name
		beggarPrompt.ActionText = "Talk"
	end
end

local function refreshShopTurntable()
	if not shopTurntableVp then
		return
	end
	local key = "AquaRod@" .. tostring(previewRodLevel)
	if lastPreviewKey == key then
		return
	end
	lastPreviewKey = key

	local model, dir, dist = ShopPreviewBuilder.buildWithPedestal({
		kind = "Rod",
		id = TradingBeggarConfig.ExclusiveRodId,
		level = previewRodLevel,
	}, "Water")
	local center, camDist = ChunkyUI.setViewportModel(shopTurntableVp, model, dir, dist)
	ChunkyUI.bindViewportDragSpin(shopTurntableVp, center, camDist, dir)
end

local function mountPortraitViewport()
	if not talkPortraitVp then
		return
	end
	local bust = Instance.new("Model")
	bust.Name = "OldTideoPortraitBust"

	local function bp(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Parent = bust
		return p
	end

	local torso = bp("Torso", Vector3.new(2.0, 2.0, 1.0), CFrame.new(0, 0, 0), Color3.fromRGB(58, 78, 86))
	bp("Scarf", Vector3.new(2.12, 0.40, 1.14), CFrame.new(0, 0.84, 0), Color3.fromRGB(118, 92, 64))
	bp("Patch", Vector3.new(0.72, 0.68, 0.10), CFrame.new(-0.42, -0.15, -0.52), Color3.fromRGB(96, 82, 64))
	bp("AquaCharm", Vector3.new(0.24, 0.34, 0.14), CFrame.new(0.32, 0.40, -0.54) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(48, 246, 220), Enum.Material.Neon)
	bp("LArm", Vector3.new(0.86, 1.85, 0.86), CFrame.new(-1.42, -0.05, 0) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(84, 72, 58))
	bp("RArm", Vector3.new(0.86, 1.85, 0.86), CFrame.new(1.42, -0.05, 0) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromRGB(58, 78, 86))

	local head = bp("Head", Vector3.new(1.18, 1.18, 1.18), CFrame.new(0, 1.60, 0), Color3.fromRGB(214, 176, 146))
	local hm = Instance.new("SpecialMesh")
	hm.MeshType = Enum.MeshType.Head
	hm.Scale = Vector3.new(1.22, 1.22, 1.22)
	hm.Parent = head
	local face = Instance.new("Decal")
	face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = head

	bp("Beard", Vector3.new(0.96, 0.40, 0.32), CFrame.new(0, 1.08, -0.46), Color3.fromRGB(204, 208, 214))
	bp("HoodTop", Vector3.new(1.52, 0.36, 1.56), CFrame.new(0, 2.24, 0.08), Color3.fromRGB(44, 62, 70))
	bp("HoodBack", Vector3.new(1.52, 1.32, 0.36), CFrame.new(0, 1.62, 0.68), Color3.fromRGB(44, 62, 70))
	bp("HoodSideL", Vector3.new(0.24, 1.22, 1.36), CFrame.new(-0.74, 1.62, 0.08), Color3.fromRGB(44, 62, 70))
	bp("HoodSideR", Vector3.new(0.24, 1.22, 1.36), CFrame.new(0.74, 1.62, 0.08), Color3.fromRGB(44, 62, 70))

	bust.PrimaryPart = torso
	ChunkyUI.setViewportModel(talkPortraitVp, bust, Vector3.new(0.30, 0.14, -0.94).Unit, 1.24)
	local cam = talkPortraitVp.CurrentCamera
	if cam then
		local focus = Vector3.new(0, 1.15, 0)
		local eye = focus + Vector3.new(1.10, 0.40, -4.55)
		cam.CFrame = CFrame.lookAt(eye, focus)
	end
end

function TradingBeggarController.refresh(state: any, refreshDialogueText: boolean?)
	updateWorldCampVisuals(state)
	if not mounted then
		return
	end

	local money = math.max(0, math.floor(tonumber(state.money) or 0))
	local pearls = math.max(0, math.floor(tonumber(state.pearls) or 0))
	local given = math.clamp(math.floor(tonumber(state.tradingBeggarPearls) or 0), 0, TradingBeggarConfig.RequiredPearls)
	local unlocked = TradingBeggarConfig.isUnlocked(given, state.tradingBeggarUnlocked == true)
	local rodsMap = if type(state.rods) == "table" then state.rods else {}
	local rodId = TradingBeggarConfig.ExclusiveRodId
	local ownsRod = rodsMap[rodId] == true
	local isEquipped = tostring(state.equippedRod or "") == rodId

	-- Never show Secret Shop view if still locked
	if not unlocked and activeView == "Shop" then
		activeView = "Talk"
	end

	local showShop = (activeView == "Shop") and unlocked
	talkContainer.Visible = not showShop
	shopContainer.Visible = showShop

	if panelHandle.titleLabel then
		panelHandle.titleLabel.Text = if showShop then "OLD TIDEO'S SECRET SHOP" else "OLD TIDEO"
	end
	if panelHandle.headerBadgeLabel then
		if showShop then
			panelHandle.headerBadgeLabel.Text = "Trading Island Exclusive"
		elseif unlocked then
			panelHandle.headerBadgeLabel.Text = "Trusted Friend • Shaded Spring"
		else
			panelHandle.headerBadgeLabel.Text = "Behind Custom House • Trading Island"
		end
	end

	-- 1. Update Talk View
	local mood = TradingBeggarConfig.getWarmthMood(given, unlocked)
	talkWarmthLbl.Text = mood.label
	talkWarmthLbl.TextColor3 = mood.textColor
	talkWarmthBadge.BackgroundColor3 = mood.bgColor
	talkRoleLbl.Text = if unlocked then "Old Friend by the Spring" else "Castaway by the Spring"

	local inReveal = (revealPageIdx ~= nil)
	local trayShown = (not inReveal) and (not unlocked) and kindnessTrayOpen
	talkDialogueCard.Size = if trayShown then UDim2.new(1, 0, 0, 182) else UDim2.new(1, 0, 1, -60)
	if inReveal then
		local page = TradingBeggarConfig.SurpriseRevealPages[revealPageIdx :: number]
		if refreshDialogueText and page then
			showDialogueLine(page.title, page.body, true)
		end
		kindnessTray.Visible = false
		choiceRowLocked.Visible = false
		choiceRowUnlocked.Visible = false
		choiceRowReveal.Visible = true

		local isLastReveal = (revealPageIdx :: number) >= #TradingBeggarConfig.SurpriseRevealPages
		ChunkyUI.setActionButtonVariant(
			revealNextBtn,
			if isLastReveal then "Gold" else "Secondary",
			if isLastReveal then "🌊  OPEN SECRET SHOP" else "NEXT  ▶"
		)
	else
		choiceRowReveal.Visible = false
		if unlocked then
			kindnessTrayOpen = false
			kindnessTray.Visible = false
			choiceRowLocked.Visible = false
			choiceRowUnlocked.Visible = true
		else
			kindnessTray.Visible = kindnessTrayOpen
			choiceRowLocked.Visible = true
			choiceRowUnlocked.Visible = false

			-- Spoiler-free Kindness Offering Tray: shows ONLY your wallet & Pearls Shared (ZERO /15 cap, ZERO reward hint!)
			kindnessWalletLbl.Text = string.format("Your Pearls: %d 🐚", pearls)
			kindnessSharedLbl.Text = string.format("Pearls Shared: %d 🐚", given)

			local canGive1 = pearls >= 1
			local canGive5 = pearls >= 5
			kindnessGiveOneBtn.Active = canGive1
			ChunkyUI.setActionButtonVariant(
				kindnessGiveOneBtn,
				if canGive1 then "Primary" else "Muted",
				if canGive1 then "GIVE 1 PEARL (1 🐚)" else "NO PEARLS (0 🐚)"
			)
			kindnessGiveFiveBtn.Active = canGive5
			ChunkyUI.setActionButtonVariant(
				kindnessGiveFiveBtn,
				if canGive5 then "Gold" else "Muted",
				if canGive5 then "GIVE 5 PEARLS (5 🐚)" else "NEED 5 PEARLS"
			)

			ChunkyUI.setActionButtonVariant(
				choiceKindnessBtn,
				if kindnessTrayOpen then "Gold" else "Primary",
				if kindnessTrayOpen then "HIDE OFFERING" else "🐚 SPARE PEARLS"
			)
		end

		if refreshDialogueText then
			local stage = TradingBeggarConfig.getStageDialogue(given, unlocked, ownsRod)
			showDialogueLine(stage.title, stage.body, true)
		end
	end

	-- 2. Update Secret Shop View
	if showShop then
		refreshShopTurntable()
		shopBalanceCashLbl.Text = "💰 " .. Format.money(money)
		shopBalancePearlLbl.Text = string.format("🐚 %d Pearls", pearls)

		local rodInfo = RodsConfig.ById[rodId]
		if rodInfo then
			local stats = RodsConfig.getRodStats(rodId, previewRodLevel)
			local autoInterval = RodsConfig.getAutoFishReelInterval(rodId, previewRodLevel)
			shopStatLuck.valueLbl.Text = string.format("%.2f× Luck", stats.luck)
			shopStatBite.valueLbl.Text = string.format("%.2fs – %.2fs", stats.biteMin, stats.biteMax)
			shopStatAuto.valueLbl.Text = string.format("%.2fs / reel", autoInterval)
			shopStatCraft.valueLbl.Text = string.format("Lv.%d Flex + Aqua VFX", previewRodLevel)
			shopDescLbl.Text = rodInfo.description

			for lvl = 1, 5 do
				local b = shopLevelBtns[lvl]
				if b then
					local isSel = (lvl == previewRodLevel)
					ChunkyUI.setActionButtonVariant(b, if isSel then "Gold" else "Muted", "Lv." .. tostring(lvl))
				end
			end

			if ownsRod then
				confirmingBuy = false
				shopUpgradeBtn.Visible = true
				if isEquipped then
					shopBuyBtn.Active = false
					ChunkyUI.setActionButtonVariant(shopBuyBtn, "Muted", "✓ EQUIPPED")
				else
					shopBuyBtn.Active = true
					ChunkyUI.setActionButtonVariant(shopBuyBtn, "Secondary", "EQUIP AQUA TIDE ROD")
				end
			else
				shopUpgradeBtn.Visible = false
				local canAfford = money >= rodInfo.price
				shopBuyBtn.Active = canAfford
				if not canAfford then
					confirmingBuy = false
					ChunkyUI.setActionButtonVariant(shopBuyBtn, "Muted", "NEED " .. Format.money(rodInfo.price))
				elseif confirmingBuy then
					ChunkyUI.setActionButtonVariant(shopBuyBtn, "Gold", "CONFIRM BUY • " .. Format.money(rodInfo.price))
				else
					ChunkyUI.setActionButtonVariant(shopBuyBtn, "Primary", "BUY AQUA TIDE ROD • " .. Format.money(rodInfo.price))
				end
			end
		end
	end
end

local function buildModalUi()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "TradingBeggarGui"
	gui.DisplayOrder = 22
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	panelHandle = SidePanel.create({
		menuId = "TradingBeggar",
		title = "OLD TIDEO",
		headerBadgeText = "Behind Custom House • Trading Island",
		theme = "WoodBrass",
		layout = "Center",
		parent = gui,
		maxWidth = 724,
		maxHeight = 456,
		headerColor = Color3.fromRGB(22, 82, 86),
	})

	local body = panelHandle.body

	------------------------------------------------------------------------
	-- VIEW 1: MYSTERY-FIRST RPG TALKING INTERACTION (Always shown first!)
	------------------------------------------------------------------------
	talkContainer = Instance.new("Frame")
	talkContainer.Name = "TalkView"
	talkContainer.Size = UDim2.fromScale(1, 1)
	talkContainer.BackgroundTransparency = 1
	talkContainer.ZIndex = 24
	talkContainer.Parent = body

	-- Left Bust Portrait Card
	local leftCard = ChunkyUI.createModalCard({
		name = "PortraitCard",
		size = UDim2.new(0, 214, 1, -16),
		position = UDim2.fromOffset(10, 8),
		bgColor = M.CardDark,
		parent = talkContainer,
		zIndex = 25,
	}).frame

	local portraitWrap = Instance.new("Frame")
	portraitWrap.Name = "PortraitWrap"
	portraitWrap.Size = UDim2.new(1, -16, 1, -92)
	portraitWrap.Position = UDim2.fromOffset(8, 8)
	portraitWrap.BackgroundColor3 = Color3.fromRGB(16, 30, 38)
	portraitWrap.BorderSizePixel = 0
	portraitWrap.ClipsDescendants = true
	portraitWrap.ZIndex = 26
	portraitWrap.Parent = leftCard
	ChunkyUI.applyPixelChrome(portraitWrap, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 30, 38),
		borderColor = Color3.fromRGB(48, 178, 168),
	})

	talkPortraitVp = Instance.new("ViewportFrame")
	talkPortraitVp.Name = "BeggarPortraitVp"
	talkPortraitVp.Size = UDim2.fromScale(1, 1)
	talkPortraitVp.Position = UDim2.fromScale(0.5, 0.5)
	talkPortraitVp.AnchorPoint = Vector2.new(0.5, 0.5)
	talkPortraitVp.BackgroundTransparency = 1
	talkPortraitVp.BorderSizePixel = 0
	talkPortraitVp.ZIndex = 27
	talkPortraitVp.Parent = portraitWrap

	talkPortraitScale = Instance.new("UIScale")
	talkPortraitScale.Scale = 1
	talkPortraitScale.Parent = talkPortraitVp

	ChunkyUI.createLabel({
		name = "NpcNameLbl",
		text = TradingBeggarConfig.Name,
		size = UDim2.new(1, -12, 0, 22),
		position = UDim2.new(0, 6, 1, -76),
		textColor = Color3.fromRGB(255, 244, 212),
		textSize = 15,
		font = Palette.Fonts.Heading,
		parent = leftCard,
		zIndex = 28,
		stroke = true,
	})

	talkRoleLbl = ChunkyUI.createLabel({
		name = "NpcRoleLbl",
		text = "Castaway by the Spring",
		size = UDim2.new(1, -12, 0, 16),
		position = UDim2.new(0, 6, 1, -54),
		textColor = Color3.fromRGB(152, 206, 214),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = leftCard,
		zIndex = 28,
	})

	talkWarmthBadge = Instance.new("Frame")
	talkWarmthBadge.Name = "WarmthBadge"
	talkWarmthBadge.Size = UDim2.new(1, -20, 0, 24)
	talkWarmthBadge.Position = UDim2.new(0, 10, 1, -30)
	talkWarmthBadge.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
	talkWarmthBadge.BorderSizePixel = 0
	talkWarmthBadge.ZIndex = 27
	talkWarmthBadge.Parent = leftCard
	ChunkyUI.applyPixelChrome(talkWarmthBadge, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(48, 54, 68),
		borderColor = M.BrassGold,
	})
	talkWarmthLbl = ChunkyUI.createLabel({
		name = "Label",
		text = "WARY STRANGER",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(224, 232, 244),
		textSize = 10,
		font = Palette.Fonts.Banner,
		parent = talkWarmthBadge,
		zIndex = 29,
		stroke = true,
	})

	-- Right Column: Typewriter Dialogue Box + Optional Spoiler-Free Kindness Tray + Reply Choices
	local rightCol = Instance.new("Frame")
	rightCol.Name = "TalkRightCol"
	rightCol.Size = UDim2.new(1, -242, 1, -16)
	rightCol.Position = UDim2.fromOffset(232, 8)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 25
	rightCol.Parent = talkContainer

	talkDialogueCard = ChunkyUI.createModalCard({
		name = "DialogueCard",
		size = UDim2.new(1, 0, 1, -60),
		position = UDim2.fromOffset(0, 0),
		bgColor = M.CardDark,
		clickable = true,
		parent = rightCol,
		zIndex = 26,
		onClick = function()
			finishTypewriterImmediately()
		end,
	}).frame
	local dlgCard = talkDialogueCard

	talkStageTitleLbl = ChunkyUI.createLabel({
		name = "StageTitle",
		text = "A Weary Voice in the Shade",
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.fromOffset(12, 12),
		textColor = Color3.fromRGB(255, 224, 112),
		textSize = 15,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = dlgCard,
		zIndex = 28,
		stroke = true,
	})

	talkDialogueLbl = ChunkyUI.createLabel({
		name = "DialogueBody",
		text = "",
		size = UDim2.new(1, -24, 1, -64),
		position = UDim2.fromOffset(12, 42),
		textColor = Color3.fromRGB(236, 244, 250),
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		yAlign = Enum.TextYAlignment.Top,
		parent = dlgCard,
		zIndex = 28,
	})
	talkDialogueLbl.TextWrapped = true

	talkSkipHintLbl = ChunkyUI.createLabel({
		name = "SkipHint",
		text = "[Click / Space to skip]",
		size = UDim2.new(1, -24, 0, 16),
		position = UDim2.new(0, 12, 1, -22),
		textColor = Color3.fromRGB(132, 162, 178),
		textSize = 10,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = dlgCard,
		zIndex = 28,
	})
	talkSkipHintLbl.Visible = false

	-- Compact Spoiler-Free Kindness Offering Tray (toggled by "Spare Pearls" — ZERO /15 cap & ZERO reward hint!)
	kindnessTray = ChunkyUI.createModalCard({
		name = "KindnessTray",
		size = UDim2.new(1, 0, 0, 96),
		position = UDim2.fromOffset(0, 192),
		bgColor = Color3.fromRGB(18, 30, 42),
		borderColor = Color3.fromRGB(72, 186, 174),
		parent = rightCol,
		zIndex = 26,
	}).frame
	kindnessTray.Visible = false

	kindnessSharedLbl = ChunkyUI.createLabel({
		name = "SharedLbl",
		text = "Pearls Shared: 0 🐚",
		size = UDim2.new(0.55, -12, 0, 22),
		position = UDim2.fromOffset(12, 10),
		textColor = Color3.fromRGB(128, 246, 232),
		textSize = 12,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = kindnessTray,
		zIndex = 28,
		stroke = true,
	})

	kindnessWalletLbl = ChunkyUI.createLabel({
		name = "WalletLbl",
		text = "Your Pearls: 0 🐚",
		size = UDim2.new(0.45, -12, 0, 22),
		position = UDim2.new(0.55, 0, 0, 10),
		textColor = Color3.fromRGB(255, 226, 128),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = kindnessTray,
		zIndex = 28,
	})

	kindnessGiveOneBtn = ChunkyUI.createActionButton({
		name = "GiveOnePearlBtn",
		text = "GIVE 1 PEARL (1 🐚)",
		variant = "Primary",
		size = UDim2.new(0.48, -14, 0, 44),
		position = UDim2.fromOffset(12, 42),
		textSize = 12,
		parent = kindnessTray,
		zIndex = 29,
		onClick = function()
			tryAction(function()
				Net.get("DonateTradingBeggar"):FireServer(1)
			end)
		end,
	})

	kindnessGiveFiveBtn = ChunkyUI.createActionButton({
		name = "GiveFivePearlsBtn",
		text = "GIVE 5 PEARLS (5 🐚)",
		variant = "Gold",
		size = UDim2.new(0.52, -14, 0, 44),
		position = UDim2.new(0.48, 2, 0, 42),
		textSize = 12,
		parent = kindnessTray,
		zIndex = 29,
		onClick = function()
			tryAction(function()
				Net.get("DonateTradingBeggar"):FireServer(5)
			end)
		end,
	})

	-- Choice Row A: Locked Talk Choices (Hear His Story | Spare Pearls | Leave)
	choiceRowLocked = Instance.new("Frame")
	choiceRowLocked.Name = "ChoiceRowLocked"
	choiceRowLocked.Size = UDim2.new(1, 0, 0, 50)
	choiceRowLocked.Position = UDim2.new(0, 0, 1, -54)
	choiceRowLocked.BackgroundTransparency = 1
	choiceRowLocked.ZIndex = 27
	choiceRowLocked.Parent = rightCol

	choiceStoryBtn = ChunkyUI.createActionButton({
		name = "HearStoryBtn",
		text = "💬 HEAR HIS STORY",
		variant = "Secondary",
		size = UDim2.new(0.38, -4, 1, 0),
		position = UDim2.fromOffset(0, 0),
		textSize = 11,
		parent = choiceRowLocked,
		zIndex = 29,
		onClick = function()
			storyIdx = (storyIdx % #TradingBeggarConfig.StoryLines) + 1
			local line = TradingBeggarConfig.StoryLines[storyIdx]
			showDialogueLine(line.title, line.body, true)
		end,
	})

	choiceKindnessBtn = ChunkyUI.createActionButton({
		name = "SparePearlsBtn",
		text = "🐚 SPARE PEARLS",
		variant = "Primary",
		size = UDim2.new(0.38, -4, 1, 0),
		position = UDim2.new(0.38, 2, 0, 0),
		textSize = 11,
		parent = choiceRowLocked,
		zIndex = 29,
		onClick = function()
			kindnessTrayOpen = not kindnessTrayOpen
			TradingBeggarController.refresh(State.get(), false)
		end,
	})

	choiceLeaveBtn = ChunkyUI.createActionButton({
		name = "LeaveLockedBtn",
		text = "👋 LEAVE",
		variant = "Muted",
		size = UDim2.new(0.24, -4, 1, 0),
		position = UDim2.new(0.76, 4, 0, 0),
		textSize = 11,
		parent = choiceRowLocked,
		zIndex = 29,
		onClick = function()
			UIState.closeMenu()
		end,
	})

	-- Choice Row B: Surprise Reveal Progression (NEXT ▶ -> 🌊 OPEN SECRET SHOP!)
	choiceRowReveal = Instance.new("Frame")
	choiceRowReveal.Name = "ChoiceRowReveal"
	choiceRowReveal.Size = UDim2.new(1, 0, 0, 52)
	choiceRowReveal.Position = UDim2.new(0, 0, 1, -56)
	choiceRowReveal.BackgroundTransparency = 1
	choiceRowReveal.Visible = false
	choiceRowReveal.ZIndex = 28
	choiceRowReveal.Parent = rightCol

	revealNextBtn = ChunkyUI.createActionButton({
		name = "RevealNextBtn",
		text = "NEXT  ▶",
		variant = "Secondary",
		size = UDim2.fromScale(1, 1),
		textSize = 14,
		parent = choiceRowReveal,
		zIndex = 30,
		onClick = function()
			if isTyping then
				finishTypewriterImmediately()
				return
			end
			local curIdx = revealPageIdx or 1
			if curIdx < #TradingBeggarConfig.SurpriseRevealPages then
				revealPageIdx = curIdx + 1
				TradingBeggarController.refresh(State.get(), true)
			else
				revealPageIdx = nil
				activeView = "Shop"
				confirmingBuy = false
				EffectsController.playSound("TabSwitch")
				TradingBeggarController.refresh(State.get(), false)
			end
		end,
	})

	-- Choice Row C: Unlocked Talk Choices (🌊 OPEN SECRET SHOP | 💬 CHAT | 👋 FAREWELL)
	choiceRowUnlocked = Instance.new("Frame")
	choiceRowUnlocked.Name = "ChoiceRowUnlocked"
	choiceRowUnlocked.Size = UDim2.new(1, 0, 0, 52)
	choiceRowUnlocked.Position = UDim2.new(0, 0, 1, -56)
	choiceRowUnlocked.BackgroundTransparency = 1
	choiceRowUnlocked.Visible = false
	choiceRowUnlocked.ZIndex = 28
	choiceRowUnlocked.Parent = rightCol

	choiceOpenShopBtn = ChunkyUI.createActionButton({
		name = "OpenSecretShopBtn",
		text = "🌊 OPEN SECRET SHOP",
		variant = "Gold",
		size = UDim2.new(0.50, -4, 1, 0),
		position = UDim2.fromOffset(0, 0),
		textSize = 13,
		parent = choiceRowUnlocked,
		zIndex = 30,
		onClick = function()
			EffectsController.playSound("TabSwitch")
			activeView = "Shop"
			confirmingBuy = false
			TradingBeggarController.refresh(State.get(), false)
		end,
	})

	choiceChatBtn = ChunkyUI.createActionButton({
		name = "ChatUnlockedBtn",
		text = "💬 CHAT",
		variant = "Secondary",
		size = UDim2.new(0.26, -4, 1, 0),
		position = UDim2.new(0.50, 2, 0, 0),
		textSize = 11,
		parent = choiceRowUnlocked,
		zIndex = 29,
		onClick = function()
			postChatIdx = (postChatIdx % #TradingBeggarConfig.PostUnlockChatLines) + 1
			local line = TradingBeggarConfig.PostUnlockChatLines[postChatIdx]
			showDialogueLine(line.title, line.body, true)
		end,
	})

	choiceFarewellBtn = ChunkyUI.createActionButton({
		name = "FarewellUnlockedBtn",
		text = "👋 FAREWELL",
		variant = "Muted",
		size = UDim2.new(0.24, -4, 1, 0),
		position = UDim2.new(0.76, 4, 0, 0),
		textSize = 11,
		parent = choiceRowUnlocked,
		zIndex = 29,
		onClick = function()
			UIState.closeMenu()
		end,
	})

	------------------------------------------------------------------------
	-- VIEW 2: SECRET BEGGAR SHOP VIEW (Unlocked exclusively for AquaRod!)
	------------------------------------------------------------------------
	shopContainer = Instance.new("Frame")
	shopContainer.Name = "SecretShopView"
	shopContainer.Size = UDim2.fromScale(1, 1)
	shopContainer.BackgroundTransparency = 1
	shopContainer.Visible = false
	shopContainer.ZIndex = 24
	shopContainer.Parent = body

	local stageCard = ChunkyUI.createModalCard({
		name = "TurntableCard",
		size = UDim2.new(0, 312, 1, -16),
		position = UDim2.fromOffset(10, 8),
		bgColor = M.CardDark,
		parent = shopContainer,
		zIndex = 25,
	}).frame

	local secretBadge = Instance.new("Frame")
	secretBadge.Name = "SecretBadge"
	secretBadge.Size = UDim2.new(1, -20, 0, 24)
	secretBadge.Position = UDim2.fromOffset(10, 10)
	secretBadge.BackgroundColor3 = Color3.fromRGB(16, 86, 84)
	secretBadge.BorderSizePixel = 0
	secretBadge.ZIndex = 27
	secretBadge.Parent = stageCard
	ChunkyUI.applyPixelChrome(secretBadge, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(16, 86, 84),
		borderColor = Color3.fromRGB(48, 246, 220),
	})
	ChunkyUI.createLabel({
		name = "Label",
		text = "🌊 TRADING ISLAND SECRET EXCLUSIVE",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(224, 255, 250),
		textSize = 11,
		font = Palette.Fonts.Banner,
		parent = secretBadge,
		zIndex = 29,
		stroke = true,
	})

	shopTurntableVp = Instance.new("ViewportFrame")
	shopTurntableVp.Name = "AquaRodTurntableVp"
	shopTurntableVp.Size = UDim2.new(1, -20, 1, -112)
	shopTurntableVp.Position = UDim2.fromOffset(10, 42)
	shopTurntableVp.BackgroundColor3 = Color3.fromRGB(12, 26, 36)
	shopTurntableVp.BorderSizePixel = 0
	shopTurntableVp.ZIndex = 27
	shopTurntableVp.Parent = stageCard
	ChunkyUI.applyPixelChrome(shopTurntableVp, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(12, 26, 36),
		borderColor = M.BrassGold,
	})

	ChunkyUI.createLabel({
		name = "DragHint",
		text = "↻ DRAG TO ROTATE 360°",
		size = UDim2.new(1, -20, 0, 16),
		position = UDim2.new(0, 10, 1, -64),
		textColor = Color3.fromRGB(142, 220, 212),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = stageCard,
		zIndex = 28,
	})

	local lvlRow = Instance.new("Frame")
	lvlRow.Name = "LevelPreviewRow"
	lvlRow.Size = UDim2.new(1, -20, 0, 32)
	lvlRow.Position = UDim2.new(0, 10, 1, -42)
	lvlRow.BackgroundTransparency = 1
	lvlRow.ZIndex = 28
	lvlRow.Parent = stageCard

	local lvlLayout = Instance.new("UIListLayout")
	lvlLayout.FillDirection = Enum.FillDirection.Horizontal
	lvlLayout.Padding = UDim.new(0, 4)
	lvlLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lvlLayout.Parent = lvlRow

	for lvl = 1, 5 do
		local capturedLvl = lvl
		local b = ChunkyUI.createActionButton({
			name = "PreviewLv" .. tostring(lvl),
			text = "Lv." .. tostring(lvl),
			variant = if lvl == previewRodLevel then "Gold" else "Muted",
			size = UDim2.new(0.2, -4, 1, 0),
			textSize = 11,
			parent = lvlRow,
			zIndex = 29,
			layoutOrder = lvl,
			onClick = function()
				previewRodLevel = capturedLvl
				TradingBeggarController.refresh(State.get(), false)
			end,
		})
		shopLevelBtns[lvl] = b
	end

	local shopRight = Instance.new("Frame")
	shopRight.Name = "ShopRightCol"
	shopRight.Size = UDim2.new(1, -340, 1, -16)
	shopRight.Position = UDim2.fromOffset(330, 8)
	shopRight.BackgroundTransparency = 1
	shopRight.ZIndex = 25
	shopRight.Parent = shopContainer

	local infoCard = ChunkyUI.createModalCard({
		name = "InfoCard",
		size = UDim2.new(1, 0, 1, -112),
		position = UDim2.fromOffset(0, 0),
		bgColor = M.CardDark,
		parent = shopRight,
		zIndex = 26,
	}).frame

	ChunkyUI.createLabel({
		name = "RodTitle",
		text = "Aqua Tide Rod",
		size = UDim2.new(1, -20, 0, 26),
		position = UDim2.fromOffset(10, 10),
		textColor = Color3.fromRGB(122, 252, 234),
		textSize = 19,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = infoCard,
		zIndex = 28,
		stroke = true,
	})

	local balStrip = Instance.new("Frame")
	balStrip.Name = "BalanceStrip"
	balStrip.Size = UDim2.new(1, -20, 0, 24)
	balStrip.Position = UDim2.fromOffset(10, 40)
	balStrip.BackgroundColor3 = Color3.fromRGB(16, 26, 36)
	balStrip.BorderSizePixel = 0
	balStrip.ZIndex = 27
	balStrip.Parent = infoCard
	ChunkyUI.applyPixelChrome(balStrip, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(16, 26, 36),
		borderColor = M.CardBorder,
	})

	shopBalanceCashLbl = ChunkyUI.createLabel({
		name = "CashLbl",
		text = "💰 $0",
		size = UDim2.new(0.55, -8, 1, 0),
		position = UDim2.fromOffset(8, 0),
		textColor = Color3.fromRGB(132, 248, 168),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = balStrip,
		zIndex = 29,
	})

	shopBalancePearlLbl = ChunkyUI.createLabel({
		name = "PearlLbl",
		text = "🐚 0 Pearls",
		size = UDim2.new(0.45, -8, 1, 0),
		position = UDim2.new(0.55, 0, 0, 0),
		textColor = Color3.fromRGB(168, 242, 255),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = balStrip,
		zIndex = 29,
	})

	local statGrid = Instance.new("Frame")
	statGrid.Name = "StatGrid"
	statGrid.Size = UDim2.new(1, -20, 0, 96)
	statGrid.Position = UDim2.fromOffset(10, 72)
	statGrid.BackgroundTransparency = 1
	statGrid.ZIndex = 27
	statGrid.Parent = infoCard

	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.new(0.5, -4, 0, 44)
	gl.CellPadding = UDim2.fromOffset(6, 6)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = statGrid

	shopStatLuck = ChunkyUI.createInspectorStatTile({
		name = "StatLuck",
		label = "🍀 Base / Upgraded Luck",
		value = "3.15× Luck",
		valueColor = Color3.fromRGB(116, 248, 168),
		parent = statGrid,
		zIndex = 28,
		layoutOrder = 1,
	})
	shopStatBite = ChunkyUI.createInspectorStatTile({
		name = "StatBite",
		label = "⚡ Bite Window",
		value = "0.80s – 1.65s",
		valueColor = Color3.fromRGB(118, 244, 232),
		parent = statGrid,
		zIndex = 28,
		layoutOrder = 2,
	})
	shopStatAuto = ChunkyUI.createInspectorStatTile({
		name = "StatAuto",
		label = "🤖 Auto-Fish Speed",
		value = "0.30s / reel",
		valueColor = Color3.fromRGB(255, 224, 112),
		parent = statGrid,
		zIndex = 28,
		layoutOrder = 3,
	})
	shopStatCraft = ChunkyUI.createInspectorStatTile({
		name = "StatCraft",
		label = "✨ Articulated Craft",
		value = "4-Seg Flex + Aqua VFX",
		valueColor = Color3.fromRGB(186, 255, 244),
		parent = statGrid,
		zIndex = 28,
		layoutOrder = 4,
	})

	shopDescLbl = ChunkyUI.createLabel({
		name = "RodDesc",
		text = "",
		size = UDim2.new(1, -20, 1, -176),
		position = UDim2.fromOffset(10, 174),
		textColor = Color3.fromRGB(214, 226, 236),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		yAlign = Enum.TextYAlignment.Top,
		parent = infoCard,
		zIndex = 28,
	})
	shopDescLbl.TextWrapped = true

	shopBuyBtn = ChunkyUI.createActionButton({
		name = "BuyAquaRodBtn",
		text = "BUY AQUA TIDE ROD • $250,000",
		variant = "Primary",
		size = UDim2.new(1, 0, 0, 48),
		position = UDim2.new(0, 0, 1, -102),
		textSize = 14,
		parent = shopRight,
		zIndex = 30,
		onClick = function()
			tryAction(function()
				local st = State.get()
				local rodId = TradingBeggarConfig.ExclusiveRodId
				local rodsMap = if type(st.rods) == "table" then st.rods else {}
				if rodsMap[rodId] == true then
					if tostring(st.equippedRod or "") ~= rodId then
						Net.get("EquipRod"):FireServer(rodId)
						EffectsController.playSound("UiClick")
					end
					return
				end
				if not confirmingBuy then
					confirmingBuy = true
					TradingBeggarController.refresh(st, false)
					return
				end
				confirmingBuy = false
				Net.get("BuyTradingBeggarItem"):FireServer(rodId)
			end)
		end,
	})

	local bottomSubRow = Instance.new("Frame")
	bottomSubRow.Name = "ShopSubRow"
	bottomSubRow.Size = UDim2.new(1, 0, 0, 40)
	bottomSubRow.Position = UDim2.new(0, 0, 1, -46)
	bottomSubRow.BackgroundTransparency = 1
	bottomSubRow.ZIndex = 28
	bottomSubRow.Parent = shopRight

	shopBackTalkBtn = ChunkyUI.createActionButton({
		name = "BackToTalkBtn",
		text = "◀ BACK TO TALK",
		variant = "Muted",
		size = UDim2.new(0.48, -3, 1, 0),
		position = UDim2.fromOffset(0, 0),
		textSize = 11,
		parent = bottomSubRow,
		zIndex = 29,
		onClick = function()
			activeView = "Talk"
			confirmingBuy = false
			TradingBeggarController.refresh(State.get(), true)
		end,
	})

	shopUpgradeBtn = ChunkyUI.createActionButton({
		name = "UpgradeInBagBtn",
		text = "UPGRADE IN INVENTORY →",
		variant = "Gold",
		size = UDim2.new(0.52, -3, 1, 0),
		position = UDim2.new(0.48, 3, 0, 0),
		textSize = 11,
		parent = bottomSubRow,
		zIndex = 29,
		onClick = function()
			UIState.openMenu("Bag")
		end,
	})
	shopUpgradeBtn.Visible = false

	mounted = true
	mountPortraitViewport()
end

function TradingBeggarController.open()
	if not mounted then
		buildModalUi()
	end
	if not UIState.isMenuOpen("TradingBeggar") then
		UIState.openMenu("TradingBeggar")
	else
		TradingBeggarController.refresh(State.get(), true)
	end
end

function TradingBeggarController.Init()
	buildHiddenBeggarCamp()
	buildModalUi()

	UIState.onChanged(function(snap)
		local isOpen = (snap.activeMenu == "TradingBeggar")
		panelHandle.setVisible(isOpen)
		if isOpen then
			confirmingBuy = false
			TradingBeggarController.refresh(State.get(), true)
		else
			finishTypewriterImmediately()
			kindnessTrayOpen = false
			revealPageIdx = nil
		end
	end)

	State.onChanged(function(state)
		TradingBeggarController.refresh(state, false)
	end)

	-- Spacebar skips typewriter cleanly when talking to Old Tideo
	UserInputService.InputBegan:Connect(function(input, gp)
		if gp or not UIState.isMenuOpen("TradingBeggar") or activeView ~= "Talk" then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			finishTypewriterImmediately()
		end
	end)

	-- Server feedback for Kindness Pearl offering, Surprise Reveal, and AquaRod Purchase!
	Net.get("TradingBeggarFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		local kind = tostring(payload.kind or "")
		if kind == "Donated" then
			EffectsController.playSound("Coin")
			if almsBowlGlow and almsBowlGlow.Parent then
				almsBowlGlow:Emit(14)
			end
			local givenNow = tonumber(payload.pearlsGiven) or 1
			local newTotal = tonumber(payload.totalPearls) or 1
			ToastQueue.push({
				text = string.format("🐚 Shared %d Pearl%s with Old Tideo", givenNow, if givenNow == 1 then "" else "s"),
				color = Color3.fromRGB(128, 246, 232),
				channel = "Center",
				duration = 2.6,
			})
			-- Stream heartfelt surprised reaction line inside TalkView (zero reward spoilers!)
			if UIState.isMenuOpen("TradingBeggar") and activeView == "Talk" then
				local rx = TradingBeggarConfig.getDonationReaction(newTotal)
				showDialogueLine(rx.title, rx.body, true)
			end
		elseif kind == "Unlocked" then
			EffectsController.playSound("LevelUp")
			if almsBowlGlow and almsBowlGlow.Parent then
				almsBowlGlow:Emit(40)
			end
			ToastQueue.push({
				text = "✨ Old Tideo's chest clicks open with an emerald glow...",
				color = Color3.fromRGB(255, 224, 96),
				channel = "Center",
				duration = 4.2,
			})
			-- Trigger dramatic 2-page Surprise Reveal dialogue!
			activeView = "Talk"
			kindnessTrayOpen = false
			revealPageIdx = 1
			if not UIState.isMenuOpen("TradingBeggar") then
				UIState.openMenu("TradingBeggar")
			else
				TradingBeggarController.refresh(State.get(), true)
			end
		elseif kind == "Purchased" then
			EffectsController.playSound("LevelUp")
			if almsBowlGlow and almsBowlGlow.Parent then
				almsBowlGlow:Emit(28)
			end
			ToastQueue.push({
				text = "🌊 Aqua Tide Rod claimed & equipped! Cast it to unleash live Aqua VFX!",
				color = Color3.fromRGB(48, 246, 220),
				channel = "Center",
				duration = 4.5,
			})
			TradingBeggarController.refresh(State.get(), false)
		end
	end)

	-- Client-side living idle animation (laying-down breathing, lazy glance, close-range whispers)
	local nextWhisperAt = os.clock() + 4
	local whisperHideAt = 0
	local whisperIdx = 0
	local animAccum = 0

	RunService.Heartbeat:Connect(function(dt)
		animAccum += dt
		local perfTier = PerfConfig.getTier(localPlayer)
		local stepInterval = if perfTier >= 3 then 0.16 elseif perfTier == 2 then 0.08 elseif perfTier == 1 then 0.04 else 0.016
		if animAccum < stepInterval then
			return
		end
		animAccum = 0

		local hrp = beggarHrp
		if not hrp or not hrp.Parent then
			return
		end
		local char = localPlayer.Character
		local pHrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local dist = if pHrp then (pHrp.Position - hrp.Position).Magnitude else 999

		if UIState.isMenuOpen("TradingBeggar") and dist > (TradingBeggarConfig.InteractionRange + 6) then
			UIState.closeMenu()
		end

		if lanternLight and lanternLight.Parent then
			lanternLight.Enabled = (perfTier < 3) and (dist <= 65)
			if lanternLight.Enabled then
				local st = State.get()
				local given = math.clamp(math.floor(tonumber(st.tradingBeggarPearls) or 0), 0, TradingBeggarConfig.RequiredPearls)
				local warmBoost = 1.0 + (given / math.max(1, TradingBeggarConfig.RequiredPearls)) * 0.45
				lanternLight.Brightness = (1.15 + math.sin(os.clock() * 3.1) * 0.20) * warmBoost
			end
		end

		if dist > 65 then
			return
		end

		local t = os.clock()
		local breathe = math.sin(t * 1.45) * 0.035

		local glanceYaw = 0
		if pHrp and dist <= 16 then
			local rel = hrp.CFrame:PointToObjectSpace(pHrp.Position)
			glanceYaw = math.clamp(math.atan2(-rel.X, -rel.Z) * 0.45, -0.55, 0.55)
		else
			glanceYaw = math.sin(t * 0.65) * 0.14
		end

		if beggarRootJoint then
			beggarRootJoint.Transform = CFrame.Angles(breathe, 0, math.sin(t * 0.8) * 0.015)
		end
		if beggarNeck then
			beggarNeck.Transform = CFrame.Angles(breathe * 0.6, glanceYaw, 0)
		end
		if beggarRShoulder then
			local beckon = if dist <= 13 then (math.sin(t * 2.4) * 0.14 + 0.14) else 0
			beggarRShoulder.Transform = CFrame.Angles(-beckon * 0.6, 0, beckon * 0.5)
		end
		if beggarLShoulder then
			beggarLShoulder.Transform = CFrame.Angles(0, 0, breathe * 0.4)
		end
		if beggarRHip then
			beggarRHip.Transform = CFrame.Angles(math.sin(t * 0.9) * 0.02, 0, 0)
		end
		if beggarLHip then
			beggarLHip.Transform = CFrame.Angles(-math.sin(t * 0.9) * 0.02, 0, 0)
		end

		if whisperGui and whisperLbl then
			if dist <= TradingBeggarConfig.AmbientRange and not UIState.isMenuOpen("TradingBeggar") then
				if t >= nextWhisperAt then
					local st = State.get()
					local unlocked = TradingBeggarConfig.isUnlocked(st.tradingBeggarPearls or 0, st.tradingBeggarUnlocked == true)
					local lines = if unlocked then TradingBeggarConfig.UnlockedWhispers else TradingBeggarConfig.AmbientWhispers
					whisperIdx = (whisperIdx % #lines) + 1
					whisperLbl.Text = lines[whisperIdx]
					whisperGui.Enabled = true
					whisperHideAt = t + 4.8
					nextWhisperAt = t + 11.5
				elseif t >= whisperHideAt then
					whisperGui.Enabled = false
				end
			else
				whisperGui.Enabled = false
			end
		end
	end)
end

return TradingBeggarController
