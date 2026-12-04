--!strict

-- Dedicated PC / Laptop Keyboard-First UI (auto-shown ONLY in PC mode!):
-- • Left-Side Vertical Keyboard Menu Tab Rail (mid-left, 100% clear of top-left Roblox CoreUI):
--     [B] Bag • [I] Index • [Q] Quests • [H] My Plot • [G] Shop Path • [M] Settings
-- • Slim Bottom-Center Primary Keyboard Action Strip:
--     Dynamic Primary Context Keycap ([F / Click] Cast, [F / Space] Reel, [E] Stock/Collect/Cashout/Shop/Fuse/Sail)
--     + [Shift] Run (glows green when sprinting) + [X] Bait cycler!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local BaitConfig = require(Shared.Config.Bait)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)
local ContextActionController = require(script.Parent.ContextActionController)
local IndexController = require(script.Parent.IndexController)
local QuestController = require(script.Parent.QuestController)
local SprintController = require(script.Parent.SprintController)

local PcHotbarController = {}

local pcGui: ScreenGui
local leftRail: Frame
local bottomStrip: Frame

local bagTabBtn: TextButton
local indexTabBtn: TextButton
local indexBadge: TextLabel
local plotTabBtn: TextButton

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
		primaryKeyBtn.Text = "WASD Move • Walk near water or station"
		primaryKeyBtn.BackgroundColor3 = Palette.Colors.PanelDark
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
	if not bagTabBtn then
		return
	end
	local bc = tonumber(st.bagCount) or 0
	local cap = math.max(1, tonumber(st.bagCapacity) or 5)
	bagTabBtn.Text = string.format("[B] Bag (%d/%d)", bc, cap)
	bagTabBtn.BackgroundColor3 = if bc >= cap then Palette.Colors.DangerAlert else Palette.Colors.DockWood

	local claimable = IndexController.getClaimableCount(st)
	indexBadge.Visible = claimable > 0
	indexBadge.Text = tostring(claimable) .. "!"

	plotTabBtn.Text = if st.onCoralBay then "[H] Return Home" else "[H] My Plot"
	plotTabBtn.BackgroundColor3 = if st.onCoralBay then Palette.Colors.Highlight else Palette.Colors.Success

	local eq = st.equippedBait
	local owned = st.bait or {}
	if eq and BaitConfig.ById[eq] and (tonumber(owned[eq]) or 0) > 0 then
		baitKeyBtn.Text = string.format("[X] %s (%d)", BaitConfig.ById[eq].displayName:match("^%S+") or "Bait", tonumber(owned[eq]) or 0)
		baitKeyBtn.BackgroundColor3 = BaitConfig.ById[eq].color
	else
		baitKeyBtn.Text = "[X] Bait: Off"
		baitKeyBtn.BackgroundColor3 = Palette.Colors.PanelDark
	end
end

function PcHotbarController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	pcGui = Instance.new("ScreenGui")
	pcGui.Name = "HarborPcBarGui"
	pcGui.ResetOnSpawn = false
	pcGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	pcGui.DisplayOrder = 11
	pcGui.Parent = playerGui

	-- 1. LEFT-SIDE VERTICAL KEYBOARD MENU TAB RAIL (clear of top-left Roblox CoreUI!)
	leftRail = Instance.new("Frame")
	leftRail.Name = "PcLeftMenuTabs"
	leftRail.Size = UDim2.fromOffset(146, 286)
	leftRail.Position = UDim2.new(0, 12, 0.5, 0)
	leftRail.AnchorPoint = Vector2.new(0, 0.5)
	leftRail.BackgroundTransparency = 1
	leftRail.Parent = pcGui

	local railLayout = Instance.new("UIListLayout")
	railLayout.Padding = UDim.new(0, 6)
	railLayout.Parent = leftRail

	local function addTab(name: string, label: string, color: Color3, onClick: () -> ()): TextButton
		return ChunkyUI.createGlossyButton({
			name = name,
			text = label,
			size = UDim2.new(1, 0, 0, 42),
			color = color,
			textSize = 14,
			parent = leftRail,
			zIndex = 12,
			onClick = onClick,
		})
	end

	bagTabBtn = addTab("PcTabBag", "[B] Bag (0/5)", Palette.Colors.DockWood, function()
		UIState.openMenu("Bag")
	end)
	indexTabBtn = addTab("PcTabIndex", "[I] Index", Palette.Colors.Water, function()
		UIState.openMenu("Index")
	end)
	indexBadge = ChunkyUI.createLabel({
		name = "PcIdxBadge",
		text = "1!",
		size = UDim2.fromOffset(22, 20),
		position = UDim2.new(1, -6, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		parent = indexTabBtn,
		zIndex = 14,
		stroke = true,
	})
	indexBadge.BackgroundTransparency = 0
	indexBadge.BackgroundColor3 = Palette.Colors.DangerAlert
	indexBadge.Visible = false
	ChunkyUI.addCorner(indexBadge, UDim.new(1, 0))

	addTab("PcTabQuests", "[Q] Quests", Palette.Colors.Highlight, function()
		UIState.openMenu("Quests")
	end)
	plotTabBtn = addTab("PcTabPlot", "[H] My Plot", Palette.Colors.Success, function()
		Net.get("TeleportHome"):FireServer()
	end)
	addTab("PcTabShopPath", "[G] Shop Path", Color3.fromRGB(64, 178, 96), function()
		QuestController.showShopGuide()
	end)
	addTab("PcTabSettings", "[M] Settings", Palette.Colors.PanelDark, function()
		UIState.openMenu("Settings")
	end)

	-- 2. SLIM BOTTOM-CENTER PC KEYBOARD ACTION STRIP
	bottomStrip = Instance.new("Frame")
	bottomStrip.Name = "PcBottomKeyStrip"
	bottomStrip.Size = UDim2.fromOffset(508, 46)
	bottomStrip.Position = UDim2.new(0.5, 0, 1, -12)
	bottomStrip.AnchorPoint = Vector2.new(0.5, 1)
	bottomStrip.BackgroundTransparency = 1
	bottomStrip.Parent = pcGui

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Padding = UDim.new(0, 8)
	stripLayout.Parent = bottomStrip

	primaryKeyBtn = ChunkyUI.createGlossyButton({
		name = "PcPrimaryKey",
		text = "WASD Move • Walk near water or station",
		size = UDim2.fromOffset(252, 44),
		color = Palette.Colors.PanelDark,
		textSize = 14,
		parent = bottomStrip,
		zIndex = 12,
		onClick = function()
			ContextActionController.triggerCurrent()
		end,
	})
	primaryKeyBtn.LayoutOrder = 1

	sprintKeyBtn = ChunkyUI.createGlossyButton({
		name = "PcSprintKey",
		text = "[Shift] Run",
		size = UDim2.fromOffset(112, 44),
		color = Palette.Colors.PanelDark,
		textSize = 14,
		parent = bottomStrip,
		zIndex = 12,
	})
	sprintKeyBtn.LayoutOrder = 2

	baitKeyBtn = ChunkyUI.createGlossyButton({
		name = "PcBaitKey",
		text = "[X] Bait: Off",
		size = UDim2.fromOffset(124, 44),
		color = Palette.Colors.PanelDark,
		textSize = 13,
		parent = bottomStrip,
		zIndex = 12,
		onClick = cycleBait,
	})
	baitKeyBtn.LayoutOrder = 3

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
			-- Trigger E for boat sailing / boarding / cast-adjacent context when no ProximityPrompt overrides it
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
			sprintKeyBtn.Text = if sprinting then "[Shift] RUNNING!" else "[Shift] Run"
			sprintKeyBtn.BackgroundColor3 = if sprinting then Palette.Colors.Success else Palette.Colors.PanelDark
		end
	end)

	refreshVisibility()
end

return PcHotbarController
