--!strict

-- Manages player Bag & catch registration (Index, XP, Bounty hooks).
-- Instant selling has been replaced by MarketService (Stock -> NPC customers -> Cashout).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared.Config.Rarity)

local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)

type CatchCallback = (Player, DataService.CaughtFish, boolean) -> ()

local InventoryService = {}

local onCatchCallbacks: { CatchCallback } = {}

function InventoryService.onCatch(cb: CatchCallback)
	table.insert(onCatchCallbacks, cb)
end

function InventoryService.isBagFull(player: Player): boolean
	local data = DataService.get(player)
	if not data then
		return true
	end
	return #data.bagContents >= DataService.getPlayerBagCapacity(player)
end

function InventoryService.getBagFreeSpace(player: Player): number
	local data = DataService.get(player)
	if not data then
		return 0
	end
	return math.max(0, DataService.getPlayerBagCapacity(player) - #data.bagContents)
end

function InventoryService.isBucketFull(player: Player): boolean
	local data = DataService.get(player)
	if not data then
		return true
	end
	return #data.bucketContents >= DataService.getBucketCapacity(data)
end

-- Adds a freshly rolled catch to either the player's Bag (manual rod) or Bucket (auto rod / nets).
-- Updates Fish Index, XP, total catches, and notifies Quest & Bounty hooks in one place.
function InventoryService.addCatch(
	player: Player,
	roll: RollService.RollResult,
	source: "Rod" | "AutoRod" | "Net",
	destination: ("Bag" | "Bucket")?
): (boolean, DataService.CaughtFish?, boolean, boolean)
	local data = DataService.get(player)
	if not data then
		return false, nil, false, false
	end

	local targetDest = destination or "Bag"
	local targetList: { DataService.CaughtFish }
	local capacity: number

	if targetDest == "Bucket" then
		targetList = data.bucketContents
		capacity = DataService.getBucketCapacity(data)
	else
		targetList = data.bagContents
		capacity = DataService.getPlayerBagCapacity(player)
	end

	if #targetList >= capacity then
		return false, nil, false, false
	end

	local entry: DataService.CaughtFish = {
		uid = HttpService:GenerateGUID(false),
		fishId = roll.fishId,
		rarity = roll.rarity,
		mutation = roll.mutation,
		mutations = roll.mutations,
		weight = roll.weight,
		value = roll.value,
		source = source,
	}

	table.insert(targetList, entry)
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
	if roll.mutations then
		for _, m in ipairs(roll.mutations) do
			idxEntry.mutations[m] = true
		end
	elseif roll.mutation then
		idxEntry.mutations[roll.mutation] = true
	end

	local tier = RarityConfig.Tiers[roll.rarity]
	local xpGain = if tier then tier.xpReward else 10
	local leveledUp = DataService.addXp(player, xpGain)

	for _, cb in ipairs(onCatchCallbacks) do
		task.spawn(cb, player, entry, isNewIndexEntry)
	end

	DataService.syncClient(player)
	return true, entry, isNewIndexEntry, leveledUp
end

-- Pure/helper transfer: moves an existing fish object into the player's bag (used by BucketService).
function InventoryService.addFishToBag(player: Player, fish: DataService.CaughtFish): boolean
	local data = DataService.get(player)
	if not data then
		return false
	end
	if #data.bagContents >= DataService.getBagCapacity(data) then
		return false
	end
	table.insert(data.bagContents, fish)
	return true
end

-- Removes up to maxCount fish from the player's bag (used by MarketService stocking).
-- mode == "Held" removes only the single matching targetUid (or latest fish); mode == "All" removes up to maxCount.
function InventoryService.takeFromBag(
	player: Player,
	mode: "All" | "Held",
	maxCount: number,
	targetUid: any?
): { DataService.CaughtFish }
	local data = DataService.get(player)
	if not data or #data.bagContents == 0 or maxCount <= 0 then
		return {}
	end

	local taken: { DataService.CaughtFish } = {}

	if mode == "Held" then
		local removeIndex = #data.bagContents
		if type(targetUid) == "string" and targetUid ~= "" then
			for i, fish in ipairs(data.bagContents) do
				if fish.uid == targetUid then
					removeIndex = i
					break
				end
			end
		end
		local fish = table.remove(data.bagContents, removeIndex)
		if fish then
			table.insert(taken, fish)
		end
	else
		local count = math.min(#data.bagContents, maxCount)
		for _ = 1, count do
			local fish = table.remove(data.bagContents, 1)
			if fish then
				table.insert(taken, fish)
			end
		end
	end

	return taken
end

function InventoryService.Init() end
function InventoryService.Start() end

return InventoryService
