--!strict

-- MagicaVoxel Bottom-Docked Open-Sides PC HUD Bar:
-- • Shown ONLY in PC mode (strictly hidden on Phones, Tablets & Studio Mobile Emulator!)
-- • Leaves the ENTIRE Left & Right harbor diorama 100% unobstructed!
-- • Two crisp 0px double-bordered charcoal pixel wings flanking the 5-slot center Voxel Flex Hotbar:
--     Left Wing:  Inv [B] | Index [I] | Quests [Q] | Daily [V] | Auto [R]
--     Right Wing: Plot [H] | Travel [T] | Ranks [L] | Guide [G] | Settings [M]
-- • Auto-scales synchronously with FlexHotbarController on narrower viewports & hides while fishing!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local QuestConfig = require(Shared.Config.Quest)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local TutorialCompleteModal = require(script.Parent.Parent.UI.TutorialCompleteModal)
local ContextActionController = require(script.Parent.ContextActionController)
local IndexController = require(script.Parent.IndexController)
local QuestController = require(script.Parent.QuestController)
local SprintController = require(script.Parent.SprintController)
local HudController = require(script.Parent.HudController)
local DailyRewardController = require(script.Parent.DailyRewardController)
local AutoRodController = require(script.Parent.AutoRodController)
local WeatherAndAudioController = require(script.Parent.WeatherAndAudioController)

local PcHotbarController = {}

local pcGui: ScreenGui
local bottomDock: Frame
local dockScale: UIScale

local bagTileBtn: TextButton
local bagTileLabel: TextLabel
local indexTileBtn: TextButton
local indexBadge: TextLabel
local missionTileBtn: TextButton
local missionBadge: TextLabel
local plotTileBtn: TextButton
local plotTileLabel: TextLabel
local dailyTileBtn: TextButton
local dailyTileScale: UIScale
local dailyBadge: TextLabel

local function updateResponsiveScale()
	if not dockScale then
		return
	end
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	dockScale.Scale = math.clamp(vpW / 920, 0.70, 1.0)
end

local function refreshVisibility()
	if not pcGui or not bottomDock then
		return
	end
	local snap = UIState.get()
	local show = InputMode.isPC() and (not snap.hudDimmed) and (not snap.hudHidden) and (not snap.isFishing)
	bottomDock.Visible = show
end

local function refreshState(st: any)
	if not bagTileBtn then
		return
	end
	local bc = tonumber(st.bagCount) or 0
	local cap = math.max(1, tonumber(st.bagCapacity) or 5)
	bagTileLabel.Text = string.format("%d/%d", bc, cap)
	local bagStroke = bagTileBtn:FindFirstChildOfClass("UIStroke")
	if bagStroke then
		bagStroke.Color = if bc >= cap then Palette.Colors.DangerAlert else Palette.HudGlass.Border
	end

	local claimableIdx = IndexController.getClaimableCount(st)
	indexBadge.Visible = claimableIdx > 0
	indexBadge.Text = tostring(claimableIdx) .. "!"

	local claimableMiss = HudController.getClaimableMissionCount(st)
	local stepIdx = tonumber(st.questStep) or 1
	if claimableMiss > 0 then
		missionBadge.Visible = true
		missionBadge.Text = tostring(claimableMiss) .. "!"
		missionBadge.BackgroundColor3 = Palette.Colors.Success
	elseif QuestConfig.Steps[stepIdx] then
		missionBadge.Visible = true
		missionBadge.Text = string.format("%d/%d", stepIdx, #QuestConfig.Steps)
		missionBadge.BackgroundColor3 = Palette.Colors.HeaderGold
	else
		missionBadge.Visible = false
	end

	plotTileLabel.Text = if st.onCoralBay then "Home" else "Plot"
	local plotStroke = plotTileBtn:FindFirstChildOfClass("UIStroke")
	if plotStroke then
		plotStroke.Color = if st.onCoralBay then Palette.Colors.HeaderGold else Palette.HudGlass.Border
	end

	local dailiesUnlocked = TutorialCompleteModal.isDailiesUnlocked(stepIdx)
	if dailyTileBtn then
		dailyTileBtn.Visible = dailiesUnlocked
	end
	if dailyBadge then
		local ready = dailiesUnlocked and DailyRewardController.isClaimable(st)
		dailyBadge.Visible = ready
		dailyBadge.Text = "1!"
		dailyBadge.BackgroundColor3 = Palette.Colors.CloseRed
	end
end

local function createWingTray(name: string, pos: UDim2, anchor: Vector2, align: Enum.HorizontalAlignment, parent: Instance): Frame
	-- Clean floating wing container (no heavy opaque outer box — Reference Image 1!)
	local tray = Instance.new("Frame")
	tray.Name = name
	tray.Size = UDim2.fromOffset(276, 56)
	tray.Position = pos
	tray.AnchorPoint = anchor
	tray.BackgroundTransparency = 1
	tray.BorderSizePixel = 0
	tray.ZIndex = 11
	tray.Parent = parent

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = align
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 6)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = tray
	return tray
end

function PcHotbarController.Init()
	-- Hide Roblox's default Backpack slot (zero bottom-center overlap!)
	task.spawn(function()
		for _ = 1, 5 do
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
			if ok then
				break
			end
			task.wait(0.4)
		end
	end)

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	pcGui = Instance.new("ScreenGui")
	pcGui.Name = "HarborPcBarGui"
	pcGui.ResetOnSpawn = false
	pcGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	pcGui.DisplayOrder = 11
	pcGui.Parent = playerGui

	-- BOTTOM-CENTER MARITIME GLASS DOCK (Left Wing 276 + Gap 20 + Center Hotbar/Boat Pill 308 + Gap 20 + Right Wing 276 = 900px)
	bottomDock = Instance.new("Frame")
	bottomDock.Name = "PcBottomVoxelDock"
	bottomDock.Size = UDim2.fromOffset(900, 58)
	bottomDock.Position = UDim2.new(0.5, 0, 1, -24)
	bottomDock.AnchorPoint = Vector2.new(0.5, 1)
	bottomDock.BackgroundTransparency = 1
	bottomDock.Parent = pcGui

	dockScale = Instance.new("UIScale")
	dockScale.Scale = 1
	dockScale.Parent = bottomDock

	local leftWing = createWingTray("LeftVoxelWing", UDim2.new(0, 0, 1, -1), Vector2.new(0, 1), Enum.HorizontalAlignment.Right, bottomDock)
	local rightWing = createWingTray("RightVoxelWing", UDim2.new(1, 0, 1, -1), Vector2.new(1, 1), Enum.HorizontalAlignment.Left, bottomDock)

	local tileSz = UDim2.fromOffset(50, 52)

	-- LEFT WING: Core Gameplay & Progression (Sleek Maritime Glass Tiles + Modular 3D Icons!)
	bagTileBtn, bagTileLabel = ChunkyUI.createGlassDockTile({
		name = "PcTabBag",
		icon3D = "Bag",
		label = "0/5",
		keyHint = "B",
		accentColor = Palette.Colors.DockWood,
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Bag")
		end,
	})
	bagTileBtn.LayoutOrder = 1

	local idxLbl
	indexTileBtn, idxLbl, indexBadge = ChunkyUI.createGlassDockTile({
		name = "PcTabIndex",
		icon3D = "Index",
		label = "Index",
		keyHint = "I",
		accentColor = Palette.Colors.HeaderSky,
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Index")
		end,
	})
	indexTileBtn.LayoutOrder = 2
	local _ = idxLbl
	UiArrowTutorial.registerTarget("PcTabIndex", indexTileBtn, "Top", "REWARD!")

	local mLbl
	missionTileBtn, mLbl, missionBadge = ChunkyUI.createGlassDockTile({
		name = "PcTabMissions",
		icon3D = "Quests",
		label = "Quests",
		keyHint = "Q",
		accentColor = Palette.Colors.HeaderGold,
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Quests")
		end,
	})
	missionTileBtn.LayoutOrder = 3
	local _2 = mLbl
	UiArrowTutorial.registerTarget("PcTabMissions", missionTileBtn, "Top", "CLAIM!")

	local dailyBtn, _dLbl, dBadge = ChunkyUI.createGlassDockTile({
		name = "PcTabDaily",
		icon3D = "DailyGiftBox",
		label = "Daily",
		keyHint = "V",
		accentColor = Palette.Colors.Success,
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Daily")
		end,
	})
	dailyBtn.LayoutOrder = 4
	dailyBtn.Visible = false
	dailyTileBtn = dailyBtn
	dailyTileScale = Instance.new("UIScale")
	dailyTileScale.Scale = 1
	dailyTileScale.Parent = dailyBtn
	dailyBadge = dBadge
	local _3 = _dLbl

	local autoBtn = ChunkyUI.createGlassDockTile({
		name = "PcTabAutoRods",
		icon3D = "AutoRobot",
		label = "Auto",
		keyHint = "R",
		accentColor = Color3.fromRGB(96, 220, 255),
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			AutoRodController.openToSpot(1)
		end,
	})
	autoBtn.LayoutOrder = 5

	-- RIGHT WING: World Navigation & System (Sleek Maritime Glass Tiles + Modular 3D Icons!)
	plotTileBtn, plotTileLabel = ChunkyUI.createGlassDockTile({
		name = "PcTabPlot",
		icon3D = "Plot",
		label = "Plot",
		keyHint = "H",
		accentColor = Palette.Colors.Success,
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			Net.get("TeleportHome"):FireServer()
		end,
	})
	plotTileBtn.LayoutOrder = 1

	local travelBtn = ChunkyUI.createGlassDockTile({
		name = "PcTabTravel",
		icon3D = "TravelMap",
		label = "Travel",
		keyHint = "T",
		accentColor = Color3.fromRGB(72, 186, 246),
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Teleport")
		end,
	})
	travelBtn.LayoutOrder = 2

	local ranksBtn = ChunkyUI.createGlassDockTile({
		name = "PcTabRanks",
		icon3D = "Ranks",
		label = "Ranks",
		keyHint = "L",
		accentColor = Color3.fromRGB(246, 198, 66),
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Leaderboard")
		end,
	})
	ranksBtn.LayoutOrder = 3

	local settingsBtn = ChunkyUI.createGlassDockTile({
		name = "PcTabSettings",
		icon3D = "Setup",
		label = "Setup",
		keyHint = "M",
		accentColor = Palette.HudGlass.BorderLight,
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Settings")
		end,
	})
	settingsBtn.LayoutOrder = 4

	-- Keep dock responsive to camera viewport width
	local function hookCam()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		end
		updateResponsiveScale()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCam)
	hookCam()

	-- PC Keyboard Hotkeys (guarded against Roblox chat, active textboxes, & active RareSaleGuard / Offline modals!)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil or RareSaleGuard.isOpen() then
			return
		end
		local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
		local offGui = if pg then pg:FindFirstChild("HarborOfflineGui") else nil
		local offBg = if offGui then offGui:FindFirstChild("OfflineBackdrop") else nil
		if offBg and offBg:IsA("GuiObject") and offBg.Visible then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.B then
			UIState.openMenu("Bag")
		elseif kc == Enum.KeyCode.I then
			UIState.openMenu("Index")
		elseif kc == Enum.KeyCode.Q then
			UIState.openMenu("Quests")
		elseif kc == Enum.KeyCode.M then
			UIState.openMenu("Settings")
		elseif kc == Enum.KeyCode.V then
			local curStep = tonumber(State.get().questStep) or 1
			if TutorialCompleteModal.isDailiesUnlocked(curStep) then
				UIState.openMenu("Daily")
			end
		elseif kc == Enum.KeyCode.R then
			AutoRodController.openToSpot(1)
		elseif kc == Enum.KeyCode.T then
			UIState.openMenu("Teleport")
		elseif kc == Enum.KeyCode.L then
			UIState.openMenu("Leaderboard")
		elseif kc == Enum.KeyCode.F2 then
			if Players.LocalPlayer and Players.LocalPlayer:GetAttribute("_IsAdmin") == true then
				UIState.openMenu("Admin")
			end
		elseif kc == Enum.KeyCode.N then
			WeatherAndAudioController.skipTrack()
		elseif kc == Enum.KeyCode.H and not UIState.get().hudDimmed then
			Net.get("TeleportHome"):FireServer()
		elseif kc == Enum.KeyCode.E then
			local curMenu = UIState.get().activeMenu
			if curMenu == "Shop" or curMenu == "Aquarium" or curMenu == "Chest" or curMenu == "AutoRods" then
				UIState.closeMenu()
			elseif not UIState.get().hudDimmed then
				local cur = ContextActionController.getCurrentAction()
				if cur and (cur.key == "SailBay" or cur.key == "SailHome" or cur.key == "BoardBoat") then
					cur.execute()
				end
			end
		elseif kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.Backspace then
			if Players.LocalPlayer and Players.LocalPlayer:GetAttribute("_ShopOverlayOpen") == true then
				return
			end
			UIState.closeMenu()
		end
	end)

	InputMode.onChanged(refreshVisibility)
	UIState.onChanged(refreshVisibility)
	Players.LocalPlayer:GetAttributeChangedSignal("_DrivingHudHidden"):Connect(refreshVisibility)
	State.onChanged(refreshState)
	TutorialCompleteModal.onDailiesRevealed(function()
		refreshState(State.get())
		if dailyTileBtn and dailyTileBtn.Visible and dailyTileScale then
			dailyTileScale.Scale = 0.65
			TweenService:Create(dailyTileScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1.0,
			}):Play()
		end
	end)

	refreshVisibility()
end

return PcHotbarController
