--!strict

-- Centralized Registry of Navigable Merchants, Plot Stations & Story NPCs for the 3D Wayfinder.

export type WaypointCategory = "Merchant" | "Plot" | "HarborNpc" | "MessinaNpc"

export type WaypointSpec = {
	id: string,
	displayName: string,
	subtitle: string,
	category: WaypointCategory,
	targetName: string,
	icon3D: string,
	color: Color3,
	minLevel: number,
	fallbackPos: Vector3,
}

local Waypoints = {}

local List: { WaypointSpec } = {
	-- Merchants & Plot Stations
	{
		id = "HarborShop",
		displayName = "Harbor Shop",
		subtitle = "Rods, Boats, Nets & Offline Cap",
		category = "Merchant",
		targetName = "ShopStall",
		icon3D = "Rods",
		color = Color3.fromRGB(62, 214, 128),
		minLevel = 0,
		fallbackPos = Vector3.new(44, 4, -22),
	},
	{
		id = "Quartermaster",
		displayName = "Harbor Quartermaster",
		subtitle = "Bags, Luck Potions & Auto-Idle Passes",
		category = "Merchant",
		targetName = "Plot:BagMerchant",
		icon3D = "Bag",
		color = Color3.fromRGB(246, 200, 74),
		minLevel = 0,
		fallbackPos = Vector3.new(-80, 4, 0),
	},
	{
		id = "MarketStall",
		displayName = "Your Market Stall",
		subtitle = "Stock Fish & Collect Customer Cash",
		category = "Plot",
		targetName = "Plot:MarketCounter",
		icon3D = "CashStack",
		color = Color3.fromRGB(82, 224, 255),
		minLevel = 0,
		fallbackPos = Vector3.new(-80, 4, 0),
	},
	{
		id = "BoatBerth",
		displayName = "Your Boat Berth",
		subtitle = "Board & Sail Your Fleet",
		category = "Plot",
		targetName = "Plot:BoatBerth",
		icon3D = "Boat",
		color = Color3.fromRGB(78, 178, 255),
		minLevel = 0,
		fallbackPos = Vector3.new(-80, 4, 0),
	},
	{
		id = "Aquarium",
		displayName = "Your Aquarium",
		subtitle = "Showcase Trophy Fish & Earn Passive Cash",
		category = "Plot",
		targetName = "Plot:Aquarium",
		icon3D = "Fish",
		color = Color3.fromRGB(92, 228, 214),
		minLevel = 0,
		fallbackPos = Vector3.new(-80, 4, 0),
	},
	{
		id = "StorageChest",
		displayName = "Storage Chest",
		subtitle = "Offshore Courier & Safe Fish Vault",
		category = "Plot",
		targetName = "Plot:StorageChest",
		icon3D = "Bag",
		color = Color3.fromRGB(232, 168, 62),
		minLevel = 0,
		fallbackPos = Vector3.new(-80, 4, 0),
	},

	-- Harbor Story NPCs
	{
		id = "HarbormasterBarnaby",
		displayName = "Harbormaster Barnaby",
		subtitle = "Harbor Story & Market Quests",
		category = "HarborNpc",
		targetName = "Npc:HarbormasterBarnaby",
		icon3D = "Quests",
		color = Color3.fromRGB(255, 208, 72),
		minLevel = 0,
		fallbackPos = Vector3.new(36, 4, -14),
	},
	{
		id = "OldAnglerSal",
		displayName = "Old Angler Sal",
		subtitle = "Fish Index & Master Angler Quests",
		category = "HarborNpc",
		targetName = "Npc:OldAnglerSal",
		icon3D = "Index",
		color = Color3.fromRGB(98, 222, 148),
		minLevel = 0,
		fallbackPos = Vector3.new(10, 4, 14),
	},
	{
		id = "CaptainMaris",
		displayName = "Captain Maris",
		subtitle = "Coral Bay & Messina Charter",
		category = "HarborNpc",
		targetName = "Npc:CaptainMaris",
		icon3D = "Travel",
		color = Color3.fromRGB(244, 108, 92),
		minLevel = 0,
		fallbackPos = Vector3.new(88, 4, -2),
	},

	-- Messina & Aeolian Island NPCs (Lv.12+)
	{
		id = "DirectorLorenzo",
		displayName = "Director Lorenzo",
		subtitle = "Messina Trading Co. & +10% Export Desk",
		category = "MessinaNpc",
		targetName = "Npc:DirectorLorenzo",
		icon3D = "Quests",
		color = Color3.fromRGB(246, 198, 76),
		minLevel = 12,
		fallbackPos = Vector3.new(3825, 11, -4378),
	},
	{
		id = "KeeperElena",
		displayName = "Keeper Elena",
		subtitle = "Torre Faro Lighthouse & Strait Tides",
		category = "MessinaNpc",
		targetName = "Npc:KeeperElena",
		icon3D = "Travel",
		color = Color3.fromRGB(84, 220, 255),
		minLevel = 12,
		fallbackPos = Vector3.new(3955, 7, -4188),
	},
	{
		id = "MercanteLuca",
		displayName = "Mercante Luca",
		subtitle = "Messina Export Merchant",
		category = "MessinaNpc",
		targetName = "Npc:MercanteLuca",
		icon3D = "CashStack",
		color = Color3.fromRGB(112, 236, 162),
		minLevel = 12,
		fallbackPos = Vector3.new(3850, 7, -4320),
	},
	{
		id = "ExplorerSofia",
		displayName = "Explorer Sofia",
		subtitle = "Aeolian Island Relics & Volcano Lore",
		category = "MessinaNpc",
		targetName = "Npc:ExplorerSofia",
		icon3D = "Quests",
		color = Color3.fromRGB(192, 134, 255),
		minLevel = 12,
		fallbackPos = Vector3.new(4530, 6, -5350),
	},
	{
		id = "ShipwrightMatteo",
		displayName = "Shipwright Matteo (Capo Peloro)",
		subtitle = "Launch & Dock Boats at Capo Peloro Town Dock",
		category = "MessinaNpc",
		targetName = "Shipwright:CapoPeloro",
		icon3D = "Boat",
		color = Color3.fromRGB(82, 188, 255),
		minLevel = 12,
		fallbackPos = Vector3.new(3736, 6, -3920),
	},
	{
		id = "ShipwrightMarco",
		displayName = "Shipwright Marco (Aeolian)",
		subtitle = "Launch & Dock Boats at Aeolian Treasure Pier",
		category = "MessinaNpc",
		targetName = "Shipwright:Aeolian",
		icon3D = "Boat",
		color = Color3.fromRGB(255, 146, 72),
		minLevel = 12,
		fallbackPos = Vector3.new(4462, 6, -5340),
	},
	{
		id = "ShipwrightEnzo",
		displayName = "Shipwright Enzo (Calabria)",
		subtitle = "Launch & Dock Boats at Calabria Cliffs Pier",
		category = "MessinaNpc",
		targetName = "Shipwright:Calabria",
		icon3D = "Boat",
		color = Color3.fromRGB(108, 224, 152),
		minLevel = 12,
		fallbackPos = Vector3.new(4274, 6, -3090),
	},
}

Waypoints.List = List
Waypoints.ById = {} :: { [string]: WaypointSpec }
Waypoints.ByTargetName = {} :: { [string]: WaypointSpec }

for _, wp in ipairs(List) do
	Waypoints.ById[wp.id] = wp
	Waypoints.ByTargetName[wp.targetName] = wp
end

return Waypoints
