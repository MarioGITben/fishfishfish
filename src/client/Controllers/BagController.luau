--!strict

-- Clean Dark Voxel (Flat Retro Pixel-RPG) Multi-Tab Inventory Modal (Fish / Rods / Boats / Gear / Titles):
-- • 0px Miter double-bordered charcoal box with square backpack icon & recessed Header Search Bar
-- • Tab 1 (🐟 Fish): Responsive 3D Pixel Card Grid with animated rotating light rays on Top-4 & Rare+ fish,
--   rarity filter pills, Value/Rarity/Weight sort cycle, per-fish 🔒 Lock button & collapsible Catch Filter!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local BoatsConfig = require(Shared.Config.Boats)
local NetsConfig = require(Shared.Config.Nets)
local HarborConfig = require(Shared.Config.Harbor)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local TitlesConfig = require(Shared.Config.Titles)
local Progression = require(Shared.Config.Progression)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local SizeTiers = require(Shared.Config.SizeTiers)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)

type InvTab = "Fish" | "Rods" | "Boats" | "Gear" | "Titles"
type SortMode = "Value" | "Rarity" | "Weight"

local SORT_CYCLE: { SortMode } = { "Value", "Rarity", "Weight" }
local RARITY_FILTERS = { "All", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

local BagController = {}

local panelHandle: SidePanel.SidePanelHandle
local tabButtons: { [InvTab]: TextButton } = {}
local rarityPillButtons: { [string]: TextButton } = {}
local activeTab: InvTab = "Fish"
local activeRarityFilter = "All"
local activeSortMode: SortMode = "Value"
local searchQuery = ""
local catchFilterExpanded = false
local selectedAutoSpot = 1
local pendingCoachLockUid: string? = nil

local fishControlsRow: Frame
local sortCycleBtn: TextButton
local catchFilterToggleBtn: TextButton
local catchFilterDrawer: Frame
local fishGridScroll: ScrollingFrame
local listScroll: ScrollingFrame
local recalcFishGrid: (() -> ())? = nil
local emptyLbl: TextLabel
local fishFooterHolder: Frame
local totalValueLbl: TextLabel
local quickLockBtn: TextButton
local primaryBtn: TextButton
local secondaryBtn: TextButton
local selectedUid: string? = nil

local function getPrimaryMutationId(item: any): string?
	if type(item.mutations) == "table" and type(item.mutations[1]) == "string" then
		return item.mutations[1]
	elseif type(item.mutation) == "string" and item.mutation ~= "" then
		return item.mutation
	end
	return nil
end

local function formatMutTag(item: any): string
	local names = {}
	if type(item.mutations) == "table" and #item.mutations > 0 then
		for _, m in ipairs(item.mutations) do
			local info = MutationsConfig.ById[m]
			if info then
				table.insert(names, info.displayName)
			end
		end
	elseif type(item.mutation) == "string" and MutationsConfig.ById[item.mutation] then
		table.insert(names, MutationsConfig.ById[item.mutation].displayName)
	end
	if #names == 0 then
		return ""
	end
	return "★ " .. table.concat(names, "+") .. " "
end

local function matchesSearch(text: string): boolean
	if searchQuery == "" then
		return true
	end
	return string.find(string.lower(text), searchQuery, 1, true) ~= nil
end

local function clearContainerChildren(container: Instance)
	for _, ch in ipairs(container:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function makeActionRow(
	order: number,
	title: string,
	subtitle: string,
	btnText: string,
	btnColor: Color3,
	accentColor: Color3?,
	onClick: (() -> ())?
)
	local row = ChunkyUI.createPanel({
		name = "InvRow_" .. tostring(order),
		size = UDim2.new(1, -8, 0, 68),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		cornerRadius = UDim.new(0, 11),
		strokeColor = accentColor or Palette.Colors.OutlineDark,
		strokeThickness = if accentColor then 2.4 else 2.2,
		parent = listScroll,
		zIndex = 27,
	})
	row.LayoutOrder = order

	local tLbl = ChunkyUI.createLabel({
		name = "Title",
		text = title,
		size = UDim2.new(1, -128, 0, 22),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Palette.Colors.SailCream,
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
		stroke = true,
	})
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local sLbl = ChunkyUI.createLabel({
		name = "Sub",
		text = subtitle,
		size = UDim2.new(1, -128, 0, 32),
		position = UDim2.new(0, 12, 0, 31),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	sLbl.TextWrapped = true

	if btnText ~= "" then
		ChunkyUI.createGlossyButton({
			name = "ActBtn",
			text = btnText,
			size = UDim2.fromOffset(104, 42),
			position = UDim2.new(1, -10, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = btnColor,
			textSize = 13,
			parent = row,
			zIndex = 28,
			onClick = onClick,
		})
	end
end

local function rebuildCatchFilterDrawer(state: any)
	clearContainerChildren(catchFilterDrawer)
	local eqRodId = tostring(state.equippedRod or "StarterRod")
	local canFilter = RodsConfig.canUseCatchFilter(eqRodId)

	if canFilter then
		catchFilterDrawer.Size = UDim2.new(1, 0, 0, 62)
		ChunkyUI.createLabel({
			name = "FilterHdr",
			text = "🎯 Auto-Skip Catch Filter (Unchecked rarities auto-skip on cast!)",
			size = UDim2.new(1, -16, 0, 18),
			position = UDim2.new(0, 8, 0, 4),
			textColor = Palette.Colors.HarborBrass,
			textSize = 11,
			xAlign = Enum.TextXAlignment.Left,
			parent = catchFilterDrawer,
			zIndex = 28,
			stroke = true,
		})

		local pillRow = Instance.new("Frame")
		pillRow.Name = "FilterPillRow"
		pillRow.Size = UDim2.new(1, -12, 0, 30)
		pillRow.Position = UDim2.new(0, 6, 0, 26)
		pillRow.BackgroundTransparency = 1
		pillRow.ZIndex = 28
		pillRow.Parent = catchFilterDrawer

		local pLay = Instance.new("UIListLayout")
		pLay.FillDirection = Enum.FillDirection.Horizontal
		pLay.Padding = UDim.new(0, 5)
		pLay.SortOrder = Enum.SortOrder.LayoutOrder
		pLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
		pLay.VerticalAlignment = Enum.VerticalAlignment.Center
		pLay.Parent = pillRow

		local filterMap = if type(state.catchFilter) == "table" then state.catchFilter else {}
		for idx, rarityName in ipairs(RarityConfig.Order) do
			local tierDef = RarityConfig.Tiers[rarityName]
			local isOn = filterMap[rarityName] ~= false
			local pillBtn = ChunkyUI.createGlossyButton({
				name = "FilterToggle_" .. rarityName,
				text = (if isOn then "✓ " else "✗ ") .. rarityName,
				size = UDim2.new(1 / #RarityConfig.Order, -5, 0, 28),
				color = if isOn then tierDef.color else Color3.fromRGB(44, 50, 62),
				textSize = 11,
				cornerRadius = UDim.new(0, 8),
				parent = pillRow,
				zIndex = 29,
				onClick = function()
					Net.get("UpdateCatchFilter"):FireServer(rarityName, not isOn)
				end,
			})
			pillBtn.LayoutOrder = idx
			if not isOn then
				pillBtn.TextColor3 = Palette.Colors.DarkMutedText
			end
		end
	else
		catchFilterDrawer.Size = UDim2.new(1, 0, 0, 38)
		ChunkyUI.createLabel({
			name = "TeaserText",
			text = "🔒 Rarity Catch Filter — Equip Harbor Captain Rod+ to auto-skip lower rarities!",
			size = UDim2.new(1, -16, 1, 0),
			position = UDim2.new(0, 8, 0, 0),
			textColor = Palette.Colors.DarkMutedText,
			textSize = 12,
			parent = catchFilterDrawer,
			zIndex = 28,
		})
	end
end

function BagController.refresh(state: any)
	if not panelHandle or not fishGridScroll or not listScroll then
		return
	end

	-- Clean Dark Voxel category tab styling
	local tabAccentById: { [string]: Color3 } = {
		Fish = Palette.Colors.HeaderSky,
		Rods = Palette.Colors.DockWood,
		Boats = Palette.Colors.Success,
		Gear = Palette.Colors.HeaderPurple,
		Titles = Palette.Colors.HeaderGold,
	}
	local hasNewTitle = Players.LocalPlayer:GetAttribute("HasNewTitle") == true
	for tId, btn in pairs(tabButtons) do
		ChunkyUI.styleTabButton(btn, tId == activeTab, tabAccentById[tId] or Palette.Colors.HeaderSky, "Bottom")
		if tId == "Titles" then
			ChunkyUI.setTabDot(btn, hasNewTitle and activeTab ~= "Titles", Palette.Colors.Success)
		end
	end

	local cap = math.max(1, tonumber(state.bagCapacity) or 5)
	local bagCount = tonumber(state.bagCount) or 0
	panelHandle.titleLabel.Text = string.format("Inventory  (%d / %d)", bagCount, cap)

	local isFishTab = (activeTab == "Fish")
	fishControlsRow.Visible = isFishTab
	fishFooterHolder.Visible = isFishTab
	fishGridScroll.Visible = isFishTab
	listScroll.Visible = not isFishTab

	local drawerH = 0
	if isFishTab and catchFilterExpanded then
		catchFilterDrawer.Visible = true
		rebuildCatchFilterDrawer(state)
		drawerH = catchFilterDrawer.Size.Y.Offset + 6
	else
		catchFilterDrawer.Visible = false
	end

	if isFishTab then
		local topOffset = 42 + 34 + drawerH
		fishGridScroll.Position = UDim2.new(0, 0, 0, topOffset)
		fishGridScroll.Size = UDim2.new(1, 0, 1, -(topOffset + 76))
	else
		listScroll.Position = UDim2.new(0, 0, 0, 42)
		listScroll.Size = UDim2.new(1, 0, 1, -44)
	end

	clearContainerChildren(fishGridScroll)
	clearContainerChildren(listScroll)
	local disabledCol = Color3.fromRGB(48, 54, 68)

	if activeTab == "Fish" then
		-- Style rarity filter pills
		for _, rName in ipairs(RARITY_FILTERS) do
			local pill = rarityPillButtons[rName]
			if pill then
				local isAct = (activeRarityFilter == rName)
				local col = if rName == "All"
					then Palette.Colors.HeaderSky
					else (RarityConfig.Tiers[rName] and RarityConfig.Tiers[rName].color or Palette.Colors.SlateSilver)
				pill.BackgroundColor3 = if isAct then col else Palette.Colors.DarkCardBg
				pill.TextColor3 = if isAct then Palette.Colors.SailCream else Palette.Colors.DarkMutedText
				for _, ch in ipairs(pill:GetChildren()) do
					if ch:IsA("UIStroke") and ch.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
						ch.Color = if isAct then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark
						ch.Thickness = if isAct then 2.4 else 1.8
					end
				end
			end
		end

		sortCycleBtn.Text = "⇅ " .. activeSortMode
		local eqRodId = tostring(state.equippedRod or "StarterRod")
		local canFilter = RodsConfig.canUseCatchFilter(eqRodId)
		catchFilterToggleBtn.Text = if canFilter then (if catchFilterExpanded then "🎯 Hide" else "🎯 Filter") else "🔒 Filter"
		catchFilterToggleBtn.BackgroundColor3 = if catchFilterExpanded then Palette.Colors.HeaderGold else Palette.Colors.DarkCardBg

		-- Gather all fish and compute canonical value rank (#1..#N matching Flex Hotbar top-4!)
		local raw = state.bagContents or {}
		local allFish = {}
		local totalValue = 0
		for _, item in ipairs(raw) do
			if type(item) == "table" and type(item.fishId) == "string" then
				table.insert(allFish, item)
				totalValue += tonumber(item.value) or 0
			end
		end
		table.sort(allFish, function(a, b)
			return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
		end)
		local valueRankByUid: { [string]: number } = {}
		for rank, item in ipairs(allFish) do
			if type(item.uid) == "string" then
				valueRankByUid[item.uid] = rank
			end
		end

		-- Apply rarity + live header search filters
		local filtered = {}
		for _, item in ipairs(allFish) do
			local fishDef = FishConfig.ById[item.fishId]
			local displayName = if fishDef then fishDef.displayName else tostring(item.fishId)
			local tier = RarityConfig.Tiers[item.rarity] or RarityConfig.Tiers.Common
			local rMatch = (activeRarityFilter == "All") or (item.rarity == activeRarityFilter)
			local sMatch = matchesSearch(displayName .. " " .. tier.displayName .. " " .. formatMutTag(item))
			if rMatch and sMatch then
				table.insert(filtered, item)
			end
		end

		-- Sort according to activeSortMode
		table.sort(filtered, function(a, b)
			if activeSortMode == "Rarity" then
				local ta = (RarityConfig.Tiers[a.rarity] and RarityConfig.Tiers[a.rarity].tierIndex) or 0
				local tb = (RarityConfig.Tiers[b.rarity] and RarityConfig.Tiers[b.rarity].tierIndex) or 0
				if ta ~= tb then
					return ta > tb
				end
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			elseif activeSortMode == "Weight" then
				local wa = tonumber(a.weight) or 0
				local wb = tonumber(b.weight) or 0
				if wa ~= wb then
					return wa > wb
				end
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			else
				return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
			end
		end)

		if #allFish == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "Your Fish Bag is empty!\nFace open water at your pier & cast your rod."
		elseif #filtered == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No fish match this filter.\nTry switching Rarity to 'All' or clearing the search bar."
		else
			emptyLbl.Visible = false
		end

		local selectedItem: any = nil
		for i, item in ipairs(filtered) do
			local fish = FishConfig.ById[item.fishId]
			local tier = RarityConfig.Tiers[item.rarity] or RarityConfig.Tiers.Common
			local isLocked = item.locked == true
			local isSel = (selectedUid ~= nil and item.uid == selectedUid)
			local valRank = if type(item.uid) == "string" then (valueRankByUid[item.uid] or i) else i
			if isSel then
				selectedItem = item
			end

			local isHighTier = (item.rarity == "Epic" or item.rarity == "Legendary" or item.rarity == "Mythic")
			local hasSunburst = (valRank <= 4) or (RarityConfig.RareOrBetter[item.rarity] == true)
			local isMythic = (item.rarity == "Mythic")

			local card = Instance.new("TextButton")
			card.Name = "FishCard_" .. tostring(i)
			card.Size = UDim2.fromOffset(112, 124)
			card.BackgroundColor3 = if isSel then Palette.Colors.CardHoverBg else Palette.Colors.DarkInnerBg
			card.BorderSizePixel = 0
			card.Text = ""
			card.AutoButtonColor = false
			card.LayoutOrder = i
			card.ZIndex = 27
			card.Parent = fishGridScroll
			local cardStroke = ChunkyUI.addStroke(
				card,
				if isSel then 3.0 elseif isLocked then 2.4 else 2.0,
				if isSel then Palette.Colors.HarborBrass elseif isLocked then Palette.Colors.HeaderGold else Palette.Colors.OutlineDark
			)

			ChunkyUI.addCardAura(card, tier.color, {
				sunburst = true,
				slash = isHighTier,
				rainbow = isMythic,
				rarity = item.rarity,
				spinSpeed = if isMythic then 34 elseif isHighTier then 26 else 20,
				zIndex = 27,
			})

			-- Crisp hover feedback
			local cardScale = Instance.new("UIScale")
			cardScale.Scale = 1
			cardScale.Parent = card
			card.MouseEnter:Connect(function()
				TweenService:Create(cardScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.03 }):Play()
				if not isSel then
					cardStroke.Color = Palette.Colors.PixelCorner
				end
			end)
			card.MouseLeave:Connect(function()
				TweenService:Create(cardScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
				if not isSel then
					cardStroke.Color = if isLocked then Palette.Colors.HeaderGold else Palette.Colors.OutlineDark
				end
			end)

			-- Top-left pixel rank chip (#1..#4 highlighted in Gold for Flex Hotbar!)
			local rankTag = ChunkyUI.createLabel({
				name = "RankTag",
				text = "#" .. tostring(valRank),
				size = UDim2.fromOffset(28, 16),
				position = UDim2.new(0, 5, 0, 5),
				textColor = if valRank <= 4 then Palette.Colors.HarborBrass else Palette.Colors.SailCream,
				textSize = 9,
				font = Palette.Fonts.Heading,
				parent = card,
				zIndex = 30,
				stroke = true,
			})
			rankTag.BackgroundTransparency = 0.12
			rankTag.BackgroundColor3 = Palette.Colors.DarkPanelBg
			ChunkyUI.addStroke(rankTag, 1.4, Palette.Colors.OutlineDark)

			-- Mutation / Giant mini badge right under rank chip if present
			local giantInfo = SizeTiers.classify(item.fishId, tonumber(item.weight))
			local mutId = getPrimaryMutationId(item)
			if giantInfo or mutId then
				local badgeText = (if mutId then "★" else "") .. (if giantInfo then "🐋" else "")
				local tagLbl = ChunkyUI.createLabel({
					name = "SpecialTag",
					text = badgeText,
					size = UDim2.fromOffset(28, 16),
					position = UDim2.new(0, 5, 0, 24),
					textColor = if giantInfo then giantInfo.color else Palette.Colors.HarborBrass,
					textSize = 11,
					parent = card,
					zIndex = 30,
					stroke = true,
				})
				tagLbl.BackgroundTransparency = 0.3
				tagLbl.BackgroundColor3 = Palette.Colors.DarkInnerBg
				ChunkyUI.addCorner(tagLbl, UDim.new(0, 5))
			end

			-- Top-right clickable 🔒 Lock toggle button (wired to RareSaleGuard Coach Mark arrow!)
			local lockBtn = ChunkyUI.createGlossyButton({
				name = "LockBtn",
				text = if isLocked then "🔒" else "🔓",
				size = UDim2.fromOffset(26, 24),
				position = UDim2.new(1, -5, 0, 5),
				anchorPoint = Vector2.new(1, 0),
				color = if isLocked then Palette.Colors.HarborBrassDark else Palette.Colors.DarkCardBg,
				textSize = 12,
				cornerRadius = UDim.new(0, 6),
				parent = card,
				zIndex = 31,
				onClick = function()
					if pendingCoachLockUid == item.uid then
						pendingCoachLockUid = nil
						UiArrowTutorial.pointAt(nil)
					end
					Net.get("ToggleFishLock"):FireServer(item.uid)
				end,
			})
			UiArrowTutorial.registerTarget("FishLockBtn_" .. tostring(item.uid), lockBtn, "Left", "LOCK!")
			if pendingCoachLockUid == item.uid then
				if isLocked then
					pendingCoachLockUid = nil
					UiArrowTutorial.pointAt(nil)
				else
					UiArrowTutorial.pointAt("FishLockBtn_" .. tostring(item.uid), "LOCK!")
				end
			end

			-- Center 3D MagicaVoxel Fish Viewport (upscaled non-HUD icon, shows mutations!)
			ChunkyUI.createFishViewport({
				parent = card,
				fishId = item.fishId,
				mutationId = mutId,
				size = UDim2.fromScale(0.95, 0.64),
				position = UDim2.fromScale(0.5, 0.38),
				anchorPoint = Vector2.new(0.5, 0.5),
				silhouette = false,
				zIndex = 29,
				zoomMult = 1.25,
			})

			-- Crisp Flat Pixel Bottom Nameplate Scrim (Fish Name + Rarity & Value)
			local scrim = Instance.new("Frame")
			scrim.Name = "CardScrim"
			scrim.Size = UDim2.new(1, -8, 0, 40)
			scrim.Position = UDim2.new(0, 4, 1, -44)
			scrim.BackgroundColor3 = Palette.Colors.DarkInnerBg
			scrim.BackgroundTransparency = 0.14
			scrim.BorderSizePixel = 0
			scrim.ZIndex = 30
			scrim.Parent = card
			ChunkyUI.addStroke(scrim, 1.4, Palette.Colors.OutlineDark)

			local nameLbl = ChunkyUI.createLabel({
				name = "FishName",
				text = if fish then fish.displayName else tostring(item.fishId),
				size = UDim2.new(1, -6, 0, 20),
				position = UDim2.new(0, 3, 0, 1),
				textColor = Palette.Colors.SailCream,
				textSize = 11,
				parent = scrim,
				zIndex = 31,
				stroke = true,
			})
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local metaLbl = ChunkyUI.createLabel({
				name = "FishMeta",
				text = string.format("%s • %s", tier.displayName, Format.money(item.value or 0)),
				size = UDim2.new(1, -6, 0, 17),
				position = UDim2.new(0, 3, 0, 21),
				textColor = tier.color,
				textSize = 10,
				parent = scrim,
				zIndex = 31,
				stroke = true,
			})
			metaLbl.TextTruncate = Enum.TextTruncate.AtEnd

			card.Activated:Connect(function()
				selectedUid = if selectedUid == item.uid then nil else item.uid
				BagController.refresh(State.get())
			end)
		end

		if not selectedItem then
			selectedUid = nil
		end

		-- Update bottom selection / value summary line
		if selectedItem then
			local selFish = FishConfig.ById[selectedItem.fishId]
			local selName = if selFish then selFish.displayName else tostring(selectedItem.fishId)
			local selMut = formatMutTag(selectedItem)
			totalValueLbl.Text = string.format(
				"Selected: %s%s • %s • %s",
				selMut,
				selName,
				Format.weight(selectedItem.weight or 0),
				Format.money(selectedItem.value or 0)
			)
			totalValueLbl.TextColor3 = Palette.Colors.HarborBrass
			quickLockBtn.Visible = true
			quickLockBtn.Text = if selectedItem.locked then "🔓 Unlock" else "🔒 Lock"
			quickLockBtn.BackgroundColor3 = if selectedItem.locked then Palette.Colors.SlateSilver else Palette.Colors.HeaderGold
		else
			local shownNote = if #filtered ~= #allFish then string.format(" (Showing %d/%d)", #filtered, #allFish) else ""
			totalValueLbl.Text = string.format("Bag Value: %s%s", Format.money(totalValue), shownNote)
			totalValueLbl.TextColor3 = Palette.Colors.Success
			quickLockBtn.Visible = false
		end

		if state.onCoralBay then
			primaryBtn.Text = "SELL ALL (70%)"
			primaryBtn.BackgroundColor3 = if #allFish > 0 then Palette.Colors.HeaderGold else disabledCol
			secondaryBtn.Visible = false
			primaryBtn.Size = UDim2.new(0.68, 0, 0, 40)
		else
			primaryBtn.Text = "STOCK ALL"
			primaryBtn.BackgroundColor3 = if #allFish > 0 then Palette.Colors.Success else disabledCol
			secondaryBtn.Visible = true
			secondaryBtn.Text = if selectedUid then "STOCK SELECTED" else "STOCK TOP"
			secondaryBtn.BackgroundColor3 = if #allFish > 0 then Palette.Colors.DockWood else disabledCol
			primaryBtn.Size = UDim2.new(0.36, 0, 0, 40)
		end

		if recalcFishGrid then
			recalcFishGrid()
		end
	elseif activeTab == "Rods" then
		emptyLbl.Visible = false
		local order = 0
		local money = tonumber(state.money) or 0
		local pearls = tonumber(state.pearls) or 0
		local rodLevels = state.rodLevels or {}

		local eqId = tostring(state.equippedRod or "StarterRod")
		local eqLvl = math.clamp(math.floor(tonumber(rodLevels[eqId]) or 1), 1, RodsConfig.MaxUpgradeLevel)
		local eqStats = RodsConfig.getRodStats(eqId, eqLvl)
		local activeBoost = state.activeLuckBoost
		local potBonus = if type(activeBoost) == "table" and (tonumber(activeBoost.expiresAt) or 0) > os.time()
			then math.max(0, tonumber(activeBoost.bonus) or 0)
			else 0
		order += 1
		local luckBanner = ChunkyUI.createPanel({
			name = "TotalLuckBanner",
			size = UDim2.new(1, -8, 0, 38),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkInnerBg,
			cornerRadius = UDim.new(0, 10),
			strokeColor = if potBonus > 0 then Palette.Colors.Success else Palette.Colors.HeaderSky,
			strokeThickness = 2.0,
			parent = listScroll,
			zIndex = 27,
		})
		luckBanner.LayoutOrder = order
		local potStr = if potBonus > 0 then string.format(" (+%.2f 🧪 Potion!)", potBonus) else ""
		ChunkyUI.createLabel({
			name = "LuckText",
			text = string.format("🍀 Total Luck: x%.2f%s  •  Equip or permanently upgrade owned rods below!", eqStats.luck + potBonus, potStr),
			size = UDim2.new(1, -16, 1, 0),
			position = UDim2.new(0, 8, 0, 0),
			textColor = if potBonus > 0 then Color3.fromRGB(142, 255, 178) else Palette.Colors.SeafoamRim,
			textSize = 12,
			parent = luckBanner,
			zIndex = 28,
			stroke = true,
		})

		local ownedRods = {}
		for _, rod in ipairs(RodsConfig.List) do
			if state.rods and state.rods[rod.id] and matchesSearch(rod.displayName) then
				table.insert(ownedRods, rod)
			end
		end
		table.sort(ownedRods, function(a, b)
			local aEq = (state.equippedRod == a.id)
			local bEq = (state.equippedRod == b.id)
			if aEq ~= bEq then
				return aEq
			end
			return a.order < b.order
		end)

		for _, rod in ipairs(ownedRods) do
			order += 1
			local eq = state.equippedRod == rod.id
			local rLvl = math.clamp(math.floor(tonumber(rodLevels[rod.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			local rStats = RodsConfig.getRodStats(rod.id, rLvl)
			local rChallenge = RodsConfig.getCatchChallenge("Epic", rod.id, rLvl, false)
			local upgCost = RodsConfig.getUpgradeCost(rod.id, rLvl)
			local lvlBadge = if rLvl >= RodsConfig.MaxUpgradeLevel then " ★MAX" else string.format(" Lv.%d", rLvl)

			local row = ChunkyUI.createPanel({
				name = "RodRow_" .. rod.id,
				size = UDim2.new(1, -8, 0, 84),
				position = UDim2.new(0, 0, 0, 0),
				bgColor = Palette.Colors.DarkCardBg,
				cornerRadius = UDim.new(0, 11),
				strokeColor = if eq then Palette.Colors.HarborBrass else Palette.Colors.OutlineDark,
				strokeThickness = if eq then 2.6 else 2.2,
				parent = listScroll,
				zIndex = 27,
			})
			row.LayoutOrder = order

			local titleLbl = ChunkyUI.createLabel({
				name = "Title",
				text = "🎣 " .. rod.displayName .. lvlBadge,
				size = UDim2.new(1, -196, 0, 22),
				position = UDim2.new(0, 12, 0, 6),
				textColor = if rLvl >= RodsConfig.MaxUpgradeLevel then Palette.Colors.HarborBrass else Palette.Colors.SailCream,
				textSize = 15,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
				stroke = true,
			})
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local subTxt: string
			local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))
			local upgLockMsg = if upgCost then Progression.describeLock("RodUpgrade", upgCost.nextLevel, playerLevel) else nil
			local autoLabel = if rChallenge.canAutoTap and rChallenge.autoTapInterval
				then string.format("🤖 Auto %.2fs/tap", rChallenge.autoTapInterval)
				else "Manual Tap"
			if upgCost then
				local nextStats = RodsConfig.getRodStats(rod.id, upgCost.nextLevel)
				local nextChallenge = RodsConfig.getCatchChallenge("Mythic", rod.id, upgCost.nextLevel, false)
				local curMythicCh = RodsConfig.getCatchChallenge("Mythic", rod.id, rLvl, false)
				subTxt = string.format(
					"Luck %.2f→%.2f • Power x%.2f→x%.2f • Mythic Hold %d%%→%d%% • %s%s",
					rStats.luck,
					nextStats.luck,
					curMythicCh.tapPower,
					nextChallenge.tapPower,
					curMythicCh.holdChancePct,
					nextChallenge.holdChancePct,
					autoLabel,
					if upgLockMsg then (" • 🔒 " .. upgLockMsg) else ""
				)
			else
				local curMythicCh = RodsConfig.getCatchChallenge("Mythic", rod.id, rLvl, false)
				subTxt = string.format(
					"Luck x%.2f • Power x%.2f • Mythic Hold %d%% • %s",
					rStats.luck,
					curMythicCh.tapPower,
					curMythicCh.holdChancePct,
					autoLabel
				)
			end
			local subLbl = ChunkyUI.createLabel({
				name = "Sub",
				text = subTxt,
				size = UDim2.new(1, -196, 0, 38),
				position = UDim2.new(0, 12, 0, 29),
				textColor = Palette.Colors.DarkMutedText,
				textSize = 11,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
			})
			subLbl.TextWrapped = true

			ChunkyUI.createGlossyButton({
				name = "EquipHandBtn",
				text = if eq then "IN HAND" else "EQUIP",
				size = UDim2.fromOffset(78, 42),
				position = UDim2.new(1, -106, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				color = if eq then disabledCol else Palette.Colors.HeaderSky,
				textSize = 12,
				parent = row,
				zIndex = 28,
				onClick = if eq then nil else function()
					Net.get("EquipRod"):FireServer(rod.id)
				end,
			})

			if not upgCost then
				ChunkyUI.createGlossyButton({
					name = "UpgradeRodBtn",
					text = "★ MAX",
					size = UDim2.fromOffset(88, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = Palette.Colors.HeaderGold,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = nil,
				})
			elseif upgLockMsg then
				ChunkyUI.createGlossyButton({
					name = "UpgradeRodBtn",
					text = string.format("🔒 LV.%d", upgCost.requiredLevel),
					size = UDim2.fromOffset(88, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = disabledCol,
					textSize = 11,
					parent = row,
					zIndex = 28,
					onClick = function()
						Net.get("BuyItem"):FireServer("RodUpgrade", rod.id)
					end,
				})
			else
				local canAfford = (money >= upgCost.coins) and (pearls >= upgCost.pearls)
				local costTxt = "⚡ " .. Format.money(upgCost.coins) .. (if upgCost.pearls > 0 then ("\n+" .. tostring(upgCost.pearls) .. "🦪") else "")
				ChunkyUI.createGlossyButton({
					name = "UpgradeRodBtn",
					text = costTxt,
					size = UDim2.fromOffset(88, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = if canAfford then Palette.Colors.Success else disabledCol,
					textSize = 11,
					parent = row,
					zIndex = 28,
					onClick = function()
						Net.get("BuyItem"):FireServer("RodUpgrade", rod.id)
					end,
				})
			end
		end
		if #ownedRods == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching rods found."
		end
	elseif activeTab == "Boats" then
		local order = 0
		for _, boat in ipairs(BoatsConfig.List) do
			if state.boats and state.boats[boat.id] and matchesSearch(boat.displayName .. " " .. boat.description) then
				order += 1
				local eq = state.equippedBoat == boat.id
				makeActionRow(
					order,
					"⛵ " .. boat.displayName,
					string.format("+%d Cooler Slots • %s", boat.coolerBonus or 0, boat.description),
					if eq then "DOCKED" else "EQUIP",
					if eq then disabledCol else Palette.Colors.HeaderSky,
					if eq then Palette.Colors.HarborBrass else nil,
					if eq then nil else function()
						Net.get("EquipBoat"):FireServer(boat.id)
					end
				)
			end
		end
		emptyLbl.Visible = (order == 0)
		emptyLbl.Text = if searchQuery ~= ""
			then "No matching boats found."
			else "No boats owned yet!\nVisit the Harbor Shop to buy your first Rowboat."
	elseif activeTab == "Gear" then
		emptyLbl.Visible = false
		local order = 0
		local bagInfo = BagsConfig.ById[state.bag] or BagsConfig.List[1]
		if matchesSearch(bagInfo.displayName .. " bag") then
			order += 1
			makeActionRow(order, "🎒 " .. bagInfo.displayName, string.format("Holds up to %d fish in your bag.", cap), "ACTIVE", disabledCol, nil, nil)
		end

		local sLvl = math.clamp(tonumber(state.customerLevel) or 1, 1, #HarborConfig.Market.customerLevels)
		local stallInfo = HarborConfig.Market.customerLevels[sLvl]
		if matchesSearch("stall market " .. stallInfo.label) then
			order += 1
			makeActionRow(
				order,
				string.format("🏪 Stall Lv.%d: %s", sLvl, stallInfo.label),
				string.format("Stacks %d/%d fish • Customers every %.1fs!", tonumber(state.stockCount) or 0, stallInfo.stockCapacity or 5, stallInfo.interval),
				"LV." .. tostring(sLvl),
				Palette.Colors.HeaderGold,
				nil,
				nil
			)
		end

		local bLvl = math.clamp(tonumber(state.bucketLevel) or 1, 1, #HarborConfig.Bucket.levels)
		local bInfo = HarborConfig.Bucket.levels[bLvl]
		if matchesSearch("bucket " .. bInfo.label) then
			order += 1
			makeActionRow(
				order,
				"🪣 " .. bInfo.label,
				string.format("Stores %d/%d passive fish from Auto Rods & Nets.", tonumber(state.bucketCount) or 0, bInfo.capacity),
				"LV." .. tostring(bLvl),
				Palette.Colors.HeaderSky,
				nil,
				nil
			)
		end

		local ownedNets = {}
		for _, n in ipairs(NetsConfig.List) do
			if state.nets and state.nets[n.id] then
				table.insert(ownedNets, n.displayName)
			end
		end
		if matchesSearch("nets offline " .. table.concat(ownedNets, " ")) then
			order += 1
			makeActionRow(
				order,
				string.format("🕸 Nets & Offline (%dh Cap)", tonumber(state.offlineCapHours) or 2),
				if #ownedNets > 0 then table.concat(ownedNets, ", ") else "No Fishing Nets owned yet — visit Harbor Shop!",
				tostring(#ownedNets) .. " NETS",
				disabledCol,
				nil,
				nil
			)
		end

		local potions = if type(state.potions) == "table" then state.potions else {}
		for _, pDef in ipairs(DailyRewardsConfig.Potions) do
			if matchesSearch(pDef.displayName .. " potion luck") then
				local cnt = math.max(0, math.floor(tonumber(potions[pDef.id]) or 0))
				order += 1
				makeActionRow(
					order,
					string.format("%s %s (x%d)", pDef.icon, pDef.displayName, cnt),
					pDef.description,
					if cnt > 0 then "DRINK" else "NONE",
					if cnt > 0 then pDef.color else disabledCol,
					if cnt > 0 then pDef.color else nil,
					if cnt > 0 then function()
						Net.get("UsePotion"):FireServer(pDef.id)
					end else nil
				)
			end
		end
		if order == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching gear found."
		end
	elseif activeTab == "Titles" then
		emptyLbl.Visible = false
		local order = 0
		local rawTitleId = if type(state.equippedTitle) == "string" and state.equippedTitle ~= "" then state.equippedTitle else nil
		local eqDef = if rawTitleId then TitlesConfig.ById[rawTitleId] else nil

		order += 1
		local banner = ChunkyUI.createPanel({
			name = "EquippedTitleBanner",
			size = UDim2.new(1, -8, 0, 46),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkInnerBg,
			cornerRadius = UDim.new(0, 10),
			strokeColor = if eqDef then eqDef.color else Palette.Colors.PixelBorder,
			strokeThickness = 2.2,
			parent = listScroll,
			zIndex = 27,
		})
		banner.LayoutOrder = order

		local bannerLbl = ChunkyUI.createLabel({
			name = "EqTitleLbl",
			text = if eqDef
				then string.format("Overhead Title: %s %s  ✨", eqDef.icon, eqDef.displayName)
				else "Overhead Title: None — Unlock a prestige title below!",
			size = UDim2.new(1, -16, 1, 0),
			position = UDim2.new(0, 8, 0, 0),
			textColor = if eqDef then Color3.fromRGB(255, 255, 255) else Palette.Colors.DarkMutedText,
			textSize = 15,
			parent = banner,
			zIndex = 28,
			stroke = true,
		})
		if eqDef then
			local bGrad = Instance.new("UIGradient")
			bGrad.Color = TitlesConfig.buildColorSequence(eqDef)
			bGrad.Parent = bannerLbl
		end

		local shownTitles = 0
		for _, def in ipairs(TitlesConfig.List) do
			if matchesSearch(def.displayName .. " " .. def.requirementText) then
				shownTitles += 1
				order += 1
				local unlocked = TitlesConfig.isUnlocked(def.id, state)
				local isEq = (eqDef ~= nil and eqDef.id == def.id)
				local row = ChunkyUI.createPanel({
					name = "TitleRow_" .. def.id,
					size = UDim2.new(1, -8, 0, 74),
					position = UDim2.new(0, 0, 0, 0),
					bgColor = Palette.Colors.DarkCardBg,
					cornerRadius = UDim.new(0, 11),
					strokeColor = if isEq then Palette.Colors.HarborBrass elseif unlocked then def.accentColor else Palette.Colors.OutlineDark,
					strokeThickness = if isEq then 2.6 else 2.0,
					parent = listScroll,
					zIndex = 27,
				})
				row.LayoutOrder = order

				local tLbl = ChunkyUI.createLabel({
					name = "Title",
					text = string.format("%s %s", def.icon, def.displayName),
					size = UDim2.new(1, -132, 0, 26),
					position = UDim2.new(0, 12, 0, 7),
					textColor = if unlocked then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(185, 192, 206),
					textSize = 16,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
					stroke = true,
				})
				tLbl.TextTruncate = Enum.TextTruncate.AtEnd
				-- Render each prestige title's actual overhead gradient right inside the Titles tab preview!
				local rowGrad = Instance.new("UIGradient")
				rowGrad.Color = TitlesConfig.buildColorSequence(def)
				rowGrad.Transparency = NumberSequence.new(if unlocked then 0 else 0.35)
				rowGrad.Parent = tLbl

				local progTxt = TitlesConfig.getProgressText(def.id, state)
				local sLbl = ChunkyUI.createLabel({
					name = "Sub",
					text = if unlocked then (def.requirementText .. "  •  ✨ Floating VFX") else progTxt,
					size = UDim2.new(1, -132, 0, 32),
					position = UDim2.new(0, 12, 0, 35),
					textColor = if unlocked then Color3.fromRGB(168, 236, 186) else Palette.Colors.DarkMutedText,
					textSize = 11,
					xAlign = Enum.TextXAlignment.Left,
					parent = row,
					zIndex = 28,
				})
				sLbl.TextWrapped = true

				local btnTxt = if isEq then "UNEQUIP" elseif unlocked then "EQUIP" else "LOCKED"
				local btnCol = if isEq then Palette.Colors.HeaderGold elseif unlocked then Palette.Colors.Success else disabledCol
				ChunkyUI.createGlossyButton({
					name = "EquipTitleBtn",
					text = btnTxt,
					size = UDim2.fromOffset(104, 42),
					position = UDim2.new(1, -10, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					color = btnCol,
					textSize = 12,
					parent = row,
					zIndex = 28,
					onClick = if isEq then function()
						Net.get("EquipTitle"):FireServer("")
					end elseif unlocked then function()
						Net.get("EquipTitle"):FireServer(def.id)
					end else nil,
				})
			end
		end
		if shownTitles == 0 then
			emptyLbl.Visible = true
			emptyLbl.Text = "No matching titles found."
		end
	end
end

function BagController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Bag",
		title = "Inventory (0/5)",
		headerColor = Palette.Colors.DockWood,
		icon = "🎒",
		searchPlaceholder = "Search items...",
		onSearchChanged = function(txt)
			searchQuery = string.lower(string.gsub(txt, "^%s*(.-)%s*$", "%1"))
			if UIState.isMenuOpen("Bag") then
				BagController.refresh(State.get())
			end
		end,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.84,
		heightScale = 0.85,
		maxWidth = 810,
		maxHeight = 532,
	})

	-- Row 1: Category Tab Bar (Fish | Rods | Boats | Gear | Titles)
	local tabBar = Instance.new("Frame")
	tabBar.Name = "InventoryTabs"
	tabBar.Size = UDim2.new(1, 0, 0, 36)
	tabBar.Position = UDim2.new(0, 0, 0, 0)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 26
	tabBar.Parent = panelHandle.body

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = tabBar

	local tabDefs: { { id: InvTab, label: string, color: Color3 } } = {
		{ id = "Fish", label = "🐟 Fish", color = Palette.Colors.HeaderSky },
		{ id = "Rods", label = "🎣 Rods", color = Palette.Colors.DockWood },
		{ id = "Boats", label = "⛵ Boats", color = Palette.Colors.Success },
		{ id = "Gear", label = "🎒 Gear", color = Palette.Colors.HeaderPurple },
		{ id = "Titles", label = "🏅 Titles", color = Palette.Colors.HeaderGold },
	}
	for i, t in ipairs(tabDefs) do
		local b = ChunkyUI.createGlossyButton({
			name = "InvTab_" .. t.id,
			text = t.label,
			size = UDim2.new(0.2, -5, 0, 34),
			color = t.color,
			textSize = 13,
			cornerRadius = UDim.new(0, 9),
			parent = tabBar,
			zIndex = 27,
			onClick = function()
				activeTab = t.id
				BagController.refresh(State.get())
			end,
		})
		b.LayoutOrder = i
		tabButtons[t.id] = b
	end

	-- Row 2 (Fish Tab Only): Rarity Filter Pills + Sort Cycle + Catch Filter Toggle
	fishControlsRow = Instance.new("Frame")
	fishControlsRow.Name = "FishControlsRow"
	fishControlsRow.Size = UDim2.new(1, 0, 0, 30)
	fishControlsRow.Position = UDim2.new(0, 0, 0, 41)
	fishControlsRow.BackgroundTransparency = 1
	fishControlsRow.ZIndex = 26
	fishControlsRow.Parent = panelHandle.body

	local pillsStrip = Instance.new("Frame")
	pillsStrip.Name = "RarityFilterStrip"
	pillsStrip.Size = UDim2.new(1, -172, 1, 0)
	pillsStrip.Position = UDim2.new(0, 0, 0, 0)
	pillsStrip.BackgroundTransparency = 1
	pillsStrip.ZIndex = 27
	pillsStrip.Parent = fishControlsRow

	local pillLay = Instance.new("UIListLayout")
	pillLay.FillDirection = Enum.FillDirection.Horizontal
	pillLay.Padding = UDim.new(0, 4)
	pillLay.SortOrder = Enum.SortOrder.LayoutOrder
	pillLay.VerticalAlignment = Enum.VerticalAlignment.Center
	pillLay.Parent = pillsStrip

	for idx, rName in ipairs(RARITY_FILTERS) do
		local col = if rName == "All"
			then Palette.Colors.HeaderSky
			else (RarityConfig.Tiers[rName] and RarityConfig.Tiers[rName].color or Palette.Colors.SlateSilver)
		local pill = ChunkyUI.createGlossyButton({
			name = "RarityPill_" .. rName,
			text = rName,
			size = UDim2.new(1 / #RARITY_FILTERS, -4, 0, 26),
			color = col,
			textSize = 11,
			cornerRadius = UDim.new(0, 7),
			parent = pillsStrip,
			zIndex = 28,
			onClick = function()
				activeRarityFilter = rName
				BagController.refresh(State.get())
			end,
		})
		pill.LayoutOrder = idx
		pill.TextTruncate = Enum.TextTruncate.AtEnd
		rarityPillButtons[rName] = pill
	end

	sortCycleBtn = ChunkyUI.createGlossyButton({
		name = "SortCycleBtn",
		text = "⇅ Value",
		size = UDim2.fromOffset(82, 26),
		position = UDim2.new(1, -86, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DarkCardBg,
		textSize = 11,
		parent = fishControlsRow,
		zIndex = 28,
		onClick = function()
			local curIdx = table.find(SORT_CYCLE, activeSortMode) or 1
			activeSortMode = SORT_CYCLE[(curIdx % #SORT_CYCLE) + 1]
			BagController.refresh(State.get())
		end,
	})

	catchFilterToggleBtn = ChunkyUI.createGlossyButton({
		name = "CatchFilterToggleBtn",
		text = "🎯 Filter",
		size = UDim2.fromOffset(80, 26),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DarkCardBg,
		textSize = 11,
		parent = fishControlsRow,
		zIndex = 28,
		onClick = function()
			catchFilterExpanded = not catchFilterExpanded
			BagController.refresh(State.get())
		end,
	})

	-- Collapsible Catch Filter Drawer (slides cleanly above Fish Grid when toggled!)
	catchFilterDrawer = ChunkyUI.createPanel({
		name = "CatchFilterDrawer",
		size = UDim2.new(1, 0, 0, 62),
		position = UDim2.new(0, 0, 0, 75),
		bgColor = Palette.Colors.DarkInnerBg,
		cornerRadius = UDim.new(0, 10),
		strokeColor = Palette.Colors.HarborBrass,
		strokeThickness = 2.0,
		parent = panelHandle.body,
		zIndex = 27,
	})
	catchFilterDrawer.Visible = false

	-- Fish 3D Card Grid Container
	fishGridScroll = Instance.new("ScrollingFrame")
	fishGridScroll.Name = "FishCardGrid"
	ChunkyUI.styleScrollFrame(fishGridScroll)
	fishGridScroll.Size = UDim2.new(1, 0, 1, -152)
	fishGridScroll.Position = UDim2.new(0, 0, 0, 76)
	fishGridScroll.BackgroundColor3 = Palette.Colors.DarkInnerBg
	fishGridScroll.BackgroundTransparency = 0.45
	fishGridScroll.BorderSizePixel = 0
	fishGridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	fishGridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	fishGridScroll.ZIndex = 26
	fishGridScroll.Parent = panelHandle.body
	ChunkyUI.addCorner(fishGridScroll, UDim.new(0, 10))

	local gridPad = Instance.new("UIPadding")
	gridPad.PaddingTop = UDim.new(0, 6)
	gridPad.PaddingBottom = UDim.new(0, 6)
	gridPad.PaddingLeft = UDim.new(0, 6)
	gridPad.PaddingRight = UDim.new(0, 6)
	gridPad.Parent = fishGridScroll

	local fishGridLayout = Instance.new("UIGridLayout")
	fishGridLayout.CellSize = UDim2.fromOffset(124, 140)
	fishGridLayout.CellPadding = UDim2.fromOffset(7, 7)
	fishGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	fishGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	fishGridLayout.Parent = fishGridScroll

	recalcFishGrid = ChunkyUI.bindResponsiveGrid(fishGridScroll, fishGridLayout, {
		minCols = 3,
		maxCols = 5,
		targetCellWidth = 124,
		aspectRatio = 1.14,
		padX = 7,
		padY = 7,
	})

	-- Non-Fish Tabs List Container (Rods / Boats / Gear / Titles)
	listScroll = Instance.new("ScrollingFrame")
	listScroll.Name = "InventoryList"
	ChunkyUI.styleScrollFrame(listScroll)
	listScroll.Size = UDim2.new(1, 0, 1, -44)
	listScroll.Position = UDim2.new(0, 0, 0, 42)
	listScroll.BackgroundTransparency = 1
	listScroll.BorderSizePixel = 0
	listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	listScroll.Visible = false
	listScroll.ZIndex = 26
	listScroll.Parent = panelHandle.body

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 7)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = listScroll

	emptyLbl = ChunkyUI.createLabel({
		name = "EmptyBag",
		text = "Your Fish Bag is empty!",
		size = UDim2.new(1, -24, 0, 72),
		position = UDim2.fromScale(0.5, 0.48),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 14,
		parent = panelHandle.body,
		zIndex = 29,
	})

	-- Fish Action & Selection Footer
	fishFooterHolder = Instance.new("Frame")
	fishFooterHolder.Name = "FishFooter"
	fishFooterHolder.Size = UDim2.new(1, 0, 0, 70)
	fishFooterHolder.Position = UDim2.new(0, 0, 1, -70)
	fishFooterHolder.BackgroundTransparency = 1
	fishFooterHolder.ZIndex = 26
	fishFooterHolder.Parent = panelHandle.body

	local summaryBar = Instance.new("Frame")
	summaryBar.Name = "SummaryBar"
	summaryBar.Size = UDim2.new(1, 0, 0, 24)
	summaryBar.Position = UDim2.new(0, 0, 0, 0)
	summaryBar.BackgroundTransparency = 1
	summaryBar.ZIndex = 27
	summaryBar.Parent = fishFooterHolder

	totalValueLbl = ChunkyUI.createLabel({
		name = "TotalBagValue",
		text = "Bag Value: $0",
		size = UDim2.new(1, -96, 1, 0),
		position = UDim2.new(0, 4, 0, 0),
		textColor = Palette.Colors.Success,
		textSize = 14,
		xAlign = Enum.TextXAlignment.Left,
		parent = summaryBar,
		zIndex = 27,
		stroke = true,
	})
	totalValueLbl.TextTruncate = Enum.TextTruncate.AtEnd

	quickLockBtn = ChunkyUI.createGlossyButton({
		name = "QuickLockBtn",
		text = "🔒 Lock",
		size = UDim2.fromOffset(88, 24),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.HeaderGold,
		textSize = 11,
		cornerRadius = UDim.new(0, 7),
		parent = summaryBar,
		zIndex = 28,
		onClick = function()
			if selectedUid then
				Net.get("ToggleFishLock"):FireServer(selectedUid)
			end
		end,
	})
	quickLockBtn.Visible = false

	local btnRow = Instance.new("Frame")
	btnRow.Size = UDim2.new(1, 0, 0, 42)
	btnRow.Position = UDim2.new(0, 0, 1, -42)
	btnRow.BackgroundTransparency = 1
	btnRow.ZIndex = 26
	btnRow.Parent = fishFooterHolder

	ChunkyUI.createGlossyButton({
		name = "LockRareBtn",
		text = "🔒 Lock Rare+",
		size = UDim2.new(0.28, 0, 0, 40),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.HarborBrassDark,
		textSize = 13,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			Net.get("LockAllRare"):FireServer()
		end,
	})

	primaryBtn = ChunkyUI.createGlossyButton({
		name = "PrimaryBtn",
		text = "STOCK ALL",
		size = UDim2.new(0.36, 0, 0, 40),
		position = UDim2.new(0.30, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.Success,
		textSize = 14,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			if State.get().onCoralBay then
				RareSaleGuard.confirmOrExecute("IslandSell", nil, function()
					Net.get("IslandQuickSell"):FireServer()
				end)
			else
				RareSaleGuard.confirmOrExecute("StockAll", nil, function()
					Net.get("StockAll"):FireServer()
				end)
			end
		end,
	})

	secondaryBtn = ChunkyUI.createGlossyButton({
		name = "SecondaryBtn",
		text = "STOCK TOP",
		size = UDim2.new(0.32, 0, 0, 40),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.DockWood,
		textSize = 13,
		parent = btnRow,
		zIndex = 27,
		onClick = function()
			local uid = selectedUid
			RareSaleGuard.confirmOrExecute("StockOne", uid, function()
				Net.get("StockHeld"):FireServer(uid)
			end)
		end,
	})

	RareSaleGuard.setInventoryCoachOpener(function(fishUid)
		BagController.openToTab("Fish", nil, fishUid)
	end)

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Bag" then
			BagController.refresh(State.get())
		else
			if pendingCoachLockUid then
				pendingCoachLockUid = nil
				UiArrowTutorial.pointAt(nil)
			end
		end
	end)
	State.onChanged(function(st)
		if UIState.isMenuOpen("Bag") then
			BagController.refresh(st)
		end
	end)
end

function BagController.openToTab(tab: InvTab, spotIndex: number?, coachLockUid: string?)
	activeTab = tab
	if spotIndex then
		selectedAutoSpot = math.clamp(spotIndex, 1, HarborConfig.AutoRod.maxSpots)
	end
	if coachLockUid then
		-- Ensure target fish is immediately visible for RareSaleGuard coach mark!
		activeRarityFilter = "All"
		searchQuery = ""
		if panelHandle and panelHandle.searchBox then
			panelHandle.searchBox.Text = ""
		end
	end
	pendingCoachLockUid = coachLockUid
	UIState.openMenu("Bag")
	BagController.refresh(State.get())
end

return BagController
