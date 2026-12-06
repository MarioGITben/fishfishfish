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
		intervalSeconds = 8, -- base Lv1 interval (upgraded tiers fish faster!)
		spotPrices = { 800, 5000, 24000 }, -- rod spots #1, #2, #3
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
				interval = 8.0,
				luck = 1.0,
				shaftColor = Color3.fromRGB(204, 134, 62),
				accentColor = Color3.fromRGB(255, 222, 112),
			},
			TealSpinner = {
				tier = 2,
				rodId = "TealSpinner",
				label = "Teal Spinner Auto Rod",
				price = 900,
				interval = 7.0,
				luck = 1.25,
				shaftColor = Color3.fromRGB(46, 198, 226),
				accentColor = Color3.fromRGB(220, 252, 255),
			},
			CoralStriker = {
				tier = 3,
				rodId = "CoralStriker",
				label = "Coral Striker Auto Rod",
				price = 3000,
				interval = 6.0,
				luck = 1.55,
				shaftColor = Color3.fromRGB(255, 108, 166),
				accentColor = Color3.fromRGB(72, 232, 214),
			},
			CaptainRod = {
				tier = 4,
				rodId = "CaptainRod",
				label = "Harbor Captain Auto Rod",
				price = 10000,
				interval = 5.0,
				luck = 1.95,
				shaftColor = Color3.fromRGB(44, 88, 178),
				accentColor = Color3.fromRGB(255, 206, 48),
			},
			GoldenBrickRod = {
				tier = 5,
				rodId = "GoldenBrickRod",
				label = "Golden Brick Auto Rod",
				price = 40000,
				interval = 4.0,
				luck = 2.5,
				shaftColor = Color3.fromRGB(255, 196, 36),
				accentColor = Color3.fromRGB(255, 248, 174),
			},
			PrismaticIndexRod = {
				tier = 6,
				rodId = "PrismaticIndexRod",
				label = "Prismatic Master Auto Rod",
				price = 36000,
				interval = 3.4,
				luck = 2.85,
				shaftColor = Color3.fromRGB(216, 92, 255),
				accentColor = Color3.fromRGB(72, 238, 255),
			},
		},
		tiers = {
			{
				tier = 1,
				rodId = "StarterRod",
				label = "Wooden Pier Auto Rod",
				price = 0,
				interval = 8.0,
				luck = 1.0,
				shaftColor = Color3.fromRGB(204, 134, 62),
				accentColor = Color3.fromRGB(255, 222, 112),
			},
			{
				tier = 2,
				rodId = "TealSpinner",
				label = "Teal Spinner Auto Rod",
				price = 900,
				interval = 7.0,
				luck = 1.25,
				shaftColor = Color3.fromRGB(46, 198, 226),
				accentColor = Color3.fromRGB(220, 252, 255),
			},
			{
				tier = 3,
				rodId = "CoralStriker",
				label = "Coral Striker Auto Rod",
				price = 3000,
				interval = 6.0,
				luck = 1.55,
				shaftColor = Color3.fromRGB(255, 108, 166),
				accentColor = Color3.fromRGB(72, 232, 214),
			},
			{
				tier = 4,
				rodId = "CaptainRod",
				label = "Harbor Captain Auto Rod",
				price = 10000,
				interval = 5.0,
				luck = 1.95,
				shaftColor = Color3.fromRGB(44, 88, 178),
				accentColor = Color3.fromRGB(255, 206, 48),
			},
			{
				tier = 5,
				rodId = "GoldenBrickRod",
				label = "Golden Brick Auto Rod",
				price = 40000,
				interval = 4.0,
				luck = 2.5,
				shaftColor = Color3.fromRGB(255, 196, 36),
				accentColor = Color3.fromRGB(255, 248, 174),
			},
			{
				tier = 6,
				rodId = "PrismaticIndexRod",
				label = "Prismatic Master Auto Rod",
				price = 36000,
				interval = 3.4,
				luck = 2.85,
				shaftColor = Color3.fromRGB(216, 92, 255),
				accentColor = Color3.fromRGB(72, 238, 255),
			},
		},
	},

	Bucket = {
		levels = {
			{ level = 1, capacity = 10, price = 0, label = "Small Harbor Bucket (10)" },
			{ level = 2, capacity = 20, price = 2500, label = "Striped Bait Tub (20)" },
			{ level = 3, capacity = 40, price = 12000, label = "Golden Mega Fish Tub (40)" },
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

	Market = {
		stockCapacity = 5, -- default Level 1 fallback (dynamic per customerLevel below!)
		maxDisplayModels = 12, -- max 3D brick fish models shown on counter simultaneously
		walkSeconds = 3.0, -- NPC walk time from entrance -> counter
		exitSeconds = 3.2, -- NPC walk time from counter -> exit
		firstCustomerDelay = 1.5, -- fast first sale for the guided quest
		maxActiveCustomersPerPlot = 3,
		multiBuyThreshold = 8, -- with 8+ stocked, customer may buy 2-3 fish at once
		-- 10 distinct Market Stall upgrade tiers: every tier visibly grows in physical scale + bigger stack size + faster customers!
		customerLevels = {
			{
				level = 1,
				interval = 5.0,
				stockCapacity = 5,
				price = 0,
				label = "Harbor Fish Stall",
				designDesc = "Compact blue-striped harbor canopy & crushed-ice stall • Stack 5 fish",
			},
			{
				level = 2,
				interval = 4.2,
				stockCapacity = 8,
				price = 1200,
				label = "Captain's Wharf Stall",
				designDesc = "Ship's wheel roof, multi-wing canopy, hanging lanterns & anchor • Stack 8 fish • 4.2s!",
			},
			{
				level = 3,
				interval = 3.5,
				stockCapacity = 12,
				price = 4500,
				label = "Commodore's Pier Market",
				designDesc = "Double-layer canopy, ship wheel crest, sail flag, 5 lanterns & expanded pier • Stack 12 fish • 3.5s!",
			},
			{
				level = 4,
				interval = 3.0,
				stockCapacity = 16,
				price = 14000,
				label = "Admiral's Watchtower Market",
				designDesc = "Watchtower cabin, crow's nest sail flag, twin seagulls, 6 lanterns & grand pier • Stack 16 fish • 3.0s!",
			},
			{
				level = 5,
				interval = 2.6,
				stockCapacity = 22,
				price = 35000,
				label = "Grand Lighthouse Market",
				designDesc = "Lighthouse beacon tower, grand entrance arch, flagship sail, triple canopy & rowboat • Stack 22 fish • 2.6s!",
			},
			{
				level = 6,
				interval = 2.2,
				stockCapacity = 28,
				price = 75000,
				label = "Oceanic Bazaar",
				designDesc = "Walkable 2-story Mythic Bazaar, interior Sea-Chart hall, Aqua Beacon, Golden Marlin Arch & Rear Fountain • Stack 28 fish • 2.2s!",
			},
			{
				level = 7,
				interval = 1.9,
				stockCapacity = 36,
				price = 160000,
				label = "Celestial Aquarium",
				designDesc = "Walkable 2-story Divine Sanctuary, Celestial Whale, Glass Aquarium Dome, 4 Jellyfish Lanterns & Aqua Spire • Stack 36 fish • 1.9s!",
			},
			{
				level = 8,
				interval = 1.6,
				stockCapacity = 45,
				price = 320000,
				pearlCost = 10,
				label = "Oceanic Emporium",
				designDesc = "Monumental 2-story palace, Dual Reef Aquariums, Luxury Lounge, Celestial Marlin & Aqua Dome • Stack 45 fish • 1.6s!",
			},
			{
				level = 9,
				interval = 1.35,
				stockCapacity = 56,
				price = 600000,
				pearlCost = 18,
				label = "Ethereal Marine Sanctuary",
				designDesc = "Walkable 3-story sanctuary, Whale-Bone Arches, Celestial Jellyfish Dome, Ethereal Spire & Deep Rear Coral Fountain • Stack 56 fish • 1.35s!",
			},
			{
				level = 10,
				interval = 1.15,
				stockCapacity = 70,
				price = 1100000,
				pearlCost = 30,
				requiredFishId = "CelestialWhale",
				label = "The Oceanic Atlas",
				designDesc = "Walkable 3-story Mythic Citadel, Colossal Atlas Whale, Infinity Mega Dome, Orbital Spire & Infinity Waterfalls • Requires Mythic Celestial Whale • Stack 70 fish • 1.15s!",
			},
		},
	},

	-- Timed Auto-Collect Passes (unlocked at Lv.12, bought ONLY with Cash + Pearls at the Harbor Quartermaster, up to 8h cap — strictly for in-game idle Auto-Stock & Auto-Collect!)
	AutoCollectPasses = (function()
		local packs = {
			{
				id = "AutoCollect1h",
				displayName = "1-Hour Auto-Idle Pass",
				shortLabel = "+1 Hour",
				durationSeconds = 3600,
				price = 2500,
				pearlCost = 1,
				description = "In-game idle automation: Auto-Stocks bucket fish & Auto-Collects stall cash straight to Wallet for 1h!",
			},
			{
				id = "AutoCollect4h",
				displayName = "4-Hour Auto-Idle Pass",
				shortLabel = "+4 Hours",
				durationSeconds = 14400,
				price = 8500,
				pearlCost = 3,
				description = "Best value! In-game idle Auto-Stock & Auto-Collect Cash straight to Wallet for 4 hours (stacks up to 8h).",
			},
			{
				id = "AutoCollect8h",
				displayName = "8-Hour Auto-Idle Pass",
				shortLabel = "+8 Hours (MAX)",
				durationSeconds = 28800,
				price = 15000,
				pearlCost = 5,
				description = "Full 8-hour in-game idle Auto-Stock & Auto-Collect Cash coverage! (Upgrade Offline Cap at the Harbor Shop.)",
			},
		}
		local byId: { [string]: any } = {}
		for _, p in ipairs(packs) do
			byId[p.id] = p
		end
		return {
			maxDurationSeconds = 8 * 3600, -- Hard 8-hour ceiling (28,800s)
			minAddBufferSeconds = 900, -- Prevent wasted buys when within 15m of the 8h cap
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
