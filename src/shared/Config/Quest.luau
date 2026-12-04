--!strict

export type QuestStep = {
	id: string,
	prompt: string,
	target: number,
	arrowTarget: string, -- "Plot:<PartName>" resolves inside player's own harbor plot
	rewardMoney: number,
}

-- Guided first-3-minutes quest (adapted for 2x4 Harbor Boulevard, Physical Harbor Shop & On-Plot Radius Upgrades):
-- Catch 3 fish -> Stock your Market -> Visit Harbor Shop for Bag Upgrade -> Step on Rod Spot for Spring Auto Rod.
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
		prompt = "Walk to the Harbor Shop & buy a Bag Upgrade!",
		target = 1,
		arrowTarget = "ShopStall",
		rewardMoney = 25,
	},
	{
		id = "BuyAutoRod",
		prompt = "Step on your orange Rod Spot to plant an Auto Rod!",
		target = 1,
		arrowTarget = "Plot:RodSpot1",
		rewardMoney = 50,
	},
}

return {
	Steps = Steps,
	CompletedStepIndex = #Steps + 1,
}
