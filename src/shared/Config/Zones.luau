--!strict

export type ZoneInfo = {
	id: string,
	displayName: string,
	price: number,
	order: number,
	theme: string,
	color: Color3,
	waterColor: Color3,
	spawnPosition: Vector3,
}

-- 2 MVP zones positioned east of the Harbor Shop Plaza
local List: { ZoneInfo } = {
	{
		id = "ShallowDock",
		displayName = "Shallow Dock",
		price = 0,
		order = 1,
		theme = "Sunny wooden pier",
		color = Color3.fromRGB(214, 128, 62),
		waterColor = Color3.fromRGB(78, 206, 238),
		spawnPosition = Vector3.new(95, 6, -6),
	},
	{
		id = "CoralBay",
		displayName = "Coral Bay",
		price = 450,
		order = 2,
		theme = "Tropical reef with colorful coral bricks",
		color = Color3.fromRGB(255, 112, 166),
		waterColor = Color3.fromRGB(40, 204, 196),
		spawnPosition = Vector3.new(215, 6, -6),
	},
}

local ById: { [string]: ZoneInfo } = {}
for _, zone in ipairs(List) do
	ById[zone.id] = zone
end

return {
	List = List,
	ById = ById,
}
