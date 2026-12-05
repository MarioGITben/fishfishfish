--!strict

-- Global (OrderedDataStore) & Live Server Leaderboards Service:
-- Tracks 3 categories: TotalEarned ("Richest Harbors"), TotalCatches ("Master Anglers"), and Level ("Top Captains").
-- Gracefully falls back to live server snapshots when Studio API Services are disabled.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)
local DataService = require(script.Parent.DataService)

export type BoardMetric = "TotalEarned" | "TotalCatches" | "Level"

export type BoardEntry = {
	rank: number,
	userId: number,
	name: string,
	value: number,
}

export type PlayerSnapshot = {
	userId: number,
	name: string,
	totalEarned: number,
	totalCatches: number,
	level: number,
}

local STORE_NAMES: { [BoardMetric]: string } = {
	TotalEarned = "HarborLB_Earned_v1",
	TotalCatches = "HarborLB_Catches_v1",
	Level = "HarborLB_Level_v1",
}

local METRICS: { BoardMetric } = { "TotalEarned", "TotalCatches", "Level" }
local GLOBAL_LIMIT = 25
local PUSH_INTERVAL = 90
local REFRESH_INTERVAL = 60

local LeaderboardService = {}

local stores: { [BoardMetric]: OrderedDataStore } = {}
local odsAvailable = false
local globalCache: { [BoardMetric]: { BoardEntry } } = {
	TotalEarned = {},
	TotalCatches = {},
	Level = {},
}
local lastPushedByUser: { [number]: { [BoardMetric]: number } } = {}
local nameCache: { [number]: string } = {}
local lastGlobalUpdatedAt = 0

function LeaderboardService.formatBoardEntry(rank: number, userId: number, name: string, value: number): BoardEntry
	return {
		rank = math.max(1, math.floor(rank)),
		userId = math.floor(userId),
		name = if type(name) == "string" and name ~= "" then name else ("Angler #" .. tostring(userId)),
		value = math.max(0, math.floor(value + 0.5)),
	}
end

local function metricFromSnapshot(snap: PlayerSnapshot, metric: BoardMetric): number
	if metric == "TotalEarned" then
		return snap.totalEarned
	elseif metric == "TotalCatches" then
		return snap.totalCatches
	else
		return snap.level
	end
end

-- Pure, unit-testable deterministic descending server leaderboard builder!
function LeaderboardService.buildServerBoard(snapshots: { PlayerSnapshot }, metric: BoardMetric): { BoardEntry }
	local list: { { userId: number, name: string, value: number } } = {}
	for _, s in ipairs(snapshots) do
		table.insert(list, {
			userId = s.userId,
			name = s.name,
			value = math.max(0, math.floor(metricFromSnapshot(s, metric) + 0.5)),
		})
	end
	table.sort(list, function(a, b)
		if a.value ~= b.value then
			return a.value > b.value
		end
		return a.userId < b.userId
	end)

	local out: { BoardEntry } = {}
	for i, item in ipairs(list) do
		table.insert(out, LeaderboardService.formatBoardEntry(i, item.userId, item.name, item.value))
	end
	return out
end

local function resolveUserName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		nameCache[userId] = online.DisplayName
		return online.DisplayName
	end
	local ok, fetched = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(fetched) == "string" and fetched ~= "" then
		nameCache[userId] = fetched
		return fetched
	end
	return "Angler #" .. tostring(userId)
end

local function collectLiveSnapshots(): { PlayerSnapshot }
	local snaps: { PlayerSnapshot } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local data = DataService.get(p)
		if data then
			nameCache[p.UserId] = p.DisplayName
			table.insert(snaps, {
				userId = p.UserId,
				name = p.DisplayName,
				totalEarned = math.max(math.floor(data.money or 0), math.floor((data.stats and data.stats.totalEarned) or 0)),
				totalCatches = math.floor((data.stats and data.stats.totalCatches) or 0),
				level = math.max(1, math.floor(data.level or 1)),
			})
		end
	end
	return snaps
end

local function buildAllServerBoards(): { [BoardMetric]: { BoardEntry } }
	local snaps = collectLiveSnapshots()
	return {
		TotalEarned = LeaderboardService.buildServerBoard(snaps, "TotalEarned"),
		TotalCatches = LeaderboardService.buildServerBoard(snaps, "TotalCatches"),
		Level = LeaderboardService.buildServerBoard(snaps, "Level"),
	}
end

local function pushPlayerScores(player: Player)
	if not odsAvailable or player.UserId <= 0 then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end

	local values: { [BoardMetric]: number } = {
		TotalEarned = math.max(math.floor(data.money or 0), math.floor((data.stats and data.stats.totalEarned) or 0)),
		TotalCatches = math.floor((data.stats and data.stats.totalCatches) or 0),
		Level = math.max(1, math.floor(data.level or 1)),
	}

	local prev = lastPushedByUser[player.UserId]
	if not prev then
		prev = {}
		lastPushedByUser[player.UserId] = prev
	end

	for _, metric in ipairs(METRICS) do
		local val = values[metric]
		if val > 0 and prev[metric] ~= val then
			local store = stores[metric]
			if store then
				local ok = pcall(function()
					store:SetAsync(tostring(player.UserId), val)
				end)
				if ok then
					prev[metric] = val
				end
			end
		end
	end
end

local function refreshGlobalBoards()
	local serverBoards = buildAllServerBoards()
	if not odsAvailable then
		-- Studio / offline fallback: mirror live server rankings cleanly so 3D boards & UI stay populated!
		globalCache = serverBoards
		lastGlobalUpdatedAt = os.time()
		return
	end

	for _, metric in ipairs(METRICS) do
		local store = stores[metric]
		if store then
			local ok, pages = pcall(function()
				return store:GetSortedAsync(false, GLOBAL_LIMIT)
			end)
			if ok and pages then
				local entries: { BoardEntry } = {}
				local currentPage = pages:GetCurrentPage()
				for rank, row in ipairs(currentPage) do
					local uid = tonumber(row.key) or 0
					local val = tonumber(row.value) or 0
					if uid > 0 then
						table.insert(entries, LeaderboardService.formatBoardEntry(rank, uid, resolveUserName(uid), val))
					end
				end
				-- If OrderedDataStore is brand-new/empty, seed view with live server players!
				globalCache[metric] = if #entries > 0 then entries else serverBoards[metric]
			end
		end
	end
	lastGlobalUpdatedAt = os.time()
end

local function buildPayload(): { [string]: any }
	local serverBoards = buildAllServerBoards()
	local globalOut: { [BoardMetric]: { BoardEntry } } = {
		TotalEarned = if #globalCache.TotalEarned > 0 then globalCache.TotalEarned else serverBoards.TotalEarned,
		TotalCatches = if #globalCache.TotalCatches > 0 then globalCache.TotalCatches else serverBoards.TotalCatches,
		Level = if #globalCache.Level > 0 then globalCache.Level else serverBoards.Level,
	}
	return {
		global = globalOut,
		server = serverBoards,
		updatedAt = if lastGlobalUpdatedAt > 0 then lastGlobalUpdatedAt else os.time(),
		isGlobalLive = odsAvailable,
	}
end

function LeaderboardService.Init()
	local allOk = true
	for _, metric in ipairs(METRICS) do
		local ok, ods = pcall(function()
			return DataStoreService:GetOrderedDataStore(STORE_NAMES[metric])
		end)
		if ok and ods then
			stores[metric] = ods
		else
			allOk = false
		end
	end
	if allOk then
		-- Lightweight probe so Studio without API Services falls back silently with zero spam
		local probeOk = pcall(function()
			stores.TotalEarned:GetSortedAsync(false, 1)
		end)
		odsAvailable = probeOk
	end

	Net.get("RequestLeaderboard").OnServerEvent:Connect(function(player)
		if not RateLimiter.allow(player, "RequestLeaderboard", 2.5) then
			return
		end
		Net.get("LeaderboardSync"):FireClient(player, buildPayload())
	end)

	DataService.onProfileLoaded(function(player)
		task.delay(1.5, function()
			if player.Parent then
				Net.get("LeaderboardSync"):FireClient(player, buildPayload())
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(player)
		pushPlayerScores(player)
		lastPushedByUser[player.UserId] = nil
	end)
end

function LeaderboardService.Start()
	task.spawn(function()
		task.wait(2.0)
		refreshGlobalBoards()
		Net.get("LeaderboardSync"):FireAllClients(buildPayload())
		while true do
			task.wait(REFRESH_INTERVAL)
			refreshGlobalBoards()
			Net.get("LeaderboardSync"):FireAllClients(buildPayload())
		end
	end)

	task.spawn(function()
		while true do
			task.wait(PUSH_INTERVAL)
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Parent then
					pushPlayerScores(p)
					task.wait(0.4)
				end
			end
		end
	end)
end

return LeaderboardService
