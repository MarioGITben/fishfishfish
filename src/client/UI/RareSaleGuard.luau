--!strict

-- High-Rarity Fish Sale Confirmation Modal + PC Keyboard Shortcuts (DisplayOrder = 36):
-- • Caution-trimmed Wood-and-Brass popup with 3D WarningTriangle icon & "⚠ CAUTION • RARE FISH" sub-badge.
-- • Featured 3D Pedestal Fish Showcase Card (360° drag-spin turntable, canonical Rarity.luau badge, weight & worth).
-- • Multi-fish summary strip when >1 Rare+ fish is at risk.
-- • Primary 1-click safe button ("🔒 Lock Rare+ & Continue") + side-by-side Inventory Lock & Proceed Anyway.
-- • Instant PC keyboard shortcuts: [L] Lock Rare+ & Continue, [I] Open Inventory, [F] Sell/Stock Anyway, [Esc]/[C] Cancel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local SizeTiers = require(Shared.Config.SizeTiers)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local ShopPedestal = require(Shared.Util.PropModels.ShopPedestal)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.ChunkyUI)
local InputMode = require(script.Parent.InputMode)
local UiArrowTutorial = require(script.Parent.UiArrowTutorial)

local RareSaleGuard = {}

local guardGui: ScreenGui? = nil
local backdrop: TextButton? = nil
local modal: Frame? = nil
local modalScale: UIScale? = nil
local subtitleLabel: TextLabel? = nil
local showcaseCard: Frame? = nil
local showcaseVp: ViewportFrame? = nil
local lockAndRestBtn: TextButton? = nil
local guideBtn: TextButton? = nil
local continueBtn: TextButton? = nil

local pendingConfirmCb: (() -> ())? = nil
local pendingFirstRareUid: string? = nil
local pendingAllowLockRest: boolean = true
local openInventoryForLockCb: ((string) -> ())? = nil
local keysHooked = false

local function clearShowcaseViewport()
	if not showcaseVp then
		return
	end
	for _, ch in ipairs(showcaseVp:GetChildren()) do
		if ch:IsA("WorldModel") or ch:IsA("Model") or ch:IsA("Camera") then
			ch:Destroy()
		end
	end
end

function RareSaleGuard.setInventoryCoachOpener(cb: (string) -> ())
	openInventoryForLockCb = cb
end

function RareSaleGuard.isOpen(): boolean
	return backdrop ~= nil and backdrop.Visible == true
end

function RareSaleGuard.findUnlockedRareFish(actionKind: "StockAll" | "StockOne" | "IslandSell", targetUid: string?): { any }
	local st = State.get()
	local bag = st.bagContents or {}
	local endangered = {}

	if actionKind == "StockOne" then
		local chosen: any = nil
		if type(targetUid) == "string" and targetUid ~= "" then
			for _, f in ipairs(bag) do
				if type(f) == "table" and f.uid == targetUid then
					chosen = f
					break
				end
			end
		else
			-- Mirror MarketService.stockFishFromBag: walk from top down and inspect the first UNLOCKED fish!
			for i = #bag, 1, -1 do
				local f = bag[i]
				if type(f) == "table" and f.locked ~= true then
					chosen = f
					break
				end
			end
		end
		if type(chosen) == "table" and chosen.locked ~= true and RarityConfig.RareOrBetter[chosen.rarity] == true then
			table.insert(endangered, chosen)
		end
	else
		for _, f in ipairs(bag) do
			if type(f) == "table" and f.locked ~= true and RarityConfig.RareOrBetter[f.rarity] == true then
				table.insert(endangered, f)
			end
		end
	end

	return endangered
end

local function closeModal()
	if backdrop then
		backdrop.Visible = false
	end
	clearShowcaseViewport()
	pendingConfirmCb = nil
	pendingFirstRareUid = nil
end

local function triggerLockAndContinue()
	if not pendingAllowLockRest then
		return
	end
	local cb = pendingConfirmCb
	closeModal()
	-- Optimistically mark all Rare+ fish locked in local client state so back-to-back stock checks never see stale flags!
	local st = State.get()
	if type(st.bagContents) == "table" then
		for _, f in ipairs(st.bagContents) do
			if type(f) == "table" and RarityConfig.RareOrBetter[f.rarity] == true then
				f.locked = true
			end
		end
	end
	Net.get("LockAllRare"):FireServer()
	if cb then
		task.delay(0.28, cb)
	end
end

local function triggerOpenInventoryGuide()
	local uid = pendingFirstRareUid
	closeModal()
	if openInventoryForLockCb and uid then
		openInventoryForLockCb(uid)
	end
end

local function triggerProceedAnyway()
	local cb = pendingConfirmCb
	closeModal()
	if cb then
		cb()
	end
end

local function addKeycapBadge(btn: TextButton, keyText: string): TextLabel
	local M = Palette.HarborModal
	local cap = ChunkyUI.createLabel({
		name = "KeycapBadge",
		text = keyText,
		size = UDim2.fromOffset(24, 22),
		position = UDim2.new(0, 10, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Palette.Colors.SailCream,
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = btn,
		zIndex = btn.ZIndex + 3,
		stroke = true,
	})
	cap.BackgroundTransparency = 0.06
	cap.BackgroundColor3 = M.CardDark
	ChunkyUI.applyPixelChrome(cap, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = Palette.Colors.OutlineDark,
		proxyText = true,
	})
	return cap
end

local function refreshPcKeycapVisibility()
	local isPc = InputMode.isPC()
	for _, b in ipairs({ lockAndRestBtn, guideBtn, continueBtn }) do
		if b then
			local cap = b:FindFirstChild("KeycapBadge")
			if cap and cap:IsA("GuiObject") then
				cap.Visible = isPc
			end
		end
	end
end

local function ensureGui()
	if guardGui and guardGui.Parent then
		return
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChild("PlayerGui")
	if not pg then
		return
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "HarborRareConfirmGui"
	sg.ResetOnSpawn = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.DisplayOrder = 36
	sg.Parent = pg
	guardGui = sg

	local bg = Instance.new("TextButton")
	bg.Name = "RareGuardBackdrop"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	bg.BackgroundTransparency = 0.42
	bg.BorderSizePixel = 0
	bg.Text = ""
	bg.AutoButtonColor = false
	bg.Modal = true
	bg.Visible = false
	bg.ZIndex = 36
	bg.Parent = sg
	backdrop = bg

	local M = Palette.HarborModal
	local pop = ChunkyUI.createWoodBrassPopup({
		name = "HighRarityConfirmModal",
		size = UDim2.fromOffset(496, 368),
		title = "HIGH-RARITY FISH WARNING!",
		icon3D = "WarningTriangle",
		subtitleBadgeText = "⚠ CAUTION • RARE FISH",
		headerHeight = 56,
		cautionTrim = true,
		showClose = true,
		accentColor = M.BrassGold,
		parent = bg,
		zIndex = 37,
		onClose = closeModal,
	})
	modal = pop.frame
	modalScale = pop.scale
	local body = pop.body

	subtitleLabel = ChunkyUI.createLabel({
		name = "WarnSubtitle",
		text = "You are about to stock 1 unlocked Rare+ fish:",
		size = UDim2.new(1, -16, 0, 24),
		position = UDim2.fromOffset(8, 4),
		textColor = Palette.Colors.SailCream,
		textSize = 14,
		font = Palette.Fonts.Body,
		parent = body,
		zIndex = 38,
		stroke = true,
	})

	-- Featured 3D Pedestal Fish Showcase Card
	local card = Instance.new("Frame")
	card.Name = "ShowcaseCard"
	card.Size = UDim2.new(0, 412, 0, 128)
	card.Position = UDim2.new(0.5, 0, 0, 34)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.BackgroundColor3 = M.CardDark
	card.BorderSizePixel = 0
	card.ZIndex = 38
	card.Parent = body
	showcaseCard = card

	local vp = Instance.new("ViewportFrame")
	vp.Name = "ShowcaseViewport"
	vp.Size = UDim2.fromOffset(116, 112)
	vp.Position = UDim2.fromOffset(10, 8)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(165, 178, 198)
	vp.LightColor = Color3.fromRGB(255, 246, 230)
	vp.LightDirection = Vector3.new(-1, -1.2, 0.8)
	vp.ZIndex = 40
	vp.Parent = card
	showcaseVp = vp

	-- Primary Safe Action (Full-Width Green): 1-Click Lock Rare+ & Continue!
	lockAndRestBtn = ChunkyUI.createActionButton({
		name = "LockRareAndRestBtn",
		text = "🔒 Lock Rare+ & Continue",
		variant = "Primary",
		size = UDim2.new(1, -16, 0, 48),
		position = UDim2.new(0.5, 0, 0, 174),
		anchorPoint = Vector2.new(0.5, 0),
		textSize = 16,
		parent = body,
		zIndex = 39,
		onClick = triggerLockAndContinue,
	})
	addKeycapBadge(lockAndRestBtn :: TextButton, "L")

	-- Secondary Left: Open Inventory & Lock Fish (Guide)
	guideBtn = ChunkyUI.createActionButton({
		name = "GuideToLockBtn",
		text = "🔒 Lock in Inventory",
		variant = "Secondary",
		size = UDim2.new(0.5, -12, 0, 44),
		position = UDim2.new(0, 8, 0, 232),
		textSize = 13,
		parent = body,
		zIndex = 39,
		onClick = triggerOpenInventoryGuide,
	})
	addKeycapBadge(guideBtn :: TextButton, "I")

	-- Secondary Right: Sell / Stock Anyway
	continueBtn = ChunkyUI.createActionButton({
		name = "ProceedAnywayBtn",
		text = "Sell / Stock Anyway",
		variant = "Danger",
		size = UDim2.new(0.5, -12, 0, 44),
		position = UDim2.new(1, -8, 0, 232),
		anchorPoint = Vector2.new(1, 0),
		textSize = 13,
		parent = body,
		zIndex = 39,
		onClick = triggerProceedAnyway,
	})
	addKeycapBadge(continueBtn :: TextButton, "F")

	bg.MouseButton1Click:Connect(closeModal)
	InputMode.onChanged(refreshPcKeycapVisibility)
	refreshPcKeycapVisibility()

	if not keysHooked then
		keysHooked = true
		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if not backdrop or not backdrop.Visible then
				return
			end
			if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.Backspace then
				closeModal()
			elseif input.KeyCode == Enum.KeyCode.L and pendingAllowLockRest then
				triggerLockAndContinue()
			elseif input.KeyCode == Enum.KeyCode.I then
				triggerOpenInventoryGuide()
			elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.Return then
				triggerProceedAnyway()
			end
		end)
	end
end

local function populateShowcaseCard(endangered: { any })
	if not showcaseCard or not showcaseVp then
		return
	end
	local M = Palette.HarborModal

	-- Clear previous dynamic children (keep ViewportFrame!)
	for _, ch in ipairs(showcaseCard:GetChildren()) do
		if ch ~= showcaseVp then
			ch:Destroy()
		end
	end
	clearShowcaseViewport()

	-- Sort endangered fish by highest rarity tierIndex DESC, then highest value DESC
	local sorted = table.clone(endangered)
	table.sort(sorted, function(a, b)
		local ta = RarityConfig.Tiers[a.rarity]
		local tb = RarityConfig.Tiers[b.rarity]
		local ia = if ta then ta.tierIndex else 0
		local ib = if tb then tb.tierIndex else 0
		if ia ~= ib then
			return ia > ib
		end
		return (tonumber(a.value) or 0) > (tonumber(b.value) or 0)
	end)

	local hero = sorted[1]
	local fInfo = FishConfig.ById[hero.fishId]
	local rarityId = tostring(hero.rarity or (if fInfo then fInfo.rarity else "Rare"))
	local heroTier = RarityConfig.Tiers[rarityId] or RarityConfig.Tiers.Rare
	local mutName = ""
	local primaryMut: string? = nil
	if type(hero.mutations) == "table" and #hero.mutations > 0 then
		primaryMut = hero.mutations[1]
		local parts: { string } = {}
		for _, m in ipairs(hero.mutations) do
			local mi = MutationsConfig.ById[m]
			if mi then
				table.insert(parts, mi.displayName)
			end
		end
		mutName = table.concat(parts, " + ")
	elseif type(hero.mutation) == "string" and hero.mutation ~= "" then
		primaryMut = hero.mutation
		local mi = MutationsConfig.ById[hero.mutation]
		if mi then
			mutName = mi.displayName
		end
	end

	local hasExtra = #sorted > 1
	showcaseCard.Size = UDim2.new(0, if hasExtra then 456 else 412, 0, 128)
	ChunkyUI.applyPixelChrome(showcaseCard, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = heroTier.color,
		borderTransparency = 0.12,
	})
	ChunkyUI.addMiniBrassCorners(showcaseCard, 41)

	-- Subtle rarity glow gradient on left behind 3D pedestal
	local glow = Instance.new("Frame")
	glow.Name = "RarityGlow"
	glow.Size = UDim2.new(1, -4, 1, -4)
	glow.Position = UDim2.fromOffset(2, 2)
	glow.BackgroundColor3 = heroTier.color
	glow.BackgroundTransparency = 0.35
	glow.BorderSizePixel = 0
	glow.ZIndex = 38
	glow.Parent = showcaseCard
	local grad = Instance.new("UIGradient")
	grad.Rotation = 0
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.88),
		NumberSequenceKeypoint.new(1, 0.96),
	})
	grad.Parent = glow

	-- Mount 3D Fish atop ShopPedestal with drag-spin
	local fishModel = BrickFishBuilder.build(hero.fishId, primaryMut)
	for _, d in ipairs(fishModel:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
		end
	end
	local mounted = ShopPedestal.mountOnPedestal(fishModel, "Stone")
	local baseDir = Vector3.new(0.58, 0.34, -0.74).Unit
	local center, dist = ChunkyUI.setViewportModel(showcaseVp, mounted, baseDir, 1.15)
	if center and dist then
		ChunkyUI.bindViewportDragSpin(showcaseVp, center, dist, baseDir)
	end

	-- Right Info Stack
	local dispName = if fInfo then fInfo.displayName else tostring(hero.fishId)
	local nameLbl = ChunkyUI.createLabel({
		name = "FishName",
		text = dispName,
		size = UDim2.new(1, -148, 0, 28),
		position = UDim2.fromOffset(136, if hasExtra then 10 else 18),
		textColor = Color3.new(1, 1, 1),
		textSize = 20,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = showcaseCard,
		zIndex = 40,
		stroke = true,
	})
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local badgesRow = Instance.new("Frame")
	badgesRow.Name = "RarityBadgesRow"
	badgesRow.Size = UDim2.new(1, -148, 0, 24)
	badgesRow.Position = UDim2.fromOffset(136, if hasExtra then 40 else 49)
	badgesRow.BackgroundTransparency = 1
	badgesRow.ZIndex = 40
	badgesRow.Parent = showcaseCard

	local bLayout = Instance.new("UIListLayout")
	bLayout.FillDirection = Enum.FillDirection.Horizontal
	bLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	bLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bLayout.Padding = UDim.new(0, 6)
	bLayout.Parent = badgesRow

	local rarText = "★ " .. string.upper(heroTier.displayName)
	local rarParams = Instance.new("GetTextBoundsParams")
	rarParams.Text = rarText
	rarParams.Font = Palette.Fonts.Body
	rarParams.Size = 11
	rarParams.Width = 300
	local okR, rBounds = pcall(function()
		return TextService:GetTextBoundsAsync(rarParams)
	end)
	local rarW = if okR and rBounds then math.clamp(math.ceil(rBounds.X) + 20, 60, 140) else math.clamp(#rarText * 8 + 18, 60, 140)

	local rarPill = ChunkyUI.createLabel({
		name = "RarityBadge",
		text = rarText,
		size = UDim2.fromOffset(rarW, 22),
		textColor = Color3.new(1, 1, 1),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = badgesRow,
		zIndex = 41,
		stroke = true,
	})
	rarPill.LayoutOrder = 1
	rarPill.BackgroundTransparency = 0
	rarPill.BackgroundColor3 = heroTier.strokeColor
	ChunkyUI.applyPixelChrome(rarPill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = heroTier.strokeColor,
		borderColor = heroTier.color,
		proxyText = true,
	})

	if mutName ~= "" then
		local mutText = string.upper(mutName)
		local mutParams = Instance.new("GetTextBoundsParams")
		mutParams.Text = mutText
		mutParams.Font = Palette.Fonts.Body
		mutParams.Size = 10
		mutParams.Width = 300
		local okM, mBounds = pcall(function()
			return TextService:GetTextBoundsAsync(mutParams)
		end)
		local mutW = if okM and mBounds then math.clamp(math.ceil(mBounds.X) + 18, 56, 150) else math.clamp(#mutText * 7 + 16, 56, 150)

		local mutPill = ChunkyUI.createLabel({
			name = "MutBadge",
			text = mutText,
			size = UDim2.fromOffset(mutW, 22),
			textColor = Palette.Colors.SailCream,
			textSize = 10,
			font = Palette.Fonts.Body,
			parent = badgesRow,
			zIndex = 41,
			stroke = true,
		})
		mutPill.LayoutOrder = 2
		mutPill.BackgroundTransparency = 0
		mutPill.BackgroundColor3 = Color3.fromRGB(36, 48, 72)
		ChunkyUI.applyPixelChrome(mutPill, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Color3.fromRGB(36, 48, 72),
			borderColor = M.BrassGold,
			proxyText = true,
		})
	end

	local giantTier = SizeTiers.classify(hero.fishId, tonumber(hero.weight))
	local statsStr = string.format(
		"%s⚖ %s  •  Worth %s",
		if giantTier then (string.upper(giantTier.displayName) .. " • ") else "",
		Format.weight(tonumber(hero.weight) or 1),
		Format.money(tonumber(hero.value) or 1)
	)
	local statsLbl = ChunkyUI.createLabel({
		name = "StatsLine",
		text = statsStr,
		size = UDim2.new(1, -148, 0, 22),
		position = UDim2.fromOffset(136, if hasExtra then 70 else 80),
		textColor = Color3.fromRGB(204, 218, 236),
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = showcaseCard,
		zIndex = 40,
	})
	statsLbl.TextTruncate = Enum.TextTruncate.AtEnd

	if hasExtra then
		local totalWorth = 0
		for _, f in ipairs(sorted) do
			totalWorth += tonumber(f.value) or 0
		end
		local extraLbl = ChunkyUI.createLabel({
			name = "ExtraRareSummary",
			text = string.format("+%d more Rare+ fish at risk  •  Total Worth %s", #sorted - 1, Format.money(totalWorth)),
			size = UDim2.new(1, -148, 0, 20),
			position = UDim2.fromOffset(136, 98),
			textColor = M.BrassLight,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = showcaseCard,
			zIndex = 40,
			stroke = true,
		})
		extraLbl.TextTruncate = Enum.TextTruncate.AtEnd
	end
end

function RareSaleGuard.confirmOrExecute(
	actionKind: "StockAll" | "StockOne" | "IslandSell",
	targetUid: string?,
	onConfirm: () -> ()
)
	local endangered = RareSaleGuard.findUnlockedRareFish(actionKind, targetUid)
	if #endangered == 0 then
		onConfirm()
		return
	end

	ensureGui()
	if not backdrop or not subtitleLabel or not modalScale then
		onConfirm()
		return
	end

	pendingConfirmCb = onConfirm
	pendingFirstRareUid = endangered[1].uid
	pendingAllowLockRest = (actionKind ~= "StockOne")

	local actionVerb = if actionKind == "IslandSell" then "sell" else "stock"
	subtitleLabel.Text = string.format(
		"You are about to %s %d unlocked Rare+ fish:",
		actionVerb,
		#endangered
	)
	populateShowcaseCard(endangered)

	if lockAndRestBtn then
		lockAndRestBtn.Visible = pendingAllowLockRest
	end
	local modalH = if pendingAllowLockRest then 368 else 312
	if guideBtn and continueBtn and modal then
		modal.Size = UDim2.fromOffset(496, modalH)
		local secY = if pendingAllowLockRest then 232 else 174
		guideBtn.Position = UDim2.new(0, 8, 0, secY)
		continueBtn.Position = UDim2.new(1, -8, 0, secY)
	end
	refreshPcKeycapVisibility()

	local cam = workspace.CurrentCamera
	local vpH = if cam then cam.ViewportSize.Y else 720
	local isCompact = vpH <= 500
	local fitScale, safeCenterY = ChunkyUI.computeSafeFitScale(496, modalH, {
		minScale = 0.54,
		maxScale = if isCompact then 0.78 else 0.94,
	})
	if modal then
		modal.Position = UDim2.new(0.5, 0, 0, safeCenterY)
		modal.AnchorPoint = Vector2.new(0.5, 0.5)
	end

	backdrop.Visible = true
	modalScale.Scale = fitScale * 0.86
	TweenService:Create(modalScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = fitScale,
	}):Play()

	-- Also clear any competing arrow while modal is open
	UiArrowTutorial.pointAt(nil)
end

return RareSaleGuard
