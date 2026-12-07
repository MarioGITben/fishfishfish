--!strict

-- Server-authoritative Upgradable Harbor Storage Chest & Offshore Ghost Courier Boat Service:
-- • Starts unowned (Lv.0 Chest Pad on player's plot); players buy Lv.1 (40 cap) and upgrade up to Lv.4 (450 cap).
-- • Supports Deposit (single fish / "AllUnlocked"), Withdraw (single fish / "FillBag"), and 1-click Stock Stall from Chest.
-- • Offshore Ghost Courier Boat ("DeliverToChest") strictly unlocks ONLY when:
--     1. Player owns a Storage Chest (chestLevel >= 1)
--     2. Player's equipped boat is Tier 3+ (Captain's Trawler, Solar Flybridge Yacht, or Grand Harbor Schooner)
--     3. Player is actively exploring offshore (OnBoat / Coral Bay / Mythic Zone / outside Safe Harbor Basin)
-- • Broadcasts `ChestDelivered` to all clients so owner & co-op crewmates witness the Ghost Courier Skiff arrive & depart!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local BoatsConfig = require(Shared.Config.Boats)
local FishConfig = require(Shared.Config.Fish)
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local SharkService = require(script.Parent.SharkService)

local ChestService = {}

local lastDeliveryAtByPlayer: { [Player]: number } = {}
local onChestStockCallbacks: { (Player, number) -> () } = {}

function ChestService.onChestStock(cb: (Player, number) -> ())
	table.insert(onChestStockCallbacks, cb)
end

local function sendError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

-- Pure, unit-testable unlock check for Offshore Ghost Courier:
-- Strictly requires BOTH an owned Storage Chest (chestLevel >= 1) AND a Tier 3+ Boat (order >= 3)!
function ChestService.hasUnlockedCourier(data: DataService.PlayerData): (boolean, string?)
	local chestLvl = math.floor(tonumber(data.chestLevel) or 0)
	if chestLvl < 1 then
		return false, "Buy a Harbor Storage Chest on your plot first!"
	end
	local eqBoat = data.equippedBoat
	local boatInfo = if type(eqBoat) == "string" then BoatsConfig.ById[eqBoat] else nil
	local minOrder = HarborConfig.Chest.minCourierBoatOrder or 3
	if not boatInfo or (boatInfo.order or 0) < minOrder then
		return false, "Ghost Courier unlocks with a Tier 3+ Boat (Captain's Trawler or higher)!"
	end
	return true, nil
end

-- Pure, unit-testable deposit helper: moves 1 fish (by uid) or all unlocked fish from bagContents -> chestContents.
function ChestService.depositFromBag(data: DataService.PlayerData, uidOrMode: any): (number, string?)
	local cap = DataService.getChestCapacity(data)
	if cap <= 0 then
		return 0, "NotOwned"
	end
	if type(data.chestContents) ~= "table" then
		data.chestContents = {}
	end
	local free = math.max(0, cap - #data.chestContents)
	if free <= 0 then
		return 0, "ChestFull"
	end
	if #data.bagContents == 0 then
		return 0, "BagEmpty"
	end

	if uidOrMode == "AllUnlocked" then
		local moved = 0
		local sawLocked = false
		local idx = 1
		while idx <= #data.bagContents and moved < free do
			local f = data.bagContents[idx]
			if type(f) ~= "table" then
				table.remove(data.bagContents, idx)
			elseif f.locked == true then
				sawLocked = true
				idx += 1
			else
				table.remove(data.bagContents, idx)
				table.insert(data.chestContents, f)
				moved += 1
			end
		end
		if moved == 0 and sawLocked then
			return 0, "AllLocked"
		end
		return moved, nil
	end

	if type(uidOrMode) ~= "string" or uidOrMode == "" then
		return 0, "InvalidFish"
	end

	local foundIdx: number? = nil
	for i, f in ipairs(data.bagContents) do
		if type(f) == "table" and f.uid == uidOrMode then
			foundIdx = i
			break
		end
	end
	if not foundIdx then
		return 0, "NotFound"
	end

	local fish = table.remove(data.bagContents, foundIdx)
	if fish then
		table.insert(data.chestContents, fish)
		return 1, nil
	end
	return 0, "NotFound"
end

-- Pure, unit-testable withdraw helper: moves 1 fish (by uid) or fills Bag ("FillBag") from chestContents -> bagContents.
function ChestService.withdrawToBag(data: DataService.PlayerData, bagCap: number, uidOrMode: any): (number, string?)
	if type(data.chestContents) ~= "table" or #data.chestContents == 0 then
		return 0, "ChestEmpty"
	end
	local free = math.max(0, math.floor(bagCap) - #data.bagContents)
	if free <= 0 then
		return 0, "BagFull"
	end

	if uidOrMode == "FillBag" then
		local moved = 0
		while #data.chestContents > 0 and moved < free do
			local f = table.remove(data.chestContents, 1)
			if type(f) == "table" then
				table.insert(data.bagContents, f)
				DataService.autoFillHotbarSlot(data, f.uid)
				moved += 1
			end
		end
		return moved, nil
	end

	if type(uidOrMode) ~= "string" or uidOrMode == "" then
		return 0, "InvalidFish"
	end

	local foundIdx: number? = nil
	for i, f in ipairs(data.chestContents) do
		if type(f) == "table" and f.uid == uidOrMode then
			foundIdx = i
			break
		end
	end
	if not foundIdx then
		return 0, "NotFound"
	end

	local fish = table.remove(data.chestContents, foundIdx)
	if fish then
		table.insert(data.bagContents, fish)
		DataService.autoFillHotbarSlot(data, fish.uid)
		return 1, nil
	end
	return 0, "NotFound"
end

-- Pure, unit-testable Market Stall restock helper: moves unlocked fish directly from chestContents -> marketStock!
function ChestService.stockMarketFromChest(data: DataService.PlayerData): (number, string?)
	if (data.chestLevel or 0) < 1 or type(data.chestContents) ~= "table" or #data.chestContents == 0 then
		return 0, "ChestEmpty"
	end
	local stockCap = DataService.getMarketStockCapacity(data)
	local freeSlots = math.max(0, stockCap - #data.marketStock)
	if freeSlots <= 0 then
		return 0, "MarketFull"
	end

	local moved = 0
	local sawLocked = false
	local idx = 1
	while idx <= #data.chestContents and moved < freeSlots do
		local f = data.chestContents[idx]
		if type(f) ~= "table" then
			table.remove(data.chestContents, idx)
		elseif f.locked == true then
			sawLocked = true
			idx += 1
		else
			table.remove(data.chestContents, idx)
			table.insert(data.marketStock, f)
			moved += 1
		end
	end

	if moved == 0 and sawLocked then
		return 0, "AllLocked"
	end
	return moved, nil
end

local function isNearOwnChest(player: Player): boolean
	local plot = PlotService.getPlot(player)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not plot or not hrp then
		return false
	end
	local mc = plot:FindFirstChild("MarketCounter", true)
	if mc and mc:IsA("BasePart") then
		local chestPos = HarborConfig.Chest.getChestCFrame(mc.CFrame).Position
		return (hrp.Position - chestPos).Magnitude <= (HarborConfig.Chest.interactRange or 24)
	end
	return false
end

local function isPlayerExploringOffshore(player: Player): (boolean, Vector3?, CFrame?, number)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hrp then
		return false, nil, nil, 6.0
	end

	local onBoat = char:GetAttribute("OnBoat") == true
	local onIsland = DataService.isOnCoralBay(player) or DataService.isOnMythicZone(player)
	local outsideHarbor = not SharkService.isInSafeHarborBasin(hrp.Position)
	if not (onBoat or onIsland or outsideHarbor) then
		return false, hrp.Position, nil, 6.0
	end

	-- Locate the player's boat (or the boat they are currently riding) for Ghost Courier Skiff docking alignment!
	local boatCF: CFrame? = nil
	local boatHalfW = 6.0
	local boatsFolder = workspace:FindFirstChild("PlayerBoats")
	if boatsFolder then
		local ownBoat = boatsFolder:FindFirstChild("Boat_" .. tostring(player.UserId))
		local chosen: Model? = nil
		if ownBoat and ownBoat:IsA("Model") and ownBoat.PrimaryPart and (ownBoat.PrimaryPart.Position - hrp.Position).Magnitude <= 85 then
			chosen = ownBoat
		else
			local bestDist = 40
			for _, b in ipairs(boatsFolder:GetChildren()) do
				if b:IsA("Model") and b.PrimaryPart then
					local d = (b.PrimaryPart.Position - hrp.Position).Magnitude
					if d < bestDist then
						bestDist = d
						chosen = b
					end
				end
			end
		end
		if chosen and chosen.PrimaryPart then
			boatCF = chosen.PrimaryPart.CFrame
			boatHalfW = math.max(3.5, chosen.PrimaryPart.Size.X * 0.5)
		end
	end

	return true, hrp.Position, boatCF, boatHalfW
end

function ChestService.handleDeposit(player: Player, uidOrMode: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	if not isNearOwnChest(player) then
		sendError(player, "TooFarChest", "Walk to your plot's Storage Chest to deposit fish!")
		return
	end
	local moved, reason = ChestService.depositFromBag(data, uidOrMode)
	if moved <= 0 then
		if reason == "NotOwned" then
			sendError(player, "ChestNotOwned", "Buy the Storage Chest on your plot first!")
		elseif reason == "ChestFull" then
			sendError(player, "ChestFull", string.format("Storage Chest is FULL (%d/%d)! Upgrade it to hold more fish.", #data.chestContents, DataService.getChestCapacity(data)))
		elseif reason == "AllLocked" then
			sendError(player, "FishLocked", "All fish in your Bag are 🔒 Locked! Tap an individual fish to store it.")
		elseif reason == "BagEmpty" then
			sendError(player, "BagEmpty", "No fish in your Bag to store right now!")
		end
		return
	end

	DataService.syncClient(player)
	DataService.saveNow(player)
	local cap = DataService.getChestCapacity(data)
	local msg = if moved == 1 then string.format("📦 Stored 1 fish in your Chest (%d/%d)!", #data.chestContents, cap)
		else string.format("📦 Stored %d fish in your Chest (%d/%d)!", moved, #data.chestContents, cap)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Chest",
		itemId = "Deposit",
		displayName = msg,
	})
end

function ChestService.handleWithdraw(player: Player, uidOrMode: any)
	local data = DataService.get(player)
	if not data then
		return
	end
	if not isNearOwnChest(player) then
		sendError(player, "TooFarChest", "Walk to your plot's Storage Chest to take fish out!")
		return
	end
	local bagCap = DataService.getPlayerBagCapacity(player)
	local moved, reason = ChestService.withdrawToBag(data, bagCap, uidOrMode)
	if moved <= 0 then
		if reason == "BagFull" then
			sendError(player, "BagFull", string.format("Your Bag is FULL (%d/%d)! Stock fish or upgrade your Bag first.", #data.bagContents, bagCap))
		elseif reason == "ChestEmpty" then
			sendError(player, "ChestEmpty", "Your Storage Chest is empty!")
		end
		return
	end

	DataService.syncClient(player)
	DataService.saveNow(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Chest",
		itemId = "Withdraw",
		displayName = string.format("🎒 Took %d fish out of your Storage Chest!", moved),
	})
end

function ChestService.handleStockMarket(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local nearChest = isNearOwnChest(player)
	local nearMarket = PlotService.isNear(player, "MarketCounter", HarborConfig.Interaction.marketRange)
	if not nearChest and not nearMarket then
		sendError(player, "TooFarChest", "Stand near your Storage Chest or Market Stall to restock!")
		return
	end
	local moved, reason = ChestService.stockMarketFromChest(data)
	if moved <= 0 then
		if reason == "MarketFull" then
			local cap = DataService.getMarketStockCapacity(data)
			sendError(player, "MarketFull", string.format("Market Stall is FULL (%d/%d)! Upgrade your Stall for more slots.", #data.marketStock, cap))
		elseif reason == "AllLocked" then
			sendError(player, "FishLocked", "All fish in your Chest are 🔒 Locked!")
		elseif reason == "ChestEmpty" then
			sendError(player, "ChestEmpty", "No unlocked fish in your Storage Chest to stock!")
		end
		return
	end

	if not data.hasEverStocked then
		data.hasEverStocked = true
	end
	DataService.syncClient(player)
	DataService.saveNow(player)

	for _, cb in ipairs(onChestStockCallbacks) do
		task.spawn(cb, player, moved)
	end

	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Market",
		itemId = "StockFromChest",
		displayName = string.format("🏪 Stocked %d fish straight from your Storage Chest!", moved),
	})
end

function ChestService.handleUpgradeChest(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if not isNearOwnChest(player) then
		sendError(player, "TooFarChest", "Walk to your plot's Storage Chest pad to buy or upgrade!")
		return
	end

	local curLvl = math.clamp(math.floor(tonumber(data.chestLevel) or 0), 0, #HarborConfig.Chest.levels)
	local nextLvl = curLvl + 1
	local nextInfo = HarborConfig.Chest.levels[nextLvl]
	if not nextInfo then
		sendError(player, "AlreadyMaxed", "Your Storage Chest is already at MAX Tier (Abyssal Relic Vault)!")
		return
	end

	local lvlLock = Progression.describeLock("ChestUpgrade", nextLvl, data.level)
	if lvlLock then
		sendError(player, "LevelLocked", lvlLock .. "!")
		return
	end

	local price = nextInfo.price or 0
	local pearlCost = nextInfo.pearlCost or 0
	if data.money < price then
		sendError(player, "InsufficientCoins", string.format("Need %s to unlock %s!", Format.money(price), nextInfo.label))
		return
	end
	if pearlCost > 0 and (data.pearls or 0) < pearlCost then
		sendError(player, "NeedPearls", string.format("Need %d Pearls (you have %d)!", pearlCost, data.pearls or 0))
		return
	end

	if price > 0 then
		data.money -= price
	end
	if pearlCost > 0 then
		data.pearls -= pearlCost
	end
	data.chestLevel = nextLvl
	DataService.syncClient(player)
	DataService.saveNow(player)

	local actionVerb = if curLvl == 0 then "Unlocked" else "Upgraded to"
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Chest",
		itemId = "ChestLv" .. tostring(nextLvl),
		displayName = string.format("📦 %s %s (%d fish capacity)!", actionVerb, nextInfo.label, nextInfo.capacity),
	})
end

function ChestService.handleDeliverToChest(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end

	local unlocked, lockMsg = ChestService.hasUnlockedCourier(data)
	if not unlocked then
		sendError(player, "CourierLocked", lockMsg or "Ghost Courier requires a Storage Chest + Tier 3+ Boat!")
		return
	end

	local isOffshore, originPos, boatCF, boatHalfW = isPlayerExploringOffshore(player)
	if not isOffshore or not originPos then
		sendError(player, "MustBeOffshore", "The Ghost Courier only sails offshore! Deposit directly at your plot Chest while in Harbor.")
		return
	end

	local cdSec = HarborConfig.Chest.deliveryCooldownSeconds or 12
	local now = os.clock()
	local lastAt = lastDeliveryAtByPlayer[player] or 0
	if (now - lastAt) < cdSec then
		local waitRem = math.ceil(cdSec - (now - lastAt))
		sendError(player, "CourierCooldown", string.format("👻 Ghost Courier returning to Harbor... ready in %ds!", waitRem))
		return
	end

	local moved, reason = ChestService.depositFromBag(data, "AllUnlocked")
	if moved <= 0 then
		if reason == "ChestFull" then
			sendError(player, "ChestFull", string.format("Your Harbor Storage Chest is FULL (%d/%d)! Return home to stock or upgrade.", #data.chestContents, DataService.getChestCapacity(data)))
		elseif reason == "AllLocked" then
			sendError(player, "FishLocked", "All fish in your Bag are 🔒 Locked! Unlock them to ship via Ghost Courier.")
		else
			sendError(player, "BagEmpty", "Catch some fish first before calling the Ghost Courier!")
		end
		return
	end

	lastDeliveryAtByPlayer[player] = now
	DataService.syncClient(player)
	DataService.saveNow(player)

	local plotId = PlotService.getPlotId(player) or 0
	Net.get("ChestDelivered"):FireAllClients({
		ownerUserId = player.UserId,
		plotId = plotId,
		moved = moved,
		chestCount = #data.chestContents,
		chestCapacity = DataService.getChestCapacity(data),
		remainingInBag = #data.bagContents,
		cooldownSeconds = cdSec,
		originPos = originPos,
		boatCFrame = boatCF,
		boatHalfWidth = boatHalfW,
	})
end

function ChestService.Init()
	Net.get("ChestDeposit").OnServerEvent:Connect(function(player, uidOrMode)
		if not RateLimiter.allow(player, "ChestDeposit", 0.20) then
			return
		end
		ChestService.handleDeposit(player, uidOrMode)
	end)

	Net.get("ChestWithdraw").OnServerEvent:Connect(function(player, uidOrMode)
		if not RateLimiter.allow(player, "ChestWithdraw", 0.20) then
			return
		end
		ChestService.handleWithdraw(player, uidOrMode)
	end)

	Net.get("ChestStockMarket").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ChestStockMarket", 0.35) then
			return
		end
		ChestService.handleStockMarket(player)
	end)

	Net.get("UpgradeChest").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "UpgradeChest", 0.5) then
			return
		end
		ChestService.handleUpgradeChest(player)
	end)

	Net.get("DeliverToChest").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "DeliverToChest", 0.5) then
			return
		end
		ChestService.handleDeliverToChest(player)
	end)

	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastDeliveryAtByPlayer[player] = nil
	end)
end

function ChestService.Start() end

return ChestService
