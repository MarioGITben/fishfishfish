--!strict

-- Center bounce-in Catch Result popup (doc Part 2 §7 & §8):
-- Shows fish name, rarity badge (text + color for accessibility), size, mutation, and coin value.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)
local RarityConfig = require(Shared.Config.Rarity)
local MutationsConfig = require(Shared.Config.Mutations)
local Format = require(Shared.Util.Format)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)

local CatchPopupController = {}

local popupFrame: Frame
local popupScale: UIScale
local bannerLabel: TextLabel
local nameLabel: TextLabel
local rarityBadge: Frame
local rarityText: TextLabel
local mutationLabel: TextLabel
local statsLabel: TextLabel

local activeToken = 0

function CatchPopupController.show(result: any)
	-- Show full center modal for manual Rod catches and Fish Fusion results
	if result.source ~= "Rod" and result.source ~= "Fusion" then
		return
	end

	activeToken += 1
	local myToken = activeToken

	local tier = RarityConfig.Tiers[result.rarity] or RarityConfig.Tiers.Common

	-- Support both single mutation and stacked 2-mutation arrays (additive multiplier!)
	local mutList: { string } = {}
	if type(result.mutations) == "table" and #result.mutations > 0 then
		for _, m in ipairs(result.mutations) do
			if type(m) == "string" and MutationsConfig.ById[m] then
				table.insert(mutList, m)
			end
		end
	elseif type(result.mutation) == "string" and MutationsConfig.ById[result.mutation] then
		table.insert(mutList, result.mutation)
	end

	if result.source == "Fusion" then
		bannerLabel.Text = if result.rolledNewMutation then "⚡ MUTATED FUSION! ⚡" else "⚡ FUSION COMPLETE!"
		bannerLabel.TextColor3 = Color3.fromRGB(196, 108, 255)
	elseif result.isFirstCatch then
		bannerLabel.Text = "FIRST CATCH!"
		bannerLabel.TextColor3 = Palette.Colors.Highlight
	elseif result.isNewIndex then
		bannerLabel.Text = "NEW FISH DISCOVERED!"
		bannerLabel.TextColor3 = Palette.Colors.Success
	else
		bannerLabel.Text = "NICE CATCH!"
		bannerLabel.TextColor3 = Palette.Colors.Water
	end

	nameLabel.Text = tostring(result.displayName)
	rarityBadge.BackgroundColor3 = tier.color
	rarityText.Text = string.upper(tier.displayName)

	-- Remove old rainbow gradient if present
	local oldGrad = rarityBadge:FindFirstChildOfClass("UIGradient")
	if oldGrad then
		oldGrad:Destroy()
	end
	if tier.rainbow then
		ChunkyUI.addRainbowGradient(rarityBadge)
	end

	if #mutList > 0 then
		local names = {}
		local bonus = 0
		local primaryColor = Palette.Colors.Highlight
		for i, mId in ipairs(mutList) do
			local info = MutationsConfig.ById[mId]
			if info then
				table.insert(names, string.upper(info.displayName))
				bonus += (info.multiplier - 1)
				if i == 1 then
					primaryColor = info.color
				end
			end
		end
		local totalMult = 1 + bonus
		mutationLabel.Visible = true
		mutationLabel.Text = string.format("★ %s (x%d VALUE!) ★", table.concat(names, " + "), totalMult)
		mutationLabel.TextColor3 = if #mutList >= 2 then Color3.fromRGB(255, 224, 72) else primaryColor
	else
		mutationLabel.Visible = false
	end

	statsLabel.Text = string.format("%s  •  Worth %s", Format.weight(result.weight or 1), Format.money(result.value or 1))

	popupFrame.Visible = true
	popupScale.Scale = 0.2
	TweenService:Create(popupScale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	local holdTime = if result.isFirstCatch then 3.2 else 2.2
	task.delay(holdTime, function()
		if activeToken ~= myToken then
			return
		end
		local hideTween = TweenService:Create(popupScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Scale = 0.01,
		})
		hideTween:Play()
		hideTween.Completed:Connect(function()
			if activeToken == myToken then
				popupFrame.Visible = false
			end
		end)
	end)
end

function CatchPopupController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local gui = Instance.new("ScreenGui")
	gui.Name = "HarborCatchPopup"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.DisplayOrder = 35
	gui.Parent = playerGui

	popupFrame = ChunkyUI.createPanel({
		name = "CatchPopup",
		size = UDim2.fromOffset(310, 178),
		position = UDim2.new(0.5, 0, 0.36, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.PanelBg,
		parent = gui,
		zIndex = 10,
	})
	popupFrame.Visible = false

	popupScale = Instance.new("UIScale")
	popupScale.Scale = 1
	popupScale.Parent = popupFrame

	bannerLabel = ChunkyUI.createLabel({
		name = "Banner",
		text = "NICE CATCH!",
		size = UDim2.new(1, -20, 0, 28),
		position = UDim2.new(0, 10, 0, 10),
		textColor = Palette.Colors.Highlight,
		textSize = 22,
		font = Palette.Fonts.Banner,
		parent = popupFrame,
		zIndex = 12,
		stroke = true,
	})

	nameLabel = ChunkyUI.createLabel({
		name = "FishName",
		text = "Sunny Minnow",
		size = UDim2.new(1, -20, 0, 34),
		position = UDim2.new(0, 10, 0, 40),
		textColor = Palette.Colors.OutlineDark,
		textSize = 28,
		parent = popupFrame,
		zIndex = 12,
	})

	rarityBadge = ChunkyUI.createPanel({
		name = "RarityBadge",
		size = UDim2.fromOffset(146, 28),
		position = UDim2.new(0.5, 0, 0, 80),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.Water,
		parent = popupFrame,
		zIndex = 12,
	})

	rarityText = ChunkyUI.createLabel({
		name = "RarityText",
		text = "COMMON",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 16,
		parent = rarityBadge,
		zIndex = 13,
		stroke = true,
	})

	mutationLabel = ChunkyUI.createLabel({
		name = "Mutation",
		text = "",
		size = UDim2.new(1, -20, 0, 24),
		position = UDim2.new(0, 10, 0, 114),
		textColor = Palette.Colors.Highlight,
		textSize = 17,
		parent = popupFrame,
		zIndex = 12,
		stroke = true,
	})

	statsLabel = ChunkyUI.createLabel({
		name = "Stats",
		text = "1.2 kg • Worth $15",
		size = UDim2.new(1, -20, 0, 26),
		position = UDim2.new(0, 10, 0, 142),
		textColor = Palette.Colors.PanelDark,
		textSize = 18,
		parent = popupFrame,
		zIndex = 12,
	})
end

return CatchPopupController
