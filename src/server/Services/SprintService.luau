--!strict

-- Server-authoritative Unlimited Sprint Controller:
-- • WalkSpeed 16 (walk) <-> 26 (sprint) across spacious plots & boulevard
-- • Strictly blocked inside Shark Water (WalkSpeed = 9) and while seated on a boat (16)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local RateLimiter = require(script.Parent.Parent.Util.RateLimiter)

local WALK_SPEED = 16
local SPRINT_SPEED = 26
local SHARK_WATER_SPEED = 9

local SprintService = {}

local wantsSprintByPlayer: { [Player]: boolean } = {}

-- Pure testable speed resolver (allows sprinting while walking on boat decks; blocks only while seated or in Shark Water!)
function SprintService.resolveWalkSpeed(wantsSprint: boolean, inSharkWater: boolean, isSeated: boolean): number
	if inSharkWater then
		return SHARK_WATER_SPEED
	end
	if wantsSprint and not isSeated then
		return SPRINT_SPEED
	end
	return WALK_SPEED
end

function SprintService.applySpeed(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local inShark = char:GetAttribute("InSharkWater") == true
	local isSeated = (char:GetAttribute("DrivingBoat") == true) or (hum.SeatPart ~= nil)
	local wants = wantsSprintByPlayer[player] == true
	local adminOverride = player:GetAttribute("_AdminWalkSpeed")
	local speed: number
	if type(adminOverride) == "number" and adminOverride == adminOverride and adminOverride > 0 and not isSeated then
		speed = math.clamp(adminOverride, 8, 200)
	else
		speed = SprintService.resolveWalkSpeed(wants, inShark, isSeated)
	end
	hum.WalkSpeed = speed
	char:SetAttribute("IsSprinting", speed >= SPRINT_SPEED)
end

function SprintService.Init()
	Net.get("SetSprint").OnServerEvent:Connect(function(player, active)
		if not RateLimiter.allow(player, "SetSprint", 0.08) then
			return
		end
		wantsSprintByPlayer[player] = (active == true)
		SprintService.applySpeed(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		wantsSprintByPlayer[player] = nil
	end)
end

function SprintService.Start()
	local function hookPlayer(player: Player)
		player:GetAttributeChangedSignal("_AdminWalkSpeed"):Connect(function()
			SprintService.applySpeed(player)
		end)
		player.CharacterAdded:Connect(function(char)
			wantsSprintByPlayer[player] = false
			char:GetAttributeChangedSignal("InSharkWater"):Connect(function()
				SprintService.applySpeed(player)
			end)
			char:GetAttributeChangedSignal("DrivingBoat"):Connect(function()
				SprintService.applySpeed(player)
			end)
			local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5) :: Humanoid?
			if hum then
				hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
					SprintService.applySpeed(player)
				end)
			end
			task.defer(SprintService.applySpeed, player)
		end)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
	end
end

return SprintService
