--!strict

-- Unified Dark-Slate Vibrant Modal / Drawer Shell (Reference Images 2 & 3):
-- • Supports layout = "Center" (Fish Index, Harbor Shop, Missions, Fusion) OR layout = "Right" (Bag, Settings)
-- • Dark charcoal body (#1A1D26) + vibrant diagonal-sheen striped header + bright red [X] close button
-- • Smooth pop-in (Center) or slide-in (Right) animations, single-menu UIState integration, tap-outside backdrop close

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
	setHeaderColor: (color: Color3) -> (),
}

local SidePanel = {}

function SidePanel.create(props: {
	menuId: UIState.MenuId,
	title: string,
	headerColor: Color3,
	parent: ScreenGui,
	layout: ("Center" | "Right")?,
	widthScale: number?,
	heightScale: number?,
	maxWidth: number?,
	maxHeight: number?,
}): SidePanelHandle
	local layoutMode = props.layout or "Center"
	local widthScale = props.widthScale or (if layoutMode == "Center" then 0.62 else 0.36)
	local heightScale = props.heightScale or (if layoutMode == "Center" then 0.80 else 0.90)
	local maxWidth = props.maxWidth or (if layoutMode == "Center" then 660 else 410)
	local maxHeight = props.maxHeight or (if layoutMode == "Center" then 520 else 680)

	local backdrop = Instance.new("TextButton")
	backdrop.Name = props.menuId .. "_Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Position = UDim2.fromScale(0, 0)
	backdrop.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
	backdrop.BackgroundTransparency = 0.52
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Visible = false
	backdrop.ZIndex = 24
	backdrop.Parent = props.parent

	local panelPos = if layoutMode == "Center" then UDim2.fromScale(0.5, 0.5) else UDim2.new(1, -12, 0.5, 0)
	local panelAnchor = if layoutMode == "Center" then Vector2.new(0.5, 0.5) else Vector2.new(1, 0.5)

	local panel = ChunkyUI.createPanel({
		name = props.menuId .. "_SidePanel",
		size = UDim2.fromScale(widthScale, heightScale),
		position = panelPos,
		anchorPoint = panelAnchor,
		bgColor = Palette.Colors.DarkPanelBg,
		parent = backdrop,
		zIndex = 25,
	})

	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = Vector2.new(296, 260)
	constraint.MaxSize = Vector2.new(maxWidth, maxHeight)
	constraint.Parent = panel

	local panelScale = Instance.new("UIScale")
	panelScale.Scale = 1
	panelScale.Parent = panel

	local header, titleLabel = ChunkyUI.createStripedHeader({
		parent = panel,
		title = props.title,
		headerColor = props.headerColor,
		height = 50,
		zIndex = 26,
		onClose = function()
			UIState.closeMenu()
		end,
	})

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -16, 1, -62)
	body.Position = UDim2.new(0, 8, 0, 56)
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
			if layoutMode == "Center" then
				panel.Position = UDim2.fromScale(0.5, 0.5)
				panelScale.Scale = 0.86
				TweenService:Create(panelScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1.0,
				}):Play()
			else
				panelScale.Scale = 1.0
				panel.Position = UDim2.new(1, 440, 0.5, 0)
				TweenService:Create(panel, TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
					Position = UDim2.new(1, -12, 0.5, 0),
				}):Play()
			end
		else
			if layoutMode == "Center" then
				local tw = TweenService:Create(panelScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Scale = 0.86,
				})
				tw:Play()
				tw.Completed:Connect(function()
					if not isShown then
						backdrop.Visible = false
					end
				end)
			else
				local tw = TweenService:Create(panel, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = UDim2.new(1, 440, 0.5, 0),
				})
				tw:Play()
				tw.Completed:Connect(function()
					if not isShown then
						backdrop.Visible = false
					end
				end)
			end
		end
	end

	UIState.onChanged(function(snap)
		setVisible(snap.activeMenu == props.menuId)
	end)

	local function setHeaderColor(color: Color3)
		header.BackgroundColor3 = color
	end

	return {
		menuId = props.menuId,
		backdrop = backdrop,
		panel = panel,
		header = header,
		titleLabel = titleLabel,
		body = body,
		setVisible = setVisible,
		setHeaderColor = setHeaderColor,
	}
end

return SidePanel
