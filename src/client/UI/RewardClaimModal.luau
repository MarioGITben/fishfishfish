--!strict

-- Streamlined Reward Pop-Up Modal (DisplayOrder = 34):
-- Displays a crisp celebratory pop-up modal with a single CLOSE button whenever a player claims
-- a Daily Reward, Harbor Mission, or Fish Index Milestone (zero extra pre-claim confirmation dialogs!).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.ChunkyUI)
local EffectsController = require(script.Parent.Parent.Controllers.EffectsController)

export type ConfirmOptions = {
	title: string,
	rewardText: string,
	subtitle: string?,
	icon: string?,
	confirmLabel: string?,
	accentColor: Color3?,
	onConfirm: () -> (),
}

local RewardClaimModal = {}

local modalGui: ScreenGui
local backdrop: Frame
local card: Frame
local cardScale: UIScale
local headerBar: Frame
local headerTitle: TextLabel
local iconLabel: TextLabel
local icon3DSlot: Frame
local rewardLabel: TextLabel
local subLabel: TextLabel
local closeBtn: TextButton
local setPopupAccent: ((Color3) -> ())? = nil

local function clearIcon3D()
	if icon3DSlot then
		for _, ch in ipairs(icon3DSlot:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
	end
end

local function hide()
	if backdrop then
		backdrop.Visible = false
	end
	clearIcon3D()
end

local function popIn()
	local cam = workspace.CurrentCamera
	local vpH = if cam then cam.ViewportSize.Y else 720
	local isCompact = vpH <= 500
	local fitScale, safeCenterY = ChunkyUI.computeSafeFitScale(396, 248, {
		minScale = 0.54,
		maxScale = if isCompact then 0.76 else 0.94,
	})
	card.Position = UDim2.new(0.5, 0, 0, safeCenterY)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.Visible = true
	cardScale.Scale = fitScale * 0.82
	TweenService:Create(cardScale, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = fitScale,
	}):Play()
end

-- Instant claim passthrough: no pre-claim confirmation dialog needed — reward pop-up shows upon server claim!
function RewardClaimModal.confirm(opts: ConfirmOptions)
	if opts and opts.onConfirm then
		opts.onConfirm()
	end
end

function RewardClaimModal.showClaimed(title: string, rewardText: string, icon: string?, subtitle: string?, icon3D: string?, kind: string?)
	if not backdrop then
		return
	end
	local isRobux = (kind == "RobuxPurchase")
	if setPopupAccent then
		setPopupAccent(if isRobux then Palette.HarborModal.BrassLight else Palette.HarborModal.BrassGold)
	end
	if closeBtn then
		ChunkyUI.setActionButtonVariant(closeBtn, if isRobux then "Gold" else "Secondary", if isRobux then "AWESOME!" else "COLLECT")
	end
	headerTitle.Text = string.upper(title)
	clearIcon3D()
	if icon3D and icon3D ~= "" and icon3DSlot then
		iconLabel.Visible = false
		icon3DSlot.Visible = true
		ChunkyUI.attachHudIcon3D(
			icon3DSlot,
			icon3D,
			UDim2.fromScale(1, 1),
			UDim2.fromScale(0.5, 0.5),
			Vector2.new(0.5, 0.5),
			44
		)
	else
		if icon3DSlot then
			icon3DSlot.Visible = false
		end
		iconLabel.Visible = true
		iconLabel.Text = icon or "★"
	end
	rewardLabel.Text = rewardText
	subLabel.Text = subtitle or "Added directly to your Harbor account!"
	popIn()
end

function RewardClaimModal.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "HarborRewardClaimGui"
	modalGui.ResetOnSpawn = false
	modalGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	modalGui.DisplayOrder = 34
	modalGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	modalGui.Parent = playerGui

	backdrop = Instance.new("Frame")
	backdrop.Name = "RewardClaimBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.fromRGB(8, 12, 20)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 40
	backdrop.Parent = modalGui

	local dismissBg = Instance.new("TextButton")
	dismissBg.Name = "DismissBg"
	dismissBg.Size = UDim2.fromScale(1, 1)
	dismissBg.BackgroundTransparency = 1
	dismissBg.Text = ""
	dismissBg.Modal = true
	dismissBg.ZIndex = 40
	dismissBg.Parent = backdrop
	dismissBg.Activated:Connect(hide)

	local pop = ChunkyUI.createWoodBrassPopup({
		name = "RewardClaimCard",
		size = UDim2.fromOffset(412, 256),
		title = "REWARD CLAIMED!",
		icon3D = "TitleCrown",
		showClose = true,
		accentColor = Palette.HarborModal.BrassGold,
		parent = backdrop,
		zIndex = 42,
		onClose = hide,
	})
	card = pop.frame
	cardScale = pop.scale
	headerBar = pop.header
	headerTitle = pop.titleLabel
	setPopupAccent = pop.setAccentColor
	local body = pop.body

	icon3DSlot = Instance.new("Frame")
	icon3DSlot.Name = "Icon3DSlot"
	icon3DSlot.Size = UDim2.fromOffset(64, 64)
	icon3DSlot.Position = UDim2.new(0.5, 0, 0, 2)
	icon3DSlot.AnchorPoint = Vector2.new(0.5, 0)
	icon3DSlot.BackgroundTransparency = 1
	icon3DSlot.Visible = false
	icon3DSlot.ZIndex = 43
	icon3DSlot.Parent = body

	iconLabel = ChunkyUI.createLabel({
		name = "Icon",
		text = "★",
		size = UDim2.new(1, 0, 0, 44),
		position = UDim2.new(0, 0, 0, 4),
		textColor = Palette.HarborModal.BrassGold,
		textSize = 34,
		parent = body,
		zIndex = 43,
		stroke = true,
	})

	rewardLabel = ChunkyUI.createLabel({
		name = "RewardText",
		text = "$2,500 + 2× Mega Luck!",
		size = UDim2.new(1, -16, 0, 36),
		position = UDim2.new(0, 8, 0, 68),
		textColor = Color3.fromRGB(255, 232, 112),
		textSize = 18,
		parent = body,
		zIndex = 43,
		stroke = true,
	})
	rewardLabel.TextWrapped = true

	subLabel = ChunkyUI.createLabel({
		name = "SubText",
		text = "Added directly to your Harbor account!",
		size = UDim2.new(1, -16, 0, 34),
		position = UDim2.new(0, 8, 0, 106),
		textColor = Palette.HarborModal.MutedSlate,
		textSize = 13,
		parent = body,
		zIndex = 43,
	})
	subLabel.TextWrapped = true

	closeBtn = ChunkyUI.createActionButton({
		name = "CloseBtn",
		text = "COLLECT",
		variant = "Secondary",
		size = UDim2.fromOffset(224, 44),
		position = UDim2.new(0.5, 0, 1, -12),
		anchorPoint = Vector2.new(0.5, 1),
		textSize = 16,
		parent = body,
		zIndex = 44,
		onClick = hide,
	})

	Net.get("RewardClaimed").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		local kind = tostring(payload.kind or "")
		if kind == "DailyJackpot" or kind == "RobuxPurchase" then
			EffectsController.playSound("DailyJackpotClaim")
		elseif kind == "Daily" then
			EffectsController.playSound("DailyClaim")
		else
			EffectsController.playSound("MilestoneClaim")
		end
		RewardClaimModal.showClaimed(
			tostring(payload.title or "Reward Claimed!"),
			tostring(payload.rewardText or ""),
			tostring(payload.icon or "🎁"),
			if type(payload.subtitle) == "string" and payload.subtitle ~= ""
				then payload.subtitle
				else "Added directly to your Harbor account!",
			if type(payload.icon3D) == "string" and payload.icon3D ~= "" then payload.icon3D else nil,
			kind
		)
	end)
end

return RewardClaimModal
