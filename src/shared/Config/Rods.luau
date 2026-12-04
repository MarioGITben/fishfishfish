--!strict

export type RodInfo = {
	id: string,
	displayName: string,
	price: number,
	luck: number,
	biteMin: number,
	biteMax: number,
	color: Color3,
	accentColor: Color3,
	length: number,
	order: number,
	indexRewardOnly: boolean?,
	description: string,
}

-- 5 distinct rods (doc checklist: "5 rods and 2 nets with distinct looks")
local List: { RodInfo } = {
	{
		id = "StarterRod",
		displayName = "Wooden Pier Rod",
		price = 0,
		luck = 1.0,
		biteMin = 2.0,
		biteMax = 4.0,
		color = Color3.fromRGB(206, 128, 62),
		accentColor = Color3.fromRGB(255, 222, 112),
		length = 5.5,
		order = 1,
		description = "Chunky starter brick rod ready for the pier.",
	},
	{
		id = "TealSpinner",
		displayName = "Teal Spinner Rod",
		price = 120,
		luck = 1.25,
		biteMin = 1.7,
		biteMax = 3.4,
		color = Color3.fromRGB(46, 198, 226),
		accentColor = Color3.fromRGB(255, 255, 255),
		length = 6.2,
		order = 2,
		description = "Light plastic rod with a faster bite rate.",
	},
	{
		id = "CoralStriker",
		displayName = "Coral Striker Rod",
		price = 420,
		luck = 1.55,
		biteMin = 1.5,
		biteMax = 3.0,
		color = Color3.fromRGB(255, 108, 166),
		accentColor = Color3.fromRGB(72, 232, 214),
		length = 6.8,
		order = 3,
		description = "Bright reef rod tuned for Rare and Epic fish.",
	},
	{
		id = "CaptainRod",
		displayName = "Harbor Captain Rod",
		price = 1250,
		luck = 1.95,
		biteMin = 1.2,
		biteMax = 2.5,
		color = Color3.fromRGB(44, 88, 178),
		accentColor = Color3.fromRGB(255, 206, 48),
		length = 7.4,
		order = 4,
		description = "Oversized navy-and-gold rod for big catches.",
	},
	{
		id = "GoldenBrickRod",
		displayName = "Golden Brick Rod",
		price = 3600,
		luck = 2.5,
		biteMin = 1.0,
		biteMax = 2.1,
		color = Color3.fromRGB(255, 196, 36),
		accentColor = Color3.fromRGB(255, 248, 174),
		length = 8.0,
		order = 5,
		description = "Legendary gleaming rod with maximum shop luck.",
	},
	{
		id = "PrismaticIndexRod",
		displayName = "Prismatic Index Rod",
		price = 0,
		luck = 2.85,
		biteMin = 0.85,
		biteMax = 1.85,
		color = Color3.fromRGB(255, 96, 206),
		accentColor = Color3.fromRGB(72, 238, 255),
		length = 8.4,
		order = 6,
		indexRewardOnly = true,
		description = "Exclusive Fish Index Master rod — cannot be bought with cash!",
	},
}

local ById: { [string]: RodInfo } = {}
for _, rod in ipairs(List) do
	ById[rod.id] = rod
end

return {
	List = List,
	ById = ById,
	MaxLuckCap = 3.0, -- Hard cap so Mythic stays exciting
}
