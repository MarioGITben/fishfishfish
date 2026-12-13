--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local State = {}

local currentState: any = {
	money = 0,
	pearls = 0,
	bait = {},
	equippedBait = nil,
	claimedIndexMilestones = {},
	seenHints = {},
	lastVipCall = 0,
	hasExtraCounterSlot = false,
	nextGoal = "Next: Canvas Sack ($200 • Needs Lv.2)",
	xp = 0,
	xpNeeded = 110,
	level = 1,
	rods = { StarterRod = true },
	rodLevels = { StarterRod = 1 },
	equippedRod = "StarterRod",
	boats = {},
	equippedBoat = nil,
	items = {},
	boatCoolerBonus = 0,
	onCoralBay = false,
	badges = {},
	settings = { sfx = true, music = true, shake = true, lowVfx = false, perfMode = "High", boatControlMode = "Wheel", showCompass = true },
	discoveredLandmarks = {},
	discoveredStations = {},
	autoRods = 0,
	bucketLevel = 1,
	bucketCount = 0,
	bucketCapacity = 10,
	chestLevel = 0,
	chestContents = {},
	chestCount = 0,
	chestCapacity = 0,
	stockCount = 0,
	stockCapacity = 20,
	registerCash = 0,
	customerLevel = 1,
	nets = {},
	bag = "PocketBucket",
	bagCapacity = 5,
	bagCount = 0,
	bagContents = {},
	hotbarSlots = {},
	zones = { ShallowDock = true },
	index = {},
	questStep = 1,
	questProgress = 0,
	acceptedChapters = {},
	talkedNpcs = {},
	missions = { Catch10 = 0, Sell10 = 0, CatchRare = 0 },
	missionCompletions = { Catch10 = 0, Sell10 = 0, CatchRare = 0 },
	missionResetDay = 0,
	dailyAllMissionsBonusClaimed = false,
	bounty = nil,
	offlineCapHours = 2,
	doubleCashExpiresAt = 0,
	doubleCashRemainingSeconds = 0,
	hasDoubleCashPass = false,
	hasDoubleXpPass = false,
	dailyBoostPurchaseDays = {},
	stats = { totalCatches = 0, totalEarned = 0 },
}

local assignedPlotId = 0
local hasSynced = false
local lastSyncServerTime = 0
local lastSyncClock = 0
local listeners: { (any) -> () } = {}
local plotListeners: { (number) -> () } = {}

function State.get(): any
	return currentState
end

function State.isSynced(): boolean
	return hasSynced
end

function State.getServerNow(): number
	if lastSyncServerTime > 0 and lastSyncClock > 0 then
		return lastSyncServerTime + math.max(0, os.clock() - lastSyncClock)
	end
	return os.time()
end

function State.getPlotId(): number
	return assignedPlotId
end

function State.getOwnPlotModel(): Model?
	if assignedPlotId <= 0 then
		return nil
	end
	local plots = workspace:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	local plot = plots:FindFirstChild("Plot" .. tostring(assignedPlotId))
	if plot and plot:IsA("Model") then
		return plot
	end
	return nil
end

function State.onChanged(cb: (any) -> ())
	table.insert(listeners, cb)
	task.defer(cb, currentState)
end

function State.onPlotAssigned(cb: (number) -> ())
	table.insert(plotListeners, cb)
	if assignedPlotId > 0 then
		task.defer(cb, assignedPlotId)
	end
end

function State.init()
	Net.get("StateSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		hasSynced = true
		local srvTime = tonumber(payload.serverTime)
		if srvTime and srvTime > 0 then
			lastSyncServerTime = srvTime
			lastSyncClock = os.clock()
		end
		if payload._isDelta == true and type(currentState) == "table" then
			if payload.aquariumContents == nil then
				payload.aquariumContents = currentState.aquariumContents
			end
			if payload.chestContents == nil then
				payload.chestContents = currentState.chestContents
			end
			if payload.bagContents == nil then
				payload.bagContents = currentState.bagContents
			end
			if payload.index == nil then
				payload.index = currentState.index
			end
			if payload.acceptedChapters == nil then
				payload.acceptedChapters = currentState.acceptedChapters
			end
		end
		currentState = payload
		for _, cb in ipairs(listeners) do
			task.spawn(cb, currentState)
		end
	end)

	Net.get("PlotAssigned").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		assignedPlotId = tonumber(payload.plotId) or 0
		for _, cb in ipairs(plotListeners) do
			task.spawn(cb, assignedPlotId)
		end
		for _, cb in ipairs(listeners) do
			task.spawn(cb, currentState)
		end
	end)

	Net.get("RequestState"):FireServer()
end

return State
