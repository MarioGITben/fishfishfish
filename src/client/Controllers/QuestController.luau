--!strict

-- Chunky Bouncing 3D Tutorial & Guide Arrow Controller:
-- • Hovering downward-pointing 3D chunky brick arrow bouncing smoothly above the target (replaces stretched Beam!)
-- • When destination is > 45 studs away (e.g. "Where's the Shop?"), also shows a compact horizontal direction chevron
--   above the player pointing toward the target until you arrive (NEVER teleports the player!).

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
local targetPartRef: BasePart? = nil
local playerChevron: Model? = nil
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

-- Builds a crisp chunky downward-pointing 3D brick arrow (shaft + stepped triangular head)
local function buildBouncingArrow(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "BouncingGuideArrow"

	local shaft = makeArrowPart(m, "Shaft", Vector3.new(1.1, 3.0, 1.1), color)
	shaft.CFrame = CFrame.new(0, 2.2, 0)
	m.PrimaryPart = shaft

	-- Stepped chunky downward arrowhead
	local h1 = makeArrowPart(m, "HeadTop", Vector3.new(3.2, 0.9, 1.3), color)
	h1.CFrame = CFrame.new(0, 0.45, 0)
	local h2 = makeArrowPart(m, "HeadMid", Vector3.new(2.1, 0.85, 1.25), color)
	h2.CFrame = CFrame.new(0, -0.4, 0)
	local h3 = makeArrowPart(m, "HeadTip", Vector3.new(1.0, 0.8, 1.15), Color3.fromRGB(255, 255, 224))
	h3.CFrame = CFrame.new(0, -1.2, 0)

	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Brightness = 2.0
	pl.Range = 16
	pl.Parent = shaft

	return m
end

-- Builds a compact horizontal forward-pointing chevron hovering above player when destination is far away
local function buildDirectionChevron(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "PlayerDirectionChevron"

	local body = makeArrowPart(m, "Body", Vector3.new(0.45, 0.45, 1.6), color)
	body.CFrame = CFrame.new(0, 0, 0)
	m.PrimaryPart = body

	local leftWing = makeArrowPart(m, "WingL", Vector3.new(0.4, 0.45, 1.1), color)
	leftWing.CFrame = CFrame.new(-0.42, 0, -0.55) * CFrame.Angles(0, math.rad(-38), 0)
	local rightWing = makeArrowPart(m, "WingR", Vector3.new(0.4, 0.45, 1.1), color)
	rightWing.CFrame = CFrame.new(0.42, 0, -0.55) * CFrame.Angles(0, math.rad(38), 0)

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
	if playerChevron then
		playerChevron:Destroy()
		playerChevron = nil
	end
	targetPartRef = nil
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

	local arrow = buildBouncingArrow(col)
	arrow.Parent = arrowFolder
	targetArrowModel = arrow

	local chev = buildDirectionChevron(col)
	chev.Parent = arrowFolder
	playerChevron = chev

	local hoverHeight = math.max(9.0, targetPart.Size.Y * 0.5 + 7.5)
	if targetName == "ShopStall" then
		hoverHeight = 17.5
	end

	bounceConn = RunService.RenderStepped:Connect(function()
		if not targetPartRef or not targetPartRef.Parent or not targetArrowModel then
			clearArrow()
			return
		end
		local t = os.clock()
		local bounceY = math.sin(t * 4.5) * 1.45
		local spinY = t * 1.6
		local basePos = targetPartRef.Position + Vector3.new(0, hoverHeight + bounceY, 0)
		targetArrowModel:PivotTo(CFrame.new(basePos) * CFrame.Angles(0, spinY, 0))

		-- Show compact directional chevron above player only when target is > 45 studs away
		if playerChevron then
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				local flatDelta = Vector3.new(targetPartRef.Position.X - hrp.Position.X, 0, targetPartRef.Position.Z - hrp.Position.Z)
				if flatDelta.Magnitude > 45 then
					local hoverPos = hrp.Position + Vector3.new(0, 5.2 + math.sin(t * 5.0) * 0.35, 0)
					playerChevron:PivotTo(CFrame.lookAt(hoverPos, hoverPos + flatDelta.Unit))
					if playerChevron.Parent == nil then
						playerChevron.Parent = arrowFolder
					end
				elseif playerChevron.Parent ~= nil then
					playerChevron.Parent = nil
				end
			end
		end
	end)
end

local function refreshGuide(state: any)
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

-- "Where's the Shop?" — shows bouncing green 3D arrow over physical Harbor Shop + directional chevron (NO teleport!)
function QuestController.showShopGuide()
	manualGuideTarget = "ShopStall"
	setArrowTarget("ShopStall", Palette.Colors.Success)
	ToastQueue.push({
		text = "🧭 Follow the bouncing green arrow to the Harbor Shop!",
		color = Palette.Colors.Success,
		duration = 2.6,
		mergeKey = "ShopGuide",
	})
end

function QuestController.showPlotGuide()
	manualGuideTarget = "Plot:MarketCounter"
	setArrowTarget("Plot:MarketCounter", Palette.Colors.Water)
	ToastQueue.push({
		text = "🧭 Follow the bouncing blue arrow to your Harbor Plot!",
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

	-- Auto-clear manual guide arrow once player arrives at destination!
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
