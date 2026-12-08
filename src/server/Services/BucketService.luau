--!strict

-- Manages planted Spring Auto Rods (1..3) and Common-only Nets filling each player's Harbor Bucket,
-- plus walking up to collect the bucket into the player's Bag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local NetsConfig = require(Shared.Config.Nets)
local RodsConfig = require(Shared.Config.Rods)
local ZonesConfig = require(Shared.Config.Zones)
local RarityConfig = require(Shared.Config.Rarity)
local RetentionConfig = require(Shared.Config.Retention)
local Progression = require(Shared.Config.Progression)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RollService = require(script.Parent.RollService)
local InventoryService = require(script.Parent.InventoryService)
local PlotService = require(script.Parent.PlotService)

local BucketService = {}

local rng = Random.new()
local rodTimers: { [Player]: { [number]: number } } = {}
local netTimers: { [Player]: { [string]: number } } = {}
local netSessionStart: { [Player]: { [string]: number } } = {}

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

-- Pure helper (unit-testable): transfers fish from bucketContents -> bagContents up to bag capacity.
function BucketService.transferBucketToBag(data: DataService.PlayerData): (number, number)
	local bucket = data.bucketContents
	if #bucket == 0 then
		return 0, 0
	end

	local bagCap = DataService.getBagCapacity(data)
	local freeSpace = math.max(0, bagCap - #data.bagContents)
	if freeSpace <= 0 then
		return 0, #bucket
	end

	local moveCount = math.min(#bucket, freeSpace)
	for _ = 1, moveCount do
		local fish = table.remove(bucket, 1)
		if fish then
			table.insert(data.bagContents, fish)
		end
	end

	return moveCount, #bucket
end

function BucketService.collectBucket(player: Player): (boolean, number, number)
	local data = DataService.get(player)
	if not data then
		return false, 0, 0
	end

	if not PlotService.isNear(player, "BucketPad", HarborConfig.Interaction.bucketRange) then
		Net.get("FishEscaped"):FireClient(player, { reason = "GoToBucket" })
		return false, 0, #data.bucketContents
	end

	if #data.bucketContents == 0 then
		Net.get("FishEscaped"):FireClient(player, { reason = "BucketEmpty" })
		return false, 0, 0
	end

	local moved, remaining = BucketService.transferBucketToBag(data)
	if moved == 0 then
		Net.get("FishEscaped"):FireClient(player, { reason = "BagFull" })
		return false, 0, remaining
	end

	-- Emptying the Harbor Bucket refreshes every owned net's active fixed time-cap session!
	local pStart = netSessionStart[player]
	if pStart then
		local nowT = os.clock()
		for netId in pairs(pStart) do
			pStart[netId] = nowT
		end
	end
	local plotModel = PlotService.getPlot(player)
	if plotModel then
		plotModel:SetAttribute("NetCappedIds", "")
	end

	DataService.syncClient(player)

	local msg = if remaining > 0
		then string.format("Collected %d fish! (%d left in bucket)", moved, remaining)
		else string.format("Collected %d fish from bucket!", moved)

	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Bucket",
		itemId = "Collect",
		displayName = msg,
	})

	return true, moved, remaining
end

function BucketService.Init()
	Net.get("CollectBucket").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "CollectBucket", 0.35) then
			return
		end
		BucketService.collectBucket(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		rodTimers[player] = nil
		netTimers[player] = nil
		netSessionStart[player] = nil
	end)
end

function BucketService.Start()
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			local rodInterval = HarborConfig.AutoRod.intervalSeconds
			local isNight = workspace:GetAttribute("IsNightTide") == true
			local netSpeedMult = if isNight then RetentionConfig.NightTide.nightNetSpeedMultiplier else 1.0

			for _, player in ipairs(Players:GetPlayers()) do
				local data = DataService.get(player)
				if not data or InventoryService.isBucketFull(player) then
					continue
				end

				local plotId = PlotService.getPlotId(player)
				local zoneId = getHighestUnlockedZone(data)

				-- 1. Planted Spring Auto Rods (1..3) — each spot independently uses its own assigned rod's speed & luck (Bucket-only, zero self-inventory!)
				if data.autoRods > 0 then
					local timers = rodTimers[player]
					if not timers then
						timers = {}
						rodTimers[player] = timers
					end

					for rodIndex = 1, data.autoRods do
						if InventoryService.isBucketFull(player) then
							break
						end

						local spotInfo = DataService.getAutoRodSpotInfo(data, rodIndex)
						local effectiveRodInterval = spotInfo.interval or rodInterval
						local autoLuck = spotInfo.luck or 1.0

						local lastTick = timers[rodIndex]
						if not lastTick then
							local offset = (rodIndex - 1) * (effectiveRodInterval / 3)
							timers[rodIndex] = now - (effectiveRodInterval - 3) + offset
						elseif (now - lastTick) >= effectiveRodInterval then
							timers[rodIndex] = now
							local roll = RollService.rollCatch(zoneId, autoLuck, rng, {
								eventActive = false,
								isNight = isNight,
								maxTierIndex = 3, -- Epic max: Legendary & Mythic are strictly Manual Rod offshore catches!
							})
							-- Planted Auto-Rods are independent from the player's Auto-Fishing Catch Filter (never skipped!)
							local added = InventoryService.addCatch(player, roll, "AutoRod", "Bucket")
							if added and plotId then
								local pPlot = PlotService.getPlotById(plotId)
								local pMc = if pPlot then (pPlot.PrimaryPart or pPlot:FindFirstChild("MarketCounter", true)) else nil
								local autoPayload = {
									plotId = plotId,
									rodIndex = rodIndex,
									fishId = roll.fishId,
									rarity = roll.rarity,
									mutation = roll.mutation,
								}
								if pMc and pMc:IsA("BasePart") then
									Net.fireNear("AutoRodCatch", pMc.Position, 240, autoPayload, player)
								else
									Net.get("AutoRodCatch"):FireAllClients(autoPayload)
								end
							end
						end
					end
				end

				-- 2. Nets (Common fish only -> drops into Bucket; fixed capHours session limit per net + upgradeable Scooping Lv.1..5!)
				local pNets = netTimers[player]
				if not pNets then
					pNets = {}
					netTimers[player] = pNets
				end
				local pStart = netSessionStart[player]
				if not pStart then
					pStart = {}
					netSessionStart[player] = pStart
				end

				local cappedIds: { string } = {}
				for _, netInfo in ipairs(NetsConfig.List) do
					if data.nets[netInfo.id] and not InventoryService.isBucketFull(player) then
						local startAt = pStart[netInfo.id]
						if not startAt then
							pStart[netInfo.id] = now
							startAt = now
						end
						-- Fixed per-net cap time limit (2h SmallPierNet / 4h HarborTrawlNet); refreshed on Bucket collect!
						local capSec = (netInfo.capHours or 2) * 3600
						if (now - startAt) >= capSec then
							table.insert(cappedIds, netInfo.id)
							continue
						end
						local netLvl = NetsConfig.clampScoopLevel(data.netLevels and data.netLevels[netInfo.id])
						local baseInterval = NetsConfig.getEffectiveInterval(netInfo.id, netLvl)
						local haulCount = NetsConfig.getEffectiveCatchesPerHaul(netInfo.id, netLvl)
						local lastNet = pNets[netInfo.id]
						local effectiveNetInterval = (baseInterval * Progression.Wait.NetIntervalScale) / netSpeedMult
						if not lastNet then
							pNets[netInfo.id] = now
						elseif (now - lastNet) >= effectiveNetInterval then
							pNets[netInfo.id] = now
							local sInfo = NetsConfig.getScoopInfo(netLvl)
							local rareP = sInfo.rareChance or 0
							local uncommP = sInfo.uncommonChance or 0
							for _ = 1, haulCount do
								if InventoryService.isBucketFull(player) then
									break
								end
								local rRoll = rng:NextNumber()
								local netRarity = if rareP > 0 and rRoll < rareP
									then "Rare"
									elseif uncommP > 0 and rRoll < (rareP + uncommP) then "Uncommon"
									else "Common"
								local roll = RollService.rollCatch(zoneId, 1.0, rng, {
									forcedRarity = netRarity,
									isNight = isNight,
								})
								local added = InventoryService.addCatch(player, roll, "Net", "Bucket")
								if added and plotId then
									local pPlot = PlotService.getPlotById(plotId)
									local pMc = if pPlot then (pPlot.PrimaryPart or pPlot:FindFirstChild("MarketCounter", true)) else nil
									local netPayload = {
										plotId = plotId,
										rodIndex = 0, -- net catch indicator
										fishId = roll.fishId,
										rarity = roll.rarity,
										mutation = nil,
									}
									if pMc and pMc:IsA("BasePart") then
										Net.fireNear("AutoRodCatch", pMc.Position, 240, netPayload, player)
									else
										Net.get("AutoRodCatch"):FireAllClients(netPayload)
									end
								end
							end
						end
					end
				end
				local plotModel = PlotService.getPlot(player)
				if plotModel then
					local capStr = table.concat(cappedIds, ",")
					if tostring(plotModel:GetAttribute("NetCappedIds") or "") ~= capStr then
						plotModel:SetAttribute("NetCappedIds", capStr)
					end
				end
			end
		end
	end)
end

return BucketService
