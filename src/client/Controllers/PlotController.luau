--!strict

-- Client-side visual controller for all 8 Harbor Plots:
-- Renders planted Spring Auto Rods, Harbor Bucket fill + billboard, Market Display fish (up to 12),
-- Register Cash Pile + billboard, and pooled R15 Roblox Avatar NPC customers with walk/idle animations.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local CustomersConfig = require(Shared.Config.Customers)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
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
	if pv.bucket then
		pv.bucket.model:Destroy()
		pv.bucket = nil
	end
	if pv.marketUpgradeProps then
		pv.marketUpgradeProps:Destroy()
		pv.marketUpgradeProps = nil
	end
	pv.marketUpgradeLevel = 1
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

local function syncRods(pv: PlotVisuals, rodCount: number)
	local waterPart = getPart(pv.plotModel, "PlotWater")
	local waterY = if waterPart then (waterPart.Position.Y + waterPart.Size.Y * 0.5) else 0.3

	for i = 1, HarborConfig.AutoRod.maxSpots do
		local shouldExist = i <= rodCount
		local existing = pv.rods[i]
		if shouldExist and not existing then
			local spot = getPart(pv.plotModel, "RodSpot" .. tostring(i))
			if spot then
				local spotCF = CFrame.new(spot.Position + Vector3.new(0, spot.Size.Y * 0.5, 0))
					* (spot.CFrame - spot.CFrame.Position)
				local built = HarborPropBuilder.buildSpringAutoRod(spotCF, waterY)
				built.model.Parent = pv.folder
				pv.rods[i] = built
			end
		elseif not shouldExist and existing then
			if existing.model.Parent then
				existing.model:Destroy()
			end
			pv.rods[i] = nil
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

local function syncMarketUpgrades(pv: PlotVisuals, customerLevel: number)
	if pv.marketUpgradeLevel == customerLevel then
		return
	end
	if pv.marketUpgradeProps then
		pv.marketUpgradeProps:Destroy()
		pv.marketUpgradeProps = nil
	end
	pv.marketUpgradeLevel = customerLevel

	if customerLevel > 1 then
		local counter = getPart(pv.plotModel, "MarketCounter")
		if counter then
			local built = HarborPropBuilder.buildMarketUpgrades(counter.CFrame, customerLevel)
			if built then
				built.Parent = pv.folder
				pv.marketUpgradeProps = built
			end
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

	for _, child in ipairs(pv.plotModel:GetChildren()) do
		if child:IsA("BasePart") then
			if string.sub(child.Name, 1, 10) == "PierPlank_" then
				child.Color = plankColor
				child.Material = plankMat
			elseif string.sub(child.Name, 1, 8) == "PierCap_" then
				child.Color = capColor
				child.Material = if tier == 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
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
		syncOwnerMarkers(pv, false)
		return
	end

	local autoRods = tonumber(pv.plotModel:GetAttribute("AutoRods")) or 0
	local bucketLevel = tonumber(pv.plotModel:GetAttribute("BucketLevel")) or 1
	local bucketCount = tonumber(pv.plotModel:GetAttribute("BucketCount")) or 0
	local bucketCap = tonumber(pv.plotModel:GetAttribute("BucketCapacity")) or HarborConfig.Bucket.levels[1].capacity
	local customerLevel = tonumber(pv.plotModel:GetAttribute("CustomerLevel")) or 1
	local registerCash = tonumber(pv.plotModel:GetAttribute("RegisterCash")) or 0
	local stockJson = tostring(pv.plotModel:GetAttribute("StockIds") or "[]")

	syncRods(pv, autoRods)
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

	local template = folder:FindFirstChild("Rig_" .. tostring(rigIndex))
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

local function handleCustomerSpawn(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local plotId = tonumber(payload.plotId) or 0
	local customerId = tostring(payload.customerId or "")
	local rigIndex = tonumber(payload.rigIndex) or 1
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

	local rig = acquireRig(rigIndex)
	if not rig then
		return
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = rig:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then
		rig:Destroy()
		return
	end

	local laneOffset = (math.random() - 0.5) * 6.0
	local hipY = hum.HipHeight + hrp.Size.Y * 0.5
	local startPos = Vector3.new(entrance.Position.X + laneOffset * 0.5, entrance.Position.Y + hipY, entrance.Position.Z)
	local destPos = Vector3.new(counterSpot.Position.X + laneOffset, counterSpot.Position.Y + hipY, counterSpot.Position.Z)

	hrp.CFrame = CFrame.new(startPos)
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
		rigIndex = rigIndex,
		rig = rig,
		hrp = hrp,
		walkTrack = walkTrack,
		idleTrack = idleTrack,
		heldFish = nil,
		laneOffset = laneOffset,
		walkToken = 0,
		released = false,
	}
	activeNpcs[customerId] = npc

	local lookTarget = if counterPart then counterPart.Position else nil
	walkNpcAlong(npc, startPos, destPos, lookTarget, walkSeconds, function()
		if not npc.released then
			playNpcAnim(npc, "Idle")
		end
	end)

	-- Safety timeout so no NPC ever leaks if server drops/owner leaves mid-visit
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

	-- NPC picks up the bought fish and walks out!
	if npc and not npc.released then
		if type(payload.leadFishId) == "string" and totalValue > 0 then
			attachFishToNpcHand(npc, payload.leadFishId, payload.leadMutation)
		end

		local exitPart = if pv then getPart(pv.plotModel, "NpcExit") else nil
		if exitPart then
			local curPos = npc.hrp.Position
			local hum = npc.rig:FindFirstChildOfClass("Humanoid")
			local hipY = if hum then (hum.HipHeight + npc.hrp.Size.Y * 0.5) else 3
			local exitPos = Vector3.new(exitPart.Position.X, exitPart.Position.Y + hipY, exitPart.Position.Z)

			task.delay(0.35, function()
				if npc.released then
					return
				end
				walkNpcAlong(npc, curPos, exitPos, nil, exitSeconds, function()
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
		bucket = nil,
		marketUpgradeProps = nil,
		marketUpgradeLevel = 1,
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

	-- StreamingEnabled safety: refresh when children stream in
	plotModel.DescendantAdded:Connect(function(desc)
		if desc.Name == "BucketPad" or desc.Name == "CashRegister" or desc.Name == "MarketCounter" or string.sub(desc.Name, 1, 7) == "RodSpot" then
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

	-- Refresh owner-only boat berth ring when player buys/equips a boat
	State.onChanged(function()
		local ownId = State.getPlotId()
		if ownId > 0 and plotsById[ownId] then
			syncOwnerMarkers(plotsById[ownId], true)
		end
	end)
end

return PlotController
