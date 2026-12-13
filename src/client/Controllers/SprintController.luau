--!strict

-- Client Unlimited Sprint Controller (Zero Sprint Button UI!):
-- • PC/Laptop: Hold LeftShift / RightShift to run (WalkSpeed 16 -> 26 via server SprintService, smooth FOV 70 -> 78)
-- • Mobile/Touch: Stretch the touch joystick past normal walking radius (>= 0.90 for 0.14s, release < 0.76)
-- • Strictly respects Shark Water slowdown and pauses while menus, fishing, swimming, or boat driving are active

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)

local localPlayer = Players.LocalPlayer

local SprintController = {}

local shiftHeld = false
local touchJoystickSprint = false
local touchStretchSince = 0
local activeSprint = false
local listeners: { (boolean) -> () } = {}
local playerControls: any = nil

local BASE_FOV = 70
local SPRINT_FOV = 78
local TOUCH_SPRINT_ENGAGE_MAG = 0.90
local TOUCH_SPRINT_RELEASE_MAG = 0.76
local TOUCH_SPRINT_HOLD_SEC = 0.14

local function isSprintSuppressed(): boolean
	local ui = UIState.get()
	if ui.hudDimmed or ui.isFishing or ui.isInBoat or ui.isCutscene then
		return true
	end
	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum or hum.Health <= 0 or hum.SeatPart ~= nil then
		return true
	end
	if hum:GetState() == Enum.HumanoidStateType.Swimming then
		return true
	end
	return false
end

local function updateSprintState()
	local rawWants = if InputMode.isTouch() then touchJoystickSprint else shiftHeld
	local wants = rawWants and not isSprintSuppressed()
	if wants ~= activeSprint then
		activeSprint = wants
		Net.get("SetSprint"):FireServer(activeSprint)
		for _, cb in ipairs(listeners) do
			task.spawn(cb, activeSprint)
		end
	end
end

local function getTouchMoveMagnitude(): number
	if not playerControls then
		local ps = localPlayer:FindFirstChildOfClass("PlayerScripts")
		local pm = if ps then ps:FindFirstChild("PlayerModule") else nil
		if pm and pm:IsA("ModuleScript") then
			local ok, mod = pcall(require, pm)
			if ok and type(mod) == "table" and type(mod.GetControls) == "function" then
				local okC, ctrl = pcall(function() return mod:GetControls() end)
				if okC then
					playerControls = ctrl
				end
			end
		end
	end
	if playerControls and type(playerControls.GetMoveVector) == "function" then
		local okV, vec = pcall(function() return playerControls:GetMoveVector() end)
		if okV and typeof(vec) == "Vector3" then
			return math.min(1, vec.Magnitude)
		end
	end
	return 0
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

	InputMode.onChanged(function()
		touchJoystickSprint = false
		touchStretchSince = 0
		updateSprintState()
	end)

	-- Mobile Touch Joystick-Stretch Sprint (~15 Hz hysteresis check)
	local touchAccum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if not InputMode.isTouch() then
			return
		end
		touchAccum += dt
		if touchAccum < 0.066 then
			return
		end
		touchAccum = 0
		if isSprintSuppressed() then
			touchJoystickSprint = false
			touchStretchSince = 0
			updateSprintState()
			return
		end
		local mag = getTouchMoveMagnitude()
		local now = os.clock()
		if not touchJoystickSprint then
			if mag >= TOUCH_SPRINT_ENGAGE_MAG then
				if touchStretchSince == 0 then
					touchStretchSince = now
				elseif (now - touchStretchSince) >= TOUCH_SPRINT_HOLD_SEC then
					touchJoystickSprint = true
					updateSprintState()
				end
			else
				touchStretchSince = 0
			end
		else
			if mag < TOUCH_SPRINT_RELEASE_MAG then
				touchJoystickSprint = false
				touchStretchSince = 0
				updateSprintState()
			end
		end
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
