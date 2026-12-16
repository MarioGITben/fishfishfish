--!strict

-- Unified MagicaVoxel Flat Retro Pixel-RPG Modal / Drawer Shell:
-- • Strictly 0px sharp square double-bordered charcoal boxes (LineJoinMode.Miter)
-- • Supports layout = "Center" or "Right", optional square icon box, counter box, search bar,
--   and viewport-safe detached right-side rarity rail!
-- • Crisp pop-in (Center) or slide-in (Right) animations, single-menu UIState integration, tap-outside close

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local OnboardingHints = require(Shared.Config.OnboardingHints)
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.ChunkyUI)
local UIState = require(script.Parent.UIState)
local TabOnboardingController = require(script.Parent.Parent.Controllers.TabOnboardingController)

export type SidePanelHandle = {
	menuId: UIState.MenuId,
	backdrop: TextButton,
	panel: Frame,
	header: Frame,
	titleLabel: TextLabel,
	headerBadgeLabel: TextLabel?,
	capacityFill: Frame?,
	capacityText: TextLabel?,
	counterLabel: TextLabel?,
	searchBox: TextBox?,
	leftRail: Frame?,
	rightRail: Frame?,
	body: Frame,
	setVisible: (visible: boolean) -> (),
	setHeaderColor: (color: Color3) -> (),
}

local SidePanel = {}

local MENU_SWOOSH_ID = "rbxassetid://9126015484"
local MENU_SWOOSH_VOICES = 2
local menuSwooshPool: { Sound } = {}
local menuSwooshCursor = 0
local menuSwooshInitialized = false

local function attachMenuSfxGroup(s: Sound)
	local grp = SoundService:FindFirstChild("HarborSfxGroup")
	if grp and grp:IsA("SoundGroup") then
		s.SoundGroup = grp
		return
	end
	local created = Instance.new("SoundGroup")
	created.Name = "HarborSfxGroup"
	created.Volume = 1
	created.Parent = SoundService
	s.SoundGroup = created
end

local function ensureMenuSwooshPool()
	if menuSwooshInitialized and #menuSwooshPool > 0 and menuSwooshPool[1].Parent ~= nil then
		return
	end
	menuSwooshInitialized = true
	table.clear(menuSwooshPool)

	local existing = SoundService:FindFirstChild("_HarborUiSfxPool")
	local poolFolder: Folder
	if existing and existing:IsA("Folder") then
		poolFolder = existing
	else
		poolFolder = Instance.new("Folder")
		poolFolder.Name = "_HarborUiSfxPool"
		poolFolder.Parent = SoundService
	end

	local createdAny = false
	for i = 1, MENU_SWOOSH_VOICES do
		local voiceName = "MenuSwoosh_" .. tostring(i)
		local existingVoice = poolFolder:FindFirstChild(voiceName)
		local s: Sound
		if existingVoice and existingVoice:IsA("Sound") then
			s = existingVoice
		else
			s = Instance.new("Sound")
			s.Name = voiceName
			s.SoundId = MENU_SWOOSH_ID
			s.Volume = 0.16
			attachMenuSfxGroup(s)
			s.Parent = poolFolder
			createdAny = true
		end
		table.insert(menuSwooshPool, s)
	end

	if createdAny then
		task.spawn(function()
			local probe = Instance.new("Sound")
			probe.Name = "_HarborMenuSwooshProbe"
			probe.SoundId = MENU_SWOOSH_ID
			probe.Volume = 0
			probe.Parent = SoundService
			pcall(function()
				ContentProvider:PreloadAsync({ probe })
			end)
			if probe.Parent then
				probe:Destroy()
			end
		end)
	end
end

ensureMenuSwooshPool()

local function playMenuSwoosh(opening: boolean)
	if SoundService:GetAttribute("_HarborSfxMuted") == true then
		return
	end
	ensureMenuSwooshPool()
	if #menuSwooshPool == 0 then
		return
	end
	menuSwooshCursor = (menuSwooshCursor % #menuSwooshPool) + 1
	local s = menuSwooshPool[menuSwooshCursor]
	pcall(function()
		if not s.SoundGroup then
			attachMenuSfxGroup(s)
		end
		s:Stop()
		s.Volume = if opening then 0.16 else 0.13
		s.PlaybackSpeed = (if opening then 1.68 else 1.22) + (math.random() - 0.5) * 0.04
		s.TimePosition = 0
		s:Play()
	end)
end

function SidePanel.create(props: {
	menuId: UIState.MenuId,
	title: string,
	headerColor: Color3,
	parent: ScreenGui,
	layout: ("Center" | "Right")?,
	theme: ("Voxel" | "WoodBrass")?,
	widthScale: number?,
	heightScale: number?,
	maxWidth: number?,
	maxHeight: number?,
	icon: string?,
	icon3D: string?,
	headerBadgeText: string?,
	showCapacityBar: boolean?,
	rightCounterText: string?,
	searchPlaceholder: string?,
	onSearchChanged: ((string) -> ())?,
	leftRailWidth: number?,
	rightRailWidth: number?,
}): SidePanelHandle
	local layoutMode = props.layout or "Center"
	local useWoodBrass = (props.theme == "WoodBrass")
	local designW = props.maxWidth or (if layoutMode == "Center" then 680 else 380)
	local designH = props.maxHeight or (if layoutMode == "Center" then 520 else 520)
	local rightRailW = props.rightRailWidth or 0
	local leftRailW = props.leftRailWidth or 0

	local backdrop = Instance.new("TextButton")
	backdrop.Name = props.menuId .. "_Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Position = UDim2.fromScale(0, 0)
	backdrop.BackgroundColor3 = Palette.Colors.BackdropSea
	backdrop.BackgroundTransparency = 0.48
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Modal = true
	backdrop.Visible = false
	backdrop.ZIndex = 24
	backdrop.Parent = props.parent

	local panelAnchor = if layoutMode == "Center" then Vector2.new(0.5, 0.5) else Vector2.new(1, 0.5)

	local animTarget: Frame
	local panel: Frame
	local rightRail: Frame? = nil

	if rightRailW > 0 and layoutMode == "Center" then
		local stage = Instance.new("Frame")
		stage.Name = props.menuId .. "_CompositeStage"
		stage.Size = UDim2.fromOffset(designW, designH)
		stage.Position = UDim2.fromScale(0.5, 0.5)
		stage.AnchorPoint = panelAnchor
		stage.BackgroundTransparency = 1
		stage.BorderSizePixel = 0
		stage.ZIndex = 25
		stage.Parent = backdrop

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
		if useWoodBrass then
			local M = Palette.HarborModal
			local p = Instance.new("Frame")
			p.Name = props.menuId .. "_SidePanel"
			p.Size = UDim2.fromOffset(designW, designH)
			p.Position = if layoutMode == "Center" then UDim2.fromScale(0.5, 0.5) else UDim2.new(1, -12, 0.5, 0)
			p.AnchorPoint = panelAnchor
			p.BackgroundColor3 = M.FrameBg
			p.BorderSizePixel = 0
			p.ZIndex = 25
			p.Parent = backdrop
			ChunkyUI.applyPixelChrome(p, {
				steps = 2,
				pixelSize = Palette.UI.PixelStepLarge,
				bgColor = M.FrameBg,
				borderColor = M.FrameBorder,
				topInnerHighlight = true,
			})

			local inner = Instance.new("Frame")
			inner.Name = "WoodBrassInnerRim"
			inner.Size = UDim2.new(1, -6, 1, -6)
			inner.Position = UDim2.fromOffset(3, 3)
			inner.BackgroundTransparency = 1
			inner.ZIndex = 25
			inner.Parent = p
			local is = Instance.new("UIStroke")
			is.Thickness = 1.5
			is.Color = M.FrameInner
			is.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			is.LineJoinMode = Enum.LineJoinMode.Miter
			is.Parent = inner

			ChunkyUI.addBrassCornerBrackets(p, 32)
			panel = p
		else
			panel = ChunkyUI.createPanel({
				name = props.menuId .. "_SidePanel",
				size = UDim2.fromOffset(designW, designH),
				position = if layoutMode == "Center" then UDim2.fromScale(0.5, 0.5) else UDim2.new(1, -12, 0.5, 0),
				anchorPoint = panelAnchor,
				bgColor = Palette.Colors.DarkPanelBg,
				bgTransparency = 0,
				cornerDots = true,
				parent = backdrop,
				zIndex = 25,
			})
		end

		animTarget = panel
	end

	-- Prevent clicks on non-button space inside the modal from leaking through to backdrop.MouseButton1Click
	panel.Active = true
	local clickSink = Instance.new("TextButton")
	clickSink.Name = "_PanelClickSink"
	clickSink.Size = UDim2.fromScale(1, 1)
	clickSink.BackgroundTransparency = 1
	clickSink.BorderSizePixel = 0
	clickSink.Text = ""
	clickSink.AutoButtonColor = false
	clickSink.Active = true
	clickSink.Selectable = false
	clickSink.ZIndex = panel.ZIndex
	clickSink.Parent = panel

	local panelScale = Instance.new("UIScale")
	panelScale.Scale = 1
	panelScale.Parent = animTarget

	local currentBaseScale = 1.0
	local currentSafeCenterY = 360
	local isShown = false

	local function refreshResponsiveLayout()
		local cam = workspace.CurrentCamera
		local vpH = if cam then cam.ViewportSize.Y else 720
		local compact = (vpH <= 480)
		local sc, safeCenterY = ChunkyUI.computeSafeFitScale(designW, designH, {
			minScale = 0.44,
			maxScale = 1.0,
			sidePad = if compact then 8 else 12,
			bottomPad = if compact then 6 else 10,
			extraTopPad = if compact then 2 else 4,
		})
		currentBaseScale = sc
		currentSafeCenterY = safeCenterY
		if isShown then
			panelScale.Scale = currentBaseScale
			if layoutMode == "Center" then
				animTarget.Position = UDim2.new(0.5, 0, 0, currentSafeCenterY)
			else
				animTarget.Position = UDim2.new(1, -12, 0, currentSafeCenterY)
			end
		elseif layoutMode == "Center" then
			panelScale.Scale = currentBaseScale
			animTarget.Position = UDim2.new(0.5, 0, 0, currentSafeCenterY)
		end
	end

	local function hookCamera()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshResponsiveLayout)
		end
		refreshResponsiveLayout()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(refreshResponsiveLayout)
	end)
	hookCamera()

	local header: Frame
	local titleLabel: TextLabel
	local counterLabel: TextLabel? = nil
	local searchBox: TextBox? = nil
	local headerBadgeLabel: TextLabel? = nil
	local capacityFill: Frame? = nil
	local capacityText: TextLabel? = nil

	if useWoodBrass then
		header, titleLabel, counterLabel, searchBox, headerBadgeLabel, capacityFill, capacityText = ChunkyUI.createHarborModalHeader({
			parent = panel,
			title = props.title,
			height = 54,
			zIndex = 26,
			icon3D = props.icon3D,
			icon = props.icon,
			headerBadgeText = props.headerBadgeText,
			showCapacityBar = props.showCapacityBar,
			rightCounterText = props.rightCounterText,
			searchPlaceholder = props.searchPlaceholder,
			onSearchChanged = props.onSearchChanged,
			onClose = function()
				UIState.closeMenu()
			end,
		})
	else
		header, titleLabel, counterLabel, searchBox = ChunkyUI.createStripedHeader({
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
	end

	if OnboardingHints.ByMenuId[props.menuId] then
		local searchWrap = header:FindFirstChild("HeaderSearchWrap")
		if searchWrap and searchWrap:IsA("GuiObject") then
			searchWrap.Position = UDim2.new(1, -92, 0.5, -1)
		end
		local helpBtn = Instance.new("TextButton")
		helpBtn.Name = "HeaderHelpBtn"
		helpBtn.Size = UDim2.fromOffset(30, 28)
		helpBtn.Position = UDim2.new(1, -54, 0.5, -1)
		helpBtn.AnchorPoint = Vector2.new(1, 0.5)
		helpBtn.BackgroundColor3 = Palette.HarborModal.CardDark
		helpBtn.BorderSizePixel = 0
		helpBtn.Text = "?"
		helpBtn.FontFace = Palette.Fonts.Heading
		helpBtn.TextSize = 15
		helpBtn.TextColor3 = Palette.HarborModal.BrassGold
		helpBtn.AutoButtonColor = false
		helpBtn.ZIndex = 29
		helpBtn.Parent = header
		ChunkyUI.applyPixelChrome(helpBtn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.CardDark,
			borderColor = Palette.HarborModal.BrassGold,
			topInnerHighlight = true,
			proxyText = true,
		})
		helpBtn.Activated:Connect(function()
			TabOnboardingController.showForMenu(props.menuId, true)
		end)
	end

	local headerH = if useWoodBrass then 54 else 50
	local leftRail: Frame? = nil
	if leftRailW > 0 then
		local lr = Instance.new("Frame")
		lr.Name = props.menuId .. "_LeftRail"
		lr.Size = UDim2.new(0, leftRailW, 1, -(headerH + 14))
		lr.Position = UDim2.new(0, 10, 0, headerH + 7)
		lr.BackgroundTransparency = 1
		lr.ZIndex = 26
		lr.Parent = panel
		leftRail = lr
	end

	local bodyX = if leftRailW > 0 then (14 + leftRailW) else 10
	local bodyW = if leftRailW > 0 then -(24 + leftRailW) else -20
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, bodyW, 1, -(headerH + 14))
	body.Position = UDim2.new(0, bodyX, 0, headerH + 7)
	body.BackgroundTransparency = 1
	body.ClipsDescendants = true
	body.ZIndex = 26
	body.Parent = panel

	backdrop.MouseButton1Click:Connect(function()
		UIState.closeMenu()
	end)

	local function setVisible(visible: boolean)
		if visible == isShown then
			return
		end
		isShown = visible
		playMenuSwoosh(visible)
		refreshResponsiveLayout()
		if visible then
			backdrop.Visible = true
			if layoutMode == "Center" then
				animTarget.Position = UDim2.new(0.5, 0, 0, currentSafeCenterY)
				panelScale.Scale = currentBaseScale * 0.90
				TweenService:Create(panelScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = currentBaseScale,
				}):Play()
			else
				panelScale.Scale = currentBaseScale
				animTarget.Position = UDim2.new(1, math.ceil(designW * currentBaseScale) + 32, 0, currentSafeCenterY)
				TweenService:Create(animTarget, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
					Position = UDim2.new(1, -12, 0, currentSafeCenterY),
				}):Play()
			end
		else
			if layoutMode == "Center" then
				local tw = TweenService:Create(panelScale, TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Scale = currentBaseScale * 0.90,
				})
				tw:Play()
				tw.Completed:Connect(function()
					if not isShown then
						backdrop.Visible = false
					end
				end)
			else
				local tw = TweenService:Create(animTarget, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = UDim2.new(1, math.ceil(designW * currentBaseScale) + 32, 0, currentSafeCenterY),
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
		headerBadgeLabel = headerBadgeLabel,
		capacityFill = capacityFill,
		capacityText = capacityText,
		counterLabel = counterLabel,
		searchBox = searchBox,
		leftRail = leftRail,
		rightRail = rightRail,
		body = body,
		setVisible = setVisible,
		setHeaderColor = setHeaderColor,
	}
end

return SidePanel
