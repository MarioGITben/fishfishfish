--!strict

-- Custom Chunky Brick ProximityPrompts (design.md §6 & §12):
-- Layer DisplayOrder = 15 (DeviceSafeInsets).
-- • Replaces default Roblox dark prompt boxes with our chunky icon + verb pill
-- • Enforces strictly ONE prompt visible at a time with short range (<= 12 studs)
-- • Shows [E] hint on PC, touch-friendly >= 52px button on phones/tablets

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local UIState = require(script.Parent.Parent.UI.UIState)

local CustomPromptController = {}

local promptGui: ScreenGui
local activeBillboard: BillboardGui? = nil
local activePrompt: ProximityPrompt? = nil

local PROMPT_META: { [string]: { icon: string, verb: string, color: Color3 } } = {
	OpenShopPrompt = { icon = "🛒", verb = "SHOP", color = Palette.Colors.Success },
	FusionPrompt = { icon = "⚡", verb = "FUSE FISH", color = Color3.fromRGB(152, 66, 232) },
	CollectBucketPrompt = { icon = "🪣", verb = "COLLECT", color = Palette.Colors.Water },
	StockMarketPrompt = { icon = "🐟", verb = "STOCK", color = Palette.Colors.Success },
	CollectCashPrompt = { icon = "💵", verb = "CASHOUT", color = Palette.Colors.Highlight },
	IslandSellPrompt = { icon = "💰", verb = "SELL 70%", color = Palette.Colors.Highlight },
	TreasureChestPrompt = { icon = "💎", verb = "OPEN CHEST", color = Palette.Colors.Highlight },
	ReturnBoatPrompt = { icon = "🏠", verb = "RETURN HOME", color = Palette.Colors.Water },
}

local function convertPrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_ChunkyPromptStyled") then
		return
	end
	prompt:SetAttribute("_ChunkyPromptStyled", true)
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.RequiresLineOfSight = false
	if prompt.MaxActivationDistance > 12 then
		prompt.MaxActivationDistance = 12
	end
end

local function clearActivePrompt()
	if activeBillboard then
		activeBillboard:Destroy()
		activeBillboard = nil
	end
	activePrompt = nil
end

local function showCustomPrompt(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	clearActivePrompt()

	-- Hide world prompts when a menu or cutscene is open
	if UIState.get().hudDimmed then
		return
	end

	local adornee = prompt.Parent
	if not adornee then
		return
	end

	activePrompt = prompt
	local meta = PROMPT_META[prompt.Name] or {
		icon = "★",
		verb = string.upper(if prompt.ActionText ~= "" then prompt.ActionText else "INTERACT"),
		color = Palette.Colors.Water,
	}

	local isTouch = (inputType == Enum.ProximityPromptInputType.Touch) or UserInputService.TouchEnabled
	local keyBadge = if inputType == Enum.ProximityPromptInputType.Gamepad then "[X]" elseif isTouch then "TAP" else "[E]"

	local bb = Instance.new("BillboardGui")
	bb.Name = "ChunkyPromptBill"
	bb.Adornee = adornee
	bb.Size = UDim2.fromOffset(164, 52)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 22
	bb.Active = true
	bb.Parent = promptGui

	local btn = ChunkyUI.createGlossyButton({
		name = "PromptBtn",
		text = string.format("%s %s %s", keyBadge, meta.icon, meta.verb),
		size = UDim2.fromScale(1, 1),
		color = meta.color,
		textSize = 15,
		parent = bb,
		zIndex = 16,
		onClick = function()
			prompt:InputHoldBegin()
			task.defer(function()
				prompt:InputHoldEnd()
			end)
		end,
	})

	local scale = Instance.new("UIScale")
	scale.Scale = 0.72
	scale.Parent = btn
	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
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
	promptGui.DisplayOrder = 15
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
end

return CustomPromptController
