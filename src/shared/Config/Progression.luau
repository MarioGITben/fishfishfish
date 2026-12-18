--!strict

-- Central progression tuning: player-level gates, XP curve, waiting-time knobs, level-up rewards
-- and bad-luck protection. EVERY slow-progression knob lives here so a hotfix can relax the
-- game without touching logic. Numbers were tuned with tools/pacing_sim.py.
-- NOTE: this module must NOT require other configs (Rods/Bags/... require it).

local Progression = {}

-- Master switch: false => all level gates read as Lv.1 (waiting-time knobs stay in Wait.*)
Progression.Enabled = true

Progression.MaxLevel = 65

-- XP needed to go from `level` to `level + 1` (gentle early, steep grindy mid/late)
-- L1->2 = 110, L10 cum = 11,260, L20 cum = 89,175, L40 cum = 764,695, L65 cum = 3,608,215
function Progression.xpForNextLevel(level: number): number
	local l = math.max(1, math.floor(level))
	return math.floor((45 + 60 * l ^ 1.55 + 5.2 * l ^ 2.45) / 5 + 0.5) * 5
end

-- Pure total XP delta across 0, 1, or multiple level-ups (used by HUD XP count-up & unit tests)
function Progression.computeXpDelta(fromLevel: number, fromXp: number, toLevel: number, toXp: number): number
	local fl = math.clamp(math.floor(fromLevel), 1, Progression.MaxLevel)
	local tl = math.clamp(math.floor(toLevel), 1, Progression.MaxLevel)
	local fx = math.max(0, math.floor(fromXp))
	local tx = math.max(0, math.floor(toXp))
	if tl < fl then
		return 0
	elseif tl == fl then
		return math.max(0, tx - fx)
	end
	local total = math.max(0, Progression.xpForNextLevel(fl) - fx)
	for lvl = fl + 1, tl - 1 do
		total += Progression.xpForNextLevel(lvl)
	end
	if tl < Progression.MaxLevel then
		total += tx
	end
	return total
end

-- Idle income earns reduced XP so AFK can't out-level active fishing. Manual catches are full XP.
Progression.XpMultiplierBySource = {
	Rod = 1.0,
	AutoRod = 0.20,
	Net = 0.12,
} :: { [string]: number }

-- Sale XP bonus: active rod fish earn 25% rarity catch XP on sale; AFK sources earn sharply reduced sale XP.
Progression.SaleXpRatio = 0.25
Progression.SaleXpRatioBySource = {
	Rod = 0.25,
	AutoRod = 0.06,
	Net = 0.04,
} :: { [string]: number }

-- Minimum PLAYER level required. Checked on the server; clients only mirror it for UI.
Progression.Gates = {
	Rod = { StarterRod = 1, TealSpinner = 3, CoralStriker = 8, CaptainRod = 15, GoldenBrickRod = 25 },
	Bag = { PocketBucket = 1, CanvasSack = 1, WoodenCrate = 6, CoolerBox = 14, CargoContainer = 24 },
	Boat = { Rowboat = 10, Motorboat = 20, Trawler = 32, SolarYacht = 34, RoyalSchooner = 38 },
	Net = { HarborTrawlNet = 4 },
	AutoRodSpot = { 1, 12, 22 }, -- by spot number
	BucketLevel = { [2] = 7, [3] = 16 }, -- by TARGET level
	CustomerLevel = {
		[2] = 4,
		[3] = 8,
		[4] = 12,
		[5] = 16,
		[6] = 20,
		[7] = 25,
		[8] = 30,
		[9] = 35,
		[10] = 40,
	},
	AquariumLevel = { [2] = 8, [3] = 17, [4] = 27 },
	ChestLevel = { [1] = 4, [2] = 10, [3] = 18, [4] = 28 }, -- Lv.1 buyable at Lv.4, Lv.2..4 upgrades
	RodUpgradeLevel = { [2] = 5, [3] = 12, [4] = 20, [5] = 30 }, -- by TARGET upgrade level
	Zone = { MythicZone = 25 },
	Automation = { AutoStock = 8, AutoCollectCash = 12 },
	Bait = { PierWorms = 1, GlowingShrimp = 10, SpicedSquid = 16, GoldenLure = 24, LeviathanChum = 32 },
	Potion = { LuckPotion = 1, MegaLuckPotion = 12, SovereignLuckElixir = 22, AbyssalMythicElixir = 32 },
} :: { [string]: { [any]: number } }

-- Waiting-time knobs
Progression.Wait = {
	BiteDelayScale = 1.75, -- x every rod's bite delay (and filter re-bite delay)
	BiteDelayFloorMin = 0.8,
	BiteDelayFloorMax = 1.7,
	CastCooldownSeconds = 1.5, -- lockout after a cast ends (catch / escape / snap / filter skip)
	AutoRodIntervalScale = 1.45,
	AutoRodMinInterval = 1.8,
	NetIntervalScale = 1.35,
	OfflineSecondsPerRodCatch = 210,
	OfflineSecondsPerNetCatch = 240,
}

-- Level-up payoff: small coin gift + a Pearl every `pearlEvery` levels
Progression.LevelUpReward = {
	coinsPerLevel = 25,
	pearlEvery = 5,
}

-- Bad-luck protection: after `threshold` manual catches with no Rare+, Rare/Epic weights ramp up
-- (+rampPerCatch each extra catch, capped at maxMult) and reset the moment a Rare+ lands.
Progression.BadLuck = {
	threshold = 40,
	rampPerCatch = 0.03,
	maxMult = 2.0,
}

function Progression.getBadLuckMultiplier(dryStreak: number): number
	local cfg = Progression.BadLuck
	local extra = math.max(0, math.floor(dryStreak) - cfg.threshold)
	return math.min(cfg.maxMult, 1 + extra * cfg.rampPerCatch)
end

-- category: "Rod" | "Bag" | "Boat" | "Net" | "AutoRod" | "BucketUpgrade" | "CustomerUpgrade"
--           | "Aquarium" | "RodUpgrade" | "Zone"
-- key: item id (string) or TARGET level / spot number (number)
function Progression.getRequiredLevel(category: string, key: any): number
	if not Progression.Enabled then
		return 1
	end
	local g = Progression.Gates
	local v: number? = nil
	if category == "Rod" then
		v = g.Rod[key]
	elseif category == "Bag" then
		v = g.Bag[key]
	elseif category == "Boat" then
		v = g.Boat[key]
	elseif category == "Net" then
		v = g.Net[key]
	elseif category == "AutoRod" then
		v = g.AutoRodSpot[tonumber(key) or 0]
	elseif category == "BucketUpgrade" then
		v = g.BucketLevel[tonumber(key) or 0]
	elseif category == "CustomerUpgrade" then
		v = g.CustomerLevel[tonumber(key) or 0]
	elseif category == "Aquarium" then
		v = g.AquariumLevel[tonumber(key) or 0]
	elseif category == "ChestUpgrade" then
		v = g.ChestLevel[tonumber(key) or 0]
	elseif category == "RodUpgrade" then
		v = g.RodUpgradeLevel[tonumber(key) or 0]
	elseif category == "Zone" then
		v = g.Zone[key]
	elseif category == "Automation" then
		v = g.Automation[key]
	elseif category == "Bait" then
		v = if g.Bait then g.Bait[key] else nil
	elseif category == "Potion" then
		v = if g.Potion then g.Potion[key] else nil
	end
	return math.max(1, v or 1)
end

function Progression.isUnlocked(category: string, key: any, playerLevel: number): boolean
	return playerLevel >= Progression.getRequiredLevel(category, key)
end

-- "Requires Level 15 (you are Lv.9)" or nil when unlocked
function Progression.describeLock(category: string, key: any, playerLevel: number): string?
	local need = Progression.getRequiredLevel(category, key)
	if playerLevel >= need then
		return nil
	end
	return string.format("Requires Level %d (you are Lv.%d)", need, playerLevel)
end

local function prettify(id: string): string
	return (string.gsub(id, "(%l)(%u)", "%1 %2"))
end

-- Everything that becomes available at exactly `level` (for level-up toasts / next-goal line)
function Progression.getUnlocksAtLevel(level: number): { string }
	local out: { string } = {}
	if not Progression.Enabled then
		return out
	end
	local g = Progression.Gates
	for id, lv in pairs(g.Rod) do
		if lv == level and level > 1 then
			table.insert(out, prettify(id))
		end
	end
	for id, lv in pairs(g.Bag) do
		if lv == level and level > 1 then
			table.insert(out, prettify(id))
		end
	end
	for id, lv in pairs(g.Boat) do
		if lv == level then
			table.insert(out, prettify(id))
		end
	end
	for id, lv in pairs(g.Net) do
		if lv == level then
			table.insert(out, prettify(id))
		end
	end
	for spot, lv in pairs(g.AutoRodSpot) do
		if lv == level then
			table.insert(out, string.format("Auto-Rod Spot #%d", spot))
		end
	end
	for lvl, lv in pairs(g.BucketLevel) do
		if lv == level then
			table.insert(out, string.format("Harbor Bucket Lv.%d", lvl))
		end
	end
	for lvl, lv in pairs(g.CustomerLevel) do
		if lv == level then
			table.insert(out, string.format("Market Stall Lv.%d", lvl))
		end
	end
	for lvl, lv in pairs(g.AquariumLevel) do
		if lv == level then
			table.insert(out, string.format("Aquarium Lv.%d", lvl))
		end
	end
	if g.ChestLevel then
		for lvl, lv in pairs(g.ChestLevel) do
			if lv == level then
				table.insert(out, if lvl == 1 then "Harbor Storage Chest" else string.format("Storage Chest Lv.%d", lvl))
			end
		end
	end
	for lvl, lv in pairs(g.RodUpgradeLevel) do
		if lv == level then
			table.insert(out, string.format("Rod Upgrade Lv.%d", lvl))
		end
	end
	for id, lv in pairs(g.Zone) do
		if lv == level then
			table.insert(out, prettify(id))
		end
	end
	if g.Automation then
		if g.Automation.AutoStock == level then
			table.insert(out, "🤖 Auto-Stocking (Stall)")
		end
		if g.Automation.AutoCollectCash == level then
			table.insert(out, "💰 Auto-Collect Passes (Quartermaster)")
		end
	end
	if g.Bait then
		for id, lv in pairs(g.Bait) do
			if lv == level and level > 1 then
				table.insert(out, prettify(id) .. " Bait")
			end
		end
	end
	if g.Potion then
		for id, lv in pairs(g.Potion) do
			if lv == level and level > 1 then
				table.insert(out, prettify(id))
			end
		end
	end
	table.sort(out)
	return out
end

-- Next level (> playerLevel) that unlocks something, plus what it unlocks; nil if none left
function Progression.getNextUnlock(playerLevel: number): (number?, { string }?)
	for lvl = playerLevel + 1, Progression.MaxLevel do
		local list = Progression.getUnlocksAtLevel(lvl)
		if #list > 0 then
			return lvl, list
		end
	end
	return nil, nil
end

-- Coins/Pearls granted on reaching `newLevel`
function Progression.getLevelUpReward(newLevel: number): (number, number)
	local cfg = Progression.LevelUpReward
	local pearls = 0
	if newLevel % cfg.pearlEvery == 0 then
		pearls = if newLevel >= 50 then 2 else 1
	end
	return cfg.coinsPerLevel * newLevel, pearls
end

-- Highest gate among items a legacy save already owns (so migration never strands owners).
-- data fields: rods, boats, bag, nets, bucketLevel, customerLevel, aquariumLevel, autoRods, rodLevels
function Progression.computeLegacyLevelFloor(data: any): number
	local floorLevel = 1
	local function bump(category: string, key: any)
		floorLevel = math.max(floorLevel, Progression.getRequiredLevel(category, key))
	end
	if type(data) ~= "table" then
		return 1
	end
	for id, owned in pairs(if type(data.rods) == "table" then data.rods else {}) do
		if owned then
			bump("Rod", id)
		end
	end
	for id, owned in pairs(if type(data.boats) == "table" then data.boats else {}) do
		if owned then
			bump("Boat", id)
		end
	end
	for id, owned in pairs(if type(data.nets) == "table" then data.nets else {}) do
		if owned then
			bump("Net", id)
		end
	end
	if type(data.bag) == "string" then
		bump("Bag", data.bag)
	end
	for spot = 1, math.floor(tonumber(data.autoRods) or 0) do
		bump("AutoRod", spot)
	end
	for lvl = 2, math.floor(tonumber(data.bucketLevel) or 1) do
		bump("BucketUpgrade", lvl)
	end
	for lvl = 2, math.floor(tonumber(data.customerLevel) or 1) do
		bump("CustomerUpgrade", lvl)
	end
	for lvl = 2, math.floor(tonumber(data.aquariumLevel) or 1) do
		bump("Aquarium", lvl)
	end
	for _, lvl in pairs(if type(data.rodLevels) == "table" then data.rodLevels else {}) do
		for target = 2, math.floor(tonumber(lvl) or 1) do
			bump("RodUpgrade", target)
		end
	end
	return math.min(floorLevel, Progression.MaxLevel)
end

return Progression
