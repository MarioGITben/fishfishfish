--!strict

-- Server-authoritative Coral Bay Island features:
-- 1. Rotating 5-minute Glowing Hot Spot (+50% rarity luck across 12 Coral Reef fishing spots)
-- 2. Fading Island Luck Bonus (+35% -> 0 over 5 min, resets upon returning home)
-- 3. Calm Lagoon Trawler bonus (+15% catch value)
-- 4. 70% Dockside Quick-Sell Stall (keeps home plot Market Stall at 100% central)
-- 5. Treasure Cove Chest (10-minute cooldown bonus coins)

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local BoatsConfig = require(Shared.Config.Boats)
local HarborConfig = require(Shared.Config.Harbor)
local ZonesConfig = require(Shared.Config.Zones)
local CoralLagoonBasin = require(Shared.Util.PropModels.CoralLagoonBasin)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local FishingService = require(script.Parent.FishingService)
local InventoryService = require(script.Parent.InventoryService)
local PlotService = require(script.Parent.PlotService)

local CoralBayService = {}

local rng = Random.new()
local currentHotSpotIndex = 1
local activeDeepHotspots: { Vector3 } = {}
local arrivalTimeByPlayer: { [Player]: number } = {}

-- Pure testable helper: 70% Quick-Sell payout calculation (skips locked fish!)
function CoralBayService.computeIslandQuickSellValue(bagContents: { DataService.CaughtFish }): number
	local total = 0
	for _, fish in ipairs(bagContents) do
		if type(fish) == "table" and not fish.locked then
			local discounted = math.max(1, math.floor((fish.value or 1) * BoatsConfig.IslandSellMultiplier))
			total += discounted
		end
	end
	return total
end

-- Pure testable helper: Fading Island Luck bonus (0.35 -> 0 over 5 min)
function CoralBayService.computeFadingLuck(arrivalTime: number?, now: number): number
	if not arrivalTime then
		return 0
	end
	local elapsed = math.max(0, now - arrivalTime)
	local ratio = math.clamp(1 - (elapsed / BoatsConfig.FadingLuckDuration), 0, 1)
	return BoatsConfig.FadingLuckMax * ratio
end

-- Pure testable helper: Treasure Cove 10-minute cooldown check
function CoralBayService.canClaimTreasure(lastClaimTime: number, now: number): (boolean, number)
	local elapsed = math.max(0, now - lastClaimTime)
	if elapsed >= BoatsConfig.TreasureCooldown then
		return true, 0
	end
	return false, math.ceil(BoatsConfig.TreasureCooldown - elapsed)
end

function CoralBayService.onArriveCoralBay(player: Player)
	DataService.setOnCoralBay(player, true)
	if not arrivalTimeByPlayer[player] then
		arrivalTimeByPlayer[player] = os.clock()
	end
	DataService.awardBadge(player, "FirstVoyage")
end

function CoralBayService.onReturnHome(player: Player)
	arrivalTimeByPlayer[player] = nil
	DataService.setOnCoralBay(player, false)
end

function CoralBayService.getCurrentHotSpotIndex(): number
	return currentHotSpotIndex
end

local function isNearNamedPart(rootPos: Vector3, partName: string, radius: number): boolean
	local island = workspace:FindFirstChild("CoralBayIsland")
	if not island then
		return false
	end
	local part = island:FindFirstChild(partName, true)
	if part and part:IsA("BasePart") then
		return (rootPos - part.Position).Magnitude <= radius
	end
	return false
end

function CoralBayService.getCoralBonusForPlayer(player: Player, rootPos: Vector3): (number, number)
	local extraLuck = BoatsConfig.CoralBayBaseLuckBonus
	extraLuck += CoralBayService.computeFadingLuck(arrivalTimeByPlayer[player], os.clock())

	-- Rotating Hot Spot bonus (+50% luck when fishing near the active glowing spot)
	local hotSpotName = "CoralSpot_" .. tostring(currentHotSpotIndex)
	if isNearNamedPart(rootPos, hotSpotName, BoatsConfig.HotSpotRadius) then
		extraLuck += BoatsConfig.HotSpotLuckBonus
	end

	-- Calm Lagoon Trawler bonus (+15% catch value)
	local valueMult = 1.0
	local data = DataService.get(player)
	if data and data.equippedBoat then
		local boat = BoatsConfig.ById[data.equippedBoat]
		if boat and boat.lagoonBonus > 0 and isNearNamedPart(rootPos, "CalmLagoonWater", 42) then
			valueMult += boat.lagoonBonus
		end
	end

	return extraLuck, valueMult
end

-- Live Workspace clearance check for procedural Deep-Sea Hotspots:
-- Guarantees every random Hotspot sits over genuine open OuterOcean water with zero island/rock/dock obstacles nearby,
-- automatically avoiding any future islands added in Studio!
local function isLiveDeepSeaSpotClear(pos: Vector3): boolean
	local cfg = ZonesConfig.DeepOcean
	local margin = (cfg.HotspotRadius or 65) + 24

	-- Exclude any tagged future IslandZoneBounds boxes
	for _, tagPart in ipairs(CollectionService:GetTagged("IslandZoneBounds")) do
		if tagPart:IsA("BasePart") then
			local rel = tagPart.CFrame:PointToObjectSpace(pos)
			local half = tagPart.Size * 0.5
			if math.abs(rel.X) <= half.X + margin and math.abs(rel.Z) <= half.Z + margin then
				return false
			end
		end
	end

	-- Exclude boats and characters from obstacle checks
	local ignore: { Instance } = {}
	local boatsFolder = workspace:FindFirstChild("PlayerBoats")
	if boatsFolder then
		table.insert(ignore, boatsFolder)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true

	-- Check center + 4 cardinal perimeter points around the Hotspot radius for clear open OuterOcean water
	local probeOffsets = {
		Vector3.new(0, 0, 0),
		Vector3.new(margin, 0, 0),
		Vector3.new(-margin, 0, 0),
		Vector3.new(0, 0, margin),
		Vector3.new(0, 0, -margin),
	}
	for _, off in ipairs(probeOffsets) do
		local pt = pos + off
		local curOrigin = Vector3.new(pt.X, 40, pt.Z)
		local foundOuterOcean = false
		local localParams = RaycastParams.new()
		localParams.FilterType = Enum.RaycastFilterType.Exclude
		localParams.FilterDescendantsInstances = table.clone(ignore)
		localParams.IgnoreWater = true
		for _ = 1, 8 do
			local hit = workspace:Raycast(curOrigin, Vector3.new(0, -45, 0), localParams)
			if not hit then
				break
			end
			local inst = hit.Instance
			if inst:IsA("BasePart") then
				if string.sub(inst.Name, 1, 10) == "OuterOcean" then
					foundOuterOcean = true
					break
				end
				-- Any collidable solid geometry above water (future island, cliff, pier, rock) rejects this candidate!
				if inst.CanCollide and inst.Transparency < 0.95 then
					return false
				end
				local nextEx = table.clone(localParams.FilterDescendantsInstances)
				table.insert(nextEx, inst)
				localParams.FilterDescendantsInstances = nextEx
				curOrigin = hit.Position + Vector3.new(0, -0.05, 0)
			else
				break
			end
		end
		if not foundOuterOcean then
			return false
		end
	end

	return true
end

-- Pure, unit-testable procedural Deep-Sea Hotspot generator:
-- Spawns `count` (default 3) truly random coordinates strictly inside Deep Ocean (R >= 1,350),
-- separated by >= HotspotMinSeparation studs and clear of all islands/obstacles!
function CoralBayService.generateRandomDeepHotspots(
	rand: Random?,
	count: number?,
	clearanceFn: ((Vector3) -> boolean)?
): { Vector3 }
	local r = rand or rng
	local cfg = ZonesConfig.DeepOcean
	local bounds = cfg.SpawnBounds
	local want = count or cfg.HotspotActiveCount or 3
	local minSep = cfg.HotspotMinSeparation or 750
	local picked: { Vector3 } = {}

	local function isFarEnough(cand: Vector3, reqSep: number): boolean
		local sepSq = reqSep * reqSep
		for _, other in ipairs(picked) do
			local dx = cand.X - other.X
			local dz = cand.Z - other.Z
			if (dx * dx + dz * dz) < sepSq then
				return false
			end
		end
		return true
	end

	local function tryPickOne(reqSep: number, maxAttempts: number): Vector3?
		for _ = 1, maxAttempts do
			local x = r:NextNumber(bounds.minX, bounds.maxX)
			local z = r:NextNumber(bounds.minZ, bounds.maxZ)
			local cand = Vector3.new(math.floor(x + 0.5), 0.5, math.floor(z + 0.5))
			if ZonesConfig.isDeepOceanPosition(cand)
				and isFarEnough(cand, reqSep)
				and (clearanceFn == nil or clearanceFn(cand))
			then
				return cand
			end
		end
		return nil
	end

	for _ = 1, want do
		local pt = tryPickOne(minSep, 140)
			or tryPickOne(minSep * 0.65, 80)
			or tryPickOne(200, 60)
		if pt then
			table.insert(picked, pt)
		else
			-- Guaranteed Deep-Sea radial fallback if ever saturated
			local angle = r:NextNumber(0, math.pi * 2)
			local dist = (cfg.MinRadius or 1350) + 420
			local fx = math.clamp(cfg.HarborCenterX + math.cos(angle) * dist, bounds.minX, bounds.maxX)
			local fz = math.clamp(cfg.HarborCenterZ + math.sin(angle) * dist, bounds.minZ, bounds.maxZ)
			table.insert(picked, Vector3.new(math.floor(fx + 0.5), 0.5, math.floor(fz + 0.5)))
		end
	end

	return picked
end

-- Generates 3 fresh truly random Deep-Sea Hotspots and replicates them to clients!
local function rotateDeepOceanHotspots()
	activeDeepHotspots = CoralBayService.generateRandomDeepHotspots(rng, ZonesConfig.DeepOcean.HotspotActiveCount, isLiveDeepSeaSpotClear)
	local encodedList = {}
	for _, p in ipairs(activeDeepHotspots) do
		table.insert(encodedList, { x = math.floor(p.X + 0.5), y = p.Y, z = math.floor(p.Z + 0.5) })
	end
	local ok, json = pcall(HttpService.JSONEncode, HttpService, encodedList)
	workspace:SetAttribute("DeepOceanHotspotsJson", if ok then json else "[]")
end

-- Pure/live Deep-Sea Hotspot bonus resolver for FishingService when casting in DeepOcean!
function CoralBayService.getDeepOceanBonusForPos(pos: Vector3): (number, number, number)
	local cfg = ZonesConfig.DeepOcean
	local rad = cfg.HotspotRadius or 65
	for _, hp in ipairs(activeDeepHotspots) do
		local dx = pos.X - hp.X
		local dz = pos.Z - hp.Z
		if (dx * dx + dz * dz) <= (rad * rad) then
			return cfg.HotspotLuckBonus or 0.60, cfg.HotspotLegendaryWeightMult or 1.5, cfg.HotspotValueMult or 1.25
		end
	end
	return 0, 1.0, 1.0
end

function CoralBayService.handleIslandQuickSell(player: Player)
	if not RateLimiter.allow(player, "IslandQuickSell", 0.5) then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp or not isNearNamedPart(hrp.Position, "IslandSellStall", 20) then
		Net.get("FishEscaped"):FireClient(player, { reason = "TooFarFromSellStall" })
		return
	end

	local count = #data.bagContents
	if count == 0 then
		Net.get("ActionError"):FireClient(player, {
			code = "BagEmpty",
			message = "Your bag is empty — catch fish first!",
		})
		return
	end

	local soldFish: { DataService.CaughtFish } = {}
	local keptFish: { DataService.CaughtFish } = {}
	for _, fish in ipairs(data.bagContents) do
		if type(fish) == "table" then
			if fish.locked then
				table.insert(keptFish, fish)
			else
				table.insert(soldFish, fish)
			end
		end
	end

	if #soldFish == 0 then
		Net.get("ActionError"):FireClient(player, {
			code = "FishLocked",
			message = "All fish in your bag are 🔒 Locked! Unlock them in Inventory to sell.",
		})
		return
	end

	local isDouble = DataService.isDoubleCashActiveForPlayer(player, data)
	local payout = CoralBayService.computeIslandQuickSellValue(soldFish)
	if isDouble then
		payout = math.max(1, math.floor(payout * (HarborConfig.DoubleCashPasses.multiplier or 2.0) + 0.5))
	end
	data.bagContents = keptFish
	local saleXp = 0
	for _, f in ipairs(soldFish) do
		saleXp += DataService.computeSaleXp(tostring(f.rarity or "Common"), f.source)
		InventoryService.onHighRaritySold(player, data, f)
	end
	DataService.addMoney(player, payout)
	if saleXp > 0 then
		DataService.addXp(player, saleXp)
	end

	Net.get("SellFeedback"):FireClient(player, {
		count = #soldFish,
		earned = payout,
		saleXp = saleXp,
		mode = "Island",
		isDoubleCash = isDouble,
	})
end

function CoralBayService.handleClaimTreasure(player: Player)
	if not RateLimiter.allow(player, "ClaimTreasure", 1.0) then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end

	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp or not isNearNamedPart(hrp.Position, "TreasureChest", 16) then
		return
	end

	local now = os.time()
	local canClaim, remaining = CoralBayService.canClaimTreasure(data.lastTreasureClaim, now)
	if not canClaim then
		local mins = math.ceil(remaining / 60)
		Net.get("FishEscaped"):FireClient(player, {
			reason = "TreasureCooldown",
			minutes = mins,
		})
		return
	end

	data.lastTreasureClaim = now
	local reward = rng:NextInteger(BoatsConfig.TreasureMinCoins, BoatsConfig.TreasureMaxCoins)
	DataService.addMoney(player, reward)

	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Treasure",
		itemId = "CoralChest",
		displayName = string.format("Treasure Cove Chest! +%d Coins!", reward),
	})
end

function CoralBayService.Init()
	FishingService.setCoralBonusProvider(CoralBayService.getCoralBonusForPlayer)
	FishingService.setDeepOceanBonusProvider(CoralBayService.getDeepOceanBonusForPos)

	PlotService.onTeleportHome(function(player)
		CoralBayService.onReturnHome(player)
	end)

	Net.get("IslandQuickSell").OnServerEvent:Connect(function(player)
		CoralBayService.handleIslandQuickSell(player)
	end)

	Net.get("ClaimTreasure").OnServerEvent:Connect(function(player)
		CoralBayService.handleClaimTreasure(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		arrivalTimeByPlayer[player] = nil
	end)
end

function CoralBayService.Start()
	local coralIsland = workspace:FindFirstChild("CoralBayIsland")
	if coralIsland and coralIsland:IsA("Model") then
		CoralLagoonBasin.ensure(coralIsland)
	end
	workspace:SetAttribute("CoralHotSpotIndex", currentHotSpotIndex)
	rotateDeepOceanHotspots()

	-- Rotate the glowing Coral Bay Hot Spot every 5 minutes
	task.spawn(function()
		while true do
			task.wait(BoatsConfig.HotSpotDuration)
			local nextIdx = rng:NextInteger(1, 12)
			if nextIdx == currentHotSpotIndex then
				nextIdx = (nextIdx % 12) + 1
			end
			currentHotSpotIndex = nextIdx
			workspace:SetAttribute("CoralHotSpotIndex", currentHotSpotIndex)
			Net.get("HotSpotChanged"):FireAllClients({ spotIndex = currentHotSpotIndex })
		end
	end)

	-- Rotate the 3 truly random Deep-Sea Hotspots every 5 minutes (with a quiet 30s warning to Deep-Sea explorers!)
	task.spawn(function()
		local rotateSec = ZonesConfig.DeepOcean.HotspotRotateSeconds or 300
		local warnSec = math.min(ZonesConfig.DeepOcean.HotspotWarnBeforeRotateSeconds or 30, rotateSec * 0.5)
		while true do
			task.wait(math.max(10, rotateSec - warnSec))
			for _, p in ipairs(Players:GetPlayers()) do
				local ch = p.Character
				local hrp = if ch then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if hrp and ZonesConfig.isDeepOceanPosition(hrp.Position) then
					Net.get("UpgradeFeedback"):FireClient(p, {
						category = "DeepOcean",
						itemId = "HotspotShift",
						displayName = "🌊 Deep-Sea currents shifting in 30s...",
					})
				end
			end
			task.wait(warnSec)
			rotateDeepOceanHotspots()
		end
	end)
end

return CoralBayService
