--!strict

export type QuestStep = {
	id: string,
	prompt: string,
	target: number,
	arrowTarget: string, -- "Plot:<PartName>" resolves inside player's own harbor plot
	rewardMoney: number,
}

-- Guided first-3-minutes quest (adapted for per-player Harbor Plots & NPC Market):
-- Catch 3 fish -> Stock your Market -> Buy Bag Upgrade -> Buy Spring Auto Rod.
local Steps: { QuestStep } = {
	{
		id = "Catch3",
		prompt = "Walk to your pier and catch 3 fish!",
		target = 3,
		arrowTarget = "Plot:PlotWater",
		rewardMoney = 15,
	},
	{
		id = "Stock",
		prompt = "Stock your fish at YOUR Market Stall!",
		target = 1,
		arrowTarget = "Plot:MarketCounter",
		rewardMoney = 20,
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
		prompt = "Buy a Spring Auto Rod in the Shop!",
		target = 1,
		arrowTarget = "ShopStall",
		rewardMoney = 50,
	},
}

return {
	Steps = Steps,
	CompletedStepIndex = #Steps + 1,
}
