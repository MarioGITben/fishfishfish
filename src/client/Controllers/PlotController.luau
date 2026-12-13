--!strict

-- Client-side visual controller for all 8 Harbor Plots:
-- Renders planted Spring Auto Rods, Harbor Bucket fill + billboard, Market Display fish (up to 12),
-- Register Cash Pile + billboard, and pooled R15 Roblox Avatar NPC customers with walk/idle animations.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local RodsConfig = require(Shared.Config.Rods)
local NetsConfig = require(Shared.Config.Nets)
local CustomersConfig = require(Shared.Config.Customers)
local RarityConfig = require(Shared.Config.Rarity)
local SizeTiers = require(Shared.Config.SizeTiers)
local StationsConfig = require(Shared.Config.Stations)
local Palette = require(Shared.Config.Palette)
local PerfConfig = require(Shared.Config.PerfConfig)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)
local MarketStallBuilder = require(Shared.Util.MarketStallBuilder)

local State = require(script.Parent.Parent.State)
local UIState = require(script.Parent.Parent.UI.UIState)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local EffectsController = require(script.Parent.EffectsController)

type BuiltRod = {
	model: Model,
	tipPivot: Model,
	tipPivotRestCF: CFrame,
	tipPart: BasePart,
	bobber: Part,
	waterPos: Vector3,
}

type BuiltPierNet = {
	model: Model,
	arm: Model,
	armBaseCF: CFrame,
	buildKey: string,
	tier: number,
	speedMult: number,
	capTag: BillboardGui,
	capLabel: TextLabel,
	allCapped: boolean,
	partialCapped: boolean,
	ripplePart: Part,
	splashPos: Vector3,
	haulFish: { BasePart },
	lastDipPhase: number,
	rippleAge: number,
}

type PlotVisuals = {
	plotId: number,
	plotModel: Model,
	folder: Folder,
	refreshQueued: boolean,
	partCache: { [string]: BasePart },
	rods: { [number]: BuiltRod },
	pierNet: BuiltPierNet?,
	autoRodIds: { [number]: string },
	autoRodPrompts: { [number]: ProximityPrompt },
	bagMerchantModel: Model?,
	bagMerchantRig: Model?,
	bagMerchantPrompt: ProximityPrompt?,
	bagMerchantBaseCF: CFrame?,
	aquarium: {
		model: Model,
		level: number,
		prompt: ProximityPrompt,
		waterCenterCF: CFrame,
		swimBounds: Vector3,
		interior: Vector3,
		signLabel: TextLabel,
		glassWalls: { BasePart },
		tankEmitters: { ParticleEmitter },
		swimmers: { {
			uid: string,
			model: Model,
			swimRig: VoxelFishEngine.FastSwimRig?,
			vfxEmitters: { ParticleEmitter },
			vfxBeams: { Beam },
			vfxMode: number,
			swimStyle: string,
			phase: number,
			speed: number,
			yFrac: number,
			rx: number,
			rz: number,
		} },
		lastFishJson: string,
		lastRenderKey: string,
	}?,
	bucket: {
		model: Model,
		level: number,
		fishLayers: { BasePart },
		billboardBg: Frame,
		billboardLabel: TextLabel,
	}?,
	storageChest: {
		model: Model,
		level: number,
		lidPivot: Model?,
		lidBaseCF: CFrame?,
		promptPart: BasePart,
		prompt: ProximityPrompt,
		billboard: BillboardGui,
		billboardLabel: TextLabel,
		fillGlow: BasePart?,
	}?,
	marketUpgradeProps: Model?,
	marketUpgradeLevel: number,
	cashPile: {
		model: Model,
		stacks: { BasePart },
		billboard: BillboardGui,
		billboardLabel: TextLabel,
	}?,
	berthRing: Part?,
	ownGlowBar: Part?,
	dockTier: number,
	rodRackModel: Model?,
	rodRackKey: string,
	trophyPedestalModel: Model?,
	trophySpinner: Model?,
	trophySpinnerBaseCF: CFrame?,
	trophyKey: string,
	palaceTrophyModel: Model?,
	palaceTrophyFishId: string,
	sideStandModel: Model?,
	displayFishByUid: { [string]: { model: Model, slotIndex: number } },
	usedSlots: { [number]: string },
}

type ActiveNpc = {
	customerId: string,
	plotId: number,
	rigIndex: number,
	rig: Model,
	hrp: BasePart,
	walkTrack: AnimationTrack?,
	idleTrack: AnimationTrack?,
	heldFish: Model?,
	laneOffset: number,
	walkToken: number,
	released: boolean,
}

local PlotController = {}

local visualsRoot: Folder
local plotsById: { [number]: PlotVisuals } = {}
local activeNpcs: { [string]: ActiveNpc } = {}
local rigPoolByIndex: { [number]: { Model } } = {}
local rigsFolder: Folder? = nil

local walkAnimObj: Animation
local idleAnimObj: Animation

local partCacheByPlot: { [Model]: { [string]: BasePart } } = {}

local function getPart(plotModel: Model, name: string): BasePart?
	local cache = partCacheByPlot[plotModel]
	if cache then
		local cached = cache[name]
		if cached and cached.Parent then
			return cached
		end
	else
		cache = {}
		partCacheByPlot[plotModel] = cache
	end
	local found = plotModel:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		cache[name] = found
		return found
	end
	return nil
end

local function getPerfTier(): number
	return PerfConfig.getTier(localPlayer)
end

local function isInCameraFrustum(cam: Camera?, worldPos: Vector3, marginPx: number): boolean
	if not cam then
		return true
	end
	local vpPos, inFront = cam:WorldToViewportPoint(worldPos)
	if not inFront and vpPos.Z > 12 then
		return false
	end
	local vpSize = cam.ViewportSize
	if vpSize.X <= 0 or vpSize.Y <= 0 then
		return true
	end
	-- When behind camera (Z < 0), only allow if very close (large tank partly in view)
	if vpPos.Z < 0 then
		return (cam.CFrame.Position - worldPos).Magnitude < 32
	end
	return vpPos.X >= -marginPx and vpPos.X <= (vpSize.X + marginPx)
		and vpPos.Y >= -marginPx and vpPos.Y <= (vpSize.Y + marginPx)
end

local function stripVfxAndShadows(model: Model)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.CastShadow = false
		elseif desc:IsA("PointLight") or desc:IsA("ParticleEmitter") or desc:IsA("Beam") or desc:IsA("Trail") then
			desc:Destroy()
		end
	end
end

local function weldModelToPrimary(model: Model)
	local primary = model.PrimaryPart
	if not primary then
		return
	end
	primary.Anchored = true
	primary.CanCollide = false
	primary.CanQuery = false
	primary.CanTouch = false
	primary.CastShadow = false
	local inv = primary.CFrame:Inverse()
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= primary then
			desc.Anchored = false
			desc.Massless = true
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.CastShadow = false
			local w = Instance.new("Weld")
			w.Part0 = primary
			w.Part1 = desc
			w.C0 = inv * desc.CFrame
			w.Parent = desc
		end
	end
end

local function isPlotWithinRenderDistance(plotModel: Model): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return true
	end
	local ref = plotModel.PrimaryPart or getPart(plotModel, "MarketCounter")
	if not ref then
		return false
	end
	local tier = getPerfTier()
	local isOwn = (tonumber(plotModel:GetAttribute("OwnerUserId")) or 0) == localPlayer.UserId
	local maxDist = if isOwn then 420 else PerfConfig.getSpec(tier).neighborPlotCullDist
	return (cam.CFrame.Position - ref.Position).Magnitude <= maxDist
end

local function scaleModelAroundPrimary(model: Model, factor: number)
	local primary = model.PrimaryPart
	if not primary then
		return
	end
	local origin = primary.CFrame
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Size *= factor
			local rel = origin:ToObjectSpace(desc.CFrame)
			desc.CFrame = origin * CFrame.new(rel.Position * factor) * (rel - rel.Position)
		end
	end
end

local function clearPlotDynamicProps(pv: PlotVisuals)
	for i, rod in pairs(pv.rods) do
		if rod.model.Parent then
			rod.model:Destroy()
		end
		pv.rods[i] = nil
	end
	table.clear(pv.autoRodIds)
	for i, pr in pairs(pv.autoRodPrompts) do
		if pr.Parent then
			pr:Destroy()
		end
		pv.autoRodPrompts[i] = nil
	end
	if pv.bagMerchantModel then
		pv.bagMerchantModel:Destroy()
		pv.bagMerchantModel = nil
	end
	pv.bagMerchantRig = nil
	pv.bagMerchantPrompt = nil
	pv.bagMerchantBaseCF = nil
	if pv.aquarium then
		for _, sw in ipairs(pv.aquarium.swimmers) do
			if sw.model.Parent then
				sw.model:Destroy()
			end
		end
		pv.aquarium.model:Destroy()
		pv.aquarium = nil
	end
	if pv.bucket then
		pv.bucket.model:Destroy()
		pv.bucket = nil
	end
	if pv.storageChest then
		pv.storageChest.model:Destroy()
		pv.storageChest = nil
	end
	if pv.pierNet then
		if pv.pierNet.model.Parent then
			pv.pierNet.model:Destroy()
		end
		pv.pierNet = nil
	end
	if pv.marketUpgradeProps then
		pv.marketUpgradeProps:Destroy()
		pv.marketUpgradeProps = nil
	end
	pv.marketUpgradeLevel = 0
	if pv.cashPile then
		pv.cashPile.model:Destroy()
		pv.cashPile = nil
	end
	if pv.berthRing then
		pv.berthRing:Destroy()
		pv.berthRing = nil
	end
	if pv.ownGlowBar then
		pv.ownGlowBar:Destroy()
		pv.ownGlowBar = nil
	end
	pv.dockTier = 0
	if pv.rodRackModel then
		pv.rodRackModel:Destroy()
		pv.rodRackModel = nil
	end
	pv.rodRackKey = ""
	if pv.trophyPedestalModel then
		pv.trophyPedestalModel:Destroy()
		pv.trophyPedestalModel = nil
	end
	pv.trophySpinner = nil
	pv.trophySpinnerBaseCF = nil
	pv.trophyKey = ""
	if pv.palaceTrophyModel then
		pv.palaceTrophyModel:Destroy()
		pv.palaceTrophyModel = nil
	end
	pv.palaceTrophyFishId = ""
	if pv.sideStandModel then
		pv.sideStandModel:Destroy()
		pv.sideStandModel = nil
	end
	for uid, info in pairs(pv.displayFishByUid) do
		if info.model.Parent then
			info.model:Destroy()
		end
		pv.displayFishByUid[uid] = nil
	end
	table.clear(pv.usedSlots)
end

local function syncRods(pv: PlotVisuals, rodCount: number, spotRodIds: { [number]: string }, spotRodLevels: { [number]: number }, isOwner: boolean)
	local waterPart = getPart(pv.plotModel, "PlotWater")
	local waterY = if waterPart then (waterPart.Position.Y + waterPart.Size.Y * 0.5) else 0.3

	for i = 1, HarborConfig.AutoRod.maxSpots do
		local shouldExist = i <= rodCount
		local desiredRodId = spotRodIds[i] or "StarterRod"
		local desiredLvl = math.clamp(math.floor(tonumber(spotRodLevels[i]) or 1), 1, RodsConfig.MaxUpgradeLevel)
		local desiredKey = desiredRodId .. "::" .. tostring(desiredLvl)
		local existing = pv.rods[i]
		local changedRod = (pv.autoRodIds[i] ~= desiredKey)

		if existing and (not shouldExist or changedRod) then
			if existing.model.Parent then
				existing.model:Destroy()
			end
			pv.rods[i] = nil
			existing = nil
		end
		if shouldExist and not existing then
			local spot = getPart(pv.plotModel, "RodSpot" .. tostring(i))
			if spot then
				local spotCF = CFrame.new(spot.Position + Vector3.new(0, spot.Size.Y * 0.5, 0))
					* (spot.CFrame - spot.CFrame.Position)
				local built = HarborPropBuilder.buildSpringAutoRod(spotCF, waterY, desiredRodId, desiredLvl)
				built.model.Parent = pv.folder
				pv.rods[i] = built
				pv.autoRodIds[i] = desiredKey
			end
		end

		-- Per-spot [E] Upgrade Auto Rod prompt (owner only, shows exact current rod, level & upgraded speed!)
		local spotPart = getPart(pv.plotModel, "RodSpot" .. tostring(i))
		if shouldExist and isOwner and spotPart then
			local rodInfo = HarborConfig.AutoRod.byRodId[desiredRodId] or HarborConfig.AutoRod.byRodId.StarterRod
			local rodStats = RodsConfig.getRodStats(desiredRodId, desiredLvl)
			local effInterval = math.max(1.2, math.floor(rodInfo.interval * rodStats.biteSpeedMult * 10 + 0.5) / 10)
			local pr = pv.autoRodPrompts[i]
			if not pr or pr.Parent ~= spotPart then
				if pr then
					pr:Destroy()
				end
				pr = Instance.new("ProximityPrompt")
				pr.Name = "UpgradeAutoRodPrompt"
				pr:SetAttribute("SpotIndex", i)
				pr.MaxActivationDistance = 10
				pr.HoldDuration = 0
				pr.RequiresLineOfSight = false
				pr.Style = Enum.ProximityPromptStyle.Custom
				pr.Parent = spotPart
				pv.autoRodPrompts[i] = pr
			end
			local lvlTag = if desiredLvl >= RodsConfig.MaxUpgradeLevel then "★MAX" elseif desiredLvl > 1 then ("Lv." .. tostring(desiredLvl)) else ""
			local labelCore = rodInfo.label:gsub(" Auto Rod", "")
			pr.ObjectText = string.format("Auto Rod #%d • %s%s (%.1fs)", i, labelCore, if lvlTag ~= "" then (" " .. lvlTag) else "", effInterval)
			pr.ActionText = "Assign Rod"
			pr.Enabled = true
		elseif pv.autoRodPrompts[i] then
			pv.autoRodPrompts[i]:Destroy()
			pv.autoRodPrompts[i] = nil
		end
	end
end

local function attachBagMerchantRig(container: Model, npcCF: CFrame)
	if container:FindFirstChild("MerchantRig") then
		return
	end
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	local rigs = if folder then folder:FindFirstChild("CustomerRigs") else nil
	local tpl = if rigs then (rigs:FindFirstChild("Rig_3") or rigs:GetChildren()[1]) else nil
	if not (tpl and tpl:IsA("Model")) then
		return
	end
	local npc = tpl:Clone()
	npc.Name = "MerchantRig"
	for _, d in ipairs(npc:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		end
	end
	npc:PivotTo(npcCF * CFrame.new(0, 3.0, 0))
	-- Colorful brick backpack on the merchant's back!
	local torso = npc:FindFirstChild("UpperTorso") or npc:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		local pack = Instance.new("Part")
		pack.Name = "MerchantBackpack"
		pack.Size = Vector3.new(1.5, 1.8, 0.85)
		pack.Color = Color3.fromRGB(246, 158, 36)
		pack.Material = Enum.Material.SmoothPlastic
		pack.Anchored = true
		pack.CanCollide = false
		pack.CanQuery = false
		pack.CanTouch = false
		pack.CastShadow = false
		pack.CFrame = torso.CFrame * CFrame.new(0, 0.05, 0.8)
		pack.Parent = npc
	end
	npc.Parent = container
end

local function syncBagMerchant(pv: PlotVisuals, isOwner: boolean)
	local counter = getPart(pv.plotModel, "MarketCounter")
	if not counter then
		return
	end
	-- Exact front sand corner right beside the plot Nameplate sign (~36.8 studs away from Market Stall!), facing diagonally into the plot!
	local npcCF = counter.CFrame * CFrame.new(-36.5, -1.65, 4.8) * CFrame.Angles(0, math.rad(-32), 0)
	pv.bagMerchantBaseCF = npcCF
	if not pv.bagMerchantModel or not pv.bagMerchantModel.Parent then
		local container = Instance.new("Model")
		container.Name = "BagMerchantNpc"

		local stand = HarborPropBuilder.buildBagMerchantStand(npcCF)
		stand.model.Parent = container

		attachBagMerchantRig(container, npcCF)

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BagMerchantPrompt"
		prompt.ObjectText = "Harbor Quartermaster"
		prompt.ActionText = "Open Supply"
		prompt.MaxActivationDistance = 15
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Enabled = isOwner
		prompt.Parent = stand.promptPart

		container.Parent = pv.folder
		pv.bagMerchantModel = container
		local rig = container:FindFirstChild("MerchantRig")
		pv.bagMerchantRig = if rig and rig:IsA("Model") then rig else nil
		pv.bagMerchantPrompt = prompt
	else
		attachBagMerchantRig(pv.bagMerchantModel, npcCF)
		if not pv.bagMerchantRig or not pv.bagMerchantRig.Parent then
			local rig = pv.bagMerchantModel:FindFirstChild("MerchantRig")
			pv.bagMerchantRig = if rig and rig:IsA("Model") then rig else nil
		end
	end
	if pv.bagMerchantPrompt then
		pv.bagMerchantPrompt.Enabled = isOwner
	end
end

local function syncAquarium(pv: PlotVisuals, level: number, count: number, capacity: number, bonusPct: number, fishJson: string, isOwner: boolean)
	local counter = getPart(pv.plotModel, "MarketCounter")
	if not counter then
		return
	end
	local lvl = math.clamp(math.floor(level or 1), 1, 4)

	-- Rebuild 3D Aquarium tank when upgraded to a new visual tier!
	if pv.aquarium and pv.aquarium.level ~= lvl then
		for _, sw in ipairs(pv.aquarium.swimmers) do
			if sw.model.Parent then
				sw.model:Destroy()
			end
		end
		pv.aquarium.model:Destroy()
		pv.aquarium = nil
	end

	if not pv.aquarium then
		-- Horizontally widened tank: west edge pinned clear of Bucket; grows east over water (with pier deck on Lv.2-4)
		local tankCF = HarborConfig.Aquarium.getTankCFrame(counter.CFrame, lvl)
		local built = HarborPropBuilder.buildAquariumTank(tankCF, lvl)
		built.model.Parent = pv.folder

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AquariumPrompt"
		prompt.ObjectText = "Fish Aquarium"
		prompt.ActionText = "Open Tank"
		prompt.MaxActivationDistance = 18
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Enabled = isOwner
		prompt.Parent = built.promptPart

		pv.aquarium = {
			model = built.model,
			level = lvl,
			prompt = prompt,
			waterCenterCF = built.waterCenterCF,
			swimBounds = built.swimBounds,
			interior = built.interior,
			signLabel = built.signLabel,
			glassWalls = built.glassWalls or {},
			tankEmitters = built.tankEmitters or {},
			swimmers = {},
			lastFishJson = "",
			lastRenderKey = "",
		}
	end

	local aq = pv.aquarium
	if not aq then
		return
	end
	aq.prompt.Enabled = isOwner
	local bonusStr = if bonusPct > 0 then string.format(" • +%d%% Market", bonusPct) else ""
	aq.signLabel.Text = string.format("🐠 AQUARIUM Lv.%d (%d/%d)%s", lvl, count, capacity, bonusStr)

	local perfTier = getPerfTier()
	local perfSpec = PerfConfig.getSpec(perfTier)
	local useGlass = if isOwner then perfSpec.ownGlass else perfSpec.neighborGlass
	local wantGlassMat = if useGlass then Enum.Material.Glass else Enum.Material.SmoothPlastic
	for _, gw in ipairs(aq.glassWalls) do
		if gw.Parent and gw.Material ~= wantGlassMat then
			gw.Material = wantGlassMat
		end
	end
	for _, em in ipairs(aq.tankEmitters) do
		if em.Parent then
			em.Enabled = (perfTier < 2) and (isOwner or perfTier == 0)
		end
	end

	local maxSwimmers = if isOwner then perfSpec.ownSwimmers else perfSpec.neighborSwimmers
	local renderKey = string.format("%s|%d|%s", fishJson, maxSwimmers, tostring(isOwner))

	-- Rebuild animated swimming 3D fish models whenever stored fish list or neighbor cap changes
	if aq.lastRenderKey ~= renderKey then
		aq.lastFishJson = fishJson
		aq.lastRenderKey = renderKey
		for _, sw in ipairs(aq.swimmers) do
			if sw.model.Parent then
				sw.model:Destroy()
			end
		end
		table.clear(aq.swimmers)

		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, fishJson)
		if ok and type(decoded) == "table" then
			local bounds = aq.swimBounds
			local interior = aq.interior
			local limitCount = math.min(#decoded, maxSwimmers)
			for idx = 1, limitCount do
				local item = decoded[idx]
				if type(item) == "table" and type(item.fishId) == "string" then
					local fishModel = BrickFishBuilder.build(item.fishId, item.mutation)
					local _, baseSize = fishModel:GetBoundingBox()
					-- Bold, upscaled Aquarium showcase scale (~35-45% larger!) + Giant fit-to-tank showcase scaling!
					local rarityBoost = if item.rarity == "Mythic" then 0.24 elseif item.rarity == "Legendary" then 0.16 elseif item.rarity == "Epic" then 0.09 elseif item.rarity == "Rare" then 0.04 else 0
					local normalScale = math.clamp(1.08 + math.sqrt(tonumber(item.weight) or 1) * 0.12 + rarityBoost, 1.08, 1.95)
					local giantTier = SizeTiers.classify(item.fishId, tonumber(item.weight))
					local wantScale = normalScale
					if giantTier then
						local ratio = SizeTiers.ratio(item.fishId, tonumber(item.weight)) or 1
						local vis = SizeTiers.visualScale(ratio, "aquarium")
						-- Clear tier progression above normal fish: Colossal (~2.0..2.1) < Titanic (~2.2..2.4) < Unbelievable (~2.5..2.6)
						wantScale = math.max(normalScale, 1.85 + (vis - 1.0) * 0.47)
					end
					local scaleFactor = HarborConfig.Aquarium.computeSwimmerFitScale(baseSize, wantScale, interior)
					scaleModelAroundPrimary(fishModel, scaleFactor)
					local scaledLen = math.max(baseSize.X, baseSize.Z) * scaleFactor
					local scaledWid = math.min(baseSize.X, baseSize.Z) * scaleFactor
					local scaledHgt = baseSize.Y * scaleFactor
					-- Strip shadow casting & heavy PointLights on Aquarium swimmers + collect VFX emitters/beams for distance LOD!
					local vfxEmitters: { ParticleEmitter } = {}
					local vfxBeams: { Beam } = {}
					local hasBokeh = false
					for _, desc in ipairs(fishModel:GetDescendants()) do
						if desc:IsA("BasePart") then
							desc.CastShadow = false
						elseif desc:IsA("PointLight") then
							desc:Destroy()
						elseif desc:IsA("ParticleEmitter") then
							if desc.Name == "TierBokehStardust" then
								hasBokeh = true
							end
							table.insert(vfxEmitters, desc)
						elseif desc:IsA("Beam") then
							table.insert(vfxBeams, desc)
						end
					end
					local swimRig = VoxelFishEngine.rigForFastSwimming(fishModel)
					-- Luminous shimmer trail on Rare+ / mutated / Giant trophy swimmers (skip duplicate emitter if TierBokehStardust already exists!)
					if (not hasBokeh) and (giantTier ~= nil or item.rarity == "Rare" or item.rarity == "Epic" or item.rarity == "Legendary" or item.rarity == "Mythic" or item.mutation) and fishModel.PrimaryPart then
						local isTop = (giantTier ~= nil or item.rarity == "Legendary" or item.rarity == "Mythic")
						local sp = Instance.new("ParticleEmitter")
						sp.Color = if item.rarity == "Mythic"
							then ColorSequence.new({
								ColorSequenceKeypoint.new(0, Color3.fromRGB(96, 240, 255)),
								ColorSequenceKeypoint.new(0.5, Color3.fromRGB(224, 134, 255)),
								ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 224, 92)),
							})
							elseif giantTier then ColorSequence.new(giantTier.color, Color3.fromRGB(255, 248, 196))
							else ColorSequence.new(Color3.fromRGB(255, 240, 146), Color3.fromRGB(134, 242, 255))
						local sizeMult = math.clamp(scaleFactor / 1.5, 1.0, 2.0)
						sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, (if isTop then 0.34 else 0.24) * sizeMult), NumberSequenceKeypoint.new(1, 0) })
						sp.Lifetime = NumberRange.new(0.5, 0.95)
						sp.Rate = if giantTier then 10 elseif isTop then 8 else 5
						sp.Speed = NumberRange.new(0.25, 0.75)
						sp.LightEmission = 0.85
						sp.Parent = fishModel.PrimaryPart
						table.insert(vfxEmitters, sp)
					end
					fishModel.Parent = pv.folder

					local swimStyle = tostring(fishModel:GetAttribute("SwimStyle") or "Wiggle")
					-- Collision-free spaced vertical & depth swim lanes so upscaled/giant fish never clip through glass or overlap!
					local totalSwimmers = math.max(1, limitCount)
					local frac = if totalSwimmers == 1 then 0.5 else ((idx - 1) / (totalSwimmers - 1))
					local baseSpeed = (0.50 + (idx % 4) * 0.10) * (if giantTier then 0.72 else 1.0)
					local yFrac = -0.66 + frac * 1.32
					if swimStyle == "FlatGlide" then
						baseSpeed *= 0.72
						yFrac = -0.72 + frac * 0.28 -- flatfish hug the lower sandy tank floor!
					elseif swimStyle == "PuffBob" then
						baseSpeed *= 0.78
					elseif swimStyle == "Dart" then
						baseSpeed *= 1.22
					end
					-- Per-fish interior clearance so long/tall giants stay cleanly inside all 4 glass walls & roof/sand
					local maxHalfY = math.max(0.2, interior.Y * 0.5 - scaledHgt * 0.55 - 0.35)
					local yScale = math.min(1.0, maxHalfY / math.max(0.1, bounds.Y))
					yFrac *= yScale

					local laneXFrac = if giantTier then 0.86 else (0.58 + ((idx * 17) % 30) / 100)
					local maxRx = math.max(0.8, interior.X * 0.5 - scaledLen * 0.60)
					local rx = math.min(maxRx, math.max(1.2, bounds.X * laneXFrac))

					local laneDepthFrac = 0.34 + ((idx % 3) * 0.24)
					local maxRz = math.max(0.6, (interior.Z * 0.5 - scaledWid * 0.55) * 2.0)
					local rz = math.min(maxRz, math.max(0.8, bounds.Z * laneDepthFrac))

					-- Evenly spread starting phases across 2*pi so swimmers cruise across the full 36-stud glass instead of clumping
					local startPhase = ((idx - 1) / totalSwimmers) * math.pi * 2

					table.insert(aq.swimmers, {
						uid = tostring(item.uid or idx),
						model = fishModel,
						swimRig = swimRig,
						vfxEmitters = vfxEmitters,
						vfxBeams = vfxBeams,
						vfxMode = -1,
						swimStyle = swimStyle,
						phase = startPhase,
						speed = baseSpeed,
						yFrac = yFrac,
						rx = rx,
						rz = rz,
					})
				end
			end
		end
	end
end

local function syncBucket(pv: PlotVisuals, count: number, capacity: number, bucketLevel: number)
	if pv.bucket and pv.bucket.level ~= bucketLevel then
		pv.bucket.model:Destroy()
		pv.bucket = nil
	end

	if not pv.bucket then
		local pad = getPart(pv.plotModel, "BucketPad")
		if not pad then
			return
		end
		local padCF = pad.CFrame * CFrame.new(0, pad.Size.Y * 0.5, 0)
		local built = HarborPropBuilder.buildBucket(padCF, bucketLevel)
		built.model.Parent = pv.folder
		pv.bucket = built
	end

	local b = pv.bucket
	if not b then
		return
	end

	local cap = math.max(1, capacity)
	local ratio = math.clamp(count / cap, 0, 1)
	local visibleLayers = if count <= 0 then 0 else math.clamp(math.ceil(ratio * #b.fishLayers), 1, #b.fishLayers)

	for i, layerPart in ipairs(b.fishLayers) do
		layerPart.Transparency = if i <= visibleLayers then 0 else 1
	end

	if count >= cap then
		b.billboardBg.BackgroundColor3 = Palette.Colors.DangerAlert
		b.billboardLabel.Text = string.format("FULL!\n%d / %d", count, cap)
	else
		b.billboardBg.BackgroundColor3 = Palette.Colors.Water
		b.billboardLabel.Text = string.format("BUCKET\n%d / %d", count, cap)
	end
end

local function syncStorageChest(pv: PlotVisuals, chestLevel: number, count: number, capacity: number, isOwner: boolean)
	local safeLvl = math.clamp(math.floor(chestLevel or 0), 0, #HarborConfig.Chest.levels)
	local counter = getPart(pv.plotModel, "MarketCounter")
	if not counter then
		return
	end

	if pv.storageChest and (pv.storageChest.level ~= safeLvl or not pv.storageChest.model.Parent) then
		pv.storageChest.model:Destroy()
		pv.storageChest = nil
	end

	if not pv.storageChest then
		local chestCF = HarborConfig.Chest.getChestCFrame(counter.CFrame)
		local built = HarborPropBuilder.buildStorageChest(chestCF, safeLvl)
		built.model.Parent = pv.folder

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ChestPrompt"
		prompt.ObjectText = if safeLvl <= 0 then "Storage Chest Pad" else "Storage Chest"
		prompt.ActionText = if safeLvl <= 0 then "Buy Chest" else "Open Chest"
		prompt.MaxActivationDistance = 15
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Enabled = isOwner
		prompt.Parent = built.promptPart

		pv.storageChest = {
			model = built.model,
			level = safeLvl,
			lidPivot = built.lidPivot,
			lidBaseCF = built.lidBaseCF,
			promptPart = built.promptPart,
			prompt = prompt,
			billboard = built.billboard,
			billboardLabel = built.billboardLabel,
			fillGlow = built.fillGlow,
		}
	end

	local sc = pv.storageChest
	if not sc then
		return
	end
	sc.prompt.Enabled = isOwner
	sc.billboard.Enabled = isOwner
	if safeLvl <= 0 then
		local lv1 = HarborConfig.Chest.levels[1]
		sc.billboardLabel.Text = string.format("📦 BUY CHEST (%s)", Format.money(if lv1 then lv1.price else 2500))
	else
		local cap = math.max(1, capacity)
		sc.billboardLabel.Text = if count >= cap
			then string.format("📦 FULL! %d/%d", count, cap)
			else string.format("📦 CHEST %d/%d", count, cap)
		if sc.fillGlow and sc.fillGlow.Parent then
			sc.fillGlow.Transparency = if count > 0 then 0.35 else 0.88
		end
	end
end

local function animatePlotChestArrival(plotId: number, movedCount: number)
	local pv = plotsById[plotId]
	if not pv or not pv.storageChest or not isPlotWithinRenderDistance(pv.plotModel) then
		return
	end
	local sc = pv.storageChest
	if sc.fillGlow and sc.fillGlow.Parent then
		sc.fillGlow.Transparency = 0.05
	end
	local anchorPos = sc.promptPart.Position
	EffectsController.spawnFloatingText(
		anchorPos + Vector3.new(0, 2.6, 0),
		string.format("👻 +%d Fish Delivered!", movedCount),
		Color3.fromRGB(112, 242, 255)
	)
	if sc.lidPivot and sc.lidBaseCF and sc.lidPivot.Parent then
		local pivot = sc.lidPivot
		local baseCF = sc.lidBaseCF
		task.spawn(function()
			local dur = 0.65
			local startAt = os.clock()
			while true do
				local a = math.clamp((os.clock() - startAt) / dur, 0, 1)
				if not pivot.Parent then
					break
				end
				-- Smooth bounce-open then close lid!
				local openRad = math.sin(a * math.pi) * math.rad(-44)
				pivot:PivotTo(baseCF * CFrame.Angles(openRad, 0, 0))
				if a >= 1 then
					pivot:PivotTo(baseCF)
					break
				end
				RunService.RenderStepped:Wait()
			end
			if sc.fillGlow and sc.fillGlow.Parent then
				sc.fillGlow.Transparency = 0.35
			end
		end)
	end
end

-- Hide legacy boxy base stall visuals (MarketCounter stays invisible collider + StockMarketPrompt anchor!)
local function hideLegacyBaseStallParts(plotModel: Model)
	for _, desc in ipairs(plotModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			local n = desc.Name
			if n == "MarketCounter" then
				desc.Transparency = 1
				desc.CastShadow = false
			elseif string.sub(n, 1, 9) == "StallPost" or string.sub(n, 1, 7) == "Awning_" then
				desc.Transparency = 1
				desc.CanCollide = false
				desc.CanQuery = false
				desc.CastShadow = false
			end
		elseif desc:IsA("Model") and desc.Name == "MV_PlotStallTrim" then
			for _, sub in ipairs(desc:GetDescendants()) do
				if sub:IsA("BasePart") then
					sub.Transparency = 1
					sub.CanCollide = false
					sub.CanQuery = false
					sub.CastShadow = false
				elseif sub:IsA("Light") then
					sub.Enabled = false
				end
			end
		end
	end
end

-- Interactive 3F Sky Telescope Forecast (Night-Tide timer, +50% Market Demand Fish & Nearest Deep-Sea Hotspot bearing!)
local function formatCompassBearing(delta: Vector3): string
	local ang = math.deg(math.atan2(delta.X, -delta.Z)) -- 0 = North (-Z), 90 = East (+X)
	if ang < 0 then ang += 360 end
	local dirs = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
	local idx = (math.floor((ang + 22.5) / 45) % 8) + 1
	return dirs[idx]
end

local function wireSkyTelescopePrompt(stallModel: Model)
	for _, desc in ipairs(stallModel:GetDescendants()) do
		if desc:IsA("BasePart") and CollectionService:HasTag(desc, "PalaceSkyTelescope") then
			if desc:FindFirstChild("SkyScoutPrompt") then
				continue
			end
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "SkyScoutPrompt"
			prompt.ActionText = "Scout Seas"
			prompt.ObjectText = "3F Sky Telescope"
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 11
			prompt.HoldDuration = 0
			prompt.RequiresLineOfSight = false
			prompt.Parent = desc

			prompt.Triggered:Connect(function()
				EffectsController.playSound("RareHarmonic")
				local isNight = workspace:GetAttribute("IsNightTide") == true
				local remSec = math.max(0, math.floor(tonumber(workspace:GetAttribute("NightTideRemaining")) or 0))
				local cycleTxt = if isNight
					then string.format("🌙 Night Tide LIVE (%dm %02ds left!)", math.floor(remSec / 60), remSec % 60)
					else string.format("☀ Night Tide in %dm %02ds", math.floor(remSec / 60), remSec % 60)

				local demandId = tostring(workspace:GetAttribute("InDemandFishId") or "")
				local dInfo = FishConfig.ById[demandId]
				local demandTxt = if dInfo then ("🔥 +50% Demand: " .. dInfo.displayName) else ""

				local hotspotTxt = "🌟 Deep-Sea Hotspots: Scanning..."
				local rawHotspots = workspace:GetAttribute("DeepOceanHotspotsJson")
				if type(rawHotspots) == "string" and rawHotspots ~= "" then
					local ok, arr = pcall(HttpService.JSONDecode, HttpService, rawHotspots)
					if ok and type(arr) == "table" and #arr > 0 then
						local bestDist = math.huge
						local bestDelta = Vector3.zero
						local originPos = desc.Position
						for _, pt in ipairs(arr) do
							if type(pt) == "table" and pt.x and pt.z then
								local d = Vector3.new(pt.x - originPos.X, 0, pt.z - originPos.Z)
								local m = d.Magnitude
								if m < bestDist then
									bestDist = m
									bestDelta = d
								end
							end
						end
						if bestDist < math.huge then
							hotspotTxt = string.format("🌟 Nearest Deep Hotspot: %s • %dm", formatCompassBearing(bestDelta), math.floor(bestDist))
						end
					end
				end

				local msg = string.format("🔭 %s  |  %s  |  %s", cycleTxt, hotspotTxt, demandTxt)
				ToastQueue.push({
					text = msg,
					color = Color3.fromRGB(112, 238, 255),
					duration = 5.0,
					channel = "Center",
					priority = "High",
					mergeKey = "SkyTelescopeScout",
				})
			end)
		end
	end
end

-- Mounts a hovering, slowly spinning 3D Trophy Fish Figurine atop Lv.9 & Lv.10's 3rd-Floor Palace Trophy Pedestal!
local function syncPalaceTrophy(pv: PlotVisuals)
	local stall = pv.marketUpgradeProps
	local anchor = if stall and stall.Parent then stall:FindFirstChild("PalaceTrophyAnchor", true) else nil
	if not (anchor and anchor:IsA("BasePart")) then
		if pv.palaceTrophyModel then
			pv.palaceTrophyModel:Destroy()
			pv.palaceTrophyModel = nil
		end
		pv.palaceTrophyFishId = ""
		return
	end

	local rawId = tostring(pv.plotModel:GetAttribute("TrophyFishId") or "")
	local fishId = if rawId ~= "" and FishConfig.ById[rawId]
		then rawId
		elseif pv.marketUpgradeLevel >= 10 then "CelestialWhale"
		else "PoseidonsTridentFish"

	if pv.palaceTrophyFishId == fishId and pv.palaceTrophyModel and pv.palaceTrophyModel.Parent then
		return
	end
	if pv.palaceTrophyModel then
		pv.palaceTrophyModel:Destroy()
		pv.palaceTrophyModel = nil
	end
	pv.palaceTrophyFishId = fishId

	local model = BrickFishBuilder.build(fishId)
	local ext = model:GetExtentsSize()
	local maxDim = math.max(0.5, ext.X, ext.Y, ext.Z)
	local targetSpan = if fishId == "CelestialWhale" then 5.2 else 3.8
	scaleModelAroundPrimary(model, math.clamp(targetSpan / maxDim, 0.28, 1.35))
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
	model:PivotTo(anchor.CFrame)
	model:SetAttribute("BobAmp", 0.28)
	model:SetAttribute("BobSpeed", 2.0)
	model:SetAttribute("SpinSpeed", 0.85)
	model.Parent = pv.folder
	CollectionService:AddTag(model, "StallFloatBob")
	pv.palaceTrophyModel = model
end

local function syncMarketUpgrades(pv: PlotVisuals, customerLevel: number)
	local maxLvl = #HarborConfig.Market.customerLevels
	local safeLvl = math.clamp(math.floor(customerLevel or 1), 1, maxLvl)
	local counter = getPart(pv.plotModel, "MarketCounter")
	if counter then
		hideLegacyBaseStallParts(pv.plotModel)
	end
	if pv.marketUpgradeLevel == safeLvl and pv.marketUpgradeProps and pv.marketUpgradeProps.Parent then
		syncPalaceTrophy(pv)
		return
	end
	if pv.marketUpgradeProps then
		pv.marketUpgradeProps:Destroy()
		pv.marketUpgradeProps = nil
	end
	if pv.palaceTrophyModel then
		pv.palaceTrophyModel:Destroy()
		pv.palaceTrophyModel = nil
	end
	pv.palaceTrophyFishId = ""
	if not counter then
		-- Wait until MarketCounter streams in; DescendantAdded will re-invoke syncMarketUpgrades!
		pv.marketUpgradeLevel = 0
		return
	end
	pv.marketUpgradeLevel = safeLvl
	local built = HarborPropBuilder.buildMarketUpgrades(counter.CFrame, safeLvl)
	if built then
		built.Parent = pv.folder
		pv.marketUpgradeProps = built
		wireSkyTelescopePrompt(built)
		syncPalaceTrophy(pv)
	end
	-- Re-snap any already-displayed stocked fish models onto this tier's exact scaled crushed-ice bed!
	for _, info in pairs(pv.displayFishByUid) do
		if info.model and info.model.Parent then
			info.model:PivotTo(MarketStallBuilder.getDisplaySlotCFrame(counter.CFrame, safeLvl, info.slotIndex))
		end
	end
end

local function syncCashPile(pv: PlotVisuals, cash: number)
	local reg = getPart(pv.plotModel, "CashRegister")
	if not reg then
		return
	end
	local regTopCF = reg.CFrame * CFrame.new(0, reg.Size.Y * 0.5, 0)
	if not pv.cashPile then
		local built = HarborPropBuilder.buildCashPile(regTopCF)
		built.model.Parent = pv.folder
		pv.cashPile = built
	else
		-- Keep client cash pile + CASHOUT billboard locked flush atop CashRegister whenever tier upgrades move or rotate it!
		local primary = pv.cashPile.model.PrimaryPart
		local targetPivotCF = regTopCF * CFrame.new(0, 0.2, 0)
		if primary and ((primary.Position - targetPivotCF.Position).Magnitude > 0.05 or primary.CFrame.LookVector:Dot(targetPivotCF.LookVector) < 0.999) then
			pv.cashPile.model:PivotTo(targetPivotCF)
		end
	end

	local cp = pv.cashPile
	if not cp then
		return
	end

	local thresholds = { 1, 50, 150, 400, 1000, 2500 }
	for i, stack in ipairs(cp.stacks) do
		stack.Transparency = if cash >= thresholds[i] then 0 else 1
	end

	cp.billboard.Enabled = cash > 0
	if cash > 0 then
		cp.billboardLabel.Text = "CASHOUT\n" .. Format.money(cash)
	end
end

local function syncStockDisplay(pv: PlotVisuals, stockJson: string, isOwner: boolean?)
	local ok, list = pcall(HttpService.JSONDecode, HttpService, stockJson)
	if not ok or type(list) ~= "table" then
		list = {}
	end

	local tier = getPerfTier()
	local perfSpec = PerfConfig.getSpec(tier)
	local maxCount = math.min(#list, if isOwner == true then perfSpec.ownDisplayFish else perfSpec.neighborDisplayFish)

	local desiredByUid: { [string]: any } = {}
	for idx = 1, maxCount do
		local item = list[idx]
		if type(item) == "table" and type(item.uid) == "string" then
			desiredByUid[item.uid] = item
		end
	end

	-- Remove fish no longer on counter
	for uid, info in pairs(pv.displayFishByUid) do
		if not desiredByUid[uid] then
			if info.model.Parent then
				info.model:Destroy()
			end
			if pv.usedSlots[info.slotIndex] == uid then
				pv.usedSlots[info.slotIndex] = nil
			end
			pv.displayFishByUid[uid] = nil
		end
	end

	-- Add newly stocked fish into free display slots (1..12)
	local counter = getPart(pv.plotModel, "MarketCounter")
	if not counter then
		return
	end

	for idx = 1, maxCount do
		local item = list[idx]
		if type(item) == "table" and type(item.uid) == "string" and not pv.displayFishByUid[item.uid] then
			local freeSlot: number? = nil
			for s = 1, HarborConfig.Market.maxDisplayModels do
				if not pv.usedSlots[s] then
					freeSlot = s
					break
				end
			end
			if not freeSlot then
				break
			end

			local stallLvl = math.max(1, pv.marketUpgradeLevel > 0 and pv.marketUpgradeLevel or (tonumber(pv.plotModel:GetAttribute("CustomerLevel")) or 1))
			local targetCF = MarketStallBuilder.getDisplaySlotCFrame(counter.CFrame, stallLvl, freeSlot)

			local fishModel = BrickFishBuilder.build(item.fishId, item.mutation)
			scaleModelAroundPrimary(fishModel, 0.48)
			stripVfxAndShadows(fishModel)
			fishModel:PivotTo(targetCF)
			fishModel.Parent = pv.folder

			pv.usedSlots[freeSlot] = item.uid
			pv.displayFishByUid[item.uid] = {
				model = fishModel,
				slotIndex = freeSlot,
			}
		end
	end
end

local function syncDockVisualTier(pv: PlotVisuals, autoRods: number, bucketLevel: number)
	-- Evolve pier planks & caps visually as harbor progresses: Tier 1 Wood -> Tier 2 Stone -> Tier 3 Golden Brick!
	local tier = 1
	if autoRods >= 3 and bucketLevel >= 3 then
		tier = 3
	elseif autoRods >= 2 or bucketLevel >= 2 then
		tier = 2
	end
	if pv.dockTier == tier then
		return
	end
	pv.dockTier = tier

	local plankColor = if tier == 3 then Color3.fromRGB(246, 206, 86) elseif tier == 2 then Color3.fromRGB(192, 198, 208) else Color3.fromRGB(204, 134, 72)
	local capColor = if tier == 3 then Color3.fromRGB(255, 224, 72) elseif tier == 2 then Color3.fromRGB(118, 134, 158) else Color3.fromRGB(154, 96, 48)
	local plankMat = if tier == 3 then Enum.Material.Metal elseif tier == 2 then Enum.Material.Cobblestone else Enum.Material.WoodPlanks

	local styledPlanks = 0
	for _, child in ipairs(pv.plotModel:GetChildren()) do
		if child:IsA("BasePart") then
			if string.sub(child.Name, 1, 10) == "PierPlank_" then
				child.Color = plankColor
				child.Material = plankMat
				styledPlanks += 1
			elseif string.sub(child.Name, 1, 8) == "PierCap_" then
				child.Color = capColor
				child.Material = if tier == 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
	if styledPlanks == 0 then
		pv.dockTier = 0
	end
end

local function syncOwnerMarkers(pv: PlotVisuals, isOwner: boolean)
	-- Owner-only glowing entrance strip on PlotNumberTile
	if isOwner then
		local tile = getPart(pv.plotModel, "PlotNumberTile")
		if tile then
			tile.Color = Color3.fromRGB(56, 204, 104)
			if not pv.ownGlowBar then
				local bar = Instance.new("Part")
				bar.Name = "OwnPlotGlow"
				bar.Size = Vector3.new(6.4, 0.14, 4.8)
				bar.CFrame = tile.CFrame * CFrame.new(0, -0.04, 0)
				bar.Color = Color3.fromRGB(82, 246, 138)
				bar.Material = Enum.Material.Neon
				bar.Transparency = 0.35
				bar.Anchored = true
				bar.CanCollide = false
				bar.CanQuery = false
				bar.Parent = pv.folder
				pv.ownGlowBar = bar
			end
		end
	else
		local tile = getPart(pv.plotModel, "PlotNumberTile")
		if tile then
			tile.Color = Color3.fromRGB(52, 138, 224)
		end
		if pv.ownGlowBar then
			pv.ownGlowBar:Destroy()
			pv.ownGlowBar = nil
		end
	end

	-- Owner-only floating Boat Berth ring on the water (only shown once player owns a boat!)
	local st = State.get()
	local hasBoat = st and st.equippedBoat ~= nil
	if isOwner and hasBoat then
		local berth = getPart(pv.plotModel, "BoatBerth")
		if berth and not pv.berthRing then
			local ring = Instance.new("Part")
			ring.Name = "OwnerBoatBerthRing"
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(0.22, 13.5, 13.5)
			ring.CFrame = CFrame.new(berth.Position.X, 0.36, berth.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
			ring.Color = Color3.fromRGB(82, 238, 255)
			ring.Material = Enum.Material.Neon
			ring.Transparency = 0.45
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.Parent = pv.folder
			pv.berthRing = ring
		end
	elseif pv.berthRing then
		pv.berthRing:Destroy()
		pv.berthRing = nil
	end
end

local function refreshPlotVisuals(pv: PlotVisuals)
	local ownerId = tonumber(pv.plotModel:GetAttribute("OwnerUserId")) or 0
	local isOwner = (ownerId ~= 0 and ownerId == localPlayer.UserId)

	-- Only enable owner interaction prompts & interior billboards on the local player's own plot
	for _, desc in ipairs(pv.plotModel:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			desc.Enabled = isOwner
		end
	end

	-- Nameplate billboard: hidden when unclaimed, compact close-range owner tag when claimed
	local nameplate = getPart(pv.plotModel, "Nameplate")
	if nameplate then
		local npGui = nameplate:FindFirstChild("SignGui")
		if npGui and npGui:IsA("BillboardGui") then
			npGui.Enabled = (ownerId ~= 0)
			npGui.MaxDistance = 30
		end
	end

	-- MarketCounter sign: only visible on own plot when close (hides clutter on other players' plots!)
	local counter = getPart(pv.plotModel, "MarketCounter")
	if counter then
		local mcGui = counter:FindFirstChild("SignGui")
		if mcGui and mcGui:IsA("BillboardGui") then
			mcGui.Enabled = isOwner
			mcGui.MaxDistance = 26
		end
	end

	if ownerId == 0 then
		clearPlotDynamicProps(pv)
		syncMarketUpgrades(pv, 1)
		syncOwnerMarkers(pv, false)
		return
	end

	-- Side-space decorative figurines & themed display stands (strictly outside Patch 1.1 Trade Stall zone (+34.5, -1.65, +8.2)!)
	if counter then
		local topRodsJson = tostring(pv.plotModel:GetAttribute("TopOwnedRodsJson") or "[]")
		if pv.rodRackKey ~= topRodsJson or not pv.rodRackModel or not pv.rodRackModel.Parent then
			if pv.rodRackModel then
				pv.rodRackModel:Destroy()
				pv.rodRackModel = nil
			end
			pv.rodRackKey = topRodsJson
			local okR, decodedRods = pcall(HttpService.JSONDecode, HttpService, topRodsJson)
			local rodList = if okR and type(decodedRods) == "table" then decodedRods else {}
			local rackCF = counter.CFrame * CFrame.new(-34.5, -1.65, -9.5) * CFrame.Angles(0, math.rad(18), 0)
			local rack = HarborPropBuilder.buildPlotRodRack(rackCF, rodList)
			rack.Parent = pv.folder
			pv.rodRackModel = rack
		end

		local ownerLvl = math.max(1, math.floor(tonumber(pv.plotModel:GetAttribute("OwnerLevel")) or 1))
		local trophyFishId = tostring(pv.plotModel:GetAttribute("TrophyFishId") or "")
		local trophyTier = if ownerLvl >= 22 or trophyFishId == "CelestialWhale" or trophyFishId == "PoseidonsTridentFish" or trophyFishId == "SunburstMarlin" or trophyFishId == "GoldenReefShark" or trophyFishId == "HarborKingKoi" or trophyFishId == "PrismaticLeviathan"
			then 3
			elseif ownerLvl >= 10 then 2
			else 1
		local tKey = string.format("%d::%s", trophyTier, trophyFishId)
		if pv.trophyKey ~= tKey or not pv.trophyPedestalModel or not pv.trophyPedestalModel.Parent then
			if pv.trophyPedestalModel then
				pv.trophyPedestalModel:Destroy()
				pv.trophyPedestalModel = nil
			end
			pv.trophySpinner = nil
			pv.trophySpinnerBaseCF = nil
			pv.trophyKey = tKey
			local pedCF = counter.CFrame * CFrame.new(-35.0, -1.65, -25.0) * CFrame.Angles(0, math.rad(28), 0)
			local builtTrophy = HarborPropBuilder.buildPlotTrophyFigurine(pedCF, trophyTier, if trophyFishId ~= "" then trophyFishId else nil)
			builtTrophy.model.Parent = pv.folder
			pv.trophyPedestalModel = builtTrophy.model
			pv.trophySpinner = builtTrophy.spinnerModel
			pv.trophySpinnerBaseCF = builtTrophy.spinnerBaseCF
			if pv.trophySpinner then
				stripVfxAndShadows(pv.trophySpinner)
				weldModelToPrimary(pv.trophySpinner)
			end
		end

		if not pv.sideStandModel or not pv.sideStandModel.Parent then
			local standCF = counter.CFrame * CFrame.new(-32.0, -1.65, -4.0) * CFrame.Angles(0, math.rad(-12), 0)
			local stand = HarborPropBuilder.buildSideNauticalStand(standCF)
			stand.Parent = pv.folder
			pv.sideStandModel = stand
		end
	end

	local autoRods = tonumber(pv.plotModel:GetAttribute("AutoRods")) or 0
	local spotRodIds = {
		[1] = tostring(pv.plotModel:GetAttribute("AutoRod1Id") or "StarterRod"),
		[2] = tostring(pv.plotModel:GetAttribute("AutoRod2Id") or "StarterRod"),
		[3] = tostring(pv.plotModel:GetAttribute("AutoRod3Id") or "StarterRod"),
	}
	local spotRodLevels = {
		[1] = tonumber(pv.plotModel:GetAttribute("AutoRod1Level")) or 1,
		[2] = tonumber(pv.plotModel:GetAttribute("AutoRod2Level")) or 1,
		[3] = tonumber(pv.plotModel:GetAttribute("AutoRod3Level")) or 1,
	}
	local bucketLevel = tonumber(pv.plotModel:GetAttribute("BucketLevel")) or 1
	local bucketCount = tonumber(pv.plotModel:GetAttribute("BucketCount")) or 0
	local bucketCap = tonumber(pv.plotModel:GetAttribute("BucketCapacity")) or HarborConfig.Bucket.levels[1].capacity
	local customerLevel = tonumber(pv.plotModel:GetAttribute("CustomerLevel")) or 1
	local registerCash = tonumber(pv.plotModel:GetAttribute("RegisterCash")) or 0
	local stockJson = tostring(pv.plotModel:GetAttribute("StockIds") or "[]")
	local aqLevel = tonumber(pv.plotModel:GetAttribute("AquariumLevel")) or 1
	local aqCount = tonumber(pv.plotModel:GetAttribute("AquariumCount")) or 0
	local aqCap = tonumber(pv.plotModel:GetAttribute("AquariumCapacity")) or HarborConfig.Aquarium.levels[1].capacity
	local aqBonusPct = tonumber(pv.plotModel:GetAttribute("AquariumBonusPct")) or 0
	local aqFishJson = tostring(pv.plotModel:GetAttribute("AquariumFishJson") or "[]")
	local chestLevel = tonumber(pv.plotModel:GetAttribute("ChestLevel")) or 0
	local chestCount = tonumber(pv.plotModel:GetAttribute("ChestCount")) or 0
	local chestCap = tonumber(pv.plotModel:GetAttribute("ChestCapacity")) or 0

	syncRods(pv, autoRods, spotRodIds, spotRodLevels, isOwner)
	syncBagMerchant(pv, isOwner)
	syncAquarium(pv, aqLevel, aqCount, aqCap, aqBonusPct, aqFishJson, isOwner)
	syncBucket(pv, bucketCount, bucketCap, bucketLevel)
	syncStorageChest(pv, chestLevel, chestCount, chestCap, isOwner)

	-- Single Unified Shoreline-Mounted 3D Pier Net (anchored in MarketCounter-local coords facing -Z over PlotWater;
	-- visually evolves across Scoop Lv.1-2 -> Lv.3-4 -> Lv.5 MAX, replicated multiplayer via PierNetSpec!)
	local cappedStr = tostring(pv.plotModel:GetAttribute("NetCappedIds") or "")
	local specAttr = tostring(pv.plotModel:GetAttribute("PierNetSpec") or "")
	local scoopLvl = 0
	if specAttr ~= "" then
		scoopLvl = tonumber(specAttr) or 0
	elseif isOwner then
		local stOwn = State.get()
		local ownedNetsMap = if stOwn and type(stOwn.nets) == "table" then stOwn.nets else nil
		local netLvlsMap = if stOwn and type(stOwn.netLevels) == "table" then stOwn.netLevels else nil
		if ownedNetsMap ~= nil and ownedNetsMap.HarborTrawlNet == true then
			scoopLvl = NetsConfig.clampScoopLevel(if netLvlsMap then netLvlsMap.HarborTrawlNet else 1)
		end
	end
	local netTier = if scoopLvl >= 5 then 3 elseif scoopLvl >= 3 then 2 elseif scoopLvl >= 1 then 1 else 0

	local plotWater = getPart(pv.plotModel, "PlotWater")

	local function makeNetPart(parent: Instance, name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material?, tr: number?, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		if shape then
			p.Shape = shape
		end
		p.Size = size
		p.CFrame = cf
		p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Transparency = tr or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = (tr or 0) < 0.5
		p.Parent = parent
		return p
	end

	if netTier <= 0 then
		if pv.pierNet then
			if pv.pierNet.model.Parent then
				pv.pierNet.model:Destroy()
			end
			pv.pierNet = nil
		end
	elseif counter then
		local allCapped = string.find(cappedStr, "HarborTrawlNet", 1, true) ~= nil
		local partialCapped = false
		local visualScoopLvl = NetsConfig.clampScoopLevel(scoopLvl)
		local activeSpeed = NetsConfig.getScoopInfo(visualScoopLvl).speedMult
		local buildKey = string.format("T%d_L%d", netTier, visualScoopLvl)
		local existingNet = pv.pierNet

		if not existingNet or existingNet.buildKey ~= buildKey or not existingNet.model.Parent then
			if existingNet and existingNet.model.Parent then
				existingNet.model:Destroy()
			end

			-- Flush MarketCounter-local shoreline anchor: east of RodSpot3 (+22), west of Aquarium (+33.2),
			-- right in front of BucketPad (+25, -21.5), 1.2 studs back from shoreline edge (-33.0), facing straight -Z into PlotWater!
			local baseCF = counter.CFrame * CFrame.new(28.8, -1.7, -31.8)
			local woodDark = Color3.fromRGB(118, 72, 38)
			local woodMid = Color3.fromRGB(154, 98, 52)
			local brassCol = Color3.fromRGB(246, 204, 72)
			local steelCol = Color3.fromRGB(94, 114, 134)
			local trawlCfg = NetsConfig.ById.HarborTrawlNet
			local rimCol = if trawlCfg then trawlCfg.color else Color3.fromRGB(48, 196, 214)
			local accentCol = if netTier == 3 then brassCol elseif netTier == 2 then Color3.fromRGB(108, 228, 242) else (if trawlCfg then trawlCfg.accentColor else brassCol)

			local m = Instance.new("Model")
			m.Name = "PierNet_Unified"

			local billboardHost: Part
			if netTier == 1 then
				-- Tier 1 (Small Pier Net): compact timber dock crane + footing + brass winch cap
				makeNetPart(m, "NetFooting", Vector3.new(2.2, 0.30, 2.0), baseCF * CFrame.new(0, 0.15, 0), woodDark)
				local post = makeNetPart(m, "NetPost", Vector3.new(0.76, 3.3, 0.76), baseCF * CFrame.new(0, 1.75, 0), woodMid)
				makeNetPart(m, "NetBrace", Vector3.new(0.36, 0.36, 1.8), baseCF * CFrame.new(0, 0.95, 0.65) * CFrame.Angles(math.rad(-42), 0, 0), woodDark)
				makeNetPart(m, "NetPostCap", Vector3.new(0.96, 0.28, 0.96), baseCF * CFrame.new(0, 3.45, 0), accentCol, Enum.Material.Metal)
				makeNetPart(m, "WinchSpool", Vector3.new(0.55, 0.56, 0.56), baseCF * CFrame.new(0.58, 2.25, 0), brassCol, Enum.Material.Metal, 0, Enum.PartType.Cylinder)
				billboardHost = post
			else
				-- Tier 2 (Harbor Trawl Net) & Tier 3 (Dual-Capacity Grand Trawl Rig): reinforced twin-post A-frame crane + brass winch drum!
				local frameW = if netTier == 3 then 2.35 else 1.85
				makeNetPart(m, "NetFooting", Vector3.new(frameW + 1.1, 0.34, 2.4), baseCF * CFrame.new(0, 0.17, 0), woodDark)
				local postL = makeNetPart(m, "NetPostL", Vector3.new(0.68, 3.45, 0.68), baseCF * CFrame.new(-frameW * 0.5, 1.82, 0), woodMid)
				makeNetPart(m, "NetPostR", Vector3.new(0.68, 3.45, 0.68), baseCF * CFrame.new( frameW * 0.5, 1.82, 0), woodMid)
				makeNetPart(m, "PostCapL", Vector3.new(0.86, 0.26, 0.86), baseCF * CFrame.new(-frameW * 0.5, 3.60, 0), accentCol, Enum.Material.Metal)
				makeNetPart(m, "PostCapR", Vector3.new(0.86, 0.26, 0.86), baseCF * CFrame.new( frameW * 0.5, 3.60, 0), accentCol, Enum.Material.Metal)
				makeNetPart(m, "CrossBeam", Vector3.new(frameW + 0.72, 0.44, 0.56), baseCF * CFrame.new(0, 3.10, 0), woodDark)
				-- Horizontal winch drum between posts
				makeNetPart(m, "WinchDrum", Vector3.new(frameW - 0.52, 0.88, 0.88), baseCF * CFrame.new(0, 2.05, 0.15), brassCol, Enum.Material.Metal, 0, Enum.PartType.Cylinder)
				makeNetPart(m, "WinchAxle", Vector3.new(frameW + 0.96, 0.24, 0.24), baseCF * CFrame.new(0, 2.05, 0.15), steelCol, Enum.Material.Metal, 0, Enum.PartType.Cylinder)
				-- Rear diagonal timber braces
				makeNetPart(m, "RearBraceL", Vector3.new(0.34, 0.34, 1.9), baseCF * CFrame.new(-frameW * 0.5, 1.0, 0.72) * CFrame.Angles(math.rad(-42), 0, 0), woodDark)
				makeNetPart(m, "RearBraceR", Vector3.new(0.34, 0.34, 1.9), baseCF * CFrame.new( frameW * 0.5, 1.0, 0.72) * CFrame.Angles(math.rad(-42), 0, 0), woodDark)
				if netTier == 3 then
					-- Tier 3 Dual-Capacity prestige trim: twin side brass flywheels + mast lantern finial!
					makeNetPart(m, "FlywheelL", Vector3.new(0.24, 1.12, 1.12), baseCF * CFrame.new(-frameW * 0.5 - 0.46, 2.05, 0.15), brassCol, Enum.Material.Metal, 0, Enum.PartType.Cylinder)
					makeNetPart(m, "FlywheelR", Vector3.new(0.24, 1.12, 1.12), baseCF * CFrame.new( frameW * 0.5 + 0.46, 2.05, 0.15), brassCol, Enum.Material.Metal, 0, Enum.PartType.Cylinder)
					makeNetPart(m, "LanternStem", Vector3.new(0.34, 0.95, 0.34), baseCF * CFrame.new(0, 3.72, 0), steelCol, Enum.Material.Metal)
					makeNetPart(m, "LanternGlow", Vector3.new(0.58, 0.62, 0.58), baseCF * CFrame.new(0, 4.35, 0), Color3.fromRGB(112, 236, 255), Enum.Material.Neon)
					makeNetPart(m, "LanternCap", Vector3.new(0.76, 0.20, 0.76), baseCF * CFrame.new(0, 4.72, 0), brassCol, Enum.Material.Metal)
				end
				billboardHost = postL
			end

			-- Articulated dipping net arm & mesh basket (pivots smoothly from shoreline crane straight out into PlotWater!)
			local arm = Instance.new("Model")
			arm.Name = "ScoopArm"
			local armBaseCF = baseCF * CFrame.new(0, 3.12, 0)
			local pivotPart = makeNetPart(arm, "ArmPivot", Vector3.new(0.50, 0.50, 0.50), armBaseCF, accentCol, Enum.Material.Metal)
			arm.PrimaryPart = pivotPart

			local boomLen = if netTier == 3 then 7.5 elseif netTier == 2 then 7.0 else 6.4
			local hoopW = (if netTier == 3 then 3.9 elseif netTier == 2 then 3.2 else 2.35) + (visualScoopLvl - 1) * (if netTier == 3 then 0.30 else 0.24)
			local hoopD = hoopW * 0.88
			local bagDepth = if netTier == 3 then 1.65 elseif netTier == 2 then 1.45 else 1.25

			if netTier >= 2 then
				-- Twin spreader boom poles for heavy trawl tiers
				makeNetPart(arm, "BoomPoleL", Vector3.new(0.24, 0.24, boomLen), armBaseCF * CFrame.new(-0.42, 0, -boomLen * 0.5), woodMid)
				makeNetPart(arm, "BoomPoleR", Vector3.new(0.24, 0.24, boomLen), armBaseCF * CFrame.new( 0.42, 0, -boomLen * 0.5), woodMid)
				makeNetPart(arm, "BoomTieMid", Vector3.new(1.10, 0.22, 0.28), armBaseCF * CFrame.new(0, 0, -boomLen * 0.55), steelCol, Enum.Material.Metal)
			else
				makeNetPart(arm, "BoomPole", Vector3.new(0.30, 0.30, boomLen), armBaseCF * CFrame.new(0, 0, -boomLen * 0.5), woodMid)
			end

			local hoopCF = armBaseCF * CFrame.new(0, -0.22, -boomLen - hoopD * 0.46)
			local rimThick = if netTier == 3 then 0.24 else 0.20
			makeNetPart(arm, "NetRimF", Vector3.new(hoopW, rimThick, rimThick), hoopCF * CFrame.new(0, 0, -hoopD * 0.5), rimCol)
			makeNetPart(arm, "NetRimB", Vector3.new(hoopW, rimThick, rimThick), hoopCF * CFrame.new(0, 0,  hoopD * 0.5), rimCol)
			makeNetPart(arm, "NetRimL", Vector3.new(rimThick, rimThick, hoopD), hoopCF * CFrame.new(-hoopW * 0.5, 0, 0), rimCol)
			makeNetPart(arm, "NetRimR", Vector3.new(rimThick, rimThick, hoopD), hoopCF * CFrame.new( hoopW * 0.5, 0, 0), rimCol)
			if netTier == 3 then
				-- Gold corner brackets + central crossbar reinforcing the dual-capacity trawl basket
				makeNetPart(arm, "TrawlCross", Vector3.new(hoopW * 0.94, 0.16, 0.18), hoopCF * CFrame.new(0, 0.04, 0), brassCol, Enum.Material.Metal)
			end
			makeNetPart(arm, "NetMeshBag", Vector3.new(hoopW * 0.88, bagDepth, hoopD * 0.88), hoopCF * CFrame.new(0, -bagDepth * 0.56, 0), Color3.fromRGB(224, 218, 198), Enum.Material.SmoothPlastic, 0.34)
			makeNetPart(arm, "NetBagFloor", Vector3.new(hoopW * 0.72, 0.22, hoopD * 0.72), hoopCF * CFrame.new(0, -bagDepth * 0.96, 0), Color3.fromRGB(206, 196, 174), Enum.Material.SmoothPlastic, 0.24)

			-- Visible glossy haul fish nested inside the basket (1 on Tier 1, 2 on Tier 2, 3 on Tier 3 — revealed as basket lifts out of water!)
			local haulFish: { BasePart } = {}
			local fishSpecs = {
				{ off = Vector3.new(0, -bagDepth * 0.74, 0), rot = 18, col = Color3.fromRGB(168, 224, 255) },
				{ off = Vector3.new(-hoopW * 0.22, -bagDepth * 0.70, 0.25), rot = -34, col = Color3.fromRGB(255, 206, 88) },
				{ off = Vector3.new(hoopW * 0.22, -bagDepth * 0.72, -0.22), rot = 52, col = Color3.fromRGB(112, 236, 184) },
			}
			for fIdx = 1, netTier do
				local fs = fishSpecs[fIdx]
				local fBody = makeNetPart(
					arm,
					"HaulFish_" .. tostring(fIdx),
					Vector3.new(0.42, 0.34, 0.96),
					hoopCF * CFrame.new(fs.off) * CFrame.Angles(0, math.rad(fs.rot), math.rad(14)),
					fs.col,
					Enum.Material.SmoothPlastic,
					1
				)
				table.insert(haulFish, fBody)
			end
			arm.Parent = m

			-- Water-surface splash ripple ring positioned right where the net basket plunges into PlotWater!
			local waterTopY = if plotWater then (plotWater.Position.Y + plotWater.Size.Y * 0.5) else (baseCF.Position.Y - 3.2)
			local dipWorld = (armBaseCF * CFrame.new(0, 0, -(boomLen + hoopD * 0.45) * 0.68)).Position
			local splashPos = Vector3.new(dipWorld.X, waterTopY + 0.05, dipWorld.Z)
			local ripplePart = makeNetPart(
				m,
				"NetWaterRipple",
				Vector3.new(0.08, hoopW * 1.15, hoopW * 1.15),
				CFrame.new(splashPos) * CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(224, 248, 255),
				Enum.Material.Neon,
				1,
				Enum.PartType.Cylinder
			)

			-- Owner-only floating Cap Billboard (hidden while scooping smoothly; lights up when capped!)
			local bb = Instance.new("BillboardGui")
			bb.Name = "NetCapBillboard"
			bb.Size = UDim2.fromOffset(172, 44)
			bb.StudsOffset = Vector3.new(0, 3.6, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 85
			bb.Enabled = false
			bb.Parent = billboardHost

			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = Color3.fromRGB(48, 32, 18)
			bg.BorderSizePixel = 0
			bg.Parent = bb
			local stStroke = Instance.new("UIStroke")
			stStroke.Thickness = 2.4
			stStroke.Color = Color3.fromRGB(255, 206, 62)
			stStroke.Parent = bg

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Text = "🕸 NET CAP REACHED\nEmpty Bucket!"
			lbl.TextColor3 = Color3.fromRGB(255, 228, 112)
			lbl.TextSize = 11
			lbl.FontFace = Palette.Fonts.Body
			lbl.Parent = bg

			m.Parent = pv.folder
			pv.pierNet = {
				model = m,
				arm = arm,
				armBaseCF = armBaseCF,
				buildKey = buildKey,
				tier = netTier,
				speedMult = activeSpeed,
				capTag = bb,
				capLabel = lbl,
				allCapped = allCapped,
				partialCapped = partialCapped,
				ripplePart = ripplePart,
				splashPos = splashPos,
				haulFish = haulFish,
				lastDipPhase = 0,
				rippleAge = 99,
			}
			existingNet = pv.pierNet
		end

		if existingNet then
			existingNet.allCapped = allCapped
			existingNet.partialCapped = partialCapped
			existingNet.speedMult = activeSpeed
			if isOwner and allCapped then
				existingNet.capLabel.Text = "🕸 4h CAP REACHED\nEmpty Bucket!"
				existingNet.capTag.Enabled = true
			else
				existingNet.capTag.Enabled = false
			end
		end
	end
	syncMarketUpgrades(pv, customerLevel)
	syncCashPile(pv, registerCash)
	syncStockDisplay(pv, stockJson, isOwner)
	syncDockVisualTier(pv, autoRods, bucketLevel)
	syncOwnerMarkers(pv, isOwner)

	-- Hide interior bucket/cash billboards on OTHER players' plots to keep harbor uncluttered
	if pv.bucket then
		local bb = pv.bucket.billboardBg.Parent
		if bb and bb:IsA("BillboardGui") then
			bb.Enabled = isOwner
		end
	end
	if pv.cashPile then
		pv.cashPile.billboard.Enabled = isOwner and (registerCash > 0)
	end
end

-- ============================================================================
-- SPRING AUTO ROD ANIMATION & FLYING FISH INTO BUCKET (Pooled single-RenderStepped!)
-- ============================================================================
local activeSpringRods: { { rod: BuiltRod, restCF: CFrame, startTime: number, duration: number } } = {}
local activeFlyingFish: { { model: Model, prim: BasePart?, startPos: Vector3, endPos: Vector3, startTime: number, duration: number } } = {}
local activeFlyingCoins: { { coin: Part, fromPos: Vector3, toPos: Vector3, arcHeight: number, startTime: number, duration: number, value: number, showText: boolean } } = {}
local activeNpcWalks: { { npc: any, token: number, startPos: Vector3, endPos: Vector3, startRot: CFrame, targetWalkRot: CFrame, startTime: number, duration: number, faceAtEnd: Vector3?, onDone: (() -> ())? } } = {}

local function animateSpringRod(rod: BuiltRod)
	table.insert(activeSpringRods, {
		rod = rod,
		restCF = rod.tipPivotRestCF,
		startTime = os.clock(),
		duration = 0.72,
	})
end

local function flyFishToBucket(plotModel: Model, startPos: Vector3, fishId: string, mutation: string?)
	local bucketPad = getPart(plotModel, "BucketPad")
	if not bucketPad then
		return
	end

	local endPos = bucketPad.Position + Vector3.new(0, 3.6, 0)
	local fishModel = BrickFishBuilder.build(fishId, mutation)
	scaleModelAroundPrimary(fishModel, 0.6)
	stripVfxAndShadows(fishModel)
	weldModelToPrimary(fishModel)
	fishModel.Parent = visualsRoot

	table.insert(activeFlyingFish, {
		model = fishModel,
		prim = fishModel.PrimaryPart,
		startPos = startPos,
		endPos = endPos,
		startTime = os.clock(),
		duration = 0.75,
	})
end

local function flyCoinToRegister(fromPos: Vector3, toPos: Vector3, value: number, showText: boolean?)
	local coin = Instance.new("Part")
	coin.Name = "FlyingCoin"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.28, 1.15, 1.15)
	coin.Color = Palette.Colors.Highlight
	coin.Material = Enum.Material.Neon
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanQuery = false
	coin.CanTouch = false
	coin.CastShadow = false
	coin.Parent = visualsRoot

	local dist = (toPos - fromPos).Magnitude
	local arcHeight = math.clamp(dist * 0.44, 3.8, 17.5)
	local duration = math.clamp(0.42 + dist * 0.008, 0.45, 0.72)

	table.insert(activeFlyingCoins, {
		coin = coin,
		fromPos = fromPos,
		toPos = toPos,
		arcHeight = arcHeight,
		startTime = os.clock(),
		duration = duration,
		value = value,
		showText = showText ~= false,
	})
end

local function spawnVipCelebrationRing(centerPos: Vector3)
	local ring = Instance.new("Part")
	ring.Name = "VipCelebrationRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.22, 3.0, 3.0)
	ring.CFrame = CFrame.new(centerPos.X, centerPos.Y - 2.4, centerPos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = Palette.Colors.Highlight
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.Parent = visualsRoot
	TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.12, 11.5, 11.5),
		Transparency = 1,
	}):Play()
	task.delay(0.6, function()
		if ring.Parent then ring:Destroy() end
	end)
end

-- ============================================================================
-- POOLED REAL ROBLOX R15 AVATAR NPC CUSTOMERS
-- ============================================================================
local function getRigsFolder(): Folder?
	if rigsFolder and rigsFolder.Parent then
		return rigsFolder
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = if assets then assets:FindFirstChild("CustomerRigs") else nil
	if folder and folder:IsA("Folder") then
		rigsFolder = folder
		return folder
	end
	return nil
end

local function acquireRig(rigIndex: number): Model?
	local pool = rigPoolByIndex[rigIndex]
	if pool and #pool > 0 then
		local recycled = table.remove(pool)
		if recycled then
			return recycled
		end
	end

	local folder = getRigsFolder()
	if not folder then
		return nil
	end

	local template = if rigIndex == 99 then folder:FindFirstChild("Rig_VIP") else folder:FindFirstChild("Rig_" .. tostring(rigIndex))
	if not template then
		local children = folder:GetChildren()
		if #children > 0 then
			template = children[((rigIndex - 1) % #children) + 1]
		end
	end

	if template and template:IsA("Model") then
		local clone = template:Clone()
		for _, desc in ipairs(clone:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
				if desc.Name == "HumanoidRootPart" then
					desc.Anchored = true
				else
					desc.Anchored = false
				end
			end
		end
		return clone
	end

	return nil
end

local function releaseNpc(npc: ActiveNpc)
	if npc.released then
		return
	end
	npc.released = true
	npc.walkToken += 1
	activeNpcs[npc.customerId] = nil

	if npc.walkTrack then
		pcall(function()
			npc.walkTrack:Stop(0)
		end)
	end
	if npc.idleTrack then
		pcall(function()
			npc.idleTrack:Stop(0)
		end)
	end
	if npc.heldFish then
		npc.heldFish:Destroy()
		npc.heldFish = nil
	end
	local vipFx = npc.hrp:FindFirstChild("VipBuyerSparkles")
	if vipFx then
		vipFx:Destroy()
	end

	npc.rig.Parent = nil
	local pool = rigPoolByIndex[npc.rigIndex]
	if not pool then
		pool = {}
		rigPoolByIndex[npc.rigIndex] = pool
	end
	if #pool < 3 then
		table.insert(pool, npc.rig)
	else
		npc.rig:Destroy()
	end
end

local function playNpcAnim(npc: ActiveNpc, mode: "Walk" | "Idle")
	if mode == "Walk" then
		if npc.idleTrack and npc.idleTrack.IsPlaying then
			npc.idleTrack:Stop(0.15)
		end
		if npc.walkTrack and not npc.walkTrack.IsPlaying then
			npc.walkTrack:Play(0.15)
		end
	else
		if npc.walkTrack and npc.walkTrack.IsPlaying then
			npc.walkTrack:Stop(0.15)
		end
		if npc.idleTrack and not npc.idleTrack.IsPlaying then
			npc.idleTrack:Play(0.15)
		end
	end
end

local function walkNpcAlong(npc: ActiveNpc, startPos: Vector3, endPos: Vector3, faceAtEnd: Vector3?, duration: number, onDone: (() -> ())?)
	npc.walkToken += 1
	local myToken = npc.walkToken

	playNpcAnim(npc, "Walk")

	local startTime = os.clock()
	local safeDuration = math.max(0.2, duration)
	local flatLookDir = Vector3.new(endPos.X - startPos.X, 0, endPos.Z - startPos.Z)
	local moveLookOffset = if flatLookDir.Magnitude > 0.05 then flatLookDir.Unit else Vector3.new(0, 0, -1)
	local startRot = npc.hrp.CFrame.Rotation
	local targetWalkRot = CFrame.lookAt(Vector3.zero, moveLookOffset).Rotation

	table.insert(activeNpcWalks, {
		npc = npc,
		token = myToken,
		startPos = startPos,
		endPos = endPos,
		startRot = startRot,
		targetWalkRot = targetWalkRot,
		startTime = startTime,
		duration = safeDuration,
		faceAtEnd = faceAtEnd,
		onDone = onDone,
	})
end

local function attachFishToNpcHand(npc: ActiveNpc, fishId: string, mutation: string?)
	local rightHand = npc.rig:FindFirstChild("RightHand") or npc.rig:FindFirstChild("Right Arm")
	if not rightHand or not rightHand:IsA("BasePart") then
		return
	end

	local fishModel = BrickFishBuilder.build(fishId, mutation)
	scaleModelAroundPrimary(fishModel, 0.36)
	stripVfxAndShadows(fishModel)

	local primary = fishModel.PrimaryPart
	if not primary then
		fishModel:Destroy()
		return
	end

	-- Unanchor fish parts and weld them to the primary part, then weld primary to RightHand
	for _, desc in ipairs(fishModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			desc.Massless = true
			desc.CanCollide = false
			if desc ~= primary then
				local w = Instance.new("WeldConstraint")
				w.Part0 = primary
				w.Part1 = desc
				w.Parent = desc
			end
		end
	end

	fishModel:PivotTo(rightHand.CFrame * CFrame.new(0, -0.45, -0.35) * CFrame.Angles(0, math.rad(90), 0))
	local handWeld = Instance.new("WeldConstraint")
	handWeld.Part0 = rightHand
	handWeld.Part1 = primary
	handWeld.Parent = primary

	fishModel.Parent = npc.rig
	npc.heldFish = fishModel
end

local function showNpcReactionBubble(npc: ActiveNpc, text: string, bgColor: Color3)
	local head = npc.rig:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local old = head:FindFirstChild("NpcReactionBubble")
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "NpcReactionBubble"
	bb.Size = UDim2.fromOffset(148, 36)
	bb.StudsOffset = Vector3.new(0, 2.5, 0)
	bb.MaxDistance = 36
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = bgColor
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = bg
	local s = Instance.new("UIStroke")
	s.Color = Palette.Colors.OutlineDark
	s.Thickness = 2.5
	s.Parent = bg
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -10, 1, -4)
	lbl.Position = UDim2.new(0, 5, 0, 2)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Palette.Fonts.Heading
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.TextScaled = true
	lbl.Parent = bg
	local ts = Instance.new("UIStroke")
	ts.Color = Palette.Colors.OutlineDark
	ts.Thickness = 1.5
	ts.Parent = lbl

	task.delay(1.7, function()
		if bb.Parent then
			bb:Destroy()
		end
	end)
end

local function walkNpcPath(npc: ActiveNpc, waypoints: { Vector3 }, faceAtEnd: Vector3?, totalDuration: number, onDone: (() -> ())?)
	if #waypoints < 2 then
		if onDone then
			onDone()
		end
		return
	end
	local totalLen = 0
	local segLens = {}
	for i = 1, #waypoints - 1 do
		local d = (waypoints[i + 1] - waypoints[i]).Magnitude
		segLens[i] = d
		totalLen += d
	end
	totalLen = math.max(0.1, totalLen)

	local function step(segIdx: number)
		if npc.released then
			return
		end
		local segDur = math.max(0.25, totalDuration * (segLens[segIdx] / totalLen))
		local isLast = (segIdx == #waypoints - 1)
		walkNpcAlong(npc, waypoints[segIdx], waypoints[segIdx + 1], if isLast then faceAtEnd else nil, segDur, function()
			if isLast then
				if onDone then
					onDone()
				end
			else
				step(segIdx + 1)
			end
		end)
	end
	step(1)
end

local function handleCustomerSpawn(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local plotId = tonumber(payload.plotId) or 0
	local customerId = tostring(payload.customerId or "")
	local rigIndex = tonumber(payload.rigIndex) or 1
	local isVip = payload.isVip == true
	local isBigBuyer = payload.isBigBuyer == true
	local slotIndex = tonumber(payload.slotIndex) or 1
	local maxSlots = math.max(3, tonumber(payload.maxSlots) or 3)
	local walkSeconds = tonumber(payload.walkSeconds) or HarborConfig.Market.walkSeconds

	local pv = plotsById[plotId]
	if not pv or customerId == "" then
		return
	end
	if not isPlotWithinRenderDistance(pv.plotModel) then
		return
	end
	local isOwnPlot = (tonumber(pv.plotModel:GetAttribute("OwnerUserId")) or 0) == localPlayer.UserId
	if not isOwnPlot then
		local tier = getPerfTier()
		local npcCap = if tier >= 3 then 3 elseif tier == 2 then 6 elseif tier == 1 then 9 else 12
		local activeCount = 0
		for _ in pairs(activeNpcs) do
			activeCount += 1
		end
		if activeCount >= npcCap then
			return
		end
	end

	local entrance = getPart(pv.plotModel, "NpcEntrance")
	local counterSpot = getPart(pv.plotModel, "NpcCounter")
	local counterPart = getPart(pv.plotModel, "MarketCounter")
	if not entrance or not counterSpot then
		return
	end

	local rig = acquireRig(if isVip then 99 else rigIndex)
	if not rig then
		return
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then
		rig:Destroy()
		return
	end

	-- Exact non-overlapping counter slot positioning across the counter using plot-local axes (auto-mirrors Plot5..Plot8!)
	local slotSpacing = if maxSlots >= 6 then 2.8 elseif maxSlots == 5 then 3.1 elseif maxSlots == 4 then 3.5 else 4.2
	local slotOffset = (slotIndex - (maxSlots + 1) * 0.5) * slotSpacing
	local hipY = hum.HipHeight + hrp.Size.Y * 0.5

	local rightVec = Vector3.new(1, 0, 0)
	local intoStall = Vector3.new(0, 0, -1)
	local liveCounterPos = counterSpot.Position
	if counterPart then
		local rv = Vector3.new(counterPart.CFrame.RightVector.X, 0, counterPart.CFrame.RightVector.Z)
		if rv.Magnitude > 0.01 then rightVec = rv.Unit end
		local lv = Vector3.new(counterPart.CFrame.LookVector.X, 0, counterPart.CFrame.LookVector.Z)
		if lv.Magnitude > 0.01 then intoStall = lv.Unit end
		local stallLvl = math.max(1, pv.marketUpgradeLevel > 0 and pv.marketUpgradeLevel or (tonumber(pv.plotModel:GetAttribute("CustomerLevel")) or 1))
		liveCounterPos = MarketStallBuilder.getNpcCounterCFrame(counterPart.CFrame, stallLvl).Position
	end

	-- Smooth 2-segment Plot-Local Boulevard Walk-In (works identically on Plot1..4 and 180°-mirrored Plot5..8!)
	local entranceBase = Vector3.new(entrance.Position.X, entrance.Position.Y + hipY, entrance.Position.Z)
	local blvdStart = entranceBase - rightVec * 14
	local destPos = Vector3.new(liveCounterPos.X, liveCounterPos.Y + hipY, liveCounterPos.Z) + rightVec * slotOffset
	-- Project destPos onto entrance's boulevard line so NPC walks straight along boulevard then turns cleanly 90° into counter!
	local deltaToDest = destPos - entranceBase
	local alongBlvd = deltaToDest:Dot(rightVec)
	local turnPoint = entranceBase + rightVec * alongBlvd

	hrp.CFrame = CFrame.lookAt(blvdStart, blvdStart + rightVec)
	rig.Parent = pv.folder

	local animator = hum:FindFirstChildOfClass("Animator")
	local walkTrack: AnimationTrack? = nil
	local idleTrack: AnimationTrack? = nil
	if animator then
		pcall(function()
			walkTrack = animator:LoadAnimation(walkAnimObj)
			if walkTrack then
				walkTrack.Looped = true
			end
			idleTrack = animator:LoadAnimation(idleAnimObj)
			if idleTrack then
				idleTrack.Looped = true
			end
		end)
	end

	local npc: ActiveNpc = {
		customerId = customerId,
		plotId = plotId,
		rigIndex = if isVip then 99 else rigIndex,
		rig = rig,
		hrp = hrp,
		walkTrack = walkTrack,
		idleTrack = idleTrack,
		heldFish = nil,
		laneOffset = slotOffset,
		walkToken = 0,
		released = false,
	}
	activeNpcs[customerId] = npc

	if isVip then
		showNpcReactionBubble(npc, "⭐ VIP BUYER!", Palette.Colors.Highlight)
		-- Gleaming golden sparkle trail following VIP Buyers onto the plot!
		if not hrp:FindFirstChild("VipBuyerSparkles") then
			local vipSp = Instance.new("ParticleEmitter")
			vipSp.Name = "VipBuyerSparkles"
			vipSp.Color = ColorSequence.new(Color3.fromRGB(255, 224, 78), Color3.fromRGB(255, 248, 192))
			vipSp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(1, 0) })
			vipSp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
			vipSp.Lifetime = NumberRange.new(0.65, 1.15)
			vipSp.Rate = 16
			vipSp.Speed = NumberRange.new(1.2, 2.6)
			vipSp.SpreadAngle = Vector2.new(90, 90)
			vipSp.LightEmission = 0.9
			vipSp.Parent = hrp
		end
	elseif isBigBuyer then
		showNpcReactionBubble(npc, "🛒 BIG BUYER!", Palette.Colors.HeaderGold)
	end

	-- Always face straight into the stall counter on ALL 8 plots (never diagonally sideways or backwards!)
	local lookTarget = destPos + intoStall * 6
	walkNpcPath(npc, { blvdStart, turnPoint, destPos }, lookTarget, walkSeconds, function()
		if not npc.released then
			playNpcAnim(npc, "Idle")
		end
	end)

	task.delay(walkSeconds + HarborConfig.Market.exitSeconds + 8, function()
		if activeNpcs[customerId] == npc then
			releaseNpc(npc)
		end
	end)
end

local function handleCustomerPurchase(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local plotId = tonumber(payload.plotId) or 0
	local customerId = tostring(payload.customerId or "")
	local totalValue = tonumber(payload.totalValue) or 0
	local exitSeconds = tonumber(payload.exitSeconds) or HarborConfig.Market.exitSeconds

	local pv = plotsById[plotId]
	local npc = activeNpcs[customerId]

	-- Pop purchased fish off the counter display immediately
	if pv and type(payload.purchasedUids) == "table" then
		for _, uid in ipairs(payload.purchasedUids) do
			local info = pv.displayFishByUid[uid]
			if info then
				pv.displayFishByUid[uid] = nil
				if pv.usedSlots[info.slotIndex] == uid then
					pv.usedSlots[info.slotIndex] = nil
				end
				if info.model.Parent then
					-- Quick pop-up disappear
					local primary = info.model.PrimaryPart
					if primary then
						TweenService:Create(primary, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
							Position = primary.Position + Vector3.new(0, 1.5, 0),
						}):Play()
					end
					task.delay(0.18, function()
						if info.model.Parent then
							info.model:Destroy()
						end
					end)
				end
			end
		end
	end

	-- Coin flying into the Cash Register (VIP Buyers & Big Sales launch a multi-coin golden arc fountain!)
	local isBigSale = payload.isBigSale == true
	local boughtCount = tonumber(payload.purchasedCount) or #uids
	local emptiedStall = payload.emptiedStall == true
	if pv and totalValue > 0 and isPlotWithinRenderDistance(pv.plotModel) then
		local reg = getPart(pv.plotModel, "CashRegister")
		local fromPos = if npc and npc.hrp then (npc.hrp.Position + Vector3.new(0, 1.5, 0))
			elseif reg then (reg.Position + Vector3.new(0, 2, -4))
			else nil
		if reg and fromPos then
			local targetPos = reg.Position + Vector3.new(0, 1.6, 0)
			if payload.isVip == true or isBigSale or boughtCount >= 4 then
				spawnVipCelebrationRing(fromPos)
				flyCoinToRegister(fromPos, targetPos, totalValue, true)
				task.delay(0.08, function() flyCoinToRegister(fromPos + Vector3.new(0.7, 0.4, 0), targetPos, 0, false) end)
				task.delay(0.16, function() flyCoinToRegister(fromPos + Vector3.new(-0.7, 0.6, 0), targetPos, 0, false) end)
				if isBigSale and boughtCount >= 8 then
					task.delay(0.24, function() flyCoinToRegister(fromPos + Vector3.new(0.0, 0.9, 0.4), targetPos, 0, false) end)
				end
			else
				flyCoinToRegister(fromPos, targetPos, totalValue, true)
			end
			-- Show crisp Big Sale, Sale XP, 2× Cash Boost callout & Auto-Collect pop right above the owner's Cash Register!
			local saleXp = tonumber(payload.saleXp) or 0
			local is2x = payload.isDoubleCash == true
			if pv.ownerUserId == Players.LocalPlayer.UserId and (isBigSale or saleXp > 0 or is2x) then
				local multTag = if is2x then " (2×!)" else ""
				local tag: string
				if isBigSale then
					tag = string.format("🛒 BIG SALE ×%d • +%s%s!", boughtCount, Format.money(totalValue), multTag)
				elseif payload.autoCollected == true then
					tag = string.format("💰 +%s%s • +%d XP", Format.money(totalValue), multTag, saleXp)
				elseif is2x then
					tag = string.format("💰 +%s (2×!) • +%d XP", Format.money(totalValue), saleXp)
				else
					tag = string.format("+%d XP", saleXp)
				end
				EffectsController.spawnFloatingText(
					targetPos + Vector3.new(0, 1.8, 0),
					tag,
					if isBigSale or is2x then Palette.Colors.HeaderGold else Palette.Colors.HarborBrass
				)
			end
		end
	end

	-- NPC picks up the bought fish, shows expressive reaction + hop, and strolls back out onto the boulevard!
	if npc and not npc.released then
		local isOwnPlot = (tonumber(pv and pv.plotModel:GetAttribute("OwnerUserId")) or 0) == localPlayer.UserId
		local allowHandFish = isOwnPlot or (getPerfTier() == 0)
		if type(payload.leadFishId) == "string" and totalValue > 0 then
			if allowHandFish then
				attachFishToNpcHand(npc, payload.leadFishId, payload.leadMutation)
			end

			-- Expressive reaction bubble & happy springy hop!
			local isVip = payload.isVip == true
			local isInDemand = payload.isInDemand == true
			local hasMut = type(payload.leadMutation) == "string"
			local isRare = type(payload.leadRarity) == "string" and RarityConfig.RareOrBetter[payload.leadRarity] == true

			if isVip then
				local vipTxt = if boughtCount > 1 then string.format("⭐ VIP ×%d +25%%!", boughtCount) else "⭐ VIP TIP +25%!"
				showNpcReactionBubble(npc, vipTxt, Palette.Colors.Highlight)
			elseif isBigSale and emptiedStall and boughtCount >= 3 then
				showNpcReactionBubble(npc, string.format("🔥 BOUGHT OUT! ×%d!", boughtCount), Palette.Colors.HeaderGold)
			elseif isBigSale then
				showNpcReactionBubble(npc, string.format("🛒 BIG ORDER! ×%d!", boughtCount), Palette.Colors.HeaderGold)
			elseif isInDemand then
				showNpcReactionBubble(npc, "🔥 IN DEMAND!", Palette.Colors.DangerAlert)
			elseif hasMut then
				showNpcReactionBubble(npc, "★ WHOA! MUTATED!", Color3.fromRGB(168, 86, 255))
			elseif isRare then
				showNpcReactionBubble(npc, "★ HUGE CATCH!", Palette.Colors.Water)
			else
				local cheers = { "Fresh!", "Yum!", "Love it!", "Thanks!" }
				showNpcReactionBubble(npc, cheers[math.random(1, #cheers)], Palette.Colors.Success)
			end

			-- Quick happy hop before turning away
			local hopStart = npc.hrp.CFrame
			TweenService:Create(npc.hrp, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = hopStart + Vector3.new(0, 1.35, 0),
			}):Play()
			task.delay(0.15, function()
				if not npc.released and npc.hrp.Parent then
					TweenService:Create(npc.hrp, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = hopStart,
					}):Play()
				end
			end)
		end

		local exitPart = if pv then getPart(pv.plotModel, "NpcExit") else nil
		local counterPart = if pv then getPart(pv.plotModel, "MarketCounter") else nil
		if exitPart then
			local curPos = npc.hrp.Position
			local hum = npc.rig:FindFirstChildOfClass("Humanoid")
			local hipY = if hum then (hum.HipHeight + npc.hrp.Size.Y * 0.5) else 3
			local rightVec = Vector3.new(1, 0, 0)
			if counterPart then
				local rv = Vector3.new(counterPart.CFrame.RightVector.X, 0, counterPart.CFrame.RightVector.Z)
				if rv.Magnitude > 0.01 then rightVec = rv.Unit end
			end
			local exitBase = Vector3.new(exitPart.Position.X, exitPart.Position.Y + hipY, exitPart.Position.Z)
			local alongExit = (curPos - exitBase):Dot(rightVec)
			local turnOut = exitBase + rightVec * alongExit
			local exitPos = exitBase + rightVec * 14

			task.delay(0.38, function()
				if npc.released then
					return
				end
				walkNpcPath(npc, { curPos, turnOut, exitPos }, nil, exitSeconds, function()
					releaseNpc(npc)
				end)
			end)
		else
			releaseNpc(npc)
		end
	end
end

local function handleAutoRodCatch(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local plotId = tonumber(payload.plotId) or 0
	local rodIndex = tonumber(payload.rodIndex) or 0
	local fishId = tostring(payload.fishId or "SunnyMinnow")
	local mutation = payload.mutation

	local pv = plotsById[plotId]
	if not pv or not isPlotWithinRenderDistance(pv.plotModel) then
		return
	end
	local isOwnPlot = (tonumber(pv.plotModel:GetAttribute("OwnerUserId")) or 0) == localPlayer.UserId
	if not isOwnPlot then
		if getPerfTier() >= 2 then
			return
		end
		local cam = workspace.CurrentCamera
		local ref = getPart(pv.plotModel, "MarketCounter")
		if cam and ref and (cam.CFrame.Position - ref.Position).Magnitude > 90 then
			return
		end
	end

	if rodIndex >= 1 then
		local rod = pv.rods[rodIndex]
		if rod then
			animateSpringRod(rod)
			EffectsController.spawnSplash(rod.waterPos, 1.1)
			EffectsController.playSoundAt("AutoRodPlop", rod.waterPos)
			flyFishToBucket(pv.plotModel, rod.waterPos, fishId, mutation)
		end
	else
		-- Net catch -> fly straight from our unified shoreline 3D Pier Net splash point into the Harbor Bucket!
		local startPos: Vector3? = nil
		if pv.pierNet and pv.pierNet.model.Parent then
			startPos = pv.pierNet.splashPos
		else
			local water = getPart(pv.plotModel, "PlotWater")
			if water then
				startPos = Vector3.new(water.Position.X + 6, water.Position.Y + water.Size.Y * 0.5, water.Position.Z + 8)
			end
		end
		if startPos then
			EffectsController.spawnSplash(startPos, 0.95)
			EffectsController.playSoundAt("AutoRodPlop", startPos, { pitch = 0.88 })
			flyFishToBucket(pv.plotModel, startPos, fishId, mutation)
		end
	end
end

local function bindPlot(plotModel: Model)
	local plotId = tonumber(plotModel:GetAttribute("PlotId"))
	if not plotId then
		local num = tonumber(string.match(plotModel.Name, "^Plot(%d+)$"))
		plotId = num
	end
	if not plotId or plotsById[plotId] then
		return
	end

	local folder = Instance.new("Folder")
	folder.Name = "PlotVisual_" .. tostring(plotId)
	folder.Parent = visualsRoot

	local pv: PlotVisuals = {
		plotId = plotId,
		plotModel = plotModel,
		folder = folder,
		refreshQueued = false,
		partCache = {},
		rods = {},
		pierNet = nil,
		autoRodIds = {},
		autoRodPrompts = {},
		bagMerchantModel = nil,
		bagMerchantRig = nil,
		bagMerchantPrompt = nil,
		bagMerchantBaseCF = nil,
		aquarium = nil,
		bucket = nil,
		storageChest = nil,
		marketUpgradeProps = nil,
		marketUpgradeLevel = 0,
		cashPile = nil,
		berthRing = nil,
		ownGlowBar = nil,
		dockTier = 0,
		rodRackModel = nil,
		rodRackKey = "",
		trophyPedestalModel = nil,
		trophySpinner = nil,
		trophySpinnerBaseCF = nil,
		trophyKey = "",
		palaceTrophyModel = nil,
		palaceTrophyFishId = "",
		sideStandModel = nil,
		displayFishByUid = {},
		usedSlots = {},
	}
	plotsById[plotId] = pv
	partCacheByPlot[plotModel] = pv.partCache

	local function schedulePlotRefresh()
		if pv.refreshQueued then
			return
		end
		pv.refreshQueued = true
		task.defer(function()
			pv.refreshQueued = false
			if pv.plotModel.Parent then
				refreshPlotVisuals(pv)
			end
		end)
	end

	plotModel.AttributeChanged:Connect(schedulePlotRefresh)

	local watchedReg: BasePart? = nil
	local function watchCashRegisterCFrame(regPart: BasePart)
		if watchedReg == regPart then
			return
		end
		watchedReg = regPart
		regPart:GetPropertyChangedSignal("CFrame"):Connect(function()
			if pv.cashPile and pv.cashPile.model and pv.cashPile.model.Parent then
				local targetPivotCF = regPart.CFrame * CFrame.new(0, regPart.Size.Y * 0.5 + 0.2, 0)
				pv.cashPile.model:PivotTo(targetPivotCF)
			end
		end)
	end

	local initialReg = getPart(plotModel, "CashRegister")
	if initialReg then
		watchCashRegisterCFrame(initialReg)
	end

	-- StreamingEnabled safety: refresh whenever key stall/pier/plot parts stream in after relog!
	plotModel.DescendantAdded:Connect(function(desc)
		local n = desc.Name
		if n == "CashRegister" and desc:IsA("BasePart") then
			watchCashRegisterCFrame(desc)
		end
		if n == "BucketPad" or n == "CashRegister" or n == "MarketCounter"
			or string.sub(n, 1, 7) == "RodSpot"
			or string.sub(n, 1, 7) == "Awning_"
			or string.sub(n, 1, 9) == "StallPost"
			or string.sub(n, 1, 10) == "PierPlank_"
		then
			schedulePlotRefresh()
		end
	end)

	refreshPlotVisuals(pv)
end

function PlotController.Init()
	visualsRoot = Instance.new("Folder")
	visualsRoot.Name = "ClientPlotVisuals"
	visualsRoot.Parent = workspace

	walkAnimObj = Instance.new("Animation")
	walkAnimObj.AnimationId = CustomersConfig.Animations.Walk

	idleAnimObj = Instance.new("Animation")
	idleAnimObj.AnimationId = CustomersConfig.Animations.Idle

	local function watchPlotsFolder(plotsFolder: Instance)
		for _, child in ipairs(plotsFolder:GetChildren()) do
			if child:IsA("Model") then
				bindPlot(child)
			end
		end
		plotsFolder.ChildAdded:Connect(function(child)
			if child:IsA("Model") then
				bindPlot(child)
			end
		end)
	end

	local existingPlots = workspace:FindFirstChild("Plots")
	if existingPlots then
		watchPlotsFolder(existingPlots)
	else
		workspace.ChildAdded:Connect(function(child)
			if child.Name == "Plots" then
				watchPlotsFolder(child)
			end
		end)
	end

	Net.get("AutoRodCatch").OnClientEvent:Connect(handleAutoRodCatch)
	Net.get("CustomerSpawn").OnClientEvent:Connect(handleCustomerSpawn)
	Net.get("CustomerPurchase").OnClientEvent:Connect(handleCustomerPurchase)

	local aqFrameCounter = 0
	RunService.RenderStepped:Connect(function(dt)
		aqFrameCounter += 1
		local tNow = os.clock()
		local perfTier = getPerfTier()
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil

		-- Step pooled Spring Rods, Flying Fish, Flying Coins & NPC Walks in 1 single RenderStepped!
		for i = #activeSpringRods, 1, -1 do
			local sr = activeSpringRods[i]
			local elapsed = tNow - sr.startTime
			if elapsed >= sr.duration or not sr.rod.tipPivot.Parent then
				if sr.rod.tipPivot.Parent then
					sr.rod.tipPivot:PivotTo(sr.restCF)
				end
				table.remove(activeSpringRods, i)
			else
				local angleDeg = 0
				if elapsed < 0.14 then
					local t = elapsed / 0.14
					angleDeg = -18 * math.sin(t * math.pi * 0.5)
				elseif elapsed < 0.36 then
					local t = (elapsed - 0.14) / 0.22
					angleDeg = -18 + (74 * (1 - (1 - t) ^ 2))
				else
					local t = (elapsed - 0.36) / 0.36
					angleDeg = 56 * (1 - t) * math.cos(t * math.pi * 1.5)
				end
				sr.rod.tipPivot:PivotTo(sr.restCF * CFrame.Angles(math.rad(angleDeg), 0, 0))
			end
		end
		for i = #activeFlyingFish, 1, -1 do
			local ff = activeFlyingFish[i]
			local t = (tNow - ff.startTime) / ff.duration
			if t >= 1 or not ff.model.Parent then
				if ff.model.Parent then
					ff.model:Destroy()
				end
				table.remove(activeFlyingFish, i)
			else
				local pos = ff.startPos:Lerp(ff.endPos, t)
				pos = Vector3.new(pos.X, pos.Y + 8.5 * math.sin(t * math.pi), pos.Z)
				local cf = CFrame.new(pos) * CFrame.Angles(t * math.pi * 2.5, t * math.pi, 0)
				if ff.prim then
					ff.prim.CFrame = cf
				else
					ff.model:PivotTo(cf)
				end
			end
		end
		for i = #activeFlyingCoins, 1, -1 do
			local fc = activeFlyingCoins[i]
			local t = (tNow - fc.startTime) / fc.duration
			if t >= 1 or not fc.coin.Parent then
				if fc.coin.Parent then
					fc.coin:Destroy()
				end
				if fc.showText then
					EffectsController.spawnFloatingText(fc.toPos + Vector3.new(0, 3.0, 0), "+" .. Format.money(fc.value), Palette.Colors.Success)
				end
				table.remove(activeFlyingCoins, i)
			else
				local pos = fc.fromPos:Lerp(fc.toPos, t)
				pos = Vector3.new(pos.X, pos.Y + fc.arcHeight * math.sin(t * math.pi), pos.Z)
				fc.coin.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * math.pi * 4, math.rad(90))
			end
		end
		for i = #activeNpcWalks, 1, -1 do
			local w = activeNpcWalks[i]
			if w.npc.released or w.npc.walkToken ~= w.token or not w.npc.rig.Parent then
				table.remove(activeNpcWalks, i)
			else
				local elapsed = tNow - w.startTime
				local t = math.clamp(elapsed / w.duration, 0, 1)
				local pos = w.startPos:Lerp(w.endPos, t)
				local turnAlpha = math.clamp(elapsed / 0.18, 0, 1)
				w.npc.hrp.CFrame = CFrame.new(pos) * w.startRot:Lerp(w.targetWalkRot, turnAlpha)
				if t >= 1 then
					if w.faceAtEnd then
						local toTarget = Vector3.new(w.faceAtEnd.X - w.endPos.X, 0, w.faceAtEnd.Z - w.endPos.Z)
						if toTarget.Magnitude > 0.05 then
							w.npc.hrp.CFrame = CFrame.lookAt(w.endPos, w.endPos + toTarget.Unit)
						end
					end
					local cb = w.onDone
					table.remove(activeNpcWalks, i)
					if cb then
						cb()
					end
				end
			end
		end

		-- Suspend Harbor plot animations completely when sailing > 550 studs offshore!
		if camPos and (camPos - Vector3.new(-134, 0, 0)).Magnitude > 550 then
			return
		end

		for _, pv in pairs(plotsById) do
			if isPlotWithinRenderDistance(pv.plotModel) then
				-- Gentle idle sway/bob for the friendly Bag Merchant NPC (moved via HRP only, paused in Max Performance!)
				if perfTier < 2 and pv.bagMerchantRig and pv.bagMerchantRig.Parent and pv.bagMerchantBaseCF then
					local merchPos = pv.bagMerchantBaseCF.Position
					if (not camPos or (camPos - merchPos).Magnitude <= 55) and ((aqFrameCounter + pv.plotId) % 3 == 0) and isInCameraFrustum(cam, merchPos, 120) then
						local hrp = pv.bagMerchantRig:FindFirstChild("HumanoidRootPart") :: BasePart?
						if hrp then
							local bob = math.sin(tNow * 2.2 + pv.plotId * 1.1) * 0.08
							local sway = math.sin(tNow * 1.1 + pv.plotId) * math.rad(5)
							hrp.CFrame = pv.bagMerchantBaseCF * CFrame.new(0, 3.0 + bob, 0) * CFrame.Angles(0, sway, 0)
						end
					end
				end

				-- Smoothly spin Tier-3 Trophy Fish Figurine (welded 1-write CFrame, frustum-culled, paused on neighbor plots in Max!)
				if pv.trophySpinner and pv.trophySpinner.Parent and pv.trophySpinnerBaseCF then
					local isOwnPlot = (tonumber(pv.plotModel:GetAttribute("OwnerUserId")) or 0) == localPlayer.UserId
					if (perfTier < 2 or isOwnPlot) and ((aqFrameCounter + pv.plotId) % (if perfTier >= 1 then 3 else 2) == 0) then
						local tPos = pv.trophySpinnerBaseCF.Position
						if (not camPos or (camPos - tPos).Magnitude <= 85) and isInCameraFrustum(cam, tPos, 120) then
							local hover = math.sin(tNow * 2.2 + pv.plotId) * 0.28
							local targetCF = pv.trophySpinnerBaseCF * CFrame.new(0, hover, 0) * CFrame.Angles(0, tNow * 0.95 + pv.plotId, 0)
							local prim = pv.trophySpinner.PrimaryPart
							if prim then
								prim.CFrame = targetCF
							else
								pv.trophySpinner:PivotTo(targetCF)
							end
						end
					end
				end

				-- Unified Shoreline 3D Pier Net Dipping Animation (frustum-culled + stepped!)
				local pn = pv.pierNet
				if pn and pn.arm and pn.arm.Parent then
					local netStep = if perfTier >= 2 then 4 elseif perfTier == 1 then 3 else 2
					if (aqFrameCounter + pv.plotId) % netStep == 0 then
						if pn.allCapped then
							pn.arm:PivotTo(pn.armBaseCF * CFrame.Angles(math.rad(14), 0, 0))
							pn.ripplePart.Transparency = 1
							for _, fb in ipairs(pn.haulFish) do
								fb.Transparency = 1
							end
						elseif isInCameraFrustum(cam, pn.armBaseCF.Position, 160) then
							local dipCycle = math.sin(tNow * (0.95 * pn.speedMult) + pv.plotId)
							local pitchDeg = -31 + dipCycle * 21
							pn.arm:PivotTo(pn.armBaseCF * CFrame.Angles(math.rad(pitchDeg), 0, 0))

							if dipCycle < -0.52 and pn.lastDipPhase >= -0.52 then
								pn.rippleAge = 0
							end
							pn.lastDipPhase = dipCycle

							if pn.rippleAge < 1.05 then
								pn.rippleAge += dt * netStep
								local frac = math.clamp(pn.rippleAge / 1.05, 0, 1)
								local dia = (2.6 + pn.tier * 0.7) + frac * (3.2 + pn.tier * 0.6)
								pn.ripplePart.Size = Vector3.new(0.08, dia, dia)
								pn.ripplePart.Transparency = 0.36 + frac * 0.64
							else
								pn.ripplePart.Transparency = 1
							end

							local showFish = dipCycle > 0.15
							for _, fb in ipairs(pn.haulFish) do
								fb.Transparency = if showFish then 0 else 1
							end
						end
					end
				end

				local aq = pv.aquarium
				if aq and #aq.swimmers > 0 then
					local aqPos = aq.waterCenterCF.Position
					local aqDist = if camPos then (camPos - aqPos).Magnitude else 0
					local isOwnAq = (tonumber(pv.plotModel:GetAttribute("OwnerUserId")) or 0) == localPlayer.UserId
					local maxDist = if perfTier >= 2 then (if isOwnAq then 68 else 55) elseif perfTier == 1 then (if isOwnAq then 85 else 75) else 95

					-- VFX Mode: 0 = Off, 1 = Sparkles only (Medium own), 2 = Full (High)
					local wantVfxMode = 0
					if perfTier == 0 and aqDist <= 95 then
						wantVfxMode = 2
					elseif perfTier == 1 and isOwnAq and aqDist <= 65 then
						wantVfxMode = 1
					end

					if (aqFrameCounter + pv.plotId) % 15 == 0 then
						for _, sw in ipairs(aq.swimmers) do
							if sw.vfxMode ~= wantVfxMode then
								sw.vfxMode = wantVfxMode
								local emOn = wantVfxMode >= 1
								local bmOn = wantVfxMode >= 2
								for _, em in ipairs(sw.vfxEmitters) do
									if em.Parent then
										em.Enabled = emOn and (wantVfxMode == 2 or em.Name ~= "TierGlowGradient")
									end
								end
								for _, bm in ipairs(sw.vfxBeams) do
									if bm.Parent then
										bm.Enabled = bmOn
									end
								end
							end
						end
					end

					if aqDist <= maxDist and isInCameraFrustum(cam, aqPos, 240) then
						local stepDiv: number
						local animateFullJoints = false
						if perfTier >= 2 then
							stepDiv = if isOwnAq then 4 else 7
							animateFullJoints = false
						elseif perfTier == 1 then
							stepDiv = if isOwnAq then 3 else 5
							animateFullJoints = false
						else
							if aqDist <= 48 then
								stepDiv = 2
								animateFullJoints = true
							else
								stepDiv = 4
								animateFullJoints = false
							end
						end

						if ((aqFrameCounter + pv.plotId) % stepDiv) == 0 then
							local centerCF = aq.waterCenterCF
							local bY = aq.swimBounds.Y
							for _, sw in ipairs(aq.swimmers) do
								if sw.model.Parent then
									local a = tNow * sw.speed + sw.phase
									local aNext = a + 0.12
									local bobAmp = if sw.swimStyle == "PuffBob" then 0.42 elseif sw.swimStyle == "FlatGlide" then 0.10 else 0.25
									local bobFreq = if sw.swimStyle == "PuffBob" then 2.8 else 1.6
									local lx = math.sin(a) * sw.rx
									local lz = math.sin(a * 2.0) * 0.5 * sw.rz
									local ly = sw.yFrac * bY + math.sin(a * bobFreq) * bobAmp

									local nx = math.sin(aNext) * sw.rx
									local nz = math.sin(aNext * 2.0) * 0.5 * sw.rz
									local ny = sw.yFrac * bY + math.sin(aNext * bobFreq) * bobAmp

									local worldPos = centerCF:PointToWorldSpace(Vector3.new(lx, ly, lz))
									local worldNext = centerCF:PointToWorldSpace(Vector3.new(nx, ny, nz))
									if (worldNext - worldPos).Magnitude > 0.001 then
										local cf = CFrame.lookAt(worldPos, worldNext)
										if sw.swimStyle == "FlatGlide" then
											cf *= CFrame.Angles(math.sin(tNow * 2.2 + sw.phase) * math.rad(6), 0, math.cos(tNow * 2.0 + sw.phase) * math.rad(7))
										elseif sw.swimStyle == "PuffBob" then
											cf *= CFrame.Angles(math.sin(tNow * 3.8 + sw.phase) * math.rad(9), 0, 0)
										elseif sw.swimStyle == "Dart" then
											cf *= CFrame.Angles(0, 0, math.cos(a * 2.0) * math.rad(12))
										end
										if sw.swimRig then
											local isPitch = sw.swimRig.tailAxis == "Pitch"
											local wagFreq = if isPitch then 3.2 elseif sw.swimStyle == "PuffBob" then 9.0 elseif sw.swimStyle == "Dart" then 8.5 elseif sw.swimStyle == "FlatGlide" then 4.2 else 6.5
											local wagDeg = if isPitch then 19 elseif sw.swimStyle == "FlatGlide" then 11 elseif sw.swimStyle == "Dart" then 20 else 16
											VoxelFishEngine.stepFastSwim(sw.swimRig, cf, tNow, sw.phase, wagFreq, math.rad(wagDeg), animateFullJoints)
										else
											sw.model:PivotTo(cf)
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end)

	-- Immediately apply Performance Tier changes to all plots' aquariums & display fish!
	local function refreshAllPlotsForPerf()
		for _, pv in pairs(plotsById) do
			refreshPlotVisuals(pv)
		end
	end
	localPlayer:GetAttributeChangedSignal("PerfTier"):Connect(refreshAllPlotsForPerf)

	-- 5 Lightweight Client-Only Ambient Boulevard Townsfolk (reusing 16-rig pool, zero server load!)
	task.spawn(function()
		local folder = getRigsFolder()
		local waited = 0
		while (not folder or folder:GetAttribute("RigsReady") ~= true) and waited < 15 do
			task.wait(0.5)
			waited += 0.5
			folder = getRigsFolder()
		end
		if not folder then
			return
		end

		-- Once CustomerRigs are ready, ensure every plot's Bag Merchant NPC has its R15 rig + backpack attached!
		for _, pv in pairs(plotsById) do
			local ownerId = tonumber(pv.plotModel:GetAttribute("OwnerUserId")) or 0
			syncBagMerchant(pv, ownerId == localPlayer.UserId)
		end

		local ambientSpecs = {
			{ rigIdx = 2, startX = -350, endX = 16, z = -5.6, speed = 8.5, dir = 1 },
			{ rigIdx = 5, startX = 12, endX = -340, z = 5.6, speed = 7.8, dir = -1 },
			{ rigIdx = 8, startX = -220, endX = 18, z = 5.2, speed = 8.2, dir = 1 },
			{ rigIdx = 11, startX = -60, endX = -360, z = -5.2, speed = 7.4, dir = -1 },
			{ rigIdx = 14, startX = -150, endX = 16, z = -4.2, speed = 9.0, dir = 1 },
		}

		local ambientRigs: { { rig: Model, hrp: BasePart, hipY: number, curX: number, dir: number, z: number, speed: number } } = {}
		for _, sp in ipairs(ambientSpecs) do
			local rig = acquireRig(sp.rigIdx)
			if rig then
				rig.Name = "AmbientTownsfolk_" .. tostring(sp.rigIdx)
				local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = rig:FindFirstChildOfClass("Humanoid")
				if hrp and hum then
					local hipY = 3.6 + hum.HipHeight + hrp.Size.Y * 0.5
					rig.Parent = visualsRoot
					local anim = hum:FindFirstChildOfClass("Animator")
					if anim then
						pcall(function()
							local track = anim:LoadAnimation(walkAnimObj)
							track.Looped = true
							track:Play()
						end)
					end
					table.insert(ambientRigs, {
						rig = rig,
						hrp = hrp,
						hipY = hipY,
						curX = sp.startX,
						dir = sp.dir,
						z = sp.z,
						speed = sp.speed,
					})
				else
					rig:Destroy()
				end
			end
			task.wait(0.1)
		end

		if #ambientRigs > 0 then
			local minX, maxX = -365, 20
			local blvdCenter = Vector3.new(-160, 4, 0)
			local ambFrame = 0
			local function syncAmbientVisibility()
				local hide = getPerfTier() >= 2
				for _, ar in ipairs(ambientRigs) do
					if ar.rig then
						ar.rig.Parent = if hide then nil else visualsRoot
					end
				end
			end
			syncAmbientVisibility()
			localPlayer:GetAttributeChangedSignal("PerfTier"):Connect(syncAmbientVisibility)
			RunService.RenderStepped:Connect(function(dt)
				ambFrame += 1
				local tier = getPerfTier()
				if tier >= 2 then
					return
				end
				if tier == 1 and (ambFrame % 2 ~= 0) then
					return
				end
				local cam = workspace.CurrentCamera
				local maxDist = if tier == 1 then 120 else 220
				if cam and (cam.CFrame.Position - blvdCenter).Magnitude > maxDist then
					return
				end
				local stepDt = if tier == 1 then dt * 2 else dt
				for _, ar in ipairs(ambientRigs) do
					if ar.rig.Parent then
						ar.curX += ar.dir * ar.speed * stepDt
						if ar.curX >= maxX then
							ar.curX = maxX
							ar.dir = -1
						elseif ar.curX <= minX then
							ar.curX = minX
							ar.dir = 1
						end
						local pos = Vector3.new(ar.curX, ar.hipY, ar.z)
						ar.hrp.CFrame = CFrame.lookAt(pos, pos + Vector3.new(ar.dir, 0, 0))
					end
				end
			end)
		end
	end)

	-- Spawn Public Harbor Plaza Side-Space Showcase Pedestals (Shop Rod Stands & Coastal Trophy Displays!)
	task.spawn(function()
		task.wait(1.0)
		local plazaFolder = Instance.new("Folder")
		plazaFolder.Name = "PlazaSideDisplays"
		plazaFolder.Parent = visualsRoot

		local shopRef = workspace:FindFirstChild("ShopStall", true)
		local shopPos: Vector3
		if shopRef and shopRef:IsA("BasePart") then
			shopPos = shopRef.Position
		elseif shopRef and shopRef:IsA("Model") then
			shopPos = shopRef:GetPivot().Position
		else
			shopPos = Vector3.new(38.5, 5.6, 0.0)
		end
		local groundY = 3.72
		-- Prestige Rod Showcase Stands cleanly framing the Harbor Shop wings
		HarborPropBuilder.buildPlazaRodPedestal(CFrame.new(shopPos.X - 9.5, groundY, shopPos.Z - 14.5), "CaptainRod", "⚓ Harbor Captain Rod").Parent = plazaFolder
		HarborPropBuilder.buildPlazaRodPedestal(CFrame.new(shopPos.X - 9.5, groundY, shopPos.Z + 14.5), "GoldenBrickRod", "★ Golden Brick Rod").Parent = plazaFolder
		HarborPropBuilder.buildPlazaRodPedestal(CFrame.new(shopPos.X + 1.5, groundY, shopPos.Z + 22.0), "PrismaticIndexRod", "🌈 Prismatic Index Rod").Parent = plazaFolder

		-- Clean Coastal Harbor Barrel & Supply Crate Cluster where the retired Fusion Station stood (zero prompts!)
		local coastalCluster = HarborPropBuilder.buildPlazaCoastalPropCluster
		if type(coastalCluster) == "function" then
			coastalCluster(CFrame.new(28, groundY, 24.5)).Parent = plazaFolder
		end

		-- Flush Visual Harbor Teleport Pad at central Harbor Plaza (East Dock stays clean for Captain Maris & Shipwright Booth!)
		for _, st in ipairs(StationsConfig.List) do
			if st.id == "HarborPlaza" then
				local padPos = st.fallbackPos
				local padY = groundY + 0.04
				local builtPad = HarborPropBuilder.buildTeleportPad(CFrame.new(padPos.X, padY, padPos.Z), st.color, st.displayName)
				builtPad.model.Parent = plazaFolder

				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "TeleportPadPrompt"
				prompt.ObjectText = st.displayName
				prompt.ActionText = "Harbor Travel"
				prompt.MaxActivationDistance = 12
				prompt.HoldDuration = 0
				prompt.RequiresLineOfSight = false
				prompt.Style = Enum.ProximityPromptStyle.Custom
				prompt.Parent = builtPad.promptPart
				prompt.Triggered:Connect(function()
					UIState.openMenu("Teleport")
				end)
			end
		end
	end)

	-- Refresh owner-only markers AND belt-and-suspenders full own-plot visual refresh on StateSync (guarantees Stall/Dock/Aquarium tiers on relog!)
	Net.get("ChestDelivered").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			local pid = tonumber(payload.plotId) or 0
			local moved = tonumber(payload.moved) or 0
			if pid > 0 and moved > 0 then
				animatePlotChestArrival(pid, moved)
			end
		end
	end)

	State.onChanged(function()
		local ownId = State.getPlotId()
		if ownId > 0 and plotsById[ownId] then
			refreshPlotVisuals(plotsById[ownId])
		end
	end)
end

return PlotController
