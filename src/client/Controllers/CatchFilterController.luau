--!strict

-- Dedicated Standalone Auto-Catch Filter GUI (UIState.MenuId = "CatchFilter"):
-- Cleanly separates Player Auto-Fishing tier/weight skipping from the Fish Inventory modal.
-- Includes:
--   • Built-in Auto-Fish ON/OFF toggle + live skipped counter
--   • 1-Tap Rarity Presets (All, Unc+, Rare+, Epic+, Leg+, Mythic, Reset)
--   • 6 Large Tier Keep/Skip cards with live upscaled cash value ranges
--   • Minimum Weight (kg) preset chips + custom numeric box
--   • Opt-In Trophy Protection toggles (Keep Mutated / Keep Giants / Keep New Index — all OFF by default)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RarityConfig = require(Shared.Config.Rarity)
local FishConfig = require(Shared.Config.Fish)
local Format = require(Shared.Util.Format)
local CatchFilter = require(Shared.Util.CatchFilter)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local localPlayer = Players.LocalPlayer

local CatchFilterController = {}

type TierCardRefs = {
	btn: TextButton,
	stroke: UIStroke,
	statusLbl: TextLabel,
	nameLbl: TextLabel,
	rangeLbl: TextLabel,
	rarityColor: Color3,
}

type SafetyRefs = {
	key: string,
	remoteKey: string,
	label: string,
	btn: TextButton,
}

local panel: SidePanel.SidePanelHandle? = nil
local autoFishBtn: TextButton
local statusSummaryLbl: TextLabel
local tierCards: { [string]: TierCardRefs } = {}
local weightBtns: { { kg: number, btn: TextButton } } = {}
local weightBox: TextBox
local safetyRefs: { SafetyRefs } = {}
local footerLbl: TextLabel

-- Precompute each rarity tier's live baseValue range straight from FishConfig!
local tierPriceRangeText: { [string]: string } = {}
do
	local minByTier: { [string]: number } = {}
	local maxByTier: { [string]: number } = {}
	for _, fish in ipairs(FishConfig.List) do
		local r = fish.rarity
		local v = tonumber(fish.baseValue) or 0
		if minByTier[r] == nil or v < minByTier[r] then
			minByTier[r] = v
		end
		if maxByTier[r] == nil or v > maxByTier[r] then
			maxByTier[r] = v
		end
	end
	for _, rId in ipairs(RarityConfig.Order) do
		local lo = minByTier[rId]
		local hi = maxByTier[rId]
		if lo and hi then
			if lo == hi then
				tierPriceRangeText[rId] = Format.money(lo)
			else
				tierPriceRangeText[rId] = string.format("%s–%s", Format.money(lo), Format.money(hi))
			end
		else
			tierPriceRangeText[rId] = ""
		end
	end
end

local function refresh(state: any)
	if not panel then
		return
	end
	local cf = CatchFilter.normalize(if type(state) == "table" then state.catchFilter else nil)
	local autoFishOn = type(state) == "table" and type(state.settings) == "table" and state.settings.autoFish == true
	local skippedCount = tonumber(localPlayer:GetAttribute("_AutoFishSkippedCount")) or 0

	-- 1. Built-in Auto-Fish toggle + summary
	if autoFishOn then
		autoFishBtn.Text = "🤖 Auto-Fish: ON"
		autoFishBtn.BackgroundColor3 = Palette.Colors.Success
	else
		autoFishBtn.Text = "🤖 Auto-Fish: OFF"
		autoFishBtn.BackgroundColor3 = Palette.Colors.DarkCardBg
	end

	local summary = CatchFilter.summarize(cf)
	local isActive = CatchFilter.isActive(cf)
	if isActive then
		if skippedCount > 0 then
			statusSummaryLbl.Text = string.format("🎯 %s  •  %d skipped", summary, skippedCount)
		else
			statusSummaryLbl.Text = string.format("🎯 %s  •  %s", summary, if autoFishOn then "ACTIVE" else "Enable Auto-Fish")
		end
		statusSummaryLbl.TextColor3 = if autoFishOn then Palette.Colors.HarborBrass else Palette.Colors.HeaderSky
	else
		statusSummaryLbl.Text = "All Tiers Kept (tap tiers below to skip)"
		statusSummaryLbl.TextColor3 = Palette.Colors.DarkMutedText
	end

	-- Live species kept count in Wood-and-Brass header badge
	local keptSpecies = 0
	for _, fish in ipairs(FishConfig.List) do
		if cf[fish.rarity] ~= false then
			keptSpecies += 1
		end
	end
	if panel and panel.headerBadgeLabel then
		panel.headerBadgeLabel.Text = string.format("Keeping %d / %d Species", keptSpecies, #FishConfig.List)
	end

	-- 2. Six Rarity Tier Keep/Skip Cards
	for _, rId in ipairs(RarityConfig.Order) do
		local refs = tierCards[rId]
		if refs then
			local kept = (cf[rId] ~= false)
			if kept then
				refs.btn.BackgroundColor3 = Palette.Colors.DarkCardBg
				refs.stroke.Color = refs.rarityColor
				refs.stroke.Thickness = 2.2
				refs.statusLbl.Text = "✓ KEEP"
				refs.statusLbl.TextColor3 = Palette.Colors.Success
				refs.nameLbl.TextColor3 = refs.rarityColor
				refs.rangeLbl.TextColor3 = Palette.Colors.SailCream
			else
				refs.btn.BackgroundColor3 = Palette.Colors.DarkInnerBg
				refs.stroke.Color = Color3.fromRGB(92, 46, 52)
				refs.stroke.Thickness = 1.6
				refs.statusLbl.Text = "× SKIP"
				refs.statusLbl.TextColor3 = Color3.fromRGB(238, 102, 102)
				refs.nameLbl.TextColor3 = Palette.Colors.DarkMutedText
				refs.rangeLbl.TextColor3 = Palette.Colors.DarkMutedText
			end
		end
	end

	-- 3. Min Weight presets + custom TextBox
	local curMinW = cf.minWeight or 0
	for _, wb in ipairs(weightBtns) do
		local activeW = math.abs(curMinW - wb.kg) < 0.05
		wb.btn.BackgroundColor3 = if activeW then Palette.Colors.HeaderSky else Palette.Colors.DarkCardBg
	end
	if not weightBox:IsFocused() then
		weightBox.Text = if curMinW > 0 then tostring(curMinW) else ""
	end

	-- 4. Opt-In Trophy Protection Chips
	for _, sr in ipairs(safetyRefs) do
		local isOn = ((cf :: any)[sr.key] == true)
		sr.btn.Text = string.format("%s: %s", sr.label, if isOn then "ON" else "OFF")
		sr.btn.BackgroundColor3 = if isOn then Palette.Colors.Success else Palette.Colors.DarkCardBg
	end
end

function CatchFilterController.mount(menusGui: ScreenGui)
	local p = SidePanel.create({
		menuId = "CatchFilter",
		title = "AUTO-CATCH FILTER",
		theme = "WoodBrass",
		icon3D = "CatchNet",
		headerBadgeText = string.format("Keeping %d / %d Species", #FishConfig.List, #FishConfig.List),
		layout = "Center",
		maxWidth = 504,
		maxHeight = 384,
		headerColor = Palette.Colors.HarborBrassDark,
		parent = menusGui,
	})
	panel = p

	local body = p.body

	-- Row 1 (Y = 0, H = 34): Built-in Auto-Fish Toggle + Live Filter Summary
	local topRow = Instance.new("Frame")
	topRow.Name = "AutoFishHeaderRow"
	topRow.Size = UDim2.new(1, 0, 0, 34)
	topRow.Position = UDim2.new(0, 0, 0, 0)
	topRow.BackgroundTransparency = 1
	topRow.ZIndex = 26
	topRow.Parent = body

	autoFishBtn = ChunkyUI.createGlossyButton({
		name = "AutoFishToggleBtn",
		text = "🤖 Auto-Fish: OFF",
		size = UDim2.fromOffset(152, 30),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.DarkCardBg,
		textSize = 12,
		cornerRadius = UDim.new(0, 7),
		parent = topRow,
		zIndex = 27,
		onClick = function()
			local st = State.get()
			local curOn = type(st.settings) == "table" and st.settings.autoFish == true
			local nextOn = not curOn
			EffectsController.playSound(if nextOn then "ToggleOn" else "ToggleOff")
			Net.get("UpdateSettings"):FireServer({ autoFish = nextOn })
		end,
	})

	statusSummaryLbl = ChunkyUI.createLabel({
		name = "FilterSummary",
		text = "All Tiers Kept",
		size = UDim2.new(1, -162, 1, 0),
		position = UDim2.new(0, 160, 0, 0),
		textColor = Palette.Colors.HarborBrass,
		textSize = 12,
		xAlign = Enum.TextXAlignment.Right,
		parent = topRow,
		zIndex = 27,
		stroke = true,
	})
	statusSummaryLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- Row 2 (Y = 39, H = 26): 1-Tap Quick Presets
	local presetRow = Instance.new("Frame")
	presetRow.Name = "PresetRow"
	presetRow.Size = UDim2.new(1, 0, 0, 26)
	presetRow.Position = UDim2.new(0, 0, 0, 39)
	presetRow.BackgroundTransparency = 1
	presetRow.ZIndex = 26
	presetRow.Parent = body

	local preLay = Instance.new("UIListLayout")
	preLay.FillDirection = Enum.FillDirection.Horizontal
	preLay.Padding = UDim.new(0, 5)
	preLay.SortOrder = Enum.SortOrder.LayoutOrder
	preLay.VerticalAlignment = Enum.VerticalAlignment.Center
	preLay.Parent = presetRow

	local presets = {
		{ id = "All", label = "All", col = Palette.Colors.HeaderSky },
		{ id = "Uncommon+", label = "Unc+", col = RarityConfig.Tiers.Uncommon.color },
		{ id = "Rare+", label = "Rare+", col = RarityConfig.Tiers.Rare.color },
		{ id = "Epic+", label = "Epic+", col = RarityConfig.Tiers.Epic.color },
		{ id = "Leg+", label = "Leg+", col = RarityConfig.Tiers.Legendary.color },
		{ id = "Mythic", label = "Mythic", col = RarityConfig.Tiers.Mythic.color },
		{ id = "Reset", label = "Reset", col = Palette.Colors.DarkCardBg },
	}
	for idx, pre in ipairs(presets) do
		local pb = ChunkyUI.createGlossyButton({
			name = "Preset_" .. pre.id,
			text = pre.label,
			size = UDim2.new(1 / #presets, -5, 0, 24),
			color = pre.col,
			textSize = 11,
			cornerRadius = UDim.new(0, 6),
			parent = presetRow,
			zIndex = 27,
			onClick = function()
				EffectsController.playSound("TabSwitch")
				Net.get("UpdateCatchFilter"):FireServer("Preset", pre.id)
			end,
		})
		pb.LayoutOrder = idx
	end

	-- Row 3 (Y = 72, H = 128): 6 Large Rarity Tier Keep/Skip Cards (3×2 Grid) with Upscaled Cash Ranges!
	local tierGrid = Instance.new("Frame")
	tierGrid.Name = "TierCardsGrid"
	tierGrid.Size = UDim2.new(1, 0, 0, 128)
	tierGrid.Position = UDim2.new(0, 0, 0, 72)
	tierGrid.BackgroundTransparency = 1
	tierGrid.ZIndex = 26
	tierGrid.Parent = body

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.3333, -6, 0, 58)
	gridLayout.CellPadding = UDim2.fromOffset(7, 8)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.Parent = tierGrid

	for idx, rId in ipairs(RarityConfig.Order) do
		local rTier = RarityConfig.Tiers[rId]
		local rCol = if rTier then rTier.color else Palette.Colors.SlateSilver

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "TierCard_" .. rId
		cardBtn.BackgroundColor3 = Palette.HarborModal.CardBg
		cardBtn.BorderSizePixel = 0
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = false
		cardBtn.LayoutOrder = idx
		cardBtn.ZIndex = 27
		cardBtn.Parent = tierGrid

		local st = ChunkyUI.applyPixelChrome(cardBtn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.CardBg,
			borderColor = rCol,
			topInnerHighlight = true,
		})

		local nameLbl = ChunkyUI.createLabel({
			name = "TierName",
			text = rId,
			size = UDim2.new(0.58, -4, 0, 22),
			position = UDim2.new(0, 8, 0, 6),
			textColor = rCol,
			textSize = 13,
			font = Palette.Fonts.Heading,
			xAlign = Enum.TextXAlignment.Left,
			parent = cardBtn,
			zIndex = 28,
			stroke = true,
		})
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local statusLbl = ChunkyUI.createLabel({
			name = "Status",
			text = "✓ KEEP",
			size = UDim2.new(0.42, -6, 0, 20),
			position = UDim2.new(1, -8, 0, 7),
			anchorPoint = Vector2.new(1, 0),
			textColor = Palette.Colors.Success,
			textSize = 11,
			font = Palette.Fonts.Heading,
			xAlign = Enum.TextXAlignment.Right,
			parent = cardBtn,
			zIndex = 28,
			stroke = true,
		})

		local rangeLbl = ChunkyUI.createLabel({
			name = "ValueRange",
			text = tierPriceRangeText[rId] or "",
			size = UDim2.new(1, -16, 0, 18),
			position = UDim2.new(0, 8, 1, -22),
			textColor = Palette.Colors.SailCream,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = cardBtn,
			zIndex = 28,
		})

		cardBtn.Activated:Connect(function()
			local curCF = CatchFilter.normalize(State.get().catchFilter)
			local nextKeep = not (curCF[rId] ~= false)
			EffectsController.playSound(if nextKeep then "ToggleOn" else "ToggleOff")
			Net.get("UpdateCatchFilter"):FireServer(rId, nextKeep)
		end)

		tierCards[rId] = {
			btn = cardBtn,
			stroke = st,
			statusLbl = statusLbl,
			nameLbl = nameLbl,
			rangeLbl = rangeLbl,
			rarityColor = rCol,
		}
	end

	-- Row 4 (Y = 207, H = 28): Minimum Weight (kg) Filter Bar
	local weightRow = Instance.new("Frame")
	weightRow.Name = "MinWeightRow"
	weightRow.Size = UDim2.new(1, 0, 0, 28)
	weightRow.Position = UDim2.new(0, 0, 0, 207)
	weightRow.BackgroundTransparency = 1
	weightRow.ZIndex = 26
	weightRow.Parent = body

	local wLay = Instance.new("UIListLayout")
	wLay.FillDirection = Enum.FillDirection.Horizontal
	wLay.Padding = UDim.new(0, 4)
	wLay.SortOrder = Enum.SortOrder.LayoutOrder
	wLay.VerticalAlignment = Enum.VerticalAlignment.Center
	wLay.Parent = weightRow

	local wLbl = ChunkyUI.createLabel({
		name = "WeightLabel",
		text = "⚖ Min:",
		size = UDim2.fromOffset(50, 24),
		textColor = Palette.Colors.SailCream,
		textSize = 11,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = weightRow,
		zIndex = 27,
		stroke = true,
	})
	wLbl.LayoutOrder = 0

	table.clear(weightBtns)
	for idx, kg in ipairs(CatchFilter.WEIGHT_PRESETS) do
		local wb = ChunkyUI.createGlossyButton({
			name = "WeightPreset_" .. tostring(kg),
			text = if kg == 0 then "Off" else (tostring(kg) .. "kg"),
			size = UDim2.fromOffset(if kg >= 100 then 44 else 38, 24),
			color = Palette.Colors.DarkCardBg,
			textSize = 10,
			cornerRadius = UDim.new(0, 6),
			parent = weightRow,
			zIndex = 27,
			onClick = function()
				EffectsController.playSound("TabSwitch")
				Net.get("UpdateCatchFilter"):FireServer("MinWeight", kg)
			end,
		})
		wb.LayoutOrder = idx
		table.insert(weightBtns, { kg = kg, btn = wb })
	end

	weightBox = Instance.new("TextBox")
	weightBox.Name = "CustomMinWeightBox"
	weightBox.Size = UDim2.fromOffset(64, 24)
	weightBox.BackgroundColor3 = Palette.Colors.DarkInnerBg
	weightBox.BorderSizePixel = 0
	weightBox.PlaceholderText = "Custom"
	weightBox.PlaceholderColor3 = Palette.Colors.DarkMutedText
	weightBox.Text = ""
	weightBox.TextColor3 = Palette.Colors.SailCream
	weightBox.FontFace = Palette.Fonts.Body
	weightBox.TextSize = 11
	weightBox.ClearTextOnFocus = false
	weightBox.LayoutOrder = 20
	weightBox.ZIndex = 27
	weightBox.Parent = weightRow
	ChunkyUI.addCorner(weightBox, UDim.new(0, 6))
	ChunkyUI.addStroke(weightBox, 1.5, Palette.Colors.OutlineDark)
	weightBox.FocusLost:Connect(function()
		local val = CatchFilter.sanitizeMinWeight(weightBox.Text)
		Net.get("UpdateCatchFilter"):FireServer("MinWeight", val)
	end)

	-- Row 5 (Y = 242, H = 30): Opt-In Trophy Protections (All default OFF for strict tier skipping!)
	local safetyRow = Instance.new("Frame")
	safetyRow.Name = "SafetyKeepRow"
	safetyRow.Size = UDim2.new(1, 0, 0, 30)
	safetyRow.Position = UDim2.new(0, 0, 0, 242)
	safetyRow.BackgroundTransparency = 1
	safetyRow.ZIndex = 26
	safetyRow.Parent = body

	local sLay = Instance.new("UIListLayout")
	sLay.FillDirection = Enum.FillDirection.Horizontal
	sLay.Padding = UDim.new(0, 6)
	sLay.SortOrder = Enum.SortOrder.LayoutOrder
	sLay.VerticalAlignment = Enum.VerticalAlignment.Center
	sLay.Parent = safetyRow

	local safetySpecs = {
		{ key = "keepMutated", remoteKey = "KeepMutated", label = "✨ Mutated" },
		{ key = "keepGiants", remoteKey = "KeepGiants", label = "🐋 Giants" },
		{ key = "keepNewIndex", remoteKey = "KeepNewIndex", label = "📖 New Index" },
		{ key = "keepBounty", remoteKey = "KeepBounty", label = "🎯 Bounty" },
	}
	table.clear(safetyRefs)
	for idx, sp in ipairs(safetySpecs) do
		local sb = ChunkyUI.createGlossyButton({
			name = "Safety_" .. sp.remoteKey,
			text = sp.label .. ": OFF",
			size = UDim2.new(1 / #safetySpecs, -5, 0, 26),
			color = Palette.Colors.DarkCardBg,
			textSize = 11,
			cornerRadius = UDim.new(0, 6),
			parent = safetyRow,
			zIndex = 27,
			onClick = function()
				local curCF = CatchFilter.normalize(State.get().catchFilter)
				local nextVal = not ((curCF :: any)[sp.key] == true)
				EffectsController.playSound(if nextVal then "ToggleOn" else "ToggleOff")
				Net.get("UpdateCatchFilter"):FireServer(sp.remoteKey, nextVal)
			end,
		})
		sb.LayoutOrder = idx
		table.insert(safetyRefs, {
			key = sp.key,
			remoteKey = sp.remoteKey,
			label = sp.label,
			btn = sb,
		})
	end

	-- Row 6 (Y = 278, H = 26): Clear Scope Info Footer
	footerLbl = ChunkyUI.createLabel({
		name = "FilterScopeFooter",
		text = "Applies strictly to Character Auto-Fishing • Manual casts & Auto-Rods are never filtered.",
		size = UDim2.new(1, 0, 0, 24),
		position = UDim2.new(0, 0, 0, 278),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 10,
		xAlign = Enum.TextXAlignment.Center,
		parent = body,
		zIndex = 27,
	})
	footerLbl.TextWrapped = true

	State.onChanged(function(st)
		if UIState.isMenuOpen("CatchFilter") then
			refresh(st)
		end
	end)
	UIState.onChanged(function(snap)
		if snap.activeMenu == "CatchFilter" then
			refresh(State.get())
		end
	end)
	localPlayer:GetAttributeChangedSignal("_AutoFishSkippedCount"):Connect(function()
		if UIState.isMenuOpen("CatchFilter") then
			refresh(State.get())
		end
	end)
end

return CatchFilterController
