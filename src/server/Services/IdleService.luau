--!strict

-- Capped Offline Harbor Earnings (2h base, upgradable to 4h):
-- Offline time fills your Harbor Bucket with real fish caught by your planted Spring Auto Rods
-- and Nets, limited by both the offline time cap and the bucket's free space.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local NetsConfig = require(Shared.Config.Nets)
local RodsConfig = require(Shared.Config.Rods)
local ZonesConfig = require(Shared.Config.Zones)
local Progression = require(Shared.Config.Progression)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)
local InventoryService = require(script.Parent.InventoryService)

export type OfflineCatchSummary = {
	elapsedSeconds: number,
	cappedSeconds: number,
	capHours: number,
	rodCatches: number,
	netCatches: number,
	fishCount: number,
}

local IdleService = {}

local rng = Random.new()
local pendingOffline: { [Player]: OfflineCatchSummary } = {}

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

-- Pure function (unit-testable): calculates offline fish caught by Auto Rods & Nets,
-- capped by both the 2..4h offline cap AND remaining free space in the Harbor Bucket.
function IdleService.computeOfflineCatches(
	elapsedSeconds: number,
	capHours: number,
	autoRods: number,
	ownedNets: { [string]: boolean },
	bucketFreeSpace: number
): OfflineCatchSummary
	local clampedCapHours = math.clamp(capHours, 2, 4)
	local maxSeconds = clampedCapHours * 3600
	local safeElapsed = math.max(0, elapsedSeconds)
	local cappedSeconds = math.min(safeElapsed, maxSeconds)
	local freeSpace = math.max(0, math.floor(bucketFreeSpace))

	-- Offline catch pacing scaled via Progression.Wait (default: 1 fish / 240s per rod, 1 / 300s per net haul)
	local rodSec = math.max(1, Progression.Wait.OfflineSecondsPerRodCatch)
	local netSec = math.max(1, Progression.Wait.OfflineSecondsPerNetCatch)
	local rawRodCatches = if autoRods > 0 then math.floor((cappedSeconds / rodSec) * autoRods) else 0
	local rawNetCatches = 0
	for _, netInfo in ipairs(NetsConfig.List) do
		if ownedNets[netInfo.id] then
			rawNetCatches += math.floor((cappedSeconds / netSec) * netInfo.catchesPerHaul)
		end
	end

	-- Prioritize higher-value Auto Rod catches first within bucket capacity
	local rodCatches = math.min(rawRodCatches, freeSpace)
	local netCatches = math.min(rawNetCatches, math.max(0, freeSpace - rodCatches))
	local total = rodCatches + netCatches

	return {
		elapsedSeconds = math.floor(safeElapsed),
		cappedSeconds = math.floor(cappedSeconds),
		capHours = clampedCapHours,
		rodCatches = rodCatches,
		netCatches = netCatches,
		fishCount = total,
	}
end

local function checkOfflineOnJoin(player: Player, data: DataService.PlayerData)
	local now = os.time()
	local last = data.lastOnline or now
	local elapsed = now - last
	if elapsed < 60 then
		return
	end

	local bucketFree = math.max(0, DataService.getBucketCapacity(data) - #data.bucketContents)
	local summary = IdleService.computeOfflineCatches(elapsed, data.offlineCapHours, data.autoRods, data.nets, bucketFree)
	if summary.fishCount > 0 then
		pendingOffline[player] = summary
		task.delay(1.8, function()
			if player.Parent and pendingOffline[player] then
				Net.get("OfflineReady"):FireClient(player, summary)
			end
		end)
	end
end

function IdleService.Init()
	DataService.onProfileLoaded(function(player, data)
		checkOfflineOnJoin(player, data)
	end)

	Net.get("ClaimOffline").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ClaimOffline", 1.0) then
			return
		end
		local summary = pendingOffline[player]
		local data = DataService.get(player)
		if not summary or not data then
			return
		end
		pendingOffline[player] = nil

		local zoneId = getHighestUnlockedZone(data)
		local rod = RodsConfig.ById[data.equippedRod] or RodsConfig.List[1]
		local addedCount = 0

		local filterActive = RodsConfig.canUseCatchFilter(data.equippedRod) and type(data.catchFilter) == "table"
		for _ = 1, summary.rodCatches do
			if InventoryService.isBucketFull(player) then
				break
			end
			-- Offline Auto-Rods cap strictly at Epic (Legendary & Mythic are Manual Rod offshore catches only!)
			local roll = RollService.rollCatch(zoneId, rod.luck, rng, { eventActive = false, maxTierIndex = 3 })
			if filterActive and data.catchFilter[roll.rarity] == false then
				continue
			end
			if InventoryService.addCatch(player, roll, "AutoRod", "Bucket") then
				addedCount += 1
			end
		end

		for _ = 1, summary.netCatches do
			if InventoryService.isBucketFull(player) then
				break
			end
			local roll = RollService.rollCatch(zoneId, 1.0, rng, { commonOnly = true })
			if InventoryService.addCatch(player, roll, "Net", "Bucket") then
				addedCount += 1
			end
		end

		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Offline",
			itemId = "Claim",
			displayName = string.format("%d offline fish added to your Bucket!", addedCount),
		})
	end)

	Players.PlayerRemoving:Connect(function(player)
		pendingOffline[player] = nil
	end)
end

function IdleService.Start() end

return IdleService
