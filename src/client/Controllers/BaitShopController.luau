--!strict

-- Island Bait & Elixirs Store Controller (Wood-and-Brass Pixelated Chrome, Mobile + PC Ergonomic):
-- • Opened from physical Bait & Elixir Stalls on Trading Island (Grand Bazaar) & Messina Town (Capo Peloro).
-- • Dynamically filters Bait & Luck Potion stock to the active island (`BaitConfig.isSoldAtStore` / `DailyRewards.isSoldAtStore`).
-- • 2 Left-Rail 3D Tabs (BAIT / POTIONS), 360° Interactive Turntable Inspector, 2x2 Stat Tiles,
--   and large touch-friendly BUY + instant EQUIP / DRINK NOW buttons!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local BaitConfig = require(Shared.Config.Bait)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local Client = script.Parent.Parent
local State = require(Client.State)
local ChunkyUI = require(Client.UI.ChunkyUI)
local SidePanel = require(Client.UI.SidePanel)
local UIState = require(Client.UI.UIState)
local EffectsController = require(Client.Controllers.EffectsController)

local M = Palette.HarborModal

type BaitShopTab = "Bait" | "Potions"

type CatalogRowEntry = {
	id: string,
	kind: "Bait" | "Potion",
	title: string,
	subtitle: string,
	priceText: string,
	exclusiveLabel: string?,
	owned: number,
	isActive: boolean,
	lockedMsg: string?,
	canAfford: boolean,
	atMaxStack: boolean,
	accentColor: Color3,
	description: string,
	stats: { { label: string, value: string, color: Color3? } },
	buyLabel: string,
	secondaryLabel: string?,
	secondaryVariant: ("Primary" | "Gold" | "Secondary" | "Muted")?,
	onBuy: () -> (),
	onSecondary: (() -> ())?,
}

local BaitShopController = {}

local panelHandle: SidePanel.SidePanelHandle
local leftTabs: { [BaitShopTab]: { btn: TextButton, setActive: (boolean) -> () } } = {}
local activeStoreId: string = "TradingBaitShop"
local activeTab: BaitShopTab = "Bait"
local selectedId: string? = nil
local lastSignature = ""
local lastActionAt = 0
local mounted = false

local storePillLbl: TextLabel
local balanceLbl: TextLabel
local listScroll: ScrollingFrame
local inspectorVp: ViewportFrame
local inspectorTitleLbl: TextLabel
local inspectorBadgeLbl: TextLabel
local inspectorDescLbl: TextLabel
local inspectorStatGrid: Frame
local buyBtn: TextButton
local buyBtnLbl: TextLabel
local secondaryBtn: TextButton
local secondaryBtnLbl: TextLabel
local buyActionFn: (() -> ())? = nil
local secondaryActionFn: (() -> ())? = nil
local lastPreviewKey = ""

local function tryFire(fn: () -> ())
	local now = os.clock()
	if (now - lastActionAt) < 0.35 then
		return
	end
	lastActionAt = now
	fn()
end

local function formatPrice(coins: number, pearls: number): string
	if pearls > 0 then
		return string.format("%s + %d 🐚", Format.money(coins), pearls)
	end
	return Format.money(coins)
end

local function clearChildrenGui(container: Instance)
	for _, ch in ipairs(container:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function buildEntries(state: any): { CatalogRowEntry }
	local out: { CatalogRowEntry } = {}
	local money = tonumber(state.money) or 0
	local pearls = tonumber(state.pearls) or 0
	local level = math.max(1, math.floor(tonumber(state.level) or 1))
	local baitMap = if type(state.bait) == "table" then state.bait else {}
	local eqBait = if type(state.equippedBait) == "string" and state.equippedBait ~= "" then state.equippedBait else nil
	local potionsMap = if type(state.potions) == "table" then state.potions else {}
	local boost = state.activeLuckBoost
	local nowSec = State.getServerNow()
	local activePotionId = if type(boost) == "table" and (tonumber(boost.expiresAt) or 0) > nowSec
		then tostring(boost.potionId or "")
		else nil

	if activeTab == "Bait" then
		for _, b in ipairs(BaitConfig.getListForStore(activeStoreId)) do
			local owned = math.max(0, math.floor(tonumber(baitMap[b.id]) or 0))
			local isEq = (eqBait == b.id and owned > 0)
			local lockedMsg = Progression.describeLock("Bait", b.id, level)
			local atMax = owned >= BaitConfig.MaxStack
			local canAfford = (money >= b.packPrice) and (pearls >= b.pearlCost)
			local fasterPct = math.floor((1.0 - b.biteSpeedMult) * 100 + 0.5)

			local perks: { string } = {}
			if b.holdChanceBonus > 0 then
				table.insert(perks, string.format("+%d%% Hold", math.floor(b.holdChanceBonus * 100 + 0.5)))
			end
			if b.pearlChanceBonus > 0 then
				table.insert(perks, string.format("+%d%% Pearl", math.floor(b.pearlChanceBonus * 100 + 0.5)))
			end
			if b.giantChanceMult > 1.01 then
				table.insert(perks, string.format("%.2g× Giant", b.giantChanceMult))
			end
			local perkText = if #perks > 0 then table.concat(perks, " • ") else "Standard"

			local buyLabel: string
			if lockedMsg then
				buyLabel = string.format("🔒 LV.%d", Progression.getRequiredLevel("Bait", b.id))
			elseif atMax then
				buyLabel = "MAX STACK"
			else
				buyLabel = string.format("BUY ×%d • %s", b.packQuantity, formatPrice(b.packPrice, b.pearlCost))
			end

			table.insert(out, {
				id = b.id,
				kind = "Bait",
				title = b.displayName,
				subtitle = string.format("Pack ×%d  •  +%.2f Luck  •  +%d%% Bite", b.packQuantity, b.luckBonus, fasterPct),
				priceText = formatPrice(b.packPrice, b.pearlCost),
				exclusiveLabel = b.exclusiveLabel,
				owned = owned,
				isActive = isEq,
				lockedMsg = lockedMsg,
				canAfford = canAfford,
				atMaxStack = atMax,
				accentColor = b.color,
				description = b.description,
				stats = {
					{ label = "🍀 Luck Bonus", value = string.format("+%.2f Luck", b.luckBonus), color = Color3.fromRGB(116, 244, 168) },
					{ label = "⚡ Bite Speed", value = string.format("+%d%% Faster", fasterPct), color = Color3.fromRGB(118, 224, 255) },
					{ label = "✨ Mutations", value = string.format("%.2g× Odds", b.mutationMultiplier), color = Color3.fromRGB(255, 212, 108) },
					{ label = "🎯 Extra Perk", value = perkText, color = Color3.fromRGB(236, 186, 255) },
				},
				buyLabel = buyLabel,
				secondaryLabel = if owned > 0 then (if isEq then "UNEQUIP" else "EQUIP BAIT") else nil,
				secondaryVariant = if isEq then "Secondary" else "Gold",
				onBuy = function()
					tryFire(function()
						EffectsController.playSound("UiClick")
						Net.get("BuyItem"):FireServer("Bait", b.id)
					end)
				end,
				onSecondary = if owned > 0
					then function()
						tryFire(function()
							EffectsController.playSound("TabSwitch")
							Net.get("EquipBait"):FireServer(if isEq then nil else b.id)
						end)
					end
					else nil,
			})
		end
	else
		for _, p in ipairs(DailyRewardsConfig.getListForStore(activeStoreId)) do
			local owned = math.max(0, math.floor(tonumber(potionsMap[p.id]) or 0))
			local isAct = (activePotionId == p.id)
			local lockedMsg = Progression.describeLock("Potion", p.id, level)
			local atMax = owned >= DailyRewardsConfig.MaxStack
			local canAfford = (money >= p.shopPrice) and (pearls >= p.pearlCost)
			local mins = math.floor(p.durationSeconds / 60)

			local bonuses: { string } = {}
			if p.mutationMultiplier > 1.01 then
				table.insert(bonuses, string.format("+%d%% Mut", math.floor((p.mutationMultiplier - 1) * 100 + 0.5)))
			end
			if p.giantChanceMult > 1.01 then
				table.insert(bonuses, string.format("%.2g× Giant", p.giantChanceMult))
			end
			local bonusText = if #bonuses > 0 then table.concat(bonuses, " • ") else "Pure Luck"

			local buyLabel: string
			if lockedMsg then
				buyLabel = string.format("🔒 LV.%d", Progression.getRequiredLevel("Potion", p.id))
			elseif atMax then
				buyLabel = "MAX STACK"
			else
				buyLabel = string.format("BUY ×1 • %s", formatPrice(p.shopPrice, p.pearlCost))
			end

			table.insert(out, {
				id = p.id,
				kind = "Potion",
				title = p.displayName,
				subtitle = string.format("%s  •  %d min%s", p.shortLabel, mins, if #bonuses > 0 then ("  •  " .. bonusText) else ""),
				priceText = formatPrice(p.shopPrice, p.pearlCost),
				exclusiveLabel = p.exclusiveLabel,
				owned = owned,
				isActive = isAct,
				lockedMsg = lockedMsg,
				canAfford = canAfford,
				atMaxStack = atMax,
				accentColor = p.color,
				description = p.description,
				stats = {
					{ label = "🍀 Luck Boost", value = p.shortLabel, color = Color3.fromRGB(116, 244, 168) },
					{ label = "⏱ Duration", value = string.format("%d Minutes", mins), color = Color3.fromRGB(118, 224, 255) },
					{ label = "✨ Extra Effect", value = bonusText, color = Color3.fromRGB(255, 212, 108) },
					{ label = "🎒 In Bag", value = string.format("×%d Owned", owned), color = Color3.fromRGB(238, 244, 255) },
				},
				buyLabel = buyLabel,
				secondaryLabel = if owned > 0 then (if isAct then "EXTEND" else "DRINK NOW") else nil,
				secondaryVariant = "Gold",
				onBuy = function()
					tryFire(function()
						EffectsController.playSound("UiClick")
						Net.get("BuyItem"):FireServer("Potion", p.id)
					end)
				end,
				onSecondary = if owned > 0
					then function()
						tryFire(function()
							EffectsController.playSound("TabSwitch")
							Net.get("UsePotion"):FireServer(p.id)
						end)
					end
					else nil,
			})
		end
	end

	return out
end

local function populateInspector(entry: CatalogRowEntry?)
	if not entry then
		return
	end

	inspectorTitleLbl.Text = entry.title
	inspectorTitleLbl.TextColor3 = Color3.fromRGB(255, 246, 220)
	inspectorDescLbl.Text = entry.description

	if entry.exclusiveLabel then
		inspectorBadgeLbl.Text = "★ " .. entry.exclusiveLabel
		inspectorBadgeLbl.BackgroundColor3 = Color3.fromRGB(146, 62, 188)
		inspectorBadgeLbl.TextColor3 = Color3.fromRGB(255, 242, 186)
	elseif entry.owned > 0 then
		inspectorBadgeLbl.Text = if entry.isActive
			then (if entry.kind == "Bait" then ("EQUIPPED • ×" .. tostring(entry.owned)) else ("ACTIVE • ×" .. tostring(entry.owned)))
			else ("OWNED • ×" .. tostring(entry.owned))
		inspectorBadgeLbl.BackgroundColor3 = Color3.fromRGB(32, 98, 72)
		inspectorBadgeLbl.TextColor3 = Color3.fromRGB(196, 255, 220)
	else
		inspectorBadgeLbl.Text = if entry.kind == "Bait" then "CONSUMABLE BAIT" else "LUCK ELIXIR"
		inspectorBadgeLbl.BackgroundColor3 = M.CardDark
		inspectorBadgeLbl.TextColor3 = entry.accentColor
	end

	-- 3D Turntable preview (only rebuild when selection changes so spinning stays silky smooth!)
	local pKey = entry.kind .. "::" .. entry.id
	if lastPreviewKey ~= pKey then
		lastPreviewKey = pKey
		local model, viewDir, zoomMult = ShopPreviewBuilder.buildWithPedestal({
			kind = entry.kind,
			id = entry.id,
		}, "Stone")
		local center, dist, bDir = ChunkyUI.setViewportModel(inspectorVp, model, viewDir, (zoomMult or 1.15) * 1.06)
		ChunkyUI.bindViewportDragSpin(inspectorVp, center, dist, bDir)
	end

	-- 2x2 Stat Tiles
	clearChildrenGui(inspectorStatGrid)
	for i, st in ipairs(entry.stats) do
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local tile = ChunkyUI.createInspectorStatTile({
			name = "Stat_" .. tostring(i),
			label = st.label,
			value = st.value,
			valueColor = st.color,
			parent = inspectorStatGrid,
			zIndex = 29,
			layoutOrder = i,
		})
		tile.frame.Size = UDim2.new(0.488, 0, 0, 44)
		tile.frame.Position = UDim2.new(col * 0.512, 0, 0, row * 50)
	end

	-- Primary BUY button + Secondary EQUIP / DRINK button
	local hasSec = (entry.secondaryLabel ~= nil and entry.onSecondary ~= nil)
	buyBtn.Size = if hasSec then UDim2.new(0.61, -4, 0, 42) else UDim2.new(1, 0, 0, 42)
	buyBtnLbl.Text = entry.buyLabel
	local buyVariant: "Primary" | "Muted" = if entry.lockedMsg == nil and not entry.atMaxStack and entry.canAfford
		then "Primary"
		else "Muted"
	ChunkyUI.setActionButtonVariant(buyBtn, buyVariant)
	buyActionFn = entry.onBuy

	if hasSec then
		secondaryBtn.Visible = true
		secondaryBtnLbl.Text = entry.secondaryLabel :: string
		ChunkyUI.setActionButtonVariant(secondaryBtn, entry.secondaryVariant or "Gold")
		secondaryActionFn = entry.onSecondary
	else
		secondaryBtn.Visible = false
		secondaryActionFn = nil
	end
end

local function computeSignature(state: any): string
	local baitMap = if type(state.bait) == "table" then state.bait else {}
	local potMap = if type(state.potions) == "table" then state.potions else {}
	local boost = state.activeLuckBoost
	local activePot = if type(boost) == "table" and (tonumber(boost.expiresAt) or 0) > State.getServerNow()
		then tostring(boost.potionId or "")
		else ""
	local parts = {
		activeStoreId,
		activeTab,
		tostring(selectedId or ""),
		tostring(math.floor(tonumber(state.money) or 0)),
		tostring(math.floor(tonumber(state.pearls) or 0)),
		tostring(math.floor(tonumber(state.level) or 1)),
		tostring(state.equippedBait or ""),
		activePot,
	}
	for _, b in ipairs(BaitConfig.List) do
		table.insert(parts, b.id .. "=" .. tostring(baitMap[b.id] or 0))
	end
	for _, p in ipairs(DailyRewardsConfig.Potions) do
		table.insert(parts, p.id .. "=" .. tostring(potMap[p.id] or 0))
	end
	return table.concat(parts, "|")
end

function BaitShopController.refresh(state: any)
	if not mounted or not panelHandle then
		return
	end
	local sig = computeSignature(state)
	if sig == lastSignature then
		return
	end
	lastSignature = sig

	local store = BaitConfig.StoreById[activeStoreId] or BaitConfig.Stores[1]
	if panelHandle.titleLabel then
		panelHandle.titleLabel.Text = string.upper(store.signTitle)
	end
	if panelHandle.headerBadgeLabel then
		panelHandle.headerBadgeLabel.Text = string.format("%s • Bait & Elixirs", store.shortLabel)
	end
	storePillLbl.Text = string.format("  📍 %s  •  %s  ", store.shortLabel, if activeTab == "Bait" then "Fishing Bait" else "Luck Potions & Elixirs")
	balanceLbl.Text = string.format("💰 %s   |   🐚 %d", Format.money(tonumber(state.money) or 0), math.floor(tonumber(state.pearls) or 0))

	for tId, tabHandle in pairs(leftTabs) do
		tabHandle.setActive(tId == activeTab)
	end

	local entries = buildEntries(state)
	local chosen: CatalogRowEntry? = nil
	for _, e in ipairs(entries) do
		if e.id == selectedId then
			chosen = e
			break
		end
	end
	if not chosen and #entries > 0 then
		chosen = entries[1]
		selectedId = chosen.id
	end

	clearChildrenGui(listScroll)
	local y = 0
	for idx, entry in ipairs(entries) do
		local isSel = (chosen ~= nil and entry.id == chosen.id)
		local row = Instance.new("TextButton")
		row.Name = "BaitShopRow_" .. entry.id
		row.Size = UDim2.new(1, -6, 0, 68)
		row.Position = UDim2.fromOffset(0, y)
		row.BackgroundColor3 = if isSel then Color3.fromRGB(36, 56, 86) else M.CardDark
		row.BorderSizePixel = 0
		row.Text = ""
		row.AutoButtonColor = false
		row.LayoutOrder = idx
		row.ZIndex = 27
		row.Parent = listScroll
		ChunkyUI.applyPixelChrome(row, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = row.BackgroundColor3,
			borderColor = if isSel then M.ActiveTabBorder elseif entry.exclusiveLabel then M.BrassGold else M.CardBorder,
			topInnerHighlight = true,
		})

		local vp = Instance.new("ViewportFrame")
		vp.Name = "Thumb"
		vp.Size = UDim2.fromOffset(52, 52)
		vp.Position = UDim2.new(0, 8, 0.5, 0)
		vp.AnchorPoint = Vector2.new(0, 0.5)
		vp.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
		vp.BackgroundTransparency = 0.15
		vp.ZIndex = 28
		vp.Parent = row
		ChunkyUI.addStroke(vp, 1.4, if isSel then M.ActiveTabBorder else M.BrassDark)
		local m, dir, dist = ShopPreviewBuilder.build({ kind = entry.kind, id = entry.id })
		ChunkyUI.setViewportModel(vp, m, dir, (dist or 1.15) * 1.05)

		local titleLbl = ChunkyUI.createLabel({
			name = "Title",
			text = entry.title,
			size = UDim2.new(1, -168, 0, 22),
			position = UDim2.fromOffset(68, 8),
			textColor = Color3.fromRGB(255, 248, 228),
			textSize = 14,
			font = Palette.Fonts.Heading,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 29,
			stroke = true,
		})
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local subLbl = ChunkyUI.createLabel({
			name = "Sub",
			text = entry.subtitle,
			size = UDim2.new(1, -168, 0, 18),
			position = UDim2.fromOffset(68, 30),
			textColor = entry.accentColor,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 29,
			stroke = true,
		})
		subLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local metaText = if entry.lockedMsg
			then ("🔒 " .. entry.lockedMsg)
			elseif entry.exclusiveLabel then ("★ " .. entry.exclusiveLabel)
			else ("Cost: " .. entry.priceText)
		local metaCol = if entry.lockedMsg
			then Color3.fromRGB(255, 132, 118)
			elseif entry.exclusiveLabel then Color3.fromRGB(255, 218, 108)
			else Color3.fromRGB(192, 212, 232)
		local metaLbl = ChunkyUI.createLabel({
			name = "Meta",
			text = metaText,
			size = UDim2.new(1, -168, 0, 15),
			position = UDim2.fromOffset(68, 49),
			textColor = metaCol,
			textSize = 10,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 29,
			stroke = true,
		})
		metaLbl.TextTruncate = Enum.TextTruncate.AtEnd

		-- Right status/price badge
		local badgeTxt: string
		local badgeBg: Color3
		local badgeFg: Color3
		if entry.isActive then
			badgeTxt = if entry.kind == "Bait" then ("EQUIPPED\n×" .. tostring(entry.owned)) else ("ACTIVE\n×" .. tostring(entry.owned))
			badgeBg = Color3.fromRGB(32, 116, 74)
			badgeFg = Color3.fromRGB(224, 255, 234)
		elseif entry.owned > 0 then
			badgeTxt = "OWNED\n×" .. tostring(entry.owned)
			badgeBg = Color3.fromRGB(36, 68, 104)
			badgeFg = Color3.fromRGB(186, 232, 255)
		elseif entry.lockedMsg then
			badgeTxt = "LOCKED"
			badgeBg = Color3.fromRGB(82, 42, 46)
			badgeFg = Color3.fromRGB(255, 178, 172)
		else
			badgeTxt = entry.priceText
			badgeBg = if entry.canAfford then Color3.fromRGB(42, 84, 52) else Color3.fromRGB(48, 56, 72)
			badgeFg = if entry.canAfford then Color3.fromRGB(196, 255, 206) else Color3.fromRGB(186, 198, 214)
		end

		local pill = Instance.new("TextLabel")
		pill.Name = "RightBadge"
		pill.Size = UDim2.fromOffset(88, 38)
		pill.Position = UDim2.new(1, -8, 0.5, 0)
		pill.AnchorPoint = Vector2.new(1, 0.5)
		pill.BackgroundColor3 = badgeBg
		pill.BorderSizePixel = 0
		pill.FontFace = Palette.Fonts.Heading
		pill.TextSize = 10
		pill.TextColor3 = badgeFg
		pill.TextWrapped = true
		pill.Text = badgeTxt
		pill.ZIndex = 29
		pill.Parent = row
		ChunkyUI.addStroke(pill, 1.4, if isSel then M.ActiveTabBorder else M.BrassDark)

		row.Activated:Connect(function()
			EffectsController.playSound("TabSwitch")
			selectedId = entry.id
			lastSignature = ""
			BaitShopController.refresh(State.get())
		end)

		y += 74
	end
	listScroll.CanvasSize = UDim2.fromOffset(0, math.max(0, y + 6))

	populateInspector(chosen)
end

function BaitShopController.open(storeId: string?, initialTab: BaitShopTab?)
	if type(storeId) == "string" and BaitConfig.StoreById[storeId] then
		activeStoreId = storeId
	end
	if initialTab == "Bait" or initialTab == "Potions" then
		activeTab = initialTab
	else
		activeTab = "Bait"
	end
	selectedId = nil
	lastSignature = ""
	lastPreviewKey = ""
	if UIState.get().activeMenu ~= "BaitShop" then
		UIState.openMenu("BaitShop")
	end
	BaitShopController.refresh(State.get())
end

function BaitShopController.mount(menusGui: ScreenGui)
	if mounted then
		return
	end
	mounted = true

	panelHandle = SidePanel.create({
		menuId = "BaitShop",
		title = "BAIT & ELIXIRS STORE",
		headerColor = Palette.Colors.HeaderGold,
		parent = menusGui,
		layout = "Center",
		theme = "WoodBrass",
		maxWidth = 860,
		maxHeight = 540,
		icon3D = "BaitLureIcon",
		leftRailWidth = 76,
		headerBadgeText = "Island Apothecary & Tackle",
	})

	if panelHandle.leftRail then
		local railLayout = Instance.new("UIListLayout")
		railLayout.FillDirection = Enum.FillDirection.Vertical
		railLayout.Padding = UDim.new(0, 8)
		railLayout.SortOrder = Enum.SortOrder.LayoutOrder
		railLayout.Parent = panelHandle.leftRail

		local tabDefs: { { id: BaitShopTab, label: string, icon3D: string } } = {
			{ id = "Bait", label = "BAIT", icon3D = "BaitLureIcon" },
			{ id = "Potions", label = "POTIONS", icon3D = "LuckPotionFlask" },
		}
		for i, t in ipairs(tabDefs) do
			leftTabs[t.id] = ChunkyUI.createLeftNavTab({
				name = "BaitShopTab_" .. t.id,
				icon3D = t.icon3D,
				label = t.label,
				parent = panelHandle.leftRail,
				zIndex = 28,
				layoutOrder = i,
				onClick = function()
					if activeTab ~= t.id then
						EffectsController.playSound("TabSwitch")
						activeTab = t.id
						selectedId = nil
						lastSignature = ""
						lastPreviewKey = ""
						BaitShopController.refresh(State.get())
					end
				end,
			})
		end
	end

	-- Top Store Info + Balance Strip
	local topStrip = Instance.new("Frame")
	topStrip.Name = "TopStrip"
	topStrip.Size = UDim2.new(1, 0, 0, 32)
	topStrip.Position = UDim2.fromOffset(0, 0)
	topStrip.BackgroundTransparency = 1
	topStrip.ZIndex = 27
	topStrip.Parent = panelHandle.body

	storePillLbl = Instance.new("TextLabel")
	storePillLbl.Name = "StorePill"
	storePillLbl.AutomaticSize = Enum.AutomaticSize.X
	storePillLbl.Size = UDim2.fromOffset(0, 28)
	storePillLbl.Position = UDim2.new(0, 0, 0.5, 0)
	storePillLbl.AnchorPoint = Vector2.new(0, 0.5)
	storePillLbl.BackgroundColor3 = M.CardDark
	storePillLbl.BorderSizePixel = 0
	storePillLbl.FontFace = Palette.Fonts.Heading
	storePillLbl.TextSize = 11
	storePillLbl.TextColor3 = Color3.fromRGB(255, 228, 134)
	storePillLbl.Text = "  📍 Island Stall  "
	storePillLbl.ZIndex = 28
	storePillLbl.Parent = topStrip
	ChunkyUI.addStroke(storePillLbl, 1.5, M.BrassDark)

	balanceLbl = Instance.new("TextLabel")
	balanceLbl.Name = "BalancePill"
	balanceLbl.AutomaticSize = Enum.AutomaticSize.X
	balanceLbl.Size = UDim2.fromOffset(0, 28)
	balanceLbl.Position = UDim2.new(1, 0, 0.5, 0)
	balanceLbl.AnchorPoint = Vector2.new(1, 0.5)
	balanceLbl.BackgroundColor3 = Color3.fromRGB(22, 46, 36)
	balanceLbl.BorderSizePixel = 0
	balanceLbl.FontFace = Palette.Fonts.Heading
	balanceLbl.TextSize = 12
	balanceLbl.TextColor3 = Color3.fromRGB(168, 255, 196)
	balanceLbl.Text = "  💰 $0 | 🐚 0  "
	balanceLbl.ZIndex = 28
	balanceLbl.Parent = topStrip
	ChunkyUI.addStroke(balanceLbl, 1.5, Color3.fromRGB(76, 178, 114))
	local balPad = Instance.new("UIPadding")
	balPad.PaddingLeft = UDim.new(0, 10)
	balPad.PaddingRight = UDim.new(0, 10)
	balPad.Parent = balanceLbl

	-- Left Scroll List
	listScroll = Instance.new("ScrollingFrame")
	listScroll.Name = "CatalogList"
	listScroll.Size = UDim2.new(0.54, -6, 1, -40)
	listScroll.Position = UDim2.new(0, 0, 0, 38)
	listScroll.BackgroundTransparency = 1
	listScroll.BorderSizePixel = 0
	listScroll.ScrollBarThickness = 5
	listScroll.ScrollBarImageColor3 = M.BrassGold
	listScroll.CanvasSize = UDim2.fromOffset(0, 0)
	listScroll.ZIndex = 27
	listScroll.Parent = panelHandle.body

	-- Right Inline 360° Inspector
	local inspector = Instance.new("Frame")
	inspector.Name = "Inspector"
	inspector.Size = UDim2.new(0.46, -6, 1, -40)
	inspector.Position = UDim2.new(0.54, 6, 0, 38)
	inspector.BackgroundColor3 = M.CardDark
	inspector.BorderSizePixel = 0
	inspector.ZIndex = 27
	inspector.Parent = panelHandle.body
	ChunkyUI.applyPixelChrome(inspector, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassGold,
		topInnerHighlight = true,
	})
	ChunkyUI.addMiniBrassCorners(inspector, 30, M.BrassGold)

	inspectorBadgeLbl = Instance.new("TextLabel")
	inspectorBadgeLbl.Name = "InspectorBadge"
	inspectorBadgeLbl.Size = UDim2.new(1, -20, 0, 22)
	inspectorBadgeLbl.Position = UDim2.fromOffset(10, 10)
	inspectorBadgeLbl.BackgroundColor3 = M.CardBg
	inspectorBadgeLbl.BorderSizePixel = 0
	inspectorBadgeLbl.FontFace = Palette.Fonts.Heading
	inspectorBadgeLbl.TextSize = 10
	inspectorBadgeLbl.TextColor3 = M.BrassGold
	inspectorBadgeLbl.Text = "CONSUMABLE BAIT"
	inspectorBadgeLbl.ZIndex = 29
	inspectorBadgeLbl.Parent = inspector
	ChunkyUI.addStroke(inspectorBadgeLbl, 1.4, M.BrassDark)

	inspectorVp = Instance.new("ViewportFrame")
	inspectorVp.Name = "Turntable"
	inspectorVp.Size = UDim2.new(1, -20, 0, 134)
	inspectorVp.Position = UDim2.fromOffset(10, 38)
	inspectorVp.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	inspectorVp.BackgroundTransparency = 0.12
	inspectorVp.ZIndex = 28
	inspectorVp.Parent = inspector
	ChunkyUI.addStroke(inspectorVp, 1.6, M.CardBorder)

	inspectorTitleLbl = ChunkyUI.createLabel({
		name = "InspectorTitle",
		text = "",
		size = UDim2.new(1, -20, 0, 24),
		position = UDim2.fromOffset(10, 178),
		textColor = Color3.fromRGB(255, 246, 220),
		textSize = 16,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = inspector,
		zIndex = 29,
		stroke = true,
	})
	inspectorTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	inspectorDescLbl = ChunkyUI.createLabel({
		name = "InspectorDesc",
		text = "",
		size = UDim2.new(1, -20, 0, 40),
		position = UDim2.fromOffset(10, 202),
		textColor = Color3.fromRGB(206, 222, 242),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		yAlign = Enum.TextYAlignment.Top,
		parent = inspector,
		zIndex = 29,
		stroke = false,
	})
	inspectorDescLbl.TextWrapped = true

	inspectorStatGrid = Instance.new("Frame")
	inspectorStatGrid.Name = "StatGrid"
	inspectorStatGrid.Size = UDim2.new(1, -20, 0, 98)
	inspectorStatGrid.Position = UDim2.fromOffset(10, 246)
	inspectorStatGrid.BackgroundTransparency = 1
	inspectorStatGrid.ZIndex = 28
	inspectorStatGrid.Parent = inspector

	local ctaRow = Instance.new("Frame")
	ctaRow.Name = "CtaRow"
	ctaRow.Size = UDim2.new(1, -20, 0, 44)
	ctaRow.Position = UDim2.new(0, 10, 1, -52)
	ctaRow.BackgroundTransparency = 1
	ctaRow.ZIndex = 29
	ctaRow.Parent = inspector

	buyBtn, buyBtnLbl = ChunkyUI.createActionButton({
		name = "BuyBtn",
		text = "BUY",
		variant = "Primary",
		size = UDim2.new(1, 0, 0, 42),
		position = UDim2.fromOffset(0, 0),
		textSize = 12,
		parent = ctaRow,
		zIndex = 30,
		onClick = function()
			if buyActionFn then
				buyActionFn()
			end
		end,
	})

	secondaryBtn, secondaryBtnLbl = ChunkyUI.createActionButton({
		name = "SecondaryBtn",
		text = "EQUIP",
		variant = "Gold",
		size = UDim2.new(0.39, -2, 0, 42),
		position = UDim2.new(1, 0, 0, 0),
		anchorPoint = Vector2.new(1, 0),
		textSize = 11,
		parent = ctaRow,
		zIndex = 30,
		onClick = function()
			if secondaryActionFn then
				secondaryActionFn()
			end
		end,
	})
	secondaryBtn.Visible = false

	State.onChanged(function(st)
		if UIState.isMenuOpen("BaitShop") then
			BaitShopController.refresh(st)
		end
	end)

	UIState.onChanged(function(snap)
		if snap.activeMenu == "BaitShop" then
			lastSignature = ""
			BaitShopController.refresh(State.get())
		else
			lastPreviewKey = ""
		end
	end)
end

return BaitShopController
