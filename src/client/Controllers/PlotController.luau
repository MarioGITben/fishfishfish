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
local RodsConfig = require(Shared.Config.Rods)
local CustomersConfig = require(Shared.Config.Customers)
local RarityConfig = require(Shared.Config.Rarity)
local TradeConfig = require(Shared.Config.Trade)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)

local State = require(script.Parent.Parent.State)
local EffectsController = require(script.Parent.EffectsController)

type BuiltRod = {
	model: Model,
	tipPivot: Model,
	tipPivotRestCF: CFrame,
	tipPart: BasePart,
	bobber: Part,
	waterPos: Vector3,
}

type PlotVisuals = {
	plotId: number,
	plotModel: Model,
	folder: Folder,
	rods: { [number]: BuiltRod },
	autoRodIds: { [number]: string },
	autoRodPrompts: { [number]: ProximityPrompt },
	bagMerchantModel: Model?,
	bagMerchantPrompt: ProximityPrompt?,
	bagMerchantBaseCF: CFrame?,
	aquarium: {
		model: Model,
		level: number,
		prompt: ProximityPrompt,
		waterCenterCF: CFrame,
		swimBounds: Vector3,
		signLabel: TextLabel,
		swimmers: { {
			uid: string,
			model: Model,
			tailWag: VoxelFishEngine.TailWagState?,
			swimStyle: string,
			phase: number,
			speed: number,
			yFrac: number,
			rx: number,
			rz: number,
		} },
		lastFishJson: string,
	}?,
	tradeStall: {
		model: Model,
		prompt: ProximityPrompt,
		signLabel: TextLabel,
		signStroke: UIStroke,
		beaconParts: { BasePart },
		beaconLight: PointLight,
		beaconParticles: ParticleEmitter,
		displayPads: { CFrame },
		displayItems: { { model: Model, baseCF: CFrame, phase: number } },
		lastListingsJson: string,
	}?,
	bucket: {
		model: Model,
		level: number,
		fishLayers: { BasePart },
		billboardBg: Frame,
		billboardLabel: TextLabel,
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

local function isPlotWithinRenderDistance(plotModel: Model): boolean
	local cam = workspace.CurrentCamera
	if not cam then
		return true
	end
	local ref = plotModel.PrimaryPart or plotModel:FindFirstChild("MarketCounter", true)
	if not ref or not ref:IsA("BasePart") then
		return false
	end
	return (cam.CFrame.Position - ref.Position).Magnitude <= CustomersConfig.MaxRenderDistance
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

local function getPart(plotModel: Model, name: string): BasePart?
	local found = plotModel:FindFirstChild(name, true)
	if found and found:IsA("BasePart") then
		return found
	end
	return nil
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
	if pv.tradeStall then
		for _, item in ipairs(pv.tradeStall.displayItems) do
			if item.model.Parent then
				item.model:Destroy()
			end
		end
		pv.tradeStall.model:Destroy()
		pv.tradeStall = nil
	end
	if pv.bucket then
		pv.bucket.model:Destroy()
		pv.bucket = nil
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
		prompt.ObjectText = "Bag Merchant"
		prompt.ActionText = "Buy Bags"
		prompt.MaxActivationDistance = 15
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Enabled = isOwner
		prompt.Parent = stand.promptPart

		container.Parent = pv.folder
		pv.bagMerchantModel = container
		pv.bagMerchantPrompt = prompt
	else
		attachBagMerchantRig(pv.bagMerchantModel, npcCF)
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
		-- Placed cleanly on the wide-open LEFT-side lawn with generous clearance for the bigger Aquarium tiers!
		local tankCF = counter.CFrame * CFrame.new(35.5, -1.65, -2.5) * CFrame.Angles(0, math.rad(-15), 0)
		local built = HarborPropBuilder.buildAquariumTank(tankCF, lvl)
		built.model.Parent = pv.folder

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AquariumPrompt"
		prompt.ObjectText = "Fish Aquarium"
		prompt.ActionText = "Open Tank"
		prompt.MaxActivationDistance = 16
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
			signLabel = built.signLabel,
			swimmers = {},
			lastFishJson = "",
		}
	end

	local aq = pv.aquarium
	if not aq then
		return
	end
	aq.prompt.Enabled = isOwner
	local bonusStr = if bonusPct > 0 then string.format(" • +%d%% Market", bonusPct) else ""
	aq.signLabel.Text = string.format("🐠 AQUARIUM Lv.%d (%d/%d)%s", lvl, count, capacity, bonusStr)

	-- Rebuild animated swimming 3D fish models whenever stored fish list changes
	if aq.lastFishJson ~= fishJson then
		aq.lastFishJson = fishJson
		for _, sw in ipairs(aq.swimmers) do
			if sw.model.Parent then
				sw.model:Destroy()
			end
		end
		table.clear(aq.swimmers)

		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, fishJson)
		if ok and type(decoded) == "table" then
			local bounds = aq.swimBounds
			for idx, item in ipairs(decoded) do
				if type(item) == "table" and type(item.fishId) == "string" then
					local fishModel = BrickFishBuilder.build(item.fishId, item.mutation)
					-- Big, vibrant Aquarium showcase scale (~2.1x larger than before!) so every fish stands out boldly!
					local scaleFactor = math.clamp(0.78 + math.sqrt(tonumber(item.weight) or 1) * 0.095, 0.78, 1.32)
					scaleModelAroundPrimary(fishModel, scaleFactor)
					local tailWag = VoxelFishEngine.captureTailWagState(fishModel)
					-- Strip PointLight on aquarium swimmers (keeps lighting soft & clean; keep subtle Highlight for crisp fish silhouette!)
					local hl = fishModel:FindFirstChildOfClass("Highlight")
					if hl then
						hl.FillTransparency = 1
						hl.OutlineTransparency = 0.35
					end
					if fishModel.PrimaryPart then
						for _, child in ipairs(fishModel.PrimaryPart:GetChildren()) do
							if child:IsA("PointLight") then
								child:Destroy()
							end
						end
					end
					-- Soft sparkle trail on Rare+ / mutated trophy swimmers!
					if (item.rarity == "Rare" or item.rarity == "Epic" or item.rarity == "Legendary" or item.rarity == "Mythic" or item.mutation) and fishModel.PrimaryPart then
						local sp = Instance.new("ParticleEmitter")
						sp.Color = ColorSequence.new(Color3.fromRGB(255, 240, 146), Color3.fromRGB(134, 242, 255))
						sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.24), NumberSequenceKeypoint.new(1, 0) })
						sp.Lifetime = NumberRange.new(0.45, 0.85)
						sp.Rate = 5
						sp.Speed = NumberRange.new(0.2, 0.6)
						sp.Parent = fishModel.PrimaryPart
					end
					fishModel.Parent = pv.folder

					local swimStyle = tostring(fishModel:GetAttribute("SwimStyle") or "Wiggle")
					-- Collision-free depth & height swim lanes so big fish never clip through glass or overlap each other!
					local totalSwimmers = math.max(1, #decoded)
					local frac = if totalSwimmers == 1 then 0.5 else ((idx - 1) / (totalSwimmers - 1))
					local baseSpeed = 0.54 + (idx % 4) * 0.11
					local yFrac = -0.62 + frac * 1.24
					if swimStyle == "FlatGlide" then
						baseSpeed *= 0.72
						yFrac = -0.68 + frac * 0.28 -- flatfish hug the lower sandy tank floor!
					elseif swimStyle == "PuffBob" then
						baseSpeed *= 0.78
					elseif swimStyle == "Dart" then
						baseSpeed *= 1.22
					end
					local laneDepthFrac = 0.38 + ((idx % 3) * 0.18)
					table.insert(aq.swimmers, {
						uid = tostring(item.uid or idx),
						model = fishModel,
						tailWag = tailWag,
						swimStyle = swimStyle,
						phase = idx * 1.73,
						speed = baseSpeed,
						yFrac = yFrac,
						rx = math.max(1.6, bounds.X * (0.46 + ((idx * 17) % 34) / 100)),
						rz = math.max(1.0, bounds.Z * laneDepthFrac),
					})
				end
			end
		end
	end
end

local function syncTradeStall(
	pv: PlotVisuals,
	ownerName: string,
	listingCount: number,
	listingsJson: string,
	tagline: string,
	topRarity: string,
	isOwner: boolean
)
	local counter = getPart(pv.plotModel, "MarketCounter")
	if not counter then
		return
	end

	if not pv.tradeStall then
		local stallCF = counter.CFrame * TradeConfig.StallOffsetFromCounter
		local built = HarborPropBuilder.buildTradeStall(stallCF)
		built.model.Parent = pv.folder

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TradeStallPrompt"
		prompt:SetAttribute("PlotId", pv.plotId)
		prompt:SetAttribute("IsOwner", isOwner)
		prompt.ObjectText = "Player Trade Stall"
		prompt.ActionText = if isOwner then "Manage Stall" else "Browse & Buy"
		prompt.MaxActivationDistance = TradeConfig.ClientPromptDistance
		prompt.HoldDuration = 0
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Enabled = true -- Enabled for ALL players (owner AND visitors)!
		prompt.Parent = built.promptPart

		pv.tradeStall = {
			model = built.model,
			prompt = prompt,
			signLabel = built.signLabel,
			signStroke = built.signStroke,
			beaconParts = built.beaconParts,
			beaconLight = built.beaconLight,
			beaconParticles = built.beaconParticles,
			displayPads = built.displayPads,
			displayItems = {},
			lastListingsJson = "",
		}
	end

	local ts = pv.tradeStall
	if not ts then
		return
	end

	ts.prompt:SetAttribute("PlotId", pv.plotId)
	ts.prompt:SetAttribute("IsOwner", isOwner)
	ts.prompt:SetAttribute("OwnerName", ownerName)
	ts.prompt:SetAttribute("ListingCount", listingCount)
	ts.prompt.Enabled = true
	local cleanOwner = if ownerName ~= "" then ownerName else ("Plot " .. tostring(pv.plotId))
	if isOwner then
		ts.prompt.ObjectText = string.format("Your Trade Stall (%d/%d)", listingCount, TradeConfig.MaxListings)
		ts.prompt.ActionText = "Manage Stall"
	else
		ts.prompt.ObjectText = string.format("%s's Trade Stall (%d/%d)", cleanOwner, listingCount, TradeConfig.MaxListings)
		ts.prompt.ActionText = if listingCount > 0 then "Browse & Buy" else "View Stall"
	end

	-- Rebuild 3D displayed Fish & Potion models whenever listings change
	local minPrice: number? = nil
	local decodedList: any = nil
	local okDec, parsed = pcall(HttpService.JSONDecode, HttpService, listingsJson)
	if okDec and type(parsed) == "table" then
		decodedList = parsed
		for _, item in ipairs(parsed) do
			if type(item) == "table" then
				local p = tonumber(item.price)
				if p and (not minPrice or p < minPrice) then
					minPrice = p
				end
			end
		end
	end

	-- Overhead Sign + Rarity Glow Beacon (world-first visual discovery along Harbor Boulevard!)
	local accentColor = Color3.fromRGB(122, 92, 186)
	local beaconRate = 0
	local rarityBanner = ""
	if listingCount > 0 then
		accentColor = Color3.fromRGB(246, 198, 52)
		if topRarity == "Mythic" then
			accentColor = RarityConfig.Tiers.Mythic.color
			beaconRate = 14
			rarityBanner = "★ MYTHIC FOR SALE!\n"
		elseif topRarity == "Legendary" then
			accentColor = RarityConfig.Tiers.Legendary.color
			beaconRate = 10
			rarityBanner = "★ LEGENDARY FOR SALE!\n"
		elseif topRarity == "Mutated" then
			accentColor = Color3.fromRGB(192, 98, 255)
			beaconRate = 8
			rarityBanner = "✨ MUTATED FOR SALE!\n"
		elseif topRarity == "Epic" then
			accentColor = RarityConfig.Tiers.Epic.color
			beaconRate = 4
		end
	end

	ts.signStroke.Color = accentColor
	ts.beaconLight.Color = accentColor
	ts.beaconLight.Brightness = if listingCount > 0 then (if beaconRate >= 8 then 1.55 else 0.95) else 0.25
	ts.beaconParticles.Color = ColorSequence.new(accentColor, Color3.fromRGB(255, 250, 210))
	ts.beaconParticles.Rate = beaconRate
	for _, bp in ipairs(ts.beaconParts) do
		bp.Color = accentColor
	end

	if listingCount > 0 then
		local subLine = if tagline ~= "" then tagline elseif minPrice then string.format("%d/%d Listed • From %s", listingCount, TradeConfig.MaxListings, Format.money(minPrice)) else string.format("%d/%d Listed", listingCount, TradeConfig.MaxListings)
		ts.signLabel.Text = string.format("%s🤝 %s's Stall\n%s", rarityBanner, cleanOwner, subLine)
		ts.signLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	else
		ts.signLabel.Text = string.format("🤝 %s's Trade Stall\n%s", cleanOwner, if tagline ~= "" then tagline else "No items listed yet")
		ts.signLabel.TextColor3 = Color3.fromRGB(196, 200, 220)
	end

	if ts.lastListingsJson ~= listingsJson then
		ts.lastListingsJson = listingsJson
		for _, old in ipairs(ts.displayItems) do
			if old.model.Parent then
				old.model:Destroy()
			end
		end
		table.clear(ts.displayItems)

		if type(decodedList) == "table" then
			for idx, item in ipairs(decodedList) do
				local padCF = ts.displayPads[idx]
				if not padCF or type(item) ~= "table" then
					break
				end
				local propModel: Model? = nil
				if item.itemType == "Fish" and type(item.fish) == "table" and type(item.fish.fishId) == "string" then
					local fm = BrickFishBuilder.build(item.fish.fishId, item.fish.mutation)
					scaleModelAroundPrimary(fm, 0.40)
					propModel = fm
				elseif item.itemType == "Potion" and type(item.potionId) == "string" then
					propModel = HarborPropBuilder.buildPotionDisplayModel(item.potionId)
				end
				if propModel then
					propModel:PivotTo(padCF)
					propModel.Parent = pv.folder
					table.insert(ts.displayItems, {
						model = propModel,
						baseCF = padCF,
						phase = idx * 1.15,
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

local STALL_PALETTES = {
	[1] = {
		counter = Color3.fromRGB(186, 122, 62),
		counterMat = Enum.Material.SmoothPlastic,
		post = Color3.fromRGB(148, 88, 40),
		postMat = Enum.Material.SmoothPlastic,
		stripeA = Color3.fromRGB(214, 62, 56),
		stripeB = Color3.fromRGB(224, 218, 206),
		awningMat = Enum.Material.SmoothPlastic,
	},
	[2] = {
		counter = Color3.fromRGB(182, 194, 208),
		counterMat = Enum.Material.Concrete,
		post = Color3.fromRGB(218, 222, 228),
		postMat = Enum.Material.SmoothPlastic,
		stripeA = Color3.fromRGB(36, 142, 216),
		stripeB = Color3.fromRGB(224, 218, 206),
		awningMat = Enum.Material.SmoothPlastic,
	},
	[3] = {
		counter = Color3.fromRGB(108, 60, 38),
		counterMat = Enum.Material.WoodPlanks,
		post = Color3.fromRGB(76, 42, 26),
		postMat = Enum.Material.SmoothPlastic,
		stripeA = Color3.fromRGB(26, 156, 150),
		stripeB = Color3.fromRGB(232, 186, 52),
		awningMat = Enum.Material.SmoothPlastic,
	},
	[4] = {
		counter = Color3.fromRGB(26, 48, 104),
		counterMat = Enum.Material.Marble,
		post = Color3.fromRGB(232, 186, 46),
		postMat = Enum.Material.Metal,
		stripeA = Color3.fromRGB(28, 60, 140),
		stripeB = Color3.fromRGB(232, 186, 46),
		awningMat = Enum.Material.Metal,
	},
}

local function restyleBaseStallParts(plotModel: Model, level: number): boolean
	local theme = STALL_PALETTES[math.clamp(level, 1, 4)] or STALL_PALETTES[1]
	local styledAny = false
	for _, desc in ipairs(plotModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc.Name == "MarketCounter" then
				desc.Color = theme.counter
				desc.Material = theme.counterMat
				styledAny = true
			elseif string.sub(desc.Name, 1, 9) == "StallPost" then
				desc.Color = theme.post
				desc.Material = theme.postMat
				styledAny = true
			elseif string.sub(desc.Name, 1, 7) == "Awning_" then
				local idx = tonumber(string.sub(desc.Name, 8)) or 0
				desc.Color = if (idx % 2 == 0) then theme.stripeA else theme.stripeB
				desc.Material = theme.awningMat
				styledAny = true
			end
		end
	end
	return styledAny
end

local function syncMarketUpgrades(pv: PlotVisuals, customerLevel: number)
	local safeLvl = math.clamp(customerLevel, 1, 4)
	local counter = getPart(pv.plotModel, "MarketCounter")
	-- Always restyle base stall parts if present (prevents StreamingEnabled from leaving base parts stuck on Tier 1 after relog!)
	if counter then
		restyleBaseStallParts(pv.plotModel, safeLvl)
	end
	if pv.marketUpgradeLevel == safeLvl and (safeLvl <= 1 or (pv.marketUpgradeProps and pv.marketUpgradeProps.Parent)) then
		return
	end
	if pv.marketUpgradeProps then
		pv.marketUpgradeProps:Destroy()
		pv.marketUpgradeProps = nil
	end
	if not counter then
		-- Wait until MarketCounter streams in; DescendantAdded will re-invoke syncMarketUpgrades!
		pv.marketUpgradeLevel = 0
		return
	end
	pv.marketUpgradeLevel = safeLvl
	if safeLvl > 1 then
		local built = HarborPropBuilder.buildMarketUpgrades(counter.CFrame, safeLvl)
		if built then
			built.Parent = pv.folder
			pv.marketUpgradeProps = built
		end
	end
end

local function syncCashPile(pv: PlotVisuals, cash: number)
	if not pv.cashPile then
		local reg = getPart(pv.plotModel, "CashRegister")
		if not reg then
			return
		end
		local regCF = reg.CFrame * CFrame.new(0, reg.Size.Y * 0.5, 0)
		local built = HarborPropBuilder.buildCashPile(regCF)
		built.model.Parent = pv.folder
		pv.cashPile = built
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

local function syncStockDisplay(pv: PlotVisuals, stockJson: string)
	local ok, list = pcall(HttpService.JSONDecode, HttpService, stockJson)
	if not ok or type(list) ~= "table" then
		list = {}
	end

	local desiredByUid: { [string]: any } = {}
	for _, item in ipairs(list) do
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

	for _, item in ipairs(list) do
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

			local slotPart = getPart(pv.plotModel, "DisplaySlot_" .. tostring(freeSlot))
			local targetCF: CFrame
			if slotPart then
				targetCF = slotPart.CFrame * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, math.rad(90), 0)
			else
				local col = (freeSlot - 1) % 6
				local row = math.floor((freeSlot - 1) / 6)
				local localOff = Vector3.new(-4.5 + col * 1.8, counter.Size.Y * 0.5 + 0.55, -1.0 + row * 2.0)
				targetCF = counter.CFrame * CFrame.new(localOff) * CFrame.Angles(0, math.rad(90), 0)
			end

			local fishModel = BrickFishBuilder.build(item.fishId, item.mutation)
			scaleModelAroundPrimary(fishModel, 0.42)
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
	local plankMat = if tier == 3 then Enum.Material.Metal else Enum.Material.SmoothPlastic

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
		restyleBaseStallParts(pv.plotModel, 1)
		syncOwnerMarkers(pv, false)
		return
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
	local ownerName = tostring(pv.plotModel:GetAttribute("OwnerName") or "")
	local tradeCount = tonumber(pv.plotModel:GetAttribute("TradeListingCount")) or 0
	local tradeJson = tostring(pv.plotModel:GetAttribute("TradeListingsJson") or "[]")
	local tradeTagline = tostring(pv.plotModel:GetAttribute("TradeTagline") or "")
	local tradeTopRarity = tostring(pv.plotModel:GetAttribute("TradeTopRarity") or "")

	syncRods(pv, autoRods, spotRodIds, spotRodLevels, isOwner)
	syncBagMerchant(pv, isOwner)
	syncAquarium(pv, aqLevel, aqCount, aqCap, aqBonusPct, aqFishJson, isOwner)
	syncTradeStall(pv, ownerName, tradeCount, tradeJson, tradeTagline, tradeTopRarity, isOwner)
	syncBucket(pv, bucketCount, bucketCap, bucketLevel)
	syncMarketUpgrades(pv, customerLevel)
	syncCashPile(pv, registerCash)
	syncStockDisplay(pv, stockJson)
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
-- SPRING AUTO ROD ANIMATION & FLYING FISH INTO BUCKET
-- ============================================================================
local function animateSpringRod(rod: BuiltRod)
	local restCF = rod.tipPivotRestCF
	local startTime = os.clock()
	local duration = 0.72

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startTime
		if elapsed >= duration or not rod.tipPivot.Parent then
			conn:Disconnect()
			if rod.tipPivot.Parent then
				rod.tipPivot:PivotTo(restCF)
			end
			return
		end

		-- Dip slightly down on bite, then SNAP sharply up like a real spring-loaded fishing rod, then settle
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

		rod.tipPivot:PivotTo(restCF * CFrame.Angles(math.rad(angleDeg), 0, 0))
	end)
end

local function flyFishToBucket(plotModel: Model, startPos: Vector3, fishId: string, mutation: string?)
	local bucketPad = getPart(plotModel, "BucketPad")
	if not bucketPad then
		return
	end

	local endPos = bucketPad.Position + Vector3.new(0, 3.6, 0)
	local fishModel = BrickFishBuilder.build(fishId, mutation)
	scaleModelAroundPrimary(fishModel, 0.6)
	fishModel.Parent = visualsRoot

	local startTime = os.clock()
	local duration = 0.75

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
		local arcY = 8.5 * math.sin(t * math.pi)
		pos = Vector3.new(pos.X, pos.Y + arcY, pos.Z)
		fishModel:PivotTo(CFrame.new(pos) * CFrame.Angles(t * math.pi * 2.5, t * math.pi, 0))
	end)
end

local function flyCoinToRegister(fromPos: Vector3, toPos: Vector3, value: number)
	local coin = Instance.new("Part")
	coin.Name = "FlyingCoin"
	coin.Shape = Enum.PartType.Cylinder
	coin.Size = Vector3.new(0.28, 1.1, 1.1)
	coin.Color = Palette.Colors.Highlight
	coin.Material = Enum.Material.Neon
	coin.Anchored = true
	coin.CanCollide = false
	coin.CanQuery = false
	coin.Parent = visualsRoot

	local startTime = os.clock()
	local duration = 0.45

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - startTime) / duration
		if t >= 1 or not coin.Parent then
			conn:Disconnect()
			if coin.Parent then
				coin:Destroy()
			end
			EffectsController.spawnFloatingText(toPos + Vector3.new(0, 3.0, 0), "+" .. Format.money(value), Palette.Colors.Success)
			return
		end
		local pos = fromPos:Lerp(toPos, t)
		pos = Vector3.new(pos.X, pos.Y + 3.5 * math.sin(t * math.pi), pos.Z)
		coin.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * math.pi * 4, math.rad(90))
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

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if npc.released or npc.walkToken ~= myToken or not npc.rig.Parent then
			conn:Disconnect()
			return
		end

		local t = math.clamp((os.clock() - startTime) / safeDuration, 0, 1)
		local pos = startPos:Lerp(endPos, t)
		local cf = CFrame.lookAt(pos, pos + moveLookOffset)
		npc.hrp.CFrame = cf

		if t >= 1 then
			conn:Disconnect()
			if faceAtEnd then
				local toTarget = Vector3.new(faceAtEnd.X - endPos.X, 0, faceAtEnd.Z - endPos.Z)
				if toTarget.Magnitude > 0.05 then
					npc.hrp.CFrame = CFrame.lookAt(endPos, endPos + toTarget.Unit)
				end
			end
			if onDone then
				onDone()
			end
		end
	end)
end

local function attachFishToNpcHand(npc: ActiveNpc, fishId: string, mutation: string?)
	local rightHand = npc.rig:FindFirstChild("RightHand") or npc.rig:FindFirstChild("Right Arm")
	if not rightHand or not rightHand:IsA("BasePart") then
		return
	end

	local fishModel = BrickFishBuilder.build(fishId, mutation)
	scaleModelAroundPrimary(fishModel, 0.36)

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

	-- Exact non-overlapping counter slot positioning across the wide 15-stud counter (supports 3 or 4 slots!)
	local slotSpacing = if maxSlots >= 4 then 3.5 else 4.2
	local slotOffset = (slotIndex - (maxSlots + 1) * 0.5) * slotSpacing
	local hipY = hum.HipHeight + hrp.Size.Y * 0.5

	-- Smooth 2-segment Boulevard Walk-In: stroll down the boulevard -> turn cleanly into Market Courtyard -> assigned slot!
	local blvdStart = Vector3.new(entrance.Position.X - 14, entrance.Position.Y + hipY, entrance.Position.Z)
	local turnPoint = Vector3.new(counterSpot.Position.X + slotOffset, entrance.Position.Y + hipY, entrance.Position.Z)
	local destPos = Vector3.new(counterSpot.Position.X + slotOffset, counterSpot.Position.Y + hipY, counterSpot.Position.Z)

	hrp.CFrame = CFrame.new(blvdStart)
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
	end

	local lookTarget = if counterPart then counterPart.Position else nil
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

	-- Coin flying into the Cash Register
	if pv and totalValue > 0 and isPlotWithinRenderDistance(pv.plotModel) then
		local reg = getPart(pv.plotModel, "CashRegister")
		local fromPos = if npc and npc.hrp then (npc.hrp.Position + Vector3.new(0, 1.5, 0))
			elseif reg then (reg.Position + Vector3.new(0, 2, -4))
			else nil
		if reg and fromPos then
			flyCoinToRegister(fromPos, reg.Position + Vector3.new(0, 1.6, 0), totalValue)
		end
	end

	-- NPC picks up the bought fish, shows expressive reaction + hop, and strolls back out onto the boulevard!
	if npc and not npc.released then
		if type(payload.leadFishId) == "string" and totalValue > 0 then
			attachFishToNpcHand(npc, payload.leadFishId, payload.leadMutation)

			-- Expressive reaction bubble & happy springy hop!
			local isVip = payload.isVip == true
			local isInDemand = payload.isInDemand == true
			local hasMut = type(payload.leadMutation) == "string"
			local isRare = type(payload.leadRarity) == "string" and RarityConfig.RareOrBetter[payload.leadRarity] == true

			if isVip then
				showNpcReactionBubble(npc, "⭐ VIP TIP +25%!", Palette.Colors.Highlight)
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
		if exitPart then
			local curPos = npc.hrp.Position
			local hum = npc.rig:FindFirstChildOfClass("Humanoid")
			local hipY = if hum then (hum.HipHeight + npc.hrp.Size.Y * 0.5) else 3
			local turnOut = Vector3.new(curPos.X, exitPart.Position.Y + hipY, exitPart.Position.Z)
			local exitPos = Vector3.new(exitPart.Position.X + 14, exitPart.Position.Y + hipY, exitPart.Position.Z)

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

	if rodIndex >= 1 then
		local rod = pv.rods[rodIndex]
		if rod then
			animateSpringRod(rod)
			EffectsController.spawnSplash(rod.waterPos, 1.1)
			flyFishToBucket(pv.plotModel, rod.waterPos, fishId, mutation)
		end
	else
		-- Net catch -> fly from plot water into bucket
		local water = getPart(pv.plotModel, "PlotWater")
		if water then
			local startPos = Vector3.new(water.Position.X + 6, water.Position.Y + water.Size.Y * 0.5, water.Position.Z + 8)
			EffectsController.spawnSplash(startPos, 0.9)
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
		rods = {},
		autoRodIds = {},
		autoRodPrompts = {},
		bagMerchantModel = nil,
		bagMerchantPrompt = nil,
		bagMerchantBaseCF = nil,
		aquarium = nil,
		tradeStall = nil,
		bucket = nil,
		marketUpgradeProps = nil,
		marketUpgradeLevel = 0,
		cashPile = nil,
		berthRing = nil,
		ownGlowBar = nil,
		dockTier = 0,
		displayFishByUid = {},
		usedSlots = {},
	}
	plotsById[plotId] = pv

	plotModel.AttributeChanged:Connect(function()
		refreshPlotVisuals(pv)
	end)

	-- StreamingEnabled safety: refresh whenever key stall/pier/plot parts stream in after relog!
	plotModel.DescendantAdded:Connect(function(desc)
		local n = desc.Name
		if n == "BucketPad" or n == "CashRegister" or n == "MarketCounter"
			or string.sub(n, 1, 7) == "RodSpot"
			or string.sub(n, 1, 7) == "Awning_"
			or string.sub(n, 1, 9) == "StallPost"
			or string.sub(n, 1, 10) == "PierPlank_"
		then
			task.defer(refreshPlotVisuals, pv)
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

	-- Smooth animated water shimmer scroll across all ocean & plot water surfaces
	local waterTextures: { Texture } = {}
	local function trackWaterTex(inst: Instance)
		if inst:IsA("Texture") then
			table.insert(waterTextures, inst)
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("AnimatedWaterTexture")) do
		trackWaterTex(inst)
	end
	CollectionService:GetInstanceAddedSignal("AnimatedWaterTexture"):Connect(trackWaterTex)

	RunService.RenderStepped:Connect(function(dt)
		for i = #waterTextures, 1, -1 do
			local tex = waterTextures[i]
			if not tex.Parent then
				table.remove(waterTextures, i)
			else
				tex.OffsetStudsU = (tex.OffsetStudsU + dt * 1.15) % tex.StudsPerTileU
				tex.OffsetStudsV = (tex.OffsetStudsV + dt * 0.72) % tex.StudsPerTileV
			end
		end

		-- Smoothly animate 3D Aquarium fish & gentle Bag Merchant idle breathing bob!
		local tNow = os.clock()
		for _, pv in pairs(plotsById) do
			if isPlotWithinRenderDistance(pv.plotModel) then
				-- Gentle idle sway/bob for the friendly Bag Merchant NPC so they feel alive!
				if pv.bagMerchantModel and pv.bagMerchantBaseCF then
					local rig = pv.bagMerchantModel:FindFirstChild("MerchantRig")
					if rig and rig:IsA("Model") then
						local bob = math.sin(tNow * 2.2 + pv.plotId * 1.1) * 0.08
						local sway = math.sin(tNow * 1.1 + pv.plotId) * math.rad(5)
						rig:PivotTo(pv.bagMerchantBaseCF * CFrame.new(0, 3.0 + bob, 0) * CFrame.Angles(0, sway, 0))
					end
				end

				local aq = pv.aquarium
				if aq and #aq.swimmers > 0 then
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
								sw.model:PivotTo(cf)
								if sw.tailWag then
									local wagFreq = if sw.swimStyle == "PuffBob" then 9.0 elseif sw.swimStyle == "Dart" then 8.5 elseif sw.swimStyle == "FlatGlide" then 4.2 else 6.5
									local wagDeg = if sw.swimStyle == "FlatGlide" then 11 elseif sw.swimStyle == "Dart" then 20 else 16
									VoxelFishEngine.applyTailWag(sw.tailWag, math.sin(tNow * wagFreq + sw.phase) * math.rad(wagDeg))
								end
							end
						end
					end
				end

				-- Gentle showcase hover + rotation for 3D Fish & Potions displayed on the Trade Stall counter!
				local ts = pv.tradeStall
				if ts and #ts.displayItems > 0 then
					for _, item in ipairs(ts.displayItems) do
						if item.model.Parent then
							local bobY = math.sin(tNow * 2.4 + item.phase) * 0.14
							local spinY = tNow * 1.05 + item.phase
							item.model:PivotTo(item.baseCF * CFrame.new(0, bobY, 0) * CFrame.Angles(0, spinY, 0))
						end
					end
				end
			end
		end
	end)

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

		for _, sp in ipairs(ambientSpecs) do
			task.spawn(function()
				local rig = acquireRig(sp.rigIdx)
				if not rig then
					return
				end
				rig.Name = "AmbientTownsfolk_" .. tostring(sp.rigIdx)
				local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = rig:FindFirstChildOfClass("Humanoid")
				if not hrp or not hum then
					rig:Destroy()
					return
				end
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

				local curX = sp.startX
				local dir = sp.dir
				local minX = -365
				local maxX = 20
				RunService.RenderStepped:Connect(function(dt)
					if not rig.Parent then
						return
					end
					curX += dir * sp.speed * dt
					if curX >= maxX then
						curX = maxX
						dir = -1
					elseif curX <= minX then
						curX = minX
						dir = 1
					end
					local pos = Vector3.new(curX, hipY, sp.z)
					hrp.CFrame = CFrame.lookAt(pos, pos + Vector3.new(dir, 0, 0))
				end)
			end)
			task.wait(0.25)
		end
	end)

	-- Refresh owner-only markers AND belt-and-suspenders full own-plot visual refresh on StateSync (guarantees Stall/Dock/Aquarium tiers on relog!)
	State.onChanged(function()
		local ownId = State.getPlotId()
		if ownId > 0 and plotsById[ownId] then
			refreshPlotVisuals(plotsById[ownId])
		end
	end)
end

return PlotController
