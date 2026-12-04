--!strict

-- Per-player Market Stall stocking, NPC Customer purchasing loop, and Cash Register collection.
-- Server owns all stock, customer spawns, random fish picks, and cash math. Clients only animate.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local PlotService = require(script.Parent.PlotService)
local CustomerRigService = require(script.Parent.CustomerRigService)

type StockCallback = (Player, number) -> ()

local MarketService = {}

local rng = Random.new()
local onStockCallbacks: { StockCallback } = {}
local activeCustomersByPlot: { [number]: number } = {}
local nextSpawnTimeByPlot: { [number]: number } = {}

function MarketService.onStock(cb: StockCallback)
	table.insert(onStockCallbacks, cb)
end

-- Pure helper (unit-testable): moves fish from bagContents -> marketStock up to stockCapacity.
function MarketService.stockFishFromBag(
	data: DataService.PlayerData,
	mode: "All" | "Held",
	targetUid: any?
): number
	local freeSlots = math.max(0, HarborConfig.Market.stockCapacity - #data.marketStock)
	if freeSlots <= 0 or #data.bagContents == 0 then
		return 0
	end

	local moved = 0
	if mode == "Held" then
		local removeIdx = #data.bagContents
		if type(targetUid) == "string" and targetUid ~= "" then
			for i, f in ipairs(data.bagContents) do
				if f.uid == targetUid then
					removeIdx = i
					break
				end
			end
		end
		local fish = table.remove(data.bagContents, removeIdx)
		if fish then
			table.insert(data.marketStock, fish)
			moved = 1
		end
	else
		local count = math.min(#data.bagContents, freeSlots)
		for _ = 1, count do
			local fish = table.remove(data.bagContents, 1)
			if fish then
				table.insert(data.marketStock, fish)
				moved += 1
			end
		end
	end

	return moved
end

-- Pure helper (unit-testable): NPC buys 1 fish (or 2-3 when stock >= multiBuyThreshold), adds value to registerCash.
function MarketService.executeCustomerPurchase(
	data: DataService.PlayerData,
	customRng: Random?
): ({ DataService.CaughtFish }, number)
	local r = customRng or rng
	if #data.marketStock == 0 then
		return {}, 0
	end

	local buyCount = 1
	if #data.marketStock >= HarborConfig.Market.multiBuyThreshold then
		buyCount = r:NextInteger(2, math.min(3, #data.marketStock))
	end

	local purchased: { DataService.CaughtFish } = {}
	local totalValue = 0

	for _ = 1, buyCount do
		if #data.marketStock == 0 then
			break
		end
		-- Prefer buying from the visible counter display (first 12) so players see it disappear!
		local visibleMax = math.min(#data.marketStock, HarborConfig.Market.maxDisplayModels)
		local pickIdx = r:NextInteger(1, visibleMax)
		local fish = table.remove(data.marketStock, pickIdx)
		if fish then
			local val = math.max(1, math.floor(fish.value))
			totalValue += val
			table.insert(purchased, fish)
		end
	end

	if totalValue > 0 then
		data.registerCash += totalValue
	end

	return purchased, totalValue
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

	if not PlotService.isNear(player, "MarketCounter", HarborConfig.Interaction.marketRange) then
		Net.get("FishEscaped"):FireClient(player, { reason = "GoToMarket" })
		return
	end

	if #data.bagContents == 0 then
		Net.get("FishEscaped"):FireClient(player, { reason = "BagEmpty" })
		return
	end

	if #data.marketStock >= HarborConfig.Market.stockCapacity then
		Net.get("FishEscaped"):FireClient(player, { reason = "MarketFull" })
		return
	end

	local moved = MarketService.stockFishFromBag(data, mode, targetUid)
	if moved <= 0 then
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
	Net.get("SellFeedback"):FireClient(player, {
		count = 1,
		earned = cash,
		mode = "Cashout",
	})
end

local function spawnCustomerForPlot(plotId: number, owner: Player, data: DataService.PlayerData)
	local customerId = HttpService:GenerateGUID(false)
	local rigIndex = CustomerRigService.pickRandomRigIndex(rng)
	local walkSeconds = HarborConfig.Market.walkSeconds
	local exitSeconds = HarborConfig.Market.exitSeconds

	activeCustomersByPlot[plotId] = (activeCustomersByPlot[plotId] or 0) + 1

	Net.get("CustomerSpawn"):FireAllClients({
		plotId = plotId,
		customerId = customerId,
		rigIndex = rigIndex,
		walkSeconds = walkSeconds,
	})

	task.delay(walkSeconds, function()
		-- Verify owner is still in game on the same plot and still has stock
		if not owner.Parent or PlotService.getOwnerByPlotId(plotId) ~= owner then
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
				exitSeconds = exitSeconds,
			})
			task.delay(exitSeconds, function()
				activeCustomersByPlot[plotId] = math.max(0, (activeCustomersByPlot[plotId] or 1) - 1)
			end)
			return
		end

		local purchased, totalValue = MarketService.executeCustomerPurchase(latestData, rng)
		local uids = {}
		for _, f in ipairs(purchased) do
			table.insert(uids, f.uid)
		end

		local lead = purchased[1]
		DataService.syncClient(owner)

		Net.get("CustomerPurchase"):FireAllClients({
			plotId = plotId,
			customerId = customerId,
			purchasedUids = uids,
			leadFishId = if lead then lead.fishId else nil,
			leadMutation = if lead then lead.mutation else nil,
			totalValue = totalValue,
			exitSeconds = exitSeconds,
		})

		task.delay(exitSeconds, function()
			activeCustomersByPlot[plotId] = math.max(0, (activeCustomersByPlot[plotId] or 1) - 1)
		end)
	end)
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
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()

			for _, slot in ipairs(PlotService.getAllOccupied()) do
				local plotId = slot.plotId
				local owner = slot.player
				local data = DataService.get(owner)
				if not data or #data.marketStock == 0 then
					continue
				end

				local activeCount = activeCustomersByPlot[plotId] or 0
				if activeCount >= HarborConfig.Market.maxActiveCustomersPerPlot then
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
