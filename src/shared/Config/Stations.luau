--!strict

-- Whitelisted Harbor Station Teleport Destinations:
-- Fast travel between core Harbor landmarks only (Coral Bay & Mythic Zone remain strictly Boat-only!).

export type StationInfo = {
	id: string,
	displayName: string,
	icon: string,
	subtitle: string,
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
		color = Color3.fromRGB(48, 196, 98),
		landmarkName = nil, -- Resolved dynamically to player's own PlotSpawn
		frontOffset = Vector3.new(0, 3.2, 0),
		fallbackPos = Vector3.new(-52, 7.0, -20),
		lookAtPos = nil,
	},
	{
		id = "HarborShop",
		displayName = "Harbor Shop",
		icon = "⚓",
		subtitle = "Buy Rods, Bags, Boats & Fishing Nets",
		color = Color3.fromRGB(246, 178, 38),
		landmarkName = "ShopStall",
		frontOffset = Vector3.new(-12, 2.2, 0),
		fallbackPos = Vector3.new(26.5, 7.2, 0),
		lookAtPos = Vector3.new(38.5, 7.2, 0),
	},
	{
		id = "FusionStation",
		displayName = "Fish Fusion Station",
		icon = "⚡",
		subtitle = "Combine 3 identical fish for rare mutations",
		color = Color3.fromRGB(168, 92, 248),
		landmarkName = "FusionStation",
		frontOffset = Vector3.new(0, 2.2, -10),
		fallbackPos = Vector3.new(18, 7.2, 10),
		lookAtPos = Vector3.new(18, 7.2, 20),
	},
	{
		id = "ShallowDock",
		displayName = "Shallow Fishing Dock",
		icon = "🎣",
		subtitle = "Public pier & open Harbor fishing waters",
		color = Color3.fromRGB(52, 186, 246),
		landmarkName = "ShallowDock",
		frontOffset = Vector3.new(0, 3.0, 0),
		fallbackPos = Vector3.new(95, 7.0, -6),
		lookAtPos = Vector3.new(115, 7.0, -6),
	},
	{
		id = "LeaderboardPlaza",
		displayName = "Leaderboard Plaza",
		icon = "🏆",
		subtitle = "Global Top 25 rankings & Harbor Hub",
		color = Color3.fromRGB(255, 198, 48),
		landmarkName = "HarborLeaderboardPavilion",
		frontOffset = Vector3.new(0, 3.2, 10),
		fallbackPos = Vector3.new(18, 7.0, -14),
		lookAtPos = Vector3.new(18, 7.0, -26),
	},
}

local ById: { [string]: StationInfo } = {}
for _, st in ipairs(List) do
	ById[st.id] = st
end

local function isValidStation(stationId: any): boolean
	return type(stationId) == "string" and ById[stationId] ~= nil
end

return {
	List = List,
	ById = ById,
	isValidStation = isValidStation,
}
