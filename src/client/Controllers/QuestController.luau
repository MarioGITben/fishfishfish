--!strict

-- Guided first-3-minutes Quest Banner + Glowing 3D Arrow (doc Part 1 §1):
-- Supports "Plot:<PartName>" targets resolved inside the player's own harbor plot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.Quest)
local Palette = require(Shared.Config.Palette)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)

local localPlayer = Players.LocalPlayer

local QuestController = {}

local bannerFrame: Frame
local promptLabel: TextLabel
local guideBeam: Beam? = nil
local playerAttachment: Attachment? = nil
local targetAttachment: Attachment? = nil

local function clearArrow()
	if guideBeam then
		guideBeam:Destroy()
		guideBeam = nil
	end
	if playerAttachment then
		playerAttachment:Destroy()
		playerAttachment = nil
	end
	if targetAttachment then
		targetAttachment:Destroy()
		targetAttachment = nil
	end
end

local function findTargetPart(targetName: string): BasePart?
	if string.sub(targetName, 1, 5) == "Plot:" then
		local partName = string.sub(targetName, 6)
		local ownPlot = State.getOwnPlotModel()
		if ownPlot then
			local found = ownPlot:FindFirstChild(partName, true)
			if found then
				if found:IsA("BasePart") then
					return found
				elseif found:IsA("Model") then
					return found.PrimaryPart or found:FindFirstChildWhichIsA("BasePart", true)
				end
			end
		end
		-- Fallback to hub ShallowDockWater if player has no plot (server full)
		if partName == "PlotWater" then
			local fallback = workspace:FindFirstChild("ShallowDockWater", true)
			if fallback and fallback:IsA("BasePart") then
				return fallback
			end
		end
		return nil
	end

	local found = workspace:FindFirstChild(targetName, true)
	if found then
		if found:IsA("BasePart") then
			return found
		elseif found:IsA("Model") then
			return found.PrimaryPart or found:FindFirstChildWhichIsA("BasePart", true)
		end
	end
	return nil
end

local function updateArrow(targetName: string?)
	clearArrow()
	if not targetName then
		return
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local targetPart = findTargetPart(targetName)
	if not hrp or not targetPart then
		return
	end

	local att0 = Instance.new("Attachment")
	att0.Name = "QuestArrowStart"
	att0.Position = Vector3.new(0, 0.5, 0)
	att0.Parent = hrp
	playerAttachment = att0

	local att1 = Instance.new("Attachment")
	att1.Name = "QuestArrowEnd"
	att1.Position = Vector3.new(0, 2.5, 0)
	att1.Parent = targetPart
	targetAttachment = att1

	local beam = Instance.new("Beam")
	beam.Name = "QuestGuideArrow"
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Color = ColorSequence.new(Palette.Colors.Highlight, Color3.fromRGB(255, 248, 172))
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Width0 = 0.75
	beam.Width1 = 1.65
	beam.FaceCamera = true
	beam.Texture = "rbxassetid://446111271"
	beam.TextureSpeed = 2.2
	beam.TextureLength = 3.5
	beam.Transparency = NumberSequence.new(0.1)
	beam.Parent = hrp
	guideBeam = beam
end

local function refreshQuest(state: any)
	if not bannerFrame then
		return
	end
	local stepIndex = tonumber(state.questStep) or 1
	local step = QuestConfig.Steps[stepIndex]
	if not step then
		bannerFrame.Visible = false
		clearArrow()
		return
	end

	bannerFrame.Visible = true
	local progress = math.min(step.target, tonumber(state.questProgress) or 0)
	if step.target > 1 then
		promptLabel.Text = string.format("★ %s  (%d/%d)", step.prompt, progress, step.target)
	else
		promptLabel.Text = "★ " .. step.prompt
	end

	updateArrow(step.arrowTarget)
end

function QuestController.mount(parentGui: ScreenGui)
	bannerFrame = ChunkyUI.createPanel({
		name = "QuestBanner",
		size = UDim2.fromOffset(390, 40),
		position = UDim2.new(0.5, 0, 0, 96),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.Highlight,
		parent = parentGui,
		zIndex = 8,
	})

	promptLabel = ChunkyUI.createLabel({
		name = "Prompt",
		text = "★ Walk to your pier and catch 3 fish! (0/3)",
		size = UDim2.new(1, -18, 1, 0),
		position = UDim2.new(0, 9, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 17,
		parent = bannerFrame,
		zIndex = 9,
		stroke = true,
	})

	State.onChanged(refreshQuest)
	State.onPlotAssigned(function()
		task.defer(refreshQuest, State.get())
	end)

	localPlayer.CharacterAdded:Connect(function()
		task.wait(0.6)
		refreshQuest(State.get())
	end)
end

return QuestController
