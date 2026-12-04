--!strict

-- Server-authoritative player data with DataStore UpdateAsync session locking.
-- Schema v3: adds Boat ownership & equippedBoat, Shark tutorial/death tracking,
-- Achievements/Badges, Treasure Cove cooldown, and Comfort Settings (sfx/music/shake).

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local BagsConfig = require(Shared.Config.Bags)
local HarborConfig = require(Shared.Config.Harbor)
local BoatsConfig = require(Shared.Config.Boats)
local BadgesConfig = require(Shared.Config.Badges)
local RodsConfig = require(Shared.Config.Rods)
local BaitConfig = require(Shared.Config.Bait)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local RarityConfig = require(Shared.Config.Rarity)
local TitlesConfig = require(Shared.Config.Titles)
local FishConfig = require(Shared.Config.Fish)
local TradeConfig = require(Shared.Config.Trade)
local Format = require(Shared.Util.Format)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

export type CaughtFish = {
	uid: string,
	fishId: string,
	rarity: string,
	mutation: string?,
	mutations: { string }?, -- up to 2 stacked mutations (additive multiplier)
	weight: number,
	value: number,
	source: "Rod" | "AutoRod" | "Net",
	locked: boolean?, -- protects prized Rare+ fish from Stock All / Quick-Sell!
}

export type BountyData = {
	fishId: string,
	rarity: string,
	reward: number,
	completedCount: number,
}

export type PlayerSettings = {
	sfx: boolean,
	music: boolean,
	shake: boolean,
}

export type ActiveLuckBoost = {
	potionId: string,
	label: string,
	bonus: number,
	expiresAt: number,
}

export type TradeListing = {
	listingId: string,
	itemType: "Fish" | "Potion",
	price: number,
	listedAt: number,
	fish: CaughtFish?,
	potionId: string?,
}

export type PlayerData = {
	schemaVersion: number,
	money: number,
	pearls: number,
	firstRarePearlGranted: boolean,
	dailyStreak: number,
	lastDailyClaim: number,
	potions: { [string]: number },
	activeLuckBoost: ActiveLuckBoost?,
	catchFilter: { [string]: boolean },
	equippedTitle: string,
	bait: { [string]: number },
	equippedBait: string?,
	claimedIndexMilestones: { [string]: boolean },
	marketPressure: { [string]: { stacks: number, lastSale: number } },
	seenHints: { [string]: boolean },
	processedReceipts: { string },
	lastVipCall: number,
	xp: number,
	level: number,
	rods: { [string]: boolean },
	rodLevels: { [string]: number }, -- Permanent upgrade level (1..5) per owned rod!
	equippedRod: string,
	boats: { [string]: boolean },
	equippedBoat: string?,
	sharkWarned: boolean,
	sharkDeaths: number,
	badges: { [string]: boolean },
	lastTreasureClaim: number,
	settings: PlayerSettings,
	autoRods: number,
	autoRodTier: number,
	autoRodRods: { [number]: string }, -- independent rodId per planted Auto Rod spot (1..3)!
	bucketLevel: number,
	bucketContents: { CaughtFish },
	aquariumLevel: number,
	aquariumContents: { CaughtFish },
	tradeListings: { TradeListing },
	tradeStallTagline: string,
	marketStock: { CaughtFish },
	registerCash: number,
	customerLevel: number,
	hasEverStocked: boolean,
	nets: { [string]: boolean },
	bag: string,
	bagContents: { CaughtFish },
	zones: { [string]: boolean },
	index: { [string]: { caught: number, bestWeight: number, mutations: { [string]: boolean } } },
	questStep: number,
	questProgress: number,
	missions: { [string]: number },
	bounty: BountyData?,
	offlineCapHours: number,
	lastOnline: number,
	stats: {
		totalCatches: number,
		totalEarned: number,
	},
}

local STORE_NAME = "RunAFishingHarbor_v1"
local CURRENT_SCHEMA_VERSION = 7
local SESSION_LOCK_TIMEOUT = 180
local AUTOSAVE_INTERVAL = 60

local SESSION_ID = if game.JobId ~= "" then game.JobId else ("Studio_" .. HttpService:GenerateGUID(false))

local DataService = {}

local dataStore: DataStore? = nil
local useMemoryFallback = false
local profiles: { [Player]: PlayerData } = {}
local onCoralBayByPlayer: { [Player]: boolean } = {}
local onMythicZoneByPlayer: { [Player]: boolean } = {}
local extraCounterPassByPlayer: { [Player]: boolean } = {}
local onProfileLoadedCallbacks: { (Player, PlayerData) -> () } = {}
local onStateSyncedCallbacks: { (Player, PlayerData) -> () } = {}

local function deepCopy<T>(t: T): T
	if type(t) ~= "table" then
		return t
	end
	local copy = {}
	for k, v in pairs(t :: any) do
		copy[k] = deepCopy(v)
	end
	return (copy :: any) :: T
end

function DataService.createDefaultData(): PlayerData
	return {
		schemaVersion = CURRENT_SCHEMA_VERSION,
		money = 100,
		pearls = 0,
		firstRarePearlGranted = false,
		dailyStreak = 0,
		lastDailyClaim = 0,
		potions = {
			LuckPotion = 0,
			MegaLuckPotion = 0,
		},
		activeLuckBoost = nil,
		catchFilter = {
			Common = true,
			Uncommon = true,
			Rare = true,
			Epic = true,
			Legendary = true,
			Mythic = true,
		},
		equippedTitle = "NoviceAngler",
		bait = {},
		equippedBait = nil,
		claimedIndexMilestones = {},
		marketPressure = {},
		seenHints = {},
		processedReceipts = {},
		lastVipCall = 0,
		xp = 0,
		level = 1,
		rods = { StarterRod = true },
		rodLevels = { StarterRod = 1 },
		equippedRod = "StarterRod",
		boats = {},
		equippedBoat = nil,
		sharkWarned = false,
		sharkDeaths = 0,
		badges = {},
		lastTreasureClaim = 0,
		settings = {
			sfx = true,
			music = true,
			shake = true,
		},
		autoRods = 0,
		autoRodTier = 1,
		autoRodRods = {
			[1] = "StarterRod",
			[2] = "StarterRod",
			[3] = "StarterRod",
		},
		bucketLevel = 1,
		bucketContents = {},
		aquariumLevel = 1,
		aquariumContents = {},
		tradeListings = {},
		tradeStallTagline = "Default",
		marketStock = {},
		registerCash = 0,
		customerLevel = 1,
		hasEverStocked = false,
		nets = {},
		bag = "PocketBucket",
		bagContents = {},
		zones = { ShallowDock = true },
		index = {},
		questStep = 1,
		questProgress = 0,
		missions = {
			Catch10 = 0,
			Sell10 = 0,
			CatchRare = 0,
		},
		bounty = nil,
		offlineCapHours = 2,
		lastOnline = os.time(),
		stats = {
			totalCatches = 0,
			totalEarned = 0,
		},
	}
end

-- Sanitizes fish arrays (bagContents, bucketContents, marketStock) to prevent corrupted/non-table entries from ever crashing PlotService!
local function sanitizeFishArray(raw: any): { CaughtFish }
	local clean: { CaughtFish } = {}
	if type(raw) ~= "table" then
		return clean
	end
	for _, item in ipairs(raw) do
		if type(item) == "table" and type(item.fishId) == "string" then
			local uid = if type(item.uid) == "string" and item.uid ~= "" then item.uid else HttpService:GenerateGUID(false)
			table.insert(clean, {
				uid = uid,
				fishId = item.fishId,
				rarity = if type(item.rarity) == "string" then item.rarity else "Common",
				mutation = if type(item.mutation) == "string" then item.mutation else nil,
				mutations = if type(item.mutations) == "table" then deepCopy(item.mutations) else nil,
				weight = math.max(0.1, tonumber(item.weight) or 1),
				value = math.max(1, math.floor(tonumber(item.value) or 1)),
				source = if item.source == "AutoRod" or item.source == "Net" then item.source else "Rod",
				locked = item.locked == true,
			})
		end
	end
	return clean
end

local function sanitizeTradeListings(raw: any): { TradeListing }
	local clean: { TradeListing } = {}
	if type(raw) ~= "table" then
		return clean
	end
	local seenIds: { [string]: boolean } = {}
	for _, entry in ipairs(raw) do
		if #clean >= TradeConfig.MaxListings then
			break
		end
		if type(entry) ~= "table" then
			continue
		end
		local okPrice, intPrice = TradeConfig.validatePrice(entry.price)
		local finalPrice = if okPrice then intPrice else math.clamp(math.floor(tonumber(entry.price) or TradeConfig.MinPrice), TradeConfig.MinPrice, TradeConfig.MaxPrice)
		local listingId = if type(entry.listingId) == "string" and entry.listingId ~= "" and not seenIds[entry.listingId]
			then entry.listingId
			else HttpService:GenerateGUID(false)
		seenIds[listingId] = true
		local listedAt = math.max(0, math.floor(tonumber(entry.listedAt) or os.time()))

		if entry.itemType == "Fish" and type(entry.fish) == "table" and type(entry.fish.fishId) == "string" and FishConfig.ById[entry.fish.fishId] then
			local sanitizedFish = sanitizeFishArray({ entry.fish })[1]
			if sanitizedFish then
				sanitizedFish.locked = false
				table.insert(clean, {
					listingId = listingId,
					itemType = "Fish",
					price = finalPrice,
					listedAt = listedAt,
					fish = sanitizedFish,
					potionId = nil,
				})
			end
		elseif entry.itemType == "Potion" and type(entry.potionId) == "string" and DailyRewardsConfig.PotionById[entry.potionId] then
			table.insert(clean, {
				listingId = listingId,
				itemType = "Potion",
				price = finalPrice,
				listedAt = listedAt,
				fish = nil,
				potionId = entry.potionId,
			})
		end
	end
	return clean
end

-- Pure reconciler + v1 -> v2 -> v3 schema migration (unit-tested)
function DataService.reconcile(saved: any): PlayerData
	local defaultData = DataService.createDefaultData()
	if type(saved) ~= "table" then
		return defaultData
	end

	local merged: any = deepCopy(defaultData)
	local savedVersion = tonumber(saved.schemaVersion) or 1

	for key, value in pairs(saved) do
		if key ~= "_sessionLock" and merged[key] ~= nil then
			if type(merged[key]) == "table" and type(value) == "table" then
				if
					key == "bagContents"
					or key == "bucketContents"
					or key == "aquariumContents"
					or key == "tradeListings"
					or key == "marketStock"
					or key == "index"
					or key == "nets"
					or key == "boats"
					or key == "badges"
					or key == "bait"
					or key == "claimedIndexMilestones"
					or key == "marketPressure"
					or key == "seenHints"
					or key == "processedReceipts"
					or key == "missions"
					or key == "autoRodRods"
					or key == "rodLevels"
					or key == "potions"
					or key == "catchFilter"
				then
					merged[key] = deepCopy(value)
				else
					for subKey, subVal in pairs(value) do
						merged[key][subKey] = deepCopy(subVal)
					end
				end
			else
				merged[key] = value
			end
		elseif key == "bounty" and type(value) == "table" then
			merged.bounty = deepCopy(value)
		elseif key == "activeLuckBoost" and type(value) == "table" then
			merged.activeLuckBoost = deepCopy(value)
		elseif key == "equippedBoat" and type(value) == "string" then
			merged.equippedBoat = value
		elseif key == "equippedBait" and type(value) == "string" then
			merged.equippedBait = value
		end
	end

	-- Migration v1 -> v2
	if savedVersion < 2 then
		if saved.autoRod == true and (tonumber(merged.autoRods) or 0) == 0 then
			merged.autoRods = 1
		end
		merged.bucketLevel = math.clamp(tonumber(merged.bucketLevel) or 1, 1, #HarborConfig.Bucket.levels)
		merged.customerLevel = math.clamp(tonumber(merged.customerLevel) or 1, 1, #HarborConfig.Market.customerLevels)
		merged.bucketContents = if type(merged.bucketContents) == "table" then merged.bucketContents else {}
		merged.marketStock = if type(merged.marketStock) == "table" then merged.marketStock else {}
		merged.registerCash = math.max(0, math.floor(tonumber(merged.registerCash) or 0))
	end

	-- Migration v2 -> v3: boats, shark tutorial, badges, settings
	if savedVersion < 3 then
		merged.boats = if type(merged.boats) == "table" then merged.boats else {}
		merged.badges = if type(merged.badges) == "table" then merged.badges else {}
		merged.sharkWarned = merged.sharkWarned == true
		merged.sharkDeaths = math.max(0, math.floor(tonumber(merged.sharkDeaths) or 0))
		merged.lastTreasureClaim = math.max(0, math.floor(tonumber(merged.lastTreasureClaim) or 0))
		if type(merged.settings) ~= "table" then
			merged.settings = { sfx = true, music = true, shake = true }
		end
	end

	-- Migration v3 -> v4: Pearls, Consumable Bait, Index Milestones, Market Pressure
	if savedVersion < 4 then
		merged.pearls = math.max(0, math.floor(tonumber(merged.pearls) or 0))
		merged.firstRarePearlGranted = merged.firstRarePearlGranted == true
		merged.bait = if type(merged.bait) == "table" then merged.bait else {}
		merged.claimedIndexMilestones = if type(merged.claimedIndexMilestones) == "table" then merged.claimedIndexMilestones else {}
		merged.marketPressure = if type(merged.marketPressure) == "table" then merged.marketPressure else {}
	end

	-- Migration v4 -> v5: Daily Rewards Streak & Luck Potions
	if savedVersion < 5 then
		merged.dailyStreak = math.clamp(math.floor(tonumber(merged.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)
		merged.lastDailyClaim = math.max(0, math.floor(tonumber(merged.lastDailyClaim) or 0))
		merged.potions = if type(merged.potions) == "table" then merged.potions else {}
	end

	-- Migration v5 -> v6: Rarity Catch Filter & Equippable Player Titles
	local cleanFilter: { [string]: boolean } = {}
	local rawFilter = if type(merged.catchFilter) == "table" then merged.catchFilter else {}
	local enabledTiers = 0
	for _, rId in ipairs(RarityConfig.Order) do
		local v = if rawFilter[rId] == nil then true else (rawFilter[rId] == true)
		cleanFilter[rId] = v
		if v then
			enabledTiers += 1
		end
	end
	if enabledTiers == 0 then
		for _, rId in ipairs(RarityConfig.Order) do
			cleanFilter[rId] = true
		end
	end
	merged.catchFilter = cleanFilter
	if type(merged.equippedTitle) ~= "string" or not TitlesConfig.ById[merged.equippedTitle] then
		merged.equippedTitle = "NoviceAngler"
	end

	merged.schemaVersion = CURRENT_SCHEMA_VERSION
	merged.dailyStreak = math.clamp(math.floor(tonumber(merged.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)
	merged.lastDailyClaim = math.max(0, math.floor(tonumber(merged.lastDailyClaim) or 0))
	local cleanPotions: { [string]: number } = {}
	local rawPotions = if type(merged.potions) == "table" then merged.potions else {}
	for _, pDef in ipairs(DailyRewardsConfig.Potions) do
		cleanPotions[pDef.id] = math.max(0, math.floor(tonumber(rawPotions[pDef.id]) or 0))
	end
	merged.potions = cleanPotions
	if type(merged.activeLuckBoost) == "table" then
		local exp = math.floor(tonumber(merged.activeLuckBoost.expiresAt) or 0)
		local bon = tonumber(merged.activeLuckBoost.bonus) or 0
		if exp <= os.time() or bon <= 0 then
			merged.activeLuckBoost = nil
		end
	else
		merged.activeLuckBoost = nil
	end
	merged.seenHints = if type(merged.seenHints) == "table" then merged.seenHints else {}
	merged.processedReceipts = if type(merged.processedReceipts) == "table" then merged.processedReceipts else {}
	if type(merged.missions) ~= "table" then
		merged.missions = { Catch10 = 0, Sell10 = 0, CatchRare = 0 }
	else
		merged.missions.Catch10 = math.max(0, math.floor(tonumber(merged.missions.Catch10) or 0))
		merged.missions.Sell10 = math.max(0, math.floor(tonumber(merged.missions.Sell10) or 0))
		merged.missions.CatchRare = math.max(0, math.floor(tonumber(merged.missions.CatchRare) or 0))
	end
	merged.lastVipCall = math.max(0, math.floor(tonumber(merged.lastVipCall) or 0))
	merged.pearls = math.max(0, math.floor(tonumber(merged.pearls) or 0))
	-- Legacy consumable Bait replaced by permanent Per-Rod Upgrades (clear equippedBait cleanly)
	merged.equippedBait = nil
	local rawRodLevels = if type(merged.rodLevels) == "table" then merged.rodLevels else {}
	local cleanRodLevels: { [string]: number } = {}
	for rodId, owned in pairs(merged.rods) do
		if owned then
			cleanRodLevels[rodId] = math.clamp(math.floor(tonumber(rawRodLevels[rodId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
		end
	end
	if not cleanRodLevels.StarterRod then
		cleanRodLevels.StarterRod = 1
	end
	merged.rodLevels = cleanRodLevels
	merged.autoRods = math.clamp(math.floor(tonumber(merged.autoRods) or 0), 0, HarborConfig.AutoRod.maxSpots)
	merged.autoRodTier = math.clamp(math.floor(tonumber(merged.autoRodTier) or 1), 1, #HarborConfig.AutoRod.tiers)
	local legacyTier = HarborConfig.AutoRod.tiers[merged.autoRodTier]
	local fallbackRodId = if legacyTier then legacyTier.rodId else "StarterRod"
	local rawSpotRods = if type(merged.autoRodRods) == "table" then merged.autoRodRods else {}
	local cleanSpotRods: { [number]: string } = {}
	for i = 1, HarborConfig.AutoRod.maxSpots do
		local cand = rawSpotRods[i] or rawSpotRods[tostring(i)]
		if type(cand) == "string" and HarborConfig.AutoRod.byRodId[cand] then
			cleanSpotRods[i] = cand
		else
			cleanSpotRods[i] = fallbackRodId
		end
	end
	merged.autoRodRods = cleanSpotRods
	merged.bucketLevel = math.clamp(math.floor(tonumber(merged.bucketLevel) or 1), 1, #HarborConfig.Bucket.levels)
	merged.aquariumLevel = math.clamp(math.floor(tonumber(merged.aquariumLevel) or 1), 1, #HarborConfig.Aquarium.levels)
	merged.customerLevel = math.clamp(math.floor(tonumber(merged.customerLevel) or 1), 1, #HarborConfig.Market.customerLevels)
	merged.registerCash = math.max(0, math.floor(tonumber(merged.registerCash) or 0))
	merged.bagContents = sanitizeFishArray(merged.bagContents)
	merged.bucketContents = sanitizeFishArray(merged.bucketContents)
	merged.aquariumContents = sanitizeFishArray(merged.aquariumContents)
	merged.marketStock = sanitizeFishArray(merged.marketStock)
	merged.tradeListings = sanitizeTradeListings(merged.tradeListings)
	if type(merged.tradeStallTagline) ~= "string" or not TradeConfig.TaglinesById[merged.tradeStallTagline] then
		merged.tradeStallTagline = "Default"
	end

	if merged.equippedBoat and (not BoatsConfig.ById[merged.equippedBoat] or not merged.boats[merged.equippedBoat]) then
		merged.equippedBoat = nil
	end
	if not BagsConfig.ById[merged.bag] then
		merged.bag = "PocketBucket"
	end
	if not merged.rods[merged.equippedRod] then
		merged.equippedRod = "StarterRod"
		merged.rods.StarterRod = true
	end
	merged.offlineCapHours = math.clamp(tonumber(merged.offlineCapHours) or 2, 2, 4)

	return merged :: PlayerData
end

local function getStore(): DataStore?
	if useMemoryFallback then
		return nil
	end
	if dataStore then
		return dataStore
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and result then
		dataStore = result
		return dataStore
	end
	useMemoryFallback = true
	warn("[DataService] DataStore unavailable (Studio API access off?). Using in-memory session.")
	return nil
end

local function loadWithLock(userId: number): (PlayerData?, boolean)
	local store = getStore()
	if not store then
		return DataService.createDefaultData(), true
	end

	local key = "player_" .. tostring(userId)
	local loadedData: PlayerData? = nil
	local lockRejected = false

	for attempt = 1, 3 do
		lockRejected = false
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(oldRecord: any)
				local now = os.time()
				if type(oldRecord) == "table" and type(oldRecord._sessionLock) == "table" then
					local lock = oldRecord._sessionLock
					if
						lock.sessionId ~= SESSION_ID
						and type(lock.timestamp) == "number"
						and (now - lock.timestamp) < SESSION_LOCK_TIMEOUT
					then
						lockRejected = true
						return nil
					end
				end

				local data = DataService.reconcile(oldRecord)
				loadedData = data

				local toSave: any = deepCopy(data)
				toSave._sessionLock = {
					sessionId = SESSION_ID,
					timestamp = now,
				}
				return toSave
			end)
		end)

		if ok and loadedData then
			return loadedData, true
		end

		if not ok then
			local errStr = tostring(err)
			if
				string.find(errStr, "StudioAccessToApisNotAllowed")
				or string.find(errStr, "API access is not enabled")
				or string.find(errStr, "403")
				or string.find(errStr, "502")
			then
				useMemoryFallback = true
				warn("[DataService] Studio API access disabled; falling back to in-memory session.")
				return DataService.createDefaultData(), true
			end
			warn("[DataService] Load attempt " .. tostring(attempt) .. " failed: " .. errStr)
		end

		if lockRejected then
			task.wait(2)
		else
			task.wait(1)
		end
	end

	return nil, false
end

local function saveWithLock(userId: number, data: PlayerData, releaseLock: boolean)
	local store = getStore()
	if not store then
		return
	end

	local key = "player_" .. tostring(userId)
	data.lastOnline = os.time()
	local snapshot: any = deepCopy(data)

	local ok, err = pcall(function()
		store:UpdateAsync(key, function(oldRecord: any)
			if type(oldRecord) == "table" and type(oldRecord._sessionLock) == "table" then
				local lock = oldRecord._sessionLock
				if lock.sessionId ~= nil and lock.sessionId ~= SESSION_ID then
					return nil
				end
			end

			if releaseLock then
				snapshot._sessionLock = nil
			else
				snapshot._sessionLock = {
					sessionId = SESSION_ID,
					timestamp = os.time(),
				}
			end
			return snapshot
		end)
	end)

	if not ok then
		warn("[DataService] Save failed for " .. tostring(userId) .. ": " .. tostring(err))
	end
end

local function updateLeaderstats(player: Player, data: PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local coins = Instance.new("IntValue")
		coins.Name = "Coins"
		coins.Parent = ls

		local catches = Instance.new("IntValue")
		catches.Name = "Catches"
		catches.Parent = ls
	end

	local coinsVal = ls:FindFirstChild("Coins") :: IntValue?
	if coinsVal then
		coinsVal.Value = math.floor(data.money)
	end
	local catchesVal = ls:FindFirstChild("Catches") :: IntValue?
	if catchesVal then
		catchesVal.Value = data.stats.totalCatches
	end
end

function DataService.getXpForNextLevel(level: number): number
	return 60 + (level - 1) * 45
end

function DataService.getBoatCoolerBonus(data: PlayerData): number
	if data.equippedBoat then
		local boat = BoatsConfig.ById[data.equippedBoat]
		if boat then
			return boat.coolerBonus
		end
	end
	return 0
end

function DataService.getBagCapacity(data: PlayerData, includeBoatCooler: boolean?): number
	local bagInfo = BagsConfig.ById[data.bag]
	local base = if bagInfo then bagInfo.capacity else 5
	if includeBoatCooler then
		return base + DataService.getBoatCoolerBonus(data)
	end
	return base
end

function DataService.getPlayerBagCapacity(player: Player): number
	local data = profiles[player]
	if not data then
		return 5
	end
	local awayAtSea = (onCoralBayByPlayer[player] == true) or (onMythicZoneByPlayer[player] == true)
	return DataService.getBagCapacity(data, awayAtSea)
end

function DataService.setOnCoralBay(player: Player, onIsland: boolean)
	if onCoralBayByPlayer[player] == onIsland then
		return
	end
	onCoralBayByPlayer[player] = onIsland
	if profiles[player] then
		DataService.syncClient(player)
	end
end

function DataService.isOnCoralBay(player: Player): boolean
	return onCoralBayByPlayer[player] == true
end

function DataService.setOnMythicZone(player: Player, onIsland: boolean)
	if onMythicZoneByPlayer[player] == onIsland then
		return
	end
	onMythicZoneByPlayer[player] = onIsland
	if profiles[player] then
		DataService.syncClient(player)
	end
end

function DataService.isOnMythicZone(player: Player): boolean
	return onMythicZoneByPlayer[player] == true
end

function DataService.setHasExtraCounterSlot(player: Player, owned: boolean)
	extraCounterPassByPlayer[player] = owned == true
	if profiles[player] then
		DataService.syncClient(player)
	end
end

function DataService.hasExtraCounterSlot(player: Player): boolean
	return extraCounterPassByPlayer[player] == true
end

function DataService.getBucketCapacity(data: PlayerData): number
	local lvl = HarborConfig.Bucket.levels[data.bucketLevel] or HarborConfig.Bucket.levels[1]
	return lvl.capacity
end

function DataService.getAquariumCapacity(data: PlayerData): number
	local lvl = HarborConfig.Aquarium.levels[data.aquariumLevel or 1] or HarborConfig.Aquarium.levels[1]
	return lvl.capacity
end

function DataService.getAquariumMarketBonus(data: PlayerData): number
	local lvl = HarborConfig.Aquarium.levels[data.aquariumLevel or 1] or HarborConfig.Aquarium.levels[1]
	local raw = 0
	local bonusMap = HarborConfig.Aquarium.bonusByRarity
	for _, fish in ipairs(data.aquariumContents or {}) do
		if type(fish) == "table" then
			raw += tonumber(bonusMap[fish.rarity]) or 0.005
		end
	end
	return math.min(lvl.maxBonus or 0.10, raw)
end

function DataService.getCustomerInterval(data: PlayerData): number
	local lvl = HarborConfig.Market.customerLevels[data.customerLevel] or HarborConfig.Market.customerLevels[1]
	return lvl.interval
end

function DataService.getMarketStockCapacity(data: PlayerData): number
	local lvl = HarborConfig.Market.customerLevels[data.customerLevel] or HarborConfig.Market.customerLevels[1]
	return lvl.stockCapacity or HarborConfig.Market.stockCapacity
end

function DataService.getRodLevel(data: PlayerData, rodId: string): number
	if type(data.rodLevels) == "table" then
		return math.clamp(math.floor(tonumber(data.rodLevels[rodId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
	end
	return 1
end

function DataService.getActiveLuckBonus(data: PlayerData, now: number?): number
	local boost = data.activeLuckBoost
	if type(boost) ~= "table" then
		return 0
	end
	local t = now or os.time()
	if (tonumber(boost.expiresAt) or 0) <= t then
		data.activeLuckBoost = nil
		return 0
	end
	return math.max(0, tonumber(boost.bonus) or 0)
end

function DataService.getAutoRodSpotInfo(data: PlayerData, spotIndex: number): any
	local rodId = if type(data.autoRodRods) == "table" then data.autoRodRods[spotIndex] else nil
	local base = if type(rodId) == "string" and HarborConfig.AutoRod.byRodId[rodId]
		then HarborConfig.AutoRod.byRodId[rodId]
		else HarborConfig.AutoRod.byRodId.StarterRod
	local lvl = DataService.getRodLevel(data, base.rodId)
	local stats = RodsConfig.getRodStats(base.rodId, lvl)
	-- Auto-Rods inherit your permanent Rod Upgrade speed & visual level!
	return {
		tier = base.tier,
		rodId = base.rodId,
		rodLevel = lvl,
		label = base.label,
		interval = math.max(1.2, math.floor(base.interval * stats.biteSpeedMult * 10 + 0.5) / 10),
		shaftColor = base.shaftColor,
		accentColor = base.accentColor,
	}
end

function DataService.get(player: Player): PlayerData?
	return profiles[player]
end

function DataService.getIndexCount(data: PlayerData): number
	local n = 0
	for _, entry in pairs(data.index) do
		if type(entry) == "table" and (entry.caught or 0) > 0 then
			n += 1
		end
	end
	return n
end

-- Dynamically computes Next Goal Tracker directly from live config prices (never drifts out of sync!)
function DataService.computeNextGoal(data: PlayerData): string
	if data.bag == "PocketBucket" then
		local sack = BagsConfig.ById.CanvasSack
		return string.format("Next: %s (%s at Harbor Shop)", sack.displayName, Format.money(sack.price))
	end
	if data.autoRods < 1 then
		return string.format("Next: Spring Auto Rod #1 (%s on orange pad)", Format.money(HarborConfig.AutoRod.spotPrices[1]))
	end
	if not data.boats.Rowboat then
		local rb = BoatsConfig.ById.Rowboat
		return string.format("Next: %s (%s + %d Pearls • You: %d)", rb.displayName, Format.money(rb.price), rb.pearlCost, data.pearls)
	end
	if data.autoRods < 2 then
		return string.format("Next: Spring Auto Rod #2 (%s on orange pad)", Format.money(HarborConfig.AutoRod.spotPrices[2]))
	end
	if data.bucketLevel < 2 then
		local b2 = HarborConfig.Bucket.levels[2]
		return string.format("Next: %s (%s on Bucket pad)", b2.label, Format.money(b2.price))
	end
	if not data.boats.Motorboat then
		local mb = BoatsConfig.ById.Motorboat
		return string.format("Next: %s (%s + %d Pearls • %d/%d)", mb.displayName, Format.money(mb.price), mb.pearlCost, data.pearls, mb.pearlCost)
	end
	if not data.boats.Trawler then
		local tr = BoatsConfig.ById.Trawler
		local idx = DataService.getIndexCount(data)
		return string.format("Next: %s (%s + %d Pearls + %d/%d Index)", tr.displayName, Format.money(tr.price), tr.pearlCost, idx, tr.indexRequired)
	end
	if not data.rods.PrismaticIndexRod then
		local idx = DataService.getIndexCount(data)
		return string.format("Next: Prismatic Index Rod (%d/20 Unique Fish!)", idx)
	end
	return "Harbor Legend! Fuse duplicates at the Fusion Station!"
end

function DataService.addPearls(player: Player, amount: number): number
	local data = profiles[player]
	if not data or amount <= 0 then
		return 0
	end
	local whole = math.floor(amount)
	data.pearls += whole
	DataService.syncClient(player)
	return whole
end

function DataService.spendPearls(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data or amount < 0 or data.pearls < amount then
		return false
	end
	data.pearls -= math.floor(amount)
	DataService.syncClient(player)
	return true
end

function DataService.saveNow(player: Player)
	local data = profiles[player]
	if data then
		task.spawn(saveWithLock, player.UserId, data, false)
	end
end

function DataService.awardBadge(player: Player, badgeId: string): boolean
	local data = profiles[player]
	local info = BadgesConfig.ById[badgeId]
	if not data or not info then
		return false
	end
	if data.badges[badgeId] then
		return false
	end
	data.badges[badgeId] = true

	-- Award optional Roblox platform badge if a published BadgeId is configured
	if info.robloxBadgeId and info.robloxBadgeId > 0 then
		task.spawn(function()
			pcall(function()
				BadgeService:AwardBadge(player.UserId, info.robloxBadgeId)
			end)
		end)
	end

	Net.get("AchievementUnlocked"):FireClient(player, {
		id = info.id,
		title = info.title,
		subtitle = info.subtitle,
	})
	DataService.syncClient(player)
	return true
end

function DataService.onProfileLoaded(cb: (Player, PlayerData) -> ())
	table.insert(onProfileLoadedCallbacks, cb)
end

function DataService.onStateSynced(cb: (Player, PlayerData) -> ())
	table.insert(onStateSyncedCallbacks, cb)
end

function DataService.syncClient(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	updateLeaderstats(player, data)

	for _, cb in ipairs(onStateSyncedCallbacks) do
		cb(player, data)
	end

	local onIsland = (onCoralBayByPlayer[player] == true) or (onMythicZoneByPlayer[player] == true)
	local bagCap = DataService.getBagCapacity(data, onIsland)
	local bucketCap = DataService.getBucketCapacity(data)
	local activeLuckBonus = DataService.getActiveLuckBonus(data)
	player:SetAttribute("ActiveLuckBoost", activeLuckBonus > 0)
	local payload = {
		money = data.money,
		pearls = data.pearls,
		dailyStreak = data.dailyStreak or 0,
		lastDailyClaim = data.lastDailyClaim or 0,
		potions = data.potions or {},
		activeLuckBoost = data.activeLuckBoost,
		catchFilter = data.catchFilter or {},
		equippedTitle = data.equippedTitle or "NoviceAngler",
		serverTime = os.time(),
		bait = data.bait,
		equippedBait = data.equippedBait,
		claimedIndexMilestones = data.claimedIndexMilestones,
		seenHints = data.seenHints,
		lastVipCall = data.lastVipCall,
		hasExtraCounterSlot = extraCounterPassByPlayer[player] == true,
		nextGoal = DataService.computeNextGoal(data),
		xp = data.xp,
		xpNeeded = DataService.getXpForNextLevel(data.level),
		level = data.level,
		rods = data.rods,
		rodLevels = data.rodLevels,
		equippedRod = data.equippedRod,
		boats = data.boats,
		equippedBoat = data.equippedBoat,
		boatCoolerBonus = DataService.getBoatCoolerBonus(data),
		onCoralBay = onIsland,
		badges = data.badges,
		settings = data.settings,
		autoRods = data.autoRods,
		autoRodTier = data.autoRodTier,
		autoRodRods = data.autoRodRods,
		bucketLevel = data.bucketLevel,
		bucketCount = #data.bucketContents,
		bucketCapacity = bucketCap,
		aquariumLevel = data.aquariumLevel or 1,
		aquariumContents = data.aquariumContents or {},
		aquariumCount = #(data.aquariumContents or {}),
		aquariumCapacity = DataService.getAquariumCapacity(data),
		aquariumBonusPct = math.floor(DataService.getAquariumMarketBonus(data) * 100 + 0.5),
		tradeListings = data.tradeListings or {},
		tradeStallTagline = data.tradeStallTagline or "Default",
		stockCount = #data.marketStock,
		stockCapacity = DataService.getMarketStockCapacity(data),
		registerCash = data.registerCash,
		customerLevel = data.customerLevel,
		nets = data.nets,
		bag = data.bag,
		bagCapacity = bagCap,
		bagCount = #data.bagContents,
		bagContents = data.bagContents,
		zones = data.zones,
		index = data.index,
		questStep = data.questStep,
		questProgress = data.questProgress,
		missions = data.missions,
		bounty = data.bounty,
		offlineCapHours = data.offlineCapHours,
		stats = data.stats,
	}

	Net.get("StateSync"):FireClient(player, payload)
end

function DataService.addMoney(player: Player, amount: number): number
	local data = profiles[player]
	if not data or amount <= 0 then
		return 0
	end
	local whole = math.floor(amount)
	data.money += whole
	data.stats.totalEarned += whole
	DataService.syncClient(player)
	return whole
end

function DataService.spendMoney(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data or amount < 0 or data.money < amount then
		return false
	end
	data.money -= math.floor(amount)
	DataService.syncClient(player)
	return true
end

function DataService.addXp(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data or amount <= 0 then
		return false
	end
	data.xp += math.floor(amount)
	local leveledUp = false
	while data.xp >= DataService.getXpForNextLevel(data.level) do
		data.xp -= DataService.getXpForNextLevel(data.level)
		data.level += 1
		leveledUp = true
	end
	return leveledUp
end

local function handlePlayerAdded(player: Player)
	local data, ok = loadWithLock(player.UserId)
	if not player.Parent then
		if ok and data then
			saveWithLock(player.UserId, data, true)
		end
		return
	end

	if not ok or not data then
		player:Kick("Could not load your harbor save (active in another server). Please rejoin in a moment.")
		return
	end

	profiles[player] = data
	onCoralBayByPlayer[player] = false
	onMythicZoneByPlayer[player] = false

	for _, cb in ipairs(onProfileLoadedCallbacks) do
		cb(player, data)
	end

	DataService.syncClient(player)
end

local function handlePlayerRemoving(player: Player)
	local data = profiles[player]
	profiles[player] = nil
	onCoralBayByPlayer[player] = nil
	onMythicZoneByPlayer[player] = nil
	extraCounterPassByPlayer[player] = nil
	if data then
		saveWithLock(player.UserId, data, true)
	end
end

function DataService.Init()
	Net.get("RequestState").OnServerEvent:Connect(function(player)
		if profiles[player] then
			DataService.syncClient(player)
		end
	end)

	Net.get("UpdateSettings").OnServerEvent:Connect(function(player, patch)
		if not RateLimiter.allow(player, "UpdateSettings", 0.25) or type(patch) ~= "table" then
			return
		end
		local data = profiles[player]
		if not data then
			return
		end
		if type(patch.sfx) == "boolean" then
			data.settings.sfx = patch.sfx
		end
		if type(patch.music) == "boolean" then
			data.settings.music = patch.music
		end
		if type(patch.shake) == "boolean" then
			data.settings.shake = patch.shake
		end
		DataService.syncClient(player)
	end)

	Net.get("MarkHintSeen").OnServerEvent:Connect(function(player, hintId)
		if not RateLimiter.allow(player, "MarkHintSeen", 0.2) or type(hintId) ~= "string" or #hintId > 40 then
			return
		end
		local data = profiles[player]
		if not data then
			return
		end
		data.seenHints[hintId] = true
		DataService.syncClient(player)
	end)

	Net.get("ResetHints").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "ResetHints", 1.0) then
			return
		end
		local data = profiles[player]
		if not data then
			return
		end
		data.seenHints = {}
		DataService.syncClient(player)
	end)

	-- Rarity Catch Filter Toggle (exclusively unlocked when equipping CaptainRod or above!)
	Net.get("UpdateCatchFilter").OnServerEvent:Connect(function(player, rarityId, enabled)
		if not RateLimiter.allow(player, "UpdateCatchFilter", 0.12) or type(rarityId) ~= "string" or type(enabled) ~= "boolean" then
			return
		end
		if not RarityConfig.Tiers[rarityId] then
			return
		end
		local data = profiles[player]
		if not data then
			return
		end
		if not RodsConfig.canUseCatchFilter(data.equippedRod) then
			Net.get("ActionError"):FireClient(player, {
				code = "FilterRequiresCaptainRod",
				message = "🔒 Equip Harbor Captain Rod (or higher) to use Rarity Catch Filter!",
			})
			return
		end
		if type(data.catchFilter) ~= "table" then
			data.catchFilter = {}
			for _, r in ipairs(RarityConfig.Order) do
				data.catchFilter[r] = true
			end
		end
		-- Enforce at least 1 rarity tier stays enabled so player can never block 100% of catches!
		if not enabled then
			local othersOn = 0
			for _, r in ipairs(RarityConfig.Order) do
				if r ~= rarityId and data.catchFilter[r] ~= false then
					othersOn += 1
				end
			end
			if othersOn == 0 then
				Net.get("ActionError"):FireClient(player, {
					code = "FilterNeedOne",
					message = "At least 1 rarity tier must stay enabled in your Catch Filter!",
				})
				return
			end
		end
		data.catchFilter[rarityId] = enabled
		DataService.syncClient(player)
		DataService.saveNow(player)
	end)
end

function DataService.Start()
	Players.PlayerAdded:Connect(handlePlayerAdded)
	Players.PlayerRemoving:Connect(handlePlayerRemoving)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(handlePlayerAdded, player)
	end

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player, data in pairs(profiles) do
				if player.Parent then
					task.spawn(saveWithLock, player.UserId, data, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and useMemoryFallback then
			return
		end
		local remaining = 0
		for player, data in pairs(profiles) do
			remaining += 1
			task.spawn(function()
				saveWithLock(player.UserId, data, true)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + 10
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
