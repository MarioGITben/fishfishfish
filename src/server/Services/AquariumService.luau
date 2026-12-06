--!strict

-- Server-authoritative Upgradable Fish Aquarium / Water Tank Service:
-- • Safely stores prized fish on your plot where they swim in 3D inside your glass Aquarium!
-- • Stored fish stay 100% counted in your Fish Index (InventoryService.countOwnedSpecies) and boost Market Stall earnings!
-- • Supports Deposit (single fish or "AllRare"), Withdraw, and 4-Tier Aquarium Upgrades.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local AquariumService = {}

local function sendError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

local function isNearOwnAquarium(player: Player): boolean
	local plot = PlotService.getPlot(player)
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not plot or not hrp then
		return false
	end
	local mc = plot:FindFirstChild("MarketCounter", true)
	if mc and mc:IsA("BasePart") then
		local data = DataService.get(player)
		local lvl = if data then (data.aquariumLevel or 1) else 1
		local tankPos = HarborConfig.Aquarium.getTankCFrame(mc.CFrame, lvl).Position
		return (hrp.Position - tankPos).Magnitude <= 32
	end
	return false
end

function AquariumService.deposit(player: Player, uidOrMode: any): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end
	if not isNearOwnAquarium(player) then
		sendError(player, "TooFarAquarium", "Walk to your Aquarium tank on the left side of your plot!")
		return false, "Too far from Aquarium"
	end

	local cap = DataService.getAquariumCapacity(data)
	local free = math.max(0, cap - #data.aquariumContents)
	if free <= 0 then
		sendError(player, "AquariumFull", string.format("Aquarium is FULL (%d/%d)! Upgrade your tank to hold more fish.", #data.aquariumContents, cap))
		return false, "Aquarium full"
	end

	if uidOrMode == "AllRare" then
		local moved = 0
		local idx = 1
		while idx <= #data.bagContents and moved < free do
			local f = data.bagContents[idx]
			if type(f) == "table" and RarityConfig.RareOrBetter[f.rarity] == true then
				table.remove(data.bagContents, idx)
				table.insert(data.aquariumContents, f)
				moved += 1
			else
				idx += 1
			end
		end
		if moved == 0 then
			sendError(player, "NoRareInBag", "No Rare+ fish in your Bag to place in the Aquarium!")
			return false, "No rare fish"
		end
		DataService.syncClient(player)
		local bonusPct = math.floor(DataService.getAquariumMarketBonus(data) * 100 + 0.5)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Aquarium",
			itemId = "Deposit",
			displayName = string.format("🐠 Placed %d Rare+ fish in your Aquarium! (+%d%% Market Bonus)", moved, bonusPct),
		})
		return true, nil
	end

	if type(uidOrMode) ~= "string" or uidOrMode == "" then
		return false, "Invalid fish"
	end

	local foundIdx: number? = nil
	for i, f in ipairs(data.bagContents) do
		if type(f) == "table" and f.uid == uidOrMode then
			foundIdx = i
			break
		end
	end
	if not foundIdx then
		sendError(player, "NotFound", "That fish is no longer in your Bag!")
		return false, "Fish not found"
	end

	local fish = table.remove(data.bagContents, foundIdx)
	if fish then
		table.insert(data.aquariumContents, fish)
		DataService.syncClient(player)
		DataService.saveNow(player)
		local fInfo = FishConfig.ById[fish.fishId]
		local name = if fInfo then fInfo.displayName else fish.fishId
		local bonusPct = math.floor(DataService.getAquariumMarketBonus(data) * 100 + 0.5)
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Aquarium",
			itemId = "Deposit",
			displayName = string.format("🐠 Placed %s in your Aquarium! (+%d%% Market Bonus)", name, bonusPct),
		})
		return true, nil
	end
	return false, "Failed to move fish"
end

function AquariumService.withdraw(player: Player, fishUid: any): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end
	if not isNearOwnAquarium(player) then
		sendError(player, "TooFarAquarium", "Walk to your Aquarium tank to take fish out!")
		return false, "Too far from Aquarium"
	end
	if type(fishUid) ~= "string" or fishUid == "" then
		return false, "Invalid fish"
	end

	local bagCap = DataService.getPlayerBagCapacity(player)
	if #data.bagContents >= bagCap then
		sendError(player, "BagFull", string.format("Your Bag is FULL (%d/%d)! Stock fish or upgrade your Bag first.", #data.bagContents, bagCap))
		return false, "Bag full"
	end

	local foundIdx: number? = nil
	for i, f in ipairs(data.aquariumContents) do
		if type(f) == "table" and f.uid == fishUid then
			foundIdx = i
			break
		end
	end
	if not foundIdx then
		sendError(player, "NotFound", "That fish is no longer in your Aquarium!")
		return false, "Not found"
	end

	local fish = table.remove(data.aquariumContents, foundIdx)
	if fish then
		table.insert(data.bagContents, fish)
		DataService.syncClient(player)
		DataService.saveNow(player)
		local fInfo = FishConfig.ById[fish.fishId]
		local name = if fInfo then fInfo.displayName else fish.fishId
		Net.get("UpgradeFeedback"):FireClient(player, {
			category = "Aquarium",
			itemId = "Withdraw",
			displayName = string.format("🎒 Moved %s back into your Bag!", name),
		})
		return true, nil
	end
	return false, "Withdraw failed"
end

function AquariumService.upgrade(player: Player): (boolean, string?)
	local data = DataService.get(player)
	if not data then
		return false, "Profile not loaded"
	end
	if not isNearOwnAquarium(player) then
		sendError(player, "TooFarAquarium", "Walk to your Aquarium tank to upgrade it!")
		return false, "Too far from Aquarium"
	end

	local nextLvlIdx = (data.aquariumLevel or 1) + 1
	local nextLvl = HarborConfig.Aquarium.levels[nextLvlIdx]
	if not nextLvl then
		sendError(player, "MaxAquarium", "Your Aquarium is already MAX level (Royal Oceanarium)!")
		return false, "Max level"
	end

	local lockMsg = Progression.describeLock("Aquarium", nextLvlIdx, data.level)
	if lockMsg then
		sendError(player, "LevelLocked", lockMsg .. "!")
		return false, lockMsg
	end

	if data.money < nextLvl.price then
		local short = math.max(1, math.floor(nextLvl.price - data.money))
		sendError(
			player,
			"InsufficientCoins",
			string.format("Need %s to upgrade to %s (%s more)!", Format.money(nextLvl.price), nextLvl.label, Format.money(short))
		)
		return false, "Not enough coins"
	end

	if not DataService.spendMoney(player, nextLvl.price) then
		return false, "Spend failed"
	end

	data.aquariumLevel = nextLvl.level
	DataService.syncClient(player)
	DataService.saveNow(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Aquarium",
		itemId = "Lv" .. tostring(nextLvl.level),
		displayName = string.format("🐠 Upgraded to %s (Holds %d fish • Up to +%d%% Market Bonus)!", nextLvl.label, nextLvl.capacity, math.floor(nextLvl.maxBonus * 100 + 0.5)),
	})
	return true, nil
end

function AquariumService.Init()
	Net.get("AquariumDeposit").OnServerEvent:Connect(function(player, uidOrMode)
		if not RateLimiter.allow(player, "AquariumDeposit", 0.2) then
			return
		end
		AquariumService.deposit(player, uidOrMode)
	end)

	Net.get("AquariumWithdraw").OnServerEvent:Connect(function(player, fishUid)
		if not RateLimiter.allow(player, "AquariumWithdraw", 0.2) then
			return
		end
		AquariumService.withdraw(player, fishUid)
	end)

	Net.get("UpgradeAquarium").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "UpgradeAquarium", 0.4) then
			return
		end
		AquariumService.upgrade(player)
	end)
end

function AquariumService.Start() end

return AquariumService
