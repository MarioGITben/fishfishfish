--!strict

-- Physical Fish Fusion Station Right-Side Slide-In Panel (design.md §9 & Retention Plan §4):
-- Walk up to the Fusion Station on the Harbor Shop Plaza -> pick any species with >= 3 in bag
-- -> review the clear gamble odds warning -> confirm atomic 3-for-1 fusion!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local FishConfig = require(Shared.Config.Fish)
local RarityConfig = require(Shared.Config.Rarity)
local RetentionConfig = require(Shared.Config.Retention)
local Palette = require(Shared.Config.Palette)
local Format = require(Shared.Util.Format)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local SidePanel = require(script.Parent.Parent.UI.SidePanel)
local UIState = require(script.Parent.Parent.UI.UIState)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local CatchPopupController = require(script.Parent.CatchPopupController)
local EffectsController = require(script.Parent.EffectsController)

local FusionController = {}

local panelHandle: SidePanel.SidePanelHandle
local listScroll: ScrollingFrame
local emptyHint: TextLabel
local confirmOverlay: Frame
local confirmTitle: TextLabel
local confirmWarning: TextLabel
local confirmBtn: TextButton
local selectedFishId: string? = nil

local function showConfirm(fishId: string)
	local info = FishConfig.ById[fishId]
	if not info then
		return
	end
	selectedFishId = fishId
	local fee = RetentionConfig.Fusion.feeByRarity[info.rarity] or 50
	local pct = math.floor(RetentionConfig.Fusion.mutationChance * 100 + 0.5)
	local floorPct = math.floor(RetentionConfig.Fusion.weightFloorRatio * 100 + 0.5)

	confirmTitle.Text = string.format("FUSE 3x %s?", string.upper(info.displayName))
	confirmWarning.Text = string.format(
		"⚠ GAMBLE WARNING:\nConsumes 3x %s + %s fee.\n• Weight re-rolled (floor: ≥%d%% of avg).\n• %d%% chance to add/stack a weighted mutation\n  (max 2 stacked, additive bonus; no Glitched).",
		info.displayName,
		Format.money(fee),
		floorPct,
		pct
	)
	local money = tonumber(State.get().money) or 0
	confirmBtn.Text = "CONFIRM (" .. Format.money(fee) .. ")"
	confirmBtn.BackgroundColor3 = if money >= fee then Palette.Colors.Success else Palette.Colors.NeutralLight
	confirmOverlay.Visible = true
end

local function rebuildList(state: any)
	if not listScroll then
		return
	end
	for _, child in ipairs(listScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local counts: { [string]: number } = {}
	for _, fish in ipairs(state.bagContents or {}) do
		if type(fish) == "table" and type(fish.fishId) == "string" then
			counts[fish.fishId] = (counts[fish.fishId] or 0) + 1
		end
	end

	local money = tonumber(state.money) or 0
	local order = 0
	for _, fish in ipairs(FishConfig.List) do
		local n = counts[fish.id] or 0
		if n >= RetentionConfig.Fusion.requiredCount then
			order += 1
			local fee = RetentionConfig.Fusion.feeByRarity[fish.rarity] or 50
			local tier = RarityConfig.Tiers[fish.rarity] or RarityConfig.Tiers.Common
			local canAfford = money >= fee

			local row = ChunkyUI.createPanel({
				name = "Fuse_" .. fish.id,
				size = UDim2.new(1, -6, 0, 68),
				position = UDim2.new(0, 0, 0, 0),
				bgColor = Palette.Colors.DarkCardBg,
				parent = listScroll,
				zIndex = 27,
			})
			row.LayoutOrder = order

			ChunkyUI.createLabel({
				name = "Title",
				text = string.format("%s (x%d)", fish.displayName, n),
				size = UDim2.new(1, -132, 0, 26),
				position = UDim2.new(0, 12, 0, 8),
				textColor = Color3.fromRGB(255, 255, 255),
				textSize = 16,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
				stroke = true,
			})

			ChunkyUI.createLabel({
				name = "Sub",
				text = string.format("%s • 3 Fish + %s", tier.displayName, Format.money(fee)),
				size = UDim2.new(1, -132, 0, 22),
				position = UDim2.new(0, 12, 0, 36),
				textColor = tier.color,
				textSize = 13,
				xAlign = Enum.TextXAlignment.Left,
				parent = row,
				zIndex = 28,
			})

			ChunkyUI.createGlossyButton({
				name = "SelectBtn",
				text = "FUSE",
				size = UDim2.fromOffset(108, 46),
				position = UDim2.new(1, -8, 0.5, 0),
				anchorPoint = Vector2.new(1, 0.5),
				color = if canAfford then Color3.fromRGB(168, 72, 248) else Color3.fromRGB(72, 80, 96),
				textSize = 15,
				parent = row,
				zIndex = 28,
				onClick = function()
					showConfirm(fish.id)
				end,
			})
		end
	end

	emptyHint.Visible = (order == 0)
end

function FusionController.toggle(forceVisible: boolean?)
	if forceVisible == false then
		if UIState.isMenuOpen("Fusion") then
			UIState.closeMenu()
		end
	else
		UIState.openMenu("Fusion")
	end
end

function FusionController.isOpen(): boolean
	return UIState.isMenuOpen("Fusion")
end

local function wireFusionPrompt(prompt: ProximityPrompt)
	if prompt.Name ~= "FusionPrompt" or prompt:GetAttribute("_FusionWired") then
		return
	end
	prompt:SetAttribute("_FusionWired", true)
	prompt.Triggered:Connect(function()
		UIState.openMenu("Fusion")
	end)
end

function FusionController.mount(menusGui: ScreenGui)
	panelHandle = SidePanel.create({
		menuId = "Fusion",
		title = "Fish Fusion",
		icon = "⚡",
		headerColor = Palette.Colors.HeaderPurple,
		parent = menusGui,
		layout = "Center",
		widthScale = 0.54,
		maxWidth = 540,
	})

	-- Polished "How Fusion Works" Explainer Banner Card
	local infoCard = ChunkyUI.createPanel({
		name = "FusionInfoBanner",
		size = UDim2.new(1, -4, 0, 48),
		position = UDim2.new(0, 2, 0, 0),
		bgColor = Color3.fromRGB(38, 28, 56),
		parent = panelHandle.body,
		zIndex = 27,
	})
	ChunkyUI.addStroke(infoCard, 2.0, Color3.fromRGB(168, 102, 248))

	ChunkyUI.createLabel({
		name = "Subtitle",
		text = "⚗ Combine 3 identical fish → 1 stronger fish!\n≥70% avg weight floor  •  Keeps best mutations  •  18% chance to add or stack up to 2!",
		size = UDim2.new(1, -14, 1, -4),
		position = UDim2.new(0, 7, 0, 2),
		textColor = Color3.fromRGB(234, 224, 255),
		textSize = 12,
		parent = infoCard,
		zIndex = 28,
		stroke = true,
	})

	listScroll = Instance.new("ScrollingFrame")
	listScroll.Size = UDim2.new(1, 0, 1, -56)
	listScroll.Position = UDim2.new(0, 0, 0, 54)
	listScroll.BackgroundTransparency = 1
	listScroll.BorderSizePixel = 0
	listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	listScroll.ZIndex = 26
	listScroll.Parent = panelHandle.body
	ChunkyUI.styleScrollFrame(listScroll)

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Parent = listScroll

	emptyHint = ChunkyUI.createLabel({
		name = "EmptyHint",
		text = "Catch at least 3 of the same fish in your Bag to fuse them here!",
		size = UDim2.new(1, -24, 0, 72),
		position = UDim2.fromScale(0.5, 0.45),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Palette.Colors.DarkMutedText,
		textSize = 15,
		parent = panelHandle.body,
		zIndex = 27,
	})

	confirmOverlay = ChunkyUI.createPanel({
		name = "ConfirmOverlay",
		size = UDim2.new(1, -8, 0, 260),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = panelHandle.body,
		zIndex = 32,
	})
	confirmOverlay.Visible = false

	confirmTitle = ChunkyUI.createLabel({
		name = "ConfirmTitle",
		text = "FUSE 3x FISH?",
		size = UDim2.new(1, -16, 0, 32),
		position = UDim2.new(0, 8, 0, 12),
		textColor = Color3.fromRGB(202, 134, 255),
		textSize = 20,
		font = Palette.Fonts.Banner,
		parent = confirmOverlay,
		zIndex = 33,
		stroke = true,
	})

	confirmWarning = ChunkyUI.createLabel({
		name = "ConfirmWarning",
		text = "",
		size = UDim2.new(1, -20, 0, 134),
		position = UDim2.new(0, 10, 0, 48),
		textColor = Color3.fromRGB(238, 242, 252),
		textSize = 14,
		parent = confirmOverlay,
		zIndex = 33,
	})

	ChunkyUI.createGlossyButton({
		name = "CancelBtn",
		text = "BACK",
		size = UDim2.fromOffset(104, 48),
		position = UDim2.new(0, 12, 1, -12),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.PanelDark,
		textSize = 16,
		parent = confirmOverlay,
		zIndex = 33,
		onClick = function()
			confirmOverlay.Visible = false
			selectedFishId = nil
		end,
	})

	confirmBtn = ChunkyUI.createGlossyButton({
		name = "ConfirmFuseBtn",
		text = "CONFIRM",
		size = UDim2.new(1, -134, 0, 48),
		position = UDim2.new(1, -12, 1, -12),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = confirmOverlay,
		zIndex = 33,
		onClick = function()
			if selectedFishId then
				Net.get("FuseFish"):FireServer(selectedFishId)
				confirmOverlay.Visible = false
				selectedFishId = nil
			end
		end,
	})

	UIState.onChanged(function(snap)
		if snap.activeMenu == "Fusion" then
			confirmOverlay.Visible = false
			rebuildList(State.get())
		end
	end)

	Net.get("FusionResult").OnClientEvent:Connect(function(res)
		if type(res) ~= "table" then
			return
		end
		EffectsController.playSound(if res.rolledNewMutation then "FusionMutated" else "FusionNormal")
		if res.rolledNewMutation then
			EffectsController.triggerShake(0.35, 0.25)
		end
		CatchPopupController.show({
			source = "Fusion",
			displayName = res.displayName,
			rarity = res.rarity,
			mutation = res.mutation,
			mutations = res.mutations,
			weight = res.weight,
			value = res.value,
			rolledNewMutation = res.rolledNewMutation,
		})
		ToastQueue.push({
			text = string.format("⚡ Fused %s (%s • %s)", tostring(res.displayName), Format.weight(res.weight or 1), Format.money(res.value or 1)),
			color = Color3.fromRGB(152, 66, 232),
			duration = 2.8,
			priority = "High",
		})
		if UIState.isMenuOpen("Fusion") then
			rebuildList(State.get())
		end
	end)

	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			wireFusionPrompt(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			wireFusionPrompt(d)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.4)
			if UIState.isMenuOpen("Fusion") then
				local char = Players.LocalPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local station = workspace:FindFirstChild("FusionStation", true)
				local ref: BasePart? = nil
				if station then
					if station:IsA("BasePart") then
						ref = station
					elseif station:IsA("Model") then
						ref = station.PrimaryPart or station:FindFirstChildWhichIsA("BasePart", true)
					end
				end
				if hrp and ref and (hrp.Position - ref.Position).Magnitude > (RetentionConfig.Fusion.stationRange + 4) then
					UIState.closeMenu()
				end
			end
		end
	end)

	State.onChanged(function(st)
		if UIState.isMenuOpen("Fusion") then
			rebuildList(st)
		end
	end)
end

-- Compatibility no-op (mounted into shared MenusGui by HudController)
function FusionController.Init() end

return FusionController
