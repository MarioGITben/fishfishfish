--!strict

-- Dedicated Automated Rod Manager Modal (Wood-and-Brass 0px Stepped-Pixel Chrome):
-- • Pick Spot #1 / #2 / #3 individually, plant unplanted spots, or assign ANY owned rod (inherits permanent Rod Level & Luck!).
-- • Interactive 360° Automated Fishing Station Overview with live AutoRodDiorama turntable, 2×2 stat tiles & contextual Tip strip.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local RodsConfig = require(Shared.Config.Rods)
local HarborConfig = require(Shared.Config.Harbor)
local Progression = require(Shared.Config.Progression)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local AutoRodController = {}

local panelHandle: SidePanel.SidePanelHandle
local infoBannerLbl: TextLabel
local spotRow: Frame
local rodScroll: ScrollingFrame

local overviewCard: Frame
local overviewVp: ViewportFrame
local lastPreviewKey = ""
local statStatusVal: TextLabel
local statCostTitle: TextLabel
local statCostVal: TextLabel
local statOutputVal: TextLabel
local statRateVal: TextLabel
local tipLabel: TextLabel

local selectedSpot = 1
local previewRodId: string? = nil

local function clearChildren(frame: Instance)
	for _, ch in ipairs(frame:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function clearOverviewViewport()
	if not overviewVp then
		return
	end
	for _, ch in ipairs(overviewVp:GetChildren()) do
		if ch:IsA("WorldModel") or ch:IsA("Model") or ch:IsA("Camera") then
			ch:Destroy()
		end
	end
	lastPreviewKey = ""
end

local function makeOverviewTile(
	parent: Instance,
	name: string,
	iconGlyph: string,
	labelText: string,
	pos: UDim2,
	size: UDim2
): (TextLabel, TextLabel)
	local M = Palette.HarborModal
	local tile = Instance.new("Frame")
	tile.Name = name
	tile.Size = size
	tile.Position = pos
	tile.BackgroundColor3 = Color3.fromRGB(20, 34, 54)
	tile.BorderSizePixel = 0
	tile.ZIndex = 28
	tile.Parent = parent
	ChunkyUI.applyPixelChrome(tile, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(20, 34, 54),
		borderColor = M.CardBorder,
		borderTransparency = 0.25,
	})

	ChunkyUI.createLabel({
		name = "Icon",
		text = iconGlyph,
		size = UDim2.fromOffset(30, 36),
		position = UDim2.new(0, 8, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = M.BrassLight,
		textSize = 20,
		font = Palette.Fonts.Body,
		parent = tile,
		zIndex = 29,
		stroke = true,
	})

	local titleLbl = ChunkyUI.createLabel({
		name = "StatLabel",
		text = labelText,
		size = UDim2.new(1, -46, 0, 16),
		position = UDim2.fromOffset(42, 8),
		textColor = M.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = tile,
		zIndex = 29,
	})
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local valLbl = ChunkyUI.createLabel({
		name = "StatValue",
		text = "",
		size = UDim2.new(1, -46, 0, 22),
		position = UDim2.fromOffset(42, 26),
		textColor = Color3.new(1, 1, 1),
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = tile,
		zIndex = 29,
		stroke = true,
	})
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd

	return titleLbl, valLbl
end

function AutoRodController.refresh(state: any)
	if not panelHandle or not spotRow or not rodScroll then
		return
	end

	local M = Palette.HarborModal
	clearChildren(spotRow)
	clearChildren(rodScroll)

	local money = tonumber(state.money) or 0
	local playerLvl = math.max(1, math.floor(tonumber(state.level) or 1))
	local autoRods = math.max(0, math.floor(tonumber(state.autoRods) or 0))
	local spotRods = if type(state.autoRodRods) == "table" then state.autoRodRods else {}
	local rodLevels = if type(state.rodLevels) == "table" then state.rodLevels else {}
	selectedSpot = math.clamp(selectedSpot, 1, HarborConfig.AutoRod.maxSpots)

	if autoRods == 0 then
		infoBannerLbl.Text = "🟠  Stand on your orange Rod Spot #1 on the pier shore to plant your first Auto Rod!"
		infoBannerLbl.TextColor3 = Palette.Colors.Highlight
	elseif selectedSpot > autoRods then
		infoBannerLbl.Text = string.format("🟠  Stand on your orange Rod Spot #%d on the pier shore to plant Auto Rod #%d!", selectedSpot, selectedSpot)
		infoBannerLbl.TextColor3 = Palette.Colors.Highlight
	else
		infoBannerLbl.Text = string.format("⚡  Select Spot #1–#%d to assign an owned rod (Common–Epic • Legendary+ require casting offshore!)", HarborConfig.AutoRod.maxSpots)
		infoBannerLbl.TextColor3 = Color3.fromRGB(186, 228, 255)
	end

	-- 1. 3 Spot Selector Cards
	for sIdx = 1, HarborConfig.AutoRod.maxSpots do
		local planted = sIdx <= autoRods
		local assignedId = tostring(spotRods[sIdx] or "StarterRod")
		local aRod = RodsConfig.ById[assignedId] or RodsConfig.List[1]
		local aLvl = math.clamp(math.floor(tonumber(rodLevels[assignedId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
		local aStats = RodsConfig.getRodStats(assignedId, aLvl)
		local aInfo = HarborConfig.AutoRod.byRodId[assignedId]
		local effSec = if aInfo then math.max(1.2, math.floor(aInfo.interval * aStats.biteSpeedMult * 10 + 0.5) / 10) else 6.0
		local isSel = (sIdx == selectedSpot)
		local plantCost = HarborConfig.AutoRod.spotPrices[sIdx] or 0

		local bgCol = if isSel then Color3.fromRGB(224, 168, 48) else Color3.fromRGB(28, 42, 64)
		local borderCol = if isSel then M.ActiveTabBorder else M.CardBorder

		local btn = Instance.new("TextButton")
		btn.Name = "AutoSpot_" .. tostring(sIdx)
		btn.Size = UDim2.new(1 / 3, -7, 1, 0)
		btn.Position = UDim2.new((sIdx - 1) / 3, (sIdx - 1) * 3.5, 0, 0)
		btn.BackgroundColor3 = bgCol
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ZIndex = 27
		btn.Parent = spotRow
		ChunkyUI.applyPixelChrome(btn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = bgCol,
			borderColor = borderCol,
			topInnerHighlight = true,
		})

		if isSel then
			local grad = Instance.new("UIGradient")
			grad.Rotation = 90
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 108)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(204, 140, 32)),
			})
			grad.Parent = btn
		end

		local badgeIcon = ChunkyUI.createLabel({
			name = "SpotBadge",
			text = if planted then "✓" else "⚓",
			size = UDim2.fromOffset(22, 20),
			position = UDim2.new(1, -6, 0, 6),
			anchorPoint = Vector2.new(1, 0),
			textColor = if planted then Palette.Colors.Success elseif isSel then Color3.fromRGB(48, 36, 18) else M.MutedSlate,
			textSize = 13,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = 29,
		})
		badgeIcon.BackgroundTransparency = if isSel then 0.72 else 0.45
		badgeIcon.BackgroundColor3 = M.CardDark

		local shortName = aRod.displayName:gsub(" Rod$", "")
		local lvlTag = if aLvl >= RodsConfig.MaxUpgradeLevel then " ★MAX" elseif aLvl > 1 then (" Lv." .. tostring(aLvl)) else ""

		ChunkyUI.createLabel({
			name = "SpotTitle",
			text = string.format("SPOT #%d", sIdx),
			size = UDim2.new(1, -36, 0, 20),
			position = UDim2.fromOffset(10, 6),
			textColor = if isSel then Color3.fromRGB(255, 252, 236) else Color3.fromRGB(224, 236, 252),
			textSize = 14,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = 28,
			stroke = true,
		})

		local rodLbl = ChunkyUI.createLabel({
			name = "SpotRod",
			text = if planted then (shortName .. lvlTag) else ("Unplanted (" .. Format.money(plantCost) .. ")"),
			size = UDim2.new(1, -14, 0, 20),
			position = UDim2.fromOffset(7, 27),
			textColor = Color3.new(1, 1, 1),
			textSize = 13,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = 28,
			stroke = true,
		})
		rodLbl.TextTruncate = Enum.TextTruncate.AtEnd

		ChunkyUI.createLabel({
			name = "SpotSpeed",
			text = if planted then string.format("⏱ Catch every %.1fs", effSec) else "Walk to orange pad",
			size = UDim2.new(1, -14, 0, 16),
			position = UDim2.new(0, 7, 1, -20),
			textColor = if planted then Color3.fromRGB(132, 248, 178) elseif isSel then Color3.fromRGB(224, 250, 255) else M.MutedSlate,
			textSize = 11,
			font = Palette.Fonts.Body,
			parent = btn,
			zIndex = 28,
			stroke = isSel,
		})

		btn.Activated:Connect(function()
			EffectsController.playSound("Click")
			selectedSpot = sIdx
			previewRodId = nil
			AutoRodController.refresh(State.get())
		end)
	end

	-- 2. Owned Rods assignable to selected spot
	local spotPlanted = selectedSpot <= autoRods
	local isNextPlantSpot = (selectedSpot == autoRods + 1)
	local curSpotRodId = tostring(spotRods[selectedSpot] or "StarterRod")
	local order = 0
	local firstOwnedRodId: string? = nil

	for _, rod in ipairs(RodsConfig.List) do
		if state.rods and state.rods[rod.id] then
			order += 1
			if not firstOwnedRodId then
				firstOwnedRodId = rod.id
			end
			local rLvl = math.clamp(math.floor(tonumber(rodLevels[rod.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			local rStats = RodsConfig.getRodStats(rod.id, rLvl)
			local autoInfo = HarborConfig.AutoRod.byRodId[rod.id]
			local alreadyOnSpot = spotPlanted and (curSpotRodId == rod.id)
			local upgPrice = if autoInfo then autoInfo.price else 0
			local effInterval = if autoInfo then math.max(1.2, math.floor(autoInfo.interval * rStats.biteSpeedMult * 10 + 0.5) / 10) else 6.0
			local lvlBadge = if rLvl >= RodsConfig.MaxUpgradeLevel then " ★MAX" elseif rLvl > 1 then string.format(" Lv.%d", rLvl) else ""
			local isPreviewed = (previewRodId == rod.id)

			local row = Instance.new("TextButton")
			row.Name = "AutoRodRow_" .. rod.id
			row.Size = UDim2.new(1, -10, 0, 62)
			row.BackgroundColor3 = M.CardDark
			row.BorderSizePixel = 0
			row.AutoButtonColor = false
			row.Text = ""
			row.LayoutOrder = order
			row.ZIndex = 27
			row.Parent = rodScroll
			ChunkyUI.applyPixelChrome(row, {
				steps = 1,
				pixelSize = Palette.UI.PixelStep,
				bgColor = M.CardDark,
				borderColor = if alreadyOnSpot then Palette.Colors.Success elseif isPreviewed then M.ActiveTabBorder else M.BrassGold,
				borderTransparency = if alreadyOnSpot or isPreviewed then 0.10 else 0.35,
			})

			ChunkyUI.createLabel({
				name = "Title",
				text = "⚡ " .. rod.displayName .. lvlBadge,
				size = UDim2.new(1, -148, 0, 24),
				position = UDim2.fromOffset(14, 8),
				textColor = if rLvl >= RodsConfig.MaxUpgradeLevel then Palette.Colors.HeaderGold else Color3.new(1, 1, 1),
				textSize = 16,
				font = Palette.Fonts.Body,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
				stroke = true,
			})

			ChunkyUI.createLabel({
				name = "Sub",
				text = string.format("Auto Catch: %.1fs • Luck x%.2f • Mut %.2fx (feeds Bucket)", effInterval, rStats.luck, rStats.mutationMultiplier),
				size = UDim2.new(1, -148, 0, 20),
				position = UDim2.fromOffset(14, 34),
				textColor = M.MutedSlate,
				textSize = 12,
				font = Palette.Fonts.Body,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
			})

			local btnTxt: string
			local btnVariant: ChunkyUI.ActionButtonVariant
			local clickFn: (() -> ())? = nil

			if isNextPlantSpot then
				local reqLvl = Progression.getRequiredLevel("AutoRod", selectedSpot)
				local plantCost = HarborConfig.AutoRod.spotPrices[selectedSpot] or 0
				if playerLvl < reqLvl then
					btnTxt = "🔒 LV." .. tostring(reqLvl)
					btnVariant = "Muted"
				else
					btnTxt = "🔨 PLANT #" .. tostring(selectedSpot)
					btnVariant = if money >= plantCost then "Primary" else "Muted"
					clickFn = function()
						Net.get("BuyItem"):FireServer("AutoRod")
					end
				end
			elseif not spotPlanted then
				btnTxt = "PLANT #" .. tostring(autoRods + 1) .. " FIRST"
				btnVariant = "Muted"
			elseif alreadyOnSpot then
				btnTxt = "✓ ACTIVE #" .. tostring(selectedSpot)
				btnVariant = "Primary"
			elseif upgPrice <= 0 then
				btnTxt = "SET #" .. tostring(selectedSpot)
				btnVariant = "Secondary"
				clickFn = function()
					Net.get("BuyItem"):FireServer("AutoRodSpotUpgrade", {
						spotIndex = selectedSpot,
						rodId = rod.id,
					})
				end
			else
				btnTxt = string.format("SET %s", Format.money(upgPrice))
				btnVariant = if money >= upgPrice then "Gold" else "Muted"
				clickFn = function()
					Net.get("BuyItem"):FireServer("AutoRodSpotUpgrade", {
						spotIndex = selectedSpot,
						rodId = rod.id,
					})
				end
			end

			ChunkyUI.createActionButton({
				name = "AssignBtn",
				text = btnTxt,
				variant = btnVariant,
				size = UDim2.fromOffset(122, 40),
				position = UDim2.new(1, -10, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				textSize = 12,
				parent = row,
				zIndex = 29,
				onClick = clickFn,
			})

			row.Activated:Connect(function()
				EffectsController.playSound("Click")
				previewRodId = rod.id
				AutoRodController.refresh(State.get())
			end)
		end
	end

	-- 3. Update Bottom Automated Fishing Station Overview
	local activePreviewRodId = previewRodId or (if spotPlanted then curSpotRodId else (firstOwnedRodId or "StarterRod"))
	local activePreviewLvl = math.clamp(math.floor(tonumber(rodLevels[activePreviewRodId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
	local pRodInfo = RodsConfig.ById[activePreviewRodId] or RodsConfig.List[1]
	local pStats = RodsConfig.getRodStats(activePreviewRodId, activePreviewLvl)
	local pAutoInfo = HarborConfig.AutoRod.byRodId[activePreviewRodId]
	local previewEffSec = if pAutoInfo then math.max(1.2, math.floor(pAutoInfo.interval * pStats.biteSpeedMult * 10 + 0.5) / 10) else 6.0

	local pKey = activePreviewRodId .. "@" .. tostring(activePreviewLvl)
	if pKey ~= lastPreviewKey then
		lastPreviewKey = pKey
		local dioramaModel, dir, dist = ShopPreviewBuilder.build({
			kind = "AutoRodDiorama",
			id = activePreviewRodId,
			level = activePreviewLvl,
		})
		local center, fitDist = ChunkyUI.setViewportModel(overviewVp, dioramaModel, dir, dist)
		if center and fitDist then
			ChunkyUI.bindViewportDragSpin(overviewVp, center, fitDist, dir)
		end
	end

	local plantCost = HarborConfig.AutoRod.spotPrices[selectedSpot] or 0
	local reqLvl = Progression.getRequiredLevel("AutoRod", selectedSpot)

	if spotPlanted then
		statStatusVal.Text = string.format("✓ Planted (Spot #%d)", selectedSpot)
		statStatusVal.TextColor3 = Palette.Colors.Success
		statCostTitle.Text = "Assigned Rod"
		local curLvlTag = if activePreviewLvl >= RodsConfig.MaxUpgradeLevel then " ★MAX" elseif activePreviewLvl > 1 then (" Lv." .. tostring(activePreviewLvl)) else ""
		statCostVal.Text = pRodInfo.displayName .. curLvlTag
		statCostVal.TextColor3 = Palette.Colors.HeaderSky
		tipLabel.Text = "💡 Tip: Upgrade any rod in your Bag — planted Auto Rods automatically inherit its Rod Level & Luck!"
	elseif isNextPlantSpot then
		statStatusVal.Text = string.format("Unplanted (Spot #%d)", selectedSpot)
		statStatusVal.TextColor3 = M.BrassLight
		statCostTitle.Text = "Installation Cost"
		statCostVal.Text = if playerLvl < reqLvl
			then string.format("%s (Lv.%d)", Format.money(plantCost), reqLvl)
			else (Format.money(plantCost) .. " Cash")
		statCostVal.TextColor3 = if playerLvl >= reqLvl and money >= plantCost then Color3.new(1, 1, 1) else Palette.Colors.Highlight
		tipLabel.Text = string.format("💡 Tip: Stand directly on the orange pier pad #%d and click Plant to begin idle fishing!", selectedSpot)
	else
		statStatusVal.Text = string.format("🔒 Plant #%d First", autoRods + 1)
		statStatusVal.TextColor3 = M.MutedSlate
		statCostTitle.Text = "Installation Cost"
		statCostVal.Text = Format.money(plantCost) .. " Cash"
		statCostVal.TextColor3 = M.MutedSlate
		tipLabel.Text = string.format("💡 Tip: Plant Auto Rod #%d first, then return to unlock Spot #%d!", autoRods + 1, selectedSpot)
	end

	statOutputVal.Text = "Feeds Fish Bucket"
	statRateVal.Text = string.format("%.1fs Per Fish", previewEffSec)
end

function AutoRodController.openToSpot(spotIndex: number?)
	if spotIndex then
		selectedSpot = math.clamp(spotIndex, 1, HarborConfig.AutoRod.maxSpots)
	end
	previewRodId = nil
	if not UIState.isMenuOpen("AutoRods") then
		UIState.openMenu("AutoRods")
	end
	AutoRodController.refresh(State.get())
end

function AutoRodController.mount(menusGui: ScreenGui)
	local M = Palette.HarborModal

	panelHandle = SidePanel.create({
		menuId = "AutoRods",
		title = "AUTO RODS MANAGER",
		icon3D = "AutoIdleBolt",
		headerBadgeText = "Pier Station • Automated Fishing",
		headerColor = M.WoodMid,
		theme = "WoodBrass",
		parent = menusGui,
		layout = "Center",
		widthScale = 0.74,
		heightScale = 0.86,
		maxWidth = 720,
		maxHeight = 564,
	})

	-- 1. Top Info Strip
	local infoStrip = Instance.new("Frame")
	infoStrip.Name = "AutoInfoStrip"
	infoStrip.Size = UDim2.new(1, 0, 0, 34)
	infoStrip.BackgroundColor3 = M.CardDark
	infoStrip.BorderSizePixel = 0
	infoStrip.ZIndex = 26
	infoStrip.Parent = panelHandle.body
	ChunkyUI.applyPixelChrome(infoStrip, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassDark,
		borderTransparency = 0.2,
	})

	infoBannerLbl = ChunkyUI.createLabel({
		name = "AutoInfo",
		text = "Select a planted Auto Rod spot to assign any owned rod!",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.fromOffset(8, 0),
		textColor = Color3.fromRGB(186, 228, 255),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = infoStrip,
		zIndex = 27,
		stroke = true,
	})
	infoBannerLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- 2. Spot Selector Row
	spotRow = Instance.new("Frame")
	spotRow.Name = "SpotSelectorRow"
	spotRow.Size = UDim2.new(1, 0, 0, 74)
	spotRow.Position = UDim2.fromOffset(0, 42)
	spotRow.BackgroundTransparency = 1
	spotRow.ZIndex = 26
	spotRow.Parent = panelHandle.body

	-- 3. Owned Rod Assignment List
	rodScroll = Instance.new("ScrollingFrame")
	rodScroll.Name = "AutoRodList"
	rodScroll.Size = UDim2.new(1, 0, 0, 138)
	rodScroll.Position = UDim2.fromOffset(0, 124)
	rodScroll.BackgroundTransparency = 1
	rodScroll.BorderSizePixel = 0
	rodScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rodScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	rodScroll.ZIndex = 26
	rodScroll.Parent = panelHandle.body
	ChunkyUI.styleScrollFrame(rodScroll)
	rodScroll.ScrollBarImageColor3 = M.BrassGold

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = rodScroll

	-- 4. Automated Fishing Station Overview Card
	overviewCard = Instance.new("Frame")
	overviewCard.Name = "StationOverviewCard"
	overviewCard.Size = UDim2.new(1, 0, 0, 224)
	overviewCard.Position = UDim2.fromOffset(0, 270)
	overviewCard.BackgroundColor3 = M.CardDark
	overviewCard.BorderSizePixel = 0
	overviewCard.ZIndex = 26
	overviewCard.Parent = panelHandle.body
	ChunkyUI.applyPixelChrome(overviewCard, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.14,
	})
	ChunkyUI.addMiniBrassCorners(overviewCard, 30)

	-- Overview Header Divider
	local hdrDiv = Instance.new("Frame")
	hdrDiv.Name = "OverviewHeader"
	hdrDiv.Size = UDim2.new(1, -24, 0, 22)
	hdrDiv.Position = UDim2.fromOffset(12, 6)
	hdrDiv.BackgroundTransparency = 1
	hdrDiv.ZIndex = 27
	hdrDiv.Parent = overviewCard

	for _, sidePos in ipairs({ UDim2.new(0, 0, 0.5, 0), UDim2.new(1, 0, 0.5, 0) }) do
		local line = Instance.new("Frame")
		line.Size = UDim2.new(0.24, 0, 0, 2)
		line.Position = sidePos
		line.AnchorPoint = Vector2.new(if sidePos.X.Scale == 1 then 1 else 0, 0.5)
		line.BackgroundColor3 = M.BrassDark
		line.BorderSizePixel = 0
		line.ZIndex = 27
		line.Parent = hdrDiv
	end

	ChunkyUI.createLabel({
		name = "Title",
		text = "◆  AUTOMATED FISHING STATION OVERVIEW  ◆",
		size = UDim2.fromScale(1, 1),
		textColor = M.BrassLight,
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = hdrDiv,
		zIndex = 28,
		stroke = true,
	})

	-- Left 360° Preview Stage
	overviewVp = Instance.new("ViewportFrame")
	overviewVp.Name = "Overview360Viewport"
	overviewVp.Size = UDim2.fromOffset(216, 162)
	overviewVp.Position = UDim2.fromOffset(12, 32)
	overviewVp.BackgroundTransparency = 1
	overviewVp.Ambient = Color3.fromRGB(165, 178, 198)
	overviewVp.LightColor = Color3.fromRGB(255, 246, 230)
	overviewVp.LightDirection = Vector3.new(-1, -1.2, 0.8)
	overviewVp.ZIndex = 28
	overviewVp.Parent = overviewCard

	ChunkyUI.createLabel({
		name = "PreviewCaption",
		text = "360° PREVIEW",
		size = UDim2.fromOffset(216, 16),
		position = UDim2.fromOffset(12, 196),
		textColor = M.MutedSlate,
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = overviewCard,
		zIndex = 28,
	})

	-- Right 2×2 Stat Grid + Tip Strip
	local gridW = UDim2.new(0.5, -4, 0, 58)
	_, statStatusVal = makeOverviewTile(overviewCard, "TileStatus", "⚠", "Spot Status", UDim2.fromOffset(238, 34), UDim2.new(0.5, -126, 0, 58))
	statCostTitle, statCostVal = makeOverviewTile(overviewCard, "TileCost", "🪙", "Installation Cost", UDim2.new(0.5, 120, 0, 34), UDim2.new(0.5, -132, 0, 58))
	_, statOutputVal = makeOverviewTile(overviewCard, "TileOutput", "🪣", "Rod Output", UDim2.fromOffset(238, 100), UDim2.new(0.5, -126, 0, 58))
	_, statRateVal = makeOverviewTile(overviewCard, "TileRate", "⏱", "Catch Rate", UDim2.new(0.5, 120, 0, 100), UDim2.new(0.5, -132, 0, 58))
	local _ = gridW

	local tipBox = Instance.new("Frame")
	tipBox.Name = "TipStrip"
	tipBox.Size = UDim2.new(1, -250, 0, 46)
	tipBox.Position = UDim2.fromOffset(238, 166)
	tipBox.BackgroundColor3 = Color3.fromRGB(14, 24, 40)
	tipBox.BorderSizePixel = 0
	tipBox.ZIndex = 28
	tipBox.Parent = overviewCard
	ChunkyUI.applyPixelChrome(tipBox, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(14, 24, 40),
		borderColor = M.CardBorder,
		borderTransparency = 0.35,
	})

	tipLabel = ChunkyUI.createLabel({
		name = "TipText",
		text = "",
		size = UDim2.new(1, -16, 1, -8),
		position = UDim2.fromOffset(8, 4),
		textColor = Color3.fromRGB(224, 236, 250),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = tipBox,
		zIndex = 29,
	})
	tipLabel.TextWrapped = true

	UIState.onChanged(function(snap)
		if snap.activeMenu == "AutoRods" then
			AutoRodController.refresh(State.get())
		else
			clearOverviewViewport()
		end
	end)
	State.onChanged(function(st)
		if UIState.isMenuOpen("AutoRods") then
			AutoRodController.refresh(st)
		end
	end)
end

return AutoRodController
