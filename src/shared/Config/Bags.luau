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
		description = "Holds 5 fish.",
	},
	{
		id = "CanvasSack",
		displayName = "Canvas Sack",
		price = 120,
		capacity = 12,
		order = 2,
		description = "Holds 12 fish. Great first upgrade!",
	},
	{
		id = "WoodenCrate",
		displayName = "Wooden Fish Crate",
		price = 650,
		capacity = 25,
		order = 3,
		description = "Holds 25 fish.",
	},
	{
		id = "CoolerBox",
		displayName = "Harbor Cooler Box",
		price = 2600,
		capacity = 50,
		order = 4,
		description = "Holds 50 fish.",
	},
	{
		id = "CargoContainer",
		displayName = "Brick Cargo Container",
		price = 9500,
		capacity = 100,
		order = 5,
		description = "Holds 100 fish.",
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
