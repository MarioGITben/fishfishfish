--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RarityConfig = require(Shared.Config.Rarity)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)

type CatchCallback = (Player, DataService.CaughtFish, boolean) -> ()
type SellCallback = (Player, number, number) -> ()

local InventoryService = {}

local onCatchCallbacks: { CatchCallback } = {}
local onSellCallbacks: { SellCallback } = {}

function InventoryService.onCatch(cb: CatchCallback)
	table.insert(onCatchCallbacks, cb)
end

function InventoryService.onSell(cb: SellCallback)
	table.insert(onSellCallbacks, cb)
end

function InventoryService.isBagFull(player: Player): boolean
	local data = DataService.get(player)
	if not data then
		return true
	end
	return #data.bagContents >= DataService.getBagCapacity(data)
end

function InventoryService.addCatch(
	player: Player,
	roll: RollService.RollResult,
	source: "Rod" | "AutoRod" | "Net"
): (boolean, DataService.CaughtFish?, boolean, boolean)
	local data = DataService.get(player)
	if not data then
		return false, nil, false, false
	end

	local capacity = DataService.getBagCapacity(data)
	if #data.bagContents >= capacity then
		return false, nil, false, false
	end

	local entry: DataService.CaughtFish = {
		uid = HttpService:GenerateGUID(false),
		fishId = roll.fishId,
		rarity = roll.rarity,
		mutation = roll.mutation,
		weight = roll.weight,
		value = roll.value,
		source = source,
	}

	table.insert(data.bagContents, entry)
	data.stats.totalCatches += 1

	-- Update Fish Index
	local isNewIndexEntry = false
	local idxEntry = data.index[roll.fishId]
	if not idxEntry then
		isNewIndexEntry = true
		idxEntry = {
			caught = 0,
			bestWeight = 0,
			mutations = {},
		}
		data.index[roll.fishId] = idxEntry
	end
	idxEntry.caught += 1
	if roll.weight > idxEntry.bestWeight then
		idxEntry.bestWeight = roll.weight
	end
	if roll.mutation then
		idxEntry.mutations[roll.mutation] = true
	end

	-- XP & level progression
	local tier = RarityConfig.Tiers[roll.rarity]
	local xpGain = if tier then tier.xpReward else 10
	local leveledUp = DataService.addXp(player, xpGain)

	for _, cb in ipairs(onCatchCallbacks) do
		task.spawn(cb, player, entry, isNewIndexEntry)
	end

	DataService.syncClient(player)
	return true, entry, isNewIndexEntry, leveledUp
end

function InventoryService.sellAll(player: Player): (number, number)
	local data = DataService.get(player)
	if not data then
		return 0, 0
	end

	local count = #data.bagContents
	if count == 0 then
		return 0, 0
	end

	local totalEarned = 0
	for _, fish in ipairs(data.bagContents) do
		totalEarned += math.max(1, math.floor(fish.value))
	end

	table.clear(data.bagContents)
	DataService.addMoney(player, totalEarned)

	for _, cb in ipairs(onSellCallbacks) do
		task.spawn(cb, player, count, totalEarned)
	end

	Net.get("SellFeedback"):FireClient(player, {
		count = count,
		earned = totalEarned,
		mode = "All",
	})

	return count, totalEarned
end

function InventoryService.sellHeld(player: Player, targetUid: any): (number, number)
	local data = DataService.get(player)
	if not data then
		return 0, 0
	end

	local count = #data.bagContents
	if count == 0 then
		return 0, 0
	end

	local removeIndex = count -- default: most recently caught ("held") fish
	if type(targetUid) == "string" and targetUid ~= "" then
		for i, fish in ipairs(data.bagContents) do
			if fish.uid == targetUid then
				removeIndex = i
				break
			end
		end
	end

	local fish = table.remove(data.bagContents, removeIndex)
	if not fish then
		return 0, 0
	end

	local earned = math.max(1, math.floor(fish.value))
	DataService.addMoney(player, earned)

	for _, cb in ipairs(onSellCallbacks) do
		task.spawn(cb, player, 1, earned)
	end

	Net.get("SellFeedback"):FireClient(player, {
		count = 1,
		earned = earned,
		mode = "Held",
		fishId = fish.fishId,
	})

	return 1, earned
end

function InventoryService.Init()
	Net.get("SellAll").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "SellAll", 0.35) then
			return
		end
		InventoryService.sellAll(player)
	end)

	Net.get("SellHeld").OnServerEvent:Connect(function(player, targetUid)
		if not RateLimiter.allow(player, "SellHeld", 0.25) then
			return
		end
		InventoryService.sellHeld(player, targetUid)
	end)
end

function InventoryService.Start() end

return InventoryService
