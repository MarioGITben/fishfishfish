--!strict

-- Auto-Detecting Input Mode ("PC" | "Touch" | "Gamepad"):
-- Lets PC/Laptop players use our sleek Keyboard-First UI while phones/tablets automatically get
-- thumb-friendly Touch buttons, switching live if a touchscreen laptop changes input!

local UserInputService = game:GetService("UserInputService")

export type Mode = "PC" | "Touch" | "Gamepad"

local InputMode = {}

-- Pure testable classifier for any UserInputType
function InputMode.classifyInputType(inputType: Enum.UserInputType): Mode?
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

local currentMode: Mode = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	then "Touch"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then "Gamepad"
	else "PC"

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
