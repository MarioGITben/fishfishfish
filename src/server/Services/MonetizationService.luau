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
local HarborConfig = require(Shared.Config.Harbor)
local MonetizationConfig = require(Shared.Config.Monetization)
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local MarketService = require(script.Parent.MarketService)
local ShopService = require(script.Parent.ShopService)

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

local function checkGamePassOwnership(player: Player, passId: number, setter: (Player, boolean) -> ())
	if passId <= 0 then
		return
	end
	task.spawn(function()
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		if ok and owns and player.Parent then
			setter(player, true)
		end
	end)
end

-- 3. Quartermaster-Only Robux 12-Hour Auto-Idle Boost (Developer Product)
function MonetizationService.handleRequestAutoCollect12hRobux(player: Player): (boolean, string)
	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end
	if not ShopService.isNearOwnQuartermaster(player) then
		sendError(player, "GoToQuartermaster", "Walk to your plot's Harbor Quartermaster to buy Auto-Idle Boosts!")
		return false, "Must be at Harbor Quartermaster"
	end
	local lockMsg = Progression.describeLock("Automation", "AutoCollectCash", data.level)
	if lockMsg then
		sendError(player, "LevelLocked", lockMsg .. "!")
		return false, lockMsg
	end
	local remSec = DataService.getAutoCollectRemaining(data)
	local maxSec = HarborConfig.AutoCollectPasses.maxDurationSeconds
	local minBuf = HarborConfig.AutoCollectPasses.minAddBufferSeconds
	if remSec >= (maxSec - minBuf) then
		local maxHrs = math.floor(maxSec / 3600)
		local msg = string.format("Auto-Idle Boost is already maxed at %d hours!", maxHrs)
		sendError(player, "AlreadyMaxed", msg)
		return false, msg
	end
	local prodId = MonetizationConfig.AutoCollect12hProductId
	if prodId <= 0 then
		sendError(player, "Unavailable", "This item is currently unavailable.")
		return false, "Unavailable"
	end
	Net.get("PromptProductPurchase"):FireClient(player, { productId = prodId })
	return true, "Prompted"
end

-- 4. Quartermaster-Only Permanent 2x Cash Pass (Game Pass)
function MonetizationService.handleRequestDoubleCashPass(player: Player): (boolean, string)
	if DataService.hasDoubleCashPass(player) then
		sendError(player, "AlreadyOwned", "You already own the Permanent 2× Cash Pass!")
		return false, "AlreadyOwned"
	end
	if not ShopService.isNearOwnQuartermaster(player) then
		sendError(player, "GoToQuartermaster", "Walk to your plot's Harbor Quartermaster to buy the Permanent 2× Cash Pass!")
		return false, "Must be at Harbor Quartermaster"
	end
	local passId = MonetizationConfig.DoubleCashGamePassId
	if passId <= 0 then
		sendError(player, "Unavailable", "This item is currently unavailable.")
		return false, "Unavailable"
	end
	Net.get("PromptPassPurchase"):FireClient(player, { passId = passId })
	return true, "Prompted"
end

-- 5. Quartermaster-Only Permanent 2x EXP Pass (Game Pass)
function MonetizationService.handleRequestDoubleXpPass(player: Player): (boolean, string)
	if DataService.hasDoubleXpPass(player) then
		sendError(player, "AlreadyOwned", "You already own the Permanent 2× EXP Pass!")
		return false, "AlreadyOwned"
	end
	if not ShopService.isNearOwnQuartermaster(player) then
		sendError(player, "GoToQuartermaster", "Walk to your plot's Harbor Quartermaster to buy the Permanent 2× EXP Pass!")
		return false, "Must be at Harbor Quartermaster"
	end
	local passId = MonetizationConfig.DoubleXpGamePassId
	if passId <= 0 then
		sendError(player, "Unavailable", "This item is currently unavailable.")
		return false, "Unavailable"
	end
	Net.get("PromptPassPurchase"):FireClient(player, { passId = passId })
	return true, "Prompted"
end

-- Server-authoritative ProcessReceipt callback
function MonetizationService.processReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		if receiptInfo.ProductId == MonetizationConfig.AutoCollect12hProductId and MonetizationConfig.AutoCollect12hProductId > 0 then
		local newRem = DataService.grantAutoCollectDuration(data, MonetizationConfig.AutoCollect12hDurationSeconds)
		if purchaseId ~= "" then
			MonetizationService.recordReceipt(data, purchaseId)
		end
		local savedOk = DataService.saveNowBlocking(player)
		if not savedOk then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		DataService.syncClient(player)
		local hrs = math.floor(newRem / 3600)
		local mins = math.floor((newRem % 3600) / 60)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "AutoCollectPass",
			itemId = "AutoCollect12h",
			displayName = string.format("⚡ 12-Hour Auto-Idle Boost Activated (%dh %02dm / 12h MAX)!", hrs, mins),
		})
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = DataService.get(player)
	if not data then
		if receiptInfo.ProductId == MonetizationConfig.AutoCollect12hProductId and MonetizationConfig.AutoCollect12hProductId > 0 then
		local newRem = DataService.grantAutoCollectDuration(data, MonetizationConfig.AutoCollect12hDurationSeconds)
		if purchaseId ~= "" then
			MonetizationService.recordReceipt(data, purchaseId)
		end
		local savedOk = DataService.saveNowBlocking(player)
		if not savedOk then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		DataService.syncClient(player)
		local hrs = math.floor(newRem / 3600)
		local mins = math.floor((newRem % 3600) / 60)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "AutoCollectPass",
			itemId = "AutoCollect12h",
			displayName = string.format("⚡ 12-Hour Auto-Idle Boost Activated (%dh %02dm / 12h MAX)!", hrs, mins),
		})
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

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
			if receiptInfo.ProductId == MonetizationConfig.AutoCollect12hProductId and MonetizationConfig.AutoCollect12hProductId > 0 then
		local newRem = DataService.grantAutoCollectDuration(data, MonetizationConfig.AutoCollect12hDurationSeconds)
		if purchaseId ~= "" then
			MonetizationService.recordReceipt(data, purchaseId)
		end
		local savedOk = DataService.saveNowBlocking(player)
		if not savedOk then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		DataService.syncClient(player)
		local hrs = math.floor(newRem / 3600)
		local mins = math.floor((newRem % 3600) / 60)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "AutoCollectPass",
			itemId = "AutoCollect12h",
			displayName = string.format("⚡ 12-Hour Auto-Idle Boost Activated (%dh %02dm / 12h MAX)!", hrs, mins),
		})
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		data.lastVipCall = os.time()
		if purchaseId ~= "" then
			MonetizationService.recordReceipt(data, purchaseId)
		end
		local savedOk = DataService.saveNowBlocking(player)
		if not savedOk then
			if receiptInfo.ProductId == MonetizationConfig.AutoCollect12hProductId and MonetizationConfig.AutoCollect12hProductId > 0 then
		local newRem = DataService.grantAutoCollectDuration(data, MonetizationConfig.AutoCollect12hDurationSeconds)
		if purchaseId ~= "" then
			MonetizationService.recordReceipt(data, purchaseId)
		end
		local savedOk = DataService.saveNowBlocking(player)
		if not savedOk then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		DataService.syncClient(player)
		local hrs = math.floor(newRem / 3600)
		local mins = math.floor((newRem % 3600) / 60)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "AutoCollectPass",
			itemId = "AutoCollect12h",
			displayName = string.format("⚡ 12-Hour Auto-Idle Boost Activated (%dh %02dm / 12h MAX)!", hrs, mins),
		})
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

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

	if receiptInfo.ProductId == MonetizationConfig.AutoCollect12hProductId and MonetizationConfig.AutoCollect12hProductId > 0 then
		local newRem = DataService.grantAutoCollectDuration(data, MonetizationConfig.AutoCollect12hDurationSeconds)
		if purchaseId ~= "" then
			MonetizationService.recordReceipt(data, purchaseId)
		end
		local savedOk = DataService.saveNowBlocking(player)
		if not savedOk then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		DataService.syncClient(player)
		local hrs = math.floor(newRem / 3600)
		local mins = math.floor((newRem % 3600) / 60)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "AutoCollectPass",
			itemId = "AutoCollect12h",
			displayName = string.format("⚡ 12-Hour Auto-Idle Boost Activated (%dh %02dm / 12h MAX)!", hrs, mins),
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

	Net.get("RequestAutoCollect12hRobux").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "RequestAutoCollect12hRobux", 1.5) then
			return
		end
		MonetizationService.handleRequestAutoCollect12hRobux(player)
	end)

	Net.get("RequestDoubleCashPass").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "RequestDoubleCashPass", 1.5) then
			return
		end
		MonetizationService.handleRequestDoubleCashPass(player)
	end)

	Net.get("RequestDoubleXpPass").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "RequestDoubleXpPass", 1.5) then
			return
		end
		MonetizationService.handleRequestDoubleXpPass(player)
	end)

	MarketplaceService.ProcessReceipt = MonetizationService.processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		if not wasPurchased or passId <= 0 then
			return
		end
		if passId == MonetizationConfig.ExtraCounterGamePassId then
			DataService.setHasExtraCounterSlot(player, true)
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "GamePass",
				itemId = "ExtraCounterSlot",
				displayName = "★ Unlocked 4th Customer Counter Slot!",
			})
		elseif passId == MonetizationConfig.DoubleCashGamePassId then
			DataService.setHasDoubleCashPass(player, true)
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "GamePass",
				itemId = "DoubleCashPermanent",
				displayName = "💰 Unlocked Permanent 2× Cash Pass (∞)!",
			})
		elseif passId == MonetizationConfig.DoubleXpGamePassId then
			DataService.setHasDoubleXpPass(player, true)
			Net.get("UpgradeFeedback"):FireClient(player, {
				category = "GamePass",
				itemId = "DoubleXpPermanent",
				displayName = "★ Unlocked Permanent 2× EXP Pass (∞)!",
			})
		end
	end)

	DataService.onProfileLoaded(function(player)
		checkGamePassOwnership(player, MonetizationConfig.ExtraCounterGamePassId, DataService.setHasExtraCounterSlot)
		checkGamePassOwnership(player, MonetizationConfig.DoubleCashGamePassId, DataService.setHasDoubleCashPass)
		checkGamePassOwnership(player, MonetizationConfig.DoubleXpGamePassId, DataService.setHasDoubleXpPass)
	end)
end

function MonetizationService.Start() end

return MonetizationService
