--!strict

export type NetInfo = {
	id: string,
	displayName: string,
	price: number,
	intervalSeconds: number,
	catchesPerHaul: number,
	commonOnly: boolean,
	color: Color3,
	accentColor: Color3,
	order: number,
	description: string,
}

-- 2 distinct nets (doc checklist & §5: "keep the 'nets give common fish only' rule")
-- Nets drop their Common catches into your Harbor Bucket.
local List: { NetInfo } = {
	{
		id = "SmallPierNet",
		displayName = "Small Pier Net",
		price = 700,
		intervalSeconds = 12,
		catchesPerHaul = 1,
		commonOnly = true,
		color = Color3.fromRGB(236, 148, 62),
		accentColor = Color3.fromRGB(255, 224, 96),
		order = 1,
		description = "Scoops 1 Common fish every 12s into your Bucket.",
	},
	{
		id = "HarborTrawlNet",
		displayName = "Harbor Trawl Net",
		price = 3800,
		intervalSeconds = 10,
		catchesPerHaul = 2,
		commonOnly = true,
		color = Color3.fromRGB(48, 196, 214),
		accentColor = Color3.fromRGB(255, 212, 48),
		order = 2,
		description = "Hauls 2 Common fish every 10s into your Bucket.",
	},
}

local ById: { [string]: NetInfo } = {}
for _, net in ipairs(List) do
	ById[net.id] = net
end

local OfflineCapUpgrades = {
	{ hours = 2, price = 0, label = "2 Hours (Base)" },
	{ hours = 3, price = 900, label = "3 Hours Cap" },
	{ hours = 4, price = 3000, label = "4 Hours Max Cap" },
}

return {
	List = List,
	ById = ById,
	OfflineCapUpgrades = OfflineCapUpgrades,
}
