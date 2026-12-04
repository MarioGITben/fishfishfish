--!strict

-- Reusable Right-Side Slide-In Panel shell (design.md §2, §4, §9, §10):
-- • Keeps the harbor visible on the left instead of blocking center screen
-- • Adapts cleanly from phones (~56% width) to tablets/PC (~36-40% width) via UISizeConstraint
-- • Closes cleanly via large >=48px X button OR tapping the dimmed outside backdrop
-- • Registers with UIState so strictly ONE menu is open at a time and HUD fades smoothly

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.ChunkyUI)
local UIState = require(script.Parent.UIState)

export type SidePanelHandle = {
	menuId: UIState.MenuId,
	backdrop: TextButton,
	panel: Frame,
	header: Frame,
	titleLabel: TextLabel,
	body: Frame,
	setVisible: (visible: boolean) -> (),
}

local SidePanel = {}

function SidePanel.create(props: {
	menuId: UIState.MenuId,
	title: string,
	headerColor: Color3,
	parent: ScreenGui,
	widthScale: number?,
	maxWidth: number?,
}): SidePanelHandle
	local widthScale = props.widthScale or 0.40
	local maxWidth = props.maxWidth or 460

	-- Tap-outside backdrop scrim (gentle dim so harbor stays clearly visible!)
	local backdrop = Instance.new("TextButton")
	backdrop.Name = props.menuId .. "_Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Position = UDim2.fromScale(0, 0)
	backdrop.BackgroundColor3 = Color3.fromRGB(14, 22, 36)
	backdrop.BackgroundTransparency = 0.58
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Visible = false
	backdrop.ZIndex = 24
	backdrop.Parent = props.parent

	local panel = ChunkyUI.createPanel({
		name = props.menuId .. "_SidePanel",
		size = UDim2.new(widthScale, 0, 1, -20),
		position = UDim2.new(1, 30, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = backdrop,
		zIndex = 25,
	})

	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(286, 260)
	constraint.MaxSize = Vector2.new(maxWidth, 820)
	constraint.Parent = panel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 56)
	header.BackgroundColor3 = props.headerColor
	header.BorderSizePixel = 0
	header.ZIndex = 26
	header.Parent = panel
	ChunkyUI.addCorner(header, Palette.UI.CornerRadius)

	local titleLabel = ChunkyUI.createLabel({
		name = "Title",
		text = props.title,
		size = UDim2.new(1, -74, 1, 0),
		position = UDim2.new(0, 16, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 21,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = 27,
		stroke = true,
	})
	titleLabel.TextTruncate = Enum.TextTruncate.AtEnd

	-- Large thumb-friendly >= 48x48 X button (design.md §10)
	ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "X",
		size = UDim2.fromOffset(48, 44),
		position = UDim2.new(1, -8, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DangerAlert,
		textSize = 21,
		parent = header,
		zIndex = 27,
		onClick = function()
			UIState.closeMenu()
		end,
	})

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -16, 1, -66)
	body.Position = UDim2.new(0, 8, 0, 60)
	body.BackgroundTransparency = 1
	body.ZIndex = 26
	body.Parent = panel

	backdrop.MouseButton1Click:Connect(function()
		UIState.closeMenu()
	end)

	local isShown = false
	local function setVisible(visible: boolean)
		if visible == isShown then
			return
		end
		isShown = visible
		if visible then
			backdrop.Visible = true
			panel.Position = UDim2.new(1, 460, 0.5, 0)
			TweenService:Create(panel, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Position = UDim2.new(1, -10, 0.5, 0),
			}):Play()
		else
			local tw = TweenService:Create(panel, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.new(1, 480, 0.5, 0),
			})
			tw:Play()
			tw.Completed:Connect(function()
				if not isShown then
					backdrop.Visible = false
				end
			end)
		end
	end

	UIState.onChanged(function(snap)
		setVisible(snap.activeMenu == props.menuId)
	end)

	return {
		menuId = props.menuId,
		backdrop = backdrop,
		panel = panel,
		header = header,
		titleLabel = titleLabel,
		body = body,
		setVisible = setVisible,
	}
end

return SidePanel
