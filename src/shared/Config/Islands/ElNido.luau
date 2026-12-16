--!strict

-- Modular Island Spec: El Nido Islands (8-island Palawan limestone karst & turquoise lagoon archipelago)

return {
	id = "ElNido",
	displayName = "El Nido Islands",
	shortLabel = "El Nido",
	workspaceName = "El Nido Islands",
	order = 6,
	isFishableZone = true,
	price = 0,
	theme = "Palawan limestone karsts & emerald hidden lagoons (~2.5× Coral Bay value + Secret Lagoon Luck!)",
	color = Color3.fromRGB(42, 212, 168),
	waterColor = Color3.fromRGB(22, 186, 178),
	spawnPosition = Vector3.new(-3336, 6, -520),

	-- World-space zone & Deep Ocean exclusion footprint (covers all 8 karst islands + surrounding channels)
	bounds = {
		centerX = -3566,
		centerZ = -837,
		halfX = 1120,
		halfZ = 1700,
	},

	-- BoatService land collision AABB
	landBox = {
		name = "ElNidoIslands",
		minX = -4470,
		maxX = -2660,
		minZ = -2320,
		maxZ = 650,
	},

	-- Fishing economy & rarity modifiers
	fishing = {
		baseLuckBonus = 0.35,
		legendaryWeightMult = 1.65,
		mythicBaseChance = 1 / 350000,
		mythicMaxChance = 0.05,
	},

	-- Hidden turquoise lagoon & secret beach luck pockets (+25% bonus luck!)
	luckPockets = {
		{
			id = "MinilocSmallLagoon",
			displayName = "Miniloc Small Lagoon",
			center = Vector3.new(-3336, 0, -520),
			radius = 125,
			luckBonus = 0.25,
			toastText = "🏝️ Discovered Miniloc Small Lagoon — +25% Hidden Lagoon Luck!",
		},
		{
			id = "MinilocSecretLagoon",
			displayName = "Miniloc Secret Lagoon",
			center = Vector3.new(-3540, 0, -503),
			radius = 115,
			luckBonus = 0.25,
			toastText = "🏝️ Discovered Miniloc Secret Lagoon — +25% Hidden Lagoon Luck!",
		},
		{
			id = "MatinlocSecretBeach",
			displayName = "Matinloc Secret Beach",
			center = Vector3.new(-3096, 0, -1280),
			radius = 115,
			luckBonus = 0.25,
			toastText = "🏝️ Discovered Matinloc Secret Beach — +25% Hidden Lagoon Luck!",
		},
	},

	-- Calm inner lagoon wave pockets (keeps boats steady inside sheltered karst coves!)
	calmPockets = {
		{ x = -3336, z = -520, radius = 180 }, -- Miniloc Small Lagoon
		{ x = -3540, z = -503, radius = 160 }, -- Miniloc Secret Lagoon
		{ x = -3096, z = -1280, radius = 160 }, -- Matinloc Secret Beach
		{ x = -3490, z = -50, radius = 190 }, -- Cadlao Pasandigan Cove
		{ x = -3960, z = -681, radius = 175 }, -- Entalula sheltered flat
	},

	-- Discoverable Compass Landmark (hidden until player climbs Mount Cadlao Summit!)
	compassLandmark = {
		id = "ElNido",
		label = "El Nido",
		icon = "🏝️",
		color = Color3.fromRGB(64, 238, 194),
		priority = 1,
		mode = "Point",
		position = Vector3.new(-3336, 0, -520),
		unlockedByDefault = false,
		unlockPosition = Vector3.new(-3133, 302, 140), -- Mount Cadlao Summit (Pasandigan trail)
		unlockRadius = 60,
		unlockToast = "🧭 Charted Mount Cadlao! El Nido Islands is now permanently marked on your Compass!",
	},

	-- Client biome arrival banner & subtle atmospheric tint
	biome = {
		enterToast = "🏝️ Entered El Nido Islands — Emerald Karst Lagoons & Palawan Reefs! (~2.5× Species Value)",
		bannerColor = Color3.fromRGB(54, 232, 186),
		ccTint = Color3.fromRGB(224, 252, 246),
		ccSaturation = 0.10,
		ccContrast = 0.04,
	},
}
