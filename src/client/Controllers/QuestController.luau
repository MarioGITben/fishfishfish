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
local NpcsConfig = require(Shared.Config.Npcs)
local QuestConfig = require(Shared.Config.Quest)
local Palette = require(Shared.Config.Palette)
local WaypointsConfig = require(Shared.Config.Waypoints)
local PerfConfig = require(Shared.Config.PerfConfig)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local UIState = require(script.Parent.Parent.UI.UIState)

local localPlayer = Players.LocalPlayer

local QuestController = {}

local arrowFolder: Folder? = nil
local targetArrowModel: Model? = nil
local playerFollowArrow: Model? = nil
local footRingPart: Part? = nil
local fallbackAnchorPart: Part? = nil
local guideBeam: Beam? = nil
local guideBeamAtt0: Attachment? = nil
local guideBeamAtt1: Attachment? = nil
local targetPartRef: BasePart? = nil
local manualGuideTarget: string? = nil
local manualGuideLabel: string = "Destination"
local lastAnnouncedStep = 0
local bounceConn: RBXScriptConnection? = nil

local wayfinderGui: ScreenGui? = nil
local wayfinderPill: Frame? = nil
local wayfinderLbl: TextLabel? = nil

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
	if footRingPart then
		footRingPart:Destroy()
		footRingPart = nil
	end
	if fallbackAnchorPart then
		fallbackAnchorPart:Destroy()
		fallbackAnchorPart = nil
	end
	if guideBeam then
		guideBeam:Destroy()
		guideBeam = nil
	end
	if guideBeamAtt0 then
		guideBeamAtt0:Destroy()
		guideBeamAtt0 = nil
	end
	if guideBeamAtt1 then
		guideBeamAtt1:Destroy()
		guideBeamAtt1 = nil
	end
	if wayfinderPill then
		wayfinderPill.Visible = false
	end
	targetPartRef = nil
end

local function resolveTargetLabel(targetName: string): string
	local wp = WaypointsConfig.ByTargetName[targetName]
	if wp then
		return wp.displayName
	end
	if string.sub(targetName, 1, 4) == "Npc:" then
		local npcId = string.sub(targetName, 5)
		local spec = NpcsConfig.ById[npcId]
		return if spec then spec.name else npcId
	end
	if targetName == "ShopStall" then
		return "Harbor Shop"
	elseif targetName == "Plot:BagMerchant" then
		return "Harbor Quartermaster"
	elseif targetName == "Plot:MarketCounter" then
		return "Market Stall"
	end
	return targetName
end

local function findTargetPart(targetName: string): BasePart?
	if string.sub(targetName, 1, 4) == "Npc:" then
		local npcId = string.sub(targetName, 5)
		for _, folderName in ipairs({ "StoryNpcs", "HarborNpcs", "MessinaNpcs" }) do
			local f = workspace:FindFirstChild(folderName)
			local m = if f then f:FindFirstChild(npcId) else nil
			if m and m:IsA("Model") then
				local p = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
				if p and p:IsA("BasePart") then
					return p
				end
			end
		end
		local spec = NpcsConfig.ById[npcId]
		if spec then
			if not arrowFolder or not arrowFolder.Parent then
				arrowFolder = Instance.new("Folder")
				arrowFolder.Name = "ClientGuideArrows"
				arrowFolder.Parent = workspace
			end
			local anc = makeArrowPart(arrowFolder :: Instance, "NpcGuideAnchor_" .. npcId, Vector3.new(1, 1, 1), Palette.Colors.HarborBrass)
			anc.Transparency = 1
			anc.Position = spec.position
			fallbackAnchorPart = anc
			return anc
		end
		return nil
	end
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

	local isManual = (manualGuideTarget ~= nil)
	if isManual then
		local ring = makeArrowPart(arrowFolder, "WayfinderFootRing", Vector3.new(0.16, 6.2, 6.2), col)
		ring.Shape = Enum.PartType.Cylinder
		ring.Transparency = 0.35
		ring.CFrame = CFrame.new(targetPart.Position.X, math.max(1.2, targetPart.Position.Y - targetPart.Size.Y * 0.5 + 0.15), targetPart.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
		footRingPart = ring

		local a1 = Instance.new("Attachment")
		a1.Name = "WayfinderBeamEnd"
		a1.Parent = targetPart
		guideBeamAtt1 = a1

		local bm = Instance.new("Beam")
		bm.Name = "WayfinderPathBeam"
		bm.Color = ColorSequence.new(col, Color3.fromRGB(255, 250, 210))
		bm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 0.45),
		})
		bm.Width0 = 0.65
		bm.Width1 = 0.45
		bm.Segments = 12
		bm.FaceCamera = true
		bm.LightEmission = 1
		bm.LightInfluence = 0
		bm.Attachment1 = a1
		bm.Enabled = false
		bm.Parent = arrowFolder
		guideBeam = bm
	end

	local hoverHeight = math.max(8.5, targetPart.Size.Y * 0.5 + 7.0)
	if targetName == "ShopStall" then
		hoverHeight = 17.5
	end

	bounceConn = RunService.RenderStepped:Connect(function()
		if not targetPartRef or not targetPartRef.Parent or not targetArrowModel then
			clearArrow()
			return
		end
		local uiSnap = UIState.get()
		local hideHud = localPlayer:GetAttribute("_HudHidden") == true
		if hideHud then
			if targetArrowModel.Parent ~= nil then
				targetArrowModel.Parent = nil
			end
			if playerFollowArrow and playerFollowArrow.Parent ~= nil then
				playerFollowArrow.Parent = nil
			end
			if footRingPart and footRingPart.Parent ~= nil then
				footRingPart.Parent = nil
			end
			if guideBeam then
				guideBeam.Enabled = false
			end
			if wayfinderPill then
				wayfinderPill.Visible = false
			end
			return
		elseif targetArrowModel.Parent == nil and arrowFolder then
			targetArrowModel.Parent = arrowFolder
		end
		local t = os.clock()
		local bounceY = math.sin(t * 4.5) * 1.35
		local basePos = targetPartRef.Position + Vector3.new(0, hoverHeight + bounceY, 0)
		targetArrowModel:PivotTo(CFrame.new(basePos) * CFrame.Angles(0, t * 1.5, 0))

		if footRingPart and arrowFolder then
			if footRingPart.Parent == nil then
				footRingPart.Parent = arrowFolder
			end
			local ringPulse = 5.6 + math.sin(t * 4.2) * 0.65
			footRingPart.Size = Vector3.new(0.14, ringPulse, ringPulse)
			footRingPart.Transparency = 0.28 + 0.16 * math.sin(t * 4.2)
		end

		-- Player-attached chunky 3D guide arrow hovering right in front of the player pointing straight at the target!
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			local flatDelta = Vector3.new(targetPartRef.Position.X - hrp.Position.X, 0, targetPartRef.Position.Z - hrp.Position.Z)
			local dist = flatDelta.Magnitude
			local perfTier = PerfConfig.getTier(localPlayer)

			if playerFollowArrow then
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
			end

			if guideBeam then
				if (not guideBeamAtt0 or guideBeamAtt0.Parent ~= hrp) then
					if guideBeamAtt0 then
						guideBeamAtt0:Destroy()
					end
					local a0 = Instance.new("Attachment")
					a0.Name = "WayfinderBeamStart"
					a0.Position = Vector3.new(0, -1.2, 0)
					a0.Parent = hrp
					guideBeamAtt0 = a0
					guideBeam.Attachment0 = a0
				end
				guideBeam.Enabled = (perfTier < 3) and (dist > 12) and (dist <= 900)
			end

			if wayfinderPill and wayfinderLbl then
				local showPill = (manualGuideTarget ~= nil) and (not uiSnap.hudDimmed) and (not uiSnap.isFishing)
				wayfinderPill.Visible = showPill
				if showPill then
					local yPos = if uiSnap.isInBoat then 124 elseif (tonumber(State.get().questStep) or 1) <= #QuestConfig.Steps then 44 else 8
					wayfinderPill.Position = UDim2.new(0.5, 0, 0, yPos)
					wayfinderLbl.Text = string.format("🧭 %s • %dm", manualGuideLabel, math.floor(dist + 0.5))
				end
			end

			if manualGuideTarget ~= nil and dist <= 14 then
				local arrivedName = manualGuideLabel
				QuestController.clearManualGuide()
				ToastQueue.push({
					text = "✓ Arrived at " .. arrivedName .. "!",
					color = Palette.Colors.Success,
					duration = 2.2,
					mergeKey = "WayfinderArrived",
				})
			end
		end
	end)
end

local function isStarterTutorialActive(state: any?): boolean
	local st = state or State.get()
	local stepIndex = tonumber(st and st.questStep) or 1
	return QuestConfig.Steps[stepIndex] ~= nil
end

local function refreshGuide(state: any)
	local stepIndex = tonumber(state.questStep) or 1
	local step = QuestConfig.Steps[stepIndex]
	if not step then
		manualGuideTarget = nil
		clearArrow()
		return
	end
	if stepIndex ~= lastAnnouncedStep and manualGuideTarget then
		manualGuideTarget = nil
	end
	if manualGuideTarget then
		local col = if manualGuideTarget == "ShopStall" then Palette.Colors.Success else Palette.Colors.Water
		setArrowTarget(manualGuideTarget, col)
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

-- 3D guide arrows are strictly reserved for the 5-step Starter Tutorial;
-- post-tutorial calls act as safe no-ops and ensure any lingering arrow is cleared.
function QuestController.showShopGuide()
	if not isStarterTutorialActive() then
		QuestController.clearManualGuide()
		return
	end
	manualGuideTarget = "ShopStall"
	manualGuideLabel = resolveTargetLabel("ShopStall")
	setArrowTarget("ShopStall", Palette.Colors.Success)
	ToastQueue.push({
		text = "🧭 Follow the green arrow to the Harbor Shop!",
		color = Palette.Colors.Success,
		duration = 2.6,
		mergeKey = "ShopGuide",
	})
end

function QuestController.showPlotGuide()
	if not isStarterTutorialActive() then
		QuestController.clearManualGuide()
		return
	end
	manualGuideTarget = "Plot:MarketCounter"
	manualGuideLabel = resolveTargetLabel("Plot:MarketCounter")
	setArrowTarget("Plot:MarketCounter", Palette.Colors.Water)
	ToastQueue.push({
		text = "🧭 Follow the blue arrow to your Harbor Plot!",
		color = Palette.Colors.Water,
		duration = 2.4,
		mergeKey = "PlotGuide",
	})
end

function QuestController.showQuartermasterGuide()
	if not isStarterTutorialActive() then
		QuestController.clearManualGuide()
		return
	end
	manualGuideTarget = "Plot:BagMerchant"
	manualGuideLabel = resolveTargetLabel("Plot:BagMerchant")
	setArrowTarget("Plot:BagMerchant", Palette.Colors.Highlight)
	ToastQueue.push({
		text = "🧭 Follow the gold arrow to your Harbor Quartermaster!",
		color = Palette.Colors.Highlight,
		duration = 2.6,
		mergeKey = "QuartermasterGuide",
	})
end

function QuestController.showCustomGuide(targetName: string, toastMessage: string, color: Color3?)
	if not isStarterTutorialActive() then
		QuestController.clearManualGuide()
		return
	end
	local col = color or Palette.Colors.Success
	manualGuideTarget = targetName
	manualGuideLabel = resolveTargetLabel(targetName)
	setArrowTarget(targetName, col)
	ToastQueue.push({
		text = toastMessage,
		color = col,
		duration = 2.6,
		mergeKey = "MissionGuide",
	})
end

function QuestController.guideToWaypoint(waypointId: string)
	if not isStarterTutorialActive() then
		QuestController.clearManualGuide()
		return
	end
	local wp = WaypointsConfig.ById[waypointId]
	if wp then
		QuestController.showCustomGuide(wp.targetName, "🧭 Follow the arrow to " .. wp.displayName .. "!", wp.color)
	else
		QuestController.showCustomGuide(waypointId, "🧭 Follow the arrow to " .. resolveTargetLabel(waypointId) .. "!", Palette.HarborModal.BrassGold)
	end
end

function QuestController.clearManualGuide()
	if manualGuideTarget then
		manualGuideTarget = nil
		refreshGuide(State.get())
	end
end

function QuestController.mount(_parentGui: ScreenGui?)
	if not wayfinderGui or not wayfinderGui.Parent then
		local pg = localPlayer:WaitForChild("PlayerGui")
		local sg = Instance.new("ScreenGui")
		sg.Name = "HarborWayfinderGui"
		sg.ResetOnSpawn = false
		sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
		sg.DisplayOrder = 16
		sg.Parent = pg
		wayfinderGui = sg

		local pill = Instance.new("Frame")
		pill.Name = "ActiveWayfinderPill"
		pill.Size = UDim2.fromOffset(252, 30)
		pill.Position = UDim2.new(0.5, 0, 0, 8)
		pill.AnchorPoint = Vector2.new(0.5, 0)
		pill.BackgroundColor3 = Palette.HarborModal.FrameBg
		pill.BackgroundTransparency = 0.08
		pill.BorderSizePixel = 0
		pill.Visible = false
		pill.ZIndex = 18
		pill.Parent = sg
		ChunkyUI.applyPixelChrome(pill, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.FrameBg,
			bgTransparency = 0.08,
			borderColor = Palette.HarborModal.BrassGold,
			topInnerHighlight = true,
		})
		wayfinderPill = pill

		local lbl = ChunkyUI.createLabel({
			name = "WayfinderText",
			text = "🧭 Harbor Shop • 42m",
			size = UDim2.new(1, -36, 1, 0),
			position = UDim2.new(0, 8, 0, 0),
			textColor = Palette.HarborModal.BrassGold,
			textSize = 12,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Left,
			parent = pill,
			zIndex = 19,
			stroke = true,
		})
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		wayfinderLbl = lbl

		local cancelBtn = Instance.new("TextButton")
		cancelBtn.Name = "CancelWayfinderBtn"
		cancelBtn.Size = UDim2.fromOffset(24, 22)
		cancelBtn.Position = UDim2.new(1, -4, 0.5, 0)
		cancelBtn.AnchorPoint = Vector2.new(1, 0.5)
		cancelBtn.BackgroundColor3 = Palette.Colors.CloseRed
		cancelBtn.BorderSizePixel = 0
		cancelBtn.Text = "X"
		cancelBtn.FontFace = Palette.Fonts.Heading
		cancelBtn.TextSize = 12
		cancelBtn.TextColor3 = Palette.Colors.SailCream
		cancelBtn.AutoButtonColor = false
		cancelBtn.ZIndex = 20
		cancelBtn.Parent = pill
		ChunkyUI.applyPixelChrome(cancelBtn, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.Colors.CloseRed,
			borderColor = Palette.Colors.OutlineDark,
			proxyText = true,
		})
		cancelBtn.Activated:Connect(function()
			QuestController.clearManualGuide()
		end)
	end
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
