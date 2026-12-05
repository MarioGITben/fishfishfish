--!strict

-- Sleek PC / Laptop Icon-Tile HUD + Keyboard-First Strip (Reference Image 2 Left HUD Style!):
-- • Shown ONLY in PC mode (strictly hidden on Phones, Tablets, & Studio Mobile Emulator!)
-- • Disables Roblox's default Backpack slot (zero bottom-center overlap!)
-- • Left-Side 2-Column Chunky Icon-Tile Grid (Bag, Index, Missions, Plot, Shop Path, Setup)
--   with subtle keycap tags ([B]/[I]/[Q]/[H]/[G]/[M]) and floating badges ("1!", "1/5")!
-- • Slim Dark-Slate Bottom-Center Keyboard Action Strip ([X] Bait | [F / Click] CAST | [Shift] Run)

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
local leftRail: Frame

local bagTileBtn: TextButton
local bagTileLabel: TextLabel
local indexTileBtn: TextButton
local indexBadge: TextLabel
local missionTileBtn: TextButton
local missionBadge: TextLabel
local plotTileBtn: TextButton
local plotTileLabel: TextLabel
local dailyBadge: TextLabel

local function refreshVisibility()
	if not pcGui then
		return
	end
	local show = InputMode.isPC() and not UIState.get().hudDimmed
	leftRail.Visible = show
end

local function refreshState(st: any)
	if not bagTileBtn then
		return
	end
	local bc = tonumber(st.bagCount) or 0
	local cap = math.max(1, tonumber(st.bagCapacity) or 5)
	bagTileLabel.Text = string.format("Inv %d/%d", bc, cap)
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

	plotTileLabel.Text = if st.onCoralBay then "Return" else "My Plot"
	plotTileBtn.BackgroundColor3 = if st.onCoralBay then Palette.Colors.HeaderGold else Palette.Colors.Success

	if dailyBadge then
		local ready = DailyRewardController.isClaimable(st)
		dailyBadge.Visible = ready
		dailyBadge.Text = "1!"
		dailyBadge.BackgroundColor3 = Palette.Colors.Success
	end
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

	-- 1. LEFT-SIDE 2-COLUMN CHUNKY ICON-TILE GRID (2x5 = 10 sleek tiles including Travel & Leaderboards!)
	leftRail = Instance.new("Frame")
	leftRail.Name = "PcLeftMenuTabs"
	leftRail.Size = UDim2.fromOffset(128, 332)
	leftRail.Position = UDim2.new(0, 12, 0.5, 10)
	leftRail.AnchorPoint = Vector2.new(0, 0.5)
	leftRail.BackgroundTransparency = 1
	leftRail.Parent = pcGui

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(58, 58)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = leftRail

	bagTileBtn, bagTileLabel = ChunkyUI.createIconTile({
		name = "PcTabBag",
		icon = "🎒",
		label = "Inv 0/5",
		keyHint = "B",
		color = Palette.Colors.DockWood,
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Bag")
		end,
	})
	bagTileBtn.LayoutOrder = 1

	local idxLbl
	indexTileBtn, idxLbl, indexBadge = ChunkyUI.createIconTile({
		name = "PcTabIndex",
		icon = "📖",
		label = "Index",
		keyHint = "I",
		color = Palette.Colors.HeaderSky,
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Index")
		end,
	})
	indexTileBtn.LayoutOrder = 2
	local _ = idxLbl
	UiArrowTutorial.registerTarget("PcTabIndex", indexTileBtn, "Right", "REWARD!")

	local mLbl
	missionTileBtn, mLbl, missionBadge = ChunkyUI.createIconTile({
		name = "PcTabMissions",
		icon = "⭐",
		label = "Missions",
		keyHint = "Q",
		color = Palette.Colors.HeaderGold,
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Quests")
		end,
	})
	missionTileBtn.LayoutOrder = 3
	local _2 = mLbl
	UiArrowTutorial.registerTarget("PcTabMissions", missionTileBtn, "Right", "CLAIM!")

	plotTileBtn, plotTileLabel = ChunkyUI.createIconTile({
		name = "PcTabPlot",
		icon = "🏠",
		label = "My Plot",
		keyHint = "H",
		color = Palette.Colors.Success,
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			Net.get("TeleportHome"):FireServer()
		end,
	})
	plotTileBtn.LayoutOrder = 4

	local travelBtn = ChunkyUI.createIconTile({
		name = "PcTabTravel",
		icon = "🧭",
		label = "Travel",
		keyHint = "T",
		color = Palette.Colors.HeaderSky,
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Teleport")
		end,
	})
	travelBtn.LayoutOrder = 5

	local ranksBtn = ChunkyUI.createIconTile({
		name = "PcTabRanks",
		icon = "🏆",
		label = "Ranks",
		keyHint = "L",
		color = Color3.fromRGB(232, 168, 34),
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Leaderboard")
		end,
	})
	ranksBtn.LayoutOrder = 6

	local dailyBtn, _dLbl, dBadge = ChunkyUI.createIconTile({
		name = "PcTabDaily",
		icon = "🎁",
		label = "Daily",
		keyHint = "V",
		color = Color3.fromRGB(242, 168, 38),
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Daily")
		end,
	})
	dailyBtn.LayoutOrder = 7
	dailyBadge = dBadge
	local _3 = _dLbl

	local autoBtn = ChunkyUI.createIconTile({
		name = "PcTabAutoRods",
		icon = "⚡",
		label = "Auto",
		keyHint = "R",
		color = Color3.fromRGB(238, 134, 48),
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			AutoRodController.openToSpot(1)
		end,
	})
	autoBtn.LayoutOrder = 8

	local shopPathBtn = ChunkyUI.createIconTile({
		name = "PcTabShopPath",
		icon = "📍",
		label = "Guide",
		keyHint = "G",
		color = Color3.fromRGB(52, 184, 96),
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			QuestController.showShopGuide()
		end,
	})
	shopPathBtn.LayoutOrder = 9

	local settingsBtn = ChunkyUI.createIconTile({
		name = "PcTabSettings",
		icon = "⚙",
		label = "Setup",
		keyHint = "M",
		color = Palette.Colors.PanelDark,
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			UIState.openMenu("Settings")
		end,
	})
	settingsBtn.LayoutOrder = 10

	-- PC Keyboard Hotkeys (guarded against Roblox chat! Bottom-center is strictly Flex Hotbar only — zero bottom pills!)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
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
	State.onChanged(refreshState)

	refreshVisibility()
end

return PcHotbarController
