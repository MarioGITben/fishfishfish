--!strict

-- Server-Authoritative Trading Island Hidden Beggar ("Old Tideo") & Secret Shop Service:
-- • Places a lightweight authoritative world anchor at TradingBeggarConfig.Position
-- • Validates Pearl donations (rate limit, proximity <= 18 studs, not driving boat, atomic Pearl spend)
-- • Unlocks Old Tideo's Secret Shop once tradingBeggarPearls >= RequiredPearls (15)
-- • Strictly gates purchasing AquaRod behind tradingBeggarUnlocked == true + proximity + Cash check

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local TradingBeggarConfig = require(Shared.Config.TradingBeggar)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)
local RodToolService = require(script.Parent.RodToolService)

local TradingBeggarService = {}

local anchorPart: BasePart? = nil

local function sendError(player: Player, code: string, message: string)
	Net.get("ActionError"):FireClient(player, {
		code = code,
		message = message,
	})
end

local function isDrivingBoat(player: Player): boolean
	local char = player.Character
	if not char then
		return false
	end
	if char:GetAttribute("DrivingBoat") == true then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsA("VehicleSeat")
end

local function isNearBeggar(player: Player): boolean
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return false
	end
	local refPos = if anchorPart and anchorPart.Parent then anchorPart.Position else TradingBeggarConfig.Position
	return (hrp.Position - refPos).Magnitude <= TradingBeggarConfig.InteractionRange
end

-- Pure testable donation evaluator
function TradingBeggarService.evaluateDonation(
	curPearlsGiven: number,
	alreadyUnlocked: boolean,
	playerPearls: number,
	requestedAmount: number
): (boolean, number, string?)
	local reqTotal = TradingBeggarConfig.RequiredPearls
	local given = math.clamp(math.floor(tonumber(curPearlsGiven) or 0), 0, reqTotal)
	if alreadyUnlocked or given >= reqTotal then
		return false, 0, "Old Tideo already trusts you — open his Secret Shop!"
	end
	local remaining = math.max(0, reqTotal - given)
	local req = math.floor(tonumber(requestedAmount) or 1)
	if req < 1 then
		req = 1
	end
	local want = math.min(req, remaining)
	local ownedPearls = math.max(0, math.floor(tonumber(playerPearls) or 0))
	if ownedPearls < 1 then
		return false, 0, "You don't have any Pearls to offer!"
	end
	local actual = math.min(want, ownedPearls)
	return true, actual, nil
end

-- Pure testable secret shop purchase evaluator
function TradingBeggarService.evaluatePurchase(
	unlocked: boolean,
	itemId: any,
	alreadyOwned: boolean,
	playerMoney: number,
	price: number
): (boolean, string?)
	if not unlocked then
		return false, string.format("Offer %d Pearls to Old Tideo first to unlock his Secret Shop!", TradingBeggarConfig.RequiredPearls)
	end
	if itemId ~= TradingBeggarConfig.ExclusiveRodId then
		return false, "Unknown secret shop item!"
	end
	if alreadyOwned then
		return false, "You already own the Aqua Tide Rod!"
	end
	if playerMoney < price then
		local short = math.max(1, math.floor(price - playerMoney))
		return false, string.format("Not enough coins! Need %s (%s more).", Format.money(price), Format.money(short))
	end
	return true, nil
end

local function ensureWorldAnchor()
	local existing = workspace:FindFirstChild("TradingBeggarAnchor")
	if existing then
		existing:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "TradingBeggarAnchor"
	model:SetAttribute("NpcId", TradingBeggarConfig.NpcId)

	local part = Instance.new("Part")
	part.Name = "AnchorPart"
	part.Size = Vector3.new(2, 2, 2)
	part.CFrame = CFrame.new(TradingBeggarConfig.Position + Vector3.new(0, 1.0, 0))
		* CFrame.Angles(0, math.rad(TradingBeggarConfig.YawDeg), 0)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = model

	model.PrimaryPart = part
	model.Parent = workspace
	anchorPart = part
end

function TradingBeggarService.handleDonate(player: Player, amountRaw: any)
	if not RateLimiter.allow(player, "DonateTradingBeggar", 0.45) then
		return
	end
	if isDrivingBoat(player) then
		sendError(player, "InBoat", "Step off your boat to speak with Old Tideo!")
		return
	end
	if not isNearBeggar(player) then
		sendError(player, "TooFarBeggar", "Walk closer to Old Tideo behind the Custom House!")
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end

	local reqAmount = math.floor(tonumber(amountRaw) or 1)
	local ok, actual, errMsg = TradingBeggarService.evaluateDonation(
		data.tradingBeggarPearls or 0,
		data.tradingBeggarUnlocked == true,
		data.pearls or 0,
		reqAmount
	)
	if not ok or actual <= 0 then
		sendError(player, "BeggarDonateDenied", errMsg or "Cannot offer Pearls right now.")
		return
	end

	if not DataService.spendPearls(player, actual) then
		sendError(player, "InsufficientPearls", "You don't have enough Pearls!")
		return
	end

	local reqTotal = TradingBeggarConfig.RequiredPearls
	local newTotal = math.min(reqTotal, (data.tradingBeggarPearls or 0) + actual)
	data.tradingBeggarPearls = newTotal
	local justUnlocked = (newTotal >= reqTotal) and (data.tradingBeggarUnlocked ~= true)
	if newTotal >= reqTotal then
		data.tradingBeggarUnlocked = true
	end

	DataService.syncClient(player)
	DataService.saveNow(player)

	Net.get("TradingBeggarFeedback"):FireClient(player, {
		kind = if justUnlocked then "Unlocked" else "Donated",
		pearlsGiven = actual,
		totalPearls = newTotal,
		requiredPearls = reqTotal,
		unlocked = data.tradingBeggarUnlocked == true,
	})
end

function TradingBeggarService.handleBuy(player: Player, itemId: any)
	if not RateLimiter.allow(player, "BuyTradingBeggarItem", 0.5) then
		return
	end
	if isDrivingBoat(player) then
		sendError(player, "InBoat", "Step off your boat to buy from Old Tideo!")
		return
	end
	if not isNearBeggar(player) then
		sendError(player, "TooFarBeggar", "Walk to Old Tideo on Trading Island to open his Secret Shop!")
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end

	local rod = RodsConfig.ById[TradingBeggarConfig.ExclusiveRodId]
	if not rod then
		sendError(player, "MissingRod", "Aqua Tide Rod config missing!")
		return
	end

	local unlocked = TradingBeggarConfig.isUnlocked(data.tradingBeggarPearls or 0, data.tradingBeggarUnlocked)
	local alreadyOwned = type(data.rods) == "table" and data.rods[rod.id] == true
	local ok, errMsg = TradingBeggarService.evaluatePurchase(unlocked, itemId, alreadyOwned, data.money or 0, rod.price)
	if not ok then
		sendError(player, "BeggarBuyDenied", errMsg or "Cannot buy this item!")
		return
	end

	if not DataService.spendMoney(player, rod.price) then
		sendError(player, "InsufficientCoins", string.format("Not enough coins! Need %s.", Format.money(rod.price)))
		return
	end

	data.rods[rod.id] = true
	if type(data.rodLevels) ~= "table" then
		data.rodLevels = {}
	end
	data.rodLevels[rod.id] = math.max(1, tonumber(data.rodLevels[rod.id]) or 1)
	data.equippedRod = rod.id

	RodToolService.giveEquippedRod(player, true)
	DataService.syncClient(player)
	DataService.saveNow(player)

	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "Rod",
		itemId = rod.id,
		displayName = rod.displayName .. " (Trading Island Secret!)",
	})
	Net.get("TradingBeggarFeedback"):FireClient(player, {
		kind = "Purchased",
		pearlsGiven = 0,
		totalPearls = data.tradingBeggarPearls or TradingBeggarConfig.RequiredPearls,
		requiredPearls = TradingBeggarConfig.RequiredPearls,
		unlocked = true,
		itemId = rod.id,
	})
end

function TradingBeggarService.Init()
	ensureWorldAnchor()

	Net.get("DonateTradingBeggar").OnServerEvent:Connect(function(player, amountRaw)
		TradingBeggarService.handleDonate(player, amountRaw)
	end)

	Net.get("BuyTradingBeggarItem").OnServerEvent:Connect(function(player, itemId)
		TradingBeggarService.handleBuy(player, itemId)
	end)
end

return TradingBeggarService
