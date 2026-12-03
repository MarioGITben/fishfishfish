--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local NetsConfig = require(Shared.Config.Nets)
local ZonesConfig = require(Shared.Config.Zones)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RodToolService = require(script.Parent.RodToolService)

type PurchaseCallback = (Player, string, string) -> ()

local ShopService = {}

local onPurchaseCallbacks: { PurchaseCallback } = {}

function ShopService.onPurchase(cb: PurchaseCallback)
	table.insert(onPurchaseCallbacks, cb)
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
		if data.autoRod then
			return false, "Already own Auto Rod"
		end
		if not DataService.spendMoney(player, NetsConfig.AutoRod.price) then
			return false, "Not enough coins"
		end
		data.autoRod = true
		DataService.syncClient(player)
		notifyPurchase(player, "AutoRod", "AutoRod", NetsConfig.AutoRod.displayName)
		return true, "Unlocked Auto Rod!"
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
end

function ShopService.Start() end

return ShopService
