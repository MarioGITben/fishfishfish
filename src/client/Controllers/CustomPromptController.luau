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
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local UIState = require(script.Parent.Parent.UI.UIState)

local CustomPromptController = {}

local promptGui: ScreenGui
local activeBillboard: BillboardGui? = nil
local activePrompt: ProximityPrompt? = nil
local activeObjectLabel: TextLabel? = nil
local activeActionLabel: TextLabel? = nil
local activeKeyScale: UIScale? = nil
local activeKeyBox: Frame? = nil
local holdConnBegan: RBXScriptConnection? = nil
local holdConnEnded: RBXScriptConnection? = nil
local trigConn: RBXScriptConnection? = nil

local PROMPT_META: { [string]: { object: string, action: string } } = {
	OpenShopPrompt = { object = "Harbor Shop", action = "Open Shop" },
	BagMerchantPrompt = { object = "Bag Merchant", action = "Buy Bags" },
	AquariumPrompt = { object = "Fish Aquarium", action = "Open Tank" },
	FusionPrompt = { object = "Fish Fusion", action = "Fuse Fish" },
	CollectBucketPrompt = { object = "Harbor Bucket", action = "Collect Fish" },
	StockMarketPrompt = { object = "Market Stall", action = "Stock Fish" },
	CollectCashPrompt = { object = "Cash Register", action = "Collect Cash" },
	IslandSellPrompt = { object = "Island Buyer", action = "Sell All (70%)" },
	TreasureChestPrompt = { object = "Treasure Cove", action = "Open Chest" },
	PlantAutoRodPrompt = { object = "Spring Auto Rod", action = "Plant Rod" },
	UpgradeAutoRodPrompt = { object = "Spring Auto Rod", action = "Upgrade Rod" },
	BoardBoatPrompt = { object = "Fishing Boat", action = "Board Boat" },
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
		local stockCount = tonumber(st.stockCount) or 0
		local stockCap = math.max(1, tonumber(st.stockCapacity) or 5)
		obj = string.format("Market Stall (%d/%d)", stockCount, stockCap)
		if stockCount >= stockCap then
			act = "FULL — Upgrade Stall!"
		else
			act = if bagCount > 0 then string.format("Stock %d Fish", bagCount) else "Stock Fish"
		end
	elseif prompt.Name == "CollectBucketPrompt" then
		local bucketCount = tonumber(st.bucketCount) or 0
		obj = "Harbor Bucket"
		act = if bucketCount > 0 then string.format("Collect %d Fish", bucketCount) else "Collect Fish"
	elseif prompt.Name == "OpenShopPrompt" then
		obj = "Harbor Shop"
		act = "Open Shop"
	elseif prompt.Name == "FusionPrompt" then
		obj = "Fish Fusion"
		act = "Fuse Fish"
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
	elseif prompt.Name == "ReturnBoatPrompt" then
		obj = "Landing Dock"
		act = "Return Home"
	end

	return obj, act
end

local WIDE_RANGE_PROMPTS = {
	OpenShopPrompt = 18,
	FusionPrompt = 16,
	BagMerchantPrompt = 15,
	AquariumPrompt = 16,
	BoardBoatPrompt = 18,
	IslandSellPrompt = 15,
	TreasureChestPrompt = 15,
}

local function convertPrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_ModernPromptStyled") then
		return
	end
	prompt:SetAttribute("_ModernPromptStyled", true)
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	local maxAllowed = WIDE_RANGE_PROMPTS[prompt.Name] or 13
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
end

local function clearActivePrompt()
	disconnectPromptConns()
	if activeBillboard then
		activeBillboard:Destroy()
		activeBillboard = nil
	end
	activePrompt = nil
	activeObjectLabel = nil
	activeActionLabel = nil
	activeKeyScale = nil
	activeKeyBox = nil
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
			{ BackgroundColor3 = if pressed then Color3.fromRGB(116, 124, 140) else Color3.fromRGB(82, 86, 96) }
		):Play()
	end
end

local function showCustomPrompt(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	clearActivePrompt()

	if UIState.get().hudDimmed then
		return
	end

	local adornee = prompt.Parent
	if not adornee then
		return
	end

	activePrompt = prompt
	local objText, actText = resolveDynamicLabels(prompt)

	local isTouch = (inputType == Enum.ProximityPromptInputType.Touch) or InputMode.isTouch()
	local keyStr = if inputType == Enum.ProximityPromptInputType.Gamepad
		then "X"
		elseif isTouch then "TAP"
		else (prompt.KeyboardKeyCode.Name ~= "" and prompt.KeyboardKeyCode.Name or "E")

	local bb = Instance.new("BillboardGui")
	bb.Name = "ModernPromptBill"
	bb.Adornee = adornee
	bb.Size = UDim2.fromOffset(216, 66)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 24
	bb.Active = true
	bb.Parent = promptGui

	-- Sleek dark rounded interaction card (matching Reference Image 1!)
	local card = Instance.new("TextButton")
	card.Name = "PromptCard"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(28, 30, 34)
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.Text = ""
	card.AutoButtonColor = false
	card.ZIndex = 16
	card.Parent = bb

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 14)
	cardCorner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Thickness = 2
	cardStroke.Color = Color3.fromRGB(14, 16, 20)
	cardStroke.Transparency = 0.2
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Parent = card

	-- Circular dark-gray outer badge on left
	local circle = Instance.new("Frame")
	circle.Name = "KeyCircle"
	circle.Size = UDim2.fromOffset(46, 46)
	circle.Position = UDim2.new(0, 11, 0.5, 0)
	circle.AnchorPoint = Vector2.new(0, 0.5)
	circle.BackgroundColor3 = Color3.fromRGB(64, 67, 74)
	circle.BorderSizePixel = 0
	circle.ZIndex = 17
	circle.Parent = card

	local circleCorner = Instance.new("UICorner")
	circleCorner.CornerRadius = UDim.new(1, 0)
	circleCorner.Parent = circle

	-- Crisp white-outlined rounded-square keycap inside the circle
	local keyBox = Instance.new("Frame")
	keyBox.Name = "KeyCap"
	keyBox.Size = UDim2.fromOffset(if isTouch then 34 else 28, 28)
	keyBox.Position = UDim2.fromScale(0.5, 0.5)
	keyBox.AnchorPoint = Vector2.new(0.5, 0.5)
	keyBox.BackgroundColor3 = Color3.fromRGB(82, 86, 96)
	keyBox.BorderSizePixel = 0
	keyBox.ZIndex = 18
	keyBox.Parent = circle

	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, 7)
	keyCorner.Parent = keyBox

	local keyStroke = Instance.new("UIStroke")
	keyStroke.Thickness = 2.6
	keyStroke.Color = Color3.fromRGB(255, 255, 255)
	keyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	keyStroke.Parent = keyBox

	local keyScale = Instance.new("UIScale")
	keyScale.Scale = 1
	keyScale.Parent = circle
	activeKeyScale = keyScale
	activeKeyBox = keyBox

	local keyLbl = Instance.new("TextLabel")
	keyLbl.Name = "KeyText"
	keyLbl.Size = UDim2.fromScale(1, 1)
	keyLbl.BackgroundTransparency = 1
	keyLbl.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	keyLbl.Text = keyStr
	keyLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	keyLbl.TextSize = if isTouch then 11 else 16
	keyLbl.ZIndex = 19
	keyLbl.Parent = keyBox

	-- Muted grey top Object label (e.g. "Market Stall")
	local objLbl = Instance.new("TextLabel")
	objLbl.Name = "ObjectLabel"
	objLbl.Size = UDim2.new(1, -74, 0, 18)
	objLbl.Position = UDim2.new(0, 68, 0, 12)
	objLbl.BackgroundTransparency = 1
	objLbl.FontFace = Font.fromEnum(Enum.Font.GothamMedium)
	objLbl.Text = objText
	objLbl.TextColor3 = Color3.fromRGB(182, 188, 198)
	objLbl.TextSize = 13
	objLbl.TextXAlignment = Enum.TextXAlignment.Left
	objLbl.TextTruncate = Enum.TextTruncate.AtEnd
	objLbl.ZIndex = 17
	objLbl.Parent = card
	activeObjectLabel = objLbl

	-- Bold crisp white bottom Action label (e.g. "Stock 5 Fish")
	local actLbl = Instance.new("TextLabel")
	actLbl.Name = "ActionLabel"
	actLbl.Size = UDim2.new(1, -74, 0, 26)
	actLbl.Position = UDim2.new(0, 68, 0, 30)
	actLbl.BackgroundTransparency = 1
	actLbl.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	actLbl.Text = actText
	actLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	actLbl.TextSize = 18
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

	local scale = Instance.new("UIScale")
	scale.Scale = 0.78
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	activeBillboard = bb
end

function CustomPromptController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	promptGui = Instance.new("ScreenGui")
	promptGui.Name = "HarborPromptsGui"
	promptGui.ResetOnSpawn = false
	promptGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	promptGui.DisplayOrder = 16
	promptGui.Parent = playerGui

	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			convertPrompt(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			convertPrompt(d)
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		convertPrompt(prompt)
		showCustomPrompt(prompt, inputType)
	end)

	ProximityPromptService.PromptHidden:Connect(function(prompt)
		if activePrompt == prompt then
			clearActivePrompt()
		end
	end)

	UIState.onChanged(function(snap)
		if snap.hudDimmed then
			clearActivePrompt()
		end
	end)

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
