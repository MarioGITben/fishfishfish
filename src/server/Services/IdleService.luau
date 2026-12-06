--!strict

-- Capped Offline Harbor Earnings (2h base, upgradable to 4h):
-- • Offline Auto-Rods honor each planted spot's actual assigned rod & permanent upgrade level (rodLevels)
--   and re-roll filtered-out rarities instead of silently dropping catch counts.
-- • Offline Nets haul Common fish into your Harbor Bucket.
-- • Offline Market Stall customers purchase already-stocked fish into your Register (honoring Aquarium bonus!).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local NetsConfig = require(Shared.Config.Nets)
local RodsConfig = require(Shared.Config.Rods)
local ZonesConfig = require(Shared.Config.Zones)
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)
local CatchFilter = require(Shared.Util.CatchFilter)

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
	stallSoldCount: number,
	stallCashEarned: number,
	estimatedFishValue: number,
	offlineSaleXp: number,
	autoStockActive: boolean,
	autoCollectActive: boolean,
	autoCollectFraction: number?,
	hitCap: boolean,
	canUpgradeCap: boolean,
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

-- Pure testable helper: resolves the real upgraded luck & mutation multiplier for planted Auto-Rod spot `spotIndex`
function IdleService.resolvePlantedAutoRodStats(data: DataService.PlayerData, spotIndex: number): (number, number)
	local assigned = if type(data.autoRodRods) == "table" then data.autoRodRods[spotIndex] else nil
	local rodId = if type(assigned) == "string" and data.rods and data.rods[assigned]
		then assigned
		elseif type(data.equippedRod) == "string" and RodsConfig.ById[data.equippedRod] then data.equippedRod
		else "StarterRod"
	local rawLvl = if type(data.rodLevels) == "table" then tonumber(data.rodLevels[rodId]) else nil
	local lvl = math.clamp(math.floor(rawLvl or 1), 1, RodsConfig.MaxUpgradeLevel)
	local stats = RodsConfig.getRodStats(rodId, lvl)
	return stats.luck, stats.mutationMultiplier or 1.0
end

-- Pure testable helper: calculates how many stocked Market Stall fish sell while offline
function IdleService.computeOfflineSales(cappedSeconds: number, customerLevel: number, stockCount: number): number
	local count = math.max(0, math.floor(stockCount))
	if count == 0 or cappedSeconds <= 0 then
		return 0
	end
	local lvl = math.clamp(math.floor(customerLevel), 1, #HarborConfig.Market.customerLevels)
	local baseInterval = HarborConfig.Market.customerLevels[lvl].interval
	local offlineInterval = math.max(15, baseInterval * 12) -- Gentle offline pace (e.g. 60s at Lv.1 -> 24s at Lv.4)
	return math.min(count, math.floor(cappedSeconds / offlineInterval))
end

-- Pure function (unit-testable): calculates offline fish caught by Auto Rods & Nets,
-- capped by both the 2..4h offline cap AND remaining free space in the Harbor Bucket.
function IdleService.computeOfflineCatches(
	elapsedSeconds: number,
	capHours: number,
	autoRods: number,
	ownedNets: { [string]: boolean },
	bucketFreeSpace: number,
	netLevels: { [string]: number }?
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
			-- Fixed cap time limit per net (SmallPierNet 2h, HarborTrawlNet 4h) + upgradeable Scooping Level!
			local netCapSec = math.min(cappedSeconds, (netInfo.capHours or 2) * 3600)
			local nLvl = NetsConfig.clampScoopLevel(if netLevels then netLevels[netInfo.id] else 1)
			local sInfo = NetsConfig.getScoopInfo(nLvl)
			local haulCount = NetsConfig.getEffectiveCatchesPerHaul(netInfo.id, nLvl)
			rawNetCatches += math.floor((netCapSec / (netSec / sInfo.speedMult)) * haulCount)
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
		stallSoldCount = 0,
		stallCashEarned = 0,
		estimatedFishValue = 0,
		offlineSaleXp = 0,
		autoStockActive = false,
		autoCollectActive = false,
		hitCap = safeElapsed >= maxSeconds,
		canUpgradeCap = clampedCapHours < 4,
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
	local summary = IdleService.computeOfflineCatches(elapsed, data.offlineCapHours, data.autoRods, data.nets, bucketFree, data.netLevels)

	-- Offline Earnings strictly use Harbor Shop OfflineCap (2h/3h/4h); Timed Auto-Collect Pass is strictly for in-game idle play!
	local canAutoStock = Progression.isUnlocked("Automation", "AutoStock", data.level)
		and (not data.settings or data.settings.autoStock ~= false)
	summary.autoStockActive = canAutoStock
	summary.autoCollectActive = false
	summary.autoCollectFraction = 0

	-- Count available unlocked fish for offline sales (existing stock + unlocked Harbor Bucket catches when Lv.8 Auto-Stock is active; never touches manual Bag fish!)
	local stock = data.marketStock or {}
	local availableToSell: { DataService.CaughtFish } = {}
	for _, item in ipairs(stock) do
		if type(item) == "table" then
			table.insert(availableToSell, item)
		end
	end
	if canAutoStock then
		local stockCap = DataService.getMarketStockCapacity(data)
		local extraCap = math.max(0, stockCap - #availableToSell) + summary.fishCount
		local function appendUnlocked(list: { DataService.CaughtFish }?)
			if type(list) ~= "table" then
				return
			end
			for _, item in ipairs(list) do
				if #availableToSell >= #stock + extraCap then
					break
				end
				if type(item) == "table" and item.locked ~= true then
					table.insert(availableToSell, item)
				end
			end
		end
		appendUnlocked(data.bucketContents)
	end

	local soldCount = IdleService.computeOfflineSales(summary.cappedSeconds, data.customerLevel or 1, #availableToSell)
	local aqBonus = 1 + DataService.getAquariumMarketBonus(data)
	local stallCash = 0
	local saleXp = 0
	for i = 1, soldCount do
		local item = availableToSell[i]
		if type(item) == "table" then
			stallCash += math.max(1, math.floor((tonumber(item.value) or 0) * aqBonus + 0.5))
			saleXp += DataService.computeSaleXp(tostring(item.rarity or "Common"))
		end
	end
	summary.stallSoldCount = soldCount
	summary.stallCashEarned = stallCash
	summary.offlineSaleXp = saleXp

	-- Friendly estimated fish value preview for the Welcome Back summary
	local zoneId = getHighestUnlockedZone(data)
	local avgRodVal = if zoneId == "CoralBay" or zoneId == "MythicZone" then 85 else 28
	local avgNetVal = if zoneId == "CoralBay" or zoneId == "MythicZone" then 42 else 14
	summary.estimatedFishValue = summary.rodCatches * avgRodVal + summary.netCatches * avgNetVal

	if summary.fishCount > 0 or summary.stallSoldCount > 0 then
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
		local addedCount = 0
		local addedFishValue = 0
		local spotCount = math.max(1, math.min(3, math.floor(tonumber(data.autoRods) or 0)))

		local filterActive = RodsConfig.canUseCatchFilter(data.equippedRod) and CatchFilter.isActive(data.catchFilter)
		local activeBountyId = if type(data.bounty) == "table" then data.bounty.fishId else nil
		for idx = 1, summary.rodCatches do
			if InventoryService.isBucketFull(player) then
				break
			end
			local spotIdx = ((idx - 1) % spotCount) + 1
			local rodLuck, rodMutMult = IdleService.resolvePlantedAutoRodStats(data, spotIdx)
			-- Offline Auto-Rods cap strictly at Epic (Legendary & Mythic are Manual Rod offshore catches only!)
			-- Re-roll up to 6 times when Catch Filter is active so filtered tiers/weights don't silently drop offline fish!
			local chosenRoll = nil
			for _ = 1, 6 do
				local roll = RollService.rollCatch(zoneId, rodLuck, rng, {
					eventActive = false,
					maxTierIndex = 3,
					mutationChanceMult = rodMutMult,
				})
				if not filterActive then
					chosenRoll = roll
					break
				end
				local idxEntry = if type(data.index) == "table" then data.index[roll.fishId] else nil
				local isNewIdx = (idxEntry == nil) or ((tonumber(idxEntry.caught) or 0) <= 0)
				local skip = CatchFilter.evaluateSkip(data.catchFilter, roll, {
					isNewIndex = isNewIdx,
					activeBountyFishId = activeBountyId,
				})
				if not skip then
					chosenRoll = roll
					break
				end
			end
			if chosenRoll and InventoryService.addCatch(player, chosenRoll, "AutoRod", "Bucket") then
				addedCount += 1
				addedFishValue += tonumber(chosenRoll.value) or 0
			end
		end

		for _ = 1, summary.netCatches do
			if InventoryService.isBucketFull(player) then
				break
			end
			local roll = RollService.rollCatch(zoneId, 1.0, rng, { commonOnly = true })
			if InventoryService.addCatch(player, roll, "Net", "Bucket") then
				addedCount += 1
				addedFishValue += tonumber(roll.value) or 0
			end
		end

		-- Execute offline Market Stall sales (+ Lv.8 Auto-Stock refill + Lv.12 Auto-Collect directly into Wallet + 40% Sale XP!)
		local actualSold = 0
		local actualCash = 0
		local actualSaleXp = 0
		local aqBonus = 1 + DataService.getAquariumMarketBonus(data)
		local canAutoStock = summary.autoStockActive == true
			and Progression.isUnlocked("Automation", "AutoStock", data.level)
			and (not data.settings or data.settings.autoStock ~= false)
		local autoFrac = if summary.autoCollectActive == true then math.clamp(tonumber(summary.autoCollectFraction) or 0, 0, 1) else 0
		local autoCollectSoldLimit = math.floor(summary.stallSoldCount * autoFrac + 0.5)
		local walletCash = 0
		local registerCash = 0

		local function pullNextUnlockedForSale(): DataService.CaughtFish?
			if #data.marketStock > 0 then
				return table.remove(data.marketStock, 1)
			end
			if not canAutoStock then
				return nil
			end
			-- Strictly stock passive Harbor Bucket fish only (manual Bag catches stay safe in Inventory!)
			if type(data.bucketContents) == "table" then
				for idx, cand in ipairs(data.bucketContents) do
					if type(cand) == "table" and cand.locked ~= true then
						return table.remove(data.bucketContents, idx)
					end
				end
			end
			return nil
		end

		for saleIdx = 1, summary.stallSoldCount do
			local soldFish = pullNextUnlockedForSale()
			if not soldFish then
				break
			end
			local saleVal = math.max(1, math.floor((tonumber(soldFish.value) or 0) * aqBonus + 0.5))
			actualSold += 1
			actualCash += saleVal
			if saleIdx <= autoCollectSoldLimit then
				walletCash += saleVal
			else
				registerCash += saleVal
			end
			actualSaleXp += DataService.computeSaleXp(tostring(soldFish.rarity or "Common"))
		end

		if walletCash > 0 then
			DataService.addMoney(player, walletCash)
		end
		if registerCash > 0 then
			data.registerCash += registerCash
			data.stats.totalEarned += registerCash
		end
		if actualSaleXp > 0 then
			DataService.addXp(player, actualSaleXp)
		end

		DataService.syncClient(player)
		DataService.saveNow(player)

		local parts = {}
		if addedCount > 0 then
			table.insert(parts, string.format("%d fish (%s) in Bucket", addedCount, Format.money(addedFishValue)))
		end
		if actualSold > 0 then
			local dest = if walletCash > 0 and registerCash > 0
				then "Wallet + Register"
				elseif walletCash > 0 then "Wallet"
				else "Register"
			table.insert(parts, string.format("%d sold (+%s → %s)", actualSold, Format.money(actualCash), dest))
		end
		if actualSaleXp > 0 then
			table.insert(parts, string.format("+%d XP", actualSaleXp))
		end
		local msg = if #parts > 0 then ("Offline Claimed: " .. table.concat(parts, " • ") .. "!") else "Offline rewards claimed!"
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Offline",
			itemId = "Claim",
			displayName = msg,
		})
	end)

	Players.PlayerRemoving:Connect(function(player)
		pendingOffline[player] = nil
	end)
end

function IdleService.Start() end

return IdleService
