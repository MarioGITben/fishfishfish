--!strict

-- Auto-Detecting Input Mode ("PC" | "Touch" | "Gamepad"):
-- Locks cleanly into "Touch" on Phones, Tablets, and Roblox Studio's Mobile Device Emulator
-- (where TouchEnabled=true AND MouseEnabled/KeyboardEnabled are ALSO true!), so moving with
-- mouse/WASD in Studio Emulator NEVER flickers or pops up the PC UI!

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

export type Mode = "PC" | "Touch" | "Gamepad"

local InputMode = {}

local function getViewportWidth(): number
	local cam = workspace.CurrentCamera
	if cam and cam.ViewportSize.X > 0 then
		return cam.ViewportSize.X
	end
	return 1280
end

local function hasTouchGui(): boolean
	local lp = Players.LocalPlayer
	local pg = if lp then lp:FindFirstChild("PlayerGui") else nil
	return pg ~= nil and pg:FindFirstChild("TouchGui") ~= nil
end

local function isTouchDevice(): boolean
	if not UserInputService.TouchEnabled then
		return false
	end
	-- Real phones & tablets have TouchEnabled=true and MouseEnabled=false
	if not UserInputService.MouseEnabled then
		return true
	end
	-- Studio Mobile/Tablet Emulator has TouchEnabled=true AND MouseEnabled=true simultaneously!
	if getViewportWidth() <= 1024 then
		return true
	end
	if RunService:IsStudio() and hasTouchGui() then
		return true
	end
	return false
end

local function detectMode(): Mode
	if isTouchDevice() then
		return "Touch"
	end
	if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Gamepad"
	end
	return "PC"
end

-- Pure testable classifier for any UserInputType
function InputMode.classifyInputType(inputType: Enum.UserInputType): Mode?
	if isTouchDevice() then
		return "Touch"
	end
	if inputType == Enum.UserInputType.Touch then
		return "Touch"
	elseif
		inputType == Enum.UserInputType.Keyboard
		or inputType == Enum.UserInputType.MouseButton1
		or inputType == Enum.UserInputType.MouseButton2
		or inputType == Enum.UserInputType.MouseMovement
		or inputType == Enum.UserInputType.MouseWheel
	then
		return "PC"
	elseif
		inputType == Enum.UserInputType.Gamepad1
		or inputType == Enum.UserInputType.Gamepad2
	then
		return "Gamepad"
	end
	return nil
end

local currentMode: Mode = detectMode()
local listeners: { (Mode) -> () } = {}

local function setMode(nextMode: Mode)
	if nextMode == currentMode then
		return
	end
	currentMode = nextMode
	for _, cb in ipairs(listeners) do
		task.spawn(cb, currentMode)
	end
end

UserInputService.LastInputTypeChanged:Connect(function(lastType)
	local classified = InputMode.classifyInputType(lastType)
	if classified then
		setMode(classified)
	end
end)

task.spawn(function()
	local cam = workspace.CurrentCamera
	if not cam then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Wait()
		cam = workspace.CurrentCamera
	end
	if cam then
		local function checkResize()
			setMode(detectMode())
		end
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(checkResize)
		task.delay(0.2, checkResize)
	end
end)

task.spawn(function()
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	local pg = lp:WaitForChild("PlayerGui", 10)
	if pg then
		if pg:FindFirstChild("TouchGui") then
			setMode(detectMode())
		end
		pg.ChildAdded:Connect(function(child)
			if child.Name == "TouchGui" then
				setMode(detectMode())
			end
		end)
	end
end)

function InputMode.get(): Mode
	return currentMode
end

function InputMode.isPC(): boolean
	return currentMode == "PC"
end

function InputMode.isTouch(): boolean
	return currentMode == "Touch"
end

function InputMode.onChanged(cb: (Mode) -> ())
	table.insert(listeners, cb)
	task.defer(cb, currentMode)
end

return InputMode
