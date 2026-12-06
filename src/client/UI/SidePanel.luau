--!strict

-- Unified MagicaVoxel Flat Retro Pixel-RPG Modal / Drawer Shell:
-- • Strictly 0px sharp square double-bordered charcoal boxes (LineJoinMode.Miter)
-- • Supports layout = "Center" or "Right", optional square icon box, counter box, search bar,
--   and viewport-safe detached right-side rarity rail!
-- • Crisp pop-in (Center) or slide-in (Right) animations, single-menu UIState integration, tap-outside close

local SoundService = game:GetService("SoundService")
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
	counterLabel: TextLabel?,
	searchBox: TextBox?,
	rightRail: Frame?,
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
	icon: string?,
	rightCounterText: string?,
	searchPlaceholder: string?,
	onSearchChanged: ((string) -> ())?,
	rightRailWidth: number?,
}): SidePanelHandle
	local layoutMode = props.layout or "Center"
	local widthScale = props.widthScale or (if layoutMode == "Center" then 0.66 else 0.36)
	local heightScale = props.heightScale or (if layoutMode == "Center" then 0.82 else 0.90)
	local maxWidth = props.maxWidth or (if layoutMode == "Center" then 680 else 410)
	local maxHeight = props.maxHeight or (if layoutMode == "Center" then 520 else 680)
	local rightRailW = props.rightRailWidth or 0

	local backdrop = Instance.new("TextButton")
	backdrop.Name = props.menuId .. "_Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Position = UDim2.fromScale(0, 0)
	backdrop.BackgroundColor3 = Palette.Colors.BackdropSea
	backdrop.BackgroundTransparency = 0.48
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Visible = false
	backdrop.ZIndex = 24
	backdrop.Parent = props.parent

	local panelPos = if layoutMode == "Center" then UDim2.fromScale(0.5, 0.5) else UDim2.new(1, -12, 0.5, 0)
	local panelAnchor = if layoutMode == "Center" then Vector2.new(0.5, 0.5) else Vector2.new(1, 0.5)

	local animTarget: Frame
	local panel: Frame
	local rightRail: Frame? = nil

	if rightRailW > 0 and layoutMode == "Center" then
		local stage = Instance.new("Frame")
		stage.Name = props.menuId .. "_CompositeStage"
		stage.Size = UDim2.fromScale(widthScale, heightScale)
		stage.Position = panelPos
		stage.AnchorPoint = panelAnchor
		stage.BackgroundTransparency = 1
		stage.BorderSizePixel = 0
		stage.ZIndex = 25
		stage.Parent = backdrop

		local constraint = Instance.new("UISizeConstraint")
		constraint.MinSize = Vector2.new(340, 270)
		constraint.MaxSize = Vector2.new(maxWidth, maxHeight)
		constraint.Parent = stage

		panel = ChunkyUI.createPanel({
			name = props.menuId .. "_SidePanel",
			size = UDim2.new(1, -(rightRailW + 10), 1, 0),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkPanelBg,
			bgTransparency = 0,
			cornerDots = true,
			parent = stage,
			zIndex = 25,
		})

		local rail = Instance.new("Frame")
		rail.Name = props.menuId .. "_RightRail"
		rail.Size = UDim2.new(0, rightRailW, 1, -56)
		rail.Position = UDim2.new(1, -rightRailW, 0, 54)
		rail.BackgroundTransparency = 1
		rail.BorderSizePixel = 0
		rail.ZIndex = 26
		rail.Parent = stage
		rightRail = rail

		animTarget = stage
	else
		panel = ChunkyUI.createPanel({
			name = props.menuId .. "_SidePanel",
			size = UDim2.fromScale(widthScale, heightScale),
			position = panelPos,
			anchorPoint = panelAnchor,
			bgColor = Palette.Colors.DarkPanelBg,
			bgTransparency = 0,
			cornerDots = true,
			parent = backdrop,
			zIndex = 25,
		})

		local constraint = Instance.new("UISizeConstraint")
		constraint.MinSize = Vector2.new(296, 260)
		constraint.MaxSize = Vector2.new(maxWidth, maxHeight)
		constraint.Parent = panel

		animTarget = panel
	end

	local panelScale = Instance.new("UIScale")
	panelScale.Scale = 1
	panelScale.Parent = animTarget

	local header, titleLabel, counterLabel, searchBox = ChunkyUI.createStripedHeader({
		parent = panel,
		title = props.title,
		headerColor = props.headerColor,
		height = 50,
		zIndex = 26,
		icon = props.icon,
		rightCounterText = props.rightCounterText,
		searchPlaceholder = props.searchPlaceholder,
		onSearchChanged = props.onSearchChanged,
		onClose = function()
			UIState.closeMenu()
		end,
	})

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -18, 1, -64)
	body.Position = UDim2.new(0, 9, 0, 57)
	body.BackgroundTransparency = 1
	body.ZIndex = 26
	body.Parent = panel

	backdrop.MouseButton1Click:Connect(function()
		UIState.closeMenu()
	end)

	local isShown = false
	local function playMenuSwoosh(opening: boolean)
		if SoundService:GetAttribute("_HarborSfxMuted") == true then
			return
		end
		pcall(function()
			local s = Instance.new("Sound")
			s.SoundId = "rbxassetid://9126015484"
			s.Volume = if opening then 0.16 else 0.13
			s.PlaybackSpeed = (if opening then 1.68 else 1.22) + (math.random() - 0.5) * 0.04
			local grp = SoundService:FindFirstChild("HarborSfxGroup")
			if grp and grp:IsA("SoundGroup") then
				s.SoundGroup = grp
			end
			s.Parent = SoundService
			s:Play()
			task.delay(0.8, function()
				if s.Parent then
					s:Destroy()
				end
			end)
		end)
	end

	local function setVisible(visible: boolean)
		if visible == isShown then
			return
		end
		isShown = visible
		playMenuSwoosh(visible)
		if visible then
			backdrop.Visible = true
			if layoutMode == "Center" then
				animTarget.Position = UDim2.fromScale(0.5, 0.5)
				panelScale.Scale = 0.90
				TweenService:Create(panelScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1.0,
				}):Play()
			else
				panelScale.Scale = 1.0
				animTarget.Position = UDim2.new(1, 440, 0.5, 0)
				TweenService:Create(animTarget, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
					Position = UDim2.new(1, -12, 0.5, 0),
				}):Play()
			end
		else
			if layoutMode == "Center" then
				local tw = TweenService:Create(panelScale, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Scale = 0.90,
				})
				tw:Play()
				tw.Completed:Connect(function()
					if not isShown then
						backdrop.Visible = false
					end
				end)
			else
				local tw = TweenService:Create(animTarget, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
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
		counterLabel = counterLabel,
		searchBox = searchBox,
		rightRail = rightRail,
		body = body,
		setVisible = setVisible,
		setHeaderColor = setHeaderColor,
	}
end

return SidePanel
