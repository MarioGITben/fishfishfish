--!strict

-- 2D Bouncing UI Tutorial Arrow Overlay (DisplayOrder = 30):
-- Points cleanly at HUD tabs, Shop category tabs, Bag/Buy buttons, or Index/Mission CLAIM buttons
-- whenever the tutorial or a claimable reward needs the player's attention!
-- • Strictly at most ONE UI arrow visible at a time
-- • Non-interactive (never blocks clicks/taps)
-- • Tracks live AbsolutePosition/AbsoluteSize so it stays glued across PC & Mobile viewports

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.ChunkyUI)

export type Side = "Left" | "Right" | "Top" | "Bottom"

type TargetEntry = {
	gui: GuiObject,
	side: Side,
	hintText: string?,
}

local UiArrowTutorial = {}

local arrowGui: ScreenGui? = nil
local arrowContainer: Frame? = nil
local arrowGlyph: TextLabel? = nil
local hintPill: TextLabel? = nil
local targets: { [string]: TargetEntry } = {}
local activeKey: string? = nil
local activeOverrideHint: string? = nil
local renderConn: RBXScriptConnection? = nil

local function isEffectivelyVisible(obj: GuiObject): boolean
	if not obj.Parent or not obj.Visible then
		return false
	end
	local cur: Instance? = obj.Parent
	while cur do
		if cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		elseif cur:IsA("ScreenGui") then
			if not cur.Enabled then
				return false
			end
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function ensureGui()
	if arrowGui and arrowGui.Parent then
		return
	end
	local lp = Players.LocalPlayer
	local pg = lp and lp:FindFirstChild("PlayerGui")
	if not pg then
		return
	end

	local sg = Instance.new("ScreenGui")
	sg.Name = "HarborUiArrowGui"
	sg.ResetOnSpawn = false
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	sg.DisplayOrder = 31
	sg.IgnoreGuiInset = false
	sg.Parent = pg
	arrowGui = sg

	local holder = Instance.new("Frame")
	holder.Name = "UiTutorialArrow"
	holder.Size = UDim2.fromOffset(118, 40)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.ZIndex = 35
	holder.Parent = sg
	arrowContainer = holder

	local glyph = ChunkyUI.createLabel({
		name = "ArrowGlyph",
		text = "◀",
		size = UDim2.fromOffset(36, 36),
		position = UDim2.new(0, 0, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Palette.Colors.Highlight,
		textSize = 32,
		font = Palette.Fonts.Banner,
		parent = holder,
		zIndex = 36,
		stroke = true,
	})
	arrowGlyph = glyph

	local pill = ChunkyUI.createLabel({
		name = "HintPill",
		text = "TAP!",
		size = UDim2.fromOffset(76, 26),
		position = UDim2.new(0, 34, 0.5, 0),
		anchorPoint = Vector2.new(0, 0.5),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 13,
		parent = holder,
		zIndex = 36,
		stroke = true,
	})
	pill.BackgroundTransparency = 0
	pill.BackgroundColor3 = Palette.Colors.HeaderGold
	ChunkyUI.applyPixelChrome(pill, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.Colors.HeaderGold,
		borderColor = Palette.Colors.OutlineDark,
		topInnerHighlight = true,
	})
	hintPill = pill
end

local function updateRenderLoop()
	if not activeKey then
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		if arrowContainer then
			arrowContainer.Visible = false
		end
		return
	end

	ensureGui()
	if renderConn then
		return
	end

	renderConn = RunService.RenderStepped:Connect(function()
		if not arrowContainer or not arrowGlyph or not hintPill then
			return
		end
		local lp = Players.LocalPlayer
		if lp and lp:GetAttribute("_HudHidden") == true then
			arrowContainer.Visible = false
			return
		end
		local entry = if activeKey then targets[activeKey] else nil
		if not entry or not isEffectivelyVisible(entry.gui) then
			arrowContainer.Visible = false
			return
		end

		local absPos = entry.gui.AbsolutePosition
		local absSize = entry.gui.AbsoluteSize
		if absSize.X <= 1 or absSize.Y <= 1 then
			arrowContainer.Visible = false
			return
		end

		local bounce = math.sin(os.clock() * 6.0) * 6.5
		local side = entry.side
		local label = activeOverrideHint or entry.hintText or "HERE!"
		hintPill.Text = label

		if side == "Right" then
			-- Arrow sits to the right of the target, pointing LEFT (◀) at it!
			arrowGlyph.Text = "◀"
			arrowGlyph.Position = UDim2.new(0, 0, 0.5, 0)
			hintPill.Position = UDim2.new(0, 34, 0.5, 0)
			arrowContainer.AnchorPoint = Vector2.new(0, 0.5)
			arrowContainer.Position = UDim2.fromOffset(absPos.X + absSize.X + 8 + bounce, absPos.Y + absSize.Y * 0.5)
		elseif side == "Left" then
			-- Arrow sits to the left of the target, pointing RIGHT (▶) at it!
			arrowGlyph.Text = "▶"
			arrowGlyph.Position = UDim2.new(1, -36, 0.5, 0)
			hintPill.Position = UDim2.new(0, 0, 0.5, 0)
			arrowContainer.AnchorPoint = Vector2.new(1, 0.5)
			arrowContainer.Position = UDim2.fromOffset(absPos.X - 8 - bounce, absPos.Y + absSize.Y * 0.5)
		elseif side == "Top" then
			-- Arrow sits above the target, pointing DOWN (▼) at it!
			arrowGlyph.Text = "▼"
			arrowGlyph.Position = UDim2.new(0.5, -18, 1, -28)
			hintPill.Position = UDim2.new(0.5, -38, 0, -4)
			arrowContainer.AnchorPoint = Vector2.new(0.5, 1)
			arrowContainer.Position = UDim2.fromOffset(absPos.X + absSize.X * 0.5, absPos.Y - 6 - bounce)
		else
			-- Bottom: arrow sits below, pointing UP (▲)
			arrowGlyph.Text = "▲"
			arrowGlyph.Position = UDim2.new(0.5, -18, 0, -2)
			hintPill.Position = UDim2.new(0.5, -38, 0, 22)
			arrowContainer.AnchorPoint = Vector2.new(0.5, 0)
			arrowContainer.Position = UDim2.fromOffset(absPos.X + absSize.X * 0.5, absPos.Y + absSize.Y + 6 + bounce)
		end

		arrowContainer.Visible = true
	end)
end

function UiArrowTutorial.registerTarget(key: string, gui: GuiObject, side: Side?, hintText: string?)
	targets[key] = {
		gui = gui,
		side = side or "Right",
		hintText = hintText,
	}
end

function UiArrowTutorial.unregisterTarget(key: string)
	targets[key] = nil
	if activeKey == key then
		activeKey = nil
		updateRenderLoop()
	end
end

function UiArrowTutorial.pointAt(key: string?, hintText: string?)
	activeKey = key
	activeOverrideHint = hintText
	updateRenderLoop()
end

function UiArrowTutorial.getActiveKey(): string?
	return activeKey
end

function UiArrowTutorial.Init()
	ensureGui()
end

return UiArrowTutorial
