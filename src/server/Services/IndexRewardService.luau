--!strict

-- Fish Index Milestone Payouts & Exclusive Prismatic Index Rod (Retention Plan §3 & §6):
-- Completing rows or unique counts rewards Coins, Pearls, and the unbuyable PrismaticIndexRod.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RetentionConfig = require(Shared.Config.Retention)
local RodsConfig = require(Shared.Config.Rods)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RodToolService = require(script.Parent.RodToolService)

export type MilestoneProgress = {
	id: string,
	current: number,
	target: number,
	complete: boolean,
	claimed: boolean,
}

local IndexRewardService = {}

-- Pure testable evaluator for any Index Milestone
function IndexRewardService.evaluateMilestone(data: DataService.PlayerData, milestone: any): MilestoneProgress
	local index = data.index or {}
	local current = 0
	local target = 1

	if milestone.kind == "Count" then
		target = milestone.target or 10
		current = DataService.getIndexCount(data)
	elseif milestone.kind == "Zone" then
		local list = FishConfig.ByZone[milestone.zone] or {}
		target = #list
		for _, f in ipairs(list) do
			if index[f.id] and (index[f.id].caught or 0) > 0 then
				current += 1
			end
		end
	elseif milestone.kind == "Night" then
		target = 0
		for _, f in ipairs(FishConfig.List) do
			if (f :: any).nightOnly then
				target += 1
				if index[f.id] and (index[f.id].caught or 0) > 0 then
					current += 1
				end
			end
		end
		target = math.max(1, target)
	elseif milestone.kind == "Rarity" then
		target = 0
		for _, f in ipairs(FishConfig.List) do
			if f.rarity == milestone.rarity then
				target += 1
				if index[f.id] and (index[f.id].caught or 0) > 0 then
					current += 1
				end
			end
		end
		target = math.max(1, target)
	end

	local claimed = data.claimedIndexMilestones and data.claimedIndexMilestones[milestone.id] == true
	return {
		id = milestone.id,
		current = math.min(current, target),
		target = target,
		complete = current >= target,
		claimed = claimed,
	}
end

function IndexRewardService.claimMilestone(player: Player, milestoneId: any): (boolean, string)
	if type(milestoneId) ~= "string" then
		return false, "Invalid milestone"
	end

	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end

	local targetMs = nil
	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		if ms.id == milestoneId then
			targetMs = ms
			break
		end
	end
	if not targetMs then
		return false, "Unknown milestone"
	end

	local progress = IndexRewardService.evaluateMilestone(data, targetMs)
	if progress.claimed then
		Net.get("ActionError"):FireClient(player, { code = "AlreadyClaimed", message = "Milestone reward already claimed!" })
		return false, "Already claimed"
	end
	if not progress.complete then
		Net.get("ActionError"):FireClient(player, {
			code = "MilestoneLocked",
			message = string.format("Not complete yet! (%d / %d discovered)", progress.current, progress.target),
		})
		return false, "Milestone not complete yet"
	end

	-- Atomic claim step
	data.claimedIndexMilestones[targetMs.id] = true
	if (targetMs.rewardMoney or 0) > 0 then
		data.money += math.floor(targetMs.rewardMoney)
		data.stats.totalEarned += math.floor(targetMs.rewardMoney)
	end
	if (targetMs.rewardPearls or 0) > 0 then
		data.pearls += math.floor(targetMs.rewardPearls)
		Net.get("PearlDropped"):FireClient(player, {
			amount = targetMs.rewardPearls,
			source = "IndexMilestone",
		})
	end

	local rodMsg = ""
	if targetMs.rewardRodId and RodsConfig.ById[targetMs.rewardRodId] then
		data.rods[targetMs.rewardRodId] = true
		data.equippedRod = targetMs.rewardRodId
		RodToolService.giveEquippedRod(player)
		rodMsg = " + " .. RodsConfig.ById[targetMs.rewardRodId].displayName .. "!"
	end

	DataService.syncClient(player)
	DataService.saveNow(player)

	local rewardParts = {}
	if (targetMs.rewardMoney or 0) > 0 then
		table.insert(rewardParts, "+$" .. tostring(targetMs.rewardMoney))
	end
	if (targetMs.rewardPearls or 0) > 0 then
		table.insert(rewardParts, "+" .. tostring(targetMs.rewardPearls) .. " Pearls")
	end
	if rodMsg ~= "" then
		table.insert(rewardParts, RodsConfig.ById[targetMs.rewardRodId].displayName)
	end
	Net.get("RewardClaimed"):FireClient(player, {
		kind = "Index",
		title = "Fish Index Reward!",
		rewardText = table.concat(rewardParts, " + "),
		icon = "📖",
		icon3D = "Index",
		subtitle = targetMs.title .. " milestone completed!",
	})
	return true, "Claimed " .. targetMs.id
end

function IndexRewardService.claimAllMilestones(player: Player): (number, number, number)
	local data = DataService.get(player)
	if not data then
		return 0, 0, 0
	end

	local claimedCount = 0
	local totalCoins = 0
	local totalPearls = 0
	local rodUnlocked: string? = nil

	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		local progress = IndexRewardService.evaluateMilestone(data, ms)
		if progress.complete and not progress.claimed then
			data.claimedIndexMilestones[ms.id] = true
			claimedCount += 1
			if (ms.rewardMoney or 0) > 0 then
				local amt = math.floor(ms.rewardMoney)
				data.money += amt
				data.stats.totalEarned += amt
				totalCoins += amt
			end
			if (ms.rewardPearls or 0) > 0 then
				local p = math.floor(ms.rewardPearls)
				data.pearls += p
				totalPearls += p
			end
			if ms.rewardRodId and RodsConfig.ById[ms.rewardRodId] then
				data.rods[ms.rewardRodId] = true
				data.equippedRod = ms.rewardRodId
				RodToolService.giveEquippedRod(player)
				rodUnlocked = RodsConfig.ById[ms.rewardRodId].displayName
			end
		end
	end

	if claimedCount == 0 then
		Net.get("ActionError"):FireClient(player, {
			code = "NothingToClaim",
			message = "No completed Fish Index rewards ready to claim yet!",
		})
		return 0, 0, 0
	end

	if totalPearls > 0 then
		Net.get("PearlDropped"):FireClient(player, {
			amount = totalPearls,
			source = "IndexMilestone",
		})
	end

	DataService.syncClient(player)
	DataService.saveNow(player)

	local rodStr = if rodUnlocked then (" + " .. rodUnlocked) else ""
	Net.get("RewardClaimed"):FireClient(player, {
		kind = "Index",
		title = string.format("Claimed %d Index Reward%s!", claimedCount, if claimedCount == 1 then "" else "s"),
		rewardText = string.format("+$%d + %d Pearls%s", totalCoins, totalPearls, rodStr),
		icon = "🏆",
		icon3D = "TitleCrown",
		subtitle = "All ready Fish Index milestones collected!",
	})
	return claimedCount, totalCoins, totalPearls
end

function IndexRewardService.Init()
	Net.get("ClaimIndexReward").OnServerEvent:Connect(function(player, milestoneId)
		if not RateLimiter.allow(player, "ClaimIndexReward", 0.5) then
			return
		end
		IndexRewardService.claimMilestone(player, milestoneId)
	end)

	Net.get("ClaimAllIndexRewards").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ClaimAllIndexRewards", 0.5) then
			return
		end
		IndexRewardService.claimAllMilestones(player)
	end)
end

function IndexRewardService.Start() end

return IndexRewardService
