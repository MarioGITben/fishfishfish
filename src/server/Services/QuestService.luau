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

-- Pure testable tutorial reconciler for early/returning players:
-- Guarantees that if a player ALREADY caught 5 fish, stocked/sold fish, bought an upgraded Bag,
-- or planted an Auto Rod, the tutorial auto-advances and NEVER gets stuck on an already-owned item!
function QuestService.isStepAlreadySatisfied(stepId: string, data: any): boolean
	if type(data) ~= "table" then
		return false
	end
	local totalCatches = tonumber(data.stats and data.stats.totalCatches) or 0
	local totalEarned = tonumber(data.stats and data.stats.totalEarned) or 0
	local hasUpgradedBag = type(data.bag) == "string" and data.bag ~= "" and data.bag ~= "PocketBucket"
	local hasAutoRod = (tonumber(data.autoRods) or 0) >= 1
	local hasEverStocked = data.hasEverStocked == true or (#(data.marketStock or {}) > 0) or ((tonumber(data.registerCash) or 0) > 0)

	if stepId == "Catch5" then
		return totalCatches >= 5 or hasEverStocked or hasUpgradedBag or hasAutoRod
	elseif stepId == "StockFish" then
		return hasEverStocked or totalEarned > 0 or hasUpgradedBag or hasAutoRod
	elseif stepId == "CollectCash" then
		return totalEarned > 0 or hasUpgradedBag or hasAutoRod
	elseif stepId == "BuyBag" then
		return hasUpgradedBag or hasAutoRod
	elseif stepId == "BuyAutoRod" then
		return hasAutoRod
	end
	return false
end

function QuestService.computeReconciledStep(data: any): (number, number)
	local stepIdx = math.max(1, math.floor(tonumber(data and data.questStep) or 1))
	local progress = math.max(0, math.floor(tonumber(data and data.questProgress) or 0))
	while true do
		local step = QuestConfig.Steps[stepIdx]
		if not step then
			return QuestConfig.CompletedStepIndex, 0
		end
		if QuestService.isStepAlreadySatisfied(step.id, data) then
			stepIdx += 1
			progress = 0
		else
			-- Keep Catch5 progress synced with totalCatches if partially done
			if step.id == "Catch5" then
				local totalCatches = tonumber(data.stats and data.stats.totalCatches) or 0
				progress = math.max(progress, math.min(step.target - 1, totalCatches))
			end
			return stepIdx, progress
		end
	end
end

function QuestService.reconcileProgress(player: Player, silent: boolean?)
	local data = DataService.get(player)
	if not data then
		return
	end
	local origStep = data.questStep
	local origProg = data.questProgress
	local advancedCount = 0
	local bonusMoney = 0
	local bonusXp = 0
	local bonusPearls = 0

	while true do
		local step = QuestConfig.Steps[data.questStep]
		if not step then
			break
		end
		if QuestService.isStepAlreadySatisfied(step.id, data) then
			data.questStep += 1
			data.questProgress = 0
			advancedCount += 1
			bonusMoney += step.rewardMoney or 0
			bonusXp += step.rewardXp or 0
			local pGain = step.rewardPearls or (if step.id == "BuyAutoRod" then RetentionConfig.Pearls.questAutoRodPearlReward else 0)
			bonusPearls += pGain
		else
			if step.id == "Catch5" then
				local totalCatches = tonumber(data.stats and data.stats.totalCatches) or 0
				if totalCatches > data.questProgress then
					data.questProgress = math.min(step.target - 1, totalCatches)
				end
			end
			break
		end
	end

	if advancedCount > 0 then
		if bonusMoney > 0 then
			DataService.addMoney(player, bonusMoney)
		end
		if bonusXp > 0 then
			DataService.addXp(player, bonusXp)
		end
		if bonusPearls > 0 then
			DataService.addPearls(player, bonusPearls)
		end
		DataService.syncClient(player)
		if not silent then
			local nextStep = QuestConfig.Steps[data.questStep]
			local nextHint = if nextStep then ("Next: " .. nextStep.title) else "Tutorial Complete!"
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "Quest",
				itemId = "Reconcile",
				displayName = string.format("Tutorial synced! +$%d • %s", bonusMoney, nextHint),
			})
		end
	elseif data.questStep ~= origStep or data.questProgress ~= origProg then
		DataService.syncClient(player)
	end
end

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
		local xpGain = step.rewardXp or 0
		data.questStep += 1
		data.questProgress = 0
		if reward > 0 then
			DataService.addMoney(player, reward)
		end
		if xpGain > 0 then
			DataService.addXp(player, xpGain)
		end
		local extraMsg = if xpGain > 0 then (" +" .. tostring(xpGain) .. " XP") else ""
		local pearlGain = step.rewardPearls or (if step.id == "BuyAutoRod" then RetentionConfig.Pearls.questAutoRodPearlReward else 0)
		if pearlGain > 0 then
			DataService.addPearls(player, pearlGain)
			Net.get("PearlDropped"):FireClient(player, { amount = pearlGain, source = "StarterQuest" })
			extraMsg ..= " + " .. tostring(pearlGain) .. " Pearl!"
		end
		-- Auto-advance any subsequent steps that this player ALREADY owns/completed!
		QuestService.reconcileProgress(player, true)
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
	local xpTxt = ""
	if (mCfg.rewardXp or 0) > 0 then
		DataService.addXp(player, mCfg.rewardXp)
		xpTxt = " | +" .. tostring(mCfg.rewardXp) .. " XP"
	end
	local pearlTxt = ""
	if mCfg.rewardPearls > 0 then
		DataService.addPearls(player, mCfg.rewardPearls)
		Net.get("PearlDropped"):FireClient(player, { amount = mCfg.rewardPearls, source = "Mission" })
		pearlTxt = " + " .. tostring(mCfg.rewardPearls) .. "🦪"
	end
	DataService.syncClient(player)
	DataService.saveNow(player)
	Net.get("RewardClaimed"):FireClient(player, {
		title = "Mission Reward Claimed!",
		rewardText = string.format("+$%d%s%s", mCfg.rewardMoney, xpTxt, pearlTxt),
		icon = "⭐",
		subtitle = mCfg.title .. " completed! Mission restarted.",
	})
	return true, "Claimed " .. missionId
end

function QuestService.Init()
	DataService.onProfileLoaded(function(player)
		QuestService.reconcileProgress(player, true)
	end)

	InventoryService.onCatch(function(player, caught)
		advance(player, "Catch5", 1)
		QuestService.reconcileProgress(player, true)
		if caught and caught.source == "Rod" then
			bumpMission(player, "Catch10", 1)
			if RarityConfig.RareOrBetter[caught.rarity] == true then
				bumpMission(player, "CatchRare", 1)
			end
		end
	end)

	MarketService.onStock(function(player)
		advance(player, "StockFish", 1)
		QuestService.reconcileProgress(player, true)
	end)

	MarketService.onCollectCash(function(player)
		advance(player, "CollectCash", 1)
		QuestService.reconcileProgress(player, true)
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
		QuestService.reconcileProgress(player, true)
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
