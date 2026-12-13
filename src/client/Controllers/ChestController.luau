--!strict

-- Harbor Storage Chest Management Modal (Wood-and-Brass 0px Stepped-Pixel Chrome):
-- • Opened via [E] / TAP at your plot's Storage Chest Pad (rear-west patio, clear of Lv.1..10 stalls).
-- • Lv.0 Unowned State: Buy Wooden Harbor Chest ($2,500, Lv.4) + clear Ghost Courier Boat unlock preview.
-- • Lv.1..4 Owned State:
--     - Hero Vault Card with live 3D Chest preview, segmented pixel capacity bar, Tier upgrade button & Ghost Courier status pill
--     - Quick Actions: ⚡ Auto-Stall toggle, 📤 Fill Bag, 🏪 Stock Stall Directly from Chest, 📥 Store Bag (Unlocked)
--     - Integrated In-Chest vs Put-From-Bag tabs with rarity-tinted glowing 3D fish rows sorted by value & pagination bar

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local BoatsConfig = require(Shared.Config.Boats)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local SizeTiers = require(Shared.Config.SizeTiers)
local Progression = require(Shared.Config.Progression)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local ChestController = {}

local activeTab: "InChest" | "FromBag" = "InChest"
local CHEST_PAGE_SIZE = 40
local currentPage = 1
local pageBar: Frame
local pagePrevBtn: TextButton
local pageNextBtn: TextButton
local pageInfoLbl: TextLabel

local heroCard: Frame
local chestHeroVp: ViewportFrame
local lastHeroChestLvl = -1
local chestTitleLbl: TextLabel
local chestTierPill: TextLabel
local courierStatusPill: TextLabel
local capFill: Frame
local capFillText: TextLabel
local nextTierLbl: TextLabel
local upgradeBtn: TextButton

local actionStrip: Frame
local storeAllBtn: TextButton
local stockStallBtn: TextButton
local fillBagBtn: TextButton
local autoChestToggleBtn: TextButton

local tabRow: Frame
local tabInChestBtn: TextButton
local tabFromBagBtn: TextButton
local scroll: ScrollingFrame

type ChestRowEntry = {
	uid: string,
	fishKey: string,
	row: Frame,
	statsLbl: TextLabel,
	actionBtn: TextButton,
	vp: ViewportFrame,
	onClick: () -> (),
}

local rowCache: { [string]: ChestRowEntry } = {}
local emptyCard: Frame? = nil
local emptyLbl: TextLabel? = nil
local lastSignature = ""

local function clearViewportChildren(vp: ViewportFrame?)
	if not vp then
		return
	end
	for _, ch in ipairs(vp:GetChildren()) do
		if ch:IsA("WorldModel") or ch:IsA("Model") or ch:IsA("Camera") then
			ch:Destroy()
		end
	end
end

local function hasRainbowMutation(fish: any): boolean
	if fish.mutation == "Rainbow" then
		return true
	end
	if type(fish.mutations) == "table" then
		for _, m in ipairs(fish.mutations) do
			if m == "Rainbow" then
				return true
			end
		end
	end
	return false
end

local function getPrimaryMutationId(fish: any): string?
	if type(fish.mutations) == "table" and type(fish.mutations[1]) == "string" and fish.mutations[1] ~= "" then
		return fish.mutations[1]
	elseif type(fish.mutation) == "string" and fish.mutation ~= "" then
		return fish.mutation
	end
	return nil
end

local function formatMutationNames(fish: any): string
	local names: { string } = {}
	if type(fish.mutations) == "table" and #fish.mutations > 0 then
		for _, m in ipairs(fish.mutations) do
			local info = MutationsConfig.ById[m]
			if info then
				table.insert(names, info.displayName)
			end
		end
	elseif type(fish.mutation) == "string" and MutationsConfig.ById[fish.mutation] then
		table.insert(names, MutationsConfig.ById[fish.mutation].displayName)
	end
	return table.concat(names, " + ")
end

local function makeFishVisualKey(fish: any): string
	local mStr = if type(fish.mutations) == "table" and #fish.mutations > 0
		then table.concat(fish.mutations, "+")
		else tostring(fish.mutation or "")
	return string.format(
		"%s|%s|%s|%.2f|%d",
		tostring(fish.fishId or ""),
		tostring(fish.rarity or ""),
		mStr,
		tonumber(fish.weight) or 0,
		tonumber(fish.value) or 0
	)
end

local function formatFishStats(fish: any): string
	local giantTier = SizeTiers.classify(fish.fishId, tonumber(fish.weight))
	return string.format(
		"%s⚖ %s  •  Worth %s%s",
		if giantTier then (string.upper(giantTier.displayName) .. " • ") else "",
		Format.weight(fish.weight or 1),
		Format.money(fish.value or 1),
		if fish.locked then "  •  🔒 Locked" else ""
	)
end

local function styleFolderTab(btn: TextButton, isActive: boolean, activeCol: Color3)
	local M = Palette.HarborModal
	local bg = if isActive then activeCol else M.CardDark
	local border = if isActive then M.BrassLight else M.CardBorder
	btn.BackgroundColor3 = bg
	btn.TextColor3 = if isActive then Color3.fromRGB(255, 252, 240) else M.MutedSlate
	btn.ZIndex = if isActive then 28 else 27
	local st = btn:FindFirstChildOfClass("UIStroke")
	if st then
		st.Color = border
	end
end

local function ensureEmptyCard()
	if emptyCard then
		return
	end
	local M = Palette.HarborModal
	local card = Instance.new("Frame")
	card.Name = "ChestEmptyCard"
	card.Size = UDim2.new(1, -8, 0, 122)
	card.BackgroundColor3 = M.CardDark
	card.BorderSizePixel = 0
	card.LayoutOrder = 9999
	card.Visible = false
	card.ZIndex = 27
	card.Parent = scroll
	ChunkyUI.applyPixelChrome(card, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.2,
	})
	ChunkyUI.addMiniBrassCorners(card, 30)

	local lbl = ChunkyUI.createLabel({
		name = "EmptyText",
		text = "",
		size = UDim2.new(1, -28, 1, -16),
		position = UDim2.new(0, 14, 0, 8),
		textColor = Color3.fromRGB(218, 232, 248),
		textSize = 14,
		font = Palette.Fonts.Body,
		parent = card,
		zIndex = 28,
	})
	lbl.TextWrapped = true
	emptyCard = card
	emptyLbl = lbl
end

local function createFishRow(uid: string, fish: any, isInChest: boolean): ChestRowEntry
	local M = Palette.HarborModal
	local fInfo = FishConfig.ById[fish.fishId]
	local rarity = tostring(fish.rarity or (if fInfo then fInfo.rarity else "Common"))
	local tier = RarityConfig.Tiers[rarity] or RarityConfig.Tiers.Common
	local mutName = formatMutationNames(fish)
	local primaryMut = getPrimaryMutationId(fish)
	local dispName = if fInfo then fInfo.displayName else tostring(fish.fishId)
	local titleStr = if mutName ~= "" then string.format("[%s] %s", mutName, dispName) else dispName

	local row = Instance.new("Frame")
	row.Name = "ChestRow_" .. uid
	row.Size = UDim2.new(1, -8, 0, 68)
	row.BackgroundColor3 = M.CardDark
	row.BorderSizePixel = 0
	row.ZIndex = 27
	row.Parent = scroll
	ChunkyUI.applyPixelChrome(row, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = tier.color,
		borderTransparency = 0.16,
	})

	-- Subtle horizontal rarity glow tint behind thumbnail & name
	local glowOverlay = Instance.new("Frame")
	glowOverlay.Name = "RarityGlowTint"
	glowOverlay.Size = UDim2.new(1, -4, 1, -4)
	glowOverlay.Position = UDim2.fromOffset(2, 2)
	glowOverlay.BackgroundColor3 = tier.color
	glowOverlay.BackgroundTransparency = 0.35
	glowOverlay.BorderSizePixel = 0
	glowOverlay.ZIndex = 27
	glowOverlay.Parent = row
	local glowGrad = Instance.new("UIGradient")
	glowGrad.Rotation = 0
	glowGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.88),
		NumberSequenceKeypoint.new(1, 0.96),
	})
	glowGrad.Parent = glowOverlay

	local vp = ChunkyUI.createFishViewport({
		name = "Thumb",
		fishId = fish.fishId,
		mutationId = primaryMut,
		size = UDim2.fromOffset(56, 56),
		position = UDim2.new(0, 10, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		parent = row,
		zIndex = 28,
		bgTransparency = 1,
	})

	local nameLbl = ChunkyUI.createLabel({
		name = "Name",
		text = titleStr,
		size = UDim2.new(1, -196, 0, 26),
		position = UDim2.new(0, 74, 0, 9),
		textColor = tier.color,
		textSize = 16,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
		stroke = true,
	})
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	if hasRainbowMutation(fish) then
		ChunkyUI.applyMutationGradient(nameLbl, "Rainbow")
	end

	local statsLbl = ChunkyUI.createLabel({
		name = "Stats",
		text = formatFishStats(fish),
		size = UDim2.new(1, -196, 0, 22),
		position = UDim2.new(0, 74, 0, 36),
		textColor = Color3.fromRGB(204, 218, 236),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	statsLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local entry: ChestRowEntry
	local actionBtn = ChunkyUI.createActionButton({
		name = "ActionBtn",
		text = if isInChest then "📤 TAKE" else "📥 STORE",
		variant = if isInChest then "Secondary" else "Primary",
		size = UDim2.fromOffset(102, 38),
		position = UDim2.new(1, -10, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textSize = 13,
		parent = row,
		zIndex = 29,
		onClick = function()
			if entry and entry.onClick then
				entry.onClick()
			end
		end,
	})

	entry = {
		uid = uid,
		fishKey = makeFishVisualKey(fish),
		row = row,
		statsLbl = statsLbl,
		actionBtn = actionBtn,
		vp = vp,
		onClick = function()
			if isInChest then
				Net.get("ChestWithdraw"):FireServer(uid)
			else
				Net.get("ChestDeposit"):FireServer(uid)
			end
		end,
	}
	return entry
end

local function computeSignature(state: any): string
	local chestLvl = math.floor(tonumber(state.chestLevel) or 0)
	local chestList = if type(state.chestContents) == "table" then state.chestContents else {}
	local bagList = if type(state.bagContents) == "table" then state.bagContents else {}
	local parts: { string } = {
		activeTab,
		tostring(currentPage),
		tostring(chestLvl),
		tostring(state.chestCapacity or 0),
		tostring(state.money or 0),
		tostring(state.pearls or 0),
		tostring(state.level or 1),
		tostring(state.equippedBoat or ""),
		tostring(state.stockCount or 0),
		tostring(state.stockCapacity or 6),
		tostring(type(state.settings) == "table" and state.settings.autoStockChest == true),
		"CH",
	}
	for _, f in ipairs(chestList) do
		if type(f) == "table" and type(f.uid) == "string" then
			table.insert(parts, f.uid .. (if f.locked then ":L" else ""))
		end
	end
	table.insert(parts, "BG")
	for _, f in ipairs(bagList) do
		if type(f) == "table" and type(f.uid) == "string" then
			table.insert(parts, f.uid .. (if f.locked then ":L" else ""))
		end
	end
	return table.concat(parts, ";")
end

local function refreshChestUI(state: any, force: boolean?)
	if not heroCard then
		return
	end
	local sig = computeSignature(state)
	if not force and sig == lastSignature then
		return
	end
	lastSignature = sig

	local M = Palette.HarborModal
	local chestLvl = math.clamp(math.floor(tonumber(state.chestLevel) or 0), 0, #HarborConfig.Chest.levels)
	local chestList = if type(state.chestContents) == "table" then state.chestContents else {}
	local bagList = if type(state.bagContents) == "table" then state.bagContents else {}
	local cap = tonumber(state.chestCapacity) or 0
	local count = #chestList
	local money = tonumber(state.money) or 0
	local pearls = tonumber(state.pearls) or 0
	local playerLvl = math.max(1, math.floor(tonumber(state.level) or 1))
	local eqBoat = state.equippedBoat
	local boatInfo = if type(eqBoat) == "string" then BoatsConfig.ById[eqBoat] else nil
	local hasCourierBoat = boatInfo ~= nil and (boatInfo.order or 0) >= (HarborConfig.Chest.minCourierBoatOrder or 3)
	local courierUnlocked = (chestLvl >= 1) and hasCourierBoat

	-- Update 3D Chest Preview when tier changes
	local previewTier = math.max(1, chestLvl)
	if previewTier ~= lastHeroChestLvl then
		lastHeroChestLvl = previewTier
		local chestModel, chestDir, chestDist = ShopPreviewBuilder.build({ kind = "Chest", id = tostring(previewTier) })
		ChunkyUI.setViewportModel(chestHeroVp, chestModel, chestDir, chestDist)
	end

	local function sizePillToText(pill: TextLabel, txt: string, minW: number, maxW: number)
		pill.Text = txt
		local params = Instance.new("GetTextBoundsParams")
		params.Text = txt
		params.Font = Palette.Fonts.Body
		params.Size = 11
		params.Width = 400
		local ok, bounds = pcall(function()
			return TextService:GetTextBoundsAsync(params)
		end)
		local w = if ok and bounds then math.clamp(math.ceil(bounds.X) + 18, minW, maxW) else math.clamp(#txt * 7 + 16, minW, maxW)
		pill.Size = UDim2.fromOffset(w, 22)
	end

	-- 1. Hero Header & Upgrade Strip
	if chestLvl == 0 then
		chestTitleLbl.Text = "Storage Chest Pad (Unowned)"
		sizePillToText(chestTierPill, "UNOWNED", 68, 100)
		chestTierPill.BackgroundColor3 = Color3.fromRGB(68, 78, 96)
		capFill.Size = UDim2.fromScale(0, 1)
		capFillText.Text = "Buy your Storage Chest to hold 40 → 450 extra fish on your plot!"
	else
		local curTier = HarborConfig.Chest.levels[chestLvl]
		chestTitleLbl.Text = if curTier then curTier.label else "Storage Chest"
		sizePillToText(chestTierPill, "LV. " .. tostring(chestLvl), 52, 86)
		chestTierPill.BackgroundColor3 = if chestLvl >= 4 then Palette.Colors.HeaderSky elseif chestLvl == 3 then Palette.Colors.HeaderGold else M.BrassGold
		local fillFrac = if cap > 0 then math.clamp(count / cap, 0, 1) else 0
		TweenService:Create(capFill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(fillFrac, 1),
		}):Play()
		capFill.BackgroundColor3 = if fillFrac >= 0.92 then Palette.Colors.DangerAlert elseif fillFrac >= 0.65 then Palette.Colors.HeaderGold else Palette.Colors.Success
		capFillText.Text = string.format("%d / %d Stored  •  Stock Stall directly anytime!", count, cap)
	end

	if courierUnlocked then
		sizePillToText(courierStatusPill, "👻 Ghost Courier READY", 140, 210)
		courierStatusPill.TextColor3 = Color3.fromRGB(168, 250, 255)
		courierStatusPill.BackgroundColor3 = Color3.fromRGB(20, 62, 78)
		local st = courierStatusPill:FindFirstChildOfClass("UIStroke")
		if st then st.Color = Palette.Colors.HeaderSky end
	elseif chestLvl < 1 then
		sizePillToText(courierStatusPill, "👻 Courier: Chest + Boat Lv.3+", 160, 224)
		courierStatusPill.TextColor3 = Color3.fromRGB(224, 214, 178)
		courierStatusPill.BackgroundColor3 = Color3.fromRGB(48, 42, 30)
		local st = courierStatusPill:FindFirstChildOfClass("UIStroke")
		if st then st.Color = M.BrassDark end
	else
		sizePillToText(courierStatusPill, "🔒 Courier Needs Boat Lv.3+", 156, 220)
		courierStatusPill.TextColor3 = Color3.fromRGB(255, 212, 148)
		courierStatusPill.BackgroundColor3 = Color3.fromRGB(56, 38, 28)
		local st = courierStatusPill:FindFirstChildOfClass("UIStroke")
		if st then st.Color = Palette.Colors.HeaderGold end
	end

	local nextTier = HarborConfig.Chest.levels[chestLvl + 1]
	if nextTier then
		local reqLvl = Progression.getRequiredLevel("ChestUpgrade", nextTier.level)
		local lvlOk = playerLvl >= reqLvl
		local needCoins = nextTier.price or 0
		local needPearls = nextTier.pearlCost or 0
		local canAfford = lvlOk and money >= needCoins and pearls >= needPearls
		local costStr = if needPearls > 0
			then string.format("%s + %d Pearls", Format.money(needCoins), needPearls)
			else Format.money(needCoins)
		local verb = if chestLvl == 0 then "Unlock" else "Next:"
		nextTierLbl.Text = string.format(
			"%s %s (%d cap)%s",
			verb,
			nextTier.label,
			nextTier.capacity,
			if not lvlOk then string.format(" • Needs Lv.%d", reqLvl) else ""
		)
		nextTierLbl.TextColor3 = Color3.fromRGB(234, 240, 252)
		upgradeBtn.Visible = true
		local upgLabel = if not lvlOk
			then string.format("🔒 LV.%d", reqLvl)
			elseif chestLvl == 0 then ("BUY " .. costStr)
			else ("UPGRADE " .. costStr)
		ChunkyUI.setActionButtonVariant(upgradeBtn, if canAfford then "Primary" else "Muted", upgLabel)
	else
		nextTierLbl.Text = "★ MAX TIER — Abyssal Relic Vault (450 fish capacity)!"
		nextTierLbl.TextColor3 = M.BrassLight
		upgradeBtn.Visible = false
	end

	-- 2. Quick Actions & Tabs visibility (hide management actions while Lv.0 unowned)
	local owned = chestLvl >= 1
	actionStrip.Visible = owned
	tabRow.Visible = owned

	if owned then
		local unlockedInBag = 0
		for _, f in ipairs(bagList) do
			if type(f) == "table" and f.locked ~= true then
				unlockedInBag += 1
			end
		end
		local unlockedInChest = 0
		for _, f in ipairs(chestList) do
			if type(f) == "table" and f.locked ~= true then
				unlockedInChest += 1
			end
		end
		local stockCount = tonumber(state.stockCount) or 0
		local stockCap = math.max(1, tonumber(state.stockCapacity) or 6)
		local stallFree = math.max(0, stockCap - stockCount)

		local autoChestOn = type(state.settings) == "table" and state.settings.autoStockChest == true
		ChunkyUI.setActionButtonVariant(
			autoChestToggleBtn,
			if autoChestOn then "Primary" else "Muted",
			if autoChestOn then "⚡ AUTO-STALL: ON" else "⚡ AUTO-STALL: OFF"
		)
		ChunkyUI.setActionButtonVariant(
			fillBagBtn,
			if count > 0 then "Secondary" else "Muted",
			"📤 FILL BAG"
		)
		ChunkyUI.setActionButtonVariant(
			stockStallBtn,
			if unlockedInChest > 0 and stallFree > 0 then "Gold" else "Muted",
			if stallFree <= 0 then "🏪 STALL FULL" else string.format("🏪 STOCK STALL (%d)", math.min(unlockedInChest, stallFree))
		)
		ChunkyUI.setActionButtonVariant(
			storeAllBtn,
			if unlockedInBag > 0 and count < cap then "Primary" else "Muted",
			string.format("📥 STORE BAG (%d)", unlockedInBag)
		)

		tabInChestBtn.Text = string.format("📦 IN CHEST (%d)", count)
		styleFolderTab(tabInChestBtn, activeTab == "InChest", Color3.fromRGB(224, 168, 48))

		tabFromBagBtn.Text = string.format("🎒 PUT FROM BAG (%d)", #bagList)
		styleFolderTab(tabFromBagBtn, activeTab == "FromBag", Palette.Colors.Success)
	end

	-- 3. Rebuild / Diff Scrolling Fish List
	ensureEmptyCard()
	local keepUids: { [string]: boolean } = {}

	if not owned then
		pageBar.Visible = false
		scroll.Size = UDim2.new(1, 0, 1, -142)
		scroll.Position = UDim2.new(0, 0, 0, 140)
		for uid, entry in pairs(rowCache) do
			if entry.row.Parent then
				entry.row:Destroy()
			end
			rowCache[uid] = nil
		end
		if emptyCard and emptyLbl then
			emptyCard.Visible = true
			emptyLbl.Text = "📦 Build a Harbor Storage Chest right here on your plot!\n\n• Store 40 → 450 extra fish & stock your Market Stall in 1 click.\n• Once you own a Chest AND a Tier 3+ Boat (Captain's Trawler, Solar Yacht, or Royal Schooner), you unlock the offshore 👻 Ghost Courier Boat to ship catches straight home from the sea!"
		end
		return
	end

	scroll.Position = UDim2.new(0, 0, 0, 228)

	local sourceList = if activeTab == "InChest" then chestList else bagList
	local sorted = {}
	for _, f in ipairs(sourceList) do
		if type(f) == "table" and type(f.uid) == "string" then
			table.insert(sorted, f)
		end
	end
	table.sort(sorted, function(a, b)
		local va = tonumber(a.value) or 0
		local vb = tonumber(b.value) or 0
		if va ~= vb then
			return va > vb
		end
		return tostring(a.uid) < tostring(b.uid)
	end)

	local isInChest = (activeTab == "InChest")
	local keyPrefix = if isInChest then "C::" else "B::"

	local totalItems = #sorted
	local totalPages = math.max(1, math.ceil(totalItems / CHEST_PAGE_SIZE))
	currentPage = math.clamp(currentPage, 1, totalPages)
	local startIdx = (currentPage - 1) * CHEST_PAGE_SIZE + 1
	local endIdx = math.min(totalItems, startIdx + CHEST_PAGE_SIZE - 1)

	if pageBar then
		local showPager = totalItems > 0
		pageBar.Visible = showPager
		scroll.Size = if showPager then UDim2.new(1, 0, 1, -270) else UDim2.new(1, 0, 1, -230)
		if showPager then
			pageInfoLbl.Text = string.format("••  Page %d / %d (%d fish)  ••", currentPage, totalPages, totalItems)
			ChunkyUI.setActionButtonVariant(pagePrevBtn, if currentPage > 1 then "Secondary" else "Muted")
			ChunkyUI.setActionButtonVariant(pageNextBtn, if currentPage < totalPages then "Secondary" else "Muted")
		end
	end

	for idx = startIdx, endIdx do
		local fish = sorted[idx]
		local cacheKey = keyPrefix .. fish.uid
		keepUids[cacheKey] = true
		local existing = rowCache[cacheKey]
		local fKey = makeFishVisualKey(fish)
		if existing and existing.fishKey == fKey and existing.row.Parent then
			existing.row.LayoutOrder = idx
			existing.statsLbl.Text = formatFishStats(fish)
		else
			if existing and existing.row.Parent then
				existing.row:Destroy()
			end
			local created = createFishRow(fish.uid, fish, isInChest)
			created.row.LayoutOrder = idx
			rowCache[cacheKey] = created
		end
	end

	for key, entry in pairs(rowCache) do
		if not keepUids[key] then
			if entry.row.Parent then
				entry.row:Destroy()
			end
			rowCache[key] = nil
		end
	end

	if emptyCard and emptyLbl then
		if #sorted == 0 then
			emptyCard.Visible = true
			if isInChest then
				emptyLbl.Text = "📦 Your Storage Chest is empty!\nTap 'PUT FROM BAG' to store fish, or sail offshore on a Tier 3+ Boat and summon the 👻 Ghost Courier to deliver catches straight here!"
			else
				emptyLbl.Text = "🎒 No fish in your Bag right now!\nGo fishing or take fish out from 'IN CHEST'."
			end
		else
			emptyCard.Visible = false
		end
	end
end

function ChestController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local M = Palette.HarborModal

	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborChestGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 26
	gui.Parent = playerGui

	local panel = SidePanel.create({
		menuId = "Chest",
		title = "STORAGE CHEST",
		icon3D = "StorageChestIcon",
		headerBadgeText = "Vault Management • Storage & Logistics",
		headerColor = M.WoodMid,
		theme = "WoodBrass",
		parent = gui,
		layout = "Center",
		widthScale = 0.76,
		heightScale = 0.88,
		maxWidth = 740,
		maxHeight = 580,
	})

	-- 1. Hero Summary + Upgrade Card
	heroCard = Instance.new("Frame")
	heroCard.Name = "ChestHeroCard"
	heroCard.Size = UDim2.new(1, 0, 0, 132)
	heroCard.BackgroundColor3 = M.CardDark
	heroCard.BorderSizePixel = 0
	heroCard.ZIndex = 26
	heroCard.Parent = panel.body
	ChunkyUI.applyPixelChrome(heroCard, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		borderTransparency = 0.14,
	})
	ChunkyUI.addMiniBrassCorners(heroCard, 30)

	chestHeroVp = Instance.new("ViewportFrame")
	chestHeroVp.Name = "ChestHeroPreview"
	chestHeroVp.Size = UDim2.fromOffset(78, 74)
	chestHeroVp.Position = UDim2.fromOffset(10, 8)
	chestHeroVp.BackgroundTransparency = 1
	chestHeroVp.Ambient = Color3.fromRGB(165, 178, 198)
	chestHeroVp.LightColor = Color3.fromRGB(255, 246, 230)
	chestHeroVp.LightDirection = Vector3.new(-1, -1.2, 0.8)
	chestHeroVp.ZIndex = 28
	chestHeroVp.Parent = heroCard

	chestTitleLbl = ChunkyUI.createLabel({
		name = "ChestTitle",
		text = "Storage Chest",
		size = UDim2.new(1, -396, 0, 26),
		position = UDim2.fromOffset(96, 10),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})
	chestTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local pillRow = Instance.new("Frame")
	pillRow.Name = "HeroPills"
	pillRow.Size = UDim2.new(0, 300, 0, 26)
	pillRow.Position = UDim2.new(1, -12, 0, 10)
	pillRow.AnchorPoint = Vector2.new(1, 0)
	pillRow.BackgroundTransparency = 1
	pillRow.ZIndex = 27
	pillRow.Parent = heroCard

	local pLayout = Instance.new("UIListLayout")
	pLayout.FillDirection = Enum.FillDirection.Horizontal
	pLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	pLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pLayout.Padding = UDim.new(0, 6)
	pLayout.Parent = pillRow

	chestTierPill = ChunkyUI.createLabel({
		name = "TierPill",
		text = "UNOWNED",
		size = UDim2.fromOffset(74, 22),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = pillRow,
		zIndex = 28,
		stroke = true,
	})
	chestTierPill.LayoutOrder = 1
	chestTierPill.BackgroundTransparency = 0
	chestTierPill.BackgroundColor3 = M.BrassGold
	ChunkyUI.applyPixelChrome(chestTierPill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.BrassGold,
		borderColor = Palette.Colors.OutlineDark,
		proxyText = true,
	})

	courierStatusPill = ChunkyUI.createLabel({
		name = "CourierPill",
		text = "👻 Courier: Chest + Boat Lv.3+",
		size = UDim2.fromOffset(186, 22),
		textColor = Color3.fromRGB(168, 250, 255),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = pillRow,
		zIndex = 28,
		stroke = true,
	})
	courierStatusPill.LayoutOrder = 2
	courierStatusPill.BackgroundTransparency = 0.08
	courierStatusPill.BackgroundColor3 = Color3.fromRGB(20, 62, 78)
	ChunkyUI.applyPixelChrome(courierStatusPill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(20, 62, 78),
		bgTransparency = 0.08,
		borderColor = Palette.Colors.HeaderSky,
		proxyText = true,
	})

	local capTrack = Instance.new("Frame")
	capTrack.Name = "CapacityTrack"
	capTrack.Size = UDim2.new(1, -108, 0, 24)
	capTrack.Position = UDim2.fromOffset(96, 44)
	capTrack.BackgroundColor3 = Color3.fromRGB(10, 18, 30)
	capTrack.BorderSizePixel = 0
	capTrack.ClipsDescendants = true
	capTrack.ZIndex = 27
	capTrack.Parent = heroCard
	ChunkyUI.applyPixelChrome(capTrack, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(10, 18, 30),
		borderColor = M.CardBorder,
	})

	capFill = Instance.new("Frame")
	capFill.Name = "CapacityFill"
	capFill.Size = UDim2.fromScale(0, 1)
	capFill.BackgroundColor3 = Palette.Colors.Success
	capFill.BorderSizePixel = 0
	capFill.ZIndex = 28
	capFill.Parent = capTrack

	ChunkyUI.addPixelProgressSegments(capTrack, 14, 29)

	capFillText = ChunkyUI.createLabel({
		name = "CapacityText",
		text = "0 / 40 Stored",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = capTrack,
		zIndex = 30,
		stroke = true,
	})

	local upgStrip = Instance.new("Frame")
	upgStrip.Name = "UpgradeStrip"
	upgStrip.Size = UDim2.new(1, -24, 0, 36)
	upgStrip.Position = UDim2.new(0, 12, 1, -8)
	upgStrip.AnchorPoint = Vector2.new(0, 1)
	upgStrip.BackgroundColor3 = Color3.fromRGB(12, 22, 36)
	upgStrip.BorderSizePixel = 0
	upgStrip.ZIndex = 27
	upgStrip.Parent = heroCard
	ChunkyUI.applyPixelChrome(upgStrip, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(12, 22, 36),
		borderColor = M.CardBorder,
		borderTransparency = 0.35,
	})

	nextTierLbl = ChunkyUI.createLabel({
		name = "NextTier",
		text = "",
		size = UDim2.new(1, -196, 1, 0),
		position = UDim2.new(0, 12, 0, 0),
		textColor = Color3.fromRGB(234, 240, 252),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = upgStrip,
		zIndex = 28,
	})
	nextTierLbl.TextWrapped = true

	upgradeBtn = ChunkyUI.createActionButton({
		name = "UpgradeChestBtn",
		text = "BUY $2.5K",
		variant = "Primary",
		size = UDim2.fromOffset(176, 28),
		position = UDim2.new(1, -6, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textSize = 12,
		parent = upgStrip,
		zIndex = 29,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("UpgradeChest"):FireServer()
		end,
	})

	-- 2. Quick Action Row (Auto-Stall, Fill Bag, Stock Stall, Store Bag)
	actionStrip = Instance.new("Frame")
	actionStrip.Name = "ChestActionStrip"
	actionStrip.Size = UDim2.new(1, 0, 0, 38)
	actionStrip.Position = UDim2.new(0, 0, 0, 140)
	actionStrip.BackgroundTransparency = 1
	actionStrip.ZIndex = 26
	actionStrip.Parent = panel.body

	local actLayout = Instance.new("UIListLayout")
	actLayout.FillDirection = Enum.FillDirection.Horizontal
	actLayout.Padding = UDim.new(0, 8)
	actLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actLayout.SortOrder = Enum.SortOrder.LayoutOrder
	actLayout.Parent = actionStrip

	autoChestToggleBtn = ChunkyUI.createActionButton({
		name = "AutoChestToggleBtn",
		text = "⚡ AUTO-STALL: OFF",
		variant = "Muted",
		size = UDim2.new(0.25, -6, 0, 36),
		layoutOrder = 1,
		textSize = 11,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			local st = State.get()
			local curOn = type(st.settings) == "table" and st.settings.autoStockChest == true
			EffectsController.playSound(if curOn then "ToggleOff" else "ToggleOn")
			Net.get("UpdateSettings"):FireServer({ autoStockChest = not curOn })
		end,
	})
	fillBagBtn = ChunkyUI.createActionButton({
		name = "FillBagBtn",
		text = "📤 FILL BAG",
		variant = "Secondary",
		size = UDim2.new(0.22, -6, 0, 36),
		layoutOrder = 2,
		textSize = 12,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("ChestWithdraw"):FireServer("FillBag")
		end,
	})
	stockStallBtn = ChunkyUI.createActionButton({
		name = "StockStallBtn",
		text = "🏪 STOCK STALL (0)",
		variant = "Gold",
		size = UDim2.new(0.28, -6, 0, 36),
		layoutOrder = 3,
		textSize = 12,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("ChestStockMarket"):FireServer()
		end,
	})
	storeAllBtn = ChunkyUI.createActionButton({
		name = "StoreAllBtn",
		text = "📥 STORE BAG (0)",
		variant = "Primary",
		size = UDim2.new(0.25, -6, 0, 36),
		layoutOrder = 4,
		textSize = 12,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("ChestDeposit"):FireServer("AllUnlocked")
		end,
	})

	-- 3. Integrated Folder Tab Row (In Chest vs Put From Bag) + Brass Divider Rail
	tabRow = Instance.new("Frame")
	tabRow.Name = "ChestTabRow"
	tabRow.Size = UDim2.new(1, 0, 0, 36)
	tabRow.Position = UDim2.new(0, 0, 0, 186)
	tabRow.BackgroundTransparency = 1
	tabRow.ZIndex = 26
	tabRow.Parent = panel.body

	local tabRail = Instance.new("Frame")
	tabRail.Name = "TabBrassRail"
	tabRail.Size = UDim2.new(1, 0, 0, 2)
	tabRail.Position = UDim2.new(0, 0, 1, -2)
	tabRail.BackgroundColor3 = M.BrassGold
	tabRail.BorderSizePixel = 0
	tabRail.ZIndex = 29
	tabRail.Parent = tabRow

	local function makeFolderTab(name: string, text: string, pos: UDim2, onClick: () -> ()): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.new(0.5, -3, 0, 34)
		btn.Position = pos
		btn.BackgroundColor3 = M.CardDark
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = text
		btn.FontFace = Palette.Fonts.Body
		btn.TextSize = 13
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.ZIndex = 27
		btn.Parent = tabRow
		ChunkyUI.applyPixelChrome(btn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardDark,
			borderColor = M.CardBorder,
			topInnerHighlight = true,
			proxyText = true,
		})
		btn.Activated:Connect(function()
			EffectsController.playSound("Click")
			onClick()
		end)
		return btn
	end

	tabInChestBtn = makeFolderTab("TabInChest", "📦 IN CHEST (0)", UDim2.new(0, 0, 0, 0), function()
		activeTab = "InChest"
		currentPage = 1
		refreshChestUI(State.get(), true)
	end)
	tabFromBagBtn = makeFolderTab("TabFromBag", "🎒 PUT FROM BAG (0)", UDim2.new(0.5, 3, 0, 0), function()
		activeTab = "FromBag"
		currentPage = 1
		refreshChestUI(State.get(), true)
	end)

	-- 4. Scrolling Fish List
	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ChestScroll"
	scroll.Size = UDim2.new(1, 0, 1, -270)
	scroll.Position = UDim2.new(0, 0, 0, 228)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = panel.body
	ChunkyUI.styleScrollFrame(scroll)
	scroll.ScrollBarImageColor3 = M.BrassGold

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	-- 5. Bottom Pagination Bar
	pageBar = Instance.new("Frame")
	pageBar.Name = "ChestPageBar"
	pageBar.Size = UDim2.new(1, 0, 0, 36)
	pageBar.Position = UDim2.new(0, 0, 1, -36)
	pageBar.BackgroundTransparency = 1
	pageBar.Visible = false
	pageBar.ZIndex = 27
	pageBar.Parent = panel.body

	pagePrevBtn = ChunkyUI.createActionButton({
		name = "PagePrevBtn",
		text = "◀ PREV",
		variant = "Muted",
		size = UDim2.fromOffset(98, 32),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textSize = 13,
		parent = pageBar,
		zIndex = 28,
		onClick = function()
			if currentPage > 1 then
				currentPage -= 1
				scroll.CanvasPosition = Vector2.zero
				refreshChestUI(State.get(), true)
			end
		end,
	})
	pageInfoLbl = ChunkyUI.createLabel({
		name = "PageInfoLbl",
		text = "••  Page 1 / 1  ••",
		size = UDim2.new(1, -208, 1, 0),
		position = UDim2.new(0, 104, 0, 0),
		textColor = Palette.Colors.SailCream,
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = pageBar,
		zIndex = 28,
		stroke = true,
	})
	pageNextBtn = ChunkyUI.createActionButton({
		name = "PageNextBtn",
		text = "NEXT ▶",
		variant = "Secondary",
		size = UDim2.fromOffset(98, 32),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		textSize = 13,
		parent = pageBar,
		zIndex = 28,
		onClick = function()
			currentPage += 1
			scroll.CanvasPosition = Vector2.zero
			refreshChestUI(State.get(), true)
		end,
	})

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Chest" then
			local st = State.get()
			-- Smart default tab: if Chest is owned & empty while Bag has fish, open straight to Put From Bag!
			if (tonumber(st.chestLevel) or 0) >= 1 and (tonumber(st.chestCount) or 0) == 0 and (tonumber(st.bagCount) or 0) > 0 then
				activeTab = "FromBag"
			else
				activeTab = "InChest"
			end
			currentPage = 1
			refreshChestUI(st, true)
		else
			-- Free ViewportFrame render targets when Chest modal is closed!
			clearViewportChildren(chestHeroVp)
			lastHeroChestLvl = -1
			for key, entry in pairs(rowCache) do
				if entry.row.Parent then
					entry.row:Destroy()
				end
				rowCache[key] = nil
			end
			lastSignature = ""
		end
	end)

	State.onChanged(function(st)
		if UIState.isMenuOpen("Chest") then
			refreshChestUI(st, false)
		end
	end)
end

return ChestController
