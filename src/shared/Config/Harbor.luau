--!strict

-- Per-player harbor plot, planted Spring Auto Rod, Bucket, and Market NPC configuration.

return {
	MaxPlots = 8,

	AutoRod = {
		intervalSeconds = 8, -- each planted rod rolls one catch every 8s
		spotPrices = { 75, 400, 1500 }, -- rod #1 (guided quest), #2, #3
		maxSpots = 3,
		displayName = "Spring Auto Rod",
		description = "Planted on your shore! Catches fish into your Bucket automatically.",
	},

	Bucket = {
		levels = {
			{ level = 1, capacity = 10, price = 0, label = "Small Harbor Bucket (10)" },
			{ level = 2, capacity = 20, price = 250, label = "Big Bait Bucket (20)" },
			{ level = 3, capacity = 40, price = 900, label = "Mega Fish Tub (40)" },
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
			{ level = 2, interval = 3.5, price = 350, label = "Busy Harbor Sign (3.5s)" },
			{ level = 3, interval = 2.5, price = 1200, label = "Famous Fish Market (2.5s)" },
		},
	},

	Interaction = {
		bucketRange = 16,
		marketRange = 20,
		cashRange = 16,
	},
}
