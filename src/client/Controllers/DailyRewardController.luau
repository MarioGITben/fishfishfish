--!strict

-- 7-Day Daily Rewards Calendar (Cash scaling up to $2,500 + Claimable Luck Potions)
-- & Quick-Drink Luck Potions Shelf — Wood-and-Brass 0px Stepped-Pixel UI!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local Palette = require(Shared.Config.Palette)
local QuestConfig = require(Shared.Config.Quest)

local State = require(script.Parent.Parent.State)
local LoadingScreenController = require(script.Parent.LoadingScreenController)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)

local DailyRewardController = {}

local panelHandle: SidePanel.SidePanelHandle
local statusBannerFrame: Frame
local statusIconSlot: Frame
local statusBannerLbl: TextLabel
local gridHolder: Frame
local potionsHolder: Frame
local activeBoostLbl: TextLabel

local autoPoppedThisSession = false
local autoPopupScheduled = false
local prevQuestStep: number? = nil
local lastSignature = ""
local lastKnownCanClaim: boolean? = nil
local lastKnownBoostActive: boolean? = nil
local lastActionAt = 0

local function evaluateClientDaily(state: any): (boolean, number, number)
	local streak = math.clamp(math.floor(tonumber(state.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)
	local lastClaim = math.max(0, math.floor(tonumber(state.lastDailyClaim) or 0))
	local now = State.getServerNow()
	local totalDays = #DailyRewardsConfig.Days

	if lastClaim <= 0 then
		return true, 1, 0
	end
	local elapsed = math.max(0, now - lastClaim)
	if elapsed < DailyRewardsConfig.ClaimCooldownSeconds then
		return false, (streak % totalDays) + 1, DailyRewardsConfig.ClaimCooldownSeconds - elapsed
	end
	if elapsed > DailyRewardsConfig.StreakGraceSeconds then
		return true, 1, 0
	end
	return true, (streak % totalDays) + 1, 0
end

function DailyRewardController.isClaimable(state: any): boolean
	local canClaim = evaluateClientDaily(state)
	return canClaim
end

local function formatCountdown(sec: number): string
	local s = math.max(0, math.floor(sec))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local r = s % 60
	return string.format("%02d:%02d:%02d", h, m, r)
end

local function formatShortTimer(sec: number): string
	local s = math.max(0, math.floor(sec))
	local m = math.floor(s / 60)
	local r = s % 60
	return string.format("%dm %02ds", m, r)
end

local function clearContainerChildren(container: Instance)
	for _, ch in ipairs(container:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
end

local function clearModalViewports()
	if statusIconSlot then
		clearContainerChildren(statusIconSlot)
	end
	if gridHolder then
		clearContainerChildren(gridHolder)
	end
	if potionsHolder then
		clearContainerChildren(potionsHolder)
	end
	lastSignature = ""
end

local function buildSignature(state: any, canClaim: boolean, nextDay: number, boostActive: boolean): string
	local streak = math.clamp(math.floor(tonumber(state.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)
	local lastClaim = math.max(0, math.floor(tonumber(state.lastDailyClaim) or 0))
	local potions = if type(state.potions) == "table" then state.potions else {}
	local p1 = math.max(0, math.floor(tonumber(potions.LuckPotion) or 0))
	local p2 = math.max(0, math.floor(tonumber(potions.MegaLuckPotion) or 0))
	return string.format("%d|%d|%s|%d|%d|%d|%s", streak, lastClaim, tostring(canClaim), nextDay, p1, p2, tostring(boostActive))
end

local function updateCountdownText(state: any): (boolean, boolean)
	local canClaim, nextDay, remaining = evaluateClientDaily(state)
	local streak = math.clamp(math.floor(tonumber(state.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)

	if statusBannerLbl then
		if canClaim then
			statusBannerLbl.Text = string.format(
				"Day %d Reward Ready! Click below to claim (up to $2,500 + Mega Luck Potions!)",
				nextDay
			)
			statusBannerLbl.TextColor3 = Color3.fromRGB(255, 218, 108)
		else
			statusBannerLbl.Text = string.format(
				"Day %d claimed! Come back in %s for Day %d.",
				math.max(1, streak),
				formatCountdown(remaining),
				nextDay
			)
			statusBannerLbl.TextColor3 = Color3.fromRGB(220, 232, 248)
		end
	end

	local activeBoost = state.activeLuckBoost
	local boostRem = if type(activeBoost) == "table" then math.max(0, math.floor((tonumber(activeBoost.expiresAt) or 0) - os.time())) else 0
	local boostActive = boostRem > 0
	if activeBoostLbl then
		if boostActive then
			local pct = math.floor(((tonumber(activeBoost.bonus) or 0) * 100) + 0.5)
			activeBoostLbl.Text = string.format("+%d%% Luck • %s", pct, formatShortTimer(boostRem))
			activeBoostLbl.Visible = true
		else
			activeBoostLbl.Visible = false
		end
	end

	return canClaim, boostActive
end

local function createStaticStatusPill(parent: Instance, text: string, bgColor: Color3, borderColor: Color3, textColor: Color3, size: UDim2, pos: UDim2, anchor: Vector2?, textSize: number?, z: number)
	local pill = Instance.new("Frame")
	pill.Name = "StatusBadge"
	pill.Size = size
	pill.Position = pos
	if anchor then
		pill.AnchorPoint = anchor
	end
	pill.BackgroundColor3 = bgColor
	pill.BorderSizePixel = 0
	pill.ZIndex = z
	pill.Parent = parent
	ChunkyUI.applyPixelChrome(pill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = bgColor,
		borderColor = borderColor,
		topInnerHighlight = false,
	})
	ChunkyUI.createLabel({
		name = "Label",
		text = text,
		size = UDim2.new(1, -8, 1, -2),
		position = UDim2.fromOffset(4, 1),
		textColor = textColor,
		textSize = textSize or 12,
		font = Palette.Fonts.Body,
		parent = pill,
		zIndex = z + 2,
		stroke = true,
	})
	return pill
end

local function tryFireAction(fn: () -> ())
	local now = os.clock()
	if (now - lastActionAt) < 0.45 then
		return
	end
	lastActionAt = now
	fn()
end

local function rebuild(state: any)
	if not gridHolder or not potionsHolder or not statusIconSlot then
		return
	end

	local canClaim, nextDay = evaluateClientDaily(state)
	local activeBoost = state.activeLuckBoost
	local boostActive = type(activeBoost) == "table" and (tonumber(activeBoost.expiresAt) or 0) > os.time()
	local sig = buildSignature(state, canClaim, nextDay, boostActive)
	if sig == lastSignature then
		updateCountdownText(state)
		return
	end
	lastSignature = sig
	lastKnownCanClaim = canClaim
	lastKnownBoostActive = boostActive

	clearContainerChildren(statusIconSlot)
	clearContainerChildren(gridHolder)
	clearContainerChildren(potionsHolder)

	local M = Palette.HarborModal
	local streak = math.clamp(math.floor(tonumber(state.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)

	-- Refresh top status banner border & 3D icon
	local bannerStroke = statusBannerFrame:FindFirstChildOfClass("UIStroke")
	if bannerStroke then
		bannerStroke.Color = if canClaim then M.BrassGold else M.BrassDark
	end
	ChunkyUI.attachHudIcon3D(
		statusIconSlot,
		if canClaim then "DailyGiftBox" else "DailyClock",
		UDim2.fromScale(1, 1),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		28
	)
	updateCountdownText(state)

	-- Days 1-6: 2 rows x 3 columns (102px tall, 8px gap) + Day 7 Jackpot Wide Banner (88px tall)
	for i, def in ipairs(DailyRewardsConfig.Days) do
		local isToday = canClaim and (def.day == nextDay)
		local isClaimed = (not canClaim and def.day <= streak) or (canClaim and def.day < nextDay)
		local isDay7 = (def.day == 7)

		if isDay7 then
			local jackpotBg = if isToday
				then Color3.fromRGB(168, 122, 34)
				elseif isClaimed then Color3.fromRGB(36, 78, 56)
				else Color3.fromRGB(132, 96, 28)
			local jackpotBorder = if isToday then M.BrassLight elseif isClaimed then Color3.fromRGB(72, 168, 108) else M.BrassGold

			local card = Instance.new("Frame")
			card.Name = "DailyDay_7"
			card.Size = UDim2.new(1, 0, 0, 88)
			card.Position = UDim2.new(0, 0, 0, 218)
			card.BackgroundColor3 = jackpotBg
			card.BorderSizePixel = 0
			card.ZIndex = 27
			card.Parent = gridHolder
			ChunkyUI.applyPixelChrome(card, {
				steps = 1,
				pixelSize = Palette.UI.PixelStep,
				bgColor = jackpotBg,
				borderColor = jackpotBorder,
				topInnerHighlight = true,
			})
			ChunkyUI.addMiniBrassCorners(card, 30, if isToday then M.BrassLight else M.BrassGold)

			local innerRim = Instance.new("Frame")
			innerRim.Name = "JackpotInnerRim"
			innerRim.Size = UDim2.new(1, -10, 1, -10)
			innerRim.Position = UDim2.fromOffset(5, 5)
			innerRim.BackgroundTransparency = 1
			innerRim.ZIndex = 27
			innerRim.Parent = card
			local rimStroke = Instance.new("UIStroke")
			rimStroke.Thickness = 1.2
			rimStroke.Color = if isClaimed then Color3.fromRGB(84, 180, 122) else M.BrassDark
			rimStroke.Transparency = 0.25
			rimStroke.LineJoinMode = Enum.LineJoinMode.Miter
			rimStroke.Parent = innerRim

			local vp, iconCam, restCF, hoverCF = ChunkyUI.attachHudIcon3D(
				card,
				def.icon3D,
				UDim2.fromOffset(72, 72),
				UDim2.new(0, 14, 0.5, 0),
				Vector2.new(0, 0.5),
				28
			)
			local _ = vp

			ChunkyUI.createLabel({
				name = "DayTag",
				text = "👑 DAY 7 JACKPOT",
				size = UDim2.new(1, -248, 0, 18),
				position = UDim2.fromOffset(96, 10),
				textColor = Color3.fromRGB(255, 232, 128),
				textSize = 13,
				font = Palette.Fonts.Heading,
				xAlign = Enum.TextXAlignment.Left,
				parent = card,
				zIndex = 29,
				stroke = true,
			})
			ChunkyUI.createLabel({
				name = "Title",
				text = def.title,
				size = UDim2.new(1, -248, 0, 26),
				position = UDim2.fromOffset(96, 30),
				textColor = Color3.fromRGB(255, 255, 255),
				textSize = 20,
				font = Palette.Fonts.Heading,
				xAlign = Enum.TextXAlignment.Left,
				parent = card,
				zIndex = 29,
				stroke = true,
			})
			ChunkyUI.createLabel({
				name = "Sub",
				text = def.subtitle,
				size = UDim2.new(1, -248, 0, 18),
				position = UDim2.fromOffset(96, 58),
				textColor = Color3.fromRGB(248, 232, 184),
				textSize = 11,
				font = Palette.Fonts.Body,
				xAlign = Enum.TextXAlignment.Left,
				parent = card,
				zIndex = 29,
				stroke = true,
			})

			if isToday then
				local claimBtn = ChunkyUI.createActionButton({
					name = "ClaimBtn",
					text = "CLAIM!",
					variant = "Primary",
					size = UDim2.fromOffset(128, 42),
					position = UDim2.new(1, -14, 0.5, 0),
					anchorPoint = Vector2.new(1, 0.5),
					textSize = 15,
					parent = card,
					zIndex = 30,
					onClick = function()
						tryFireAction(function()
							Net.get("ClaimDailyReward"):FireServer()
						end)
					end,
				})
				if iconCam and restCF and hoverCF then
					claimBtn.MouseEnter:Connect(function()
						TweenService:Create(iconCam, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = hoverCF }):Play()
					end)
					claimBtn.MouseLeave:Connect(function()
						TweenService:Create(iconCam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = restCF }):Play()
					end)
				end
			elseif isClaimed then
				createStaticStatusPill(
					card,
					"✓ CLAIMED",
					Color3.fromRGB(36, 108, 68),
					Color3.fromRGB(92, 212, 138),
					Color3.fromRGB(224, 255, 232),
					UDim2.fromOffset(128, 40),
					UDim2.new(1, -14, 0.5, 0),
					Vector2.new(1, 0.5),
					13,
					29
				)
			else
				createStaticStatusPill(
					card,
					"🔒 LOCKED",
					M.CardDark,
					M.CardBorder,
					M.MutedSlate,
					UDim2.fromOffset(128, 40),
					UDim2.new(1, -14, 0.5, 0),
					Vector2.new(1, 0.5),
					13,
					29
				)
			end
		else
			local col = (i - 1) % 3
			local row = math.floor((i - 1) / 3)

			local cardBg = if isToday
				then Color3.fromRGB(29, 102, 68)
				elseif isClaimed then Color3.fromRGB(22, 56, 52)
				else M.CardBg
			local cardBorder = if isToday
				then M.BrassLight
				elseif isClaimed then Color3.fromRGB(58, 138, 98)
				else M.CardBorder
			local cornerCol = if isToday
				then M.BrassLight
				elseif isClaimed then M.BrassDark
				else M.BrassGold

			local card = Instance.new("Frame")
			card.Name = "DailyDay_" .. tostring(def.day)
			card.Size = UDim2.new(0.324, 0, 0, 100)
			card.Position = UDim2.new(col * 0.338, 0, 0, row * 108)
			card.BackgroundColor3 = cardBg
			card.BorderSizePixel = 0
			card.ZIndex = 27
			card.Parent = gridHolder
			ChunkyUI.applyPixelChrome(card, {
				steps = 1,
				pixelSize = Palette.UI.PixelStep,
				bgColor = cardBg,
				borderColor = cardBorder,
				topInnerHighlight = true,
			})
			ChunkyUI.addMiniBrassCorners(card, 30, cornerCol)

			local _, iconCam, restCF, hoverCF = ChunkyUI.attachHudIcon3D(
				card,
				def.icon3D,
				UDim2.fromOffset(60, 60),
				UDim2.new(0, 8, 0.5, 0),
				Vector2.new(0, 0.5),
				28
			)

			ChunkyUI.createLabel({
				name = "DayTag",
				text = "DAY " .. tostring(def.day),
				size = UDim2.new(1, -80, 0, 20),
				position = UDim2.fromOffset(74, 10),
				textColor = if isToday then Color3.fromRGB(255, 255, 255) elseif isClaimed then Color3.fromRGB(162, 242, 192) else Color3.fromRGB(240, 246, 255),
				textSize = 16,
				font = Palette.Fonts.Heading,
				xAlign = Enum.TextXAlignment.Left,
				parent = card,
				zIndex = 29,
				stroke = true,
			})

			local valLbl = ChunkyUI.createLabel({
				name = "Reward",
				text = def.title,
				size = UDim2.new(1, -80, 0, 18),
				position = UDim2.fromOffset(74, 32),
				textColor = if isToday then Color3.fromRGB(255, 244, 184) else Color3.fromRGB(220, 232, 248),
				textSize = 12,
				font = Palette.Fonts.Body,
				xAlign = Enum.TextXAlignment.Left,
				parent = card,
				zIndex = 29,
				stroke = true,
			})
			valLbl.TextTruncate = Enum.TextTruncate.AtEnd

			if isToday then
				local claimBtn = ChunkyUI.createActionButton({
					name = "ClaimBtn",
					text = "CLAIM!",
					variant = "Primary",
					size = UDim2.new(1, -84, 0, 30),
					position = UDim2.new(0, 74, 1, -10),
					anchorPoint = Vector2.new(0, 1),
					textSize = 13,
					parent = card,
					zIndex = 30,
					onClick = function()
						tryFireAction(function()
							Net.get("ClaimDailyReward"):FireServer()
						end)
					end,
				})
				if iconCam and restCF and hoverCF then
					claimBtn.MouseEnter:Connect(function()
						TweenService:Create(iconCam, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = hoverCF }):Play()
					end)
					claimBtn.MouseLeave:Connect(function()
						TweenService:Create(iconCam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = restCF }):Play()
					end)
				end
			elseif isClaimed then
				createStaticStatusPill(
					card,
					"✓ CLAIMED",
					Color3.fromRGB(36, 108, 68),
					Color3.fromRGB(92, 212, 138),
					Color3.fromRGB(224, 255, 232),
					UDim2.new(1, -84, 0, 28),
					UDim2.new(0, 74, 1, -10),
					Vector2.new(0, 1),
					11,
					29
				)
			else
				createStaticStatusPill(
					card,
					"🔒 LOCKED",
					M.CardDark,
					M.CardBorder,
					M.MutedSlate,
					UDim2.new(1, -84, 0, 28),
					UDim2.new(0, 74, 1, -10),
					Vector2.new(0, 1),
					11,
					29
				)
			end
		end
	end

	-- Bottom "MY LUCK POTIONS" quick-drink shelf (2 side-by-side Wood-and-Brass cards)
	local potions = if type(state.potions) == "table" then state.potions else {}
	for idx, pDef in ipairs(DailyRewardsConfig.Potions) do
		local owned = math.max(0, math.floor(tonumber(potions[pDef.id]) or 0))
		local pCard = Instance.new("Frame")
		pCard.Name = "Potion_" .. pDef.id
		pCard.Size = UDim2.new(0.492, 0, 1, 0)
		pCard.Position = UDim2.new((idx - 1) * 0.508, 0, 0, 0)
		pCard.BackgroundColor3 = M.CardDark
		pCard.BorderSizePixel = 0
		pCard.ZIndex = 27
		pCard.Parent = potionsHolder
		ChunkyUI.applyPixelChrome(pCard, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = M.CardDark,
			borderColor = if owned > 0 then M.BrassGold else M.BrassDark,
			topInnerHighlight = true,
		})
		ChunkyUI.addMiniBrassCorners(pCard, 30, if owned > 0 then M.BrassGold else M.BrassDark)

		local _, iconCam, restCF, hoverCF = ChunkyUI.attachHudIcon3D(
			pCard,
			pDef.icon3D,
			UDim2.fromOffset(52, 52),
			UDim2.new(0, 8, 0.5, 0),
			Vector2.new(0, 0.5),
			28
		)

		local pNameLbl = ChunkyUI.createLabel({
			name = "PName",
			text = string.format("%s (x%d)", pDef.displayName, owned),
			size = UDim2.new(1, -156, 0, 22),
			position = UDim2.fromOffset(64, 14),
			textColor = if owned > 0 then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(196, 210, 228),
			textSize = 14,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = pCard,
			zIndex = 29,
			stroke = true,
		})
		pNameLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local subColor = if pDef.id == "MegaLuckPotion" then Color3.fromRGB(246, 206, 108) else Color3.fromRGB(88, 232, 168)
		ChunkyUI.createLabel({
			name = "PSub",
			text = string.format("%s • %dm%s", pDef.shortLabel, math.floor(pDef.durationSeconds / 60), if boostActive then " (+)" else ""),
			size = UDim2.new(1, -156, 0, 18),
			position = UDim2.fromOffset(64, 38),
			textColor = subColor,
			textSize = 12,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = pCard,
			zIndex = 29,
			stroke = true,
		})

		if owned > 0 then
			local drinkBtn = ChunkyUI.createActionButton({
				name = "DrinkBtn",
				text = "DRINK",
				variant = if pDef.id == "MegaLuckPotion" then "Gold" else "Primary",
				size = UDim2.fromOffset(82, 34),
				position = UDim2.new(1, -10, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				textSize = 12,
				parent = pCard,
				zIndex = 30,
				onClick = function()
					tryFireAction(function()
						Net.get("UsePotion"):FireServer(pDef.id)
					end)
				end,
			})
			if iconCam and restCF and hoverCF then
				drinkBtn.MouseEnter:Connect(function()
					TweenService:Create(iconCam, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = hoverCF }):Play()
				end)
				drinkBtn.MouseLeave:Connect(function()
					TweenService:Create(iconCam, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = restCF }):Play()
				end)
			end
		else
			createStaticStatusPill(
				pCard,
				"NONE",
				Color3.fromRGB(54, 64, 82),
				M.CardBorder,
				M.MutedSlate,
				UDim2.fromOffset(82, 34),
				UDim2.new(1, -10, 0.5, 0),
				Vector2.new(1, 0.5),
				12,
				29
			)
		end
	end
end

function DailyRewardController.mount(menusGui: ScreenGui)
	local M = Palette.HarborModal

	panelHandle = SidePanel.create({
		menuId = "Daily",
		title = "DAILY REWARDS & POTIONS",
		headerColor = Palette.Colors.HeaderGreen,
		parent = menusGui,
		layout = "Center",
		theme = "WoodBrass",
		maxWidth = 716,
		maxHeight = 560,
		icon3D = "DailyGiftBox",
		headerBadgeText = "Harbor Pier • Daily Check-In",
	})

	local bodyWrap = Instance.new("Frame")
	bodyWrap.Name = "DailyBodyWrap"
	bodyWrap.Size = UDim2.new(1, -16, 1, -8)
	bodyWrap.Position = UDim2.fromOffset(8, 4)
	bodyWrap.BackgroundTransparency = 1
	bodyWrap.ZIndex = 26
	bodyWrap.Parent = panelHandle.body

	-- 1. Top Status Banner
	statusBannerFrame = Instance.new("Frame")
	statusBannerFrame.Name = "StatusBanner"
	statusBannerFrame.Size = UDim2.new(1, 0, 0, 34)
	statusBannerFrame.Position = UDim2.fromOffset(0, 0)
	statusBannerFrame.BackgroundColor3 = M.CardDark
	statusBannerFrame.BorderSizePixel = 0
	statusBannerFrame.ZIndex = 27
	statusBannerFrame.Parent = bodyWrap
	ChunkyUI.applyPixelChrome(statusBannerFrame, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = M.CardDark,
		borderColor = M.BrassDark,
		topInnerHighlight = true,
	})

	statusIconSlot = Instance.new("Frame")
	statusIconSlot.Name = "StatusIconSlot"
	statusIconSlot.Size = UDim2.fromOffset(24, 24)
	statusIconSlot.Position = UDim2.new(0, 10, 0.5, 0)
	statusIconSlot.AnchorPoint = Vector2.new(0, 0.5)
	statusIconSlot.BackgroundTransparency = 1
	statusIconSlot.ZIndex = 28
	statusIconSlot.Parent = statusBannerFrame

	statusBannerLbl = ChunkyUI.createLabel({
		name = "DailyStatus",
		text = "Day 1 Reward Ready! Click below to claim (up to $2,500 + Mega Luck Potions!)",
		size = UDim2.new(1, -48, 1, -4),
		position = UDim2.fromOffset(40, 2),
		textColor = Color3.fromRGB(255, 218, 108),
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = statusBannerFrame,
		zIndex = 28,
		stroke = true,
	})
	statusBannerLbl.TextTruncate = Enum.TextTruncate.AtEnd

	-- 2. Days 1-6 Grid + Day 7 Jackpot Wide Banner
	gridHolder = Instance.new("Frame")
	gridHolder.Name = "DailyGrid"
	gridHolder.Size = UDim2.new(1, 0, 0, 310)
	gridHolder.Position = UDim2.fromOffset(0, 44)
	gridHolder.BackgroundTransparency = 1
	gridHolder.ZIndex = 26
	gridHolder.Parent = bodyWrap

	-- 3. Bottom Potions Section Header + Live Boost Pill
	local potionHeaderRow = Instance.new("Frame")
	potionHeaderRow.Name = "PotionHeaderRow"
	potionHeaderRow.Size = UDim2.new(1, 0, 0, 24)
	potionHeaderRow.Position = UDim2.fromOffset(0, 364)
	potionHeaderRow.BackgroundTransparency = 1
	potionHeaderRow.ZIndex = 27
	potionHeaderRow.Parent = bodyWrap

	ChunkyUI.attachHudIcon3D(
		potionHeaderRow,
		"LuckPotionFlask",
		UDim2.fromOffset(20, 20),
		UDim2.new(0, 2, 0.5, 0),
		Vector2.new(0, 0.5),
		28
	)

	ChunkyUI.createLabel({
		name = "PotionHeader",
		text = "MY LUCK POTIONS",
		size = UDim2.fromOffset(146, 22),
		position = UDim2.fromOffset(26, 1),
		textColor = Color3.fromRGB(120, 226, 255),
		textSize = 13,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Left,
		parent = potionHeaderRow,
		zIndex = 28,
		stroke = true,
	})

	ChunkyUI.createLabel({
		name = "PotionSub",
		text = "(Drink anytime for timed Fishing Luck!)",
		size = UDim2.new(1, -310, 0, 22),
		position = UDim2.fromOffset(172, 1),
		textColor = M.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = potionHeaderRow,
		zIndex = 28,
		stroke = true,
	})

	activeBoostLbl = ChunkyUI.createLabel({
		name = "ActiveBoostTimer",
		text = "",
		size = UDim2.fromOffset(140, 22),
		position = UDim2.new(1, -2, 0, 1),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(102, 248, 168),
		textSize = 12,
		font = Palette.Fonts.Heading,
		xAlign = Enum.TextXAlignment.Right,
		parent = potionHeaderRow,
		zIndex = 28,
		stroke = true,
	})
	activeBoostLbl.Visible = false

	-- 4. Potions Shelf (2 side-by-side cards)
	potionsHolder = Instance.new("Frame")
	potionsHolder.Name = "PotionsShelf"
	potionsHolder.Size = UDim2.new(1, 0, 0, 72)
	potionsHolder.Position = UDim2.fromOffset(0, 392)
	potionsHolder.BackgroundTransparency = 1
	potionsHolder.ZIndex = 26
	potionsHolder.Parent = bodyWrap

	local function isAutoPopupBlocked(): boolean
		if LoadingScreenController.isVisible() then
			return true
		end
		local lp = Players.LocalPlayer
		if lp and lp:GetAttribute("_OfflineModalOpen") == true then
			return true
		end
		local ui = UIState.get()
		if ui.activeMenu ~= nil or ui.menuDockOpen or ui.isFishing or ui.isInBoat or ui.isCutscene then
			return true
		end
		return false
	end

	local function scheduleAutoPopup(initialDelay: number)
		if autoPoppedThisSession or autoPopupScheduled then
			return
		end
		autoPopupScheduled = true
		task.spawn(function()
			if initialDelay > 0 then
				task.wait(initialDelay)
			end
			local waitedForBlocker = false
			while (not autoPoppedThisSession) and isAutoPopupBlocked() do
				waitedForBlocker = true
				task.wait(0.2)
			end
			if autoPoppedThisSession then
				autoPopupScheduled = false
				return
			end
			if waitedForBlocker then
				task.wait(0.25)
				while (not autoPoppedThisSession) and isAutoPopupBlocked() do
					task.wait(0.2)
				end
			end
			autoPopupScheduled = false
			if autoPoppedThisSession then
				return
			end
			local latest = State.get()
			local step = tonumber(latest.questStep) or 1
			local canClaim = DailyRewardController.isClaimable(latest)
			if not DailyRewardsConfig.shouldAutoPopup(step, canClaim, autoPoppedThisSession, QuestConfig.CompletedStepIndex) then
				return
			end
			if isAutoPopupBlocked() then
				return
			end
			autoPoppedThisSession = true
			UIState.openMenu("Daily")
		end)
	end

	local function evaluateAutoPopup(st: any)
		if not State.isSynced() then
			return
		end
		local step = tonumber(st.questStep) or 1
		local justFinishedTutorial = prevQuestStep ~= nil
			and prevQuestStep < QuestConfig.CompletedStepIndex
			and step >= QuestConfig.CompletedStepIndex
		prevQuestStep = step
		if DailyRewardsConfig.shouldAutoPopup(step, DailyRewardController.isClaimable(st), autoPoppedThisSession, QuestConfig.CompletedStepIndex) then
			local delaySec = if justFinishedTutorial then 1.1 else 0.75
			scheduleAutoPopup(delaySec)
		end
	end

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Daily" then
			autoPoppedThisSession = true
			rebuild(State.get())
		else
			clearModalViewports()
		end
	end)

	State.onChanged(function(st)
		if UIState.isMenuOpen("Daily") then
			rebuild(st)
		end
		evaluateAutoPopup(st)
	end)

	-- Lightweight 1Hz countdown update (never destroys/recreates ViewportFrames unless claimable/boost state flips!)
	task.spawn(function()
		while true do
			task.wait(1)
			if UIState.isMenuOpen("Daily") then
				local st = State.get()
				local canClaim, boostActive = updateCountdownText(st)
				if canClaim ~= lastKnownCanClaim or boostActive ~= lastKnownBoostActive then
					rebuild(st)
				end
			end
		end
	end)
end

return DailyRewardController
