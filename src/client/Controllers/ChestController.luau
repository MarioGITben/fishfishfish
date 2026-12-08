--!strict

-- Harbor Storage Chest Management Modal (Clean Dark Voxel 0px Pixel-RPG Style):
-- • Opened via [E] / TAP at your plot's Storage Chest Pad (rear-west patio, clear of Lv.1..10 stalls).
-- • Lv.0 Unowned State: Buy Wooden Harbor Chest ($2,500, Lv.4) + clear Ghost Courier Boat unlock preview.
-- • Lv.1..4 Owned State:
--     - Live capacity bar, Tier upgrade button, Ghost Courier status pill (requires Chest + Boat Tier 3+ Trawler+)
--     - Quick Actions: 📥 Store Bag (Unlocked), 🏪 Stock Stall Directly from Chest, 📤 Fill Bag
--     - Auto-Stock from Chest toggle (works when Quartermaster Auto-Idle Pass is active!)
--     - In-Chest vs From-Bag tabs with 3D ViewportFrame fish cards sorted by value.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local function ensureEmptyCard()
	if emptyCard then
		return
	end
	local card = ChunkyUI.createPanel({
		name = "ChestEmptyCard",
		size = UDim2.new(1, -8, 0, 118),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Color3.fromRGB(22, 30, 46),
		parent = scroll,
		zIndex = 27,
	})
	card.LayoutOrder = 9999
	card.Visible = false
	ChunkyUI.addStroke(card, 2.0, Palette.Colors.HarborBrass)
	local lbl = ChunkyUI.createLabel({
		name = "EmptyText",
		text = "",
		size = UDim2.new(1, -28, 1, -16),
		position = UDim2.new(0, 14, 0, 8),
		textColor = Color3.fromRGB(214, 228, 246),
		textSize = 14,
		parent = card,
		zIndex = 28,
	})
	lbl.TextWrapped = true
	emptyCard = card
	emptyLbl = lbl
end

local function createFishRow(uid: string, fish: any, isInChest: boolean): ChestRowEntry
	local fInfo = FishConfig.ById[fish.fishId]
	local rarity = tostring(fish.rarity or (if fInfo then fInfo.rarity else "Common"))
	local tier = RarityConfig.Tiers[rarity] or RarityConfig.Tiers.Common
	local mutName = formatMutationNames(fish)
	local primaryMut = getPrimaryMutationId(fish)
	local dispName = if fInfo then fInfo.displayName else tostring(fish.fishId)
	local titleStr = if mutName ~= "" then string.format("[%s] %s", mutName, dispName) else dispName

	local row = ChunkyUI.createPanel({
		name = "ChestRow_" .. uid,
		size = UDim2.new(1, -8, 0, 68),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkInnerBg,
		rimColor = tier.color,
		parent = scroll,
		zIndex = 27,
	})

	local vp = ChunkyUI.createFishViewport({
		name = "Thumb",
		fishId = fish.fishId,
		mutationId = primaryMut,
		size = UDim2.fromOffset(54, 54),
		position = UDim2.new(0, 8, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		parent = row,
		zIndex = 28,
		bgColor = Color3.fromRGB(16, 22, 34),
	})

	local nameLbl = ChunkyUI.createLabel({
		name = "Name",
		text = titleStr,
		size = UDim2.new(1, -186, 0, 24),
		position = UDim2.new(0, 72, 0, 10),
		textColor = tier.color,
		textSize = 15,
		font = Palette.Fonts.Banner,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
		stroke = true,
	})
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local statsLbl = ChunkyUI.createLabel({
		name = "Stats",
		text = formatFishStats(fish),
		size = UDim2.new(1, -186, 0, 22),
		position = UDim2.new(0, 72, 0, 36),
		textColor = Color3.fromRGB(204, 216, 234),
		textSize = 12,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	statsLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local entry: ChestRowEntry
	local actionBtn = ChunkyUI.createGlossyButton({
		name = "ActionBtn",
		text = if isInChest then "📤 TAKE" else "📥 STORE",
		size = UDim2.fromOffset(96, 38),
		position = UDim2.new(1, -10, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = if isInChest then Palette.Colors.HeaderSky else Palette.Colors.Success,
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

	-- 1. Hero Header & Upgrade Strip
	if chestLvl == 0 then
		chestTitleLbl.Text = "📦 Storage Chest Pad (Unowned)"
		chestTierPill.Text = "UNOWNED"
		chestTierPill.BackgroundColor3 = Color3.fromRGB(72, 82, 98)
		capFill.Size = UDim2.fromScale(0, 1)
		capFillText.Text = "Buy your Storage Chest to hold 40 → 450 extra fish on your plot!"
	else
		local curTier = HarborConfig.Chest.levels[chestLvl]
		chestTitleLbl.Text = "📦 " .. (if curTier then curTier.label else "Storage Chest")
		chestTierPill.Text = "LV." .. tostring(chestLvl)
		chestTierPill.BackgroundColor3 = if chestLvl >= 4 then Palette.Colors.HeaderSky elseif chestLvl == 3 then Palette.Colors.HeaderGold else Palette.Colors.HarborBrass
		local fillFrac = if cap > 0 then math.clamp(count / cap, 0, 1) else 0
		TweenService:Create(capFill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(fillFrac, 1),
		}):Play()
		capFill.BackgroundColor3 = if fillFrac >= 0.92 then Palette.Colors.DangerAlert elseif fillFrac >= 0.65 then Palette.Colors.HeaderGold else Palette.Colors.Success
		capFillText.Text = string.format("%d / %d Stored  •  Stock Stall directly anytime!", count, cap)
	end

	if courierUnlocked then
		courierStatusPill.Text = "👻 Ghost Courier READY"
		courierStatusPill.TextColor3 = Color3.fromRGB(168, 250, 255)
		courierStatusPill.BackgroundColor3 = Color3.fromRGB(20, 62, 78)
	elseif chestLvl < 1 then
		courierStatusPill.Text = "👻 Courier: Buy Chest + Boat Lv.3+"
		courierStatusPill.TextColor3 = Color3.fromRGB(224, 214, 178)
		courierStatusPill.BackgroundColor3 = Color3.fromRGB(48, 42, 30)
	else
		courierStatusPill.Text = "🔒 Courier Needs Boat Lv.3+ (Trawler)"
		courierStatusPill.TextColor3 = Color3.fromRGB(255, 212, 148)
		courierStatusPill.BackgroundColor3 = Color3.fromRGB(56, 38, 28)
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
		upgradeBtn.Visible = true
		upgradeBtn.Text = if not lvlOk then string.format("🔒 LV.%d", reqLvl)
			elseif chestLvl == 0 then ("BUY " .. costStr)
			else ("UPGRADE " .. costStr)
		upgradeBtn.BackgroundColor3 = if canAfford then Palette.Colors.Success else Color3.fromRGB(58, 66, 82)
	else
		nextTierLbl.Text = "★ MAX TIER — Abyssal Relic Vault (450 fish capacity)!"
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

		storeAllBtn.Text = string.format("📥 STORE BAG (%d)", unlockedInBag)
		storeAllBtn.BackgroundColor3 = if unlockedInBag > 0 and count < cap then Palette.Colors.Success else Color3.fromRGB(52, 60, 74)

		stockStallBtn.Text = if stallFree <= 0 then "🏪 STALL FULL" else string.format("🏪 STOCK STALL (%d)", math.min(unlockedInChest, stallFree))
		stockStallBtn.BackgroundColor3 = if unlockedInChest > 0 and stallFree > 0 then Palette.Colors.HeaderGold else Color3.fromRGB(52, 60, 74)

		fillBagBtn.Text = "📤 FILL BAG"
		fillBagBtn.BackgroundColor3 = if count > 0 then Palette.Colors.HeaderSky else Color3.fromRGB(52, 60, 74)

		local autoChestOn = type(state.settings) == "table" and state.settings.autoStockChest == true
		autoChestToggleBtn.Text = if autoChestOn then "⚡ AUTO-STALL: ON" else "⚡ AUTO-STALL: OFF"
		autoChestToggleBtn.BackgroundColor3 = if autoChestOn then Palette.Colors.HeaderPurple else Color3.fromRGB(48, 54, 68)

		tabInChestBtn.Text = string.format("📦 IN CHEST (%d)", count)
		tabInChestBtn.BackgroundColor3 = if activeTab == "InChest" then Palette.Colors.HarborBrass else Color3.fromRGB(40, 48, 64)
		tabFromBagBtn.Text = string.format("🎒 PUT FROM BAG (%d)", #bagList)
		tabFromBagBtn.BackgroundColor3 = if activeTab == "FromBag" then Palette.Colors.Success else Color3.fromRGB(40, 48, 64)
	end

	-- 3. Rebuild / Diff Scrolling Fish List
	ensureEmptyCard()
	local keepUids: { [string]: boolean } = {}

	if not owned then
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
		local showPager = totalPages > 1
		pageBar.Visible = showPager
		scroll.Size = if showPager then UDim2.new(1, 0, 1, -258) else UDim2.new(1, 0, 1, -220)
		if showPager then
			pageInfoLbl.Text = string.format("Page %d / %d (%d fish)", currentPage, totalPages, totalItems)
			pagePrevBtn.BackgroundColor3 = if currentPage > 1 then Palette.Colors.HeaderSky else Color3.fromRGB(44, 50, 64)
			pageNextBtn.BackgroundColor3 = if currentPage < totalPages then Palette.Colors.HeaderSky else Color3.fromRGB(44, 50, 64)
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

	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborChestGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 26
	gui.Parent = playerGui

	local panel = SidePanel.create({
		menuId = "Chest",
		title = "Storage Chest",
		icon = "📦",
		headerColor = Palette.Colors.HarborBrass,
		parent = gui,
		layout = "Center",
		widthScale = 0.72,
		heightScale = 0.86,
		maxWidth = 700,
		maxHeight = 560,
	})

	-- 1. Hero Summary + Upgrade Card
	heroCard = ChunkyUI.createPanel({
		name = "ChestHeroCard",
		size = UDim2.new(1, 0, 0, 126),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Color3.fromRGB(26, 32, 46),
		rimColor = Palette.Colors.HarborBrass,
		parent = panel.body,
		zIndex = 26,
	})

	chestTitleLbl = ChunkyUI.createLabel({
		name = "ChestTitle",
		text = "📦 Storage Chest",
		size = UDim2.new(0.48, -12, 0, 26),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 17,
		font = Palette.Fonts.Banner,
		xAlign = Enum.TextXAlignment.Left,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})

	chestTierPill = ChunkyUI.createLabel({
		name = "TierPill",
		text = "UNOWNED",
		size = UDim2.fromOffset(72, 22),
		position = UDim2.new(0.49, 0, 0, 10),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})
	chestTierPill.BackgroundTransparency = 0
	chestTierPill.BackgroundColor3 = Palette.Colors.HarborBrass
	ChunkyUI.addStroke(chestTierPill, 1.8, Palette.Colors.OutlineDark)

	courierStatusPill = ChunkyUI.createLabel({
		name = "CourierPill",
		text = "👻 Courier: Buy Chest + Boat Lv.3+",
		size = UDim2.new(0.39, -12, 0, 24),
		position = UDim2.new(1, -12, 0, 9),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(168, 250, 255),
		textSize = 11,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})
	courierStatusPill.BackgroundTransparency = 0.1
	courierStatusPill.BackgroundColor3 = Color3.fromRGB(20, 62, 78)
	ChunkyUI.addStroke(courierStatusPill, 1.6, Palette.Colors.HeaderSky)

	local capTrack = Instance.new("Frame")
	capTrack.Name = "CapacityTrack"
	capTrack.Size = UDim2.new(1, -24, 0, 24)
	capTrack.Position = UDim2.new(0, 12, 0, 42)
	capTrack.BackgroundColor3 = Color3.fromRGB(12, 18, 30)
	capTrack.BorderSizePixel = 0
	capTrack.ClipsDescendants = true
	capTrack.ZIndex = 27
	capTrack.Parent = heroCard
	ChunkyUI.addStroke(capTrack, 1.8, Color3.fromRGB(68, 84, 110))

	capFill = Instance.new("Frame")
	capFill.Name = "CapacityFill"
	capFill.Size = UDim2.fromScale(0, 1)
	capFill.BackgroundColor3 = Palette.Colors.Success
	capFill.BorderSizePixel = 0
	capFill.ZIndex = 28
	capFill.Parent = capTrack

	capFillText = ChunkyUI.createLabel({
		name = "CapacityText",
		text = "0 / 40 Stored",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 12,
		parent = capTrack,
		zIndex = 29,
		stroke = true,
	})

	local upgStrip = Instance.new("Frame")
	upgStrip.Name = "UpgradeStrip"
	upgStrip.Size = UDim2.new(1, -24, 0, 42)
	upgStrip.Position = UDim2.new(0, 12, 1, -8)
	upgStrip.AnchorPoint = Vector2.new(0, 1)
	upgStrip.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
	upgStrip.BackgroundTransparency = 0.15
	upgStrip.BorderSizePixel = 0
	upgStrip.ZIndex = 27
	upgStrip.Parent = heroCard
	ChunkyUI.addStroke(upgStrip, 1.6, Palette.Colors.OutlineDark)

	nextTierLbl = ChunkyUI.createLabel({
		name = "NextTier",
		text = "",
		size = UDim2.new(1, -186, 1, 0),
		position = UDim2.new(0, 10, 0, 0),
		textColor = Color3.fromRGB(234, 240, 252),
		textSize = 12,
		xAlign = Enum.TextXAlignment.Left,
		parent = upgStrip,
		zIndex = 28,
	})
	nextTierLbl.TextWrapped = true

	upgradeBtn = ChunkyUI.createGlossyButton({
		name = "UpgradeChestBtn",
		text = "BUY $2.5K",
		size = UDim2.fromOffset(168, 32),
		position = UDim2.new(1, -6, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.Success,
		textSize = 12,
		parent = upgStrip,
		zIndex = 29,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("UpgradeChest"):FireServer()
		end,
	})

	-- 2. Quick Action Row (Store Bag, Stock Stall directly from Chest, Fill Bag, Auto-Stock Chest toggle)
	actionStrip = Instance.new("Frame")
	actionStrip.Name = "ChestActionStrip"
	actionStrip.Size = UDim2.new(1, 0, 0, 38)
	actionStrip.Position = UDim2.new(0, 0, 0, 134)
	actionStrip.BackgroundTransparency = 1
	actionStrip.ZIndex = 26
	actionStrip.Parent = panel.body

	local actLayout = Instance.new("UIListLayout")
	actLayout.FillDirection = Enum.FillDirection.Horizontal
	actLayout.Padding = UDim.new(0, 6)
	actLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actLayout.Parent = actionStrip

	storeAllBtn = ChunkyUI.createGlossyButton({
		name = "StoreAllBtn",
		text = "📥 STORE BAG (0)",
		size = UDim2.new(0.25, -4, 0, 34),
		color = Palette.Colors.Success,
		textSize = 11,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("ChestDeposit"):FireServer("AllUnlocked")
		end,
	})
	stockStallBtn = ChunkyUI.createGlossyButton({
		name = "StockStallBtn",
		text = "🏪 STOCK STALL (0)",
		size = UDim2.new(0.27, -4, 0, 34),
		color = Palette.Colors.HeaderGold,
		textSize = 11,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("ChestStockMarket"):FireServer()
		end,
	})
	fillBagBtn = ChunkyUI.createGlossyButton({
		name = "FillBagBtn",
		text = "📤 FILL BAG",
		size = UDim2.new(0.22, -4, 0, 34),
		color = Palette.Colors.HeaderSky,
		textSize = 11,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			EffectsController.playSound("Click")
			Net.get("ChestWithdraw"):FireServer("FillBag")
		end,
	})
	autoChestToggleBtn = ChunkyUI.createGlossyButton({
		name = "AutoChestToggleBtn",
		text = "⚡ AUTO-STALL: OFF",
		size = UDim2.new(0.26, -4, 0, 34),
		color = Color3.fromRGB(48, 54, 68),
		textSize = 10,
		parent = actionStrip,
		zIndex = 27,
		onClick = function()
			local st = State.get()
			local curOn = type(st.settings) == "table" and st.settings.autoStockChest == true
			EffectsController.playSound(if curOn then "ToggleOff" else "ToggleOn")
			Net.get("UpdateSettings"):FireServer({ autoStockChest = not curOn })
		end,
	})

	-- 3. Tab Row (In Chest vs Put From Bag)
	tabRow = Instance.new("Frame")
	tabRow.Name = "ChestTabRow"
	tabRow.Size = UDim2.new(1, 0, 0, 34)
	tabRow.Position = UDim2.new(0, 0, 0, 178)
	tabRow.BackgroundTransparency = 1
	tabRow.ZIndex = 26
	tabRow.Parent = panel.body

	tabInChestBtn = ChunkyUI.createGlossyButton({
		name = "TabInChest",
		text = "📦 IN CHEST (0)",
		size = UDim2.new(0.5, -4, 0, 32),
		position = UDim2.new(0, 0, 0, 0),
		color = Palette.Colors.HarborBrass,
		textSize = 13,
		parent = tabRow,
		zIndex = 27,
		onClick = function()
			activeTab = "InChest"
			currentPage = 1
			refreshChestUI(State.get(), true)
		end,
	})

	tabFromBagBtn = ChunkyUI.createGlossyButton({
		name = "TabFromBag",
		text = "🎒 PUT FROM BAG (0)",
		size = UDim2.new(0.5, -4, 0, 32),
		position = UDim2.new(0.5, 4, 0, 0),
		color = Color3.fromRGB(40, 48, 64),
		textSize = 13,
		parent = tabRow,
		zIndex = 27,
		onClick = function()
			activeTab = "FromBag"
			currentPage = 1
			refreshChestUI(State.get(), true)
		end,
	})

	-- 4. Scrolling Fish List
	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ChestScroll"
	scroll.Size = UDim2.new(1, 0, 1, -220)
	scroll.Position = UDim2.new(0, 0, 0, 218)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Palette.Colors.HarborBrass
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = panel.body

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	pageBar = Instance.new("Frame")
	pageBar.Name = "ChestPageBar"
	pageBar.Size = UDim2.new(1, 0, 0, 34)
	pageBar.Position = UDim2.new(0, 0, 1, -34)
	pageBar.BackgroundTransparency = 1
	pageBar.Visible = false
	pageBar.ZIndex = 27
	pageBar.Parent = panel.body

	pagePrevBtn = ChunkyUI.createGlossyButton({
		name = "PagePrevBtn",
		text = "◀ PREV",
		size = UDim2.fromOffset(96, 30),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.HeaderSky,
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
		text = "Page 1 / 1",
		size = UDim2.new(1, -204, 1, 0),
		position = UDim2.new(0, 102, 0, 0),
		textColor = Palette.Colors.SailCream,
		textSize = 13,
		parent = pageBar,
		zIndex = 28,
	})
	pageNextBtn = ChunkyUI.createGlossyButton({
		name = "PageNextBtn",
		text = "NEXT ▶",
		size = UDim2.fromOffset(96, 30),
		position = UDim2.new(1, 0, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.HeaderSky,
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
