--!strict

-- Client Fishing Controller (design.md §5 & User Locked-In Decision):
-- • Keeps fast, server-validated 1-tap CAST -> wait -> 1-tap REEL
-- • Shows a BIG, thumb-friendly Bite Timing Bar at bottom-center ONLY during the active bite window
-- • Routes common catches & feedback to ToastQueue (Rare+ / Mutated / First catches get full celebration!)

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local Format = require(Shared.Util.Format)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local EffectsController = require(script.Parent.EffectsController)
local CatchPopupController = require(script.Parent.CatchPopupController)

export type Phase = "Idle" | "Casting" | "Biting"

local FishingController = {}

local phase: Phase = "Idle"
local activeBiteToken: string? = nil
local phaseListeners: { (Phase) -> () } = {}

-- Big thumb-friendly Bite Timing Bar (shown ONLY while a fish is biting!)
local biteBarGui: ScreenGui
local biteBarBtn: TextButton
local biteFill: Frame
local biteWindowEnd = 0
local biteWindowDur = 1.4
local biteConn: RBXScriptConnection? = nil

local function setPhase(nextPhase: Phase)
	if phase == nextPhase then
		return
	end
	phase = nextPhase
	UIState.setFishing(phase ~= "Idle")
	for _, cb in ipairs(phaseListeners) do
		task.spawn(cb, phase)
	end
end

local function hideBiteBar()
	if biteConn then
		biteConn:Disconnect()
		biteConn = nil
	end
	if biteBarBtn then
		biteBarBtn.Visible = false
	end
end

local function showBiteBar(windowSeconds: number)
	hideBiteBar()
	if not biteBarBtn then
		return
	end
	biteWindowDur = math.max(0.4, windowSeconds)
	biteWindowEnd = os.clock() + biteWindowDur

	biteFill.Size = UDim2.fromScale(1, 1)
	biteFill.BackgroundColor3 = Palette.Colors.Success
	biteBarBtn.Position = UDim2.new(0.5, 0, 1, 60)
	biteBarBtn.Visible = true
	TweenService:Create(biteBarBtn, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 1, -78),
	}):Play()

	biteConn = RunService.RenderStepped:Connect(function()
		local rem = math.max(0, biteWindowEnd - os.clock())
		local frac = math.clamp(rem / biteWindowDur, 0, 1)
		biteFill.Size = UDim2.fromScale(frac, 1)
		if frac < 0.35 then
			biteFill.BackgroundColor3 = Palette.Colors.DangerAlert
		elseif frac < 0.65 then
			biteFill.BackgroundColor3 = Palette.Colors.Highlight
		else
			biteFill.BackgroundColor3 = Palette.Colors.Success
		end
		if rem <= 0 then
			hideBiteBar()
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

function FishingController.triggerAction()
	if phase == "Idle" then
		Net.get("Cast"):FireServer()
	elseif phase == "Biting" and activeBiteToken then
		local tok = activeBiteToken
		activeBiteToken = nil
		hideBiteBar()
		Net.get("Reel"):FireServer(tok)
	elseif phase == "Casting" then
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
	biteBarGui.DisplayOrder = 12
	biteBarGui.Parent = playerGui

	biteBarBtn = ChunkyUI.createGlossyButton({
		name = "BiteTimingBar",
		text = "",
		size = UDim2.fromOffset(296, 62),
		position = UDim2.new(0.5, 0, 1, -78),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.PanelDark,
		textSize = 20,
		parent = biteBarGui,
		zIndex = 12,
		onClick = function()
			FishingController.triggerAction()
		end,
	})
	biteBarBtn.Visible = false

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.new(1, -18, 1, -16)
	track.Position = UDim2.fromScale(0.5, 0.5)
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.BackgroundColor3 = Palette.Colors.OutlineDark
	track.BorderSizePixel = 0
	track.ZIndex = 13
	track.Parent = biteBarBtn
	ChunkyUI.addCorner(track, UDim.new(0, 10))

	biteFill = Instance.new("Frame")
	biteFill.Name = "Fill"
	biteFill.Size = UDim2.fromScale(1, 1)
	biteFill.BackgroundColor3 = Palette.Colors.Success
	biteFill.BorderSizePixel = 0
	biteFill.ZIndex = 14
	biteFill.Parent = track
	ChunkyUI.addCorner(biteFill, UDim.new(0, 10))

	ChunkyUI.createLabel({
		name = "Prompt",
		text = "🎣  TAP REEL NOW!  !",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 22,
		font = Palette.Fonts.Banner,
		parent = track,
		zIndex = 15,
		stroke = true,
	})

	Net.get("CastAccepted").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		activeBiteToken = nil
		setPhase("Casting")
		if payload.splashPos then
			EffectsController.onCastAccepted(payload.splashPos)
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
		setPhase("Biting")
		showBiteBar(tonumber(payload.window) or 1.4)
		if payload.splashPos then
			EffectsController.onBite(payload.splashPos)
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
		end
		EffectsController.onCatch(payload)

		-- Quiet by default: Common/Uncommon standard catches show a crisp Toast;
		-- Rare+, Mutated, First Catch, or New Index discovery gets the bigger celebration moment!
		local isRareOrBetter = RarityConfig.RareOrBetter[payload.rarity] == true
		local hasMut = (type(payload.mutation) == "string" and MutationsConfig.ById[payload.mutation] ~= nil)
			or (type(payload.mutations) == "table" and #payload.mutations > 0)
		local isBigMoment = isRareOrBetter or hasMut or payload.isFirstCatch or payload.isNewIndex

		if payload.source == "Rod" then
			if isBigMoment then
				CatchPopupController.show(payload)
				local tier = RarityConfig.Tiers[payload.rarity] or RarityConfig.Tiers.Rare
				ToastQueue.push({
					text = string.format("★ %s (%s • %s)", tostring(payload.displayName), Format.weight(payload.weight or 1), Format.money(payload.value or 1)),
					color = tier.color,
					duration = 2.8,
					priority = "High",
				})
			else
				ToastQueue.push({
					text = string.format("Caught %s (%s • %s)", tostring(payload.displayName), Format.weight(payload.weight or 1), Format.money(payload.value or 1)),
					color = Palette.Colors.Water,
					duration = 2.1,
					mergeKey = "Catch_" .. tostring(payload.fishId),
					formatMerged = function(n)
						return string.format("Caught %dx %s!", n, tostring(payload.displayName))
					end,
				})
			end
		end
	end)

	Net.get("FishEscaped").OnClientEvent:Connect(function(payload)
		activeBiteToken = nil
		hideBiteBar()
		setPhase("Idle")
		EffectsController.onEscape()

		local reason = if type(payload) == "table" then payload.reason else ""
		local msg: string? = nil
		local col = Palette.Colors.Highlight

		if reason == "BagFull" then
			msg = "Bag full! Stock fish at your Market Stall."
			col = Palette.Colors.DangerAlert
		elseif reason == "TooFarFromWater" then
			msg = "Step closer to the water to cast!"
		elseif reason == "TooSlow" then
			msg = "Too slow! Tap REEL while the bar is full."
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
		elseif reason == "GoToFusion" then
			msg = "Walk up to the Fish Fusion Station on the Shop Plaza!"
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
		if input.KeyCode == Enum.KeyCode.Space and phase == "Biting" then
			FishingController.triggerAction()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and InputMode.isPC() then
			local char = Players.LocalPlayer.Character
			local tool = if char then char:FindFirstChildOfClass("Tool") else nil
			if phase == "Biting" or (tool and tool:GetAttribute("RodId") ~= nil) then
				FishingController.triggerAction()
			end
		end
	end)
end

return FishingController
