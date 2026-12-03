--!strict

export type QuestStep = {
	id: string,
	prompt: string,
	target: number,
	arrowTarget: string, -- Workspace target name or UI target hint
	rewardMoney: number,
}

-- Exact 4 guided quest steps from Part 1 §1:
-- "Catch 3 fish, Sell, Buy Bag Upgrade, Buy Auto Rod. No walls of text. Use one-line prompts and arrows."
local Steps: { QuestStep } = {
	{
		id = "Catch3",
		prompt = "Walk to the water and catch 3 fish!",
		target = 3,
		arrowTarget = "ShallowDockWater",
		rewardMoney = 15,
	},
	{
		id = "Sell",
		prompt = "Sell your fish at the Market Stall!",
		target = 1,
		arrowTarget = "MarketStall",
		rewardMoney = 15,
	},
	{
		id = "BuyBag",
		prompt = "Open Shop and buy a Bag Upgrade!",
		target = 1,
		arrowTarget = "ShopStall",
		rewardMoney = 25,
	},
	{
		id = "BuyAutoRod",
		prompt = "Buy the Auto Rod in the Shop!",
		target = 1,
		arrowTarget = "ShopStall",
		rewardMoney = 50,
	},
}

return {
	Steps = Steps,
	CompletedStepIndex = #Steps + 1,
}
