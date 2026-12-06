--!strict

-- Rare Fish Bounty (doc Part 1 §5):
-- "keep the 'nets give common fish only' rule, and add a Rare Fish Bounty that only manual or auto rods can complete."

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local RetentionConfig = require(Shared.Config.Retention)
local Net = require(Shared.Net)

local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)

local BountyService = {}
local rng = Random.new()

function BountyService.rollBountyForData(data: DataService.PlayerData): DataService.BountyData
	local candidates = {}
	for _, fish in ipairs(FishConfig.List) do
		if data.zones[fish.zone] and (fish.rarity == "Rare" or fish.rarity == "Epic") then
			table.insert(candidates, fish)
		end
	end

	if #candidates == 0 then
		for _, fish in ipairs(FishConfig.List) do
			if RarityConfig.RareOrBetter[fish.rarity] then
				table.insert(candidates, fish)
			end
		end
	end

	local chosen = candidates[rng:NextInteger(1, #candidates)]
	local reward = math.max(150, math.floor(chosen.baseValue * 3))
	local prevCount = if data.bounty then data.bounty.completedCount else 0

	return {
		fishId = chosen.id,
		rarity = chosen.rarity,
		reward = reward,
		completedCount = prevCount,
	}
end

function BountyService.ensureBounty(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if not data.bounty or not FishConfig.ById[data.bounty.fishId] then
		data.bounty = BountyService.rollBountyForData(data)
	end
end

function BountyService.Init()
	DataService.onProfileLoaded(function(player)
		BountyService.ensureBounty(player)
	end)

	InventoryService.onCatch(function(player, caught)
		-- Nets can NEVER complete the Rare Fish Bounty
		if caught.source ~= "Rod" and caught.source ~= "AutoRod" then
			return
		end

		local data = DataService.get(player)
		if not data or not data.bounty then
			return
		end

		if caught.fishId == data.bounty.fishId then
			local reward = data.bounty.reward
			local xpReward = math.max(50, math.floor(reward * 0.35))
			local completedFishId = data.bounty.fishId
			data.bounty.completedCount += 1
			data.bounty = BountyService.rollBountyForData(data)

			DataService.addMoney(player, reward)
			DataService.addXp(player, xpReward)
			local pearlReward = RetentionConfig.Pearls.bountyPearlReward
			if pearlReward > 0 then
				DataService.addPearls(player, pearlReward)
				Net.get("PearlDropped"):FireClient(player, { amount = pearlReward, source = "Bounty" })
			end

			Net.get("BountyCompleted"):FireClient(player, {
				fishId = completedFishId,
				reward = reward,
				xp = xpReward,
				pearls = pearlReward,
				nextBounty = data.bounty,
			})
		end
	end)
end

function BountyService.Start() end

return BountyService
