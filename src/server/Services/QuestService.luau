--!strict

-- Strict Sequential 5-Step Starter Tutorial + Repeatable Harbor Missions:
-- Step 1: Catch 5 Fish -> Step 2: Stock Market -> Step 3: Collect Cash -> Step 4: Buy Bag -> Step 5: Plant Auto Rod #1.
-- Also tracks repeatable Harbor Missions (Catch 10, Sell 10, Catch Rare+) claimable inside the Missions tab!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.Quest)
local FishConfig = require(Shared.Config.Fish)
local ItemsConfig = require(Shared.Config.Items)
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
	local hasEverCollectedCash = data.hasEverCollectedCash == true

	local lvl = math.max(1, math.floor(tonumber(data.level) or 1))
	local hasAnyBoat = type(data.boats) == "table" and next(data.boats) ~= nil
	local hasAnyNet = type(data.nets) == "table" and next(data.nets) ~= nil
	local hasPostTutorialStation = (tonumber(data.chestLevel) or 0) >= 1
		or (tonumber(data.customerLevel) or 1) >= 3
		or (tonumber(data.aquariumLevel) or 1) >= 2
	local hasStoryProgress = (tonumber(data.storyQuestIndex) or 1) > 1
		or (tonumber(data.companyQuestIndex) or 1) > 1

	-- Only genuine post-tutorial veteran milestones auto-complete all 5 tutorial steps!
	-- Never use early catches (indexCount), early coins (totalEarned), low levels (Lv.4), or starter rods,
	-- which new players with 2x Cash / 2x EXP / Daily Rewards easily reach during Steps 1-3.
	local isVeteran = lvl >= 10
		or hasAnyBoat
		or hasAnyNet
		or hasPostTutorialStation
		or hasStoryProgress
		or (tonumber(data.volcanoMazeClears) or 0) >= 1
		or (tonumber(data.mountainMazeClears) or 0) >= 1

	if isVeteran then
		return true
	end

	if stepId == "Catch5" then
		return totalCatches >= 5 or hasEverStocked or hasEverCollectedCash or hasUpgradedBag or hasAutoRod
	elseif stepId == "StockFish" then
		return hasEverStocked or hasEverCollectedCash or hasUpgradedBag or hasAutoRod
	elseif stepId == "CollectCash" then
		return hasEverCollectedCash or hasUpgradedBag or hasAutoRod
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

-- Pure unit-testable Daily Repeatable Mission reset check (resets all 3 missions & 3/3 daily caps at UTC midnight!).
function QuestService.ensureDailyMissionReset(data: any, nowSec: number?): boolean
	if type(data) ~= "table" then
		return false
	end
	local todayKey = QuestConfig.getDailyMissionDayKey(nowSec)
	if type(data.missions) ~= "table" then
		data.missions = { Catch10 = 0, Sell10 = 0, CatchRare = 0, MessinaCatch5 = 0 }
	end
	if type(data.missionCompletions) ~= "table" then
		data.missionCompletions = { Catch10 = 0, Sell10 = 0, CatchRare = 0, MessinaCatch5 = 0 }
	end
	if tonumber(data.missionResetDay) ~= todayKey then
		data.missionResetDay = todayKey
		data.dailyAllMissionsBonusClaimed = false
		for _, m in ipairs(QuestConfig.RepeatableMissions) do
			data.missions[m.id] = 0
			data.missionCompletions[m.id] = 0
		end
		return true
	end
	return false
end

local function bumpMission(player: Player, missionId: string, delta: number)
	local data = DataService.get(player)
	local mCfg = QuestConfig.RepeatableById[missionId]
	if not data or not mCfg or delta <= 0 then
		return
	end
	QuestService.ensureDailyMissionReset(data)
	local doneToday = tonumber(data.missionCompletions[missionId]) or 0
	if doneToday >= QuestConfig.MaxDailyRepeats then
		return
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
	if QuestService.ensureDailyMissionReset(data) then
		DataService.syncClient(player)
	end
	local maxDaily = QuestConfig.MaxDailyRepeats
	local doneToday = math.clamp(math.floor(tonumber(data.missionCompletions[missionId]) or 0), 0, maxDaily)
	if doneToday >= maxDaily then
		Net.get("ActionError"):FireClient(player, {
			code = "MissionDailyMaxed",
			message = string.format("%s is finished for today (%d/%d)! Resets tomorrow.", mCfg.title, maxDaily, maxDaily),
		})
		return false, "Mission daily maxed"
	end

	local cur = tonumber(data.missions and data.missions[missionId]) or 0
	if cur < mCfg.target then
		Net.get("ActionError"):FireClient(player, {
			code = "MissionIncomplete",
			message = string.format("%s not ready yet! (%d/%d)", mCfg.title, cur, mCfg.target),
		})
		return false, "Mission incomplete"
	end

	local nextDone = doneToday + 1
	data.missionCompletions[missionId] = nextDone
	-- Reset progress for next round if < 3/3 today; lock at target once 3/3 Daily Complete!
	data.missions[missionId] = if nextDone >= maxDaily then mCfg.target else 0

	local playerLevel = math.max(1, math.floor(tonumber(data.level) or 1))
	local totalMoney = QuestConfig.getScaledMissionMoney(mCfg.rewardMoney, playerLevel)
	local totalPearls = mCfg.rewardPearls
	local earnedAllBonus = false
	if nextDone >= maxDaily and not data.dailyAllMissionsBonusClaimed then
		local allMaxed = true
		for _, m in ipairs(QuestConfig.RepeatableMissions) do
			if (tonumber(data.missionCompletions[m.id]) or 0) < maxDaily then
				allMaxed = false
				break
			end
		end
		if allMaxed then
			data.dailyAllMissionsBonusClaimed = true
			earnedAllBonus = true
			totalMoney += QuestConfig.DailyAllCompleteBonus.money
			totalPearls += QuestConfig.DailyAllCompleteBonus.pearls
		end
	end

	if totalMoney > 0 then
		DataService.addMoney(player, totalMoney)
	end
	local xpTxt = ""
	local scaledXp = if (mCfg.rewardXp or 0) > 0 then QuestConfig.getScaledMissionXp(mCfg.rewardXp, playerLevel) else 0
	if scaledXp > 0 then
		DataService.addXp(player, scaledXp)
		xpTxt = " | +" .. tostring(scaledXp) .. " XP"
	end
	local pearlTxt = ""
	if totalPearls > 0 then
		DataService.addPearls(player, totalPearls)
		Net.get("PearlDropped"):FireClient(player, { amount = totalPearls, source = "Mission" })
		pearlTxt = " + " .. tostring(totalPearls) .. "🦪"
	end
	DataService.syncClient(player)
	DataService.saveNow(player)

	local subTxt = if earnedAllBonus
		then string.format("ALL %d/%d DAILY MISSIONS COMPLETE! (+$%d + %d🦪 Bonus included!)", #QuestConfig.RepeatableMissions * maxDaily, #QuestConfig.RepeatableMissions * maxDaily, QuestConfig.DailyAllCompleteBonus.money, QuestConfig.DailyAllCompleteBonus.pearls)
		elseif nextDone >= maxDaily then string.format("%s Daily Complete (%d/%d)! Resets tomorrow.", mCfg.title, nextDone, maxDaily)
		else string.format("%s (%d/%d today) — Round %d/%d started!", mCfg.title, nextDone, maxDaily, nextDone + 1, maxDaily)

	Net.get("RewardClaimed"):FireClient(player, {
		kind = "Mission",
		title = if earnedAllBonus then "🏆 Daily Mastery Complete!" else "Mission Reward Claimed!",
		rewardText = string.format("+$%d%s%s", totalMoney, xpTxt, pearlTxt),
		icon = if earnedAllBonus then "🏆" else "⭐",
		icon3D = if earnedAllBonus then "TitleCrown" else "QuestCompassStar",
		subtitle = subTxt,
	})
	return true, "Claimed " .. missionId
end

local function bumpStoryProgress(player: Player, questId: string, delta: number)
	local data = DataService.get(player)
	local sq = QuestConfig.StoryById[questId]
	if not data or not sq or delta <= 0 then
		return
	end
	if (tonumber(data.questStep) or 1) <= #QuestConfig.Steps then
		return
	end
	local activeSq = QuestConfig.StoryQuests[math.max(1, math.floor(tonumber(data.storyQuestIndex) or 1))]
	if not activeSq or activeSq.id ~= questId then
		return
	end
	local _, _, _, levelLocked, needsBriefing = QuestConfig.getStoryProgress(sq, data)
	if levelLocked or needsBriefing then
		return
	end
	if type(data.storyQuestProgress) ~= "table" then
		data.storyQuestProgress = {}
	end
	local cur = math.max(0, math.floor(tonumber(data.storyQuestProgress[questId]) or 0))
	if cur >= sq.target then
		return
	end
	data.storyQuestProgress[questId] = math.min(sq.target, cur + delta)
	DataService.syncClient(player)
end

-- Claims the player's currently active progressive Harbor Story Quest and advances to the next chapter!
function QuestService.claimStoryQuest(player: Player): (boolean, string)
	local data = DataService.get(player)
	if not data then
		return false, "No profile"
	end
	if (tonumber(data.questStep) or 1) <= #QuestConfig.Steps then
		return false, "Complete starter tutorial first"
	end
	local idx = math.max(1, math.floor(tonumber(data.storyQuestIndex) or 1))
	local sq = QuestConfig.StoryQuests[idx]
	if not sq then
		return false, "All story quests completed"
	end

	local prog, target, ready, levelLocked = QuestConfig.getStoryProgress(sq, data)
	if levelLocked then
		Net.get("ActionError"):FireClient(player, {
			code = "QuestLevelLocked",
			message = string.format("Reach Lv.%d to unlock %s!", sq.minLevel, sq.title),
		})
		return false, "Level locked"
	end
	if not ready then
		Net.get("ActionError"):FireClient(player, {
			code = "QuestIncomplete",
			message = string.format("%s not ready yet! (%d/%d)", sq.title, prog, target),
		})
		return false, "Quest incomplete"
	end

	data.storyQuestIndex = math.min(QuestConfig.AllStoryCompleteIndex, idx + 1)
	if sq.rewardMoney > 0 then
		DataService.addMoney(player, sq.rewardMoney)
	end
	local xpTxt = ""
	if sq.rewardXp > 0 then
		DataService.addXp(player, sq.rewardXp)
		xpTxt = " | +" .. tostring(sq.rewardXp) .. " XP"
	end
	local pearlTxt = ""
	if sq.rewardPearls > 0 then
		DataService.addPearls(player, sq.rewardPearls)
		Net.get("PearlDropped"):FireClient(player, { amount = sq.rewardPearls, source = "StoryQuest" })
		pearlTxt = " + " .. tostring(sq.rewardPearls) .. "🦪"
	end
	if type(sq.rewardPotionId) == "string" and (sq.rewardPotionCount or 0) > 0 then
		if type(data.potions) ~= "table" then
			data.potions = {}
		end
		local cnt = math.max(1, math.floor(sq.rewardPotionCount or 1))
		data.potions[sq.rewardPotionId] = (tonumber(data.potions[sq.rewardPotionId]) or 0) + cnt
		pearlTxt ..= " + " .. tostring(cnt) .. "🧪"
	end
	local grantedItemName: string? = nil
	if type(sq.rewardItemId) == "string" and ItemsConfig.ById[sq.rewardItemId] ~= nil then
		if type(data.items) ~= "table" then
			data.items = {}
		end
		data.items[sq.rewardItemId] = true
		grantedItemName = ItemsConfig.ById[sq.rewardItemId].displayName
		pearlTxt ..= " + 🔥 " .. grantedItemName
	end
	DataService.syncClient(player)
	DataService.saveNow(player)

	local nextSq = QuestConfig.StoryQuests[data.storyQuestIndex]
	local nextSubtitle = if grantedItemName
		then string.format("Unlocked %s! Check Inventory → ITEMS to equip it on your Hotbar!", grantedItemName)
		elseif nextSq then string.format("Next Quest: Ch.%d — %s!", nextSq.chapter, nextSq.title)
		else "All Harbor Quests Complete! Next Quest: ???"

	Net.get("RewardClaimed"):FireClient(player, {
		kind = "StoryQuest",
		title = string.format("Chapter %d Complete!", sq.chapter),
		rewardText = string.format("+$%d%s%s", sq.rewardMoney, xpTxt, pearlTxt),
		icon = if grantedItemName then "🔥" else "📜",
		icon3D = if grantedItemName then "ItemsTab" else "QuestScroll",
		subtitle = nextSubtitle,
	})
	return true, "Claimed " .. sq.id
end

local function bumpCompanyProgress(player: Player, questId: string, delta: number)
	local data = DataService.get(player)
	local cq = QuestConfig.CompanyById[questId]
	if not data or not cq or delta <= 0 then
		return
	end
	local activeCq = QuestConfig.CompanyQuests[math.max(1, math.floor(tonumber(data.companyQuestIndex) or 1))]
	if not activeCq or activeCq.id ~= questId then
		return
	end
	local _, _, _, levelLocked, needsBriefing = QuestConfig.getCompanyProgress(cq, data)
	if levelLocked or needsBriefing then
		return
	end
	if type(data.companyQuestProgress) ~= "table" then
		data.companyQuestProgress = {}
	end
	local cur = math.max(0, math.floor(tonumber(data.companyQuestProgress[questId]) or 0))
	if cur >= cq.target then
		return
	end
	data.companyQuestProgress[questId] = math.min(cq.target, cur + delta)
	DataService.syncClient(player)
end

function QuestService.onNpcTalked(player: Player, npcId: string)
	local data = DataService.get(player)
	if not data or type(npcId) ~= "string" then
		return
	end
	local tutDone = (tonumber(data.questStep) or 1) > #QuestConfig.Steps
	local sqIdx = math.max(1, math.floor(tonumber(data.storyQuestIndex) or 1))
	local sq = QuestConfig.StoryQuests[sqIdx]
	local matchesStory = false
	if tutDone and sq and sq.npcId == npcId then
		local _, _, _, locked = QuestConfig.getStoryProgress(sq, data)
		matchesStory = not locked
	end
	local cqIdx = math.max(1, math.floor(tonumber(data.companyQuestIndex) or 1))
	local cq = QuestConfig.CompanyQuests[cqIdx]
	local matchesCompany = false
	if cq and cq.npcId == npcId then
		local _, _, _, locked = QuestConfig.getCompanyProgress(cq, data)
		matchesCompany = not locked
	end
	if not matchesStory and not matchesCompany then
		return
	end
	if type(data.talkedNpcs) ~= "table" then
		data.talkedNpcs = {}
	end
	if type(data.acceptedChapters) ~= "table" then
		data.acceptedChapters = {}
	end
	local changed = false
	if data.talkedNpcs[npcId] ~= true then
		data.talkedNpcs[npcId] = true
		changed = true
	end
	local acceptedTitle: string? = nil
	if matchesStory and sq and sq.requiresNpcTalkFirst ~= false and data.acceptedChapters[sq.id] ~= true then
		data.acceptedChapters[sq.id] = true
		acceptedTitle = sq.title
		changed = true
	end
	if matchesCompany and cq and cq.requiresNpcTalkFirst ~= false and data.acceptedChapters[cq.id] ~= true then
		data.acceptedChapters[cq.id] = true
		acceptedTitle = acceptedTitle or cq.title
		changed = true
	end
	if changed then
		DataService.syncClient(player)
		DataService.saveNow(player)
		if acceptedTitle then
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "QuestAccepted",
				itemId = npcId,
				displayName = "📜 Quest Started: " .. acceptedTitle,
			})
		end
	end
end

function QuestService.claimCompanyQuest(player: Player): (boolean, string)
	local data = DataService.get(player)
	if not data then
		return false, "No profile"
	end
	local idx = math.max(1, math.floor(tonumber(data.companyQuestIndex) or 1))
	local cq = QuestConfig.CompanyQuests[idx]
	if not cq then
		return false, "All Messina Company contracts completed"
	end
	local prog, target, ready, levelLocked = QuestConfig.getCompanyProgress(cq, data)
	if levelLocked then
		Net.get("ActionError"):FireClient(player, {
			code = "CompanyQuestLocked",
			message = string.format("Reach Lv.%d to unlock %s!", cq.minLevel, cq.title),
		})
		return false, "Level locked"
	end
	if not ready then
		Net.get("ActionError"):FireClient(player, {
			code = "CompanyQuestIncomplete",
			message = string.format("%s not ready yet! (%d/%d)", cq.title, prog, target),
		})
		return false, "Incomplete"
	end

	data.companyQuestIndex = math.min(QuestConfig.AllCompanyCompleteIndex, idx + 1)
	if cq.rewardMoney > 0 then
		DataService.addMoney(player, cq.rewardMoney)
	end
	local xpTxt = ""
	if cq.rewardXp > 0 then
		DataService.addXp(player, cq.rewardXp)
		xpTxt = " | +" .. tostring(cq.rewardXp) .. " XP"
	end
	local pearlTxt = ""
	if cq.rewardPearls > 0 then
		DataService.addPearls(player, cq.rewardPearls)
		Net.get("PearlDropped"):FireClient(player, { amount = cq.rewardPearls, source = "CompanyQuest" })
		pearlTxt = " + " .. tostring(cq.rewardPearls) .. "🦪"
	end
	if type(cq.rewardPotionId) == "string" and (cq.rewardPotionCount or 0) > 0 then
		if type(data.potions) ~= "table" then
			data.potions = {}
		end
		local cnt = math.max(1, math.floor(cq.rewardPotionCount or 1))
		data.potions[cq.rewardPotionId] = (tonumber(data.potions[cq.rewardPotionId]) or 0) + cnt
		pearlTxt ..= " + " .. tostring(cnt) .. "🧪"
	end
	local grantedItemName: string? = nil
	if type(cq.rewardItemId) == "string" and ItemsConfig.ById[cq.rewardItemId] ~= nil then
		if type(data.items) ~= "table" then
			data.items = {}
		end
		data.items[cq.rewardItemId] = true
		grantedItemName = ItemsConfig.ById[cq.rewardItemId].displayName
		pearlTxt ..= " + 🔥 " .. grantedItemName
	end
	DataService.syncClient(player)
	DataService.saveNow(player)

	local nextCq = QuestConfig.CompanyQuests[data.companyQuestIndex]
	local nextSubtitle = if grantedItemName
		then string.format("Unlocked %s! Check Inventory → ITEMS to equip it on your Hotbar!", grantedItemName)
		elseif nextCq then string.format("Next Contract: %s!", nextCq.title)
		else "Messina Company Partner! +10% Export Desk Unlocked!"

	Net.get("RewardClaimed"):FireClient(player, {
		kind = "CompanyQuest",
		title = string.format("⚓ Messina Contract %d Complete!", cq.chapter),
		rewardText = string.format("+$%d%s%s", cq.rewardMoney, xpTxt, pearlTxt),
		icon = if grantedItemName then "🔥" else "⚓",
		icon3D = if grantedItemName then "ItemsTab" else "ZoneMessinaAnchor",
		subtitle = nextSubtitle,
	})
	return true, "Claimed " .. cq.id
end

function QuestService.Init()
	DataService.onProfileLoaded(function(player, data)
		if QuestService.ensureDailyMissionReset(data) then
			DataService.syncClient(player)
		end
		QuestService.reconcileProgress(player, true)
	end)

	InventoryService.onCatch(function(player, caught)
		advance(player, "Catch5", 1)
		QuestService.reconcileProgress(player, true)
		if caught and caught.source == "Rod" then
			bumpMission(player, "Catch10", 1)
			if RarityConfig.RareOrBetter[caught.rarity] == true then
				bumpMission(player, "CatchRare", 1)
				bumpStoryProgress(player, "Story_RareCatch3", 1)
			end
			if caught.rarity == "Epic" or caught.rarity == "Legendary" or caught.rarity == "Mythic" then
				bumpStoryProgress(player, "Story_EpicCatch", 1)
			end
			if caught.rarity == "Legendary" or caught.rarity == "Mythic" then
				bumpStoryProgress(player, "Story_LegendaryCatch", 1)
			end
			local curWeather = tostring(workspace:GetAttribute("WeatherId") or "Clear")
			if workspace:GetAttribute("IsNightTide") == true or curWeather ~= "Clear" then
				bumpStoryProgress(player, "Story_WeatherHunter", 1)
			end
			local fInfo = FishConfig.ById[caught.fishId]
			if fInfo then
				if fInfo.zone == "CoralBay" then
					bumpStoryProgress(player, "Story_CoralVoyage", 1)
				elseif fInfo.zone == "MythicZone" then
					bumpStoryProgress(player, "Story_MythicVoyage", 1)
				elseif fInfo.zone == "MessinaStraits" then
					bumpMission(player, "MessinaCatch5", 1)
					bumpCompanyProgress(player, "Company_TameStrait", 1)
					if RarityConfig.RareOrBetter[caught.rarity] == true then
						bumpCompanyProgress(player, "Company_BoilingRare", 1)
					end
				end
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

	Net.get("ClaimStoryQuest").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ClaimStoryQuest", 0.4) then
			return
		end
		QuestService.claimStoryQuest(player)
	end)

	Net.get("ClaimCompanyQuest").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ClaimCompanyQuest", 0.4) then
			return
		end
		QuestService.claimCompanyQuest(player)
	end)
end

function QuestService.Start() end

return QuestService
