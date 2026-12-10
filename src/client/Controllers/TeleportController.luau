--!strict

-- Harbor Station Teleport Modal Controller:
-- Quick-travel menu for the 2 active Harbor landmarks (My Harbor Plot & Harbor Plaza).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local StationsConfig = require(Shared.Config.Stations)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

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
local stationCards: { [string]: { frame: GuiObject, setSelected: (boolean) -> () } } = {}
local selectedStationId = "MyPlot"
local searchQuery = ""

local previewVp: ViewportFrame? = nil
local previewTitleLbl: TextLabel? = nil
local previewFeatureLbls: { TextLabel } = {}
local previewLocLbl: TextLabel? = nil
local travelNowBtn: TextButton? = nil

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
				lbl.Text = if d < 18 then ("📍 Nearby • " .. tostring(d) .. "m") else string.format("📍 %dm away", d)
				lbl.TextColor3 = if d < 18 then Color3.fromRGB(116, 236, 146) else Color3.fromRGB(134, 218, 255)
			else
				lbl.Text = "📍 Ready"
			end
		end
	end
end

local function selectStation(stationId: string)
	local st = StationsConfig.ById[stationId] or StationsConfig.List[1]
	if not st then
		return
	end
	selectedStationId = st.id
	for id, card in pairs(stationCards) do
		card.setSelected(id == st.id)
	end
	if previewTitleLbl then
		previewTitleLbl.Text = st.displayName
	end
	for i = 1, 3 do
		local lbl = previewFeatureLbls[i]
		if lbl then
			lbl.Text = st.features[i] or ""
		end
	end
	if previewLocLbl then
		previewLocLbl.Text = "📍 Location: " .. st.locationLabel
	end
	if previewVp then
		local diorama = ShopPreviewBuilder.build({ kind = "Station", id = st.id })
		if diorama then
			local center, dist, baseDir = ChunkyUI.setViewportModel(previewVp, diorama, Vector3.new(0.7, 0.52, -0.7), 1.24)
			ChunkyUI.bindViewportDragSpin(previewVp, center, dist, baseDir)
		end
	end
end

local function filterStations()
	for _, st in ipairs(StationsConfig.List) do
		local card = stationCards[st.id]
		if card then
			if searchQuery == "" then
				card.frame.Visible = true
			else
				local hay = string.lower(st.displayName .. " " .. st.subtitle .. " " .. st.badgeText)
				card.frame.Visible = (string.find(hay, searchQuery, 1, true) ~= nil)
			end
		end
	end
end

local function doTeleport(stationId: string)
	UIState.closeMenu()
	EffectsController.playSound("TeleportWhoosh")
	Net.get("TeleportStation"):FireServer(stationId)
end

function TeleportController.mount(menusGui: ScreenGui)
	panel = SidePanel.create({
		menuId = "Teleport",
		title = "HARBOR STATION TRAVEL",
		theme = "WoodBrass",
		icon3D = "TravelMap",
		headerBadgeText = "Fast Travel • " .. tostring(#StationsConfig.List) .. " Active",
		searchPlaceholder = "Search stations...",
		onSearchChanged = function(q: string)
			searchQuery = string.lower(string.gsub(q, "^%s*(.-)%s*$", "%1"))
			filterStations()
		end,
		layout = "Center",
		widthScale = 0.78,
		maxWidth = 790,
		maxHeight = 510,
		parent = menusGui,
	})

	-- Left Column: Connected Stations List + Boat Notice
	local leftCol = Instance.new("Frame")
	leftCol.Name = "StationsCol"
	leftCol.Size = UDim2.new(0.56, -6, 1, 0)
	leftCol.BackgroundTransparency = 1
	leftCol.ZIndex = 26
	leftCol.Parent = panel.body

	ChunkyUI.createLabel({
		name = "StationsHdr",
		text = "CONNECTED STATIONS (" .. tostring(#StationsConfig.List) .. ")",
		size = UDim2.new(1, 0, 0, 18),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = leftCol,
		zIndex = 27,
	})

	listScroll = Instance.new("ScrollingFrame")
	listScroll.Name = "StationList"
	listScroll.Size = UDim2.new(1, 0, 1, -68)
	listScroll.Position = UDim2.new(0, 0, 0, 22)
	listScroll.BackgroundTransparency = 1
	listScroll.BorderSizePixel = 0
	listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	listScroll.ZIndex = 26
	listScroll.Parent = leftCol
	ChunkyUI.styleScrollFrame(listScroll)

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listScroll

	for idx, st in ipairs(StationsConfig.List) do
		local stationId = st.id
		local card = ChunkyUI.createModalCard({
			name = "StationRow_" .. st.id,
			size = UDim2.new(1, -4, 0, 96),
			parent = listScroll,
			zIndex = 27,
			clickable = true,
			onClick = function()
				selectStation(stationId)
			end,
		})
		card.frame.LayoutOrder = idx
		stationCards[st.id] = card

		-- 3D Station Diorama Thumbnail
		local thumbFrame = Instance.new("Frame")
		thumbFrame.Name = "ThumbFrame"
		thumbFrame.Size = UDim2.fromOffset(76, 76)
		thumbFrame.Position = UDim2.new(0, 10, 0.5, 0)
		thumbFrame.AnchorPoint = Vector2.new(0, 0.5)
		thumbFrame.BackgroundColor3 = Color3.fromRGB(16, 26, 40)
		thumbFrame.ZIndex = 28
		thumbFrame.Parent = card.frame
		ChunkyUI.addCorner(thumbFrame, UDim.new(0, 8))
		ChunkyUI.addStroke(thumbFrame, 1.5, Palette.HarborModal.CardBorder)

		local thumbVp = Instance.new("ViewportFrame")
		thumbVp.Name = "ThumbViewport"
		thumbVp.Size = UDim2.fromScale(1, 1)
		thumbVp.BackgroundTransparency = 1
		thumbVp.Ambient = Color3.fromRGB(168, 178, 194)
		thumbVp.LightColor = Color3.fromRGB(255, 240, 210)
		thumbVp.LightDirection = Vector3.new(-0.55, -0.82, 0.45)
		thumbVp.ZIndex = 29
		thumbVp.Parent = thumbFrame
		local diorama = ShopPreviewBuilder.build({ kind = "Station", id = st.id })
		if diorama then
			ChunkyUI.setViewportModel(thumbVp, diorama, Vector3.new(0.7, 0.55, -0.7), 1.2)
		end

		-- Station Badge
		local badge = Instance.new("TextLabel")
		badge.Name = "Badge"
		badge.Size = UDim2.fromOffset(92, 18)
		badge.Position = UDim2.new(0, 96, 0, 10)
		badge.BackgroundColor3 = if st.id == "MyPlot" then Color3.fromRGB(124, 92, 34) else Color3.fromRGB(36, 72, 114)
		badge.FontFace = Palette.Fonts.Body
		badge.TextSize = 10
		badge.TextColor3 = if st.id == "MyPlot" then Color3.fromRGB(255, 232, 158) else Color3.fromRGB(174, 218, 255)
		badge.Text = st.badgeText
		badge.ZIndex = 28
		badge.Parent = card.frame
		ChunkyUI.addCorner(badge, UDim.new(0, 4))
		ChunkyUI.addStroke(badge, 1, if st.id == "MyPlot" then Palette.HarborModal.BrassGold else Color3.fromRGB(72, 134, 198))

		ChunkyUI.createLabel({
			name = "Title",
			text = st.displayName,
			size = UDim2.new(1, -194, 0, 22),
			position = UDim2.new(0, 96, 0, 30),
			textColor = Color3.new(1, 1, 1),
			textSize = 15,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})

		local sub = ChunkyUI.createLabel({
			name = "Sub",
			text = st.subtitle,
			size = UDim2.new(1, -194, 0, 16),
			position = UDim2.new(0, 96, 0, 52),
			textColor = Palette.HarborModal.MutedSlate,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})
		sub.TextTruncate = Enum.TextTruncate.AtEnd

		local distLbl = ChunkyUI.createLabel({
			name = "Dist",
			text = "📍 Ready",
			size = UDim2.new(1, -194, 0, 16),
			position = UDim2.new(0, 96, 0, 70),
			textColor = Color3.fromRGB(116, 236, 146),
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})
		distLabels[st.id] = distLbl

		ChunkyUI.createGlossyButton({
			name = "GoBtn",
			text = "GO →",
			size = UDim2.fromOffset(78, 34),
			position = UDim2.new(1, -12, 1, -12),
			anchorPoint = Vector2.new(1, 1),
			color = Palette.Colors.Success,
			font = Palette.Fonts.Body,
			textSize = 13,
			parent = card.frame,
			zIndex = 29,
			onClick = function()
				doTeleport(stationId)
			end,
		})
	end

	-- Footer note reminding players that Islands remain Boat-only
	local noteCard = ChunkyUI.createModalCard({
		name = "IslandNote",
		size = UDim2.new(1, -4, 0, 38),
		position = UDim2.new(0, 0, 1, 0),
		anchorPoint = Vector2.new(0, 1),
		bgColor = Palette.HarborModal.CardGold,
		borderColor = Palette.HarborModal.BrassGold,
		parent = leftCol,
		zIndex = 27,
	})
	ChunkyUI.createLabel({
		name = "NoteTxt",
		text = "⛵ Coral Bay & 🔱 Mythic Zone require sailing your Boat!",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.new(0, 8, 0, 0),
		textColor = Color3.fromRGB(255, 224, 152),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = noteCard.frame,
		zIndex = 28,
	})

	-- Right Column: Station Preview Stage
	local rightCol = Instance.new("Frame")
	rightCol.Name = "PreviewCol"
	rightCol.Size = UDim2.new(0.44, -6, 1, 0)
	rightCol.Position = UDim2.new(0.56, 6, 0, 0)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 26
	rightCol.Parent = panel.body

	ChunkyUI.createLabel({
		name = "PreviewHdr",
		text = "STATION PREVIEW",
		size = UDim2.new(1, 0, 0, 18),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = rightCol,
		zIndex = 27,
	})

	local previewCard = ChunkyUI.createModalCard({
		name = "PreviewStageCard",
		size = UDim2.new(1, 0, 1, -22),
		position = UDim2.new(0, 0, 0, 22),
		bgColor = Color3.fromRGB(20, 32, 48),
		borderColor = Palette.HarborModal.CardBorder,
		parent = rightCol,
		zIndex = 27,
	})

	local vp = Instance.new("ViewportFrame")
	vp.Name = "StationStageViewport"
	vp.Size = UDim2.new(1, -16, 0, 176)
	vp.Position = UDim2.fromOffset(8, 8)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(168, 178, 194)
	vp.LightColor = Color3.fromRGB(255, 240, 210)
	vp.LightDirection = Vector3.new(-0.55, -0.82, 0.45)
	vp.ZIndex = 28
	vp.Parent = previewCard.frame
	previewVp = vp

	local orbitHint = Instance.new("TextLabel")
	orbitHint.Name = "OrbitHint360"
	orbitHint.Size = UDim2.fromOffset(62, 20)
	orbitHint.Position = UDim2.new(1, -14, 0, 14)
	orbitHint.AnchorPoint = Vector2.new(1, 0)
	orbitHint.BackgroundColor3 = Color3.fromRGB(18, 28, 42)
	orbitHint.BackgroundTransparency = 0.22
	orbitHint.FontFace = Palette.Fonts.Body
	orbitHint.TextSize = 10
	orbitHint.TextColor3 = Color3.fromRGB(255, 224, 148)
	orbitHint.Text = "↔ 360°"
	orbitHint.ZIndex = 30
	orbitHint.Parent = previewCard.frame
	ChunkyUI.addCorner(orbitHint, UDim.new(0, 6))
	ChunkyUI.addStroke(orbitHint, 1, Palette.HarborModal.BrassGold)

	previewTitleLbl = ChunkyUI.createLabel({
		name = "PreviewTitle",
		text = "My Harbor Plot",
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.new(0, 12, 0, 188),
		textColor = Color3.new(1, 1, 1),
		textSize = 18,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = previewCard.frame,
		zIndex = 28,
	})

	local activePill = Instance.new("TextLabel")
	activePill.Name = "ActiveDestPill"
	activePill.Size = UDim2.fromOffset(136, 20)
	activePill.Position = UDim2.new(0, 12, 0, 214)
	activePill.BackgroundColor3 = Color3.fromRGB(124, 92, 34)
	activePill.FontFace = Palette.Fonts.Body
	activePill.TextSize = 10
	activePill.TextColor3 = Color3.fromRGB(255, 232, 158)
	activePill.Text = "ACTIVE DESTINATION"
	activePill.ZIndex = 28
	activePill.Parent = previewCard.frame
	ChunkyUI.addCorner(activePill, UDim.new(0, 5))
	ChunkyUI.addStroke(activePill, 1, Palette.HarborModal.BrassGold)

	for i = 1, 3 do
		local fLbl = ChunkyUI.createLabel({
			name = "Feature_" .. tostring(i),
			text = "",
			size = UDim2.new(1, -24, 0, 18),
			position = UDim2.new(0, 12, 0, 240 + (i - 1) * 20),
			textColor = Color3.fromRGB(214, 226, 242),
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = previewCard.frame,
			zIndex = 28,
		})
		previewFeatureLbls[i] = fLbl
	end

	previewLocLbl = ChunkyUI.createLabel({
		name = "LocationLbl",
		text = "📍 Location: West Harbor Coast",
		size = UDim2.new(1, -24, 0, 18),
		position = UDim2.new(0, 12, 0, 302),
		textColor = Color3.fromRGB(255, 168, 134),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = previewCard.frame,
		zIndex = 28,
	})

	travelNowBtn = ChunkyUI.createGlossyButton({
		name = "TravelNowBtn",
		text = "TRAVEL NOW →",
		size = UDim2.new(1, -24, 0, 42),
		position = UDim2.new(0.5, 0, 1, -12),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 14,
		parent = previewCard.frame,
		zIndex = 29,
		onClick = function()
			doTeleport(selectedStationId)
		end,
	})

	selectStation("MyPlot")

	local wasTpOpen = false
	UIState.onChanged(function(snap)
		local isOpenNow = (snap.activeMenu == "Teleport")
		if isOpenNow then
			refreshDistances()
		elseif wasTpOpen then
			searchQuery = ""
			if panel and panel.searchBox then
				panel.searchBox.Text = ""
			end
			filterStations()
		end
		wasTpOpen = isOpenNow
	end)
end

return TeleportController
