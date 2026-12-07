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
local ContextActionController = require(script.Parent.ContextActionController)
local IndexController = require(script.Parent.IndexController)
local QuestController = require(script.Parent.QuestController)
local SprintController = require(script.Parent.SprintController)
local HudController = require(script.Parent.HudController)
local DailyRewardController = require(script.Parent.DailyRewardController)
local AutoRodController = require(script.Parent.AutoRodController)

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
local dailyBadge: TextLabel

local function updateResponsiveScale()
	if not dockScale then
		return
	end
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	dockScale.Scale = math.clamp(vpW / 880, 0.72, 1.0)
end

local function refreshVisibility()
	if not pcGui or not bottomDock then
		return
	end
	local snap = UIState.get()
	local drivingHidden = Players.LocalPlayer:GetAttribute("_DrivingHudHidden") == true
	local show = InputMode.isPC() and (not snap.hudDimmed) and (not snap.isFishing) and (not drivingHidden)
	bottomDock.Visible = show
end

local function refreshState(st: any)
	if not bagTileBtn then
		return
	end
	local bc = tonumber(st.bagCount) or 0
	local cap = math.max(1, tonumber(st.bagCapacity) or 5)
	bagTileLabel.Text = string.format("%d/%d", bc, cap)
	bagTileBtn.BackgroundColor3 = if bc >= cap then Palette.Colors.DangerAlert else Palette.Colors.DockWood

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
	plotTileBtn.BackgroundColor3 = if st.onCoralBay then Palette.Colors.HeaderGold else Palette.Colors.Success

	if dailyBadge then
		local ready = DailyRewardController.isClaimable(st)
		dailyBadge.Visible = ready
		dailyBadge.Text = "1!"
		dailyBadge.BackgroundColor3 = Palette.Colors.CloseRed
	end
end

local function createWingTray(name: string, pos: UDim2, anchor: Vector2, parent: Instance): Frame
	local tray = ChunkyUI.createPanel({
		name = name,
		size = UDim2.fromOffset(258, 58),
		position = pos,
		anchorPoint = anchor,
		bgColor = Palette.Colors.DarkPanelBg,
		parent = parent,
		zIndex = 11,
	})
	-- Separate transparent ContentRow so UIListLayout never collides with PixelInnerFrame!
	local contentRow = Instance.new("Frame")
	contentRow.Name = "ContentRow"
	contentRow.Size = UDim2.fromScale(1, 1)
	contentRow.BackgroundTransparency = 1
	contentRow.ZIndex = 12
	contentRow.Parent = tray

	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 4)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = contentRow
	return contentRow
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

	-- BOTTOM-CENTER FLANKING VOXEL DOCK (Left Wing 258 + Gap 12 + Center Hotbar 312 + Gap 12 + Right Wing 258 = 852px)
	bottomDock = Instance.new("Frame")
	bottomDock.Name = "PcBottomVoxelDock"
	bottomDock.Size = UDim2.fromOffset(852, 64)
	bottomDock.Position = UDim2.new(0.5, 0, 1, -34)
	bottomDock.AnchorPoint = Vector2.new(0.5, 1)
	bottomDock.BackgroundTransparency = 1
	bottomDock.Parent = pcGui

	dockScale = Instance.new("UIScale")
	dockScale.Scale = 1
	dockScale.Parent = bottomDock

	local leftWing = createWingTray("LeftVoxelWing", UDim2.new(0, 0, 1, -3), Vector2.new(0, 1), bottomDock)
	local rightWing = createWingTray("RightVoxelWing", UDim2.new(1, 0, 1, -3), Vector2.new(1, 1), bottomDock)

	local tileSz = UDim2.fromOffset(46, 46)

	-- LEFT WING: Core Gameplay & Progression (Real 3D Modeled Icons — Inv, Index, Missions, Daily, Auto)
	bagTileBtn, bagTileLabel = ChunkyUI.createIconTile({
		name = "PcTabBag",
		icon = "",
		icon3D = "Bag",
		label = "0/5",
		keyHint = "B",
		color = Palette.Colors.DockWood,
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Bag")
		end,
	})
	bagTileBtn.LayoutOrder = 1

	local idxLbl
	indexTileBtn, idxLbl, indexBadge = ChunkyUI.createIconTile({
		name = "PcTabIndex",
		icon = "",
		icon3D = "Index",
		label = "Index",
		keyHint = "I",
		color = Palette.Colors.HeaderSky,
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
	missionTileBtn, mLbl, missionBadge = ChunkyUI.createIconTile({
		name = "PcTabMissions",
		icon = "",
		icon3D = "Quests",
		label = "Quests",
		keyHint = "Q",
		color = Palette.Colors.HeaderGold,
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

	local dailyBtn, _dLbl, dBadge = ChunkyUI.createIconTile({
		name = "PcTabDaily",
		icon = "",
		icon3D = "Daily",
		label = "Daily",
		keyHint = "V",
		color = Palette.Colors.Success,
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Daily")
		end,
	})
	dailyBtn.LayoutOrder = 4
	dailyBadge = dBadge
	local _3 = _dLbl

	local autoBtn = ChunkyUI.createIconTile({
		name = "PcTabAutoRods",
		icon = "",
		icon3D = "Auto",
		label = "Auto",
		keyHint = "R",
		color = Color3.fromRGB(204, 114, 48),
		size = tileSz,
		parent = leftWing,
		zIndex = 12,
		onClick = function()
			AutoRodController.openToSpot(1)
		end,
	})
	autoBtn.LayoutOrder = 5

	-- RIGHT WING: World Navigation & System (Real 3D Modeled Icons — Plot, Travel, Ranks, Guide, Settings)
	plotTileBtn, plotTileLabel = ChunkyUI.createIconTile({
		name = "PcTabPlot",
		icon = "",
		icon3D = "Plot",
		label = "Plot",
		keyHint = "H",
		color = Palette.Colors.Success,
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			Net.get("TeleportHome"):FireServer()
		end,
	})
	plotTileBtn.LayoutOrder = 1

	local travelBtn = ChunkyUI.createIconTile({
		name = "PcTabTravel",
		icon = "",
		icon3D = "Travel",
		label = "Travel",
		keyHint = "T",
		color = Color3.fromRGB(48, 134, 212),
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Teleport")
		end,
	})
	travelBtn.LayoutOrder = 2

	local ranksBtn = ChunkyUI.createIconTile({
		name = "PcTabRanks",
		icon = "",
		icon3D = "Ranks",
		label = "Ranks",
		keyHint = "L",
		color = Color3.fromRGB(218, 156, 38),
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Leaderboard")
		end,
	})
	ranksBtn.LayoutOrder = 3

	local shopPathBtn = ChunkyUI.createIconTile({
		name = "PcTabShopPath",
		icon = "",
		icon3D = "Guide",
		label = "Guide",
		keyHint = "G",
		color = Color3.fromRGB(52, 174, 108),
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			QuestController.showShopGuide()
		end,
	})
	shopPathBtn.LayoutOrder = 4

	local settingsBtn = ChunkyUI.createIconTile({
		name = "PcTabSettings",
		icon = "",
		icon3D = "Setup",
		label = "Setup",
		keyHint = "M",
		color = Palette.Colors.SlateSilver,
		size = tileSz,
		parent = rightWing,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Settings")
		end,
	})
	settingsBtn.LayoutOrder = 5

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

	-- PC Keyboard Hotkeys (guarded against Roblox chat & active RareSaleGuard / Offline modals!)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or RareSaleGuard.isOpen() then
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
			UIState.openMenu("Daily")
		elseif kc == Enum.KeyCode.R then
			AutoRodController.openToSpot(1)
		elseif kc == Enum.KeyCode.T then
			UIState.openMenu("Teleport")
		elseif kc == Enum.KeyCode.L then
			UIState.openMenu("Leaderboard")
		elseif kc == Enum.KeyCode.H and not UIState.get().hudDimmed then
			Net.get("TeleportHome"):FireServer()
		elseif kc == Enum.KeyCode.G and not UIState.get().hudDimmed then
			QuestController.showShopGuide()
		elseif kc == Enum.KeyCode.E and not UIState.get().hudDimmed then
			local cur = ContextActionController.getCurrentAction()
			if cur and (cur.key == "SailBay" or cur.key == "SailHome" or cur.key == "BoardBoat") then
				cur.execute()
			end
		elseif kc == Enum.KeyCode.Escape then
			UIState.closeMenu()
		end
	end)

	InputMode.onChanged(refreshVisibility)
	UIState.onChanged(refreshVisibility)
	Players.LocalPlayer:GetAttributeChangedSignal("_DrivingHudHidden"):Connect(refreshVisibility)
	State.onChanged(refreshState)

	refreshVisibility()
end

return PcHotbarController
