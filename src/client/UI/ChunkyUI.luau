--!strict

-- Chunky Brick Cartoon UI helpers (doc Part 2 §7):
-- Rounded rectangles, thick dark outlines, bright fill, drop shadow, glossy highlight strip, bounce on press.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local ChunkyUI = {}

function ChunkyUI.addCorner(inst: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Palette.UI.CornerRadius
	corner.Parent = inst
	return corner
end

function ChunkyUI.addStroke(inst: GuiObject, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or Palette.UI.StrokeThickness
	stroke.Color = color or Palette.Colors.OutlineDark
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = inst
	return stroke
end

function ChunkyUI.addTextStroke(inst: TextLabel | TextButton, thickness: number?, color: Color3?)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or 2.5
	stroke.Color = color or Palette.Colors.OutlineDark
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = inst
	return stroke
end

function ChunkyUI.createPanel(props: {
	name: string,
	size: UDim2,
	position: UDim2,
	anchorPoint: Vector2?,
	bgColor: Color3?,
	parent: Instance,
	zIndex: number?,
}): Frame
	local frame = Instance.new("Frame")
	frame.Name = props.name
	frame.Size = props.size
	frame.Position = props.position
	frame.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	frame.BackgroundColor3 = props.bgColor or Palette.Colors.PanelBg
	frame.BorderSizePixel = 0
	frame.ZIndex = props.zIndex or 2
	frame.Parent = props.parent

	ChunkyUI.addCorner(frame, Palette.UI.CornerRadius)
	ChunkyUI.addStroke(frame, Palette.UI.ThickStroke, Palette.Colors.OutlineDark)

	return frame
end

function ChunkyUI.createGlossyButton(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	color: Color3,
	textColor: Color3?,
	textSize: number?,
	parent: Instance,
	zIndex: number?,
	onClick: (() -> ())?,
}): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = props.name
	btn.Size = props.size
	btn.Position = props.position or UDim2.new(0, 0, 0, 0)
	btn.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	btn.BackgroundColor3 = props.color
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.FontFace = Palette.Fonts.Heading
	btn.Text = props.text
	btn.TextColor3 = props.textColor or Color3.fromRGB(255, 255, 255)
	btn.TextScaled = false
	btn.TextSize = props.textSize or 20
	btn.ZIndex = props.zIndex or 4
	btn.Parent = props.parent

	ChunkyUI.addCorner(btn, Palette.UI.CornerRadius)
	ChunkyUI.addStroke(btn, Palette.UI.StrokeThickness, Palette.Colors.OutlineDark)
	ChunkyUI.addTextStroke(btn, 2, Palette.Colors.OutlineDark)

	-- Glossy top highlight strip (Part 2 §7)
	local gloss = Instance.new("Frame")
	gloss.Name = "Gloss"
	gloss.Size = UDim2.new(1, -12, 0.36, 0)
	gloss.Position = UDim2.new(0, 6, 0, 4)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.72
	gloss.BorderSizePixel = 0
	gloss.ZIndex = btn.ZIndex + 1
	gloss.Parent = btn
	ChunkyUI.addCorner(gloss, UDim.new(0, 8))

	-- Scale object for thumb-friendly bounce animation on press
	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = btn

	local bounceDown = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local bounceUp = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

	btn.MouseButton1Down:Connect(function()
		TweenService:Create(uiScale, bounceDown, { Scale = 0.92 }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(uiScale, bounceUp, { Scale = 1.0 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, bounceUp, { Scale = 1.0 }):Play()
	end)

	if props.onClick then
		btn.Activated:Connect(props.onClick)
	end

	return btn
end

function ChunkyUI.createLabel(props: {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchorPoint: Vector2?,
	textColor: Color3?,
	textSize: number?,
	font: Font?,
	xAlign: Enum.TextXAlignment?,
	parent: Instance,
	zIndex: number?,
	stroke: boolean?,
}): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = props.name
	lbl.Size = props.size
	lbl.Position = props.position or UDim2.new(0, 0, 0, 0)
	lbl.AnchorPoint = props.anchorPoint or Vector2.new(0, 0)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = props.font or Palette.Fonts.Heading
	lbl.Text = props.text
	lbl.TextColor3 = props.textColor or Palette.Colors.OutlineDark
	lbl.TextSize = props.textSize or 18
	lbl.TextXAlignment = props.xAlign or Enum.TextXAlignment.Center
	lbl.TextWrapped = true
	lbl.ZIndex = props.zIndex or 4
	lbl.Parent = props.parent

	if props.stroke then
		ChunkyUI.addTextStroke(lbl, 2, Palette.Colors.OutlineDark)
	end

	return lbl
end

function ChunkyUI.addRainbowGradient(inst: GuiObject): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 92, 206)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 212, 58)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(68, 224, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(186, 102, 255)),
	})
	grad.Parent = inst
	return grad
end

return ChunkyUI
