--!strict

-- Client fishing state, ContextActionService input, and thumb-friendly action button state.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)

local EffectsController = require(script.Parent.EffectsController)
local CatchPopupController = require(script.Parent.CatchPopupController)

export type FishingPhase = "Idle" | "Casting" | "Biting"

local FishingController = {}

local phase: FishingPhase = "Idle"
local activeBiteToken: string? = nil
local actionButton: TextButton? = nil
local statusLabel: TextLabel? = nil
local statusClearToken = 0

local function showStatus(msg: string, color: Color3, duration: number?)
	if not statusLabel then
		return
	end
	statusClearToken += 1
	local token = statusClearToken
	statusLabel.Text = msg
	statusLabel.TextColor3 = color
	statusLabel.Visible = true
	if duration and duration > 0 then
		task.delay(duration, function()
			if statusClearToken == token and statusLabel then
				statusLabel.Visible = false
			end
		end)
	end
end

local function refreshButton()
	if not actionButton then
		return
	end
	if phase == "Idle" then
		actionButton.Text = "CAST ROD"
		actionButton.BackgroundColor3 = Palette.Colors.Water
	elseif phase == "Casting" then
		actionButton.Text = "WAITING..."
		actionButton.BackgroundColor3 = Palette.Colors.DockWood
	elseif phase == "Biting" then
		actionButton.Text = "REEL NOW! (!)"
		actionButton.BackgroundColor3 = Palette.Colors.Highlight
	end
end

function FishingController.triggerAction()
	if phase == "Idle" then
		Net.get("Cast"):FireServer()
	elseif phase == "Biting" and activeBiteToken then
		local tok = activeBiteToken
		activeBiteToken = nil
		phase = "Idle"
		refreshButton()
		Net.get("Reel"):FireServer(tok)
	elseif phase == "Casting" then
		phase = "Idle"
		activeBiteToken = nil
		refreshButton()
		Net.get("Reel"):FireServer("")
	end
end

function FishingController.bindUI(button: TextButton, statusLbl: TextLabel)
	actionButton = button
	statusLabel = statusLbl
	button.Activated:Connect(function()
		FishingController.triggerAction()
	end)
	refreshButton()
end

function FishingController.Init()
	Net.get("CastAccepted").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		phase = "Casting"
		activeBiteToken = nil
		refreshButton()
		if payload.splashPos then
			EffectsController.onCastAccepted(payload.splashPos)
		end
		if payload.isFirstCatch then
			showStatus("Wait for the ! then tap REEL!", Palette.Colors.Highlight, 2.5)
		end
	end)

	Net.get("Bite").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or type(payload.token) ~= "string" then
			return
		end
		phase = "Biting"
		activeBiteToken = payload.token
		refreshButton()
		if payload.splashPos then
			EffectsController.onBite(payload.splashPos)
		end
		showStatus("BITE! TAP REEL NOW!", Palette.Colors.Highlight, 1.5)
	end)

	Net.get("CatchResult").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		if payload.source == "Rod" then
			phase = "Idle"
			activeBiteToken = nil
			refreshButton()
		end
		EffectsController.onCatch(payload)
		CatchPopupController.show(payload)
	end)

	Net.get("FishEscaped").OnClientEvent:Connect(function(payload)
		phase = "Idle"
		activeBiteToken = nil
		refreshButton()
		EffectsController.onEscape()

		local reason = if type(payload) == "table" then payload.reason else ""
		if reason == "BagFull" then
			showStatus("Bag Full! Stock fish at YOUR Market!", Palette.Colors.DangerAlert, 2.5)
		elseif reason == "TooFarFromWater" then
			showStatus("Walk closer to the water to cast!", Palette.Colors.Highlight, 2.5)
		elseif reason == "ZoneLocked" then
			showStatus("Unlock Coral Bay in the Shop first!", Palette.Colors.DangerAlert, 2.5)
		elseif reason == "TooSlow" then
			showStatus("Too slow! Tap faster on the !", Palette.Colors.DangerAlert, 2.0)
		elseif reason == "TooEarly" then
			showStatus("Pulled too early! Wait for !", Palette.Colors.Highlight, 1.8)
		elseif reason == "GoToMarket" then
			showStatus("Walk up to YOUR Market Stall to stock fish!", Palette.Colors.Highlight, 2.5)
		elseif reason == "GoToBucket" then
			showStatus("Walk up to YOUR Harbor Bucket to collect!", Palette.Colors.Highlight, 2.5)
		elseif reason == "GoToCash" then
			showStatus("Walk up to YOUR Cash Register to cash out!", Palette.Colors.Highlight, 2.5)
		elseif reason == "BucketEmpty" then
			showStatus("Your Harbor Bucket is empty!", Palette.Colors.Water, 2.0)
		elseif reason == "BagEmpty" then
			showStatus("Your Bag is empty — catch or collect fish first!", Palette.Colors.Water, 2.0)
		elseif reason == "MarketFull" then
			showStatus("Market display full! Wait for customers to buy!", Palette.Colors.Highlight, 2.5)
		elseif reason == "RegisterEmpty" then
			showStatus("No cash yet — stock fish for customers!", Palette.Colors.Water, 2.0)
		elseif reason == "GoToShop" then
			showStatus("Walk down the street to the Harbor Shop!", Palette.Colors.Highlight, 2.5)
		elseif reason == "GoToRodSpot" then
			showStatus("Step on your orange Rod Spot to plant!", Palette.Colors.Highlight, 2.5)
		elseif reason == "NeedBoat" then
			showStatus("Buy a Boat at the Harbor Shop to sail to Coral Bay!", Palette.Colors.DangerAlert, 3.0)
		elseif reason == "IslandFull" then
			showStatus("Coral Bay is full right now — try again shortly!", Palette.Colors.Highlight, 2.5)
		elseif reason == "TreasureCooldown" then
			showStatus("Treasure Chest recharging! Come back in " .. tostring(payload.minutes or 1) .. "m!", Palette.Colors.Highlight, 2.5)
		elseif reason == "TooFarFromSellStall" then
			showStatus("Walk up to the Coral Bay Sell Stall!", Palette.Colors.Highlight, 2.2)
		end
	end)

	-- Keyboard & Gamepad shortcut (Space / E / Gamepad R2)
	ContextActionService:BindAction("HarborFishAction", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			FishingController.triggerAction()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
end

return FishingController
