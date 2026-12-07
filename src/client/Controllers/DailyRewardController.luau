--!strict

-- 7-Day Daily Rewards Calendar (Cash scaling up to $1,000 + Claimable Luck Potions)
-- & Quick-Drink Luck Potions Shelf!

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local DailyRewardsConfig = require(Shared.Config.DailyRewards)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local DailyRewardController = {}

local panelHandle: SidePanel.SidePanelHandle
local statusBannerLbl: TextLabel
local gridHolder: Frame
local potionsHolder: Frame
local joinReminded = false

local function evaluateClientDaily(state: any): (boolean, number, number)
	local streak = math.clamp(math.floor(tonumber(state.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)
	local lastClaim = math.max(0, math.floor(tonumber(state.lastDailyClaim) or 0))
	local now = os.time()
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

local function rebuild(state: any)
	if not gridHolder or not potionsHolder then
		return
	end

	for _, ch in ipairs(gridHolder:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	for _, ch in ipairs(potionsHolder:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end

	local canClaim, nextDay, remaining = evaluateClientDaily(state)
	local streak = math.clamp(math.floor(tonumber(state.dailyStreak) or 0), 0, #DailyRewardsConfig.Days)

	if canClaim then
		statusBannerLbl.Text = string.format("🎁 Day %d Reward Ready! Click below to claim (up to $1,000 + Luck Potions!)", nextDay)
		statusBannerLbl.TextColor3 = Color3.fromRGB(162, 248, 178)
	else
		statusBannerLbl.Text = string.format("⏳ Day %d claimed! Come back in %s for Day %d.", math.max(1, streak), formatCountdown(remaining), nextDay)
		statusBannerLbl.TextColor3 = Color3.fromRGB(255, 224, 132)
	end

	-- 2 Rows of 3 cards (Days 1-6) + Wide Golden Grand Jackpot Banner (Day 7)
	for i, def in ipairs(DailyRewardsConfig.Days) do
		local isToday = canClaim and (def.day == nextDay)
		local isClaimed = (not canClaim and def.day <= streak) or (canClaim and def.day < nextDay)
		local isDay7 = (def.day == 7)

		local card = Instance.new("TextButton")
		card.Name = "DailyDay_" .. tostring(def.day)
		if isDay7 then
			card.Size = UDim2.new(1, -4, 0, 74)
			card.Position = UDim2.new(0, 2, 0, 178)
		else
			local col = (i - 1) % 3
			local row = math.floor((i - 1) / 3)
			card.Size = UDim2.new(0.322, 0, 0, 84)
			card.Position = UDim2.new(col * 0.338, 2, 0, row * 89)
		end
		card.BackgroundColor3 = if isToday
			then Color3.fromRGB(36, 56, 46)
			elseif isClaimed then Color3.fromRGB(24, 34, 32)
			elseif isDay7 then Color3.fromRGB(48, 38, 20)
			else Palette.Colors.DarkCardBg
		card.BorderSizePixel = 0
		card.Text = ""
		card.AutoButtonColor = false
		card.ZIndex = 27
		card.Parent = gridHolder
		ChunkyUI.addCorner(card, UDim.new(0, 10))
		ChunkyUI.addStroke(
			card,
			if isToday then 3.0 else 2.0,
			if isToday then Palette.Colors.Success elseif isDay7 then Palette.Colors.HeaderGold elseif isClaimed then Color3.fromRGB(58, 128, 86) else Palette.Colors.OutlineDark
		)

		local dayTag = ChunkyUI.createLabel({
			name = "DayTag",
			text = if isDay7 then "👑 DAY 7 JACKPOT" else ("DAY " .. tostring(def.day)),
			size = UDim2.new(1, -12, 0, 18),
			position = UDim2.new(0, 6, 0, 4),
			textColor = if isDay7 then Palette.Colors.HeaderGold elseif isToday then Palette.Colors.Success else Palette.Colors.DarkMutedText,
			textSize = 11,
			xAlign = if isDay7 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
			parent = card,
			zIndex = 28,
			stroke = true,
		})
		local _ = dayTag

		if isDay7 then
			ChunkyUI.createLabel({
				name = "Title",
				text = def.icon .. "  " .. def.title,
				size = UDim2.new(1, -134, 0, 26),
				position = UDim2.new(0, 10, 0, 24),
				textColor = Color3.fromRGB(255, 242, 168),
				textSize = 17,
				xAlign = Enum.TextXAlignment.Left,
				parent = card,
				zIndex = 28,
				stroke = true,
			})
			ChunkyUI.createLabel({
				name = "Sub",
				text = def.subtitle,
				size = UDim2.new(1, -134, 0, 18),
				position = UDim2.new(0, 10, 0, 50),
				textColor = Palette.Colors.DarkMutedText,
				textSize = 11,
				xAlign = Enum.TextXAlignment.Left,
				parent = card,
				zIndex = 28,
			})
		else
			ChunkyUI.createLabel({
				name = "Icon",
				text = def.icon,
				size = UDim2.new(1, 0, 0, 26),
				position = UDim2.new(0, 0, 0, 20),
				textColor = Color3.fromRGB(255, 255, 255),
				textSize = 22,
				parent = card,
				zIndex = 28,
			})
			local valLbl = ChunkyUI.createLabel({
				name = "Reward",
				text = def.title,
				size = UDim2.new(1, -8, 0, 18),
				position = UDim2.new(0, 4, 0, 46),
				textColor = Color3.fromRGB(255, 255, 255),
				textSize = 12,
				parent = card,
				zIndex = 28,
				stroke = true,
			})
			valLbl.TextTruncate = Enum.TextTruncate.AtEnd
		end

		local badgeText = if isClaimed then "✓ CLAIMED" elseif isToday then "CLAIM!" else "LOCKED"
		local badgeColor = if isClaimed
			then Color3.fromRGB(48, 128, 76)
			elseif isToday then Palette.Colors.Success
			else Color3.fromRGB(62, 68, 84)

		local pill = Instance.new("Frame")
		pill.Size = if isDay7 then UDim2.fromOffset(112, 38) else UDim2.new(1, -14, 0, 18)
		pill.Position = if isDay7 then UDim2.new(1, -10, 0.5, 0) else UDim2.new(0.5, 0, 1, -4)
		pill.AnchorPoint = if isDay7 then Vector2.new(1, 0.5) else Vector2.new(0.5, 1)
		pill.BackgroundColor3 = badgeColor
		pill.BorderSizePixel = 0
		pill.ZIndex = 28
		pill.Parent = card
		ChunkyUI.addCorner(pill, UDim.new(0, 6))

		ChunkyUI.createLabel({
			name = "Status",
			text = badgeText,
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = if isDay7 then 14 else 10,
			parent = pill,
			zIndex = 29,
			stroke = true,
		})

		if isToday then
			card.Activated:Connect(function()
				Net.get("ClaimDailyReward"):FireServer()
			end)
		end
	end

	-- Bottom "🧪 My Luck Potions" quick-drink shelf!
	local potions = if type(state.potions) == "table" then state.potions else {}
	local activeBoost = state.activeLuckBoost
	local boostActive = type(activeBoost) == "table" and (tonumber(activeBoost.expiresAt) or 0) > os.time()

	for idx, pDef in ipairs(DailyRewardsConfig.Potions) do
		local owned = math.max(0, math.floor(tonumber(potions[pDef.id]) or 0))
		local pCard = ChunkyUI.createPanel({
			name = "Potion_" .. pDef.id,
			size = UDim2.new(0.49, 0, 1, 0),
			position = UDim2.new((idx - 1) * 0.51, 0, 0, 0),
			bgColor = Palette.Colors.DarkCardBg,
			parent = potionsHolder,
			zIndex = 27,
		})
		if owned > 0 then
			ChunkyUI.addStroke(pCard, 2.2, pDef.color)
		end

		ChunkyUI.createLabel({
			name = "PName",
			text = string.format("%s %s (x%d)", pDef.icon, pDef.displayName, owned),
			size = UDim2.new(1, -86, 0, 22),
			position = UDim2.new(0, 8, 0, 6),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 13,
			xAlign = Enum.TextXAlignment.Left,
			parent = pCard,
			zIndex = 28,
			stroke = true,
		})

		ChunkyUI.createLabel({
			name = "PSub",
			text = string.format("%s • %dm%s", pDef.shortLabel, math.floor(pDef.durationSeconds / 60), if boostActive then " (Extends!)" else ""),
			size = UDim2.new(1, -86, 0, 20),
			position = UDim2.new(0, 8, 0, 28),
			textColor = pDef.color,
			textSize = 11,
			xAlign = Enum.TextXAlignment.Left,
			parent = pCard,
			zIndex = 28,
		})

		ChunkyUI.createGlossyButton({
			name = "DrinkBtn",
			text = if owned > 0 then "DRINK" else "NONE",
			size = UDim2.fromOffset(72, 36),
			position = UDim2.new(1, -8, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			color = if owned > 0 then pDef.color else Color3.fromRGB(68, 74, 88),
			textSize = 12,
			parent = pCard,
			zIndex = 29,
			onClick = if owned > 0 then function()
				Net.get("UsePotion"):FireServer(pDef.id)
			end else nil,
		})
	end
end

function DailyRewardController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Daily",
		title = "Daily Rewards & Potions",
		icon = "🎁",
		headerColor = Palette.Colors.Success,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.66,
		heightScale = 0.80,
		maxWidth = 656,
		maxHeight = 478,
	})

	local dailyScroll = Instance.new("ScrollingFrame")
	dailyScroll.Name = "DailyScroll"
	dailyScroll.Size = UDim2.fromScale(1, 1)
	dailyScroll.BackgroundTransparency = 1
	dailyScroll.BorderSizePixel = 0
	dailyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	dailyScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	dailyScroll.ZIndex = 26
	dailyScroll.Parent = panelHandle.body
	ChunkyUI.styleScrollFrame(dailyScroll)

	statusBannerLbl = ChunkyUI.createLabel({
		name = "DailyStatus",
		text = "🎁 Claim daily Cash up to $1,000 + Luck Potions!",
		size = UDim2.new(1, -12, 0, 24),
		position = UDim2.new(0, 4, 0, 2),
		textColor = Color3.fromRGB(162, 248, 178),
		textSize = 13,
		parent = dailyScroll,
		zIndex = 27,
		stroke = true,
	})

	gridHolder = Instance.new("Frame")
	gridHolder.Name = "DailyGrid"
	gridHolder.Size = UDim2.new(1, -8, 0, 256)
	gridHolder.Position = UDim2.new(0, 0, 0, 30)
	gridHolder.BackgroundTransparency = 1
	gridHolder.ZIndex = 26
	gridHolder.Parent = dailyScroll

	ChunkyUI.createLabel({
		name = "PotionHeader",
		text = "🧪 MY LUCK POTIONS (Drink anytime for timed Fishing Luck!)",
		size = UDim2.new(1, -12, 0, 20),
		position = UDim2.new(0, 4, 0, 294),
		textColor = Palette.Colors.HeaderSky,
		textSize = 12,
		xAlign = Enum.TextXAlignment.Left,
		parent = dailyScroll,
		zIndex = 27,
		stroke = true,
	})

	potionsHolder = Instance.new("Frame")
	potionsHolder.Name = "PotionsShelf"
	potionsHolder.Size = UDim2.new(1, -8, 0, 62)
	potionsHolder.Position = UDim2.new(0, 0, 0, 318)
	potionsHolder.BackgroundTransparency = 1
	potionsHolder.ZIndex = 26
	potionsHolder.Parent = dailyScroll

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Daily" then
			rebuild(State.get())
		end
	end)

	State.onChanged(function(st)
		if UIState.isMenuOpen("Daily") then
			rebuild(st)
		end
		-- Smart friendly join reminder once past Tutorial Step 1 when a Daily Reward is waiting!
		if not joinReminded and (tonumber(st.questStep) or 1) >= 2 and DailyRewardController.isClaimable(st) then
			joinReminded = true
			ToastQueue.push({
				text = "🎁 Your Daily Reward is ready to claim! Open Daily [V]",
				color = Palette.Colors.HeaderGold,
				duration = 3.2,
				mergeKey = "DailyJoinReminder",
			})
		end
	end)

	-- Live 1-second timer refresh while Daily modal is open
	task.spawn(function()
		while true do
			task.wait(1)
			if UIState.isMenuOpen("Daily") then
				rebuild(State.get())
			end
		end
	end)
end

return DailyRewardController
