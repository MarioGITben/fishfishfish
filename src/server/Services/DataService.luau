--!strict

-- Server-authoritative player data with DataStore UpdateAsync session locking (doc Part 1 §7).
-- Gracefully falls back to in-memory data if Studio API access is disabled.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local BagsConfig = require(Shared.Config.Bags)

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

export type PlayerData = {
	schemaVersion: number,
	money: number,
	xp: number,
	level: number,
	rods: { [string]: boolean },
	equippedRod: string,
	autoRod: boolean,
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
local CURRENT_SCHEMA_VERSION = 1
local SESSION_LOCK_TIMEOUT = 180 -- seconds before a crashed server's lock can be stolen
local AUTOSAVE_INTERVAL = 60

local SESSION_ID = if game.JobId ~= "" then game.JobId else ("Studio_" .. HttpService:GenerateGUID(false))

local DataService = {}

local dataStore: DataStore? = nil
local useMemoryFallback = false
local profiles: { [Player]: PlayerData } = {}
local readySignals: { [Player]: boolean } = {}
local onProfileLoadedCallbacks: { (Player, PlayerData) -> () } = {}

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
		autoRod = false,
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

local function reconcile(saved: any): PlayerData
	local defaultData = DataService.createDefaultData()
	if type(saved) ~= "table" then
		return defaultData
	end

	local merged: any = deepCopy(defaultData)
	for key, value in pairs(saved) do
		if key ~= "_sessionLock" and merged[key] ~= nil then
			if type(merged[key]) == "table" and type(value) == "table" then
				if key == "bagContents" or key == "index" or key == "nets" then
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
		end
	end

	-- Schema migrations live here as schemaVersion increments
	merged.schemaVersion = CURRENT_SCHEMA_VERSION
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
						return nil -- abort write; another server holds the lock
					end
				end

				local data = reconcile(oldRecord)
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
			-- Only overwrite if we still own the session lock (or no lock exists)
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

function DataService.getBagCapacity(data: PlayerData): number
	local bagInfo = BagsConfig.ById[data.bag]
	return if bagInfo then bagInfo.capacity else 5
end

function DataService.get(player: Player): PlayerData?
	return profiles[player]
end

function DataService.syncClient(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	updateLeaderstats(player, data)

	local bagCap = DataService.getBagCapacity(data)
	local payload = {
		money = data.money,
		xp = data.xp,
		xpNeeded = DataService.getXpForNextLevel(data.level),
		level = data.level,
		rods = data.rods,
		equippedRod = data.equippedRod,
		autoRod = data.autoRod,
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

function DataService.onProfileLoaded(cb: (Player, PlayerData) -> ())
	table.insert(onProfileLoadedCallbacks, cb)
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
	readySignals[player] = true

	for _, cb in ipairs(onProfileLoadedCallbacks) do
		task.spawn(cb, player, data)
	end

	DataService.syncClient(player)
end

local function handlePlayerRemoving(player: Player)
	local data = profiles[player]
	profiles[player] = nil
	readySignals[player] = nil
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
end

function DataService.Start()
	Players.PlayerAdded:Connect(handlePlayerAdded)
	Players.PlayerRemoving:Connect(handlePlayerRemoving)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(handlePlayerAdded, player)
	end

	-- Periodic autosave & session lock heartbeat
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
