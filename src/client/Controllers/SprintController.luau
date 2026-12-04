--!strict

-- Client Unlimited Sprint Controller (Keyboard-Only — zero Sprint Button UI on PC or Mobile!):
-- • PC/Laptop: Hold LeftShift / RightShift to run (WalkSpeed 16 -> 26 via server SprintService, smooth FOV 70 -> 78)
-- • Strictly respects Shark Water slowdown (server clamps speed to 9) and pauses while menus are open

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local UIState = require(script.Parent.Parent.UI.UIState)

local localPlayer = Players.LocalPlayer

local SprintController = {}

local shiftHeld = false
local activeSprint = false
local listeners: { (boolean) -> () } = {}

local BASE_FOV = 70
local SPRINT_FOV = 78

local function updateSprintState()
	local wants = shiftHeld and not UIState.get().hudDimmed
	if wants ~= activeSprint then
		activeSprint = wants
		Net.get("SetSprint"):FireServer(activeSprint)
		for _, cb in ipairs(listeners) do
			task.spawn(cb, activeSprint)
		end
	end
end

function SprintController.isSprinting(): boolean
	return activeSprint
end

function SprintController.onChanged(cb: (boolean) -> ())
	table.insert(listeners, cb)
	task.defer(cb, activeSprint)
end

function SprintController.Init()
	-- PC/Laptop: Hold LeftShift / RightShift to run (zero on-screen Sprint button UI!)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			shiftHeld = true
			updateSprintState()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			shiftHeld = false
			updateSprintState()
		end
	end)

	UIState.onChanged(function()
		updateSprintState()
	end)

	-- Smooth FOV ease when actively moving while sprinting (yields cleanly to Catch Zoom!)
	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if not cam or cam:GetAttribute("CatchZoomActive") == true then
			return
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local isMovingFast = activeSprint
			and char ~= nil
			and char:GetAttribute("IsSprinting") == true
			and hum ~= nil
			and hum.MoveDirection.Magnitude > 0.1
		local targetFov = if isMovingFast then SPRINT_FOV else BASE_FOV
		if math.abs(cam.FieldOfView - targetFov) > 0.05 then
			cam.FieldOfView += (targetFov - cam.FieldOfView) * math.min(1, dt * 8)
		end
	end)
end

return SprintController
