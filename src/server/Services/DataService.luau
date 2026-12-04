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

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

export type CaughtFish = {
	uid: string,
	fishId: string,
	rarity: string,
	mutation: string?,
	weight: number,
	value: number,
	source: "Rod" | "AutoRod" | "Net",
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

export type PlayerData = {
	schemaVersion: number,
	money: number,
	xp: number,
	level: number,
	rods: { [string]: boolean },
	equippedRod: string,
	boats: { [string]: boolean },
	equippedBoat: string?,
	sharkWarned: boolean,
	sharkDeaths: number,
	badges: { [string]: boolean },
	lastTreasureClaim: number,
	settings: PlayerSettings,
	autoRods: number,
	bucketLevel: number,
	bucketContents: { CaughtFish },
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
	bounty: BountyData?,
	offlineCapHours: number,
	lastOnline: number,
	stats: {
		totalCatches: number,
		totalEarned: number,
	},
}

local STORE_NAME = "RunAFishingHarbor_v1"
local CURRENT_SCHEMA_VERSION = 3
local SESSION_LOCK_TIMEOUT = 180
local AUTOSAVE_INTERVAL = 60

local SESSION_ID = if game.JobId ~= "" then game.JobId else ("Studio_" .. HttpService:GenerateGUID(false))

local DataService = {}

local dataStore: DataStore? = nil
local useMemoryFallback = false
local profiles: { [Player]: PlayerData } = {}
local onCoralBayByPlayer: { [Player]: boolean } = {}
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
		money = 0,
		xp = 0,
		level = 1,
		rods = { StarterRod = true },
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
		bucketLevel = 1,
		bucketContents = {},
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
		bounty = nil,
		offlineCapHours = 2,
		lastOnline = os.time(),
		stats = {
			totalCatches = 0,
			totalEarned = 0,
		},
	}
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
					or key == "marketStock"
					or key == "index"
					or key == "nets"
					or key == "boats"
					or key == "badges"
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
		elseif key == "equippedBoat" and type(value) == "string" then
			merged.equippedBoat = value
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

	merged.schemaVersion = CURRENT_SCHEMA_VERSION
	merged.autoRods = math.clamp(math.floor(tonumber(merged.autoRods) or 0), 0, HarborConfig.AutoRod.maxSpots)
	merged.bucketLevel = math.clamp(math.floor(tonumber(merged.bucketLevel) or 1), 1, #HarborConfig.Bucket.levels)
	merged.customerLevel = math.clamp(math.floor(tonumber(merged.customerLevel) or 1), 1, #HarborConfig.Market.customerLevels)
	merged.registerCash = math.max(0, math.floor(tonumber(merged.registerCash) or 0))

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
	return DataService.getBagCapacity(data, onCoralBayByPlayer[player] == true)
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

function DataService.getBucketCapacity(data: PlayerData): number
	local lvl = HarborConfig.Bucket.levels[data.bucketLevel] or HarborConfig.Bucket.levels[1]
	return lvl.capacity
end

function DataService.getCustomerInterval(data: PlayerData): number
	local lvl = HarborConfig.Market.customerLevels[data.customerLevel] or HarborConfig.Market.customerLevels[1]
	return lvl.interval
end

function DataService.get(player: Player): PlayerData?
	return profiles[player]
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

	local onIsland = onCoralBayByPlayer[player] == true
	local bagCap = DataService.getBagCapacity(data, onIsland)
	local bucketCap = DataService.getBucketCapacity(data)
	local payload = {
		money = data.money,
		xp = data.xp,
		xpNeeded = DataService.getXpForNextLevel(data.level),
		level = data.level,
		rods = data.rods,
		equippedRod = data.equippedRod,
		boats = data.boats,
		equippedBoat = data.equippedBoat,
		boatCoolerBonus = DataService.getBoatCoolerBonus(data),
		onCoralBay = onIsland,
		badges = data.badges,
		settings = data.settings,
		autoRods = data.autoRods,
		bucketLevel = data.bucketLevel,
		bucketCount = #data.bucketContents,
		bucketCapacity = bucketCap,
		stockCount = #data.marketStock,
		stockCapacity = HarborConfig.Market.stockCapacity,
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

	for _, cb in ipairs(onProfileLoadedCallbacks) do
		cb(player, data)
	end

	DataService.syncClient(player)
end

local function handlePlayerRemoving(player: Player)
	local data = profiles[player]
	profiles[player] = nil
	onCoralBayByPlayer[player] = nil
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
