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
local BoatsConfig = require(Shared.Config.Boats)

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

	-- Physical Harbor Shop categories
	if
		category == "Rod"
		or category == "Bag"
		or category == "Boat"
		or category == "Net"
		or category == "OfflineCap"
		or category == "Zone"
	then
		if not isNearHarborShop(player) then
			Net.get("FishEscaped"):FireClient(player, { reason = "GoToShop" })
			return false, "Must be at Harbor Shop"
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
		if data.rods[rod.id] then
			return false, "Already owned"
		end
		if not DataService.spendMoney(player, rod.price) then
			return false, "Not enough coins"
		end
		data.rods[rod.id] = true
		data.equippedRod = rod.id
		RodToolService.giveEquippedRod(player)
		DataService.syncClient(player)
		notifyPurchase(player, "Rod", rod.id, rod.displayName)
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
			return false, "Already have equal or better bag"
		end
		if not DataService.spendMoney(player, bag.price) then
			return false, "Not enough coins"
		end
		data.bag = bag.id
		DataService.syncClient(player)
		notifyPurchase(player, "Bag", bag.id, bag.displayName)
		return true, "Upgraded to " .. bag.displayName
	elseif category == "AutoRod" then
		local nextSpot = data.autoRods + 1
		local price = HarborConfig.AutoRod.spotPrices[nextSpot]
		if not price or nextSpot > HarborConfig.AutoRod.maxSpots then
			return false, "All 3 Spring Auto Rod spots planted!"
		end
		if not PlotService.isNear(player, "RodSpot" .. tostring(nextSpot), HarborConfig.Interaction.rodSpotUpgradeRange) then
			Net.get("FishEscaped"):FireClient(player, { reason = "GoToRodSpot" })
			return false, "Stand on your orange Rod Spot to plant!"
		end
		if not DataService.spendMoney(player, price) then
			return false, "Not enough coins"
		end
		data.autoRods = nextSpot
		DataService.syncClient(player)
		notifyPurchase(
			player,
			"AutoRod",
			"Spot_" .. tostring(nextSpot),
			string.format("Planted Spring Auto Rod #%d!", nextSpot)
		)
		return true, "Planted Auto Rod #" .. tostring(nextSpot)
	elseif category == "BucketUpgrade" then
		local nextLevel = data.bucketLevel + 1
		local info = HarborConfig.Bucket.levels[nextLevel]
		if not info then
			return false, "Bucket already maxed!"
		end
		if not PlotService.isNear(player, "BucketPad", HarborConfig.Interaction.bucketUpgradeRange) then
			Net.get("FishEscaped"):FireClient(player, { reason = "GoToBucket" })
			return false, "Stand near your Harbor Bucket to upgrade!"
		end
		if not DataService.spendMoney(player, info.price) then
			return false, "Not enough coins"
		end
		data.bucketLevel = nextLevel
		DataService.syncClient(player)
		notifyPurchase(player, "BucketUpgrade", tostring(nextLevel), info.label)
		return true, "Upgraded bucket to " .. tostring(info.capacity)
	elseif category == "CustomerUpgrade" then
		local nextLevel = data.customerLevel + 1
		local info = HarborConfig.Market.customerLevels[nextLevel]
		if not info then
			return false, "Customer rate already maxed!"
		end
		if not PlotService.isNear(player, "MarketCounter", HarborConfig.Interaction.marketUpgradeRange) then
			Net.get("FishEscaped"):FireClient(player, { reason = "GoToMarket" })
			return false, "Stand near your Market Stall to upgrade!"
		end
		if not DataService.spendMoney(player, info.price) then
			return false, "Not enough coins"
		end
		data.customerLevel = nextLevel
		DataService.syncClient(player)
		notifyPurchase(player, "CustomerUpgrade", tostring(nextLevel), info.label)
		return true, "Upgraded customers: " .. info.label
	elseif category == "Net" then
		if type(itemId) ~= "string" then
			return false, "Invalid net"
		end
		local netInfo = NetsConfig.ById[itemId]
		if not netInfo then
			return false, "Unknown net"
		end
		if data.nets[netInfo.id] then
			return false, "Already owned"
		end
		if not DataService.spendMoney(player, netInfo.price) then
			return false, "Not enough coins"
		end
		data.nets[netInfo.id] = true
		DataService.syncClient(player)
		notifyPurchase(player, "Net", netInfo.id, netInfo.displayName)
		return true, "Purchased " .. netInfo.displayName
	elseif category == "OfflineCap" then
		local nextUpgrade = nil
		for _, upg in ipairs(NetsConfig.OfflineCapUpgrades) do
			if upg.hours == data.offlineCapHours + 1 then
				nextUpgrade = upg
				break
			end
		end
		if not nextUpgrade then
			return false, "Offline cap maxed"
		end
		if not DataService.spendMoney(player, nextUpgrade.price) then
			return false, "Not enough coins"
		end
		data.offlineCapHours = nextUpgrade.hours
		DataService.syncClient(player)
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
			return false, "Already own this boat"
		end
		if not DataService.spendMoney(player, boat.price) then
			return false, "Not enough coins"
		end
		local isFirstBoat = (next(data.boats) == nil)
		data.boats[boat.id] = true
		data.equippedBoat = boat.id
		data.zones.CoralBay = true
		DataService.syncClient(player)
		for _, cb in ipairs(onBoatEquippedCallbacks) do
			task.spawn(cb, player, boat.id, isFirstBoat)
		end
		notifyPurchase(player, "Boat", boat.id, boat.displayName .. " docked at your pier!")
		return true, "Purchased " .. boat.displayName
	elseif category == "Zone" then
		if type(itemId) ~= "string" then
			return false, "Invalid zone"
		end
		local zone = ZonesConfig.ById[itemId]
		if not zone then
			return false, "Unknown zone"
		end
		if data.zones[zone.id] then
			return false, "Already unlocked"
		end
		if not DataService.spendMoney(player, zone.price) then
			return false, "Not enough coins"
		end
		data.zones[zone.id] = true
		DataService.syncClient(player)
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
end

function ShopService.Start() end

return ShopService
