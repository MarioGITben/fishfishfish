--!strict

-- Unified Toast Queue (design.md §6 & §12):
-- Layer DisplayOrder = 20 (DeviceSafeInsets).
-- • Strictly ONE toast visible at a time (2.2s - 2.8s each)
-- • Auto-merges repeat events by mergeKey ("Collected 5 fish" instead of 5 separate toasts)
-- • High-priority events (Rare+ catches, Mutations, Achievements) interrupt low-priority toasts cleanly

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Palette = require(Shared.Config.Palette)

local ChunkyUI = require(script.Parent.ChunkyUI)

export type ToastItem = {
	text: string,
	color: Color3?,
	duration: number?,
	mergeKey: string?,
	count: number?,
	formatMerged: ((number) -> string)?,
	priority: ("Normal" | "High")?,
}

local ToastQueue = {}

local toastGui: ScreenGui
local toastPanel: Frame
local toastLabel: TextLabel
local toastStroke: UIStroke?

local queue: { ToastItem } = {}
local currentToast: ToastItem? = nil
local displayToken = 0
local isRunning = false

-- Pure testable buffer enqueue with repeat-merging & High priority front-insertion
function ToastQueue.enqueueToBuffer(
	buffer: { ToastItem },
	active: ToastItem?,
	item: ToastItem
): ("MergedActive" | "MergedQueued" | "Interrupt" | "Queued")
	local addCount = item.count or 1
	local isHigh = item.priority == "High"

	-- 1. Merge into currently active toast if mergeKey matches
	if active and item.mergeKey and active.mergeKey == item.mergeKey then
		local total = (active.count or 1) + addCount
		active.count = total
		if item.formatMerged then
			active.text = item.formatMerged(total)
		elseif active.formatMerged then
			active.text = active.formatMerged(total)
		else
			active.text = item.text
		end
		return "MergedActive"
	end

	-- 2. Merge into an already queued item with same mergeKey
	if item.mergeKey then
		for _, q in ipairs(buffer) do
			if q.mergeKey == item.mergeKey then
				local total = (q.count or 1) + addCount
				q.count = total
				if item.formatMerged then
					q.text = item.formatMerged(total)
				elseif q.formatMerged then
					q.text = q.formatMerged(total)
				else
					q.text = item.text
				end
				return "MergedQueued"
			end
		end
	end

	-- 3. High priority interrupts normal active toast immediately
	if isHigh and active and active.priority ~= "High" then
		table.insert(buffer, 1, item)
		return "Interrupt"
	end

	if isHigh then
		table.insert(buffer, 1, item)
	else
		-- Cap queue to prevent unbounded backlog on bursty events
		if #buffer >= 6 then
			table.remove(buffer, 1)
		end
		table.insert(buffer, item)
	end
	return "Queued"
end

local function hideToastImmediate()
	if toastPanel then
		toastPanel.Visible = false
	end
end

local function pumpQueue()
	if isRunning then
		return
	end
	isRunning = true

	task.spawn(function()
		while #queue > 0 do
			local nextItem = table.remove(queue, 1)
			if not nextItem then
				break
			end
			currentToast = nextItem
			displayToken += 1
			local myToken = displayToken

			if toastPanel and toastLabel then
				toastPanel.BackgroundColor3 = nextItem.color or Palette.Colors.PanelDark
				toastLabel.Text = nextItem.text
				toastPanel.Position = UDim2.new(1, 20, 0, 62)
				toastPanel.Visible = true
				TweenService:Create(toastPanel, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Position = UDim2.new(1, -12, 0, 62),
				}):Play()
			end

			local dur = nextItem.duration or 2.4
			local startT = os.clock()
			while (os.clock() - startT) < dur do
				if displayToken ~= myToken then
					break -- interrupted by High priority toast
				end
				-- Live text refresh if merged into active toast
				if toastLabel and currentToast then
					toastLabel.Text = currentToast.text
				end
				task.wait(0.08)
			end

			if displayToken == myToken and toastPanel then
				local outTween = TweenService:Create(toastPanel, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Position = UDim2.new(1, 320, 0, 62),
				})
				outTween:Play()
				task.wait(0.2)
			end

			currentToast = nil
		end

		hideToastImmediate()
		isRunning = false
	end)
end

function ToastQueue.push(item: ToastItem)
	local result = ToastQueue.enqueueToBuffer(queue, currentToast, item)
	if result == "MergedActive" then
		if toastLabel and currentToast then
			toastLabel.Text = currentToast.text
		end
		return
	elseif result == "Interrupt" then
		displayToken += 1 -- break current active wait loop so High priority shows right away
	end
	pumpQueue()
end

function ToastQueue.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	toastGui = Instance.new("ScreenGui")
	toastGui.Name = "HarborToastGui"
	toastGui.ResetOnSpawn = false
	toastGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	toastGui.DisplayOrder = 20
	toastGui.Parent = playerGui

	toastPanel = ChunkyUI.createPanel({
		name = "ToastCard",
		size = UDim2.fromOffset(296, 48),
		position = UDim2.new(1, -12, 0, 62),
		anchorPoint = Vector2.new(1, 0),
		bgColor = Palette.Colors.PanelDark,
		parent = toastGui,
		zIndex = 20,
	})
	toastPanel.Visible = false

	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(310, 56)
	constraint.MinSize = Vector2.new(210, 44)
	constraint.Parent = toastPanel

	toastLabel = ChunkyUI.createLabel({
		name = "ToastText",
		text = "",
		size = UDim2.new(1, -20, 1, -6),
		position = UDim2.new(0, 10, 0, 3),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 15,
		xAlign = Enum.TextXAlignment.Left,
		parent = toastPanel,
		zIndex = 21,
		stroke = true,
	})
	toastLabel.TextWrapped = true
end

return ToastQueue
