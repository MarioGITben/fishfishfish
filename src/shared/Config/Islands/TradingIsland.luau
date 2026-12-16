--!strict

-- Modular Island Spec: Trading Island (Tropical merchant bazaar, Customs Pier, Signal Point & Flowing Spring Cascade)

return {
	id = "TradingIsland",
	displayName = "Trading Island",
	shortLabel = "Trading Island",
	workspaceName = "Trading Island",
	order = 7,
	isFishableZone = true,
	price = 0,
	theme = "Grand Bazaar, Customs Quay & Flowing Spring Cascade (~1.9× Coral Bay value + Spring Cascade Luck!)",
	color = Color3.fromRGB(244, 178, 56),
	waterColor = Color3.fromRGB(36, 178, 196),
	spawnPosition = Vector3.new(1864, 6, 2595),

	-- World-space zone & Deep Ocean exclusion footprint (island + surrounding harbor & fringing reef)
	bounds = {
		centerX = 1858,
		centerZ = 2647,
		halfX = 350,
		halfZ = 310,
	},

	-- BoatService land collision AABB
	landBox = {
		name = "TradingIsland",
		minX = 1650,
		maxX = 2065,
		minZ = 2485,
		maxZ = 2810,
	},

	-- Fishing economy & rarity modifiers
	fishing = {
		baseLuckBonus = 0.25,
		legendaryWeightMult = 1.35,
		mythicBaseChance = 1 / 500000,
		mythicMaxChance = 0.04,
		-- Extra bonus when fishing in the flowing Spring stream or 4 terraced Cascade Pools!
		cascadeSpringLuckBonus = 0.15,
		cascadeBounds = {
			minX = 1796,
			maxX = 1844,
			minZ = 2616,
			maxZ = 2754,
		},
	},

	-- Calm harbor wave pockets around Customs Pier & East Quay so moored boats stay rock-steady!
	calmPockets = {
		{ x = 1864, z = 2585, radius = 155 }, -- Customs pier
		{ x = 1805, z = 2584, radius = 135 }, -- East quay & spring outflow
	},

	-- Discoverable Compass Landmark (hidden until player visits Signal Point Beacon / Beacon Walk!)
	compassLandmark = {
		id = "TradingIsland",
		label = "Trading Island",
		icon = "⛵",
		color = Color3.fromRGB(255, 206, 84),
		priority = 1,
		mode = "Point",
		position = Vector3.new(1864, 0, 2601),
		unlockedByDefault = false,
		unlockPosition = Vector3.new(1972, 42, 2585), -- Signal Point Beacon & Beacon Walk overlook
		unlockRadius = 68,
		unlockToast = "🧭 Charted Signal Point! Trading Island is now permanently marked on your Compass!",
	},

	-- Client biome arrival banner & subtle warm golden-bazaar tint
	biome = {
		enterToast = "⛵ Entered Trading Island — Grand Bazaar, Reef & Fishable Spring Cascade! (~1.9× Value)",
		bannerColor = Color3.fromRGB(255, 204, 72),
		ccTint = Color3.fromRGB(255, 246, 228),
		ccSaturation = 0.08,
		ccContrast = 0.04,
	},
}
