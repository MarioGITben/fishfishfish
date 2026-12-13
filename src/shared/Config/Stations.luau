--!strict

-- Whitelisted Region Station Teleport Destinations:
-- Fast travel between core Harbor landmarks AND discovered Messina Straits Island Piers (Lv. 12+).

export type RegionId = "Harbor" | "Messina"

export type RegionMeta = {
	id: RegionId,
	title: string,
	noteText: string,
}

export type StationInfo = {
	id: string,
	region: RegionId,
	displayName: string,
	icon: string,
	subtitle: string,
	badgeText: string,
	features: { string },
	locationLabel: string,
	color: Color3,
	landmarkName: string?,
	frontOffset: Vector3,
	fallbackPos: Vector3,
	lookAtPos: Vector3?,
	minLevel: number?,
	requiresDiscovery: boolean?,
	discoveryBounds: { center: Vector3, halfSize: Vector3 }?,
	availableInRegions: { RegionId }?,
}

local Regions: { [RegionId]: RegionMeta } = {
	Harbor = {
		id = "Harbor",
		title = "HARBOR STATION TRAVEL",
		noteText = "⛵ Coral Bay, Mythic Zone & Messina require sailing your Boat!",
	},
	Messina = {
		id = "Messina",
		title = "MESSINA STRAITS TRAVEL",
		noteText = "⚓ Step onto each Messina island to unlock its Pier • Use Shipwrights to launch your Boat!",
	},
}

local List: { StationInfo } = {
	{
		id = "MyPlot",
		region = "Harbor",
		displayName = "My Harbor Plot",
		icon = "🏠",
		subtitle = "Your Market Stall, Aquarium & Auto-Rods",
		badgeText = "HOME BASE",
		features = {
			"🏪 Market Stall: Stock & Sell Fish",
			"🐟 Aquarium: Displays Swimmers",
			"🎣 Auto-Rods: Passive Fishing Ready",
		},
		locationLabel = "West Harbor Coast",
		color = Color3.fromRGB(48, 196, 98),
		landmarkName = nil, -- Resolved dynamically to player's own PlotSpawn
		frontOffset = Vector3.new(0, 3.2, 0),
		fallbackPos = Vector3.new(-52, 7.0, -20),
		lookAtPos = nil,
		availableInRegions = { "Harbor", "Messina" },
	},
	{
		id = "HarborPlaza",
		region = "Harbor",
		displayName = "Harbor Plaza",
		icon = "⚓",
		subtitle = "Harbor Shop, Demand Board & Leaderboards",
		badgeText = "TOWN SQUARE",
		features = {
			"🛒 Harbor Shop: Rods, Bags & Boats",
			"📈 Demand Board: Hot Fish Bonuses",
			"🏆 Leaderboards: Global & Server",
		},
		locationLabel = "Central Harbor Plaza",
		color = Color3.fromRGB(246, 178, 38),
		landmarkName = nil, -- Central courtyard hub pad directly between Shop & Leaderboards!
		frontOffset = Vector3.new(0, 3.2, 0),
		fallbackPos = Vector3.new(28, 7.0, 0),
		lookAtPos = Vector3.new(50, 7.0, 0),
		availableInRegions = { "Harbor" },
	},
	{
		id = "CapoPeloroDock",
		region = "Messina",
		displayName = "Capo Peloro Pier",
		icon = "🏛️",
		subtitle = "Messina Port Town, Shipwright Matteo & Mountain Trail",
		badgeText = "TOWN PIER",
		features = {
			"⚓ Shipwright Matteo: Launch & Dock Boats",
			"🏛️ Trading Co.: +10% Export & Lore",
			"⛰️ Mountain Maze: Sicilian Labyrinth",
		},
		locationLabel = "Capo Peloro Town Dock",
		color = Color3.fromRGB(82, 188, 255),
		landmarkName = nil,
		frontOffset = Vector3.new(0, 3.2, 0),
		fallbackPos = Vector3.new(3745, 9.2, -3945),
		lookAtPos = Vector3.new(3745, 9.2, -3895),
		minLevel = 12,
		requiresDiscovery = true,
		discoveryBounds = {
			center = Vector3.new(3350, 45, -4320),
			halfSize = Vector3.new(1120, 180, 620),
		},
		availableInRegions = { "Messina" },
	},
	{
		id = "AeolianPier",
		region = "Messina",
		displayName = "Aeolian Treasure Pier",
		icon = "🌋",
		subtitle = "Volcanic Cove, Shipwright Marco & Stromboli Vault",
		badgeText = "VOLCANO PIER",
		features = {
			"⚓ Shipwright Marco: Launch & Dock Boats",
			"🧭 Explorer Sofia: Aeolian Relic Quests",
			"🌋 Stromboli Fissure: Volcano Labyrinth",
		},
		locationLabel = "Aeolian Treasure Island",
		color = Color3.fromRGB(255, 134, 58),
		landmarkName = nil,
		frontOffset = Vector3.new(0, 3.2, 0),
		fallbackPos = Vector3.new(4485, 9.0, -5350),
		lookAtPos = Vector3.new(4440, 9.0, -5350),
		minLevel = 12,
		requiresDiscovery = true,
		discoveryBounds = {
			center = Vector3.new(5460, 120, -5460),
			halfSize = Vector3.new(1120, 360, 920),
		},
		availableInRegions = { "Messina" },
	},
	{
		id = "CalabriaPier",
		region = "Messina",
		displayName = "Calabria Cliffs Pier",
		icon = "🪨",
		subtitle = "Eastern Strait Cliffs, Shipwright Enzo & Falco Steps",
		badgeText = "CLIFF PIER",
		features = {
			"⚓ Shipwright Enzo: Launch & Dock Boats",
			"🪨 Scala del Falco: Coastal Overlook",
			"🌀 Charybdis East Channel Access",
		},
		locationLabel = "Calabria Cliffs Coast",
		color = Color3.fromRGB(108, 224, 152),
		landmarkName = nil,
		frontOffset = Vector3.new(0, 3.2, 0),
		fallbackPos = Vector3.new(4305, 9.1, -3100),
		lookAtPos = Vector3.new(4260, 9.1, -3100),
		minLevel = 12,
		requiresDiscovery = true,
		discoveryBounds = {
			center = Vector3.new(5150, 140, -3100),
			halfSize = Vector3.new(1020, 400, 740),
		},
		availableInRegions = { "Messina" },
	},
}

-- Backward-compatible aliases for nearby plaza/dock landmarks now unified into HarborPlaza
local Aliases: { [string]: string } = {
	HarborShop = "HarborPlaza",
	LeaderboardPlaza = "HarborPlaza",
	ShallowDock = "HarborPlaza",
}

local ById: { [string]: StationInfo } = {}
for _, st in ipairs(List) do
	ById[st.id] = st
end

local function resolveRegion(pos: Vector3?): RegionId
	if pos and pos.X > 2000 and pos.Z < -2000 then
		return "Messina"
	end
	return "Harbor"
end

local function isStationInRegion(st: StationInfo, reg: RegionId): boolean
	if st.availableInRegions then
		for _, r in ipairs(st.availableInRegions) do
			if r == reg then
				return true
			end
		end
		return false
	end
	return st.region == reg
end

local function resolveStationId(stationId: any): string?
	if type(stationId) ~= "string" then
		return nil
	end
	if ById[stationId] then
		return stationId
	end
	local aliased = Aliases[stationId]
	if aliased and ById[aliased] then
		return aliased
	end
	return nil
end

local function isValidStation(stationId: any): boolean
	return resolveStationId(stationId) ~= nil
end

return {
	Regions = Regions,
	List = List,
	ById = ById,
	Aliases = Aliases,
	resolveRegion = resolveRegion,
	isStationInRegion = isStationInRegion,
	resolveStationId = resolveStationId,
	isValidStation = isValidStation,
}
