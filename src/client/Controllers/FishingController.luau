--!strict

-- Client Fishing Controller (design.md §5 & User Locked-In Decision):
-- • Keeps fast, server-validated 1-tap CAST -> wait -> 1-tap REEL
-- • Shows a BIG, thumb-friendly Bite Timing Bar at bottom-center ONLY during the active bite window
-- • Routes common catches & feedback to ToastQueue (Rare+ / Mutated / First catches get full celebration!)

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RodsConfig = require(Shared.Config.Rods)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)
local SizeTiers = require(Shared.Config.SizeTiers)
local WaterCheck = require(Shared.Util.WaterCheck)
local CatchFilter = require(Shared.Util.CatchFilter)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local EffectsController = require(script.Parent.EffectsController)
local CatchPopupController = require(script.Parent.CatchPopupController)
local BagController = require(script.Parent.BagController)

export type Phase = "Idle" | "Casting" | "Biting"

local FishingController = {}

local phase: Phase = "Idle"
local activeBiteToken: string? = nil
local phaseListeners: { (Phase) -> () } = {}

-- Big thumb-friendly Multi-Tap Rarity Struggle Bar (shown ONLY while a fish is biting!)
local biteBarGui: ScreenGui
local biteBarBtn: TextButton
local biteBarScale: UIScale
local biteBarStroke: UIStroke? = nil
local autoFishToggleBtn: TextButton
local autoFishScale: UIScale? = nil
local autoFishFilterBtn: TextButton
local autoFishFilterScale: UIScale? = nil
local biteHeaderLabel: TextLabel
local bitePromptLabel: TextLabel
local biteProgressFill: Frame
local biteFishRider: TextLabel
local biteWindowEnd = 0
local biteWindowDur = 14.0
local biteConn: RBXScriptConnection? = nil

-- Active unified Tug-of-War Reeling + Player Auto-Fish state (Auto-Tap retired!)
local biteRarity = "Common"
local biteIsGiant = false
local biteTapsRequired = 1
local biteTapPower = 1
local biteEffectiveTaps = 1
local biteProgress = 0.28 -- Normalized 0.0 .. 1.0 Tug-of-War progress
local bitePullBackPerSec = 0.10
local biteTapGainPct = 0.25
local biteManualStreak = 0
local biteStreakActive = false
local biteTapCount = 0
local biteHoldPct = 100
local biteRodLevelShown = 1
local biteStartedAt = 0
local biteThrashPeriod = 0
local biteThrashDuration = 0
local biteThrashMult = 1.0
local biteIsThrashing = false
local biteIsTelegraph = false
local lastThrashCueAt = 0
local biteAutoFishInterval = 0.52
local landingWaitSince = 0
local biteBaseScale = 1.0

local function getBiteBaseScale(): number
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	if InputMode.isPC() then
		biteBaseScale = math.clamp(math.min(vpW / 780, vpH / 440), 0.72, 1.0)
	else
		biteBaseScale = math.clamp(math.min(vpW / 860, vpH / 480), 0.64, 0.90)
	end
	return biteBaseScale
end
local heldRodId: string? = nil
local heldRodLevel = 1
local autoFishEnabled = false
local autoFishSessionCatches = 0
local autoFishSkippedCount = 0
local consecutiveSkipCount = 0
local autoFishStatus: "READY" | "CASTING" | "REELING" | "BAG_FULL" | "FACE_WATER" | "SAILING" | "NO_ROD" = "READY"
local lastLocalAutoFishToggleAt = 0
local autoFishAccum = 0
local biteSplashPos: Vector3? = nil
local lastManualTapAt = 0
local lastAutoFishTapAt = 0
local lastLandingRetryAt = 0
local castAcceptedAt = 0

-- Client-side Cast Cooldown visual state (mirrors Progression.Wait.CastCooldownSeconds; server remains authoritative)
local castCooldownEndsAt = 0
local castCooldownDur = Progression.Wait.CastCooldownSeconds
local cooldownPill: Frame? = nil
local cooldownFill: Frame? = nil
local cooldownLabel: TextLabel? = nil
local cooldownConn: RBXScriptConnection? = nil
local updateAutoTapChip: () -> ()
local refreshBiteBarProgress: () -> ()

-- Pure, unit-tested guard ensuring Player Auto-Fishing NEVER runs unless a Fishing Rod is equipped in hand!
-- Note: Opening HUD tabs (isHudDimmed) does NOT stop Auto-Fishing so players can browse Bag/Index/Quests/Shop hands-free!
function FishingController.canAutoFishRun(autoOn: boolean, curHeldRodId: string?, _isHudDimmed: boolean, isBoatMoving: boolean): boolean
	if not autoOn or isBoatMoving then
		return false
	end
	return type(curHeldRodId) == "string" and curHeldRodId ~= ""
end

function FishingController.getCastCooldownRemaining(): number
	local rem = castCooldownEndsAt - os.clock()
	return if rem > 0 then rem else 0
end

function FishingController.getCastCooldownFraction(): number
	local dur = math.max(0.05, castCooldownDur)
	return math.clamp(1 - FishingController.getCastCooldownRemaining() / dur, 0, 1)
end

local function startCastCooldown(durationSec: number?)
	local dur = math.max(0, durationSec or Progression.Wait.CastCooldownSeconds)
	if dur <= 0.05 then
		return
	end
	castCooldownDur = dur
	castCooldownEndsAt = os.clock() + dur
	if cooldownConn then
		cooldownConn:Disconnect()
		cooldownConn = nil
	end
	if cooldownPill then
		cooldownPill.Visible = true
	end
	pcall(updateAutoTapChip)
	cooldownConn = RunService.RenderStepped:Connect(function()
		local rem = castCooldownEndsAt - os.clock()
		if rem <= 0 or phase ~= "Idle" then
			if cooldownPill then
				cooldownPill.Visible = false
			end
			if cooldownConn then
				cooldownConn:Disconnect()
				cooldownConn = nil
			end
			pcall(updateAutoTapChip)
			return
		end
		local frac = math.clamp(1 - rem / math.max(0.05, castCooldownDur), 0, 1)
		if cooldownFill then
			cooldownFill.Size = UDim2.fromScale(frac, 1)
		end
		if cooldownLabel then
			cooldownLabel.Text = string.format("🪱 RE-BAITING... %.1fs", rem)
		end
	end)
end

local function getHeldAutoFishInterval(): number
	local st = State.get()
	local rId = heldRodId or (if type(st) == "table" and type(st.equippedRod) == "string" then st.equippedRod else "StarterRod")
	local rLevels = if type(st) == "table" and type(st.rodLevels) == "table" then st.rodLevels else {}
	local lvl = math.max(heldRodLevel, tonumber(rLevels[rId]) or 1)
	return RodsConfig.getAutoFishReelInterval(rId, lvl)
end

updateAutoTapChip = function()
	local snap = UIState.get()
	local hasRodInHand = heldRodId ~= nil
	local isFishingNow = (phase ~= "Idle")

	-- Unified Lv.1+ Player Auto-Fishing Pill (single centered toggle — Auto-Tap retired!)
	local isPC = InputMode.isPC()
	local mobileTopY = 82
	if not isPC then
		local okI, topInset = pcall(function()
			return game:GetService("GuiService"):GetGuiInset()
		end)
		local insetY = if okI and typeof(topInset) == "Vector2" then math.clamp(math.floor(topInset.Y) + 4, 46, 66) else 52
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 844
		local vpH = if cam then cam.ViewportSize.Y else 390
		local topSc = math.clamp(math.min(vpW / 1080, vpH / 520), 0.58, 0.78)
		mobileTopY = insetY + math.floor(42 * topSc) + 6
	end

	if autoFishToggleBtn then
		local showAutoFish = (not snap.hudDimmed) and (not snap.hudHidden) and (hasRodInHand or isFishingNow or autoFishEnabled)
		if not isPC and phase == "Biting" then
			showAutoFish = false -- Mobile Focus Mode while reeling!
		end
		autoFishToggleBtn.Visible = showAutoFish
		if showAutoFish then
			local keyHint = if isPC then " [Z]" else ""
			local spd = getHeldAutoFishInterval()
			if autoFishEnabled then
				if heldRodId == nil or autoFishStatus == "NO_ROD" then
					autoFishToggleBtn.Text = if isPC then "🤖 AUTO: PAUSED (EQUIP [1])" else "🤖 Auto: Equip [1]"
					autoFishToggleBtn.BackgroundColor3 = Palette.Colors.PanelDark
				elseif autoFishStatus == "BAG_FULL" then
					autoFishToggleBtn.Text = if isPC then "🤖 PAUSED: BAG FULL" else "🤖 Bag Full"
					autoFishToggleBtn.BackgroundColor3 = Palette.Colors.HeaderGold
				elseif autoFishStatus == "FACE_WATER" then
					autoFishToggleBtn.Text = if isPC then "🤖 AUTO: FACE WATER" else "🤖 Face Water"
					autoFishToggleBtn.BackgroundColor3 = Palette.Colors.HeaderSky
				elseif autoFishStatus == "SAILING" then
					autoFishToggleBtn.Text = if isPC then "🤖 AUTO: SAILING" else "🤖 Sailing"
					autoFishToggleBtn.BackgroundColor3 = Palette.Colors.HeaderSky
				elseif phase == "Biting" then
					autoFishToggleBtn.Text = string.format("🤖 AUTO-FISHING • %.2fs%s", spd, keyHint)
					autoFishToggleBtn.BackgroundColor3 = Palette.Colors.Success
				elseif autoFishSessionCatches > 0 then
					autoFishToggleBtn.Text = if isPC
						then string.format("🤖 AUTO-FISH: ON (%d) • %.2fs%s", autoFishSessionCatches, spd, keyHint)
						else string.format("🤖 Auto: ON (%d)", autoFishSessionCatches)
					autoFishToggleBtn.BackgroundColor3 = Palette.Colors.Success
				else
					autoFishToggleBtn.Text = if isPC
						then string.format("🤖 AUTO-FISH: ON • %.2fs%s", spd, keyHint)
						else "🤖 Auto: ON"
					autoFishToggleBtn.BackgroundColor3 = Palette.Colors.Success
				end
			else
				autoFishToggleBtn.Text = if isPC then ("🤖 AUTO-FISH: OFF" .. keyHint) else "🤖 Auto: OFF"
				autoFishToggleBtn.BackgroundColor3 = Palette.Colors.PanelDark
			end

			if not isPC then
				autoFishToggleBtn.Size = UDim2.fromOffset(108, 28)
				autoFishToggleBtn.TextSize = 11
				autoFishToggleBtn.AnchorPoint = Vector2.new(0, 0)
				autoFishToggleBtn.Position = UDim2.new(0, 10, 0, mobileTopY)
			else
				autoFishToggleBtn.Size = UDim2.fromOffset(188, 30)
				autoFishToggleBtn.TextSize = 11
				local baseY = if phase == "Biting" then -182 elseif cooldownPill and cooldownPill.Visible then -132 else -100
				autoFishToggleBtn.AnchorPoint = Vector2.new(1, 1)
				autoFishToggleBtn.Position = UDim2.new(0.5, -4, 1, baseY)
			end
			local afStroke = autoFishToggleBtn:FindFirstChildOfClass("UIStroke")
			if afStroke then
				afStroke.Color = if autoFishEnabled and heldRodId ~= nil and autoFishStatus ~= "NO_ROD"
					then Color3.fromRGB(92, 238, 148)
					else Palette.HudGlass.Border
			end
		end
	end

	-- Clickable Standalone Auto-Catch Filter Pill (side-by-side right of Auto-Fish on PC!)
	if autoFishFilterBtn then
		local showFilterInfo = (not snap.hudDimmed) and (not snap.hudHidden) and (hasRodInHand or isFishingNow or autoFishEnabled) and (phase ~= "Biting")
		autoFishFilterBtn.Visible = showFilterInfo
		if showFilterInfo then
			local st = State.get()
			local isFilterActive = CatchFilter.isActive(st.catchFilter)
			local summary = CatchFilter.summarize(st.catchFilter)
			if isFilterActive then
				if not isPC then
					if autoFishSkippedCount > 0 then
						autoFishFilterBtn.Text = string.format("🎯 %s • %d", summary, autoFishSkippedCount)
					else
						autoFishFilterBtn.Text = string.format("🎯 %s", summary)
					end
				elseif autoFishSkippedCount > 0 then
					autoFishFilterBtn.Text = string.format("🎯 %s • %d", summary, autoFishSkippedCount)
				else
					autoFishFilterBtn.Text = string.format("🎯 Filter: %s", summary)
				end
				autoFishFilterBtn.BackgroundColor3 = Palette.HarborModal.CardGold
			else
				autoFishFilterBtn.Text = if isPC then "🎯 Catch Filter" else "🎯 Filter"
				autoFishFilterBtn.BackgroundColor3 = Palette.HudGlass.Bg
			end
			local cfStroke = autoFishFilterBtn:FindFirstChildOfClass("UIStroke")
			if cfStroke then
				cfStroke.Color = if isFilterActive then Palette.HarborModal.BrassGold else Palette.HudGlass.Border
			end
			if not isPC then
				autoFishFilterBtn.Size = UDim2.fromOffset(118, 28)
				autoFishFilterBtn.TextSize = 11
				autoFishFilterBtn.AnchorPoint = Vector2.new(0, 0)
				autoFishFilterBtn.Position = UDim2.new(0, 124, 0, mobileTopY)
			else
				autoFishFilterBtn.Size = UDim2.fromOffset(158, 30)
				autoFishFilterBtn.TextSize = 11
				local baseY = if cooldownPill and cooldownPill.Visible then -132 else -100
				autoFishFilterBtn.AnchorPoint = Vector2.new(0, 1)
				autoFishFilterBtn.Position = UDim2.new(0.5, 4, 1, baseY)
			end
		end
	end

	if cooldownPill and snap.hudHidden then
		cooldownPill.Visible = false
	end

	local lpAttr = Players.LocalPlayer
	if lpAttr then
		local mobileRowVis = (not isPC) and ((autoFishToggleBtn ~= nil and autoFishToggleBtn.Visible) or (autoFishFilterBtn ~= nil and autoFishFilterBtn.Visible))
		lpAttr:SetAttribute("_MobileAutoFishRowVisible", mobileRowVis)
		lpAttr:SetAttribute("_MobileAutoFishBottomY", mobileTopY + 28)
	end
end

local function setAutoFishEnabled(enabled: boolean, silent: boolean?)
	if autoFishEnabled == enabled then
		return
	end
	autoFishEnabled = enabled
	autoFishAccum = 0
	lastLocalAutoFishToggleAt = os.clock()
	if enabled then
		autoFishSessionCatches = 0
		autoFishSkippedCount = 0
		Players.LocalPlayer:SetAttribute("_AutoFishSkippedCount", 0)
		consecutiveSkipCount = 0
		autoFishStatus = "READY"
		if not silent then
			EffectsController.playSound("AutoFishOn")
			ToastQueue.push({
				text = "🤖 Player Auto-Fishing ON! (All tiers incl. Legendary & Mythic • Press [Z] to stop)",
				color = Palette.Colors.Success,
				duration = 2.6,
				channel = "Center",
				mergeKey = "AutoFishToggle",
			})
		end
	else
		autoFishStatus = "READY"
		if not silent then
			EffectsController.playSound("AutoFishOff")
			ToastQueue.push({
				text = "🤖 Player Auto-Fishing OFF",
				color = Palette.Colors.HeaderSky,
				duration = 1.6,
				channel = "Side",
				mergeKey = "AutoFishToggle",
			})
		end
	end
	if not silent and autoFishScale then
		autoFishScale.Scale = 1.07
		TweenService:Create(autoFishScale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end
	Net.get("UpdateSettings"):FireServer({ autoFish = autoFishEnabled })
	updateAutoTapChip()
	refreshBiteBarProgress()
end

local function setPhase(nextPhase: Phase)
	if nextPhase == "Biting" and (biteRarity == "Epic" or biteRarity == "Legendary" or biteRarity == "Mythic") then
		game:GetService("SoundService"):SetAttribute("_MusicReelTensionDuck", true)
	else
		game:GetService("SoundService"):SetAttribute("_MusicReelTensionDuck", false)
	end
	if phase == nextPhase then
		return
	end
	phase = nextPhase
	UIState.setFishing(phase ~= "Idle")
	pcall(updateAutoTapChip)
	for _, cb in ipairs(phaseListeners) do
		task.spawn(cb, phase)
	end
end

local function hideBiteBar()
	if biteConn then
		biteConn:Disconnect()
		biteConn = nil
	end
	if biteBarStroke then
		biteBarStroke.Color = Palette.Colors.OutlineDark
	end
	if biteBarBtn then
		biteBarBtn.Visible = false
	end
end

local function syncHeldRodFromCharacter(char: Model?)
	local foundId: string? = nil
	local foundLvl = 1
	if char then
		for _, child in ipairs(char:GetChildren()) do
			if child:IsA("Tool") then
				local rid = child:GetAttribute("RodId")
				if type(rid) == "string" and rid ~= "" then
					foundId = rid
					foundLvl = math.max(1, math.floor(tonumber(child:GetAttribute("RodLevel")) or 1))
					break
				end
			end
		end
	end
	heldRodId = foundId
	heldRodLevel = foundLvl
	if foundId == nil then
		-- Switched to a Flex Fish (slots 2..5) or Empty hand: cancel any active local cast/bite & pause Auto-Fish cleanly!
		if phase ~= "Idle" then
			activeBiteToken = nil
			hideBiteBar()
			setPhase("Idle")
			EffectsController.onEscape(false)
		end
		if autoFishEnabled then
			autoFishStatus = "NO_ROD"
		end
	elseif autoFishStatus == "NO_ROD" then
		autoFishStatus = "READY"
	end
	updateAutoTapChip()
end

local function refreshBiteHeaderText()
	if not biteHeaderLabel then
		return
	end
	-- Mystery Fishing Bite: never reveal fish tier/rarity or giant size in text (visual bait VFX & animation only!)
	local lvlTag = if biteRodLevelShown >= RodsConfig.MaxUpgradeLevel then "★MAX" else string.format("Lv.%d", biteRodLevelShown)
	local bonusPct = math.floor(RodsConfig.getStreakHoldBonus(biteManualStreak) * 100 + 0.5)
	local shownHold = math.min(100, biteHoldPct + bonusPct)
	if biteHoldPct >= 100 or biteRodLevelShown >= RodsConfig.MaxUpgradeLevel then
		shownHold = 100
	end
	local holdHex = if shownHold >= 80 then "#52E67C" elseif shownHold >= 55 then "#FFD24C" else "#FF5E5E"
	local bonusStr = if bonusPct > 0 then string.format(" (+%d%%🔥)", bonusPct) else ""
	biteHeaderLabel.RichText = true
	biteHeaderLabel.Text = string.format(
		'🎣 FISH ON! • %s • <font color="%s">🎯 %d%% HOLD%s</font>',
		lvlTag,
		holdHex,
		shownHold,
		bonusStr
	)
	biteHeaderLabel.TextColor3 = Palette.Colors.Highlight
end

refreshBiteBarProgress = function()
	if not biteProgressFill or not bitePromptLabel then
		return
	end
	local frac = math.clamp(biteProgress, 0, 1)
	biteProgressFill.Size = UDim2.fromScale(math.max(0.015, frac), 1)
	if biteFishRider then
		local shudder = if biteIsThrashing then math.sin(os.clock() * 44) * 5.0
			elseif bitePullBackPerSec >= 0.22 then math.sin(os.clock() * 28) * 2.5
			else 0
		biteFishRider.Position = UDim2.new(math.clamp(frac, 0.04, 0.96), 0, 0.5, shudder)
	end

	-- Dynamic tension color: fierce crimson on Thrash Surge, emerald/gold when winning (>65%), amber mid-fight, urgent red (<25%)!
	if biteIsThrashing then
		biteProgressFill.BackgroundColor3 = Palette.Colors.DangerAlert
	elseif frac >= 0.65 then
		biteProgressFill.BackgroundColor3 = if biteStreakActive or biteIsGiant then Palette.Colors.HarborBrass else Palette.Colors.Success
	elseif frac >= 0.28 then
		biteProgressFill.BackgroundColor3 = Palette.Colors.Highlight
	else
		biteProgressFill.BackgroundColor3 = Palette.Colors.DangerAlert
	end

	refreshBiteHeaderText()

	if frac >= 0.99 then
		bitePromptLabel.Text = "⚡ LANDING FISH! (100%)"
		return
	end

	local pct = math.floor(frac * 100 + 0.5)
	local remFight = math.max(0, biteWindowEnd - os.clock())
	if biteIsThrashing then
		bitePromptLabel.Text = string.format("🔥 THRASHING! TAP FAST! (%d%%)", pct)
	elseif frac < 0.18 or remFight <= 2.5 then
		bitePromptLabel.Text = string.format("⚠ REEL FASTER! (%d%%)", pct)
		if biteBarStroke then
			biteBarStroke.Color = Palette.Colors.DangerAlert
		end
	elseif biteIsTelegraph then
		bitePromptLabel.Text = string.format("⚠ SURGE INCOMING! (%d%%)", pct)
	elseif biteStreakActive then
		local bPct = math.floor(RodsConfig.getStreakHoldBonus(biteManualStreak) * 100 + 0.5)
		bitePromptLabel.Text = string.format("⚡ HOT STREAK +%d%% HOLD! (%d%%)", bPct, pct)
	elseif frac < 0.25 then
		bitePromptLabel.Text = string.format("⚠ PULLING AWAY! TAP FAST! (%d%%)", pct)
	elseif autoFishEnabled then
		bitePromptLabel.Text = string.format("🤖 AUTO-FISHING... (%d%%)", pct)
	else
		bitePromptLabel.Text = string.format("🎣 TAP TO REEL IN! (%d%%)", pct)
	end
	if biteBarStroke and not (frac < 0.18 or remFight <= 2.5) and biteBarStroke.Color == Palette.Colors.DangerAlert then
		biteBarStroke.Color = Palette.Colors.OutlineDark
	end
end

local function pulseAutoFishPill()
	if autoFishEnabled and autoFishScale and autoFishToggleBtn and autoFishToggleBtn.Visible then
		autoFishScale.Scale = 1.10
		TweenService:Create(autoFishScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1.0,
		}):Play()
	end
end

local function applyReelTap(isAuto: boolean)
	if phase ~= "Biting" or not activeBiteToken then
		return
	end
	local now = os.clock()
	local alreadyFull = biteProgress >= 0.99
	if alreadyFull then
		if now - lastLandingRetryAt < 0.20 then
			return
		end
		lastLandingRetryAt = now
		Net.get("Reel"):FireServer(activeBiteToken, isAuto)
		return
	end

	if isAuto then
		if not autoFishEnabled then
			return
		end
		local minCd = math.max(0.22, getHeldAutoFishInterval() * 0.85)
		if now - lastAutoFishTapAt < minCd then
			return
		end
		lastAutoFishTapAt = now
		pulseAutoFishPill()
	else
		if now - lastManualTapAt < 0.050 then
			return
		end
		if lastManualTapAt > 0 and (now - lastManualTapAt) <= 0.45 then
			biteManualStreak = math.min(20, biteManualStreak + 1)
		else
			biteManualStreak = 1
		end
		biteStreakActive = biteManualStreak >= 4
		lastManualTapAt = now
	end

	local tok = activeBiteToken
	biteTapCount += 1
	local gain = biteTapGainPct * (if (not isAuto and biteStreakActive) then 1.20 elseif isAuto then 0.88 else 1.0)
	biteProgress = math.min(1.0, biteProgress + gain)
	if biteProgress >= 0.99 and landingWaitSince == 0 then
		landingWaitSince = now
	end
	local frac = math.clamp(biteProgress, 0, 1)
	refreshBiteBarProgress()

	-- Distinguish soft Auto-Fish tick vs punchy manual tap + rod yank!
	if biteBarScale then
		local bs = getBiteBaseScale()
		biteBarScale.Scale = bs * (if isAuto then 1.022 elseif biteStreakActive then 1.09 else 1.07)
		TweenService:Create(biteBarScale, TweenInfo.new(0.11, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = bs,
		}):Play()
	end
	EffectsController.onReelTap(frac, biteSplashPos, biteRarity, isAuto)
	Net.get("Reel"):FireServer(tok, isAuto)
end

local escapeFlashToken = 0

local function flashBiteBarEscape(reason: string, holdChancePct: number?)
	escapeFlashToken += 1
	local myTok = escapeFlashToken
	if biteConn then
		biteConn:Disconnect()
		biteConn = nil
	end
	if not biteBarGui or not biteBarBtn then
		return
	end
	biteBarGui.Enabled = true
	if biteBarStroke then
		biteBarStroke.Color = Palette.Colors.DangerAlert
	end
	if biteProgressFill then
		biteProgressFill.BackgroundColor3 = Palette.Colors.DangerAlert
		biteProgressFill.Size = UDim2.fromScale(0.02, 1)
	end
	if biteFishRider then
		biteFishRider.Position = UDim2.new(0.04, 0, 0.5, 0)
	end
	if reason == "LineSnapped" then
		local holdNote = if holdChancePct then string.format(" (%d%% Hold)", math.floor(holdChancePct + 0.5)) else ""
		biteHeaderLabel.Text = "💥 LINE SNAPPED" .. holdNote .. "!"
		bitePromptLabel.Text = "UPGRADE YOUR ROD IN INVENTORY → RODS!"
	elseif reason == "TooEarly" then
		biteHeaderLabel.Text = "⚡ PULLED TOO EARLY!"
		bitePromptLabel.Text = "WAIT FOR THE ! BITE BEFORE REELING!"
	else
		biteHeaderLabel.Text = "🐟 FISH PULLED FREE — TOO SLOW!"
		bitePromptLabel.Text = "KEEP TAPPING TO FILL THE BAR TO 100%!"
	end
	local bs = getBiteBaseScale()
	if biteBarScale then
		biteBarScale.Scale = bs * 1.06
		TweenService:Create(biteBarScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = bs,
		}):Play()
	end
	task.delay(0.72, function()
		if escapeFlashToken == myTok and phase ~= "Biting" then
			hideBiteBar()
		end
	end)
end

local function showBiteBar(payload: any)
	escapeFlashToken += 1
	hideBiteBar()
	if not biteBarBtn then
		return
	end
	biteWindowDur = math.max(4.0, tonumber(payload.maxFightSeconds or payload.window) or 16.0)
	biteWindowEnd = os.clock() + biteWindowDur
	biteRarity = tostring(payload.rarity or "Common")
	biteIsGiant = (payload.isGiant == true)
	biteTapsRequired = math.max(1, tonumber(payload.tapsRequired) or 1)
	biteTapPower = math.max(0.5, tonumber(payload.tapPower) or 1)
	biteEffectiveTaps = math.max(1, tonumber(payload.effectiveTaps) or math.ceil(biteTapsRequired / biteTapPower))
	biteHoldPct = math.clamp(math.floor(tonumber(payload.holdChancePct) or 100), 15, 100)
	local rodLvl = math.clamp(math.floor(tonumber(payload.rodLevel) or heldRodLevel), 1, RodsConfig.MaxUpgradeLevel)
	biteRodLevelShown = rodLvl
	biteStartedAt = os.clock()
	biteThrashPeriod = tonumber(payload.thrashPeriod) or 0
	biteThrashDuration = tonumber(payload.thrashDuration) or 0
	biteThrashMult = tonumber(payload.thrashMult) or 1.0
	biteIsThrashing = false
	biteIsTelegraph = false
	EffectsController.setReelingThrash(false, false)
	lastThrashCueAt = 0
	biteAutoFishInterval = math.max(0.26, tonumber(payload.autoTapInterval) or getHeldAutoFishInterval())
	biteProgress = math.clamp(tonumber(payload.startProgress) or 0.22, 0.12, 0.85)
	bitePullBackPerSec = math.max(0.03, tonumber(payload.pullBackPerSec) or 0.14)
	biteTapGainPct = math.max(0.04, tonumber(payload.tapGainPct) or 0.20)
	biteManualStreak = 0
	biteStreakActive = false
	biteTapCount = 0
	autoFishAccum = 0
	landingWaitSince = 0
	biteSplashPos = payload.splashPos

	if biteBarStroke then
		biteBarStroke.Color = Palette.Colors.OutlineDark
	end
	if biteFishRider then
		biteFishRider.Text = "🐟"
	end
	refreshBiteHeaderText()
	updateAutoTapChip()
	refreshBiteBarProgress()

	local bs = getBiteBaseScale()
	if biteBarScale then
		biteBarScale.Scale = bs
	end
	local targetBottomOffset = if bs < 0.90 then -44 else -78
	biteBarBtn.Position = UDim2.new(0.5, 0, 1, 70)
	biteBarBtn.Visible = not UIState.get().hudDimmed
	TweenService:Create(biteBarBtn, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 1, targetBottomOffset),
	}):Play()

	biteConn = RunService.RenderStepped:Connect(function(dt)
		if phase ~= "Biting" or not activeBiteToken then
			hideBiteBar()
			return
		end
		if biteBarBtn then
			biteBarBtn.Visible = not UIState.get().hudDimmed
		end
		local safeDt = math.min(dt, 0.08)
		local nowT = os.clock()
		local elapsed = math.max(0, nowT - biteStartedAt)
		local tMult, isThrashNow, isTeleNow = RodsConfig.getThrashState(elapsed, biteThrashPeriod, biteThrashDuration, biteThrashMult)
		if isThrashNow and not biteIsThrashing and (nowT - lastThrashCueAt) > 1.0 then
			lastThrashCueAt = nowT
			EffectsController.triggerShake(0.28, 0.24)
			if biteSplashPos then
				EffectsController.spawnSplash(biteSplashPos, 1.45)
			end
		end
		biteIsThrashing = isThrashNow
		biteIsTelegraph = isTeleNow
		EffectsController.setReelingThrash(isThrashNow, isTeleNow)

		-- Challenging Tug-of-War pullback (server is authoritative on escapes — never hide the bar prematurely!)
		if biteProgress < 0.99 then
			landingWaitSince = 0
			biteProgress = math.max(0.01, biteProgress - safeDt * bitePullBackPerSec * tMult)
		else
			-- Anti-hang watchdog: if 100% landing hasn't resolved within 0.35s, retry cleanly; after 1.4s ease back so it never freezes!
			if landingWaitSince == 0 then
				landingWaitSince = nowT
			elseif (nowT - landingWaitSince) >= 1.40 then
				biteProgress = 0.90
				landingWaitSince = 0
			elseif (nowT - landingWaitSince) >= 0.35 and (nowT - lastLandingRetryAt) >= 0.30 then
				lastLandingRetryAt = nowT
				Net.get("Reel"):FireServer(activeBiteToken, autoFishEnabled)
			end
		end
		if biteStreakActive and (nowT - lastManualTapAt) > 0.50 then
			biteStreakActive = false
			biteManualStreak = 0
		end
		refreshBiteBarProgress()

		-- Urgent border telegraph / danger pulse on Thrash Surge or low progress (<25%)!
		if biteBarStroke then
			if biteIsThrashing then
				local p = 0.5 + 0.5 * math.sin(nowT * 28)
				biteBarStroke.Color = Palette.Colors.DangerAlert:Lerp(Color3.fromRGB(255, 118, 42), p)
			elseif biteIsTelegraph then
				local p = 0.5 + 0.5 * math.sin(nowT * 18)
				biteBarStroke.Color = Palette.Colors.Highlight:Lerp(Palette.Colors.DangerAlert, p)
			elseif biteProgress < 0.25 then
				local p = 0.5 + 0.5 * math.sin(nowT * 20)
				biteBarStroke.Color = Palette.Colors.DangerAlert:Lerp(Color3.fromRGB(255, 214, 72), p)
			elseif biteStreakActive then
				biteBarStroke.Color = Palette.Colors.HarborBrass
			else
				biteBarStroke.Color = if biteIsGiant then Color3.fromRGB(255, 214, 72) else Palette.Colors.OutlineDark
			end
		end

		-- Bulletproof failsafe: ONLY if server never sent CatchResult/FishEscaped well past maxFightSeconds (+1.5s), cleanly reset entire bite state!
		if nowT >= (biteWindowEnd + 1.5) then
			activeBiteToken = nil
			hideBiteBar()
			setPhase("Idle")
			EffectsController.onEscape(false)
			return
		end

		-- Unified Player Auto-Fishing (all rods Lv.1+ — Auto-Tap retired!)
		if autoFishEnabled and activeBiteToken ~= nil then
			local interval = math.min(biteAutoFishInterval, getHeldAutoFishInterval())
			autoFishAccum += safeDt
			if autoFishAccum >= interval then
				if (nowT - lastManualTapAt) >= 0.05 then
					autoFishAccum = 0
					applyReelTap(true)
				end
			end
		end
	end)
end

function FishingController.getPhase(): Phase
	return phase
end

function FishingController.onPhaseChanged(cb: (Phase) -> ())
	table.insert(phaseListeners, cb)
	task.defer(cb, phase)
end

-- Live glowing cyan water target ring preview (shows ONLY when facing valid open water!)
local castRingFolder: Folder? = nil
local castRingOuter: Part? = nil
local castRingInner: Part? = nil

local function ensureCastRing()
	if castRingFolder and castRingFolder.Parent and castRingOuter and castRingInner then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "ClientWaterCastRing"
	f.Parent = workspace
	castRingFolder = f

	local outer = Instance.new("Part")
	outer.Name = "OuterRing"
	outer.Shape = Enum.PartType.Cylinder
	outer.Size = Vector3.new(0.12, 4.4, 4.4)
	outer.Color = Color3.fromRGB(72, 232, 255)
	outer.Material = Enum.Material.Neon
	outer.Transparency = 0.52
	outer.Anchored = true
	outer.CanCollide = false
	outer.CanQuery = false
	outer.CanTouch = false
	outer.CastShadow = false
	outer.Parent = f
	castRingOuter = outer

	local inner = Instance.new("Part")
	inner.Name = "InnerDot"
	inner.Shape = Enum.PartType.Cylinder
	inner.Size = Vector3.new(0.16, 1.35, 1.35)
	inner.Color = Color3.fromRGB(255, 255, 255)
	inner.Material = Enum.Material.Neon
	inner.Transparency = 0.25
	inner.Anchored = true
	inner.CanCollide = false
	inner.CanQuery = false
	inner.CanTouch = false
	inner.CastShadow = false
	inner.Parent = f
	castRingInner = inner
end

local function hideCastRing()
	if castRingOuter then
		castRingOuter.Transparency = 1
	end
	if castRingInner then
		castRingInner.Transparency = 1
	end
end

local function raycastScreenPointToWorld(screenPos: Vector2): Vector3?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local unitRay = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	local char = Players.LocalPlayer.Character
	if char then
		table.insert(ignore, char)
	end
	if castRingFolder then
		table.insert(ignore, castRingFolder)
	end
	local arrows = workspace:FindFirstChild("ClientGuideArrows")
	if arrows then
		table.insert(ignore, arrows)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local curOrigin = unitRay.Origin
	for _ = 1, 5 do
		local hit = workspace:Raycast(curOrigin, unitRay.Direction * 250, params)
		if not hit then
			break
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") and inst.Transparency >= 0.95 and not CollectionService:HasTag(inst, "FishingArea") then
			local nextIgnore = table.clone(params.FilterDescendantsInstances)
			table.insert(nextIgnore, inst)
			params.FilterDescendantsInstances = nextIgnore
			curOrigin = hit.Position + unitRay.Direction * 0.05
		else
			return hit.Position
		end
	end
	if math.abs(unitRay.Direction.Y) > 0.02 then
		local t = (0.5 - unitRay.Origin.Y) / unitRay.Direction.Y
		if t > 0 and t < 200 then
			return unitRay.Origin + unitRay.Direction * t
		end
	end
	return nil
end

local function raycastMouseToWorld(): Vector3?
	return raycastScreenPointToWorld(UserInputService:GetMouseLocation())
end

-- Crisp expanding water/gold touch-tap ripple when casting or reeling by tapping anywhere on screen!
local function spawnTouchTapRipple(screenPos: Vector2, color: Color3)
	if not biteBarGui then
		return
	end
	local ring = Instance.new("Frame")
	ring.Name = "TapRipple"
	ring.Size = UDim2.fromOffset(18, 18)
	ring.Position = UDim2.fromOffset(screenPos.X, screenPos.Y)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundColor3 = color
	ring.BackgroundTransparency = 0.72
	ring.BorderSizePixel = 0
	ring.ZIndex = 20
	ring.Parent = biteBarGui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.6
	stroke.Color = color
	stroke.Transparency = 0.1
	stroke.Parent = ring

	local twInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, twInfo, {
		Size = UDim2.fromOffset(66, 66),
		BackgroundTransparency = 1,
	}):Play()
	TweenService:Create(stroke, twInfo, {
		Transparency = 1,
	}):Play()
	task.delay(0.30, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

function FishingController.triggerAction(aimedWorldPos: Vector3?)
	if phase == "Idle" then
		-- Require Fishing Rod [1] equipped in hand before casting (never override a flexed fish on slots [2..5]!)
		if heldRodId == nil then
			EffectsController.playSound("UiError")
			ToastQueue.push({
				text = "🎣 Equip your Fishing Rod [1] to cast!",
				color = Palette.Colors.Highlight,
				duration = 1.9,
				mergeKey = "EquipRodFirst",
			})
			return
		end
		-- Smoothly ignore taps while the Cast cooldown indicator is filling (server still enforces authority)
		if FishingController.getCastCooldownRemaining() > 0.05 then
			return
		end
		local char = Players.LocalPlayer.Character
		local check = WaterCheck.validateCast(char, aimedWorldPos)
		if not check.ok then
			EffectsController.playSound("UiError")
			ToastQueue.push({
				text = "⚠ " .. WaterCheck.getReasonMessage(check.reason),
				color = Palette.Colors.DangerAlert,
				duration = 2.1,
				mergeKey = "WaterCheck_" .. tostring(check.reason),
			})
			return
		end
		Net.get("Cast"):FireServer(check.splashPos)
	elseif phase == "Biting" and activeBiteToken then
		applyReelTap(false)
	elseif phase == "Casting" then
		-- 0.55s mid-throw grace prevents accidental double-click/double-tap casts from cancelling mid-air!
		if (os.clock() - castAcceptedAt) < 0.55 then
			return
		end
		Net.get("Reel"):FireServer("")
	end
end

-- Legacy no-op bindUI kept for safe compatibility
function FishingController.bindUI(_button: TextButton?, _statusLbl: TextLabel?) end

function FishingController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Bite Timing Bar lives on HUD layer (DisplayOrder = 12, DeviceSafeInsets)
	biteBarGui = Instance.new("ScreenGui")
	biteBarGui.Name = "HarborBiteBarGui"
	biteBarGui.ResetOnSpawn = false
	biteBarGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	biteBarGui.DisplayOrder = 14
	biteBarGui.Parent = playerGui

	biteBarBtn = ChunkyUI.createGlossyButton({
		name = "BiteTimingBar",
		text = "",
		size = UDim2.fromOffset(352, 98),
		position = UDim2.new(0.5, 0, 1, -78),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.DarkPanelBg,
		textSize = 18,
		parent = biteBarGui,
		zIndex = 12,
		onClick = function()
			FishingController.triggerAction()
		end,
	})
	biteBarBtn.Visible = false
	biteBarScale = biteBarBtn:FindFirstChildOfClass("UIScale") :: UIScale

	local function makeFishingGlassPill(name: string, text: string, size: UDim2, onClick: () -> ()): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = size
		btn.BackgroundColor3 = Palette.HarborModal.CardDark
		btn.BackgroundTransparency = 0.08
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.FontFace = Palette.Fonts.Body
		btn.Text = text
		btn.TextColor3 = Palette.Colors.SailCream
		btn.TextSize = 11
		btn.TextTruncate = Enum.TextTruncate.AtEnd
		btn.ZIndex = 16
		btn.Visible = false
		btn.Parent = biteBarGui
		ChunkyUI.addTextStroke(btn, 1.3, Color3.fromRGB(8, 12, 22))
		ChunkyUI.applyPixelChrome(btn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.CardDark,
			bgTransparency = 0.08,
			borderColor = Palette.HudGlass.Border,
			topInnerHighlight = true,
			proxyText = true,
		})
		local sc = Instance.new("UIScale")
		sc.Parent = btn
		btn.Activated:Connect(onClick)
		return btn
	end

	-- Primary Lv.1+ Player Auto-Fishing Glass Pill (side-by-side above FlexHotbar!)
	autoFishToggleBtn = makeFishingGlassPill("AutoFishToggle", "🤖 AUTO-FISH: OFF", UDim2.fromOffset(188, 30), function()
		setAutoFishEnabled(not autoFishEnabled)
	end)
	autoFishScale = autoFishToggleBtn:FindFirstChildOfClass("UIScale")

	-- Clickable Standalone Auto-Catch Filter Glass Pill
	autoFishFilterBtn = makeFishingGlassPill("AutoFishFilterInfoChip", "🎯 Catch Filter", UDim2.fromOffset(158, 30), function()
		EffectsController.playSound("TabSwitch")
		UIState.openMenu("CatchFilter")
	end)
	autoFishFilterScale = autoFishFilterBtn:FindFirstChildOfClass("UIScale")

	biteBarStroke = biteBarBtn:FindFirstChildOfClass("UIStroke")
	-- Band 1 (Top): Rarity + Rod Level + Hold % header pill
	biteHeaderLabel = ChunkyUI.createLabel({
		name = "RarityHeader",
		text = "🐟 COMMON BITE! • 100% HOLD",
		size = UDim2.new(1, -18, 0, 20),
		position = UDim2.new(0, 9, 0, 4),
		textColor = Palette.Colors.Highlight,
		textSize = 13,
		font = Palette.Fonts.Heading,
		parent = biteBarBtn,
		zIndex = 15,
		stroke = true,
	})
	biteHeaderLabel.TextWrapped = false

	-- Band 2 (Middle): Dedicated Single-Line Action Prompt Strip (0% overlap with FishRider!)
	bitePromptLabel = ChunkyUI.createLabel({
		name = "Prompt",
		text = "🎣 TAP TO REEL IN! (28%)",
		size = UDim2.new(1, -18, 0, 24),
		position = UDim2.new(0, 9, 0, 26),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		font = Palette.Fonts.Banner,
		parent = biteBarBtn,
		zIndex = 17,
		stroke = true,
	})
	bitePromptLabel.TextWrapped = false

	-- Band 3 (Bottom): Clean 32px Tug-of-War Tension Gauge Track + Animated Fish Rider!
	local track = Instance.new("Frame")
	track.Name = "ProgressTrack"
	track.Size = UDim2.new(1, -18, 0, 32)
	track.Position = UDim2.new(0, 9, 0, 54)
	track.BackgroundColor3 = Palette.Colors.OutlineDark
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	track.ZIndex = 13
	track.Parent = biteBarBtn
	ChunkyUI.addCorner(track, UDim.new(0, 8))

	biteProgressFill = Instance.new("Frame")
	biteProgressFill.Name = "ProgressFill"
	biteProgressFill.Size = UDim2.fromScale(0.28, 1)
	biteProgressFill.BackgroundColor3 = Palette.Colors.Highlight
	biteProgressFill.BorderSizePixel = 0
	biteProgressFill.ZIndex = 14
	biteProgressFill.Parent = track
	ChunkyUI.addCorner(biteProgressFill, UDim.new(0, 8))

	biteFishRider = ChunkyUI.createLabel({
		name = "FishRider",
		text = "🐟",
		size = UDim2.fromOffset(24, 24),
		position = UDim2.new(0.28, 0, 0.5, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = track,
		zIndex = 16,
		stroke = true,
	})

	-- Compact Cast Cooldown Pill (briefly shown cleanly above FlexHotbar during the 1.5s re-baiting window)
	local cdPill = ChunkyUI.createPanel({
		name = "CastCooldownPill",
		size = UDim2.fromOffset(186, 28),
		position = UDim2.new(0.5, 0, 1, -98),
		anchorPoint = Vector2.new(0.5, 1),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = biteBarGui,
		zIndex = 13,
	})
	cdPill.Visible = false
	ChunkyUI.addStroke(cdPill, 2.2, Palette.Colors.HeaderSky)
	cooldownPill = cdPill

	local cdTrack = Instance.new("Frame")
	cdTrack.Name = "FillTrack"
	cdTrack.Size = UDim2.new(1, -6, 1, -6)
	cdTrack.Position = UDim2.new(0, 3, 0, 3)
	cdTrack.BackgroundColor3 = Palette.Colors.OutlineDark
	cdTrack.BorderSizePixel = 0
	cdTrack.ClipsDescendants = true
	cdTrack.ZIndex = 13
	cdTrack.Parent = cdPill
	ChunkyUI.addCorner(cdTrack, UDim.new(0, 8))

	local cdFill = Instance.new("Frame")
	cdFill.Name = "Fill"
	cdFill.Size = UDim2.fromScale(0, 1)
	cdFill.BackgroundColor3 = Palette.Colors.HeaderSky
	cdFill.BorderSizePixel = 0
	cdFill.ZIndex = 14
	cdFill.Parent = cdTrack
	ChunkyUI.addCorner(cdFill, UDim.new(0, 8))
	cooldownFill = cdFill

	cooldownLabel = ChunkyUI.createLabel({
		name = "Label",
		text = "🪱 RE-BAITING...",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 13,
		font = Palette.Fonts.Banner,
		parent = cdPill,
		zIndex = 15,
		stroke = true,
	})

	Net.get("CastAccepted").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		CatchPopupController.hideVisibleOnly()
		activeBiteToken = nil
		castAcceptedAt = os.clock()
		setPhase("Casting")
		if payload.splashPos then
			EffectsController.onCastAccepted(
				payload.splashPos,
				if type(payload.rodId) == "string" then payload.rodId else heldRodId,
				tonumber(payload.rodLevel) or heldRodLevel
			)
		end
		if payload.isFirstCatch then
			ToastQueue.push({
				text = "Wait for the ! then tap REEL!",
				color = Palette.Colors.Highlight,
				duration = 2.4,
				mergeKey = "FirstCatchHint",
			})
		end
	end)

	Net.get("Bite").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or type(payload.token) ~= "string" then
			return
		end
		activeBiteToken = payload.token
		lastAutoFishTapAt = 0
		lastLandingRetryAt = 0
		landingWaitSince = 0
		setPhase("Biting")
		showBiteBar(payload)
		if payload.isGiant == true then
			EffectsController.triggerShake(0.5, 0.5)
		end
		if payload.splashPos then
			EffectsController.onBite(payload.splashPos, tostring(payload.rarity or "Common"), payload.isGiant == true)
		end
	end)

	-- Authoritative Server Tug-of-War Progress Sync (smooth blend for small deltas, hard-snap on real drift!)
	Net.get("ReelProgress").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or phase ~= "Biting" or not activeBiteToken then
			return
		end
		if payload.token ~= activeBiteToken then
			return
		end
		local srvProg = tonumber(payload.progress)
		if srvProg then
			local clampedSrv = math.clamp(srvProg, 0, 1)
			if clampedSrv < 0.985 then
				landingWaitSince = 0
			end
			if math.abs(biteProgress - clampedSrv) < 0.14 then
				biteProgress = math.clamp(biteProgress + (clampedSrv - biteProgress) * 0.55, 0, 1)
			else
				biteProgress = clampedSrv
			end
			if tonumber(payload.pullBackPerSec) then
				bitePullBackPerSec = math.max(0.03, tonumber(payload.pullBackPerSec) :: number)
			end
			if tonumber(payload.tapGainPct) then
				biteTapGainPct = math.max(0.04, tonumber(payload.tapGainPct) :: number)
			end
			if payload.streakActive ~= nil then
				biteStreakActive = (payload.streakActive == true)
			end
			if tonumber(payload.manualStreak) then
				biteManualStreak = math.max(0, math.floor(tonumber(payload.manualStreak) :: number))
			end
			refreshBiteBarProgress()
		end
	end)

	Net.get("CatchResult").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		if payload.source == "Rod" then
			activeBiteToken = nil
			hideBiteBar()
			setPhase("Idle")
			consecutiveSkipCount = 0
			if autoFishEnabled then
				autoFishSessionCatches += 1
				updateAutoTapChip()
			end
			if not payload.isFirstCatch then
				startCastCooldown()
			end
		end
		EffectsController.onCatch(payload)

		-- Quiet by default: Common/Uncommon standard catches show a crisp Toast;
		-- Rare+, Mutated, First Catch, or New Index discovery gets the bigger celebration moment!
		local isRareOrBetter = RarityConfig.RareOrBetter[payload.rarity] == true
		local isEpicOrBetter = payload.rarity == "Epic" or payload.rarity == "Legendary" or payload.rarity == "Mythic"
		local hasMut = (type(payload.mutation) == "string" and MutationsConfig.ById[payload.mutation] ~= nil)
			or (type(payload.mutations) == "table" and #payload.mutations > 0)
		local isBigMoment = if autoFishEnabled
			then (isEpicOrBetter or payload.sizeTier ~= nil or payload.isFirstCatch or payload.isNewIndex)
			else (isRareOrBetter or hasMut or payload.isFirstCatch or payload.isNewIndex)

		if payload.source == "Rod" then
			local menuOpenNow = UIState.get().hudDimmed
			if isBigMoment and not (autoFishEnabled and menuOpenNow) then
				-- Let the 3D catch animation (Epic+ breach/cinematic & 1st-time Fish Index leap) finish before showing the modal!
				local modalDelay = CatchPopupController.getModalDelay(payload)
				CatchPopupController.showDelayed(payload, modalDelay)
				local tier = RarityConfig.Tiers[payload.rarity] or RarityConfig.Tiers.Rare
				local giantTier = if type(payload.sizeTier) == "string" then SizeTiers.ById[payload.sizeTier] else nil
				local oddsSuffix = if type(payload.catchOdds) == "string" and payload.catchOdds ~= "" and payload.catchOdds ~= "—"
					then (" • " .. tostring(payload.catchOdds))
					else ""
				local toastCfg = {
					text = string.format("★ %s%s (%s • %s%s)", if giantTier then (string.upper(giantTier.displayName) .. " ") else "", tostring(payload.displayName), Format.weight(payload.weight or 1), Format.money(payload.value or 1), oddsSuffix),
					color = if giantTier then giantTier.color else tier.color,
					duration = 2.6,
					channel = "Center",
					priority = "High",
				}
				if modalDelay >= 0.65 then
					task.delay(math.min(modalDelay * 0.65, 1.1), function()
						ToastQueue.push(toastCfg)
					end)
				else
					ToastQueue.push(toastCfg)
				end
			else
				ToastQueue.push({
					text = string.format("Caught %s (%s • %s)", tostring(payload.displayName), Format.weight(payload.weight or 1), Format.money(payload.value or 1)),
					color = Palette.Colors.Water,
					duration = 1.9,
					channel = "Side",
				})
			end
		end
	end)

	Net.get("FilterSkipped").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		-- If a post-hook filter skip ended an active bite, cleanly close the reeling bar & reset to Idle!
		if phase == "Biting" or payload.endedBite == true then
			activeBiteToken = nil
			landingWaitSince = 0
			hideBiteBar()
			setPhase("Idle")
			EffectsController.onEscape(false)
			startCastCooldown()
		end
		local rar = tostring(payload.rarity or "Common")
		local skipReason = tostring(payload.reason or "Rarity")
		if typeof(payload.splashPos) == "Vector3" then
			EffectsController.spawnSplash(payload.splashPos, 0.7)
		end
		autoFishSkippedCount += 1
		Players.LocalPlayer:SetAttribute("_AutoFishSkippedCount", autoFishSkippedCount)
		consecutiveSkipCount += 1
		updateAutoTapChip()

		if autoFishFilterScale and autoFishFilterBtn and autoFishFilterBtn.Visible then
			autoFishFilterScale.Scale = 1.08
			TweenService:Create(autoFishFilterScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Scale = 1.0,
			}):Play()
		end

		local skipMsg: string
		if skipReason == "Weight" then
			local wVal = tonumber(payload.weight) or 0
			local minW = tonumber(payload.minWeight) or 0
			skipMsg = string.format("🎯 Skipped %s %s (< %.1fkg Weight Filter)", Format.weight(wVal), rar, minW)
		else
			skipMsg = string.format("🎯 Skipped %s fish (Rarity Filter — waiting for next bite...)", rar)
		end

		ToastQueue.push({
			text = skipMsg,
			color = Color3.fromRGB(162, 186, 214),
			duration = 1.6,
			channel = "Side",
			mergeKey = "FilterSkipped",
		})

		-- Anti-overfilter gentle nudge if 6 bites in a row are skipped!
		if consecutiveSkipCount > 0 and (consecutiveSkipCount % 6 == 0) then
			ToastQueue.push({
				text = string.format("🎯 %d bites skipped in a row — click the Filter pill to adjust Rarity or Min Weight!", consecutiveSkipCount),
				color = Palette.Colors.Highlight,
				duration = 3.2,
				channel = "Center",
				priority = "High",
				mergeKey = "FilterOverstrictWarn",
			})
		end
	end)

	Net.get("FishEscaped").OnClientEvent:Connect(function(payload)
		local wasInWater = (phase == "Casting" or phase == "Biting")
		activeBiteToken = nil
		setPhase("Idle")

		local reason = if type(payload) == "table" then tostring(payload.reason or "") else ""
		local escSplash = if type(payload) == "table" and typeof(payload.splashPos) == "Vector3" then payload.splashPos else biteSplashPos
		local escRarity = if type(payload) == "table" and type(payload.rarity) == "string" then payload.rarity else biteRarity
		local escGiant = if type(payload) == "table" and payload.isGiant == true then true else biteIsGiant

		if reason == "LostTension" or reason == "TooSlow" or reason == "LineSnapped" or reason == "TooEarly" then
			flashBiteBarEscape(reason, if type(payload) == "table" then tonumber(payload.holdChancePct) else nil)
		else
			hideBiteBar()
		end

		EffectsController.onEscape(wasInWater, reason, escSplash, escRarity, escGiant)
		if reason == "Teleported" and autoFishEnabled then
			setAutoFishEnabled(false, true)
		end
		if wasInWater or reason == "TooSlow" or reason == "LostTension" or reason == "LineSnapped" or reason == "TooEarly" then
			startCastCooldown()
		end
		local msg: string? = nil
		local col = Palette.Colors.Highlight

		if reason == "BagFull" then
			msg = "Bag full! Stock fish at your Market Stall."
			col = Palette.Colors.DangerAlert
		elseif reason == "TooFarFromWater" then
			msg = "Step closer to the water to cast!"
		elseif reason == "TooSlow" or reason == "LostTension" then
			msg = "Fish pulled free! Keep tapping to fill the bar to 100%!"
			col = Palette.Colors.DangerAlert
		elseif reason == "LineSnapped" then
			local holdPct = if type(payload) == "table" then tonumber(payload.holdChancePct) else nil
			local holdNote = if holdPct then string.format(" (%d%% Hold)", math.floor(holdPct + 0.5)) else ""
			msg = string.format("💥 Line snapped%s! Upgrade your Rod Level in Inventory → Rods!", holdNote)
			col = Palette.Colors.DangerAlert
		elseif reason == "TooEarly" then
			msg = "Pulled early! Wait for the ! bite."
		elseif reason == "GoToMarket" then
			msg = "Walk up to your Market Stall to stock fish!"
		elseif reason == "GoToBucket" then
			msg = "Walk up to your Bucket to collect!"
		elseif reason == "GoToCash" then
			msg = "Walk up to your Cash Register to cash out!"
		elseif reason == "BucketEmpty" then
			msg = "Your Bucket is empty right now."
			col = Palette.Colors.Water
		elseif reason == "BagEmpty" then
			msg = "Your Bag is empty — catch fish first!"
			col = Palette.Colors.Water
		elseif reason == "MarketFull" then
			msg = "Market display full — wait for customers!"
		elseif reason == "RegisterEmpty" then
			msg = "No cash yet — stock fish for customers!"
			col = Palette.Colors.Water
		elseif reason == "GoToShop" then
			msg = "Walk to the physical Harbor Shop to buy!"
		elseif reason == "GoToRodSpot" then
			msg = "Step onto your orange Rod Spot to plant!"
		elseif reason == "NeedBoat" then
			msg = "Buy a Boat at the Harbor Shop to sail to Coral Bay!"
			col = Palette.Colors.DangerAlert
		elseif reason == "IslandFull" then
			msg = "Coral Bay is full right now — try again soon!"
		elseif reason == "TreasureCooldown" then
			msg = "Treasure Chest recharging (" .. tostring(payload.minutes or 1) .. "m left)!"
		elseif reason == "TooFarFromSellStall" then
			msg = "Walk up to the Coral Bay Sell Stall!"
		elseif reason == "NeedPearls" then
			msg = "Need " .. tostring(payload.required or 1) .. " Pearls! Catch Rare+ fish or complete Bounties."
		elseif reason == "NeedIndex" then
			msg = "Discover " .. tostring(payload.required or 10) .. " unique fish in your Index first!"
		elseif reason == "NeedCoins" then
			msg = "Not enough Coins for that!"
			col = Palette.Colors.DangerAlert
		end

		if msg then
			ToastQueue.push({
				text = msg,
				color = col,
				duration = 2.3,
				mergeKey = "Escape_" .. tostring(reason),
			})
		end
	end)

	-- PC & Gamepad fishing shortcuts:
	-- • [F] or Gamepad R2 -> Cast / Reel
	-- • [Space] during bite window -> instant Reel!
	-- • Left-Click on PC/Laptop when holding a fishing rod -> Cast / Reel!
	ContextActionService:BindAction("HarborFishAction", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and not UIState.get().hudDimmed then
			FishingController.triggerAction()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UIState.get().hudDimmed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Z and UserInputService:GetFocusedTextBox() == nil then
			setAutoFishEnabled(not autoFishEnabled)
			return
		end
		if input.KeyCode == Enum.KeyCode.Space and phase == "Biting" then
			FishingController.triggerAction()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and InputMode.isPC() then
			local char = Players.LocalPlayer.Character
			local tool = if char then char:FindFirstChildOfClass("Tool") else nil
			if phase == "Biting" then
				FishingController.triggerAction()
			elseif tool and tool:GetAttribute("RodId") ~= nil then
				local aimed = raycastMouseToWorld()
				FishingController.triggerAction(aimed)
			end
		end
	end)

	-- Touch-Tap-Anywhere-On-Screen Cast & Reel (strictly ignores UI buttons, camera drags, pinch zooms & thumbstick!)
	UserInputService.TouchTapInWorld:Connect(function(tapPos: Vector2, processedByUI: boolean)
		if processedByUI or UIState.get().hudDimmed then
			return
		end
		local pg = Players.LocalPlayer:FindFirstChild("PlayerGui")
		local rareGui = if pg then pg:FindFirstChild("HarborRareConfirmGui") else nil
		local rareBg = if rareGui then rareGui:FindFirstChild("RareGuardBackdrop") else nil
		if rareBg and rareBg:IsA("GuiObject") and rareBg.Visible then
			return
		end
		local char = Players.LocalPlayer.Character
		if not char then
			return
		end
		if char:GetAttribute("DrivingBoat") == true then
			return
		end
		if phase == "Biting" then
			spawnTouchTapRipple(tapPos, Palette.Colors.HeaderGold)
			FishingController.triggerAction()
		elseif phase == "Idle" then
			local tool = char:FindFirstChildOfClass("Tool")
			if tool and tool:GetAttribute("RodId") ~= nil then
				local aimed = raycastScreenPointToWorld(tapPos)
				spawnTouchTapRipple(tapPos, Palette.Colors.HeaderSky)
				FishingController.triggerAction(aimed)
			end
		end
	end)

	-- Watch LocalPlayer's Character tools so the High-Tier Auto-Tap pill shows immediately whenever holding CaptainRod+ in hand!
	local lp = Players.LocalPlayer
	local function watchCharacterTools(char: Model)
		syncHeldRodFromCharacter(char)
		char.ChildAdded:Connect(function(ch)
			if ch:IsA("Tool") then
				task.defer(syncHeldRodFromCharacter, char)
			end
		end)
		char.ChildRemoved:Connect(function(ch)
			if ch:IsA("Tool") then
				task.defer(syncHeldRodFromCharacter, char)
			end
		end)
	end
	if lp.Character then
		watchCharacterTools(lp.Character)
	end
	lp.CharacterAdded:Connect(watchCharacterTools)
	State.onChanged(function(st)
		-- Sync persisted settings.autoFish from server (skip brief 0.6s window right after local toggle click)
		if type(st) == "table" and type(st.settings) == "table" then
			if st.settings.autoFish ~= nil and (os.clock() - lastLocalAutoFishToggleAt) > 0.6 then
				local savedAutoFish = (st.settings.autoFish == true)
				if autoFishEnabled ~= savedAutoFish then
					autoFishEnabled = savedAutoFish
					autoFishStatus = "READY"
					refreshBiteBarProgress()
				end
			end
		end
		updateAutoTapChip()
	end)
	UIState.onChanged(function()
		updateAutoTapChip()
	end)
	InputMode.onChanged(function()
		updateAutoTapChip()
	end)

	local moveCheckSpawned = true
	local _ = moveCheckSpawned
	-- Cancel active manual casts cleanly if player enters deep water / Swimming!
	task.spawn(function()
		while true do
			task.wait(0.15)
			if phase == "Casting" or phase == "Biting" then
				local ch = Players.LocalPlayer.Character
				local hm = if ch then ch:FindFirstChildOfClass("Humanoid") else nil
				if hm and hm:GetState() == Enum.HumanoidStateType.Swimming then
					Net.get("Reel"):FireServer("")
				end
			end
		end
	end)

	-- Auto-Fish turns OFF cleanly when the player intentionally moves their character!
	task.spawn(function()
		local moveHeldSec = 0
		local anchorPos: Vector3? = nil
		while true do
			task.wait(0.08)
			if not autoFishEnabled then
				moveHeldSec = 0
				anchorPos = nil
				continue
			end
			if (os.clock() - lastLocalAutoFishToggleAt) < 0.28 then
				anchorPos = nil
				continue
			end
			local char = Players.LocalPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not char or not hum or hum.Health <= 0 or not hrp or not hrp:IsA("BasePart") then
				continue
			end
			if hum.SeatPart ~= nil then
				moveHeldSec = 0
				anchorPos = nil
				continue
			end
			local onBoat = char:GetAttribute("OnBoat") == true
			if not onBoat and anchorPos == nil then
				anchorPos = hrp.Position
			elseif onBoat then
				anchorPos = nil
			end

			local st = hum:GetState()
			local isJumpingOrSwimming = hum.Jump
				or st == Enum.HumanoidStateType.Jumping
				or st == Enum.HumanoidStateType.Swimming
			local isWalking = hum.MoveDirection.Magnitude > 0.12
			if isWalking then
				moveHeldSec += 0.08
			else
				moveHeldSec = 0
			end
			local walkedAway = false
			if anchorPos ~= nil then
				local d = Vector3.new(hrp.Position.X - anchorPos.X, 0, hrp.Position.Z - anchorPos.Z).Magnitude
				if d > 3.5 then
					walkedAway = true
				end
			end

			if isJumpingOrSwimming or moveHeldSec >= 0.14 or walkedAway then
				moveHeldSec = 0
				anchorPos = nil
				setAutoFishEnabled(false, true)
				EffectsController.playSound("ToggleOff")
				ToastQueue.push({
					text = "🤖 Auto-Fish OFF (character moved)",
					color = Palette.Colors.HeaderSky,
					duration = 1.8,
					channel = "Side",
					mergeKey = "AutoFishToggle",
				})
			end
		end
	end)

	-- Player Auto-Fishing Loop (hands-free Cast -> Bite -> Reel using real held rod & zone with ZERO rarity cap!)
	task.spawn(function()
		local lastAutoCastSentAt = 0
		while true do
			task.wait(0.25)
			if not autoFishEnabled then
				continue
			end
			-- Keep Auto-Fishing running seamlessly while browsing HUD tabs (Bag/Index/Quests/Shop); only pause during full cutscenes!
			if UIState.get().isCutscene then
				continue
			end
			local char = Players.LocalPlayer.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			if not char or not hum or hum.Health <= 0 then
				continue
			end
			-- Strictly require Fishing Rod equipped in hand! Switching to hotbar slots [2..5] or empty hand pauses Auto-Fish cleanly.
			if heldRodId == nil then
				if autoFishStatus ~= "NO_ROD" then
					autoFishStatus = "NO_ROD"
					updateAutoTapChip()
				end
				continue
			end
			-- Pause while boat is actively moving; allow fishing whenever stopped (standing on deck OR seated passenger on a friend's boat!)
			local boatMoving = char:GetAttribute("BoatMoving") == true
			if boatMoving then
				if autoFishStatus ~= "SAILING" then
					autoFishStatus = "SAILING"
					updateAutoTapChip()
				end
				continue
			end
			if phase ~= "Idle" then
				local nextSt: "CASTING" | "REELING" = if phase == "Biting" then "REELING" else "CASTING"
				if autoFishStatus ~= nextSt then
					autoFishStatus = nextSt
					updateAutoTapChip()
				end
				continue
			end
			if FishingController.getCastCooldownRemaining() > 0.05 then
				continue
			end
			if (os.clock() - lastAutoCastSentAt) < 0.75 then
				continue
			end

			local st = State.get()
			local bagCount = tonumber(st.bagCount) or 0
			local bagCap = math.max(1, tonumber(st.bagCapacity) or 5)
			if bagCount >= bagCap then
				if autoFishStatus ~= "BAG_FULL" then
					autoFishStatus = "BAG_FULL"
					updateAutoTapChip()
				end
				continue
			end

			local check = WaterCheck.validateCast(char, nil)
			if check.ok and check.splashPos then
				if autoFishStatus ~= "CASTING" then
					autoFishStatus = "CASTING"
					updateAutoTapChip()
				end
				lastAutoCastSentAt = os.clock()
				Net.get("Cast"):FireServer(check.splashPos)
			else
				if autoFishStatus ~= "FACE_WATER" then
					autoFishStatus = "FACE_WATER"
					updateAutoTapChip()
				end
			end
		end
	end)

	-- Live Water Cast Target Ring loop (pulses cleanly on verified open water when holding Rod & idle!)
	task.spawn(function()
		while true do
			task.wait(0.08)
			if phase ~= "Idle" or heldRodId == nil or UIState.get().hudDimmed then
				hideCastRing()
				continue
			end
			local char = Players.LocalPlayer.Character
			local check = WaterCheck.validateCast(char, nil)
			if check.ok and check.splashPos then
				ensureCastRing()
				local t = os.clock()
				local pulse = 4.0 + math.sin(t * 4.5) * 0.55
				local pos = check.splashPos + Vector3.new(0, 0.08, 0)
				local upright = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
				if castRingOuter then
					castRingOuter.Size = Vector3.new(0.12, pulse, pulse)
					castRingOuter.CFrame = upright
					castRingOuter.Transparency = 0.48
				end
				if castRingInner then
					castRingInner.CFrame = upright
					castRingInner.Transparency = 0.22
				end
			else
				hideCastRing()
			end
		end
	end)
end

return FishingController
