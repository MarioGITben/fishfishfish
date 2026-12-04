--!strict

-- Server-Authoritative Player-to-Player Trade Stall Service:
-- • Each plot has a dedicated Player Trade Stall right beside its Fish Aquarium.
-- • Owners list Caught Fish (from Bag OR directly from their Aquarium) and Luck Potions at custom Coin prices ($1..$10M, 0% tax).
-- • Visitors browse live replicated listings and purchase atomically with per-player mutex locks & anti-bait-and-switch expectedPrice checks.
-- • Pure unit-testable functions operate directly on PlayerData tables for HarborTests.spec.luau.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local TradeConfig = require(Shared.Config.Trade)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local TradeStallService = {}

local activeTradeLock: { [Player]: boolean } = {}

local function sendError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

local function getTradeStallWorldPos(plotModel: Model?): Vector3?
	if not plotModel then
		return nil
	end
	local mc = plotModel:FindFirstChild("MarketCounter", true)
	if mc and mc:IsA("BasePart") then
		return (mc.CFrame * TradeConfig.StallOffsetFromCounter).Position
	end
	return nil
end

local function isPlayerNearPlotTradeStall(player: Player, plotModel: Model?): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp or not plotModel then
		return false
	end
	local stallPos = getTradeStallWorldPos(plotModel)
	if not stallPos then
		return true
	end
	return (hrp.Position - stallPos).Magnitude <= TradeConfig.InteractionRange
end

local function formatListingDisplayName(listing: DataService.TradeListing): string
	if listing.itemType == "Fish" and listing.fish then
		local fInfo = FishConfig.ById[listing.fish.fishId]
		return if fInfo then fInfo.displayName else listing.fish.fishId
	elseif listing.itemType == "Potion" and listing.potionId then
		local pInfo = DailyRewardsConfig.PotionById[listing.potionId]
		return if pInfo then pInfo.displayName else listing.potionId
	end
	return "Item"
end

-- ============================================================================
-- PURE UNIT-TESTABLE HELPERS
-- ============================================================================

function TradeStallService.listFish(
	data: DataService.PlayerData,
	fishUid: any,
	rawPrice: any,
	source: ("Bag" | "Aquarium")?,
	nowTs: number?
): (boolean, DataService.TradeListing?, string?, string?)
	if type(fishUid) ~= "string" or fishUid == "" then
		return false, nil, "InvalidItem", "Select a valid fish to list!"
	end
	if type(data.tradeListings) ~= "table" then
		data.tradeListings = {}
	end
	if #data.tradeListings >= TradeConfig.MaxListings then
		return false, nil, "StallFull", string.format("Your Trade Stall is full (%d/%d slots)!", #data.tradeListings, TradeConfig.MaxListings)
	end

	local priceOk, price, priceErr = TradeConfig.validatePrice(rawPrice)
	if not priceOk then
		return false, nil, "InvalidPrice", priceErr or "Invalid price!"
	end

	local src = if source == "Aquarium" then "Aquarium" else "Bag"
	local container: { DataService.CaughtFish } = if src == "Aquarium" then (data.aquariumContents or {}) else (data.bagContents or {})
	local foundIdx: number? = nil
	for i, fish in ipairs(container) do
		if type(fish) == "table" and fish.uid == fishUid then
			foundIdx = i
			break
		end
	end
	if not foundIdx then
		local locName = if src == "Aquarium" then "Aquarium" else "Bag"
		return false, nil, "NotFound", "That fish is no longer in your " .. locName .. "!"
	end

	local target = container[foundIdx]
	if src == "Bag" and target.locked == true then
		return false, nil, "FishLocked", "Unlock this fish in your Inventory first before listing it!"
	end

	local removed = table.remove(container, foundIdx)
	if not removed then
		return false, nil, "RemoveFailed", "Could not move fish to Trade Stall!"
	end
	removed.locked = false

	local listing: DataService.TradeListing = {
		listingId = HttpService:GenerateGUID(false),
		itemType = "Fish",
		price = price,
		listedAt = nowTs or os.time(),
		fish = removed,
		potionId = nil,
	}
	table.insert(data.tradeListings, listing)
	return true, listing, nil, nil
end

function TradeStallService.listPotion(
	data: DataService.PlayerData,
	potionId: any,
	rawPrice: any,
	nowTs: number?
): (boolean, DataService.TradeListing?, string?, string?)
	if type(potionId) ~= "string" or not DailyRewardsConfig.PotionById[potionId] then
		return false, nil, "InvalidPotion", "Unknown potion type!"
	end
	if type(data.tradeListings) ~= "table" then
		data.tradeListings = {}
	end
	if #data.tradeListings >= TradeConfig.MaxListings then
		return false, nil, "StallFull", string.format("Your Trade Stall is full (%d/%d slots)!", #data.tradeListings, TradeConfig.MaxListings)
	end

	local priceOk, price, priceErr = TradeConfig.validatePrice(rawPrice)
	if not priceOk then
		return false, nil, "InvalidPrice", priceErr or "Invalid price!"
	end

	local ownedCount = if type(data.potions) == "table" then math.floor(tonumber(data.potions[potionId]) or 0) else 0
	if ownedCount < 1 then
		return false, nil, "NoPotions", "You don't have any of that potion to list!"
	end

	data.potions[potionId] = ownedCount - 1
	local listing: DataService.TradeListing = {
		listingId = HttpService:GenerateGUID(false),
		itemType = "Potion",
		price = price,
		listedAt = nowTs or os.time(),
		fish = nil,
		potionId = potionId,
	}
	table.insert(data.tradeListings, listing)
	return true, listing, nil, nil
end

function TradeStallService.unlist(
	data: DataService.PlayerData,
	listingId: any,
	bagCapacity: number
): (boolean, DataService.TradeListing?, string?, string?)
	if type(listingId) ~= "string" or listingId == "" then
		return false, nil, "InvalidListing", "Invalid listing!"
	end
	if type(data.tradeListings) ~= "table" then
		return false, nil, "NotFound", "Listing not found!"
	end

	local foundIdx: number? = nil
	for i, l in ipairs(data.tradeListings) do
		if type(l) == "table" and l.listingId == listingId then
			foundIdx = i
			break
		end
	end
	if not foundIdx then
		return false, nil, "NotFound", "That listing was already sold or removed!"
	end

	local listing = data.tradeListings[foundIdx]
	if listing.itemType == "Fish" then
		if #data.bagContents >= bagCapacity then
			return false, nil, "BagFull", string.format("Your Bag is FULL (%d/%d)! Make space before unlisting.", #data.bagContents, bagCapacity)
		end
		local removed = table.remove(data.tradeListings, foundIdx)
		if removed and removed.fish then
			table.insert(data.bagContents, removed.fish)
			return true, removed, nil, nil
		end
		return false, nil, "UnlistFailed", "Could not restore fish!"
	elseif listing.itemType == "Potion" and type(listing.potionId) == "string" then
		local removed = table.remove(data.tradeListings, foundIdx)
		if removed and removed.potionId then
			if type(data.potions) ~= "table" then
				data.potions = {}
			end
			data.potions[removed.potionId] = math.max(0, math.floor(tonumber(data.potions[removed.potionId]) or 0)) + 1
			return true, removed, nil, nil
		end
		return false, nil, "UnlistFailed", "Could not restore potion!"
	end

	return false, nil, "InvalidListing", "Corrupt listing!"
end

function TradeStallService.updateListingPrice(
	data: DataService.PlayerData,
	listingId: any,
	rawPrice: any
): (boolean, DataService.TradeListing?, string?, string?)
	if type(listingId) ~= "string" or listingId == "" then
		return false, nil, "InvalidListing", "Invalid listing!"
	end
	local priceOk, price, priceErr = TradeConfig.validatePrice(rawPrice)
	if not priceOk then
		return false, nil, "InvalidPrice", priceErr or "Invalid price!"
	end
	if type(data.tradeListings) ~= "table" then
		return false, nil, "NotFound", "Listing not found!"
	end

	for _, l in ipairs(data.tradeListings) do
		if type(l) == "table" and l.listingId == listingId then
			l.price = price
			return true, l, nil, nil
		end
	end
	return false, nil, "NotFound", "That listing was already sold or removed!"
end

-- Pure atomic P2P purchase (validates expectedPrice, buyer funds, buyer bag space, and performs zero-tax swap)
function TradeStallService.executeTradePurchase(
	sellerData: DataService.PlayerData,
	buyerData: DataService.PlayerData,
	listingId: any,
	expectedPrice: any,
	buyerBagCapacity: number
): (boolean, DataService.TradeListing?, number, string?, string?)
	if sellerData == buyerData then
		return false, nil, 0, "SelfPurchase", "You cannot buy from your own Trade Stall!"
	end
	if type(listingId) ~= "string" or listingId == "" then
		return false, nil, 0, "InvalidListing", "Invalid listing!"
	end
	if type(sellerData.tradeListings) ~= "table" then
		return false, nil, 0, "NotFound", "That item is no longer for sale!"
	end

	local foundIdx: number? = nil
	for i, l in ipairs(sellerData.tradeListings) do
		if type(l) == "table" and l.listingId == listingId then
			foundIdx = i
			break
		end
	end
	if not foundIdx then
		return false, nil, 0, "NotFound", "That item was already sold or removed!"
	end

	local listing = sellerData.tradeListings[foundIdx]
	local price = math.floor(tonumber(listing.price) or 0)
	if price < TradeConfig.MinPrice or price > TradeConfig.MaxPrice then
		return false, nil, 0, "InvalidPrice", "Listing price is invalid!"
	end

	-- Bait-and-switch protection: confirm price shown to buyer still matches!
	if tonumber(expectedPrice) ~= price then
		return false, nil, 0, "PriceChanged", string.format("Price changed to %s! Please review before buying.", Format.money(price))
	end

	if buyerData.money < price then
		local short = math.max(1, math.floor(price - buyerData.money))
		return false, nil, 0, "InsufficientCoins", string.format("Need %s (%s more) to buy this item!", Format.money(price), Format.money(short))
	end

	if listing.itemType == "Fish" then
		if not listing.fish then
			return false, nil, 0, "InvalidListing", "Fish data missing!"
		end
		if #buyerData.bagContents >= buyerBagCapacity then
			return false, nil, 0, "BagFull", string.format("Your Bag is FULL (%d/%d)! Clear space before buying fish.", #buyerData.bagContents, buyerBagCapacity)
		end
	elseif listing.itemType == "Potion" then
		if type(listing.potionId) ~= "string" or not DailyRewardsConfig.PotionById[listing.potionId] then
			return false, nil, 0, "InvalidListing", "Potion data missing!"
		end
	else
		return false, nil, 0, "InvalidListing", "Unknown item type!"
	end

	-- Single synchronous atomic swap
	local sold = table.remove(sellerData.tradeListings, foundIdx)
	if not sold then
		return false, nil, 0, "SwapFailed", "Purchase failed!"
	end

	local payout = math.max(1, math.floor(price * (1 - TradeConfig.TaxRate) + 0.5))
	buyerData.money -= price
	sellerData.money += payout
	sellerData.stats.totalEarned += payout

	if sold.itemType == "Fish" and sold.fish then
		local transferred: DataService.CaughtFish = {
			uid = HttpService:GenerateGUID(false),
			fishId = sold.fish.fishId,
			rarity = sold.fish.rarity,
			mutation = sold.fish.mutation,
			mutations = if type(sold.fish.mutations) == "table" then table.clone(sold.fish.mutations) else nil,
			weight = sold.fish.weight,
			value = sold.fish.value,
			source = sold.fish.source,
			locked = false,
		}
		table.insert(buyerData.bagContents, transferred)
	elseif sold.itemType == "Potion" and sold.potionId then
		if type(buyerData.potions) ~= "table" then
			buyerData.potions = {}
		end
		buyerData.potions[sold.potionId] = math.max(0, math.floor(tonumber(buyerData.potions[sold.potionId]) or 0)) + 1
	end

	return true, sold, payout, nil, nil
end

-- ============================================================================
-- RUNTIME REMOTE HANDLERS
-- ============================================================================

local function handleListItem(player: Player, itemType: any, itemKey: any, rawPrice: any, source: any)
	if activeTradeLock[player] then
		return
	end
	local data = DataService.get(player)
	local plot = PlotService.getPlot(player)
	if not data or not plot then
		return
	end
	if not isPlayerNearPlotTradeStall(player, plot) then
		sendError(player, "TooFarTradeStall", "Walk to your Trade Stall near your Aquarium to list items!")
		return
	end

	activeTradeLock[player] = true
	local ok: boolean, listing: DataService.TradeListing?, errCode: string?, errMsg: string?
	if itemType == "Fish" then
		local src: "Bag" | "Aquarium" = if source == "Aquarium" then "Aquarium" else "Bag"
		ok, listing, errCode, errMsg = TradeStallService.listFish(data, itemKey, rawPrice, src)
	elseif itemType == "Potion" then
		ok, listing, errCode, errMsg = TradeStallService.listPotion(data, itemKey, rawPrice)
	else
		ok, listing, errCode, errMsg = false, nil, "InvalidItemType", "Invalid item type!"
	end
	activeTradeLock[player] = nil

	if not ok or not listing then
		sendError(player, errCode or "ListFailed", errMsg or "Could not list item!")
		return
	end

	DataService.syncClient(player)
	DataService.saveNow(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "TradeStall",
		itemId = listing.listingId,
		displayName = string.format("🤝 Listed %s for %s!", formatListingDisplayName(listing), Format.money(listing.price)),
	})
end

local function handleUnlistItem(player: Player, listingId: any)
	if activeTradeLock[player] then
		return
	end
	local data = DataService.get(player)
	local plot = PlotService.getPlot(player)
	if not data or not plot then
		return
	end
	if not isPlayerNearPlotTradeStall(player, plot) then
		sendError(player, "TooFarTradeStall", "Walk to your Trade Stall to unlist items!")
		return
	end

	activeTradeLock[player] = true
	local bagCap = DataService.getPlayerBagCapacity(player)
	local ok, removed, errCode, errMsg = TradeStallService.unlist(data, listingId, bagCap)
	activeTradeLock[player] = nil

	if not ok or not removed then
		sendError(player, errCode or "UnlistFailed", errMsg or "Could not unlist item!")
		return
	end

	DataService.syncClient(player)
	DataService.saveNow(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "TradeStall",
		itemId = removed.listingId,
		displayName = string.format("🎒 Returned %s to your inventory!", formatListingDisplayName(removed)),
	})
end

local function handleUpdatePrice(player: Player, listingId: any, rawPrice: any)
	if activeTradeLock[player] then
		return
	end
	local data = DataService.get(player)
	local plot = PlotService.getPlot(player)
	if not data or not plot then
		return
	end
	if not isPlayerNearPlotTradeStall(player, plot) then
		sendError(player, "TooFarTradeStall", "Walk to your Trade Stall to edit prices!")
		return
	end

	activeTradeLock[player] = true
	local ok, updated, errCode, errMsg = TradeStallService.updateListingPrice(data, listingId, rawPrice)
	activeTradeLock[player] = nil

	if not ok or not updated then
		sendError(player, errCode or "UpdateFailed", errMsg or "Could not update price!")
		return
	end

	DataService.syncClient(player)
	DataService.saveNow(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "TradeStall",
		itemId = updated.listingId,
		displayName = string.format("🏷 Updated %s price to %s!", formatListingDisplayName(updated), Format.money(updated.price)),
	})
end

local function handleSetTagline(player: Player, taglineId: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	if type(taglineId) ~= "string" or not TradeConfig.TaglinesById[taglineId] then
		return
	end
	data.tradeStallTagline = taglineId
	DataService.syncClient(player)
	DataService.saveNow(player)
end

local function handleBuyListing(buyer: Player, plotId: any, listingId: any, expectedPrice: any)
	if type(plotId) ~= "number" then
		return
	end
	local seller = PlotService.getOwnerByPlotId(plotId)
	local plot = PlotService.getPlotById(plotId)
	if not seller or not seller.Parent or not plot then
		sendError(buyer, "SellerLeft", "That player's stall is no longer open!")
		return
	end
	if seller == buyer then
		sendError(buyer, "SelfPurchase", "You cannot buy from your own Trade Stall!")
		return
	end
	if not isPlayerNearPlotTradeStall(buyer, plot) then
		sendError(buyer, "TooFarTradeStall", "Walk up to the Trade Stall to buy items!")
		return
	end
	if activeTradeLock[buyer] or activeTradeLock[seller] then
		sendError(buyer, "TradeBusy", "Trade stall is busy — try again in a second!")
		return
	end

	local buyerData = DataService.get(buyer)
	local sellerData = DataService.get(seller)
	if not buyerData or not sellerData then
		return
	end

	activeTradeLock[buyer] = true
	activeTradeLock[seller] = true
	local buyerBagCap = DataService.getPlayerBagCapacity(buyer)
	local ok, sold, payout, errCode, errMsg = TradeStallService.executeTradePurchase(
		sellerData,
		buyerData,
		listingId,
		expectedPrice,
		buyerBagCap
	)
	activeTradeLock[buyer] = nil
	activeTradeLock[seller] = nil

	if not ok or not sold then
		sendError(buyer, errCode or "BuyFailed", errMsg or "Could not complete purchase!")
		return
	end

	DataService.syncClient(buyer)
	DataService.syncClient(seller)
	DataService.saveNow(buyer)
	DataService.saveNow(seller)

	local itemName = formatListingDisplayName(sold)
	local nowTs = os.time()

	Net.get("TradeNotification"):FireClient(buyer, {
		role = "Buyer",
		counterparty = seller.DisplayName,
		itemName = itemName,
		itemType = sold.itemType,
		price = sold.price,
		timestamp = nowTs,
		message = string.format("🤝 Bought %s from %s for %s!", itemName, seller.DisplayName, Format.money(sold.price)),
	})

	Net.get("TradeNotification"):FireClient(seller, {
		role = "Seller",
		counterparty = buyer.DisplayName,
		itemName = itemName,
		itemType = sold.itemType,
		price = payout,
		timestamp = nowTs,
		message = string.format("💰 %s bought your %s for %s!", buyer.DisplayName, itemName, Format.money(payout)),
	})
end

function TradeStallService.Init()
	Net.get("TradeListItem").OnServerEvent:Connect(function(player, itemType, itemKey, rawPrice, source)
		if not RateLimiter.allow(player, "TradeListItem", 0.25) then
			return
		end
		handleListItem(player, itemType, itemKey, rawPrice, source)
	end)

	Net.get("TradeUnlistItem").OnServerEvent:Connect(function(player, listingId)
		if not RateLimiter.allow(player, "TradeUnlistItem", 0.25) then
			return
		end
		handleUnlistItem(player, listingId)
	end)

	Net.get("TradeUpdatePrice").OnServerEvent:Connect(function(player, listingId, rawPrice)
		if not RateLimiter.allow(player, "TradeUpdatePrice", 0.25) then
			return
		end
		handleUpdatePrice(player, listingId, rawPrice)
	end)

	Net.get("TradeSetTagline").OnServerEvent:Connect(function(player, taglineId)
		if not RateLimiter.allow(player, "TradeSetTagline", 0.25) then
			return
		end
		handleSetTagline(player, taglineId)
	end)

	Net.get("TradeBuyListing").OnServerEvent:Connect(function(player, plotId, listingId, expectedPrice)
		if not RateLimiter.allow(player, "TradeBuyListing", 0.35) then
			return
		end
		handleBuyListing(player, plotId, listingId, expectedPrice)
	end)

	Players.PlayerRemoving:Connect(function(player)
		activeTradeLock[player] = nil
	end)
end

function TradeStallService.Start() end

return TradeStallService
