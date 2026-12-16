--!strict

-- Central Wave 1 Retention & Money Sinks configuration:
-- Pearls drop rates, Index Milestones, Night Tide cycle, and Market Pressure/Demand tuning.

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
			title = "Mythic Master",
			kind = "Rarity",
			rarity = "Mythic",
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
		{
			id = "MessinaStraitsComplete",
			title = "Straits of Messina Master (9/9)",
			kind = "Zone",
			zone = "MessinaStraits",
			rewardMoney = 15000,
			rewardPearls = 8,
		},
		{
			id = "TradingIslandComplete",
			title = "Trading Island Master (8/8)",
			kind = "Zone",
			zone = "TradingIsland",
			rewardMoney = 6500,
			rewardPearls = 6,
		},
		{
			id = "ElNidoComplete",
			title = "El Nido Islands Master (8/8)",
			kind = "Zone",
			zone = "ElNido",
			rewardMoney = 11000,
			rewardPearls = 7,
		},
	},

	NightTide = {
		dayDurationSeconds = 420, -- 7 minutes bright day + warm sunset
		nightDurationSeconds = 180, -- 3 minutes glowing starry Night Tide
		nightNetSpeedMultiplier = 1.5, -- nets haul 50% faster during Night Tide
	},
}
