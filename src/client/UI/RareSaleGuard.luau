--!strict

-- High-Rarity Fish Sale Confirmation Modal + PC Keyboard Shortcuts (DisplayOrder = 36):
-- • Crisp rarity-colored fish chips with mini 3D fish icons (no verbose 2nd sentence!).
-- • Primary 1-click safe button ("Lock Rare+ & Continue") + side-by-side Inventory Guide & Proceed Anyway.
-- • Instant PC keyboard shortcuts: [L] Lock Rare+ & Continue, [I] Open Inventory, [F] Sell/Stock Anyway, [Esc] Cancel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local Palette = require(Shared.Config.Palette)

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
local fishChipsHolder: Frame? = nil
local lockAndRestBtn: TextButton? = nil
local guideBtn: TextButton? = nil
local continueBtn: TextButton? = nil

local pendingConfirmCb: (() -> ())? = nil
local pendingFirstRareUid: string? = nil
local pendingAllowLockRest: boolean = true
local openInventoryForLockCb: ((string) -> ())? = nil
local keysHooked = false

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
	local cap = ChunkyUI.createLabel({
		name = "KeycapBadge",
		text = keyText,
		size = UDim2.fromOffset(24, 22),
		position = UDim2.new(0, 8, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Palette.Colors.HarborBrass,
		textSize = 11,
		font = Palette.Fonts.Heading,
		parent = btn,
		zIndex = btn.ZIndex + 3,
		stroke = true,
	})
	cap.BackgroundTransparency = 0.08
	cap.BackgroundColor3 = Palette.Colors.DarkInnerBg
	ChunkyUI.addStroke(cap, 1.6, Palette.Colors.OutlineDark)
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
	bg.Visible = false
	bg.ZIndex = 36
	bg.Parent = sg
	backdrop = bg

	local panel = ChunkyUI.createPanel({
		name = "HighRarityConfirmModal",
		size = UDim2.fromOffset(456, 256),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		rimColor = Palette.Colors.DangerAlert,
		cornerDots = true,
		parent = bg,
		zIndex = 37,
	})
	modal = panel

	local sc = Instance.new("UIScale")
	sc.Scale = 1
	sc.Parent = panel
	modalScale = sc

	ChunkyUI.createStripedHeader({
		parent = panel,
		title = "High-Rarity Fish Warning!",
		icon = "⚠",
		headerColor = Palette.Colors.HeaderRed,
		height = 48,
		zIndex = 38,
		onClose = closeModal,
	})

	subtitleLabel = ChunkyUI.createLabel({
		name = "WarnSubtitle",
		text = "You are about to stock/sell unlocked Rare+ fish:",
		size = UDim2.new(1, -24, 0, 22),
		position = UDim2.new(0, 12, 0, 56),
		textColor = Palette.Colors.SailCream,
		textSize = 13,
		parent = panel,
		zIndex = 38,
		stroke = true,
	})

	-- Clean Rarity-Colored Mini 3D Fish Chips Tray
	local chipsTray = ChunkyUI.createPanel({
		name = "EndangeredFishTray",
		size = UDim2.new(1, -24, 0, 62),
		position = UDim2.new(0, 12, 0, 82),
		bgColor = Palette.Colors.DarkInnerBg,
		strokeThickness = 2.0,
		parent = panel,
		zIndex = 38,
	})
	fishChipsHolder = chipsTray

	local chipLayout = Instance.new("UIListLayout")
	chipLayout.FillDirection = Enum.FillDirection.Horizontal
	chipLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	chipLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	chipLayout.Padding = UDim.new(0, 6)
	chipLayout.Parent = chipsTray

	-- Primary Safe Action (Full-Width Green): 1-Click Lock Rare+ & Continue!
	lockAndRestBtn = ChunkyUI.createGlossyButton({
		name = "LockRareAndRestBtn",
		text = "🔒 Lock Rare+ & Continue",
		size = UDim2.new(1, -24, 0, 44),
		position = UDim2.new(0.5, 0, 0, 154),
		anchorPoint = Vector2.new(0.5, 0),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 16,
		parent = panel,
		zIndex = 38,
		onClick = triggerLockAndContinue,
	})
	addKeycapBadge(lockAndRestBtn :: TextButton, "L")

	-- Secondary Left: Open Inventory & Lock Fish (Guide)
	guideBtn = ChunkyUI.createGlossyButton({
		name = "GuideToLockBtn",
		text = "🔒 Lock in Inventory",
		size = UDim2.new(0.47, 0, 0, 40),
		position = UDim2.new(0, 12, 0, 206),
		color = Palette.Colors.HeaderSky,
		font = Palette.Fonts.Body,
		textSize = 14,
		parent = panel,
		zIndex = 38,
		onClick = triggerOpenInventoryGuide,
	})
	addKeycapBadge(guideBtn :: TextButton, "I")

	-- Secondary Right: Sell / Stock Anyway
	continueBtn = ChunkyUI.createGlossyButton({
		name = "ProceedAnywayBtn",
		text = "Sell / Stock Anyway",
		size = UDim2.new(0.47, 0, 0, 40),
		position = UDim2.new(1, -12, 0, 206),
		anchorPoint = Vector2.new(1, 0),
		color = Palette.Colors.DangerAlert,
		font = Palette.Fonts.Body,
		textSize = 14,
		parent = panel,
		zIndex = 38,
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
			if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.Backspace then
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

local function populateFishChips(endangered: { any })
	if not fishChipsHolder then
		return
	end
	for _, ch in ipairs(fishChipsHolder:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end

	local showCount = math.min(3, #endangered)
	local hasMore = #endangered > 3
	local slotCount = showCount + (if hasMore then 1 else 0)
	local chipW = if slotCount == 1
		then 240
		elseif slotCount == 2 then 196
		elseif slotCount == 3 then 134
		else 108

	for i = 1, showCount do
		local f = endangered[i]
		local info = FishConfig.ById[f.fishId]
		local tier = RarityConfig.Tiers[f.rarity] or RarityConfig.Tiers.Rare
		local chip = Instance.new("Frame")
		chip.Name = "FishChip_" .. tostring(i)
		chip.Size = UDim2.fromOffset(chipW, 48)
		chip.BackgroundColor3 = Palette.Colors.DarkCardBg
		chip.BorderSizePixel = 0
		chip.LayoutOrder = i
		chip.ZIndex = 39
		chip.Parent = fishChipsHolder
		ChunkyUI.addStroke(chip, 1.8, tier.color)

		local stripe = Instance.new("Frame")
		stripe.Size = UDim2.new(0, 4, 1, 0)
		stripe.BackgroundColor3 = tier.color
		stripe.BorderSizePixel = 0
		stripe.ZIndex = 40
		stripe.Parent = chip

		ChunkyUI.createFishViewport({
			parent = chip,
			fishId = f.fishId,
			mutationId = if type(f.mutation) == "string" then f.mutation else nil,
			size = UDim2.fromOffset(38, 38),
			position = UDim2.new(0, 26, 0.5, 0),
			anchorPoint = Vector2.new(0.5, 0.5),
			silhouette = false,
			zIndex = 40,
			zoomMult = 1.24,
		})

		local nLbl = ChunkyUI.createLabel({
			name = "Name",
			text = if info then info.displayName else tostring(f.fishId),
			size = UDim2.new(1, -50, 0, 20),
			position = UDim2.new(0, 46, 0, 5),
			textColor = Palette.Colors.SailCream,
			textSize = 10,
			xAlign = Enum.TextXAlignment.Left,
			parent = chip,
			zIndex = 40,
			stroke = true,
		})
		nLbl.TextWrapped = false
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local rLbl = ChunkyUI.createLabel({
			name = "Rarity",
			text = string.upper(tier.displayName),
			size = UDim2.new(1, -50, 0, 16),
			position = UDim2.new(0, 46, 0, 26),
			textColor = tier.color,
			textSize = 9,
			xAlign = Enum.TextXAlignment.Left,
			parent = chip,
			zIndex = 40,
			stroke = true,
		})
		rLbl.TextWrapped = false
	end

	if hasMore then
		local moreChip = Instance.new("Frame")
		moreChip.Name = "MoreChip"
		moreChip.Size = UDim2.fromOffset(66, 48)
		moreChip.BackgroundColor3 = Palette.Colors.DarkCardBg
		moreChip.BorderSizePixel = 0
		moreChip.LayoutOrder = 99
		moreChip.ZIndex = 39
		moreChip.Parent = fishChipsHolder
		ChunkyUI.addStroke(moreChip, 1.8, Palette.Colors.HarborBrass)

		ChunkyUI.createLabel({
			name = "MoreLbl",
			text = string.format("+%d\nmore", #endangered - 3),
			size = UDim2.fromScale(1, 1),
			textColor = Palette.Colors.HarborBrass,
			textSize = 11,
			parent = moreChip,
			zIndex = 40,
			stroke = true,
		})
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
	populateFishChips(endangered)

	if lockAndRestBtn then
		lockAndRestBtn.Visible = pendingAllowLockRest
	end
	local modalH = if pendingAllowLockRest then 256 else 206
	if guideBtn and continueBtn and modal then
		if pendingAllowLockRest then
			modal.Size = UDim2.fromOffset(456, 256)
			guideBtn.Position = UDim2.new(0, 12, 0, 206)
			continueBtn.Position = UDim2.new(1, -12, 0, 206)
		else
			modal.Size = UDim2.fromOffset(456, 206)
			guideBtn.Position = UDim2.new(0, 12, 0, 156)
			continueBtn.Position = UDim2.new(1, -12, 0, 156)
		end
	end
	refreshPcKeycapVisibility()

	local cam = workspace.CurrentCamera
	local vpH = if cam then cam.ViewportSize.Y else 720
	local isCompact = vpH <= 500
	local fitScale, safeCenterY = ChunkyUI.computeSafeFitScale(456, modalH, {
		minScale = 0.54,
		maxScale = if isCompact then 0.76 else 0.94,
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
