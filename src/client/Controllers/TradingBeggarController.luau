--!strict

-- Trading Island Hidden Laying-Down Beggar NPC ("Old Tideo") & Pearl-Gated Secret Shop Controller:
-- • Builds the secluded laying-down beggar rig & cozy camp behind Custom House beside Spring Cascade
-- • Renders a live Wooden Alms Bowl that visibly fills with glowing 3D Pearls as you donate
-- • Dynamically updates the world prompt from "Approach Hermit" -> "Open Secret Shop" once unlocked
-- • Presents a polished Wood-and-Brass Offering Modal + Secret Shop with live 360° AquaRod turntable

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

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

-- UI refs
local panelHandle: SidePanel.SidePanelHandle
local mounted = false
local activeView: "Offer" | "Shop" = "Offer"
local previewRodLevel = 5
local lastPreviewKey = ""
local lastActionAt = 0
local confirmingBuy = false

-- Offering View refs
local offerContainer: Frame
local offerPortraitVp: ViewportFrame
local offerTrustBadge: Frame
local offerTrustLbl: TextLabel
local offerStageTitleLbl: TextLabel
local offerDialogueLbl: TextLabel
local offerProgressTextLbl: TextLabel
local offerWalletLbl: TextLabel
local offerProgressFill: Frame
local offerOneBtn: TextButton
local offerAllBtn: TextButton
local offerOpenShopBtn: TextButton
local offerBtnRow: Frame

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
local shopTalkBtn: TextButton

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

-- Builds the secluded camp + true laying-down R6 Beggar NPC ("Old Tideo") behind Custom House beside Spring Cascade!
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

	-- 3. Driftwood Crate & Dim Aqua-Glass Bottle Lantern (subtle night-time discovery clue!)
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
	pl.Brightness = 1.45
	pl.Range = 9
	pl.Shadows = false
	pl.Parent = lanternCore
	lanternLight = pl

	-- 4. Half-Hidden Relic Chest tucked beside the driftwood crate (glows emerald-aqua when Secret Shop unlocks!)
	local chestCF = baseCF * CFrame.new(-1.80, 0.46, -0.45) * CFrame.Angles(0, math.rad(-24), 0)
	makePropPart(camp, "SecretChestBody", Vector3.new(1.85, 0.92, 1.18), chestCF, Color3.fromRGB(48, 36, 28))
	makePropPart(camp, "SecretChestBandL", Vector3.new(0.18, 0.98, 1.24), chestCF * CFrame.new(-0.58, 0, 0), C_GOLD, Enum.Material.Metal)
	makePropPart(camp, "SecretChestBandR", Vector3.new(0.18, 0.98, 1.24), chestCF * CFrame.new(0.58, 0, 0), C_GOLD, Enum.Material.Metal)
	local chestSeam = makePropPart(camp, "SecretChestGlow", Vector3.new(1.55, 0.12, 1.12), chestCF * CFrame.new(0, 0.44, 0), Color3.fromRGB(36, 56, 62), Enum.Material.SmoothPlastic)
	secretChestGlow = chestSeam

	-- 5. Wooden Alms Bowl right beside his reaching right hand — fills visually with 1..15 glowing Pearls!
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

	-- 15 pooled 3D Pearl orbs stacked cleanly inside the Alms Bowl!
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
	-- Rests low on the woven straw mat; local +Z points toward driftwood pillow, -Z points toward feet & waterfall!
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

	-- Intuitive identity-aligned joints: +X = Right, +Y = Up, -Z = Forward!
	-- Reclined torso: +66° around X tilts top of torso BACK (+Z onto pillow), chest faces UP & forward (-Z)!
	local rj = makeJoint("RootJoint", hrp, torso, CFrame.new(0, 0.10, 0.30) * CFrame.Angles(math.rad(66), 0, 0), CFrame.new())
	-- Head propped forward (-46° around X) so his hooded bearded face looks comfortably at visitors!
	local nk = makeJoint("Neck", torso, head, CFrame.new(0, 0.98, 0.02) * CFrame.Angles(math.rad(-46), 0, 0), CFrame.new(0, -0.56, 0))
	-- Right arm resting relaxed beside torso & reaching slightly out toward the Wooden Alms Bowl (+X / -Z)!
	local rs = makeJoint("Right Shoulder", torso, rArm, CFrame.new(1.06, 0.56, -0.05) * CFrame.Angles(math.rad(16), math.rad(12), math.rad(28)), CFrame.new(-0.32, 0.68, 0))
	-- Left arm tucked lazily up beside/behind his head against the driftwood pillow!
	local ls = makeJoint("Left Shoulder", torso, lArm, CFrame.new(-1.02, 0.68, 0.14) * CFrame.Angles(math.rad(-14), 0, math.rad(-142)), CFrame.new(0.32, 0.68, 0))
	-- Legs stretched lazily along the straw mat (-Z): slight bend & relaxed splay!
	local rh = makeJoint("Right Hip", torso, rLeg, CFrame.new(0.48, -0.96, -0.04) * CFrame.Angles(math.rad(18), math.rad(8), math.rad(8)), CFrame.new(0, 0.92, 0))
	local lh = makeJoint("Left Hip", torso, lLeg, CFrame.new(-0.48, -0.96, -0.04) * CFrame.Angles(math.rad(8), math.rad(-10), math.rad(-10)), CFrame.new(0, 0.92, 0))

	beggarRootJoint = rj
	beggarNeck = nk
	beggarRShoulder = rs
	beggarLShoulder = ls
	beggarRHip = rh
	beggarLHip = lh

	-- Weathered Beggar Hermit Accessories: Hooded Cowl, Scruffy Silver Beard, Patchwork Scarf, Aqua-Charm Pendant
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

	-- Weathered straw hat tossed casually beside his knee on the straw mat!
	local hatCF = baseCF * CFrame.new(1.18, 0.22, -1.75) * CFrame.Angles(math.rad(8), math.rad(-25), math.rad(12))
	makePropPart(camp, "BeggarHatBrim", Vector3.new(1.75, 0.12, 1.75), hatCF, Color3.fromRGB(186, 156, 94))
	makePropPart(camp, "BeggarHatCrown", Vector3.new(1.06, 0.38, 1.06), hatCF * CFrame.new(0, 0.22, 0), Color3.fromRGB(168, 138, 80))
	makePropPart(camp, "BeggarHatBand", Vector3.new(1.10, 0.10, 1.10), hatCF * CFrame.new(0, 0.10, 0), Color3.fromRGB(44, 96, 102))

	-- Clean neutral initial transforms (all base laying posture lives cleanly in C0!)
	rj.Transform = CFrame.new()
	nk.Transform = CFrame.new()
	rs.Transform = CFrame.new()
	ls.Transform = CFrame.new()
	rh.Transform = CFrame.new()
	lh.Transform = CFrame.new()

	-- Short-range stealth Overhead Nameplate (MaxDistance = 20 so he remains genuinely hidden!)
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
	tLbl.TextColor3 = Color3.fromRGB(118, 242, 224)
	tLbl.TextStrokeTransparency = 0.25
	tLbl.TextScaled = true
	tLbl.Font = Enum.Font.Gotham
	tLbl.Parent = bb
	overheadTitleLbl = tLbl

	-- Quiet close-range Whisper Speech Bubble (only appears when player walks near him!)
	local wbb = Instance.new("BillboardGui")
	wbb.Name = "BeggarWhisperBubble"
	wbb.Size = UDim2.fromOffset(210, 52)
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
		borderColor = Color3.fromRGB(72, 214, 198),
	})

	local wLbl = Instance.new("TextLabel")
	wLbl.Size = UDim2.new(1, -12, 1, -8)
	wLbl.Position = UDim2.fromOffset(6, 4)
	wLbl.BackgroundTransparency = 1
	wLbl.Text = ""
	wLbl.TextColor3 = Color3.fromRGB(234, 250, 246)
	wLbl.TextSize = 11
	wLbl.TextWrapped = true
	wLbl.Font = Enum.Font.GothamMedium
	wLbl.Parent = wFrame
	whisperLbl = wLbl

	-- Single World ProximityPrompt (CustomPromptController automatically styles & updates label!)
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "TradingBeggarPrompt"
	pr.ObjectText = TradingBeggarConfig.Name
	pr.ActionText = "Approach Hermit"
	pr.HoldDuration = 0
	pr.MaxActivationDistance = 13
	pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Custom
	pr.Parent = hrp
	beggarPrompt = pr

	pr.Triggered:Connect(function()
		local st = State.get()
		local given = math.max(0, math.floor(tonumber(st.tradingBeggarPearls) or 0))
		local unlocked = TradingBeggarConfig.isUnlocked(given, st.tradingBeggarUnlocked == true)
		activeView = if unlocked then "Shop" else "Offer"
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
		almsBowlGlow.Rate = if unlocked then 9 elseif given > 0 then math.min(5, 1 + math.floor(given / 4)) else 0
	end
	if secretChestGlow and secretChestGlow.Parent then
		secretChestGlow.Color = if unlocked then Color3.fromRGB(48, 246, 220) else Color3.fromRGB(36, 56, 62)
		secretChestGlow.Material = if unlocked then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	if overheadTitleLbl and overheadTitleLbl.Parent then
		overheadTitleLbl.Text = if unlocked then "Secret Aqua Merchant" else TradingBeggarConfig.Title
		overheadTitleLbl.TextColor3 = if unlocked then Color3.fromRGB(255, 224, 102) else Color3.fromRGB(118, 242, 224)
	end
	if beggarPrompt and beggarPrompt.Parent then
		if unlocked then
			beggarPrompt.ObjectText = "Old Tideo • Secret Shop"
			beggarPrompt.ActionText = "Open Secret Shop"
		else
			beggarPrompt.ObjectText = string.format("Old Tideo (%d/%d 🐚)", given, TradingBeggarConfig.RequiredPearls)
			beggarPrompt.ActionText = "Approach Hermit"
		end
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
	if not offerPortraitVp then
		return
	end
	-- Build a crisp upright RPG character bust portrait (Hooded Hermit + Silver Beard + Patchwork Scarf + Aqua Charm!)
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

	bp("Beard", Vector3.new(1.04, 0.58, 0.36), CFrame.new(0, 1.24, -0.48), Color3.fromRGB(204, 208, 214))
	bp("HoodTop", Vector3.new(1.52, 0.36, 1.56), CFrame.new(0, 2.24, 0.08), Color3.fromRGB(44, 62, 70))
	bp("HoodBack", Vector3.new(1.52, 1.32, 0.36), CFrame.new(0, 1.62, 0.68), Color3.fromRGB(44, 62, 70))
	bp("HoodSideL", Vector3.new(0.24, 1.22, 1.36), CFrame.new(-0.74, 1.62, 0.08), Color3.fromRGB(44, 62, 70))
	bp("HoodSideR", Vector3.new(0.24, 1.22, 1.36), CFrame.new(0.74, 1.62, 0.08), Color3.fromRGB(44, 62, 70))

	bust.PrimaryPart = torso
	ChunkyUI.setViewportModel(offerPortraitVp, bust, Vector3.new(0.30, 0.14, -0.94).Unit, 1.22)
	local cam = offerPortraitVp.CurrentCamera
	if cam then
		local focus = Vector3.new(0, 1.15, 0)
		local eye = focus + Vector3.new(1.05, 0.38, -4.35)
		cam.CFrame = CFrame.lookAt(eye, focus)
	end
end

function TradingBeggarController.refresh(state: any)
	updateWorldCampVisuals(state)
	if not mounted then
		return
	end

	local money = math.max(0, math.floor(tonumber(state.money) or 0))
	local pearls = math.max(0, math.floor(tonumber(state.pearls) or 0))
	local given = math.clamp(math.floor(tonumber(state.tradingBeggarPearls) or 0), 0, TradingBeggarConfig.RequiredPearls)
	local req = TradingBeggarConfig.RequiredPearls
	local unlocked = TradingBeggarConfig.isUnlocked(given, state.tradingBeggarUnlocked == true)
	local remaining = TradingBeggarConfig.getRemainingPearls(given, unlocked)
	local rodsMap = if type(state.rods) == "table" then state.rods else {}
	local rodId = TradingBeggarConfig.ExclusiveRodId
	local ownsRod = rodsMap[rodId] == true
	local isEquipped = tostring(state.equippedRod or "") == rodId

	-- Never show Secret Shop view if still locked
	if not unlocked and activeView == "Shop" then
		activeView = "Offer"
	end

	local showShop = (activeView == "Shop") and unlocked
	offerContainer.Visible = not showShop
	shopContainer.Visible = showShop

	if panelHandle.titleLabel then
		panelHandle.titleLabel.Text = if showShop then "OLD TIDEO'S SECRET SHOP" else "OLD TIDEO • HIDDEN HERMIT"
	end
	if panelHandle.headerBadgeLabel then
		panelHandle.headerBadgeLabel.Text = if showShop
			then "Trading Island Exclusive • Unlocked"
			else string.format("Pearl Trust: %d / %d 🐚", given, req)
	end

	-- 1. Update Offering View
	local stage = TradingBeggarConfig.getStageDialogue(given, unlocked, ownsRod)
	offerStageTitleLbl.Text = stage.title
	offerDialogueLbl.Text = stage.body
	offerProgressTextLbl.Text = string.format("%d / %d 🐚 Pearls Offered", given, req)
	offerWalletLbl.Text = string.format("Your Pearls: %d 🐚", pearls)

	local frac = math.clamp(given / math.max(1, req), 0, 1)
	TweenService:Create(offerProgressFill, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(frac, 1),
	}):Play()

	if unlocked then
		offerTrustLbl.Text = "★ TRUST EARNED"
		offerTrustLbl.TextColor3 = Color3.fromRGB(255, 224, 96)
		offerTrustBadge.BackgroundColor3 = Color3.fromRGB(22, 86, 74)
	elseif given > 0 then
		offerTrustLbl.Text = string.format("WARMING UP (%d%%)", math.floor(frac * 100))
		offerTrustLbl.TextColor3 = Color3.fromRGB(118, 246, 228)
		offerTrustBadge.BackgroundColor3 = Color3.fromRGB(24, 62, 82)
	else
		offerTrustLbl.Text = "WARY STRANGER"
		offerTrustLbl.TextColor3 = Color3.fromRGB(204, 212, 226)
		offerTrustBadge.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
	end

	offerBtnRow.Visible = not unlocked
	offerOpenShopBtn.Visible = unlocked

	if not unlocked then
		local canGiveOne = pearls >= 1
		local allOffer = math.min(pearls, remaining)
		offerOneBtn.Active = canGiveOne
		ChunkyUI.setActionButtonVariant(
			offerOneBtn,
			if canGiveOne then "Primary" else "Muted",
			if canGiveOne then "GIVE 1 PEARL (1 🐚)" else "NEED PEARLS (0 🐚)"
		)
		offerAllBtn.Active = allOffer >= 1
		ChunkyUI.setActionButtonVariant(
			offerAllBtn,
			if allOffer >= 1 then "Gold" else "Muted",
			if allOffer >= remaining then string.format("UNLOCK NOW (%d 🐚)", remaining)
				elseif allOffer >= 1 then string.format("GIVE ALL (%d 🐚)", allOffer)
				else string.format("NEED %d MORE 🐚", remaining)
		)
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
		title = "OLD TIDEO • HIDDEN HERMIT",
		headerBadgeText = "Trading Island Secret",
		theme = "WoodBrass",
		layout = "Center",
		parent = gui,
		maxWidth = 724,
		maxHeight = 468,
		headerColor = Color3.fromRGB(22, 82, 86),
	})

	local body = panelHandle.body

	------------------------------------------------------------------------
	-- VIEW 1: BEGGAR OFFERING VIEW (Before unlock + revisit lore anytime!)
	------------------------------------------------------------------------
	offerContainer = Instance.new("Frame")
	offerContainer.Name = "OfferView"
	offerContainer.Size = UDim2.fromScale(1, 1)
	offerContainer.BackgroundTransparency = 1
	offerContainer.ZIndex = 24
	offerContainer.Parent = body

	-- Left Portrait Card
	local leftCard = ChunkyUI.createModalCard({
		name = "PortraitCard",
		size = UDim2.new(0, 214, 1, -16),
		position = UDim2.fromOffset(10, 8),
		bgColor = M.CardDark,
		parent = offerContainer,
		zIndex = 25,
	}).frame

	offerPortraitVp = Instance.new("ViewportFrame")
	offerPortraitVp.Name = "BeggarPortraitVp"
	offerPortraitVp.Size = UDim2.new(1, -16, 1, -88)
	offerPortraitVp.Position = UDim2.fromOffset(8, 8)
	offerPortraitVp.BackgroundColor3 = Color3.fromRGB(16, 30, 38)
	offerPortraitVp.BorderSizePixel = 0
	offerPortraitVp.ZIndex = 27
	offerPortraitVp.Parent = leftCard
	ChunkyUI.applyPixelChrome(offerPortraitVp, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 30, 38),
		borderColor = Color3.fromRGB(48, 178, 168),
	})

	ChunkyUI.createLabel({
		name = "NpcNameLbl",
		text = TradingBeggarConfig.Name,
		size = UDim2.new(1, -12, 0, 22),
		position = UDim2.new(0, 6, 1, -74),
		textColor = Color3.fromRGB(255, 244, 212),
		textSize = 15,
		font = Palette.Fonts.Heading,
		parent = leftCard,
		zIndex = 28,
		stroke = true,
	})

	ChunkyUI.createLabel({
		name = "NpcRoleLbl",
		text = "Hidden by Spring Cascade",
		size = UDim2.new(1, -12, 0, 16),
		position = UDim2.new(0, 6, 1, -52),
		textColor = Color3.fromRGB(122, 232, 218),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = leftCard,
		zIndex = 28,
	})

	offerTrustBadge = Instance.new("Frame")
	offerTrustBadge.Name = "TrustBadge"
	offerTrustBadge.Size = UDim2.new(1, -20, 0, 24)
	offerTrustBadge.Position = UDim2.new(0, 10, 1, -30)
	offerTrustBadge.BackgroundColor3 = Color3.fromRGB(48, 54, 68)
	offerTrustBadge.BorderSizePixel = 0
	offerTrustBadge.ZIndex = 27
	offerTrustBadge.Parent = leftCard
	ChunkyUI.applyPixelChrome(offerTrustBadge, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(48, 54, 68),
		borderColor = M.BrassGold,
	})
	offerTrustLbl = ChunkyUI.createLabel({
		name = "Label",
		text = "WARY STRANGER",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(224, 232, 244),
		textSize = 11,
		font = Palette.Fonts.Banner,
		parent = offerTrustBadge,
		zIndex = 29,
		stroke = true,
	})

	-- Right Column: Dialogue Card + Pearl Progress + Action Buttons
	local rightCol = Instance.new("Frame")
	rightCol.Name = "OfferRightCol"
	rightCol.Size = UDim2.new(1, -242, 1, -16)
	rightCol.Position = UDim2.fromOffset(232, 8)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 25
	rightCol.Parent = offerContainer

	local dlgCard = ChunkyUI.createModalCard({
		name = "DialogueCard",
		size = UDim2.new(1, 0, 0, 154),
		position = UDim2.fromOffset(0, 0),
		bgColor = M.CardDark,
		parent = rightCol,
		zIndex = 26,
	}).frame

	offerStageTitleLbl = ChunkyUI.createLabel({
		name = "StageTitle",
		text = "A Weary Voice in the Shade",
		size = UDim2.new(1, -20, 0, 24),
		position = UDim2.fromOffset(10, 10),
		textColor = Color3.fromRGB(255, 224, 112),
		textSize = 15,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = dlgCard,
		zIndex = 28,
		stroke = true,
	})

	offerDialogueLbl = ChunkyUI.createLabel({
		name = "DialogueBody",
		text = "",
		size = UDim2.new(1, -20, 1, -46),
		position = UDim2.fromOffset(10, 38),
		textColor = Color3.fromRGB(234, 242, 248),
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		yAlign = Enum.TextYAlignment.Top,
		parent = dlgCard,
		zIndex = 28,
	})
	offerDialogueLbl.TextWrapped = true

	-- Pearl Offering Progress Card
	local progCard = ChunkyUI.createModalCard({
		name = "ProgressCard",
		size = UDim2.new(1, 0, 0, 110),
		position = UDim2.fromOffset(0, 164),
		bgColor = M.CardDark,
		parent = rightCol,
		zIndex = 26,
	}).frame

	offerProgressTextLbl = ChunkyUI.createLabel({
		name = "ProgressLbl",
		text = "0 / 15 🐚 Pearls Offered",
		size = UDim2.new(0.62, -10, 0, 22),
		position = UDim2.fromOffset(12, 10),
		textColor = Color3.fromRGB(118, 250, 232),
		textSize = 13,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = progCard,
		zIndex = 28,
		stroke = true,
	})

	offerWalletLbl = ChunkyUI.createLabel({
		name = "WalletLbl",
		text = "Your Pearls: 0 🐚",
		size = UDim2.new(0.38, -12, 0, 22),
		position = UDim2.new(0.62, 0, 0, 10),
		textColor = Color3.fromRGB(255, 226, 128),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = progCard,
		zIndex = 28,
	})

	local progTrack = Instance.new("Frame")
	progTrack.Name = "ProgressTrack"
	progTrack.Size = UDim2.new(1, -24, 0, 26)
	progTrack.Position = UDim2.fromOffset(12, 42)
	progTrack.BackgroundColor3 = Color3.fromRGB(16, 24, 34)
	progTrack.BorderSizePixel = 0
	progTrack.ZIndex = 27
	progTrack.Parent = progCard
	ChunkyUI.applyPixelChrome(progTrack, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(16, 24, 34),
		borderColor = M.CardBorder,
	})

	offerProgressFill = Instance.new("Frame")
	offerProgressFill.Name = "Fill"
	offerProgressFill.Size = UDim2.fromScale(0, 1)
	offerProgressFill.BackgroundColor3 = Color3.fromRGB(44, 236, 206)
	offerProgressFill.BorderSizePixel = 0
	offerProgressFill.ZIndex = 28
	offerProgressFill.Parent = progTrack
	ChunkyUI.addPixelProgressSegments(progTrack, TradingBeggarConfig.RequiredPearls, 30)

	ChunkyUI.createLabel({
		name = "RewardHint",
		text = "Unlock Reward: Old Tideo's Secret Shop (Exclusive Aqua Tide Rod)",
		size = UDim2.new(1, -24, 0, 20),
		position = UDim2.fromOffset(12, 76),
		textColor = Color3.fromRGB(178, 202, 214),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = progCard,
		zIndex = 28,
	})

	-- Offering Buttons Row (visible while locked)
	offerBtnRow = Instance.new("Frame")
	offerBtnRow.Name = "OfferBtnRow"
	offerBtnRow.Size = UDim2.new(1, 0, 0, 52)
	offerBtnRow.Position = UDim2.new(0, 0, 1, -56)
	offerBtnRow.BackgroundTransparency = 1
	offerBtnRow.ZIndex = 27
	offerBtnRow.Parent = rightCol

	offerOneBtn = ChunkyUI.createActionButton({
		name = "OfferOneBtn",
		text = "GIVE 1 PEARL (1 🐚)",
		variant = "Primary",
		size = UDim2.new(0.48, -4, 1, 0),
		position = UDim2.fromOffset(0, 0),
		textSize = 13,
		parent = offerBtnRow,
		zIndex = 29,
		onClick = function()
			tryAction(function()
				Net.get("DonateTradingBeggar"):FireServer(1)
			end)
		end,
	})

	offerAllBtn = ChunkyUI.createActionButton({
		name = "OfferAllBtn",
		text = "GIVE ALL NEEDED",
		variant = "Gold",
		size = UDim2.new(0.52, -4, 1, 0),
		position = UDim2.new(0.48, 4, 0, 0),
		textSize = 13,
		parent = offerBtnRow,
		zIndex = 29,
		onClick = function()
			tryAction(function()
				local st = State.get()
				local rem = TradingBeggarConfig.getRemainingPearls(st.tradingBeggarPearls or 0, st.tradingBeggarUnlocked == true)
				if rem > 0 then
					Net.get("DonateTradingBeggar"):FireServer(rem)
				end
			end)
		end,
	})

	-- Gleaming Unlocked Shop Interaction Button (shown once Pearl threshold is met!)
	offerOpenShopBtn = ChunkyUI.createActionButton({
		name = "OpenSecretShopBtn",
		text = "🌊  OPEN SECRET SHOP",
		variant = "Gold",
		size = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 1, -56),
		textSize = 15,
		parent = rightCol,
		zIndex = 30,
		onClick = function()
			EffectsController.playSound("TabSwitch")
			activeView = "Shop"
			confirmingBuy = false
			TradingBeggarController.refresh(State.get())
		end,
	})
	offerOpenShopBtn.Visible = false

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

	-- Left Turntable Showcase Stage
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

	-- Lv.1..Lv.5 Preview Selector Row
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
				TradingBeggarController.refresh(State.get())
			end,
		})
		shopLevelBtns[lvl] = b
	end

	-- Right Column: Details, Balance, 2x2 Stats, Buy/Equip CTAs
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

	-- Live Balance Bar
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

	-- 2x2 Stat Grid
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

	-- Bottom Shop CTAs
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
					TradingBeggarController.refresh(st)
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

	shopTalkBtn = ChunkyUI.createActionButton({
		name = "TalkBeggarBtn",
		text = "💬 SPEAK TO OLD TIDEO",
		variant = "Muted",
		size = UDim2.new(0.48, -3, 1, 0),
		position = UDim2.fromOffset(0, 0),
		textSize = 11,
		parent = bottomSubRow,
		zIndex = 29,
		onClick = function()
			activeView = "Offer"
			confirmingBuy = false
			TradingBeggarController.refresh(State.get())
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
		TradingBeggarController.refresh(State.get())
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
			TradingBeggarController.refresh(State.get())
		end
	end)

	State.onChanged(function(state)
		TradingBeggarController.refresh(state)
	end)

	-- Server feedback for Pearl Offering, Unlock celebration, and AquaRod Purchase!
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
			local total = tonumber(payload.totalPearls) or 0
			local req = tonumber(payload.requiredPearls) or TradingBeggarConfig.RequiredPearls
			ToastQueue.push({
				text = string.format("🐚 Offered %d Pearl%s to Old Tideo (%d/%d)", givenNow, if givenNow == 1 then "" else "s", total, req),
				color = Color3.fromRGB(76, 246, 224),
				channel = "Center",
				duration = 2.8,
			})
		elseif kind == "Unlocked" then
			EffectsController.playSound("LevelUp")
			if almsBowlGlow and almsBowlGlow.Parent then
				almsBowlGlow:Emit(36)
			end
			ToastQueue.push({
				text = "🌊 Old Tideo's Secret Shop UNLOCKED! The Aqua Tide Rod awaits!",
				color = Color3.fromRGB(255, 224, 96),
				channel = "Center",
				duration = 4.5,
			})
			TradingBeggarController.refresh(State.get())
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
			TradingBeggarController.refresh(State.get())
		end
	end)

	-- Client-side living idle animation (laying-down breathing, lazy head-turn toward nearby player, subtle whispers)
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

		-- Auto-close modal if player walks too far away from Old Tideo
		if UIState.isMenuOpen("TradingBeggar") and dist > (TradingBeggarConfig.InteractionRange + 6) then
			UIState.closeMenu()
		end

		if lanternLight and lanternLight.Parent then
			lanternLight.Enabled = (perfTier < 3) and (dist <= 65)
			if lanternLight.Enabled then
				lanternLight.Brightness = 1.35 + math.sin(os.clock() * 3.1) * 0.22
			end
		end

		if dist > 65 then
			return
		end

		local t = os.clock()
		local breathe = math.sin(t * 1.45) * 0.035

		-- Subtle lazy glance toward player when close (<= 16 studs)
		local glanceYaw = 0
		if pHrp and dist <= 16 then
			local rel = hrp.CFrame:PointToObjectSpace(pHrp.Position)
			glanceYaw = math.clamp(math.atan2(-rel.X, -rel.Z) * 0.45, -0.55, 0.55)
		else
			glanceYaw = math.sin(t * 0.65) * 0.14
		end

		-- Subtle living breathing & beckon deltas layered cleanly on top of his C0 laying-down posture!
		if beggarRootJoint then
			beggarRootJoint.Transform = CFrame.Angles(breathe, 0, math.sin(t * 0.8) * 0.015)
		end
		if beggarNeck then
			beggarNeck.Transform = CFrame.Angles(breathe * 0.6, glanceYaw, 0)
		end
		if beggarRShoulder then
			-- Right arm gently beckons toward the wooden alms bowl when a player walks close!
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

		-- Subtle close-range ambient whisper bubble (never spoils his hidden spot from afar!)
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
