--!strict

-- Guided first-3-minutes quest (doc Part 1 §1):
-- Catch 3 fish -> Sell -> Buy Bag Upgrade -> Buy Auto Rod.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.Quest)
local Net = require(Shared.Net)

local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)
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
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Quest",
			itemId = step.id,
			displayName = "Quest Step Complete! +" .. tostring(reward) .. " Coins",
		})
	end

	DataService.syncClient(player)
end

function QuestService.Init()
	InventoryService.onCatch(function(player)
		advance(player, "Catch3", 1)
	end)

	InventoryService.onSell(function(player)
		advance(player, "Sell", 1)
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
