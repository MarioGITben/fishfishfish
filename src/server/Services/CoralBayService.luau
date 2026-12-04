--!strict

-- Server-authoritative Coral Bay Island features:
-- 1. Rotating 5-minute Glowing Hot Spot (+50% rarity luck across 12 Coral Reef fishing spots)
-- 2. Fading Island Luck Bonus (+35% -> 0 over 5 min, resets upon returning home)
-- 3. Calm Lagoon Trawler bonus (+15% catch value)
-- 4. 70% Dockside Quick-Sell Stall (keeps home plot Market Stall at 100% central)
-- 5. Treasure Cove Chest (10-minute cooldown bonus coins)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local BoatsConfig = require(Shared.Config.Boats)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local FishingService = require(script.Parent.FishingService)
local InventoryService = require(script.Parent.InventoryService)
local PlotService = require(script.Parent.PlotService)

local CoralBayService = {}

local rng = Random.new()
local currentHotSpotIndex = 1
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

	local payout = CoralBayService.computeIslandQuickSellValue(soldFish)
	data.bagContents = keptFish
	for _, f in ipairs(soldFish) do
		InventoryService.onHighRaritySold(player, data, f)
	end
	DataService.addMoney(player, payout)

	Net.get("SellFeedback"):FireClient(player, {
		count = #soldFish,
		earned = payout,
		mode = "Island",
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
	workspace:SetAttribute("CoralHotSpotIndex", currentHotSpotIndex)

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
end

return CoralBayService
