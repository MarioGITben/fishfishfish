--!strict

-- Fish Index Right-Side Slide-In Panel (design.md §9 & Retention Plan §3):
-- • Displays 5 claimable Index Milestones (Coins + Pearls + Exclusive PrismaticIndexRod)
-- • Displays all 26 fish across Shallow Dock, Coral Bay, and Night Tide with silhouettes & tap-to-inspect detail footer

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local RetentionConfig = require(Shared.Config.Retention)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)

local IndexController = {}

local panelHandle: SidePanel.SidePanelHandle
local detailLabel: TextLabel
local cardsById: { [string]: { btn: TextButton, nameLbl: TextLabel, metaLbl: TextLabel, swatch: Frame } } = {}
local milestoneRows: { [string]: { frame: Frame, progLbl: TextLabel, btn: TextButton } } = {}

local function evaluateClientMilestone(state: any, ms: any): (number, number, boolean, boolean)
	local indexData = state.index or {}
	local current = 0
	local target = 1

	if ms.kind == "Count" then
		target = ms.target or 10
		for _, entry in pairs(indexData) do
			if type(entry) == "table" and (entry.caught or 0) > 0 then
				current += 1
			end
		end
	elseif ms.kind == "Zone" then
		local list = FishConfig.ByZone[ms.zone] or {}
		target = #list
		for _, f in ipairs(list) do
			if indexData[f.id] and (indexData[f.id].caught or 0) > 0 then
				current += 1
			end
		end
	elseif ms.kind == "Night" then
		target = 0
		for _, f in ipairs(FishConfig.List) do
			if (f :: any).nightOnly then
				target += 1
				if indexData[f.id] and (indexData[f.id].caught or 0) > 0 then
					current += 1
				end
			end
		end
		target = math.max(1, target)
	end

	local claimed = state.claimedIndexMilestones and state.claimedIndexMilestones[ms.id] == true
	return math.min(current, target), target, current >= target, claimed
end

function IndexController.getClaimableCount(state: any): number
	local count = 0
	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		local _, _, complete, claimed = evaluateClientMilestone(state, ms)
		if complete and not claimed then
			count += 1
		end
	end
	return count
end

local function refreshCards(state: any)
	if not panelHandle then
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
				local mutCount = 0
				if type(entry.mutations) == "table" then
					for _, ok in pairs(entry.mutations) do
						if ok then
							mutCount += 1
						end
					end
				end
				card.btn.BackgroundColor3 = Palette.Colors.NeutralWhite
				card.swatch.BackgroundColor3 = fish.bodyColor
				card.nameLbl.Text = fish.displayName
				card.nameLbl.TextColor3 = Palette.Colors.OutlineDark
				local mutTag = if mutCount > 0 then string.format(" ★%d", mutCount) else ""
				card.metaLbl.Text = string.format("x%d • %s%s", entry.caught, Format.weight(entry.bestWeight or 0), mutTag)
			else
				card.btn.BackgroundColor3 = Palette.Colors.NeutralLight
				card.swatch.BackgroundColor3 = Color3.fromRGB(52, 62, 78)
				card.nameLbl.Text = if (fish :: any).nightOnly then "🌙 ???" else "???"
				card.nameLbl.TextColor3 = Color3.fromRGB(98, 108, 126)
				local zoneText = if (fish :: any).nightOnly then "Night Tide" else fish.zone
				card.metaLbl.Text = zoneText .. " • " .. tier.displayName
			end
		end
	end

	for _, ms in ipairs(RetentionConfig.IndexMilestones) do
		local ui = milestoneRows[ms.id]
		if ui then
			local cur, tgt, complete, claimed = evaluateClientMilestone(state, ms)
			ui.progLbl.Text = string.format("%d / %d", cur, tgt)
			if claimed then
				ui.btn.Text = "DONE"
				ui.btn.BackgroundColor3 = Palette.Colors.PanelDark
				ui.frame.BackgroundColor3 = Palette.Colors.NeutralLight
			elseif complete then
				ui.btn.Text = "CLAIM!"
				ui.btn.BackgroundColor3 = Palette.Colors.Success
				ui.frame.BackgroundColor3 = Color3.fromRGB(234, 255, 224)
			else
				ui.btn.Text = "LOCKED"
				ui.btn.BackgroundColor3 = Color3.fromRGB(130, 140, 156)
				ui.frame.BackgroundColor3 = Palette.Colors.NeutralWhite
			end
		end
	end

	panelHandle.titleLabel.Text = string.format("FISH INDEX (%d / %d)", discovered, #FishConfig.List)
end

function IndexController.toggle(forceVisible: boolean?)
	if forceVisible == false then
		if UIState.isMenuOpen("Index") then
			UIState.closeMenu()
		end
	elseif forceVisible == true then
		UIState.openMenu("Index")
	else
		UIState.openMenu("Index")
	end
end

function IndexController.isOpen(): boolean
	return UIState.isMenuOpen("Index")
end

function IndexController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Index",
		title = "FISH INDEX (0 / " .. tostring(#FishConfig.List) .. ")",
		headerColor = Palette.Colors.Water,
		parent = menusGui,
		widthScale = 0.44,
		maxWidth = 500,
	})

	-- Milestones Horizontal Strip
	local milestonesStrip = Instance.new("ScrollingFrame")
	milestonesStrip.Name = "MilestonesStrip"
	milestonesStrip.Size = UDim2.new(1, 0, 0, 82)
	milestonesStrip.Position = UDim2.new(0, 0, 0, 0)
	milestonesStrip.BackgroundTransparency = 1
	milestonesStrip.BorderSizePixel = 0
	milestonesStrip.ScrollBarThickness = 4
	milestonesStrip.ScrollingDirection = Enum.ScrollingDirection.X
	milestonesStrip.AutomaticCanvasSize = Enum.AutomaticSize.X
	milestonesStrip.CanvasSize = UDim2.new(0, 0, 0, 0)
	milestonesStrip.ZIndex = 26
	milestonesStrip.Parent = panelHandle.body

	local msLayout = Instance.new("UIListLayout")
	msLayout.FillDirection = Enum.FillDirection.Horizontal
	msLayout.Padding = UDim.new(0, 8)
	msLayout.SortOrder = Enum.SortOrder.LayoutOrder
	msLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	msLayout.Parent = milestonesStrip

	for i, ms in ipairs(RetentionConfig.IndexMilestones) do
		local msCard = ChunkyUI.createPanel({
			name = "Ms_" .. ms.id,
			size = UDim2.fromOffset(176, 74),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.NeutralWhite,
			parent = milestonesStrip,
			zIndex = 27,
		})
		msCard.LayoutOrder = i

		local titleLbl = ChunkyUI.createLabel({
			name = "MsTitle",
			text = ms.title,
			size = UDim2.new(1, -10, 0, 18),
			position = UDim2.new(0, 5, 0, 4),
			textColor = Palette.Colors.OutlineDark,
			textSize = 12,
			xAlign = Enum.TextXAlignment.Left,
			parent = msCard,
			zIndex = 28,
		})
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local rewardStr = string.format("%s + %d🦪", Format.money(ms.rewardMoney or 0), ms.rewardPearls or 0)
		if ms.rewardRodId then
			rewardStr ..= " + ROD!"
		end
		ChunkyUI.createLabel({
			name = "MsReward",
			text = rewardStr,
			size = UDim2.new(1, -10, 0, 18),
			position = UDim2.new(0, 5, 0, 22),
			textColor = Color3.fromRGB(142, 68, 226),
			textSize = 12,
			xAlign = Enum.TextXAlignment.Left,
			parent = msCard,
			zIndex = 28,
		})

		local progLbl = ChunkyUI.createLabel({
			name = "MsProg",
			text = "0 / 10",
			size = UDim2.fromOffset(66, 26),
			position = UDim2.new(0, 6, 1, -30),
			textColor = Palette.Colors.PanelDark,
			textSize = 13,
			xAlign = Enum.TextXAlignment.Left,
			parent = msCard,
			zIndex = 28,
		})

		local claimBtn = ChunkyUI.createGlossyButton({
			name = "ClaimBtn",
			text = "LOCKED",
			size = UDim2.fromOffset(88, 26),
			position = UDim2.new(1, -6, 1, -30),
			anchorPoint = Vector2.new(1, 0),
			color = Color3.fromRGB(130, 140, 156),
			textSize = 12,
			parent = msCard,
			zIndex = 28,
			onClick = function()
				Net.get("ClaimIndexReward"):FireServer(ms.id)
			end,
		})

		milestoneRows[ms.id] = {
			frame = msCard,
			progLbl = progLbl,
			btn = claimBtn,
		}
	end

	-- Fish Grid
	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "Grid"
	scrollFrame.Size = UDim2.new(1, 0, 1, -148)
	scrollFrame.Position = UDim2.new(0, 0, 0, 88)
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 5
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	scrollFrame.ZIndex = 26
	scrollFrame.Parent = panelHandle.body

	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(128, 108)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = scrollFrame

	for i, fish in ipairs(FishConfig.List) do
		local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = fish.id
		cardBtn.Size = UDim2.fromOffset(128, 108)
		cardBtn.BackgroundColor3 = Palette.Colors.NeutralLight
		cardBtn.BorderSizePixel = 0
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = true
		cardBtn.ZIndex = 27
		cardBtn.LayoutOrder = i
		cardBtn.Parent = scrollFrame
		ChunkyUI.addCorner(cardBtn, UDim.new(0, 12))
		ChunkyUI.addStroke(cardBtn, 3, Palette.Colors.OutlineDark)

		if (fish :: any).nightOnly then
			ChunkyUI.createLabel({
				name = "NightTag",
				text = "🌙",
				size = UDim2.fromOffset(22, 20),
				position = UDim2.new(1, -4, 0, 4),
				anchorPoint = Vector2.new(1, 0),
				textColor = Color3.fromRGB(168, 120, 255),
				textSize = 14,
				parent = cardBtn,
				zIndex = 29,
			})
		end

		local swatch = Instance.new("Frame")
		swatch.Name = "Swatch"
		swatch.Size = UDim2.fromOffset(48, 24)
		swatch.Position = UDim2.new(0.5, 0, 0, 10)
		swatch.AnchorPoint = Vector2.new(0.5, 0)
		swatch.BackgroundColor3 = Color3.fromRGB(52, 62, 78)
		swatch.BorderSizePixel = 0
		swatch.ZIndex = 28
		swatch.Parent = cardBtn
		ChunkyUI.addCorner(swatch, UDim.new(0, 7))
		ChunkyUI.addStroke(swatch, 2, Palette.Colors.OutlineDark)

		local badge = Instance.new("Frame")
		badge.Name = "RarityBadge"
		badge.Size = UDim2.new(1, -14, 0, 18)
		badge.Position = UDim2.new(0, 7, 0, 40)
		badge.BackgroundColor3 = tier.color
		badge.BorderSizePixel = 0
		badge.ZIndex = 28
		badge.Parent = cardBtn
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
			zIndex = 29,
			stroke = true,
		})

		local nameLbl = ChunkyUI.createLabel({
			name = "FishName",
			text = "???",
			size = UDim2.new(1, -8, 0, 20),
			position = UDim2.new(0, 4, 0, 62),
			textColor = Palette.Colors.OutlineDark,
			textSize = 13,
			parent = cardBtn,
			zIndex = 28,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local metaLbl = ChunkyUI.createLabel({
			name = "Meta",
			text = "",
			size = UDim2.new(1, -8, 0, 20),
			position = UDim2.new(0, 4, 0, 82),
			textColor = Palette.Colors.PanelDark,
			textSize = 11,
			parent = cardBtn,
			zIndex = 28,
		})

		-- Tap a fish card for details (design.md §9)
		cardBtn.MouseButton1Click:Connect(function()
			local st = State.get()
			local e = st.index and st.index[fish.id]
			if e and (e.caught or 0) > 0 then
				detailLabel.Text = string.format(
					"%s (%s • Base %s) — %s",
					fish.displayName,
					tier.displayName,
					Format.money(fish.baseValue),
					fish.description
				)
			else
				local where = if (fish :: any).nightOnly then "Night Tide (3m cycle)" else fish.zone
				detailLabel.Text = string.format("??? (%s) — Found in %s!", tier.displayName, where)
			end
		end)

		cardsById[fish.id] = {
			btn = cardBtn,
			nameLbl = nameLbl,
			metaLbl = metaLbl,
			swatch = swatch,
		}
	end

	-- Bottom detail strip
	local detailBox = ChunkyUI.createPanel({
		name = "DetailStrip",
		size = UDim2.new(1, 0, 0, 52),
		position = UDim2.new(0, 0, 1, -52),
		bgColor = Palette.Colors.NeutralWhite,
		parent = panelHandle.body,
		zIndex = 27,
	})
	detailLabel = ChunkyUI.createLabel({
		name = "DetailText",
		text = "Tap any fish card to inspect its zone & details!",
		size = UDim2.new(1, -14, 1, -6),
		position = UDim2.new(0, 7, 0, 3),
		textColor = Palette.Colors.OutlineDark,
		textSize = 13,
		xAlign = Enum.TextXAlignment.Left,
		parent = detailBox,
		zIndex = 28,
	})
	detailLabel.TextWrapped = true

	State.onChanged(refreshCards)
end

return IndexController
