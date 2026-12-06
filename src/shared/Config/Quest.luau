--!strict

export type QuestStep = {
	id: string,
	title: string,
	prompt: string,
	target: number,
	arrowTarget: string, -- "Plot:<PartName>" resolves inside player's own harbor plot
	uiArrowTarget: string?, -- Optional 2D UI tab/button arrow key
	rewardMoney: number,
	rewardXp: number,
	rewardPearls: number?,
}

export type RepeatableMission = {
	id: string,
	title: string,
	prompt: string,
	target: number,
	rewardMoney: number,
	rewardXp: number,
	rewardPearls: number,
}

-- Strict sequential 5-step starter tutorial:
-- Catch 5 Fish -> Stock at Market Stall -> Collect Cash -> Upgrade Bag at Harbor Shop -> Plant Auto Rod #1!
local Steps: { QuestStep } = {
	{
		id = "Catch5",
		title = "Catch 5 Fish",
		prompt = "Walk to your pier, face the water & catch 5 fish!",
		target = 5,
		arrowTarget = "Plot:PlotWater",
		rewardMoney = 25,
		rewardXp = 20,
	},
	{
		id = "StockFish",
		title = "Stock Your Stall",
		prompt = "Walk to your Market Stall & stock your fish!",
		target = 1,
		arrowTarget = "Plot:MarketCounter",
		rewardMoney = 30,
		rewardXp = 25,
	},
	{
		id = "CollectCash",
		title = "Collect Register Cash",
		prompt = "Wait for a customer & collect cash from your Cash Register!",
		target = 1,
		arrowTarget = "Plot:CashRegister",
		rewardMoney = 35,
		rewardXp = 30,
	},
	{
		id = "BuyBag",
		title = "Upgrade Your Bag",
		prompt = "Walk to your plot's Harbor Quartermaster NPC & buy Canvas Sack ($200)!",
		target = 1,
		arrowTarget = "Plot:BagMerchant",
		uiArrowTarget = "ShopTab_Bags",
		rewardMoney = 50,
		rewardXp = 40,
	},
	{
		id = "BuyAutoRod",
		title = "Plant Auto Rod #1",
		prompt = "Step on your orange Rod Spot & plant Spring Auto Rod #1!",
		target = 1,
		arrowTarget = "Plot:RodSpot1",
		rewardMoney = 100,
		rewardXp = 75,
		rewardPearls = 1,
	},
}

-- Ongoing repeatable Harbor Missions inside the Missions tab (claimable anytime once filled!)
local RepeatableMissions: { RepeatableMission } = {
	{
		id = "Catch10",
		title = "Harbor Angler",
		prompt = "Catch 10 fish with your rod",
		target = 10,
		rewardMoney = 120,
		rewardXp = 45,
		rewardPearls = 0,
	},
	{
		id = "Sell10",
		title = "Market Mogul",
		prompt = "Sell 10 fish to harbor customers",
		target = 10,
		rewardMoney = 180,
		rewardXp = 65,
		rewardPearls = 1,
	},
	{
		id = "CatchRare",
		title = "Rare Hunter",
		prompt = "Catch a Rare or better fish",
		target = 1,
		rewardMoney = 220,
		rewardXp = 80,
		rewardPearls = 1,
	},
}

local RepeatableById: { [string]: RepeatableMission } = {}
for _, m in ipairs(RepeatableMissions) do
	RepeatableById[m.id] = m
end

-- Pure sequential tutorial gate helper (shared by server MarketService/ShopService & client UI):
-- Guarantees players complete each step in order before jumping ahead!
local function checkActionGate(
	questStep: number,
	questProgress: number,
	action: "Stock" | "CollectCash" | "BuyShop" | "BuyAutoRod"
): (boolean, string?)
	local stepIdx = math.floor(tonumber(questStep) or 1)
	if stepIdx > #Steps then
		return true, nil
	end

	local cur = Steps[stepIdx]
	local prog = math.floor(tonumber(questProgress) or 0)

	if stepIdx == 1 then
		-- Must catch 5 fish before stocking, cashing out, shopping, or planting Auto Rods
		return false, string.format("Tutorial Step 1: Catch 5 fish first! (%d/%d)", math.min(prog, cur.target), cur.target)
	elseif stepIdx == 2 then
		if action == "Stock" then
			return true, nil
		end
		return false, "Tutorial Step 2: Stock your fish at your Market Stall first!"
	elseif stepIdx == 3 then
		if action == "Stock" or action == "CollectCash" then
			return true, nil
		end
		return false, "Tutorial Step 3: Collect cash from your Cash Register first!"
	elseif stepIdx == 4 then
		if action == "Stock" or action == "CollectCash" or action == "BuyShop" then
			return true, nil
		end
		return false, "Tutorial Step 4: Buy a Bag Upgrade at the Harbor Shop first!"
	end

	-- Step 5 unlocks everything (including planting Auto Rod #1)
	return true, nil
end

return {
	Steps = Steps,
	CompletedStepIndex = #Steps + 1,
	RepeatableMissions = RepeatableMissions,
	RepeatableById = RepeatableById,
	checkActionGate = checkActionGate,
}
