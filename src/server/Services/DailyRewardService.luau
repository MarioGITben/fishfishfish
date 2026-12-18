--!strict

-- Server-authoritative 7-Day Daily Rewards Calendar (Cash up to $1,000 + Claimable Luck Potions)
-- & Drinkable Luck Potion Activation Service.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

local DailyRewardService = {}

-- Pure testable helper: returns (canClaimNow, nextDay1To7, secondsUntilNextClaim, streakReset)
function DailyRewardService.evaluateClaimStatus(
	dailyStreak: number,
	lastDailyClaim: number,
	now: number
): (boolean, number, number, boolean)
	local streak = math.clamp(math.floor(tonumber(dailyStreak) or 0), 0, #DailyRewardsConfig.Days)
	local lastClaim = math.max(0, math.floor(tonumber(lastDailyClaim) or 0))
	local totalDays = #DailyRewardsConfig.Days

	if lastClaim <= 0 then
		return true, 1, 0, false
	end

	local elapsed = math.max(0, now - lastClaim)
	if elapsed < DailyRewardsConfig.ClaimCooldownSeconds then
		local remaining = DailyRewardsConfig.ClaimCooldownSeconds - elapsed
		local nextDay = (streak % totalDays) + 1
		return false, nextDay, remaining, false
	end

	-- Within 48h grace window -> preserve & advance streak; otherwise reset cleanly to Day 1
	if elapsed > DailyRewardsConfig.StreakGraceSeconds then
		return true, 1, 0, true
	end

	local nextDay = (streak % totalDays) + 1
	return true, nextDay, 0, false
end

function DailyRewardService.claimDaily(player: Player): (boolean, string)
	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end

	local now = os.time()
	local canClaim, nextDay, remaining = DailyRewardService.evaluateClaimStatus(
		data.dailyStreak or 0,
		data.lastDailyClaim or 0,
		now
	)
	if not canClaim then
		local hrs = math.floor(remaining / 3600)
		local mins = math.floor((remaining % 3600) / 60)
		Net.get("ActionError"):FireClient(player, {
			code = "DailyCooldown",
			message = string.format("Next Daily Reward ready in %dh %dm!", hrs, mins),
		})
		return false, "Daily cooldown active"
	end

	local rewardDef = DailyRewardsConfig.Days[nextDay] or DailyRewardsConfig.Days[1]
	data.dailyStreak = nextDay
	data.lastDailyClaim = now

	if rewardDef.cash > 0 then
		DataService.addMoney(player, rewardDef.cash)
	end

	local potionAwardedName: string? = nil
	if rewardDef.potionId and rewardDef.potionCount > 0 then
		local pDef = DailyRewardsConfig.PotionById[rewardDef.potionId]
		if pDef then
			if type(data.potions) ~= "table" then
				data.potions = {}
			end
			data.potions[pDef.id] = (tonumber(data.potions[pDef.id]) or 0) + rewardDef.potionCount
			potionAwardedName = string.format("%d× %s", rewardDef.potionCount, pDef.displayName)
		end
	end

	DataService.syncClient(player)
	DataService.saveNow(player)

	local parts = {}
	if rewardDef.cash > 0 then
		table.insert(parts, Format.money(rewardDef.cash))
	end
	if potionAwardedName then
		table.insert(parts, potionAwardedName)
	end
	local rewardSummary = table.concat(parts, " + ")

	Net.get("RewardClaimed"):FireClient(player, {
		kind = if nextDay == 7 then "DailyJackpot" else "Daily",
		day = nextDay,
		title = string.format("Day %d Daily Reward Claimed!", nextDay),
		rewardText = rewardSummary,
		icon = rewardDef.icon,
		icon3D = rewardDef.icon3D,
	})
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "DailyReward",
		itemId = "Day_" .. tostring(nextDay),
		displayName = string.format("Day %d Claimed: %s!", nextDay, rewardSummary),
		silent = true,
	})

	return true, "Claimed Day " .. tostring(nextDay)
end

-- Pure testable helper: resolves potion stacking with anti-exploit weaker-tier guard & 60m duration cap
function DailyRewardService.resolvePotionActivation(
	curBoost: DataService.ActiveLuckBoost?,
	pDef: DailyRewardsConfig.PotionDef,
	now: number
): (boolean, DataService.ActiveLuckBoost?, string?)
	local maxDur = DailyRewardsConfig.MaxActiveDurationSeconds or 3600
	local maxExpires = now + maxDur
	local newExpires = math.min(maxExpires, now + pDef.durationSeconds)
	local newBonus = pDef.luckBonus
	local newLabel = pDef.shortLabel
	local newPotionId = pDef.id
	local newMutMult = math.max(1.0, pDef.mutationMultiplier or 1.0)
	local newGiantMult = math.max(1.0, pDef.giantChanceMult or 1.0)

	if type(curBoost) == "table" and (tonumber(curBoost.expiresAt) or 0) > now then
		local curBonus = tonumber(curBoost.bonus) or 0
		if curBonus > (pDef.luckBonus + 0.001) then
			return false, nil, string.format(
				"A stronger %s boost is already active! Wait for it to expire before drinking %s.",
				tostring(curBoost.label or "Luck"),
				pDef.displayName
			)
		end
		newExpires = math.min(maxExpires, math.floor(tonumber(curBoost.expiresAt) or now) + pDef.durationSeconds)
	end

	return true, {
		potionId = newPotionId,
		label = newLabel,
		bonus = newBonus,
		mutationMultiplier = newMutMult,
		giantChanceMult = newGiantMult,
		expiresAt = newExpires,
	}, nil
end

function DailyRewardService.usePotion(player: Player, potionId: any): (boolean, string)
	if type(potionId) ~= "string" then
		return false, "Invalid potion"
	end
	local pDef = DailyRewardsConfig.PotionById[potionId]
	if not pDef then
		return false, "Unknown potion"
	end
	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end

	local owned = tonumber(data.potions and data.potions[pDef.id]) or 0
	if owned <= 0 then
		Net.get("ActionError"):FireClient(player, {
			code = "NoPotion",
			message = "You don't have any " .. pDef.displayName .. "s! Buy more at Trading Island or Messina Town, or claim Daily Rewards.",
		})
		return false, "No potion owned"
	end

	local now = os.time()
	local ok, nextBoost, blockMsg = DailyRewardService.resolvePotionActivation(data.activeLuckBoost, pDef, now)
	if not ok or not nextBoost then
		Net.get("ActionError"):FireClient(player, {
			code = "StrongerPotionActive",
			message = blockMsg or "A stronger Luck Elixir is already active!",
		})
		return false, blockMsg or "Stronger potion active"
	end

	data.potions[pDef.id] = owned - 1
	data.activeLuckBoost = nextBoost

	DataService.syncClient(player)
	DataService.saveNow(player)

	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Potion",
		itemId = pDef.id,
		displayName = string.format("%s %s active! (%s)", pDef.icon, pDef.displayName, nextBoost.label),
	})
	return true, "Activated " .. pDef.id
end

function DailyRewardService.Init()
	Net.get("ClaimDailyReward").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ClaimDailyReward", 0.5) then
			return
		end
		DailyRewardService.claimDaily(player)
	end)

	Net.get("UsePotion").OnServerEvent:Connect(function(player, potionId)
		if not RateLimiter.allow(player, "UsePotion", 0.4) then
			return
		end
		DailyRewardService.usePotion(player, potionId)
	end)
end

function DailyRewardService.Start()
	-- Cleanly sync clients when an active Luck Potion expires so HUD pill & rod shimmer turn off automatically!
	task.spawn(function()
		while true do
			task.wait(2)
			local now = os.time()
			for _, player in ipairs(Players:GetPlayers()) do
				local data = DataService.get(player)
				if data and type(data.activeLuckBoost) == "table" and (tonumber(data.activeLuckBoost.expiresAt) or 0) <= now then
					data.activeLuckBoost = nil
					DataService.syncClient(player)
				end
			end
		end
	end)
end

return DailyRewardService
