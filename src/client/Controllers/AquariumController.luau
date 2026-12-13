--!strict

-- Polished Upgradable Fish Aquarium / Water Tank Management Panel:
-- • Opened via [E] Open Tank at your plot's left-side glass Aquarium!
-- • Smart default tab: opens straight to "🎒 Put From Bag" when tank is empty & Bag has fish!
-- • Hero ocean-gradient summary banner with live Capacity bar, Prestige Market Bonus pill & Next-Tier preview!
-- • Crisp rarity-accented fish cards with 3D ViewportFrame, rarity pill badge, Market bonus tag, and 1-click Store Rare+!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local SizeTiers = require(Shared.Config.SizeTiers)
local Progression = require(Shared.Config.Progression)
local PerfConfig = require(Shared.Config.PerfConfig)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)

local AquariumController = {}

local activeTab: "InTank" | "FromBag" = "InTank"

local heroCard: Frame
local heroStroke: UIStroke
local tankTitleLbl: TextLabel
local tankTierPill: TextLabel
local bonusPill: TextLabel
local capFill: Frame
local capFillText: TextLabel
local nextTierLbl: TextLabel
local upgradeBtn: TextButton

local tabInTankBtn: TextButton
local tabInTankStroke: UIStroke
local tabFromBagBtn: TextButton
local tabFromBagStroke: UIStroke
local storeRareBtn: TextButton
local scroll: ScrollingFrame

type AqCardEntry = {
	uid: string,
	fishKey: string,
	row: Frame,
	statsLbl: TextLabel,
	actionBtn: TextButton,
	vp: ViewportFrame,
	onClick: () -> (),
}

local aqCardCache: { [string]: AqCardEntry } = {}
local emptyTankCard: Frame? = nil
local emptyBagCard: Frame? = nil
local lastListSignature = ""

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

local function computeListSignature(aqList: { any }, bagList: { any }, cap: number): string
	local parts: { string } = { activeTab, tostring(cap), "AQ" }
	for _, f in ipairs(aqList) do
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

local function ensureEmptyCards()
	if not emptyTankCard then
		local card = ChunkyUI.createPanel({
			name = "EmptyTankCard",
			size = UDim2.new(1, -8, 0, 108),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Color3.fromRGB(20, 32, 48),
			parent = scroll,
			zIndex = 27,
		})
		card.LayoutOrder = 9999
		card.Visible = false
		ChunkyUI.addStroke(card, 2.0, Palette.Colors.HeaderSky)
		local emptyLbl = ChunkyUI.createLabel({
			name = "Empty",
			text = "🐠 Your Aquarium is empty!\nPlace fish from your Bag to watch them swim in 3D, protect your Fish Index, and boost your Market Stall earnings!",
			size = UDim2.new(1, -28, 1, -16),
			position = UDim2.new(0, 14, 0, 8),
			textColor = Color3.fromRGB(198, 224, 246),
			textSize = 14,
			parent = card,
			zIndex = 28,
		})
		emptyLbl.TextWrapped = true
		emptyTankCard = card
	end
	if not emptyBagCard then
		local card = ChunkyUI.createPanel({
			name = "EmptyBagCard",
			size = UDim2.new(1, -8, 0, 96),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Color3.fromRGB(24, 30, 44),
			parent = scroll,
			zIndex = 27,
		})
		card.LayoutOrder = 9999
		card.Visible = false
		local emptyLbl = ChunkyUI.createLabel({
			name = "Empty",
			text = "🎒 No fish in your Bag right now!\nCast your rod at the water and bring back Rare+ or mutated fish to display in your Aquarium.",
			size = UDim2.new(1, -28, 1, -16),
			position = UDim2.new(0, 14, 0, 8),
			textColor = Palette.Colors.DarkMutedText,
			textSize = 14,
			parent = card,
			zIndex = 28,
		})
		emptyLbl.TextWrapped = true
		emptyBagCard = card
	end
end

-- Build each fish card ONCE per uid and reuse its 3D ViewportFrame across tab switches, deposits, withdrawals & coin ticks!
local function getOrCreateFishCard(fish: any): AqCardEntry
	local uid = tostring(fish.uid)
	local visualKey = makeFishVisualKey(fish)
	local existing = aqCardCache[uid]
	if existing and existing.row.Parent == scroll and existing.fishKey == visualKey then
		return existing
	end
	if existing then
		if existing.row.Parent then
			existing.row:Destroy()
		end
		aqCardCache[uid] = nil
	end

	local fInfo = FishConfig.ById[fish.fishId]
	local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
	local displayName = if fInfo then fInfo.displayName else tostring(fish.fishId)
	local mutId = getPrimaryMutationId(fish)
	local mutSource: any = if type(fish.mutations) == "table" and #fish.mutations > 0 then fish.mutations else mutId
	local mutNames = formatMutationNames(fish)
	local mutStr = if mutNames ~= "" then (" • ✨" .. mutNames) else ""

	local row = Instance.new("Frame")
	row.Name = "AqCard_" .. uid
	row.Size = UDim2.new(1, -6, 0, 88)
	row.BackgroundColor3 = Palette.Colors.DarkCardBg
	row.BorderSizePixel = 0
	row.ClipsDescendants = true
	row.LayoutOrder = 1
	row.Visible = false
	row.ZIndex = 27
	row.Parent = scroll
	ChunkyUI.addCorner(row, UDim.new(0, 12))
	ChunkyUI.addStroke(row, 2.0, Color3.fromRGB(54, 62, 82))

	-- Crisp rarity left accent ribbon
	local accent = Instance.new("Frame")
	accent.Name = "RarityStripe"
	accent.Size = UDim2.new(0, 6, 1, 0)
	accent.Position = UDim2.new(0, 0, 0, 0)
	accent.BackgroundColor3 = tier.color
	accent.BorderSizePixel = 0
	accent.ZIndex = 28
	accent.Parent = row

	-- Upscaled 3D Fish Viewport Thumbnail (built ONCE per uid — never reloads or flickers!)
	local vpFrame = Instance.new("Frame")
	vpFrame.Size = UDim2.fromOffset(72, 72)
	vpFrame.Position = UDim2.new(0, 12, 0.5, 0)
	vpFrame.AnchorPoint = Vector2.new(0, 0.5)
	vpFrame.BackgroundColor3 = Color3.fromRGB(16, 26, 42)
	vpFrame.BorderSizePixel = 0
	vpFrame.ClipsDescendants = true
	vpFrame.ZIndex = 28
	vpFrame.Parent = row
	ChunkyUI.addCorner(vpFrame, UDim.new(0, 10))
	local vpStroke = ChunkyUI.addStroke(vpFrame, 2.0, tier.color)
	if mutSource then
		ChunkyUI.applyMutationGradient(vpStroke, mutSource, { rotation = 24, speed = 1.35 })
	end
	if RarityConfig.RareOrBetter[fish.rarity] then
		ChunkyUI.addCardAura(vpFrame, tier.color, {
			sunburst = true,
			rarity = fish.rarity,
			rainbow = false,
			zIndex = 28,
		})
	end

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.ZIndex = 30
	vp.Parent = vpFrame
	ChunkyUI.setViewportFish(vp, fish.fishId, false, mutId, 1.24)

	local title = ChunkyUI.createLabel({
		name = "Title",
		text = string.format("%s%s", displayName, mutStr),
		size = UDim2.new(1, -220, 0, 24),
		position = UDim2.new(0, 94, 0, 9),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
		stroke = true,
	})
	title.TextTruncate = Enum.TextTruncate.AtEnd
	if mutSource then
		ChunkyUI.applyMutationGradient(title, mutSource, { rotation = 8, speed = 1.35 })
	end

	-- Rarity Pill Badge
	local rarityPill = ChunkyUI.createLabel({
		name = "RarityPill",
		text = string.upper(tier.displayName),
		size = UDim2.fromOffset(88, 21),
		position = UDim2.new(0, 94, 0, 36),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 10,
		parent = row,
		zIndex = 29,
		stroke = true,
	})
	rarityPill.BackgroundTransparency = 0.15
	rarityPill.BackgroundColor3 = tier.color
	ChunkyUI.addCorner(rarityPill, UDim.new(1, 0))

	-- Market Prestige Bonus Pill (Giants earn an extra bonus multiplier!)
	local giantTier = SizeTiers.classify(fish.fishId, tonumber(fish.weight))
	local bonusVal = (tonumber(HarborConfig.Aquarium.bonusByRarity[fish.rarity]) or 0.005)
		* (if giantTier then giantTier.aquariumBonusMult else 1)
		* 100
	local bonusTag = if bonusVal >= 1
		then string.format("+%.1f%% Market", bonusVal):gsub("%.0%%", "%%")
		else "+0.5% Market"
	local bonusBadge = ChunkyUI.createLabel({
		name = "BonusBadge",
		text = (if giantTier then "🐋 " else "💰 ") .. bonusTag,
		size = UDim2.fromOffset(122, 21),
		position = UDim2.new(0, 188, 0, 36),
		textColor = if giantTier then giantTier.color else Color3.fromRGB(168, 255, 192),
		textSize = 10,
		parent = row,
		zIndex = 29,
		stroke = true,
	})
	bonusBadge.BackgroundTransparency = 0.2
	bonusBadge.BackgroundColor3 = Color3.fromRGB(24, 64, 42)
	ChunkyUI.addCorner(bonusBadge, UDim.new(1, 0))

	-- Weight & Value Sub-line
	local statsLbl = ChunkyUI.createLabel({
		name = "Stats",
		text = formatFishStats(fish),
		size = UDim2.new(1, -220, 0, 19),
		position = UDim2.new(0, 94, 0, 62),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})

	local entry: AqCardEntry
	local actionBtn = ChunkyUI.createGlossyButton({
		name = "ActionBtn",
		text = "TAKE OUT",
		size = UDim2.fromOffset(112, 44),
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.HeaderSky,
		textSize = 13,
		parent = row,
		zIndex = 28,
		onClick = function()
			if entry and entry.onClick then
				entry.onClick()
			end
		end,
	})

	entry = {
		uid = uid,
		fishKey = visualKey,
		row = row,
		statsLbl = statsLbl,
		actionBtn = actionBtn,
		vp = vp,
		onClick = function() end,
	}
	aqCardCache[uid] = entry
	return entry
end

local function refresh()
	if not scroll then
		return
	end
	local st = State.get()
	local lvl = math.clamp(tonumber(st.aquariumLevel) or 1, 1, #HarborConfig.Aquarium.levels)
	local curInfo = HarborConfig.Aquarium.levels[lvl] or HarborConfig.Aquarium.levels[1]
	local nextInfo = HarborConfig.Aquarium.levels[lvl + 1]
	local aqList = if type(st.aquariumContents) == "table" then st.aquariumContents else {}
	local bagList = if type(st.bagContents) == "table" then st.bagContents else {}
	local cap = math.max(1, tonumber(st.aquariumCapacity) or curInfo.capacity)
	local bonusPct = tonumber(st.aquariumBonusPct) or 0
	local maxBonusPct = math.floor((curInfo.maxBonus or 0.10) * 100 + 0.5)
	local money = tonumber(st.money) or 0

	-- Hero Banner Updates (always cheap — never touches 3D ViewportFrames!)
	tankTitleLbl.Text = "🐠 " .. curInfo.label
	tankTierPill.Text = "LV." .. tostring(lvl)
	tankTierPill.BackgroundColor3 = if lvl >= 4 then Palette.Colors.HeaderGold else Palette.Colors.HeaderSky
	heroStroke.Color = if lvl >= 4 then Palette.Colors.Highlight else Palette.Colors.HeaderSky

	bonusPill.Text = string.format("💰 +%d%% / +%d%% Market Bonus", bonusPct, maxBonusPct)
	local fillRatio = math.clamp(#aqList / cap, 0, 1)
	TweenService:Create(capFill, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(fillRatio, 1),
	}):Play()
	capFill.BackgroundColor3 = if fillRatio >= 1 then Palette.Colors.HeaderGold else Palette.Colors.HeaderSky
	capFillText.Text = string.format("%d / %d Swimming  •  Rare+ fish stay safe in your Fish Index!", #aqList, cap)

	if nextInfo then
		local playerLevel = math.max(1, math.floor(tonumber(st.level) or 1))
		local reqLvl = Progression.getRequiredLevel("Aquarium", nextInfo.level)
		local lockMsg = Progression.describeLock("Aquarium", nextInfo.level, playerLevel)
		if lockMsg then
			nextTierLbl.Text = string.format("🔒 %s • Next: %s (%s)", lockMsg, nextInfo.label, Format.money(nextInfo.price))
			upgradeBtn.Text = string.format("🔒 LV.%d", reqLvl)
			upgradeBtn.BackgroundColor3 = Color3.fromRGB(74, 82, 98)
		else
			local canAfford = money >= nextInfo.price
			nextTierLbl.Text = string.format("Next: %s (%d Fish • Up to +%d%% Bonus)", nextInfo.label, nextInfo.capacity, math.floor(nextInfo.maxBonus * 100 + 0.5))
			upgradeBtn.Text = "⬆ " .. Format.money(nextInfo.price)
			upgradeBtn.BackgroundColor3 = if canAfford then Palette.Colors.Success else Color3.fromRGB(74, 82, 98)
		end
	else
		nextTierLbl.Text = "★ Maximum Oceanarium Tier Reached! (24 Fish • +50% Bonus Cap)"
		upgradeBtn.Text = "★ MAX"
		upgradeBtn.BackgroundColor3 = Palette.Colors.HeaderGold
	end

	-- Unified sleek Active / Inactive Segmented Tab Highlights
	tabInTankBtn.Text = string.format("🐠 In Tank (%d/%d)", #aqList, cap)
	tabFromBagBtn.Text = string.format("🎒 Put From Bag (%d)", #bagList)

	local inTankActive = (activeTab == "InTank")
	ChunkyUI.styleTabButton(tabInTankBtn, inTankActive, Palette.Colors.HeaderSky, "Bottom")
	ChunkyUI.styleTabButton(tabFromBagBtn, not inTankActive, Palette.Colors.Success, "Bottom")

	storeRareBtn.Visible = not inTankActive

	-- Skip card layout work entirely on unrelated State changes (e.g., background coin ticks!)
	local sig = computeListSignature(aqList, bagList, cap)
	if sig == lastListSignature then
		return
	end
	lastListSignature = sig

	ensureEmptyCards()

	-- Track every UID that still exists in EITHER Tank or Bag so we keep its 3D ViewportFrame warm!
	local aliveUids: { [string]: boolean } = {}
	for _, f in ipairs(aqList) do
		if type(f) == "table" and type(f.uid) == "string" then
			aliveUids[f.uid] = true
		end
	end
	for _, f in ipairs(bagList) do
		if type(f) == "table" and type(f.uid) == "string" then
			aliveUids[f.uid] = true
		end
	end

	-- Prune only sold/removed fish; hide cached cards first so we reveal only the active tab's list cleanly
	for uid, entry in pairs(aqCardCache) do
		if not aliveUids[uid] then
			if entry.row.Parent then
				entry.row:Destroy()
			end
			aqCardCache[uid] = nil
		else
			entry.row.Visible = false
		end
	end

	if inTankActive then
		if emptyBagCard then
			emptyBagCard.Visible = false
		end
		if emptyTankCard then
			emptyTankCard.Visible = (#aqList == 0)
		end
		for i, fish in ipairs(aqList) do
			if type(fish) == "table" and type(fish.uid) == "string" then
				local uid = fish.uid
				local entry = getOrCreateFishCard(fish)
				entry.row.LayoutOrder = i
				entry.row.Visible = true
				entry.statsLbl.Text = formatFishStats(fish)
				entry.actionBtn.Text = "TAKE OUT"
				entry.actionBtn.BackgroundColor3 = Palette.Colors.HeaderSky
				entry.onClick = function()
					EffectsController.playSound("AquariumSplash", { pitchOverride = 1.08 })
					Net.get("AquariumWithdraw"):FireServer(uid)
				end
			end
		end
	else
		if emptyTankCard then
			emptyTankCard.Visible = false
		end
		if emptyBagCard then
			emptyBagCard.Visible = (#bagList == 0)
		end
		-- Sort rarest & highest value first so prized fish sit right at the top!
		local sorted = {}
		for _, f in ipairs(bagList) do
			if type(f) == "table" and type(f.uid) == "string" then
				table.insert(sorted, f)
			end
		end
		table.sort(sorted, function(a, b)
			local ta = (RarityConfig.Tiers[a.rarity] and RarityConfig.Tiers[a.rarity].tierIndex) or 0
			local tb = (RarityConfig.Tiers[b.rarity] and RarityConfig.Tiers[b.rarity].tierIndex) or 0
			if ta ~= tb then
				return ta > tb
			end
			return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
		end)
		local tankFull = #aqList >= cap
		for i, fish in ipairs(sorted) do
			local uid = fish.uid
			local entry = getOrCreateFishCard(fish)
			entry.row.LayoutOrder = i
			entry.row.Visible = true
			entry.statsLbl.Text = formatFishStats(fish)
			entry.actionBtn.Text = if tankFull then "FULL" else "PUT IN TANK"
			entry.actionBtn.BackgroundColor3 = if tankFull then Color3.fromRGB(74, 82, 98) else Palette.Colors.Success
			entry.onClick = function()
				if tankFull then
					EffectsController.playSound("UiError")
				else
					EffectsController.playSound("AquariumSplash")
				end
				Net.get("AquariumDeposit"):FireServer(uid)
			end
		end
	end
end

function AquariumController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborAquariumGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 26
	gui.Parent = playerGui

	local panel = SidePanel.create({
		menuId = "Aquarium",
		title = "Fish Aquarium",
		icon = "🐠",
		headerColor = Palette.Colors.HeaderSky,
		parent = gui,
		layout = "Center",
		widthScale = 0.70,
		heightScale = 0.86,
		maxWidth = 680,
		maxHeight = 540,
	})

	-- 1. HERO OCEAN-GRADIENT SUMMARY & UPGRADE CARD
	heroCard = Instance.new("Frame")
	heroCard.Name = "AquariumHeroCard"
	heroCard.Size = UDim2.new(1, 0, 0, 124)
	heroCard.Position = UDim2.new(0, 0, 0, 0)
	heroCard.BackgroundColor3 = Color3.fromRGB(22, 42, 68)
	heroCard.BorderSizePixel = 0
	heroCard.ZIndex = 26
	heroCard.Parent = panel.body
	ChunkyUI.addCorner(heroCard, UDim.new(0, 14))
	heroStroke = ChunkyUI.addStroke(heroCard, 2.4, Palette.Colors.HeaderSky)

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 62, 98)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 28, 48)),
	})
	grad.Rotation = 90
	grad.Parent = heroCard

	-- Row 1: Tank Name + Level Pill + Market Bonus Pill
	tankTitleLbl = ChunkyUI.createLabel({
		name = "TankTitle",
		text = "🐠 Starter Glass Tank",
		size = UDim2.new(0.5, -12, 0, 26),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		font = Palette.Fonts.Banner,
		xAlign = Enum.TextXAlignment.Left,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})

	tankTierPill = ChunkyUI.createLabel({
		name = "TierPill",
		text = "LV.1",
		size = UDim2.fromOffset(48, 22),
		position = UDim2.new(0.5, -4, 0, 10),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})
	tankTierPill.BackgroundTransparency = 0
	tankTierPill.BackgroundColor3 = Palette.Colors.HeaderSky
	ChunkyUI.addCorner(tankTierPill, UDim.new(1, 0))
	ChunkyUI.addStroke(tankTierPill, 1.8, Palette.Colors.OutlineDark)

	bonusPill = ChunkyUI.createLabel({
		name = "BonusPill",
		text = "💰 +0% / +10% Market Bonus",
		size = UDim2.new(0.42, -12, 0, 24),
		position = UDim2.new(1, -12, 0, 9),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(186, 255, 198),
		textSize = 12,
		parent = heroCard,
		zIndex = 27,
		stroke = true,
	})
	bonusPill.BackgroundTransparency = 0.15
	bonusPill.BackgroundColor3 = Color3.fromRGB(22, 68, 44)
	ChunkyUI.addCorner(bonusPill, UDim.new(1, 0))
	ChunkyUI.addStroke(bonusPill, 1.8, Palette.Colors.Success)

	-- Row 2: Live Animated Capacity Progress Bar
	local capTrack = Instance.new("Frame")
	capTrack.Name = "CapacityTrack"
	capTrack.Size = UDim2.new(1, -24, 0, 24)
	capTrack.Position = UDim2.new(0, 12, 0, 42)
	capTrack.BackgroundColor3 = Color3.fromRGB(12, 18, 30)
	capTrack.BorderSizePixel = 0
	capTrack.ClipsDescendants = true
	capTrack.ZIndex = 27
	capTrack.Parent = heroCard
	ChunkyUI.addCorner(capTrack, UDim.new(1, 0))
	ChunkyUI.addStroke(capTrack, 1.8, Color3.fromRGB(48, 86, 122))

	capFill = Instance.new("Frame")
	capFill.Name = "CapacityFill"
	capFill.Size = UDim2.fromScale(0, 1)
	capFill.BackgroundColor3 = Palette.Colors.HeaderSky
	capFill.BorderSizePixel = 0
	capFill.ZIndex = 28
	capFill.Parent = capTrack
	ChunkyUI.addCorner(capFill, UDim.new(1, 0))

	capFillText = ChunkyUI.createLabel({
		name = "CapacityText",
		text = "0 / 4 Swimming  •  Rare+ fish stay safe in your Fish Index!",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 12,
		parent = capTrack,
		zIndex = 29,
		stroke = true,
	})

	-- Row 3: Next Tier Upgrade Strip + Glossy Button
	local upgStrip = Instance.new("Frame")
	upgStrip.Name = "UpgradeStrip"
	upgStrip.Size = UDim2.new(1, -24, 0, 42)
	upgStrip.Position = UDim2.new(0, 12, 1, -8)
	upgStrip.AnchorPoint = Vector2.new(0, 1)
	upgStrip.BackgroundColor3 = Color3.fromRGB(14, 22, 36)
	upgStrip.BackgroundTransparency = 0.25
	upgStrip.BorderSizePixel = 0
	upgStrip.ZIndex = 27
	upgStrip.Parent = heroCard
	ChunkyUI.addCorner(upgStrip, UDim.new(0, 10))

	nextTierLbl = ChunkyUI.createLabel({
		name = "NextTierLabel",
		text = "Next: Reef Aquarium (8 Fish • Up to +20% Bonus)",
		size = UDim2.new(1, -148, 1, 0),
		position = UDim2.new(0, 12, 0, 0),
		textColor = Color3.fromRGB(218, 234, 250),
		textSize = 12,
		xAlign = Enum.TextXAlignment.Left,
		parent = upgStrip,
		zIndex = 28,
	})
	nextTierLbl.TextTruncate = Enum.TextTruncate.AtEnd

	upgradeBtn = ChunkyUI.createGlossyButton({
		name = "UpgradeTankBtn",
		text = "⬆ $800",
		size = UDim2.fromOffset(124, 34),
		position = UDim2.new(1, -6, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.Success,
		textSize = 14,
		parent = upgStrip,
		zIndex = 28,
		onClick = function()
			Net.get("UpgradeAquarium"):FireServer()
		end,
	})

	-- 2. SEGMENTED SUB-TAB BAR
	local tabBar = Instance.new("Frame")
	tabBar.Name = "AquariumTabs"
	tabBar.Size = UDim2.new(1, 0, 0, 40)
	tabBar.Position = UDim2.new(0, 0, 0, 132)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 26
	tabBar.Parent = panel.body

	tabInTankBtn = ChunkyUI.createGlossyButton({
		name = "TabInTank",
		text = "🐠 In Tank (0/4)",
		size = UDim2.new(0.36, -4, 1, 0),
		position = UDim2.new(0, 0, 0, 0),
		color = Palette.Colors.HeaderSky,
		textSize = 13,
		parent = tabBar,
		zIndex = 27,
		onClick = function()
			if activeTab ~= "InTank" then
				EffectsController.playSound("TabSwitch")
			end
			activeTab = "InTank"
			refresh()
		end,
	})
	tabInTankStroke = tabInTankBtn:FindFirstChildOfClass("UIStroke") :: UIStroke

	tabFromBagBtn = ChunkyUI.createGlossyButton({
		name = "TabFromBag",
		text = "🎒 Put From Bag (0)",
		size = UDim2.new(0.36, -4, 1, 0),
		position = UDim2.new(0.36, 4, 0, 0),
		color = Palette.Colors.DarkCardBg,
		textSize = 13,
		parent = tabBar,
		zIndex = 27,
		onClick = function()
			if activeTab ~= "FromBag" then
				EffectsController.playSound("TabSwitch")
			end
			activeTab = "FromBag"
			refresh()
		end,
	})
	tabFromBagStroke = tabFromBagBtn:FindFirstChildOfClass("UIStroke") :: UIStroke

	storeRareBtn = ChunkyUI.createGlossyButton({
		name = "StoreAllRareBtn",
		text = "⭐ STORE RARE+",
		size = UDim2.new(0.28, -4, 1, 0),
		position = UDim2.new(0.72, 4, 0, 0),
		color = Palette.Colors.HeaderGold,
		textSize = 12,
		parent = tabBar,
		zIndex = 27,
		onClick = function()
			Net.get("AquariumDeposit"):FireServer("AllRare")
		end,
	})
	storeRareBtn.Visible = false

	-- 3. SCROLLING FISH CARDS LIST
	scroll = Instance.new("ScrollingFrame")
	scroll.Name = "AquariumScroll"
	scroll.Size = UDim2.new(1, 0, 1, -180)
	scroll.Position = UDim2.new(0, 0, 0, 180)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 26
	scroll.Parent = panel.body
	ChunkyUI.styleScrollFrame(scroll)

	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 8)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.Parent = scroll

	State.onChanged(function()
		if UIState.isMenuOpen("Aquarium") then
			refresh()
		end
	end)

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Aquarium" then
			-- Smart Default Tab: if Aquarium is empty & Bag has fish, jump straight to "🎒 Put From Bag"!
			local st = State.get()
			local aqCount = tonumber(st.aquariumCount) or 0
			local bagCount = tonumber(st.bagCount) or 0
			if aqCount == 0 and bagCount > 0 then
				activeTab = "FromBag"
			else
				activeTab = "InTank"
			end
			refresh()
		else
			-- Release 3D ViewportFrame render targets when modal closes to save mobile VRAM
			for _, entry in pairs(aqCardCache) do
				if entry.row and entry.row.Parent then
					entry.row:Destroy()
				end
			end
			table.clear(aqCardCache)
			lastListSignature = ""
		end
	end)

	-- Auto-close if player walks far away from their Aquarium tank
	task.spawn(function()
		while true do
			task.wait(0.45)
			if UIState.isMenuOpen("Aquarium") then
				local char = Players.LocalPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local ownPlot = State.getOwnPlotModel()
				if hrp and ownPlot then
					local mc = ownPlot:FindFirstChild("MarketCounter", true)
					if mc and mc:IsA("BasePart") then
						local tankPos = (mc.CFrame * CFrame.new(33.5, 0, -2.0)).Position
						if (hrp.Position - tankPos).Magnitude > 34 then
							UIState.closeMenu()
						end
					end
				end
			end
		end
	end)
end

return AquariumController
