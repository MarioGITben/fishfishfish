--!strict

-- Reusable Reward Claim Confirmation & Celebration Modal (DisplayOrder = 34):
-- Prompts players to confirm before claiming Daily Rewards, Missions, and Index Milestones,
-- and displays a crisp Reward Claimed celebration card when server confirms a Daily claim.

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
local cancelBtn: TextButton
local confirmBtn: TextButton
local okOnlyBtn: TextButton

local pendingCallback: (() -> ())? = nil

local function hide()
	pendingCallback = nil
	if backdrop then
		backdrop.Visible = false
	end
end

local function popIn()
	backdrop.Visible = true
	cardScale.Scale = 0.82
	TweenService:Create(cardScale, TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()
end

function RewardClaimModal.confirm(opts: ConfirmOptions)
	if not backdrop then
		opts.onConfirm()
		return
	end
	pendingCallback = opts.onConfirm
	local accent = opts.accentColor or Palette.Colors.HeaderGold
	headerBar.BackgroundColor3 = accent
	headerTitle.Text = opts.title
	iconLabel.Text = opts.icon or "🎁"
	rewardLabel.Text = opts.rewardText
	subLabel.Text = opts.subtitle or "Are you sure you want to claim this reward now?"
	cancelBtn.Visible = true
	confirmBtn.Visible = true
	confirmBtn.Text = opts.confirmLabel or "CLAIM NOW!"
	okOnlyBtn.Visible = false
	popIn()
end

function RewardClaimModal.showClaimed(title: string, rewardText: string, icon: string?, subtitle: string?)
	if not backdrop then
		return
	end
	pendingCallback = nil
	headerBar.BackgroundColor3 = Palette.Colors.Success
	headerTitle.Text = title
	iconLabel.Text = icon or "🎉"
	rewardLabel.Text = rewardText
	subLabel.Text = subtitle or "Added directly to your Harbor account!"
	cancelBtn.Visible = false
	confirmBtn.Visible = false
	okOnlyBtn.Visible = true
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
	dismissBg.ZIndex = 40
	dismissBg.Parent = backdrop
	dismissBg.Activated:Connect(hide)

	card = ChunkyUI.createPanel({
		name = "RewardClaimCard",
		size = UDim2.fromOffset(396, 248),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = backdrop,
		zIndex = 42,
	})
	ChunkyUI.addStroke(card, 3.2, Color3.fromRGB(255, 212, 72))

	cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = card

	headerBar = Instance.new("Frame")
	headerBar.Name = "Header"
	headerBar.Size = UDim2.new(1, 0, 0, 46)
	headerBar.BackgroundColor3 = Palette.Colors.HeaderGold
	headerBar.BorderSizePixel = 0
	headerBar.ZIndex = 43
	headerBar.Parent = card
	ChunkyUI.addCorner(headerBar, UDim.new(0, 12))
	ChunkyUI.addVerticalGradient(headerBar, Palette.Colors.HeaderGold)

	headerTitle = ChunkyUI.createLabel({
		name = "Title",
		text = "Confirm Reward Claim",
		size = UDim2.new(1, -24, 1, 0),
		position = UDim2.new(0, 12, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = headerBar,
		zIndex = 44,
		stroke = true,
	})

	iconLabel = ChunkyUI.createLabel({
		name = "Icon",
		text = "🎁",
		size = UDim2.new(1, 0, 0, 48),
		position = UDim2.new(0, 0, 0, 56),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 38,
		parent = card,
		zIndex = 43,
	})

	rewardLabel = ChunkyUI.createLabel({
		name = "RewardText",
		text = "$1,000 + 2× Mega Luck Potions",
		size = UDim2.new(1, -28, 0, 34),
		position = UDim2.new(0, 14, 0, 106),
		textColor = Color3.fromRGB(255, 232, 112),
		textSize = 19,
		parent = card,
		zIndex = 43,
		stroke = true,
	})
	rewardLabel.TextWrapped = true

	subLabel = ChunkyUI.createLabel({
		name = "SubText",
		text = "Are you sure you want to claim this reward?",
		size = UDim2.new(1, -28, 0, 34),
		position = UDim2.new(0, 14, 0, 142),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 13,
		parent = card,
		zIndex = 43,
	})
	subLabel.TextWrapped = true

	cancelBtn = ChunkyUI.createGlossyButton({
		name = "CancelBtn",
		text = "CANCEL",
		size = UDim2.fromOffset(132, 46),
		position = UDim2.new(0, 18, 1, -16),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.PanelDark,
		textSize = 15,
		parent = card,
		zIndex = 44,
		onClick = hide,
	})

	confirmBtn = ChunkyUI.createGlossyButton({
		name = "ConfirmBtn",
		text = "CLAIM NOW!",
		size = UDim2.fromOffset(214, 46),
		position = UDim2.new(1, -18, 1, -16),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = card,
		zIndex = 44,
		onClick = function()
			local cb = pendingCallback
			hide()
			if cb then
				cb()
			end
		end,
	})

	okOnlyBtn = ChunkyUI.createGlossyButton({
		name = "AwesomeBtn",
		text = "AWESOME!",
		size = UDim2.fromOffset(224, 46),
		position = UDim2.new(0.5, 0, 1, -16),
		anchorPoint = Vector2.new(0.5, 1),
		color = Palette.Colors.HeaderSky,
		textSize = 16,
		parent = card,
		zIndex = 44,
		onClick = hide,
	})
	okOnlyBtn.Visible = false

	Net.get("RewardClaimed").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		RewardClaimModal.showClaimed(
			tostring(payload.title or "Reward Claimed!"),
			tostring(payload.rewardText or ""),
			tostring(payload.icon or "🎉"),
			"Enjoy your harbor bonus!"
		)
	end)
end

return RewardClaimModal
