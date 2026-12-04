--!strict

-- Strict Sequential 5-Step Starter Tutorial + Repeatable Harbor Missions:
-- Step 1: Catch 5 Fish -> Step 2: Stock Market -> Step 3: Collect Cash -> Step 4: Buy Bag -> Step 5: Plant Auto Rod #1.
-- Also tracks repeatable Harbor Missions (Catch 10, Sell 10, Catch Rare+) claimable inside the Missions tab!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.Quest)
local RarityConfig = require(Shared.Config.Rarity)
local RetentionConfig = require(Shared.Config.Retention)
local Net = require(Shared.Net)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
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
		local pearlGain = step.rewardPearls or (if step.id == "BuyAutoRod" then RetentionConfig.Pearls.questAutoRodPearlReward else 0)
		if pearlGain > 0 then
			DataService.addPearls(player, pearlGain)
			Net.get("PearlDropped"):FireClient(player, { amount = pearlGain, source = "StarterQuest" })
			extraMsg = " + " .. tostring(pearlGain) .. " Pearl!"
		end
		local nextStep = QuestConfig.Steps[data.questStep]
		local nextHint = if nextStep then (" Next: " .. nextStep.title) else " Tutorial Complete!"
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Quest",
			itemId = step.id,
			displayName = string.format("STEP DONE! +$%d%s%s", reward, extraMsg, nextHint),
		})
	end

	DataService.syncClient(player)
end

local function bumpMission(player: Player, missionId: string, delta: number)
	local data = DataService.get(player)
	local mCfg = QuestConfig.RepeatableById[missionId]
	if not data or not mCfg or delta <= 0 then
		return
	end
	if type(data.missions) ~= "table" then
		data.missions = { Catch10 = 0, Sell10 = 0, CatchRare = 0 }
	end
	local cur = tonumber(data.missions[missionId]) or 0
	if cur >= mCfg.target then
		return
	end
	data.missions[missionId] = math.min(mCfg.target, cur + delta)
	DataService.syncClient(player)
end

function QuestService.claimMission(player: Player, missionId: any): (boolean, string)
	if type(missionId) ~= "string" then
		return false, "Invalid mission"
	end
	local data = DataService.get(player)
	local mCfg = QuestConfig.RepeatableById[missionId]
	if not data or not mCfg then
		return false, "Unknown mission"
	end
	local cur = tonumber(data.missions and data.missions[missionId]) or 0
	if cur < mCfg.target then
		Net.get("ActionError"):FireClient(player, {
			code = "MissionIncomplete",
			message = string.format("%s not ready yet! (%d/%d)", mCfg.title, cur, mCfg.target),
		})
		return false, "Mission incomplete"
	end

	-- Reset progress so the Harbor Mission repeats cleanly!
	data.missions[missionId] = 0
	if mCfg.rewardMoney > 0 then
		DataService.addMoney(player, mCfg.rewardMoney)
	end
	local pearlTxt = ""
	if mCfg.rewardPearls > 0 then
		DataService.addPearls(player, mCfg.rewardPearls)
		Net.get("PearlDropped"):FireClient(player, { amount = mCfg.rewardPearls, source = "Mission" })
		pearlTxt = " + " .. tostring(mCfg.rewardPearls) .. "🦪"
	end
	DataService.syncClient(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Mission",
		itemId = missionId,
		displayName = string.format("MISSION CLAIMED! +$%d%s", mCfg.rewardMoney, pearlTxt),
	})
	return true, "Claimed " .. missionId
end

function QuestService.Init()
	InventoryService.onCatch(function(player, caught)
		advance(player, "Catch5", 1)
		if caught and caught.source == "Rod" then
			bumpMission(player, "Catch10", 1)
			if RarityConfig.RareOrBetter[caught.rarity] == true then
				bumpMission(player, "CatchRare", 1)
			end
		end
	end)

	MarketService.onStock(function(player)
		advance(player, "StockFish", 1)
	end)

	MarketService.onCollectCash(function(player)
		advance(player, "CollectCash", 1)
	end)

	MarketService.onCustomerSale(function(player, count)
		bumpMission(player, "Sell10", count)
	end)

	ShopService.onPurchase(function(player, category)
		if category == "Bag" then
			advance(player, "BuyBag", 1)
		elseif category == "AutoRod" then
			advance(player, "BuyAutoRod", 1)
		end
	end)

	Net.get("ClaimMission").OnServerEvent:Connect(function(player, missionId)
		if not RateLimiter.allow(player, "ClaimMission", 0.4) then
			return
		end
		QuestService.claimMission(player, missionId)
	end)
end

function QuestService.Start() end

return QuestService
