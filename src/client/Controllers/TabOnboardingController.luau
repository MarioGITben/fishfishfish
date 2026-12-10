--!strict

-- Post-Tutorial Beginner Tab Onboarding Controller (DisplayOrder = 38):
-- • Shows a sleek Wood-and-Brass 3-bullet guide the first time a Lv.1-8 player opens each key tab
--   AFTER completing the 5-step Beginner Tutorial (never interrupts tutorial steps!).
-- • Persists via DataService `seenHints` (`TabOnboard_*` + `SkipAllTabGuides`) and is replayable anytime
--   at any level via the `?` header button on SidePanel modals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local OnboardingHints = require(Shared.Config.OnboardingHints)
local Palette = require(Shared.Config.Palette)
local QuestConfig = require(Shared.Config.Quest)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local UIState = require(script.Parent.Parent.UI.UIState)
local EffectsController = require(script.Parent.EffectsController)
local QuestController = require(script.Parent.QuestController)

local localPlayer = Players.LocalPlayer

local TabOnboardingController = {}

local onboardGui: ScreenGui? = nil
local backdrop: TextButton? = nil
local currentSpec: OnboardingHints.OnboardingGuideSpec? = nil
local lastHandledMenu: string? = nil

local function hideCard()
	if backdrop then
		backdrop.Visible = false
	end
	currentSpec = nil
end

local function ensureGui(): TextButton
	if backdrop and backdrop.Parent then
		return backdrop
	end

	local pg = localPlayer:WaitForChild("PlayerGui")
	local sg = Instance.new("ScreenGui")
	sg.Name = "HarborTabOnboardingGui"
	sg.ResetOnSpawn = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.DisplayOrder = 38
	sg.Parent = pg
	onboardGui = sg

	local bd = Instance.new("TextButton")
	bd.Name = "OnboardingBackdrop"
	bd.Size = UDim2.fromScale(1, 1)
	bd.BackgroundColor3 = Palette.Colors.BackdropSea
	bd.BackgroundTransparency = 0.42
	bd.BorderSizePixel = 0
	bd.Text = ""
	bd.AutoButtonColor = false
	bd.Modal = true
	bd.Visible = false
	bd.ZIndex = 40
	bd.Parent = sg
	backdrop = bd
	return bd
end

function TabOnboardingController.showForMenu(menuId: string, force: boolean?)
	local spec = OnboardingHints.ByMenuId[menuId]
	if not spec then
		return
	end

	if not force then
		local st = State.get()
		local step = tonumber(st.questStep) or 1
		local lvl = math.max(1, math.floor(tonumber(st.level) or 1))
		local seen = if type(st.seenHints) == "table" then st.seenHints else {}
		if step <= #QuestConfig.Steps then
			return
		end
		if lvl > 8 then
			return
		end
		if seen.SkipAllTabGuides == true or seen[spec.hintId] == true then
			return
		end
	end

	local bd = ensureGui()
	for _, ch in ipairs(bd:GetChildren()) do
		ch:Destroy()
	end

	currentSpec = spec
	local hasGuideBtn = (type(spec.guideTargetId) == "string" and spec.guideTargetId ~= "")
	local popH = if hasGuideBtn then 318 else 274
	local popW = 424

	local pop = ChunkyUI.createWoodBrassPopup({
		name = "TabOnboardingCard",
		size = UDim2.fromOffset(popW, popH),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		title = spec.title,
		icon3D = spec.icon3D,
		badgeText = spec.badgeText,
		headerHeight = 44,
		showClose = true,
		accentColor = Palette.HarborModal.BrassGold,
		parent = bd,
		zIndex = 42,
		onClose = function()
			EffectsController.playSound("TabSwitch")
			Net.get("MarkHintSeen"):FireServer(spec.hintId)
			hideCard()
		end,
	})

	local function closeAndMark()
		EffectsController.playSound("Click")
		Net.get("MarkHintSeen"):FireServer(spec.hintId)
		hideCard()
	end

	bd.Activated:Connect(closeAndMark)

	-- 3 Scannable Beginner Bullets inside dark-navy cards
	local yCursor = 4
	for idx, line in ipairs(spec.bullets) do
		local row = Instance.new("Frame")
		row.Name = "BulletRow_" .. tostring(idx)
		row.Size = UDim2.new(1, -12, 0, 44)
		row.Position = UDim2.new(0, 6, 0, yCursor)
		row.BackgroundColor3 = Palette.HarborModal.CardDark
		row.BorderSizePixel = 0
		row.ZIndex = 44
		row.Parent = pop.body
		ChunkyUI.applyPixelChrome(row, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.CardDark,
			borderColor = Color3.fromRGB(54, 84, 122),
			topInnerHighlight = true,
		})

		local pip = Instance.new("Frame")
		pip.Size = UDim2.fromOffset(8, 8)
		pip.Position = UDim2.new(0, 12, 0.5, 0)
		pip.AnchorPoint = Vector2.new(0, 0.5)
		pip.Rotation = 45
		pip.BackgroundColor3 = Palette.HarborModal.BrassGold
		pip.BorderSizePixel = 0
		pip.ZIndex = 45
		pip.Parent = row

		local lbl = ChunkyUI.createLabel({
			name = "BulletText",
			text = line,
			size = UDim2.new(1, -34, 1, -6),
			position = UDim2.new(0, 28, 0, 3),
			textColor = Palette.Colors.SailCream,
			textSize = 12,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = row,
			zIndex = 45,
			stroke = true,
		})
		lbl.TextWrapped = true
		yCursor += 50
	end

	-- Optional 1-Tap Merchant Wayfinder Shortcut
	if hasGuideBtn and spec.guideTargetId then
		local guideBtn = ChunkyUI.createActionButton({
			name = "GuideMeThereBtn",
			text = spec.guideButtonText or "🧭 Guide Me There",
			variant = "Gold",
			size = UDim2.new(1, -12, 0, 36),
			position = UDim2.new(0.5, 0, 0, yCursor + 4),
			anchorPoint = Vector2.new(0.5, 0),
			parent = pop.body,
			zIndex = 45,
			onClick = function()
				EffectsController.playSound("TabSwitch")
				Net.get("MarkHintSeen"):FireServer(spec.hintId)
				hideCard()
				UIState.closeMenu()
				QuestController.showCustomGuide(
					spec.guideTargetId :: string,
					"🧭 Follow the 3D arrow to " .. (spec.guideButtonText and string.gsub(spec.guideButtonText, "^🧭 Guide to ", "") or "your destination") .. "!",
					Palette.HarborModal.BrassGold
				)
			end,
		})
		guideBtn.TextSize = 13
		yCursor += 44
	end

	-- Primary GOT IT! Button + Subtle Skip All Tips Link
	local gotItBtn = ChunkyUI.createActionButton({
		name = "GotItBtn",
		text = "GOT IT!",
		variant = "Primary",
		size = UDim2.new(0.56, 0, 0, 38),
		position = UDim2.new(0, 6, 1, -6),
		anchorPoint = Vector2.new(0, 1),
		parent = pop.body,
		zIndex = 45,
		onClick = closeAndMark,
	})
	gotItBtn.TextSize = 14

	local skipAllBtn = Instance.new("TextButton")
	skipAllBtn.Name = "SkipAllTipsBtn"
	skipAllBtn.Size = UDim2.new(0.40, -10, 0, 38)
	skipAllBtn.Position = UDim2.new(1, -6, 1, -6)
	skipAllBtn.AnchorPoint = Vector2.new(1, 1)
	skipAllBtn.BackgroundColor3 = Palette.HarborModal.CardDark
	skipAllBtn.BorderSizePixel = 0
	skipAllBtn.Text = "Skip All Tips"
	skipAllBtn.FontFace = Palette.Fonts.Body
	skipAllBtn.TextSize = 12
	skipAllBtn.TextColor3 = Palette.HarborModal.MutedSlate
	skipAllBtn.AutoButtonColor = false
	skipAllBtn.ZIndex = 45
	skipAllBtn.Parent = pop.body
	ChunkyUI.applyPixelChrome(skipAllBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.CardDark,
		borderColor = Color3.fromRGB(64, 92, 128),
		proxyText = true,
	})
	skipAllBtn.Activated:Connect(function()
		EffectsController.playSound("ToggleOff")
		Net.get("MarkHintSeen"):FireServer("SkipAllTabGuides")
		hideCard()
	end)

	local fitScale = ChunkyUI.computeSafeFitScale(popW, popH, {
		minScale = 0.56,
		maxScale = 1.0,
		sidePad = 12,
		bottomPad = 12,
	})
	bd.Visible = true
	pop.popIn(fitScale)
	EffectsController.playSound("TabSwitch")
end

function TabOnboardingController.Init()
	ensureGui()
	UIState.onChanged(function(snap)
		if snap.hudHidden or not snap.activeMenu then
			lastHandledMenu = snap.activeMenu
			if currentSpec ~= nil then
				hideCard()
			end
			return
		end
		if snap.activeMenu ~= lastHandledMenu then
			lastHandledMenu = snap.activeMenu
			local targetMenu = snap.activeMenu
			task.defer(function()
				if UIState.get().activeMenu == targetMenu then
					TabOnboardingController.showForMenu(targetMenu, false)
				end
			end)
		end
	end)
end

return TabOnboardingController
