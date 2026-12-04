--!strict

-- Per-player harbor plot, planted Spring Auto Rod, Bucket, and Market NPC configuration.

return {
	MaxPlots = 8,
	-- Assign closest plots to the Harbor Shop first, directly facing each other across the boulevard
	AssignmentOrder = { 4, 8, 3, 7, 2, 6, 1, 5 },

	AutoRod = {
		intervalSeconds = 8, -- each planted rod rolls one catch every 8s
		spotPrices = { 450, 1800, 6500 }, -- rod #1 (guided quest), #2, #3
		maxSpots = 3,
		displayName = "Spring Auto Rod",
		description = "Planted on your shore! Catches fish into your Bucket automatically.",
	},

	Bucket = {
		levels = {
			{ level = 1, capacity = 10, price = 0, label = "Small Harbor Bucket (10)" },
			{ level = 2, capacity = 20, price = 900, label = "Striped Bait Tub (20)" },
			{ level = 3, capacity = 40, price = 3200, label = "Golden Mega Fish Tub (40)" },
		},
	},

	Market = {
		stockCapacity = 20, -- max fish stored on your stall at once
		maxDisplayModels = 12, -- max 3D brick fish models shown on counter simultaneously
		walkSeconds = 3.0, -- NPC walk time from entrance -> counter
		exitSeconds = 3.2, -- NPC walk time from counter -> exit
		firstCustomerDelay = 1.5, -- fast first sale for the guided quest
		maxActiveCustomersPerPlot = 3,
		multiBuyThreshold = 10, -- with 10+ stocked, customer may buy 2-3 fish at once
		customerLevels = {
			{ level = 1, interval = 5.0, price = 0, label = "Normal Foot Traffic (5.0s)" },
			{ level = 2, interval = 3.5, price = 1200, label = "Busy Neon Sign (3.5s)" },
			{ level = 3, interval = 2.5, price = 4500, label = "Golden Lantern Market (2.5s)" },
		},
	},

	Interaction = {
		bucketRange = 16,
		marketRange = 20,
		cashRange = 16,
		-- Client visual trigger radii (slightly tighter than server validation for smooth UX)
		rodSpotClientRadius = 7.5,
		bucketClientRadius = 8.5,
		marketClientRadius = 10.5,
		-- Server validation radii
		rodSpotUpgradeRange = 12,
		bucketUpgradeRange = 13,
		marketUpgradeRange = 16,
		harborShopRange = 26,
		teleportHomeCooldown = 3.0,
	},
}
