--!strict

-- Fish Index modal (doc Part 2 Checklist: "Core UI (money, bag, shop, index) in chunky style"):
-- Displays all 20 fish across Shallow Dock & Coral Bay; uncaught fish show as silhouettes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)

local IndexController = {}

local modalFrame: Frame
local countLabel: TextLabel
local scrollFrame: ScrollingFrame
local cardsById: { [string]: { frame: Frame, nameLbl: TextLabel, metaLbl: TextLabel, badge: Frame, swatch: Frame } } = {}

local function refreshCards(state: any)
	if not modalFrame then
		return
	end
	local discovered = 0
	local indexData = state.index or {}

	for _, fish in ipairs(FishConfig.List) do
		local entry = indexData[fish.id]
		local card = cardsById[fish.id]
		if card then
			local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
			if entry and entry.caught > 0 then
				discovered += 1
				card.frame.BackgroundColor3 = Palette.Colors.NeutralWhite
				card.swatch.BackgroundColor3 = fish.bodyColor
				card.nameLbl.Text = fish.displayName
				card.nameLbl.TextColor3 = Palette.Colors.OutlineDark
				card.metaLbl.Text = string.format(
					"Caught: %d  •  Best: %s",
					entry.caught,
					Format.weight(entry.bestWeight or 0)
				)
			else
				card.frame.BackgroundColor3 = Palette.Colors.NeutralLight
				card.swatch.BackgroundColor3 = Color3.fromRGB(52, 62, 78) -- silhouette
				card.nameLbl.Text = "???"
				card.nameLbl.TextColor3 = Color3.fromRGB(98, 108, 126)
				card.metaLbl.Text = fish.zone .. " • " .. tier.displayName
			end
		end
	end

	countLabel.Text = string.format("FISH INDEX  (%d / %d)", discovered, #FishConfig.List)
end

function IndexController.toggle(forceVisible: boolean?)
	if not modalFrame then
		return
	end
	if forceVisible ~= nil then
		modalFrame.Visible = forceVisible
	else
		modalFrame.Visible = not modalFrame.Visible
	end
end

function IndexController.isOpen(): boolean
	return modalFrame ~= nil and modalFrame.Visible
end

function IndexController.mount(parentGui: ScreenGui)
	modalFrame = ChunkyUI.createPanel({
		name = "IndexModal",
		size = UDim2.new(0.84, 0, 0.72, 0),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = parentGui,
		zIndex = 20,
	})
	modalFrame.Visible = false

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MaxSize = Vector2.new(660, 480)
	sizeConstraint.MinSize = Vector2.new(290, 260)
	sizeConstraint.Parent = modalFrame

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 52)
	header.BackgroundColor3 = Palette.Colors.Water
	header.BorderSizePixel = 0
	header.ZIndex = 21
	header.Parent = modalFrame
	ChunkyUI.addCorner(header, Palette.UI.CornerRadius)

	countLabel = ChunkyUI.createLabel({
		name = "Title",
		text = "FISH INDEX (0 / 20)",
		size = UDim2.new(1, -70, 1, 0),
		position = UDim2.new(0, 16, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 24,
		xAlign = Enum.TextXAlignment.Left,
		parent = header,
		zIndex = 22,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "CloseBtn",
		text = "X",
		size = UDim2.fromOffset(40, 38),
		position = UDim2.new(1, -10, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DangerAlert,
		textSize = 20,
		parent = header,
		zIndex = 22,
		onClick = function()
			modalFrame.Visible = false
		end,
	})

	scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "Grid"
	scrollFrame.Size = UDim2.new(1, -24, 1, -68)
	scrollFrame.Position = UDim2.new(0, 12, 0, 60)
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 6
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	scrollFrame.ZIndex = 21
	scrollFrame.Parent = modalFrame

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(146, 114)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = scrollFrame

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.Parent = scrollFrame

	for i, fish in ipairs(FishConfig.List) do
		local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common

		local card = ChunkyUI.createPanel({
			name = fish.id,
			size = UDim2.fromOffset(146, 114),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.NeutralLight,
			parent = scrollFrame,
			zIndex = 22,
		})
		card.LayoutOrder = i

		-- Brick fish icon swatch
		local swatch = Instance.new("Frame")
		swatch.Name = "Swatch"
		swatch.Size = UDim2.fromOffset(52, 28)
		swatch.Position = UDim2.new(0.5, 0, 0, 10)
		swatch.AnchorPoint = Vector2.new(0.5, 0)
		swatch.BackgroundColor3 = Color3.fromRGB(52, 62, 78)
		swatch.BorderSizePixel = 0
		swatch.ZIndex = 23
		swatch.Parent = card
		ChunkyUI.addCorner(swatch, UDim.new(0, 8))
		ChunkyUI.addStroke(swatch, 2, Palette.Colors.OutlineDark)

		local eyeDot = Instance.new("Frame")
		eyeDot.Size = UDim2.fromOffset(8, 8)
		eyeDot.Position = UDim2.new(0, 8, 0.5, -4)
		eyeDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		eyeDot.BorderSizePixel = 0
		eyeDot.ZIndex = 24
		eyeDot.Parent = swatch
		ChunkyUI.addCorner(eyeDot, UDim.new(1, 0))

		local badge = Instance.new("Frame")
		badge.Name = "RarityBadge"
		badge.Size = UDim2.new(1, -16, 0, 18)
		badge.Position = UDim2.new(0, 8, 0, 44)
		badge.BackgroundColor3 = tier.color
		badge.BorderSizePixel = 0
		badge.ZIndex = 23
		badge.Parent = card
		ChunkyUI.addCorner(badge, UDim.new(0, 6))
		if tier.rainbow then
			ChunkyUI.addRainbowGradient(badge)
		end

		ChunkyUI.createLabel({
			name = "RarityLabel",
			text = string.upper(tier.displayName),
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 11,
			parent = badge,
			zIndex = 24,
			stroke = true,
		})

		local nameLbl = ChunkyUI.createLabel({
			name = "FishName",
			text = "???",
			size = UDim2.new(1, -10, 0, 22),
			position = UDim2.new(0, 5, 0, 64),
			textColor = Palette.Colors.OutlineDark,
			textSize = 14,
			parent = card,
			zIndex = 23,
		})

		local metaLbl = ChunkyUI.createLabel({
			name = "Meta",
			text = "",
			size = UDim2.new(1, -10, 0, 22),
			position = UDim2.new(0, 5, 0, 86),
			textColor = Palette.Colors.PanelDark,
			textSize = 11,
			parent = card,
			zIndex = 23,
		})

		cardsById[fish.id] = {
			frame = card,
			nameLbl = nameLbl,
			metaLbl = metaLbl,
			badge = badge,
			swatch = swatch,
		}
	end

	State.onChanged(refreshCards)
end

return IndexController
