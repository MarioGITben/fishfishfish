--!strict

-- Whitelisted Harbor Station Teleport Destinations:
-- Fast travel between core Harbor landmarks only (Coral Bay & Mythic Zone remain strictly Boat-only!).

export type StationInfo = {
	id: string,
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
}

local List: { StationInfo } = {
	{
		id = "MyPlot",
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
	},
	{
		id = "HarborPlaza",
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
	List = List,
	ById = ById,
	Aliases = Aliases,
	resolveStationId = resolveStationId,
	isValidStation = isValidStation,
}
