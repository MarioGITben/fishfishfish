--!strict

-- World-First Glowing 3D Guide Beam Controller (design.md §2, §8 & User Locked-In Decision):
-- • Guides starter players through the 4 onboarding steps using a quiet 3D beam (no permanent top banner!)
-- • Powers "Where's the Shop?" — shows a glowing 3D path/arrow to the physical Harbor Shop and auto-clears on arrival (NEVER teleports!)
-- • Powers "Find My Plot" — shows a subtle guide beam to your assigned Harbor Plot!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.Quest)
local Palette = require(Shared.Config.Palette)

local State = require(script.Parent.Parent.State)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local localPlayer = Players.LocalPlayer

local QuestController = {}

local guideBeam: Beam? = nil
local playerAttachment: Attachment? = nil
local targetAttachment: Attachment? = nil
local manualGuideTarget: string? = nil
local lastAnnouncedStep = 0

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

local function updateArrow(targetName: string?, beamColor: Color3?)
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
	att0.Name = "GuideArrowStart"
	att0.Position = Vector3.new(0, 0.5, 0)
	att0.Parent = hrp
	playerAttachment = att0

	local att1 = Instance.new("Attachment")
	att1.Name = "GuideArrowEnd"
	att1.Position = Vector3.new(0, 2.5, 0)
	att1.Parent = targetPart
	targetAttachment = att1

	local c = beamColor or Palette.Colors.Highlight
	local beam = Instance.new("Beam")
	beam.Name = "HarborGuideArrow"
	beam.Attachment0 = att0
	beam.Attachment1 = att1
	beam.Color = ColorSequence.new(c, Color3.fromRGB(255, 255, 224))
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Width0 = 0.7
	beam.Width1 = 1.6
	beam.FaceCamera = true
	beam.Texture = "rbxassetid://446111271"
	beam.TextureSpeed = 2.4
	beam.TextureLength = 3.5
	beam.Transparency = NumberSequence.new(0.1)
	beam.Parent = hrp
	guideBeam = beam
end

local function refreshGuide(state: any)
	if manualGuideTarget then
		local col = if manualGuideTarget == "ShopStall" then Palette.Colors.Success else Palette.Colors.Water
		updateArrow(manualGuideTarget, col)
		return
	end

	local stepIndex = tonumber(state.questStep) or 1
	local step = QuestConfig.Steps[stepIndex]
	if not step then
		clearArrow()
		return
	end

	-- Announce new starter quest step quietly ONCE via ToastQueue (no permanent banner clutter!)
	if stepIndex ~= lastAnnouncedStep then
		lastAnnouncedStep = stepIndex
		ToastQueue.push({
			text = "★ " .. step.prompt,
			color = Palette.Colors.Highlight,
			duration = 2.8,
			mergeKey = "QuestStep_" .. tostring(stepIndex),
		})
	end

	updateArrow(step.arrowTarget, Palette.Colors.Highlight)
end

-- "Where's the Shop?" — strictly shows a glowing path/arrow to the physical Harbor Shop (NO teleport!)
function QuestController.showShopGuide()
	manualGuideTarget = "ShopStall"
	updateArrow("ShopStall", Palette.Colors.Success)
	ToastQueue.push({
		text = "🧭 Follow the green arrow to the Harbor Shop!",
		color = Palette.Colors.Success,
		duration = 2.6,
		mergeKey = "ShopGuide",
	})
end

function QuestController.showPlotGuide()
	manualGuideTarget = "Plot:MarketCounter"
	updateArrow("Plot:MarketCounter", Palette.Colors.Water)
	ToastQueue.push({
		text = "🧭 Follow the blue arrow to your Harbor Plot!",
		color = Palette.Colors.Water,
		duration = 2.4,
		mergeKey = "PlotGuide",
	})
end

function QuestController.clearManualGuide()
	if manualGuideTarget then
		manualGuideTarget = nil
		refreshGuide(State.get())
	end
end

function QuestController.mount(_parentGui: ScreenGui?)
	State.onChanged(refreshGuide)
	State.onPlotAssigned(function()
		task.defer(refreshGuide, State.get())
	end)

	localPlayer.CharacterAdded:Connect(function()
		task.wait(0.6)
		refreshGuide(State.get())
	end)

	-- Auto-clear "Where's the Shop?" / "Find My Plot" arrow once player walks to destination!
	task.spawn(function()
		while true do
			task.wait(0.5)
			if manualGuideTarget then
				local char = localPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local tgt = findTargetPart(manualGuideTarget)
				if hrp and tgt and (hrp.Position - tgt.Position).Magnitude <= 18 then
					manualGuideTarget = nil
					refreshGuide(State.get())
				end
			end
		end
	end)
end

return QuestController
