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
local List: { NetInfo } = {
	{
		id = "SmallPierNet",
		displayName = "Small Pier Net",
		price = 220,
		intervalSeconds = 12,
		catchesPerHaul = 1,
		commonOnly = true,
		color = Color3.fromRGB(236, 148, 62),
		accentColor = Color3.fromRGB(255, 224, 96),
		order = 1,
		description = "Scoops 1 Common fish every 12s automatically.",
	},
	{
		id = "HarborTrawlNet",
		displayName = "Harbor Trawl Net",
		price = 950,
		intervalSeconds = 10,
		catchesPerHaul = 2,
		commonOnly = true,
		color = Color3.fromRGB(48, 196, 214),
		accentColor = Color3.fromRGB(255, 212, 48),
		order = 2,
		description = "Hauls 2 Common fish every 10s automatically.",
	},
}

local ById: { [string]: NetInfo } = {}
for _, net in ipairs(List) do
	ById[net.id] = net
end

-- Auto Rod + Offline Cap Upgrades (doc §1 & §5)
local AutoRod = {
	id = "AutoRod",
	displayName = "Auto Rod",
	price = 75,
	intervalSeconds = 8,
	offlineValuePerMinute = 22,
	description = "Casts and reels on its own every 8s (can complete Bounties!).",
}

local OfflineCapUpgrades = {
	{ hours = 2, price = 0, label = "2 Hours (Base)" },
	{ hours = 3, price = 300, label = "3 Hours Cap" },
	{ hours = 4, price = 900, label = "4 Hours Max Cap" },
}

return {
	List = List,
	ById = ById,
	AutoRod = AutoRod,
	OfflineCapUpgrades = OfflineCapUpgrades,
}
