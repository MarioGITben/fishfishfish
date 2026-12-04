--!strict

-- Consumable Bait packs sold at the physical Harbor Shop (early looping money sink).
-- 1 unit is consumed per manual rod cast while equipped.

export type BaitInfo = {
	id: string,
	displayName: string,
	packPrice: number,
	packQuantity: number,
	luckBonus: number,
	mutationMultiplier: number,
	pearlChanceBonus: number,
	color: Color3,
	order: number,
	description: string,
}

local List: { BaitInfo } = {
	{
		id = "PierWorms",
		displayName = "Pier Worms (x10)",
		packPrice = 90,
		packQuantity = 10,
		luckBonus = 0.25,
		mutationMultiplier = 1.15,
		pearlChanceBonus = 0,
		color = Color3.fromRGB(238, 128, 108),
		order = 1,
		description = "+0.25 Luck & +15% Mutation odds for 10 casts.",
	},
	{
		id = "GlowingShrimp",
		displayName = "Glowing Shrimp (x10)",
		packPrice = 320,
		packQuantity = 10,
		luckBonus = 0.60,
		mutationMultiplier = 1.50,
		pearlChanceBonus = 0.05,
		color = Color3.fromRGB(72, 232, 214),
		order = 2,
		description = "+0.60 Luck, 1.5x Mutation & +5% Pearl drop for 10 casts.",
	},
	{
		id = "GoldenLure",
		displayName = "Golden Lure (x10)",
		packPrice = 1100,
		packQuantity = 10,
		luckBonus = 1.10,
		mutationMultiplier = 2.10,
		pearlChanceBonus = 0.15,
		color = Color3.fromRGB(255, 206, 42),
		order = 3,
		description = "+1.10 Luck, 2.1x Mutation & +15% Pearl drop for 10 casts!",
	},
}

local ById: { [string]: BaitInfo } = {}
for _, b in ipairs(List) do
	ById[b.id] = b
end

return {
	List = List,
	ById = ById,
}
