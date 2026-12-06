--!strict

-- Central Wave 1 Retention & Money Sinks configuration:
-- Pearls drop rates, Index Milestones, Night Tide cycle, Market Pressure/Demand, and Fish Fusion tuning.

return {
	Pearls = {
		-- Drop chances by rarity on manual/auto rod catches (first Rare+ catch ever is GUARANTEED 1 Pearl!)
		dropChanceByRarity = {
			Common = 0,
			Uncommon = 0,
			Rare = 0.035, -- Raised from 2.5% to offset rarer Rare/Epic weights so Pearl income stays balanced
			Epic = 0.15,
			Legendary = 0.50,
			Mythic = 1.0,
		},
		dropAmountByRarity = {
			Rare = 1,
			Epic = 1,
			Legendary = 1,
			Mythic = 2,
		},
		bountyPearlReward = 1,
		questAutoRodPearlReward = 1, -- guarantees a Pearl when completing starter Quest Step 4
	},

	MarketDemand = {
		inDemandIntervalSeconds = 900, -- rotates every 15 minutes
		inDemandMultiplier = 1.50, -- +50% value for the current In-Demand fish
		pressureDropPerSale = 0.05, -- -5% per repeated sale of the same species
		pressureMaxDrop = 0.25, -- mild floor: never drops below 75% base value
		pressureRecoverySeconds = 60, -- recovers 1 stack (-5%) every 60s
	},

	IndexMilestones = {
		{
			id = "Collector10",
			title = "10 Unique Fish",
			kind = "Count",
			target = 10,
			rewardMoney = 250,
			rewardPearls = 2,
		},
		{
			id = "ShallowDockComplete",
			title = "Shallow Dock Master (8/8)",
			kind = "Zone",
			zone = "ShallowDock",
			rewardMoney = 450,
			rewardPearls = 2,
		},
		{
			id = "NightGlowComplete",
			title = "Night Tide Hunter (3/3)",
			kind = "Night",
			rewardMoney = 900,
			rewardPearls = 3,
		},
		{
			id = "CoralBayComplete",
			title = "Coral Bay Master (13/13)",
			kind = "Zone",
			zone = "CoralBay",
			rewardMoney = 1800,
			rewardPearls = 5,
		},
		{
			id = "Collector20",
			title = "20 Unique Fish — Prismatic Rod!",
			kind = "Count",
			target = 20,
			rewardMoney = 1000,
			rewardPearls = 4,
			rewardRodId = "PrismaticIndexRod",
		},
		{
			id = "MythicZoneComplete",
			title = "Mythic Sanctuary Master (1/1)",
			kind = "Zone",
			zone = "MythicZone",
			rewardMoney = 3000,
			rewardPearls = 6,
		},
		{
			id = "DeepOceanComplete",
			title = "Deep Ocean Master (2/2)",
			kind = "Zone",
			zone = "DeepOcean",
			rewardMoney = 1200,
			rewardPearls = 4,
		},
	},

	NightTide = {
		dayDurationSeconds = 420, -- 7 minutes bright day + warm sunset
		nightDurationSeconds = 180, -- 3 minutes glowing starry Night Tide
		nightNetSpeedMultiplier = 1.5, -- nets haul 50% faster during Night Tide
	},

	Fusion = {
		requiredCount = 3, -- 3 identical fish
		mutationChance = 0.18, -- 18% chance using normal weighted non-event mutation table
		maxStackedMutations = 2, -- additive stacking cap (prevents economy explosion)
		weightFloorRatio = 0.70, -- result weight is never below 70% of the 3 inputs' average weight
		feeByRarity = {
			Common = 30,
			Uncommon = 75,
			Rare = 180,
			Epic = 450,
			Legendary = 1200,
			Mythic = 3000,
		},
		stationRange = 20,
	},
}
