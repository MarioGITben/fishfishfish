--!strict

-- Per-player Market Stall stocking, NPC Customer purchasing loop, and Cash Register collection.
-- Server owns all stock, customer spawns, random fish picks, and cash math. Clients only animate.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local RetentionConfig = require(Shared.Config.Retention)
local MonetizationConfig = require(Shared.Config.Monetization)
local FishConfig = require(Shared.Config.Fish)
local QuestConfig = require(Shared.Config.Quest)
local Progression = require(Shared.Config.Progression)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local PlotService = require(script.Parent.PlotService)
local CustomerRigService = require(script.Parent.CustomerRigService)

type StockCallback = (Player, number) -> ()

local MarketService = {}

local rng = Random.new()
local onStockCallbacks: { StockCallback } = {}
local onCollectCashCallbacks: { (Player, number) -> () } = {}
local onCustomerSaleCallbacks: { (Player, number) -> () } = {}
local activeCustomersByPlot: { [number]: number } = {}
local occupiedSlotsByPlot: { [number]: { [number]: string } } = {}
local nextSpawnTimeByPlot: { [number]: number } = {}
local inDemandFishId: string = FishConfig.List[1].id

function MarketService.getInDemandFishId(): string
	return inDemandFishId
end

-- Pure testable Market Pressure + In-Demand multiplier:
-- Mild -5% per repeated sale of the same species (floored at -25%), recovering 1 stack per 60s.
-- Current rotating In-Demand fish pays +50%!
function MarketService.getEffectiveSaleMultiplier(
	data: DataService.PlayerData,
	fishId: string,
	demandFishId: string?,
	now: number?
): number
	local cfg = RetentionConfig.MarketDemand
	local tNow = now or os.time()
	local rec = data.marketPressure and data.marketPressure[fishId]
	local activeStacks = 0
	if type(rec) == "table" and (rec.stacks or 0) > 0 then
		local elapsed = math.max(0, tNow - (rec.lastSale or tNow))
		local recovered = math.floor(elapsed / cfg.pressureRecoverySeconds)
		activeStacks = math.max(0, (rec.stacks or 0) - recovered)
	end

	local drop = math.min(cfg.pressureMaxDrop, activeStacks * cfg.pressureDropPerSale)
	local mult = 1.0 - drop
	if demandFishId and fishId == demandFishId then
		mult *= cfg.inDemandMultiplier
	end
	return mult
end

function MarketService.recordSpeciesSale(data: DataService.PlayerData, fishId: string, now: number?)
	local cfg = RetentionConfig.MarketDemand
	local tNow = now or os.time()
	if not data.marketPressure then
		data.marketPressure = {}
	end
	local rec = data.marketPressure[fishId]
	local activeStacks = 0
	if type(rec) == "table" and (rec.stacks or 0) > 0 then
		local elapsed = math.max(0, tNow - (rec.lastSale or tNow))
		local recovered = math.floor(elapsed / cfg.pressureRecoverySeconds)
		activeStacks = math.max(0, (rec.stacks or 0) - recovered)
	end
	local maxStacks = math.floor(cfg.pressureMaxDrop / cfg.pressureDropPerSale + 0.5)
	data.marketPressure[fishId] = {
		stacks = math.min(maxStacks, activeStacks + 1),
		lastSale = tNow,
	}
end

function MarketService.onStock(cb: StockCallback)
	table.insert(onStockCallbacks, cb)
end

function MarketService.onCollectCash(cb: (Player, number) -> ())
	table.insert(onCollectCashCallbacks, cb)
end

function MarketService.onCustomerSale(cb: (Player, number) -> ())
	table.insert(onCustomerSaleCallbacks, cb)
end

-- Pure helper (unit-testable): Lv.8+ Auto-Stocking fills open stall slots STRICTLY from unlocked Harbor Bucket fish (Auto-Rods & Nets)!
-- NEVER touches data.bagContents (manual rod catches stay safely in the player's Inventory until stocked/sold manually!)
-- and strictly NEVER touches `locked == true` trophies so Rare+ collections stay 100% protected.
function MarketService.autoStockUnlockedFish(data: DataService.PlayerData): number
	local stockCap = DataService.getMarketStockCapacity(data)
	local freeSlots = math.max(0, stockCap - #data.marketStock)
	if freeSlots <= 0 then
		return 0
	end

	local moved = 0
	if type(data.bucketContents) == "table" then
		local idx = 1
		while idx <= #data.bucketContents and moved < freeSlots do
			local candidate = data.bucketContents[idx]
			if type(candidate) ~= "table" then
				table.remove(data.bucketContents, idx)
			elseif candidate.locked == true then
				idx += 1
			else
				local fish = table.remove(data.bucketContents, idx)
				if fish then
					table.insert(data.marketStock, fish)
					moved += 1
				end
			end
		end
	end
	return moved
end

-- Pure helper (unit-testable): moves unlocked fish from bagContents -> marketStock up to dynamic Stall Capacity (5 -> 10 -> 15 -> 25).
function MarketService.stockFishFromBag(
	data: DataService.PlayerData,
	mode: "All" | "Held",
	targetUid: any?
): (number, string?)
	local stockCap = DataService.getMarketStockCapacity(data)
	local freeSlots = math.max(0, stockCap - #data.marketStock)
	if freeSlots <= 0 or #data.bagContents == 0 then
		return 0, nil
	end

	local moved = 0
	if mode == "Held" then
		local removeIdx = #data.bagContents
		if type(targetUid) == "string" and targetUid ~= "" then
			for i, f in ipairs(data.bagContents) do
				if type(f) == "table" and f.uid == targetUid then
					removeIdx = i
					break
				end
			end
		end
		local candidate = data.bagContents[removeIdx]
		if type(candidate) == "table" and candidate.locked == true then
			return 0, "Locked"
		end
		local fish = table.remove(data.bagContents, removeIdx)
		if type(fish) == "table" then
			table.insert(data.marketStock, fish)
			moved = 1
		end
	else
		local idx = 1
		local sawLocked = false
		while idx <= #data.bagContents and moved < freeSlots do
			local candidate = data.bagContents[idx]
			if type(candidate) ~= "table" then
				table.remove(data.bagContents, idx)
			elseif candidate.locked == true then
				sawLocked = true
				idx += 1
			else
				local fish = table.remove(data.bagContents, idx)
				if fish then
					table.insert(data.marketStock, fish)
					moved += 1
				end
			end
		end
		if moved == 0 and sawLocked then
			return 0, "AllLocked"
		end
	end

	return moved, nil
end

-- Pure helper (unit-testable): NPC buys 1 fish (or 2-3 when stock >= multiBuyThreshold),
-- applying Market Pressure (-5%..max -25%) and rotating In-Demand (+50%) bonus.
-- VIP Buyers pick the single highest-value stocked fish and leave a +25% bonus tip!
function MarketService.executeCustomerPurchase(
	data: DataService.PlayerData,
	customRng: Random?,
	overrideDemandId: string?,
	overrideNow: number?,
	isVip: boolean?
): ({ DataService.CaughtFish }, number, boolean)
	local r = customRng or rng
	if #data.marketStock == 0 then
		return {}, 0, false
	end

	local buyCount = 1
	if not isVip and #data.marketStock >= HarborConfig.Market.multiBuyThreshold then
		buyCount = r:NextInteger(2, math.min(3, #data.marketStock))
	end

	local purchased: { DataService.CaughtFish } = {}
	local totalValue = 0
	local boughtInDemand = false
	local activeDemand = if overrideDemandId ~= nil then overrideDemandId else inDemandFishId
	local nowTs = overrideNow or os.time()

	for _ = 1, buyCount do
		if #data.marketStock == 0 then
			break
		end
		local pickIdx = 1
		if isVip then
			-- VIP Buyer always picks the single highest-value fish on your stall!
			local bestVal = -1
			for i, candidate in ipairs(data.marketStock) do
				if type(candidate) == "table" and (candidate.value or 0) > bestVal then
					bestVal = candidate.value or 0
					pickIdx = i
				end
			end
		else
			local visibleMax = math.min(#data.marketStock, HarborConfig.Market.maxDisplayModels)
			pickIdx = r:NextInteger(1, visibleMax)
		end

		local fish = table.remove(data.marketStock, pickIdx)
		if type(fish) == "table" then
			if activeDemand and fish.fishId == activeDemand then
				boughtInDemand = true
			end
			local mult = MarketService.getEffectiveSaleMultiplier(data, fish.fishId, activeDemand, nowTs)
			local aqBonus = DataService.getAquariumMarketBonus(data)
			if aqBonus > 0 then
				mult *= (1 + aqBonus)
			end
			if isVip then
				mult *= MonetizationConfig.VipTipMultiplier
			end
			if DataService.isDoubleCashActive(data, nowTs) then
				mult *= (HarborConfig.DoubleCashPasses.multiplier or 2.0)
			end
			local val = math.max(1, math.floor((fish.value or 1) * mult + 0.5))
			MarketService.recordSpeciesSale(data, fish.fishId, nowTs)
			totalValue += val
			table.insert(purchased, fish)
		end
	end

	if totalValue > 0 then
		data.registerCash += totalValue
	end

	return purchased, totalValue, boughtInDemand
end

-- Pure helper (unit-testable): collects all registerCash and zeroes the register.
function MarketService.collectRegisterCash(data: DataService.PlayerData): number
	local cash = math.max(0, math.floor(data.registerCash))
	data.registerCash = 0
	return cash
end

function MarketService.handleStock(player: Player, mode: "All" | "Held", targetUid: any?)
	local data = DataService.get(player)
	if not data then
		return
	end

	local gateOk, gateMsg = QuestConfig.checkActionGate(data.questStep, data.questProgress, "Stock")
	if not gateOk then
		Net.get("ActionError"):FireClient(player, {
			code = "TutorialGate",
			message = gateMsg or "Finish the current tutorial step first!",
		})
		return
	end

	if not PlotService.isNear(player, "MarketCounter", HarborConfig.Interaction.marketRange) then
		Net.get("FishEscaped"):FireClient(player, { reason = "GoToMarket" })
		return
	end

	if #data.bagContents == 0 then
		Net.get("FishEscaped"):FireClient(player, { reason = "BagEmpty" })
		return
	end

	local stockCap = DataService.getMarketStockCapacity(data)
	if #data.marketStock >= stockCap then
		Net.get("ActionError"):FireClient(player, {
			code = "MarketFull",
			message = string.format("Market stall full (%d/%d)! Upgrade your stall to stack more fish!", #data.marketStock, stockCap),
		})
		return
	end

	local moved, blockReason = MarketService.stockFishFromBag(data, mode, targetUid)
	if moved <= 0 then
		if blockReason == "Locked" then
			Net.get("ActionError"):FireClient(player, {
				code = "FishLocked",
				message = "That fish is 🔒 Locked! Unlock it in your Inventory to stock.",
			})
		elseif blockReason == "AllLocked" then
			Net.get("ActionError"):FireClient(player, {
				code = "FishLocked",
				message = "All fish in your bag are 🔒 Locked! Unlock them in Inventory to stock.",
			})
		end
		return
	end

	local plotId = PlotService.getPlotId(player)
	if not data.hasEverStocked then
		data.hasEverStocked = true
		-- Guarantee a fast first NPC arrival for the guided quest!
		if plotId then
			nextSpawnTimeByPlot[plotId] = os.clock() + HarborConfig.Market.firstCustomerDelay
		end
	end

	DataService.syncClient(player)

	for _, cb in ipairs(onStockCallbacks) do
		task.spawn(cb, player, moved)
	end

	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Market",
		itemId = "Stock",
		displayName = string.format("Stocked %d fish! Customers incoming!", moved),
	})
end

function MarketService.handleCollectCash(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end

	local gateOk, gateMsg = QuestConfig.checkActionGate(data.questStep, data.questProgress, "CollectCash")
	if not gateOk then
		Net.get("ActionError"):FireClient(player, {
			code = "TutorialGate",
			message = gateMsg or "Finish the current tutorial step first!",
		})
		return
	end

	if not PlotService.isNear(player, "CashRegister", HarborConfig.Interaction.cashRange) then
		Net.get("FishEscaped"):FireClient(player, { reason = "GoToCash" })
		return
	end

	local cash = MarketService.collectRegisterCash(data)
	if cash <= 0 then
		Net.get("FishEscaped"):FireClient(player, { reason = "RegisterEmpty" })
		return
	end

	DataService.addMoney(player, cash)
	for _, cb in ipairs(onCollectCashCallbacks) do
		task.spawn(cb, player, cash)
	end
	Net.get("SellFeedback"):FireClient(player, {
		count = 1,
		earned = cash,
		mode = "Cashout",
	})
end

local function getMaxCounterSlots(owner: Player): number
	return if DataService.hasExtraCounterSlot(owner)
		then MonetizationConfig.PassCounterSlots
		else MonetizationConfig.BaseCounterSlots
end

local function claimFreeCounterSlot(plotId: number, maxSlots: number, customerId: string): number
	local map = occupiedSlotsByPlot[plotId]
	if not map then
		map = {}
		occupiedSlotsByPlot[plotId] = map
	end
	for s = 1, maxSlots do
		if map[s] == nil then
			map[s] = customerId
			return s
		end
	end
	return 1
end

local function releaseCounterSlot(plotId: number, slotIndex: number, customerId: string)
	local map = occupiedSlotsByPlot[plotId]
	if map and map[slotIndex] == customerId then
		map[slotIndex] = nil
	end
end

local function spawnCustomerForPlot(plotId: number, owner: Player, _data: DataService.PlayerData, forcedVip: boolean?)
	local customerId = HttpService:GenerateGUID(false)
	local isVip = if forcedVip ~= nil then forcedVip else (rng:NextNumber() < MonetizationConfig.NaturalVipChance)
	local rigIndex = if isVip then 99 else CustomerRigService.pickRandomRigIndex(rng)
	local maxSlots = getMaxCounterSlots(owner)
	local slotIndex = claimFreeCounterSlot(plotId, maxSlots, customerId)

	-- Natural varied walk speed so bots never march in robotic lockstep!
	local speedJitter = rng:NextNumber(0.88, 1.14)
	local walkSeconds = HarborConfig.Market.walkSeconds * speedJitter
	local exitSeconds = HarborConfig.Market.exitSeconds * speedJitter

	activeCustomersByPlot[plotId] = (activeCustomersByPlot[plotId] or 0) + 1

	Net.get("CustomerSpawn"):FireAllClients({
		plotId = plotId,
		customerId = customerId,
		rigIndex = rigIndex,
		isVip = isVip,
		slotIndex = slotIndex,
		maxSlots = maxSlots,
		walkSeconds = walkSeconds,
	})

	task.delay(walkSeconds, function()
		if not owner.Parent or PlotService.getOwnerByPlotId(plotId) ~= owner then
			releaseCounterSlot(plotId, slotIndex, customerId)
			activeCustomersByPlot[plotId] = math.max(0, (activeCustomersByPlot[plotId] or 1) - 1)
			return
		end

		local latestData = DataService.get(owner)
		if not latestData or #latestData.marketStock == 0 then
			Net.get("CustomerPurchase"):FireAllClients({
				plotId = plotId,
				customerId = customerId,
				purchasedUids = {},
				totalValue = 0,
				isVip = isVip,
				exitSeconds = exitSeconds,
			})
			task.delay(exitSeconds, function()
				releaseCounterSlot(plotId, slotIndex, customerId)
				activeCustomersByPlot[plotId] = math.max(0, (activeCustomersByPlot[plotId] or 1) - 1)
			end)
			return
		end

		local purchased, totalValue, isInDemand = MarketService.executeCustomerPurchase(latestData, rng, nil, nil, isVip)
		local uids = {}
		local saleXp = 0
		for _, f in ipairs(purchased) do
			table.insert(uids, f.uid)
			saleXp += DataService.computeSaleXp(tostring(f.rarity or "Common"))
			InventoryService.onHighRaritySold(owner, latestData, f)
		end

		-- Award Sale XP (40% of rarity catch XP per fish sold!)
		if saleXp > 0 then
			DataService.addXp(owner, saleXp)
		end

		-- In-Game Auto-Idle (requires active Timed Auto-Collect Pass + Auto-Idle toggled ON): sweeps register earnings straight into wallet!
		local autoCollected = false
		if
			DataService.isAutoCollectActive(latestData)
			and (not latestData.settings or latestData.settings.autoStock ~= false)
			and (latestData.registerCash or 0) > 0
		then
			local swept = MarketService.collectRegisterCash(latestData)
			if swept > 0 then
				autoCollected = true
				DataService.addMoney(owner, swept)
				for _, cb in ipairs(onCollectCashCallbacks) do
					task.spawn(cb, owner, swept)
				end
			end
		end

		local lead = purchased[1]
		DataService.syncClient(owner)

		if #purchased > 0 then
			for _, cb in ipairs(onCustomerSaleCallbacks) do
				task.spawn(cb, owner, #purchased)
			end
		end

		Net.get("CustomerPurchase"):FireAllClients({
			plotId = plotId,
			customerId = customerId,
			purchasedUids = uids,
			leadFishId = if lead then lead.fishId else nil,
			leadRarity = if lead then lead.rarity else nil,
			leadMutation = if lead then lead.mutation else nil,
			isVip = isVip,
			isInDemand = isInDemand,
			isDoubleCash = DataService.isDoubleCashActive(latestData),
			totalValue = totalValue,
			saleXp = saleXp,
			autoCollected = autoCollected,
			exitSeconds = exitSeconds,
		})

		task.delay(exitSeconds, function()
			releaseCounterSlot(plotId, slotIndex, customerId)
			activeCustomersByPlot[plotId] = math.max(0, (activeCustomersByPlot[plotId] or 1) - 1)
		end)
	end)
end

-- Spawns 1 guaranteed VIP Buyer bot (used by both $1,500 Cash call and Robux ProcessReceipt!)
function MarketService.spawnGuaranteedVipForPlayer(player: Player): (boolean, string)
	local plotId = PlotService.getPlotId(player)
	local data = DataService.get(player)
	if not plotId or not data then
		return false, "Harbor plot not loaded!"
	end
	if #data.marketStock == 0 then
		return false, "Stock at least 1 fish on your Market Stall first!"
	end
	spawnCustomerForPlot(plotId, player, data, true)
	return true, "VIP Buyer is on the way to your Market Stall!"
end

function MarketService.Init()
	Net.get("StockAll").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "StockAll", 0.35) then
			return
		end
		MarketService.handleStock(player, "All", nil)
	end)

	Net.get("StockHeld").OnServerEvent:Connect(function(player, targetUid)
		if not RateLimiter.allow(player, "StockHeld", 0.25) then
			return
		end
		MarketService.handleStock(player, "Held", targetUid)
	end)

	Net.get("CollectCash").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "CollectCash", 0.35) then
			return
		end
		MarketService.handleCollectCash(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		local plotId = PlotService.getPlotId(player)
		if plotId then
			nextSpawnTimeByPlot[plotId] = nil
		end
	end)
end

function MarketService.Start()
	-- Rotating In-Demand Fish (+50% market value) every 15 minutes
	local function pickNextInDemand()
		local candidates = {}
		for _, f in ipairs(FishConfig.List) do
			if not (f :: any).nightOnly then
				table.insert(candidates, f)
			end
		end
		local chosen = candidates[rng:NextInteger(1, #candidates)]
		inDemandFishId = chosen.id
		workspace:SetAttribute("InDemandFishId", inDemandFishId)
		workspace:SetAttribute("InDemandEndsAt", os.time() + RetentionConfig.MarketDemand.inDemandIntervalSeconds)
		local board = workspace:FindFirstChild("MarketDemandBoard", true)
		if board then
			for _, desc in ipairs(board:GetDescendants()) do
				if desc.Name == "DemandBoardText" and desc:IsA("TextLabel") then
					desc.Text = string.format("MARKET DEMAND (+50%%)\n%s", string.upper(chosen.displayName))
				end
			end
		end
	end
	pickNextInDemand()

	task.spawn(function()
		while true do
			task.wait(RetentionConfig.MarketDemand.inDemandIntervalSeconds)
			pickNextInDemand()
		end
	end)

	task.spawn(function()
		local autoTick = 0
		while true do
			task.wait(0.5)
			autoTick += 1
			local runAutoCheck = (autoTick % 4 == 0) -- Every 2.0s: check Lv.8 Auto-Stock & Lv.12 Auto-Collect
			local now = os.clock()

			for _, slot in ipairs(PlotService.getAllOccupied()) do
				local plotId = slot.plotId
				local owner = slot.player
				local data = DataService.get(owner)
				if not data then
					continue
				end

				if runAutoCheck then
					local changed = false
					local autoIdleEnabled = DataService.isAutoCollectActive(data)
						and (not data.settings or data.settings.autoStock ~= false)

					-- In-Game Auto-Idle Stocking (requires active Auto-Collect Pass + Auto-Idle ON): moves unlocked Harbor Bucket fish into open Stall slots!
					if
						autoIdleEnabled
						and #data.marketStock < DataService.getMarketStockCapacity(data)
					then
						local moved = MarketService.autoStockUnlockedFish(data)
						if moved > 0 then
							changed = true
							for _, cb in ipairs(onStockCallbacks) do
								task.spawn(cb, owner, moved)
							end
						end
					end

					-- In-Game Auto-Idle Cash Collect (requires active Auto-Collect Pass + Auto-Idle ON): sweeps register cash straight into wallet!
					if
						autoIdleEnabled
						and (data.registerCash or 0) > 0
					then
						local swept = MarketService.collectRegisterCash(data)
						if swept > 0 then
							changed = true
							DataService.addMoney(owner, swept)
							for _, cb in ipairs(onCollectCashCallbacks) do
								task.spawn(cb, owner, swept)
							end
						end
					end

					if changed then
						DataService.syncClient(owner)
					end
				end

				if #data.marketStock == 0 then
					continue
				end

				local activeCount = activeCustomersByPlot[plotId] or 0
				local maxSlots = getMaxCounterSlots(owner)
				if activeCount >= maxSlots then
					continue
				end

				local nextTime = nextSpawnTimeByPlot[plotId] or 0
				if now >= nextTime then
					local interval = DataService.getCustomerInterval(data)
					-- Small natural jitter (±15%) so customers feel organic
					local jitter = rng:NextNumber(0.85, 1.15)
					nextSpawnTimeByPlot[plotId] = now + interval * jitter
					spawnCustomerForPlot(plotId, owner, data)
				end
			end
		end
	end)
end

return MarketService
