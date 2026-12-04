--!strict

-- Center bounce-in Catch Result popup (High-Contrast Dark-Slate + 3D Fish ViewportFrame!):
-- Shows 3D fish model, crisp white outlined fish name, rarity badge, mutation, weight & value.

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
local fishViewport: ViewportFrame
local nameLabel: TextLabel
local rarityBadge: Frame
local rarityText: TextLabel
local mutationLabel: TextLabel
local statsLabel: TextLabel

local activeToken = 0

function CatchPopupController.show(result: any)
	if result.source ~= "Rod" and result.source ~= "Fusion" then
		return
	end

	activeToken += 1
	local myToken = activeToken

	local tier = RarityConfig.Tiers[result.rarity] or RarityConfig.Tiers.Common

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
		bannerLabel.TextColor3 = Color3.fromRGB(206, 132, 255)
	elseif result.isFirstCatch then
		bannerLabel.Text = "FIRST CATCH!"
		bannerLabel.TextColor3 = Palette.Colors.Highlight
	elseif result.isNewIndex then
		bannerLabel.Text = "NEW FISH DISCOVERED!"
		bannerLabel.TextColor3 = Palette.Colors.Success
	else
		bannerLabel.Text = "NICE CATCH!"
		bannerLabel.TextColor3 = Palette.Colors.HeaderSky
	end

	if type(result.fishId) == "string" and fishViewport then
		ChunkyUI.setViewportFish(fishViewport, result.fishId, false)
		fishViewport.Visible = true
	elseif fishViewport then
		fishViewport.Visible = false
	end

	nameLabel.Text = tostring(result.displayName)
	rarityBadge.BackgroundColor3 = tier.color
	rarityText.Text = string.upper(tier.displayName)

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
	TweenService:Create(popupScale, TweenInfo.new(0.30, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	local holdTime = if result.isFirstCatch then 3.0 else 2.2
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
		size = UDim2.fromOffset(336, 224),
		position = UDim2.new(0.5, 0, 0.36, 0),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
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

	-- 3D Fish Preview Model inside the Catch Popup!
	local vpFrame = ChunkyUI.createPanel({
		name = "FishThumbFrame",
		size = UDim2.fromOffset(82, 56),
		position = UDim2.new(0.5, 0, 0, 40),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.DarkInnerBg,
		parent = popupFrame,
		zIndex = 11,
	})
	fishViewport = Instance.new("ViewportFrame")
	fishViewport.Name = "CatchFishViewport"
	fishViewport.Size = UDim2.fromScale(0.95, 0.95)
	fishViewport.Position = UDim2.fromScale(0.5, 0.5)
	fishViewport.AnchorPoint = Vector2.new(0.5, 0.5)
	fishViewport.BackgroundTransparency = 1
	fishViewport.ZIndex = 12
	fishViewport.Parent = vpFrame

	-- Crisp WHITE outlined Fish Name (fixes dark-on-dark bug!)
	nameLabel = ChunkyUI.createLabel({
		name = "FishName",
		text = "Sunny Minnow",
		size = UDim2.new(1, -20, 0, 32),
		position = UDim2.new(0, 10, 0, 100),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 25,
		parent = popupFrame,
		zIndex = 12,
		stroke = true,
	})

	rarityBadge = ChunkyUI.createPanel({
		name = "RarityBadge",
		size = UDim2.fromOffset(146, 26),
		position = UDim2.new(0.5, 0, 0, 136),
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
		textSize = 15,
		parent = rarityBadge,
		zIndex = 13,
		stroke = true,
	})

	mutationLabel = ChunkyUI.createLabel({
		name = "Mutation",
		text = "",
		size = UDim2.new(1, -20, 0, 22),
		position = UDim2.new(0, 10, 0, 166),
		textColor = Palette.Colors.Highlight,
		textSize = 15,
		parent = popupFrame,
		zIndex = 12,
		stroke = true,
	})

	-- Crisp bright light-mint Stats line (fixes dark-on-dark bug!)
	statsLabel = ChunkyUI.createLabel({
		name = "Stats",
		text = "1.2 kg • Worth $15",
		size = UDim2.new(1, -20, 0, 24),
		position = UDim2.new(0, 10, 0, 192),
		textColor = Color3.fromRGB(216, 244, 228),
		textSize = 17,
		parent = popupFrame,
		zIndex = 12,
		stroke = true,
	})
end

return CatchPopupController
