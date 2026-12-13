--!strict

export type MutationInfo = {
	id: string,
	displayName: string,
	chance: number,
	multiplier: number,
	eventOnly: boolean?,
	scale: number?,
	color: Color3,
	rainbow: boolean?,
}

-- Rolled rarest-first; at most one mutation per fish.
-- Chances and value bonuses match the design plan table exactly.
local List: { MutationInfo } = {
	{
		id = "Glitched",
		displayName = "Glitched",
		chance = 0.0005, -- 0.05%
		multiplier = 25,
		eventOnly = true,
		color = Color3.fromRGB(0, 255, 224),
	},
	{
		id = "Rainbow",
		displayName = "Rainbow",
		chance = 0.003, -- 0.3%
		multiplier = 12,
		rainbow = true,
		color = Color3.fromRGB(255, 110, 220),
	},
	{
		id = "Giant",
		displayName = "Giant",
		chance = 0.01, -- 1%
		multiplier = 7,
		scale = 2.0,
		color = Color3.fromRGB(255, 138, 48),
	},
	{
		id = "Golden",
		displayName = "Golden",
		chance = 0.02, -- 2%
		multiplier = 4.5,
		color = Color3.fromRGB(255, 214, 46),
	},
	{
		id = "Shiny",
		displayName = "Shiny",
		chance = 0.05, -- 5%
		multiplier = 2.5,
		color = Color3.fromRGB(230, 248, 255),
	},
}

local ById: { [string]: MutationInfo } = {}
for _, mutation in ipairs(List) do
	ById[mutation.id] = mutation
end

return {
	List = List,
	ById = ById,
}
