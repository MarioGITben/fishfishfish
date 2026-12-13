--!strict

-- Server-authoritative Shop & On-Plot Upgrade purchases with proximity enforcement:
-- Physical Harbor Shop (ShopStall): Rods, Bags, Nets, OfflineCap, Zones.
-- On-Plot Radius Upgrades: AutoRod (RodSpot1..3), BucketUpgrade (BucketPad), CustomerUpgrade (MarketCounter).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local NetsConfig = require(Shared.Config.Nets)
local ZonesConfig = require(Shared.Config.Zones)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local BoatsConfig = require(Shared.Config.Boats)
local BaitConfig = require(Shared.Config.Bait)
local QuestConfig = require(Shared.Config.Quest)
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RodToolService = require(script.Parent.RodToolService)
local PlotService = require(script.Parent.PlotService)

type PurchaseCallback = (Player, string, string) -> ()

local ShopService = {}

local onPurchaseCallbacks: { PurchaseCallback } = {}
local onBoatEquippedCallbacks: { (Player, string, boolean) -> () } = {}

function ShopService.onPurchase(cb: PurchaseCallback)
	table.insert(onPurchaseCallbacks, cb)
end

function ShopService.onBoatEquipped(cb: (Player, string, boolean) -> ())
	table.insert(onBoatEquippedCallbacks, cb)
end

local function isNearHarborShop(player: Player): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return false
	end

	local stall = workspace:FindFirstChild("ShopStall", true)
	if not stall then
		return true -- graceful fallback if ShopStall hasn't been placed
	end
	local ref: BasePart? = nil
	if stall:IsA("BasePart") then
		ref = stall
	elseif stall:IsA("Model") then
		ref = stall.PrimaryPart or stall:FindFirstChildWhichIsA("BasePart", true)
	end
	if not ref then
		return true
	end

	return (hrp.Position - ref.Position).Magnitude <= HarborConfig.Interaction.harborShopRange
end

local function isNearOwnQuartermaster(player: Player): boolean
	local plotModel = PlotService.getPlot(player)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if plotModel and hrp then
		local mc = plotModel:FindFirstChild("MarketCounter", true)
		if mc and mc:IsA("BasePart") then
			local merchantPos = (mc.CFrame * CFrame.new(-36.5, 0, 4.8)).Position
			if (hrp.Position - merchantPos).Magnitude <= 24 then
				return true
			end
		end
	end
	return false
end

function ShopService.isNearOwnQuartermaster(player: Player): boolean
	return isNearOwnQuartermaster(player)
end

local function sendError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

local function checkCoins(player: Player, data: DataService.PlayerData, price: number): boolean
	if data.money < price then
		local short = math.max(1, math.floor(price - data.money))
		sendError(
			player,
			"InsufficientCoins",
			string.format("Not enough coins! Need %s (%s more).", Format.money(price), Format.money(short))
		)
		return false
	end
	return DataService.spendMoney(player, price)
end

local function checkLevel(player: Player, data: DataService.PlayerData, category: string, key: any): (boolean, string?)
	local msg = Progression.describeLock(category, key, data.level)
	if msg then
		sendError(player, "LevelLocked", msg .. "!")
		return false, msg
	end
	return true, nil
end

local function notifyPurchase(player: Player, category: string, itemId: string, displayName: string)
	for _, cb in ipairs(onPurchaseCallbacks) do
		task.spawn(cb, player, category, itemId)
	end
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = category,
		itemId = itemId,
		displayName = displayName,
	})
end

function ShopService.buyItem(player: Player, category: any, itemId: any): (boolean, string)
	if type(category) ~= "string" then
		return false, "Invalid category"
	end

	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end

	-- Physical Harbor Shop categories (RodUpgrade now lives inside Inventory -> Rods so it works anywhere!)
	if
		category == "Rod"
		or category == "Bag"
		or category == "Boat"
		or category == "Net"
		or category == "NetUpgrade"
		or category == "OfflineCap"
		or category == "Zone"
	then
		local gateOk, gateMsg = QuestConfig.checkActionGate(data.questStep, data.questProgress, "BuyShop")
		if not gateOk then
			sendError(player, "TutorialGate", gateMsg or "Complete the current tutorial step first!")
			return false, gateMsg or "Tutorial step required"
		end
		if category == "Bag" then
			-- Bags can be bought at the Harbor Shop OR at your plot's Harbor Quartermaster NPC!
			local nearShop = isNearHarborShop(player)
			local nearPlotQuartermaster = false
			local plotModel = PlotService.getPlot(player)
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if plotModel and hrp then
				local mc = plotModel:FindFirstChild("MarketCounter", true)
				if mc and mc:IsA("BasePart") then
					local merchantPos = (mc.CFrame * CFrame.new(-36.5, 0, 4.8)).Position
					if (hrp.Position - merchantPos).Magnitude <= 24 then
						nearPlotQuartermaster = true
					end
				end
			end
			if not nearShop and not nearPlotQuartermaster then
				sendError(player, "GoToShop", "Walk to your Harbor Quartermaster (or the Harbor Shop) to buy Bags!")
				return false, "Must be at Harbor Quartermaster or Harbor Shop"
			end
		elseif not isNearHarborShop(player) then
			sendError(player, "GoToShop", "Walk to the physical Harbor Shop to buy!")
			return false, "Must be at Harbor Shop"
		end
	elseif category == "AutoRod" or category == "BucketUpgrade" or category == "CustomerUpgrade" then
		local gateOk, gateMsg = QuestConfig.checkActionGate(data.questStep, data.questProgress, "BuyAutoRod")
		if not gateOk then
			sendError(player, "TutorialGate", gateMsg or "Complete the current tutorial step first!")
			return false, gateMsg or "Tutorial step required"
		end
	end

	if category == "Rod" then
		if type(itemId) ~= "string" then
			return false, "Invalid rod"
		end
		local rod = RodsConfig.ById[itemId]
		if not rod then
			return false, "Unknown rod"
		end
		if (rod :: any).indexRewardOnly then
			sendError(player, "IndexExclusive", "Unlock this exclusive rod by discovering 20 Fish Index species!")
			return false, "Earned exclusively from Fish Index milestones!"
		end
		if data.rods[rod.id] then
			sendError(player, "AlreadyOwned", "You already own " .. rod.displayName .. "!")
			return false, "Already owned"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "Rod", rod.id)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		if not checkCoins(player, data, rod.price) then
			return false, "Not enough coins"
		end
		data.rods[rod.id] = true
		if type(data.rodLevels) ~= "table" then
			data.rodLevels = {}
		end
		data.rodLevels[rod.id] = math.max(1, tonumber(data.rodLevels[rod.id]) or 1)
		data.equippedRod = rod.id
		RodToolService.giveEquippedRod(player)
		DataService.syncClient(player)
		DataService.saveNow(player)
		local extra = if data.autoRods >= 1 then " (New Auto Rod upgrade unlocked in Auto Rods!)" else ""
		notifyPurchase(player, "Rod", rod.id, rod.displayName .. extra)
		return true, "Purchased " .. rod.displayName
	elseif category == "Bag" then
		if type(itemId) ~= "string" then
			return false, "Invalid bag"
		end
		local bag = BagsConfig.ById[itemId]
		if not bag then
			return false, "Unknown bag"
		end
		local currentBag = BagsConfig.ById[data.bag]
		if currentBag and bag.order <= currentBag.order then
			sendError(player, "AlreadyOwned", "You already have an equal or better bag!")
			return false, "Already have equal or better bag"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "Bag", bag.id)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		if not checkCoins(player, data, bag.price) then
			return false, "Not enough coins"
		end
		data.bag = bag.id
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "Bag", bag.id, bag.displayName)
		return true, "Upgraded to " .. bag.displayName
	elseif category == "AutoCollectPass" then
		if type(itemId) ~= "string" then
			return false, "Invalid Auto-Idle boost"
		end
		local pack = HarborConfig.AutoCollectPasses.ById[itemId]
		if not pack then
			return false, "Unknown Auto-Idle boost"
		end
		if pack.isRobux == true then
			sendError(player, "RobuxOnly", "This 12-Hour Auto-Idle Boost is purchased with Robux at your Harbor Quartermaster!")
			return false, "Robux-only boost"
		end
		-- Sold exclusively at the player's own plot Harbor Quartermaster NPC!
		if not isNearOwnQuartermaster(player) then
			sendError(player, "GoToQuartermaster", "Walk to your plot's Harbor Quartermaster to buy Auto-Idle Boosts!")
			return false, "Must be at Harbor Quartermaster"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "Automation", "AutoCollectCash")
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		local okDaily, denyReason = DataService.canBuyDailyAutoCollectCash(data, pack.id)
		if not okDaily then
			if denyReason == "DailyLimitReached" then
				local resetStr = Format.duration(QuestConfig.getSecondsUntilDailyMissionReset())
				sendError(player, "DailyLimitReached", string.format("%s already used today (1/day)! Resets in %s.", pack.displayName, resetStr))
				return false, "Daily limit reached"
			else
				sendError(player, "NoStacking", "Auto-Idle Boost is already active! Wait for it to finish before starting another Cash boost.")
				return false, "Already active"
			end
		end
		-- Validate BOTH Cash and Pearls atomically before deducting either!
		if data.money < pack.price then
			sendError(player, "NeedCoins", string.format("Need %s (you have %s)!", Format.money(pack.price), Format.money(data.money)))
			return false, "Not enough coins"
		end
		if (data.pearls or 0) < pack.pearlCost then
			sendError(player, "NeedPearls", string.format("Need %d Pearls (you have %d)!", pack.pearlCost, data.pearls or 0))
			return false, "Not enough pearls"
		end
		data.money -= pack.price
		data.pearls -= pack.pearlCost
		DataService.grantAutoCollectDuration(data, pack.durationSeconds)
		DataService.recordDailyBoostPurchase(data, pack.id)
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "AutoCollectPass", pack.id, string.format("⚡ %s Activated (1/1 Daily Used)!", pack.displayName))
		return true, "Purchased " .. pack.displayName
	elseif category == "DoubleCashPass" then
		if type(itemId) ~= "string" then
			return false, "Invalid 2x Cash boost"
		end
		local pack = HarborConfig.DoubleCashPasses.ById[itemId]
		if not pack then
			return false, "Unknown 2x Cash boost"
		end
		if DataService.hasDoubleCashPass(player) then
			sendError(player, "AlreadyPermanent", "You already own the Permanent 2× Cash Pass!")
			return false, "Already owns Permanent 2x Cash Pass"
		end
		-- Sold exclusively at the player's own plot Harbor Quartermaster Merchant!
		if not isNearOwnQuartermaster(player) then
			sendError(player, "GoToQuartermaster", "Walk to your plot's Harbor Quartermaster to buy 2× Cash Boosts!")
			return false, "Must be at Harbor Quartermaster"
		end
		local okDaily, denyReason = DataService.canBuyDailyDoubleCash(data, pack.id)
		if not okDaily then
			if denyReason == "DailyLimitReached" then
				local resetStr = Format.duration(QuestConfig.getSecondsUntilDailyMissionReset())
				sendError(player, "DailyLimitReached", string.format("Daily 2× Cash Boost already used today (1/day)! Resets in %s (or unlock Permanent 2× Cash Pass!).", resetStr))
				return false, "Daily limit reached"
			else
				sendError(player, "NoStacking", "2× Cash Boost is already active! Non-Robux boosts cannot be stacked.")
				return false, "Already active"
			end
		end
		if data.money < pack.price then
			sendError(player, "NeedCoins", string.format("Need %s (you have %s)!", Format.money(pack.price), Format.money(data.money)))
			return false, "Not enough coins"
		end
		if (data.pearls or 0) < pack.pearlCost then
			sendError(player, "NeedPearls", string.format("Need %d Pearls (you have %d)!", pack.pearlCost, data.pearls or 0))
			return false, "Not enough pearls"
		end
		data.money -= pack.price
		data.pearls -= pack.pearlCost
		DataService.grantDoubleCashDuration(data, pack.durationSeconds)
		DataService.recordDailyBoostPurchase(data, pack.id)
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "DoubleCashPass", pack.id, "💰 1-Hour 2× Cash Boost Activated (1/1 Daily Used)!")
		return true, "Purchased " .. pack.displayName
	elseif category == "AutoRod" then
		local nextSpot = data.autoRods + 1
		local price = HarborConfig.AutoRod.spotPrices[nextSpot]
		if not price or nextSpot > HarborConfig.AutoRod.maxSpots then
			sendError(player, "Maxed", "All 3 Spring Auto Rod spots are already planted!")
			return false, "All 3 Spring Auto Rod spots planted!"
		end
		if not PlotService.isNear(player, "RodSpot" .. tostring(nextSpot), HarborConfig.Interaction.rodSpotUpgradeRange) then
			sendError(player, "GoToRodSpot", "Stand on your orange Rod Spot to plant!")
			return false, "Stand on your orange Rod Spot to plant!"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "AutoRod", nextSpot)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		if not checkCoins(player, data, price) then
			return false, "Not enough coins"
		end
		data.autoRods = nextSpot
		if type(data.autoRodRods) ~= "table" then
			data.autoRodRods = { [1] = "StarterRod", [2] = "StarterRod", [3] = "StarterRod" }
		end
		data.autoRodRods[nextSpot] = "StarterRod"
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(
			player,
			"AutoRod",
			"Spot_" .. tostring(nextSpot),
			string.format("Planted Spring Auto Rod #%d!", nextSpot)
		)
		return true, "Planted Auto Rod #" .. tostring(nextSpot)
	elseif category == "AutoRodSpotUpgrade" then
		-- Per-spot independent Auto Rod upgrade: choose ANY owned rod for a single spot (no forced order!)
		if type(itemId) ~= "table" then
			return false, "Invalid upgrade request"
		end
		local spotIndex = math.floor(tonumber(itemId.spotIndex) or 0)
		local targetRodId = itemId.rodId
		if spotIndex < 1 or spotIndex > HarborConfig.AutoRod.maxSpots or type(targetRodId) ~= "string" then
			return false, "Invalid Auto Rod spot or rod"
		end
		if spotIndex > data.autoRods then
			sendError(player, "SpotNotPlanted", string.format("Plant Auto Rod #%d on your shore first!", spotIndex))
			return false, "Auto Rod spot not planted yet"
		end
		local targetInfo = HarborConfig.AutoRod.byRodId[targetRodId]
		if not targetInfo then
			return false, "Unknown Auto Rod upgrade"
		end
		if not data.rods[targetRodId] then
			local reqRod = RodsConfig.ById[targetRodId]
			local reqName = if reqRod then reqRod.displayName else targetRodId
			sendError(player, "NeedRodOwned", string.format("Buy the %s at the Harbor Shop first!", reqName))
			return false, "Must own rod first"
		end
		if type(data.autoRodRods) ~= "table" then
			data.autoRodRods = { [1] = "StarterRod", [2] = "StarterRod", [3] = "StarterRod" }
		end
		if data.autoRodRods[spotIndex] == targetRodId then
			sendError(player, "AlreadyEquipped", string.format("Auto Rod #%d is already using %s!", spotIndex, targetInfo.label))
			return false, "Already using that rod"
		end
		if targetInfo.price > 0 and not checkCoins(player, data, targetInfo.price) then
			return false, "Not enough coins"
		end
		data.autoRodRods[spotIndex] = targetRodId
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(
			player,
			"AutoRodSpotUpgrade",
			tostring(spotIndex) .. ":" .. targetRodId,
			string.format("Auto Rod #%d upgraded to %s!", spotIndex, targetInfo.label)
		)
		return true, "Upgraded Auto Rod #" .. tostring(spotIndex)
	elseif category == "BucketUpgrade" then
		local nextLevel = data.bucketLevel + 1
		local info = HarborConfig.Bucket.levels[nextLevel]
		if not info then
			sendError(player, "Maxed", "Your Harbor Bucket is already maxed!")
			return false, "Bucket already maxed!"
		end
		if not PlotService.isNear(player, "BucketPad", HarborConfig.Interaction.bucketUpgradeRange) then
			sendError(player, "GoToBucket", "Stand near your Harbor Bucket to upgrade!")
			return false, "Stand near your Harbor Bucket to upgrade!"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "BucketUpgrade", nextLevel)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		if not checkCoins(player, data, info.price) then
			return false, "Not enough coins"
		end
		data.bucketLevel = nextLevel
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "BucketUpgrade", tostring(nextLevel), info.label)
		return true, "Upgraded bucket to " .. tostring(info.capacity)
	elseif category == "CustomerUpgrade" then
		local nextLevel = data.customerLevel + 1
		local info = HarborConfig.Market.customerLevels[nextLevel]
		if not info then
			sendError(player, "Maxed", "Market customer speed is already maxed!")
			return false, "Customer rate already maxed!"
		end
		if not PlotService.isNear(player, "MarketCounter", HarborConfig.Interaction.marketUpgradeRange) then
			sendError(player, "GoToMarket", "Stand near your Market Stall to upgrade!")
			return false, "Stand near your Market Stall to upgrade!"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "CustomerUpgrade", nextLevel)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		local reqFishId = (info :: any).requiredFishId
		if type(reqFishId) == "string" and reqFishId ~= "" then
			local fishIdx = data.index
			if not (type(fishIdx) == "table" and fishIdx[reqFishId]) then
				local fishInfo = FishConfig.ById[reqFishId]
				local fishName = if fishInfo then fishInfo.displayName else reqFishId
				sendError(
					player,
					"FishLocked",
					string.format("Catch the Mythic %s first to unlock %s!", fishName, info.label)
				)
				return false, "Requires fish: " .. fishName
			end
		end
		local pearlCost = math.max(0, math.floor(tonumber((info :: any).pearlCost) or 0))
		if pearlCost > 0 and (data.pearls or 0) < pearlCost then
			sendError(
				player,
				"NeedPearls",
				string.format("Need %d Pearls! (You have %d — catch Rare+ fish or complete Bounties!)", pearlCost, data.pearls or 0)
			)
			return false, "Need " .. tostring(pearlCost) .. " Pearls"
		end
		if not checkCoins(player, data, info.price) then
			return false, "Not enough coins"
		end
		if pearlCost > 0 then
			data.pearls = math.max(0, (data.pearls or 0) - pearlCost)
		end
		data.customerLevel = nextLevel
		PlotService.updatePlotAttributes(player, data)
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "CustomerUpgrade", tostring(nextLevel), string.format("Stall Upgraded: %s (Stack %d Fish!)", info.label, info.stockCapacity or 10))
		return true, "Upgraded stall: " .. info.label
	elseif category == "Net" then
		if type(itemId) ~= "string" then
			return false, "Invalid net"
		end
		local netInfo = NetsConfig.ById[itemId]
		if not netInfo then
			return false, "Unknown net"
		end
		if data.nets[netInfo.id] then
			sendError(player, "AlreadyOwned", "You already own " .. netInfo.displayName .. "!")
			return false, "Already owned"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "Net", netInfo.id)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		if not checkCoins(player, data, netInfo.price) then
			return false, "Not enough coins"
		end
		data.nets[netInfo.id] = true
		if type(data.netLevels) ~= "table" then
			data.netLevels = {}
		end
		data.netLevels[netInfo.id] = 1
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "Net", netInfo.id, netInfo.displayName)
		return true, "Purchased " .. netInfo.displayName
	elseif category == "NetUpgrade" then
		if type(itemId) ~= "string" then
			return false, "Invalid net"
		end
		local netInfo = NetsConfig.ById[itemId]
		if not netInfo then
			return false, "Unknown net"
		end
		if not data.nets[netInfo.id] then
			sendError(player, "NotOwned", "Buy " .. netInfo.displayName .. " first!")
			return false, "Net not owned"
		end
		if type(data.netLevels) ~= "table" then
			data.netLevels = {}
		end
		local curLvl = NetsConfig.clampScoopLevel(data.netLevels[netInfo.id])
		local price = NetsConfig.getNextScoopPrice(netInfo.id, curLvl)
		if not price then
			sendError(player, "Maxed", netInfo.displayName .. " scooping is already MAX (Lv.5)!")
			return false, "Net scooping maxed"
		end
		if not checkCoins(player, data, price) then
			return false, "Not enough coins"
		end
		local nextLvl = curLvl + 1
		data.netLevels[netInfo.id] = nextLvl
		local haul = NetsConfig.getEffectiveCatchesPerHaul(netInfo.id, nextLvl)
		local iv = NetsConfig.getEffectiveInterval(netInfo.id, nextLvl)
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(
			player,
			"NetUpgrade",
			netInfo.id,
			string.format("%s Scoop Lv.%d (%d fish / %.1fs)!", netInfo.displayName, nextLvl, haul, iv)
		)
		return true, string.format("Upgraded %s scoop to Lv.%d", netInfo.id, nextLvl)
	elseif category == "OfflineCap" then
		local nextUpgrade = nil
		for _, upg in ipairs(NetsConfig.OfflineCapUpgrades) do
			if upg.hours == data.offlineCapHours + 1 then
				nextUpgrade = upg
				break
			end
		end
		if not nextUpgrade then
			sendError(player, "Maxed", "Offline fishing cap is already maxed (4h)!")
			return false, "Offline cap maxed"
		end
		if not checkCoins(player, data, nextUpgrade.price) then
			return false, "Not enough coins"
		end
		data.offlineCapHours = nextUpgrade.hours
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "OfflineCap", tostring(nextUpgrade.hours), nextUpgrade.label)
		return true, "Offline cap raised to " .. tostring(nextUpgrade.hours) .. "h"
	elseif category == "Boat" then
		if type(itemId) ~= "string" then
			return false, "Invalid boat"
		end
		local boat = BoatsConfig.ById[itemId]
		if not boat then
			return false, "Unknown boat"
		end
		if data.boats[boat.id] then
			sendError(player, "AlreadyOwned", "You already own " .. boat.displayName .. "!")
			return false, "Already own this boat"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "Boat", boat.id)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		local idxCount = DataService.getIndexCount(data)
		if boat.indexRequired > 0 and idxCount < boat.indexRequired then
			sendError(
				player,
				"NeedIndex",
				string.format("Need %d Index fish! (You have %d/%d discovered.)", boat.indexRequired, idxCount, boat.indexRequired)
			)
			return false, "Need " .. tostring(boat.indexRequired) .. " Fish Index entries"
		end
		if boat.pearlCost > 0 and data.pearls < boat.pearlCost then
			sendError(
				player,
				"NeedPearls",
				string.format("Need %d Pearls! (You have %d — catch Rare+ fish or complete Bounties!)", boat.pearlCost, data.pearls)
			)
			return false, "Need " .. tostring(boat.pearlCost) .. " Pearls"
		end
		if data.money < boat.price then
			local short = math.max(1, math.floor(boat.price - data.money))
			sendError(
				player,
				"InsufficientCoins",
				string.format("Not enough coins for %s! Need %s (%s more).", boat.displayName, Format.money(boat.price), Format.money(short))
			)
			return false, "Not enough coins"
		end
		-- Atomic purchase step: deduct money + pearls, grant boat, trigger immediate save (§11)
		data.money -= math.floor(boat.price)
		data.pearls -= math.floor(boat.pearlCost)
		local isFirstBoat = (next(data.boats) == nil)
		data.boats[boat.id] = true
		data.equippedBoat = boat.id
		data.zones.CoralBay = true
		DataService.syncClient(player)
		DataService.saveNow(player)
		for _, cb in ipairs(onBoatEquippedCallbacks) do
			task.spawn(cb, player, boat.id, isFirstBoat)
		end
		notifyPurchase(player, "Boat", boat.id, boat.displayName .. " docked at your pier!")
		return true, "Purchased " .. boat.displayName
	elseif category == "RodUpgrade" then
		if type(itemId) ~= "string" then
			return false, "Invalid rod"
		end
		local rod = RodsConfig.ById[itemId]
		if not rod then
			return false, "Unknown rod"
		end
		if not data.rods[rod.id] then
			sendError(player, "RodNotOwned", "Buy " .. rod.displayName .. " before upgrading it!")
			return false, "Rod not owned"
		end
		local curLvl = DataService.getRodLevel(data, rod.id)
		local cost = RodsConfig.getUpgradeCost(rod.id, curLvl)
		if not cost then
			sendError(player, "MaxLevel", rod.displayName .. " is already MAX Level!")
			return false, "Already max level"
		end
		local lvlOk, lvlMsg = checkLevel(player, data, "RodUpgrade", cost.nextLevel)
		if not lvlOk then
			return false, lvlMsg or "LevelLocked"
		end
		if cost.pearls > 0 and (data.pearls or 0) < cost.pearls then
			sendError(player, "NotEnoughPearls", string.format("Need %d Pearls to upgrade %s to Lv.%d!", cost.pearls, rod.displayName, cost.nextLevel))
			return false, "Not enough pearls"
		end
		if not checkCoins(player, data, cost.coins) then
			return false, "Not enough coins"
		end
		if cost.pearls > 0 then
			data.pearls -= cost.pearls
		end
		if type(data.rodLevels) ~= "table" then
			data.rodLevels = {}
		end
		data.rodLevels[rod.id] = cost.nextLevel
		if data.equippedRod == rod.id then
			RodToolService.giveEquippedRod(player, true) -- Rebuild held rod + trigger level-up sparkle burst!
		end
		PlotService.updatePlotAttributes(player, data)
		DataService.syncClient(player)
		DataService.saveNow(player)
		local badge = if cost.nextLevel >= RodsConfig.MaxUpgradeLevel then "★ MAX" else ("Lv." .. tostring(cost.nextLevel))
		notifyPurchase(player, "RodUpgrade", rod.id, string.format("%s upgraded to %s!", rod.displayName, badge))
		return true, string.format("Upgraded %s to Lv.%d", rod.displayName, cost.nextLevel)
	elseif category == "Zone" then
		if type(itemId) ~= "string" then
			return false, "Invalid zone"
		end
		local zone = ZonesConfig.ById[itemId]
		if not zone then
			return false, "Unknown zone"
		end
		if data.zones[zone.id] then
			sendError(player, "AlreadyOwned", zone.displayName .. " is already unlocked!")
			return false, "Already unlocked"
		end
		if not checkCoins(player, data, zone.price) then
			return false, "Not enough coins"
		end
		data.zones[zone.id] = true
		DataService.syncClient(player)
		DataService.saveNow(player)
		notifyPurchase(player, "Zone", zone.id, zone.displayName)
		return true, "Unlocked " .. zone.displayName
	end

	return false, "Unknown category"
end

function ShopService.equipRod(player: Player, rodId: any): boolean
	if type(rodId) ~= "string" then
		return false
	end
	local data = DataService.get(player)
	if not data or not data.rods[rodId] or not RodsConfig.ById[rodId] then
		return false
	end
	data.equippedRod = rodId
	RodToolService.giveEquippedRod(player)
	DataService.syncClient(player)
	return true
end

function ShopService.equipBoat(player: Player, boatId: any): boolean
	if type(boatId) ~= "string" then
		return false
	end
	local data = DataService.get(player)
	if not data or not data.boats[boatId] or not BoatsConfig.ById[boatId] then
		return false
	end
	data.equippedBoat = boatId
	DataService.syncClient(player)
	for _, cb in ipairs(onBoatEquippedCallbacks) do
		task.spawn(cb, player, boatId, false)
	end
	return true
end

function ShopService.Init()
	Net.get("BuyItem").OnServerEvent:Connect(function(player, category, itemId)
		if not RateLimiter.allow(player, "BuyItem", 0.35) then
			return
		end
		ShopService.buyItem(player, category, itemId)
	end)

	Net.get("EquipRod").OnServerEvent:Connect(function(player, rodId)
		if not RateLimiter.allow(player, "EquipRod", 0.3) then
			return
		end
		ShopService.equipRod(player, rodId)
	end)

	Net.get("EquipBoat").OnServerEvent:Connect(function(player, boatId)
		if not RateLimiter.allow(player, "EquipBoat", 0.4) then
			return
		end
		ShopService.equipBoat(player, boatId)
	end)

	Net.get("EquipBait").OnServerEvent:Connect(function(player, baitId)
		if not RateLimiter.allow(player, "EquipBait", 0.25) then
			return
		end
		local data = DataService.get(player)
		if not data then
			return
		end
		if baitId == nil or baitId == "" then
			data.equippedBait = nil
			DataService.syncClient(player)
			return
		end
		if type(baitId) == "string" and BaitConfig.ById[baitId] and (data.bait[baitId] or 0) > 0 then
			data.equippedBait = baitId
			DataService.syncClient(player)
		end
	end)
end

local function restyleHarborSignBillboard(
	bb: BillboardGui,
	opts: {
		accentColor: Color3,
		borderColor: Color3,
		titleText: string?,
		subtitleText: string?,
		titleColor: Color3?,
		preserveLabelName: string?,
		maxDistance: number?,
	}
)
	bb.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bb.AlwaysOnTop = false
	bb.ClipsDescendants = false
	if opts.maxDistance then
		bb.MaxDistance = opts.maxDistance
	end

	local frame = bb:FindFirstChildWhichIsA("Frame")
	if not frame then
		frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = bb
	end
	assert(frame)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.fromRGB(20, 29, 46)
	frame.BackgroundTransparency = 0.06
	frame.ZIndex = 1

	-- Remove legacy rounded UICorner so Harbor signboards match the Wood-and-Brass stepped-pixel aesthetic
	for _, ch in ipairs(frame:GetChildren()) do
		if ch:IsA("UICorner") then
			ch:Destroy()
		end
	end

	local fStroke = frame:FindFirstChildOfClass("UIStroke")
	if not fStroke then
		fStroke = Instance.new("UIStroke")
		fStroke.Parent = frame
	end
	assert(fStroke)
	fStroke.Color = opts.borderColor
	fStroke.Thickness = 2.6
	fStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	fStroke.LineJoinMode = Enum.LineJoinMode.Miter

	local woodStrip = frame:FindFirstChild("WoodAccentStrip") :: Frame?
	if not woodStrip then
		woodStrip = Instance.new("Frame")
		woodStrip.Name = "WoodAccentStrip"
		woodStrip.Parent = frame
	end
	assert(woodStrip)
	woodStrip.Size = UDim2.new(1, 0, 0.16, 0)
	woodStrip.Position = UDim2.fromScale(0, 0)
	woodStrip.BackgroundColor3 = opts.accentColor
	woodStrip.BorderSizePixel = 0
	woodStrip.ZIndex = 2

	local lbl = if opts.preserveLabelName
		then (frame:FindFirstChild(opts.preserveLabelName) :: TextLabel?) or frame:FindFirstChildWhichIsA("TextLabel")
		else frame:FindFirstChildWhichIsA("TextLabel")
	if not lbl then
		lbl = Instance.new("TextLabel")
		lbl.Parent = frame
	end
	assert(lbl)
	if opts.preserveLabelName then
		lbl.Name = opts.preserveLabelName
	end
	lbl.Size = UDim2.new(1, 0, 0.84, 0)
	lbl.Position = UDim2.new(0, 0, 0.16, 0)
	lbl.BackgroundTransparency = 1
	lbl.ZIndex = 3
	lbl.TextScaled = true
	lbl.TextWrapped = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextColor3 = opts.titleColor or Color3.fromRGB(255, 244, 214)
	if opts.titleText and opts.subtitleText then
		lbl.Text = opts.titleText .. "\n" .. opts.subtitleText
	elseif opts.titleText then
		lbl.Text = opts.titleText
	end

	local lStroke = lbl:FindFirstChildOfClass("UIStroke")
	if not lStroke then
		lStroke = Instance.new("UIStroke")
		lStroke.Parent = lbl
	end
	assert(lStroke)
	lStroke.Color = Color3.fromRGB(8, 12, 22)
	lStroke.Thickness = 2.2
end

local function ensureHarborWorldSignboards()
	local hw = workspace:FindFirstChild("HarborWorld")
	if not hw then
		return
	end

	local shopStall = hw:FindFirstChild("ShopStall")
	local counter = if shopStall then shopStall:FindFirstChild("Counter") else nil
	local shopSign = if counter then counter:FindFirstChild("SignGui") else nil
	if shopSign and shopSign:IsA("BillboardGui") then
		restyleHarborSignBillboard(shopSign, {
			accentColor = Color3.fromRGB(118, 76, 36),
			borderColor = Color3.fromRGB(224, 182, 82),
			titleText = "HARBOR SHOP",
			subtitleText = "RODS • BAGS • BOATS • BAIT",
			titleColor = Color3.fromRGB(255, 232, 150),
			maxDistance = 75,
		})
	end

	local demandBoard = hw:FindFirstChild("MarketDemandBoard")
	local demandAnchor = if demandBoard then demandBoard:FindFirstChild("DemandSignAnchor") else nil
	local demandSign = if demandAnchor then demandAnchor:FindFirstChild("DemandBillboard") else nil
	if demandSign and demandSign:IsA("BillboardGui") then
		restyleHarborSignBillboard(demandSign, {
			accentColor = Color3.fromRGB(168, 46, 38),
			borderColor = Color3.fromRGB(224, 182, 82),
			preserveLabelName = "DemandBoardText",
			titleColor = Color3.fromRGB(255, 240, 192),
			maxDistance = 75,
		})
	end

	local sharkVis = hw:FindFirstChild("SharkWaterVisuals")
	local sharkPost = if sharkVis then sharkVis:FindFirstChild("CentralSharkSignPost") else nil
	local sharkSign = if sharkPost then sharkPost:FindFirstChild("SharkEdgeSign") else nil
	if sharkSign and sharkSign:IsA("BillboardGui") then
		restyleHarborSignBillboard(sharkSign, {
			accentColor = Color3.fromRGB(186, 44, 40),
			borderColor = Color3.fromRGB(255, 118, 96),
			titleText = "⚠ SHARK WATER AHEAD",
			subtitleText = "NEED A BOAT TO CROSS!",
			titleColor = Color3.fromRGB(255, 224, 214),
			maxDistance = 85,
		})
	end
end

function ShopService.Start()
	ensureHarborWorldSignboards()
end

return ShopService
