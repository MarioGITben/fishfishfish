--!strict

-- Per-player harbor plot, planted Spring Auto Rod (with rod-gated tier upgrades),
-- Bucket, and 4-Tier Market Stall (new 3D design + bigger fish stack capacity per tier!).

-- Aquarium tank geometry (MarketCounter-local):
-- Rotated -90 deg around Y so the long glass viewing face runs horizontally along the eastern strip of PlotSand (Z axis),
-- facing WEST into the player's own plot/patio/bucket. East base edge is pinned at mcX = +43.2 (100% on solid PlotSand,
-- zero water overhang, zero neighbor-plot overlap on Plot1..Plot8!), stretching up to 36 studs long at Lv.4!
local AQUARIUM_TANK_WIDTHS = { 22.0, 26.0, 31.0, 36.0 }
local AQUARIUM_TANK_DEPTHS = { 9.4, 10.2, 11.0, 12.0 }
local AQUARIUM_EAST_EDGE_MCX = 43.2 -- 0.8 studs inset inside PlotSand (+44.0)
local AQUARIUM_CENTER_MCZ = -11.5 -- Lv.4 spans mcZ [-29.9 .. +6.9] inside PlotSand [-33.0 .. +11.0]
local AQUARIUM_BASE_PAD = 0.8 -- TankBase is (w + 0.8) x (d + 0.8)

local function getAquariumCenterMcX(level: number): number
	local lvl = math.clamp(math.floor(level or 1), 1, #AQUARIUM_TANK_DEPTHS)
	return AQUARIUM_EAST_EDGE_MCX - (AQUARIUM_TANK_DEPTHS[lvl] + AQUARIUM_BASE_PAD) * 0.5
end

-- Single source of truth for where the tank sits (client builds it there, server measures distance to it).
local function getAquariumTankCFrame(counterCF: CFrame, level: number): CFrame
	return counterCF
		* CFrame.new(getAquariumCenterMcX(level), -1.65, AQUARIUM_CENTER_MCZ)
		* CFrame.Angles(0, math.rad(-90), 0)
end

-- Single source of truth for the plot Storage Chest pad/model (rear-west patio, >4 studs clear of Lv.10 stall & PlotSpawn; auto-mirrors Plot5..8!).
local CHEST_OFFSET_LOCAL = Vector3.new(-27.0, -1.65, -18.0)
local CHEST_YAW_DEG = 35
local function getStorageChestCFrame(counterCF: CFrame): CFrame
	return counterCF
		* CFrame.new(CHEST_OFFSET_LOCAL.X, CHEST_OFFSET_LOCAL.Y, CHEST_OFFSET_LOCAL.Z)
		* CFrame.Angles(0, math.rad(CHEST_YAW_DEG), 0)
end

-- Fit-to-tank swimmer scaling: ensures even a 2.6x Mythic giant never clips through glass on any tank tier,
-- while showing at full giant scale inside a Lv.4 Royal Oceanarium and leaving normal fish untouched (>= 1.0).
local function computeAquariumFitScale(baseSize: Vector3, wantScale: number, interior: Vector3): number
	local len = math.max(0.1, math.max(baseSize.X, baseSize.Z))
	local wid = math.max(0.1, math.min(baseSize.X, baseSize.Z))
	local hgt = math.max(0.1, baseSize.Y)
	local fit = math.min(
		0.58 * interior.X / len,
		0.70 * interior.Y / hgt,
		0.85 * interior.Z / wid
	)
	return math.max(1.0, math.min(wantScale, fit))
end

return {
	MaxPlots = 8,
	-- Assign closest plots to the Harbor Shop first, directly facing each other across the boulevard
	AssignmentOrder = { 4, 8, 3, 7, 2, 6, 1, 5 },

	AutoRod = {
		intervalSeconds = 6.0, -- base Lv1 interval (upgraded tiers fish much faster!)
		spotPrices = { 650, 3800, 16000 }, -- rod spots #1, #2, #3
		maxSpots = 3,
		-- Shoreline RodSpot1..3 offsets relative to MarketCounter.CFrame (shifted west into the Pier gap to clear the eastern Aquarium strip!)
		spotOffsetsX = { -3.0, 9.5, 22.0 },
		spotOffsetY = -1.6,
		spotOffsetZ = -29.0,
		displayName = "Spring Auto Rod",
		description = "Planted on your shore! Catches Common–Epic fish automatically (Legendary & Mythic require casting your Rod offshore!).",
		-- Per-spot Auto Rod upgrades (NO forced tier order! Upgrade any individual planted spot to ANY rod you own!)
		byRodId = {
			StarterRod = {
				tier = 1,
				rodId = "StarterRod",
				label = "Wooden Pier Auto Rod",
				price = 0,
				interval = 6.0,
				luck = 1.0,
				shaftColor = Color3.fromRGB(204, 134, 62),
				accentColor = Color3.fromRGB(255, 222, 112),
			},
			TealSpinner = {
				tier = 2,
				rodId = "TealSpinner",
				label = "Teal Spinner Auto Rod",
				price = 650,
				interval = 5.0,
				luck = 1.25,
				shaftColor = Color3.fromRGB(46, 198, 226),
				accentColor = Color3.fromRGB(220, 252, 255),
			},
			CoralStriker = {
				tier = 3,
				rodId = "CoralStriker",
				label = "Coral Striker Auto Rod",
				price = 2200,
				interval = 4.2,
				luck = 1.55,
				shaftColor = Color3.fromRGB(255, 108, 166),
				accentColor = Color3.fromRGB(72, 232, 214),
			},
			CaptainRod = {
				tier = 4,
				rodId = "CaptainRod",
				label = "Harbor Captain Auto Rod",
				price = 7500,
				interval = 3.4,
				luck = 1.95,
				shaftColor = Color3.fromRGB(44, 88, 178),
				accentColor = Color3.fromRGB(255, 206, 48),
			},
			GoldenBrickRod = {
				tier = 5,
				rodId = "GoldenBrickRod",
				label = "Golden Brick Auto Rod",
				price = 26000,
				interval = 2.6,
				luck = 2.5,
				shaftColor = Color3.fromRGB(255, 196, 36),
				accentColor = Color3.fromRGB(255, 248, 174),
			},
			PrismaticIndexRod = {
				tier = 6,
				rodId = "PrismaticIndexRod",
				label = "Prismatic Master Auto Rod",
				price = 24000,
				interval = 2.1,
				luck = 2.85,
				shaftColor = Color3.fromRGB(216, 92, 255),
				accentColor = Color3.fromRGB(72, 238, 255),
			},
			AquaRod = {
				tier = 7,
				rodId = "AquaRod",
				label = "Aqua Tide Auto Rod",
				price = 36000,
				interval = 1.95,
				luck = 3.15,
				shaftColor = Color3.fromRGB(44, 244, 218),
				accentColor = Color3.fromRGB(228, 174, 56),
			},
			PoseidonRod = {
				tier = 8,
				rodId = "PoseidonRod",
				label = "Poseidon Trident Auto Rod",
				price = 48000,
				interval = 1.8,
				luck = 3.40,
				shaftColor = Color3.fromRGB(48, 224, 255),
				accentColor = Color3.fromRGB(244, 198, 68),
			},
		},
		tiers = {
			{
				tier = 1,
				rodId = "StarterRod",
				label = "Wooden Pier Auto Rod",
				price = 0,
				interval = 6.0,
				luck = 1.0,
				shaftColor = Color3.fromRGB(204, 134, 62),
				accentColor = Color3.fromRGB(255, 222, 112),
			},
			{
				tier = 2,
				rodId = "TealSpinner",
				label = "Teal Spinner Auto Rod",
				price = 650,
				interval = 5.0,
				luck = 1.25,
				shaftColor = Color3.fromRGB(46, 198, 226),
				accentColor = Color3.fromRGB(220, 252, 255),
			},
			{
				tier = 3,
				rodId = "CoralStriker",
				label = "Coral Striker Auto Rod",
				price = 2200,
				interval = 4.2,
				luck = 1.55,
				shaftColor = Color3.fromRGB(255, 108, 166),
				accentColor = Color3.fromRGB(72, 232, 214),
			},
			{
				tier = 4,
				rodId = "CaptainRod",
				label = "Harbor Captain Auto Rod",
				price = 7500,
				interval = 3.4,
				luck = 1.95,
				shaftColor = Color3.fromRGB(44, 88, 178),
				accentColor = Color3.fromRGB(255, 206, 48),
			},
			{
				tier = 5,
				rodId = "GoldenBrickRod",
				label = "Golden Brick Auto Rod",
				price = 26000,
				interval = 2.6,
				luck = 2.5,
				shaftColor = Color3.fromRGB(255, 196, 36),
				accentColor = Color3.fromRGB(255, 248, 174),
			},
			{
				tier = 6,
				rodId = "PrismaticIndexRod",
				label = "Prismatic Master Auto Rod",
				price = 24000,
				interval = 2.1,
				luck = 2.85,
				shaftColor = Color3.fromRGB(216, 92, 255),
				accentColor = Color3.fromRGB(72, 238, 255),
			},
			{
				tier = 7,
				rodId = "AquaRod",
				label = "Aqua Tide Auto Rod",
				price = 36000,
				interval = 1.95,
				luck = 3.15,
				shaftColor = Color3.fromRGB(44, 244, 218),
				accentColor = Color3.fromRGB(228, 174, 56),
			},
			{
				tier = 8,
				rodId = "PoseidonRod",
				label = "Poseidon Trident Auto Rod",
				price = 48000,
				interval = 1.8,
				luck = 3.40,
				shaftColor = Color3.fromRGB(48, 224, 255),
				accentColor = Color3.fromRGB(244, 198, 68),
			},
		},
	},

	Bucket = {
		levels = {
			{ level = 1, capacity = 12, price = 0, label = "Small Harbor Bucket (12)" },
			{ level = 2, capacity = 26, price = 1800, label = "Striped Bait Tub (26)" },
			{ level = 3, capacity = 55, price = 8500, label = "Golden Mega Fish Tub (55)" },
		},
	},

	-- Upgradable 4-Tier 3D Glass Fish Aquarium / Water Tank on every plot!
	-- Safely stores prized fish (protects Fish Index + boosts Market Stall earnings via Display Prestige Bonus!).
	Aquarium = {
		maxVisibleSwimmers = 14,
		tankWidths = AQUARIUM_TANK_WIDTHS,
		tankDepths = AQUARIUM_TANK_DEPTHS,
		basePad = AQUARIUM_BASE_PAD,
		eastEdgeMcX = AQUARIUM_EAST_EDGE_MCX,
		centerMcZ = AQUARIUM_CENTER_MCZ,
		getCenterMcX = getAquariumCenterMcX,
		getTankCFrame = getAquariumTankCFrame,
		computeSwimmerFitScale = computeAquariumFitScale,
		bonusByRarity = {
			Common = 0.005,    -- +0.5%
			Uncommon = 0.01,   -- +1%
			Rare = 0.02,       -- +2%
			Epic = 0.05,       -- +5%
			Legendary = 0.10,  -- +10%
			Mythic = 0.18,     -- +18%
		},
		levels = {
			{
				level = 1,
				capacity = 4,
				price = 0,
				maxBonus = 0.10, -- up to +10% Market earnings!
				label = "Starter Glass Tank",
				desc = "Holds 4 fish • Up to +10% Market Bonus",
			},
			{
				level = 2,
				capacity = 8,
				price = 2500,
				maxBonus = 0.20, -- up to +20%
				label = "Reef Aquarium",
				desc = "Holds 8 fish • Coral & bubbles • Up to +20% Market Bonus",
			},
			{
				level = 3,
				capacity = 14,
				price = 11000,
				maxBonus = 0.35, -- up to +35%
				label = "Grand Coral Tank",
				desc = "Holds 14 fish • Sunken chest & kelp • Up to +35% Market Bonus",
			},
			{
				level = 4,
				capacity = 24,
				price = 80000,
				maxBonus = 0.50, -- up to +50%
				label = "Royal Oceanarium",
				desc = "Holds 24 fish • Golden oceanarium • Up to +50% Market Bonus",
			},
		},
	},

	-- Purchasable 4-Tier 3D MagicaVoxel Harbor Storage Chest on every plot!
	-- Starts unowned (Lv.0 Pad). Owning a Chest (Lv.1+) + Boat Tier 3+ (Trawler / SolarYacht / RoyalSchooner) unlocks the Offshore Ghost Courier Boat!
	Chest = {
		deliveryCooldownSeconds = 12,
		minCourierBoatOrder = 3, -- Strictly requires Boat Tier 3+ (Trawler / SolarYacht / RoyalSchooner) + owned Chest!
		interactRange = 24,
		offset = CHEST_OFFSET_LOCAL,
		yawDeg = CHEST_YAW_DEG,
		getChestCFrame = getStorageChestCFrame,
		levels = {
			{
				level = 1,
				capacity = 40,
				price = 2500,
				pearlCost = 0,
				label = "Wooden Harbor Chest",
				desc = "Stores 40 extra fish on your plot • Unlocks Offshore Ghost Courier (with Boat Lv.3+)",
			},
			{
				level = 2,
				capacity = 100,
				price = 12000,
				pearlCost = 0,
				label = "Ironbound Sea Locker",
				desc = "Stores 100 extra fish • Heavy steel-banded timber locker",
			},
			{
				level = 3,
				capacity = 220,
				price = 45000,
				pearlCost = 2,
				label = "Captain's Golden Vault",
				desc = "Stores 220 extra fish • Gilded mahogany vault with harbor lantern",
			},
			{
				level = 4,
				capacity = 450,
				price = 160000,
				pearlCost = 8,
				label = "Abyssal Relic Vault",
				desc = "Stores 450 extra fish • Monumental Atlantean chest vault",
			},
		},
	},

	Market = {
		stockCapacity = 5, -- default Level 1 fallback (dynamic per customerLevel below!)
		maxDisplayModels = 12, -- max 3D brick fish models shown on counter simultaneously
		walkSeconds = 3.0, -- NPC walk time from entrance -> counter
		exitSeconds = 3.2, -- NPC walk time from counter -> exit
		firstCustomerDelay = 1.5, -- fast first sale for the guided quest
		maxActiveCustomersPerPlot = 3,
		multiBuyThreshold = 8, -- legacy threshold preserved; stall-scaled bulk & Big Sales below drive dynamic hauls!
		-- 10 distinct Market Stall upgrade tiers: every tier visibly grows in physical scale + bigger stack size + faster customers + bigger Bulk/Big Sales!
		customerLevels = {
			{
				level = 1,
				interval = 4.2,
				stockCapacity = 6,
				maxSlots = 3,
				normalBuyRange = { 1, 2 },
				bigSaleChance = 0.16,
				bigSaleMin = 3,
				bigSaleMaxFraction = 0.65,
				vipMaxBuy = 1,
				price = 0,
				label = "Harbor Fish Stall",
				designDesc = "Compact blue-striped harbor canopy & crushed-ice stall • Stack 6 fish • Big Orders up to 4!",
			},
			{
				level = 2,
				interval = 3.5,
				stockCapacity = 10,
				maxSlots = 3,
				normalBuyRange = { 1, 3 },
				bigSaleChance = 0.20,
				bigSaleMin = 4,
				bigSaleMaxFraction = 0.70,
				vipMaxBuy = 1,
				price = 1000,
				label = "Captain's Wharf Stall",
				designDesc = "Ship's wheel roof, multi-wing canopy, hanging lanterns & anchor • Stack 10 fish • Big Orders up to 7!",
			},
			{
				level = 3,
				interval = 2.9,
				stockCapacity = 15,
				maxSlots = 3,
				normalBuyRange = { 2, 4 },
				bigSaleChance = 0.23,
				bigSaleMin = 6,
				bigSaleMaxFraction = 0.75,
				vipMaxBuy = 1,
				price = 3800,
				label = "Commodore's Pier Market",
				designDesc = "Double-layer canopy, ship wheel crest, sail flag, 5 lanterns & expanded pier • Stack 15 fish • Big Orders up to 11!",
			},
			{
				level = 4,
				interval = 2.5,
				stockCapacity = 20,
				maxSlots = 3,
				normalBuyRange = { 2, 5 },
				bigSaleChance = 0.26,
				bigSaleMin = 8,
				bigSaleMaxFraction = 0.80,
				vipMaxBuy = 2,
				price = 11500,
				label = "Admiral's Watchtower Market",
				designDesc = "Watchtower cabin, crow's nest sail flag, twin seagulls, 6 lanterns & grand pier • Stack 20 fish • Big Orders up to 16!",
			},
			{
				level = 5,
				interval = 2.1,
				stockCapacity = 26,
				maxSlots = 4,
				normalBuyRange = { 3, 6 },
				bigSaleChance = 0.29,
				bigSaleMin = 11,
				bigSaleMaxFraction = 0.85,
				vipMaxBuy = 3,
				price = 28000,
				label = "Grand Lighthouse Market",
				designDesc = "Lighthouse beacon tower, grand entrance arch, flagship sail, triple canopy & rowboat • Stack 26 fish • Big Orders up to 22!",
			},
			{
				level = 6,
				interval = 1.85,
				stockCapacity = 32,
				maxSlots = 4,
				normalBuyRange = { 3, 8 },
				bigSaleChance = 0.32,
				bigSaleMin = 14,
				bigSaleMaxFraction = 0.90,
				vipMaxBuy = 4,
				price = 60000,
				label = "Oceanic Bazaar",
				designDesc = "Walkable 2-story Mythic Bazaar, interior Sea-Chart hall, Aqua Beacon, Golden Marlin Arch & Rear Fountain • Stack 32 fish • Big Orders up to 29!",
			},
			{
				level = 7,
				interval = 1.60,
				stockCapacity = 40,
				maxSlots = 4,
				normalBuyRange = { 4, 9 },
				bigSaleChance = 0.35,
				bigSaleMin = 18,
				bigSaleMaxFraction = 0.92,
				vipMaxBuy = 5,
				price = 135000,
				label = "Celestial Aquarium",
				designDesc = "Walkable 2-story Divine Sanctuary, Celestial Whale, Glass Aquarium Dome, 4 Jellyfish Lanterns & Aqua Spire • Stack 40 fish • Big Orders up to 37!",
			},
			{
				level = 8,
				interval = 1.38,
				stockCapacity = 50,
				maxSlots = 5,
				normalBuyRange = { 5, 11 },
				bigSaleChance = 0.38,
				bigSaleMin = 24,
				bigSaleMaxFraction = 0.95,
				vipMaxBuy = 6,
				price = 260000,
				pearlCost = 10,
				label = "Oceanic Emporium",
				designDesc = "Monumental 2-story palace, Dual Reef Aquariums, Luxury Lounge, Celestial Marlin & Aqua Dome • Stack 50 fish • Big Orders up to 48!",
			},
			{
				level = 9,
				interval = 1.15,
				stockCapacity = 62,
				maxSlots = 5,
				normalBuyRange = { 6, 14 },
				bigSaleChance = 0.40,
				bigSaleMin = 32,
				bigSaleMaxFraction = 1.00,
				vipMaxBuy = 7,
				price = 480000,
				pearlCost = 16,
				label = "Ethereal Marine Sanctuary",
				designDesc = "Walkable 3-story sanctuary, Whale-Bone Arches, Celestial Jellyfish Dome, Ethereal Spire & Deep Rear Coral Fountain • Stack 62 fish • Full-Stall Big Sweeps!",
			},
			{
				level = 10,
				interval = 0.95,
				stockCapacity = 75,
				maxSlots = 5,
				normalBuyRange = { 8, 16 },
				bigSaleChance = 0.45,
				bigSaleMin = 42,
				bigSaleMaxFraction = 1.00,
				vipMaxBuy = 8,
				price = 900000,
				pearlCost = 26,
				requiredFishId = "CelestialWhale",
				label = "The Oceanic Atlas",
				designDesc = "Walkable 3-story Mythic Citadel, Colossal Atlas Whale, Infinity Mega Dome, Orbital Spire & Infinity Waterfalls • Requires Mythic Celestial Whale • Stack 75 fish • Full-Stall Big Sweeps!",
			},
		},
	},

	-- Timed Auto-Idle Boosts (unlocked at Lv.12, bought ONLY at the Harbor Quartermaster, up to 12h cap — strictly for in-game idle Auto-Stock & Auto-Collect!)
	AutoCollectPasses = (function()
		local packs = {
			{
				id = "AutoCollect1h",
				displayName = "1-Hour Auto-Idle Boost",
				shortLabel = "+1 Hour",
				durationSeconds = 3600,
				price = 2500,
				pearlCost = 1,
				isRobux = false,
				description = "In-game idle Auto-Stock & Auto-Collect Cash straight to Wallet for 1h (Limit: 1/day, non-stacking).",
			},
			{
				id = "AutoCollect4h",
				displayName = "4-Hour Auto-Idle Boost",
				shortLabel = "+4 Hours",
				durationSeconds = 14400,
				price = 8500,
				pearlCost = 3,
				isRobux = false,
				description = "In-game idle Auto-Stock & Auto-Collect Cash straight to Wallet for 4h (Limit: 1/day, non-stacking).",
			},
			{
				id = "AutoCollect12h",
				displayName = "12-Hour Auto-Idle Boost",
				shortLabel = "+12 Hours",
				durationSeconds = 12 * 3600,
				price = 0,
				pearlCost = 0,
				isRobux = true,
				description = "Repeatable 12-hour in-game idle Auto-Stock & Auto-Collect Cash straight to Wallet (stacks up to 12h MAX)!",
			},
		}
		local byId: { [string]: any } = {}
		for _, p in ipairs(packs) do
			byId[p.id] = p
		end
		return {
			maxDurationSeconds = 12 * 3600, -- Hard 12-hour ceiling (43,200s) for Robux refills
			minAddBufferSeconds = 900, -- Prevent wasted Robux buys when within 15m of the 12h cap
			dailyPerPackLimit = 1,
			Packs = packs,
			ById = byId,
		}
	end)(),

	-- Timed 2x Cash Boost (sold EXCLUSIVELY at your plot's Harbor Quartermaster Merchant with Coins + Pearls, 1/day non-stacking!)
	DoubleCashPasses = (function()
		local packs = {
			{
				id = "DoubleCash1h",
				displayName = "1-Hour 2× Cash Boost",
				shortLabel = "+1 Hour",
				durationSeconds = 3600,
				price = 20000,
				pearlCost = 6,
				description = "Sold exclusively by your Harbor Quartermaster! Doubles (2×) all fish sale payouts for 1 hour (Limit: 1/day, non-stacking).",
			},
		}
		local byId: { [string]: any } = {}
		for _, p in ipairs(packs) do
			byId[p.id] = p
		end
		return {
			multiplier = 2.0,
			maxDurationSeconds = 1 * 3600, -- Non-stacking 1-hour duration (3,600s)
			minAddBufferSeconds = 0,
			dailyPerPackLimit = 1,
			Packs = packs,
			ById = byId,
		}
	end)(),

	Interaction = {
		bucketRange = 16,
		marketRange = 38,
		cashRange = 16,
		-- Client visual trigger radii (slightly tighter than server validation for smooth UX)
		rodSpotClientRadius = 7.5,
		bucketClientRadius = 8.5,
		marketClientRadius = 11.5,
		-- Server validation radii
		rodSpotUpgradeRange = 12,
		bucketUpgradeRange = 13,
		marketUpgradeRange = 32,
		harborShopRange = 26,
		teleportHomeCooldown = 3.0,
	},
}
