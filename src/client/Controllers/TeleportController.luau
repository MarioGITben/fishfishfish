--!strict

-- Harbor Station Teleport Modal Controller:
-- Quick-travel menu for the 5 core Harbor landmarks (My Plot, Harbor Shop, Fusion Station, Shallow Dock, Leaderboard Plaza).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local StationsConfig = require(Shared.Config.Stations)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local localPlayer = Players.LocalPlayer

local TeleportController = {}

local panel: SidePanel.SidePanelHandle
local listScroll: ScrollingFrame
local distLabels: { [string]: TextLabel } = {}

local function getStationWorldPos(stationId: string): Vector3
	local info = StationsConfig.ById[stationId]
	if not info then
		return Vector3.zero
	end
	if stationId == "MyPlot" then
		local ownPlot = State.getOwnPlotModel()
		local sp = if ownPlot then ownPlot:FindFirstChild("PlotSpawn", true) else nil
		if sp and sp:IsA("BasePart") then
			return sp.Position
		end
	elseif info.landmarkName then
		local lm = workspace:FindFirstChild(info.landmarkName, true)
		if lm and lm:IsA("BasePart") then
			return lm.Position
		elseif lm and lm:IsA("Model") then
			return lm:GetPivot().Position
		end
	end
	return info.fallbackPos
end

local function refreshDistances()
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	for _, st in ipairs(StationsConfig.List) do
		local lbl = distLabels[st.id]
		if lbl then
			if hrp then
				local d = math.floor((getStationWorldPos(st.id) - hrp.Position).Magnitude)
				lbl.Text = if d < 18 then "Nearby" else string.format("%dm away", d)
			else
				lbl.Text = ""
			end
		end
	end
end

function TeleportController.mount(menusGui: ScreenGui)
	panel = SidePanel.create({
		menuId = "Teleport",
		title = "Harbor Station Travel",
		icon = "🧭",
		layout = "Center",
		maxWidth = 490,
		maxHeight = 456,
		headerColor = Palette.Colors.HeaderSky,
		parent = menusGui,
	})

	listScroll = Instance.new("ScrollingFrame")
	listScroll.Name = "StationList"
	listScroll.Size = UDim2.new(1, 0, 1, -44)
	listScroll.BackgroundTransparency = 1
	listScroll.BorderSizePixel = 0
	listScroll.ScrollBarThickness = 5
	listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	listScroll.ZIndex = 26
	listScroll.Parent = panel.body

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listScroll

	for idx, st in ipairs(StationsConfig.List) do
		local row = ChunkyUI.createPanel({
			name = "StationRow_" .. st.id,
			size = UDim2.new(1, -6, 0, 66),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkCardBg,
			parent = listScroll,
			zIndex = 27,
		})
		row.LayoutOrder = idx
		ChunkyUI.addStroke(row, 2.0, st.color)

		local iconBg = ChunkyUI.createPanel({
			name = "IconBg",
			size = UDim2.fromOffset(48, 48),
			position = UDim2.new(0, 9, 0.5, 0),
			anchorPoint = Vector2.new(0, 0.5),
			bgColor = st.color,
			parent = row,
			zIndex = 28,
		})
		ChunkyUI.createLabel({
			name = "Icon",
			text = st.icon,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 24,
			parent = iconBg,
			zIndex = 29,
			stroke = true,
		})

		ChunkyUI.createLabel({
			name = "Title",
			text = st.displayName,
			size = UDim2.new(1, -184, 0, 24),
			position = UDim2.new(0, 66, 0, 8),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 15,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 28,
			stroke = true,
		})

		local sub = ChunkyUI.createLabel({
			name = "Sub",
			text = st.subtitle,
			size = UDim2.new(1, -184, 0, 16),
			position = UDim2.new(0, 66, 0, 32),
			textColor = Palette.Colors.DarkMutedText,
			textSize = 11,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 28,
		})
		sub.TextTruncate = Enum.TextTruncate.AtEnd

		local distLbl = ChunkyUI.createLabel({
			name = "Dist",
			text = "",
			size = UDim2.new(1, -184, 0, 14),
			position = UDim2.new(0, 66, 0, 48),
			textColor = Color3.fromRGB(134, 218, 255),
			textSize = 11,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 28,
		})
		distLabels[st.id] = distLbl

		local stationId = st.id
		ChunkyUI.createGlossyButton({
			name = "GoBtn",
			text = "GO",
			size = UDim2.fromOffset(92, 44),
			position = UDim2.new(1, -10, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = Palette.Colors.Success,
			textSize = 15,
			parent = row,
			zIndex = 28,
			onClick = function()
				UIState.closeMenu()
				EffectsController.playSound("UiClick")
				Net.get("TeleportStation"):FireServer(stationId)
			end,
		})
	end

	-- Footer note reminding players that Islands remain Boat-only
	local note = ChunkyUI.createPanel({
		name = "IslandNote",
		size = UDim2.new(1, 0, 0, 34),
		position = UDim2.new(0, 0, 1, 0),
		anchorPoint = Vector2.new(0, 1),
		bgColor = Palette.Colors.DarkInnerBg,
		parent = panel.body,
		zIndex = 27,
	})
	ChunkyUI.createLabel({
		name = "NoteTxt",
		text = "⛵ Coral Bay & 🔱 Mythic Zone require sailing your Boat!",
		size = UDim2.new(1, -14, 1, 0),
		position = UDim2.new(0, 7, 0, 0),
		textColor = Color3.fromRGB(186, 214, 240),
		textSize = 12,
		parent = note,
		zIndex = 28,
		stroke = true,
	})

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Teleport" then
			refreshDistances()
		end
	end)
end

return TeleportController
