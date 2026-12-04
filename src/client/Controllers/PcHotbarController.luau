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
local BaitConfig = require(Shared.Config.Bait)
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

local PcHotbarController = {}

local pcGui: ScreenGui
local leftRail: Frame
local bottomStrip: Frame

local bagTileBtn: TextButton
local bagTileLabel: TextLabel
local indexTileBtn: TextButton
local indexBadge: TextLabel
local missionTileBtn: TextButton
local missionBadge: TextLabel
local plotTileBtn: TextButton
local plotTileLabel: TextLabel

local primaryKeyBtn: TextButton
local sprintKeyBtn: TextButton
local baitKeyBtn: TextButton

local function cycleBait()
	local st = State.get()
	local owned = st.bait or {}
	local available = {}
	for _, b in ipairs(BaitConfig.List) do
		if (tonumber(owned[b.id]) or 0) > 0 then
			table.insert(available, b.id)
		end
	end
	if #available == 0 then
		return
	end
	local curIdx = table.find(available, st.equippedBait)
	local nextBait = if not curIdx then available[1] elseif curIdx < #available then available[curIdx + 1] else ""
	Net.get("EquipBait"):FireServer(nextBait)
end

local function refreshVisibility()
	if not pcGui then
		return
	end
	local show = InputMode.isPC() and not UIState.get().hudDimmed
	leftRail.Visible = show
	bottomStrip.Visible = show
end

local function refreshPrimaryKey(spec: ContextActionController.ActionSpec?)
	if not primaryKeyBtn then
		return
	end
	if not spec then
		primaryKeyBtn.Text = "Face open water or walk to station"
		primaryKeyBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
		return
	end
	local clean = string.gsub(spec.label, "\n", " ")
	if spec.key == "Cast" then
		primaryKeyBtn.Text = "[F / Click] " .. clean
	elseif spec.key == "Reel" then
		primaryKeyBtn.Text = "[F / SPACE] " .. clean
	elseif spec.key == "Wait" then
		primaryKeyBtn.Text = "Waiting for bite..."
	elseif spec.key == "BagFullHint" then
		primaryKeyBtn.Text = "[B] " .. clean
	else
		primaryKeyBtn.Text = "[E] " .. clean
	end
	primaryKeyBtn.BackgroundColor3 = spec.color
end

local function refreshState(st: any)
	if not bagTileBtn then
		return
	end
	local bc = tonumber(st.bagCount) or 0
	local cap = math.max(1, tonumber(st.bagCapacity) or 5)
	bagTileLabel.Text = string.format("Bag %d/%d", bc, cap)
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

	local eq = st.equippedBait
	local owned = st.bait or {}
	if eq and BaitConfig.ById[eq] and (tonumber(owned[eq]) or 0) > 0 then
		baitKeyBtn.Text = string.format("[X] %s (%d)", BaitConfig.ById[eq].displayName:match("^%S+") or "Bait", tonumber(owned[eq]) or 0)
		baitKeyBtn.BackgroundColor3 = BaitConfig.ById[eq].color
	else
		baitKeyBtn.Text = "[X] Bait: Off"
		baitKeyBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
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

	-- 1. LEFT-SIDE 2-COLUMN CHUNKY ICON-TILE GRID (Reference Image 2 Left HUD Style!)
	leftRail = Instance.new("Frame")
	leftRail.Name = "PcLeftMenuTabs"
	leftRail.Size = UDim2.fromOffset(128, 198)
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
		label = "Bag 0/5",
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

	local shopPathBtn = ChunkyUI.createIconTile({
		name = "PcTabShopPath",
		icon = "🧭",
		label = "Shop",
		keyHint = "G",
		color = Color3.fromRGB(52, 184, 96),
		parent = leftRail,
		zIndex = 12,
		onClick = function()
			QuestController.showShopGuide()
		end,
	})
	shopPathBtn.LayoutOrder = 5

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
	settingsBtn.LayoutOrder = 6

	-- 2. SLIM DARK-SLATE BOTTOM-CENTER PC KEYBOARD ACTION STRIP
	bottomStrip = Instance.new("Frame")
	bottomStrip.Name = "PcBottomKeyStrip"
	bottomStrip.Size = UDim2.fromOffset(458, 38)
	bottomStrip.Position = UDim2.new(0.5, 0, 1, -16)
	bottomStrip.AnchorPoint = Vector2.new(0.5, 1)
	bottomStrip.BackgroundTransparency = 1
	bottomStrip.Parent = pcGui

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Padding = UDim.new(0, 8)
	stripLayout.Parent = bottomStrip

	baitKeyBtn = ChunkyUI.createGlossyButton({
		name = "PcBaitKey",
		text = "[X] Bait: Off",
		size = UDim2.fromOffset(108, 36),
		color = Palette.Colors.DarkPanelBg,
		textSize = 12,
		parent = bottomStrip,
		zIndex = 12,
		onClick = cycleBait,
	})
	baitKeyBtn.LayoutOrder = 1

	primaryKeyBtn = ChunkyUI.createGlossyButton({
		name = "PcPrimaryKey",
		text = "Face open water or walk to station",
		size = UDim2.fromOffset(226, 38),
		color = Palette.Colors.DarkPanelBg,
		textSize = 13,
		parent = bottomStrip,
		zIndex = 12,
		onClick = function()
			ContextActionController.triggerCurrent()
		end,
	})
	primaryKeyBtn.LayoutOrder = 2

	sprintKeyBtn = ChunkyUI.createGlossyButton({
		name = "PcSprintKey",
		text = "[Shift] Run",
		size = UDim2.fromOffset(104, 36),
		color = Palette.Colors.DarkPanelBg,
		textSize = 12,
		parent = bottomStrip,
		zIndex = 12,
	})
	sprintKeyBtn.LayoutOrder = 3

	-- PC Keyboard Hotkeys (guarded against Roblox chat!)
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
		elseif kc == Enum.KeyCode.H and not UIState.get().hudDimmed then
			Net.get("TeleportHome"):FireServer()
		elseif kc == Enum.KeyCode.G and not UIState.get().hudDimmed then
			QuestController.showShopGuide()
		elseif kc == Enum.KeyCode.X and not UIState.get().hudDimmed then
			cycleBait()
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
	ContextActionController.onActionChanged(refreshPrimaryKey)
	State.onChanged(refreshState)
	SprintController.onChanged(function(sprinting)
		if sprintKeyBtn then
			sprintKeyBtn.Text = if sprinting then "[Shift] RUN!" else "[Shift] Run"
			sprintKeyBtn.BackgroundColor3 = if sprinting then Palette.Colors.Success else Palette.Colors.DarkPanelBg
		end
	end)

	refreshVisibility()
end

return PcHotbarController
