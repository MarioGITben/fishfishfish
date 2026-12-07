--!strict

export type BagInfo = {
	id: string,
	displayName: string,
	price: number,
	capacity: number,
	order: number,
	description: string,
}

local List: { BagInfo } = {
	{
		id = "PocketBucket",
		displayName = "Pocket Bucket",
		price = 0,
		capacity = 5,
		order = 1,
		description = "Adds capacity to your inventory (holds 5 fish).",
	},
	{
		id = "CanvasSack",
		displayName = "Canvas Sack",
		price = 200,
		capacity = 12,
		order = 2,
		description = "Adds capacity to your inventory (holds 12 fish). Great first upgrade!",
	},
	{
		id = "WoodenCrate",
		displayName = "Wooden Fish Crate",
		price = 2200,
		capacity = 25,
		order = 3,
		description = "Adds capacity to your inventory (holds 25 fish).",
	},
	{
		id = "CoolerBox",
		displayName = "Harbor Cooler Box",
		price = 12000,
		capacity = 50,
		order = 4,
		description = "Adds capacity to your inventory (holds 50 fish).",
	},
	{
		id = "CargoContainer",
		displayName = "Brick Cargo Container",
		price = 90000,
		capacity = 100,
		order = 5,
		description = "Adds capacity to your inventory (holds 100 fish).",
	},
}

local ById: { [string]: BagInfo } = {}
for _, bag in ipairs(List) do
	ById[bag.id] = bag
end

return {
	List = List,
	ById = ById,
}
