--!strict

-- Game Feel ("Juice") & Pooled VFX/SFX (doc Part 1 §7, Part 2 §8 & §9):
-- Cast splash + bobber + line, Bite "!" + camera shake, Catch jumping brick fish + confetti,
-- Sell coin burst + pooled floating text, Rare catch screen flash + light beam + server banner,
-- Upgrade pop + sparkles.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local RarityConfig = require(Shared.Config.Rarity)
local Pool = require(Shared.Util.Pool)
local Format = require(Shared.Util.Format)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)

local localPlayer = Players.LocalPlayer

-- Distinct, crisp SFX library strictly separating WATER sounds from UI/Error/Gameplay sounds!
-- Water sounds (Splash, WaterAmbience) play ONLY on water events — NEVER on UI errors or land actions!
local SFX = {
	-- Fishing / Water-Only SFX
	Cast = { id = "rbxasset://sounds/swordslash.wav", pitch = 1.48, volume = 0.36, jitter = 0.06 },
	Splash = { id = "rbxasset://sounds/impact_water.mp3", pitch = 1.05, volume = 0.62, jitter = 0.08, waterOnly = true },
	BiteSplash = { id = "rbxasset://sounds/impact_water.mp3", pitch = 1.32, volume = 0.36, jitter = 0.06, waterOnly = true },
	Bite = { id = "rbxasset://sounds/electronicpingshort.wav", pitch = 1.65, volume = 0.62, jitter = 0.04 },
	Catch = { id = "rbxassetid://4612375233", pitch = 1.05, volume = 0.56, jitter = 0.05 },
	UncommonChime = { id = "rbxassetid://4612375233", pitch = 1.22, volume = 0.50, jitter = 0.03 },
	RareJingle = { id = "rbxassetid://4612375233", pitch = 1.30, volume = 0.78, jitter = 0.02 },
	RareHarmonic = { id = "rbxassetid://4612375233", pitch = 1.58, volume = 0.62, jitter = 0.02 },
	LegendaryBell = { id = "rbxassetid://4612375233", pitch = 1.88, volume = 0.68, jitter = 0.01 },
	MythicChord = { id = "rbxassetid://4612375233", pitch = 2.15, volume = 0.74, jitter = 0.01 },
	VortexSurge = { id = "rbxasset://sounds/impact_water.mp3", pitch = 0.72, volume = 0.72, jitter = 0.04, waterOnly = true },
	-- Non-Water Gameplay & UI SFX
	UiClick = { id = "rbxasset://sounds/button.wav", pitch = 1.18, volume = 0.24, jitter = 0.04 },
	UiError = { id = "rbxasset://sounds/electronicpingshort.wav", pitch = 0.52, volume = 0.48, jitter = 0.03 },
	Stock = { id = "rbxasset://sounds/action_footsteps_plastic.mp3", pitch = 1.28, volume = 0.50, jitter = 0.06 },
	Coin = { id = "rbxassetid://131323304", pitch = 1.12, volume = 0.62, jitter = 0.05 },
	Upgrade = { id = "rbxassetid://4612375233", pitch = 1.15, volume = 0.65, jitter = 0.02 },
	UpgradeTop = { id = "rbxassetid://4612375233", pitch = 1.44, volume = 0.55, jitter = 0.02 },
	Escape = { id = "rbxasset://sounds/electronicpingshort.wav", pitch = 0.62, volume = 0.44, jitter = 0.03 },
	Horn = { id = "rbxassetid://12222200", pitch = 0.52, volume = 0.68, jitter = 0.02 },
	Chomp = { id = "rbxassetid://12222058", pitch = 0.85, volume = 0.80, jitter = 0.04 },
}

local EffectsController = {}

local effectsFolder: Folder
local fxGui: ScreenGui
local flashFrame: Frame
local announceBanner: Frame
local announceLabel: TextLabel

local activeBobber: Part? = nil
local activeLine: Beam? = nil
local activeBiteGui: BillboardGui? = nil
local isMuted = false
local isMusicMuted = false
local shakeEnabled = true
local waterAmbienceSounds: { Sound } = {}

local splashPool: Pool.Pool<Part>
local floatTextPool: Pool.Pool<Part>

-- Token-safe catch zoom & lighting state so rapid catches NEVER leave camera/FOV stuck!
local BASE_CAMERA_FOV = 70
local catchZoomToken = 0
local activeZoomTween: Tween? = nil
local activeDollyConn: RBXScriptConnection? = nil
local activeLightingToken = 0
local catchBloom: BloomEffect? = nil
local catchColorCorr: ColorCorrectionEffect? = nil

function EffectsController.playSound(key: string)
	if isMuted then
		return
	end
	local def = SFX[key]
	if not def then
		return
	end
	pcall(function()
		local sound = Instance.new("Sound")
		sound.SoundId = def.id
		sound.Volume = def.volume
		local jit = def.jitter or 0
		local delta = if jit > 0 then ((math.random() - 0.5) * 2 * jit) else 0
		sound.PlaybackSpeed = math.max(0.25, def.pitch + delta)
		sound.Parent = SoundService
		sound:Play()
		task.delay(3, function()
			if sound.Parent then
				sound:Destroy()
			end
		end)
	end)
end

local playSound = EffectsController.playSound

function EffectsController.triggerShake(intensity: number, duration: number)
	if not shakeEnabled then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - start) / duration
		if t >= 1 then
			conn:Disconnect()
			return
		end
		local decay = (1 - t) * intensity
		local offset = Vector3.new(
			(math.random() - 0.5) * 2 * decay,
			(math.random() - 0.5) * 2 * decay,
			0
		)
		camera.CFrame = camera.CFrame * CFrame.new(offset)
	end)
end

local shakeCamera = EffectsController.triggerShake

function EffectsController.spawnSplash(position: Vector3, scale: number?)
	local s = scale or 1
	local ring = splashPool:Get()
	ring.Size = Vector3.new(1.5 * s, 0.25, 1.5 * s)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.15, 0))
	ring.Transparency = 0.15
	ring.Parent = effectsFolder

	local tween = TweenService:Create(
		ring,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(7 * s, 0.1, 7 * s),
			Transparency = 1,
		}
	)
	tween:Play()
	tween.Completed:Connect(function()
		splashPool:Release(ring)
	end)
end

local spawnSplash = EffectsController.spawnSplash

function EffectsController.spawnFloatingText(position: Vector3, text: string, color: Color3)
	local anchor = floatTextPool:Get()
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = effectsFolder

	local bb = anchor:FindFirstChildOfClass("BillboardGui")
	local lbl = if bb then bb:FindFirstChildOfClass("TextLabel") else nil
	if lbl then
		lbl.Text = text
		lbl.TextColor3 = color
		lbl.TextTransparency = 0
	end

	local tween = TweenService:Create(
		anchor,
		TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = CFrame.new(position + Vector3.new(0, 4.5, 0)) }
	)
	tween:Play()
	if lbl then
		TweenService:Create(lbl, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TextTransparency = 1,
		}):Play()
	end
	tween.Completed:Connect(function()
		floatTextPool:Release(anchor)
	end)
end

local function clearBobber()
	if activeLine then
		activeLine:Destroy()
		activeLine = nil
	end
	if activeBiteGui then
		activeBiteGui:Destroy()
		activeBiteGui = nil
	end
	if activeBobber then
		activeBobber:Destroy()
		activeBobber = nil
	end
end

local function getRodTipAttachment(): Attachment?
	local char = localPlayer.Character
	if not char then
		return nil
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			local tip = child:FindFirstChild("Tip", true)
			if tip then
				local att = tip:FindFirstChild("RodTip")
				if att and att:IsA("Attachment") then
					return att
				end
			end
		end
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp then
		return hrp:FindFirstChildOfClass("Attachment")
	end
	return nil
end

local function restoreCatchCamera(expectedToken: number?)
	if expectedToken ~= nil and catchZoomToken ~= expectedToken then
		return
	end
	if activeDollyConn then
		activeDollyConn:Disconnect()
		activeDollyConn = nil
	end
	if activeZoomTween then
		activeZoomTween:Cancel()
		activeZoomTween = nil
	end
	local cam = workspace.CurrentCamera
	if cam then
		if cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
		end
		local restore = TweenService:Create(
			cam,
			TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ FieldOfView = BASE_CAMERA_FOV }
		)
		activeZoomTween = restore
		restore:Play()
		restore.Completed:Connect(function()
			if expectedToken == nil or catchZoomToken == expectedToken then
				cam:SetAttribute("CatchZoomActive", false)
			end
		end)
	end
end

-- Smooth collision-safe & size-aware catch zoom on EVERY manual catch!
-- Common..Epic: crisp FOV punch-in keeping normal player camera control.
-- Legendary/Mythic: cinematic hero close-up orbit framing the hovering 3D fish cleanly!
local function playCatchZoom(rarity: string, focusGetter: () -> (Vector3?, number))
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end

	catchZoomToken += 1
	local myToken = catchZoomToken

	if activeDollyConn then
		activeDollyConn:Disconnect()
		activeDollyConn = nil
	end
	if activeZoomTween then
		activeZoomTween:Cancel()
		activeZoomTween = nil
	end
	if cam.CameraType == Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Custom
	end

	local zoomConfig: { [string]: { fov: number, inDur: number, holdDur: number, outDur: number, cinematic: boolean } } = {
		Common = { fov = 62, inDur = 0.16, holdDur = 0.28, outDur = 0.30, cinematic = false },
		Uncommon = { fov = 59, inDur = 0.18, holdDur = 0.36, outDur = 0.34, cinematic = false },
		Rare = { fov = 55, inDur = 0.20, holdDur = 0.55, outDur = 0.40, cinematic = false },
		Epic = { fov = 51, inDur = 0.22, holdDur = 0.72, outDur = 0.45, cinematic = false },
		Legendary = { fov = 46, inDur = 0.26, holdDur = 1.05, outDur = 0.50, cinematic = true },
		Mythic = { fov = 40, inDur = 0.28, holdDur = 1.45, outDur = 0.60, cinematic = true },
	}
	local cfg = zoomConfig[rarity] or zoomConfig.Common
	cam:SetAttribute("CatchZoomActive", true)

	local zoomIn = TweenService:Create(
		cam,
		TweenInfo.new(cfg.inDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
		{ FieldOfView = cfg.fov }
	)
	activeZoomTween = zoomIn
	zoomIn:Play()

	if cfg.cinematic then
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrp then
			local startCF = cam.CFrame
			local startClock = os.clock()
			local totalDur = cfg.inDur + cfg.holdDur
			cam.CameraType = Enum.CameraType.Scriptable

			local excludeList: { Instance } = { effectsFolder }
			if char then
				table.insert(excludeList, char)
			end
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = excludeList
			rayParams.IgnoreWater = true

			activeDollyConn = RunService.RenderStepped:Connect(function()
				if catchZoomToken ~= myToken then
					if activeDollyConn then
						activeDollyConn:Disconnect()
						activeDollyConn = nil
					end
					return
				end
				local elapsed = os.clock() - startClock
				if elapsed >= totalDur then
					restoreCatchCamera(myToken)
					return
				end

				local focusPos, fishMaxDim = focusGetter()
				if not focusPos then
					restoreCatchCamera(myToken)
					return
				end

				-- Size-aware distance (frames 2x Giant Mythics cleanly without clipping!)
				local orbitDist = math.clamp(fishMaxDim * 1.65 + 2.4, 5.2, 14.5)
				local pFrac = math.clamp(elapsed / totalDur, 0, 1)
				local orbitAngle = -0.35 + pFrac * (if rarity == "Mythic" then 1.05 else 0.7)
				local baseFwd = hrp.CFrame.LookVector
				local flatFwd = Vector3.new(baseFwd.X, 0, baseFwd.Z)
				if flatFwd.Magnitude < 0.01 then
					flatFwd = Vector3.new(0, 0, -1)
				else
					flatFwd = flatFwd.Unit
				end
				local c, s = math.cos(orbitAngle), math.sin(orbitAngle)
				local orbitDir = Vector3.new(
					-flatFwd.X * c + flatFwd.Z * s,
					0.28,
					-flatFwd.X * s - flatFwd.Z * c
				).Unit

				local desiredCamPos = focusPos + orbitDir * orbitDist
				-- Collision-safe camera raycast so pillars/railings/cabins NEVER block the hero shot!
				local delta = desiredCamPos - focusPos
				local hit = workspace:Raycast(focusPos, delta, rayParams)
				if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.9 then
					desiredCamPos = focusPos + delta.Unit * math.max(3.2, hit.Distance - 0.8)
				end

				local targetCF = CFrame.lookAt(desiredCamPos, focusPos)
				local blend = math.clamp(elapsed / cfg.inDur, 0, 1)
				blend = 1 - (1 - blend) * (1 - blend)
				cam.CFrame = startCF:Lerp(targetCF, blend)
			end)
			return
		end
	end

	-- Non-cinematic FOV zoom hold -> smooth restore to BASE_CAMERA_FOV
	task.delay(cfg.inDur + cfg.holdDur, function()
		if catchZoomToken ~= myToken then
			return
		end
		local c = workspace.CurrentCamera
		if c then
			local zoomOut = TweenService:Create(
				c,
				TweenInfo.new(cfg.outDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ FieldOfView = BASE_CAMERA_FOV }
			)
			activeZoomTween = zoomOut
			zoomOut:Play()
			zoomOut.Completed:Connect(function()
				if catchZoomToken == myToken then
					c:SetAttribute("CatchZoomActive", false)
				end
			end)
		end
	end)
end

local function pulseRarityLighting(rarity: string, tintColor: Color3)
	if not RarityConfig.RareOrBetter[rarity] then
		return
	end
	activeLightingToken += 1
	local myToken = activeLightingToken

	if not catchBloom or not catchBloom.Parent then
		local b = Instance.new("BloomEffect")
		b.Name = "HarborCatchBloom"
		b.Intensity = 0
		b.Size = 24
		b.Threshold = 0.85
		b.Parent = Lighting
		catchBloom = b
	end
	if not catchColorCorr or not catchColorCorr.Parent then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "HarborCatchColor"
		cc.Brightness = 0
		cc.Contrast = 0
		cc.Saturation = 0
		cc.TintColor = Color3.fromRGB(255, 255, 255)
		cc.Parent = Lighting
		catchColorCorr = cc
	end

	local bloomPeak = if rarity == "Mythic" then 1.35 elseif rarity == "Legendary" then 1.05 elseif rarity == "Epic" then 0.72 else 0.42
	local satPeak = if rarity == "Mythic" then 0.28 elseif rarity == "Legendary" then 0.18 elseif rarity == "Epic" then 0.10 else 0.04
	local tintBlend = if rarity == "Mythic" then 0.24 elseif rarity == "Legendary" then 0.16 elseif rarity == "Epic" then 0.10 else 0.05
	local targetTint = Color3.fromRGB(255, 255, 255):Lerp(tintColor, tintBlend)
	local holdDur = if rarity == "Mythic" then 1.25 elseif rarity == "Legendary" then 0.90 elseif rarity == "Epic" then 0.55 else 0.35

	TweenService:Create(catchBloom :: BloomEffect, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Intensity = bloomPeak,
		Size = if rarity == "Mythic" then 38 else 26,
	}):Play()
	TweenService:Create(catchColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Saturation = satPeak,
		TintColor = targetTint,
	}):Play()

	task.delay(holdDur, function()
		if activeLightingToken ~= myToken then
			return
		end
		if catchBloom and catchBloom.Parent then
			TweenService:Create(catchBloom, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Intensity = 0,
			}):Play()
		end
		if catchColorCorr and catchColorCorr.Parent then
			TweenService:Create(catchColorCorr, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Saturation = 0,
				TintColor = Color3.fromRGB(255, 255, 255),
			}):Play()
		end
	end)
end

local function spawnShockwaveRing(position: Vector3, color: Color3, startRadius: number, endRadius: number, duration: number)
	local ring = Instance.new("Part")
	ring.Name = "RarityShockwave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.28, startRadius, startRadius)
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.15
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = effectsFolder

	local tw = TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, endRadius, endRadius),
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Connect(function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

-- Suspenseful swirling water-vortex buildup before High-Rarity catches (Rare, Epic, Legendary, Mythic) erupt!
local function spawnWaterVortex(splashPos: Vector3, colorA: Color3, colorB: Color3, duration: number, scale: number)
	playSound("VortexSurge")
	local rings: { Part } = {}
	for i = 1, 2 do
		local r = Instance.new("Part")
		r.Name = "WaterVortexRing"
		r.Shape = Enum.PartType.Cylinder
		r.Size = Vector3.new(0.22, (7.5 - i * 2.2) * scale, (7.5 - i * 2.2) * scale)
		r.Color = if i == 1 then colorA else colorB
		r.Material = Enum.Material.Neon
		r.Transparency = 0.25
		r.Anchored = true
		r.CanCollide = false
		r.CanQuery = false
		r.CanTouch = false
		r.CastShadow = false
		r.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.18 * i, 0)) * CFrame.Angles(0, 0, math.rad(90))
		r.Parent = effectsFolder
		table.insert(rings, r)
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - startT) / math.max(0.05, duration), 0, 1)
		if t >= 1 then
			conn:Disconnect()
			for _, r in ipairs(rings) do
				if r.Parent then
					r:Destroy()
				end
			end
			return
		end
		for idx, r in ipairs(rings) do
			if r.Parent then
				local shrink = (1 - t * 0.62) * (7.5 - idx * 2.2) * scale
				local lift = t * 0.9 * idx
				r.Size = Vector3.new(0.24 + t * 0.35, math.max(1.2, shrink), math.max(1.2, shrink))
				r.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.18 * idx + lift, 0))
					* CFrame.Angles(0, t * math.pi * (if idx == 1 then 4 else -5), math.rad(90))
				r.Transparency = 0.2 + t * 0.45
			end
		end
	end)
end

-- Swirling vertical energy halos orbiting a hovering Epic / Legendary / Mythic fish showcase!
local function spawnOrbitHalos(focusGetter: () -> Vector3?, colorA: Color3, colorB: Color3, radius: number, duration: number, count: number)
	local halos: { Part } = {}
	for i = 1, count do
		local h = Instance.new("Part")
		h.Name = "OrbitHalo_" .. tostring(i)
		h.Shape = Enum.PartType.Cylinder
		h.Size = Vector3.new(0.16, radius * (0.85 + i * 0.22), radius * (0.85 + i * 0.22))
		h.Color = if i % 2 == 1 then colorA else colorB
		h.Material = Enum.Material.Neon
		h.Transparency = 0.35
		h.Anchored = true
		h.CanCollide = false
		h.CanQuery = false
		h.CanTouch = false
		h.CastShadow = false
		h.Parent = effectsFolder
		table.insert(halos, h)
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - startT) / math.max(0.1, duration), 0, 1)
		local center = focusGetter()
		if t >= 1 or not center then
			conn:Disconnect()
			for _, h in ipairs(halos) do
				if h.Parent then
					h:Destroy()
				end
			end
			return
		end
		local fade = if t > 0.75 then (t - 0.75) / 0.25 else 0
		for i, h in ipairs(halos) do
			if h.Parent then
				local tiltX = math.rad(28 + i * 24) * math.sin(t * math.pi * 2.5 + i)
				local spinY = t * math.pi * (3.2 + i * 1.1) * (if i % 2 == 0 then -1 else 1)
				h.CFrame = CFrame.new(center) * CFrame.Angles(tiltX, spinY, math.rad(90))
				h.Transparency = 0.32 + fade * 0.68
			end
		end
	end)
end

-- 6-Tier Escalating Fish Leap & Showcase Animation (with live articulated tail wag!)
local function spawnJumpingFish(fishId: string, mutation: string?, startPos: Vector3, rarity: string)
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return
	end

	local fishModel = BrickFishBuilder.build(fishId, mutation)
	local tailWag = VoxelFishEngine.captureTailWagState(fishModel)
	fishModel.Parent = effectsFolder

	local _, bboxSize = fishModel:GetBoundingBox()
	local fishMaxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 2.0)

	local isHighRarity = RarityConfig.RareOrBetter[rarity] == true
	local isEpicPlus = (rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic")
	local isCinematic = (rarity == "Legendary" or rarity == "Mythic")

	local duration = if rarity == "Mythic"
		then 1.90
		elseif rarity == "Legendary" then 1.45
		elseif rarity == "Epic" then 1.15
		elseif rarity == "Rare" then 0.95
		elseif rarity == "Uncommon" then 0.72
		else 0.55

	local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	-- Showcase hover position cleanly in front of the player so the close-up zoom frames it heroically!
	local hoverDist = if isCinematic then math.clamp(fishMaxDim * 0.9 + 4.0, 5.2, 8.5) else 4.5
	local hoverHeight = if rarity == "Mythic" then 4.8 elseif rarity == "Legendary" then 4.2 elseif isHighRarity then 3.6 else 2.8
	local showcasePos = hrp.Position + flatLook * hoverDist + Vector3.new(0, hoverHeight, 0)
	local bagPos = hrp.Position + Vector3.new(0, 2.2, 0)

	local currentFocusPos: Vector3? = showcasePos
	playCatchZoom(rarity, function()
		return currentFocusPos, fishMaxDim
	end)

	local tier = RarityConfig.Tiers[rarity] or RarityConfig.Tiers.Common
	if isEpicPlus then
		local haloB = if rarity == "Mythic"
			then Color3.fromRGB(58, 232, 255)
			elseif rarity == "Legendary" then Color3.fromRGB(255, 244, 150)
			else Color3.fromRGB(238, 150, 255)
		local haloCount = if rarity == "Mythic" then 3 elseif rarity == "Legendary" then 2 else 1
		spawnOrbitHalos(function()
			return currentFocusPos
		end, tier.color, haloB, math.max(3.6, fishMaxDim * 1.15), duration * 0.85, haloCount)
	end

	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - startTime) / duration
		if t >= 1 or not fishModel.Parent then
			conn:Disconnect()
			currentFocusPos = nil
			if fishModel.Parent then
				fishModel:Destroy()
			end
			return
		end

		local pos: Vector3
		local orient: CFrame

		if not isHighRarity then
			-- Common & Uncommon: crisp arc from water directly toward player (Uncommon adds a playful hover wiggle)
			local arcEnd = if rarity == "Uncommon" then showcasePos:Lerp(bagPos, math.clamp((t - 0.55) / 0.45, 0, 1)) else bagPos
			pos = startPos:Lerp(arcEnd, t)
			local arcH = (if rarity == "Uncommon" then 7.2 else 5.4) * math.sin(t * math.pi)
			pos = Vector3.new(pos.X, pos.Y + arcH, pos.Z)
			local wiggle = if rarity == "Uncommon" then math.sin(t * math.pi * 6) * math.rad(14) else 0
			orient = CFrame.Angles(t * math.pi * 1.6, t * math.pi * 1.5 + wiggle, 0)
		else
			-- Rare / Epic / Legendary / Mythic: Erupt upward -> Regal Hover Showcase -> Zip into player!
			local riseEnd = 0.24
			local holdEnd = if isCinematic then 0.86 else 0.78

			if t < riseEnd then
				local rt = t / riseEnd
				local ease = 1 - (1 - rt) * (1 - rt) * (1 - rt)
				pos = startPos:Lerp(showcasePos, ease)
				local extraArc = (if rarity == "Mythic" then 3.2 elseif rarity == "Legendary" then 2.4 else 1.8) * math.sin(rt * math.pi)
				local spiralX = if rarity == "Epic" or rarity == "Mythic" then math.cos(rt * math.pi * 3) * (1 - rt) * 1.6 else 0
				local spiralZ = if rarity == "Epic" or rarity == "Mythic" then math.sin(rt * math.pi * 3) * (1 - rt) * 1.6 else 0
				pos += Vector3.new(spiralX, extraArc, spiralZ)
				orient = CFrame.Angles(math.rad(35 * (1 - rt)), rt * math.pi * 2.2, 0)
			elseif t < holdEnd then
				local ht = (t - riseEnd) / (holdEnd - riseEnd)
				local bob = math.sin(ht * math.pi * (if rarity == "Mythic" then 3 else 4)) * 0.35
				pos = showcasePos + Vector3.new(0, bob, 0)
				-- Face toward player then smoothly perform a regal 360-degree trophy showcase spin!
				local baseYaw = math.atan2(-flatLook.X, -flatLook.Z)
				local spinYaw = baseYaw + ht * math.pi * 2
				local heroPitch = math.sin(ht * math.pi * 2) * math.rad(8)
				orient = CFrame.Angles(heroPitch, spinYaw, 0)
			else
				local zt = (t - holdEnd) / (1 - holdEnd)
				local ease = zt * zt
				pos = showcasePos:Lerp(bagPos, ease)
				orient = CFrame.Angles(0, zt * math.pi * 3, 0)
			end
		end

		currentFocusPos = pos
		fishModel:PivotTo(CFrame.new(pos) * orient)
		if tailWag then
			VoxelFishEngine.applyTailWag(tailWag, math.sin(t * math.pi * 10) * math.rad(22))
		end
	end)
end

local function spawnBurstParticles(position: Vector3, colors: ColorSequence, count: number, size: number)
	local host = Instance.new("Part")
	host.Anchored = true
	host.CanCollide = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.CFrame = CFrame.new(position)
	host.Parent = effectsFolder

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = colors
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.7, 1.3)
	emitter.Speed = NumberRange.new(10, 20)
	emitter.SpreadAngle = Vector2.new(75, 75)
	emitter.Acceleration = Vector3.new(0, -28, 0)
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Rate = 0
	emitter.Parent = host

	emitter:Emit(count)
	task.delay(1.6, function()
		if host.Parent then
			host:Destroy()
		end
	end)
end

local function spawnRareBeam(position: Vector3, color: Color3, width: number?, height: number?, duration: number?)
	local w = width or 4.5
	local h = height or 60
	local dur = duration or 1.2
	local beamPart = Instance.new("Part")
	beamPart.Anchored = true
	beamPart.CanCollide = false
	beamPart.CanQuery = false
	beamPart.CanTouch = false
	beamPart.CastShadow = false
	beamPart.Material = Enum.Material.Neon
	beamPart.Color = color
	beamPart.Shape = Enum.PartType.Cylinder
	beamPart.Size = Vector3.new(h, w, w)
	beamPart.CFrame = CFrame.new(position + Vector3.new(0, h * 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beamPart.Transparency = 0.22
	beamPart.Parent = effectsFolder

	local tween = TweenService:Create(
		beamPart,
		TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(h, 0.2, 0.2),
			Transparency = 1,
		}
	)
	tween:Play()
	tween.Completed:Connect(function()
		beamPart:Destroy()
	end)
end

local function flashScreen(color: Color3, startAlpha: number?, duration: number?)
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = startAlpha or 0.45
	flashFrame.Visible = true
	TweenService:Create(flashFrame, TweenInfo.new(duration or 0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
end

local function showRareAnnouncement(data: any)
	local tier = RarityConfig.Tiers[data.rarity] or RarityConfig.Tiers.Legendary
	local mutText = if data.mutation then (data.mutation .. " ") else ""
	local msg = string.format(
		"★ %s caught a %s %s%s (%.1f kg)! ★",
		tostring(data.playerName),
		string.upper(tostring(data.rarity)),
		mutText,
		tostring(data.fishName),
		tonumber(data.weight) or 0
	)

	announceBanner.BackgroundColor3 = tier.color
	announceLabel.Text = msg
	announceBanner.Visible = true
	announceBanner.Position = UDim2.new(0.5, 0, 0, -60)

	TweenService:Create(announceBanner, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 74),
	}):Play()

	task.delay(4.5, function()
		TweenService:Create(announceBanner, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 0, -60),
		}):Play()
	end)

	-- Also post in chat via TextChatService if available
	pcall(function()
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = if channels then channels:FindFirstChild("RBXGeneral") else nil
		if general and general:IsA("TextChannel") then
			general:DisplaySystemMessage(msg)
		end
	end)
end

function EffectsController.onCastAccepted(splashPos: Vector3)
	clearBobber()
	playSound("Cast")
	task.delay(0.18, function()
		playSound("Splash")
		spawnSplash(splashPos, 1.0)
	end)

	local bobber = Instance.new("Part")
	bobber.Name = "FishingBobber"
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(1.1, 1.1, 1.1)
	bobber.Color = Palette.Colors.DangerAlert
	bobber.Material = Enum.Material.SmoothPlastic
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.CFrame = CFrame.new(splashPos + Vector3.new(0, 0.2, 0))
	bobber.Parent = effectsFolder
	activeBobber = bobber

	local bobberAtt = Instance.new("Attachment")
	bobberAtt.Parent = bobber

	local tipAtt = getRodTipAttachment()
	if tipAtt then
		local line = Instance.new("Beam")
		line.Attachment0 = tipAtt
		line.Attachment1 = bobberAtt
		line.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
		line.Width0 = 0.08
		line.Width1 = 0.08
		line.FaceCamera = true
		line.CurveSize0 = -1.5
		line.CurveSize1 = 1.5
		line.Parent = bobber
		activeLine = line
	end
end

function EffectsController.onBite(splashPos: Vector3)
	playSound("Bite")
	playSound("BiteSplash")
	shakeCamera(0.45, 0.25)
	spawnSplash(splashPos, 1.4)

	if activeBobber then
		-- Dip bobber into water
		TweenService:Create(activeBobber, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Position = splashPos - Vector3.new(0, 0.45, 0),
		}):Play()

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(90, 90)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
		bb.AlwaysOnTop = true
		bb.Parent = activeBobber
		activeBiteGui = bb

		local excl = ChunkyUI.createLabel({
			name = "Exclamation",
			text = "!",
			size = UDim2.fromScale(1, 1),
			textColor = Palette.Colors.Highlight,
			textSize = 72,
			font = Palette.Fonts.Banner,
			parent = bb,
			stroke = true,
		})
		excl.TextScaled = true
	end
end

function EffectsController.onCatch(result: any)
	if result.source == "Rod" then
		clearBobber()
	end

	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local splashPos = result.splashPos or (if hrp then hrp.Position + hrp.CFrame.LookVector * 8 else Vector3.new(0, 2, 0))
	local tier = RarityConfig.Tiers[result.rarity] or RarityConfig.Tiers.Common

	if result.source == "Rod" then
		local rarity = tostring(result.rarity or "Common")
		local burstPos = if hrp then hrp.Position + Vector3.new(0, 3.6, 0) else splashPos

		local function launchFishAndTierFx()
			spawnSplash(splashPos, if rarity == "Mythic" then 3.2 elseif rarity == "Legendary" then 2.5 elseif rarity == "Epic" then 2.0 elseif rarity == "Rare" then 1.7 else 1.4)
			playSound("BiteSplash")
			spawnJumpingFish(result.fishId, result.mutation, splashPos, rarity)

			if rarity == "Mythic" then
				-- PINNACLE MYTHIC ERUPTION: 4-note fanfare, prismatic dual sky-beams, triple shockwaves, 125 stars, bloom surge!
				playSound("RareJingle")
				task.delay(0.10, function() playSound("RareHarmonic") end)
				task.delay(0.20, function() playSound("LegendaryBell") end)
				task.delay(0.32, function() playSound("MythicChord") end)
				shakeCamera(1.05, 0.65)
				flashScreen(Color3.fromRGB(92, 236, 255), 0.28, 0.85)
				pulseRarityLighting("Mythic", Color3.fromRGB(72, 232, 255))
				spawnRareBeam(splashPos, Color3.fromRGB(58, 232, 255), 7.0, 95, 1.7)
				spawnRareBeam(splashPos, Color3.fromRGB(255, 214, 72), 3.6, 105, 1.45)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.3, 0), Color3.fromRGB(58, 232, 255), 2.5, 22, 0.65)
				task.delay(0.14, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.45, 0), Color3.fromRGB(255, 214, 72), 2.0, 18, 0.60)
				end)
				task.delay(0.28, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.6, 0), Color3.fromRGB(255, 96, 206), 1.8, 15, 0.55)
				end)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 232, 255)),
					ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 220, 78)),
					ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 96, 206)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 125, 0.72)

			elseif rarity == "Legendary" then
				-- LEGENDARY GOLDEN GEYSER: 3-note golden fanfare, sky beam, 3 golden shockwaves, 85 sparkles, warm bloom!
				playSound("RareJingle")
				task.delay(0.11, function() playSound("RareHarmonic") end)
				task.delay(0.22, function() playSound("LegendaryBell") end)
				shakeCamera(0.80, 0.48)
				flashScreen(tier.color, 0.38, 0.72)
				pulseRarityLighting("Legendary", tier.color)
				spawnRareBeam(splashPos, tier.color, 5.4, 75, 1.35)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.25, 0), tier.color, 2.2, 17, 0.55)
				task.delay(0.14, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.4, 0), Color3.fromRGB(255, 248, 168), 1.6, 13, 0.50)
				end)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 198, 42)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 246, 158)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 85, 0.62)

			elseif rarity == "Epic" then
				-- EPIC VIOLET SPIRAL: dual chord, violet pillar, double shockwaves, 55 glowing stars, violet bloom!
				playSound("RareJingle")
				task.delay(0.12, function() playSound("RareHarmonic") end)
				shakeCamera(0.55, 0.36)
				flashScreen(tier.color, 0.52, 0.55)
				pulseRarityLighting("Epic", tier.color)
				spawnRareBeam(splashPos, tier.color, 3.8, 52, 1.05)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.25, 0), tier.color, 1.8, 13.5, 0.48)
				task.delay(0.12, function()
					spawnShockwaveRing(splashPos + Vector3.new(0, 0.35, 0), Color3.fromRGB(232, 164, 255), 1.4, 10.5, 0.44)
				end)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, tier.color),
					ColorSequenceKeypoint.new(0.55, Color3.fromRGB(240, 146, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 55, 0.52)

			elseif rarity == "Rare" then
				-- RARE SAPPHIRE SURGE: jingle, sapphire shimmer beam, neon halo, 38 aqua-blue stars, subtle bloom!
				playSound("RareJingle")
				shakeCamera(0.35, 0.28)
				flashScreen(tier.color, 0.65, 0.45)
				pulseRarityLighting("Rare", tier.color)
				spawnRareBeam(splashPos, tier.color, 2.6, 36, 0.85)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.22, 0), tier.color, 1.6, 10.5, 0.42)
				spawnBurstParticles(burstPos, ColorSequence.new({
					ColorSequenceKeypoint.new(0, tier.color),
					ColorSequenceKeypoint.new(0.6, Color3.fromRGB(116, 232, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}), 38, 0.44)

			elseif rarity == "Uncommon" then
				-- UNCOMMON EMERALD POP: catch + light harmonic, emerald sparkles, micro-shake
				playSound("Catch")
				task.delay(0.09, function() playSound("UncommonChime") end)
				shakeCamera(0.16, 0.18)
				spawnShockwaveRing(splashPos + Vector3.new(0, 0.18, 0), tier.color, 1.2, 7.2, 0.36)
				spawnBurstParticles(burstPos, ColorSequence.new(tier.color, Color3.fromRGB(224, 255, 164)), 24, 0.36)

			else
				-- COMMON CRISP SPLASH: snappy catch chime + water droplets
				playSound("Catch")
				spawnBurstParticles(splashPos + Vector3.new(0, 1.2, 0), ColorSequence.new(Color3.fromRGB(150, 232, 255), Color3.fromRGB(255, 255, 255)), 14, 0.28)
			end

			if result.isFirstCatch and not RarityConfig.RareOrBetter[rarity] then
				spawnBurstParticles(burstPos, ColorSequence.new(Palette.Colors.Highlight, Palette.Colors.Success), 42, 0.5)
			end
		end

		-- Suspenseful swirling water-vortex buildup before ALL High-Rarity catches (Rare, Epic, Legendary, Mythic)!
		if RarityConfig.RareOrBetter[rarity] then
			local vortexDur = if rarity == "Mythic" then 0.28 elseif rarity == "Legendary" then 0.22 elseif rarity == "Epic" then 0.18 else 0.12
			local vortexScale = if rarity == "Mythic" then 1.5 elseif rarity == "Legendary" then 1.25 elseif rarity == "Epic" then 1.05 else 0.85
			local vortexB = if rarity == "Mythic" then Color3.fromRGB(255, 220, 78) else Color3.fromRGB(255, 255, 255)
			spawnWaterVortex(splashPos, tier.color, vortexB, vortexDur, vortexScale)
			task.delay(vortexDur, launchFishAndTierFx)
		else
			launchFishAndTierFx()
		end
	elseif hrp then
		-- Subtle floating text for Auto Rod / Net catches
		local prefix = if result.source == "AutoRod" then "Auto: " else "Net: "
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(math.random(-2, 2), 4.2, math.random(-2, 2)),
			prefix .. tostring(result.displayName),
			tier.color
		)
	end
end

function EffectsController.onEscape(wasInWater: boolean?)
	clearBobber()
	if wasInWater then
		playSound("Escape")
		playSound("BiteSplash")
	else
		playSound("UiError")
	end
end

function EffectsController.onSell(earned: number)
	playSound("Coin")
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		spawnBurstParticles(
			hrp.Position + Vector3.new(0, 2, 0),
			ColorSequence.new(Palette.Colors.Highlight, Color3.fromRGB(255, 168, 28)),
			28,
			0.45
		)
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(0, 3.8, 0),
			"+" .. Format.money(earned),
			Palette.Colors.Highlight
		)
	end
end

function EffectsController.onUpgrade(displayName: string, soundKey: string?)
	if soundKey then
		playSound(soundKey)
	else
		playSound("Upgrade")
		task.delay(0.10, function()
			playSound("UpgradeTop")
		end)
	end
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hrp then
		spawnBurstParticles(
			hrp.Position + Vector3.new(0, 2.5, 0),
			ColorSequence.new(Color3.fromRGB(255, 232, 92), Color3.fromRGB(92, 242, 255)),
			34,
			0.5
		)
		EffectsController.spawnFloatingText(
			hrp.Position + Vector3.new(0, 4.5, 0),
			displayName,
			Palette.Colors.Success
		)
	end
end

function EffectsController.setMuted(muted: boolean)
	isMuted = muted
	SoundService:SetAttribute("_HarborSfxMuted", muted)
end

function EffectsController.setMusicMuted(muted: boolean)
	isMusicMuted = muted
	for _, s in ipairs(waterAmbienceSounds) do
		if s.Parent then
			s.Volume = if muted then 0 else 0.14
		end
	end
end

function EffectsController.setShakeEnabled(enabled: boolean)
	shakeEnabled = enabled
end

function EffectsController.isMuted(): boolean
	return isMuted
end

function EffectsController.Init()
	effectsFolder = Instance.new("Folder")
	effectsFolder.Name = "ClientEffects"
	effectsFolder.Parent = workspace

	-- Prewarm object pools (doc Part 1 §7)
	splashPool = Pool.new(function()
		local p = Instance.new("Part")
		p.Name = "SplashRing"
		p.Shape = Enum.PartType.Cylinder
		p.Color = Color3.fromRGB(240, 252, 255)
		p.Material = Enum.Material.Neon
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Orientation = Vector3.new(0, 0, 90)
		return p
	end, function(p)
		p.Parent = nil
	end, 8)

	floatTextPool = Pool.new(function()
		local p = Instance.new("Part")
		p.Name = "FloatTextAnchor"
		p.Transparency = 1
		p.Size = Vector3.new(0.5, 0.5, 0.5)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(220, 48)
		bb.AlwaysOnTop = true
		bb.Parent = p

		ChunkyUI.createLabel({
			name = "Text",
			text = "",
			size = UDim2.fromScale(1, 1),
			textColor = Palette.Colors.Highlight,
			textSize = 26,
			parent = bb,
			stroke = true,
		})
		return p
	end, function(p)
		p.Parent = nil
	end, 8)

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	fxGui = Instance.new("ScreenGui")
	fxGui.Name = "HarborEffectsGui"
	fxGui.ResetOnSpawn = false
	fxGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	fxGui.DisplayOrder = 29
	fxGui.Parent = playerGui

	flashFrame = Instance.new("Frame")
	flashFrame.Name = "RareFlash"
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.Visible = false
	flashFrame.Parent = fxGui

	announceBanner = ChunkyUI.createPanel({
		name = "RareAnnouncement",
		size = UDim2.fromOffset(460, 46),
		position = UDim2.new(0.5, 0, 0, -60),
		anchorPoint = Vector2.new(0.5, 0),
		bgColor = Palette.Colors.Highlight,
		parent = fxGui,
		zIndex = 20,
	})
	announceBanner.Visible = false

	announceLabel = ChunkyUI.createLabel({
		name = "Msg",
		text = "",
		size = UDim2.new(1, -20, 1, 0),
		position = UDim2.new(0, 10, 0, 0),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = announceBanner,
		zIndex = 21,
		stroke = true,
	})

	localPlayer.CharacterAdded:Connect(function()
		restoreCatchCamera(nil)
	end)

	Net.get("SellFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.earned then
			EffectsController.onSell(payload.earned)
			local amt = math.floor(tonumber(payload.earned) or 0)
			if amt > 0 then
				ToastQueue.push({
					text = "💵 Cashed out " .. Format.money(amt) .. "!",
					color = Palette.Colors.Success,
					duration = 2.4,
					channel = "Center",
					priority = "High",
				})
			end
		end
	end)

	Net.get("UpgradeFeedback").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.displayName then
			local cat = tostring(payload.category or "Upgrade")
			local sfxOverride = if cat == "Market" then "Stock" else nil
			EffectsController.onUpgrade(payload.displayName, sfxOverride)
			ToastQueue.push({
				text = tostring(payload.displayName),
				color = if cat == "Bucket" then Palette.Colors.Water else Palette.Colors.Success,
				duration = 2.4,
				channel = "Center",
				priority = "High",
			})
		end
	end)

	Net.get("RareAnnouncement").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			showRareAnnouncement(payload)
		end
	end)

	Net.get("BountyCompleted").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			local pTxt = if (payload.pearls or 0) > 0 then (" +" .. tostring(payload.pearls) .. "🦪") else ""
			local msg = "🏆 BOUNTY! +" .. Format.money(payload.reward or 0) .. pTxt
			EffectsController.onUpgrade(msg)
			ToastQueue.push({
				text = msg,
				color = Palette.Colors.Highlight,
				duration = 3.0,
				priority = "High",
			})
		end
	end)

	Net.get("PearlDropped").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			local amt = tonumber(payload.amount) or 1
			EffectsController.onUpgrade(string.format("+%d PEARL!", amt))
			ToastQueue.push({
				text = string.format("🦪 +%d Pearl!", amt),
				color = Color3.fromRGB(168, 92, 248),
				duration = 2.5,
				mergeKey = "PearlDrop",
				count = amt,
				formatMerged = function(total)
					return string.format("🦪 +%d Pearls!", total)
				end,
				priority = "High",
			})
		end
	end)

	-- Unified server-authoritative Error Toast (uses crisp non-water UiError tone — ZERO water splash!)
	Net.get("ActionError").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or type(payload.message) ~= "string" then
			return
		end
		playSound("UiError")
		ToastQueue.push({
			text = "⚠ " .. payload.message,
			color = Palette.Colors.DangerAlert,
			duration = 2.5,
			channel = "Center",
			priority = "High",
		})
	end)

	-- 3D Spatial Water Ambience attached strictly to shoreline FishingArea water parts (silent inland!)
	local function attachShoreAmbience(part: Instance)
		if not part:IsA("BasePart") or part:FindFirstChild("HarborWaterAmbience") then
			return
		end
		local amb = Instance.new("Sound")
		amb.Name = "HarborWaterAmbience"
		amb.SoundId = "rbxasset://sounds/action_swim.mp3"
		amb.Looped = true
		amb.PlaybackSpeed = 0.58
		amb.Volume = if isMusicMuted then 0 else 0.14
		amb.RollOffMode = Enum.RollOffMode.Linear
		amb.RollOffMinDistance = 10
		amb.RollOffMaxDistance = 40
		amb.Parent = part
		pcall(function()
			amb:Play()
		end)
		table.insert(waterAmbienceSounds, amb)
	end
	for _, area in ipairs(CollectionService:GetTagged("FishingArea")) do
		attachShoreAmbience(area)
	end
	CollectionService:GetInstanceAddedSignal("FishingArea"):Connect(attachShoreAmbience)

	-- Server-approved Robux Checkout Prompts (VIP Dev Product & Extra Counter Slot Game Pass)
	Net.get("PromptProductPurchase").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and tonumber(payload.productId) and payload.productId > 0 then
			pcall(function()
				MarketplaceService:PromptProductPurchase(localPlayer, payload.productId)
			end)
		end
	end)

	Net.get("PromptPassPurchase").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and tonumber(payload.passId) and payload.passId > 0 then
			pcall(function()
				MarketplaceService:PromptGamePassPurchase(localPlayer, payload.passId)
			end)
		end
	end)
end

return EffectsController
