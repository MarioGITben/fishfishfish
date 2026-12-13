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
local UIState = require(script.Parent.UIState)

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
local centerRibbon: any
local centerCard: Frame
local centerScale: UIScale
local centerLabel: TextLabel
local centerToken = 0

-- Side Channel (Minor Info / Common Catches)
local sideRibbon: any
local sideCard: Frame
local sideScale: UIScale
local sideLabel: TextLabel
local sideToken = 0

local toastBaseScale = 1.0

local function refreshToastScale()
	local cam = workspace.CurrentCamera
	local vpW = if cam then cam.ViewportSize.X else 1280
	local vpH = if cam then cam.ViewportSize.Y else 720
	local compact = (vpH <= 500)
	local menuOpen = (UIState.get().activeMenu ~= nil)
	if compact then
		toastBaseScale = math.clamp(math.min(vpW / 1020, vpH / 520), 0.62, 0.80)
		if centerCard then
			centerCard.Position = if menuOpen then UDim2.new(0.5, 0, 0, 10) else UDim2.new(0.5, 0, 0, 108)
			centerCard.AnchorPoint = Vector2.new(0.5, 0)
		end
		if sideCard then
			sideCard.Position = UDim2.new(0, 10, 0, 110)
		end
	else
		toastBaseScale = math.clamp(math.min(vpW / 840, vpH / 440), 0.72, 1.0)
		if centerCard then
			if menuOpen then
				centerCard.Position = UDim2.new(0.5, 0, 0, 16)
				centerCard.AnchorPoint = Vector2.new(0.5, 0)
			else
				centerCard.Position = UDim2.new(0.5, 0, 0.19, 0)
				centerCard.AnchorPoint = Vector2.new(0.5, 0.5)
			end
		end
		if sideCard then
			sideCard.Position = UDim2.new(0, 12, 0, 156)
		end
	end
end

local function resolveGlyph(accent: Color3): string
	if accent == Palette.Colors.DangerAlert then
		return "!"
	elseif accent == Palette.Colors.Success then
		return "✓"
	elseif accent == Palette.Colors.Highlight or accent == Palette.Colors.HeaderGold then
		return "★"
	end
	return "ℹ"
end

local function showOnChannel(
	ribbon: any,
	card: Frame?,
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
	if ribbon and ribbon.setAccent then
		ribbon.setAccent(accent, resolveGlyph(accent))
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
	if isCenter and ribbon and ribbon.startDrain then
		ribbon.startDrain(dur)
	end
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
		showOnChannel(sideRibbon, sideCard, sideScale, sideLabel, false, item)
	else
		showOnChannel(centerRibbon, centerCard, centerScale, centerLabel, true, item)
	end
end

function ToastQueue.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	toastGui = Instance.new("ScreenGui")
	toastGui.Name = "HarborToastGui"
	toastGui.ResetOnSpawn = false
	toastGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	toastGui.DisplayOrder = 38
	toastGui.Parent = playerGui

	-- 1. CENTER-SCREEN NECESSARY TOAST BANNER (Wood-and-Brass Stepped-Pixel Ribbon w/ Glyph + 2px Drain Bar!)
	centerRibbon = ChunkyUI.createToastRibbon({
		name = "CenterToastCard",
		size = UDim2.fromOffset(396, 54),
		position = UDim2.new(0.5, 0, 0.19, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		showStatusGlyph = true,
		showDrainBar = true,
		parent = toastGui,
		zIndex = 24,
	})
	centerCard = centerRibbon.frame
	centerScale = centerRibbon.scale
	centerLabel = centerRibbon.label

	-- 2. COMPACT SIDE TOAST (Minor Common Catches / Tips)
	sideRibbon = ChunkyUI.createToastRibbon({
		name = "SideToastCard",
		size = UDim2.fromOffset(264, 42),
		position = UDim2.new(0, 12, 0, 106),
		anchorPoint = Vector2.new(0, 0),
		textSize = 13,
		xAlign = Enum.TextXAlignment.Left,
		showStatusGlyph = false,
		showDrainBar = false,
		parent = toastGui,
		zIndex = 22,
	})
	sideCard = sideRibbon.frame
	sideScale = sideRibbon.scale
	sideLabel = sideRibbon.label
end

return ToastQueue
