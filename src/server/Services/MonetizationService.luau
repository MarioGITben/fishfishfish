--!strict

-- Server-Authoritative Bot Monetization & High-Premium Cash VIP Service:
-- 1. "Call a VIP Buyer": purchasable via high-premium in-game Cash ($1,500) OR Robux Dev Product (ProcessReceipt)
--    with 120s cooldown, >=1 stocked fish check, and identical +25% tip on best fish (no pay-to-win boost!).
-- 2. "Extra Counter Slot": Robux Game Pass verified via UserOwnsGamePassAsync + PromptGamePassPurchaseFinished
--    adding a 4th non-overlapping customer counter slot on the player's plot.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local MonetizationConfig = require(Shared.Config.Monetization)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local MarketService = require(script.Parent.MarketService)

local MonetizationService = {}

local function sendError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

-- Pure testable pre-check for calling a VIP Buyer (shared by Cash & Robux!)
function MonetizationService.canCallVip(data: DataService.PlayerData, now: number?): (boolean, string, number)
	if #data.marketStock == 0 then
		return false, "Stock at least 1 fish on your Market Stall before calling a VIP Buyer!", 0
	end
	local tNow = now or os.time()
	local elapsed = tNow - (data.lastVipCall or 0)
	local cd = MonetizationConfig.CallVipCooldownSeconds
	if elapsed < cd then
		local rem = math.ceil(cd - elapsed)
		return false, string.format("VIP Buyer on cooldown! Wait %ds before calling again.", rem), rem
	end
	return true, "Ready", 0
end

-- Pure testable idempotent receipt tracker (ring buffer capped at 50)
function MonetizationService.isReceiptProcessed(data: DataService.PlayerData, purchaseId: string): boolean
	for _, id in ipairs(data.processedReceipts or {}) do
		if id == purchaseId then
			return true
		end
	end
	return false
end

function MonetizationService.recordReceipt(data: DataService.PlayerData, purchaseId: string)
	if not data.processedReceipts then
		data.processedReceipts = {}
	end
	table.insert(data.processedReceipts, purchaseId)
	while #data.processedReceipts > 50 do
		table.remove(data.processedReceipts, 1)
	end
end

-- 1A. High-Premium In-Game Cash option for calling a guaranteed VIP Buyer ($1,500)
function MonetizationService.handleCallVipCash(player: Player): (boolean, string)
	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end

	local okReady, errMsg = MonetizationService.canCallVip(data)
	if not okReady then
		sendError(player, "VipBlocked", errMsg)
		return false, errMsg
	end

	local price = MonetizationConfig.CallVipCashPrice
	if data.money < price then
		local short = math.max(1, math.floor(price - data.money))
		local msg = string.format("Not enough coins to call VIP Buyer! Need %s (%s more).", Format.money(price), Format.money(short))
		sendError(player, "InsufficientCoins", msg)
		return false, msg
	end

	if not DataService.spendMoney(player, price) then
		return false, "Not enough coins"
	end

	data.lastVipCall = os.time()
	local spawned, spawnMsg = MarketService.spawnGuaranteedVipForPlayer(player)
	if not spawned then
		-- Refund safely if spawn failed
		DataService.addMoney(player, price)
		data.lastVipCall = 0
		sendError(player, "VipSpawnFailed", spawnMsg)
		return false, spawnMsg
	end

	DataService.syncClient(player)
	DataService.saveNow(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "VipBuyer",
		itemId = "Cash",
		displayName = "⭐ VIP Buyer summoned! (+25% tip on best fish!)",
	})
	return true, "Summoned VIP Buyer with cash"
end

-- 1B. Robux Developer Product pre-check & ProcessReceipt handler
function MonetizationService.handleRequestCallVipRobux(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local okReady, errMsg = MonetizationService.canCallVip(data)
	if not okReady then
		sendError(player, "VipBlocked", errMsg)
		return
	end
	if MonetizationConfig.CallVipProductId <= 0 then
		sendError(player, "ProductNotSet", "Set CallVipProductId in Monetization.luau on Creator Dashboard to enable Robux checkout (or use $1,500 Cash!).")
		return
	end
	Net.get("PromptProductPurchase"):FireClient(player, { productId = MonetizationConfig.CallVipProductId })
end

-- 2. Robux Game Pass "Extra Counter Slot" check & prompt
function MonetizationService.handleRequestExtraCounterPass(player: Player)
	if DataService.hasExtraCounterSlot(player) then
		sendError(player, "AlreadyOwned", "You already own the Extra Counter Slot (4th customer spot)!")
		return
	end
	if MonetizationConfig.ExtraCounterGamePassId <= 0 then
		sendError(player, "PassNotSet", "Set ExtraCounterGamePassId in Monetization.luau on Creator Dashboard to enable the 4th Counter Slot pass!")
		return
	end
	Net.get("PromptPassPurchase"):FireClient(player, { passId = MonetizationConfig.ExtraCounterGamePassId })
end

local function checkExtraCounterPass(player: Player)
	local passId = MonetizationConfig.ExtraCounterGamePassId
	if passId <= 0 then
		return
	end
	task.spawn(function()
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok and owns and player.Parent then
			DataService.setHasExtraCounterSlot(player, true)
		end
	end)
end

-- Server-authoritative ProcessReceipt callback
function MonetizationService.processReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = DataService.get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = tostring(receiptInfo.PurchaseId or "")
	if purchaseId ~= "" and MonetizationService.isReceiptProcessed(data, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	if receiptInfo.ProductId == MonetizationConfig.CallVipProductId and MonetizationConfig.CallVipProductId > 0 then
		local spawned, spawnErr = MarketService.spawnGuaranteedVipForPlayer(player)
		if not spawned then
			sendError(player, "VipDeferred", spawnErr or "Stock 1 fish on your Market Stall to receive your VIP Buyer!")
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		data.lastVipCall = os.time()
		if purchaseId ~= "" then
			MonetizationService.recordReceipt(data, purchaseId)
		end
		local savedOk = DataService.saveNowBlocking(player)
		if not savedOk then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		DataService.syncClient(player)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "VipBuyer",
			itemId = "Robux",
			displayName = "⭐ VIP Buyer is walking to your stall! (+25% tip!)",
		})
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function MonetizationService.Init()
	Net.get("CallVipCash").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "CallVipCash", 1.0) then
			return
		end
		MonetizationService.handleCallVipCash(player)
	end)

	Net.get("RequestCallVipRobux").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "RequestCallVipRobux", 1.0) then
			return
		end
		MonetizationService.handleRequestCallVipRobux(player)
	end)

	Net.get("RequestExtraCounterPass").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "RequestExtraCounterPass", 1.0) then
			return
		end
		MonetizationService.handleRequestExtraCounterPass(player)
	end)

	MarketplaceService.ProcessReceipt = MonetizationService.processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if wasPurchased and passId == MonetizationConfig.ExtraCounterGamePassId and passId > 0 then
			DataService.setHasExtraCounterSlot(player, true)
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "GamePass",
				itemId = "ExtraCounterSlot",
				displayName = "★ Unlocked 4th Customer Counter Slot!",
			})
		end
	end)

	DataService.onProfileLoaded(function(player)
		checkExtraCounterPass(player)
	end)
end

function MonetizationService.Start() end

return MonetizationService
