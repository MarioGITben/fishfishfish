--!strict

-- Unified Dark-Slate Vibrant Harbor HUD, Missions Panel, Harbor Shop & Settings (Reference Images 2 & 3):
-- • Layer 10 (HarborHudGui, DeviceSafeInsets):
--     Top: compact Money pill (10Hz throttled), Pearls pill (once unlocked), Day/Night Tide chip
--     Sub-Top: Live Golden Tutorial Progress Pill (Steps 1-5) -> seamlessly switches to Next Goal Chip once complete!
--     Mobile Left: compact ☰ Menu tab popping out a 2x3 Chunky Icon-Tile Drawer (hidden on PC!)
--     Mobile Bottom: compact Bag Bar (hidden on PC!)
-- • Layer 25 (HarborMenusGui, DeviceSafeInsets):
--     Center/Right dark-charcoal modals with vibrant glossy striped headers for Shop, Missions, Settings, Bag, Index!
-- • Physical Harbor Shop rule preserved: NO remote Shop button — "Shop Path" shows the 3D guide arrow!
-- • Complete "Can't Buy" feedback on every shop/VIP/mission button + 2D UI Tab Tutorial Arrow coordinator!

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RodsConfig = require(Shared.Config.Rods)
local BagsConfig = require(Shared.Config.Bags)
local NetsConfig = require(Shared.Config.Nets)
local BoatsConfig = require(Shared.Config.Boats)
local BaitConfig = require(Shared.Config.Bait)
local MonetizationConfig = require(Shared.Config.Monetization)
local HarborConfig = require(Shared.Config.Harbor)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local QuestConfig = require(Shared.Config.Quest)
local Progression = require(Shared.Config.Progression)
local WeatherConfig = require(Shared.Config.Weather)
local AudioConfig = require(Shared.Config.Audio)
local Format = require(Shared.Util.Format)
local ShopPreviewBuilder = require(Shared.Util.ShopPreviewBuilder)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local UiArrowTutorial = require(script.Parent.Parent.UI.UiArrowTutorial)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)
local RewardClaimModal = require(script.Parent.Parent.UI.RewardClaimModal)

local BagController = require(script.Parent.BagController)
local IndexController = require(script.Parent.IndexController)
local QuestController = require(script.Parent.QuestController)
local EffectsController = require(script.Parent.EffectsController)
local DailyRewardController = require(script.Parent.DailyRewardController)
local AutoRodController = require(script.Parent.AutoRodController)
local LeaderboardController = require(script.Parent.LeaderboardController)
local TeleportController = require(script.Parent.TeleportController)
local CatchFilterController = require(script.Parent.CatchFilterController)

local HudController = {}

local hudGui: ScreenGui
local menusGui: ScreenGui
local hudRoot: Frame

local moneyPill: Frame
local moneyPillScale: UIScale
local moneyLabel: TextLabel
local levelPill: Frame
local levelPillScale: UIScale
local levelBadgeLabel: TextLabel
local levelLabel: TextLabel
local levelXpFill: Frame
local xpFlashBar: Frame
local autoIdleChipBtn: TextButton
local offlineCapChipBtn: TextButton
local autoCollectLowWarned = false
local autoCollectWasActive = false
local doubleCashPill: Frame
local doubleCashLabel: TextLabel
local doubleCashLowWarned = false
local doubleCashWasActive = false
local pearlsPill: Frame
local pearlsLabel: TextLabel
local potionPill: Frame
local potionLabel: TextLabel
local weatherChipBtn: TextButton
local tideChipBtn: TextButton
local menuBtn: TextButton
local menuBadge: TextLabel
local menuDock: Frame
local dockIndexBadge: TextLabel
local dockMissionBadge: TextLabel
local dockDailyBadge: TextLabel

local bagBarBtn: TextButton
local bagFill: Frame
local bagLabel: TextLabel
local bagScale: UIScale

-- Live Starter Tutorial Progress Bar (Steps 1-5 only; smoothly fades out & disappears once complete!)
local nextGoalBtn: TextButton
local nextGoalFill: Frame
local nextGoalText: TextLabel
local wasInTutorialSteps = false
local tutorialHideToken = 0
local tutorialFadeActive = false
local lastBagWarnFull = false

-- Center Harbor Shop Modal (supports Full 6-Tab Harbor Shop OR Bags-Only Bag Merchant view!)
local shopPanel: SidePanel.SidePanelHandle
local shopTabCol: Frame
local shopScroll: ScrollingFrame
local shopConfirmBox: Frame
local shopConfirmLabel: TextLabel
local shopShowroomBox: Frame
local shopShowroomTitle: TextLabel
local shopShowroomVp: ViewportFrame
local showroomCam: Camera? = nil
local showroomCenter = Vector3.zero
local showroomBaseDist = 10
local showroomZoom = 1.0
local showroomYaw = 0.65
local showroomPitch = 0.42
local showroomDragging = false
local showroomLastDragPos = Vector2.zero
local showroomConn: RBXScriptConnection? = nil
local showroomDragMoveConn: RBXScriptConnection? = nil
local showroomDragEndConn: RBXScriptConnection? = nil
local shopTabButtons: { [string]: TextButton } = {}
local shopTabColors: { [string]: Color3 } = {}
local activeShopTab = "Rods"
local shopBagsOnly = false
local lastShopSignature = ""
local pendingShopBuy: { category: string, itemId: string }? = nil

type ShopRowEntry = {
	key: string,
	row: Frame,
	titleLbl: TextLabel,
	subLbl: TextLabel,
	actionBtn: TextButton,
	onClick: (() -> ())?,
	previewTitle: string,
	previewSpec: ShopPreviewBuilder.PreviewSpec?,
}

type ShopBannerEntry = {
	frame: Frame,
	label: TextLabel,
	stroke: UIStroke?,
}

local shopRowCache: { [string]: ShopRowEntry } = {}
local shopBannerCache: { [string]: ShopBannerEntry } = {}

-- Center Missions & Quests Modal (Wood-and-Brass: Questlines + Chapter Drill-Down, Dailies, Bounties & Hot Demand)
type MissionTabId = "Questlines" | "Dailies" | "Bounties"
local missionsPanel: SidePanel.SidePanelHandle
local claimDebounceAt: { [string]: number } = {}
local mState: { [string]: any } = {
	missionsScroll = nil,
	demandDetailLabel = nil,
	bountyDetailLabel = nil,
	lastMissionsSignature = "",
	activeMissionTab = "Questlines",
	selectedQuestlineId = nil,
	missionSearchQuery = "",
	missionTabHandles = {},
	missionTabDots = {},
	missionBreadcrumbBar = nil,
	missionBreadcrumbLbl = nil,
	missionBreadcrumbProgLbl = nil,
	missionBreadcrumbFill = nil,
	missionInspHeaderLbl = nil,
	missionInspVp = nil,
	missionInspTitleLbl = nil,
	missionInspBadgeLbl = nil,
	missionInspDescLbl = nil,
	missionInspProgTrack = nil,
	missionInspProgFill = nil,
	missionInspProgLbl = nil,
	missionInspRewardsRow = nil,
	missionInspActionBtn = nil,
	missionInspActionFn = nil,
	missionLeftHeaderLbl = nil,
	missionRows = {},
	selectedMissionKey = nil,
}

-- Minimal Floating Right-Side "Quests" HUD Tracker (right-aligned text, thin progress bar, color-coded rewards, 1-tap claim!)
type SideQuestRow = {
	btn: TextButton,
	scale: UIScale,
	objLabel: TextLabel,
	barFill: Frame,
	barTrack: Frame,
	rewardLabel: TextLabel,
	actionKind: "ClaimStoryQuest" | "ClaimCompanyQuest" | "ClaimMission" | "OpenQuests",
	missionId: string?,
	lastProgressKey: string,
	lastFrac: number,
}
local sideQuestFrame: Frame
local sideQuestScale: UIScale
local sideQuestToggleBtn: TextButton
local sideQuestClaimBadge: TextLabel
local sideQuestDivider: Frame
local sideQuestList: Frame
local sideQuestRows: { SideQuestRow } = {}
local sideQuestCollapsed = false
local sideQuestUserToggled = false
local sideMainHdrLabel: TextLabel? = nil
local sideMainPrevBtn: TextButton? = nil
local sideMainNextBtn: TextButton? = nil
local sideMainDotsLabel: TextLabel? = nil
local sideMainSlotIndex = 1
local sideMainManualHoldUntil = 0
local sideMainLastRotateAt = os.clock()
local sideMainQuestTargetId: "Tutorial" | "HarborStory" | "MessinaCompany" = "HarborStory"
local sideMainLastReadySig = ""
local refreshSideQuestTrackerFn: ((any) -> ())? = nil

-- Right-Side Settings Drawer
local settingsPanel: SidePanel.SidePanelHandle
local sfxToggleBtn: TextButton
local sfxToggleSwitch: { btn: TextButton, setState: (boolean) -> () }? = nil
local musicToggleBtn: TextButton
local shakeToggleBtn: TextButton
local shakeToggleSwitch: { btn: TextButton, setState: (boolean) -> () }? = nil
local autoFishSettingBtn: TextButton
local autoFishToggleSwitch: { btn: TextButton, setState: (boolean) -> () }? = nil
local autoStockSettingBtn: TextButton
local lowVfxToggleBtn: TextButton
local lowVfxDescLabel: TextLabel? = nil
local steerSensBtn: TextButton
local steerSensCard: Frame? = nil

-- Celebratory Animated Level-Up Banner Overlay (DisplayOrder = 33, non-blocking)
local levelUpBanner: Frame
local levelUpBannerScale: UIScale
local levelUpTitleLbl: TextLabel
local levelUpSubLbl: TextLabel
local levelUpToken = 0

-- Big Offline Reward Overlay (DisplayOrder = 35)
local offlineGui: ScreenGui
local offlineBackdrop: TextButton
local offlineModal: Frame
local offlineTimeLabel: TextLabel
local offlineRodValLabel: TextLabel
local offlineNetValLabel: TextLabel
local offlineStallValLabel: TextLabel
local offlineSummaryLabel: TextLabel
local offlineCapHintLabel: TextLabel

-- 10Hz throttled money counter + smooth HUD XP count-up & multi-level wraparound animation
local moneyInitialized = false
local displayedMoney = 0
local targetMoney = 0
local moneyAccum = 0

local xpInitialized = false
local displayedLevel = 1
local displayedXp = 0
local targetLevel = 1
local targetXp = 0
local xpWrapFlashUntil = 0
local xpWasClimbing = false

type HudPopState = {
	label: TextLabel?,
	total: number,
	token: number,
	lastAt: number,
}
local moneyPopState: HudPopState = { label = nil, total = 0, token = 0, lastAt = 0 }
local xpPopState: HudPopState = { label = nil, total = 0, token = 0, lastAt = 0 }

local function pulseTopPill(scaleObj: UIScale?, peakScale: number)
	if not scaleObj then
		return
	end
	scaleObj.Scale = peakScale
	TweenService:Create(scaleObj, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()
end

-- Coalescing floating "+$X" / "+XX XP" pop chip anchored cleanly under its top-bar pill (merges rapid ticks!)
local function showPillDeltaPop(
	pill: Frame?,
	scaleObj: UIScale?,
	popState: HudPopState,
	delta: number,
	formatter: (number) -> string,
	color: Color3,
	peakScale: number
)
	if not pill or delta <= 0 then
		return
	end
	local now = os.clock()
	if popState.label and popState.label.Parent and (now - popState.lastAt) <= 0.45 then
		popState.total += delta
	else
		if popState.label and popState.label.Parent then
			popState.label:Destroy()
		end
		popState.total = delta
		local lbl = ChunkyUI.createLabel({
			name = "DeltaPop",
			text = formatter(popState.total),
			size = UDim2.fromOffset(124, 22),
			position = UDim2.new(0.5, 0, 1, 14),
			anchorPoint = Vector2.new(0.5, 0.5),
			textColor = color,
			textSize = 14,
			font = Palette.Fonts.Banner,
			parent = pill,
			zIndex = 24,
			stroke = true,
		})
		popState.label = lbl
	end

	popState.lastAt = now
	popState.token += 1
	local myToken = popState.token
	local lbl = popState.label :: TextLabel
	lbl.Text = formatter(popState.total)
	lbl.TextTransparency = 0
	local st = lbl:FindFirstChildOfClass("UIStroke")
	if st then
		st.Transparency = 0
	end
	local isBottomBar = (pill == levelPill)
	lbl.Position = if isBottomBar then UDim2.new(0.5, 0, 0, -14) else UDim2.new(0.5, 0, 1, 18)
	pulseTopPill(scaleObj, peakScale)

	TweenService:Create(lbl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = if isBottomBar then UDim2.new(0.5, 0, 0, -38) else UDim2.new(0.5, 0, 0.4, 0),
		TextTransparency = 1,
	}):Play()
	if st then
		TweenService:Create(st, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()
	end
	task.delay(0.88, function()
		if popState.token == myToken and popState.label == lbl then
			if lbl.Parent then
				lbl:Destroy()
			end
			popState.label = nil
			popState.total = 0
		end
	end)
end

-- Flying golden star orbs into LevelPill on big XP gains (>= 40 XP, i.e., Rare+ catches!)
local function spawnFlyingXpOrbs(xpGain: number)
	if not hudGui or not levelPill or xpGain < 40 then
		return
	end
	local guiPos = hudGui.AbsolutePosition
	local pillCenter = levelPill.AbsolutePosition + levelPill.AbsoluteSize * 0.5 - guiPos
	local orbCount = if xpGain >= 200 then 5 elseif xpGain >= 80 then 4 else 3
	for i = 1, orbCount do
		local orb = ChunkyUI.createLabel({
			name = "XpOrb_" .. tostring(i),
			text = "⭐",
			size = UDim2.fromOffset(22, 22),
			position = UDim2.fromScale(0.5 + (i - (orbCount + 1) * 0.5) * 0.045, 0.60 + (i % 2) * 0.035),
			anchorPoint = Vector2.new(0.5, 0.5),
			textColor = Palette.Colors.Highlight,
			textSize = 18,
			font = Palette.Fonts.Banner,
			parent = hudGui,
			zIndex = 26,
			stroke = true,
		})
		local dur = 0.40 + i * 0.055
		TweenService:Create(orb, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(pillCenter.X, pillCenter.Y),
			TextTransparency = 0.2,
		}):Play()
		task.delay(dur, function()
			if orb.Parent then
				orb:Destroy()
			end
			if i == orbCount then
				pulseTopPill(levelPillScale, 1.15)
			end
		end)
	end
end

local function renderLevelDisplay(_isClimbing: boolean, _isWrapFlash: boolean)
	if not levelLabel or not levelXpFill then
		return
	end
	local lvl = math.clamp(math.floor(displayedLevel), 1, Progression.MaxLevel)
	if levelBadgeLabel then
		levelBadgeLabel.Text = if lvl >= Progression.MaxLevel
		then string.format('LV. %d <font color="#F6C84A">MAX</font>', lvl)
		else string.format("LV. %d", lvl)
	end
	if lvl >= Progression.MaxLevel then
		levelLabel.Text = "100%"
		levelXpFill.Size = UDim2.fromScale(1, 1)
		levelXpFill.BackgroundColor3 = Palette.Colors.HeaderGold
	else
		local need = math.max(1, Progression.xpForNextLevel(lvl))
		local shownXp = math.clamp(math.floor(displayedXp + 0.5), 0, need)
		local pct = math.clamp(math.floor((shownXp / need) * 100 + 0.5), 0, 100)
		levelLabel.Text = string.format("%d%%", pct)
		levelXpFill.Size = UDim2.fromScale(math.clamp(shownXp / need, 0, 1), 1)
		levelXpFill.BackgroundColor3 = Palette.Colors.Highlight
	end
end

local function countDiscoveredFish(state: any): number
	local n = 0
	if type(state.index) == "table" then
		for _, e in pairs(state.index) do
			if type(e) == "table" and (e.caught or 0) > 0 then
				n += 1
			end
		end
	end
	return n
end

function HudController.getClaimableMissionCount(state: any): number
	local count = 0
	-- Count active Progressive Harbor Story Quest if post-tutorial & ready to claim!
	local curStepIdx = tonumber(state.questStep) or 1
	if curStepIdx > #QuestConfig.Steps then
		local sqIdx = math.max(1, math.floor(tonumber(state.storyQuestIndex) or 1))
		local sq = QuestConfig.StoryQuests[sqIdx]
		if sq then
			local _, _, sqReady = QuestConfig.getStoryProgress(sq, state)
			if sqReady then
				count += 1
			end
		end
		local cqIdx = math.max(1, math.floor(tonumber(state.companyQuestIndex) or 1))
		local cq = QuestConfig.CompanyQuests[cqIdx]
		if cq then
			local _, _, cqReady = QuestConfig.getCompanyProgress(cq, state)
			if cqReady then
				count += 1
			end
		end
	end
	local mMap = if type(state.missions) == "table" then state.missions else {}
	local cMap = if type(state.missionCompletions) == "table" then state.missionCompletions else {}
	local maxDaily = QuestConfig.MaxDailyRepeats
	for _, m in ipairs(QuestConfig.RepeatableMissions) do
		local done = math.clamp(math.floor(tonumber(cMap[m.id]) or 0), 0, maxDaily)
		if done < maxDaily and (tonumber(mMap[m.id]) or 0) >= m.target then
			count += 1
		end
	end
	return count
end

local function isNextGoalAffordable(state: any): boolean
	local m = tonumber(state.money) or 0
	local p = tonumber(state.pearls) or 0
	local lvl = math.max(1, math.floor(tonumber(state.level) or 1))
	if state.bag == "PocketBucket" then
		return m >= BagsConfig.ById.CanvasSack.price and Progression.isUnlocked("Bag", "CanvasSack", lvl)
	end
	if (tonumber(state.autoRods) or 0) < 1 then
		return m >= HarborConfig.AutoRod.spotPrices[1] and Progression.isUnlocked("AutoRod", 1, lvl)
	end
	if not (state.boats and state.boats.Rowboat) then
		local rb = BoatsConfig.ById.Rowboat
		return m >= rb.price and p >= rb.pearlCost and Progression.isUnlocked("Boat", "Rowboat", lvl)
	end
	if not (state.boats and state.boats.Motorboat) then
		local mb = BoatsConfig.ById.Motorboat
		return m >= mb.price and p >= mb.pearlCost and Progression.isUnlocked("Boat", "Motorboat", lvl)
	end
	if not (state.boats and state.boats.Trawler) then
		local tr = BoatsConfig.ById.Trawler
		return m >= tr.price and p >= tr.pearlCost and countDiscoveredFish(state) >= tr.indexRequired and Progression.isUnlocked("Boat", "Trawler", lvl)
	end
	if not (state.boats and state.boats.SolarYacht) then
		local sy = BoatsConfig.ById.SolarYacht
		return m >= sy.price and p >= sy.pearlCost and countDiscoveredFish(state) >= sy.indexRequired and Progression.isUnlocked("Boat", "SolarYacht", lvl)
	end
	if not (state.boats and state.boats.RoyalSchooner) then
		local rs = BoatsConfig.ById.RoyalSchooner
		return m >= rs.price and p >= rs.pearlCost and countDiscoveredFish(state) >= rs.indexRequired and Progression.isUnlocked("Boat", "RoyalSchooner", lvl)
	end
	return false
end

local function showClientError(msg: string)
	ToastQueue.push({
		text = msg,
		color = Palette.Colors.DangerAlert,
		duration = 2.4,
		mergeKey = "ClientShopErr",
		channel = "Center",
	})
end

-- Shared updater for Top-Right Merged ⚡ Auto-Idle (Timer + Pass-Gated Toggle) & Tiny Offline Cap Chip (beside Day/Night TideChip!)
local function refreshPassTimerChip(state: any)
	local curLvl = math.max(1, math.floor(tonumber(state.level) or 1))
	local offCap = math.max(2, math.floor(tonumber(state.offlineCapHours) or 2))
	local unlocked = Progression.isUnlocked("Automation", "AutoCollectCash", curLvl)
	local nowSec = os.time()
	local acRem = math.max(0, (tonumber(state.autoCollectExpiresAt) or 0) - nowSec)
	local maxSec = HarborConfig.AutoCollectPasses.maxDurationSeconds
	local minBuf = HarborConfig.AutoCollectPasses.minAddBufferSeconds
	local s = if type(state.settings) == "table" then state.settings else nil
	local idleOn = (not s) or (s.autoStock ~= false)

	local isPC = InputMode.isPC()
	local G = Palette.HudGlass
	if offlineCapChipBtn then
		offlineCapChipBtn.Visible = isPC
		offlineCapChipBtn.Text = string.format("⏱ Off %dh", offCap)
		offlineCapChipBtn.BackgroundColor3 = G.Bg
	end

	if not autoIdleChipBtn then
		return
	end
	autoIdleChipBtn.Visible = isPC
	if not unlocked then
		autoIdleChipBtn.Text = string.format("🔒 Auto-Idle (Lv.%d)", Progression.getRequiredLevel("Automation", "AutoCollectCash"))
		autoIdleChipBtn.BackgroundColor3 = G.BgDark
		autoIdleChipBtn.Size = UDim2.fromOffset(146, 34)
	elseif acRem <= 0 then
		autoIdleChipBtn.Text = '⚡ Auto-Idle: <font color="#FF7272">OFF</font>'
		autoIdleChipBtn.BackgroundColor3 = G.Bg
		autoIdleChipBtn.Size = UDim2.fromOffset(132, 34)
	else
		local hrs = math.floor(acRem / 3600)
		local mins = math.floor((acRem % 3600) / 60)
		local secs = acRem % 60
		local tStr = if hrs > 0 then string.format("%dh %02dm", hrs, mins) else string.format("%dm %02ds", mins, secs)
		local nearMax = acRem >= (maxSec - minBuf)
		local lowTime = acRem <= 900
		if not idleOn then
			autoIdleChipBtn.Text = '⏸ Auto-Idle: <font color="#A8B8CC">PAUSED</font> • ' .. tStr
			autoIdleChipBtn.BackgroundColor3 = G.Bg
			autoIdleChipBtn.Size = UDim2.fromOffset(172, 34)
		elseif nearMax then
			autoIdleChipBtn.Text = '⚡ Auto-Idle: <font color="#66F5A2">MAX</font> • ' .. tStr
			autoIdleChipBtn.BackgroundColor3 = Color3.fromRGB(18, 56, 44)
			autoIdleChipBtn.Size = UDim2.fromOffset(172, 34)
		elseif lowTime then
			autoIdleChipBtn.Text = '⚡ Auto-Idle: <font color="#FFBA52">' .. tStr .. '!</font>'
			autoIdleChipBtn.BackgroundColor3 = Color3.fromRGB(58, 38, 18)
			autoIdleChipBtn.Size = UDim2.fromOffset(160, 34)
		else
			autoIdleChipBtn.Text = '⚡ Auto-Idle: <font color="#66F5A2">ON</font> • ' .. tStr
			autoIdleChipBtn.BackgroundColor3 = Color3.fromRGB(16, 48, 42)
			autoIdleChipBtn.Size = UDim2.fromOffset(168, 34)
		end
	end
end

-- Coordinates the single active 2D Bouncing UI Tutorial Arrow across Shop, Index, Missions & HUD tabs!
local function refreshUiTutorialArrow()
	local st = State.get()
	local snap = UIState.get()
	-- Preserve the Inventory Rare Fish Lock Coach Mark while the player is locking their Rare+ fish!
	if snap.activeMenu == "Bag" and string.sub(UiArrowTutorial.getActiveKey() or "", 1, 12) == "FishLockBtn_" then
		return
	end
	local isPC = InputMode.isPC()
	local stepIdx = tonumber(st.questStep) or 1
	local curStep = QuestConfig.Steps[stepIdx]
	local claimableIndex = IndexController.getClaimableCount(st)
	local claimableMissions = HudController.getClaimableMissionCount(st)

	-- 1. Harbor Shop open during Tutorial Step 4 (Buy Canvas Sack) -> point at Bags tab, then Buy button!
	if snap.activeMenu == "Shop" and curStep and curStep.id == "BuyBag" then
		if activeShopTab ~= "Bags" then
			UiArrowTutorial.pointAt("ShopTab_Bags", "BAGS!")
		else
			UiArrowTutorial.pointAt("ShopBuy_CanvasSack", "BUY!")
		end
		return
	end

	-- 2. Fish Index open with claimable milestone -> point straight at CLAIM ALL!
	if snap.activeMenu == "Index" and claimableIndex > 0 then
		UiArrowTutorial.pointAt("IndexClaimAll", "CLAIM!")
		return
	end

	-- 3. Missions open with claimable mission -> point straight at first CLAIM button!
	if snap.activeMenu == "Quests" and claimableMissions > 0 then
		UiArrowTutorial.pointAt("MissionClaimBtn", "CLAIM!")
		return
	end

	-- 4. Closed HUD: point at Missions tab if a mission reward is ready to claim!
	if not snap.hudDimmed and claimableMissions > 0 then
		if isPC then
			UiArrowTutorial.pointAt("PcTabMissions", "CLAIM!")
		elseif snap.menuDockOpen then
			UiArrowTutorial.pointAt("MobileDockMissions", "CLAIM!")
		else
			UiArrowTutorial.pointAt("MobileMenuBtn", "MISSION!")
		end
		return
	end

	-- 5. Closed HUD: point at Index tab if a Fish Index milestone reward is ready!
	if not snap.hudDimmed and claimableIndex > 0 then
		if isPC then
			UiArrowTutorial.pointAt("PcTabIndex", "REWARD!")
		elseif snap.menuDockOpen then
			UiArrowTutorial.pointAt("MobileDockIndex", "REWARD!")
		else
			UiArrowTutorial.pointAt("MobileMenuBtn", "INDEX!")
		end
		return
	end

	UiArrowTutorial.pointAt(nil)
end

local hoveredShopPreview: { cam: Camera, center: Vector3, dist: number, baseDir: Vector3, startT: number }? = nil
local shopHoverSpinConn: RBXScriptConnection? = nil

local function stopShopHoverSpin()
	hoveredShopPreview = nil
	if shopHoverSpinConn then
		shopHoverSpinConn:Disconnect()
		shopHoverSpinConn = nil
	end
end

local function startShopHoverSpin(cam: Camera, center: Vector3, dist: number, baseDir: Vector3)
	hoveredShopPreview = { cam = cam, center = center, dist = dist, baseDir = baseDir, startT = os.clock() }
	if shopHoverSpinConn then
		return
	end
	shopHoverSpinConn = RunService.RenderStepped:Connect(function()
		local cur = hoveredShopPreview
		if not cur or not cur.cam or not cur.cam.Parent then
			stopShopHoverSpin()
			return
		end
		local ang = (os.clock() - cur.startT) * 1.45
		local horiz = Vector3.new(cur.baseDir.X, 0, cur.baseDir.Z)
		local rHoriz = horiz.Magnitude
		local baseAng = math.atan2(horiz.X, horiz.Z) + ang
		local rotDir = Vector3.new(math.sin(baseAng) * rHoriz, cur.baseDir.Y, math.cos(baseAng) * rHoriz).Unit
		cur.cam.CFrame = CFrame.lookAt(cur.center + rotDir * cur.dist, cur.center)
	end)
end

local function updateShowroomCamera()
	if not showroomCam or not showroomCam.Parent then
		return
	end
	local cp = math.cos(showroomPitch)
	local sp = math.sin(showroomPitch)
	local offset = Vector3.new(math.sin(showroomYaw) * cp, sp, math.cos(showroomYaw) * cp) * (showroomBaseDist * showroomZoom)
	showroomCam.CFrame = CFrame.lookAt(showroomCenter + offset, showroomCenter)
end

local function closeShopShowroom()
	showroomDragging = false
	if showroomConn then
		showroomConn:Disconnect()
		showroomConn = nil
	end
	if showroomDragMoveConn then
		showroomDragMoveConn:Disconnect()
		showroomDragMoveConn = nil
	end
	if showroomDragEndConn then
		showroomDragEndConn:Disconnect()
		showroomDragEndConn = nil
	end
	if shopShowroomBox then
		shopShowroomBox.Visible = false
	end
	if shopShowroomVp then
		for _, ch in ipairs(shopShowroomVp:GetChildren()) do
			ch:Destroy()
		end
	end
	showroomCam = nil
end

local function openShopShowroom(title: string, spec: ShopPreviewBuilder.PreviewSpec)
	if not shopShowroomBox or not shopShowroomVp then
		return
	end
	closeShopShowroom()
	stopShopHoverSpin()
	shopConfirmBox.Visible = false
	shopShowroomTitle.Text = "🔍 360° SHOWROOM — " .. title
	shopShowroomBox.Visible = true

	local model, viewDir, zoomMult = ShopPreviewBuilder.build(spec)
	local center, dist, baseDir = ChunkyUI.setViewportModel(shopShowroomVp, model, viewDir, zoomMult)
	showroomCam = shopShowroomVp.CurrentCamera
	showroomCenter = center or Vector3.zero
	showroomBaseDist = dist or 12
	showroomZoom = 1.0
	local bd = baseDir or Vector3.new(0.7, 0.45, -0.55).Unit
	showroomYaw = math.atan2(bd.X, bd.Z)
	showroomPitch = math.clamp(math.asin(math.clamp(bd.Y, -0.95, 0.95)), 0.12, 1.15)
	updateShowroomCamera()

	showroomDragMoveConn = UserInputService.InputChanged:Connect(function(input)
		if not showroomDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local curPos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = curPos - showroomLastDragPos
			showroomLastDragPos = curPos
			showroomYaw -= delta.X * 0.012
			showroomPitch = math.clamp(showroomPitch + delta.Y * 0.009, 0.08, 1.25)
			updateShowroomCamera()
		end
	end)
	showroomDragEndConn = UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			showroomDragging = false
		end
	end)
	showroomConn = RunService.RenderStepped:Connect(function(dt)
		if not shopShowroomBox.Visible then
			closeShopShowroom()
			return
		end
		if not showroomDragging then
			showroomYaw += dt * 0.45
			updateShowroomCamera()
		end
	end)
end

local function getOrUpdateShopBanner(
	cacheKey: string,
	parent: Instance,
	layoutOrder: number,
	height: number,
	text: string,
	rimColor: Color3,
	textColor: Color3
)
	local existing = shopBannerCache[cacheKey]
	if existing and existing.frame.Parent == parent then
		existing.frame.LayoutOrder = layoutOrder
		existing.frame.Size = UDim2.new(1, -6, 0, height)
		existing.frame.Visible = true
		existing.label.Text = text
		existing.label.TextColor3 = textColor
		if existing.stroke then
			existing.stroke.Color = rimColor
		end
		return
	end
	local frame = ChunkyUI.createPanel({
		name = "Banner_" .. cacheKey,
		size = UDim2.new(1, -6, 0, height),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkInnerBg,
		rimColor = rimColor,
		strokeThickness = 2.2,
		parent = parent,
		zIndex = 27,
	})
	frame.LayoutOrder = layoutOrder
	local lbl = ChunkyUI.createLabel({
		name = "BannerText",
		text = text,
		size = UDim2.new(1, -18, 1, -8),
		position = UDim2.new(0, 9, 0, 4),
		textColor = textColor,
		textSize = 12,
		font = Palette.Fonts.Heading,
		parent = frame,
		zIndex = 28,
		stroke = true,
	})
	lbl.TextWrapped = true
	shopBannerCache[cacheKey] = {
		frame = frame,
		label = lbl,
		stroke = frame:FindFirstChildOfClass("UIStroke"),
	}
end

local function createShopRow(
	cacheKey: string,
	parent: Instance,
	layoutOrder: number,
	title: string,
	subtitle: string,
	buttonText: string,
	buttonColor: Color3,
	onClick: (() -> ())?,
	registerArrowKey: string?,
	previewSpec: ShopPreviewBuilder.PreviewSpec?,
	previewAccent: Color3?
): TextButton
	local existing = shopRowCache[cacheKey]
	if existing and existing.row.Parent == parent then
		existing.row.LayoutOrder = layoutOrder
		existing.row.Visible = true
		existing.titleLbl.Text = title
		existing.subLbl.Text = subtitle
		existing.actionBtn.Text = buttonText
		existing.actionBtn.BackgroundColor3 = buttonColor
		existing.onClick = onClick
		existing.previewTitle = title
		if registerArrowKey then
			UiArrowTutorial.registerTarget(registerArrowKey, existing.actionBtn, "Left", "BUY!")
		end
		return existing.actionBtn
	end

	local hasPreview = previewSpec ~= nil
	local row = ChunkyUI.createPanel({
		name = "Row_" .. cacheKey,
		size = UDim2.new(1, -6, 0, if hasPreview then 86 else 74),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = Palette.Colors.DarkCardBg,
		parent = parent,
		zIndex = 27,
	})
	row.LayoutOrder = layoutOrder

	local entry: ShopRowEntry
	local textLeft = 12
	if previewSpec then
		local accentCol = previewAccent or Palette.Colors.HeaderSky
		local box = Instance.new("Frame")
		box.Name = "PreviewBox"
		box.Size = UDim2.fromOffset(68, 68)
		box.Position = UDim2.new(0, 9, 0.5, 0)
		box.AnchorPoint = Vector2.new(0, 0.5)
		box.BackgroundColor3 = Palette.Colors.DarkInnerBg
		box.BorderSizePixel = 0
		box.ClipsDescendants = true
		box.ZIndex = 28
		box.Parent = row
		ChunkyUI.addStroke(box, 2.0, accentCol)
		ChunkyUI.addCardAura(box, accentCol, {
			sunburst = true,
			rarity = "Rare",
			zIndex = 28,
		})

		local vp = Instance.new("ViewportFrame")
		vp.Name = "ModelPreview"
		vp.Size = UDim2.fromScale(0.96, 0.96)
		vp.Position = UDim2.fromScale(0.5, 0.5)
		vp.AnchorPoint = Vector2.new(0.5, 0.5)
		vp.BackgroundTransparency = 1
		vp.ZIndex = 30
		vp.Parent = box

		local model, viewDir, zoomMult = ShopPreviewBuilder.build(previewSpec)
		local center, dist, baseDir = ChunkyUI.setViewportModel(vp, model, viewDir, zoomMult)
		local vpCam = vp.CurrentCamera
		if vpCam and center and dist and baseDir then
			row.MouseEnter:Connect(function()
				startShopHoverSpin(vpCam, center, dist, baseDir)
			end)
			row.MouseLeave:Connect(function()
				if hoveredShopPreview and hoveredShopPreview.cam == vpCam then
					stopShopHoverSpin()
					if vpCam.Parent then
						vpCam.CFrame = CFrame.lookAt(center + baseDir * dist, center)
					end
				end
			end)
		end

		-- Clickable 360° Showroom trigger overlay on every 3D shop preview!
		local inspectBtn = Instance.new("TextButton")
		inspectBtn.Name = "Inspect360Btn"
		inspectBtn.Size = UDim2.fromScale(1, 1)
		inspectBtn.BackgroundTransparency = 1
		inspectBtn.Text = ""
		inspectBtn.ZIndex = 31
		inspectBtn.Parent = box
		inspectBtn.Activated:Connect(function()
			EffectsController.playSound("UiClick")
			openShopShowroom(entry.previewTitle, previewSpec)
		end)

		local badge360 = ChunkyUI.createLabel({
			name = "Badge360",
			text = "360°",
			size = UDim2.fromOffset(30, 14),
			position = UDim2.new(1, -2, 1, -2),
			anchorPoint = Vector2.new(1, 1),
			textColor = Color3.fromRGB(255, 240, 148),
			textSize = 9,
			parent = box,
			zIndex = 32,
			stroke = true,
		})
		badge360.BackgroundTransparency = 0.25
		badge360.BackgroundColor3 = Color3.fromRGB(16, 26, 42)
		textLeft = 88
	end

	local tLbl = ChunkyUI.createLabel({
		name = "Title",
		text = title,
		size = UDim2.new(1, -(textLeft + 132), 0, 24),
		position = UDim2.new(0, textLeft, 0, 9),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
		stroke = true,
	})
	tLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local sLbl = ChunkyUI.createLabel({
		name = "Sub",
		text = subtitle,
		size = UDim2.new(1, -(textLeft + 132), 0, 42),
		position = UDim2.new(0, textLeft, 0, 35),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = row,
		zIndex = 28,
	})
	sLbl.TextWrapped = true

	local btn = ChunkyUI.createGlossyButton({
		name = "Action",
		text = buttonText,
		size = UDim2.fromOffset(116, 46),
		position = UDim2.new(1, -10, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = buttonColor,
		textSize = 14,
		parent = row,
		zIndex = 28,
		onClick = function()
			if entry and entry.onClick then
				entry.onClick()
			end
		end,
	})

	entry = {
		key = cacheKey,
		row = row,
		titleLbl = tLbl,
		subLbl = sLbl,
		actionBtn = btn,
		onClick = onClick,
		previewTitle = title,
		previewSpec = previewSpec,
	}
	shopRowCache[cacheKey] = entry

	if registerArrowKey then
		UiArrowTutorial.registerTarget(registerArrowKey, btn, "Left", "BUY!")
	end
	return btn
end

local function requestShopBuy(category: string, itemId: string, label: string, price: number, customConfirmText: string?)
	local state = State.get()
	local money = tonumber(state.money) or 0
	-- If unaffordable, still fire server so server sends exact canonical ActionError (or confirm only when affordable & >= $2,000!)
	if customConfirmText then
		pendingShopBuy = { category = category, itemId = itemId }
		shopConfirmLabel.Text = customConfirmText
		shopConfirmBox.Visible = true
	elseif price >= 2000 and money >= price then
		pendingShopBuy = { category = category, itemId = itemId }
		shopConfirmLabel.Text = string.format("Buy %s for %s?", label, Format.money(price))
		shopConfirmBox.Visible = true
	else
		Net.get("BuyItem"):FireServer(category, itemId)
	end
end

local function computeShopSignature(state: any): string
	local money = tonumber(state.money) or 0
	local pearls = tonumber(state.pearls) or 0
	local lvl = math.max(1, math.floor(tonumber(state.level) or 1))
	local parts: { string } = {
		activeShopTab,
		if shopBagsOnly then "QM" else "HS",
		tostring(lvl),
	}

	-- Tab-scoped signature + affordability bitmask: earning coins from customer sales NEVER triggers
	-- flickering/reloading unless an item visible on the CURRENT tab actually changes affordability or ownership!
	if activeShopTab == "Rods" then
		table.insert(parts, "EQ:" .. tostring(state.equippedRod or ""))
		table.insert(parts, "IDX:" .. tostring(countDiscoveredFish(state)))
		local rodsMap = if type(state.rods) == "table" then state.rods else {}
		for _, r in ipairs(RodsConfig.List) do
			local owned = if rodsMap[r.id] then "1" else "0"
			local aff = if money >= r.price then "1" else "0"
			table.insert(parts, r.id .. ":" .. owned .. aff)
		end
	elseif activeShopTab == "Bags" then
		table.insert(parts, "BAG:" .. tostring(state.bag or ""))
		for _, b in ipairs(BagsConfig.List) do
			table.insert(parts, b.id .. ":" .. (if money >= b.price then "1" else "0"))
		end
	elseif activeShopTab == "AutoCollect" then
		local acMin = math.floor(math.max(0, (tonumber(state.autoCollectExpiresAt) or 0) - os.time()) / 60)
		table.insert(parts, "ACM:" .. tostring(acMin))
		for _, pk in ipairs(HarborConfig.AutoCollectPasses.Packs) do
			local aff = if money >= pk.price and pearls >= (pk.pearlCost or 0) then "1" else "0"
			table.insert(parts, pk.id .. ":" .. aff)
		end
	elseif activeShopTab == "DoubleCash" then
		local dcMin = math.floor(math.max(0, (tonumber(state.doubleCashExpiresAt) or 0) - os.time()) / 60)
		table.insert(parts, "DCM:" .. tostring(dcMin))
		for _, pk in ipairs(HarborConfig.DoubleCashPasses.Packs) do
			local aff = if money >= pk.price and pearls >= (pk.pearlCost or 0) then "1" else "0"
			table.insert(parts, pk.id .. ":" .. aff)
		end
	elseif activeShopTab == "Boats" then
		table.insert(parts, "EQB:" .. tostring(state.equippedBoat or ""))
		table.insert(parts, "IDX:" .. tostring(countDiscoveredFish(state)))
		local boatsMap = if type(state.boats) == "table" then state.boats else {}
		for _, b in ipairs(BoatsConfig.List) do
			local owned = if boatsMap[b.id] then "1" else "0"
			local aff = if money >= b.price and pearls >= (b.pearlCost or 0) then "1" else "0"
			table.insert(parts, b.id .. ":" .. owned .. aff)
		end
	elseif activeShopTab == "Nets" then
		local offCap = tonumber(state.offlineCapHours) or 2
		table.insert(parts, "OFF:" .. tostring(offCap))
		local netsMap = if type(state.nets) == "table" then state.nets else {}
		local netLvls = if type(state.netLevels) == "table" then state.netLevels else {}
		for _, n in ipairs(NetsConfig.List) do
			local owned = netsMap[n.id] == true
			local nLvl = NetsConfig.clampScoopLevel(netLvls[n.id])
			local nextPrice = if owned then NetsConfig.getNextScoopPrice(n.id, nLvl) else n.price
			local aff = if nextPrice and money >= nextPrice then "1" else "0"
			table.insert(parts, string.format("%s:%s:%d:%s", n.id, if owned then "1" else "0", nLvl, aff))
		end
		for _, upg in ipairs(NetsConfig.OfflineCapUpgrades) do
			if upg.hours == offCap + 1 then
				table.insert(parts, "OFFA:" .. (if money >= upg.price then "1" else "0"))
			end
		end
	elseif activeShopTab == "VIP" then
		local cdRem = math.max(0, MonetizationConfig.CallVipCooldownSeconds - (os.time() - (tonumber(state.lastVipCall) or 0)))
		table.insert(parts, "VIPCD:" .. tostring(if cdRem > 0 then math.ceil(cdRem / 15) else 0))
		table.insert(parts, "VIPA:" .. (if money >= MonetizationConfig.CallVipCashPrice then "1" else "0"))
	end

	return table.concat(parts, "|")
end

local function rebuildShopItems()
	if not shopScroll then
		return
	end
	lastShopSignature = computeShopSignature(State.get())
	local prevCanvasPos = shopScroll.CanvasPosition
	UiArrowTutorial.unregisterTarget("ShopBuy_CanvasSack")

	-- Zero-lag persistent row cache: hide inactive tab rows/banners instead of destroying 3D ViewportFrames!
	for _, entry in pairs(shopRowCache) do
		entry.row.Visible = false
	end
	for _, banner in pairs(shopBannerCache) do
		banner.frame.Visible = false
	end

	-- Highlight active left shop tab
	for tabId, btn in pairs(shopTabButtons) do
		local st = btn:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = if tabId == activeShopTab then Color3.fromRGB(255, 255, 255) else Palette.Colors.OutlineDark
			st.Thickness = if tabId == activeShopTab then 3.2 else 2.4
		end
	end

	local state = State.get()
	local money = tonumber(state.money) or 0
	local pearls = tonumber(state.pearls) or 0
	local order = 0
	local disabledCol = Color3.fromRGB(74, 82, 98)
	local playerLevel = math.max(1, math.floor(tonumber(state.level) or 1))

	-- Unified Active/Inactive Tab Polish + Actionable Notification Dots (Rod Upgrades now live in Inventory -> Rods!)
	local curBagInfo = BagsConfig.ById[state.bag]
	local curBagOrd = if curBagInfo then curBagInfo.order else 1
	local canAffordBag = false
	for _, b in ipairs(BagsConfig.List) do
		if b.order == curBagOrd + 1 and money >= b.price and Progression.isUnlocked("Bag", b.id, playerLevel) then
			canAffordBag = true
			break
		end
	end

	for tId, btn in pairs(shopTabButtons) do
		local accent = shopTabColors[tId] or Palette.Colors.HeaderSky
		ChunkyUI.styleTabButton(btn, tId == activeShopTab, accent, "Left")
		if tId == "Bags" then
			ChunkyUI.setTabDot(btn, canAffordBag, Palette.Colors.Highlight)
		else
			ChunkyUI.setTabDot(btn, false)
		end
	end

	if activeShopTab == "Rods" then
		stopShopHoverSpin()
		local rodLevels = state.rodLevels or {}
		for _, rod in ipairs(RodsConfig.List) do
			order += 1
			local owned = state.rods and state.rods[rod.id]
			local equipped = state.equippedRod == rod.id
			local rLvl = math.clamp(math.floor(tonumber(rodLevels[rod.id]) or 1), 1, RodsConfig.MaxUpgradeLevel)
			local rStats = RodsConfig.getRodStats(rod.id, rLvl)
			local lvlTag = if owned and rLvl >= RodsConfig.MaxUpgradeLevel then " [★MAX]" elseif owned and rLvl > 1 then string.format(" [Lv.%d]", rLvl) else ""
			local rChallenge = RodsConfig.getCatchChallenge("Mythic", rod.id, if owned then rLvl else 1, false)
			local autoSpd = RodsConfig.getAutoFishReelInterval(rod.id, if owned then rLvl else 1)
			local autoTag = string.format(" • 🤖 Auto-Fish %.2fs", autoSpd)
			local sub = string.format("Luck x%.2f • Power x%.2f%s • %s", if owned then rStats.luck else rod.luck, rChallenge.tapPower, autoTag, rod.description)
			local pSpec: ShopPreviewBuilder.PreviewSpec = { kind = "Rod", id = rod.id }
			local pAcc = rod.color or Palette.Colors.HeaderSky
			local cKey = "Rod_" .. rod.id

			if equipped then
				createShopRow(cKey, shopScroll, order, rod.displayName .. lvlTag, sub, "EQUIPPED", disabledCol, function()
					showClientError(rod.displayName .. " is already equipped! Open Inventory → Rods to upgrade it.")
				end, nil, pSpec, pAcc)
			elseif owned then
				createShopRow(cKey, shopScroll, order, rod.displayName .. lvlTag, sub, "EQUIP", Palette.Colors.HeaderSky, function()
					Net.get("EquipRod"):FireServer(rod.id)
				end, nil, pSpec, pAcc)
			elseif (rod :: any).indexRewardOnly then
				local idx = countDiscoveredFish(state)
				createShopRow(
					cKey,
					shopScroll,
					order,
					"★ " .. rod.displayName,
					string.format("Exclusive Index reward! Discover 20 unique fish (%d/20).", idx),
					"20 INDEX",
					Palette.Colors.HeaderPurple,
					function()
						showClientError(string.format("Discover 20 unique fish in your Fish Index to unlock! (%d/20)", idx))
					end,
					nil,
					pSpec,
					Palette.Colors.HeaderPurple
				)
			else
				local reqLvl = Progression.getRequiredLevel("Rod", rod.id)
				local lockMsg = Progression.describeLock("Rod", rod.id, playerLevel)
				if lockMsg then
					createShopRow(
						cKey,
						shopScroll,
						order,
						rod.displayName,
						"🔒 " .. lockMsg .. " • " .. Format.money(rod.price),
						string.format("🔒 LV.%d", reqLvl),
						disabledCol,
						function()
							showClientError(lockMsg .. "!")
						end,
						nil,
						pSpec,
						pAcc
					)
				else
					local canAfford = money >= rod.price
					createShopRow(
						cKey,
						shopScroll,
						order,
						rod.displayName,
						sub,
						Format.money(rod.price),
						if canAfford then Palette.Colors.Success else disabledCol,
						function()
							requestShopBuy("Rod", rod.id, rod.displayName, rod.price)
						end,
						nil,
						pSpec,
						pAcc
					)
				end
			end
		end
	elseif activeShopTab == "Bags" then
		stopShopHoverSpin()
		-- Clear Merchant banner explaining what Bags do
		order += 1
		getOrUpdateShopBanner(
			"BagsInfo",
			shopScroll,
			order,
			38,
			"🎒 Add capacity to your inventory — carry more fish before stocking or selling!",
			Palette.Colors.DockWood,
			Palette.Colors.SailCream
		)

		local currentBag = BagsConfig.ById[state.bag]
		local currentOrder = if currentBag then currentBag.order else 1
		local currentCap = if currentBag then currentBag.capacity else 5
		for _, bag in ipairs(BagsConfig.List) do
			order += 1
			local owned = bag.order <= currentOrder
			local gain = math.max(0, bag.capacity - currentCap)
			local sub = if (not owned and gain > 0)
				then string.format("Add capacity to your inventory (+%d slots • Holds %d fish)", gain, bag.capacity)
				else string.format("Add capacity to your inventory (Holds %d fish)", bag.capacity)
			local pSpec: ShopPreviewBuilder.PreviewSpec = { kind = "Bag", id = bag.id }
			local pAcc = bag.color or Palette.Colors.DockWood
			local cKey = "Bag_" .. bag.id
			if owned then
				createShopRow(cKey, shopScroll, order, bag.displayName, sub, "OWNED", disabledCol, function()
					showClientError("You already own " .. bag.displayName .. " or better!")
				end, nil, pSpec, pAcc)
			else
				local reqLvl = Progression.getRequiredLevel("Bag", bag.id)
				local lockMsg = Progression.describeLock("Bag", bag.id, playerLevel)
				local arrowKey = if bag.id == "CanvasSack" then "ShopBuy_CanvasSack" else nil
				if lockMsg then
					createShopRow(
						cKey,
						shopScroll,
						order,
						bag.displayName,
						"🔒 " .. lockMsg .. " • " .. Format.money(bag.price),
						string.format("🔒 LV.%d", reqLvl),
						disabledCol,
						function()
							showClientError(lockMsg .. "!")
						end,
						arrowKey,
						pSpec,
						pAcc
					)
				else
					local canAfford = money >= bag.price
					createShopRow(
						cKey,
						shopScroll,
						order,
						bag.displayName,
						sub,
						Format.money(bag.price),
						if canAfford then Palette.Colors.Success else disabledCol,
						function()
							requestShopBuy("Bag", bag.id, bag.displayName, bag.price)
						end,
						arrowKey,
						pSpec,
						pAcc
					)
				end
			end
		end
	elseif activeShopTab == "AutoCollect" then
		stopShopHoverSpin()
		local reqLvl = Progression.getRequiredLevel("Automation", "AutoCollectCash")
		local lvlUnlocked = Progression.isUnlocked("Automation", "AutoCollectCash", playerLevel)
		local expAt = tonumber(state.autoCollectExpiresAt) or 0
		local remSec = math.max(0, math.min(HarborConfig.AutoCollectPasses.maxDurationSeconds, expAt - os.time()))
		local maxSec = HarborConfig.AutoCollectPasses.maxDurationSeconds
		local minBuf = HarborConfig.AutoCollectPasses.minAddBufferSeconds
		local atMaxCap = remSec >= (maxSec - minBuf)

		-- Status Banner at top of Quartermaster Auto-Collect tab
		order += 1
		local bannerCol = if not lvlUnlocked
			then Color3.fromRGB(58, 64, 78)
			elseif remSec > 0 then Palette.Colors.Success
			else Palette.Colors.HarborBrass
		local bannerText = if not lvlUnlocked
			then string.format("🔒 Unlocks at Player Lv.%d — Buy Timed Auto-Idle Passes with Cash + Pearls (up to 8h MAX, in-game idle only)!", reqLvl)
			elseif remSec > 0 then string.format("⚡ ACTIVE: %dh %02dm / 8h 00m MAX — In-game Auto-Stock & Auto-Collect Cash active!", math.floor(remSec / 3600), math.floor((remSec % 3600) / 60))
			else "⚡ INACTIVE — Buy a Timed Pass below for in-game idle Auto-Stock & Auto-Collect! (Upgrade Offline Cap at the Harbor Shop.)"
		getOrUpdateShopBanner(
			"AutoCollectStatus",
			shopScroll,
			order,
			50,
			bannerText,
			bannerCol,
			if remSec > 0 then Color3.fromRGB(168, 255, 198) else Palette.Colors.SailCream
		)

		for _, pack in ipairs(HarborConfig.AutoCollectPasses.Packs) do
			order += 1
			local pSpec: ShopPreviewBuilder.PreviewSpec = { kind = "AutoCollect", id = pack.id }
			local pAcc = if pack.id == "AutoCollect8h" then Palette.Colors.HarborBrass elseif pack.id == "AutoCollect4h" then Palette.Colors.HeaderPurple else Palette.Colors.Success
			local cKey = "Auto_" .. pack.id
			local missing = {}
			if not lvlUnlocked then
				table.insert(missing, string.format("🔒 Requires Level %d (you are Lv.%d)", reqLvl, playerLevel))
			end
			if money < pack.price then
				table.insert(missing, Format.money(pack.price - money) .. " more")
			end
			if pearls < pack.pearlCost then
				table.insert(missing, string.format("Needs %d %s (%d/%d)", pack.pearlCost, if pack.pearlCost == 1 then "Pearl" else "Pearls", pearls, pack.pearlCost))
			end
			local canAfford = (#missing == 0) and (not atMaxCap)
			local sub = if atMaxCap
				then "Already maxed at 8h 00m — check back once time runs down!"
				elseif #missing > 0 then table.concat(missing, " • ")
				else pack.description

			if not lvlUnlocked then
				createShopRow(
					cKey,
					shopScroll,
					order,
					pack.displayName,
					sub,
					string.format("🔒 LV.%d", reqLvl),
					disabledCol,
					function()
						showClientError(string.format("Auto-Collect Passes require Level %d (you are Lv.%d)!", reqLvl, playerLevel))
					end,
					nil,
					pSpec,
					pAcc
				)
			elseif atMaxCap then
				createShopRow(
					cKey,
					shopScroll,
					order,
					pack.displayName,
					sub,
					"8H MAX",
					disabledCol,
					function()
						showClientError("Auto-Collect Cash is already maxed at 8 hours!")
					end,
					nil,
					pSpec,
					pAcc
				)
			else
				local btnTxt = string.format("%s\n+%d🦪", Format.money(pack.price), pack.pearlCost)
				createShopRow(
					cKey,
					shopScroll,
					order,
					pack.displayName,
					sub,
					btnTxt,
					if canAfford then Palette.Colors.Success else disabledCol,
					function()
						if not canAfford then
							Net.get("BuyItem"):FireServer("AutoCollectPass", pack.id)
							return
						end
						local actualAdd = math.min(pack.durationSeconds, maxSec - remSec)
						local newTotal = remSec + actualAdd
						local capWarn = if actualAdd < pack.durationSeconds
							then string.format("\n(Caps at 8h MAX: +%dh %02dm added -> %dh %02dm)", math.floor(actualAdd / 3600), math.floor((actualAdd % 3600) / 60), math.floor(newTotal / 3600), math.floor((newTotal % 3600) / 60))
							else string.format("\n(Total active time: %dh %02dm / 8h MAX)", math.floor(newTotal / 3600), math.floor((newTotal % 3600) / 60))
						local confirmMsg = string.format("Buy %s for %s + %d Pearls?%s", pack.displayName, Format.money(pack.price), pack.pearlCost, capWarn)
						requestShopBuy("AutoCollectPass", pack.id, pack.displayName, pack.price, confirmMsg)
					end,
					nil,
					pSpec,
					pAcc
				)
			end
		end
	elseif activeShopTab == "DoubleCash" then
		stopShopHoverSpin()
		local cfg = HarborConfig.DoubleCashPasses
		local expAt = tonumber(state.doubleCashExpiresAt) or 0
		local remSec = math.max(0, math.min(cfg.maxDurationSeconds, expAt - os.time()))
		local maxSec = cfg.maxDurationSeconds
		local minBuf = cfg.minAddBufferSeconds
		local atMaxCap = remSec >= (maxSec - minBuf)

		order += 1
		local bannerCol = if remSec > 0 then Palette.Colors.HeaderGold else Palette.Colors.Success
		local bannerText = if remSec > 0
			then string.format("💰 2× CASH ACTIVE: %dh %02dm / 4h 00m MAX — Market Stall & Coral Bay sales pay DOUBLE!", math.floor(remSec / 3600), math.floor((remSec % 3600) / 60))
			else "💰 2× CASH BOOST — Stack up to 4 hours of DOUBLE cash on every Market Stall & Coral Bay fish sale!"
		getOrUpdateShopBanner(
			"DoubleCashStatus",
			shopScroll,
			order,
			50,
			bannerText,
			bannerCol,
			if remSec > 0 then Color3.fromRGB(255, 240, 148) else Palette.Colors.SailCream
		)

		for _, pack in ipairs(cfg.Packs) do
			order += 1
			local pSpec: ShopPreviewBuilder.PreviewSpec = { kind = "DoubleCash", id = pack.id }
			local pAcc = if pack.id == "DoubleCash2h" then Palette.Colors.HeaderGold elseif pack.id == "DoubleCash1h" then Palette.Colors.HarborBrass else Palette.Colors.Success
			local cKey = "2x_" .. pack.id
			local missing = {}
			if money < pack.price then
				table.insert(missing, Format.money(pack.price - money) .. " more")
			end
			if pearls < pack.pearlCost then
				table.insert(missing, string.format("Needs %d %s (%d/%d)", pack.pearlCost, if pack.pearlCost == 1 then "Pearl" else "Pearls", pearls, pack.pearlCost))
			end
			local canAfford = (#missing == 0) and (not atMaxCap)
			local sub = if atMaxCap
				then "Already maxed at 4h 00m — check back once time runs down!"
				elseif #missing > 0 then table.concat(missing, " • ")
				else pack.description

			if atMaxCap then
				createShopRow(
					cKey,
					shopScroll,
					order,
					pack.displayName,
					sub,
					"4H MAX",
					disabledCol,
					function()
						showClientError("2× Cash Boost is already maxed at 4 hours!")
					end,
					nil,
					pSpec,
					pAcc
				)
			else
				local btnTxt = string.format("%s\n+%d🦪", Format.money(pack.price), pack.pearlCost)
				createShopRow(
					cKey,
					shopScroll,
					order,
					pack.displayName,
					sub,
					btnTxt,
					if canAfford then Palette.Colors.HeaderGold else disabledCol,
					function()
						if not canAfford then
							Net.get("BuyItem"):FireServer("DoubleCashPass", pack.id)
							return
						end
						local actualAdd = math.min(pack.durationSeconds, maxSec - remSec)
						local newTotal = remSec + actualAdd
						local capWarn = if actualAdd < pack.durationSeconds
							then string.format("\n(Caps at 4h MAX: +%dh %02dm added -> %dh %02dm)", math.floor(actualAdd / 3600), math.floor((actualAdd % 3600) / 60), math.floor(newTotal / 3600), math.floor((newTotal % 3600) / 60))
							else string.format("\n(Total active time: %dh %02dm / 4h MAX)", math.floor(newTotal / 3600), math.floor((newTotal % 3600) / 60))
						local confirmMsg = string.format("Buy %s for %s + %d Pearls?%s", pack.displayName, Format.money(pack.price), pack.pearlCost, capWarn)
						requestShopBuy("DoubleCashPass", pack.id, pack.displayName, pack.price, confirmMsg)
					end,
					nil,
					pSpec,
					pAcc
				)
			end
		end
	elseif activeShopTab == "Boats" then
		stopShopHoverSpin()
		local idxCount = countDiscoveredFish(state)
		for _, boat in ipairs(BoatsConfig.List) do
			order += 1
			local owned = state.boats and state.boats[boat.id]
			local equipped = state.equippedBoat == boat.id
			local reqLvl = Progression.getRequiredLevel("Boat", boat.id)
			local lockMsg = Progression.describeLock("Boat", boat.id, playerLevel)
			local pSpec: ShopPreviewBuilder.PreviewSpec = { kind = "Boat", id = boat.id }
			local pAcc = boat.color or Palette.Colors.Success
			local cKey = "Boat_" .. boat.id

			local missing = {}
			if lockMsg then
				table.insert(missing, "🔒 " .. lockMsg)
			end
			if money < boat.price then
				table.insert(missing, Format.money(boat.price - money) .. " more")
			end
			if boat.pearlCost > 0 and pearls < boat.pearlCost then
				table.insert(missing, string.format("Needs %d Pearls (%d/%d)", boat.pearlCost, pearls, boat.pearlCost))
			end
			if boat.indexRequired > 0 and idxCount < boat.indexRequired then
				table.insert(missing, string.format("Needs %d Index (%d/%d)", boat.indexRequired, idxCount, boat.indexRequired))
			end
			local canAfford = (#missing == 0)
			local sub = if owned or canAfford then boat.description else table.concat(missing, " • ")

			if equipped then
				createShopRow(cKey, shopScroll, order, boat.displayName, boat.description, "DOCKED", disabledCol, function()
					showClientError(boat.displayName .. " is already docked at your pier!")
				end, nil, pSpec, pAcc)
			elseif owned then
				createShopRow(cKey, shopScroll, order, boat.displayName, boat.description, "EQUIP", Palette.Colors.HeaderSky, function()
					Net.get("EquipBoat"):FireServer(boat.id)
				end, nil, pSpec, pAcc)
			elseif lockMsg then
				createShopRow(
					cKey,
					shopScroll,
					order,
					boat.displayName,
					sub,
					string.format("🔒 LV.%d", reqLvl),
					disabledCol,
					function()
						showClientError(lockMsg .. "!")
					end,
					nil,
					pSpec,
					pAcc
				)
			else
				local btnTxt = Format.money(boat.price) .. (if boat.pearlCost > 0 then ("\n+" .. tostring(boat.pearlCost) .. "🦪") else "")
				createShopRow(
					cKey,
					shopScroll,
					order,
					boat.displayName,
					sub,
					btnTxt,
					if canAfford then Palette.Colors.Success else disabledCol,
					function()
						requestShopBuy("Boat", boat.id, boat.displayName, boat.price)
					end,
					nil,
					pSpec,
					pAcc
				)
			end
		end
	elseif activeShopTab == "Nets" then
		stopShopHoverSpin()
		local netLvls = if type(state.netLevels) == "table" then state.netLevels else {}
		for _, netInfo in ipairs(NetsConfig.List) do
			order += 1
			local owned = state.nets and state.nets[netInfo.id]
			local pSpec: ShopPreviewBuilder.PreviewSpec = { kind = "Net", id = netInfo.id }
			local pAcc = netInfo.color or Palette.Colors.HeaderGold
			local cKey = "Net_" .. netInfo.id
			if owned then
				local curScoop = NetsConfig.clampScoopLevel(netLvls[netInfo.id])
				local curHaul = NetsConfig.getEffectiveCatchesPerHaul(netInfo.id, curScoop)
				local curIv = NetsConfig.getEffectiveInterval(netInfo.id, curScoop)
				local nextPrice = NetsConfig.getNextScoopPrice(netInfo.id, curScoop)
				local capTag = string.format("Fixed %dh Cap", netInfo.capHours or 4)
				if nextPrice then
					local nextScoop = curScoop + 1
					local nextHaul = NetsConfig.getEffectiveCatchesPerHaul(netInfo.id, nextScoop)
					local nextIv = NetsConfig.getEffectiveInterval(netInfo.id, nextScoop)
					local nextScoopInfo = NetsConfig.getScoopInfo(nextScoop)
					local rarHint = if (nextScoopInfo.rareChance or 0) > 0
						then " • Rare+ chances!"
						elseif (nextScoopInfo.uncommonChance or 0) > 0 then string.format(" • %d%% Uncommon!", math.floor((nextScoopInfo.uncommonChance or 0) * 100 + 0.5))
						else ""
					local title = string.format("%s (Scoop Lv.%d/%d)", netInfo.displayName, curScoop, NetsConfig.MaxScoopLevel)
					local sub = string.format(
						"%s • Now: %d every %.1fs → Next: %d every %.1fs%s",
						capTag,
						curHaul,
						curIv,
						nextHaul,
						nextIv,
						rarHint
					)
					createShopRow(
						cKey,
						shopScroll,
						order,
						title,
						sub,
						"UPG " .. Format.money(nextPrice),
						if money >= nextPrice then Palette.Colors.Success else disabledCol,
						function()
							requestShopBuy("NetUpgrade", netInfo.id, netInfo.displayName .. " Scoop Lv." .. tostring(nextScoop), nextPrice)
						end,
						nil,
						pSpec,
						pAcc
					)
				else
					local title = string.format("%s (★ MAX SCOOP Lv.%d)", netInfo.displayName, NetsConfig.MaxScoopLevel)
					local sub = string.format("%s • MAX Scoop: %d fish every %.1fs (incl. Uncommon & Rare!) into your Bucket!", capTag, curHaul, curIv)
					createShopRow(cKey, shopScroll, order, title, sub, "MAX SCOOP", disabledCol, function()
						showClientError(netInfo.displayName .. " scooping is already maxed out (Lv.5)!")
					end, nil, pSpec, Palette.Colors.HeaderGold)
				end
			else
				local reqLvl = Progression.getRequiredLevel("Net", netInfo.id)
				local lockMsg = Progression.describeLock("Net", netInfo.id, playerLevel)
				if lockMsg then
					createShopRow(
						cKey,
						shopScroll,
						order,
						netInfo.displayName,
						"🔒 " .. lockMsg .. " • " .. Format.money(netInfo.price),
						string.format("🔒 LV.%d", reqLvl),
						disabledCol,
						function()
							showClientError(lockMsg .. "!")
						end,
						nil,
						pSpec,
						pAcc
					)
				else
					createShopRow(
						cKey,
						shopScroll,
						order,
						netInfo.displayName,
						netInfo.description,
						Format.money(netInfo.price),
						if money >= netInfo.price then Palette.Colors.Success else disabledCol,
						function()
							requestShopBuy("Net", netInfo.id, netInfo.displayName, netInfo.price)
						end,
						nil,
						pSpec,
						pAcc
					)
				end
			end
		end

		order += 1
		local currentCap = tonumber(state.offlineCapHours) or 2
		local nextCap = nil
		for _, upg in ipairs(NetsConfig.OfflineCapUpgrades) do
			if upg.hours == currentCap + 1 then
				nextCap = upg
				break
			end
		end
		local capSpec: ShopPreviewBuilder.PreviewSpec = { kind = "OfflineCap", id = tostring(currentCap + 1) }
		if nextCap then
			createShopRow(
				"OfflineCap",
				shopScroll,
				order,
				"Offline Cap: " .. nextCap.label,
				string.format("Raise max offline fishing cap to %dh!", nextCap.hours),
				Format.money(nextCap.price),
				if money >= nextCap.price then Palette.Colors.HeaderSky else disabledCol,
				function()
					requestShopBuy("OfflineCap", tostring(nextCap.hours), "Offline Cap " .. nextCap.label, nextCap.price)
				end,
				nil,
				capSpec,
				Palette.Colors.HeaderSky
			)
		else
			createShopRow("OfflineCap", shopScroll, order, "Offline Cap (MAX 4h)", "Your offline cap is maxed out!", "MAXED", disabledCol, function()
				showClientError("Your offline fishing cap is already maxed at 4 hours!")
			end, nil, capSpec, Palette.Colors.HeaderGold)
		end
	elseif activeShopTab == "VIP" then
		stopShopHoverSpin()
		local cdRem = math.max(0, MonetizationConfig.CallVipCooldownSeconds - (os.time() - (tonumber(state.lastVipCall) or 0)))
		local cdTxt = if cdRem > 0 then string.format(" (Cooldown: %ds)", cdRem) else ""

		order += 1
		local vipPrice = MonetizationConfig.CallVipCashPrice
		local canVipCash = money >= vipPrice and cdRem == 0
		createShopRow(
			"VIP_Call",
			shopScroll,
			order,
			"⭐ Call VIP Buyer",
			"Summon a guaranteed VIP Buyer (+25% tip on your best stocked fish!)" .. cdTxt,
			if cdRem > 0 then (tostring(cdRem) .. "s") else Format.money(vipPrice),
			if canVipCash then Palette.Colors.HeaderGold else disabledCol,
			function()
				Net.get("CallVipCash"):FireServer()
			end,
			nil,
			{ kind = "VIP", id = "CallVip" },
			Palette.Colors.HeaderGold
		)
	end

	shopScroll.CanvasPosition = prevCanvasPos
	refreshUiTutorialArrow()
end

local function buildShopSidePanel()
	shopPanel = SidePanel.create({
		menuId = "Shop",
		title = "Harbor Shop",
		headerColor = Palette.Colors.HeaderGold,
		icon = "⚓",
		parent = menusGui,
		layout = "Center",
		widthScale = 0.68,
		heightScale = 0.80,
		maxWidth = 660,
		maxHeight = 476,
	})

	-- Left vertical category rail (hidden automatically when opened at the plot's Bag Merchant NPC!)
	shopTabCol = Instance.new("Frame")
	shopTabCol.Name = "LeftShopTabs"
	shopTabCol.Size = UDim2.new(0, 96, 1, 0)
	shopTabCol.Position = UDim2.new(0, 0, 0, 0)
	shopTabCol.BackgroundTransparency = 1
	shopTabCol.ZIndex = 26
	shopTabCol.Parent = shopPanel.body

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Vertical
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.Parent = shopTabCol

	local tabs = {
		{ id = "Rods", label = "🎣 Rods", color = Palette.Colors.HeaderSky },
		{ id = "Bags", label = "🎒 Bags", color = Palette.Colors.DockWood },
		{ id = "AutoCollect", label = "⚡ Auto", color = Palette.Colors.HarborBrass },
		{ id = "DoubleCash", label = "💰 2× Cash", color = Palette.Colors.HeaderGold },
		{ id = "Boats", label = "⛵ Boats", color = Palette.Colors.Success },
		{ id = "Nets", label = "🕸 Net", color = Palette.Colors.HeaderGold },
		{ id = "VIP", label = "⭐ VIP", color = Palette.Colors.HeaderPurple },
	}
	for _, tab in ipairs(tabs) do
		local btn = ChunkyUI.createGlossyButton({
			name = "Tab_" .. tab.id,
			text = tab.label,
			size = UDim2.new(1, 0, 0, 44),
			color = tab.color,
			textSize = 13,
			parent = shopTabCol,
			zIndex = 27,
			onClick = function()
				if activeShopTab ~= tab.id then
					EffectsController.playSound("TabSwitch")
				end
				activeShopTab = tab.id
				shopConfirmBox.Visible = false
				rebuildShopItems()
			end,
		})
		shopTabButtons[tab.id] = btn
		shopTabColors[tab.id] = tab.color
		if tab.id == "Bags" then
			UiArrowTutorial.registerTarget("ShopTab_Bags", btn, "Right", "BAGS!")
		end
	end

	shopScroll = Instance.new("ScrollingFrame")
	shopScroll.Size = UDim2.new(1, -104, 1, 0)
	shopScroll.Position = UDim2.new(0, 104, 0, 0)
	shopScroll.BackgroundTransparency = 1
	shopScroll.BorderSizePixel = 0
	shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	shopScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	shopScroll.ZIndex = 26
	shopScroll.Parent = shopPanel.body
	ChunkyUI.styleScrollFrame(shopScroll)

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = shopScroll

	-- Expensive-purchase Confirm overlay (>= $2,000)
	shopConfirmBox = ChunkyUI.createPanel({
		name = "ShopConfirmOverlay",
		size = UDim2.new(1, -24, 0, 168),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = shopPanel.body,
		zIndex = 32,
	})
	shopConfirmBox.Visible = false

	shopConfirmLabel = ChunkyUI.createLabel({
		name = "ConfirmText",
		text = "Confirm purchase?",
		size = UDim2.new(1, -20, 0, 74),
		position = UDim2.new(0, 10, 0, 16),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = shopConfirmBox,
		zIndex = 33,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "CancelBtn",
		text = "CANCEL",
		size = UDim2.fromOffset(118, 46),
		position = UDim2.new(0, 14, 1, -14),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.PanelDark,
		textSize = 16,
		parent = shopConfirmBox,
		zIndex = 33,
		onClick = function()
			shopConfirmBox.Visible = false
			pendingShopBuy = nil
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "ConfirmBtn",
		text = "BUY NOW",
		size = UDim2.new(1, -152, 0, 46),
		position = UDim2.new(1, -14, 1, -14),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = shopConfirmBox,
		zIndex = 33,
		onClick = function()
			if pendingShopBuy then
				Net.get("BuyItem"):FireServer(pendingShopBuy.category, pendingShopBuy.itemId)
			end
			shopConfirmBox.Visible = false
			pendingShopBuy = nil
		end,
	})

	-- Interactive 360° Drag-to-Rotate Showroom Overlay (inspect Boat interiors, decks, rods & gear from any angle!)
	shopShowroomBox = ChunkyUI.createPanel({
		name = "ShopShowroomOverlay",
		size = UDim2.new(1, -8, 1, -8),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Color3.fromRGB(18, 26, 40),
		rimColor = Palette.Colors.HeaderSky,
		parent = shopPanel.body,
		zIndex = 34,
	})
	shopShowroomBox.Visible = false

	shopShowroomTitle = ChunkyUI.createLabel({
		name = "ShowroomTitle",
		text = "🔍 360° SHOWROOM",
		size = UDim2.new(1, -110, 0, 26),
		position = UDim2.new(0, 12, 0, 8),
		textColor = Color3.fromRGB(255, 232, 124),
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		parent = shopShowroomBox,
		zIndex = 36,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "ShowroomCloseBtn",
		text = "CLOSE",
		size = UDim2.fromOffset(86, 30),
		position = UDim2.new(1, -10, 0, 7),
		anchorPoint = Vector2.new(1, 0),
		color = Palette.Colors.DangerAlert,
		textSize = 13,
		parent = shopShowroomBox,
		zIndex = 37,
		onClick = closeShopShowroom,
	})

	local stageFrame = Instance.new("Frame")
	stageFrame.Name = "ShowroomStage"
	stageFrame.Size = UDim2.new(1, -20, 1, -94)
	stageFrame.Position = UDim2.new(0, 10, 0, 42)
	stageFrame.BackgroundColor3 = Color3.fromRGB(12, 20, 34)
	stageFrame.BorderSizePixel = 0
	stageFrame.ClipsDescendants = true
	stageFrame.ZIndex = 35
	stageFrame.Parent = shopShowroomBox
	ChunkyUI.addStroke(stageFrame, 2.0, Palette.Colors.HeaderSky)

	shopShowroomVp = Instance.new("ViewportFrame")
	shopShowroomVp.Name = "ShowroomViewport"
	shopShowroomVp.Size = UDim2.fromScale(1, 1)
	shopShowroomVp.BackgroundTransparency = 1
	shopShowroomVp.ZIndex = 36
	shopShowroomVp.Parent = stageFrame

	local dragArea = Instance.new("TextButton")
	dragArea.Name = "ShowroomDragArea"
	dragArea.Size = UDim2.fromScale(1, 1)
	dragArea.BackgroundTransparency = 1
	dragArea.Text = ""
	dragArea.ZIndex = 37
	dragArea.Parent = stageFrame
	dragArea.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			showroomDragging = true
			showroomLastDragPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)

	ChunkyUI.createLabel({
		name = "ShowroomHint",
		text = "↔ Drag to orbit 360° • Drag ↑↓ to peek inside cabins & upper decks!",
		size = UDim2.new(1, -210, 0, 26),
		position = UDim2.new(0, 12, 1, -38),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 11,
		xAlign = Enum.TextXAlignment.Left,
		parent = shopShowroomBox,
		zIndex = 36,
	})

	ChunkyUI.createGlossyButton({
		name = "ZoomOutBtn",
		text = "−",
		size = UDim2.fromOffset(38, 32),
		position = UDim2.new(1, -152, 1, -10),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.PanelDark,
		textSize = 18,
		parent = shopShowroomBox,
		zIndex = 37,
		onClick = function()
			showroomZoom = math.clamp(showroomZoom + 0.18, 0.55, 1.85)
			updateShowroomCamera()
		end,
	})
	ChunkyUI.createGlossyButton({
		name = "ResetViewBtn",
		text = "RESET",
		size = UDim2.fromOffset(66, 32),
		position = UDim2.new(1, -80, 1, -10),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.HeaderSky,
		textSize = 12,
		parent = shopShowroomBox,
		zIndex = 37,
		onClick = function()
			showroomZoom = 1.0
			showroomPitch = 0.42
			updateShowroomCamera()
		end,
	})
	ChunkyUI.createGlossyButton({
		name = "ZoomInBtn",
		text = "+",
		size = UDim2.fromOffset(38, 32),
		position = UDim2.new(1, -10, 1, -10),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Success,
		textSize = 18,
		parent = shopShowroomBox,
		zIndex = 37,
		onClick = function()
			showroomZoom = math.clamp(showroomZoom - 0.18, 0.55, 1.85)
			updateShowroomCamera()
		end,
	})

	local wasShopOpen = false
	UIState.onChanged(function(snap)
		local isOpen = (snap.activeMenu == "Shop")
		if isOpen and not wasShopOpen then
			shopConfirmBox.Visible = false
			closeShopShowroom()
			if computeShopSignature(State.get()) ~= lastShopSignature then
				rebuildShopItems()
			end
		elseif not isOpen and wasShopOpen then
			closeShopShowroom()
		end
		wasShopOpen = isOpen
	end)
end

-- Compact signature so background Auto-Rod / Customer-Sale StateSyncs NEVER destroy Claim buttons mid-click!
local function computeMissionsSignature(state: any): string
	local curStepIdx = tonumber(state.questStep) or 1
	local curProg = tonumber(state.questProgress) or 0
	local lvl = math.max(1, math.floor(tonumber(state.level) or 1))
	local sqIdx = math.max(1, math.floor(tonumber(state.storyQuestIndex) or 1))
	local sq = QuestConfig.StoryQuests[sqIdx]
	local sqSig = "DONE"
	if sq then
		local sp, st, sr, sl = QuestConfig.getStoryProgress(sq, state)
		sqSig = string.format("%s:%d/%d:%s:%s", sq.id, sp, st, tostring(sr), tostring(sl))
	end
	local cqIdx = math.max(1, math.floor(tonumber(state.companyQuestIndex) or 1))
	local cq = QuestConfig.CompanyQuests[cqIdx]
	local cqSig = "DONE"
	if cq then
		local cp, ct, cr, cl = QuestConfig.getCompanyProgress(cq, state)
		cqSig = string.format("%s:%d/%d:%s:%s", cq.id, cp, ct, tostring(cr), tostring(cl))
	end
	local mMap = if type(state.missions) == "table" then state.missions else {}
	local cMap = if type(state.missionCompletions) == "table" then state.missionCompletions else {}
	local mParts = {}
	for _, m in ipairs(QuestConfig.RepeatableMissions) do
		table.insert(mParts, string.format("%s=%d:%d", m.id, math.min(m.target, tonumber(mMap[m.id]) or 0), math.floor(tonumber(cMap[m.id]) or 0)))
	end
	local bId = if type(state.bounty) == "table" then tostring(state.bounty.fishId or "") else ""
	local dId = tostring(workspace:GetAttribute("InDemandFishId") or "")
	local bonusBit = if state.dailyAllMissionsBonusClaimed == true then "1" else "0"
	return string.format(
		"s%d:%d|L%d|q%d:%s|cq%d:%s|%s|dc%s|b%s|d%s|tab:%s:%s:%s",
		curStepIdx,
		curProg,
		lvl,
		sqIdx,
		sqSig,
		cqIdx,
		cqSig,
		table.concat(mParts, ","),
		bonusBit,
		bId,
		dId,
		tostring(mState.activeMissionTab),
		tostring(mState.selectedQuestlineId or ""),
		tostring(mState.missionSearchQuery)
	)
end

-- Rebuild dynamic Missions Panel: 5-Step Tutorial + 11 Progressive Harbor Chapters (or "Next Quest: ???") + 3 Repeatable Missions + Bounty + In-Demand!
local function applyMissionInspector(key: string)
	local chosen: any = nil
	for _, r in ipairs(mState.missionRows) do
		local isSel = (r.key == key)
		r.card.setSelected(isSel)
		if isSel then
			chosen = r.data
		end
	end
	if not chosen and #mState.missionRows > 0 then
		chosen = mState.missionRows[1].data
		mState.missionRows[1].card.setSelected(true)
		mState.selectedMissionKey = mState.missionRows[1].key
	end
	if not chosen then
		return
	end

	mState.missionInspHeaderLbl.Text = chosen.inspHeader or "DETAILS"
	mState.missionInspTitleLbl.Text = chosen.title or "Mission"
	mState.missionInspBadgeLbl.Text = "  " .. (chosen.badgeText or "ACTIVE") .. "  "
	mState.missionInspBadgeLbl.BackgroundColor3 = chosen.badgeBg or Color3.fromRGB(124, 92, 34)
	mState.missionInspDescLbl.Text = chosen.desc or ""

	if chosen.progCur ~= nil and chosen.progTgt ~= nil then
		mState.missionInspProgTrack.Visible = true
		local frac = math.clamp(chosen.progCur / math.max(1, chosen.progTgt), 0, 1)
		mState.missionInspProgFill.Size = UDim2.fromScale(frac, 1)
		mState.missionInspProgFill.BackgroundColor3 = if frac >= 1 then Palette.Colors.Success else Palette.Colors.HeaderSky
		mState.missionInspProgLbl.Text = string.format("%d / %d", math.floor(chosen.progCur), math.floor(chosen.progTgt))
	else
		mState.missionInspProgTrack.Visible = false
	end

	for _, ch in ipairs(mState.missionInspRewardsRow:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	local rewards = chosen.rewards or {}
	if #rewards > 0 then
		mState.missionInspRewardsRow.Visible = true
		for idx, rw in ipairs(rewards) do
			local tile = ChunkyUI.createInspectorStatTile({
				name = "RewardTile_" .. tostring(idx),
				label = rw.label,
				value = rw.value,
				valueColor = rw.color,
				parent = mState.missionInspRewardsRow,
				zIndex = 29,
				layoutOrder = idx,
			})
			tile.frame.Size = UDim2.new(1 / #rewards, -4, 1, 0)
		end
	else
		mState.missionInspRewardsRow.Visible = false
	end

	if chosen.ctaText and chosen.ctaText ~= "" then
		mState.missionInspActionBtn.Visible = true
		mState.missionInspActionBtn.Text = chosen.ctaText
		mState.missionInspActionBtn.BackgroundColor3 = chosen.ctaColor or Palette.Colors.Success
		mState.missionInspActionFn = chosen.ctaClick
		mState.missionInspActionBtn.Active = (chosen.ctaClick ~= nil)
	else
		mState.missionInspActionBtn.Visible = false
		mState.missionInspActionFn = nil
	end

	if chosen.previewSpec then
		local model, viewDir, zoomMult = ShopPreviewBuilder.build(chosen.previewSpec)
		if model then
			local center, dist, baseDir = ChunkyUI.setViewportModel(mState.missionInspVp, model, viewDir, (zoomMult or 1) * 1.12)
			ChunkyUI.bindViewportDragSpin(mState.missionInspVp, center, dist, baseDir)
		end
	end
end

local function rebuildMissionsPanel(state: any)
	if not mState.missionsScroll or not missionsPanel then
		return
	end
	mState.lastMissionsSignature = computeMissionsSignature(state)
	local prevCanvasPos = mState.missionsScroll.CanvasPosition
	UiArrowTutorial.unregisterTarget("MissionClaimBtn")
	for _, ch in ipairs(mState.missionsScroll:GetChildren()) do
		if ch:IsA("Frame") or ch:IsA("TextLabel") or ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	table.clear(mState.missionRows)

	for tabId, tabHandle in pairs(mState.missionTabHandles) do
		tabHandle.setActive(tabId == mState.activeMissionTab)
	end

	local curStepIdx = tonumber(state.questStep) or 1
	local curProg = tonumber(state.questProgress) or 0
	local curLvl = math.max(1, math.floor(tonumber(state.level) or 1))
	local registeredClaimArrow = false

	-- Check claimable badges for left rail dots
	local sqIdx = math.max(1, math.floor(tonumber(state.storyQuestIndex) or 1))
	local activeSq = QuestConfig.StoryQuests[sqIdx]
	local cqIdx = math.max(1, math.floor(tonumber(state.companyQuestIndex) or 1))
	local activeCq = QuestConfig.CompanyQuests[cqIdx]
	local sqReadyGlobal = false
	if activeSq and curStepIdx > #QuestConfig.Steps then
		local _, _, rdy = QuestConfig.getStoryProgress(activeSq, state)
		sqReadyGlobal = rdy
	end
	local cqReadyGlobal = false
	if activeCq and curStepIdx > #QuestConfig.Steps then
		local _, _, rdy = QuestConfig.getCompanyProgress(activeCq, state)
		cqReadyGlobal = rdy
	end
	if mState.missionTabDots.Questlines then
		mState.missionTabDots.Questlines.Visible = sqReadyGlobal or cqReadyGlobal
	end

	local maxDaily = QuestConfig.MaxDailyRepeats
	local mMap = if type(state.missions) == "table" then state.missions else {}
	local cMap = if type(state.missionCompletions) == "table" then state.missionCompletions else {}
	local anyDailyReady = false
	for _, m in ipairs(QuestConfig.RepeatableMissions) do
		local doneToday = math.clamp(math.floor(tonumber(cMap[m.id]) or 0), 0, maxDaily)
		local prog = math.min(m.target, tonumber(mMap[m.id]) or 0)
		if doneToday < maxDaily and prog >= m.target then
			anyDailyReady = true
			break
		end
	end
	if mState.missionTabDots.Dailies then
		mState.missionTabDots.Dailies.Visible = anyDailyReady
	end

	local resetSec = QuestConfig.getSecondsUntilDailyMissionReset()
	local rHrs = math.floor(resetSec / 3600)
	local rMins = math.floor((resetSec % 3600) / 60)

	local function trackGuideTarget(targetName: string, toastMsg: string, col: Color3?)
		UIState.closeMenu()
		QuestController.showCustomGuide(targetName, toastMsg, col or Palette.Colors.Success)
	end

	local function addSelectableMissionCard(opts: {
		key: string,
		order: number,
		height: number,
		bgColor: Color3?,
		borderColor: Color3?,
		iconSpec: ShopPreviewBuilder.PreviewSpec?,
		icon3D: string?,
		pillText: string?,
		pillColor: Color3?,
		title: string,
		sub: string,
		progCur: number?,
		progTgt: number?,
		btnText: string?,
		btnColor: Color3?,
		btnClick: (() -> ())?,
		registerTutorial: boolean?,
		inspData: any,
	})
		local card = ChunkyUI.createModalCard({
			name = "MissionRow_" .. opts.key,
			size = UDim2.new(1, -4, 0, opts.height),
			bgColor = opts.bgColor or Palette.HarborModal.CardBg,
			borderColor = opts.borderColor or Palette.HarborModal.CardBorder,
			parent = mState.missionsScroll,
			zIndex = 27,
			clickable = true,
			onClick = function()
				mState.selectedMissionKey = opts.key
				applyMissionInspector(opts.key)
			end,
		})
		card.frame.LayoutOrder = opts.order
		table.insert(mState.missionRows, { key = opts.key, card = card, data = opts.inspData })

		local leftPad = 12
		if opts.iconSpec then
			local th = Instance.new("Frame")
			th.Name = "Thumb"
			th.Size = UDim2.fromOffset(54, 54)
			th.Position = UDim2.new(0, 10, 0.5, 0)
			th.AnchorPoint = Vector2.new(0, 0.5)
			th.BackgroundColor3 = Palette.HarborModal.CardDark
			th.ZIndex = 28
			th.Parent = card.frame
			ChunkyUI.addCorner(th, UDim.new(0, 7))
			ChunkyUI.addStroke(th, 1.2, opts.borderColor or Palette.HarborModal.CardBorder)
			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.fromScale(1, 1)
			vp.BackgroundTransparency = 1
			vp.ZIndex = 29
			vp.Parent = th
			local m, d, z = ShopPreviewBuilder.build(opts.iconSpec)
			if m then
				ChunkyUI.setViewportModel(vp, m, d, z)
			end
			leftPad = 72
		elseif opts.icon3D then
			local th = Instance.new("Frame")
			th.Name = "Icon3D"
			th.Size = UDim2.fromOffset(44, 44)
			th.Position = UDim2.new(0, 10, 0.5, 0)
			th.AnchorPoint = Vector2.new(0, 0.5)
			th.BackgroundColor3 = Palette.HarborModal.CardDark
			th.ZIndex = 28
			th.Parent = card.frame
			ChunkyUI.addCorner(th, UDim.new(0, 7))
			ChunkyUI.attachHudIcon3D(th, opts.icon3D, UDim2.fromScale(0.86, 0.86), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 29)
			leftPad = 62
		end

		local rightPad = if opts.btnText and opts.btnText ~= "" then 106 else 14
		local titleY = 8
		if opts.pillText then
			local pill = Instance.new("TextLabel")
			pill.Name = "Pill"
			pill.AutomaticSize = Enum.AutomaticSize.X
			pill.Size = UDim2.fromOffset(0, 16)
			pill.Position = UDim2.new(0, leftPad, 0, 8)
			pill.BackgroundColor3 = opts.pillColor or Color3.fromRGB(124, 92, 34)
			pill.FontFace = Palette.Fonts.Body
			pill.TextSize = 9
			pill.TextColor3 = Color3.new(1, 1, 1)
			pill.Text = "  " .. opts.pillText .. "  "
			pill.ZIndex = 28
			pill.Parent = card.frame
			ChunkyUI.addCorner(pill, UDim.new(0, 4))
			titleY = 26
		end

		local tLbl = ChunkyUI.createLabel({
			name = "Title",
			text = opts.title,
			size = UDim2.new(1, -(leftPad + rightPad), 0, 20),
			position = UDim2.new(0, leftPad, 0, titleY),
			textColor = Color3.new(1, 1, 1),
			textSize = 13,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})
		tLbl.TextTruncate = Enum.TextTruncate.AtEnd

		local sLbl = ChunkyUI.createLabel({
			name = "Sub",
			text = opts.sub,
			size = UDim2.new(1, -(leftPad + rightPad), 0, 16),
			position = UDim2.new(0, leftPad, 0, titleY + 20),
			textColor = Palette.HarborModal.MutedSlate,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = card.frame,
			zIndex = 28,
		})
		sLbl.TextTruncate = Enum.TextTruncate.AtEnd

		if opts.progCur ~= nil and opts.progTgt ~= nil then
			local trk = Instance.new("Frame")
			trk.Size = UDim2.new(1, -(leftPad + rightPad), 0, 7)
			trk.Position = UDim2.new(0, leftPad, 1, -12)
			trk.BackgroundColor3 = Palette.HarborModal.CardDark
			trk.BorderSizePixel = 0
			trk.ClipsDescendants = true
			trk.ZIndex = 28
			trk.Parent = card.frame
			ChunkyUI.addCorner(trk, UDim.new(1, 0))
			local fl = Instance.new("Frame")
			local frac = math.clamp(opts.progCur / math.max(1, opts.progTgt), 0, 1)
			fl.Size = UDim2.fromScale(frac, 1)
			fl.BackgroundColor3 = if frac >= 1 then Palette.Colors.Success else Palette.Colors.HeaderSky
			fl.BorderSizePixel = 0
			fl.ZIndex = 29
			fl.Parent = trk
		end

		if opts.btnText and opts.btnText ~= "" then
			local actBtn = ChunkyUI.createGlossyButton({
				name = "ActionBtn",
				text = opts.btnText,
				size = UDim2.fromOffset(92, 32),
				position = UDim2.new(1, -10, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				color = opts.btnColor or Palette.Colors.HeaderSky,
				font = Palette.Fonts.Body,
				textSize = 11,
				parent = card.frame,
				zIndex = 29,
				onClick = function()
					mState.selectedMissionKey = opts.key
					applyMissionInspector(opts.key)
					if opts.btnClick then
						opts.btnClick()
					end
				end,
			})
			if opts.registerTutorial and not registeredClaimArrow then
				registeredClaimArrow = true
				UiArrowTutorial.registerTarget("MissionClaimBtn", actBtn, "Left", "CLAIM!")
			end
		end
	end

	local searchQ = string.lower(string.gsub(mState.missionSearchQuery or "", "^%s*(.-)%s*$", "%1"))
	local NPC_NAMES: { [string]: string } = {
		HarbormasterBarnaby = "Harbormaster Barnaby",
		CaptainMaris = "Captain Maris",
		OldAnglerSal = "Old Angler Sal",
		DirectorLorenzo = "Director Lorenzo",
		KeeperElena = "Keeper Elena",
		ExplorerSofia = "Explorer Sofia",
	}
	local function matchesMissionQuery(haystack: string): boolean
		if searchQ == "" then
			return true
		end
		return string.find(string.lower(haystack), searchQ, 1, true) ~= nil
	end

	local showBreadcrumb = (mState.activeMissionTab == "Questlines" and mState.selectedQuestlineId ~= nil)
	mState.missionBreadcrumbBar.Visible = showBreadcrumb
	mState.missionsScroll.Position = UDim2.new(0, 0, 0, if showBreadcrumb then 56 else 22)
	mState.missionsScroll.Size = UDim2.new(0.56, -6, 1, if showBreadcrumb then -56 else -22)
	mState.missionLeftHeaderLbl.Position = UDim2.new(0, 0, 0, if showBreadcrumb then 36 else 0)

	if mState.activeMissionTab == "Questlines" then
		if mState.selectedQuestlineId == nil then
			local hasTut = (curStepIdx <= #QuestConfig.Steps)
			if missionsPanel.headerBadgeLabel then
				missionsPanel.headerBadgeLabel.Text = if hasTut then string.format("  Tutorial %d/%d • 2 Islands  ", curStepIdx, #QuestConfig.Steps) else "  2 Island Questlines  "
			end
			mState.missionLeftHeaderLbl.Text = if hasTut then "SELECT QUESTLINE (TUTORIAL + 2 ISLANDS)" else "SELECT ISLAND QUESTLINE (2)"

			if mState.selectedMissionKey == nil then
				if cqReadyGlobal and not sqReadyGlobal then
					mState.selectedMissionKey = "QL_MessinaCompany"
				elseif sqReadyGlobal then
					mState.selectedMissionKey = "QL_HarborStory"
				elseif hasTut then
					mState.selectedMissionKey = "QL_Tutorial"
				end
			end

			if hasTut then
				local curTut = QuestConfig.Steps[curStepIdx]
				local tutHay = "harbor basics tutorial " .. curTut.title .. " " .. curTut.prompt
				for _, stStep in ipairs(QuestConfig.Steps) do
					tutHay ..= " " .. stStep.title .. " " .. stStep.prompt
				end
				if matchesMissionQuery(tutHay) then
					local tutRw = {
						{ label = "💰 Coins", value = "+" .. Format.money(curTut.rewardMoney), color = Color3.fromRGB(116, 236, 168) },
						{ label = "⭐ XP", value = tostring(curTut.rewardXp or 0) .. " XP", color = Color3.fromRGB(168, 226, 255) },
					}
					addSelectableMissionCard({
					key = "QL_Tutorial",
					order = 1,
					height = 84,
					borderColor = Palette.HarborModal.BrassGold,
					icon3D = "QuestScroll",
					pillText = string.format("TUTORIAL • %d/%d", curStepIdx, #QuestConfig.Steps),
					pillColor = Color3.fromRGB(156, 108, 28),
					title = "Harbor Basics Tutorial",
					sub = string.format("Step %d: %s (%d/%d)", curStepIdx, curTut.title, math.min(curProg, curTut.target), curTut.target),
					progCur = curStepIdx - 1,
					progTgt = #QuestConfig.Steps,
					btnText = "STEPS >",
					btnColor = Palette.Colors.HeaderGold,
					btnClick = function()
						mState.selectedQuestlineId = "Tutorial"
						mState.selectedMissionKey = nil
						rebuildMissionsPanel(State.get())
					end,
					inspData = {
						inspHeader = "HARBOR BASICS TUTORIAL",
						title = string.format("Step %d: %s", curStepIdx, curTut.title),
						badgeText = string.format("STEP %d / %d", curStepIdx, #QuestConfig.Steps),
						desc = curTut.prompt,
						progCur = math.min(curProg, curTut.target),
						progTgt = curTut.target,
						rewards = tutRw,
						previewSpec = { kind = "QuestDiorama", id = "DailyPier" },
						ctaText = "TRACK STEP",
						ctaColor = Palette.Colors.Success,
						ctaClick = function()
							trackGuideTarget(curTut.arrowTarget, "🧭 Follow the arrow: " .. curTut.prompt, Palette.Colors.Highlight)
						end,
					},
				})
				end
			end

			local totalCh = #QuestConfig.StoryQuests
			local sqProg, sqTarget, sqReady = 0, 1, false
			if activeSq and not hasTut then
				sqProg, sqTarget, sqReady = QuestConfig.getStoryProgress(activeSq, state)
			end
			local sqTitle = if hasTut
				then "Unlocks after Beginner Tutorial"
				elseif activeSq then string.format("Ch.%d %s", activeSq.chapter, activeSq.shortTitle)
				else "All Chapters Complete!"
			local sqDiorama = if activeSq and string.find(activeSq.id, "Coral") then "CoralBayChapter" else "HarborStory"
			local sqRewards = if activeSq
				then {
					{ label = "💰 Coins", value = Format.money(activeSq.rewardMoney), color = Color3.fromRGB(116, 236, 168) },
					{ label = "⭐ XP", value = tostring(activeSq.rewardXp) .. " XP", color = Color3.fromRGB(168, 226, 255) },
					{ label = "🦪 Pearls", value = "+" .. tostring(activeSq.rewardPearls), color = Color3.fromRGB(224, 182, 255) },
				}
				else {}
			local storyHay = "harbor island story " .. sqTitle
			for _, q in ipairs(QuestConfig.StoryQuests) do
				storyHay ..= " " .. q.title .. " " .. q.prompt .. " " .. (if q.npcId then (NPC_NAMES[q.npcId] or q.npcId) else "")
			end
			if matchesMissionQuery(storyHay) then
			addSelectableMissionCard({
				key = "QL_HarborStory",
				order = 2,
				height = 96,
				borderColor = if sqReady then Palette.Colors.Success else Palette.HarborModal.BrassGold,
				iconSpec = { kind = "QuestDiorama", id = sqDiorama },
				pillText = if sqReady then "READY!" else "HARBOR ISLAND",
				pillColor = if sqReady then Palette.Colors.Success else Color3.fromRGB(134, 96, 32),
				title = "Harbor Island Story",
				sub = if hasTut then sqTitle else ("Current: " .. sqTitle),
				progCur = math.min(sqIdx - 1, totalCh),
				progTgt = totalCh,
				btnText = "CHAPTERS >",
				btnColor = Palette.Colors.HeaderSky,
				btnClick = function()
					mState.selectedQuestlineId = "HarborStory"
					mState.selectedMissionKey = nil
					rebuildMissionsPanel(State.get())
				end,
				inspData = {
					inspHeader = "HARBOR ISLAND STORY",
					title = if activeSq then string.format("Ch.%d: %s", activeSq.chapter, activeSq.title) else "All Harbor Chapters Complete!",
					badgeText = if sqReady then "READY TO CLAIM" else string.format("CHAPTER %d / %d", math.min(sqIdx, totalCh), totalCh),
					badgeBg = if sqReady then Palette.Colors.Success else Color3.fromRGB(124, 92, 34),
					desc = if hasTut then "Finish the 5 Harbor Basics Tutorial steps to begin Harbor Island Story chapters." elseif activeSq then activeSq.prompt else "All chapters completed! Check Dailies & Bounties.",
					progCur = if activeSq and not hasTut then sqProg else 0,
					progTgt = if activeSq and not hasTut then sqTarget else 1,
					rewards = sqRewards,
					previewSpec = { kind = "QuestDiorama", id = sqDiorama },
					ctaText = if sqReady then "CLAIM REWARD" elseif activeSq then "VIEW CHAPTERS >" else nil,
					ctaColor = if sqReady then Palette.Colors.Success else Palette.Colors.HeaderSky,
					ctaClick = if sqReady then function()
						EffectsController.playSound("MilestoneClaim")
						Net.get("ClaimStoryQuest"):FireServer()
					end else function()
						mState.selectedQuestlineId = "HarborStory"
						mState.selectedMissionKey = nil
						rebuildMissionsPanel(State.get())
					end,
				},
			})
			end

			local totalCq = #QuestConfig.CompanyQuests
			local cqProg, cqTarget, cqReady = 0, 1, false
			if activeCq then
				cqProg, cqTarget, cqReady = QuestConfig.getCompanyProgress(activeCq, state)
			end
			local cqTitle = if activeCq then string.format("Co.%d %s", activeCq.chapter, activeCq.shortTitle) else "All Contracts Complete!"
			local cqRewards = if activeCq
				then {
					{ label = "💰 Coins", value = Format.money(activeCq.rewardMoney), color = Color3.fromRGB(116, 236, 168) },
					{ label = "⭐ XP", value = tostring(activeCq.rewardXp) .. " XP", color = Color3.fromRGB(168, 226, 255) },
					{ label = "🦪 Pearls", value = "+" .. tostring(activeCq.rewardPearls), color = Color3.fromRGB(224, 182, 255) },
				}
				else {}
			local cqHay = "messina trading co island contracts " .. cqTitle
			for _, q in ipairs(QuestConfig.CompanyQuests) do
				cqHay ..= " " .. q.title .. " " .. q.prompt .. " " .. (if q.npcId then (NPC_NAMES[q.npcId] or q.npcId) else "")
			end
			if matchesMissionQuery(cqHay) then
			addSelectableMissionCard({
				key = "QL_MessinaCompany",
				order = 3,
				height = 96,
				borderColor = if cqReady then Palette.Colors.Success else Palette.Colors.HeaderSky,
				iconSpec = { kind = "QuestDiorama", id = "MessinaCompany" },
				pillText = if cqReady then "READY!" else "MESSINA ISLAND",
				pillColor = if cqReady then Palette.Colors.Success else Color3.fromRGB(36, 98, 134),
				title = "Messina Trading Co.",
				sub = "Current: " .. cqTitle,
				progCur = math.min(cqIdx - 1, totalCq),
				progTgt = totalCq,
				btnText = "CONTRACTS >",
				btnColor = Palette.Colors.HeaderSky,
				btnClick = function()
					mState.selectedQuestlineId = "MessinaCompany"
					mState.selectedMissionKey = nil
					rebuildMissionsPanel(State.get())
				end,
				inspData = {
					inspHeader = "MESSINA STRAITS CONTRACTS",
					title = if activeCq then string.format("Co.%d: %s", activeCq.chapter, activeCq.title) else "All Messina Contracts Complete!",
					badgeText = if cqReady then "READY TO CLAIM" else string.format("CONTRACT %d / %d", math.min(cqIdx, totalCq), totalCq),
					badgeBg = if cqReady then Palette.Colors.Success else Color3.fromRGB(36, 86, 128),
					desc = if activeCq then activeCq.prompt else "Partner status achieved with Messina Trading Co.!",
					progCur = if activeCq then cqProg else totalCq,
					progTgt = if activeCq then cqTarget else totalCq,
					rewards = cqRewards,
					previewSpec = { kind = "QuestDiorama", id = "MessinaCompany" },
					ctaText = if cqReady then "CLAIM REWARD" elseif activeCq then "VIEW CONTRACTS >" else nil,
					ctaColor = if cqReady then Palette.Colors.Success else Palette.Colors.HeaderSky,
					ctaClick = if cqReady then function()
						EffectsController.playSound("MilestoneClaim")
						Net.get("ClaimCompanyQuest"):FireServer()
					end else function()
						mState.selectedQuestlineId = "MessinaCompany"
						mState.selectedMissionKey = nil
						rebuildMissionsPanel(State.get())
					end,
				},
			})
			end
		elseif mState.selectedQuestlineId == "Tutorial" then
			if missionsPanel.headerBadgeLabel then
				missionsPanel.headerBadgeLabel.Text = string.format("  Harbor Tutorial • Step %d/%d  ", math.min(curStepIdx, #QuestConfig.Steps), #QuestConfig.Steps)
			end
			mState.missionBreadcrumbLbl.Text = "Questlines / Harbor Basics Tutorial"
			mState.missionBreadcrumbProgLbl.Text = string.format("STEP %d / %d", math.min(curStepIdx, #QuestConfig.Steps), #QuestConfig.Steps)
			mState.missionBreadcrumbFill.Size = UDim2.fromScale(math.clamp((curStepIdx - 1) / math.max(1, #QuestConfig.Steps), 0, 1), 1)
			mState.missionLeftHeaderLbl.Text = "TUTORIAL STEPS (5)"
			for i, step in ipairs(QuestConfig.Steps) do
				if not matchesMissionQuery("tutorial step " .. step.title .. " " .. step.prompt) then
					continue
				end
				local isDone = i < curStepIdx
				local isActive = i == curStepIdx
				local pVal = if isDone then step.target elseif isActive then math.min(curProg, step.target) else 0
				local rwList = {
					{ label = "💰 Coins", value = "+" .. Format.money(step.rewardMoney), color = Color3.fromRGB(116, 236, 168) },
					{ label = "⭐ XP", value = tostring(step.rewardXp or 0) .. " XP", color = Color3.fromRGB(168, 226, 255) },
				}
				if step.rewardPearls and step.rewardPearls > 0 then
					table.insert(rwList, { label = "🦪 Pearls", value = "+" .. tostring(step.rewardPearls), color = Color3.fromRGB(224, 182, 255) })
				end
				addSelectableMissionCard({
					key = "Tut_" .. tostring(i),
					order = i,
					height = 76,
					bgColor = if isDone then Color3.fromRGB(26, 56, 40) else Palette.HarborModal.CardBg,
					borderColor = if isActive then Palette.HarborModal.BrassGold elseif isDone then Palette.Colors.Success else Palette.HarborModal.CardBorder,
					icon3D = if isActive then "QuestScroll" else "MissionCrate",
					pillText = if isDone then "COMPLETED" elseif isActive then "IN PROGRESS" else "LOCKED",
					pillColor = if isDone then Palette.Colors.Success elseif isActive then Palette.HarborModal.BrassGold else Palette.HarborModal.SlatePanel,
					title = string.format("Step %d: %s", i, step.title),
					sub = step.prompt,
					progCur = pVal,
					progTgt = step.target,
					btnText = if isDone then "DONE" elseif isActive then "TRACK" else "LOCKED",
					btnColor = if isDone then Palette.Colors.Success elseif isActive then Palette.Colors.HeaderSky else Palette.HarborModal.SlatePanel,
					btnClick = if isActive then function()
						trackGuideTarget(step.arrowTarget, "🧭 Follow the arrow: " .. step.prompt, Palette.Colors.Highlight)
					end else nil,
					inspData = {
						inspHeader = "TUTORIAL STEP " .. tostring(i),
						title = step.title,
						badgeText = if isDone then "COMPLETED" elseif isActive then "ACTIVE STEP" else "LOCKED",
						badgeBg = if isDone then Palette.Colors.Success else Color3.fromRGB(124, 92, 34),
						desc = step.prompt,
						progCur = pVal,
						progTgt = step.target,
						rewards = rwList,
						previewSpec = { kind = "QuestDiorama", id = "DailyPier" },
						ctaText = if isActive then "TRACK WAYPOINT" else nil,
						ctaColor = Palette.Colors.Success,
						ctaClick = if isActive then function()
							trackGuideTarget(step.arrowTarget, "🧭 Follow the arrow: " .. step.prompt, Palette.Colors.Highlight)
						end else nil,
					},
				})
			end
		else
			local isStory = (mState.selectedQuestlineId == "HarborStory")
			local qList = if isStory then QuestConfig.StoryQuests else QuestConfig.CompanyQuests
			local curIdx = if isStory then sqIdx else cqIdx
			local totalN = #qList
			local storyBlockedByTut = isStory and (curStepIdx <= #QuestConfig.Steps)
			if missionsPanel.headerBadgeLabel then
				missionsPanel.headerBadgeLabel.Text = string.format("  %s • %d/%d  ", if isStory then "Harbor Island" else "Messina Island", math.min(curIdx, totalN), totalN)
			end
			mState.missionBreadcrumbLbl.Text = if isStory then "Questlines / Harbor Island Story" else "Questlines / Messina Trading Co."
			mState.missionBreadcrumbProgLbl.Text = string.format("%s %d / %d", if isStory then "CHAPTER" else "CONTRACT", math.min(curIdx, totalN), totalN)
			mState.missionBreadcrumbFill.Size = UDim2.fromScale(math.clamp((curIdx - 1) / math.max(1, totalN), 0, 1), 1)
			mState.missionLeftHeaderLbl.Text = if isStory then "HARBOR CHAPTERS" else "MESSINA CONTRACTS"

			for idx, q in ipairs(qList) do
				local npcStr = if q.npcId then (NPC_NAMES[q.npcId] or q.npcId) else ""
				local islandStr = if isStory then "harbor island" else "messina trading co"
				if not matchesMissionQuery(q.title .. " " .. q.prompt .. " " .. npcStr .. " " .. islandStr) then
					continue
				end
				local isDone = idx < curIdx
				local isActive = (idx == curIdx) and (not storyBlockedByTut)
				local prog, tgt, ready, lvlLocked = 0, q.target, false, (curLvl < q.minLevel)
				if isActive then
					if isStory then
						prog, tgt, ready, lvlLocked = QuestConfig.getStoryProgress(q, state)
					else
						prog, tgt, ready, lvlLocked = QuestConfig.getCompanyProgress(q, state)
					end
				elseif isDone then
					prog = q.target
				end
				local qDiorama = if not isStory then "MessinaCompany" elseif string.find(q.id, "Coral") then "CoralBayChapter" else "HarborStory"
				local guideTarget = if q.npcId then tostring(q.npcId) elseif string.find(q.id, "Coral") then "CoralBayIsland" else "ShopStall"
				local rwList = {
					{ label = "💰 Coins", value = Format.money(q.rewardMoney), color = Color3.fromRGB(116, 236, 168) },
					{ label = "⭐ XP", value = tostring(q.rewardXp) .. " XP", color = Color3.fromRGB(168, 226, 255) },
					{ label = "🦪 Pearls", value = "+" .. tostring(q.rewardPearls), color = Color3.fromRGB(224, 182, 255) },
				}
				local lockHint = if storyBlockedByTut
					then "Complete Beginner Tutorial first"
					elseif idx > curIdx then string.format("Complete %s.%d first", if isStory then "Ch" else "Co", idx - 1)
					else ("Unlocks at Player Level " .. tostring(q.minLevel))
				local ctaTxt = if isDone then "COMPLETED" elseif ready then "CLAIM REWARD" elseif isActive and not lvlLocked then "TRACK WAYPOINT" else lockHint
				local ctaCol = if ready then Palette.Colors.Success elseif isActive and not lvlLocked then Palette.Colors.HeaderSky else Palette.HarborModal.SlatePanel
				local ctaFn: (() -> ())? = nil
				if ready then
					ctaFn = function()
						EffectsController.playSound("MilestoneClaim")
						if isStory then
							Net.get("ClaimStoryQuest"):FireServer()
						else
							Net.get("ClaimCompanyQuest"):FireServer()
						end
					end
				elseif isActive and not lvlLocked then
					ctaFn = function()
						trackGuideTarget(guideTarget, "🧭 Tracking: " .. q.prompt, Palette.Colors.Highlight)
					end
				end

				addSelectableMissionCard({
					key = "Ch_" .. q.id,
					order = idx,
					height = if isActive then 82 else 64,
					bgColor = if isDone then Color3.fromRGB(24, 48, 38) else Palette.HarborModal.CardBg,
					borderColor = if ready then Palette.Colors.Success elseif isActive then Palette.HarborModal.BrassGold else Palette.HarborModal.CardBorder,
					iconSpec = if isActive then { kind = "QuestDiorama", id = qDiorama } else nil,
					pillText = if isDone then "✓ COMPLETED" elseif ready then "READY TO CLAIM" elseif isActive then "IN PROGRESS" else "LOCKED",
					pillColor = if isDone then Palette.Colors.Success elseif ready then Palette.Colors.Success elseif isActive then Color3.fromRGB(36, 118, 128) else Palette.HarborModal.SlatePanel,
					title = string.format("%s.%d: %s", if isStory then "Ch" else "Co", q.chapter, q.title),
					sub = if isDone then "Completed" elseif isActive then q.prompt else lockHint,
					progCur = if isActive then prog else nil,
					progTgt = if isActive then tgt else nil,
					btnText = if ready then "CLAIM!" elseif isDone then "DONE" elseif isActive then ">" else "🔒",
					btnColor = if ready then Palette.Colors.Success elseif isDone then Color3.fromRGB(36, 98, 66) else Palette.HarborModal.SlatePanel,
					btnClick = ctaFn,
					registerTutorial = ready,
					inspData = {
						inspHeader = string.format("DETAILS - %s.%d", if isStory then "CH" else "CO", q.chapter),
						title = q.title,
						badgeText = string.format("%s • %s %d", if isStory then "HARBOR ISLAND" else "MESSINA CO.", if isStory then "CHAPTER" else "CONTRACT", q.chapter),
						desc = if isActive or isDone then q.prompt else (lockHint .. " — " .. q.prompt),
						progCur = prog,
						progTgt = tgt,
						rewards = rwList,
						previewSpec = { kind = "QuestDiorama", id = qDiorama },
						ctaText = ctaTxt,
						ctaColor = ctaCol,
						ctaClick = ctaFn,
					},
				})
				if isActive and mState.selectedMissionKey == nil then
					mState.selectedMissionKey = "Ch_" .. q.id
				end
			end
		end
	elseif mState.activeMissionTab == "Dailies" then
		if missionsPanel.headerBadgeLabel then
			missionsPanel.headerBadgeLabel.Text = string.format("  Resets in %dh %02dm  ", rHrs, rMins)
		end
		mState.missionLeftHeaderLbl.Text = "DAILY HARBOR MISSIONS (3×/DAY)"

		local totalDailyDone = 0
		local totalDailyCap = #QuestConfig.RepeatableMissions * maxDaily
		for _, m in ipairs(QuestConfig.RepeatableMissions) do
			totalDailyDone += math.clamp(math.floor(tonumber(cMap[m.id]) or 0), 0, maxDaily)
		end
		local allDailyDone = (totalDailyDone >= totalDailyCap)
		local bonusCfg = QuestConfig.DailyAllCompleteBonus
		local masteryCard = ChunkyUI.createModalCard({
			name = "DailyMasteryBonusCard",
			size = UDim2.new(1, -4, 0, 58),
			bgColor = Palette.HarborModal.CardGold,
			borderColor = Palette.HarborModal.BrassGold,
			parent = mState.missionsScroll,
			zIndex = 27,
		})
		masteryCard.frame.LayoutOrder = 0
		ChunkyUI.attachHudIcon3D(masteryCard.frame, "Ranks", UDim2.fromOffset(36, 36), UDim2.new(0, 10, 0.5, 0), Vector2.new(0, 0.5), 28)
		ChunkyUI.createLabel({
			name = "MasteryTitle",
			text = string.format("Daily Mastery Bonus (%d/%d)", totalDailyDone, totalDailyCap),
			size = UDim2.new(1, -60, 0, 18),
			position = UDim2.new(0, 54, 0, 6),
			textColor = Color3.fromRGB(255, 232, 152),
			textSize = 13,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = masteryCard.frame,
			zIndex = 28,
		})
		ChunkyUI.createLabel({
			name = "MasterySub",
			text = if allDailyDone
				then string.format("All %d/%d complete! (+%s + %d Pearls claimed)", totalDailyCap, totalDailyCap, Format.money(bonusCfg.money), bonusCfg.pearls)
				else string.format("Finish all 3×3 missions for +%s + %d Pearls!", Format.money(bonusCfg.money), bonusCfg.pearls),
			size = UDim2.new(1, -60, 0, 16),
			position = UDim2.new(0, 54, 0, 24),
			textColor = Color3.new(1, 1, 1),
			textSize = 10,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = masteryCard.frame,
			zIndex = 28,
		})
		local mBar = Instance.new("Frame")
		mBar.Size = UDim2.new(1, -64, 0, 6)
		mBar.Position = UDim2.new(0, 54, 1, -10)
		mBar.BackgroundColor3 = Palette.HarborModal.CardDark
		mBar.BorderSizePixel = 0
		mBar.ClipsDescendants = true
		mBar.ZIndex = 28
		mBar.Parent = masteryCard.frame
		ChunkyUI.addCorner(mBar, UDim.new(1, 0))
		local mFill = Instance.new("Frame")
		mFill.Size = UDim2.fromScale(math.clamp(totalDailyDone / math.max(1, totalDailyCap), 0, 1), 1)
		mFill.BackgroundColor3 = Palette.HarborModal.BrassGold
		mFill.BorderSizePixel = 0
		mFill.ZIndex = 29
		mFill.Parent = mBar

		local iconById = {
			Catch10 = "RodTab",
			Sell10 = "MissionCrate",
			CatchRare = "FishTab",
			MessinaCatch5 = "ZoneMessinaAnchor",
		}
		local firstReadyKey: string? = nil
		for idx, m in ipairs(QuestConfig.RepeatableMissions) do
			if mState.missionSearchQuery ~= "" and not string.find(string.lower(m.title .. " " .. m.prompt), mState.missionSearchQuery, 1, true) then
				continue
			end
			local doneToday = math.clamp(math.floor(tonumber(cMap[m.id]) or 0), 0, maxDaily)
			local dailyFinished = doneToday >= maxDaily
			local prog = if dailyFinished then m.target else math.min(m.target, tonumber(mMap[m.id]) or 0)
			local ready = (not dailyFinished) and (prog >= m.target)
			local scaledMoney = QuestConfig.getScaledMissionMoney(m.rewardMoney, curLvl)
			local roundStr = if dailyFinished then "DONE TODAY" else string.format("ROUND %d/%d", doneToday + 1, maxDaily)
			local guideTgt = if m.id == "Sell10" then "Plot:MarketCounter" else "Plot:PlotWater"
			local rwList = {
				{ label = "💰 Coins", value = Format.money(scaledMoney), color = Color3.fromRGB(116, 236, 168) },
				{ label = "⭐ XP", value = tostring(m.rewardXp) .. " XP", color = Color3.fromRGB(168, 226, 255) },
			}
			if m.rewardPearls > 0 then
				table.insert(rwList, { label = "🦪 Pearls", value = "+" .. tostring(m.rewardPearls), color = Color3.fromRGB(224, 182, 255) })
			end

			local actClick = if ready then function()
				local now = os.clock()
				if (now - (claimDebounceAt[m.id] or 0)) < 0.45 then
					return
				end
				claimDebounceAt[m.id] = now
				EffectsController.playSound("MilestoneClaim")
				Net.get("ClaimMission"):FireServer(m.id)
			end elseif not dailyFinished then function()
				trackGuideTarget(guideTgt, "🧭 " .. m.prompt, Palette.Colors.HeaderSky)
			end else nil

			local rowKey = "Daily_" .. m.id
			if ready and not firstReadyKey then
				firstReadyKey = rowKey
			end

			addSelectableMissionCard({
				key = rowKey,
				order = idx,
				height = 76,
				bgColor = if ready then Color3.fromRGB(26, 62, 46) elseif dailyFinished then Color3.fromRGB(48, 44, 24) else Palette.HarborModal.CardBg,
				borderColor = if ready then Palette.Colors.Success elseif dailyFinished then Palette.HarborModal.BrassGold else Palette.HarborModal.CardBorder,
				icon3D = iconById[m.id] or "RodTab",
				pillText = roundStr,
				pillColor = if dailyFinished then Palette.HarborModal.BrassGold else Color3.fromRGB(124, 92, 34),
				title = m.title,
				sub = string.format("%s • %s", Format.money(scaledMoney), m.prompt),
				progCur = prog,
				progTgt = m.target,
				btnText = if dailyFinished then "DONE ✓" elseif ready then "CLAIM!" else "TRACK",
				btnColor = if dailyFinished then Palette.HarborModal.BrassGold elseif ready then Palette.Colors.Success else Palette.Colors.HeaderSky,
				btnClick = actClick,
				registerTutorial = ready,
				inspData = {
					inspHeader = "MISSION DETAILS - " .. string.upper(m.title),
					title = m.title,
					badgeText = "DAILY TASK • " .. roundStr,
					desc = m.prompt,
					progCur = prog,
					progTgt = m.target,
					rewards = rwList,
					previewSpec = { kind = "QuestDiorama", id = if m.id == "MessinaCatch5" then "MessinaCompany" else "DailyPier" },
					ctaText = if dailyFinished then "DONE FOR TODAY" elseif ready then "CLAIM REWARD" else "TRACK WAYPOINT",
					ctaColor = if dailyFinished then Palette.HarborModal.BrassGold elseif ready then Palette.Colors.Success else Palette.Colors.HeaderSky,
					ctaClick = actClick,
				},
			})
		end
		if firstReadyKey then
			mState.selectedMissionKey = firstReadyKey
		end
	else
		if missionsPanel.headerBadgeLabel then
			missionsPanel.headerBadgeLabel.Text = "  Live Bounty & Demand  "
		end
		mState.missionLeftHeaderLbl.Text = "BOUNTY & HOT MARKET DEMAND"

		if state.bounty and FishConfig.ById[state.bounty.fishId] then
			local f = FishConfig.ById[state.bounty.fishId]
			if matchesMissionQuery("bounty " .. f.displayName .. " " .. tostring(f.rarity) .. " " .. tostring(f.zone)) then
			local bMoney = state.bounty.reward or 150
			local guideTgt = if f.zone == "CoralBay" then "CoralBayIsland" elseif f.zone == "MessinaStraits" then "MessinaIsland" else "Plot:PlotWater"
			addSelectableMissionCard({
				key = "Bounty_Active",
				order = 1,
				height = 96,
				bgColor = Color3.fromRGB(46, 32, 72),
				borderColor = Color3.fromRGB(168, 98, 246),
				iconSpec = { kind = "FishTank", id = f.id, silhouette = false },
				pillText = "RARE BOUNTY • " .. string.upper(tostring(f.rarity)),
				pillColor = Color3.fromRGB(132, 62, 206),
				title = "Catch " .. f.displayName,
				sub = string.format("%s + 1 Pearl • %s", Format.money(bMoney), tostring(f.zone)),
				progCur = 0,
				progTgt = 1,
				btnText = "TRACK",
				btnColor = Palette.Colors.HeaderSky,
				btnClick = function()
					trackGuideTarget(guideTgt, "🎯 Hunt " .. f.displayName .. " in " .. tostring(f.zone) .. "!", Color3.fromRGB(182, 114, 255))
				end,
				inspData = {
					inspHeader = "BOUNTY DETAILS - " .. string.upper(f.displayName),
					title = f.displayName,
					badgeText = "RARE BOUNTY • " .. string.upper(tostring(f.rarity)),
					badgeBg = Color3.fromRGB(132, 62, 206),
					desc = string.format("Catch a %s %s in %s to claim the harbor bounty!", tostring(f.rarity), f.displayName, tostring(f.zone)),
					progCur = 0,
					progTgt = 1,
					rewards = {
						{ label = "💰 Coins", value = Format.money(bMoney), color = Color3.fromRGB(116, 236, 168) },
						{ label = "🦪 Pearls", value = "+1 Pearl", color = Color3.fromRGB(224, 182, 255) },
					},
					previewSpec = { kind = "FishTank", id = f.id, silhouette = false },
					ctaText = "TRACK FISHING SPOT",
					ctaColor = Palette.Colors.Success,
					ctaClick = function()
						trackGuideTarget(guideTgt, "🎯 Hunt " .. f.displayName .. " in " .. tostring(f.zone) .. "!", Color3.fromRGB(182, 114, 255))
					end,
				},
			})
			end
		end

		local fid = tostring(workspace:GetAttribute("InDemandFishId") or "")
		local fInfo = FishConfig.ById[fid]
		if fInfo and matchesMissionQuery("hot demand market " .. fInfo.displayName .. " " .. tostring(fInfo.rarity)) then
			addSelectableMissionCard({
				key = "Demand_Active",
				order = 2,
				height = 96,
				bgColor = Color3.fromRGB(68, 42, 26),
				borderColor = Color3.fromRGB(228, 128, 52),
				iconSpec = { kind = "FishTank", id = fInfo.id, silhouette = false },
				pillText = "HOT DEMAND (+50%) • " .. string.upper(tostring(fInfo.rarity)),
				pillColor = Color3.fromRGB(204, 92, 34),
				title = fInfo.displayName,
				sub = "Stock at your Market Stall for +50% Value!",
				btnText = "MARKET STALL",
				btnColor = Palette.HarborModal.BrassGold,
				btnClick = function()
					trackGuideTarget("Plot:MarketCounter", "🏪 Stock " .. fInfo.displayName .. " at your Market Stall for +50% Value!", Palette.HarborModal.BrassGold)
				end,
				inspData = {
					inspHeader = "HOT MARKET DEMAND (+50%)",
					title = fInfo.displayName,
					badgeText = "HOT DEMAND • +50% VALUE",
					badgeBg = Color3.fromRGB(204, 92, 34),
					desc = string.format("Harbor shoppers are paying +50%% bonus Coins for %s at your Market Stall!", fInfo.displayName),
					rewards = {
						{ label = "📈 Bonus", value = "+50% Value", color = Color3.fromRGB(255, 212, 102) },
						{ label = "🏪 Stall", value = "Home Plot", color = Color3.fromRGB(168, 226, 255) },
					},
					previewSpec = { kind = "FishTank", id = fInfo.id, silhouette = false },
					ctaText = "GO TO MARKET STALL",
					ctaColor = Palette.HarborModal.BrassGold,
					ctaClick = function()
						trackGuideTarget("Plot:MarketCounter", "🏪 Stock " .. fInfo.displayName .. " at your Market Stall for +50% Value!", Palette.HarborModal.BrassGold)
					end,
				},
			})
		end
	end

	if #mState.missionRows == 0 and searchQ ~= "" then
		local emptyCard = ChunkyUI.createModalCard({
			name = "EmptyMissionSearchCard",
			size = UDim2.new(1, -4, 0, 74),
			bgColor = Palette.HarborModal.CardDark,
			borderColor = Palette.HarborModal.CardBorder,
			parent = mState.missionsScroll,
			zIndex = 27,
			layoutOrder = 999,
		})
		ChunkyUI.createLabel({
			name = "EmptyTxt",
			text = string.format('No quests match "%s".\nClick × in the search bar to clear.', searchQ),
			size = UDim2.new(1, -16, 1, -8),
			position = UDim2.fromOffset(8, 4),
			textColor = Palette.HarborModal.MutedSlate,
			textSize = 12,
			font = Palette.Fonts.Body,
			parent = emptyCard.frame,
			zIndex = 28,
		})
	end

	applyMissionInspector(mState.selectedMissionKey or (if mState.missionRows[1] then mState.missionRows[1].key else ""))
	mState.missionsScroll.CanvasPosition = prevCanvasPos
	refreshUiTutorialArrow()
end

local function buildMissionsPanel()
	missionsPanel = SidePanel.create({
		menuId = "Quests",
		title = "MISSIONS & QUESTS",
		theme = "WoodBrass",
		icon3D = "QuestCompassStar",
		headerBadgeText = "2 Active Questlines",
		searchPlaceholder = "Search missions...",
		onSearchChanged = function(q: string)
			mState.missionSearchQuery = string.lower(string.gsub(q, "^%s*(.-)%s*$", "%1"))
			rebuildMissionsPanel(State.get())
		end,
		leftRailWidth = 76,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.86,
		heightScale = 0.86,
		maxWidth = 860,
		maxHeight = 548,
	})

	if missionsPanel.leftRail then
		local railLay = Instance.new("UIListLayout")
		railLay.FillDirection = Enum.FillDirection.Vertical
		railLay.Padding = UDim.new(0, 8)
		railLay.SortOrder = Enum.SortOrder.LayoutOrder
		railLay.Parent = missionsPanel.leftRail

		local tabSpecs: { { id: MissionTabId, label: string, icon3D: string } } = {
			{ id = "Questlines", label = "QUESTS", icon3D = "QuestScroll" },
			{ id = "Dailies", label = "DAILIES", icon3D = "DailyMissionClock" },
			{ id = "Bounties", label = "BOUNTIES", icon3D = "BountyFlameTarget" },
		}
		for idx, ts in ipairs(tabSpecs) do
			local tab = ChunkyUI.createLeftNavTab({
				name = "MissionTab_" .. ts.id,
				icon3D = ts.icon3D,
				label = ts.label,
				parent = missionsPanel.leftRail,
				zIndex = 28,
				layoutOrder = idx,
				onClick = function()
					if mState.activeMissionTab ~= ts.id then
						mState.activeMissionTab = ts.id
						mState.selectedQuestlineId = nil
						mState.selectedMissionKey = nil
						EffectsController.playSound("TabSwitch")
						rebuildMissionsPanel(State.get())
					end
				end,
			})
			local dot = Instance.new("Frame")
			dot.Name = "ClaimDot"
			dot.Size = UDim2.fromOffset(8, 8)
			dot.Position = UDim2.new(1, -5, 0, 5)
			dot.AnchorPoint = Vector2.new(1, 0)
			dot.BackgroundColor3 = Palette.Colors.Success
			dot.BorderSizePixel = 0
			dot.Visible = false
			dot.ZIndex = 31
			dot.Parent = tab.btn
			ChunkyUI.addCorner(dot, UDim.new(1, 0))
			mState.missionTabHandles[ts.id] = tab
			mState.missionTabDots[ts.id] = dot
		end
	end

	mState.missionBreadcrumbBar = Instance.new("Frame")
	mState.missionBreadcrumbBar.Name = "BreadcrumbBar"
	mState.missionBreadcrumbBar.Size = UDim2.new(0.56, -6, 0, 30)
	mState.missionBreadcrumbBar.Position = UDim2.new(0, 0, 0, 0)
	mState.missionBreadcrumbBar.BackgroundTransparency = 1
	mState.missionBreadcrumbBar.Visible = false
	mState.missionBreadcrumbBar.ZIndex = 27
	mState.missionBreadcrumbBar.Parent = missionsPanel.body

	ChunkyUI.createGlossyButton({
		name = "BreadcrumbBackBtn",
		text = "< BACK",
		size = UDim2.fromOffset(74, 26),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.HarborModal.CardBg,
		font = Palette.Fonts.Body,
		textSize = 11,
		cornerRadius = UDim.new(0, 6),
		parent = mState.missionBreadcrumbBar,
		zIndex = 28,
		onClick = function()
			mState.selectedQuestlineId = nil
			mState.selectedMissionKey = nil
			rebuildMissionsPanel(State.get())
		end,
	})

	mState.missionBreadcrumbLbl = ChunkyUI.createLabel({
		name = "BreadcrumbPath",
		text = "Questlines / Harbor Story Quest",
		size = UDim2.new(1, -180, 1, 0),
		position = UDim2.fromOffset(82, 0),
		textColor = Color3.new(1, 1, 1),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = mState.missionBreadcrumbBar,
		zIndex = 28,
	})
	mState.missionBreadcrumbLbl.TextTruncate = Enum.TextTruncate.AtEnd

	mState.missionBreadcrumbProgLbl = ChunkyUI.createLabel({
		name = "BreadcrumbProg",
		text = "CHAPTER 1 / 14",
		size = UDim2.fromOffset(96, 14),
		position = UDim2.new(1, 0, 0, 0),
		anchorPoint = Vector2.new(1, 0),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 9,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = mState.missionBreadcrumbBar,
		zIndex = 28,
	})
	local bTrack = Instance.new("Frame")
	bTrack.Size = UDim2.fromOffset(96, 6)
	bTrack.Position = UDim2.new(1, 0, 1, -4)
	bTrack.AnchorPoint = Vector2.new(1, 1)
	bTrack.BackgroundColor3 = Palette.HarborModal.CardDark
	bTrack.BorderSizePixel = 0
	bTrack.ClipsDescendants = true
	bTrack.ZIndex = 28
	bTrack.Parent = mState.missionBreadcrumbBar
	ChunkyUI.addCorner(bTrack, UDim.new(1, 0))
	mState.missionBreadcrumbFill = Instance.new("Frame")
	mState.missionBreadcrumbFill.Size = UDim2.fromScale(0, 1)
	mState.missionBreadcrumbFill.BackgroundColor3 = Palette.HarborModal.BrassGold
	mState.missionBreadcrumbFill.BorderSizePixel = 0
	mState.missionBreadcrumbFill.ZIndex = 29
	mState.missionBreadcrumbFill.Parent = bTrack

	mState.missionLeftHeaderLbl = ChunkyUI.createLabel({
		name = "LeftHeader",
		text = "SELECT QUESTLINE",
		size = UDim2.new(0.56, -6, 0, 18),
		position = UDim2.new(0, 0, 0, 0),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = missionsPanel.body,
		zIndex = 27,
	})

	mState.missionsScroll = Instance.new("ScrollingFrame")
	mState.missionsScroll.Name = "MissionsScroll"
	mState.missionsScroll.Size = UDim2.new(0.56, -6, 1, -22)
	mState.missionsScroll.Position = UDim2.new(0, 0, 0, 22)
	mState.missionsScroll.BackgroundTransparency = 1
	mState.missionsScroll.BorderSizePixel = 0
	mState.missionsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	mState.missionsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	mState.missionsScroll.ZIndex = 26
	mState.missionsScroll.Parent = missionsPanel.body
	ChunkyUI.styleScrollFrame(mState.missionsScroll)

	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 8)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = mState.missionsScroll

	mState.missionInspHeaderLbl = ChunkyUI.createLabel({
		name = "InspHeader",
		text = "DETAILS",
		size = UDim2.new(0.44, -6, 0, 18),
		position = UDim2.new(0.56, 6, 0, 0),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = missionsPanel.body,
		zIndex = 27,
	})

	local inspCard = ChunkyUI.createModalCard({
		name = "MissionInspectorCard",
		size = UDim2.new(0.44, -6, 1, -22),
		position = UDim2.new(0.56, 6, 0, 22),
		bgColor = Color3.fromRGB(20, 32, 48),
		borderColor = Palette.HarborModal.CardBorder,
		parent = missionsPanel.body,
		zIndex = 27,
	}).frame :: Frame
	ChunkyUI.addBrassCornerBrackets(inspCard, 31)

	mState.missionInspVp = Instance.new("ViewportFrame")
	mState.missionInspVp.Name = "MissionInspectorVp"
	mState.missionInspVp.Size = UDim2.new(1, -16, 0, 146)
	mState.missionInspVp.Position = UDim2.fromOffset(8, 8)
	mState.missionInspVp.BackgroundTransparency = 1
	mState.missionInspVp.ZIndex = 28
	mState.missionInspVp.Parent = inspCard

	mState.missionInspTitleLbl = ChunkyUI.createLabel({
		name = "Title",
		text = "Harbor Quest",
		size = UDim2.new(1, -24, 0, 22),
		position = UDim2.new(0, 12, 0, 158),
		textColor = Color3.new(1, 1, 1),
		textSize = 16,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = inspCard,
		zIndex = 28,
	})
	mState.missionInspTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd

	mState.missionInspBadgeLbl = Instance.new("TextLabel")
	mState.missionInspBadgeLbl.Name = "Badge"
	mState.missionInspBadgeLbl.AutomaticSize = Enum.AutomaticSize.X
	mState.missionInspBadgeLbl.Size = UDim2.fromOffset(0, 18)
	mState.missionInspBadgeLbl.Position = UDim2.new(0, 12, 0, 182)
	mState.missionInspBadgeLbl.BackgroundColor3 = Color3.fromRGB(124, 92, 34)
	mState.missionInspBadgeLbl.FontFace = Palette.Fonts.Body
	mState.missionInspBadgeLbl.TextSize = 10
	mState.missionInspBadgeLbl.TextColor3 = Color3.fromRGB(255, 232, 164)
	mState.missionInspBadgeLbl.Text = "  MAIN STORY  "
	mState.missionInspBadgeLbl.ZIndex = 28
	mState.missionInspBadgeLbl.Parent = inspCard
	ChunkyUI.addCorner(mState.missionInspBadgeLbl, UDim.new(0, 5))
	ChunkyUI.addStroke(mState.missionInspBadgeLbl, 1, Palette.HarborModal.BrassGold)

	mState.missionInspDescLbl = ChunkyUI.createLabel({
		name = "Desc",
		text = "",
		size = UDim2.new(1, -24, 0, 42),
		position = UDim2.new(0, 12, 0, 204),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = inspCard,
		zIndex = 28,
	})
	mState.missionInspDescLbl.TextWrapped = true

	mState.missionInspProgTrack = Instance.new("Frame")
	mState.missionInspProgTrack.Name = "ProgTrack"
	mState.missionInspProgTrack.Size = UDim2.new(1, -24, 0, 16)
	mState.missionInspProgTrack.Position = UDim2.new(0, 12, 0, 250)
	mState.missionInspProgTrack.BackgroundColor3 = Palette.HarborModal.CardDark
	mState.missionInspProgTrack.BorderSizePixel = 0
	mState.missionInspProgTrack.ClipsDescendants = true
	mState.missionInspProgTrack.ZIndex = 28
	mState.missionInspProgTrack.Parent = inspCard
	ChunkyUI.addCorner(mState.missionInspProgTrack, UDim.new(0, 5))
	mState.missionInspProgFill = Instance.new("Frame")
	mState.missionInspProgFill.Size = UDim2.fromScale(0, 1)
	mState.missionInspProgFill.BackgroundColor3 = Palette.Colors.HeaderSky
	mState.missionInspProgFill.BorderSizePixel = 0
	mState.missionInspProgFill.ZIndex = 29
	mState.missionInspProgFill.Parent = mState.missionInspProgTrack
	mState.missionInspProgLbl = ChunkyUI.createLabel({
		name = "ProgLbl",
		text = "0 / 1",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.new(1, 1, 1),
		textSize = 10,
		font = Palette.Fonts.Body,
		parent = mState.missionInspProgTrack,
		zIndex = 30,
		stroke = true,
	})

	mState.missionInspRewardsRow = Instance.new("Frame")
	mState.missionInspRewardsRow.Name = "RewardsRow"
	mState.missionInspRewardsRow.Size = UDim2.new(1, -24, 0, 44)
	mState.missionInspRewardsRow.Position = UDim2.new(0, 12, 1, -104)
	mState.missionInspRewardsRow.BackgroundTransparency = 1
	mState.missionInspRewardsRow.ZIndex = 28
	mState.missionInspRewardsRow.Parent = inspCard
	local rwLay = Instance.new("UIListLayout")
	rwLay.FillDirection = Enum.FillDirection.Horizontal
	rwLay.Padding = UDim.new(0, 6)
	rwLay.SortOrder = Enum.SortOrder.LayoutOrder
	rwLay.Parent = mState.missionInspRewardsRow

	mState.missionInspActionBtn = ChunkyUI.createGlossyButton({
		name = "MissionActionBtn",
		text = "TRACK WAYPOINT",
		size = UDim2.new(1, -24, 0, 38),
		position = UDim2.new(0.5, 0, 1, -12),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 13,
		parent = inspCard,
		zIndex = 29,
		onClick = function()
			if mState.missionInspActionFn then
				mState.missionInspActionFn()
			end
		end,
	})

	local wasQuestsOpen = false
	UIState.onChanged(function(snap)
		local isOpen = (snap.activeMenu == "Quests")
		if isOpen and not wasQuestsOpen then
			rebuildMissionsPanel(State.get())
		elseif not isOpen and wasQuestsOpen then
			mState.missionSearchQuery = ""
			if missionsPanel and missionsPanel.searchBox then
				missionsPanel.searchBox.Text = ""
			end
		end
		wasQuestsOpen = isOpen
	end)
end

local function buildSettingsSidePanel()
	settingsPanel = SidePanel.create({
		menuId = "Settings",
		title = "SETTINGS",
		theme = "WoodBrass",
		icon3D = "Setup",
		headerBadgeText = "Preferences • Auto-Saved",
		parent = menusGui,
		layout = "Center",
		widthScale = 0.72,
		maxWidth = 740,
		maxHeight = 472,
	})

	local settingsScroll = Instance.new("ScrollingFrame")
	settingsScroll.Name = "SettingsScroll"
	settingsScroll.Size = UDim2.fromScale(1, 1)
	settingsScroll.BackgroundTransparency = 1
	settingsScroll.BorderSizePixel = 0
	settingsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	settingsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	settingsScroll.ZIndex = 26
	settingsScroll.Parent = settingsPanel.body
	ChunkyUI.styleScrollFrame(settingsScroll)

	local columnsRoot = Instance.new("Frame")
	columnsRoot.Name = "ColumnsRoot"
	columnsRoot.Size = UDim2.new(1, -6, 0, 0)
	columnsRoot.AutomaticSize = Enum.AutomaticSize.Y
	columnsRoot.BackgroundTransparency = 1
	columnsRoot.ZIndex = 26
	columnsRoot.Parent = settingsScroll

	local function createSectionColumn(name: string, headerText: string, posX: number): Frame
		local col = Instance.new("Frame")
		col.Name = name
		col.Size = UDim2.new(0.49, 0, 0, 0)
		col.Position = UDim2.new(posX, 0, 0, 0)
		col.AutomaticSize = Enum.AutomaticSize.Y
		col.BackgroundTransparency = 1
		col.ZIndex = 26
		col.Parent = columnsRoot

		local colLayout = Instance.new("UIListLayout")
		colLayout.FillDirection = Enum.FillDirection.Vertical
		colLayout.Padding = UDim.new(0, 8)
		colLayout.SortOrder = Enum.SortOrder.LayoutOrder
		colLayout.Parent = col

		local secLbl = Instance.new("TextLabel")
		secLbl.Name = "SectionHeader"
		secLbl.Size = UDim2.new(1, 0, 0, 18)
		secLbl.BackgroundTransparency = 1
		secLbl.FontFace = Palette.Fonts.Body
		secLbl.TextSize = 11
		secLbl.TextColor3 = Palette.HarborModal.MutedSlate
		secLbl.TextXAlignment = Enum.TextXAlignment.Left
		secLbl.Text = headerText
		secLbl.LayoutOrder = 0
		secLbl.ZIndex = 27
		secLbl.Parent = col
		return col
	end

	local leftCol = createSectionColumn("AudioGameplayCol", "AUDIO & GAMEPLAY", 0)
	local rightCol = createSectionColumn("AutomationGraphicsCol", "AUTOMATION & GRAPHICS", 0.51)

	local function makeSettingCard(opts: {
		name: string,
		parent: Frame,
		order: number,
		height: number,
		icon3D: string,
		title: string,
		subtitle: string,
		bgColor: Color3?,
		borderColor: Color3?,
		badgeText: string?,
	}): Frame
		local card = ChunkyUI.createModalCard({
			name = opts.name,
			size = UDim2.new(1, 0, 0, opts.height),
			bgColor = opts.bgColor or Palette.HarborModal.CardBg,
			borderColor = opts.borderColor or Palette.HarborModal.CardBorder,
			parent = opts.parent,
			zIndex = 27,
		})
		card.frame.LayoutOrder = opts.order

		local iconHolder = Instance.new("Frame")
		iconHolder.Name = "IconHolder"
		iconHolder.Size = UDim2.fromOffset(42, 42)
		iconHolder.Position = UDim2.new(0, 10, 0, 14)
		iconHolder.BackgroundTransparency = 1
		iconHolder.ZIndex = 28
		iconHolder.Parent = card.frame
		ChunkyUI.attachHudIcon3D(iconHolder, opts.icon3D, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 28)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Name = "Title"
		titleLbl.Size = UDim2.new(1, -182, 0, 20)
		titleLbl.Position = UDim2.new(0, 60, 0, 13)
		titleLbl.BackgroundTransparency = 1
		titleLbl.FontFace = Palette.Fonts.Body
		titleLbl.TextSize = 15
		titleLbl.TextColor3 = Color3.new(1, 1, 1)
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.Text = opts.title
		titleLbl.ZIndex = 28
		titleLbl.Parent = card.frame

		if opts.badgeText then
			local badge = Instance.new("TextLabel")
			badge.Name = "PassBadge"
			badge.Size = UDim2.fromOffset(42, 16)
			badge.Position = UDim2.new(0, 142, 0, 15)
			badge.BackgroundColor3 = Color3.fromRGB(162, 114, 24)
			badge.FontFace = Palette.Fonts.Body
			badge.TextSize = 10
			badge.TextColor3 = Color3.fromRGB(255, 242, 184)
			badge.Text = opts.badgeText
			badge.ZIndex = 29
			badge.Parent = card.frame
			ChunkyUI.applyPixelChrome(badge, {
				steps = 1,
				pixelSize = Palette.UI.PixelStep,
				bgColor = Color3.fromRGB(162, 114, 24),
				borderColor = Palette.HarborModal.BrassGold,
				proxyText = true,
			})
		end

		local subLbl = Instance.new("TextLabel")
		subLbl.Name = "Subtitle"
		subLbl.Size = UDim2.new(1, -182, 0, 28)
		subLbl.Position = UDim2.new(0, 60, 0, 34)
		subLbl.BackgroundTransparency = 1
		subLbl.FontFace = Palette.Fonts.Body
		subLbl.TextSize = 11
		subLbl.TextColor3 = Palette.HarborModal.MutedSlate
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.TextYAlignment = Enum.TextYAlignment.Top
		subLbl.TextWrapped = true
		subLbl.Text = opts.subtitle
		subLbl.ZIndex = 28
		subLbl.Parent = card.frame

		return card.frame :: Frame
	end

	-- 1. Sound Effects
	local sfxCard = makeSettingCard({
		name = "SoundEffectsCard",
		parent = leftCol,
		order = 1,
		height = 72,
		icon3D = "SoundSpeaker",
		title = "Sound Effects",
		subtitle = "Rod casts, splashes & UI clicks",
	})
	sfxToggleSwitch = ChunkyUI.createToggleSwitch({
		name = "SfxToggle",
		initialOn = true,
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		parent = sfxCard,
		zIndex = 29,
		onToggle = function()
			local s = State.get().settings or { sfx = true }
			local nextVal = not (s.sfx ~= false)
			Net.get("UpdateSettings"):FireServer({ sfx = nextVal })
			if nextVal then
				EffectsController.playSound("SettingsOn")
			end
		end,
	})
	sfxToggleBtn = sfxToggleSwitch.btn

	-- 2. Music
	local musicCard = makeSettingCard({
		name = "MusicCard",
		parent = leftCol,
		order = 2,
		height = 72,
		icon3D = "MusicNote",
		title = "Music",
		subtitle = "Harbor ambient & sea shanties",
	})
	musicToggleBtn = ChunkyUI.createGlossyButton({
		name = "MusicToggle",
		text = "HIGH",
		size = UDim2.fromOffset(92, 32),
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 12,
		parent = musicCard,
		zIndex = 29,
		silentClick = true,
		onClick = function()
			local s = State.get().settings or {}
			local curVol = if type(s.musicVolume) == "number" then s.musicVolume elseif s.music == false then 0 else 1.0
			local levels = AudioConfig.MUSIC_VOLUME_LEVELS
			local curIdx = 1
			local bestDiff = 99
			for idx, lv in ipairs(levels) do
				local diff = math.abs(curVol - lv.mult)
				if diff < bestDiff then
					bestDiff = diff
					curIdx = idx
				end
			end
			local nextIdx = (curIdx % #levels) + 1
			local nextSpec = levels[nextIdx]
			EffectsController.playSound(if nextSpec.mult > 0 then "SettingsOn" else "SettingsOff")
			Net.get("UpdateSettings"):FireServer({ music = (nextSpec.mult > 0), musicVolume = nextSpec.mult })
		end,
	})

	-- 3. Screen Shake
	local shakeCard = makeSettingCard({
		name = "ScreenShakeCard",
		parent = leftCol,
		order = 3,
		height = 72,
		icon3D = "ScreenShakeCompass",
		title = "Screen Shake",
		subtitle = "Camera impact on heavy catches",
	})
	shakeToggleSwitch = ChunkyUI.createToggleSwitch({
		name = "ShakeToggle",
		initialOn = true,
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		parent = shakeCard,
		zIndex = 29,
		onToggle = function()
			local s = State.get().settings or { shake = true }
			local nextVal = not (s.shake ~= false)
			EffectsController.playSound(if nextVal then "SettingsOn" else "SettingsOff")
			Net.get("UpdateSettings"):FireServer({ shake = nextVal })
		end,
	})
	shakeToggleBtn = shakeToggleSwitch.btn

	-- 4. Tutorial Hints (Blue Card)
	local hintsCard = makeSettingCard({
		name = "TutorialHintsCard",
		parent = leftCol,
		order = 4,
		height = 72,
		icon3D = "TutorialLifebuoy",
		title = "Tutorial Hints",
		subtitle = "Review fishing & harbor basics",
		bgColor = Palette.HarborModal.CardBlue,
		borderColor = Color3.fromRGB(64, 152, 232),
	})
	ChunkyUI.createGlossyButton({
		name = "ResetTutorialsBtn",
		text = "REPLAY HINTS",
		size = UDim2.fromOffset(118, 34),
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.HeaderSky,
		font = Palette.Fonts.Body,
		textSize = 11,
		parent = hintsCard,
		zIndex = 29,
		silentClick = true,
		onClick = function()
			EffectsController.playSound("SettingsOn")
			Net.get("ResetHints"):FireServer()
			ToastQueue.push({
				text = "Tutorial hints re-enabled!",
				color = Palette.Colors.HeaderSky,
				duration = 2.2,
			})
		end,
	})

	-- 5. Auto-Fish (All Tiers)
	local autoFishCard = makeSettingCard({
		name = "AutoFishCard",
		parent = rightCol,
		order = 1,
		height = 72,
		icon3D = "AutoFishBobber",
		title = "Auto-Fish (All Tiers)",
		subtitle = "Automatically reel in hooked catches",
	})
	autoFishToggleSwitch = ChunkyUI.createToggleSwitch({
		name = "AutoFishSettingToggle",
		initialOn = false,
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		parent = autoFishCard,
		zIndex = 29,
		onToggle = function()
			local s = State.get().settings or { autoFish = false }
			local nextVal = not (s.autoFish == true)
			EffectsController.playSound(if nextVal then "SettingsOn" else "SettingsOff")
			Net.get("UpdateSettings"):FireServer({ autoFish = nextVal })
		end,
	})
	autoFishSettingBtn = autoFishToggleSwitch.btn

	-- 6. Auto-Idle Pass (Gold Card)
	local autoIdleCard = makeSettingCard({
		name = "AutoIdleCard",
		parent = rightCol,
		order = 2,
		height = 72,
		icon3D = "AutoIdleBolt",
		title = "Auto-Idle",
		subtitle = "Unlock Auto-Idle Pass for AFK fishing",
		bgColor = Palette.HarborModal.CardGold,
		borderColor = Palette.HarborModal.BrassGold,
		badgeText = "PASS",
	})
	autoStockSettingBtn = ChunkyUI.createGlossyButton({
		name = "AutoStockSettingToggle",
		text = "🔒 OFF (NO PASS)",
		size = UDim2.fromOffset(124, 32),
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Color3.fromRGB(78, 56, 36),
		font = Palette.Fonts.Body,
		textSize = 10,
		parent = autoIdleCard,
		zIndex = 29,
		silentClick = true,
		onClick = function()
			local st = State.get()
			local lvl = math.max(1, math.floor(tonumber(st.level) or 1))
			local reqLvl = Progression.getRequiredLevel("Automation", "AutoCollectCash")
			if not Progression.isUnlocked("Automation", "AutoCollectCash", lvl) then
				showClientError(string.format("Auto-Idle unlocks at Player Level %d!", reqLvl))
				return
			end
			local acRem = math.max(0, (tonumber(st.autoCollectExpiresAt) or 0) - os.time())
			if acRem <= 0 then
				showClientError("Buy an Auto-Idle Pass at your Harbor Quartermaster to toggle Auto-Idle!")
				return
			end
			local s = st.settings or { autoStock = true }
			local nextVal = not (s.autoStock ~= false)
			EffectsController.playSound(if nextVal then "SettingsOn" else "SettingsOff")
			Net.get("UpdateSettings"):FireServer({ autoStock = nextVal })
		end,
	})

	-- 7. Graphic Settings (Emerald Card + Nested Preset Box)
	local gfxCard = ChunkyUI.createModalCard({
		name = "GraphicSettingsCard",
		size = UDim2.new(1, 0, 0, 152),
		bgColor = Palette.HarborModal.CardGreen,
		borderColor = Color3.fromRGB(64, 194, 108),
		parent = rightCol,
		zIndex = 27,
	})
	gfxCard.frame.LayoutOrder = 3

	local gfxIconHolder = Instance.new("Frame")
	gfxIconHolder.Name = "IconHolder"
	gfxIconHolder.Size = UDim2.fromOffset(42, 42)
	gfxIconHolder.Position = UDim2.new(0, 10, 0, 14)
	gfxIconHolder.BackgroundTransparency = 1
	gfxIconHolder.ZIndex = 28
	gfxIconHolder.Parent = gfxCard.frame
	ChunkyUI.attachHudIcon3D(gfxIconHolder, "GraphicIsland", UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 28)

	local gfxTitle = Instance.new("TextLabel")
	gfxTitle.Name = "Title"
	gfxTitle.Size = UDim2.new(1, -170, 0, 24)
	gfxTitle.Position = UDim2.new(0, 60, 0, 22)
	gfxTitle.BackgroundTransparency = 1
	gfxTitle.FontFace = Palette.Fonts.Body
	gfxTitle.TextSize = 15
	gfxTitle.TextColor3 = Color3.new(1, 1, 1)
	gfxTitle.TextXAlignment = Enum.TextXAlignment.Left
	gfxTitle.Text = "Graphic Settings"
	gfxTitle.ZIndex = 28
	gfxTitle.Parent = gfxCard.frame

	local function applyGraphicSettingUI(mode: string)
		if lowVfxToggleBtn then
			if mode == "Max" then
				lowVfxToggleBtn.Text = "LOW"
				lowVfxToggleBtn.BackgroundColor3 = Palette.Colors.Success
			elseif mode == "Medium" then
				lowVfxToggleBtn.Text = "PERF"
				lowVfxToggleBtn.BackgroundColor3 = Palette.Colors.HeaderGold
			else
				lowVfxToggleBtn.Text = "HIGH"
				lowVfxToggleBtn.BackgroundColor3 = Palette.Colors.HeaderSky
			end
		end
		if lowVfxDescLabel then
			if mode == "Max" then
				lowVfxDescLabel.Text = "Max FPS + Essential Weather & Light Fog"
			elseif mode == "Medium" then
				lowVfxDescLabel.Text = "Balanced Clouds, Weather Fog & Smooth FPS"
			else
				lowVfxDescLabel.Text = "Full Fog, Distance Blur, Mood Lighting & Shadows"
			end
		end
	end

	lowVfxToggleBtn = ChunkyUI.createGlossyButton({
		name = "LowVfxSettingToggle",
		text = "HIGH",
		size = UDim2.fromOffset(92, 32),
		position = UDim2.new(1, -12, 0, 18),
		anchorPoint = Vector2.new(1, 0),
		color = Palette.Colors.HeaderSky,
		font = Palette.Fonts.Body,
		textSize = 12,
		parent = gfxCard.frame,
		zIndex = 29,
		silentClick = true,
		onClick = function()
			local lp = Players.LocalPlayer
			local s = State.get().settings or {}
			local attrMode = if lp then lp:GetAttribute("PerfMode") else nil
			local cur = if attrMode == "Medium" or attrMode == "Max" or attrMode == "High"
				then tostring(attrMode)
				elseif s.perfMode == "Medium" or s.perfMode == "Max" or s.perfMode == "High" then s.perfMode
				elseif s.lowVfx == true then "Max"
				else "High"
			local nextMode = if cur == "High" then "Medium" elseif cur == "Medium" then "Max" else "High"
			local nextTier = if nextMode == "Max" then 2 elseif nextMode == "Medium" then 1 else 0
			if lp then
				lp:SetAttribute("PerfMode", nextMode)
				lp:SetAttribute("PerfTier", nextTier)
				lp:SetAttribute("LowVfxMode", nextTier >= 1)
			end
			applyGraphicSettingUI(nextMode)
			EffectsController.playSound(if nextMode == "High" then "SettingsOff" else "SettingsOn")
			Net.get("UpdateSettings"):FireServer({ perfMode = nextMode, lowVfx = (nextMode ~= "High") })
		end,
	})

	local presetBox = Instance.new("Frame")
	presetBox.Name = "ActivePresetBox"
	presetBox.Size = UDim2.new(1, -24, 0, 68)
	presetBox.Position = UDim2.new(0, 12, 0, 70)
	presetBox.BackgroundColor3 = Color3.fromRGB(22, 62, 46)
	presetBox.ZIndex = 28
	presetBox.Parent = gfxCard.frame
	ChunkyUI.applyPixelChrome(presetBox, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(22, 62, 46),
		borderColor = Color3.fromRGB(54, 158, 98),
	})

	local presetHdr = Instance.new("TextLabel")
	presetHdr.Name = "PresetHeader"
	presetHdr.Size = UDim2.new(1, -16, 0, 18)
	presetHdr.Position = UDim2.new(0, 8, 0, 10)
	presetHdr.BackgroundTransparency = 1
	presetHdr.FontFace = Palette.Fonts.Body
	presetHdr.TextSize = 12
	presetHdr.TextColor3 = Color3.new(1, 1, 1)
	presetHdr.Text = "Active Preset:"
	presetHdr.ZIndex = 29
	presetHdr.Parent = presetBox

	local descLbl = Instance.new("TextLabel")
	descLbl.Name = "LowVfxSettingDesc"
	descLbl.Size = UDim2.new(1, -16, 0, 32)
	descLbl.Position = UDim2.new(0, 8, 0, 28)
	descLbl.BackgroundTransparency = 1
	descLbl.FontFace = Palette.Fonts.Body
	descLbl.TextSize = 11
	descLbl.TextColor3 = Color3.fromRGB(196, 232, 208)
	descLbl.TextWrapped = true
	descLbl.Text = "Full Fog, Distance Blur, Mood Lighting & Shadows"
	descLbl.ZIndex = 29
	descLbl.Parent = presetBox
	lowVfxDescLabel = descLbl

	-- 8. Mobile Steer Sensitivity (Touch-only)
	local steerCard = makeSettingCard({
		name = "MobileSteerCard",
		parent = rightCol,
		order = 4,
		height = 68,
		icon3D = "ScreenShakeCompass",
		title = "Mobile Steer",
		subtitle = "Touch steering wheel sensitivity",
	})
	steerSensCard = steerCard
	steerCard.Visible = InputMode.isTouch()

	local STEER_SENS_LEVELS = {
		{ mult = 0.65, label = "LOW (0.65×)", color = Palette.Colors.HeaderSky },
		{ mult = 1.00, label = "NORM (1.0×)", color = Palette.Colors.Success },
		{ mult = 1.35, label = "HIGH (1.35×)", color = Palette.Colors.HeaderGold },
		{ mult = 1.70, label = "ULTRA (1.7×)", color = Palette.Colors.CatchGold },
	}
	steerSensBtn = ChunkyUI.createGlossyButton({
		name = "MobileSteerSensToggle",
		text = "NORM (1.0×)",
		size = UDim2.fromOffset(110, 32),
		position = UDim2.new(1, -12, 0.5, 0),
		anchorPoint = Vector2.new(1, 0.5),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 11,
		parent = steerCard,
		zIndex = 29,
		silentClick = true,
		onClick = function()
			local s = State.get().settings or {}
			local curSens = if type(s.mobileSteerSens) == "number" then s.mobileSteerSens else 1.0
			local curIdx = 2
			local bestDiff = 99
			for idx, lv in ipairs(STEER_SENS_LEVELS) do
				local d = math.abs(curSens - lv.mult)
				if d < bestDiff then
					bestDiff = d
					curIdx = idx
				end
			end
			local nextSpec = STEER_SENS_LEVELS[(curIdx % #STEER_SENS_LEVELS) + 1]
			EffectsController.playSound("SettingsOn")
			if Players.LocalPlayer then
				Players.LocalPlayer:SetAttribute("MobileSteerSens", nextSpec.mult)
			end
			Net.get("UpdateSettings"):FireServer({ mobileSteerSens = nextSpec.mult })
		end,
	})
end

local function claimOfflineModal()
	if not offlineBackdrop or not offlineBackdrop.Visible then
		return
	end
	offlineBackdrop.Visible = false
	Net.get("ClaimOffline"):FireServer()
end

local function buildOfflineOverlay()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	offlineGui = Instance.new("ScreenGui")
	offlineGui.Name = "HarborOfflineGui"
	offlineGui.ResetOnSpawn = false
	offlineGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	offlineGui.DisplayOrder = 35
	offlineGui.Parent = playerGui

	offlineBackdrop = Instance.new("TextButton")
	offlineBackdrop.Name = "OfflineBackdrop"
	offlineBackdrop.Size = UDim2.fromScale(1, 1)
	offlineBackdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	offlineBackdrop.BackgroundTransparency = 0.44
	offlineBackdrop.BorderSizePixel = 0
	offlineBackdrop.Text = ""
	offlineBackdrop.AutoButtonColor = false
	offlineBackdrop.Visible = false
	offlineBackdrop.ZIndex = 35
	offlineBackdrop.Parent = offlineGui

	offlineModal = ChunkyUI.createPanel({
		name = "OfflineModal",
		size = UDim2.fromOffset(436, 294),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		rimColor = Palette.Colors.HarborBrass,
		cornerDots = true,
		parent = offlineBackdrop,
		zIndex = 36,
	})
	local offlineModalScale = Instance.new("UIScale")
	offlineModalScale.Scale = 1
	offlineModalScale.Parent = offlineModal
	ChunkyUI.bindViewportFit(offlineModal, offlineModalScale, 436, 294, {
		minScale = 0.54,
		maxScale = 0.88,
	})

	ChunkyUI.createStripedHeader({
		parent = offlineModal,
		title = "While You Were Away!",
		icon = "🌙",
		headerColor = Palette.Colors.HeaderGold,
		height = 48,
		zIndex = 37,
		onClose = claimOfflineModal,
	})

	offlineTimeLabel = ChunkyUI.createLabel({
		name = "AwayPill",
		text = "Away 1h 0m  •  2h Cap",
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.new(0, 12, 0, 56),
		textColor = Palette.Colors.SeafoamRim,
		textSize = 13,
		parent = offlineModal,
		zIndex = 37,
		stroke = true,
	})

	local statsRow = Instance.new("Frame")
	statsRow.Name = "OfflineStatsRow"
	statsRow.Size = UDim2.new(1, -24, 0, 76)
	statsRow.Position = UDim2.new(0, 12, 0, 86)
	statsRow.BackgroundTransparency = 1
	statsRow.ZIndex = 37
	statsRow.Parent = offlineModal

	local sLayout = Instance.new("UIListLayout")
	sLayout.FillDirection = Enum.FillDirection.Horizontal
	sLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sLayout.Padding = UDim.new(0, 8)
	sLayout.Parent = statsRow

	local function makeStatBox(name: string, titleTxt: string, accent: Color3): TextLabel
		local box = ChunkyUI.createPanel({
			name = name,
			size = UDim2.new(1 / 3, -6, 1, 0),
			position = UDim2.new(0, 0, 0, 0),
			bgColor = Palette.Colors.DarkInnerBg,
			rimColor = accent,
			strokeThickness = 2.0,
			parent = statsRow,
			zIndex = 37,
		})
		ChunkyUI.createLabel({
			name = "Hdr",
			text = titleTxt,
			size = UDim2.new(1, -8, 0, 22),
			position = UDim2.new(0, 4, 0, 6),
			textColor = Palette.Colors.DarkMutedText,
			textSize = 11,
			parent = box,
			zIndex = 38,
		})
		return ChunkyUI.createLabel({
			name = "Val",
			text = "0",
			size = UDim2.new(1, -8, 0, 34),
			position = UDim2.new(0, 4, 0, 32),
			textColor = accent,
			textSize = 16,
			font = Palette.Fonts.Heading,
			parent = box,
			zIndex = 38,
			stroke = true,
		})
	end

	offlineRodValLabel = makeStatBox("AutoRodBox", "🎣 Auto-Rods", Palette.Colors.HeaderSky)
	offlineNetValLabel = makeStatBox("NetBox", "🕸 Nets", Palette.Colors.Success)
	offlineStallValLabel = makeStatBox("StallBox", "🏪 Stall Sales", Palette.Colors.HarborBrass)

	offlineSummaryLabel = ChunkyUI.createLabel({
		name = "SummaryLine",
		text = "Est. Total Value: $0",
		size = UDim2.new(1, -24, 0, 24),
		position = UDim2.new(0, 12, 0, 170),
		textColor = Color3.fromRGB(168, 248, 194),
		textSize = 14,
		parent = offlineModal,
		zIndex = 37,
		stroke = true,
	})

	offlineCapHintLabel = ChunkyUI.createLabel({
		name = "CapHint",
		text = "",
		size = UDim2.new(1, -24, 0, 20),
		position = UDim2.new(0, 12, 0, 196),
		textColor = Palette.Colors.HarborBrass,
		textSize = 11,
		parent = offlineModal,
		zIndex = 37,
	})

	local claimBtn = ChunkyUI.createGlossyButton({
		name = "ClaimBtn",
		text = "CLAIM REWARDS!",
		size = UDim2.new(1, -24, 0, 46),
		position = UDim2.new(0.5, 0, 1, -22),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.Success,
		font = Palette.Fonts.Body,
		textSize = 17,
		parent = offlineModal,
		zIndex = 37,
		onClick = claimOfflineModal,
	})

	local keyBadge = ChunkyUI.createLabel({
		name = "KeycapBadge",
		text = "E / ENTER",
		size = UDim2.fromOffset(72, 22),
		position = UDim2.new(0, 10, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Palette.Colors.HarborBrass,
		textSize = 10,
		font = Palette.Fonts.Heading,
		parent = claimBtn,
		zIndex = 40,
		stroke = true,
	})
	keyBadge.BackgroundTransparency = 0.08
	keyBadge.BackgroundColor3 = Palette.Colors.DarkInnerBg
	ChunkyUI.addStroke(keyBadge, 1.6, Palette.Colors.OutlineDark)
	keyBadge.Visible = InputMode.isPC()
	InputMode.onChanged(function()
		keyBadge.Visible = InputMode.isPC()
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not offlineBackdrop.Visible then
			return
		end
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.E then
			claimOfflineModal()
		end
	end)
end

local function updateDemandDisplays()
	local fid = tostring(workspace:GetAttribute("InDemandFishId") or "")
	local fInfo = FishConfig.ById[fid]
	if fInfo then
		if mState.demandDetailLabel and mState.demandDetailLabel.Parent then
			mState.demandDetailLabel.Text = string.format(
				"🔥 HOT DEMAND (+50%%): %s (%s) — Stock at your Market Stall!",
				fInfo.displayName,
				fInfo.rarity
			)
		end
		local board = workspace:FindFirstChild("MarketDemandBoard", true)
		if board then
			for _, desc in ipairs(board:GetDescendants()) do
				if desc.Name == "DemandBoardText" and desc:IsA("TextLabel") then
					desc.Text = string.format("MARKET DEMAND (+50%%)\n%s", string.upper(fInfo.displayName))
				end
			end
		end
	end
end

local function refreshDoubleCashPill(state: any)
	if not doubleCashPill or not doubleCashLabel then
		return
	end
	local expAt = tonumber(state and state.doubleCashExpiresAt) or 0
	local remSec = math.max(0, math.min(HarborConfig.DoubleCashPasses.maxDurationSeconds, expAt - os.time()))
	if remSec > 0 then
		doubleCashPill.Visible = true
		if remSec >= 3600 then
			doubleCashLabel.Text = string.format("💰 2× %dh%02dm", math.floor(remSec / 3600), math.floor((remSec % 3600) / 60))
		else
			doubleCashLabel.Text = string.format("💰 2× %d:%02d", math.floor(remSec / 60), remSec % 60)
		end
	else
		doubleCashPill.Visible = false
	end
end

local function updateHud(state: any)
	refreshDoubleCashPill(state)
	local synced = State.isSynced()
	local newMoney = tonumber(state.money) or 0
	if not synced or not moneyInitialized then
		if synced then
			moneyInitialized = true
		end
		displayedMoney = newMoney
		targetMoney = newMoney
		if moneyLabel then
			moneyLabel.Text = Format.money(math.floor(newMoney + 0.5))
		end
	else
		local moneyDelta = newMoney - targetMoney
		targetMoney = newMoney
		if moneyDelta >= 1 then
			showPillDeltaPop(
				moneyPill,
				moneyPillScale,
				moneyPopState,
				math.floor(moneyDelta + 0.5),
				function(amt)
					return "+" .. Format.money(amt)
				end,
				Palette.Colors.Success,
				1.10
			)
		end
	end

	-- Static %-only Player Level + EXP Progress Bar (zero climb animation, zero flash wave, zero orbs!)
	local pLvl = math.clamp(math.floor(tonumber(state.level) or 1), 1, Progression.MaxLevel)
	local pXp = math.max(0, math.floor(tonumber(state.xp) or 0))
	if synced and not xpInitialized then
		xpInitialized = true
	end
	displayedLevel = pLvl
	displayedXp = pXp
	targetLevel = pLvl
	targetXp = pXp
	xpWrapFlashUntil = 0
	xpWasClimbing = false
	renderLevelDisplay(false, false)

	local pearls = tonumber(state.pearls) or 0
	local showPearls = pearls > 0 or (tonumber(state.autoRods) or 0) >= 1 or (state.boats and state.boats.Rowboat == true)
	if pearlsPill then
		pearlsPill.Visible = showPearls
		pearlsLabel.Text = tostring(pearls)
	end

	-- Mobile Bag Bar + one-shot pulse when >= 80% full
	local bagCount = tonumber(state.bagCount) or 0
	local bagCap = math.max(1, tonumber(state.bagCapacity) or 5)
	local fillRatio = math.clamp(bagCount / bagCap, 0, 1)
	bagFill.Size = UDim2.fromScale(fillRatio, 1)
	bagFill.BackgroundColor3 = if bagCount >= bagCap then Palette.Colors.DangerAlert else Palette.Colors.Success
	bagLabel.Text = string.format("BAG %d / %d", bagCount, bagCap)

	local nearlyFull = (fillRatio >= 0.8)
	if nearlyFull and not lastBagWarnFull then
		bagScale.Scale = 1.12
		TweenService:Create(bagScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end
	lastBagWarnFull = nearlyFull

	-- Live Golden Starter Tutorial Progress Pill (Steps 1-5 ONLY; smoothly fades out & disappears once completed!)
	local stepIdx = tonumber(state.questStep) or 1
	local curStep = QuestConfig.Steps[stepIdx]
	if nextGoalBtn and nextGoalFill and nextGoalText then
		if not synced or not InputMode.isPC() then
			-- On Mobile, our compact 1-line top-right Main Quest pill already shows your live tutorial step — keep top-center open!
			nextGoalBtn.Visible = false
		elseif curStep then
			wasInTutorialSteps = true
			tutorialFadeActive = false
			tutorialHideToken += 1
			local pVal = math.min(curStep.target, tonumber(state.questProgress) or 0)
			nextGoalBtn.Visible = true
			nextGoalBtn.Position = UDim2.new(0.5, 0, 0, 6)
			nextGoalBtn.Size = UDim2.fromOffset(338, 30)
			nextGoalBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
			nextGoalBtn.BackgroundTransparency = 0
			nextGoalFill.Visible = true
			nextGoalFill.BackgroundTransparency = 0
			nextGoalFill.Size = UDim2.fromScale(math.clamp(pVal / math.max(1, curStep.target), 0, 1), 1)
			nextGoalFill.BackgroundColor3 = Palette.Colors.HeaderGold
			nextGoalText.TextTransparency = 0
			nextGoalText.Text = string.format("⭐ Step %d/%d: %s (%d/%d)", stepIdx, #QuestConfig.Steps, curStep.title, pVal, curStep.target)
		elseif wasInTutorialSteps then
			wasInTutorialSteps = false
			tutorialFadeActive = true
			tutorialHideToken += 1
			local myTok = tutorialHideToken
			nextGoalBtn.Visible = true
			nextGoalBtn.Position = UDim2.new(0.5, 0, 0, 6)
			nextGoalBtn.Size = UDim2.fromOffset(338, 30)
			nextGoalBtn.BackgroundTransparency = 0
			nextGoalFill.Visible = true
			nextGoalFill.BackgroundTransparency = 0
			nextGoalFill.Size = UDim2.fromScale(1, 1)
			nextGoalFill.BackgroundColor3 = Palette.Colors.Success
			nextGoalText.TextTransparency = 0
			nextGoalText.Text = "✅ HARBOR TUTORIAL COMPLETE!"
			task.delay(1.6, function()
				if tutorialHideToken ~= myTok or not nextGoalBtn then
					return
				end
				local fadeInfo = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				local tw = TweenService:Create(nextGoalBtn, fadeInfo, {
					Position = UDim2.new(0.5, 0, 0, -40),
					BackgroundTransparency = 1,
				})
				TweenService:Create(nextGoalFill, fadeInfo, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(nextGoalText, fadeInfo, { TextTransparency = 1 }):Play()
				tw:Play()
				tw.Completed:Connect(function()
					if tutorialHideToken == myTok and nextGoalBtn then
						tutorialFadeActive = false
						nextGoalBtn.Visible = false
					end
				end)
			end)
		elseif not tutorialFadeActive then
			nextGoalBtn.Visible = false
		end
	end

	-- Helper to build right-edge floating "Quests" HUD tracker (clean right-aligned text, thin cyan/green bar, colored rewards!)
	local function colorToHex(c: Color3): string
		return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
	end

	local function formatSideRewardLine(money: number, xp: number, pearls: number, isReady: boolean): string
		if isReady then
			return '<font color="#56E878"><b>★ TAP TO CLAIM! ★</b></font>'
		end
		local parts = {}
		if money > 0 then
			table.insert(parts, string.format('<font color="#FFE066"><b>%s</b></font>', Format.money(money)))
		end
		if xp > 0 then
			table.insert(parts, string.format('<font color="#58D2FF"><b>%dXP</b></font>', xp))
		end
		if pearls > 0 then
			table.insert(parts, string.format('<font color="#F4B8FF"><b>+%d🦪</b></font>', pearls))
		end
		return table.concat(parts, ' <font color="#B8C8DC">|</font> ')
	end

	local function getCompactMainQuestLabel(state: any): string
		local stepIdx = tonumber(state.questStep) or 1
		local stepDef = QuestConfig.Steps[stepIdx]
		if stepDef then
			local p = math.min(stepDef.target, tonumber(state.questProgress) or 0)
			return string.format("⭐ Tutorial: %s (%d/%d) ▼", stepDef.title, p, stepDef.target)
		end
		if sideMainQuestTargetId == "MessinaCompany" then
			local cqIdx = math.max(1, math.floor(tonumber(state.companyQuestIndex) or 1))
			local cq = QuestConfig.CompanyQuests[cqIdx]
			if cq then
				local cp, ct, _, cLocked = QuestConfig.getCompanyProgress(cq, state)
				if cLocked then
					return string.format("🧭 Messina: Lv.%d ▼", cq.minLevel)
				end
				return string.format("🧭 Messina: %s (%d/%d) ▼", cq.shortTitle or cq.title, cp, ct)
			end
		end
		local sqIdx = math.max(1, math.floor(tonumber(state.storyQuestIndex) or 1))
		local sq = QuestConfig.StoryQuests[sqIdx]
		if sq then
			local sp, st = QuestConfig.getStoryProgress(sq, state)
			return string.format("⚓ Harbor: %s (%d/%d) ▼", sq.shortTitle or sq.title, sp, st)
		end
		return "⭐ Daily Quests ▼"
	end

	local function updateSideQuestTracker(state: any)
		if not sideQuestFrame or #sideQuestRows < 4 then
			return
		end
		local claimReadyCount = HudController.getClaimableMissionCount(state)
		if sideQuestClaimBadge then
			sideQuestClaimBadge.Visible = sideQuestCollapsed and (claimReadyCount > 0)
			sideQuestClaimBadge.Text = tostring(claimReadyCount) .. "!"
		end
		sideQuestList.Visible = not sideQuestCollapsed
		sideQuestDivider.Visible = not sideQuestCollapsed
		if sideQuestCollapsed then
			-- Sleek 1-line compact Main Quest pill (default on Mobile!) with tap-to-expand Daily Quests
			sideQuestToggleBtn.Text = "  " .. getCompactMainQuestLabel(state)
			sideQuestToggleBtn.TextSize = 13
			sideQuestToggleBtn.TextColor3 = if claimReadyCount > 0 then Color3.fromRGB(168, 255, 192) else Color3.fromRGB(255, 240, 178)
			sideQuestFrame.Size = UDim2.fromOffset(238, 34)
			sideQuestFrame.BackgroundTransparency = 0.16
			return
		end
		sideQuestToggleBtn.Text = "  QUESTS"
		sideQuestToggleBtn.TextSize = 15
		sideQuestToggleBtn.TextColor3 = Palette.HudGlass.QuestHeaderText
		sideQuestFrame.Size = UDim2.fromOffset(248, 286)
		sideQuestFrame.BackgroundTransparency = 0.18

		type EntrySpec = {
			id: string,
			objRich: string,
			rewardRichOverride: string?,
			barColor: Color3?,
			frac: number,
			ready: boolean,
			money: number,
			xp: number,
			pearls: number,
			actionKind: "ClaimStoryQuest" | "ClaimCompanyQuest" | "ClaimMission" | "OpenQuests",
			missionId: string?,
			progressKey: string,
		}
		local entries: { EntrySpec } = {}

		local curStepIdx = tonumber(state.questStep) or 1
		local curStep = QuestConfig.Steps[curStepIdx]
		local mMap = if type(state.missions) == "table" then state.missions else {}

		-- 1. ROTATING ISLAND QUEST (Row 1): Tutorial OR rotates between HARBOR QUEST (Gold) & MESSINA QUEST (Cyan)
		type MainSlotSpec = EntrySpec & {
			questlineId: "Tutorial" | "HarborStory" | "MessinaCompany",
			headerText: string,
			headerColor: Color3,
		}
		local mainSlots: { MainSlotSpec } = {}
		if curStep then
			local pVal = math.min(curStep.target, tonumber(state.questProgress) or 0)
			table.insert(mainSlots, {
				questlineId = "Tutorial",
				headerText = "TUTORIAL",
				headerColor = Palette.HudGlass.QuestMainGold,
				id = "tut_" .. curStep.id,
				objRich = string.format('<font color="#FFD44A"><b>%s</b></font> (%d/%d)', curStep.title, pVal, curStep.target),
				frac = math.clamp(pVal / math.max(1, curStep.target), 0, 1),
				ready = false,
				money = curStep.rewardMoney or 0,
				xp = curStep.rewardXp or 0,
				pearls = curStep.rewardPearls or 0,
				actionKind = "OpenQuests",
				missionId = nil,
				progressKey = curStep.id .. ":" .. tostring(pVal),
			})
		else
			local curLvl = math.max(1, math.floor(tonumber(state.level) or 1))
			local sqIdx = math.max(1, math.floor(tonumber(state.storyQuestIndex) or 1))
			local sq = QuestConfig.StoryQuests[sqIdx]
			if sq then
				local sqProg, sqTarget, sqReady, sqLocked = QuestConfig.getStoryProgress(sq, state)
				if sqLocked then
					table.insert(mainSlots, {
						questlineId = "HarborStory",
						headerText = "HARBOR QUEST",
						headerColor = Palette.HudGlass.QuestMainGold,
						id = "sq_lock_" .. sq.id,
						objRich = string.format('<font color="#D2A8FF"><b>🔒 Reach Lv.%d</b></font> (%d/%d)', sq.minLevel, curLvl, sq.minLevel),
						rewardRichOverride = string.format('<font color="#C8D6EA">Unlocks: <b>%s</b></font>', sq.shortTitle),
						barColor = Color3.fromRGB(168, 118, 255),
						frac = math.clamp(curLvl / math.max(1, sq.minLevel), 0, 1),
						ready = false,
						money = sq.rewardMoney,
						xp = sq.rewardXp,
						pearls = sq.rewardPearls,
						actionKind = "OpenQuests",
						missionId = nil,
						progressKey = sq.id .. ":L" .. tostring(curLvl),
					})
				else
					table.insert(mainSlots, {
						questlineId = "HarborStory",
						headerText = "HARBOR QUEST",
						headerColor = Palette.HudGlass.QuestMainGold,
						id = "sq_" .. sq.id,
						objRich = string.format('<font color="#FFD44A"><b>Ch.%d %s</b></font> (%d/%d)', sq.chapter, sq.shortTitle, sqProg, sqTarget),
						barColor = if sqReady then Color3.fromRGB(78, 236, 126) else Color3.fromRGB(255, 206, 74),
						frac = math.clamp(sqProg / math.max(1, sqTarget), 0, 1),
						ready = sqReady,
						money = sq.rewardMoney,
						xp = sq.rewardXp,
						pearls = sq.rewardPearls,
						actionKind = if sqReady then "ClaimStoryQuest" else "OpenQuests",
						missionId = sq.id,
						progressKey = sq.id .. ":" .. tostring(sqProg),
					})
				end
			else
				table.insert(mainSlots, {
					questlineId = "HarborStory",
					headerText = "HARBOR QUEST",
					headerColor = Palette.HudGlass.QuestMainGold,
					id = "sq_mystery_done",
					objRich = '<font color="#FFE066"><b>All Harbor Chapters Done!</b></font>',
					rewardRichOverride = '<font color="#D4C6F8">Check Messina & Dailies</font>',
					barColor = Color3.fromRGB(216, 166, 255),
					frac = 1,
					ready = false,
					money = 0,
					xp = 0,
					pearls = 0,
					actionKind = "OpenQuests",
					missionId = nil,
					progressKey = "sq_mystery_done",
				})
			end

			local cqIdx = math.max(1, math.floor(tonumber(state.companyQuestIndex) or 1))
			local cq = QuestConfig.CompanyQuests[cqIdx]
			if cq then
				local cqProg, cqTarget, cqReady, cqLocked = QuestConfig.getCompanyProgress(cq, state)
				if cqLocked then
					table.insert(mainSlots, {
						questlineId = "MessinaCompany",
						headerText = "MESSINA QUEST",
						headerColor = Color3.fromRGB(84, 220, 255),
						id = "cq_lock_" .. cq.id,
						objRich = string.format('<font color="#7CE4FF"><b>🔒 Reach Lv.%d</b></font> (%d/%d)', cq.minLevel, curLvl, cq.minLevel),
						rewardRichOverride = string.format('<font color="#B8ECFF">Unlocks: <b>%s</b></font>', cq.shortTitle),
						barColor = Color3.fromRGB(72, 186, 232),
						frac = math.clamp(curLvl / math.max(1, cq.minLevel), 0, 1),
						ready = false,
						money = cq.rewardMoney,
						xp = cq.rewardXp,
						pearls = cq.rewardPearls,
						actionKind = "OpenQuests",
						missionId = nil,
						progressKey = cq.id .. ":L" .. tostring(curLvl),
					})
				else
					table.insert(mainSlots, {
						questlineId = "MessinaCompany",
						headerText = "MESSINA QUEST",
						headerColor = Color3.fromRGB(84, 220, 255),
						id = "cq_" .. cq.id,
						objRich = string.format('<font color="#54DCFF"><b>Co.%d %s</b></font> (%d/%d)', cq.chapter, cq.shortTitle, cqProg, cqTarget),
						barColor = if cqReady then Color3.fromRGB(78, 236, 126) else Color3.fromRGB(72, 212, 255),
						frac = math.clamp(cqProg / math.max(1, cqTarget), 0, 1),
						ready = cqReady,
						money = cq.rewardMoney,
						xp = cq.rewardXp,
						pearls = cq.rewardPearls,
						actionKind = if cqReady then "ClaimCompanyQuest" else "OpenQuests",
						missionId = cq.id,
						progressKey = cq.id .. ":" .. tostring(cqProg),
					})
				end
			end
		end

		if #mainSlots > 0 then
			local readySig = ""
			for sIdx, slot in ipairs(mainSlots) do
				if slot.ready then
					readySig ..= slot.id .. ";"
				end
			end
			if readySig ~= "" and readySig ~= sideMainLastReadySig then
				for sIdx, slot in ipairs(mainSlots) do
					if slot.ready then
						sideMainSlotIndex = sIdx
						break
					end
				end
			end
			sideMainLastReadySig = readySig
			if sideMainSlotIndex > #mainSlots or sideMainSlotIndex < 1 then
				sideMainSlotIndex = 1
			end
			local chosenMain = mainSlots[sideMainSlotIndex]
			sideMainQuestTargetId = chosenMain.questlineId
			if sideMainHdrLabel then
				sideMainHdrLabel.Text = chosenMain.headerText
				sideMainHdrLabel.TextColor3 = chosenMain.headerColor
			end
			local multi = (#mainSlots > 1)
			if sideMainPrevBtn then
				sideMainPrevBtn.Visible = multi
			end
			if sideMainNextBtn then
				sideMainNextBtn.Visible = multi
			end
			if sideMainDotsLabel then
				sideMainDotsLabel.Visible = multi
				if multi then
					sideMainDotsLabel.Text = if sideMainSlotIndex == 1 then "● ○" else "○ ●"
				end
			end
			table.insert(entries, chosenMain)
		end

		-- 2. DAILY QUESTS (All 3 always visible underneath the rotating Island Quest!)
		local cMap = if type(state.missionCompletions) == "table" then state.missionCompletions else {}
		local maxDaily = QuestConfig.MaxDailyRepeats
		local dailyLimit = 3
		for idx = 1, dailyLimit do
			local m = QuestConfig.RepeatableMissions[idx]
			if m then
				local doneToday = math.clamp(math.floor(tonumber(cMap[m.id]) or 0), 0, maxDaily)
				local dailyFinished = doneToday >= maxDaily
				local prog = if dailyFinished then m.target else math.min(m.target, tonumber(mMap[m.id]) or 0)
				local frac = prog / math.max(1, m.target)
				local ready = (not dailyFinished) and (prog >= m.target)
				local objRich: string
				if dailyFinished then
					objRich = string.format('<font color="#FFD44A"><b>✓ %s</b></font> (%d/%d)', m.title, maxDaily, maxDaily)
				elseif m.id == "CatchRare" then
					objRich = string.format('<font color="#42C8FF"><b>Rare+</b></font> (%d/%d) • %d/%d', prog, m.target, doneToday + 1, maxDaily)
				elseif m.id == "Sell10" then
					objRich = string.format('<font color="#56E878"><b>Sell</b></font> %d/%d • %d/%d', prog, m.target, doneToday + 1, maxDaily)
				else
					objRich = string.format('<font color="#FFE066"><b>Catch</b></font> %d/%d • %d/%d', prog, m.target, doneToday + 1, maxDaily)
				end
				local curLvlMiss = math.max(1, math.floor(tonumber(state.level) or 1))
				table.insert(entries, {
					id = "miss_" .. m.id,
					objRich = objRich,
					frac = math.clamp(frac, 0, 1),
					ready = ready,
					money = QuestConfig.getScaledMissionMoney(m.rewardMoney, curLvlMiss),
					xp = m.rewardXp or 0,
					pearls = m.rewardPearls,
					rewardRichOverride = if dailyFinished then '<font color="#FFD44A"><b>Daily Done!</b></font>' else nil,
					barColor = if dailyFinished then Palette.Colors.HeaderGold else nil,
					actionKind = if ready then "ClaimMission" else "OpenQuests",
					missionId = m.id,
					progressKey = string.format("%s:%d:%d", m.id, prog, doneToday),
				})
			end
		end

		for i, row in ipairs(sideQuestRows) do
			local spec = entries[i]
			if not spec then
				row.btn.Visible = false
				continue
			end
			row.btn.Visible = true
			row.actionKind = spec.actionKind
			row.missionId = spec.missionId
			row.objLabel.Text = spec.objRich
			row.rewardLabel.Text = spec.rewardRichOverride or formatSideRewardLine(spec.money, spec.xp, spec.pearls, spec.ready)

			local targetFillCol = spec.barColor or (if spec.ready then Color3.fromRGB(78, 236, 126) else Color3.fromRGB(58, 214, 255))
			row.barFill.BackgroundColor3 = targetFillCol
			local clampedFrac = math.max(0.03, spec.frac)
			if row.lastFrac < 0 then
				row.barFill.Size = UDim2.fromScale(clampedFrac, 1)
				row.lastFrac = clampedFrac
			elseif math.abs(clampedFrac - row.lastFrac) > 0.002 then
				row.lastFrac = clampedFrac
				TweenService:Create(row.barFill, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = UDim2.fromScale(clampedFrac, 1),
				}):Play()
			end

			if row.lastProgressKey ~= "" and row.lastProgressKey ~= spec.progressKey then
				row.scale.Scale = 1.07
				TweenService:Create(row.scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Scale = 1.0,
				}):Play()
			end
			row.lastProgressKey = spec.progressKey
		end
	end

	-- Unified Menu Badges (Index claimables + Mission claimables + Daily Reward ready + active tutorial indicator!)
	-- Helper so HUD update + manual/auto rotation both call the same tracker updater
	refreshSideQuestTrackerFn = updateSideQuestTracker
	updateSideQuestTracker(state)
	local claimableIdx = IndexController.getClaimableCount(state)
	local claimableMiss = HudController.getClaimableMissionCount(state)
	local dailyReady = if DailyRewardController.isClaimable(state) then 1 else 0
	local totalNotif = claimableIdx + claimableMiss + dailyReady
	if menuBadge then
		menuBadge.Visible = totalNotif > 0
		menuBadge.Text = tostring(totalNotif) .. "!"
	end
	if dockDailyBadge then
		dockDailyBadge.Visible = dailyReady > 0
		dockDailyBadge.Text = "1!"
		dockDailyBadge.BackgroundColor3 = Palette.Colors.Success
	end
	if dockIndexBadge then
		dockIndexBadge.Visible = claimableIdx > 0
		dockIndexBadge.Text = tostring(claimableIdx) .. "!"
	end
	if dockMissionBadge then
		if claimableMiss > 0 then
			dockMissionBadge.Visible = true
			dockMissionBadge.Text = tostring(claimableMiss) .. "!"
			dockMissionBadge.BackgroundColor3 = Palette.Colors.Success
		elseif curStep then
			dockMissionBadge.Visible = true
			dockMissionBadge.Text = string.format("%d/%d", stepIdx, #QuestConfig.Steps)
			dockMissionBadge.BackgroundColor3 = Palette.Colors.HeaderGold
		else
			dockMissionBadge.Visible = false
		end
	end

	-- Comfort settings sync
	local s = state.settings
	if type(s) == "table" then
		local sfxOn = s.sfx ~= false
		local musicVol = if type(s.musicVolume) == "number" then math.clamp(s.musicVolume, 0, 1) elseif s.music == false then 0 else 1.0
		local musicOn = (s.music ~= false) and (musicVol > 0.01)
		local shakeOn = s.shake ~= false
		EffectsController.setMuted(not sfxOn)
		EffectsController.setMusicMuted(not musicOn)
		EffectsController.setMusicVolume(musicVol)
		EffectsController.setShakeEnabled(shakeOn)
		if sfxToggleSwitch then
			sfxToggleSwitch.setState(sfxOn)
		end
		if musicToggleBtn then
			local shortLabel = if musicOn then "HIGH" else "OFF"
			local bestDiff = 99
			for _, lv in ipairs(AudioConfig.MUSIC_VOLUME_LEVELS) do
				local d = math.abs(musicVol - lv.mult)
				if d < bestDiff then
					bestDiff = d
					if lv.mult <= 0 then
						shortLabel = "OFF"
					elseif lv.mult <= 0.35 then
						shortLabel = "LOW"
					elseif lv.mult <= 0.7 then
						shortLabel = "MED"
					else
						shortLabel = "HIGH"
					end
				end
			end
			musicToggleBtn.Text = shortLabel
			musicToggleBtn.BackgroundColor3 = if musicOn then Palette.Colors.Success else Palette.HarborModal.SlatePanel
		end
		if shakeToggleSwitch then
			shakeToggleSwitch.setState(shakeOn)
		end
		local perfMode = if s.perfMode == "Max" or s.perfMode == "Medium" or s.perfMode == "High"
			then s.perfMode
			elseif s.lowVfx == true then "Max"
			else "High"
		local perfTier = if perfMode == "Max" then 2 elseif perfMode == "Medium" then 1 else 0
		local isLowVfx = perfTier >= 1
		local lp = Players.LocalPlayer
		if lp then
			lp:SetAttribute("PerfMode", perfMode)
			lp:SetAttribute("PerfTier", perfTier)
			lp:SetAttribute("LowVfxMode", isLowVfx)
			local sensVal = if type(s.mobileSteerSens) == "number" then math.clamp(s.mobileSteerSens, 0.5, 1.8) else 1.0
			lp:SetAttribute("MobileSteerSens", sensVal)
		end
		if steerSensBtn then
			local sensVal = if type(s.mobileSteerSens) == "number" then math.clamp(s.mobileSteerSens, 0.5, 1.8) else 1.0
			local matchedText = "NORM (1.0×)"
			local matchedColor = Palette.Colors.Success
			local presets = {
				{ mult = 0.65, label = "LOW (0.65×)", color = Palette.Colors.HeaderSky },
				{ mult = 1.00, label = "NORM (1.0×)", color = Palette.Colors.Success },
				{ mult = 1.35, label = "HIGH (1.35×)", color = Palette.Colors.HeaderGold },
				{ mult = 1.70, label = "ULTRA (1.7×)", color = Palette.Colors.CatchGold },
			}
			local bestD = 99
			for _, pr in ipairs(presets) do
				local d = math.abs(sensVal - pr.mult)
				if d < bestD then
					bestD = d
					matchedText = pr.label
					matchedColor = pr.color
				end
			end
			steerSensBtn.Text = matchedText
			steerSensBtn.BackgroundColor3 = matchedColor
		end
		if lowVfxToggleBtn then
			if perfMode == "Max" then
				lowVfxToggleBtn.Text = "LOW"
				lowVfxToggleBtn.BackgroundColor3 = Palette.Colors.Success
			elseif perfMode == "Medium" then
				lowVfxToggleBtn.Text = "PERF"
				lowVfxToggleBtn.BackgroundColor3 = Palette.Colors.HeaderGold
			else
				lowVfxToggleBtn.Text = "HIGH"
				lowVfxToggleBtn.BackgroundColor3 = Palette.Colors.HeaderSky
			end
		end
		if lowVfxDescLabel then
			if perfMode == "Max" then
				lowVfxDescLabel.Text = "Max FPS + Essential Weather & Light Fog"
			elseif perfMode == "Medium" then
				lowVfxDescLabel.Text = "Balanced Clouds, Weather Fog & Smooth FPS"
			else
				lowVfxDescLabel.Text = "Full Fog, Distance Blur, Mood Lighting & Shadows"
			end
		end
		if autoFishToggleSwitch then
			local autoFishOn = s.autoFish == true
			autoFishToggleSwitch.setState(autoFishOn)
		end
		local curLvl = math.max(1, math.floor(tonumber(state.level) or 1))
		local acUnlocked = Progression.isUnlocked("Automation", "AutoCollectCash", curLvl)
		local acActiveNow = acUnlocked and ((tonumber(state.autoCollectExpiresAt) or 0) > os.time())
		local stockOn = s.autoStock ~= false
		if autoStockSettingBtn then
			if acActiveNow then
				autoStockSettingBtn.Text = if stockOn then "✓ PASS: ON" else "⏸ PAUSED"
				autoStockSettingBtn.BackgroundColor3 = if stockOn then Palette.Colors.Success else Palette.HarborModal.SlatePanel
			elseif acUnlocked then
				autoStockSettingBtn.Text = "🔒 OFF (NO PASS)"
				autoStockSettingBtn.BackgroundColor3 = Color3.fromRGB(78, 56, 36)
			else
				autoStockSettingBtn.Text = string.format("🔒 LV.%d", Progression.getRequiredLevel("Automation", "AutoCollectCash"))
				autoStockSettingBtn.BackgroundColor3 = Color3.fromRGB(58, 64, 78)
			end
		end
		refreshPassTimerChip(state)
	end

	if UIState.isMenuOpen("Shop") then
		local shopSig = computeShopSignature(state)
		if shopSig ~= lastShopSignature then
			rebuildShopItems()
		end
	end
	if UIState.isMenuOpen("Quests") then
		local missSig = computeMissionsSignature(state)
		if missSig ~= mState.lastMissionsSignature then
			rebuildMissionsPanel(state)
		end
	end

	refreshUiTutorialArrow()
end

function HudController.openShop(initialTab: string?, bagsOnly: boolean?)
	shopBagsOnly = (bagsOnly == true)
	if shopBagsOnly then
		-- Harbor Quartermaster on player plot: shows Bags + Auto-Idle + 2× Cash Boosts!
		activeShopTab = if initialTab == "AutoCollect"
			then "AutoCollect"
			elseif initialTab == "DoubleCash" then "DoubleCash"
			else "Bags"
		if shopTabCol then
			shopTabCol.Visible = true
		end
		for tId, btn in pairs(shopTabButtons) do
			btn.Visible = (tId == "Bags" or tId == "AutoCollect" or tId == "DoubleCash")
		end
		if shopScroll then
			shopScroll.Position = UDim2.new(0, 104, 0, 0)
			shopScroll.Size = UDim2.new(1, -104, 1, 0)
		end
		if shopPanel then
			shopPanel.titleLabel.Text = "Harbor Quartermaster"
			shopPanel.setHeaderColor(Palette.Colors.HarborBrass)
		end
	else
		if type(initialTab) == "string" and shopTabButtons[initialTab] and initialTab ~= "AutoCollect" and initialTab ~= "DoubleCash" then
			activeShopTab = initialTab
		elseif activeShopTab == "AutoCollect" or activeShopTab == "DoubleCash" then
			activeShopTab = "Rods"
		end
		if shopTabCol then
			shopTabCol.Visible = true
		end
		for tId, btn in pairs(shopTabButtons) do
			btn.Visible = (tId ~= "AutoCollect" and tId ~= "DoubleCash")
		end
		if shopScroll then
			shopScroll.Position = UDim2.new(0, 104, 0, 0)
			shopScroll.Size = UDim2.new(1, -104, 1, 0)
		end
		if shopPanel then
			shopPanel.titleLabel.Text = "⚓ Harbor Shop"
			shopPanel.setHeaderColor(Palette.Colors.HeaderGold)
		end
	end
	shopConfirmBox.Visible = false
	rebuildShopItems()
	if not UIState.isMenuOpen("Shop") then
		UIState.openMenu("Shop")
	end
end

local function wirePrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_HarborWired") then
		return
	end
	prompt:SetAttribute("_HarborWired", true)

	if prompt.Name == "OpenShopPrompt" then
		prompt.Triggered:Connect(function()
			HudController.openShop(nil, false)
		end)
	elseif prompt.Name == "BagMerchantPrompt" then
		prompt.Triggered:Connect(function()
			HudController.openShop("Bags", true)
		end)
	elseif prompt.Name == "AquariumPrompt" then
		prompt.Triggered:Connect(function()
			UIState.openMenu("Aquarium")
		end)
	elseif prompt.Name == "ChestPrompt" then
		prompt.Triggered:Connect(function()
			UIState.openMenu("Chest")
		end)
	elseif prompt.Name == "UpgradeAutoRodPrompt" then
		prompt.Triggered:Connect(function()
			local spotIdx = tonumber(prompt:GetAttribute("SpotIndex")) or 1
			AutoRodController.openToSpot(spotIdx)
		end)
	elseif prompt.Name == "CollectBucketPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("CollectBucket"):FireServer()
		end)
	elseif prompt.Name == "StockMarketPrompt" then
		prompt.Triggered:Connect(function()
			RareSaleGuard.confirmOrExecute("StockAll", nil, function()
				Net.get("StockAll"):FireServer()
			end)
		end)
	elseif prompt.Name == "CollectCashPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("CollectCash"):FireServer()
		end)
	end
end

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	hudGui = Instance.new("ScreenGui")
	hudGui.Name = "HarborHudGui"
	hudGui.ResetOnSpawn = false
	hudGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	hudGui.DisplayOrder = 10
	hudGui.Parent = playerGui

	hudRoot = Instance.new("Frame")
	hudRoot.Name = "HudRoot"
	hudRoot.Size = UDim2.fromScale(1, 1)
	hudRoot.BackgroundTransparency = 1
	hudRoot.Parent = hudGui

	-- TOP-LEFT CURRENCY BAR (Cash + Pearls + active 2× Cash Boost timer — directly above the Upscaled Circular Compass!)
	local topLeftBar = Instance.new("Frame")
	topLeftBar.Name = "TopLeftCurrencyBar"
	topLeftBar.Size = UDim2.fromOffset(368, 40)
	topLeftBar.Position = UDim2.new(0, 12, 0, 56)
	topLeftBar.AnchorPoint = Vector2.new(0, 0)
	topLeftBar.BackgroundTransparency = 1
	topLeftBar.Parent = hudRoot

	local topLeftScale = Instance.new("UIScale")
	topLeftScale.Scale = 1
	topLeftScale.Parent = topLeftBar

	local topLeftLayout = Instance.new("UIListLayout")
	topLeftLayout.FillDirection = Enum.FillDirection.Horizontal
	topLeftLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	topLeftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLeftLayout.Padding = UDim.new(0, 6)
	topLeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLeftLayout.Parent = topLeftBar

	-- TOP-RIGHT STATUS BAR (Day/Night Tide + Auto-Idle + Offline Cap + Potion — right above Main & Daily Quests!)
	local topRightBar = Instance.new("Frame")
	topRightBar.Name = "TopRightStatusBar"
	topRightBar.Size = UDim2.fromOffset(480, 40)
	topRightBar.Position = UDim2.new(1, -12, 0, 56)
	topRightBar.AnchorPoint = Vector2.new(1, 0)
	topRightBar.BackgroundTransparency = 1
	topRightBar.Parent = hudRoot

	local topRightScale = Instance.new("UIScale")
	topRightScale.Scale = 1
	topRightScale.Parent = topRightBar

	local topRightLayout = Instance.new("UIListLayout")
	topRightLayout.FillDirection = Enum.FillDirection.Horizontal
	topRightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	topRightLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topRightLayout.Padding = UDim.new(0, 6)
	topRightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topRightLayout.Parent = topRightBar

	local G = Palette.HudGlass

	moneyPill = ChunkyUI.createGlassPill({
		name = "MoneyPill",
		size = UDim2.fromOffset(132, 36),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = G.CashBg,
		bgTransparency = 0.14,
		borderColor = G.CashBorder,
		borderThickness = 1.6,
		cornerRadius = G.RadiusPill,
		parent = topLeftBar,
		zIndex = 10,
	})
	moneyPill.LayoutOrder = 1
	moneyPillScale = Instance.new("UIScale")
	moneyPillScale.Scale = 1
	moneyPillScale.Parent = moneyPill

	ChunkyUI.attachHudIcon3D(moneyPill, "CashStack", UDim2.fromOffset(26, 26), UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5), 12)

	moneyLabel = ChunkyUI.createLabel({
		name = "MoneyText",
		text = "$100",
		size = UDim2.new(1, -38, 1, 0),
		position = UDim2.new(0, 34, 0, 0),
		textColor = G.CashText,
		textSize = 15,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = moneyPill,
		zIndex = 12,
		stroke = true,
	})

	-- SLEEK FULL-WIDTH BOTTOM HUD EXP BAR (Reference Image 1: ultra-slim amber-gold progress bar across bottom edge!)
	levelPill = Instance.new("Frame")
	levelPill.Name = "BottomXpBar"
	levelPill.Size = UDim2.new(1, -12, 0, 18)
	levelPill.Position = UDim2.new(0.5, 0, 1, -2)
	levelPill.AnchorPoint = Vector2.new(0.5, 1)
	levelPill.BackgroundColor3 = G.BgDark
	levelPill.BackgroundTransparency = 0.14
	levelPill.BorderSizePixel = 0
	levelPill.ZIndex = 14
	levelPill.Parent = hudRoot
	ChunkyUI.applyPixelChrome(levelPill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = G.BgDark,
		bgTransparency = 0.14,
		borderColor = Color3.fromRGB(58, 86, 118),
		borderTransparency = 0.25,
	})

	levelPillScale = Instance.new("UIScale")
	levelPillScale.Scale = 1
	levelPillScale.Parent = levelPill

	local xpTrack = Instance.new("Frame")
	xpTrack.Name = "XpTrack"
	xpTrack.Size = UDim2.new(1, -86, 0, 8)
	xpTrack.Position = UDim2.new(0, 80, 0.5, 0)
	xpTrack.AnchorPoint = Vector2.new(0, 0.5)
	xpTrack.BackgroundColor3 = Color3.fromRGB(16, 26, 40)
	xpTrack.BorderSizePixel = 0
	xpTrack.ClipsDescendants = true
	xpTrack.ZIndex = 15
	xpTrack.Parent = levelPill
	ChunkyUI.applyPixelChrome(xpTrack, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 26, 40),
		borderColor = Color3.fromRGB(48, 72, 98),
		borderTransparency = 0.25,
	})

	levelXpFill = Instance.new("Frame")
	levelXpFill.Name = "XpFill"
	levelXpFill.Size = UDim2.fromScale(0, 1)
	levelXpFill.BackgroundColor3 = Color3.fromRGB(246, 186, 52)
	levelXpFill.BorderSizePixel = 0
	levelXpFill.ZIndex = 16
	levelXpFill.Parent = xpTrack

	local xpGrad = Instance.new("UIGradient")
	xpGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(238, 128, 32)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 198, 56)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 232, 118)),
	})
	xpGrad.Parent = levelXpFill

	xpFlashBar = Instance.new("Frame")
	xpFlashBar.Name = "XpFlashWave"
	xpFlashBar.Size = UDim2.fromScale(1, 1)
	xpFlashBar.BackgroundColor3 = Color3.fromRGB(255, 252, 206)
	xpFlashBar.BackgroundTransparency = 1
	xpFlashBar.BorderSizePixel = 0
	xpFlashBar.ZIndex = 17
	xpFlashBar.Parent = xpTrack

	levelBadgeLabel = ChunkyUI.createLabel({
		name = "LevelBadge",
		text = "LV. 1",
		size = UDim2.fromOffset(74, 18),
		position = UDim2.new(0, 6, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Color3.fromRGB(224, 236, 248),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = levelPill,
		zIndex = 20,
		stroke = true,
	})
	levelBadgeLabel.RichText = true

	levelLabel = ChunkyUI.createLabel({
		name = "LevelText",
		text = "0%",
		size = UDim2.fromOffset(100, 18),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Palette.Colors.SailCream,
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = levelPill,
		zIndex = 20,
		stroke = true,
	})
	levelLabel.TextTruncate = Enum.TextTruncate.AtEnd

	-- Celebratory Animated Level-Up Banner Overlay (non-blocking upper-center golden VFX card!)
	local lvlGui = Instance.new("ScreenGui")
	lvlGui.Name = "HarborLevelUpGui"
	lvlGui.ResetOnSpawn = false
	lvlGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	lvlGui.DisplayOrder = 33
	lvlGui.Parent = playerGui

	levelUpBanner = ChunkyUI.createPanel({
		name = "LevelUpBanner",
		size = UDim2.fromOffset(440, 114),
		position = UDim2.new(0.5, 0, 0.16, 0),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.DarkPanelBg,
		rimColor = Palette.Colors.HarborBrass,
		strokeColor = Palette.Colors.HarborBrass,
		strokeThickness = 3.2,
		cornerDots = true,
		parent = lvlGui,
		zIndex = 34,
	})
	levelUpBanner.Visible = false
	ChunkyUI.addCardAura(levelUpBanner, Palette.Colors.HeaderGold, {
		sunburst = true,
		slash = true,
		rarity = "Legendary",
		zIndex = 34,
	})

	levelUpBannerScale = Instance.new("UIScale")
	levelUpBannerScale.Scale = 1
	levelUpBannerScale.Parent = levelUpBanner

	-- Tap-to-dismiss hit overlay on Level-Up Banner so players on phones can clear it instantly if desired!
	local levelUpDismissHit = Instance.new("TextButton")
	levelUpDismissHit.Name = "TapDismissLevelUpBtn"
	levelUpDismissHit.Size = UDim2.fromScale(1, 1)
	levelUpDismissHit.BackgroundTransparency = 1
	levelUpDismissHit.Text = ""
	levelUpDismissHit.AutoButtonColor = false
	levelUpDismissHit.ZIndex = 38
	levelUpDismissHit.Parent = levelUpBanner
	levelUpDismissHit.Activated:Connect(function()
		levelUpToken += 1
		levelUpBanner.Visible = false
	end)

	levelUpTitleLbl = ChunkyUI.createLabel({
		name = "LevelUpTitle",
		text = "⭐ LEVEL UP!  LV.2 ⭐",
		size = UDim2.new(1, -24, 0, 38),
		position = UDim2.new(0, 12, 0, 12),
		textColor = Palette.Colors.HarborBrass,
		textSize = 24,
		font = Palette.Fonts.Banner,
		parent = levelUpBanner,
		zIndex = 36,
		stroke = true,
	})

	levelUpSubLbl = ChunkyUI.createLabel({
		name = "LevelUpSub",
		text = "+$50 Coins",
		size = UDim2.new(1, -24, 0, 50),
		position = UDim2.new(0, 12, 0, 54),
		textColor = Palette.Colors.SailCream,
		textSize = 14,
		parent = levelUpBanner,
		zIndex = 36,
		stroke = true,
	})
	levelUpSubLbl.TextWrapped = true

	pearlsPill = ChunkyUI.createGlassPill({
		name = "PearlsPill",
		size = UDim2.fromOffset(88, 36),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = G.PearlBg,
		bgTransparency = 0.14,
		borderColor = G.PearlBorder,
		borderThickness = 1.6,
		cornerRadius = G.RadiusPill,
		parent = topLeftBar,
		zIndex = 10,
	})
	pearlsPill.LayoutOrder = 2
	pearlsPill.Visible = false

	ChunkyUI.attachHudIcon3D(pearlsPill, "PearlShell", UDim2.fromOffset(25, 25), UDim2.new(0, 6, 0.5, 0), Vector2.new(0, 0.5), 12)

	pearlsLabel = ChunkyUI.createLabel({
		name = "PearlsText",
		text = "0",
		size = UDim2.new(1, -36, 1, 0),
		position = UDim2.new(0, 34, 0, 0),
		textColor = G.PearlText,
		textSize = 15,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = pearlsPill,
		zIndex = 12,
		stroke = true,
	})

	-- Passive non-clickable 2× Cash countdown chip (strictly display-only while active; buy exclusively at plot Harbor Quartermaster!)
	doubleCashPill = ChunkyUI.createGlassPill({
		name = "DoubleCashPill",
		size = UDim2.fromOffset(112, 36),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = G.PearlBg,
		bgTransparency = 0.14,
		borderColor = G.PearlBorder,
		borderThickness = 1.6,
		cornerRadius = G.RadiusPill,
		parent = topLeftBar,
		zIndex = 10,
	})
	doubleCashPill.LayoutOrder = 3
	doubleCashPill.Visible = false

	doubleCashLabel = ChunkyUI.createLabel({
		name = "DoubleCashText",
		text = "💰 2× 30:00",
		size = UDim2.fromScale(1, 1),
		textColor = G.PearlText,
		textSize = 13,
		font = Palette.Fonts.Body,
		parent = doubleCashPill,
		zIndex = 12,
		stroke = true,
	})

	weatherChipBtn = ChunkyUI.createGlassButton({
		name = "WeatherChip",
		text = "☀ Clear",
		size = UDim2.fromOffset(82, 34),
		bgColor = G.Bg,
		borderColor = G.Border,
		textSize = 13,
		parent = topRightBar,
		zIndex = 10,
		onClick = function()
			local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
			ToastQueue.push({
				text = string.format("%s %s — %s", wSpec.icon, wSpec.label, wSpec.perkSummary),
				color = wSpec.badgeColor,
				duration = 3.0,
				mergeKey = "WeatherTip",
			})
		end,
	})
	weatherChipBtn.LayoutOrder = 2

	tideChipBtn = ChunkyUI.createGlassButton({
		name = "TideChip",
		text = "⏱ 7:00",
		size = UDim2.fromOffset(78, 34),
		bgColor = G.Bg,
		borderColor = G.Border,
		textSize = 13,
		parent = topRightBar,
		zIndex = 10,
		onClick = function()
			local isNight = workspace:GetAttribute("IsNightTide") == true
			ToastQueue.push({
				text = if isNight then "🌙 Night Tide! 3 Glow Fish active & Nets haul 1.5x faster!" else "☀ Sunny Day — Night Tide brings 3 Glow Fish + 1.5x faster Nets!",
				color = if isNight then Palette.Colors.HeaderPurple else Palette.Colors.HeaderSky,
				duration = 2.6,
				mergeKey = "TideTip",
			})
		end,
	})
	tideChipBtn.LayoutOrder = 4

	-- Merged Top-Right ⚡ Auto-Idle Button (Pass Timer + Toggleable ON/PAUSED ONLY while Auto-Collect Pass is active!)
	autoIdleChipBtn = ChunkyUI.createGlassButton({
		name = "AutoIdleBtn",
		text = "🔒 Auto-Idle (Lv.12)",
		size = UDim2.fromOffset(132, 34),
		bgColor = G.Bg,
		borderColor = G.Border,
		textSize = 12,
		richText = true,
		parent = topRightBar,
		zIndex = 10,
		onClick = function()
			local st = State.get()
			local curLvl = math.max(1, math.floor(tonumber(st.level) or 1))
			local reqLvl = Progression.getRequiredLevel("Automation", "AutoCollectCash")
			if not Progression.isUnlocked("Automation", "AutoCollectCash", curLvl) then
				ToastQueue.push({
					text = string.format("🔒 In-game Auto-Idle unlocks at Lv.%d (buy passes at your Harbor Quartermaster)!", reqLvl),
					color = Palette.Colors.HeaderSky,
					duration = 2.8,
					mergeKey = "AutoIdleInfo",
				})
				return
			end
			local acRem = math.max(0, (tonumber(st.autoCollectExpiresAt) or 0) - os.time())
			if acRem <= 0 then
				QuestController.showQuartermasterGuide()
				ToastQueue.push({
					text = "⚡ No active Auto-Idle Pass! Follow the gold arrow to your Harbor Quartermaster to buy a 1h / 4h / 8h pass.",
					color = Palette.Colors.HarborBrass,
					duration = 3.2,
					mergeKey = "AutoIdleInfo",
				})
				return
			end
			-- Active pass present -> toggle in-game Auto-Idle (Auto-Stock + Auto-Collect) ON/PAUSED!
			local s = if type(st.settings) == "table" then st.settings else { autoStock = true }
			local nextVal = not (s.autoStock ~= false)
			EffectsController.playSound(if nextVal then "ToggleOn" else "ToggleOff")
			Net.get("UpdateSettings"):FireServer({ autoStock = nextVal })
			local hrs = math.floor(acRem / 3600)
			local mins = math.floor((acRem % 3600) / 60)
			local tStr = if hrs > 0 then string.format("%dh %02dm", hrs, mins) else string.format("%dm", math.max(1, mins))
			ToastQueue.push({
				text = if nextVal
					then string.format("⚡ Auto-Idle ON (%s left) — auto-stocking bucket fish & collecting cash!", tStr)
					else string.format("⏸ Auto-Idle PAUSED (%s left) — click again anytime to resume!", tStr),
				color = if nextVal then Palette.Colors.Success else Palette.Colors.HeaderSky,
				duration = 2.4,
				mergeKey = "AutoIdleInfo",
			})
		end,
	})
	autoIdleChipBtn.LayoutOrder = 3

	-- Tiny Top-Right Offline Cap Indicator Chip (Harbor Shop Offline Earnings Cap: 2h / 3h / 4h!)
	offlineCapChipBtn = ChunkyUI.createGlassButton({
		name = "OfflineCapChip",
		text = "⏱ Off 2h",
		size = UDim2.fromOffset(78, 34),
		bgColor = G.Bg,
		borderColor = G.Border,
		textSize = 12,
		parent = topRightBar,
		zIndex = 10,
		onClick = function()
			local st = State.get()
			local offCap = math.max(2, math.floor(tonumber(st.offlineCapHours) or 2))
			if offCap < 4 then
				QuestController.showShopGuide()
			end
			local msg = if offCap >= 4
				then "⏱ Offline Cap: 4h (MAX) — Auto Rods & Harbor Trawl Net earn up to 4h while you're offline!"
				else string.format("⏱ Offline Cap: %dh — Follow the green arrow to the Harbor Shop (Net & Offline tab) to upgrade!", offCap)
			ToastQueue.push({
				text = msg,
				color = Palette.Colors.HeaderSky,
				duration = 2.8,
				mergeKey = "OfflineCapInfo",
			})
		end,
	})
	offlineCapChipBtn.LayoutOrder = 1

	-- Live Active Luck Potion Countdown Pill (auto-shown left of OfflineCapChip while a Luck Potion is active!)
	potionPill = ChunkyUI.createGlassPill({
		name = "PotionPill",
		size = UDim2.fromOffset(122, 34),
		position = UDim2.new(0, 0, 0, 0),
		bgColor = G.CashBg,
		bgTransparency = 0.14,
		borderColor = G.CashBorder,
		borderThickness = 1.6,
		cornerRadius = G.RadiusPill,
		parent = topRightBar,
		zIndex = 10,
	})
	potionPill.LayoutOrder = 0
	potionPill.Visible = false

	potionLabel = ChunkyUI.createLabel({
		name = "PotionText",
		text = "🧪 +35% 5:00",
		size = UDim2.new(1, -8, 1, 0),
		position = UDim2.new(0, 4, 0, 0),
		textColor = Color3.fromRGB(152, 255, 184),
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = potionPill,
		zIndex = 12,
		stroke = true,
	})

	-- MOBILE LEFT-EDGE POP-OUT MENU TAB (crisp 3-bar custom pixel hamburger icon — never renders missing Unicode glyph!)
	menuBtn = ChunkyUI.createGlossyButton({
		name = "MenuBtn",
		text = "",
		size = UDim2.fromOffset(48, 44),
		position = UDim2.new(0, 8, 0.44, 0),
		anchorPoint = Vector2.new(0, 0.5),
		color = Palette.Colors.DarkPanelBg,
		textSize = 18,
		parent = hudRoot,
		zIndex = 14,
		onClick = function()
			UIState.toggleMenuDock()
		end,
	})
	for idx, barY in ipairs({ -7, 0, 7 }) do
		local bar = Instance.new("Frame")
		bar.Name = "HamburgerBar_" .. tostring(idx)
		bar.Size = UDim2.fromOffset(22, 3)
		bar.Position = UDim2.new(0.5, 0, 0.5, barY)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.BackgroundColor3 = Palette.Colors.SailCream
		bar.BorderSizePixel = 0
		bar.ZIndex = 16
		bar.Parent = menuBtn
		ChunkyUI.addStroke(bar, 1.0, Palette.Colors.OutlineDark)
	end
	local menuBtnScale = Instance.new("UIScale")
	menuBtnScale.Scale = 1
	menuBtnScale.Parent = menuBtn
	UiArrowTutorial.registerTarget("MobileMenuBtn", menuBtn, "Right", "MENU!")

	menuBadge = ChunkyUI.createLabel({
		name = "MenuBadge",
		text = "1!",
		size = UDim2.fromOffset(24, 20),
		position = UDim2.new(1, 3, 0, -6),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 12,
		parent = menuBtn,
		zIndex = 17,
		stroke = true,
	})
	menuBadge.BackgroundTransparency = 0
	menuBadge.BackgroundColor3 = Palette.Colors.CloseRed
	menuBadge.Visible = false
	ChunkyUI.addCorner(menuBadge, UDim.new(1, 0))
	ChunkyUI.addStroke(menuBadge, 2, Palette.Colors.OutlineDark)

	-- Transparent tap-anywhere dismiss overlay behind mobile MenuDock so tapping outside closes the drawer cleanly!
	local menuDockDismiss = Instance.new("TextButton")
	menuDockDismiss.Name = "MenuDockDismiss"
	menuDockDismiss.Size = UDim2.fromScale(1, 1)
	menuDockDismiss.BackgroundTransparency = 1
	menuDockDismiss.Text = ""
	menuDockDismiss.Visible = false
	menuDockDismiss.ZIndex = 13
	menuDockDismiss.Parent = hudRoot
	menuDockDismiss.Activated:Connect(function()
		UIState.toggleMenuDock(false)
	end)

	-- Mobile 5x2 Chunky Icon-Tile Pop-Out Drawer (dark charcoal panel + vibrant icon tiles!)
	menuDock = ChunkyUI.createPanel({
		name = "MenuDock",
		size = UDim2.fromOffset(348, 146),
		position = UDim2.new(0, 62, 0.44, 0),
		anchorPoint = Vector2.new(0, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = hudRoot,
		zIndex = 14,
	})
	menuDock.Visible = false
	local menuDockScale = Instance.new("UIScale")
	menuDockScale.Scale = 1
	menuDockScale.Parent = menuDock

	local dockGridHolder = Instance.new("Frame")
	dockGridHolder.Name = "DockGridHolder"
	dockGridHolder.Size = UDim2.fromScale(1, 1)
	dockGridHolder.BackgroundTransparency = 1
	dockGridHolder.ZIndex = 15
	dockGridHolder.Parent = menuDock

	local dockGrid = Instance.new("UIGridLayout")
	dockGrid.CellSize = UDim2.fromOffset(60, 60)
	dockGrid.CellPadding = UDim2.fromOffset(8, 8)
	dockGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockGrid.VerticalAlignment = Enum.VerticalAlignment.Center
	dockGrid.Parent = dockGridHolder

	local function addDockTile(name: string, icon3D: string, label: string, color: Color3, onClick: () -> ()): (TextButton, TextLabel)
		local btn, _, badge = ChunkyUI.createIconTile({
			name = name,
			icon = "",
			icon3D = icon3D,
			label = label,
			color = color,
			size = UDim2.fromOffset(60, 60),
			parent = dockGridHolder,
			zIndex = 15,
			onClick = function()
				UIState.toggleMenuDock(false)
				onClick()
			end,
		})
		return btn, badge
	end

	addDockTile("DockBag", "Bag", "Inventory", Palette.Colors.DockWood, function()
		UIState.openMenu("Bag")
	end)
	local idxTile, idxBadge = addDockTile("DockIndex", "Index", "Index", Palette.Colors.HeaderSky, function()
		UIState.openMenu("Index")
	end)
	dockIndexBadge = idxBadge
	UiArrowTutorial.registerTarget("MobileDockIndex", idxTile, "Top", "REWARD!")

	local missTile, missBadge = addDockTile("DockMissions", "Quests", "Missions", Palette.Colors.HeaderGold, function()
		UIState.openMenu("Quests")
	end)
	dockMissionBadge = missBadge
	UiArrowTutorial.registerTarget("MobileDockMissions", missTile, "Top", "CLAIM!")

	addDockTile("DockMyPlot", "Plot", "Plot", Palette.Colors.Success, function()
		Net.get("TeleportHome"):FireServer()
	end)
	addDockTile("DockTravel", "Travel", "Travel", Palette.Colors.HeaderSky, function()
		UIState.openMenu("Teleport")
	end)
	addDockTile("DockRanks", "Ranks", "Ranks", Palette.Colors.HeaderGold, function()
		UIState.openMenu("Leaderboard")
	end)
	addDockTile("DockSettings", "Setup", "Settings", Palette.Colors.SlateSilver, function()
		UIState.openMenu("Settings")
	end)
	local _, dBadge = addDockTile("DockDaily", "Daily", "Daily", Palette.Colors.Success, function()
		UIState.openMenu("Daily")
	end)
	dockDailyBadge = dBadge
	addDockTile("DockAutoRods", "Auto", "Auto", Color3.fromRGB(214, 118, 52), function()
		AutoRodController.openToSpot(1)
	end)
	addDockTile("DockShopPath", "Guide", "Guide", Color3.fromRGB(48, 174, 112), function()
		QuestController.showShopGuide()
	end)

	-- MOBILE BOTTOM-CENTER BAG BAR (hidden on PC!)
	bagBarBtn = Instance.new("TextButton")
	bagBarBtn.Name = "BagBarBtn"
	bagBarBtn.Size = UDim2.fromOffset(122, 38)
	bagBarBtn.Position = UDim2.new(0.5, 16, 1, -38)
	bagBarBtn.AnchorPoint = Vector2.new(0.5, 1)
	bagBarBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
	bagBarBtn.BorderSizePixel = 0
	bagBarBtn.Text = ""
	bagBarBtn.AutoButtonColor = true
	bagBarBtn.ZIndex = 10
	bagBarBtn.Parent = hudRoot
	ChunkyUI.addCorner(bagBarBtn, Palette.UI.SmallCornerRadius)
	ChunkyUI.addStroke(bagBarBtn, 2.8, Palette.Colors.OutlineDark)

	bagScale = Instance.new("UIScale")
	bagScale.Scale = 1
	bagScale.Parent = bagBarBtn

	bagFill = Instance.new("Frame")
	bagFill.Size = UDim2.fromScale(0, 1)
	bagFill.BackgroundColor3 = Palette.Colors.Success
	bagFill.BorderSizePixel = 0
	bagFill.ZIndex = 11
	bagFill.Parent = bagBarBtn
	ChunkyUI.addCorner(bagFill, Palette.UI.SmallCornerRadius)

	bagLabel = ChunkyUI.createLabel({
		name = "BagLabel",
		text = "BAG 0 / 5",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 13,
		parent = bagBarBtn,
		zIndex = 12,
		stroke = true,
	})
	bagBarBtn.MouseButton1Click:Connect(function()
		UIState.openMenu("Bag")
	end)

	-- LIVE TUTORIAL PROGRESS BAR (Steps 1-5) / NEXT GOAL BOX (VERY TOP CENTER!)
	nextGoalBtn = Instance.new("TextButton")
	nextGoalBtn.Name = "NextGoalChip"
	nextGoalBtn.Size = UDim2.fromOffset(338, 30)
	nextGoalBtn.Position = UDim2.new(0.5, 0, 0, 6)
	nextGoalBtn.AnchorPoint = Vector2.new(0.5, 0)
	nextGoalBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
	nextGoalBtn.BorderSizePixel = 0
	nextGoalBtn.Text = ""
	nextGoalBtn.AutoButtonColor = false
	nextGoalBtn.ClipsDescendants = true
	nextGoalBtn.Visible = false
	nextGoalBtn.ZIndex = 10
	nextGoalBtn.Parent = hudRoot
	ChunkyUI.addStroke(nextGoalBtn, 2.4, Palette.Colors.OutlineDark)

	local nextGoalScale = Instance.new("UIScale")
	nextGoalScale.Scale = 1
	nextGoalScale.Parent = nextGoalBtn

	local goalInner = Instance.new("Frame")
	goalInner.Name = "PixelInner"
	goalInner.Size = UDim2.new(1, -4, 1, -4)
	goalInner.Position = UDim2.fromOffset(2, 2)
	goalInner.BackgroundTransparency = 1
	goalInner.ZIndex = 13
	goalInner.Parent = nextGoalBtn
	ChunkyUI.addStroke(goalInner, 1.4, Palette.Colors.HarborBrass)

	nextGoalFill = Instance.new("Frame")
	nextGoalFill.Name = "TutorialFill"
	nextGoalFill.Size = UDim2.fromScale(0, 1)
	nextGoalFill.BackgroundColor3 = Palette.Colors.HeaderGold
	nextGoalFill.BorderSizePixel = 0
	nextGoalFill.ZIndex = 11
	nextGoalFill.Parent = nextGoalBtn

	nextGoalText = ChunkyUI.createLabel({
		name = "GoalLabel",
		text = "⭐ Step 1/5: Catch 5 Fish (0/5)",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.new(0, 8, 0, 0),
		textColor = Palette.Colors.SailCream,
		textSize = 12,
		font = Palette.Fonts.Body,
		parent = nextGoalBtn,
		zIndex = 12,
		stroke = true,
	})
	nextGoalText.TextWrapped = false
	nextGoalText.TextTruncate = Enum.TextTruncate.AtEnd

	nextGoalBtn.Activated:Connect(function()
		local st = State.get()
		if QuestConfig.Steps[tonumber(st.questStep) or 1] then
			UIState.openMenu("Quests")
		end
	end)

	-- FROSTED MARITIME GLASS RIGHT-SIDE "QUESTS" CARD (Reference Image 1)
	sideQuestFrame = Instance.new("Frame")
	sideQuestFrame.Name = "SideQuestTracker"
	sideQuestFrame.Size = UDim2.fromOffset(248, 286)
	sideQuestFrame.Position = UDim2.new(1, -10, 0, 102)
	sideQuestFrame.AnchorPoint = Vector2.new(1, 0)
	sideQuestFrame.BackgroundColor3 = G.QuestBg
	sideQuestFrame.BackgroundTransparency = 0.18
	sideQuestFrame.BorderSizePixel = 0
	sideQuestFrame.ClipsDescendants = false
	sideQuestFrame.ZIndex = 10
	sideQuestFrame.Parent = hudRoot

	ChunkyUI.applyPixelChrome(sideQuestFrame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = G.QuestBg,
		bgTransparency = 0.14,
		borderColor = G.QuestBorder,
		borderTransparency = 0.16,
		topInnerHighlight = true,
	})

	sideQuestScale = Instance.new("UIScale")
	sideQuestScale.Scale = 1
	sideQuestScale.Parent = sideQuestFrame

	sideQuestToggleBtn = Instance.new("TextButton")
	sideQuestToggleBtn.Name = "QuestsHeaderBtn"
	sideQuestToggleBtn.Size = UDim2.new(1, 0, 0, 32)
	sideQuestToggleBtn.Position = UDim2.new(0, 0, 0, 0)
	sideQuestToggleBtn.BackgroundTransparency = 1
	sideQuestToggleBtn.BorderSizePixel = 0
	sideQuestToggleBtn.Text = "  QUESTS"
	sideQuestToggleBtn.TextColor3 = G.QuestHeaderText
	sideQuestToggleBtn.TextSize = 15
	sideQuestToggleBtn.FontFace = Palette.Fonts.Body
	sideQuestToggleBtn.TextXAlignment = Enum.TextXAlignment.Left
	sideQuestToggleBtn.ZIndex = 12
	sideQuestToggleBtn.Parent = sideQuestFrame
	ChunkyUI.addTextStroke(sideQuestToggleBtn, 1.4, Color3.fromRGB(8, 14, 26))

	local sqChevron = Instance.new("TextLabel")
	sqChevron.Name = "CollapseChevron"
	sqChevron.Size = UDim2.fromOffset(24, 24)
	sqChevron.Position = UDim2.new(1, -8, 0.5, 0)
	sqChevron.AnchorPoint = Vector2.new(1, 0.5)
	sqChevron.BackgroundTransparency = 1
	sqChevron.Text = "▲"
	sqChevron.FontFace = Palette.Fonts.Body
	sqChevron.TextSize = 11
	sqChevron.TextColor3 = Color3.fromRGB(178, 212, 240)
	sqChevron.ZIndex = 13
	sqChevron.Parent = sideQuestToggleBtn

	sideQuestToggleBtn.Activated:Connect(function()
		sideQuestUserToggled = true
		sideQuestCollapsed = not sideQuestCollapsed
		sqChevron.Text = if sideQuestCollapsed then "▼" else "▲"
		EffectsController.playSound("TabSwitch")
		updateHud(State.get())
	end)

	-- Crisp green claimable pulse badge on the collapsed 1-line mobile Quest pill
	sideQuestClaimBadge = ChunkyUI.createLabel({
		name = "QuestClaimBadge",
		text = "1!",
		size = UDim2.fromOffset(22, 18),
		position = UDim2.new(0, -6, 0, -5),
		anchorPoint = Vector2.new(0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 11,
		font = Palette.Fonts.Body,
		parent = sideQuestFrame,
		zIndex = 16,
		stroke = true,
	})
	sideQuestClaimBadge.BackgroundTransparency = 0
	sideQuestClaimBadge.BackgroundColor3 = Palette.Colors.Success
	sideQuestClaimBadge.Visible = false
	ChunkyUI.applyPixelChrome(sideQuestClaimBadge, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.Success,
		borderColor = Palette.Colors.OutlineDark,
		proxyText = true,
	})

	sideQuestDivider = Instance.new("Frame")
	sideQuestDivider.Name = "QuestsDivider"
	sideQuestDivider.Size = UDim2.new(1, -18, 0, 1)
	sideQuestDivider.Position = UDim2.new(0, 9, 0, 32)
	sideQuestDivider.BackgroundColor3 = Color3.fromRGB(98, 162, 212)
	sideQuestDivider.BackgroundTransparency = 0.45
	sideQuestDivider.BorderSizePixel = 0
	sideQuestDivider.ZIndex = 12
	sideQuestDivider.Parent = sideQuestFrame

	sideQuestList = Instance.new("Frame")
	sideQuestList.Name = "QuestsList"
	sideQuestList.Size = UDim2.new(1, -18, 1, -40)
	sideQuestList.Position = UDim2.new(0, 9, 0, 37)
	sideQuestList.BackgroundTransparency = 1
	sideQuestList.ZIndex = 11
	sideQuestList.Parent = sideQuestFrame

	local sqLayout = Instance.new("UIListLayout")
	sqLayout.FillDirection = Enum.FillDirection.Vertical
	sqLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	sqLayout.Padding = UDim.new(0, 4)
	sqLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sqLayout.Parent = sideQuestList

	local mainHdrRow = Instance.new("Frame")
	mainHdrRow.Name = "MainQuestHeaderRow"
	mainHdrRow.Size = UDim2.new(1, 0, 0, 17)
	mainHdrRow.BackgroundTransparency = 1
	mainHdrRow.LayoutOrder = 1
	mainHdrRow.ZIndex = 13
	mainHdrRow.Parent = sideQuestList

	local mainHdrLbl = Instance.new("TextLabel")
	mainHdrLbl.Name = "MainQuestHeader"
	mainHdrLbl.Size = UDim2.new(1, -66, 1, 0)
	mainHdrLbl.BackgroundTransparency = 1
	mainHdrLbl.Text = "HARBOR QUEST"
	mainHdrLbl.TextColor3 = G.QuestMainGold
	mainHdrLbl.TextSize = 11
	mainHdrLbl.FontFace = Palette.Fonts.Body
	mainHdrLbl.TextXAlignment = Enum.TextXAlignment.Left
	mainHdrLbl.ZIndex = 13
	mainHdrLbl.Parent = mainHdrRow
	ChunkyUI.addTextStroke(mainHdrLbl, 1.2, Color3.fromRGB(8, 12, 22))
	sideMainHdrLabel = mainHdrLbl

	local function makeCycleBtn(name: string, txt: string, posX: number, delta: number): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.Size = UDim2.fromOffset(16, 15)
		b.Position = UDim2.new(1, posX, 0.5, 0)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.BackgroundColor3 = Color3.fromRGB(22, 42, 66)
		b.BackgroundTransparency = 0.25
		b.BorderSizePixel = 0
		b.Text = txt
		b.TextColor3 = Color3.fromRGB(226, 240, 255)
		b.TextSize = 10
		b.FontFace = Palette.Fonts.Body
		b.Visible = false
		b.ZIndex = 14
		b.Parent = mainHdrRow
		b.Activated:Connect(function()
			EffectsController.playSound("UiClick")
			sideMainSlotIndex = if sideMainSlotIndex == 1 then 2 else 1
			sideMainManualHoldUntil = os.clock() + 14.0
			sideMainLastRotateAt = os.clock()
			if refreshSideQuestTrackerFn then
				refreshSideQuestTrackerFn(State.get())
			end
		end)
		return b
	end
	sideMainPrevBtn = makeCycleBtn("PrevQuestBtn", "◀", -44, -1)
	local dotsLbl = Instance.new("TextLabel")
	dotsLbl.Name = "QuestRotateDots"
	dotsLbl.Size = UDim2.fromOffset(26, 15)
	dotsLbl.Position = UDim2.new(1, -18, 0.5, 0)
	dotsLbl.AnchorPoint = Vector2.new(1, 0.5)
	dotsLbl.BackgroundTransparency = 1
	dotsLbl.Text = "● ○"
	dotsLbl.TextColor3 = Color3.fromRGB(192, 218, 246)
	dotsLbl.TextSize = 9
	dotsLbl.FontFace = Palette.Fonts.Body
	dotsLbl.Visible = false
	dotsLbl.ZIndex = 14
	dotsLbl.Parent = mainHdrRow
	sideMainDotsLabel = dotsLbl
	sideMainNextBtn = makeCycleBtn("NextQuestBtn", "▶", 0, 1)

	local function makeSectionHdr(name: string, text: string, col: Color3, layOrder: number)
		local hdr = Instance.new("TextLabel")
		hdr.Name = name
		hdr.Size = UDim2.new(1, 0, 0, 15)
		hdr.BackgroundTransparency = 1
		hdr.Text = text
		hdr.TextColor3 = col
		hdr.TextSize = 11
		hdr.FontFace = Palette.Fonts.Body
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.LayoutOrder = layOrder
		hdr.ZIndex = 13
		hdr.Parent = sideQuestList
		ChunkyUI.addTextStroke(hdr, 1.2, Color3.fromRGB(8, 12, 22))
	end
	makeSectionHdr("DailyQuestHeader", "DAILY QUESTS", G.QuestDailyCyan, 3)

	-- Auto-rotate HARBOR QUEST <-> MESSINA QUEST every 7s when expanded & unpaused
	task.spawn(function()
		while sideQuestFrame and sideQuestFrame.Parent do
			task.wait(1.0)
			local now = os.clock()
			if (not sideQuestCollapsed)
				and (not UIState.get().hudDimmed)
				and (now >= sideMainManualHoldUntil)
				and ((now - sideMainLastRotateAt) >= 7.0)
				and sideMainNextBtn
				and sideMainNextBtn.Visible
			then
				sideMainLastRotateAt = now
				sideMainSlotIndex = if sideMainSlotIndex == 1 then 2 else 1
				if refreshSideQuestTrackerFn then
					refreshSideQuestTrackerFn(State.get())
				end
			end
		end
	end)

	-- Row 1 = Main Quest (LayoutOrder 2); Rows 2..4 = All 3 Daily Quests (LayoutOrders 4, 5, 6)!
	local rowOrders = { 2, 4, 5, 6 }
	sideQuestRows = {}
	for i = 1, 4 do
		local rowBtn = Instance.new("TextButton")
		rowBtn.Name = "SideQuestRow_" .. tostring(i)
		rowBtn.Size = UDim2.new(1, 0, 0, 46)
		rowBtn.BackgroundTransparency = 1
		rowBtn.BorderSizePixel = 0
		rowBtn.Text = ""
		rowBtn.AutoButtonColor = false
		rowBtn.LayoutOrder = rowOrders[i]
		rowBtn.ZIndex = 12
		rowBtn.Parent = sideQuestList

		local rScale = Instance.new("UIScale")
		rScale.Scale = 1
		rScale.Parent = rowBtn

		local objLbl = Instance.new("TextLabel")
		objLbl.Name = "Objective"
		objLbl.Size = UDim2.new(1, 0, 0, 18)
		objLbl.Position = UDim2.new(0, 0, 0, 0)
		objLbl.BackgroundTransparency = 1
		objLbl.RichText = true
		objLbl.Text = ""
		objLbl.TextColor3 = Color3.fromRGB(242, 248, 255)
		objLbl.TextSize = 12
		objLbl.FontFace = Palette.Fonts.Body
		objLbl.TextXAlignment = Enum.TextXAlignment.Left
		objLbl.TextTruncate = Enum.TextTruncate.AtEnd
		objLbl.ZIndex = 13
		objLbl.Parent = rowBtn
		ChunkyUI.addTextStroke(objLbl, 1.3, Color3.fromRGB(8, 12, 22))

		local barTrack = Instance.new("Frame")
		barTrack.Name = "BarTrack"
		barTrack.Size = UDim2.new(1, 0, 0, 6)
		barTrack.Position = UDim2.new(0, 0, 0, 21)
		barTrack.AnchorPoint = Vector2.new(0, 0)
		barTrack.BackgroundColor3 = Color3.fromRGB(16, 26, 42)
		barTrack.BackgroundTransparency = 0.14
		barTrack.BorderSizePixel = 0
		barTrack.ClipsDescendants = true
		barTrack.ZIndex = 12
		barTrack.Parent = rowBtn

		local barFill = Instance.new("Frame")
		barFill.Name = "BarFill"
		barFill.Size = UDim2.fromScale(0.05, 1)
		barFill.BackgroundColor3 = if i == 1 then G.QuestMainGold else G.QuestDailyCyan
		barFill.BorderSizePixel = 0
		barFill.ZIndex = 13
		barFill.Parent = barTrack

		local rewLbl = Instance.new("TextLabel")
		rewLbl.Name = "Reward"
		rewLbl.Size = UDim2.new(1, 0, 0, 15)
		rewLbl.Position = UDim2.new(0, 0, 0, 29)
		rewLbl.BackgroundTransparency = 1
		rewLbl.RichText = true
		rewLbl.Text = ""
		rewLbl.TextColor3 = Color3.fromRGB(246, 216, 114)
		rewLbl.TextSize = 11
		rewLbl.FontFace = Palette.Fonts.Body
		rewLbl.TextXAlignment = Enum.TextXAlignment.Right
		rewLbl.ZIndex = 13
		rewLbl.Parent = rowBtn
		ChunkyUI.addTextStroke(rewLbl, 1.2, Color3.fromRGB(8, 12, 22))

		local rowEntry: SideQuestRow = {
			btn = rowBtn,
			scale = rScale,
			objLabel = objLbl,
			barFill = barFill,
			barTrack = barTrack,
			rewardLabel = rewLbl,
			actionKind = "OpenQuests",
			missionId = nil,
			lastProgressKey = "",
			lastFrac = -1,
		}
		table.insert(sideQuestRows, rowEntry)

		rowBtn.Activated:Connect(function()
			if rowEntry.actionKind == "ClaimStoryQuest" then
				local now = os.clock()
				if (now - (claimDebounceAt["StoryQuest"] or 0)) < 0.45 then
					return
				end
				claimDebounceAt["StoryQuest"] = now
				rowEntry.rewardLabel.Text = '<font color="#56E878"><b>CLAIMING...</b></font>'
				EffectsController.playSound("MilestoneClaim")
				Net.get("ClaimStoryQuest"):FireServer()
			elseif rowEntry.actionKind == "ClaimCompanyQuest" then
				local now = os.clock()
				if (now - (claimDebounceAt["CompanyQuest"] or 0)) < 0.45 then
					return
				end
				claimDebounceAt["CompanyQuest"] = now
				rowEntry.rewardLabel.Text = '<font color="#56E878"><b>CLAIMING...</b></font>'
				EffectsController.playSound("MilestoneClaim")
				Net.get("ClaimCompanyQuest"):FireServer()
			elseif rowEntry.actionKind == "ClaimMission" and rowEntry.missionId then
				local now = os.clock()
				if (now - (claimDebounceAt[rowEntry.missionId] or 0)) < 0.45 then
					return
				end
				claimDebounceAt[rowEntry.missionId] = now
				rowEntry.rewardLabel.Text = '<font color="#56E878"><b>CLAIMING...</b></font>'
				EffectsController.playSound("MilestoneClaim")
				Net.get("ClaimMission"):FireServer(rowEntry.missionId)
			else
				EffectsController.playSound("UiClick")
				if i == 1 then
					mState.activeMissionTab = "Questlines"
					mState.selectedQuestlineId = sideMainQuestTargetId
					mState.selectedMissionKey = nil
				end
				UIState.openMenu("Quests")
				if i == 1 then
					rebuildMissionsPanel(State.get())
				end
			end
		end)
	end

	-- LAYER 45: Dedicated Always-Reachable Global Hide-HUD Toggle (`👁` + `[U]` hotkey on PC)
	local hudToggleGui = Instance.new("ScreenGui")
	hudToggleGui.Name = "HarborHudToggleGui"
	hudToggleGui.ResetOnSpawn = false
	hudToggleGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	hudToggleGui.DisplayOrder = 45
	hudToggleGui.Parent = playerGui

	local globalHudToggleBtn = Instance.new("TextButton")
	globalHudToggleBtn.Name = "GlobalHudToggleBtn"
	globalHudToggleBtn.Size = UDim2.fromOffset(34, 34)
	globalHudToggleBtn.Position = UDim2.new(1, -10, 0, 56)
	globalHudToggleBtn.AnchorPoint = Vector2.new(1, 0)
	globalHudToggleBtn.BackgroundColor3 = G.Bg
	globalHudToggleBtn.BackgroundTransparency = G.BgTransparency
	globalHudToggleBtn.BorderSizePixel = 0
	globalHudToggleBtn.Text = "👁"
	globalHudToggleBtn.FontFace = Palette.Fonts.Body
	globalHudToggleBtn.TextSize = 15
	globalHudToggleBtn.TextColor3 = Color3.fromRGB(238, 246, 255)
	globalHudToggleBtn.AutoButtonColor = false
	globalHudToggleBtn.ZIndex = 46
	globalHudToggleBtn.Parent = hudToggleGui
	local globalHudToggleStroke = ChunkyUI.applyPixelChrome(globalHudToggleBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = G.Bg,
		bgTransparency = G.BgTransparency,
		borderColor = G.Border,
		borderTransparency = 0.14,
		proxyText = true,
	})

	local globalHideHintShown = false
	local function refreshGlobalHudToggleStyle()
		local snap = UIState.get()
		local hidden = snap.hudHidden
		globalHudToggleBtn.Visible = not snap.hudDimmed
		if hidden then
			globalHudToggleBtn.BackgroundColor3 = Color3.fromRGB(16, 24, 38)
			globalHudToggleBtn.BackgroundTransparency = 0.56
			globalHudToggleBtn.TextTransparency = 0.30
			globalHudToggleStroke.Color = G.BorderLight
			globalHudToggleStroke.Transparency = 0.25
		else
			globalHudToggleBtn.BackgroundColor3 = G.Bg
			globalHudToggleBtn.BackgroundTransparency = G.BgTransparency
			globalHudToggleBtn.TextTransparency = 0.0
			globalHudToggleStroke.Color = G.Border
			globalHudToggleStroke.Transparency = 0.14
		end
	end

	local function triggerGlobalHideHudToggle()
		if UIState.get().hudDimmed then
			return
		end
		local nowHidden = UIState.toggleHudHidden()
		if nowHidden and not globalHideHintShown then
			globalHideHintShown = true
			ToastQueue.push({
				text = if InputMode.isPC()
					then "👁 HUD Hidden — Press [U] or click 👁 to restore"
					else "👁 HUD Hidden — Tap 👁 in top-right to restore",
				color = Palette.Colors.HeaderSky,
				duration = 2.4,
				priority = "High",
				mergeKey = "GlobalHudToggle",
			})
		end
	end

	globalHudToggleBtn.Activated:Connect(triggerGlobalHideHudToggle)
	globalHudToggleBtn.MouseEnter:Connect(function()
		globalHudToggleBtn.BackgroundTransparency = 0.06
		globalHudToggleBtn.TextTransparency = 0
		globalHudToggleStroke.Color = Palette.Colors.HeaderSky
		globalHudToggleStroke.Transparency = 0
	end)
	globalHudToggleBtn.MouseLeave:Connect(refreshGlobalHudToggleStyle)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.U and not UIState.get().hudDimmed then
			triggerGlobalHideHudToggle()
		end
	end)

	-- LAYER 25: Shared Dark-Slate Menus ScreenGui
	menusGui = Instance.new("ScreenGui")
	menusGui.Name = "HarborMenusGui"
	menusGui.ResetOnSpawn = false
	menusGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	menusGui.DisplayOrder = 25
	menusGui.Parent = playerGui

	buildShopSidePanel()
	buildMissionsPanel()
	buildSettingsSidePanel()
	buildOfflineOverlay()
	BagController.mount(menusGui)
	IndexController.mount(menusGui)
	DailyRewardController.mount(menusGui)
	AutoRodController.mount(menusGui)
	LeaderboardController.mount(menusGui)
	TeleportController.mount(menusGui)
	CatchFilterController.mount(menusGui)
	QuestController.mount(hudGui)

	local function updateTopHudMetrics()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		local isPC = InputMode.isPC()
		local topScale = if isPC
			then math.clamp(math.min(vpW / 860, vpH / 440), 0.64, 1.0)
			else math.clamp(math.min(vpW / 1080, vpH / 520), 0.56, 0.78)
		topLeftScale.Scale = topScale
		topRightScale.Scale = topScale
		nextGoalScale.Scale = math.clamp(math.min(vpW / 860, vpH / 460), 0.72, 1.0)

		local sideY = 56
		local okInset, topLeftInset = pcall(function()
			return GuiService:GetGuiInset()
		end)
		if okInset and typeof(topLeftInset) == "Vector2" then
			-- Sit cleanly right beneath Roblox's topbar CoreUI icons (zero overlap on mobile & PC!)
			sideY = math.clamp(math.floor(topLeftInset.Y) + 4, 46, 68)
		end
		topLeftBar.Position = UDim2.new(0, 10, 0, sideY)
		local eyeH = math.max(26, math.floor(34 * topScale + 0.5))
		local eyeW = eyeH
		globalHudToggleBtn.Size = UDim2.fromOffset(eyeW, eyeH)
		globalHudToggleBtn.TextSize = if isPC then 15 else 13
		globalHudToggleBtn.Position = UDim2.new(1, -10, 0, sideY)
		-- Shift topRightBar cleanly left of the `👁` pill so Tide clock & `👁` sit flush side-by-side with zero overlap!
		topRightBar.Position = UDim2.new(1, -(10 + eyeW + 6), 0, sideY)
		nextGoalBtn.Position = UDim2.new(0.5, 0, 0, 6)
		nextGoalBtn.AnchorPoint = Vector2.new(0.5, 0)

		-- Sleek ultra-slim bottom XP bar matching Image 1 (18px PC / 14px Mobile)!
		if levelPill then
			local xpH = if isPC then 18 else 14
			levelPill.Size = UDim2.new(1, -12, 0, xpH)
			levelPill.Position = UDim2.new(0.5, 0, 1, -2)
			if levelBadgeLabel then
				levelBadgeLabel.TextSize = if isPC then 11 else 9
			end
			if levelLabel then
				levelLabel.TextSize = if isPC then 11 else 9
			end
		end

		if sideQuestFrame and sideQuestScale then
			sideQuestScale.Scale = if isPC
				then math.clamp(math.min(vpW / 920, vpH / 520), 0.60, 1.0)
				else math.clamp(math.min(vpW / 1040, vpH / 560), 0.58, 0.74)
			sideQuestFrame.Position = UDim2.new(1, -10, 0, sideY + math.floor(38 * topScale) + 6)
		end
		if menuBtn and menuBtnScale then
			menuBtn.Size = if isPC then UDim2.fromOffset(48, 44) else UDim2.fromOffset(40, 38)
			menuBtn.Position = UDim2.new(0, 10, 0.48, 0)
			menuBtnScale.Scale = math.clamp(vpH / 460, 0.76, 0.96)
		end
		if menuDock and menuDockScale then
			menuDock.Position = UDim2.new(0, 56, 0.46, 0)
			menuDockScale.Scale = math.clamp(math.min((vpW - 110) / 380, (vpH - 120) / 168), 0.56, 0.78)
		end
	end

	local function applyInputLayout()
		local snap = UIState.get()
		if snap.activeMenu ~= "Shop" and shopBagsOnly then
			shopBagsOnly = false
			if shopTabCol then
				shopTabCol.Visible = true
			end
			for tId, btn in pairs(shopTabButtons) do
				btn.Visible = (tId ~= "AutoCollect")
			end
			if activeShopTab == "AutoCollect" then
				activeShopTab = "Rods"
			end
			if shopScroll then
				shopScroll.Position = UDim2.new(0, 104, 0, 0)
				shopScroll.Size = UDim2.new(1, -104, 1, 0)
			end
			if shopPanel then
				shopPanel.titleLabel.Text = "⚓ Harbor Shop"
				shopPanel.setHeaderColor(Palette.Colors.HeaderGold)
			end
		end
		local isPC = InputMode.isPC()
		if steerSensCard then
			steerSensCard.Visible = InputMode.isTouch()
		end
		-- Default mobile Quests tracker to sleek 1-line collapsed pill (and auto-collapse on small phones while driving!)
		local cam = workspace.CurrentCamera
		local vpH = if cam then cam.ViewportSize.Y else 720
		if (not isPC) and snap.isInBoat and vpH < 460 then
			if not sideQuestCollapsed then
				sideQuestCollapsed = true
				updateHud(State.get())
			end
		elseif not sideQuestUserToggled then
			local wantCollapsed = not isPC
			if sideQuestCollapsed ~= wantCollapsed then
				sideQuestCollapsed = wantCollapsed
				updateHud(State.get())
			end
		end
		-- Declutter Top-Right on Mobile: hide Off 2h & Auto-Idle pills so ONLY Tide clock + active Potion stay!
		if offlineCapChipBtn then
			offlineCapChipBtn.Visible = isPC
		end
		if autoIdleChipBtn then
			autoIdleChipBtn.Visible = isPC
		end
		local hudHiddenNow = snap.hudHidden or (Players.LocalPlayer:GetAttribute("_DrivingHudHidden") == true)
		-- Auto-dismiss mobile drawer when fishing, driving a boat, or hiding HUD so it never lingers over gameplay!
		if (snap.isFishing or snap.isInBoat or hudHiddenNow) and snap.menuDockOpen then
			UIState.toggleMenuDock(false)
		end
		local mobileReelingFocus = (not isPC) and snap.isFishing
		local showDock = (not isPC) and snap.menuDockOpen and (not snap.hudDimmed) and (not hudHiddenNow) and (not snap.isFishing) and (not snap.isInBoat)
		hudRoot.Visible = (not snap.hudDimmed) and (not hudHiddenNow)
		menuBtn.Visible = (not isPC) and (not snap.hudDimmed) and (not hudHiddenNow) and (not mobileReelingFocus)
		if sideQuestFrame then
			sideQuestFrame.Visible = (not mobileReelingFocus) and (not hudHiddenNow)
		end
		menuDock.Visible = showDock
		menuDockDismiss.Visible = showDock
		-- FlexHotbar occupies bottom-center on mobile; keep redundant bagBarBtn hidden to avoid bottom-center clutter!
		bagBarBtn.Visible = false
		refreshGlobalHudToggleStyle()
		updateTopHudMetrics()
		refreshUiTutorialArrow()
	end

	UIState.onChanged(applyInputLayout)
	InputMode.onChanged(applyInputLayout)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateTopHudMetrics)
	end)
	Players.LocalPlayer:GetAttributeChangedSignal("_DrivingHudHidden"):Connect(applyInputLayout)
	local cam0 = workspace.CurrentCamera
	if cam0 then
		cam0:GetPropertyChangedSignal("ViewportSize"):Connect(updateTopHudMetrics)
	end
	applyInputLayout()

	-- Level-Up celebratory animated banner + full-width EXP bar flash wave + 3D character burst!
	Net.get("LevelUp").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		local lvl = tonumber(payload.level) or 2
		EffectsController.onLevelUp(lvl)
		local coins = tonumber(payload.coins) or 0
		local pearls = tonumber(payload.pearls) or 0
		local rewardParts = {}
		if coins > 0 then
			table.insert(rewardParts, "💰 +" .. Format.money(coins))
		end
		if pearls > 0 then
			table.insert(rewardParts, "🦪 +" .. tostring(pearls) .. " Pearl" .. (if pearls > 1 then "s" else ""))
		end
		local lines = {}
		if #rewardParts > 0 then
			table.insert(lines, table.concat(rewardParts, "   •   "))
		end
		if type(payload.unlocks) == "table" and #payload.unlocks > 0 then
			table.insert(lines, "🔓 Unlocked: " .. table.concat(payload.unlocks, ", "))
		end

		-- (Static EXP bar — no flash wave or scale pulse on bottom EXP bar!)

		-- Pop animated celebratory Level-Up Banner (compact responsive scaling on phones!)
		if levelUpBanner and levelUpBannerScale and levelUpTitleLbl and levelUpSubLbl then
			levelUpToken += 1
			local myTok = levelUpToken
			local cam = workspace.CurrentCamera
			local vpW = if cam then cam.ViewportSize.X else 1280
			local vpH = if cam then cam.ViewportSize.Y else 720
			local isCompact = vpH <= 500
			local lvlFitScale = if isCompact
				then math.clamp(vpW / 1060, 0.56, 0.74)
				else math.clamp(vpW / 1180, 0.78, 0.96)
			local restY = if isCompact then 0.12 else 0.16
			levelUpTitleLbl.Text = string.format("⭐ LEVEL UP!   LV.%d → LV.%d ⭐", math.max(1, lvl - 1), lvl)
			levelUpSubLbl.Text = if #lines > 0 then table.concat(lines, "\n") else "Keep fishing & selling to unlock new Harbor upgrades!"
			levelUpBanner.Visible = true
			levelUpBanner.Position = UDim2.new(0.5, 0, restY - 0.04, 0)
			levelUpBannerScale.Scale = lvlFitScale * 0.68
			TweenService:Create(levelUpBannerScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = lvlFitScale,
			}):Play()
			TweenService:Create(levelUpBanner, TweenInfo.new(0.30, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, 0, restY, 0),
			}):Play()
			task.delay(3.4, function()
				if levelUpToken ~= myTok or not levelUpBanner then
					return
				end
				local tw = TweenService:Create(levelUpBannerScale, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Scale = lvlFitScale * 0.80,
				})
				TweenService:Create(levelUpBanner, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = UDim2.new(0.5, 0, restY - 0.06, 0),
				}):Play()
				tw:Play()
				tw.Completed:Connect(function()
					if levelUpToken == myTok and levelUpBanner then
						levelUpBanner.Visible = false
					end
				end)
			end)
		end
	end)

	-- Offline reward popup
	Net.get("OfflineReady").OnClientEvent:Connect(function(summary)
		if type(summary) ~= "table" then
			return
		end
		local fishCount = tonumber(summary.fishCount) or 0
		local stallSold = tonumber(summary.stallSoldCount) or 0
		if fishCount <= 0 and stallSold <= 0 then
			return
		end
		local rodCatches = tonumber(summary.rodCatches) or 0
		local netCatches = tonumber(summary.netCatches) or 0
		local stallCash = tonumber(summary.stallCashEarned) or 0
		local estFishVal = tonumber(summary.estimatedFishValue) or 0
		local offSaleXp = tonumber(summary.offlineSaleXp) or 0
		local capH = tonumber(summary.capHours) or 2
		local autoDest = if summary.autoCollectActive == true then "Wallet" else "Stall"

		offlineTimeLabel.Text = string.format(
			"Away %s  •  Max %dh Offline Cap",
			Format.duration(summary.cappedSeconds or 0),
			capH
		)
		offlineRodValLabel.Text = string.format("%d fish", rodCatches)
		offlineNetValLabel.Text = string.format("%d fish", netCatches)
		offlineStallValLabel.Text = if stallSold > 0 then ("+" .. Format.money(stallCash)) else "$0"
		local xpPart = if offSaleXp > 0 then string.format(" • +%d XP", offSaleXp) else ""
		offlineSummaryLabel.Text = string.format(
			"Est. Total: ~%s (%d Fish • %s → %s%s)",
			Format.money(estFishVal + stallCash),
			fishCount,
			Format.money(stallCash),
			autoDest,
			xpPart
		)
		if summary.hitCap == true and summary.canUpgradeCap == true then
			offlineCapHintLabel.Text = string.format("⏱ Reached %dh Cap — Upgrade to %dh at the Harbor Shop!", capH, capH + 1)
			offlineCapHintLabel.Visible = true
		else
			offlineCapHintLabel.Visible = false
		end
		offlineBackdrop.Visible = true
	end)

	-- 10Hz throttled money counter (static EXP bar — zero per-frame XP animation!)
	RunService.Heartbeat:Connect(function(dt)
		moneyAccum += dt
		if moneyAccum < 0.1 then
			return
		end
		moneyAccum = 0
		if math.abs(displayedMoney - targetMoney) > 0.5 then
			local step = (targetMoney - displayedMoney) * 0.45
			displayedMoney += step
			if math.abs(displayedMoney - targetMoney) < 1 then
				displayedMoney = targetMoney
			end
			moneyLabel.Text = Format.money(math.floor(displayedMoney + 0.5))
		else
			moneyLabel.Text = Format.money(targetMoney)
		end
	end)

	-- Wire world ProximityPrompts
	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			wirePrompt(desc)
		end
	end
	workspace.DescendantAdded:Connect(function(desc)
		if desc:IsA("ProximityPrompt") then
			wirePrompt(desc)
		elseif desc.Name == "DemandBoardText" and desc:IsA("TextLabel") then
			updateDemandDisplays()
		end
	end)

	-- Auto-close physical Shop panel if player walks away from BOTH ShopStall AND their on-plot Bag Merchant!
	task.spawn(function()
		while true do
			task.wait(0.4)
			if UIState.isMenuOpen("Shop") then
				local char = Players.LocalPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local stall = workspace:FindFirstChild("ShopStall", true)
				local ref: BasePart? = nil
				if stall then
					if stall:IsA("BasePart") then
						ref = stall
					elseif stall:IsA("Model") then
						ref = stall.PrimaryPart or stall:FindFirstChildWhichIsA("BasePart", true)
					end
				end
				local nearShop = hrp ~= nil and ref ~= nil and (hrp.Position - ref.Position).Magnitude <= (HarborConfig.Interaction.harborShopRange + 4)
				local nearBagNpc = false
				local ownPlot = State.getOwnPlotModel()
				if hrp and ownPlot then
					local mc = ownPlot:FindFirstChild("MarketCounter", true)
					if mc and mc:IsA("BasePart") then
						local merchantPos = (mc.CFrame * CFrame.new(-36.5, 0, 4.8)).Position
						if (hrp.Position - merchantPos).Magnitude <= 24 then
							nearBagNpc = true
						end
					end
				end
				if hrp and not nearShop and not nearBagNpc then
					UIState.closeMenu()
				end
			end
		end
	end)

	updateDemandDisplays()
	workspace:GetAttributeChangedSignal("InDemandFishId"):Connect(updateDemandDisplays)

	local function updateTideChip()
		if not tideChipBtn then
			return
		end
		local isNight = workspace:GetAttribute("IsNightTide") == true
		local rem = math.max(0, tonumber(workspace:GetAttribute("NightTideRemaining")) or 0)
		local clockStr = string.format("%d:%02d", math.floor(rem / 60), rem % 60)
		local tideStroke = tideChipBtn:FindFirstChildOfClass("UIStroke")
		if isNight then
			tideChipBtn.BackgroundColor3 = Color3.fromRGB(28, 22, 54)
			tideChipBtn.Text = "🌙 " .. clockStr
			if tideStroke then
				tideStroke.Color = Color3.fromRGB(168, 118, 255)
			end
		else
			tideChipBtn.BackgroundColor3 = Palette.HudGlass.Bg
			tideChipBtn.Text = "⏱ " .. clockStr
			if tideStroke then
				tideStroke.Color = Palette.HudGlass.Border
			end
		end
	end
	updateTideChip()
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(updateTideChip)
	workspace:GetAttributeChangedSignal("NightTideRemaining"):Connect(updateTideChip)

	local function updateWeatherChip()
		if not weatherChipBtn then
			return
		end
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
		weatherChipBtn.Text = string.format("%s %s", wSpec.icon, wSpec.label)
		weatherChipBtn.BackgroundColor3 = Palette.HudGlass.Bg
		local wStroke = weatherChipBtn:FindFirstChildOfClass("UIStroke")
		if wStroke then
			wStroke.Color = if wSpec.id == "Clear" then Palette.HudGlass.Border else wSpec.badgeColor
		end
	end
	updateWeatherChip()
	workspace:GetAttributeChangedSignal("WeatherId"):Connect(updateWeatherChip)

	-- Live 1-second Luck Potion + Timed Auto-Collect Cash countdown updater (with 5m low-time & expiry warnings!)
	task.spawn(function()
		while true do
			task.wait(1)
			local st = State.get()
			local nowSec = os.time()
			local curLvl = math.max(1, math.floor(tonumber(st.level) or 1))
			local acRem = math.max(0, (tonumber(st.autoCollectExpiresAt) or 0) - nowSec)
			local acActive = Progression.isUnlocked("Automation", "AutoCollectCash", curLvl) and acRem > 0
			refreshPassTimerChip(st)
			refreshDoubleCashPill(st)
			local dcRem = math.max(0, (tonumber(st.doubleCashExpiresAt) or 0) - nowSec)
			if dcRem > 0 then
				doubleCashWasActive = true
				if dcRem <= 300 and not doubleCashLowWarned then
					doubleCashLowWarned = true
					ToastQueue.push({
						text = "💰 2× Cash Boost expires in under 5m! Visit your Harbor Quartermaster to extend.",
						color = Palette.Colors.HeaderGold,
						duration = 3.2,
						channel = "Center",
						mergeKey = "DoubleCashLow",
					})
				elseif dcRem > 360 then
					doubleCashLowWarned = false
				end
			elseif doubleCashWasActive then
				doubleCashWasActive = false
				doubleCashLowWarned = false
				ToastQueue.push({
					text = "💰 2× Cash Boost expired — visit your Harbor Quartermaster anytime to reactivate!",
					color = Palette.Colors.HeaderSky,
					duration = 3.2,
					channel = "Center",
					mergeKey = "DoubleCashExpired",
				})
			end
			if acActive then
				autoCollectWasActive = true
				if acRem <= 300 and not autoCollectLowWarned then
					autoCollectLowWarned = true
					ToastQueue.push({
						text = "⏱ Auto-Collect Cash expires in under 5m! Visit your Harbor Quartermaster to extend.",
						color = Palette.Colors.HarborBrass,
						duration = 3.2,
						channel = "Center",
						mergeKey = "AutoCollectLow",
					})
				elseif acRem > 360 then
					autoCollectLowWarned = false
				end
			elseif autoCollectWasActive then
				autoCollectWasActive = false
				autoCollectLowWarned = false
				ToastQueue.push({
					text = "⏱ Auto-Collect Cash expired — cash will accumulate in your Register until renewed at your Harbor Quartermaster!",
					color = Palette.Colors.HeaderSky,
					duration = 3.4,
					channel = "Center",
					mergeKey = "AutoCollectExpired",
				})
			end
			if potionPill and potionLabel then
				local st = State.get()
				local boost = st.activeLuckBoost
				local rem = if type(boost) == "table" then math.floor((tonumber(boost.expiresAt) or 0) - os.time()) else 0
				if rem > 0 then
					potionPill.Visible = true
					potionLabel.Text = string.format("🧪 %s %d:%02d", tostring(boost.label or "+Luck"), math.floor(rem / 60), rem % 60)
				else
					potionPill.Visible = false
				end
			end
		end
	end)

	State.onChanged(updateHud)
	-- Quietly pre-warm stripped display boat templates in the background so clicking Shop -> Boats is instant!
	task.delay(1.8, ShopPreviewBuilder.prewarmBoatsAsync)

	-- Auto-FPS Advisor: if average FPS stays < 28 for 8s while on HIGH, suggest Medium/Max Performance once!
	task.spawn(function()
		local advisorDone = false
		local lowFpsStreak = 0
		local frameCount = 0
		local accum = 0
		local startAt = os.clock()
		local hbConn: RBXScriptConnection? = nil
		hbConn = RunService.Heartbeat:Connect(function(dt)
			if advisorDone or (os.clock() - startAt) > 90 then
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				return
			end
			frameCount += 1
			accum += dt
			if accum >= 1.0 then
				local fps = frameCount / accum
				frameCount = 0
				accum = 0
				local lp = Players.LocalPlayer
				local tier = if lp then (tonumber(lp:GetAttribute("PerfTier")) or 0) else 0
				if tier == 0 and fps < 28 then
					lowFpsStreak += 1
					if lowFpsStreak >= 8 then
						advisorDone = true
						ToastQueue.push({
							text = "⚡ Low FPS? Open Settings → Performance (Medium / Max) for a big FPS boost!",
							color = Palette.Colors.HeaderGold,
							duration = 4.5,
							channel = "Center",
							mergeKey = "AutoPerfAdvisor",
						})
					end
				else
					lowFpsStreak = 0
				end
			end
		end)
	end)
end

return HudController
