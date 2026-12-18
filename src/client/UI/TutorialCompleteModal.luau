--!strict

-- Post-Tutorial Celebration Animation & Unlock Modal (DisplayOrder = 36, Wood-and-Brass 0px Stepped Pixel):
-- • Plays ONCE when a player finishes Step 5/5 of the starter tutorial (`questStep` < 6 -> >= 6)
-- • Keeps Daily Quests & Daily Rewards cleanly hidden during tutorial, then dramatically unlocks & pops
--   them onto the HUD with fanfare, radial sparkle/confetti motes, staggered feature cards & scale-bounce!
-- • Returning players who sync in already at `questStep >= 6` immediately unlock Dailies with zero popup.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local QuestConfig = require(Shared.Config.Quest)

local ChunkyUI = require(script.Parent.ChunkyUI)
local UIState = require(script.Parent.UIState)
local EffectsController = require(script.Parent.Parent.Controllers.EffectsController)

local M = Palette.HarborModal

local TutorialCompleteModal = {}

local modalGui: ScreenGui
local backdrop: TextButton
local card: Frame
local cardScale: UIScale
local burstLayer: Frame
local featureCards: { { frame: Frame, scale: UIScale } } = {}
local headerIconL: Frame
local headerIconR: Frame

local initialized = false
local isShowing = false
local prevSeenStep: number? = nil
local pendingRevealHold = false
local hasPlayedThisSession = false
local revealListeners: { (boolean) -> () } = {}

function TutorialCompleteModal.isVisible(): boolean
	return isShowing
end

-- Returns true once the player finished tutorial AND is not currently holding for the celebration reveal!
function TutorialCompleteModal.isDailiesUnlocked(questStep: number?): boolean
	local step = math.floor(tonumber(questStep) or 1)
	if step < QuestConfig.CompletedStepIndex then
		return false
	end
	if pendingRevealHold then
		return false
	end
	return true
end

function TutorialCompleteModal.onDailiesRevealed(cb: (boolean) -> ())
	table.insert(revealListeners, cb)
end

local function fireDailiesRevealed(openDailyCalendar: boolean)
	pendingRevealHold = false
	for _, cb in ipairs(revealListeners) do
		task.spawn(cb, openDailyCalendar)
	end
end

local function spawnCelebrationSparks()
	if not burstLayer then
		return
	end
	for _, ch in ipairs(burstLayer:GetChildren()) do
		ch:Destroy()
	end

	local sparkColors = {
		Color3.fromRGB(255, 224, 92),
		Color3.fromRGB(76, 246, 224),
		Color3.fromRGB(118, 244, 152),
		Color3.fromRGB(255, 168, 86),
		Color3.fromRGB(255, 248, 212),
	}

	local count = 24
	for i = 1, count do
		local ang = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.25
		local dist = 170 + math.random(40, 145)
		local sz = math.random(6, 12)
		local mote = Instance.new("Frame")
		mote.Name = "Spark_" .. tostring(i)
		mote.Size = UDim2.fromOffset(sz, sz)
		mote.Position = UDim2.fromScale(0.5, 0.5)
		mote.AnchorPoint = Vector2.new(0.5, 0.5)
		mote.Rotation = math.random(0, 45)
		mote.BackgroundColor3 = sparkColors[(i % #sparkColors) + 1]
		mote.BackgroundTransparency = 0
		mote.BorderSizePixel = 0
		mote.ZIndex = 41
		mote.Parent = burstLayer

		local targetPos = UDim2.new(0.5, math.floor(math.cos(ang) * dist), 0.5, math.floor(math.sin(ang) * dist * 0.72))
		local dur = 0.65 + math.random() * 0.45
		TweenService:Create(mote, TweenInfo.new(dur, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
			Position = targetPos,
			Rotation = mote.Rotation + math.random(-90, 90),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(dur + 0.05, function()
			if mote.Parent then
				mote:Destroy()
			end
		end)
	end
end

local function dismiss(openDailyCalendar: boolean)
	if not isShowing then
		return
	end
	isShowing = false
	EffectsController.playSound("UiClick")

	local tw = TweenService:Create(cardScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Scale = cardScale.Scale * 0.86,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if not isShowing and backdrop then
			backdrop.Visible = false
		end
	end)

	fireDailiesRevealed(openDailyCalendar)
	if openDailyCalendar then
		task.delay(0.24, function()
			UIState.openMenu("Daily")
		end)
	end
end

function TutorialCompleteModal.show()
	if not initialized then
		TutorialCompleteModal.Init()
	end
	if isShowing then
		return
	end
	isShowing = true
	pendingRevealHold = true
	hasPlayedThisSession = true

	-- Close any open modal cleanly so celebration takes center stage
	UIState.closeMenu()

	local cam = workspace.CurrentCamera
	local vpH = if cam then cam.ViewportSize.Y else 720
	local isCompact = vpH <= 500
	local fitScale, safeCenterY = ChunkyUI.computeSafeFitScale(548, 372, {
		minScale = 0.56,
		maxScale = if isCompact then 0.78 else 0.96,
	})

	card.Position = UDim2.new(0.5, 0, 0, safeCenterY)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.Visible = true
	cardScale.Scale = fitScale * 0.78

	EffectsController.playSound("LevelUp")
	spawnCelebrationSparks()

	TweenService:Create(cardScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = fitScale,
	}):Play()

	-- Staggered pop-in for the 3 Unlocked System Cards
	for idx, entry in ipairs(featureCards) do
		entry.frame.Visible = true
		entry.scale.Scale = 0.82
		task.delay(0.10 + (idx - 1) * 0.13, function()
			if not isShowing then
				return
			end
			TweenService:Create(entry.scale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1.0,
			}):Play()
		end)
	end
end

-- Detects live completion of Step 5/5 (never triggers on rejoin for returning players already >= CompletedStepIndex!)
function TutorialCompleteModal.checkTutorialCompletion(questStep: number?)
	local step = math.floor(tonumber(questStep) or 1)
	if prevSeenStep == nil then
		prevSeenStep = step
		return
	end
	local justFinished = (prevSeenStep < QuestConfig.CompletedStepIndex) and (step >= QuestConfig.CompletedStepIndex)
	prevSeenStep = step
	if justFinished and not hasPlayedThisSession then
		pendingRevealHold = true
		task.delay(0.65, function()
			if not hasPlayedThisSession then
				TutorialCompleteModal.show()
			end
		end)
	end
end

function TutorialCompleteModal.Init()
	if initialized then
		return
	end
	initialized = true

	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "TutorialCompleteModalGui"
	modalGui.DisplayOrder = 36
	modalGui.ResetOnSpawn = false
	modalGui.IgnoreGuiInset = false
	modalGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	modalGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	modalGui.Parent = playerGui

	backdrop = Instance.new("TextButton")
	backdrop.Name = "TutorialCompleteBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(6, 12, 22)
	backdrop.BackgroundTransparency = 0.38
	backdrop.BorderSizePixel = 0
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Modal = true -- Unlocks cursor cleanly in First-Person!
	backdrop.Visible = false
	backdrop.ZIndex = 40
	backdrop.Parent = modalGui

	burstLayer = Instance.new("Frame")
	burstLayer.Name = "BurstLayer"
	burstLayer.Size = UDim2.fromScale(1, 1)
	burstLayer.BackgroundTransparency = 1
	burstLayer.ZIndex = 41
	burstLayer.Parent = backdrop

	card = Instance.new("Frame")
	card.Name = "TutorialCompleteCard"
	card.Size = UDim2.fromOffset(548, 372)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = M.FrameBg
	card.BorderSizePixel = 0
	card.ZIndex = 42
	card.Parent = backdrop

	cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = card

	ChunkyUI.applyPixelChrome(card, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.FrameBg,
		borderColor = M.BrassGold,
		topInnerHighlight = true,
	})
	ChunkyUI.addBrassCornerBrackets(card, 48)

	-- Wood-and-Brass Celebratory Header Banner
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 58)
	header.BackgroundColor3 = M.WoodMid
	header.BorderSizePixel = 0
	header.ZIndex = 43
	header.Parent = card
	ChunkyUI.applyPixelChrome(header, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.WoodMid,
		borderColor = M.BrassGold,
		topInnerHighlight = true,
	})

	headerIconL = Instance.new("Frame")
	headerIconL.Name = "HeaderIconL"
	headerIconL.Size = UDim2.fromOffset(38, 38)
	headerIconL.Position = UDim2.new(0, 16, 0.5, 0)
	headerIconL.AnchorPoint = Vector2.new(0, 0.5)
	headerIconL.BackgroundTransparency = 1
	headerIconL.ZIndex = 45
	headerIconL.Parent = header
	ChunkyUI.attachHudIcon3D(headerIconL, "DailyGiftBox", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 45)

	headerIconR = Instance.new("Frame")
	headerIconR.Name = "HeaderIconR"
	headerIconR.Size = UDim2.fromOffset(38, 38)
	headerIconR.Position = UDim2.new(1, -16, 0.5, 0)
	headerIconR.AnchorPoint = Vector2.new(1, 0.5)
	headerIconR.BackgroundTransparency = 1
	headerIconR.ZIndex = 45
	headerIconR.Parent = header
	ChunkyUI.attachHudIcon3D(headerIconR, "QuestScroll", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 45)

	ChunkyUI.createLabel({
		name = "Title",
		text = "★  HARBOR TUTORIAL COMPLETE!  ★",
		size = UDim2.new(1, -120, 0, 26),
		position = UDim2.new(0.5, 0, 0, 8),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.fromRGB(255, 232, 112),
		textSize = 18,
		font = Palette.Fonts.Banner,
		parent = header,
		zIndex = 46,
		stroke = true,
	})

	ChunkyUI.createLabel({
		name = "Subtitle",
		text = "You've mastered your pier — new Harbor systems are now unlocked!",
		size = UDim2.new(1, -120, 0, 18),
		position = UDim2.new(0.5, 0, 0, 35),
		anchorPoint = Vector2.new(0.5, 0),
		textColor = Color3.fromRGB(224, 242, 250),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = header,
		zIndex = 46,
	})

	-- Unlocked Feature Cards List
	local listWrap = Instance.new("Frame")
	listWrap.Name = "UnlockedFeaturesList"
	listWrap.Size = UDim2.new(1, -32, 0, 218)
	listWrap.Position = UDim2.fromOffset(16, 72)
	listWrap.BackgroundTransparency = 1
	listWrap.ZIndex = 43
	listWrap.Parent = card

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.Padding = UDim.new(0, 10)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = listWrap

	local features = {
		{
			icon = "🎁",
			title = "7-Day Daily Rewards Unlocked!",
			desc = "Claim free daily Cash & Mega Luck Potions from the new Daily button on your dock!",
			accent = Color3.fromRGB(78, 238, 142),
		},
		{
			icon = "📋",
			title = "Daily Harbor Missions Unlocked!",
			desc = "Complete 3 repeatable Daily Quests on your HUD tracker for extra Cash, XP & Pearls!",
			accent = Color3.fromRGB(78, 224, 255),
		},
		{
			icon = "🧭",
			title = "Harbor Story & Open Seas Ready!",
			desc = "Speak with Harbormaster Barnaby at the Plaza to start your Harbor Story chapters!",
			accent = Color3.fromRGB(255, 218, 96),
		},
	}

	table.clear(featureCards)
	for idx, f in ipairs(features) do
		local row = Instance.new("Frame")
		row.Name = "UnlockCard_" .. tostring(idx)
		row.Size = UDim2.new(1, 0, 0, 66)
		row.BackgroundColor3 = M.CardDark
		row.BorderSizePixel = 0
		row.LayoutOrder = idx
		row.ZIndex = 44
		row.Parent = listWrap

		ChunkyUI.applyPixelChrome(row, {
			steps = 1,
			pixelSize = 2,
			bgColor = M.CardDark,
			borderColor = f.accent,
			borderTransparency = 0.28,
		})

		local rScale = Instance.new("UIScale")
		rScale.Scale = 1
		rScale.Parent = row
		table.insert(featureCards, { frame = row, scale = rScale })

		local iconBox = Instance.new("Frame")
		iconBox.Name = "IconBox"
		iconBox.Size = UDim2.fromOffset(46, 46)
		iconBox.Position = UDim2.new(0, 10, 0.5, 0)
		iconBox.AnchorPoint = Vector2.new(0, 0.5)
		iconBox.BackgroundColor3 = Color3.fromRGB(16, 26, 38)
		iconBox.BorderSizePixel = 0
		iconBox.ZIndex = 45
		iconBox.Parent = row
		ChunkyUI.applyPixelChrome(iconBox, {
			steps = 1,
			pixelSize = 2,
			bgColor = Color3.fromRGB(16, 26, 38),
			borderColor = f.accent,
		})
		ChunkyUI.createLabel({
			name = "Emoji",
			text = f.icon,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.new(1, 1, 1),
			textSize = 22,
			font = Palette.Fonts.Heading,
			parent = iconBox,
			zIndex = 46,
		})

		ChunkyUI.createLabel({
			name = "CardTitle",
			text = f.title,
			size = UDim2.new(1, -76, 0, 22),
			position = UDim2.fromOffset(66, 8),
			textColor = f.accent,
			textSize = 14,
			font = Palette.Fonts.Heading,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 46,
			stroke = true,
		})

		local descLbl = ChunkyUI.createLabel({
			name = "CardDesc",
			text = f.desc,
			size = UDim2.new(1, -76, 0, 32),
			position = UDim2.fromOffset(66, 30),
			textColor = Color3.fromRGB(224, 234, 244),
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			yAlign = Enum.TextYAlignment.Top,
			parent = row,
			zIndex = 46,
		})
		descLbl.TextWrapped = true
	end

	-- Bottom CTA Row
	local ctaRow = Instance.new("Frame")
	ctaRow.Name = "CtaRow"
	ctaRow.Size = UDim2.new(1, -32, 0, 52)
	ctaRow.Position = UDim2.new(0, 16, 1, -66)
	ctaRow.BackgroundTransparency = 1
	ctaRow.ZIndex = 44
	ctaRow.Parent = card

	ChunkyUI.createActionButton({
		name = "OpenDailyRewardsBtn",
		text = "🎁  UNLOCK & OPEN DAILY REWARDS",
		variant = "Gold",
		size = UDim2.new(0.62, -6, 1, 0),
		position = UDim2.fromOffset(0, 0),
		textSize = 13,
		parent = ctaRow,
		zIndex = 46,
		onClick = function()
			dismiss(true)
		end,
	})

	ChunkyUI.createActionButton({
		name = "StartExploringBtn",
		text = "START EXPLORING",
		variant = "Secondary",
		size = UDim2.new(0.38, -6, 1, 0),
		position = UDim2.new(0.62, 6, 0, 0),
		textSize = 13,
		parent = ctaRow,
		zIndex = 46,
		onClick = function()
			dismiss(false)
		end,
	})
end

return TutorialCompleteModal
