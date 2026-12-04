--!strict

-- Client Unlimited Sprint Controller:
-- • PC/Laptop: Hold LeftShift to run (WalkSpeed 16 -> 26 via server SprintService, smooth FOV 70 -> 78)
-- • Mobile/Tablet: Compact "🏃 RUN" toggle button above bottom-left Bag Bar (auto-hidden on PC!)
-- • Strictly respects Shark Water slowdown (server clamps speed to 9) and pauses while menus are open

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)

local localPlayer = Players.LocalPlayer

local SprintController = {}

local sprintGui: ScreenGui
local touchRunBtn: TextButton
local shiftHeld = false
local touchToggled = false
local activeSprint = false
local listeners: { (boolean) -> () } = {}

local BASE_FOV = 70
local SPRINT_FOV = 78

local function updateSprintState()
	local wants = (shiftHeld or touchToggled) and not UIState.get().hudDimmed
	if wants ~= activeSprint then
		activeSprint = wants
		Net.get("SetSprint"):FireServer(activeSprint)
		for _, cb in ipairs(listeners) do
			task.spawn(cb, activeSprint)
		end
	end
	if touchRunBtn then
		touchRunBtn.Visible = InputMode.isTouch() and not UIState.get().hudDimmed
		touchRunBtn.Text = if activeSprint then "🏃 RUN: ON" else "🏃 RUN"
		touchRunBtn.BackgroundColor3 = if activeSprint then Palette.Colors.Success else Palette.Colors.PanelDark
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
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	sprintGui = Instance.new("ScreenGui")
	sprintGui.Name = "HarborSprintGui"
	sprintGui.ResetOnSpawn = false
	sprintGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sprintGui.DisplayOrder = 11
	sprintGui.Parent = playerGui

	-- Touch-only RUN toggle cleanly tucked beside bottom-center (away from lower-left Move Stick!)
	touchRunBtn = ChunkyUI.createGlossyButton({
		name = "TouchRunBtn",
		text = "🏃 RUN",
		size = UDim2.fromOffset(84, 38),
		position = UDim2.new(0.5, -104, 1, -14),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.PanelDark,
		textSize = 13,
		parent = sprintGui,
		zIndex = 11,
		onClick = function()
			touchToggled = not touchToggled
			updateSprintState()
		end,
	})
	touchRunBtn.Visible = InputMode.isTouch()

	-- PC/Laptop: Hold LeftShift to run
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

	InputMode.onChanged(function(mode)
		if mode == "PC" then
			touchToggled = false
		end
		updateSprintState()
	end)

	UIState.onChanged(function()
		updateSprintState()
	end)

	-- Smooth FOV ease when actively moving while sprinting
	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if not cam then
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
