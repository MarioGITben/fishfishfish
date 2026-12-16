--!strict

-- Future-proof registry for Compass Landmarks:
-- • Harbor & DeepOcean are unlocked by default.
-- • Messina stays hidden until the player climbs Monte Peloro beside Messina Town and inspects CapoPeloro.SummitSpyglass (SummitId == "Sicily").
-- • Future islands (El Nido, Trading Island, Isla de Muerta) can each be registered with 1 entry + summitId/unlockPosition.

local ZonesConfig = require(script.Parent.Zones)
local IslandRegistry = require(script.Parent.IslandRegistry)

export type CompassLandmarkInfo = {
	id: string,
	label: string,
	icon: string,
	color: Color3,
	priority: number,
	mode: "Point" | "DeepOceanRing",
	position: Vector3?,
	unlockedByDefault: boolean,
	unlockSummitId: string?,
	unlockPosition: Vector3?,
	unlockRadius: number?,
	unlockToast: string?,
}

local List: { CompassLandmarkInfo } = {
	{
		id = "Harbor",
		label = "Harbor",
		icon = "⚓",
		color = Color3.fromRGB(255, 224, 128),
		priority = 3,
		mode = "Point",
		position = Vector3.new(-134, 0, 0),
		unlockedByDefault = true,
	},
	{
		id = "DeepOcean",
		label = "Deep Ocean",
		icon = "🌊",
		color = Color3.fromRGB(116, 224, 255),
		priority = 2,
		mode = "DeepOceanRing",
		position = nil,
		unlockedByDefault = true,
	},
	{
		id = "Messina",
		label = "Messina",
		icon = "★",
		color = Color3.fromRGB(255, 198, 92),
		priority = 1,
		mode = "Point",
		position = ZonesConfig.MessinaStraits.TrenchCenter,
		unlockedByDefault = false,
		unlockSummitId = "Sicily",
		unlockPosition = Vector3.new(3132.0, 366.0, -4550.0),
		unlockRadius = 32,
		unlockToast = "🧭 Charted! Straits of Messina is now permanently marked on your Compass!",
	},
}

local ById: { [string]: CompassLandmarkInfo } = {}
local BySummitId: { [string]: CompassLandmarkInfo } = {}
for _, extraLm in ipairs(IslandRegistry.getExtraCompassLandmarks()) do
	table.insert(List, extraLm)
end
for _, lm in ipairs(List) do
	ById[lm.id] = lm
	if lm.unlockSummitId then
		BySummitId[lm.unlockSummitId] = lm
	end
end

return {
	List = List,
	ById = ById,
	BySummitId = BySummitId,
}
