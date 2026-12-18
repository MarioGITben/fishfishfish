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
local ItemsConfig = require(Shared.Config.Items)
local RodsConfig = require(Shared.Config.Rods)
local NetsConfig = require(Shared.Config.Nets)
local BaitConfig = require(Shared.Config.Bait)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local RarityConfig = require(Shared.Config.Rarity)
local SizeTiers = require(Shared.Config.SizeTiers)
local TitlesConfig = require(Shared.Config.Titles)
local Progression = require(Shared.Config.Progression)
local QuestConfig = require(Shared.Config.Quest)
local MonetizationConfig = require(Shared.Config.Monetization)
local PerfConfig = require(Shared.Config.PerfConfig)
local CompassLandmarks = require(Shared.Config.CompassLandmarks)
local StationsConfig = require(Shared.Config.Stations)
local Format = require(Shared.Util.Format)
local CatchFilter = require(Shared.Util.CatchFilter)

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
	sfxVolume: number?,
	music: boolean,
	musicVolume: number?,
	shake: boolean,
	autoTap: boolean?,
	autoFish: boolean?,
	autoStock: boolean?,
	autoStockChest: boolean?,
	lowVfx: boolean?,
	perfMode: ("Ultra" | "High" | "Medium" | "Max")?,
	perfModeExplicit: boolean?,
	mobileSteerSens: number?,
	boatControlMode: ("Wheel" | "Arrows" | "Joystick")?,
	showCompass: boolean?,
	showBackRod: boolean?,
}

export type ActiveLuckBoost = {
	potionId: string,
	label: string,
	bonus: number,
	mutationMultiplier: number?,
	giantChanceMult: number?,
	expiresAt: number,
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
	catchFilter: CatchFilter.CatchFilterConfig,
	equippedTitle: string?,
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
	items: { [string]: boolean },
	sharkWarned: boolean,
	sharkDeaths: number,
	badges: { [string]: boolean },
	lastTreasureClaim: number,
	lastMessinaTreasureClaim: number,
	lastMessinaRelicClaims: { [string]: number },
	lastVolcanoMazeClaim: number,
	lastMountainMazeClaim: number,
	volcanoMazeClears: number,
	mountainMazeClears: number,
	mazeFirstClearClaimed: { [string]: boolean },
	mazeRelics: { [string]: boolean },
	settings: PlayerSettings,
	autoRods: number,
	autoRodTier: number,
	autoRodRods: { [number]: string }, -- independent rodId per planted Auto Rod spot (1..3)!
	bucketLevel: number,
	bucketContents: { CaughtFish },
	aquariumLevel: number,
	aquariumContents: { CaughtFish },
	chestLevel: number, -- 0 = unowned pad, 1..4 = purchasable/upgradable Harbor Storage Chest!
	chestContents: { CaughtFish },
	marketStock: { CaughtFish },
	registerCash: number,
	customerLevel: number,
	hasEverStocked: boolean,
	hasEverCollectedCash: boolean,
	nets: { [string]: boolean },
	netLevels: { [string]: number },
	bag: string,
	bagContents: { CaughtFish },
	hotbarSlots: { [string]: string }, -- Minecraft-style persistent fish hotbar slots "2".."5" -> fish.uid (Slot 1 is locked to Rod)
	zones: { [string]: boolean },
	index: { [string]: { caught: number, bestWeight: number, mutations: { [string]: boolean } } },
	questStep: number,
	questProgress: number,
	storyQuestIndex: number,
	storyQuestProgress: { [string]: number },
	companyQuestIndex: number,
	companyQuestProgress: { [string]: number },
	talkedNpcs: { [string]: boolean },
	acceptedChapters: { [string]: boolean },
	missions: { [string]: number },
	missionCompletions: { [string]: number },
	missionResetDay: number,
	dailyAllMissionsBonusClaimed: boolean,
	bounty: BountyData?,
	offlineCapHours: number,
	autoCollectExpiresAt: number,
	doubleCashExpiresAt: number,
	dailyBoostPurchaseDays: { [string]: number },
	lastOnline: number,
	dailyBeggarXpDay: number,
	dailyBeggarXpCount: number,
	tradingBeggarPearls: number,
	tradingBeggarUnlocked: boolean,
	discoveredLandmarks: { [string]: boolean },
	discoveredStations: { [string]: boolean },
	stats: {
		totalCatches: number,
		totalEarned: number,
	},
}

local STORE_NAME = "RunAFishingHarbor_v1"
local OnboardingHints = require(Shared.Config.OnboardingHints)
local TradingBeggarConfig = require(Shared.Config.TradingBeggar)

local CURRENT_SCHEMA_VERSION = 13
local SESSION_LOCK_TIMEOUT = 180
local AUTOSAVE_INTERVAL = 60
local MIN_SAVE_INTERVAL = 6.2 -- Respects Roblox's 6s per-key DataStore write cooldown

local VALID_HINT_IDS: { [string]: boolean } = {
	SharkBump = true,
	SharkChomp = true,
	SkipAllTabGuides = true,
}
for hintId in pairs(OnboardingHints.ByHintId) do
	VALID_HINT_IDS[hintId] = true
end

local VALID_DAILY_BOOST_IDS: { [string]: boolean } = {
	AutoCollect1h = true,
	AutoCollect4h = true,
	AutoCollect12h = true,
	DoubleCash1h = true,
}

local SESSION_ID = if game.JobId ~= "" then game.JobId else ("Studio_" .. HttpService:GenerateGUID(false))

local DataService = {}

local dataStore: DataStore? = nil
local useMemoryFallback = false
local profiles: { [Player]: PlayerData } = {}
local lastSaveAtByUserId: { [number]: number } = {}
local pendingSaveByUserId: { [number]: thread } = {}
local onCoralBayByPlayer: { [Player]: boolean } = {}
local onMythicZoneByPlayer: { [Player]: boolean } = {}
local onMessinaStraitsByPlayer: { [Player]: boolean } = {}
local extraCounterPassByPlayer: { [Player]: boolean } = {}
local doubleCashPassByPlayer: { [Player]: boolean } = {}
local doubleXpPassByPlayer: { [Player]: boolean } = {}
local onProfileLoadedCallbacks: { (Player, PlayerData) -> () } = {}
local onStateSyncedCallbacks: { (Player, PlayerData) -> () } = {}
local pendingSyncByPlayer: { [Player]: boolean } = {}
local fullSyncByPlayer: { [Player]: boolean } = {}
local lastSyncSigsByPlayer: { [Player]: { chest: string, bag: string, aquarium: string, index: string } } = {}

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
			SovereignLuckElixir = 0,
			AbyssalMythicElixir = 0,
		},
		activeLuckBoost = nil,
		catchFilter = CatchFilter.createDefault(),
		equippedTitle = nil,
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
		items = {},
		sharkWarned = false,
		sharkDeaths = 0,
		badges = {},
		lastTreasureClaim = 0,
		lastMessinaTreasureClaim = 0,
		lastMessinaRelicClaims = {},
		settings = {
			sfx = true,
			sfxVolume = 1.0,
			music = true,
			musicVolume = 1.0,
			shake = true,
			autoTap = true,
			autoFish = false,
			autoStock = true,
			autoStockChest = false,
			lowVfx = false,
			perfMode = "High",
			perfModeExplicit = false,
			mobileSteerSens = 1.0,
			boatControlMode = "Wheel",
			showCompass = true,
			showBackRod = true,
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
		chestLevel = 0,
		chestContents = {},
		marketStock = {},
		registerCash = 0,
		customerLevel = 1,
		hasEverStocked = false,
		hasEverCollectedCash = false,
		nets = {},
		netLevels = {},
		bag = "PocketBucket",
		bagContents = {},
		hotbarSlots = {},
		zones = { ShallowDock = true },
		index = {},
		questStep = 1,
		questProgress = 0,
		storyQuestIndex = 1,
		storyQuestProgress = {},
		companyQuestIndex = 1,
		companyQuestProgress = {},
		talkedNpcs = {},
		acceptedChapters = {},
		missions = {
			Catch10 = 0,
			Sell10 = 0,
			CatchRare = 0,
			MessinaCatch5 = 0,
		},
		missionCompletions = {
			Catch10 = 0,
			Sell10 = 0,
			CatchRare = 0,
			MessinaCatch5 = 0,
		},
		missionResetDay = QuestConfig.getDailyMissionDayKey(),
		dailyAllMissionsBonusClaimed = false,
		bounty = nil,
		offlineCapHours = 2,
		autoCollectExpiresAt = 0,
		doubleCashExpiresAt = 0,
		dailyBoostPurchaseDays = {},
		lastOnline = os.time(),
		dailyBeggarXpDay = 0,
		dailyBeggarXpCount = 0,
		tradingBeggarPearls = 0,
		tradingBeggarUnlocked = false,
		discoveredLandmarks = {},
		discoveredStations = {},
		lastVolcanoMazeClaim = 0,
		lastMountainMazeClaim = 0,
		volcanoMazeClears = 0,
		mountainMazeClears = 0,
		mazeFirstClearClaimed = {},
		mazeRelics = {},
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
			-- Sanity clamp: never trust a weight above what this species can ever legitimately roll (corrupted/exploited saves)
			local cleanWeight = math.max(0.1, tonumber(item.weight) or 1)
			local maxPossible = SizeTiers.getMaxPossibleWeight(item.fishId)
			if maxPossible and cleanWeight > maxPossible then
				cleanWeight = maxPossible
			end
			table.insert(clean, {
				uid = uid,
				fishId = item.fishId,
				rarity = if type(item.rarity) == "string" then item.rarity else "Common",
				mutation = if type(item.mutation) == "string" then item.mutation else nil,
				mutations = if type(item.mutations) == "table" then deepCopy(item.mutations) else nil,
				weight = cleanWeight,
				value = math.max(1, math.floor(tonumber(item.value) or 1)),
				source = if item.source == "AutoRod" or item.source == "Net" then item.source else "Rod",
				locked = item.locked == true,
			})
		end
	end
	return clean
end

function DataService.isValidHintId(hintId: any): boolean
	return type(hintId) == "string" and VALID_HINT_IDS[hintId] == true
end

-- Pure, unit-tested v6 -> v7 level conversion (mutates + returns `data`)
function DataService.pruneHotbarSlots(data: any): { [string]: string }
	local clean: { [string]: string } = {}
	if type(data) ~= "table" then
		return clean
	end
	local ownedByUid: { [string]: boolean } = {}
	if type(data.bagContents) == "table" then
		for _, f in ipairs(data.bagContents) do
			if type(f) == "table" and type(f.uid) == "string" and f.uid ~= "" then
				ownedByUid[f.uid] = true
			end
		end
	end
	local ownedItems: { [string]: boolean } = if type(data.items) == "table" then data.items else {}
	local raw = if type(data.hotbarSlots) == "table" then data.hotbarSlots else {}
	local seenToken: { [string]: boolean } = {}
	for slotIdx = 2, 5 do
		local key = tostring(slotIdx)
		local token = raw[key]
		if type(token) ~= "string" then
			token = raw[slotIdx]
		end
		if type(token) == "string" and not seenToken[token] then
			local itemId = ItemsConfig.parseHotbarToken(token)
			if itemId ~= nil then
				if ownedItems[itemId] == true then
					clean[key] = ItemsConfig.toHotbarToken(itemId)
					seenToken[token] = true
				end
			elseif ownedByUid[token] then
				clean[key] = token
				seenToken[token] = true
			end
		end
	end
	data.hotbarSlots = clean
	return clean
end

-- Pure, unit-tested Minecraft-style auto-fill: places a newly caught fish into the first EMPTY hotbar slot ("2".."5").
-- Never overwrites an already-occupied slot! Returns the filled slot index (2..5) or nil.
function DataService.autoFillHotbarSlot(data: any, fishUid: string): number?
	if type(data) ~= "table" or type(fishUid) ~= "string" or fishUid == "" then
		return nil
	end
	local clean = DataService.pruneHotbarSlots(data)
	for slotIdx = 2, 5 do
		if clean[tostring(slotIdx)] == fishUid then
			return slotIdx
		end
	end
	for slotIdx = 2, 5 do
		local key = tostring(slotIdx)
		if clean[key] == nil then
			clean[key] = fishUid
			return slotIdx
		end
	end
	return nil
end

function DataService.migrateLevelToV7(data: any): any
	local oldLevel = math.max(1, math.floor(tonumber(data.level) or 1))
	local total = math.max(0, math.floor(tonumber(data.xp) or 0))
	for l = 1, oldLevel - 1 do
		total += 60 + (l - 1) * 45 -- OLD curve
	end
	local level = 1
	while level < Progression.MaxLevel and total >= Progression.xpForNextLevel(level) do
		total -= Progression.xpForNextLevel(level)
		level += 1
	end
	local legacyFloor = Progression.computeLegacyLevelFloor(data)
	if level < legacyFloor then
		level = legacyFloor
		total = 0
	end
	data.level = level
	data.xp = if level >= Progression.MaxLevel then 0 else total
	return data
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
					or key == "marketStock"
					or key == "index"
					or key == "nets"
					or key == "netLevels"
					or key == "boats"
					or key == "badges"
					or key == "bait"
					or key == "claimedIndexMilestones"
					or key == "marketPressure"
					or key == "seenHints"
					or key == "processedReceipts"
					or key == "missions"
					or key == "missionCompletions"
					or key == "storyQuestProgress"
					or key == "companyQuestProgress"
					or key == "talkedNpcs"
					or key == "autoRodRods"
					or key == "rodLevels"
					or key == "potions"
					or key == "catchFilter"
					or key == "hotbarSlots"
					or key == "mazeFirstClearClaimed"
					or key == "mazeRelics"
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
		elseif key == "equippedTitle" and type(value) == "string" then
			merged.equippedTitle = value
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

	-- Migration v5 -> v7: Rarity + Weight + Safety Keep Catch Filter & Equippable Player Titles
	merged.catchFilter = CatchFilter.normalize(merged.catchFilter)
	if type(merged.equippedTitle) == "string" then
		local migratedTitle = TitlesConfig.LegacyMigrations[merged.equippedTitle]
		if migratedTitle then
			merged.equippedTitle = migratedTitle
		end
		if not TitlesConfig.ById[merged.equippedTitle] then
			merged.equippedTitle = nil
		end
	else
		merged.equippedTitle = nil
	end

	merged.schemaVersion = CURRENT_SCHEMA_VERSION
	merged.lastMessinaTreasureClaim = math.max(0, math.floor(tonumber(merged.lastMessinaTreasureClaim) or 0))
	local cleanRelicClaims: { [string]: number } = {}
	if type(merged.lastMessinaRelicClaims) == "table" then
		for k, v in pairs(merged.lastMessinaRelicClaims) do
			if type(k) == "string" then
				cleanRelicClaims[k] = math.max(0, math.floor(tonumber(v) or 0))
			end
		end
	end
	merged.lastMessinaRelicClaims = cleanRelicClaims
	merged.dailyStreak = math.clamp(math.floor(tonumber(merged.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)
	merged.lastDailyClaim = math.max(0, math.floor(tonumber(merged.lastDailyClaim) or 0))
	local cleanPotions: { [string]: number } = {}
	local rawPotions = if type(merged.potions) == "table" then merged.potions else {}
	local maxPotionStack = DailyRewardsConfig.MaxStack or 99
	for _, pDef in ipairs(DailyRewardsConfig.Potions) do
		cleanPotions[pDef.id] = math.clamp(math.floor(tonumber(rawPotions[pDef.id]) or 0), 0, maxPotionStack)
	end
	merged.potions = cleanPotions
	if type(merged.activeLuckBoost) == "table" then
		local exp = math.floor(tonumber(merged.activeLuckBoost.expiresAt) or 0)
		local bon = tonumber(merged.activeLuckBoost.bonus) or 0
		if exp <= os.time() or bon <= 0 then
			merged.activeLuckBoost = nil
		else
			local pDef = if type(merged.activeLuckBoost.potionId) == "string"
				then DailyRewardsConfig.PotionById[merged.activeLuckBoost.potionId]
				else nil
			merged.activeLuckBoost.mutationMultiplier = math.max(
				1.0,
				tonumber(merged.activeLuckBoost.mutationMultiplier)
					or (if pDef then pDef.mutationMultiplier else 1.0)
			)
			merged.activeLuckBoost.giantChanceMult = math.max(
				1.0,
				tonumber(merged.activeLuckBoost.giantChanceMult)
					or (if pDef then pDef.giantChanceMult else 1.0)
			)
		end
	else
		merged.activeLuckBoost = nil
	end
	local cleanHints: { [string]: boolean } = {}
	if type(merged.seenHints) == "table" then
		for k, v in pairs(merged.seenHints) do
			if VALID_HINT_IDS[k] and v == true then
				cleanHints[k] = true
			end
		end
	end
	merged.seenHints = cleanHints
	merged.processedReceipts = if type(merged.processedReceipts) == "table" then merged.processedReceipts else {}
	if type(merged.missions) ~= "table" then
		merged.missions = { Catch10 = 0, Sell10 = 0, CatchRare = 0 }
	else
		merged.missions.Catch10 = math.max(0, math.floor(tonumber(merged.missions.Catch10) or 0))
		merged.missions.Sell10 = math.max(0, math.floor(tonumber(merged.missions.Sell10) or 0))
		merged.missions.CatchRare = math.max(0, math.floor(tonumber(merged.missions.CatchRare) or 0))
	end
	local maxDaily = QuestConfig.MaxDailyRepeats
	if type(merged.missionCompletions) ~= "table" then
		merged.missionCompletions = { Catch10 = 0, Sell10 = 0, CatchRare = 0 }
	else
		merged.missionCompletions.Catch10 = math.clamp(math.floor(tonumber(merged.missionCompletions.Catch10) or 0), 0, maxDaily)
		merged.missionCompletions.Sell10 = math.clamp(math.floor(tonumber(merged.missionCompletions.Sell10) or 0), 0, maxDaily)
		merged.missionCompletions.CatchRare = math.clamp(math.floor(tonumber(merged.missionCompletions.CatchRare) or 0), 0, maxDaily)
	end
	local todayKey = QuestConfig.getDailyMissionDayKey()
	local savedDay = math.floor(tonumber(merged.missionResetDay) or 0)
	if savedDay <= 0 then
		merged.missionResetDay = todayKey
	else
		merged.missionResetDay = savedDay
	end
	merged.dailyAllMissionsBonusClaimed = (merged.dailyAllMissionsBonusClaimed == true)
	merged.questStep = math.clamp(math.floor(tonumber(merged.questStep) or 1), 1, QuestConfig.CompletedStepIndex)
	merged.questProgress = math.max(0, math.floor(tonumber(merged.questProgress) or 0))
	merged.storyQuestIndex = math.clamp(
		math.floor(tonumber(merged.storyQuestIndex) or 1),
		1,
		QuestConfig.AllStoryCompleteIndex
	)
	local cleanStoryProg: { [string]: number } = {}
	if type(merged.storyQuestProgress) == "table" then
		for k, v in pairs(merged.storyQuestProgress) do
			if type(k) == "string" and QuestConfig.StoryById[k] ~= nil then
				cleanStoryProg[k] = math.max(0, math.floor(tonumber(v) or 0))
			end
		end
	end
	merged.storyQuestProgress = cleanStoryProg
	merged.companyQuestIndex = math.clamp(
		math.floor(tonumber(merged.companyQuestIndex) or 1),
		1,
		QuestConfig.AllCompanyCompleteIndex
	)
	local cleanCompanyProg: { [string]: number } = {}
	if type(merged.companyQuestProgress) == "table" then
		for k, v in pairs(merged.companyQuestProgress) do
			if type(k) == "string" and QuestConfig.CompanyById[k] ~= nil then
				cleanCompanyProg[k] = math.max(0, math.floor(tonumber(v) or 0))
			end
		end
	end
	merged.companyQuestProgress = cleanCompanyProg
	local cleanTalked: { [string]: boolean } = {}
	if type(merged.talkedNpcs) == "table" then
		for k, v in pairs(merged.talkedNpcs) do
			if type(k) == "string" and v == true then
				cleanTalked[k] = true
			end
		end
	end
	merged.talkedNpcs = cleanTalked
	local cleanAccepted: { [string]: boolean } = {}
	if type(merged.acceptedChapters) == "table" then
		for k, v in pairs(merged.acceptedChapters) do
			if type(k) == "string" and v == true and (QuestConfig.StoryById[k] ~= nil or QuestConfig.CompanyById[k] ~= nil) then
				cleanAccepted[k] = true
			end
		end
	end
	-- Save-safe migration: if active chapter already has progress > 0, preserve it as accepted
	local curSq = QuestConfig.StoryQuests[merged.storyQuestIndex]
	if curSq and (cleanStoryProg[curSq.id] or 0) > 0 then
		cleanAccepted[curSq.id] = true
	end
	local curCq = QuestConfig.CompanyQuests[merged.companyQuestIndex]
	if curCq and (cleanCompanyProg[curCq.id] or 0) > 0 then
		cleanAccepted[curCq.id] = true
	end
	merged.acceptedChapters = cleanAccepted
	local cleanItems: { [string]: boolean } = {}
	if type(merged.items) == "table" then
		for itemId, owned in pairs(merged.items) do
			if type(itemId) == "string" and owned == true and ItemsConfig.ById[itemId] ~= nil then
				cleanItems[itemId] = true
			end
		end
	end
	if merged.companyQuestIndex >= QuestConfig.AllCompanyCompleteIndex then
		cleanItems.MessinaTorch = true
	end
	merged.items = cleanItems
	merged.lastVipCall = math.max(0, math.floor(tonumber(merged.lastVipCall) or 0))
	merged.pearls = math.max(0, math.floor(tonumber(merged.pearls) or 0))
	-- Sanitize Consumable Bait inventory & active equippedBait (Schema v13 Island Bait & Elixir Stalls!)
	local cleanBait: { [string]: number } = {}
	local rawBait = if type(merged.bait) == "table" then merged.bait else {}
	local maxBaitStack = BaitConfig.MaxStack or 999
	for _, bDef in ipairs(BaitConfig.List) do
		local qty = math.clamp(math.floor(tonumber(rawBait[bDef.id]) or 0), 0, maxBaitStack)
		if qty > 0 then
			cleanBait[bDef.id] = qty
		end
	end
	merged.bait = cleanBait
	if type(merged.equippedBait) == "string" and BaitConfig.ById[merged.equippedBait] and (cleanBait[merged.equippedBait] or 0) > 0 then
		merged.equippedBait = merged.equippedBait
	else
		merged.equippedBait = nil
	end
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
	local rawNetLevels = if type(merged.netLevels) == "table" then merged.netLevels else {}
	local cleanNets: { [string]: boolean } = {}
	local cleanNetLevels: { [string]: number } = {}
	if type(merged.nets) == "table" then
		-- Legacy migration: players who owned removed SmallPierNet seamlessly receive HarborTrawlNet at their highest Scoop Lv!
		if merged.nets.SmallPierNet == true then
			cleanNets.HarborTrawlNet = true
			local legacyLvl = NetsConfig.clampScoopLevel(rawNetLevels.SmallPierNet)
			local existingLvl = NetsConfig.clampScoopLevel(rawNetLevels.HarborTrawlNet)
			cleanNetLevels.HarborTrawlNet = math.max(legacyLvl, existingLvl)
		end
		for netId, owned in pairs(merged.nets) do
			if owned and NetsConfig.ById[netId] ~= nil then
				cleanNets[netId] = true
				local curLvl = NetsConfig.clampScoopLevel(rawNetLevels[netId])
				cleanNetLevels[netId] = math.max(cleanNetLevels[netId] or 1, curLvl)
			end
		end
	end
	merged.nets = cleanNets
	merged.netLevels = cleanNetLevels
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
	merged.chestLevel = math.clamp(math.floor(tonumber(merged.chestLevel) or 0), 0, #HarborConfig.Chest.levels)
	merged.customerLevel = math.clamp(math.floor(tonumber(merged.customerLevel) or 1), 1, #HarborConfig.Market.customerLevels)
	merged.registerCash = math.max(0, math.floor(tonumber(merged.registerCash) or 0))
	merged.bagContents = sanitizeFishArray(merged.bagContents)
	merged.bucketContents = sanitizeFishArray(merged.bucketContents)
	merged.aquariumContents = sanitizeFishArray(merged.aquariumContents)
	merged.chestContents = sanitizeFishArray(merged.chestContents)
	merged.marketStock = sanitizeFishArray(merged.marketStock)

	-- Sanitize Minecraft-style persistent fish hotbar slots ("2".."5" -> fish.uid; Slot 1 is always Fishing Rod).
	-- First-time migration: if saved data pre-dates hotbarSlots and player already owns fish, seed top 4 by value into slots 2..5.
	if type(saved.hotbarSlots) ~= "table" then
		merged.hotbarSlots = {}
		if #merged.bagContents > 0 then
			local sorted = table.clone(merged.bagContents)
			table.sort(sorted, function(a, b)
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			end)
			for i = 1, math.min(4, #sorted) do
				merged.hotbarSlots[tostring(i + 1)] = sorted[i].uid
			end
		end
	else
		DataService.pruneHotbarSlots(merged)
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
	merged.autoCollectExpiresAt = math.max(0, math.floor(tonumber(merged.autoCollectExpiresAt) or 0))
	merged.doubleCashExpiresAt = math.max(0, math.floor(tonumber(merged.doubleCashExpiresAt) or 0))
	local cleanDailyBoosts: { [string]: number } = {}
	if type(saved.dailyBoostPurchaseDays) == "table" then
		for boostId, dayVal in pairs(saved.dailyBoostPurchaseDays) do
			if type(boostId) == "string" and VALID_DAILY_BOOST_IDS[boostId] == true then
				local dayNum = math.floor(tonumber(dayVal) or 0)
				if dayNum > 0 then
					cleanDailyBoosts[boostId] = dayNum
				end
			end
		end
	end
	merged.dailyBoostPurchaseDays = cleanDailyBoosts

	-- Sanitize player comfort/assist settings (preserving saved values, defaulting missing toggles cleanly!)
	local savedSettings = if type(saved.settings) == "table" then saved.settings else nil
	local rawSettings = if type(merged.settings) == "table" then merged.settings else {}
	local rawPerf = if savedSettings ~= nil then savedSettings.perfMode else rawSettings.perfMode
	local perfMode: PerfConfig.PerfMode = if rawPerf == "Ultra" or rawPerf == "High" or rawPerf == "Medium" or rawPerf == "Max" or rawPerf == "Low"
		then PerfConfig.normalizeMode(rawPerf)
		elseif rawSettings.lowVfx == true then "Max"
		else "High"
	local rawControl = rawSettings.boatControlMode
	local boatControlMode: "Wheel" | "Arrows" | "Joystick" = if rawControl == "Wheel" or rawControl == "Arrows" or rawControl == "Joystick"
		then rawControl
		else "Wheel"
	local hasSavedPerf = savedSettings ~= nil and (savedSettings.perfMode ~= nil or savedSettings.lowVfx ~= nil)
	merged.settings = {
		sfx = rawSettings.sfx ~= false,
		sfxVolume = if savedSettings and savedSettings.sfx == false and savedSettings.sfxVolume == nil
			then 0
			elseif type(rawSettings.sfxVolume) == "number" then math.clamp(rawSettings.sfxVolume, 0, 1)
			elseif rawSettings.sfx == false then 0
			else 1.0,
		music = rawSettings.music ~= false,
		musicVolume = if type(rawSettings.musicVolume) == "number"
			then math.clamp(rawSettings.musicVolume, 0, 1)
			elseif rawSettings.music == false then 0
			else 1.0,
		shake = rawSettings.shake ~= false,
		autoTap = rawSettings.autoTap ~= false,
		autoFish = rawSettings.autoFish == true,
		autoStock = rawSettings.autoStock ~= false,
		autoStockChest = rawSettings.autoStockChest == true,
		lowVfx = PerfConfig.modeToTier(perfMode) >= 2,
		perfMode = perfMode,
		perfModeExplicit = (rawSettings.perfModeExplicit == true) or hasSavedPerf,
		mobileSteerSens = if type(rawSettings.mobileSteerSens) == "number"
			then math.clamp(rawSettings.mobileSteerSens, 0.5, 1.8)
			else 1.0,
		boatControlMode = boatControlMode,
		showCompass = rawSettings.showCompass ~= false,
		showBackRod = rawSettings.showBackRod ~= false,
	}

	-- Sanitize discoveredLandmarks whitelist (compass summit unlocks)
	local cleanLandmarks: { [string]: boolean } = {}
	if type(merged.discoveredLandmarks) == "table" then
		for k, v in pairs(merged.discoveredLandmarks) do
			if v == true and type(k) == "string" and CompassLandmarks.ById[k] ~= nil then
				cleanLandmarks[k] = true
			end
		end
	end
	merged.discoveredLandmarks = cleanLandmarks

	local cleanStations: { [string]: boolean } = {}
	if type(merged.discoveredStations) == "table" then
		for k, v in pairs(merged.discoveredStations) do
			if v == true and type(k) == "string" and StationsConfig.ById[k] ~= nil then
				cleanStations[k] = true
			end
		end
	end
	merged.discoveredStations = cleanStations
	merged.dailyBeggarXpDay = math.max(0, math.floor(tonumber(merged.dailyBeggarXpDay) or 0))
	merged.dailyBeggarXpCount = math.max(0, math.floor(tonumber(merged.dailyBeggarXpCount) or 0))
	local reqBeggarPearls = TradingBeggarConfig.RequiredPearls
	local cleanBeggarPearls = math.clamp(math.floor(tonumber(merged.tradingBeggarPearls) or 0), 0, reqBeggarPearls)
	local cleanBeggarUnlocked = (merged.tradingBeggarUnlocked == true) or (cleanBeggarPearls >= reqBeggarPearls)
	if cleanBeggarUnlocked and cleanBeggarPearls < reqBeggarPearls then
		cleanBeggarPearls = reqBeggarPearls
	end
	merged.tradingBeggarPearls = cleanBeggarPearls
	merged.tradingBeggarUnlocked = cleanBeggarUnlocked

	-- Migration v6 -> v7: slower XP curve + level gates. Convert lifetime XP from the OLD curve to the
	-- NEW curve, then lift to the legacy floor so owners never sit below the gates of items they own.
	if savedVersion < 7 then
		DataService.migrateLevelToV7(merged)
	end
	merged.level = math.clamp(math.floor(tonumber(merged.level) or 1), 1, Progression.MaxLevel)
	merged.xp = math.max(0, math.floor(tonumber(merged.xp) or 0))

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

local function saveWithLock(userId: number, data: PlayerData, releaseLock: boolean): boolean
	local store = getStore()
	if not store then
		lastSaveAtByUserId[userId] = os.clock()
		return true
	end

	local key = "player_" .. tostring(userId)
	data.lastOnline = os.time()
	local snapshot: any = deepCopy(data)
	local lockConflict = false

	local ok, err = pcall(function()
		store:UpdateAsync(key, function(oldRecord: any)
			if type(oldRecord) == "table" and type(oldRecord._sessionLock) == "table" then
				local lock = oldRecord._sessionLock
				if lock.sessionId ~= nil and lock.sessionId ~= SESSION_ID then
					lockConflict = true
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

	if ok and not lockConflict then
		lastSaveAtByUserId[userId] = os.clock()
		return true
	end

	if not ok then
		warn("[DataService] Save failed for " .. tostring(userId) .. ": " .. tostring(err))
	elseif lockConflict then
		warn("[DataService] Save skipped due to session lock conflict for " .. tostring(userId))
	end
	return false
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

		local lvl = Instance.new("IntValue")
		lvl.Name = "Level"
		lvl.Parent = ls
	end

	local coinsVal = ls:FindFirstChild("Coins") :: IntValue?
	if coinsVal then
		coinsVal.Value = math.floor(data.money)
	end
	local catchesVal = ls:FindFirstChild("Catches") :: IntValue?
	if catchesVal then
		catchesVal.Value = data.stats.totalCatches
	end
	local lvlVal = ls:FindFirstChild("Level") :: IntValue?
	if lvlVal then
		lvlVal.Value = math.max(1, math.floor(data.level or 1))
	end
end

-- Pure, testable: XP gained for a catch from `source` (Rod 100%, AutoRod 40%, Net 25%)
function DataService.computeXpGain(rarity: string, source: string?, sizeTierId: string?): number
	local tier = RarityConfig.Tiers[rarity]
	local base = if tier then tier.xpReward else 10
	local mult = Progression.XpMultiplierBySource[source or "Rod"] or 1.0
	local giantTier = if type(sizeTierId) == "string" then SizeTiers.ById[sizeTierId] else nil
	local giantMult = if giantTier then (giantTier.xpMultiplier or 1.0) else 1.0
	return math.max(1, math.floor(base * mult * giantMult + 0.5))
end

-- Pure, testable: XP earned per fish sold (25% active Rod, 6% AutoRod, 4% Net across Stall, Coral Bay & Offline!)
function DataService.computeSaleXp(rarity: string, source: string?): number
	local tier = RarityConfig.Tiers[rarity]
	local base = if tier then tier.xpReward else 10
	local ratioMap = Progression.SaleXpRatioBySource
	local ratio = if source and ratioMap and ratioMap[source] ~= nil then ratioMap[source] else Progression.SaleXpRatio
	if ratio <= 0 then
		return 0
	end
	return math.max(1, math.floor(base * ratio + 0.5))
end

function DataService.getXpForNextLevel(level: number): number
	return Progression.xpForNextLevel(level)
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
	local awayAtSea = (onCoralBayByPlayer[player] == true)
		or (onMythicZoneByPlayer[player] == true)
		or (onMessinaStraitsByPlayer[player] == true)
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

function DataService.setOnMessinaStraits(player: Player, onIsland: boolean)
	if onMessinaStraitsByPlayer[player] == onIsland then
		return
	end
	onMessinaStraitsByPlayer[player] = onIsland
	if profiles[player] then
		DataService.syncClient(player)
	end
end

function DataService.isOnMessinaStraits(player: Player): boolean
	return onMessinaStraitsByPlayer[player] == true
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

function DataService.setHasDoubleCashPass(player: Player, owned: boolean)
	doubleCashPassByPlayer[player] = owned == true
	if profiles[player] then
		DataService.syncClient(player)
	end
end

function DataService.hasDoubleCashPass(player: Player): boolean
	return doubleCashPassByPlayer[player] == true
end

function DataService.setHasDoubleXpPass(player: Player, owned: boolean)
	doubleXpPassByPlayer[player] = owned == true
	if profiles[player] then
		DataService.syncClient(player)
	end
end

function DataService.hasDoubleXpPass(player: Player): boolean
	return doubleXpPassByPlayer[player] == true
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
			-- Stored giants earn an extra share of the Aquarium Market bonus (that fish's own bonus x tier multiplier)
			local giant = SizeTiers.classify(fish.fishId, tonumber(fish.weight))
			raw += (tonumber(bonusMap[fish.rarity]) or 0.005) * (if giant then giant.aquariumBonusMult else 1)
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

function DataService.getActivePotionModifiers(data: PlayerData, now: number?): (number, number, number)
	local boost = data.activeLuckBoost
	if type(boost) ~= "table" then
		return 0, 1.0, 1.0
	end
	local t = now or os.time()
	if (tonumber(boost.expiresAt) or 0) <= t then
		data.activeLuckBoost = nil
		return 0, 1.0, 1.0
	end
	local pDef = if type(boost.potionId) == "string" then DailyRewardsConfig.PotionById[boost.potionId] else nil
	local luck = math.max(0, tonumber(boost.bonus) or 0)
	local mutMult = math.max(1.0, tonumber(boost.mutationMultiplier) or (if pDef then pDef.mutationMultiplier else 1.0))
	local giantMult = math.max(1.0, tonumber(boost.giantChanceMult) or (if pDef then pDef.giantChanceMult else 1.0))
	return luck, mutMult, giantMult
end

function DataService.getActiveBait(data: PlayerData): BaitConfig.BaitInfo?
	if type(data.equippedBait) ~= "string" or data.equippedBait == "" then
		return nil
	end
	local bDef = BaitConfig.ById[data.equippedBait]
	if not bDef then
		data.equippedBait = nil
		return nil
	end
	local qty = if type(data.bait) == "table" then (tonumber(data.bait[bDef.id]) or 0) else 0
	if qty <= 0 then
		data.equippedBait = nil
		return nil
	end
	return bDef
end

function DataService.getAutoRodSpotInfo(data: PlayerData, spotIndex: number): any
	local rodId = if type(data.autoRodRods) == "table" then data.autoRodRods[spotIndex] else nil
	local base = if type(rodId) == "string" and HarborConfig.AutoRod.byRodId[rodId]
		then HarborConfig.AutoRod.byRodId[rodId]
		else HarborConfig.AutoRod.byRodId.StarterRod
	local lvl = DataService.getRodLevel(data, base.rodId)
	local stats = RodsConfig.getRodStats(base.rodId, lvl)
	-- Auto-Rods inherit your permanent Rod Upgrade speed & visual level, scaled by Progression.Wait!
	local scaledInterval = base.interval * stats.biteSpeedMult * Progression.Wait.AutoRodIntervalScale
	return {
		tier = base.tier,
		rodId = base.rodId,
		rodLevel = lvl,
		label = base.label,
		interval = math.max(Progression.Wait.AutoRodMinInterval, math.floor(scaledInterval * 10 + 0.5) / 10),
		luck = stats.luck,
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

-- Dynamically computes Next Goal Tracker directly from live config prices & level gates!
function DataService.computeNextGoal(data: PlayerData): string
	local lvl = math.max(1, math.floor(tonumber(data.level) or 1))
	local function lvlSuffix(category: string, key: any): string
		local req = Progression.getRequiredLevel(category, key)
		if lvl < req then
			return string.format(" • Needs Lv.%d", req)
		end
		return ""
	end

	if data.bag == "PocketBucket" then
		local sack = BagsConfig.ById.CanvasSack
		return string.format("Next: %s (%s%s)", sack.displayName, Format.money(sack.price), lvlSuffix("Bag", "CanvasSack"))
	end
	if data.autoRods < 1 then
		return string.format("Next: Spring Auto Rod #1 (%s%s)", Format.money(HarborConfig.AutoRod.spotPrices[1]), lvlSuffix("AutoRod", 1))
	end
	if not data.boats.Rowboat then
		local rb = BoatsConfig.ById.Rowboat
		return string.format(
			"Next: %s (%s + %d Pearls%s)",
			rb.displayName,
			Format.money(rb.price),
			rb.pearlCost,
			lvlSuffix("Boat", "Rowboat")
		)
	end
	if data.autoRods < 2 then
		return string.format("Next: Spring Auto Rod #2 (%s%s)", Format.money(HarborConfig.AutoRod.spotPrices[2]), lvlSuffix("AutoRod", 2))
	end
	if data.bucketLevel < 2 then
		local b2 = HarborConfig.Bucket.levels[2]
		return string.format("Next: %s (%s%s)", b2.label, Format.money(b2.price), lvlSuffix("BucketUpgrade", 2))
	end
	if not data.boats.Motorboat then
		local mb = BoatsConfig.ById.Motorboat
		return string.format(
			"Next: %s (%s + %d Pearls%s)",
			mb.displayName,
			Format.money(mb.price),
			mb.pearlCost,
			lvlSuffix("Boat", "Motorboat")
		)
	end
	if not data.boats.Trawler then
		local tr = BoatsConfig.ById.Trawler
		local idx = DataService.getIndexCount(data)
		return string.format(
			"Next: %s (%s + %d🦪 + %d/%d Index%s)",
			tr.displayName,
			Format.money(tr.price),
			tr.pearlCost,
			idx,
			tr.indexRequired,
			lvlSuffix("Boat", "Trawler")
		)
	end
	if not data.boats.SolarYacht then
		local sy = BoatsConfig.ById.SolarYacht
		local idx = DataService.getIndexCount(data)
		return string.format(
			"Next: %s (%s + %d🦪 + %d/%d Index%s)",
			sy.displayName,
			Format.money(sy.price),
			sy.pearlCost,
			idx,
			sy.indexRequired,
			lvlSuffix("Boat", "SolarYacht")
		)
	end
	if not data.boats.RoyalSchooner then
		local rs = BoatsConfig.ById.RoyalSchooner
		local idx = DataService.getIndexCount(data)
		return string.format(
			"Next: %s (%s + %d🦪 + %d/%d Index%s)",
			rs.displayName,
			Format.money(rs.price),
			rs.pearlCost,
			idx,
			rs.indexRequired,
			lvlSuffix("Boat", "RoyalSchooner")
		)
	end
	if not data.rods.PrismaticIndexRod then
		local idx = DataService.getIndexCount(data)
		return string.format("Next: Prismatic Index Rod (%d/20 Unique Fish!)", idx)
	end
	local nextLvl, unlocks = Progression.getNextUnlock(lvl)
	if nextLvl and unlocks and #unlocks > 0 then
		return string.format("Next Unlock: Lv.%d → %s", nextLvl, unlocks[1])
	end
	return "Harbor Legend! Hunt rare mutated Mythics out in the open sea!"
end

function DataService.addPearls(player: Player, amount: number): number
	local data = profiles[player]
	if not data or type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount <= 0 then
		return 0
	end
	local whole = math.floor(amount)
	if whole <= 0 then
		return 0
	end
	data.pearls += whole
	DataService.syncClient(player)
	return whole
end

function DataService.spendPearls(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data or type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount < 0 or data.pearls < amount then
		return false
	end
	data.pearls -= math.floor(amount)
	DataService.syncClient(player)
	return true
end

-- Coalesced non-blocking save respecting Roblox's 6s per-key DataStore write limit
function DataService.saveNow(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	local userId = player.UserId
	local now = os.clock()
	local last = lastSaveAtByUserId[userId] or 0
	local elapsed = now - last

	if elapsed >= MIN_SAVE_INTERVAL then
		local pending = pendingSaveByUserId[userId]
		if pending then
			pcall(task.cancel, pending)
			pendingSaveByUserId[userId] = nil
		end
		lastSaveAtByUserId[userId] = now
		task.spawn(saveWithLock, userId, data, false)
	elseif not pendingSaveByUserId[userId] then
		local waitSec = math.max(0.1, MIN_SAVE_INTERVAL - elapsed)
		pendingSaveByUserId[userId] = task.delay(waitSec, function()
			pendingSaveByUserId[userId] = nil
			local liveData = profiles[player]
			if liveData and player.Parent then
				lastSaveAtByUserId[userId] = os.clock()
				saveWithLock(userId, liveData, false)
			end
		end)
	end
end

-- Synchronous blocking save (strictly for critical Robux ProcessReceipt persistence before returning PurchaseGranted)
function DataService.saveNowBlocking(player: Player): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	local userId = player.UserId
	local pending = pendingSaveByUserId[userId]
	if pending then
		pcall(task.cancel, pending)
		pendingSaveByUserId[userId] = nil
	end
	return saveWithLock(userId, data, false)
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

-- Pure helper: Storage Chest capacity (0 when unowned Lv.0, 40..450 for Lv.1..4)
function DataService.getChestCapacity(data: PlayerData): number
	local lvl = math.floor(tonumber(data.chestLevel) or 0)
	if lvl <= 0 then
		return 0
	end
	local tier = HarborConfig.Chest.levels[math.clamp(lvl, 1, #HarborConfig.Chest.levels)]
	return if tier then tier.capacity else 40
end

-- Pure, unit-testable Timed Auto-Collect Cash helpers (Lv.12 unlock + Cash & Pearls purchase, hard 8-hour cap!)
function DataService.getAutoCollectRemaining(data: PlayerData, nowSec: number?): number
	local now = nowSec or os.time()
	local exp = math.floor(tonumber(data.autoCollectExpiresAt) or 0)
	local rem = exp - now
	if rem <= 0 then
		return 0
	end
	return math.min(rem, HarborConfig.AutoCollectPasses.maxDurationSeconds)
end

function DataService.isAutoCollectActive(data: PlayerData, nowSec: number?): boolean
	if not Progression.isUnlocked("Automation", "AutoCollectCash", math.max(1, math.floor(tonumber(data.level) or 1))) then
		return false
	end
	return DataService.getAutoCollectRemaining(data, nowSec) > 0
end

function DataService.grantAutoCollectDuration(data: PlayerData, addSeconds: number, nowSec: number?): number
	local now = nowSec or os.time()
	local maxDur = HarborConfig.AutoCollectPasses.maxDurationSeconds
	local base = math.max(now, math.floor(tonumber(data.autoCollectExpiresAt) or 0))
	local nextExp = math.min(now + maxDur, base + math.max(0, math.floor(addSeconds)))
	data.autoCollectExpiresAt = nextExp
	return math.max(0, nextExp - now)
end

-- Pure, unit-testable Timed 2x Cash Boost helpers (purchasable at Quartermaster with Coins + Pearls, hard 3-hour stackable cap!)
function DataService.getDoubleCashRemaining(data: PlayerData, nowSec: number?): number
	local now = nowSec or os.time()
	local exp = math.floor(tonumber(data.doubleCashExpiresAt) or 0)
	local rem = exp - now
	if rem <= 0 then
		return 0
	end
	return math.min(rem, HarborConfig.DoubleCashPasses.maxDurationSeconds)
end

function DataService.isDoubleCashActive(data: PlayerData, nowSec: number?, permanentOwned: boolean?): boolean
	if permanentOwned == true then
		return true
	end
	return DataService.getDoubleCashRemaining(data, nowSec) > 0
end

function DataService.isDoubleCashActiveForPlayer(player: Player, data: PlayerData?, nowSec: number?): boolean
	if doubleCashPassByPlayer[player] == true then
		return true
	end
	if data then
		return DataService.getDoubleCashRemaining(data, nowSec) > 0
	end
	return false
end

function DataService.grantDoubleCashDuration(data: PlayerData, addSeconds: number, nowSec: number?): number
	local now = nowSec or os.time()
	local maxDur = HarborConfig.DoubleCashPasses.maxDurationSeconds
	local base = math.max(now, math.floor(tonumber(data.doubleCashExpiresAt) or 0))
	local nextExp = math.min(now + maxDur, base + math.max(0, math.floor(addSeconds)))
	data.doubleCashExpiresAt = nextExp
	return math.max(0, nextExp - now)
end

function DataService.hasBoughtDailyBoostToday(data: PlayerData, packId: string, nowSec: number?): boolean
	local map = data.dailyBoostPurchaseDays
	if type(map) ~= "table" then
		return false
	end
	local todayKey = QuestConfig.getDailyMissionDayKey(nowSec)
	return math.floor(tonumber(map[packId]) or 0) == todayKey
end

function DataService.recordDailyBoostPurchase(data: PlayerData, packId: string, nowSec: number?)
	if not VALID_DAILY_BOOST_IDS[packId] then
		return
	end
	if type(data.dailyBoostPurchaseDays) ~= "table" then
		data.dailyBoostPurchaseDays = {}
	end
	data.dailyBoostPurchaseDays[packId] = QuestConfig.getDailyMissionDayKey(nowSec)
end

function DataService.canBuyDailyAutoCollectCash(data: PlayerData, packId: string, nowSec: number?): (boolean, string?)
	local now = nowSec or os.time()
	if DataService.hasBoughtDailyBoostToday(data, packId, now) then
		return false, "DailyLimitReached"
	end
	if DataService.getAutoCollectRemaining(data, now) > 0 then
		return false, "AlreadyActive"
	end
	return true, nil
end

function DataService.canBuyDailyAutoCollect12h(data: PlayerData, nowSec: number?): (boolean, string?)
	local now = nowSec or os.time()
	if DataService.hasBoughtDailyBoostToday(data, "AutoCollect12h", now) then
		return false, "DailyLimitReached"
	end
	if DataService.getAutoCollectRemaining(data, now) > 0 then
		return false, "AlreadyActive"
	end
	return true, nil
end

function DataService.canBuyDailyDoubleCash(data: PlayerData, packId: string, nowSec: number?): (boolean, string?)
	local now = nowSec or os.time()
	if DataService.hasBoughtDailyBoostToday(data, packId, now) then
		return false, "DailyLimitReached"
	end
	if DataService.getDoubleCashRemaining(data, now) > 0 then
		return false, "AlreadyActive"
	end
	return true, nil
end

local function computeFishListSig(list: { CaughtFish }?): string
	if type(list) ~= "table" or #list == 0 then
		return "0"
	end
	local parts = table.create(#list + 1)
	parts[1] = tostring(#list)
	for i, item in ipairs(list) do
		parts[i + 1] = string.format("%s:%s:%s:%s", tostring(item.uid), tostring(item.locked == true), tostring(item.weight or ""), tostring(item.value or ""))
	end
	return table.concat(parts, "|")
end

local function computeIndexSig(indexMap: { [string]: any }?): string
	if type(indexMap) ~= "table" then
		return "0"
	end
	local count = 0
	local totalCaught = 0
	for _, entry in pairs(indexMap) do
		if type(entry) == "table" then
			count += 1
			totalCaught += tonumber(entry.caught) or 0
		end
	end
	return tostring(count) .. ":" .. tostring(totalCaught)
end

local function flushSyncClient(player: Player)
	pendingSyncByPlayer[player] = nil
	local wantFull = fullSyncByPlayer[player] == true
	fullSyncByPlayer[player] = nil
	if not player.Parent then
		return
	end
	local data = profiles[player]
	if not data then
		return
	end
	updateLeaderstats(player, data)
	DataService.pruneHotbarSlots(data)

	for _, cb in ipairs(onStateSyncedCallbacks) do
		cb(player, data)
	end

	local sigs = lastSyncSigsByPlayer[player]
	if not sigs then
		sigs = { chest = "", bag = "", aquarium = "", index = "" }
		lastSyncSigsByPlayer[player] = sigs
		wantFull = true
	end

	local chestSig = computeFishListSig(data.chestContents)
	local bagSig = computeFishListSig(data.bagContents)
	local aqSig = computeFishListSig(data.aquariumContents)
	local idxSig = computeIndexSig(data.index)

	local sendChest = wantFull or (sigs.chest ~= chestSig)
	local sendBag = wantFull or (sigs.bag ~= bagSig)
	local sendAq = wantFull or (sigs.aquarium ~= aqSig)
	local sendIdx = wantFull or (sigs.index ~= idxSig)

	sigs.chest = chestSig
	sigs.bag = bagSig
	sigs.aquarium = aqSig
	sigs.index = idxSig

	local onIsland = (onCoralBayByPlayer[player] == true)
		or (onMythicZoneByPlayer[player] == true)
		or (onMessinaStraitsByPlayer[player] == true)
	local bagCap = DataService.getBagCapacity(data, onIsland)
	local bucketCap = DataService.getBucketCapacity(data)
	local activeLuckBonus = DataService.getActiveLuckBonus(data)
	player:SetAttribute("ActiveLuckBoost", activeLuckBonus > 0)
	local payload: { [string]: any } = {
		_isDelta = not wantFull,
		money = data.money,
		pearls = data.pearls,
		dailyStreak = data.dailyStreak or 0,
		lastDailyClaim = data.lastDailyClaim or 0,
		potions = data.potions or {},
		activeLuckBoost = data.activeLuckBoost,
		catchFilter = data.catchFilter or {},
		equippedTitle = data.equippedTitle,
		serverTime = os.time(),
		bait = data.bait,
		equippedBait = data.equippedBait,
		claimedIndexMilestones = data.claimedIndexMilestones,
		seenHints = data.seenHints,
		lastVipCall = data.lastVipCall,
		hasExtraCounterSlot = extraCounterPassByPlayer[player] == true,
		hasDoubleCashPass = doubleCashPassByPlayer[player] == true,
		hasDoubleXpPass = doubleXpPassByPlayer[player] == true,
		nextGoal = DataService.computeNextGoal(data),
		xp = data.xp,
		xpNeeded = DataService.getXpForNextLevel(data.level),
		level = data.level,
		rods = data.rods,
		rodLevels = data.rodLevels,
		equippedRod = data.equippedRod,
		boats = data.boats,
		equippedBoat = data.equippedBoat,
		items = data.items or {},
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
		aquariumCount = #(data.aquariumContents or {}),
		aquariumCapacity = DataService.getAquariumCapacity(data),
		aquariumBonusPct = math.floor(DataService.getAquariumMarketBonus(data) * 100 + 0.5),
		chestLevel = data.chestLevel or 0,
		chestCount = #(data.chestContents or {}),
		chestCapacity = DataService.getChestCapacity(data),
		stockCount = #data.marketStock,
		stockCapacity = DataService.getMarketStockCapacity(data),
		registerCash = data.registerCash,
		customerLevel = data.customerLevel,
		nets = data.nets,
		netLevels = data.netLevels or {},
		bag = data.bag,
		bagCapacity = bagCap,
		bagCount = #data.bagContents,
		hotbarSlots = data.hotbarSlots,
		zones = data.zones,
		questStep = data.questStep,
		questProgress = data.questProgress,
		storyQuestIndex = data.storyQuestIndex or 1,
		storyQuestProgress = data.storyQuestProgress or {},
		companyQuestIndex = data.companyQuestIndex or 1,
		companyQuestProgress = data.companyQuestProgress or {},
		talkedNpcs = data.talkedNpcs or {},
		acceptedChapters = data.acceptedChapters or {},
		missions = data.missions,
		missionCompletions = data.missionCompletions,
		missionResetDay = data.missionResetDay,
		dailyAllMissionsBonusClaimed = data.dailyAllMissionsBonusClaimed == true,
		bounty = data.bounty,
		offlineCapHours = data.offlineCapHours,
		autoCollectExpiresAt = math.floor(tonumber(data.autoCollectExpiresAt) or 0),
		autoCollectRemainingSeconds = DataService.getAutoCollectRemaining(data),
		doubleCashExpiresAt = math.floor(tonumber(data.doubleCashExpiresAt) or 0),
		doubleCashRemainingSeconds = DataService.getDoubleCashRemaining(data),
		dailyBoostPurchaseDays = data.dailyBoostPurchaseDays or {},
		onMythicZone = onMythicZoneByPlayer[player] == true,
		onMessinaStraits = onMessinaStraitsByPlayer[player] == true,
		discoveredLandmarks = data.discoveredLandmarks or {},
		discoveredStations = data.discoveredStations or {},
		tradingBeggarPearls = math.max(0, math.floor(tonumber(data.tradingBeggarPearls) or 0)),
		tradingBeggarUnlocked = data.tradingBeggarUnlocked == true,
		stats = data.stats,
	}
	if sendAq then
		payload.aquariumContents = data.aquariumContents or {}
	end
	if sendChest then
		payload.chestContents = data.chestContents or {}
	end
	if sendBag then
		payload.bagContents = data.bagContents
	end
	if sendIdx then
		payload.index = data.index
	end

	Net.get("StateSync"):FireClient(player, payload)
end

function DataService.discoverStation(player: Player, stationId: string): boolean
	local st = StationsConfig.ById[stationId]
	if not st then
		return false
	end
	local data = profiles[player]
	if not data then
		return false
	end
	data.discoveredStations = data.discoveredStations or {}
	if data.discoveredStations[stationId] == true then
		return false
	end
	data.discoveredStations[stationId] = true
	DataService.saveNow(player)
	DataService.syncClient(player)
	Net.get("UpgradeFeedback"):FireClient(player, {
		category = "StationUnlock",
		itemId = stationId,
		displayName = string.format("🗺️ Fast Travel Unlocked: %s!", st.displayName),
	})
	return true
end

-- Coalesces burst state updates within the same frame so each player receives at most 1 StateSync per tick!
function DataService.syncClient(player: Player)
	if not profiles[player] then
		return
	end
	if pendingSyncByPlayer[player] then
		return
	end
	pendingSyncByPlayer[player] = true
	task.defer(flushSyncClient, player)
end

function DataService.addMoney(player: Player, amount: number): number
	local data = profiles[player]
	if not data or type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount <= 0 then
		return 0
	end
	local whole = math.floor(amount)
	if whole <= 0 then
		return 0
	end
	data.money += whole
	data.stats.totalEarned += whole
	DataService.syncClient(player)
	return whole
end

function DataService.spendMoney(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data or type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount < 0 or data.money < amount then
		return false
	end
	data.money -= math.floor(amount)
	DataService.syncClient(player)
	return true
end

function DataService.addXp(player: Player, amount: number): boolean
	local data = profiles[player]
	if not data or type(amount) ~= "number" or amount ~= amount or amount == math.huge or amount <= 0 then
		return false
	end
	if data.level >= Progression.MaxLevel then
		data.xp = 0
		return false
	end
	local xpMult = if doubleXpPassByPlayer[player] == true then (MonetizationConfig.DoubleXpMultiplier or 2.0) else 1.0
	local finalAmount = math.floor(amount * xpMult + 0.5)
	if finalAmount <= 0 then
		return false
	end
	data.xp += finalAmount
	local prevLevel = data.level
	local leveledUp = false
	local coinsTotal, pearlsTotal = 0, 0
	while data.level < Progression.MaxLevel and data.xp >= DataService.getXpForNextLevel(data.level) do
		data.xp -= DataService.getXpForNextLevel(data.level)
		data.level += 1
		leveledUp = true
		local coins, pearls = Progression.getLevelUpReward(data.level)
		coinsTotal += coins
		pearlsTotal += pearls
	end
	if data.level >= Progression.MaxLevel then
		data.xp = 0
	end
	if leveledUp then
		data.money += coinsTotal
		data.pearls += pearlsTotal
		local unlocks = Progression.getUnlocksAtLevel(data.level)
		-- React to Level-Ups: surface any newly unlocked Harbor Story Quest right in the Level-Up banner!
		for _, sq in ipairs(QuestConfig.StoryQuests) do
			if sq.minLevel > prevLevel and sq.minLevel <= data.level and sq.chapter >= (data.storyQuestIndex or 1) then
				table.insert(unlocks, "📜 Quest: " .. sq.title)
			end
		end
		for _, cq in ipairs(QuestConfig.CompanyQuests) do
			if cq.minLevel > prevLevel and cq.minLevel <= data.level and cq.chapter >= (data.companyQuestIndex or 1) then
				table.insert(unlocks, "⚓ Messina: " .. cq.title)
			end
		end
		Net.get("LevelUp"):FireClient(player, {
			level = data.level,
			coins = coinsTotal,
			pearls = pearlsTotal,
			unlocks = unlocks,
		})
	end
	return leveledUp
end

-- Admin-safe direct level setter (clamps 1..MaxLevel, clears partial XP, fires LevelUp if raised).
function DataService.setLevelDirect(player: Player, targetLevel: number): number?
	local data = profiles[player]
	if not data or type(targetLevel) ~= "number" or targetLevel ~= targetLevel then
		return nil
	end
	local clamped = math.clamp(math.floor(targetLevel), 1, Progression.MaxLevel)
	local prevLevel = data.level
	data.level = clamped
	data.xp = 0
	if clamped > prevLevel then
		Net.get("LevelUp"):FireClient(player, {
			level = clamped,
			coins = 0,
			pearls = 0,
			unlocks = Progression.getUnlocksAtLevel(clamped),
		})
	end
	fullSyncByPlayer[player] = true
	DataService.syncClient(player)
	DataService.saveNow(player)
	return clamped
end

-- Admin-safe full profile reset back to a fresh default Lv.1 PlayerData profile.
function DataService.resetProfile(player: Player): PlayerData?
	if not profiles[player] then
		return nil
	end
	local fresh = DataService.createDefaultData()
	profiles[player] = fresh
	extraCounterPassByPlayer[player] = false
	doubleCashPassByPlayer[player] = false
	doubleXpPassByPlayer[player] = false
	lastSyncSigsByPlayer[player] = nil
	fullSyncByPlayer[player] = true
	DataService.syncClient(player)
	DataService.saveNow(player)
	return fresh
end

function DataService.forceFullSync(player: Player)
	fullSyncByPlayer[player] = true
	DataService.syncClient(player)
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
	onMessinaStraitsByPlayer[player] = false

	for _, cb in ipairs(onProfileLoadedCallbacks) do
		cb(player, data)
	end

	fullSyncByPlayer[player] = true
	DataService.syncClient(player)
end

local function handlePlayerRemoving(player: Player)
	local userId = player.UserId
	local pending = pendingSaveByUserId[userId]
	if pending then
		pcall(task.cancel, pending)
		pendingSaveByUserId[userId] = nil
	end
	local data = profiles[player]
	profiles[player] = nil
	pendingSyncByPlayer[player] = nil
	fullSyncByPlayer[player] = nil
	lastSyncSigsByPlayer[player] = nil
	onCoralBayByPlayer[player] = nil
	onMythicZoneByPlayer[player] = nil
	onMessinaStraitsByPlayer[player] = nil
	extraCounterPassByPlayer[player] = nil
	doubleCashPassByPlayer[player] = nil
	doubleXpPassByPlayer[player] = nil
	if data then
		saveWithLock(userId, data, true)
	end
	lastSaveAtByUserId[userId] = nil
end

function DataService.Init()
	Net.get("RequestState").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "RequestState", 2.0) then
			return
		end
		if profiles[player] then
			fullSyncByPlayer[player] = true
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
			if not patch.sfx and type(patch.sfxVolume) ~= "number" then
				data.settings.sfxVolume = 0
			elseif patch.sfx and (tonumber(data.settings.sfxVolume) or 0) <= 0.01 and type(patch.sfxVolume) ~= "number" then
				data.settings.sfxVolume = 1.0
			end
		end
		if type(patch.sfxVolume) == "number" then
			local sv = math.clamp(patch.sfxVolume, 0, 1)
			data.settings.sfxVolume = sv
			data.settings.sfx = sv > 0.005
		end
		if type(patch.music) == "boolean" then
			data.settings.music = patch.music
		end
		if type(patch.musicVolume) == "number" then
			local mv = math.clamp(patch.musicVolume, 0, 1)
			data.settings.musicVolume = mv
			data.settings.music = mv > 0.01
		end
		if type(patch.shake) == "boolean" then
			data.settings.shake = patch.shake
		end
		if type(patch.autoTap) == "boolean" then
			data.settings.autoTap = patch.autoTap
		end
		if type(patch.autoFish) == "boolean" then
			data.settings.autoFish = patch.autoFish
		end
		if type(patch.autoStock) == "boolean" and DataService.isAutoCollectActive(data) then
			data.settings.autoStock = patch.autoStock
		end
		if type(patch.autoStockChest) == "boolean" then
			data.settings.autoStockChest = patch.autoStockChest
		end
		if patch.perfMode == "Ultra" or patch.perfMode == "High" or patch.perfMode == "Medium" or patch.perfMode == "Max" or patch.perfMode == "Low" then
			local normMode = PerfConfig.normalizeMode(patch.perfMode)
			if patch.isAutoInit == true then
				if not data.settings.perfModeExplicit then
					data.settings.perfMode = normMode
					data.settings.lowVfx = PerfConfig.modeToTier(normMode) >= 2
					data.settings.perfModeExplicit = true
				end
			else
				data.settings.perfMode = normMode
				data.settings.lowVfx = PerfConfig.modeToTier(normMode) >= 2
				data.settings.perfModeExplicit = true
			end
		elseif type(patch.lowVfx) == "boolean" then
			data.settings.lowVfx = patch.lowVfx
			data.settings.perfMode = if patch.lowVfx then "Max" else "High"
			data.settings.perfModeExplicit = true
		end
		if type(patch.mobileSteerSens) == "number" then
			data.settings.mobileSteerSens = math.clamp(patch.mobileSteerSens, 0.5, 1.8)
		end
		if patch.boatControlMode == "Wheel" or patch.boatControlMode == "Arrows" or patch.boatControlMode == "Joystick" then
			data.settings.boatControlMode = patch.boatControlMode
		end
		if type(patch.showCompass) == "boolean" then
			data.settings.showCompass = patch.showCompass
		end
		if type(patch.showBackRod) == "boolean" then
			data.settings.showBackRod = patch.showBackRod
		end
		DataService.syncClient(player)
	end)

	Net.get("MarkHintSeen").OnServerEvent:Connect(function(player, hintId)
		if not RateLimiter.allow(player, "MarkHintSeen", 0.2) or not DataService.isValidHintId(hintId) then
			return
		end
		local data = profiles[player]
		if not data then
			return
		end
		if hintId == "SkipAllTabGuides" then
			data.seenHints.SkipAllTabGuides = true
			for k in pairs(OnboardingHints.ByHintId) do
				data.seenHints[k] = true
			end
		else
			data.seenHints[hintId :: string] = true
		end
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

	-- Unified Rarity + Min Weight + Trophy Safety Catch Filter Update (available on ALL rods!)
	Net.get("UpdateCatchFilter").OnServerEvent:Connect(function(player, keyOrRarity, value)
		if not RateLimiter.allow(player, "UpdateCatchFilter", 0.10) or type(keyOrRarity) ~= "string" then
			return
		end
		local data = profiles[player]
		if not data then
			return
		end
		data.catchFilter = CatchFilter.normalize(data.catchFilter)

		if keyOrRarity == "Preset" and type(value) == "string" then
			if not CatchFilter.applyPreset(data.catchFilter, value) then
				return
			end
		elseif keyOrRarity == "MinWeight" then
			data.catchFilter.minWeight = CatchFilter.sanitizeMinWeight(value)
		elseif keyOrRarity == "KeepMutated" and type(value) == "boolean" then
			data.catchFilter.keepMutated = value
		elseif keyOrRarity == "KeepGiants" and type(value) == "boolean" then
			data.catchFilter.keepGiants = value
		elseif keyOrRarity == "KeepNewIndex" and type(value) == "boolean" then
			data.catchFilter.keepNewIndex = value
		elseif keyOrRarity == "KeepBounty" and type(value) == "boolean" then
			data.catchFilter.keepBounty = value
		elseif RarityConfig.Tiers[keyOrRarity] and type(value) == "boolean" then
			-- Enforce at least 1 rarity tier stays enabled so player can never block 100% of catches!
			if not value then
				local othersOn = 0
				for _, r in ipairs(RarityConfig.Order) do
					if r ~= keyOrRarity and data.catchFilter[r] ~= false then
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
			data.catchFilter[keyOrRarity] = value
		else
			return
		end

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
		for userId, pending in pairs(pendingSaveByUserId) do
			pcall(task.cancel, pending)
			pendingSaveByUserId[userId] = nil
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
