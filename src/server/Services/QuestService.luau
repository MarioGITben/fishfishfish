--!strict

-- Guided first-3-minutes quest (adapted for per-player Harbor Plots & NPC Market):
-- Catch 3 fish -> Stock your Market -> Buy Bag Upgrade -> Buy Spring Auto Rod.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.Quest)
local RetentionConfig = require(Shared.Config.Retention)
local Net = require(Shared.Net)

local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
local MarketService = require(script.Parent.MarketService)
local ShopService = require(script.Parent.ShopService)

local QuestService = {}

local function advance(player: Player, expectedStepId: string, delta: number)
	local data = DataService.get(player)
	if not data then
		return
	end

	local step = QuestConfig.Steps[data.questStep]
	if not step or step.id ~= expectedStepId then
		return
	end

	data.questProgress = math.min(step.target, data.questProgress + delta)
	if data.questProgress >= step.target then
		local reward = step.rewardMoney
		data.questStep += 1
		data.questProgress = 0
		if reward > 0 then
			DataService.addMoney(player, reward)
		end
		local extraMsg = ""
		if step.id == "BuyAutoRod" then
			local pearlGain = RetentionConfig.Pearls.questAutoRodPearlReward
			if pearlGain > 0 then
				DataService.addPearls(player, pearlGain)
				Net.get("PearlDropped"):FireClient(player, { amount = pearlGain, source = "StarterQuest" })
				extraMsg = " + " .. tostring(pearlGain) .. " Pearl!"
			end
		end
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Quest",
			itemId = step.id,
			displayName = "Quest Step Complete! +" .. tostring(reward) .. " Coins" .. extraMsg,
		})
	end

	DataService.syncClient(player)
end

function QuestService.Init()
	InventoryService.onCatch(function(player)
		advance(player, "Catch3", 1)
	end)

	MarketService.onStock(function(player)
		advance(player, "Stock", 1)
	end)

	ShopService.onPurchase(function(player, category)
		if category == "Bag" then
			advance(player, "BuyBag", 1)
		elseif category == "AutoRod" then
			advance(player, "BuyAutoRod", 1)
		end
	end)
end

function QuestService.Start() end

return QuestService
