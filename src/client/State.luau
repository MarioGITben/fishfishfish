--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local State = {}

local currentState: any = {
	money = 0,
	xp = 0,
	xpNeeded = 60,
	level = 1,
	rods = { StarterRod = true },
	equippedRod = "StarterRod",
	autoRod = false,
	nets = {},
	bag = "PocketBucket",
	bagCapacity = 5,
	bagCount = 0,
	bagContents = {},
	zones = { ShallowDock = true },
	index = {},
	questStep = 1,
	questProgress = 0,
	bounty = nil,
	offlineCapHours = 2,
	stats = { totalCatches = 0, totalEarned = 0 },
}

local listeners: { (any) -> () } = {}

function State.get(): any
	return currentState
end

function State.onChanged(cb: (any) -> ())
	table.insert(listeners, cb)
	task.defer(cb, currentState)
end

function State.init()
	Net.get("StateSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		currentState = payload
		for _, cb in ipairs(listeners) do
			task.spawn(cb, currentState)
		end
	end)

	Net.get("RequestState"):FireServer()
end

return State
