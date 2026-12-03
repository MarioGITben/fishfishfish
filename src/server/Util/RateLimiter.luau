--!strict

local Players = game:GetService("Players")

local RateLimiter = {}
local lastActionByPlayer: { [Player]: { [string]: number } } = {}

Players.PlayerRemoving:Connect(function(player)
	lastActionByPlayer[player] = nil
end)

function RateLimiter.allow(player: Player, actionKey: string, cooldownSeconds: number): boolean
	local bucket = lastActionByPlayer[player]
	if not bucket then
		bucket = {}
		lastActionByPlayer[player] = bucket
	end

	local now = os.clock()
	local prev = bucket[actionKey]
	if prev and (now - prev) < cooldownSeconds then
		return false
	end

	bucket[actionKey] = now
	return true
end

return RateLimiter
