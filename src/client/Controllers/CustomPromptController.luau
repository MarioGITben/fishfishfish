--!strict

-- Modern Dark Interaction Prompt UI (Reference Style):
-- Layer DisplayOrder = 15 (DeviceSafeInsets).
-- • Sleek rounded dark charcoal card (#1C1E22) with circular left keycap badge ([E] / [X] / TAP)
-- • Crisp two-line typography: muted grey ObjectText on top, bold white ActionText underneath
-- • Tactile keycap press scale + glow feedback and live dynamic amounts (e.g. "Collect $45", "Stock 5 Fish")
-- • Enforces strictly ONE world prompt visible at a time (range <= 12 studs)

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)
local Palette = require(Shared.Config.Palette)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)

local CustomPromptController = {}

local promptScreenGui: ScreenGui
local activeCard: TextButton? = nil
local activeCardScale: UIScale? = nil
local activePrompt: ProximityPrompt? = nil
local activeAdornee: Instance? = nil
local activeObjectLabel: TextLabel? = nil
local activeActionLabel: TextLabel? = nil
local activeKeyScale: UIScale? = nil
local activeKeyBox: Frame? = nil
local holdConnBegan: RBXScriptConnection? = nil
local holdConnEnded: RBXScriptConnection? = nil
local trigConn: RBXScriptConnection? = nil
local followConn: RBXScriptConnection? = nil
-- Track all currently in-range prompts so closing Aquarium/Shop/Fusion/Bag ALWAYS restores the interaction UI!
local inRangePrompts: { [ProximityPrompt]: Enum.ProximityPromptInputType } = {}
local lastKnownInputType: Enum.ProximityPromptInputType = Enum.ProximityPromptInputType.Keyboard

local PROMPT_META: { [string]: { object: string, action: string } } = {
	OpenShopPrompt = { object = "Harbor Shop", action = "Open Shop" },
	BaitPotionShopPrompt = { object = "Bait & Elixirs", action = "Open Store" },
	TradingBeggarPrompt = { object = "Old Tideo", action = "Approach Hermit" },
	BagMerchantPrompt = { object = "Harbor Quartermaster", action = "Open Supply" },
	AquariumPrompt = { object = "Fish Aquarium", action = "Open Tank" },
	ChestPrompt = { object = "Storage Chest", action = "Open Chest" },
	CollectBucketPrompt = { object = "Harbor Bucket", action = "Collect Fish" },
	StockMarketPrompt = { object = "Market Stall", action = "Stock Fish" },
	CollectCashPrompt = { object = "Cash Register", action = "Collect Cash" },
	IslandSellPrompt = { object = "Island Buyer", action = "Sell All (70%)" },
	TreasureChestPrompt = { object = "Treasure Cove", action = "Open Chest" },
	MessinaVaultPrompt = { object = "Aeolian Grand Vault", action = "Open Vault" },
	AeolianRelicPrompt = { object = "Aeolian Relic Chest", action = "Open Relic" },
	PlantAutoRodPrompt = { object = "Spring Auto Rod", action = "Plant Rod" },
	UpgradeAutoRodPrompt = { object = "Spring Auto Rod", action = "Upgrade Rod" },
	BoardBoatPrompt = { object = "Fishing Boat", action = "Board Boat" },
	ShipwrightDockPrompt = { object = "Island Shipwright", action = "Open Dockyard" },
	LeaderboardPrompt = { object = "Harbor Rankings", action = "View Leaderboard" },
	TeleportPadPrompt = { object = "Station Waypoint", action = "Harbor Travel" },
}

local function resolveDynamicLabels(prompt: ProximityPrompt): (string, string)
	local meta = PROMPT_META[prompt.Name]
	local obj = if prompt.ObjectText ~= "" then prompt.ObjectText elseif meta then meta.object else "Harbor"
	local act = if prompt.ActionText ~= "" then prompt.ActionText elseif meta then meta.action else "Interact"

	local st = State.get()
	if prompt.Name == "CollectCashPrompt" then
		local cash = tonumber(st.registerCash) or 0
		obj = "Cash Register"
		act = if cash > 0 then ("Collect " .. Format.money(cash)) else "Collect Cash"
	elseif prompt.Name == "StockMarketPrompt" then
		local bagCount = tonumber(st.bagCount) or 0
		local chestCount = tonumber(st.chestCount) or 0
		local stockCount = tonumber(st.stockCount) or 0
		local stockCap = math.max(1, tonumber(st.stockCapacity) or 5)
		obj = string.format("Market Stall (%d/%d)", stockCount, stockCap)
		if stockCount >= stockCap then
			act = "FULL — Upgrade Stall!"
		elseif bagCount > 0 and chestCount > 0 then
			act = string.format("Stock %d Fish (+Chest)", bagCount)
		elseif bagCount > 0 then
			act = string.format("Stock %d Fish", bagCount)
		elseif chestCount > 0 then
			act = string.format("Stock from Chest (%d)", chestCount)
		else
			act = "Stock Fish"
		end
	elseif prompt.Name == "CollectBucketPrompt" then
		local bucketCount = tonumber(st.bucketCount) or 0
		obj = "Harbor Bucket"
		act = if bucketCount > 0 then string.format("Collect %d Fish", bucketCount) else "Collect Fish"
	elseif prompt.Name == "OpenShopPrompt" then
		obj = "Harbor Shop"
		act = "Open Shop"
	elseif prompt.Name == "IslandSellPrompt" then
		obj = "Island Buyer"
		act = "Sell All (70%)"
	elseif prompt.Name == "TreasureChestPrompt" then
		obj = "Treasure Chest"
		act = "Open Chest"
	elseif prompt.Name == "AquariumPrompt" then
		local aqCount = tonumber(st.aquariumCount) or 0
		local aqCap = math.max(1, tonumber(st.aquariumCapacity) or 4)
		obj = string.format("Aquarium (%d/%d)", aqCount, aqCap)
		act = "Open Tank"
	elseif prompt.Name == "ChestPrompt" then
		local cLvl = tonumber(st.chestLevel) or 0
		if cLvl <= 0 then
			obj = "Storage Chest Pad"
			act = "Buy Storage Chest"
		else
			local cCount = tonumber(st.chestCount) or 0
			local cCap = math.max(1, tonumber(st.chestCapacity) or 40)
			obj = string.format("Storage Chest (%d/%d)", cCount, cCap)
			act = "Open Chest"
		end
	elseif prompt.Name == "ReturnBoatPrompt" then
		obj = "Landing Dock"
		act = "Return Home"
	elseif prompt.Name == "TradingBeggarPrompt" then
		local given = math.max(0, math.floor(tonumber(st.tradingBeggarPearls) or 0))
		local unlocked = (st.tradingBeggarUnlocked == true) or (given >= 15)
		if unlocked then
			obj = "Old Tideo • Secret Shop"
			act = "Open Secret Shop"
		else
			obj = string.format("Old Tideo (%d/15 🐚)", given)
			act = "Approach Hermit"
		end
	end

	return obj, act
end

local WIDE_RANGE_PROMPTS = {
	OpenShopPrompt = 18,
	BaitPotionShopPrompt = 16,
	TradingBeggarPrompt = 14,
	BagMerchantPrompt = 15,
	AquariumPrompt = 16,
	ChestPrompt = 15,
	BoardBoatPrompt = 18,
	IslandSellPrompt = 15,
	TreasureChestPrompt = 15,
	LeaderboardPrompt = 16,
}

local function convertPrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_ModernPromptStyled") then
		return
	end
	prompt:SetAttribute("_ModernPromptStyled", true)
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	local maxAllowed = WIDE_RANGE_PROMPTS[prompt.Name]
		or (if string.sub(prompt.Name, 1, 15) == "MazeGatePrompt_" then 14 else 13)
	if prompt.MaxActivationDistance > maxAllowed then
		prompt.MaxActivationDistance = maxAllowed
	elseif WIDE_RANGE_PROMPTS[prompt.Name] and prompt.MaxActivationDistance < maxAllowed then
		prompt.MaxActivationDistance = maxAllowed
	end
end

local function disconnectPromptConns()
	if holdConnBegan then
		holdConnBegan:Disconnect()
		holdConnBegan = nil
	end
	if holdConnEnded then
		holdConnEnded:Disconnect()
		holdConnEnded = nil
	end
	if trigConn then
		trigConn:Disconnect()
		trigConn = nil
	end
	if followConn then
		followConn:Disconnect()
		followConn = nil
	end
end

local function clearActivePrompt()
	disconnectPromptConns()
	if activeCard then
		activeCard:Destroy()
		activeCard = nil
	end
	activeCardScale = nil
	activePrompt = nil
	activeAdornee = nil
	activeObjectLabel = nil
	activeActionLabel = nil
	activeKeyScale = nil
	activeKeyBox = nil
end

local function getAdorneeWorldAnchor(adornee: Instance?): Vector3?
	if not adornee then
		return nil
	end
	if adornee:IsA("BasePart") then
		local lift = math.clamp(adornee.Size.Y * 0.5 + 2.2, 2.8, 5.2)
		return adornee.Position + Vector3.new(0, lift, 0)
	elseif adornee:IsA("Attachment") then
		return adornee.WorldPosition + Vector3.new(0, 2.8, 0)
	elseif adornee:IsA("Model") then
		local cf, sz = adornee:GetBoundingBox()
		return cf.Position + Vector3.new(0, math.clamp(sz.Y * 0.5 + 1.4, 2.6, 5.2), 0)
	end
	return nil
end

local MAX_CAMERA_DISTANCE = 32

local function computePromptTargetScale(): number
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local isCompact = (not InputMode.isPC()) or (vp.Y <= 500)
	if isCompact then
		return math.clamp(math.min(vp.X / 880, vp.Y / 460), 0.72, 0.86)
	end
	return math.clamp(math.min(vp.X / 1120, vp.Y / 620), 0.84, 1.0)
end

local function positionPromptCard(card: TextButton, adornee: Instance?)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end
	local lp = Players.LocalPlayer
	local upgradeCardVisible = lp ~= nil and lp:GetAttribute("_RadiusUpgradeVisible") == true
	local isCompact = (not InputMode.isPC()) or (vp.Y <= 500)
	local targetScale = computePromptTargetScale()
	local halfW = math.ceil(98 * targetScale) + 10
	local topClamp = if isCompact then 74 else 92
	local bottomClamp = if upgradeCardVisible
		then (if isCompact then 148 else 172)
		else (if isCompact then 104 else 124)

	local worldPos = getAdorneeWorldAnchor(adornee)
	if worldPos then
		-- Revert/hide interaction card when camera zooms too far away (> 32 studs), reappearing smoothly on zoom-in!
		if (cam.CFrame.Position - worldPos).Magnitude > MAX_CAMERA_DISTANCE then
			card.Visible = false
			return
		end
		card.Visible = true
		local screenPt, _ = cam:WorldToViewportPoint(worldPos)
		if screenPt.Z > 0.5 then
			local cx = math.clamp(screenPt.X, halfW, math.max(halfW, vp.X - halfW))
			local cy = math.clamp(screenPt.Y, topClamp, math.max(topClamp, vp.Y - bottomClamp))
			card.Position = UDim2.fromOffset(math.round(cx), math.round(cy))
			return
		end
	end
	card.Visible = true
	-- Fallback if player turned camera away while standing in range: clean bottom-center clear of upgrade card & hotbar
	card.Position = UDim2.new(0.5, 0, 1, -bottomClamp)
end

local function pulseKeycap(pressed: boolean)
	if not activeKeyScale then
		return
	end
	TweenService:Create(
		activeKeyScale,
		TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Scale = if pressed then 0.86 else 1.0 }
	):Play()
	if activeKeyBox then
		TweenService:Create(
			activeKeyBox,
			TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundColor3 = if pressed then Color3.fromRGB(242, 184, 48) else Palette.HarborModal.CardDark }
		):Play()
	end
end

local function showCustomPrompt(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	clearActivePrompt()

	local snap = UIState.get()
	if snap.hudDimmed or snap.hudHidden then
		return
	end

	local adornee = prompt.Parent
	if not adornee then
		return
	end

	activePrompt = prompt
	activeAdornee = adornee
	local objText, actText = resolveDynamicLabels(prompt)

	local isTouch = (inputType == Enum.ProximityPromptInputType.Touch) or InputMode.isTouch()
	local keyStr = if inputType == Enum.ProximityPromptInputType.Gamepad
		then "X"
		elseif isTouch then "TAP"
		else (prompt.KeyboardKeyCode.Name ~= "" and prompt.KeyboardKeyCode.Name or "E")

	-- Wood-and-Brass Stepped-Pixel Interaction Tag projected cleanly into ScreenGui
	local card = Instance.new("TextButton")
	card.Name = "ModernPromptCard"
	card.Size = UDim2.fromOffset(208, 54)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Palette.HarborModal.CardDark
	card.BackgroundTransparency = 0
	card.BorderSizePixel = 0
	card.Text = ""
	card.AutoButtonColor = false
	card.ZIndex = 16
	card.Parent = promptScreenGui
	positionPromptCard(card, adornee)

	ChunkyUI.applyPixelChrome(card, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.CardDark,
		borderColor = Palette.HarborModal.BrassGold,
		topInnerHighlight = true,
	})
	ChunkyUI.addBrassCornerBrackets(card, 20)

	-- Crisp compact square voxel keycap well on left
	local circle = Instance.new("Frame")
	circle.Name = "KeyCircle"
	circle.Size = UDim2.fromOffset(36, 36)
	circle.Position = UDim2.new(0, 9, 0.5, 0)
	circle.AnchorPoint = Vector2.new(0, 0.5)
	circle.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	circle.BorderSizePixel = 0
	circle.ZIndex = 17
	circle.Parent = card
	ChunkyUI.applyPixelChrome(circle, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(16, 22, 34),
		borderColor = Palette.Colors.OutlineDark,
	})

	-- Crisp gold-framed square keycap inside the well
	local keyBox = Instance.new("Frame")
	keyBox.Name = "KeyCap"
	keyBox.Size = UDim2.fromOffset(if isTouch then 30 else 26, 26)
	keyBox.Position = UDim2.fromScale(0.5, 0.5)
	keyBox.AnchorPoint = Vector2.new(0.5, 0.5)
	keyBox.BackgroundColor3 = Palette.HarborModal.CardDark
	keyBox.BorderSizePixel = 0
	keyBox.ZIndex = 18
	keyBox.Parent = circle
	ChunkyUI.applyPixelChrome(keyBox, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.CardDark,
		borderColor = Palette.HarborModal.BrassGold,
		topInnerHighlight = true,
	})

	local keyScale = Instance.new("UIScale")
	keyScale.Scale = 1
	keyScale.Parent = circle
	activeKeyScale = keyScale
	activeKeyBox = keyBox

	local keyLbl = Instance.new("TextLabel")
	keyLbl.Name = "KeyText"
	keyLbl.Size = UDim2.fromScale(1, 1)
	keyLbl.BackgroundTransparency = 1
	keyLbl.FontFace = Palette.Fonts.Heading
	keyLbl.Text = keyStr
	keyLbl.TextColor3 = Palette.Colors.HarborBrass
	keyLbl.TextSize = if isTouch then 8 else 12
	keyLbl.ZIndex = 19
	keyLbl.Parent = keyBox

	-- Clean muted top Object label (e.g. "Market Stall")
	local objLbl = Instance.new("TextLabel")
	objLbl.Name = "ObjectLabel"
	objLbl.Size = UDim2.new(1, -54, 0, 16)
	objLbl.Position = UDim2.new(0, 48, 0, 6)
	objLbl.BackgroundTransparency = 1
	objLbl.FontFace = Palette.Fonts.Body
	objLbl.Text = objText
	objLbl.TextColor3 = Palette.Colors.DarkMutedText
	objLbl.TextSize = 11
	objLbl.TextXAlignment = Enum.TextXAlignment.Left
	objLbl.TextTruncate = Enum.TextTruncate.AtEnd
	objLbl.ZIndex = 17
	objLbl.Parent = card
	activeObjectLabel = objLbl

	-- Bold crisp off-white bottom Action label (e.g. "Stock 5 Fish")
	local actLbl = Instance.new("TextLabel")
	actLbl.Name = "ActionLabel"
	actLbl.Size = UDim2.new(1, -54, 0, 22)
	actLbl.Position = UDim2.new(0, 48, 0, 22)
	actLbl.BackgroundTransparency = 1
	actLbl.FontFace = Palette.Fonts.Body
	actLbl.Text = actText
	actLbl.TextColor3 = Palette.Colors.SailCream
	actLbl.TextSize = 14
	actLbl.TextXAlignment = Enum.TextXAlignment.Left
	actLbl.TextTruncate = Enum.TextTruncate.AtEnd
	actLbl.ZIndex = 17
	actLbl.Parent = card
	activeActionLabel = actLbl

	card.Activated:Connect(function()
		pulseKeycap(true)
		prompt:InputHoldBegin()
		task.delay(0.1, function()
			prompt:InputHoldEnd()
			pulseKeycap(false)
		end)
	end)

	holdConnBegan = prompt.PromptButtonHoldBegan:Connect(function()
		pulseKeycap(true)
	end)
	holdConnEnded = prompt.PromptButtonHoldEnded:Connect(function()
		pulseKeycap(false)
	end)
	trigConn = prompt.Triggered:Connect(function()
		pulseKeycap(true)
		task.delay(0.12, function()
			pulseKeycap(false)
		end)
	end)

	local targetScale = computePromptTargetScale()
	local scale = Instance.new("UIScale")
	scale.Scale = targetScale * 0.78
	scale.Parent = card
	activeCardScale = scale
	TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = targetScale,
	}):Play()

	activeCard = card
	followConn = RunService.RenderStepped:Connect(function()
		if not activeCard or not activePrompt or not activePrompt.Parent or not activePrompt.Enabled then
			clearActivePrompt()
			return
		end
		positionPromptCard(activeCard, activeAdornee)
	end)
end

function CustomPromptController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- ScreenGui projected via WorldToViewportPoint: guaranteed 100% visible, always on top, crisp, and clickable on desktop & mobile!
	promptScreenGui = Instance.new("ScreenGui")
	promptScreenGui.Name = "HarborPromptsGui"
	promptScreenGui.ResetOnSpawn = false
	promptScreenGui.DisplayOrder = 15
	promptScreenGui.IgnoreGuiInset = true
	promptScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	promptScreenGui.Parent = playerGui

	local trackedPrompts: { [ProximityPrompt]: boolean } = {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			trackedPrompts[d] = true
			convertPrompt(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			trackedPrompts[d] = true
			convertPrompt(d)
		end
	end)
	workspace.DescendantRemoving:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			trackedPrompts[d] = nil
		end
	end)

	local function getPromptWorldPos(prompt: ProximityPrompt): Vector3?
		local p = prompt.Parent
		if not p then
			return nil
		end
		if p:IsA("BasePart") then
			return p.Position
		elseif p:IsA("Attachment") then
			return p.WorldPosition
		elseif p:IsA("Model") then
			local pp = p.PrimaryPart or p:FindFirstChildWhichIsA("BasePart", true)
			return if pp then pp.Position else nil
		end
		return nil
	end

	local function restoreNearestPrompt()
		local snap = UIState.get()
		if snap.hudDimmed or snap.hudHidden then
			return
		end
		local char = Players.LocalPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hrpPos = if hrp then hrp.Position else nil

		local bestPrompt: ProximityPrompt? = nil
		local bestDist = math.huge
		local bestInput = lastKnownInputType

		-- 1. First check any prompts already tracked in inRangePrompts
		for p, inp in pairs(inRangePrompts) do
			if not p.Parent or not p.Enabled then
				inRangePrompts[p] = nil
				continue
			end
			local pos = getPromptWorldPos(p)
			if pos and hrpPos then
				local dist = (hrpPos - pos).Magnitude
				if dist <= p.MaxActivationDistance + 1.5 and dist < bestDist then
					bestDist = dist
					bestPrompt = p
					bestInput = inp
				end
			elseif not bestPrompt then
				bestPrompt = p
				bestInput = inp
			end
		end

		-- 2. Fallback scan: if ProximityPromptService disabled/re-enabled cleared inRangePrompts, find closest enabled prompt in range!
		if not bestPrompt and hrpPos then
			for d in pairs(trackedPrompts) do
				if d.Parent and d.Enabled then
					local pos = getPromptWorldPos(d)
					if pos then
						local dist = (hrpPos - pos).Magnitude
						if dist <= d.MaxActivationDistance and dist < bestDist then
							bestDist = dist
							bestPrompt = d
						end
					end
				end
			end
		end

		if bestPrompt and activePrompt ~= bestPrompt then
			convertPrompt(bestPrompt)
			inRangePrompts[bestPrompt] = bestInput
			showCustomPrompt(bestPrompt, bestInput)
		end
	end

	local function isDrivingBoat(): boolean
		local char = Players.LocalPlayer.Character
		if not char then
			return false
		end
		if char:GetAttribute("DrivingBoat") == true then
			return true
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		return hum ~= nil and hum.SeatPart ~= nil and hum.SeatPart:IsA("VehicleSeat")
	end

	local function shouldSuppressPrompts(): boolean
		local snap = UIState.get()
		return snap.hudDimmed or snap.hudHidden or isDrivingBoat()
	end

	local function syncPromptSuppression()
		if shouldSuppressPrompts() then
			clearActivePrompt()
			-- Suppress ALL world interactive prompts while a menu is open OR while driving ANY boat model!
			ProximityPromptService.Enabled = false
		else
			ProximityPromptService.Enabled = true
			task.defer(function()
				if not shouldSuppressPrompts() then
					restoreNearestPrompt()
				end
			end)
			task.delay(0.12, function()
				if not shouldSuppressPrompts() then
					restoreNearestPrompt()
				end
			end)
		end
	end

	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		convertPrompt(prompt)
		lastKnownInputType = inputType
		inRangePrompts[prompt] = inputType
		if not shouldSuppressPrompts() then
			showCustomPrompt(prompt, inputType)
		end
	end)

	ProximityPromptService.PromptHidden:Connect(function(prompt)
		inRangePrompts[prompt] = nil
		if activePrompt == prompt then
			clearActivePrompt()
			if not shouldSuppressPrompts() then
				restoreNearestPrompt()
			end
		end
	end)

	UIState.onChanged(function()
		syncPromptSuppression()
	end)

	-- Watch local character DrivingBoat attribute & SeatPart so interactive prompts hide IMMEDIATELY on all 5 boat models!
	local function watchCharacterForDriving(char: Model)
		char:GetAttributeChangedSignal("DrivingBoat"):Connect(syncPromptSuppression)
		local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
		if hum and hum:IsA("Humanoid") then
			hum:GetPropertyChangedSignal("SeatPart"):Connect(syncPromptSuppression)
		end
		syncPromptSuppression()
	end
	if Players.LocalPlayer.Character then
		watchCharacterForDriving(Players.LocalPlayer.Character)
	end
	Players.LocalPlayer.CharacterAdded:Connect(watchCharacterForDriving)

	local function refreshActiveCardScale()
		if activeCardScale then
			activeCardScale.Scale = computePromptTargetScale()
		end
	end
	InputMode.onChanged(refreshActiveCardScale)
	local cam0 = workspace.CurrentCamera
	if cam0 then
		cam0:GetPropertyChangedSignal("ViewportSize"):Connect(refreshActiveCardScale)
	end

	-- Keep live amounts ("Collect $45", "Stock 5 Fish") up to date while standing near a prompt!
	State.onChanged(function()
		if activePrompt and activeObjectLabel and activeActionLabel then
			local o, a = resolveDynamicLabels(activePrompt)
			activeObjectLabel.Text = o
			activeActionLabel.Text = a
		end
	end)
end

return CustomPromptController
