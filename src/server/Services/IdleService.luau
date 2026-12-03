--!strict

-- Auto Rod, Common-only Nets, and Capped Offline Earnings (2h base, upgradable to 4h) — doc Part 1 §5.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local NetsConfig = require(Shared.Config.Nets)
local RodsConfig = require(Shared.Config.Rods)
local ZonesConfig = require(Shared.Config.Zones)
local RarityConfig = require(Shared.Config.Rarity)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)
local InventoryService = require(script.Parent.InventoryService)

export type OfflineSummary = {
	elapsedSeconds: number,
	cappedSeconds: number,
	capHours: number,
	coins: number,
}

local IdleService = {}

local rng = Random.new()
local autoTimers: { [Player]: number } = {}
local netTimers: { [Player]: { [string]: number } } = {}
local pendingOffline: { [Player]: OfflineSummary } = {}

local function getHighestUnlockedZone(data: DataService.PlayerData): string
	local bestId = "ShallowDock"
	local bestOrder = 0
	for _, zone in ipairs(ZonesConfig.List) do
		if data.zones[zone.id] and zone.order > bestOrder then
			bestOrder = zone.order
			bestId = zone.id
		end
	end
	return bestId
end

-- Pure function so tests can verify offline cap math cleanly
function IdleService.computeOfflineEarnings(
	elapsedSeconds: number,
	capHours: number,
	hasAutoRod: boolean,
	ownedNets: { [string]: boolean }
): OfflineSummary
	local clampedCapHours = math.clamp(capHours, 2, 4)
	local maxSeconds = clampedCapHours * 3600
	local safeElapsed = math.max(0, elapsedSeconds)
	local cappedSeconds = math.min(safeElapsed, maxSeconds)

	local ratePerMinute = 0
	if hasAutoRod then
		ratePerMinute += NetsConfig.AutoRod.offlineValuePerMinute
	end
	for _, netInfo in ipairs(NetsConfig.List) do
		if ownedNets[netInfo.id] then
			-- Common fish haul offline rate
			ratePerMinute += (60 / netInfo.intervalSeconds) * netInfo.catchesPerHaul * 4
		end
	end

	local minutes = cappedSeconds / 60
	local coins = math.floor(minutes * ratePerMinute)

	return {
		elapsedSeconds = math.floor(safeElapsed),
		cappedSeconds = math.floor(cappedSeconds),
		capHours = clampedCapHours,
		coins = coins,
	}
end

local function checkOfflineOnJoin(player: Player, data: DataService.PlayerData)
	local now = os.time()
	local last = data.lastOnline or now
	local elapsed = now - last

	if elapsed < 60 then
		return
	end

	local summary = IdleService.computeOfflineEarnings(elapsed, data.offlineCapHours, data.autoRod, data.nets)
	if summary.coins > 0 then
		pendingOffline[player] = summary
		task.delay(1.5, function()
			if player.Parent and pendingOffline[player] then
				Net.get("OfflineReady"):FireClient(player, summary)
			end
		end)
	end
end

function IdleService.Init()
	DataService.onProfileLoaded(function(player, data)
		autoTimers[player] = os.clock()
		netTimers[player] = {}
		checkOfflineOnJoin(player, data)
	end)

	Net.get("ClaimOffline").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ClaimOffline", 1.0) then
			return
		end
		local summary = pendingOffline[player]
		if not summary then
			return
		end
		pendingOffline[player] = nil
		DataService.addMoney(player, summary.coins)
		Net.get("SellFeedback"):FireClient(player, {
			count = 0,
			earned = summary.coins,
			mode = "Offline",
		})
	end)

	Players.PlayerRemoving:Connect(function(player)
		autoTimers[player] = nil
		netTimers[player] = nil
		pendingOffline[player] = nil
	end)
end

function IdleService.Start()
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()

			for _, player in ipairs(Players:GetPlayers()) do
				local data = DataService.get(player)
				if not data or InventoryService.isBagFull(player) then
					continue
				end

				local zoneId = getHighestUnlockedZone(data)

				-- 1. Auto Rod tick (full rarity + mutation rolls, counts for Rare Fish Bounty)
				if data.autoRod then
					local lastAuto = autoTimers[player] or now
					if (now - lastAuto) >= NetsConfig.AutoRod.intervalSeconds then
						autoTimers[player] = now
						local rod = RodsConfig.ById[data.equippedRod] or RodsConfig.List[1]
						local roll = RollService.rollCatch(zoneId, rod.luck, rng, {
							eventActive = false,
						})
						local added, _, isNewIndex, leveledUp = InventoryService.addCatch(player, roll, "AutoRod")
						if added then
							Net.get("CatchResult"):FireClient(player, {
								fishId = roll.fishId,
								displayName = roll.displayName,
								rarity = roll.rarity,
								mutation = roll.mutation,
								weight = roll.weight,
								value = roll.value,
								isFirstCatch = false,
								isNewIndex = isNewIndex,
								leveledUp = leveledUp,
								source = "AutoRod",
							})
							local tier = RarityConfig.Tiers[roll.rarity]
							if tier and tier.announceServer then
								Net.get("RareAnnouncement"):FireAllClients({
									playerName = player.DisplayName,
									fishName = roll.displayName,
									rarity = roll.rarity,
									mutation = roll.mutation,
									weight = roll.weight,
								})
							end
						end
					end
				end

				-- 2. Nets tick (strictly Common fish only, doc Part 1 §5)
				local pNetTimers = netTimers[player]
				if not pNetTimers then
					pNetTimers = {}
					netTimers[player] = pNetTimers
				end

				for _, netInfo in ipairs(NetsConfig.List) do
					if data.nets[netInfo.id] and not InventoryService.isBagFull(player) then
						local lastNet = pNetTimers[netInfo.id]
						if not lastNet then
							pNetTimers[netInfo.id] = now
						elseif (now - lastNet) >= netInfo.intervalSeconds then
							pNetTimers[netInfo.id] = now
							for _ = 1, netInfo.catchesPerHaul do
								if InventoryService.isBagFull(player) then
									break
								end
								local roll = RollService.rollCatch(zoneId, 1.0, rng, {
									commonOnly = true,
								})
								local added, _, isNewIndex, leveledUp = InventoryService.addCatch(player, roll, "Net")
								if added then
									Net.get("CatchResult"):FireClient(player, {
										fishId = roll.fishId,
										displayName = roll.displayName,
										rarity = roll.rarity,
										mutation = nil,
										weight = roll.weight,
										value = roll.value,
										isFirstCatch = false,
										isNewIndex = isNewIndex,
										leveledUp = leveledUp,
										source = "Net",
									})
								end
							end
						end
					end
				end
			end
		end
	end)
end

return IdleService
