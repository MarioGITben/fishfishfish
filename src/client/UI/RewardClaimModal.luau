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
local rewardLabel: TextLabel
local subLabel: TextLabel
local closeBtn: TextButton

local function hide()
	if backdrop then
		backdrop.Visible = false
	end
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

function RewardClaimModal.showClaimed(title: string, rewardText: string, icon: string?, subtitle: string?)
	if not backdrop then
		return
	end
	headerTitle.Text = string.upper(title)
	iconLabel.Text = icon or "★"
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
	local body = pop.body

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
		text = "$1,000 + 2× Mega Luck Potions",
		size = UDim2.new(1, -16, 0, 36),
		position = UDim2.new(0, 8, 0, 52),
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
		position = UDim2.new(0, 8, 0, 92),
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
		RewardClaimModal.showClaimed(
			tostring(payload.title or "Reward Claimed!"),
			tostring(payload.rewardText or ""),
			tostring(payload.icon or "🎁"),
			if type(payload.subtitle) == "string" and payload.subtitle ~= ""
				then payload.subtitle
				else "Added directly to your Harbor account!"
		)
	end)
end

return RewardClaimModal
