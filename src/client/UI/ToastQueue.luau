--!strict

-- Immediate Non-Queuing Dual-Channel Notification System (DisplayOrder = 22, DeviceSafeInsets):
-- • ZERO QUEUING: every new toast appears IMMEDIATELY and cancels/replaces any prior toast right away!
-- • Channel "Center" (upper-middle of screen): ALL necessary gameplay notifications
--     (Rare+/Mutated catches, Sold/Cashed Out, Bucket Collected, Stocked Stall, Upgrades, Missions, Pearls, Action Errors!)
-- • Channel "Side" (compact top-right): minor feed notices (Common/Uncommon catches, Tide info tips)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.ChunkyUI)

export type ToastChannel = "Center" | "Side"

export type ToastItem = {
	text: string,
	color: Color3?,
	duration: number?,
	channel: ToastChannel?,
	mergeKey: string?,
	count: number?,
	formatMerged: ((number) -> string)?,
	priority: ("Normal" | "High")?,
}

local ToastQueue = {}

local toastGui: ScreenGui

-- Center Channel (Necessary Gameplay Messages)
local centerCard: Frame
local centerStroke: UIStroke
local centerScale: UIScale
local centerLabel: TextLabel
local centerToken = 0

-- Side Channel (Minor Info / Common Catches)
local sideCard: Frame
local sideStroke: UIStroke
local sideScale: UIScale
local sideLabel: TextLabel
local sideToken = 0

local toastBaseScale = 1.0

local function refreshToastScale()
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	local compact = (vpH <= 500)
	if compact then
		toastBaseScale = math.clamp(math.min(vpW / 1020, vpH / 520), 0.62, 0.80)
		if centerCard then
			centerCard.Position = UDim2.new(0.5, 0, 0, 38)
			centerCard.AnchorPoint = Vector2.new(0.5, 0)
		end
		if sideCard then
			sideCard.Position = UDim2.new(0, 10, 0, 110)
		end
	else
		toastBaseScale = math.clamp(math.min(vpW / 840, vpH / 440), 0.72, 1.0)
		if centerCard then
			centerCard.Position = UDim2.new(0.5, 0, 0.19, 0)
			centerCard.AnchorPoint = Vector2.new(0.5, 0.5)
		end
		if sideCard then
			sideCard.Position = UDim2.new(0, 12, 0, 106)
		end
	end
end

local function showOnChannel(
	card: Frame?,
	stroke: UIStroke?,
	scale: UIScale?,
	label: TextLabel?,
	isCenter: boolean,
	item: ToastItem
)
	if not card or not label or not scale then
		return
	end

	local token: number
	if isCenter then
		centerToken += 1
		token = centerToken
	else
		sideToken += 1
		token = sideToken
	end

	local accent = item.color or Palette.Colors.HeaderSky
	card.BackgroundColor3 = Palette.Colors.DarkPanelBg
	if stroke then
		stroke.Color = accent
	end
	label.Text = item.text
	label.TextColor3 = if accent == Palette.Colors.DangerAlert
		then Color3.fromRGB(255, 198, 194)
		elseif accent == Palette.Colors.Highlight or accent == Palette.Colors.HeaderGold then Color3.fromRGB(255, 240, 174)
		elseif accent == Palette.Colors.Success then Color3.fromRGB(186, 255, 198)
		else Color3.fromRGB(255, 255, 255)

	refreshToastScale()
	card.Visible = true
	scale.Scale = toastBaseScale * 0.84
	TweenService:Create(scale, TweenInfo.new(0.13, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = toastBaseScale,
	}):Play()

	local dur = item.duration or (if isCenter then 2.3 else 1.8)
	task.delay(dur, function()
		local stillMine = if isCenter then (centerToken == token) else (sideToken == token)
		if not stillMine then
			return
		end
		local out = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Scale = toastBaseScale * 0.82,
		})
		out:Play()
		out.Completed:Connect(function()
			local checkAgain = if isCenter then (centerToken == token) else (sideToken == token)
			if checkAgain then
				card.Visible = false
			end
		end)
	end)
end

-- Kept for unit test compatibility: returns "Interrupt" to reflect immediate zero-queue behavior
function ToastQueue.enqueueToBuffer(
	buffer: { ToastItem },
	_active: ToastItem?,
	item: ToastItem
): ("MergedActive" | "MergedQueued" | "Interrupt" | "Queued")
	table.clear(buffer)
	table.insert(buffer, item)
	return "Interrupt"
end

function ToastQueue.push(item: ToastItem)
	local lp = Players.LocalPlayer
	if lp and lp:GetAttribute("_HudHidden") == true and item.priority ~= "High" then
		return
	end
	local chan: ToastChannel = item.channel or (if item.priority == "High" then "Center" else "Center")
	if chan == "Side" then
		showOnChannel(sideCard, sideStroke, sideScale, sideLabel, false, item)
	else
		showOnChannel(centerCard, centerStroke, centerScale, centerLabel, true, item)
	end
end

function ToastQueue.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	toastGui = Instance.new("ScreenGui")
	toastGui.Name = "HarborToastGui"
	toastGui.ResetOnSpawn = false
	toastGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	toastGui.DisplayOrder = 22
	toastGui.Parent = playerGui

	-- 1. CENTER-SCREEN NECESSARY TOAST BANNER (Sold, Collected, Stocked, Higher Fish, Upgrades, Errors!)
	centerCard = Instance.new("Frame")
	centerCard.Name = "CenterToastCard"
	centerCard.Size = UDim2.fromOffset(370, 50)
	centerCard.Position = UDim2.new(0.5, 0, 0.19, 0)
	centerCard.AnchorPoint = Vector2.new(0.5, 0.5)
	centerCard.BackgroundColor3 = Palette.Colors.DarkPanelBg
	centerCard.BackgroundTransparency = 0.06
	centerCard.BorderSizePixel = 0
	centerCard.Visible = false
	centerCard.ZIndex = 24
	centerCard.Parent = toastGui
	ChunkyUI.addCorner(centerCard, UDim.new(0, 12))
	centerStroke = ChunkyUI.addStroke(centerCard, 3.0, Palette.Colors.HeaderSky)

	centerScale = Instance.new("UIScale")
	centerScale.Scale = 1
	centerScale.Parent = centerCard

	centerLabel = ChunkyUI.createLabel({
		name = "CenterToastText",
		text = "",
		size = UDim2.new(1, -24, 1, -8),
		position = UDim2.new(0, 12, 0, 4),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 16,
		parent = centerCard,
		zIndex = 25,
		stroke = true,
	})
	centerLabel.TextWrapped = true

	-- 2. COMPACT SIDE TOAST (Minor Common Catches / Tips — sits cleanly below Top-Left Coins/Pearls so it NEVER overlaps Right-Side Quests!)
	sideCard = Instance.new("Frame")
	sideCard.Name = "SideToastCard"
	sideCard.Size = UDim2.fromOffset(250, 40)
	sideCard.Position = UDim2.new(0, 12, 0, 106)
	sideCard.AnchorPoint = Vector2.new(0, 0)
	sideCard.BackgroundColor3 = Palette.Colors.DarkPanelBg
	sideCard.BackgroundTransparency = 0.12
	sideCard.BorderSizePixel = 0
	sideCard.Visible = false
	sideCard.ZIndex = 22
	sideCard.Parent = toastGui
	ChunkyUI.addCorner(sideCard, UDim.new(0, 10))
	sideStroke = ChunkyUI.addStroke(sideCard, 2.2, Palette.Colors.Water)

	sideScale = Instance.new("UIScale")
	sideScale.Scale = 1
	sideScale.Parent = sideCard

	sideLabel = ChunkyUI.createLabel({
		name = "SideToastText",
		text = "",
		size = UDim2.new(1, -16, 1, -6),
		position = UDim2.new(0, 8, 0, 3),
		textColor = Color3.fromRGB(240, 246, 255),
		textSize = 13,
		xAlign = Enum.TextXAlignment.Left,
		parent = sideCard,
		zIndex = 23,
		stroke = true,
	})
	sideLabel.TextWrapped = true
end

return ToastQueue
