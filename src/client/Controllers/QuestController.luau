--!strict

-- Player-Attached 3D Tutorial & Guide Arrow Controller:
-- • Attaches a crisp chunky 3D Arrow directly to the player (floating smoothly in front of your character
--   pointing straight toward the next tutorial target or physical Harbor Shop, pulsing forward/back so you
--   always know exactly which direction to walk!)
-- • Also hovers a gentle bouncing 3D downward arrow right over the destination so it's unmistakable on arrival!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local QuestConfig = require(Shared.Config.Quest)
local Palette = require(Shared.Config.Palette)

local State = require(script.Parent.Parent.State)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local localPlayer = Players.LocalPlayer

local QuestController = {}

local arrowFolder: Folder? = nil
local targetArrowModel: Model? = nil
local playerFollowArrow: Model? = nil
local targetPartRef: BasePart? = nil
local manualGuideTarget: string? = nil
local lastAnnouncedStep = 0
local bounceConn: RBXScriptConnection? = nil

local function makeArrowPart(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- Chunky downward-pointing 3D arrow hovering over the destination
local function buildTargetDownArrow(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "BouncingGuideArrow"

	local shaft = makeArrowPart(m, "Shaft", Vector3.new(0.95, 2.5, 0.95), color)
	shaft.CFrame = CFrame.new(0, 1.9, 0)
	m.PrimaryPart = shaft

	local h1 = makeArrowPart(m, "HeadTop", Vector3.new(2.7, 0.75, 1.1), color)
	h1.CFrame = CFrame.new(0, 0.35, 0)
	local h2 = makeArrowPart(m, "HeadMid", Vector3.new(1.8, 0.7, 1.05), color)
	h2.CFrame = CFrame.new(0, -0.35, 0)
	local h3 = makeArrowPart(m, "HeadTip", Vector3.new(0.85, 0.65, 0.95), Color3.fromRGB(255, 255, 224))
	h3.CFrame = CFrame.new(0, -1.0, 0)

	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Brightness = 1.8
	pl.Range = 14
	pl.Parent = shaft

	return m
end

-- Chunky horizontal 3D arrow attached to the player pointing forward (-Z) directly toward the target!
local function buildPlayerFollowArrow(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "PlayerFollowArrow"

	local shaft = makeArrowPart(m, "Shaft", Vector3.new(0.55, 0.35, 1.75), color)
	shaft.CFrame = CFrame.new(0, 0, 0.45)
	m.PrimaryPart = shaft

	-- Stepped forward-pointing arrowhead along -Z
	local h1 = makeArrowPart(m, "HeadBack", Vector3.new(1.65, 0.38, 0.55), color)
	h1.CFrame = CFrame.new(0, 0, -0.55)
	local h2 = makeArrowPart(m, "HeadMid", Vector3.new(1.05, 0.38, 0.5), color)
	h2.CFrame = CFrame.new(0, 0, -1.0)
	local h3 = makeArrowPart(m, "HeadTip", Vector3.new(0.5, 0.38, 0.45), Color3.fromRGB(255, 255, 224))
	h3.CFrame = CFrame.new(0, 0, -1.42)

	return m
end

local function clearArrow()
	if bounceConn then
		bounceConn:Disconnect()
		bounceConn = nil
	end
	if targetArrowModel then
		targetArrowModel:Destroy()
		targetArrowModel = nil
	end
	if playerFollowArrow then
		playerFollowArrow:Destroy()
		playerFollowArrow = nil
	end
	targetPartRef = nil
end

local function findTargetPart(targetName: string): BasePart?
	if string.sub(targetName, 1, 5) == "Plot:" then
		local partName = string.sub(targetName, 6)
		local ownPlot = State.getOwnPlotModel()
		if partName == "BagMerchant" then
			local ownId = State.getPlotId()
			local visRoot = workspace:FindFirstChild("ClientPlotVisuals")
			local plotVis = if visRoot and ownId > 0 then visRoot:FindFirstChild("PlotVisual_" .. tostring(ownId)) else nil
			local bm = if plotVis then plotVis:FindFirstChild("BagMerchantNpc") else nil
			if bm then
				local pp = bm:FindFirstChild("MerchantPromptAnchor", true) or bm:FindFirstChildWhichIsA("BasePart", true)
				if pp and pp:IsA("BasePart") then
					return pp
				end
			end
		end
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
			if ownPlot then
				local pier = ownPlot:FindFirstChild("PierDeck", true) or ownPlot:FindFirstChild("Pier", true)
				if pier and pier:IsA("BasePart") then
					return pier
				elseif pier and pier:IsA("Model") then
					return pier.PrimaryPart or pier:FindFirstChildWhichIsA("BasePart", true)
				end
			end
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

local function setArrowTarget(targetName: string?, color: Color3?)
	clearArrow()
	if not targetName then
		return
	end

	local targetPart = findTargetPart(targetName)
	if not targetPart then
		return
	end
	if not arrowFolder or not arrowFolder.Parent then
		arrowFolder = Instance.new("Folder")
		arrowFolder.Name = "ClientGuideArrows"
		arrowFolder.Parent = workspace
	end

	local col = color or Palette.Colors.Highlight
	targetPartRef = targetPart

	local tArrow = buildTargetDownArrow(col)
	tArrow.Parent = arrowFolder
	targetArrowModel = tArrow

	local pArrow = buildPlayerFollowArrow(col)
	pArrow.Parent = arrowFolder
	playerFollowArrow = pArrow

	local hoverHeight = math.max(8.5, targetPart.Size.Y * 0.5 + 7.0)
	if targetName == "ShopStall" then
		hoverHeight = 17.5
	end

	bounceConn = RunService.RenderStepped:Connect(function()
		if not targetPartRef or not targetPartRef.Parent or not targetArrowModel then
			clearArrow()
			return
		end
		if localPlayer:GetAttribute("_HudHidden") == true then
			if targetArrowModel.Parent ~= nil then
				targetArrowModel.Parent = nil
			end
			if playerFollowArrow and playerFollowArrow.Parent ~= nil then
				playerFollowArrow.Parent = nil
			end
			return
		elseif targetArrowModel.Parent == nil and arrowFolder then
			targetArrowModel.Parent = arrowFolder
		end
		local t = os.clock()
		local bounceY = math.sin(t * 4.5) * 1.35
		local basePos = targetPartRef.Position + Vector3.new(0, hoverHeight + bounceY, 0)
		targetArrowModel:PivotTo(CFrame.new(basePos) * CFrame.Angles(0, t * 1.5, 0))

		-- Player-attached chunky 3D guide arrow hovering right in front of the player pointing straight at the target!
		if playerFollowArrow then
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				local flatDelta = Vector3.new(targetPartRef.Position.X - hrp.Position.X, 0, targetPartRef.Position.Z - hrp.Position.Z)
				local dist = flatDelta.Magnitude
				if dist > 8.5 then
					local dir = flatDelta.Unit
					local pulseFwd = 4.6 + math.sin(t * 5.2) * 0.55
					local bobY = 0.25 + math.sin(t * 5.2) * 0.25
					local pos = hrp.Position + dir * pulseFwd + Vector3.new(0, bobY, 0)
					playerFollowArrow:PivotTo(CFrame.lookAt(pos, pos + dir))
					if playerFollowArrow.Parent == nil then
						playerFollowArrow.Parent = arrowFolder
					end
				elseif playerFollowArrow.Parent ~= nil then
					playerFollowArrow.Parent = nil
				end
				if manualGuideTarget ~= nil and dist <= 10 then
					QuestController.clearManualGuide()
				end
			end
		end
	end)
end

local function refreshGuide(state: any)
	local stepIndex = tonumber(state.questStep) or 1
	if stepIndex ~= lastAnnouncedStep and manualGuideTarget then
		manualGuideTarget = nil
	end
	if manualGuideTarget then
		local col = if manualGuideTarget == "ShopStall" then Palette.Colors.Success else Palette.Colors.Water
		setArrowTarget(manualGuideTarget, col)
		return
	end

	local stepIndex = tonumber(state.questStep) or 1
	local step = QuestConfig.Steps[stepIndex]
	if not step then
		clearArrow()
		return
	end

	if stepIndex ~= lastAnnouncedStep then
		lastAnnouncedStep = stepIndex
		ToastQueue.push({
			text = "★ " .. step.prompt,
			color = Palette.Colors.Highlight,
			duration = 2.8,
			mergeKey = "QuestStep_" .. tostring(stepIndex),
		})
	end

	setArrowTarget(step.arrowTarget, Palette.Colors.Highlight)
end

-- "Where's the Shop?" — attaches green 3D guide arrow to player pointing straight to physical Harbor Shop (NO teleport!)
function QuestController.showShopGuide()
	manualGuideTarget = "ShopStall"
	setArrowTarget("ShopStall", Palette.Colors.Success)
	ToastQueue.push({
		text = "🧭 Follow the green arrow to the Harbor Shop!",
		color = Palette.Colors.Success,
		duration = 2.6,
		mergeKey = "ShopGuide",
	})
end

function QuestController.showPlotGuide()
	manualGuideTarget = "Plot:MarketCounter"
	setArrowTarget("Plot:MarketCounter", Palette.Colors.Water)
	ToastQueue.push({
		text = "🧭 Follow the blue arrow to your Harbor Plot!",
		color = Palette.Colors.Water,
		duration = 2.4,
		mergeKey = "PlotGuide",
	})
end

function QuestController.showQuartermasterGuide()
	manualGuideTarget = "Plot:BagMerchant"
	setArrowTarget("Plot:BagMerchant", Palette.Colors.Highlight)
	ToastQueue.push({
		text = "🧭 Follow the gold arrow to your Harbor Quartermaster!",
		color = Palette.Colors.Highlight,
		duration = 2.6,
		mergeKey = "QuartermasterGuide",
	})
end

function QuestController.showCustomGuide(targetName: string, toastMessage: string, color: Color3?)
	local col = color or Palette.Colors.Success
	manualGuideTarget = targetName
	setArrowTarget(targetName, col)
	ToastQueue.push({
		text = toastMessage,
		color = col,
		duration = 2.6,
		mergeKey = "MissionGuide",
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

	task.spawn(function()
		while true do
			task.wait(0.5)
			if manualGuideTarget then
				local char = localPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local tgt = findTargetPart(manualGuideTarget)
				if hrp and tgt and (hrp.Position - tgt.Position).Magnitude <= 20 then
					manualGuideTarget = nil
					refreshGuide(State.get())
				end
			end
		end
	end)
end

return QuestController
