--!strict

-- In-game achievements + optional Roblox BadgeService IDs (paste published BadgeIds when ready).

export type BadgeInfo = {
	id: string,
	title: string,
	subtitle: string,
	robloxBadgeId: number,
}

local List: { BadgeInfo } = {
	{
		id = "FishFood",
		title = "FISH FOOD!",
		subtitle = "Chomped by a harbor shark! Buy a boat at the Harbor Shop!",
		robloxBadgeId = 0, -- set to your published Roblox Badge ID to also award platform badge
	},
	{
		id = "FirstVoyage",
		title = "ISLAND EXPLORER!",
		subtitle = "Sailed across Shark Water and reached Coral Bay Island!",
		robloxBadgeId = 0,
	},
}

local ById: { [string]: BadgeInfo } = {}
for _, b in ipairs(List) do
	ById[b.id] = b
end

return {
	List = List,
	ById = ById,
}
