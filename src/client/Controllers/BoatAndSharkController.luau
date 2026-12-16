--!strict

-- Client Controller for Coral Bay, Sharks & Boats (updated for design.md):
-- • Fixes stale $600 Rowboat text -> reads live BoatsConfig.ById.Rowboat prices!
-- • One-time Shark tutorial popup persisted via seenHints (re-openable in Settings!) with "WHERE'S THE SHOP?" guide path (NO teleport!)
-- • Big thumb-friendly Auto-Sail controls + Return Home button while on Coral Bay
-- • Routes Achievements & Shark Warnings cleanly to ToastQueue / Overlays layer (DisplayOrder = 35, DeviceSafeInsets)

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Palette = require(Shared.Config.Palette)
local BoatsConfig = require(Shared.Config.Boats)
local HarborConfig = require(Shared.Config.Harbor)
local WeatherConfig = require(Shared.Config.Weather)
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local Progression = require(Shared.Config.Progression)
local PerfConfig = require(Shared.Config.PerfConfig)
local CompassLandmarks = require(Shared.Config.CompassLandmarks)
local ShipwrightsConfig = require(Shared.Config.Shipwrights)
local Format = require(Shared.Util.Format)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
local BoatBuilder = require(Shared.Util.BoatBuilder)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)
local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
local SharkModelBuilder = require(Shared.Util.SharkModelBuilder)
local SharkNavigation = require(Shared.Util.SharkNavigation)

local State = require(script.Parent.Parent.State)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)
local ToastQueue = require(script.Parent.Parent.UI.ToastQueue)
local UIState = require(script.Parent.Parent.UI.UIState)
local RareSaleGuard = require(script.Parent.Parent.UI.RareSaleGuard)
local EffectsController = require(script.Parent.EffectsController)
local QuestController = require(script.Parent.QuestController)
local BoatMotionController = require(script.Parent.BoatMotionController)

local localPlayer = Players.LocalPlayer

local BoatAndSharkController = {}

local fxFolder: Folder
local overlayGui: ScreenGui

local sharkPopup: Frame
local sharkPopupTitle: TextLabel
local sharkPopupBody: TextLabel

local leftBoostBtn: TextButton
local leftBoostFill: Frame
local leftBoostIcon: ViewportFrame
local leftBoostIconScale: UIScale
local leftBoostStroke: UIStroke
local leftBoostScale: UIScale
local boostCluster: Frame
local boostTitleLbl: TextLabel
local boostPctLbl: TextLabel
local pcSpeedoPill: Frame
local pcSpeedoStroke: UIStroke
local pcSpeedoLbl: TextLabel
local compassRibbonStroke: UIStroke? = nil
local wasInMessinaApproach = false
local wasBoostFull = true
local boatLightToggleBtn: TextButton
local boatLightStroke: UIStroke
local currentBoatLightsOn = false
local deliverCourierBtn: TextButton
local deliverCourierStroke: UIStroke
local deliverCourierLbl: TextLabel
local deliverCourierCooldownEndsAt = 0
local compassOrbitContainer: Frame
local compassRibbonClip: Frame
local compassCardinals: { { deg: number, lbl: TextLabel, tick: Frame } } = {}
local compassHarborPin: Frame
local compassDeepPin: Frame
local compassMessinaPin: Frame
local compassHarborLbl: TextLabel
local compassDeepLbl: TextLabel
local compassMessinaLbl: TextLabel
local compassPinsById: { [string]: { pin: Frame, lbl: TextLabel, info: CompassLandmarks.CompassLandmarkInfo } } = {}
local compassShipwrightPin: Frame
local compassShipwrightLbl: TextLabel
local currentBoatLocation = "Home"
local currentBoatName = "YOUR BOAT"
local currentBoatId = "Rowboat"
local currentBoatHasBoost = false
local isBoatDriver = false
local isSeatedInBoat = false
local wasInMythicZone = false
local wasInMessinaZone = false
local messinaColorCorr: ColorCorrectionEffect? = nil
local activeModularBiomeId: string? = nil
local modularColorCorr: ColorCorrectionEffect? = nil
local activeLuckPocketId: string? = nil
local lastLockedWarnAt = 0
local lastWhirlpoolWarnAt = 0
local lastTreasureShimmerAt = 0
local wasInDeepOcean = false
local wasInDeepHotspot = false
local mythicColorCorr: ColorCorrectionEffect? = nil
local deepOceanColorCorr: ColorCorrectionEffect? = nil
local underwaterColorCorr: ColorCorrectionEffect? = nil
local underwaterBlur: BlurEffect? = nil
local underwaterMuffle: EqualizerSoundEffect? = nil
local wasUnderwater = false
local baseAtmoDensity: number? = nil
local baseAtmoHaze: number? = nil
local baseAtmoColor: Color3? = nil
local baseAtmoDecay: Color3? = nil

local hotSpotModel: Model? = nil
local deepHotspotPositions: { Vector3 } = {}
local deepHotspotModels: { Model } = {}
local ambientSharks: { {
	model: Model?,
	swimRig: VoxelFishEngine.FastSwimRig?,
	wakeTrail: Trail?,
	glowLights: { PointLight }?,
	species: string,
	scale: number,
	swimFreqMult: number,
	center: Vector3,
	radius: number,
	speed: number,
	angle: number,
	parked: boolean,
} } = {}

-- Dynamic Regional Open-Water Stalker Shark (GreatWhite / MessinaHammerhead / TigerShark / BullShark / AbyssalMako):
-- Emerges behind boats sailing in open sea (>= 420m from Harbor, strictly outside safe island waters),
-- TAILGATES their wake (velocity-compensated for fast boosted boats!), FLANKS smoothly on reverse, CIRCLES stopped boats,
-- and DIVES AWAY along the outward island normal if either the boat or shark approaches ANY island shoreline/cliff!
type StalkerStateName = "Hidden" | "Emerging" | "Tailgating" | "Flanking" | "Circling" | "Diving"
local stalker = {
	state = "Hidden" :: StalkerStateName,
	species = "GreatWhite",
	swimFreqMult = 1.0,
	model = nil :: Model?,
	swimRig = nil :: VoxelFishEngine.FastSwimRig?,
	glowLights = nil :: { PointLight }?,
	pos = Vector3.zero,
	heading = Vector3.new(0, 0, -1),
	diveAwayDir = nil :: Vector3?,
	orbitAngle = 0,
	circleElapsed = 0,
	flankSide = 1,
	flankTimer = 0,
	bankRoll = 0,
	lastFlankSplash = 0,
	emergeY = -8.0,
	cooldownUntil = 0,
	lastTailgateToast = 0,
	lastCircleToast = 0,
}

-- Angular-rate-limited horizontal heading turn: guarantees the Great White Shark ALWAYS carves realistic marine curves
-- and NEVER snaps 180 degrees backwards when a boat pulls back / reverses!
local function steerHeadingSmooth(curDir: Vector3, targetDir: Vector3, maxTurnRadPerSec: number, dt: number): (Vector3, number)
	local c = Vector3.new(curDir.X, 0, curDir.Z)
	local t = Vector3.new(targetDir.X, 0, targetDir.Z)
	if c.Magnitude < 0.001 then
		c = Vector3.new(0, 0, -1)
	else
		c = c.Unit
	end
	if t.Magnitude < 0.001 then
		return c, 0
	end
	t = t.Unit
	local dot = math.clamp(c:Dot(t), -1, 1)
	local crossY = c.X * t.Z - c.Z * t.X -- positive = clockwise around +Y
	local angle = math.atan2(crossY, dot)
	local maxStep = maxTurnRadPerSec * dt
	local step = math.clamp(angle, -maxStep, maxStep)
	local cosS = math.cos(step)
	local sinS = math.sin(step)
	local nextDir = Vector3.new(c.X * cosS - c.Z * sinS, 0, c.X * sinS + c.Z * cosS)
	if nextDir.Magnitude < 0.001 then
		nextDir = c
	else
		nextDir = nextDir.Unit
	end
	local turnRate = if dt > 0.0001 then (step / dt) else 0
	return nextDir, turnRate
end

local STALKER_ENGAGE_DIST = 420
local STALKER_DISENGAGE_DIST = 360

local function findPlayerActiveBoat(hrpPos: Vector3): Model?
	local boatsFolder = workspace:FindFirstChild("PlayerBoats")
	if not boatsFolder then
		return nil
	end
	local bestBoat: Model? = nil
	local bestDist = 28
	for _, b in ipairs(boatsFolder:GetChildren()) do
		if b:IsA("Model") and b.PrimaryPart then
			local d = (b.PrimaryPart.Position - hrpPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestBoat = b
			end
		end
	end
	return bestBoat
end

local function clearStalkerShark(cooldownSec: number?)
	if stalker.model and stalker.model.Parent then
		stalker.model:Destroy()
	end
	stalker.model = nil
	stalker.swimRig = nil
	stalker.glowLights = nil
	stalker.diveAwayDir = nil
	stalker.state = "Hidden"
	stalker.circleElapsed = 0
	if cooldownSec and cooldownSec > 0 then
		stalker.cooldownUntil = os.clock() + cooldownSec
	end
end

local function collectSharkLights(model: Model): { PointLight }
	local out: { PointLight } = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("PointLight") then
			table.insert(out, d)
		end
	end
	return out
end

local function setSharkLightsEnabled(lights: { PointLight }?, enabled: boolean)
	if not lights then
		return
	end
	for _, pl in ipairs(lights) do
		if pl.Parent and pl.Enabled ~= enabled then
			pl.Enabled = enabled
		end
	end
end

local function attachWaterlineWake(sharkModel: Model, scale: number, colorA: Color3?, colorB: Color3?): Trail?
	local core = sharkModel.PrimaryPart
	if not core then
		return nil
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "WakeLeft"
	a0.Position = Vector3.new(-0.95 * scale, 1.05 * scale, 0.4 * scale)
	a0.Parent = core

	local a1 = Instance.new("Attachment")
	a1.Name = "WakeRight"
	a1.Position = Vector3.new(0.95 * scale, 1.05 * scale, 0.4 * scale)
	a1.Parent = core

	local trail = Instance.new("Trail")
	trail.Name = "SharkFoamWake"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(colorA or Color3.fromRGB(228, 248, 255), colorB or Color3.fromRGB(82, 206, 244))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Lifetime = 1.1
	trail.MinLength = 0.25
	trail.LightEmission = 0.25
	trail.FaceCamera = false
	trail.Parent = core
	return trail
end

local function spawnAmbientSharks()
	-- Lazy proximity-streamed regional patrol sharks across all 5 predator territories:
	-- GreatWhite (Open Ocean), MessinaHammerhead (Messina Trench), TigerShark (El Nido channels),
	-- BullShark (Trading Island & South outer belt), and AbyssalMako (Far Deep Ocean)!
	-- Far sharks stay parked (Parent = nil) until the camera enters perfSpec.sharkCullDist + 100 studs!
	for _, orb in ipairs(SharkNavigation.AMBIENT_SHARK_ORBITS) do
		local meta = SharkModelBuilder.getMetadata(orb.species)
		table.insert(ambientSharks, {
			model = nil,
			swimRig = nil,
			wakeTrail = nil,
			glowLights = nil,
			species = orb.species,
			scale = meta.patrolScale,
			swimFreqMult = meta.swimFreqMult,
			center = orb.center,
			radius = orb.radius,
			speed = orb.speed,
			angle = orb.angle,
			parked = true,
		})
	end

	local sharkFrame = 0
	RunService.RenderStepped:Connect(function(dt)
		sharkFrame += 1
		local tNow = os.clock()
		local perfTier = PerfConfig.getTier(localPlayer)
		local perfSpec = PerfConfig.getSpec(perfTier)
		local maxSharkDist = perfSpec.sharkCullDist
		local spawnDist = maxSharkDist + 90
		local parkDist = maxSharkDist + 165
		local maxWakeDist = if perfTier >= 2 then 0 elseif perfTier == 1 then 120 else 180
		local allowSharkGlow = (perfTier < 2)
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local vpSize = if cam then cam.ViewportSize else Vector2.zero

		for idx, s in ipairs(ambientSharks) do
			local dist = if camPos then (camPos - s.center).Magnitude else math.huge

			-- Lazy proximity streaming: park distant sharks out of Workspace so 27 regional sharks cost zero GPU afar!
			if dist > parkDist then
				if s.model and not s.parked then
					s.model.Parent = nil
					s.parked = true
				end
				continue
			elseif dist <= spawnDist and (not s.model or s.parked) then
				if not s.model then
					local meta = SharkModelBuilder.getMetadata(s.species)
					local built = SharkModelBuilder.build(s.species, s.scale)
					built.Name = "Ambient_" .. s.species .. "_" .. tostring(idx)
					s.model = built
					s.swimRig = VoxelFishEngine.rigForFastSwimming(built)
					s.wakeTrail = attachWaterlineWake(built, s.scale, meta.wakeColorA, meta.wakeColorB)
					s.glowLights = collectSharkLights(built)
				end
				if s.model and s.parked then
					s.model.Parent = fxFolder
					s.parked = false
				end
			end

			if s.model and not s.parked and s.model.Parent then
				setSharkLightsEnabled(s.glowLights, allowSharkGlow and dist <= maxSharkDist)
				if dist > maxSharkDist then
					if s.wakeTrail and s.wakeTrail.Enabled then
						s.wakeTrail.Enabled = false
					end
					continue
				end
				if s.wakeTrail then
					local wantWake = (dist <= maxWakeDist)
					if s.wakeTrail.Enabled ~= wantWake then
						s.wakeTrail.Enabled = wantWake
					end
				end
				local stepDiv = if perfTier >= 3 then 4 elseif perfTier == 2 then 3 elseif perfTier == 1 then 2 elseif dist > 150 then 2 else 1
				if ((sharkFrame + idx) % stepDiv) ~= 0 then
					continue
				end
				if cam and vpSize.X > 0 and dist > 75 then
					local vp, inFront = cam:WorldToViewportPoint(s.center)
					if (not inFront and vp.Z > 45) or vp.X < -220 or vp.X > (vpSize.X + 220) then
						continue
					end
				end
				s.angle += s.speed * dt * stepDiv
				local x = s.center.X + math.cos(s.angle) * s.radius
				local z = s.center.Z + math.sin(s.angle) * s.radius
				local stepA = if s.speed > 0 then 0.12 else -0.12
				local nx = s.center.X + math.cos(s.angle + stepA) * s.radius
				local nz = s.center.Z + math.sin(s.angle + stepA) * s.radius
				local bobY = s.center.Y + math.sin(tNow * 2.2 + idx) * 0.18
				local pos = Vector3.new(x, bobY, z)
				local swayYaw = math.sin(tNow * 4.2 + idx) * math.rad(4)
				local bankRoll = (if s.speed > 0 then -1 else 1) * math.rad(6)
				local cf = CFrame.lookAt(pos, Vector3.new(nx, bobY, nz)) * CFrame.Angles(0, swayYaw, bankRoll)
				if s.swimRig then
					VoxelFishEngine.stepFastSwim(s.swimRig, cf, tNow, idx, 6.0 * s.swimFreqMult, math.rad(18), false)
				else
					s.model:PivotTo(cf)
				end
			end
		end

		-- Dynamic Regional Open-Water Stalker Shark (Terrain- & Island-Aware! Never follows or dives through islands!)
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local boatsFolder = workspace:FindFirstChild("PlayerBoats")
		local seatedInBoat = hum ~= nil and hum.SeatPart ~= nil and boatsFolder ~= nil and hum.SeatPart:IsDescendantOf(boatsFolder)
		local onBoatNow = if char then (char:GetAttribute("OnBoat") == true or isSeatedInBoat or seatedInBoat) else false
		local activeBoat = if hrp and onBoatNow then findPlayerActiveBoat(hrp.Position) else nil
		local boatHull = if activeBoat then activeBoat.PrimaryPart else nil
		local shouldStalk = false
		local boatNearIslandNorm: Vector3? = nil
		if boatHull then
			local distHarbor = ZonesConfig.distanceFromHarbor(boatHull.Position)
			local safeIsland = SharkNavigation.isInSafeIslandWater(boatHull.Position)
			local nearLand, landNorm = SharkNavigation.isOverIslandLand(boatHull.Position, 36)
			boatNearIslandNorm = landNorm
			local threshold = if stalker.state == "Hidden" then STALKER_ENGAGE_DIST else STALKER_DISENGAGE_DIST
			shouldStalk = (not safeIsland) and (not nearLand) and distHarbor >= threshold
		end

		if stalker.state == "Hidden" then
			if shouldStalk and boatHull and tNow >= stalker.cooldownUntil then
				local fwd = Vector3.new(boatHull.CFrame.LookVector.X, 0, boatHull.CFrame.LookVector.Z)
				if fwd.Magnitude < 0.01 then fwd = Vector3.new(0, 0, -1) else fwd = fwd.Unit end
				local trailDist = boatHull.Size.Z * 0.5 + 16.5
				local startP = Vector3.new(boatHull.Position.X, -7.8, boatHull.Position.Z) - fwd * trailDist

				-- Never spawn Stalker Shark inside an island or behind a cliff!
				local startBlocked = SharkNavigation.isOverIslandLand(startP, 24)
					or SharkNavigation.isInSafeIslandWater(startP)
					or not SharkNavigation.hasClearWaterPath(startP, boatHull.Position)
				if not startBlocked then
					local species = SharkNavigation.resolveSharkSpecies(boatHull.Position)
					local meta = SharkModelBuilder.getMetadata(species)
					local shark = SharkModelBuilder.build(species, meta.stalkerScale)
					shark.Name = "Stalker_" .. species
					local sr = VoxelFishEngine.rigForFastSwimming(shark)
					local wake = attachWaterlineWake(shark, meta.stalkerScale, meta.wakeColorA, meta.wakeColorB)
					if wake and perfTier >= 2 then
						wake.Enabled = false
					end
					local sLights = collectSharkLights(shark)
					setSharkLightsEnabled(sLights, allowSharkGlow)
					shark.Parent = fxFolder

					stalker.species = species
					stalker.swimFreqMult = meta.swimFreqMult
					stalker.model = shark
					stalker.swimRig = sr
					stalker.glowLights = sLights
					stalker.pos = startP
					stalker.heading = fwd
					stalker.diveAwayDir = nil
					stalker.emergeY = -7.8
					stalker.circleElapsed = 0
					stalker.state = "Emerging"
					shark:PivotTo(CFrame.lookAt(startP, startP + fwd))
					workspace:SetAttribute("_ClientStalkerSharkState", "Emerging")

					if (tNow - stalker.lastTailgateToast) > 45 then
						stalker.lastTailgateToast = tNow
						ToastQueue.push({
							text = meta.stalkerToast,
							color = Palette.Colors.DangerAlert,
							duration = 3.2,
							channel = "Center",
							priority = "High",
							mergeKey = "StalkerSharkTailgate",
						})
					end
				end
			end
		elseif stalker.model and stalker.model.Parent then
			setSharkLightsEnabled(stalker.glowLights, allowSharkGlow)
			local safeDt = math.min(dt, 0.05)

			-- Continuous island & cliff obstacle guard on the SHARK'S OWN position + 26-stud lookahead raycast!
			if stalker.state ~= "Diving" then
				local sharkOverLand, sharkLandNorm = SharkNavigation.isOverIslandLand(stalker.pos, 24)
				local sharkInSafe = SharkNavigation.isInSafeIslandWater(stalker.pos)
				local rayBlocked, rayNorm = false, nil :: Vector3?
				if (sharkFrame % 3) == 0 then
					rayBlocked, rayNorm = SharkNavigation.raycastWaterObstacle(stalker.pos, stalker.heading, 26)
				end
				if (not shouldStalk) or sharkOverLand or sharkInSafe or rayBlocked then
					stalker.state = "Diving"
					stalker.diveAwayDir = sharkLandNorm or rayNorm or boatNearIslandNorm or (-stalker.heading)
					workspace:SetAttribute("_ClientStalkerSharkState", "Diving")
				end
			end

			if stalker.state == "Diving" then
				-- Turn smoothly AWAY from any island/cliff along diveAwayDir while plunging into deep water (never dive into land!)
				stalker.emergeY -= safeDt * 7.2
				local awayDir = stalker.diveAwayDir or stalker.heading
				local nextH, turnRate = steerHeadingSmooth(stalker.heading, awayDir, 4.4, safeDt)
				stalker.heading = nextH
				stalker.bankRoll += (math.clamp(-turnRate * 0.22, -math.rad(22), math.rad(22)) - stalker.bankRoll) * math.min(1, safeDt * 6.0)
				local stepPos = stalker.pos + stalker.heading * (safeDt * 20)
				-- Never step further into an island AABB even while submerging
				local stillLand, pushN = SharkNavigation.isOverIslandLand(stepPos, 18)
				if stillLand and pushN then
					stepPos = stalker.pos + pushN * (safeDt * 18)
				end
				stalker.pos = Vector3.new(stepPos.X, stalker.emergeY, stepPos.Z)
				local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(math.rad(-24), 0, stalker.bankRoll)
				if stalker.swimRig then
					VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 6.8 * stalker.swimFreqMult, math.rad(18), false)
				else
					stalker.model:PivotTo(cf)
				end
				if stalker.emergeY <= -10.5 then
					clearStalkerShark(2.5)
					workspace:SetAttribute("_ClientStalkerSharkState", "Hidden")
				end
			elseif boatHull then
				local bPos = boatHull.Position
				local bVel = boatHull.AssemblyLinearVelocity
				local boatSpeed = Vector3.new(bVel.X, 0, bVel.Z).Magnitude
				local bFwd = Vector3.new(boatHull.CFrame.LookVector.X, 0, boatHull.CFrame.LookVector.Z)
				if bFwd.Magnitude < 0.01 then bFwd = Vector3.new(0, 0, -1) else bFwd = bFwd.Unit end
				local bRight = Vector3.new(boatHull.CFrame.RightVector.X, 0, boatHull.CFrame.RightVector.Z)
				if bRight.Magnitude < 0.01 then bRight = Vector3.new(1, 0, 0) else bRight = bRight.Unit end
				local signedBoatSpeed = bVel.X * bFwd.X + bVel.Z * bFwd.Z
				local isReversing = signedBoatSpeed < -1.1
				local boatHalfW = math.max(3.5, boatHull.Size.X * 0.5)
				local boatHalfL = math.max(6.0, boatHull.Size.Z * 0.5)

				-- Prevent shark from ever clipping inside the hull footprint OR brushing an island shore
				local function clampOutsideHull(candPos: Vector3): Vector3
					local rel = Vector3.new(candPos.X - bPos.X, 0, candPos.Z - bPos.Z)
					local locX = rel:Dot(bRight)
					local locZ = rel:Dot(bFwd)
					local minX = boatHalfW + 6.8
					local minZ = boatHalfL + 7.2
					local normSq = (locX / minX) ^ 2 + (locZ / minZ) ^ 2
					local outPos = candPos
					if normSq < 1.0 then
						local pushScale = 1.0 / math.max(0.15, math.sqrt(normSq))
						locX *= pushScale
						locZ *= pushScale
						outPos = Vector3.new(bPos.X + bRight.X * locX + bFwd.X * locZ, candPos.Y, bPos.Z + bRight.Z * locX + bFwd.Z * locZ)
					end
					local hitLand, landNorm = SharkNavigation.isOverIslandLand(outPos, 24)
					if hitLand and landNorm then
						outPos = Vector3.new(outPos.X + landNorm.X * 6.0, outPos.Y, outPos.Z + landNorm.Z * 6.0)
					end
					return outPos
				end

				if stalker.state == "Emerging" then
					stalker.emergeY = math.min(-0.45, stalker.emergeY + safeDt * 5.8)
					local trailDist = boatHalfL + 15.0
					local targetXZ = Vector3.new(bPos.X, stalker.emergeY, bPos.Z) - bFwd * trailDist
					-- Velocity-compensated pursuit so fast boosted boats don't leave emerging shark rubberbanding behind
					local advPos = stalker.pos + Vector3.new(bVel.X, 0, bVel.Z) * safeDt
					stalker.pos = advPos:Lerp(targetXZ, math.min(1, safeDt * 4.5))
					local nextH, turnRate = steerHeadingSmooth(stalker.heading, bFwd, 3.2, safeDt)
					stalker.heading = nextH
					stalker.bankRoll += (math.clamp(-turnRate * 0.24, -math.rad(20), math.rad(20)) - stalker.bankRoll) * math.min(1, safeDt * 6.0)
					local risePitch = math.rad(14 * math.clamp((-0.45 - stalker.emergeY) / 7.0, 0, 1))
					local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(risePitch, 0, stalker.bankRoll)
					if stalker.swimRig then
						VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 7.8 * stalker.swimFreqMult, math.rad(22), false)
					else
						stalker.model:PivotTo(cf)
					end
					if stalker.emergeY >= -0.46 then
						if isReversing then
							local relSide = Vector3.new(stalker.pos.X - bPos.X, 0, stalker.pos.Z - bPos.Z):Dot(bRight)
							stalker.flankSide = if relSide >= 0 then 1 else -1
							stalker.flankTimer = 0
							stalker.state = "Flanking"
						elseif boatSpeed <= 2.5 then
							stalker.state = "Circling"
							stalker.orbitAngle = math.atan2(stalker.pos.Z - bPos.Z, stalker.pos.X - bPos.X)
							stalker.circleElapsed = 0
						else
							stalker.state = "Tailgating"
						end
						workspace:SetAttribute("_ClientStalkerSharkState", stalker.state)
					end
				elseif stalker.state == "Tailgating" then
					if isReversing then
						local relSide = Vector3.new(stalker.pos.X - bPos.X, 0, stalker.pos.Z - bPos.Z):Dot(bRight)
						stalker.flankSide = if relSide >= 0 then 1 else -1
						stalker.flankTimer = 0
						stalker.state = "Flanking"
						workspace:SetAttribute("_ClientStalkerSharkState", "Flanking")
						if (tNow - stalker.lastFlankSplash) > 1.4 then
							stalker.lastFlankSplash = tNow
							EffectsController.spawnSplash(stalker.pos + Vector3.new(0, 0.75, 0), 1.9)
							EffectsController.playSoundAt("Splash", stalker.pos, { pitch = 0.78, volume = 0.42 })
						end
					elseif boatSpeed <= 2.2 then
						stalker.state = "Circling"
						stalker.orbitAngle = math.atan2(stalker.pos.Z - bPos.Z, stalker.pos.X - bPos.X)
						stalker.circleElapsed = 0
						workspace:SetAttribute("_ClientStalkerSharkState", "Circling")
						if (tNow - stalker.lastCircleToast) > 35 then
							stalker.lastCircleToast = tNow
							ToastQueue.push({
								text = "🦈 Shark circling your boat — don't fall in!",
								color = Palette.Colors.DangerAlert,
								duration = 2.6,
								priority = "High",
								mergeKey = "StalkerSharkCircle",
							})
						end
					else
						local trailDist = boatHalfL + 13.5 + math.clamp(boatSpeed * 0.08, 0, 6.0)
						local weave = math.sin(tNow * 1.65) * 2.8
						local bobY = -0.45 + math.sin(tNow * 2.8) * 0.16
						local targetPos = clampOutsideHull(Vector3.new(bPos.X, bobY, bPos.Z) - bFwd * trailDist + bRight * weave)
						local prevPos = stalker.pos
						-- Velocity-compensated wake tracking: carries shark smoothly with fast boosted hulls instead of lagging backward!
						local carriedPos = Vector3.new(stalker.pos.X + bVel.X * safeDt, bobY, stalker.pos.Z + bVel.Z * safeDt)
						stalker.pos = carriedPos:Lerp(targetPos, math.min(1, safeDt * 5.2))
						local moveDir = Vector3.new(stalker.pos.X - prevPos.X, 0, stalker.pos.Z - prevPos.Z)
						local aimDir = if moveDir.Magnitude > 0.04 and moveDir:Dot(bFwd) > -0.2 then moveDir.Unit else bFwd
						local nextH, turnRate = steerHeadingSmooth(stalker.heading, aimDir, 3.6, safeDt)
						stalker.heading = nextH
						stalker.bankRoll += (math.clamp(-turnRate * 0.22, -math.rad(20), math.rad(20)) - stalker.bankRoll) * math.min(1, safeDt * 7.0)
						local swayYaw = math.sin(tNow * 5.2) * math.rad(4.2)
						local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(0, swayYaw, stalker.bankRoll)
						local tailFreq = (7.4 + math.clamp(boatSpeed * 0.06, 0, 3.8)) * stalker.swimFreqMult
						if stalker.swimRig then
							VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, tailFreq, math.rad(24), false)
						else
							stalker.model:PivotTo(cf)
						end
					end
				elseif stalker.state == "Flanking" then
					stalker.flankTimer += safeDt
					if signedBoatSpeed > 2.2 then
						stalker.state = "Tailgating"
						workspace:SetAttribute("_ClientStalkerSharkState", "Tailgating")
					elseif not isReversing and boatSpeed <= 2.0 and stalker.flankTimer >= 0.55 then
						stalker.state = "Circling"
						stalker.orbitAngle = math.atan2(stalker.pos.Z - bPos.Z, stalker.pos.X - bPos.X)
						stalker.circleElapsed = 0
						workspace:SetAttribute("_ClientStalkerSharkState", "Circling")
					else
						local sweepAlpha = math.clamp(stalker.flankTimer / 1.4, 0, 1)
						local latOffset = boatHalfW + 11.2 + math.sin(tNow * 2.4) * 1.4
						local alongOffset = -boatHalfL * 0.65 + sweepAlpha * (boatHalfL * 1.15)
						local bobY = -0.32 + math.sin(tNow * 3.6) * 0.22
						local targetPos = clampOutsideHull(
							Vector3.new(bPos.X, bobY, bPos.Z)
								+ bRight * (stalker.flankSide * latOffset)
								+ bFwd * alongOffset
						)
						local toTarget = Vector3.new(targetPos.X - stalker.pos.X, 0, targetPos.Z - stalker.pos.Z)
						local desiredDir = if toTarget.Magnitude > 1.2 then toTarget.Unit else bFwd
						local nextH, turnRate = steerHeadingSmooth(stalker.heading, desiredDir, 3.4, safeDt)
						stalker.heading = nextH

						local swimSpd = math.max(22, math.abs(signedBoatSpeed) * 1.35 + 14)
						local stepPos = stalker.pos + stalker.heading * (swimSpd * safeDt)
						stepPos = stepPos:Lerp(targetPos, math.min(1, safeDt * 2.8))
						stalker.pos = clampOutsideHull(Vector3.new(stepPos.X, bobY, stepPos.Z))

						local targetBank = math.clamp(-turnRate * 0.28 + stalker.flankSide * math.rad(-14) * (1 - sweepAlpha * 0.5), -math.rad(26), math.rad(26))
						stalker.bankRoll += (targetBank - stalker.bankRoll) * math.min(1, safeDt * 7.5)
						local divePitch = math.rad(-5.5 * math.sin(sweepAlpha * math.pi))
						local swayYaw = math.sin(tNow * 7.2) * math.rad(5.0)
						local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(divePitch, swayYaw, stalker.bankRoll)
						if stalker.swimRig then
							VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 11.4 * stalker.swimFreqMult, math.rad(29), false)
						else
							stalker.model:PivotTo(cf)
						end
					end
				elseif stalker.state == "Circling" then
					if isReversing then
						local relSide = Vector3.new(stalker.pos.X - bPos.X, 0, stalker.pos.Z - bPos.Z):Dot(bRight)
						stalker.flankSide = if relSide >= 0 then 1 else -1
						stalker.flankTimer = 0
						stalker.state = "Flanking"
						workspace:SetAttribute("_ClientStalkerSharkState", "Flanking")
						if (tNow - stalker.lastFlankSplash) > 1.4 then
							stalker.lastFlankSplash = tNow
							EffectsController.spawnSplash(stalker.pos + Vector3.new(0, 0.75, 0), 1.8)
						end
					elseif signedBoatSpeed > 3.2 then
						stalker.state = "Tailgating"
						stalker.circleElapsed = 0
						workspace:SetAttribute("_ClientStalkerSharkState", "Tailgating")
					else
						stalker.circleElapsed += safeDt
						local baseRad = math.max(boatHalfW, boatHalfL) + 9.0
						local tightAlpha = math.clamp(stalker.circleElapsed / 10.0, 0, 1)
						local radius = baseRad - tightAlpha * 4.2
						local angSpeed = 0.56 + tightAlpha * 0.18
						stalker.orbitAngle += angSpeed * safeDt
						local bobY = -0.42 + math.sin(tNow * 2.4) * 0.18
						local targetX = bPos.X + math.cos(stalker.orbitAngle) * radius
						local targetZ = bPos.Z + math.sin(stalker.orbitAngle) * radius
						local targetPos = clampOutsideHull(Vector3.new(targetX, bobY, targetZ))
						stalker.pos = stalker.pos:Lerp(targetPos, math.min(1, safeDt * 5.2))
						local tangDir = Vector3.new(-math.sin(stalker.orbitAngle), 0, math.cos(stalker.orbitAngle)).Unit
						local nextH, turnRate = steerHeadingSmooth(stalker.heading, tangDir, 3.8, safeDt)
						stalker.heading = nextH
						local targetBank = math.clamp(math.rad(-10) - turnRate * 0.16, -math.rad(20), math.rad(8))
						stalker.bankRoll += (targetBank - stalker.bankRoll) * math.min(1, safeDt * 6.5)
						local swayYaw = math.sin(tNow * 4.6) * math.rad(4.0)
						local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(0, swayYaw, stalker.bankRoll)
						if stalker.swimRig then
							VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 6.8 * stalker.swimFreqMult, math.rad(20), false)
						else
							stalker.model:PivotTo(cf)
						end
					end
				end
			end
		else
			stalker.state = "Hidden"
		end

		-- Animate rotating glowing cyan & gold rune rings above Poseidon's Sanctuary (MythicZoneIsland)!
		local mythicIsland = workspace:FindFirstChild("MythicZoneIsland")
		if mythicIsland then
			local ringOuter = mythicIsland:FindFirstChild("MythicRuneRingOuter")
			local ringInner = mythicIsland:FindFirstChild("MythicRuneRingInner")
			if ringOuter and ringOuter:IsA("BasePart") then
				ringOuter.CFrame = CFrame.new(ringOuter.Position) * CFrame.Angles(0, tNow * 0.45, math.rad(90))
			end
			if ringInner and ringInner:IsA("BasePart") then
				ringInner.CFrame = CFrame.new(ringInner.Position) * CFrame.Angles(math.sin(tNow * 0.9) * 0.12, -tNow * 0.85, math.rad(90))
			end
		end

		-- Animate Straits of Messina: 12 360° Charybdis Whirlpools (distance-culled, 10s Surge/Lull foam modulation), Faro Point Lighthouse Beam
		local messinaRoot = workspace:FindFirstChild("MessinaStraitsZone")
		if messinaRoot then
			local cam = workspace.CurrentCamera
			local camPos = if cam then cam.CFrame.Position else nil
			local period = math.max(1, ZonesConfig.MessinaStraits.TidalPeriodSeconds or 10)
			local sWave = math.sin((workspace:GetServerTimeNow() / period) * math.pi * 2)
			local surge01 = (sWave + 1) * 0.5
			local weatherCurMult = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear")).currentMult
			local surgeMult = (0.85 + 0.50 * surge01) * weatherCurMult

			local wpFolder = messinaRoot:FindFirstChild("MessinaWhirlpools")
			if wpFolder then
				for _, vModel in ipairs(wpFolder:GetChildren()) do
					local dir = if vModel:GetAttribute("Clockwise") == false then -1 else 1
					local vx = tonumber(vModel:GetAttribute("CenterX"))
					local vz = tonumber(vModel:GetAttribute("CenterZ"))
					local distSq = 0
					local isNearBeam = true
					local isNearMist = true
					if camPos and vx and vz then
						local dx = camPos.X - vx
						local dz = camPos.Z - vz
						distSq = dx * dx + dz * dz
						isNearBeam = distSq <= (950 * 950)
						isNearMist = distSq <= (480 * 480)
					end

					for _, child in ipairs(vModel:GetChildren()) do
						if child:IsA("BasePart") then
							for _, sub in ipairs(child:GetChildren()) do
								if sub:IsA("ParticleEmitter") then
									sub.Enabled = isNearMist
								elseif sub:IsA("Beam") then
									sub.Enabled = isNearBeam
									if isNearBeam then
										local baseW = tonumber(sub:GetAttribute("BaseWidth0")) or 3.2
										sub.Width0 = baseW * (0.72 + 0.36 * surge01)
									end
								elseif sub:IsA("Attachment") then
									local sRad = tonumber(sub:GetAttribute("SpiralRad"))
									local sAng0 = tonumber(sub:GetAttribute("SpiralAng0"))
									local sRate = tonumber(sub:GetAttribute("SpiralRate"))
									if isNearBeam and sRad and sAng0 and sRate then
										local a = sAng0 + tNow * sRate * dir * surgeMult
										sub.Position = Vector3.new(math.cos(a) * sRad, 0.08, math.sin(a) * sRad)
									end
								end
							end
						end
					end
				end
			end

			local capo = messinaRoot:FindFirstChild("CapoPeloro")
			local lhPivot = if capo then capo:FindFirstChild("LighthouseBeamPivot", true) else nil
			if lhPivot and lhPivot:IsA("BasePart") then
				lhPivot.CFrame = CFrame.new(lhPivot.Position) * CFrame.Angles(0, tNow * 0.65, 0)
			end
		end

		-- Zero-Part Realistic Underwater Camera Atmosphere + Muffled Audio + Plunge Cue (when camera dips below Y = 0.25)
		local camNow = workspace.CurrentCamera
		local isSubmerged = if camNow then camNow.CFrame.Position.Y < 0.25 else false
		if isSubmerged ~= wasUnderwater then
			wasUnderwater = isSubmerged
			EffectsController.playSound("Splash")
			if not underwaterColorCorr then
				local cc = Instance.new("ColorCorrectionEffect")
				cc.Name = "UnderwaterColorCorr"
				cc.TintColor = Color3.fromRGB(78, 172, 212)
				cc.Brightness = -0.08
				cc.Contrast = 0.08
				cc.Saturation = -0.10
				cc.Enabled = false
				cc.Parent = Lighting
				underwaterColorCorr = cc
			end
			if not underwaterBlur then
				local bl = Instance.new("BlurEffect")
				bl.Name = "UnderwaterBlur"
				bl.Size = 5
				bl.Enabled = false
				bl.Parent = Lighting
				underwaterBlur = bl
			end
			if not underwaterMuffle then
				local eq = Instance.new("EqualizerSoundEffect")
				eq.Name = "UnderwaterAudioMuffle"
				eq.HighGain = -22
				eq.MidGain = -6
				eq.LowGain = 2
				eq.Enabled = false
				eq.Parent = SoundService
				underwaterMuffle = eq
			end
			if underwaterColorCorr then
				underwaterColorCorr.Enabled = isSubmerged
			end
			if underwaterBlur then
				underwaterBlur.Enabled = isSubmerged
			end
			if underwaterMuffle then
				underwaterMuffle.Enabled = isSubmerged
			end
			Lighting:SetAttribute("_CameraUnderwater", isSubmerged)
			local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
			if atmo and isSubmerged then
				atmo.Density = 0.68
				atmo.Haze = 6.5
				atmo.Color = Color3.fromRGB(16, 68, 98)
				atmo.Decay = Color3.fromRGB(8, 28, 48)
			end
		end

		-- Storm -> Calm Trench camera turbulence when fighting the 360° Charybdis Maelstrom
		local lpChar = localPlayer.Character
		local lpHum = if lpChar then lpChar:FindFirstChildOfClass("Humanoid") else nil
		if lpHum and isSeatedInBoat then
			local boatsF = workspace:FindFirstChild("PlayerBoats")
			local myB = if boatsF then boatsF:FindFirstChild("Boat_" .. tostring(localPlayer.UserId)) else nil
			local wpInt = if myB then tonumber(myB:GetAttribute("WhirlpoolIntensity")) or 0 else 0
			if wpInt >= 0.20 then
				local shake = wpInt * 0.35
				lpHum.CameraOffset = Vector3.new(math.sin(tNow * 23) * shake, math.cos(tNow * 19) * shake * 0.7, 0)
			elseif lpHum.CameraOffset.Magnitude > 0.01 then
				lpHum.CameraOffset = Vector3.zero
			end
		end
	end)
end

-- LOS-validated & mid-charge-abortable breaching regional Shark attack animation:
-- • Picks an unobstructed open-water approach via SharkNavigation.findClearAttackOrigin (NEVER spawns inside cliffs/islands!)
-- • Every frame checks if the victim climbed onto land/boat/safe water OR if solid island geometry blocks the path;
--   if blocked or escaped, immediately veers off & dives downward with a splash instead of swimming through land!
local function animateSharkCharge(targetPos: Vector3, duration: number, startOrigin: Vector3?, species: string?)
	local sp = species or SharkNavigation.resolveSharkSpecies(targetPos)
	local lpChar = localPlayer.Character
	local ignoreList: { Instance }? = if lpChar then { lpChar } else nil
	local startPos = SharkNavigation.findClearAttackOrigin(targetPos, startOrigin, 26, ignoreList)
	if not startPos then
		-- Victim is boxed in by solid island land/cliffs — suppress clip-through attack cleanly!
		return
	end

	local meta = SharkModelBuilder.getMetadata(sp)
	local shark = SharkModelBuilder.build(sp, meta.chargeScale)
	shark.Name = "Charging_" .. sp
	local tailWag = VoxelFishEngine.captureTailWagState(shark)
	local wake = attachWaterlineWake(shark, meta.chargeScale, meta.wakeColorA, meta.wakeColorB)
	local perfTier = PerfConfig.getTier(localPlayer)
	if wake and perfTier >= 2 then
		wake.Enabled = false
	end
	setSharkLightsEnabled(collectSharkLights(shark), perfTier < 2)
	shark.Parent = fxFolder

	local startTime = os.clock()
	local curPos = startPos :: Vector3
	local aborting = false
	local abortStartAt = 0
	local abortDir = Vector3.new(0, 0, -1)

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		if not shark.Parent then
			conn:Disconnect()
			return
		end
		local safeDt = math.min(dt, 0.05)
		local now = os.clock()
		local t = math.clamp((now - startTime) / math.max(0.25, duration), 0, 1)

		local liveChar = localPlayer.Character
		local liveHrp = if liveChar then liveChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local liveHum = if liveChar then liveChar:FindFirstChildOfClass("Humanoid") else nil
		local escapedToSafety = false
		if liveChar and liveHrp then
			local onBoatNow = (liveChar:GetAttribute("OnBoat") == true) or (liveHum ~= nil and liveHum.SeatPart ~= nil)
			local onLandNow = liveHrp.Position.Y >= 2.8
				or (liveHum ~= nil and liveHum.FloorMaterial ~= Enum.Material.Air and liveHum.FloorMaterial ~= Enum.Material.Water and liveHrp.Position.Y >= 1.6)
			if onBoatNow or onLandNow or SharkNavigation.isInSafeIslandWater(liveHrp.Position) or SharkNavigation.isPointInInlandWater(liveHrp.Position) then
				escapedToSafety = true
			end
		end

		if not aborting then
			local aimXZ = if liveHrp then liveHrp.Position else targetPos
			local endPos = Vector3.new(aimXZ.X, 0.9, aimXZ.Z)
			local toAim = Vector3.new(endPos.X - curPos.X, 0, endPos.Z - curPos.Z)
			local hitObstacle, hitNorm = false, nil :: Vector3?
			if toAim.Magnitude > 1.5 then
				hitObstacle, hitNorm = SharkNavigation.raycastWaterObstacle(curPos, toAim, math.min(12, toAim.Magnitude), if liveChar then { liveChar } else nil)
			end
			local inIsland, landNorm = SharkNavigation.isOverIslandLand(curPos, 10)
			if escapedToSafety or hitObstacle or inIsland then
				aborting = true
				abortStartAt = now
				abortDir = landNorm or hitNorm or (if toAim.Magnitude > 0.1 then -toAim.Unit else Vector3.new(0, 0, -1))
				EffectsController.spawnSplash(Vector3.new(curPos.X, 0.5, curPos.Z), 1.8)
			else
				if t >= 1 then
					conn:Disconnect()
					EffectsController.spawnSplash(endPos, 3.0)
					if shark.Parent then
						shark:Destroy()
					end
					return
				end
				local ease = t * t * (3 - 2 * t)
				local pos = (startPos :: Vector3):Lerp(endPos, ease)
				local breachY = if t > 0.65 then math.sin(((t - 0.65) / 0.35) * math.pi) * 2.4 else 0
				pos = Vector3.new(pos.X, pos.Y + breachY, pos.Z)
				curPos = pos
				local pitchUp = if t > 0.62 then math.rad(((t - 0.62) / 0.38) * 28) else math.rad(-4)
				local lookTarget = Vector3.new(endPos.X, pos.Y, endPos.Z)
				if (lookTarget - pos).Magnitude > 0.05 then
					shark:PivotTo(CFrame.lookAt(pos, lookTarget) * CFrame.Angles(pitchUp, 0, 0))
				end
				if tailWag then
					VoxelFishEngine.applyTailWag(tailWag, math.sin(t * math.pi * 14 * meta.swimFreqMult) * math.rad(26))
				end
				return
			end
		end

		-- Smoothly veer away from land & plunge underwater on abort!
		local abortElapsed = now - abortStartAt
		if abortElapsed >= 0.75 then
			conn:Disconnect()
			if shark.Parent then
				shark:Destroy()
			end
			return
		end
		curPos = Vector3.new(curPos.X + abortDir.X * safeDt * 22, curPos.Y - safeDt * 12, curPos.Z + abortDir.Z * safeDt * 22)
		shark:PivotTo(CFrame.lookAt(curPos, curPos + abortDir) * CFrame.Angles(math.rad(-26), 0, math.rad(18)))
		if tailWag then
			VoxelFishEngine.applyTailWag(tailWag, math.sin(abortElapsed * 24) * math.rad(22))
		end
	end)
end

local function showOneTimeSharkPopup(hintId: string, title: string, body: string)
	local seen = State.get().seenHints or {}
	if seen[hintId] then
		ToastQueue.push({
			text = title,
			color = Palette.Colors.DangerAlert,
			duration = 2.5,
			priority = "High",
		})
		return
	end
	Net.get("MarkHintSeen"):FireServer(hintId)
	sharkPopupTitle.Text = title
	sharkPopupBody.Text = body
	sharkPopup.Visible = true
end

local function updateHotSpotVisual(spotIndex: number)
	if hotSpotModel then
		hotSpotModel:Destroy()
		hotSpotModel = nil
	end
	local island = workspace:FindFirstChild("CoralBayIsland")
	if not island then
		return
	end
	local spotPart = island:FindFirstChild("CoralSpot_" .. tostring(spotIndex), true)
	if not spotPart or not spotPart:IsA("BasePart") then
		return
	end

	local m = Instance.new("Model")
	m.Name = "CoralHotSpotVisual"

	local ring = Instance.new("Part")
	ring.Name = "HotSpotRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.25, 16, 16)
	ring.Color = Palette.Colors.Highlight
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.45
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CFrame = CFrame.new(spotPart.Position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = m

	local beam = Instance.new("Part")
	beam.Name = "HotSpotBeam"
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(44, 2.4, 2.4)
	beam.Color = Color3.fromRGB(255, 224, 72)
	beam.Material = Enum.Material.Neon
	beam.Transparency = 0.72
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CFrame = CFrame.new(spotPart.Position + Vector3.new(0, 22, 0)) * CFrame.Angles(0, 0, math.rad(90))
	beam.Parent = m

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(9.0, 3.0)
	bb.StudsOffset = Vector3.new(0, 10, 0)
	bb.MaxDistance = 60
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = ring

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Palette.Colors.Highlight
	bg.BorderSizePixel = 0
	bg.Parent = bb
	ChunkyUI.addCorner(bg, UDim.new(0, 12))
	ChunkyUI.addStroke(bg, 3, Palette.Colors.OutlineDark)

	local lbl = ChunkyUI.createLabel({
		name = "Label",
		text = "★ HOT SPOT +50% ★",
		size = UDim2.fromScale(1, 1),
		textColor = Color3.fromRGB(255, 255, 255),
		textSize = 18,
		parent = bg,
		stroke = true,
	})
	lbl.TextScaled = true

	m.Parent = fxFolder
	hotSpotModel = m
end

local function wireCoralPrompt(prompt: ProximityPrompt)
	if prompt:GetAttribute("_CoralWired") then
		return
	end
	prompt:SetAttribute("_CoralWired", true)

	if prompt.Name == "IslandSellPrompt" then
		prompt.Triggered:Connect(function()
			RareSaleGuard.confirmOrExecute("IslandSell", nil, function()
				Net.get("IslandQuickSell"):FireServer()
			end)
		end)
	elseif prompt.Name == "TreasureChestPrompt" then
		prompt.Triggered:Connect(function()
			Net.get("ClaimTreasure"):FireServer()
		end)
	elseif prompt.Name == "MessinaVaultPrompt" or prompt.Name == "AeolianRelicPrompt" then
		prompt.Triggered:Connect(function()
			local chestId = prompt:GetAttribute("ChestId") or (if prompt.Parent then prompt.Parent.Name else "MessinaGrandVault")
			Net.get("ClaimMessinaTreasure"):FireServer(chestId)
		end)
	elseif prompt.Name == "ExamineAncientSeal" then
		prompt.Triggered:Connect(function()
			EffectsController.playSound("RareHarmonic")
			ToastQueue.push({
				text = "✨ Ancient Sealed Vault — Something powerful slumbers beneath these runes... (Coming Soon!)",
				color = Palette.Colors.HeaderGold,
				duration = 3.2,
				mergeKey = "AncientSeal",
			})
		end)
	elseif prompt.Name == "ReturnBoatPrompt" then
		-- Return home from Coral Bay is strictly via interacting with your parked Boat!
		prompt.Enabled = false
	end
end

-- Dramatic 3D Poseidon's Abyss Whirlpool VFX (spinning Atlantean funnel rings, golden Trident sigil,
-- spiral foam columns, crackling sea-lightning & explosive climax geyser!)
local function spawnMythicWhirlpoolVfx(vortexPos: Vector3, duration: number, isLocalVictim: boolean)
	local model = Instance.new("Model")
	model.Name = "PoseidonWhirlpoolVfx"
	model.Parent = workspace

	local function makeVfxPart(name: string, shape: Enum.PartType, size: Vector3, col: Color3, mat: Enum.Material, trans: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.Color = col
		p.Material = mat
		p.Transparency = trans
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
		return p
	end

	-- Anchor cleanly ABOVE MythicZoneWater's glowing cyan surface (top Y = 0.6) for razor-sharp high-contrast visibility!
	local surfY = math.max(vortexPos.Y, 0.70)
	local basePos = Vector3.new(vortexPos.X, surfY, vortexPos.Z)

	-- Deep abyssal dark-indigo vortex pit disk (contrasts dramatically against bright cyan Sanctuary water!)
	local coreDisk = makeVfxPart("AbyssCore", Enum.PartType.Cylinder, Vector3.new(0.28, 7.6, 7.6), Color3.fromRGB(8, 16, 42), Enum.Material.SmoothPlastic, 0.04)
	coreDisk.CFrame = CFrame.new(basePos + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))

	-- 5 stacked swirling high-contrast funnel rings rising from the abyss pit (White Foam, Deep Navy, Royal Gold, Electric Blue!)
	local ringSpecs = {
		{ diam = 16.0, yOff = 0.14, col = Color3.fromRGB(240, 252, 255), trans = 0.18, speed = 4.2, mat = Enum.Material.Neon },
		{ diam = 13.0, yOff = 0.34, col = Color3.fromRGB(16, 46, 112), trans = 0.12, speed = -5.8, mat = Enum.Material.SmoothPlastic },
		{ diam = 10.2, yOff = 0.62, col = Color3.fromRGB(255, 214, 68), trans = 0.14, speed = 7.4, mat = Enum.Material.Neon },
		{ diam = 7.4, yOff = 0.98, col = Color3.fromRGB(22, 92, 198), trans = 0.16, speed = -9.4, mat = Enum.Material.Neon },
		{ diam = 4.6, yOff = 1.42, col = Color3.fromRGB(255, 248, 220), trans = 0.12, speed = 11.8, mat = Enum.Material.Neon },
	}
	local funnelRings: { { part: Part, baseDiam: number, yOff: number, speed: number } } = {}
	for i, spec in ipairs(ringSpecs) do
		local r = makeVfxPart("FunnelRing_" .. tostring(i), Enum.PartType.Cylinder, Vector3.new(0.32, spec.diam, spec.diam), spec.col, spec.mat, spec.trans)
		table.insert(funnelRings, { part = r, baseDiam = spec.diam, yOff = spec.yOff, speed = spec.speed })
	end

	-- Spinning Golden Atlantean Trident Sigil hovering crisply over the abyssal eye
	local sigilHub = makeVfxPart("TridentHub", Enum.PartType.Block, Vector3.new(0.55, 0.28, 6.2), Color3.fromRGB(255, 206, 48), Enum.Material.Neon, 0.04)
	local sigilCross = makeVfxPart("TridentCross", Enum.PartType.Block, Vector3.new(4.0, 0.28, 0.50), Color3.fromRGB(255, 206, 48), Enum.Material.Neon, 0.04)
	local sigilProngL = makeVfxPart("TridentProngL", Enum.PartType.Block, Vector3.new(0.45, 0.28, 2.8), Color3.fromRGB(255, 238, 128), Enum.Material.Neon, 0.04)
	local sigilProngR = makeVfxPart("TridentProngR", Enum.PartType.Block, Vector3.new(0.45, 0.28, 2.8), Color3.fromRGB(255, 238, 128), Enum.Material.Neon, 0.04)

	-- 6 Tall Orbiting Spiraling Water-Vortex Wall Blades curving inward around the victim!
	local blades: { Part } = {}
	for i = 1, 6 do
		local b = makeVfxPart(
			"VortexBlade_" .. tostring(i),
			Enum.PartType.Block,
			Vector3.new(1.05, 3.6, 5.4),
			if i % 3 == 0 then Color3.fromRGB(255, 214, 68) elseif i % 2 == 0 then Color3.fromRGB(238, 252, 255) else Color3.fromRGB(14, 48, 122),
			if i % 2 == 1 and i % 3 ~= 0 then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			0.16
		)
		table.insert(blades, b)
	end

	-- Swirling foam spray & Atlantean lightning sparks emitter
	local emitterPart = makeVfxPart("VortexEmitter", Enum.PartType.Block, Vector3.new(2, 0.4, 2), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 1)
	emitterPart.CFrame = CFrame.new(basePos + Vector3.new(0, 1.2, 0))

	local foam = Instance.new("ParticleEmitter")
	foam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 252, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(52, 224, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 98, 216)),
	})
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.6, 1.8),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	foam.Lifetime = NumberRange.new(0.55, 1.05)
	foam.Speed = NumberRange.new(6, 13)
	foam.SpreadAngle = Vector2.new(55, 55)
	foam.Rotation = NumberRange.new(0, 360)
	foam.RotSpeed = NumberRange.new(-280, 280)
	foam.LightEmission = 0.85
	foam.Rate = 65
	foam.Parent = emitterPart

	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 232, 118), Color3.fromRGB(92, 246, 255))
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.35, 0.65)
	sparks.Speed = NumberRange.new(8, 16)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.LightEmission = 1
	sparks.Rate = 40
	sparks.Parent = emitterPart

	-- Climax shockwave ring (hidden until final eruption)
	local climaxWave = makeVfxPart("ClimaxShockwave", Enum.PartType.Cylinder, Vector3.new(0.3, 2, 2), Color3.fromRGB(186, 250, 255), Enum.Material.Neon, 1)

	EffectsController.playSoundAt("WhirlpoolRoar", basePos)
	EffectsController.spawnSplash(vortexPos, 2.8)
	if isLocalVictim then
		EffectsController.playSound("VortexSurge")
		EffectsController.triggerShake(1.15, duration)
		ToastQueue.push({
			text = "🌀 POSEIDON'S WHIRLPOOL! Don't fall into the Sanctuary waters!",
			color = Color3.fromRGB(64, 228, 255),
			duration = 2.8,
			channel = "Center",
			priority = "High",
			mergeKey = "MythicWhirlpool",
		})
	end

	local startAt = os.clock()
	local totalDur = duration + 0.70
	local climaxFired = false
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startAt
		if elapsed >= totalDur or not model.Parent then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			if model.Parent then
				model:Destroy()
			end
			return
		end

		if elapsed < duration then
			local a = math.clamp(elapsed / duration, 0, 1)
			local pulse = 1 + 0.08 * math.sin(elapsed * 18)
			local coreScale = (7.6 + a * 3.8) * pulse
			coreDisk.Size = Vector3.new(0.28, coreScale, coreScale)

			for _, fr in ipairs(funnelRings) do
				local shrink = 1 - a * 0.20
				local d = math.max(1.8, fr.baseDiam * shrink * pulse)
				fr.part.Size = Vector3.new(0.32, d, d)
				fr.part.CFrame = CFrame.new(basePos + Vector3.new(0, fr.yOff + math.sin(elapsed * 8 + fr.yOff) * 0.12, 0))
					* CFrame.Angles(0, elapsed * fr.speed, math.rad(90))
			end

			local sigilYaw = elapsed * (5.5 + a * 9.0)
			local sigilCF = CFrame.new(basePos + Vector3.new(0, 1.75 - a * 0.6, 0)) * CFrame.Angles(0, sigilYaw, 0)
			sigilHub.CFrame = sigilCF
			sigilCross.CFrame = sigilCF * CFrame.new(0, 0, -1.5)
			sigilProngL.CFrame = sigilCF * CFrame.new(-1.8, 0, -2.5)
			sigilProngR.CFrame = sigilCF * CFrame.new(1.8, 0, -2.5)

			local nBlades = #blades
			for i, b in ipairs(blades) do
				local ang = elapsed * (5.2 + a * 8.5) + (i - 1) * (math.pi * 2 / nBlades)
				local rad = math.max(1.8, 7.6 * (1 - a * 0.62))
				local bx = basePos.X + math.cos(ang) * rad
				local bz = basePos.Z + math.sin(ang) * rad
				b.CFrame = CFrame.lookAt(Vector3.new(bx, basePos.Y + 2.0 + math.sin(elapsed * 10 + i) * 0.35, bz), basePos + Vector3.new(0, 0.2, 0))
					* CFrame.Angles(math.rad(18), 0, math.rad(28))
			end
		else
			if not climaxFired then
				climaxFired = true
				foam.Rate = 0
				sparks.Rate = 0
				foam:Emit(48)
				sparks:Emit(32)
				EffectsController.playSoundAt("WhirlpoolKill", basePos)
				EffectsController.spawnSplash(vortexPos, 4.2)
				if isLocalVictim then
					EffectsController.triggerShake(1.4, 0.45)
				end
			end
			local fade = math.clamp((elapsed - duration) / 0.70, 0, 1)
			local waveD = 6 + fade * 26
			climaxWave.Size = Vector3.new(0.32, waveD, waveD)
			climaxWave.CFrame = CFrame.new(vortexPos + Vector3.new(0, 0.35 + fade * 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
			climaxWave.Transparency = 0.15 + fade * 0.85
			coreDisk.Transparency = 0.12 + fade * 0.88
			for _, fr in ipairs(funnelRings) do
				fr.part.Transparency = math.clamp(0.25 + fade * 0.75, 0, 1)
			end
			for _, b in ipairs(blades) do
				b.Transparency = math.clamp(0.26 + fade * 0.74, 0, 1)
			end
			sigilHub.Transparency = 0.12 + fade * 0.88
			sigilCross.Transparency = 0.12 + fade * 0.88
			sigilProngL.Transparency = 0.12 + fade * 0.88
			sigilProngR.Transparency = 0.12 + fade * 0.88
		end
	end)
end

function BoatAndSharkController.Init()
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "ClientBoatAndSharkFx"
	fxFolder.Parent = workspace

	local playerGui = localPlayer:WaitForChild("PlayerGui")
	-- Ambient Maritime HUD Layer (Compass + Wind/Current): DisplayOrder = 11 (< ToastQueue 22 & HarborMenusGui 25!)
	local maritimeHudGui = Instance.new("ScreenGui")
	maritimeHudGui.Name = "HarborMaritimeHudGui"
	maritimeHudGui.ResetOnSpawn = false
	maritimeHudGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	maritimeHudGui.DisplayOrder = 11
	maritimeHudGui.Parent = playerGui

	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "HarborBoatSharkGui"
	overlayGui.ResetOnSpawn = false
	overlayGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	overlayGui.DisplayOrder = 33
	overlayGui.Parent = playerGui

	-- 1. Wood-and-Brass Shark Alert / Chomp Popup
	local sharkPop = ChunkyUI.createWoodBrassPopup({
		name = "SharkPopup",
		size = UDim2.fromOffset(400, 240),
		title = "SHARK WARNING!",
		accentColor = Palette.Colors.DangerAlert,
		parent = overlayGui,
		zIndex = 36,
	})
	sharkPopup = sharkPop.frame
	sharkPopup.Visible = false
	ChunkyUI.bindViewportFit(sharkPopup, sharkPop.scale, 400, 240)

	sharkPopupTitle = sharkPop.titleLabel
	sharkPopupTitle.TextColor3 = Color3.fromRGB(255, 198, 194)

	sharkPopupBody = ChunkyUI.createLabel({
		name = "Body",
		text = "",
		size = UDim2.new(1, -16, 0, 94),
		position = UDim2.new(0, 8, 0, 10),
		textColor = Color3.fromRGB(232, 238, 248),
		textSize = 15,
		parent = sharkPop.body,
		zIndex = 38,
		stroke = true,
	})
	sharkPopupBody.TextWrapped = true

	ChunkyUI.createActionButton({
		name = "OkBtn",
		text = "GOT IT",
		variant = "Secondary",
		size = UDim2.fromOffset(196, 44),
		position = UDim2.new(0.5, 0, 1, -10),
		anchorPoint = Vector2.new(0.5, 1),
		textSize = 15,
		parent = sharkPop.body,
		zIndex = 38,
		onClick = function()
			sharkPopup.Visible = false
		end,
	})

	-- 2. Top-Center Horizontal Maritime Compass Ribbon (Reference Image 1: W | NW | N | NE | E + Floating Landmark Pins!)
	local G = Palette.HudGlass

	compassOrbitContainer = Instance.new("Frame")
	compassOrbitContainer.Name = "CompassOrbitContainer"
	compassOrbitContainer.Size = UDim2.fromOffset(390, 62)
	compassOrbitContainer.Position = UDim2.new(0.5, 0, 0, 56)
	compassOrbitContainer.AnchorPoint = Vector2.new(0.5, 0)
	compassOrbitContainer.BackgroundTransparency = 1
	compassOrbitContainer.Visible = false
	compassOrbitContainer.ZIndex = 12
	compassOrbitContainer.Parent = maritimeHudGui

	local compassOrbitScale = Instance.new("UIScale")
	compassOrbitScale.Scale = 1
	compassOrbitScale.Parent = compassOrbitContainer

	-- Soft edge-fading horizontal dark-navy stepped-pixel compass ribbon bar
	local ribbonBg = Instance.new("Frame")
	ribbonBg.Name = "CompassRibbonBg"
	ribbonBg.Size = UDim2.new(1, 0, 0, 26)
	ribbonBg.Position = UDim2.new(0, 0, 0, 0)
	ribbonBg.BackgroundColor3 = Palette.HarborModal.FrameBg
	ribbonBg.BackgroundTransparency = 0.14
	ribbonBg.BorderSizePixel = 0
	ribbonBg.ZIndex = 30
	ribbonBg.Parent = compassOrbitContainer
	local rBgStroke = ChunkyUI.applyPixelChrome(ribbonBg, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.FrameBg,
		bgTransparency = 0.14,
		borderColor = Palette.HarborModal.BrassGold,
		borderTransparency = 0.28,
		topInnerHighlight = true,
	})
	compassRibbonStroke = rBgStroke
	local rBgGrad = Instance.new("UIGradient")
	rBgGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 1.00),
		NumberSequenceKeypoint.new(0.12, 0.22),
		NumberSequenceKeypoint.new(0.50, 0.06),
		NumberSequenceKeypoint.new(0.88, 0.22),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	rBgGrad.Parent = ribbonBg

	-- Crisp Heading Degree Readout Pill (`E • 090°`) centered beneath the golden caret
	local compassHeadingBadge = Instance.new("TextLabel")
	compassHeadingBadge.Name = "CompassHeadingBadge"
	compassHeadingBadge.Size = UDim2.fromOffset(72, 16)
	compassHeadingBadge.Position = UDim2.new(0.5, 0, 0, 27)
	compassHeadingBadge.AnchorPoint = Vector2.new(0.5, 0)
	compassHeadingBadge.BackgroundColor3 = Palette.HarborModal.FrameBg
	compassHeadingBadge.BackgroundTransparency = 0.08
	compassHeadingBadge.BorderSizePixel = 0
	compassHeadingBadge.Text = "N • 000°"
	compassHeadingBadge.FontFace = Palette.Fonts.Body
	compassHeadingBadge.TextSize = 10
	compassHeadingBadge.TextColor3 = Palette.HarborModal.BrassGold
	compassHeadingBadge.ZIndex = 36
	compassHeadingBadge.Parent = compassOrbitContainer
	ChunkyUI.addTextStroke(compassHeadingBadge, 1.3, Color3.fromRGB(8, 12, 22))
	ChunkyUI.applyPixelChrome(compassHeadingBadge, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.FrameBg,
		bgTransparency = 0.08,
		borderColor = Palette.HarborModal.BrassGold,
		borderTransparency = 0.25,
		proxyText = true,
	})

	-- Subtle top & bottom horizontal hairline borders fading at edges
	for _, lineY in ipairs({ 0, 25 }) do
		local line = Instance.new("Frame")
		line.Size = UDim2.new(1, 0, 0, 1)
		line.Position = UDim2.fromOffset(0, lineY)
		line.BackgroundColor3 = G.BorderLight
		line.BackgroundTransparency = 0.35
		line.BorderSizePixel = 0
		line.ZIndex = 31
		line.Parent = ribbonBg
		local lg = Instance.new("UIGradient")
		lg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.0),
			NumberSequenceKeypoint.new(0.22, 0.25),
			NumberSequenceKeypoint.new(0.50, 0.0),
			NumberSequenceKeypoint.new(0.78, 0.25),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		lg.Parent = line
	end

	-- Center golden heading marker pip
	local centerCaret = Instance.new("Frame")
	centerCaret.Name = "CenterHeadingMarker"
	centerCaret.Size = UDim2.fromOffset(6, 6)
	centerCaret.Position = UDim2.new(0.5, 0, 0, 23)
	centerCaret.AnchorPoint = Vector2.new(0.5, 0.5)
	centerCaret.Rotation = 45
	centerCaret.BackgroundColor3 = Palette.Colors.HarborBrass
	centerCaret.BorderSizePixel = 0
	centerCaret.ZIndex = 35
	centerCaret.Parent = compassOrbitContainer

	compassRibbonClip = Instance.new("Frame")
	compassRibbonClip.Name = "CompassRibbonClip"
	compassRibbonClip.Size = UDim2.new(1, -16, 0, 26)
	compassRibbonClip.Position = UDim2.new(0.5, 0, 0, 0)
	compassRibbonClip.AnchorPoint = Vector2.new(0.5, 0)
	compassRibbonClip.BackgroundTransparency = 1
	compassRibbonClip.ClipsDescendants = true
	compassRibbonClip.ZIndex = 32
	compassRibbonClip.Parent = compassOrbitContainer

	compassCardinals = {}
	local cardinalDefs = {
		{ deg = 0, text = "N", major = true },
		{ deg = 45, text = "NE", major = false },
		{ deg = 90, text = "E", major = true },
		{ deg = 135, text = "SE", major = false },
		{ deg = 180, text = "S", major = true },
		{ deg = -135, text = "SW", major = false },
		{ deg = -90, text = "W", major = true },
		{ deg = -45, text = "NW", major = false },
	}
	for _, cdef in ipairs(cardinalDefs) do
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Card_" .. cdef.text
		lbl.Size = UDim2.fromOffset(30, 22)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.BackgroundTransparency = 1
		lbl.Text = cdef.text
		lbl.FontFace = Palette.Fonts.Body
		lbl.TextSize = if cdef.major then 15 else 11
		lbl.TextColor3 = if cdef.major then Color3.fromRGB(238, 246, 255) else Color3.fromRGB(162, 192, 222)
		lbl.ZIndex = 33
		lbl.Parent = compassRibbonClip
		ChunkyUI.addTextStroke(lbl, 1.4, Color3.fromRGB(8, 14, 24))

		local tick = Instance.new("Frame")
		tick.Name = "Tick_" .. cdef.text
		tick.Size = UDim2.fromOffset(1, 7)
		tick.Position = UDim2.fromScale(0.5, 0.5)
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.BackgroundColor3 = Color3.fromRGB(142, 178, 214)
		tick.BackgroundTransparency = 0.45
		tick.BorderSizePixel = 0
		tick.ZIndex = 32
		tick.Parent = compassRibbonClip

		table.insert(compassCardinals, {
			deg = cdef.deg,
			lbl = lbl,
			tick = tick,
		})
	end

	-- Floating Landmark Pins underneath the Compass Ribbon (Harbor Gold Anchor, Deep Ocean Cyan Wave, Messina Violet Star!)
	local function makeLandmarkPin(name: string, iconGlyph: string, col: Color3, width: number): (Frame, TextLabel)
		local pin = Instance.new("Frame")
		pin.Name = name
		pin.Size = UDim2.fromOffset(width, 32)
		pin.Position = UDim2.fromOffset(195, 44)
		pin.AnchorPoint = Vector2.new(0.5, 0.5)
		pin.BackgroundTransparency = 1
		pin.ZIndex = 34
		pin.Parent = compassOrbitContainer

		local iconLbl = Instance.new("TextLabel")
		iconLbl.Name = "PinIcon"
		iconLbl.Size = UDim2.fromOffset(20, 16)
		iconLbl.Position = UDim2.new(0.5, 0, 0, 0)
		iconLbl.AnchorPoint = Vector2.new(0.5, 0)
		iconLbl.BackgroundTransparency = 1
		iconLbl.Text = iconGlyph
		iconLbl.FontFace = Palette.Fonts.Body
		iconLbl.TextSize = 13
		iconLbl.TextColor3 = col
		iconLbl.ZIndex = 35
		iconLbl.Parent = pin
		ChunkyUI.addTextStroke(iconLbl, 1.4, Color3.fromRGB(8, 14, 24))

		local lbl = Instance.new("TextLabel")
		lbl.Name = "PinText"
		lbl.Size = UDim2.new(1, 0, 0, 15)
		lbl.Position = UDim2.new(0.5, 0, 0, 16)
		lbl.AnchorPoint = Vector2.new(0.5, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = ""
		lbl.FontFace = Palette.Fonts.Body
		lbl.TextSize = 11
		lbl.TextColor3 = col
		lbl.ZIndex = 35
		lbl.Parent = pin
		ChunkyUI.addTextStroke(lbl, 1.5, Color3.fromRGB(8, 14, 24))
		return pin, lbl
	end
	compassPinsById = {}
	for _, lm in ipairs(CompassLandmarks.List) do
		local w = if lm.id == "DeepOcean" then 132 elseif lm.id == "Messina" then 124 else 116
		local pin, lbl = makeLandmarkPin(lm.id .. "Pin", lm.icon, lm.color, w)
		compassPinsById[lm.id] = { pin = pin, lbl = lbl, info = lm }
		if lm.id == "Harbor" then
			compassHarborPin, compassHarborLbl = pin, lbl
		elseif lm.id == "DeepOcean" then
			compassDeepPin, compassDeepLbl = pin, lbl
		elseif lm.id == "Messina" then
			compassMessinaPin, compassMessinaLbl = pin, lbl
		end
	end
	compassShipwrightPin, compassShipwrightLbl = makeLandmarkPin("ShipwrightPin", "⛵", Color3.fromRGB(98, 232, 255), 148)
	compassShipwrightPin.Visible = false

	local wpWarnFrame = Instance.new("Frame")
	wpWarnFrame.Name = "WhirlpoolEyeWarnFrame"
	wpWarnFrame.Size = UDim2.fromOffset(310, 46)
	wpWarnFrame.Position = UDim2.new(0.5, 0, 0, 96)
	wpWarnFrame.AnchorPoint = Vector2.new(0.5, 0)
	wpWarnFrame.BackgroundColor3 = Color3.fromRGB(36, 16, 28)
	wpWarnFrame.BackgroundTransparency = 0.08
	wpWarnFrame.BorderSizePixel = 0
	wpWarnFrame.Visible = false
	wpWarnFrame.ZIndex = 44
	wpWarnFrame.Parent = overlayGui
	ChunkyUI.applyPixelChrome(wpWarnFrame, {
		steps = 1,
		pixelSize = 2,
		bgColor = Color3.fromRGB(36, 16, 28),
		borderColor = Color3.fromRGB(255, 86, 86),
	})
	local wpWarnLbl = ChunkyUI.createLabel({
		name = "WarnText",
		text = "🌀 CHARYBDIS EYE — ESCAPE IN 5.0s!",
		size = UDim2.new(1, -16, 0, 22),
		position = UDim2.fromOffset(8, 5),
		textColor = Color3.fromRGB(255, 214, 198),
		textSize = 13,
		font = Palette.Fonts.Heading,
		parent = wpWarnFrame,
		zIndex = 46,
		stroke = true,
	})
	local wpWarnTrack = Instance.new("Frame")
	wpWarnTrack.Size = UDim2.new(1, -18, 0, 8)
	wpWarnTrack.Position = UDim2.new(0.5, 0, 1, -8)
	wpWarnTrack.AnchorPoint = Vector2.new(0.5, 1)
	wpWarnTrack.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	wpWarnTrack.BorderSizePixel = 0
	wpWarnTrack.ZIndex = 45
	wpWarnTrack.Parent = wpWarnFrame
	local wpWarnFill = Instance.new("Frame")
	wpWarnFill.Size = UDim2.fromScale(1, 1)
	wpWarnFill.BackgroundColor3 = Color3.fromRGB(255, 86, 86)
	wpWarnFill.BorderSizePixel = 0
	wpWarnFill.ZIndex = 46
	wpWarnFill.Parent = wpWarnTrack

	local wpDeathGui = Instance.new("ScreenGui")
	wpDeathGui.Name = "HarborWhirlpoolDeathGui"
	wpDeathGui.ResetOnSpawn = false
	wpDeathGui.IgnoreGuiInset = true
	wpDeathGui.DisplayOrder = 46
	wpDeathGui.Parent = localPlayer:WaitForChild("PlayerGui")
	local wpFlash = Instance.new("Frame")
	wpFlash.Size = UDim2.fromScale(1, 1)
	wpFlash.BackgroundColor3 = Color3.fromRGB(22, 118, 168)
	wpFlash.BackgroundTransparency = 1
	wpFlash.BorderSizePixel = 0
	wpFlash.Visible = false
	wpFlash.ZIndex = 45
	wpFlash.Parent = wpDeathGui
	local wpDeathBanner = Instance.new("Frame")
	wpDeathBanner.Size = UDim2.fromOffset(390, 52)
	wpDeathBanner.Position = UDim2.new(0.5, 0, 0.24, 0)
	wpDeathBanner.AnchorPoint = Vector2.new(0.5, 0.5)
	wpDeathBanner.BackgroundColor3 = Color3.fromRGB(16, 36, 56)
	wpDeathBanner.BorderSizePixel = 0
	wpDeathBanner.Visible = false
	wpDeathBanner.ZIndex = 46
	wpDeathBanner.Parent = wpDeathGui
	ChunkyUI.applyPixelChrome(wpDeathBanner, {
		steps = 2,
		pixelSize = 2,
		bgColor = Color3.fromRGB(16, 36, 56),
		borderColor = Color3.fromRGB(88, 224, 255),
	})
	local wpDeathLbl = ChunkyUI.createLabel({
		name = "WpDeathText",
		text = "🌀 SWALLOWED BY CHARYBDIS!",
		size = UDim2.new(1, -16, 1, 0),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		textColor = Color3.fromRGB(214, 246, 255),
		textSize = 14,
		font = Palette.Fonts.Heading,
		parent = wpDeathBanner,
		zIndex = 47,
		stroke = true,
	})
	local wpDeathGen = 0
	local lastWpPingAt = 0

	Net.get("WhirlpoolEyeDeath").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		wpWarnFrame.Visible = false
		EffectsController.playSound("WhirlpoolKill")
		pcall(function() EffectsController.triggerScreenShake(0.85, 0.45) end)
		if typeof(payload.pos) == "Vector3" then
			EffectsController.spawnSplash(payload.pos, 3.2)
		end
		wpFlash.Visible = true
		wpFlash.BackgroundTransparency = 0.35
		local tw = TweenService:Create(wpFlash, TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1.0,
		})
		tw.Completed:Connect(function()
			if wpFlash.BackgroundTransparency >= 0.99 then
				wpFlash.Visible = false
			end
		end)
		tw:Play()
		wpDeathGen += 1
		local myGen = wpDeathGen
		local isl = tostring(payload.respawnIsland or "Messina")
		wpDeathLbl.Text = string.format("🌀 SWALLOWED BY CHARYBDIS!\nWashing ashore at %s Pier...", isl)
		wpDeathBanner.Visible = true
		task.delay(2.4, function()
			if wpDeathGen == myGen then
				wpDeathBanner.Visible = false
			end
		end)
	end)

	local function updateCompassPosition()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		local isTouch = InputMode.isTouch()
		local cScale = if isTouch or vpW <= 940
			then math.clamp(math.min((vpW - 220) / 390, vpH / 520), 0.54, 0.84)
			else math.clamp(math.min((vpW - 320) / 390, vpH / 540), 0.68, 0.96)
		compassOrbitScale.Scale = cScale

		compassOrbitContainer.Position = UDim2.new(0.5, 0, 0, if isTouch then 4 else 6)
		if leftBoostScale then
			leftBoostScale.Scale = math.clamp(vpH / 560, 0.72, 1.0)
		end
		if boostCluster then
			local boostAnchorY = if vpH < 450 then 0.62 else 0.58
			boostCluster.Position = UDim2.new(1, -14, boostAnchorY, 0)
		end
	end
	local function hookCompassCam()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateCompassPosition)
		end
		updateCompassPosition()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCompassCam)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateCompassPosition)
	end)
	hookCompassCam()

	-- 2B. Right-Side Vertical Maritime Boost Gauge + [SHIFT] Title & Readiness Callout (Reference Image 1!)
	boostCluster = Instance.new("Frame")
	boostCluster.Name = "RightBoatBoostCluster"
	boostCluster.Size = UDim2.fromOffset(186, 128)
	boostCluster.Position = UDim2.new(1, -14, 0.58, 0)
	boostCluster.AnchorPoint = Vector2.new(1, 0.5)
	boostCluster.BackgroundTransparency = 1
	boostCluster.Visible = false
	boostCluster.ZIndex = 34
	boostCluster.Parent = overlayGui

	leftBoostScale = Instance.new("UIScale")
	leftBoostScale.Scale = 1
	leftBoostScale.Parent = boostCluster

	-- Left Callout Text Stack ([SHIFT] keycap + SOLAR SURGE + 100% READY)
	local shiftCap = Instance.new("TextLabel")
	shiftCap.Name = "ShiftKeycap"
	shiftCap.Size = UDim2.fromOffset(44, 17)
	shiftCap.Position = UDim2.new(1, -44, 0, 30)
	shiftCap.AnchorPoint = Vector2.new(1, 0)
	shiftCap.BackgroundColor3 = G.KeycapBg
	shiftCap.BorderSizePixel = 0
	shiftCap.Text = "SHIFT"
	shiftCap.FontFace = Palette.Fonts.Body
	shiftCap.TextSize = 10
	shiftCap.TextColor3 = G.KeycapText
	shiftCap.ZIndex = 36
	shiftCap.Parent = boostCluster
	ChunkyUI.applyPixelChrome(shiftCap, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = G.KeycapBg,
		borderColor = Color3.fromRGB(16, 28, 44),
		proxyText = true,
	})

	boostTitleLbl = ChunkyUI.createLabel({
		name = "BoostTitle",
		text = "SOLAR SURGE",
		size = UDim2.fromOffset(136, 18),
		position = UDim2.new(1, -44, 0, 51),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(255, 224, 112),
		textSize = 13,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = boostCluster,
		zIndex = 36,
		stroke = true,
	})

	boostPctLbl = ChunkyUI.createLabel({
		name = "BoostPct",
		text = "100% READY",
		size = UDim2.fromOffset(136, 15),
		position = UDim2.new(1, -44, 0, 70),
		anchorPoint = Vector2.new(1, 0),
		textColor = Color3.fromRGB(224, 240, 255),
		textSize = 11,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = boostCluster,
		zIndex = 36,
		stroke = true,
	})

	leftBoostBtn = Instance.new("TextButton")
	leftBoostBtn.Name = "LeftBoatBoostBtn"
	leftBoostBtn.Size = UDim2.fromOffset(34, 126)
	leftBoostBtn.Position = UDim2.new(1, 0, 0.5, 0)
	leftBoostBtn.AnchorPoint = Vector2.new(1, 0.5)
	leftBoostBtn.BackgroundColor3 = G.BgDark
	leftBoostBtn.BackgroundTransparency = 0.14
	leftBoostBtn.BorderSizePixel = 0
	leftBoostBtn.Text = ""
	leftBoostBtn.AutoButtonColor = false
	leftBoostBtn.ClipsDescendants = true
	leftBoostBtn.ZIndex = 35
	leftBoostBtn.Parent = boostCluster
	leftBoostStroke = ChunkyUI.applyPixelChrome(leftBoostBtn, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = G.BgDark,
		bgTransparency = 0.14,
		borderColor = Color3.fromRGB(108, 206, 246),
		topInnerHighlight = true,
	})

	local boostTrack = Instance.new("Frame")
	boostTrack.Name = "BoostTrack"
	boostTrack.Size = UDim2.new(1, -6, 1, -6)
	boostTrack.Position = UDim2.fromOffset(3, 3)
	boostTrack.BackgroundColor3 = Color3.fromRGB(12, 24, 38)
	boostTrack.BorderSizePixel = 0
	boostTrack.ClipsDescendants = true
	boostTrack.ZIndex = 36
	boostTrack.Parent = leftBoostBtn
	ChunkyUI.applyPixelChrome(boostTrack, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Color3.fromRGB(12, 24, 38),
		borderColor = Color3.fromRGB(32, 56, 84),
	})

	leftBoostFill = Instance.new("Frame")
	leftBoostFill.Name = "BoostFill"
	leftBoostFill.Size = UDim2.fromScale(1, 1)
	leftBoostFill.Position = UDim2.fromScale(0, 1)
	leftBoostFill.AnchorPoint = Vector2.new(0, 1)
	leftBoostFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	leftBoostFill.BorderSizePixel = 0
	leftBoostFill.ZIndex = 37
	leftBoostFill.Parent = boostTrack
	local bfGrad = Instance.new("UIGradient")
	bfGrad.Rotation = 90
	bfGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(72, 224, 246)),
		ColorSequenceKeypoint.new(0.52, Color3.fromRGB(142, 226, 178)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 198, 62)),
	})
	bfGrad.Parent = leftBoostFill

	leftBoostIcon = ChunkyUI.attachHudIcon3D(
		leftBoostBtn,
		"SolarSurgeBolt",
		UDim2.fromOffset(28, 28),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		39
	)

	leftBoostIconScale = Instance.new("UIScale")
	leftBoostIconScale.Scale = 1
	leftBoostIconScale.Parent = leftBoostIcon

	-- 2B-2. Right-Side PC Speedometer Pill (Reference Image 1: "24 KTS" + 3D BoatPropeller Badge!)
	pcSpeedoPill, pcSpeedoStroke = ChunkyUI.createGlassPill({
		name = "PcSpeedometerPill",
		size = UDim2.fromOffset(118, 34),
		position = UDim2.new(1, -14, 0.58, 92),
		anchorPoint = Vector2.new(1, 0.5),
		bgColor = G.Bg,
		borderColor = G.Border,
		cornerRadius = G.RadiusPill,
		parent = overlayGui,
		zIndex = 35,
	})
	pcSpeedoPill.Visible = false

	pcSpeedoLbl = ChunkyUI.createLabel({
		name = "PcSpeedText",
		text = "0 KTS",
		size = UDim2.new(1, -40, 1, 0),
		position = UDim2.new(0, 8, 0, 0),
		textColor = Color3.fromRGB(238, 248, 255),
		textSize = 14,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Right,
		parent = pcSpeedoPill,
		zIndex = 36,
		stroke = true,
	})

	local propBadge = Instance.new("Frame")
	propBadge.Name = "PropellerBadge"
	propBadge.Size = UDim2.fromOffset(26, 26)
	propBadge.Position = UDim2.new(1, -5, 0.5, 0)
	propBadge.AnchorPoint = Vector2.new(1, 0.5)
	propBadge.BackgroundColor3 = G.BgDark
	propBadge.BorderSizePixel = 0
	propBadge.ZIndex = 36
	propBadge.Parent = pcSpeedoPill
	local pbCorner = Instance.new("UICorner")
	pbCorner.CornerRadius = UDim.new(1, 0)
	pbCorner.Parent = propBadge
	local pbStroke = Instance.new("UIStroke")
	pbStroke.Thickness = 1.3
	pbStroke.Color = G.Border
	pbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pbStroke.Parent = propBadge
	ChunkyUI.attachHudIcon3D(propBadge, "BoatPropeller", UDim2.fromOffset(22, 22), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 37)

	-- 2D. Model-Specific Toggleable Boat Lights Button (Stepped-Pixel Dark-Navy + Brass Chrome!)
	boatLightToggleBtn = Instance.new("TextButton")
	boatLightToggleBtn.Name = "BoatLightToggleBtn"
	boatLightToggleBtn.Size = UDim2.fromOffset(36, 36)
	boatLightToggleBtn.Position = UDim2.new(1, -138, 0.58, 92)
	boatLightToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	boatLightToggleBtn.BackgroundColor3 = Palette.HarborModal.CardDark
	boatLightToggleBtn.BackgroundTransparency = 0.08
	boatLightToggleBtn.BorderSizePixel = 0
	boatLightToggleBtn.Text = "💡"
	boatLightToggleBtn.FontFace = Palette.Fonts.Body
	boatLightToggleBtn.TextSize = 16
	boatLightToggleBtn.TextColor3 = Color3.fromRGB(240, 246, 255)
	boatLightToggleBtn.AutoButtonColor = false
	boatLightToggleBtn.Visible = false
	boatLightToggleBtn.ZIndex = 44
	boatLightToggleBtn.Parent = overlayGui
	local lightScale = Instance.new("UIScale")
	lightScale.Name = "LightScale"
	lightScale.Scale = 1
	lightScale.Parent = boatLightToggleBtn
	boatLightStroke = ChunkyUI.applyPixelChrome(boatLightToggleBtn, {
		steps = 1,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HarborModal.CardDark,
		bgTransparency = 0.08,
		borderColor = Palette.HudGlass.Border,
		topInnerHighlight = true,
		proxyText = true,
	})

	-- 2E. Offshore Ghost Courier Button (Reference Image 1: dark glass pill w/ 3D CourierParcel icon at lower-right!)
	deliverCourierBtn, deliverCourierStroke = ChunkyUI.createGlassButton({
		name = "DeliverCourierBtn",
		text = "",
		size = UDim2.fromOffset(136, 36),
		position = UDim2.new(1, -14, 1, -86),
		anchorPoint = Vector2.new(1, 1),
		bgColor = G.Bg,
		borderColor = G.Border,
		cornerRadius = G.RadiusPill,
		parent = overlayGui,
		zIndex = 44,
		onClick = function()
			if os.clock() < deliverCourierCooldownEndsAt then
				return
			end
			EffectsController.playSound("UiClick")
			Net.get("DeliverToChest"):FireServer()
		end,
	})
	deliverCourierBtn.Visible = false
	ChunkyUI.attachHudIcon3D(deliverCourierBtn, "CourierParcel", UDim2.fromOffset(24, 24), UDim2.new(0, 7, 0.5, 0), Vector2.new(0, 0.5), 46)
	deliverCourierLbl = ChunkyUI.createLabel({
		name = "CourierText",
		text = "COURIER (0)",
		size = UDim2.new(1, -38, 1, 0),
		position = UDim2.new(0, 34, 0, 0),
		textColor = Color3.fromRGB(234, 244, 255),
		textSize = 12,
		font = Palette.Fonts.Body,
		xAlign = Enum.TextXAlignment.Left,
		parent = deliverCourierBtn,
		zIndex = 46,
		stroke = true,
	})
	local courierScale = deliverCourierBtn:FindFirstChildOfClass("UIScale")
	if not courierScale then
		courierScale = Instance.new("UIScale")
		courierScale.Scale = 1
		courierScale.Parent = deliverCourierBtn
	end

	-- Live-Tracking Ghost Courier Skiff Animation:
	-- Fades in from sea mist -> glides smoothly alongside the player's boat -> opens mini-chest to load fish -> drifts toward Harbor & fades out!
	local function animateGhostCourierBoat(payload: any)
		local originPos = payload.originPos
		if typeof(originPos) ~= "Vector3" then
			return
		end
		local cam = workspace.CurrentCamera
		if cam and (cam.CFrame.Position - originPos).Magnitude > 260 then
			return
		end

		local ownerUid = tonumber(payload.ownerUserId) or 0
		local boatHalfW = math.max(3.5, tonumber(payload.boatHalfWidth) or 6.0)
		local fallbackCF = if typeof(payload.boatCFrame) == "CFrame" then payload.boatCFrame :: CFrame else CFrame.new(originPos.X, 0.85, originPos.Z)

		-- Resolve live boat hull for smooth moving-boat tracking during Approach & Cargo Load!
		local function getLiveTargetFrame(): (Vector3, Vector3, Vector3)
			local boatsFolder = workspace:FindFirstChild("PlayerBoats")
			local liveBoat = if boatsFolder and ownerUid > 0 then boatsFolder:FindFirstChild("Boat_" .. tostring(ownerUid)) else nil
			if liveBoat and liveBoat:IsA("Model") and liveBoat.PrimaryPart then
				local cf = liveBoat.PrimaryPart.CFrame
				local p = Vector3.new(cf.Position.X, 0.85, cf.Position.Z)
				local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
				local rgt = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
				fwd = if fwd.Magnitude > 0.01 then fwd.Unit else Vector3.new(0, 0, -1)
				rgt = if rgt.Magnitude > 0.01 then rgt.Unit else Vector3.new(1, 0, 0)
				return p, fwd, rgt
			end
			local p = Vector3.new(fallbackCF.Position.X, 0.85, fallbackCF.Position.Z)
			local fwd = Vector3.new(fallbackCF.LookVector.X, 0, fallbackCF.LookVector.Z)
			local rgt = Vector3.new(fallbackCF.RightVector.X, 0, fallbackCF.RightVector.Z)
			fwd = if fwd.Magnitude > 0.01 then fwd.Unit else Vector3.new(0, 0, -1)
			rgt = if rgt.Magnitude > 0.01 then rgt.Unit else Vector3.new(1, 0, 0)
			return p, fwd, rgt
		end

		local tPos0, tFwd0, tRgt0 = getLiveTargetFrame()
		local sideSign = 1 -- Starboard approach
		local startWorld = tPos0 + tRgt0 * (sideSign * (boatHalfW + 34)) - tFwd0 * 24
		local built = HarborPropBuilder.buildGhostCourierBoat(CFrame.lookAt(startWorld, tPos0 + tRgt0 * (sideSign * (boatHalfW + 6.5))))
		built.model.Parent = fxFolder

		local function setGhostOpacity(opacity: number)
			local op = math.clamp(opacity, 0, 1)
			for _, item in ipairs(built.parts) do
				if item.part.Parent then
					item.part.Transparency = math.clamp(item.baseTrans + (1 - item.baseTrans) * (1 - op), 0, 1)
				end
			end
			if built.lanternLight.Parent then
				built.lanternLight.Brightness = op * 2.2
			end
			if built.mistEmitter.Parent then
				built.mistEmitter.Rate = math.floor(op * 26)
			end
		end

		local function spawnTransferOrb(fromP: Vector3, toP: Vector3, delaySec: number)
			task.delay(delaySec, function()
				local orb = Instance.new("Part")
				orb.Name = "GhostCargoOrb"
				orb.Shape = Enum.PartType.Ball
				orb.Size = Vector3.new(0.85, 0.85, 0.85)
				orb.Color = Color3.fromRGB(112, 246, 255)
				orb.Material = Enum.Material.Neon
				orb.Anchored = true
				orb.CanCollide = false
				orb.CanQuery = false
				orb.CastShadow = false
				orb.CFrame = CFrame.new(fromP)
				orb.Parent = fxFolder
				local st = os.clock()
				local dur = 0.42
				local c: RBXScriptConnection? = nil
				c = RunService.RenderStepped:Connect(function()
					local a = math.clamp((os.clock() - st) / dur, 0, 1)
					if a >= 1 or not orb.Parent then
						if c then c:Disconnect() end
						if orb.Parent then orb:Destroy() end
						return
					end
					local p = fromP:Lerp(toP, a) + Vector3.new(0, math.sin(a * math.pi) * 3.8, 0)
					orb.CFrame = CFrame.new(p)
					orb.Transparency = a * 0.45
				end)
			end)
		end

		EffectsController.playSoundAt("RareHarmonic", tPos0, { pitch = 1.22, volume = 0.34 })

		local approachDur = 1.60
		local loadDur = 0.90
		local departDur = 1.90
		local totalDur = approachDur + loadDur + departDur
		local startAt = os.clock()
		local didLoadOrbs = false
		local departStartPos: Vector3? = nil
		local departStartFwd: Vector3? = nil
		local curPos = startWorld
		local curFwd = (tPos0 - startWorld)
		curFwd = if curFwd.Magnitude > 0.01 then Vector3.new(curFwd.X, 0, curFwd.Z).Unit else tFwd0

		local conn: RBXScriptConnection? = nil
		conn = RunService.RenderStepped:Connect(function(dt)
			local elapsed = os.clock() - startAt
			if elapsed >= totalDur or not built.model.Parent then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				if built.model.Parent then
					built.model:Destroy()
				end
				return
			end

			local safeDt = math.min(dt, 0.05)
			local waveBob = math.sin(elapsed * 2.8) * 0.24
			local waveRoll = math.sin(elapsed * 2.1) * math.rad(4.2)
			local lidOpenRad = 0

			if elapsed < approachDur then
				-- PHASE 1: Ghostly Fade-In + Live-Tracking Curved Approach alongside Boat!
				local a = elapsed / approachDur
				local ease = 1 - ((1 - a) ^ 3)
				local tPos, tFwd, tRgt = getLiveTargetFrame()
				local dockPos = tPos + tRgt * (sideSign * (boatHalfW + 6.5))
				local spawnAnchor = tPos + tRgt * (sideSign * (boatHalfW + 34)) - tFwd * 24
				local ctrlPt = tPos + tRgt * (sideSign * (boatHalfW + 22)) - tFwd * 6
				local inv = 1 - ease
				curPos = spawnAnchor * (inv * inv) + ctrlPt * (2 * inv * ease) + dockPos * (ease * ease)
				-- Quadratic Bezier tangent blended smoothly to match boat heading at docking!
				local tang = ((ctrlPt - spawnAnchor) * (2 * inv) + (dockPos - ctrlPt) * (2 * ease))
				local wantFwd = if tang.Magnitude > 0.05 then Vector3.new(tang.X, 0, tang.Z).Unit else tFwd
				wantFwd = wantFwd:Lerp(tFwd, ease * ease).Unit
				local nextH, turnRate = steerHeadingSmooth(curFwd, wantFwd, 4.0, safeDt)
				curFwd = nextH
				local bank = math.clamp(-turnRate * 0.16, -math.rad(14), math.rad(14))
				local cf = CFrame.lookAt(Vector3.new(curPos.X, 0.85 + waveBob, curPos.Z), Vector3.new(curPos.X, 0.85 + waveBob, curPos.Z) + curFwd)
					* CFrame.Angles(0, 0, waveRoll + bank)
				built.model:PivotTo(cf)
				setGhostOpacity(math.clamp(a / 0.65, 0, 1))
			elseif elapsed < (approachDur + loadDur) then
				-- PHASE 2: Parallel Hold beside Boat + Mini-Chest Lid Pop + Glowing Cargo Orbs!
				local b = (elapsed - approachDur) / loadDur
				local tPos, tFwd, tRgt = getLiveTargetFrame()
				local dockPos = tPos + tRgt * (sideSign * (boatHalfW + 6.5))
				curPos = curPos:Lerp(dockPos, math.min(1, safeDt * 10))
				local nextH = steerHeadingSmooth(curFwd, tFwd, 4.5, safeDt)
				curFwd = nextH
				local cf = CFrame.lookAt(Vector3.new(curPos.X, 0.85 + waveBob, curPos.Z), Vector3.new(curPos.X, 0.85 + waveBob, curPos.Z) + curFwd)
					* CFrame.Angles(0, 0, waveRoll)
				built.model:PivotTo(cf)
				lidOpenRad = math.sin(b * math.pi) * math.rad(-54)
				setGhostOpacity(1.0)

				if not didLoadOrbs then
					didLoadOrbs = true
					local chestWorld = (cf * CFrame.new(0, 1.8, 0.15)).Position
					local srcPos = tPos + Vector3.new(0, 3.2, 0)
					spawnTransferOrb(srcPos, chestWorld, 0.05)
					spawnTransferOrb(srcPos + tRgt * 1.2, chestWorld, 0.18)
					spawnTransferOrb(srcPos - tRgt * 1.0, chestWorld, 0.30)
					EffectsController.spawnSplash(dockPos + Vector3.new(0, 0.2, 0), 1.4)
					EffectsController.playSoundAt("PearlDrop", dockPos, { pitch = 1.15, volume = 0.36 })
				end
			else
				-- PHASE 3: Drift Away Toward Harbor (-134, 0.85, 0) & Ghostly Fade-Out!
				local c = math.clamp((elapsed - approachDur - loadDur) / departDur, 0, 1)
				if not departStartPos then
					departStartPos = curPos
					departStartFwd = curFwd
					EffectsController.playSoundAt("Splash", curPos, { pitch = 0.85, volume = 0.30 })
				end
				local originD = departStartPos :: Vector3
				local toHarbor = Vector3.new(-134 - originD.X, 0, 0 - originD.Z)
				local harborDir = if toHarbor.Magnitude > 5 then toHarbor.Unit else (departStartFwd or Vector3.new(0, 0, -1))
				local nextH, turnRate = steerHeadingSmooth(curFwd, harborDir, 2.8, safeDt)
				curFwd = nextH
				local driftSpeed = 14 + c * 22
				curPos = curPos + curFwd * (driftSpeed * safeDt)
				local bank = math.clamp(-turnRate * 0.18, -math.rad(15), math.rad(15))
				local cf = CFrame.lookAt(Vector3.new(curPos.X, 0.85 + waveBob, curPos.Z), Vector3.new(curPos.X, 0.85 + waveBob, curPos.Z) + curFwd)
					* CFrame.Angles(math.rad(2.5 * c), 0, waveRoll + bank)
				built.model:PivotTo(cf)
				-- Smoothly fade away from 100% spectral -> 0% invisible over the last 75% of departure!
				local fadeOut = 1 - math.clamp((c - 0.15) / 0.85, 0, 1)
				setGhostOpacity(fadeOut)
			end

			-- Apply mini-chest lid hinge rotation relative to SkiffHullCore
			if built.model.PrimaryPart and built.lidPivot.Parent then
				local hingeWorldCF = built.model.PrimaryPart.CFrame * CFrame.new(0, -0.20, -0.20) * built.lidBaseLocalCF
				built.lidPivot:PivotTo(hingeWorldCF * CFrame.Angles(lidOpenRad, 0, 0))
			end
		end)
	end

	Net.get("ChestDelivered").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		animateGhostCourierBoat(payload)
		if tonumber(payload.ownerUserId) == localPlayer.UserId then
			local cd = tonumber(payload.cooldownSeconds) or HarborConfig.Chest.deliveryCooldownSeconds or 12
			deliverCourierCooldownEndsAt = os.clock() + cd
			local moved = tonumber(payload.moved) or 0
			local cCount = tonumber(payload.chestCount) or 0
			local cCap = tonumber(payload.chestCapacity) or 40
			ToastQueue.push({
				text = string.format("👻 Ghost Courier delivered %d fish to your Harbor Chest (%d/%d)!", moved, cCount, cCap),
				color = Color3.fromRGB(112, 242, 255),
				duration = 3.0,
				channel = "Center",
				priority = "High",
				mergeKey = "GhostCourierDelivered",
			})
		end
	end)

	local function getOwnBoatModel(): Model?
		local folder = workspace:FindFirstChild("PlayerBoats")
		if not folder then
			return nil
		end
		local m = folder:FindFirstChild("Boat_" .. tostring(localPlayer.UserId))
		return if m and m:IsA("Model") then m else nil
	end

	local function isStandingOnOwnBoat(): boolean
		local ownBoat = getOwnBoatModel()
		if not ownBoat or not ownBoat.PrimaryPart then
			return false
		end
		local char = localPlayer.Character
		if not char or char:GetAttribute("OnBoat") ~= true then
			return false
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not (hrp and hrp:IsA("BasePart")) then
			return false
		end
		local rel = ownBoat.PrimaryPart.CFrame:PointToObjectSpace(hrp.Position)
		local half = ownBoat.PrimaryPart.Size * 0.5
		return math.abs(rel.X) <= (half.X + 1.2) and math.abs(rel.Z) <= (half.Z + 1.4) and rel.Y >= 0.5 and rel.Y <= 26.0
	end

	local function refreshBoatLightButtonStyle()
		if not boatLightToggleBtn or not boatLightStroke then
			return
		end
		if currentBoatLightsOn then
			boatLightToggleBtn.BackgroundColor3 = Color3.fromRGB(72, 56, 20)
			boatLightToggleBtn.TextColor3 = Palette.HarborModal.BrassGold
			boatLightStroke.Color = Palette.HarborModal.BrassGold
			boatLightToggleBtn.TextTransparency = 0
		else
			boatLightToggleBtn.BackgroundColor3 = Palette.HarborModal.CardDark
			boatLightToggleBtn.TextColor3 = Color3.fromRGB(168, 182, 202)
			boatLightStroke.Color = Palette.HudGlass.Border
			boatLightToggleBtn.TextTransparency = 0.16
		end
	end

		-- 2C. Modern Ergonomic Tiered Mobile Driving HUD (Pulled cleanly out of corners, Sculpted Ship's Helm + Tactile Throttle Console)
		local mobileDriveHud = Instance.new("Frame")
		mobileDriveHud.Name = "MobileDriveHud"
		mobileDriveHud.Size = UDim2.fromScale(1, 1)
		mobileDriveHud.BackgroundTransparency = 1
		mobileDriveHud.Visible = false
		mobileDriveHud.ZIndex = 34
		mobileDriveHud.Parent = overlayGui

		-- Lifted Stepped-Pixel Speedometer Telemetry Pill (Center-Bottom, clear of XP bar!)
		local speedoPill = Instance.new("Frame")
		speedoPill.Name = "SpeedometerPill"
		speedoPill.Size = UDim2.fromOffset(118, 28)
		speedoPill.Position = UDim2.new(0.5, 0, 1, -28)
		speedoPill.AnchorPoint = Vector2.new(0.5, 1)
		speedoPill.BackgroundColor3 = Palette.HarborModal.FrameBg
		speedoPill.BackgroundTransparency = 0.08
		speedoPill.BorderSizePixel = 0
		speedoPill.ZIndex = 35
		speedoPill.Parent = mobileDriveHud
		local speedoScale = Instance.new("UIScale")
		speedoScale.Scale = 1
		speedoScale.Parent = speedoPill
		local speedoStroke = ChunkyUI.applyPixelChrome(speedoPill, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.FrameBg,
			bgTransparency = 0.08,
			borderColor = Palette.HarborModal.BrassGold,
			borderTransparency = 0.22,
			topInnerHighlight = true,
		})
		local speedoLbl = ChunkyUI.createLabel({
			name = "SpeedText",
			text = "0 KTS",
			size = UDim2.new(1, -8, 1, -5),
			position = UDim2.fromOffset(4, 0),
			textColor = Color3.fromRGB(238, 246, 255),
			textSize = 13,
			font = Palette.Fonts.Heading,
			parent = speedoPill,
			zIndex = 36,
			stroke = true,
		})
		local speedoTrack = Instance.new("Frame")
		speedoTrack.Name = "SpeedoMicroTrack"
		speedoTrack.Size = UDim2.new(1, -10, 0, 3)
		speedoTrack.Position = UDim2.new(0.5, 0, 1, -3)
		speedoTrack.AnchorPoint = Vector2.new(0.5, 1)
		speedoTrack.BackgroundColor3 = Color3.fromRGB(14, 20, 32)
		speedoTrack.BorderSizePixel = 0
		speedoTrack.ClipsDescendants = true
		speedoTrack.ZIndex = 36
		speedoTrack.Parent = speedoPill
		local speedoMicroFill = Instance.new("Frame")
		speedoMicroFill.Name = "SpeedoMicroFill"
		speedoMicroFill.Size = UDim2.fromScale(0, 1)
		speedoMicroFill.BackgroundColor3 = Color3.fromRGB(82, 218, 255)
		speedoMicroFill.BorderSizePixel = 0
		speedoMicroFill.ZIndex = 37
		speedoMicroFill.Parent = speedoTrack

		-- Level 1 Boat: Left/Right Arrow Steering Cluster (Inward & Upward Ergonomic Thumb Zone)
		local lv1ArrowBox = Instance.new("Frame")
		lv1ArrowBox.Name = "Lv1ArrowSteer"
		lv1ArrowBox.Size = UDim2.fromOffset(144, 68)
		lv1ArrowBox.Position = UDim2.new(0, 38, 1, -36)
		lv1ArrowBox.AnchorPoint = Vector2.new(0, 1)
		lv1ArrowBox.BackgroundTransparency = 1
		lv1ArrowBox.ZIndex = 35
		lv1ArrowBox.Parent = mobileDriveHud
		local lv1ArrowScale = Instance.new("UIScale")
		lv1ArrowScale.Scale = 1
		lv1ArrowScale.Parent = lv1ArrowBox

		local function mkDriveBtn(name: string, text: string, size: UDim2, pos: UDim2, anchor: Vector2, bgCol: Color3, parentInst: Instance): (TextButton, UIStroke)
			local btn = Instance.new("TextButton")
			btn.Name = name
			btn.Size = size
			btn.Position = pos
			btn.AnchorPoint = anchor
			btn.BackgroundColor3 = bgCol
			btn.BorderSizePixel = 0
			btn.Text = text
			btn.FontFace = Palette.Fonts.Heading
			btn.TextSize = 20
			btn.TextColor3 = Color3.fromRGB(246, 250, 255)
			btn.AutoButtonColor = false
			btn.ZIndex = 36
			btn.Parent = parentInst
			local st = ChunkyUI.applyPixelChrome(btn, {
				steps = 2,
				pixelSize = Palette.UI.PixelStep,
				bgColor = bgCol,
				bgTransparency = 0.08,
				borderColor = Palette.HudGlass.Border,
				buttonBevel = true,
				proxyText = true,
			})
			return btn, st
		end

		local arrowLeftBtn, arrowLeftStroke = mkDriveBtn("ArrowLeftBtn", "◀", UDim2.fromOffset(66, 66), UDim2.fromOffset(0, 0), Vector2.new(0, 0), Palette.HarborModal.CardDark, lv1ArrowBox)
		local arrowRightBtn, arrowRightStroke = mkDriveBtn("ArrowRightBtn", "▶", UDim2.fromOffset(66, 66), UDim2.fromOffset(76, 0), Vector2.new(0, 0), Palette.HarborModal.CardDark, lv1ArrowBox)

		-- Virtual Analog Joystick Control Cluster (Settings -> Preferences: Joystick mode, all boat tiers!)
		local joystickContainer = Instance.new("Frame")
		joystickContainer.Name = "JoystickSteerContainer"
		joystickContainer.Size = UDim2.fromOffset(148, 148)
		joystickContainer.Position = UDim2.new(0, 38, 1, -36)
		joystickContainer.AnchorPoint = Vector2.new(0, 1)
		joystickContainer.BackgroundTransparency = 1
		joystickContainer.Visible = false
		joystickContainer.ZIndex = 35
		joystickContainer.Parent = mobileDriveHud
		local joystickScale = Instance.new("UIScale")
		joystickScale.Scale = 1
		joystickScale.Parent = joystickContainer

		local joyBase = Instance.new("Frame")
		joyBase.Name = "JoystickBase"
		joyBase.Size = UDim2.fromOffset(140, 140)
		joyBase.Position = UDim2.fromScale(0.5, 0.5)
		joyBase.AnchorPoint = Vector2.new(0.5, 0.5)
		joyBase.BackgroundColor3 = Palette.HarborModal.FrameBg
		joyBase.BackgroundTransparency = 0.14
		joyBase.BorderSizePixel = 0
		joyBase.ZIndex = 35
		joyBase.Parent = joystickContainer
		local joyBaseCorner = Instance.new("UICorner")
		joyBaseCorner.CornerRadius = UDim.new(1, 0)
		joyBaseCorner.Parent = joyBase
		local joyBaseStroke = ChunkyUI.addStroke(joyBase, 3, Palette.HarborModal.BrassGold)

		local joyInnerRing = Instance.new("Frame")
		joyInnerRing.Size = UDim2.fromOffset(82, 82)
		joyInnerRing.Position = UDim2.fromScale(0.5, 0.5)
		joyInnerRing.AnchorPoint = Vector2.new(0.5, 0.5)
		joyInnerRing.BackgroundTransparency = 1
		joyInnerRing.ZIndex = 36
		joyInnerRing.Parent = joyBase
		local joyInnerCorner = Instance.new("UICorner")
		joyInnerCorner.CornerRadius = UDim.new(1, 0)
		joyInnerCorner.Parent = joyInnerRing
		local joyInnerStroke = ChunkyUI.addStroke(joyInnerRing, 1.5, Palette.HudGlass.Border)
		joyInnerStroke.Transparency = 0.45

		local joyPuck = Instance.new("Frame")
		joyPuck.Name = "JoystickPuck"
		joyPuck.Size = UDim2.fromOffset(54, 54)
		joyPuck.Position = UDim2.fromScale(0.5, 0.5)
		joyPuck.AnchorPoint = Vector2.new(0.5, 0.5)
		joyPuck.BackgroundColor3 = Palette.HarborModal.BrassGold
		joyPuck.BorderSizePixel = 0
		joyPuck.ZIndex = 38
		joyPuck.Parent = joyBase
		local joyPuckCorner = Instance.new("UICorner")
		joyPuckCorner.CornerRadius = UDim.new(1, 0)
		joyPuckCorner.Parent = joyPuck
		ChunkyUI.addStroke(joyPuck, 2.5, Palette.Colors.OutlineDark)

		local joyTouchPad = Instance.new("TextButton")
		joyTouchPad.Name = "JoystickTouchPad"
		joyTouchPad.Size = UDim2.fromScale(1, 1)
		joyTouchPad.BackgroundTransparency = 1
		joyTouchPad.Text = ""
		joyTouchPad.AutoButtonColor = false
		joyTouchPad.ZIndex = 40
		joyTouchPad.Parent = joystickContainer

		-- Level 2-5 Boats: Modern Sculpted Ship's Helm + Unified Top Rudder Capsule (Inward & Upward Thumb Zone, NO SENS clutter!)
		local helmContainer = Instance.new("Frame")
		helmContainer.Name = "HelmSteerContainer"
		helmContainer.Size = UDim2.fromOffset(152, 164)
		helmContainer.Position = UDim2.new(0, 38, 1, -36)
		helmContainer.AnchorPoint = Vector2.new(0, 1)
		helmContainer.BackgroundTransparency = 1
		helmContainer.ZIndex = 35
		helmContainer.Parent = mobileDriveHud
		local helmScale = Instance.new("UIScale")
		helmScale.Scale = 1
		helmScale.Parent = helmContainer

		-- Unified Top Rudder Telemetry Capsule (144x22, zero rim overlap!)
		local rudderCapsule = Instance.new("Frame")
		rudderCapsule.Name = "RudderTelemetryCapsule"
		rudderCapsule.Size = UDim2.fromOffset(144, 22)
		rudderCapsule.Position = UDim2.new(0.5, 0, 0, 0)
		rudderCapsule.AnchorPoint = Vector2.new(0.5, 0)
		rudderCapsule.BackgroundColor3 = Palette.HarborModal.FrameBg
		rudderCapsule.BackgroundTransparency = 0.08
		rudderCapsule.BorderSizePixel = 0
		rudderCapsule.ZIndex = 36
		rudderCapsule.Parent = helmContainer
		ChunkyUI.applyPixelChrome(rudderCapsule, {
			steps = 1,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.FrameBg,
			bgTransparency = 0.08,
			borderColor = Palette.HarborModal.BrassGold,
			borderTransparency = 0.25,
			topInnerHighlight = true,
		})

		local rudderBg = Instance.new("Frame")
		rudderBg.Name = "RudderTrack"
		rudderBg.Size = UDim2.fromOffset(88, 8)
		rudderBg.Position = UDim2.new(0, 8, 0.5, 0)
		rudderBg.AnchorPoint = Vector2.new(0, 0.5)
		rudderBg.BackgroundColor3 = Palette.Colors.DarkInnerBg
		rudderBg.BorderSizePixel = 0
		rudderBg.ZIndex = 37
		rudderBg.Parent = rudderCapsule
		local rudderCenterTick = Instance.new("Frame")
		rudderCenterTick.Size = UDim2.fromOffset(2, 8)
		rudderCenterTick.Position = UDim2.fromScale(0.5, 0.5)
		rudderCenterTick.AnchorPoint = Vector2.new(0.5, 0.5)
		rudderCenterTick.BackgroundColor3 = Palette.Colors.NeutralLight
		rudderCenterTick.BackgroundTransparency = 0.45
		rudderCenterTick.BorderSizePixel = 0
		rudderCenterTick.ZIndex = 37
		rudderCenterTick.Parent = rudderBg
		local rudderPip = Instance.new("Frame")
		rudderPip.Name = "RudderPip"
		rudderPip.Size = UDim2.fromOffset(10, 10)
		rudderPip.Position = UDim2.fromScale(0.5, 0.5)
		rudderPip.AnchorPoint = Vector2.new(0.5, 0.5)
		rudderPip.BackgroundColor3 = Color3.fromRGB(98, 214, 255)
		rudderPip.BorderSizePixel = 0
		rudderPip.ZIndex = 38
		rudderPip.Parent = rudderBg
		ChunkyUI.addStroke(rudderPip, 1.4, Palette.Colors.OutlineDark)

		local rudderDegLbl = ChunkyUI.createLabel({
			name = "RudderDegLbl",
			text = "0°",
			size = UDim2.fromOffset(42, 20),
			position = UDim2.new(1, -6, 0.5, 0),
			anchorPoint = Vector2.new(1, 0.5),
			textColor = Palette.Colors.SailCream,
			textSize = 11,
			font = Palette.Fonts.Body,
			xAlign = Enum.TextXAlignment.Right,
			parent = rudderCapsule,
			zIndex = 38,
			stroke = true,
		})

		local helmTouchPad = Instance.new("TextButton")
		helmTouchPad.Name = "HelmTouchPad"
		helmTouchPad.Size = UDim2.fromOffset(136, 136)
		helmTouchPad.Position = UDim2.new(0.5, 0, 1, 0)
		helmTouchPad.AnchorPoint = Vector2.new(0.5, 1)
		helmTouchPad.BackgroundColor3 = Color3.fromRGB(16, 24, 38)
		helmTouchPad.BackgroundTransparency = 0.16
		helmTouchPad.BorderSizePixel = 0
		helmTouchPad.Text = ""
		helmTouchPad.AutoButtonColor = false
		helmTouchPad.ZIndex = 36
		helmTouchPad.Parent = helmContainer
		local helmTouchScale = Instance.new("UIScale")
		helmTouchScale.Scale = 1
		helmTouchScale.Parent = helmTouchPad
		local helmCorner = Instance.new("UICorner")
		helmCorner.CornerRadius = UDim.new(1, 0)
		helmCorner.Parent = helmTouchPad
		local helmPadStroke = Instance.new("UIStroke")
		helmPadStroke.Thickness = 2.4
		helmPadStroke.Color = Palette.HarborModal.BrassGold
		helmPadStroke.Transparency = 0.28
		helmPadStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		helmPadStroke.Parent = helmTouchPad

		-- Subtle inner compass ring + 12-o'clock golden heading marker
		local helmInnerBezel = Instance.new("Frame")
		helmInnerBezel.Name = "HelmInnerBezel"
		helmInnerBezel.Size = UDim2.fromOffset(118, 118)
		helmInnerBezel.Position = UDim2.fromScale(0.5, 0.5)
		helmInnerBezel.AnchorPoint = Vector2.new(0.5, 0.5)
		helmInnerBezel.BackgroundTransparency = 1
		helmInnerBezel.ZIndex = 36
		helmInnerBezel.Parent = helmTouchPad
		local bezelCorner = Instance.new("UICorner")
		bezelCorner.CornerRadius = UDim.new(1, 0)
		bezelCorner.Parent = helmInnerBezel
		local bezelStroke = Instance.new("UIStroke")
		bezelStroke.Thickness = 1.2
		bezelStroke.Color = Color3.fromRGB(110, 148, 186)
		bezelStroke.Transparency = 0.55
		bezelStroke.Parent = helmInnerBezel

		local topHeadingMarker = Instance.new("Frame")
		topHeadingMarker.Name = "TopHeadingMarker"
		topHeadingMarker.Size = UDim2.fromOffset(6, 6)
		topHeadingMarker.Position = UDim2.new(0.5, 0, 0, 4)
		topHeadingMarker.AnchorPoint = Vector2.new(0.5, 0.5)
		topHeadingMarker.Rotation = 45
		topHeadingMarker.BackgroundColor3 = Palette.HarborModal.BrassGold
		topHeadingMarker.BorderSizePixel = 0
		topHeadingMarker.ZIndex = 38
		topHeadingMarker.Parent = helmTouchPad

		local helmWheel = Instance.new("Frame")
		helmWheel.Name = "HelmWheelGraphic"
		helmWheel.Size = UDim2.fromOffset(118, 118)
		helmWheel.Position = UDim2.fromScale(0.5, 0.5)
		helmWheel.AnchorPoint = Vector2.new(0.5, 0.5)
		helmWheel.BackgroundTransparency = 1
		helmWheel.ZIndex = 37
		helmWheel.Parent = helmTouchPad

		local helmRim = Instance.new("Frame")
		helmRim.Name = "HelmRim"
		helmRim.Size = UDim2.fromOffset(88, 88)
		helmRim.Position = UDim2.fromScale(0.5, 0.5)
		helmRim.AnchorPoint = Vector2.new(0.5, 0.5)
		helmRim.BackgroundTransparency = 1
		helmRim.ZIndex = 37
		helmRim.Parent = helmWheel
		local rimCorner = Instance.new("UICorner")
		rimCorner.CornerRadius = UDim.new(1, 0)
		rimCorner.Parent = helmRim
		local helmRimStroke = Instance.new("UIStroke")
		helmRimStroke.Thickness = 7
		helmRimStroke.Color = Color3.fromRGB(168, 186, 208)
		helmRimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		helmRimStroke.Parent = helmRim

		local helmBrassRing = Instance.new("Frame")
		helmBrassRing.Name = "HelmBrassInnerRing"
		helmBrassRing.Size = UDim2.fromOffset(76, 76)
		helmBrassRing.Position = UDim2.fromScale(0.5, 0.5)
		helmBrassRing.AnchorPoint = Vector2.new(0.5, 0.5)
		helmBrassRing.BackgroundTransparency = 1
		helmBrassRing.ZIndex = 37
		helmBrassRing.Parent = helmWheel
		local brassRingCorner = Instance.new("UICorner")
		brassRingCorner.CornerRadius = UDim.new(1, 0)
		brassRingCorner.Parent = helmBrassRing
		local brassRingStroke = Instance.new("UIStroke")
		brassRingStroke.Thickness = 1.6
		brassRingStroke.Color = Palette.HarborModal.BrassGold
		brassRingStroke.Transparency = 0.25
		brassRingStroke.Parent = helmBrassRing

		local helmSpokes: { Frame } = {}
		local helmPegs: { Frame } = {}
		for sIdx = 1, 4 do
			local spoke = Instance.new("Frame")
			spoke.Name = "Spoke_" .. sIdx
			spoke.Size = UDim2.fromOffset(92, 6)
			spoke.Position = UDim2.fromScale(0.5, 0.5)
			spoke.AnchorPoint = Vector2.new(0.5, 0.5)
			spoke.Rotation = (sIdx - 1) * 45
			spoke.BackgroundColor3 = Color3.fromRGB(168, 186, 208)
			spoke.BorderSizePixel = 0
			spoke.ZIndex = 36
			spoke.Parent = helmWheel
			table.insert(helmSpokes, spoke)
		end
		-- 8 protruding chamfered brass grip handles for tactile MagicaVoxel ship-wheel silhouette
		for pIdx = 0, 7 do
			local ang = math.rad(pIdx * 45)
			local peg = Instance.new("Frame")
			peg.Name = "WheelPeg_" .. tostring(pIdx + 1)
			peg.Size = UDim2.fromOffset(10, 10)
			peg.Position = UDim2.new(0.5, math.cos(ang) * 51, 0.5, math.sin(ang) * 51)
			peg.AnchorPoint = Vector2.new(0.5, 0.5)
			peg.Rotation = pIdx * 45
			peg.BackgroundColor3 = Palette.Colors.HarborBrass
			peg.BorderSizePixel = 0
			peg.ZIndex = 37
			peg.Parent = helmWheel
			ChunkyUI.addStroke(peg, 1.5, Palette.Colors.OutlineDark)
			table.insert(helmPegs, peg)
		end

		local helmHub = Instance.new("Frame")
		helmHub.Name = "HelmHub"
		helmHub.Size = UDim2.fromOffset(28, 28)
		helmHub.Position = UDim2.fromScale(0.5, 0.5)
		helmHub.AnchorPoint = Vector2.new(0.5, 0.5)
		helmHub.BackgroundColor3 = Palette.Colors.HarborBrass
		helmHub.BorderSizePixel = 0
		helmHub.ZIndex = 38
		helmHub.Parent = helmWheel
		local hubCorner = Instance.new("UICorner")
		hubCorner.CornerRadius = UDim.new(1, 0)
		hubCorner.Parent = helmHub
		ChunkyUI.addStroke(helmHub, 2, Palette.Colors.OutlineDark)
		local hubCore = Instance.new("Frame")
		hubCore.Name = "HelmHubCore"
		hubCore.Size = UDim2.fromOffset(10, 10)
		hubCore.Position = UDim2.fromScale(0.5, 0.5)
		hubCore.AnchorPoint = Vector2.new(0.5, 0.5)
		hubCore.Rotation = 45
		hubCore.BackgroundColor3 = Color3.fromRGB(255, 240, 178)
		hubCore.BorderSizePixel = 0
		hubCore.ZIndex = 39
		hubCore.Parent = helmHub

		local baseHelmRimCol = Color3.fromRGB(168, 186, 208)
		local function applyHelmTheme(boatId: string)
			local rimCol = Color3.fromRGB(168, 186, 208)
			local hubCol = Palette.Colors.HeaderSky
			local pegCol = Color3.fromRGB(224, 178, 72)
			if boatId == "SolarYacht" then
				rimCol = Color3.fromRGB(244, 246, 250)
				hubCol = Palette.Colors.HarborBrass
			elseif boatId == "RoyalSchooner" then
				rimCol = Color3.fromRGB(162, 96, 48)
				hubCol = Palette.Colors.HarborBrass
				pegCol = Color3.fromRGB(246, 204, 88)
			end
			baseHelmRimCol = rimCol
			helmRimStroke.Color = rimCol
			helmHub.BackgroundColor3 = hubCol
			for _, sp in ipairs(helmSpokes) do
				sp.BackgroundColor3 = rimCol
			end
			for _, pg in ipairs(helmPegs) do
				pg.BackgroundColor3 = pegCol
			end
		end

		-- Right-Side Ergonomic Throttle + Cruise LED + Boost Console (Pulled cleanly inward/upward!)
		local rightDriveBox = Instance.new("Frame")
		rightDriveBox.Name = "RightDriveCluster"
		rightDriveBox.Size = UDim2.fromOffset(154, 156)
		rightDriveBox.Position = UDim2.new(1, -34, 1, -36)
		rightDriveBox.AnchorPoint = Vector2.new(1, 1)
		rightDriveBox.BackgroundTransparency = 1
		rightDriveBox.ZIndex = 35
		rightDriveBox.Parent = mobileDriveHud
		local rightDriveScale = Instance.new("UIScale")
		rightDriveScale.Scale = 1
		rightDriveScale.Parent = rightDriveBox

		local cruiseBtn, cruiseStroke = mkDriveBtn("CruiseBtn", "  CRUISE", UDim2.fromOffset(76, 26), UDim2.fromOffset(78, 0), Vector2.new(0, 0), Palette.HarborModal.FrameBg, rightDriveBox)
		cruiseBtn.TextSize = 10
		local cruiseLed = Instance.new("Frame")
		cruiseLed.Name = "CruiseLed"
		cruiseLed.Size = UDim2.fromOffset(7, 7)
		cruiseLed.Position = UDim2.new(0, 7, 0.5, 0)
		cruiseLed.AnchorPoint = Vector2.new(0, 0.5)
		cruiseLed.BackgroundColor3 = Color3.fromRGB(108, 126, 152)
		cruiseLed.BorderSizePixel = 0
		cruiseLed.ZIndex = 38
		cruiseLed.Parent = cruiseBtn
		ChunkyUI.addStroke(cruiseLed, 1, Palette.Colors.OutlineDark)

		local fwdBtn, fwdStroke = mkDriveBtn("ThrottleFwdBtn", "▲\nFWD", UDim2.fromOffset(76, 68), UDim2.fromOffset(78, 32), Vector2.new(0, 0), Palette.HarborModal.CardDark, rightDriveBox)
		fwdBtn.TextSize = 13
		local revBtn, revStroke = mkDriveBtn("ThrottleRevBtn", "▼\nREV", UDim2.fromOffset(76, 50), UDim2.fromOffset(78, 106), Vector2.new(0, 0), Palette.HarborModal.CardDark, rightDriveBox)
		revBtn.TextSize = 12

		-- Right-Side Boost Button (directly beside Forward Throttle!)
		local rightBoostBtn = Instance.new("TextButton")
		rightBoostBtn.Name = "RightMobileBoostBtn"
		rightBoostBtn.Size = UDim2.fromOffset(68, 124)
		rightBoostBtn.Position = UDim2.fromOffset(2, 32)
		rightBoostBtn.BackgroundColor3 = Palette.HarborModal.FrameBg
		rightBoostBtn.BackgroundTransparency = 0.08
		rightBoostBtn.BorderSizePixel = 0
		rightBoostBtn.Text = ""
		rightBoostBtn.AutoButtonColor = false
		rightBoostBtn.ClipsDescendants = true
		rightBoostBtn.ZIndex = 36
		rightBoostBtn.Parent = rightDriveBox
		local rightBoostStroke = ChunkyUI.applyPixelChrome(rightBoostBtn, {
			steps = 2,
			pixelSize = Palette.UI.PixelStep,
			bgColor = Palette.HarborModal.FrameBg,
			bgTransparency = 0.08,
			borderColor = Palette.HarborModal.BrassGold,
			topInnerHighlight = true,
		})
		local rightBoostTrack = Instance.new("Frame")
		rightBoostTrack.Size = UDim2.new(1, -10, 1, -10)
		rightBoostTrack.Position = UDim2.fromScale(0.5, 0.5)
		rightBoostTrack.AnchorPoint = Vector2.new(0.5, 0.5)
		rightBoostTrack.BackgroundColor3 = Palette.Colors.DarkInnerBg
		rightBoostTrack.BorderSizePixel = 0
		rightBoostTrack.ClipsDescendants = true
		rightBoostTrack.ZIndex = 36
		rightBoostTrack.Parent = rightBoostBtn
		local rightBoostFill = Instance.new("Frame")
		rightBoostFill.Size = UDim2.fromScale(1, 1)
		rightBoostFill.Position = UDim2.fromScale(0, 1)
		rightBoostFill.AnchorPoint = Vector2.new(0, 1)
		rightBoostFill.BackgroundColor3 = Palette.Colors.HeaderSky
		rightBoostFill.BorderSizePixel = 0
		rightBoostFill.ZIndex = 37
		rightBoostFill.Parent = rightBoostTrack
		ChunkyUI.attachHudIcon3D(rightBoostBtn, "SolarSurgeBolt", UDim2.fromOffset(30, 30), UDim2.new(0.5, 0, 0.36, 0), Vector2.new(0.5, 0.5), 39)
		ChunkyUI.createLabel({
			name = "BoostLbl",
			text = "BOOST",
			size = UDim2.new(1, 0, 0, 18),
			position = UDim2.new(0.5, 0, 0.72, 0),
			anchorPoint = Vector2.new(0.5, 0.5),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 11,
			font = Palette.Fonts.Heading,
			parent = rightBoostBtn,
			zIndex = 39,
			stroke = true,
		})

		-- Multi-Touch Input State for Mobile Driving (non-fighting drag vs hold + center-tap quick straighten!)
		local mobileSteerLeftHeld = false
		local mobileSteerRightHeld = false
		local mobileFwdHeld = false
		local mobileRevHeld = false
		local mobileCruiseOn = false
		local prevMobileCruiseOn = false
		local helmUnwrappedDeg = 0
		local lv1HoldSteer = 0
		local helmPrevAngleRad: number? = nil
		local helmHoldPos: Vector3? = nil
		local lastHelmDragAt = 0
		local prevHelmAbsDeg = 0
		local helmTouchInput: InputObject? = nil
		local leftArrowInput: InputObject? = nil
		local rightArrowInput: InputObject? = nil
		local fwdTouchInput: InputObject? = nil
		local revTouchInput: InputObject? = nil
		local boostTouchInput: InputObject? = nil
		local joyTouchInput: InputObject? = nil
		local joyAxisX = 0
		local joyAxisY = 0

		local function getBoatControlMode(): "Wheel" | "Arrows" | "Joystick"
			local attr = localPlayer:GetAttribute("BoatControlMode")
			if attr == "Arrows" or attr == "Joystick" or attr == "Wheel" then
				return attr
			end
			return "Wheel"
		end

		local function wrapPi(a: number): number
			while a > math.pi do a -= math.pi * 2 end
			while a < -math.pi do a += math.pi * 2 end
			return a
		end

		local function updateHelmVisuals(steerVal: number)
			helmWheel.Rotation = helmUnwrappedDeg
			rudderPip.Position = UDim2.fromScale(0.5 + steerVal * 0.44, 0.5)
			local absS = math.abs(steerVal)
			local degInt = math.round(steerVal * 32)
			rudderDegLbl.Text = if degInt == 0 then "0°" elseif degInt > 0 then string.format("+%d°", degInt) else string.format("%d°", degInt)
			local glowCol = if absS >= 0.75
				then Palette.Colors.HarborBrass
				elseif absS >= 0.38 then Color3.fromRGB(168, 224, 186)
				else Color3.fromRGB(98, 214, 255)
			rudderPip.BackgroundColor3 = glowCol
			if helmTouchInput ~= nil or absS > 0.05 then
				helmRimStroke.Color = if absS > 0.12 then baseHelmRimCol:Lerp(glowCol, 0.55) else baseHelmRimCol
			else
				helmRimStroke.Color = baseHelmRimCol
			end
		end

		local function syncTouchGuiThumbstick(hideThumbstick: boolean)
			local pg = localPlayer:FindFirstChild("PlayerGui")
			local tg = if pg then pg:FindFirstChild("TouchGui") else nil
			local tcf = if tg then tg:FindFirstChild("TouchControlFrame") else nil
			if tcf and tcf:IsA("GuiObject") then
				tcf.Visible = not hideThumbstick
			end
		end

		local function pushMobileHelmState()
			if not mobileDriveHud.Visible then
				BoatMotionController.setMobileHelmInput(false, 0, 0)
				return
			end
			local ctrlMode = getBoatControlMode()
			local throttle = 0
			local steer = 0
			if ctrlMode == "Joystick" then
				if math.abs(joyAxisY) > 0.05 then
					mobileCruiseOn = false
					throttle = math.clamp(joyAxisY, -1, 1)
				elseif mobileFwdHeld then
					throttle = 1
				elseif mobileRevHeld then
					mobileCruiseOn = false
					throttle = -1
				elseif mobileCruiseOn then
					throttle = 1
				end
				steer = math.clamp(joyAxisX, -1, 1)
			else
				if mobileRevHeld then
					mobileCruiseOn = false
					throttle = -1
				elseif mobileFwdHeld or mobileCruiseOn then
					throttle = 1
				end
				if ctrlMode == "Arrows" then
					steer = math.clamp(lv1HoldSteer, -1, 1)
				else
					steer = math.clamp(helmUnwrappedDeg / 180, -1, 1)
				end
			end
			BoatMotionController.setMobileHelmInput(true, throttle, steer)
			cruiseBtn.BackgroundColor3 = if mobileCruiseOn then Palette.Colors.Success else Palette.HarborModal.FrameBg
			cruiseStroke.Color = if mobileCruiseOn then Color3.fromRGB(168, 255, 198) else Palette.HudGlass.Border
			cruiseLed.BackgroundColor3 = if mobileCruiseOn then Color3.fromRGB(118, 255, 158) else Color3.fromRGB(108, 126, 152)
			if mobileCruiseOn and not prevMobileCruiseOn then
				speedoScale.Scale = 1.10
				TweenService:Create(speedoScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			prevMobileCruiseOn = mobileCruiseOn
		end

		local function resetMobileDriveInputs()
			mobileSteerLeftHeld = false
			mobileSteerRightHeld = false
			mobileFwdHeld = false
			mobileRevHeld = false
			mobileCruiseOn = false
			prevMobileCruiseOn = false
			helmUnwrappedDeg = 0
			lv1HoldSteer = 0
			helmPrevAngleRad = nil
			helmHoldPos = nil
			lastHelmDragAt = 0
			prevHelmAbsDeg = 0
			helmTouchInput = nil
			leftArrowInput = nil
			rightArrowInput = nil
			fwdTouchInput = nil
			revTouchInput = nil
			boostTouchInput = nil
			joyTouchInput = nil
			joyAxisX = 0
			joyAxisY = 0
			joyPuck.Position = UDim2.fromScale(0.5, 0.5)
			joyBaseStroke.Color = Palette.HarborModal.BrassGold
			helmTouchScale.Scale = 1
			updateHelmVisuals(0)
			BoatMotionController.setMobileBoostHeld(false)
			BoatMotionController.setMobileHelmInput(false, 0, 0)
		end

		local function isTouchOrClick(inp: InputObject): boolean
			return inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1
		end

		arrowLeftBtn.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not leftArrowInput then
				leftArrowInput = inp
				mobileSteerLeftHeld = true
				arrowLeftBtn.BackgroundColor3 = Palette.Colors.HeaderSky
				arrowLeftStroke.Color = Color3.fromRGB(162, 232, 255)
				pushMobileHelmState()
			end
		end)
		arrowRightBtn.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not rightArrowInput then
				rightArrowInput = inp
				mobileSteerRightHeld = true
				arrowRightBtn.BackgroundColor3 = Palette.Colors.HeaderSky
				arrowRightStroke.Color = Color3.fromRGB(162, 232, 255)
				pushMobileHelmState()
			end
		end)
		fwdBtn.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not fwdTouchInput then
				fwdTouchInput = inp
				mobileFwdHeld = true
				fwdBtn.BackgroundColor3 = Palette.Colors.Success
				fwdStroke.Color = Color3.fromRGB(168, 255, 198)
				pushMobileHelmState()
			end
		end)
		revBtn.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not revTouchInput then
				revTouchInput = inp
				mobileRevHeld = true
				mobileCruiseOn = false
				revBtn.BackgroundColor3 = Palette.Colors.DangerAlert
				revStroke.Color = Color3.fromRGB(255, 180, 180)
				pushMobileHelmState()
			end
		end)
		cruiseBtn.Activated:Connect(function()
			mobileCruiseOn = not mobileCruiseOn
			EffectsController.playSound(if mobileCruiseOn then "ToggleOn" else "ToggleOff")
			pushMobileHelmState()
		end)
		rightBoostBtn.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not boostTouchInput and currentBoatHasBoost then
				boostTouchInput = inp
				BoatMotionController.setMobileBoostHeld(true)
			end
		end)

		local function updateHelmFromDrag(pos: Vector3)
			local centerX = helmTouchPad.AbsolutePosition.X + helmTouchPad.AbsoluteSize.X * 0.5
			local centerY = helmTouchPad.AbsolutePosition.Y + helmTouchPad.AbsoluteSize.Y * 0.5
			local dx = pos.X - centerX
			local dy = pos.Y - centerY
			local r = math.sqrt(dx * dx + dy * dy)
			helmHoldPos = pos
			local sens = math.clamp(tonumber(localPlayer:GetAttribute("MobileSteerSens")) or 1.0, 0.5, 1.8)
			if r >= 14 then
				local ang = math.atan2(dy, dx)
				if helmPrevAngleRad ~= nil then
					local dAng = wrapPi(ang - helmPrevAngleRad)
					if math.abs(dAng) >= 0.025 then
						lastHelmDragAt = os.clock()
					end
					helmUnwrappedDeg = math.clamp(helmUnwrappedDeg + math.deg(dAng) * (0.85 + 0.45 * sens), -240, 240)
				end
				helmPrevAngleRad = ang
			end
			local steer = math.clamp(helmUnwrappedDeg / 180, -1, 1)
			updateHelmVisuals(steer)
			pushMobileHelmState()
		end

		helmTouchPad.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not helmTouchInput then
				helmTouchInput = inp
				helmPadStroke.Color = Palette.Colors.HeaderSky
				helmTouchScale.Scale = 1.03
				local centerX = helmTouchPad.AbsolutePosition.X + helmTouchPad.AbsoluteSize.X * 0.5
				local centerY = helmTouchPad.AbsolutePosition.Y + helmTouchPad.AbsoluteSize.Y * 0.5
				local dx = inp.Position.X - centerX
				local dy = inp.Position.Y - centerY
				local rSq = dx * dx + dy * dy
				-- Center-Tap Quick Straighten on the helm medallion hub!
				if rSq <= 400 and math.abs(helmUnwrappedDeg) > 2 then
					helmUnwrappedDeg = 0
					helmPrevAngleRad = nil
					helmHoldPos = nil
					EffectsController.playSound("TabSwitch")
					updateHelmVisuals(0)
					pushMobileHelmState()
					return
				end
				helmPrevAngleRad = if rSq >= 196 then math.atan2(dy, dx) else nil
				helmHoldPos = inp.Position
				updateHelmFromDrag(inp.Position)
			end
		end)

		UserInputService.InputChanged:Connect(function(inp)
			if helmTouchInput ~= nil and inp == helmTouchInput then
				updateHelmFromDrag(inp.Position)
			end
		end)

		local function updateJoystickFromPos(pos: Vector3)
			local absPos = joyBase.AbsolutePosition
			local absSize = joyBase.AbsoluteSize
			local cx = absPos.X + absSize.X * 0.5
			local cy = absPos.Y + absSize.Y * 0.5
			local maxR = math.max(24, absSize.X * 0.36)
			local dx = pos.X - cx
			local dy = pos.Y - cy
			local dist = math.sqrt(dx * dx + dy * dy)
			if dist > maxR then
				dx = dx * (maxR / dist)
				dy = dy * (maxR / dist)
				dist = maxR
			end
			joyPuck.Position = UDim2.new(0.5, dx, 0.5, dy)
			local norm = dist / maxR
			if norm <= 0.14 then
				joyAxisX = 0
				joyAxisY = 0
			else
				local scaled = (norm - 0.14) / 0.86
				local ux = dx / math.max(1e-4, dist)
				local uy = dy / math.max(1e-4, dist)
				local sens = math.clamp(tonumber(localPlayer:GetAttribute("MobileSteerSens")) or 1.0, 0.5, 1.8)
				joyAxisX = math.clamp(ux * scaled * math.clamp(sens, 0.75, 1.35), -1, 1)
				joyAxisY = math.clamp(-uy * scaled, -1, 1)
			end
			pushMobileHelmState()
		end

		joyTouchPad.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not joyTouchInput then
				joyTouchInput = inp
				joyBaseStroke.Color = Color3.fromRGB(162, 232, 255)
				updateJoystickFromPos(inp.Position)
			end
		end)
		joyTouchPad.InputChanged:Connect(function(inp)
			if inp == joyTouchInput then
				updateJoystickFromPos(inp.Position)
			end
		end)

		RunService.RenderStepped:Connect(function(dt)
			if not mobileDriveHud.Visible then
				return
			end
			local safeDt = math.min(dt, 0.05)
			local sens = math.clamp(tonumber(localPlayer:GetAttribute("MobileSteerSens")) or 1.0, 0.5, 1.8)
			local ctrlMode = getBoatControlMode()

			if ctrlMode == "Joystick" then
				return
			elseif ctrlMode == "Arrows" then
				local targetLv1 = (if mobileSteerRightHeld then 1 else 0) - (if mobileSteerLeftHeld then 1 else 0)
				local rampSpd = if targetLv1 ~= 0 then (3.6 * sens) else 7.5
				lv1HoldSteer += (targetLv1 - lv1HoldSteer) * math.min(1, safeDt * rampSpd)
				if math.abs(lv1HoldSteer) < 0.01 and targetLv1 == 0 then
					lv1HoldSteer = 0
				end
				pushMobileHelmState()
			else
				local changed = false
				if helmTouchInput ~= nil and helmHoldPos ~= nil then
					-- Progressive hold-to-turn sensitivity: engages ONLY when finger is held stationary (never fights circular drag!)
					if (os.clock() - lastHelmDragAt) >= 0.12 then
						local centerX = helmTouchPad.AbsolutePosition.X + helmTouchPad.AbsoluteSize.X * 0.5
						local dx = helmHoldPos.X - centerX
						if math.abs(dx) >= 14 then
							local holdNorm = math.clamp(dx / 54, -1, 1)
							helmUnwrappedDeg = math.clamp(helmUnwrappedDeg + holdNorm * (210 * sens) * safeDt, -240, 240)
							changed = true
						end
					end
				elseif math.abs(helmUnwrappedDeg) > 0.25 then
					-- Smooth spring self-centering on release
					helmUnwrappedDeg *= math.exp(-safeDt * 5.2)
					if math.abs(helmUnwrappedDeg) <= 0.35 then
						helmUnwrappedDeg = 0
					end
					changed = true
				end
				if changed then
					local absDeg = math.abs(helmUnwrappedDeg)
					if prevHelmAbsDeg >= 6 and absDeg < 6 then
						EffectsController.playSound("TabSwitch")
					end
					prevHelmAbsDeg = absDeg
					local steer = math.clamp(helmUnwrappedDeg / 180, -1, 1)
					updateHelmVisuals(steer)
					pushMobileHelmState()
				end
			end
		end)

		UserInputService.InputEnded:Connect(function(inp)
			if inp == leftArrowInput then
				leftArrowInput = nil
				mobileSteerLeftHeld = false
				arrowLeftBtn.BackgroundColor3 = Palette.HudGlass.Bg
				arrowLeftStroke.Color = Palette.HudGlass.Border
				pushMobileHelmState()
			elseif inp == rightArrowInput then
				rightArrowInput = nil
				mobileSteerRightHeld = false
				arrowRightBtn.BackgroundColor3 = Palette.HudGlass.Bg
				arrowRightStroke.Color = Palette.HudGlass.Border
				pushMobileHelmState()
			elseif inp == fwdTouchInput then
				fwdTouchInput = nil
				mobileFwdHeld = false
				fwdBtn.BackgroundColor3 = Palette.HudGlass.Bg
				fwdStroke.Color = Palette.HudGlass.Border
				pushMobileHelmState()
			elseif inp == revTouchInput then
				revTouchInput = nil
				mobileRevHeld = false
				revBtn.BackgroundColor3 = Palette.HudGlass.Bg
				revStroke.Color = Palette.HudGlass.Border
				pushMobileHelmState()
			elseif inp == boostTouchInput then
				boostTouchInput = nil
				BoatMotionController.setMobileBoostHeld(false)
			elseif inp == helmTouchInput then
				helmTouchInput = nil
				helmPrevAngleRad = nil
				helmHoldPos = nil
				helmTouchScale.Scale = 1
				helmPadStroke.Color = Palette.HarborModal.BrassGold
				pushMobileHelmState()
			elseif inp == joyTouchInput then
				joyTouchInput = nil
				joyAxisX = 0
				joyAxisY = 0
				joyPuck.Position = UDim2.fromScale(0.5, 0.5)
				joyBaseStroke.Color = Palette.HarborModal.BrassGold
				pushMobileHelmState()
			end
		end)

	local function applyDrivingHudVisibility()
		local ui = UIState.get()
		local hideAll = ui.hudHidden or ui.hudDimmed
		local isTouch = InputMode.isTouch()
		local showCompassPref = (localPlayer:GetAttribute("ShowCompass") ~= false)
		local inMaze = tostring(Lighting:GetAttribute("_ActiveMazeZone") or "") ~= ""
		local stCur = State.get()
		local tutorialDone = (stCur ~= nil) and ((tonumber(stCur.questStep) or 1) > 5)
		local compassVisible = showCompassPref and (not hideAll) and (not ui.isCutscene) and (not inMaze) and (tutorialDone or isSeatedInBoat)
		compassOrbitContainer.Visible = compassVisible
		localPlayer:SetAttribute("_CompassDialVisible", compassVisible)
		updateCompassPosition()

		local showMobileDrive = isSeatedInBoat and isBoatDriver and isTouch and (not hideAll) and (not ui.isCutscene)
		mobileDriveHud.Visible = showMobileDrive
		syncTouchGuiThumbstick(showMobileDrive)
		local ctrlMode = getBoatControlMode()
		if showMobileDrive then
			lv1ArrowBox.Visible = (ctrlMode == "Arrows")
			helmContainer.Visible = (ctrlMode == "Wheel")
			joystickContainer.Visible = (ctrlMode == "Joystick")
			local isJoy = (ctrlMode == "Joystick")
			cruiseBtn.Visible = not isJoy
			fwdBtn.Visible = not isJoy
			revBtn.Visible = not isJoy
			if isJoy then
				rightDriveBox.Size = if currentBoatHasBoost then UDim2.fromOffset(88, 92) else UDim2.fromOffset(0, 0)
				rightBoostBtn.Size = UDim2.fromOffset(84, 88)
				rightBoostBtn.Position = UDim2.new(1, 0, 1, 0)
				rightBoostBtn.AnchorPoint = Vector2.new(1, 1)
			else
				rightDriveBox.Size = UDim2.fromOffset(154, 156)
				rightBoostBtn.Size = UDim2.fromOffset(68, 124)
				rightBoostBtn.Position = UDim2.fromOffset(2, 32)
				rightBoostBtn.AnchorPoint = Vector2.new(0, 0)
			end
			applyHelmTheme(currentBoatId)
			rightBoostBtn.Visible = currentBoatHasBoost
			pushMobileHelmState()
		else
			resetMobileDriveInputs()
		end

		local showBoost = isSeatedInBoat and isBoatDriver and currentBoatHasBoost and (not hideAll) and (not isTouch)
		boostCluster.Visible = showBoost
		if not showBoost and not showMobileDrive then
			BoatMotionController.setMobileBoostHeld(false)
			leftBoostScale.Scale = 1.0
		end
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		local bScale = math.clamp(vpH / 560, 0.72, 1.0)
		local mobileScale = math.clamp(math.min(vpW / 860, vpH / 460), 0.68, 1.0)
		local boostAnchorY = if vpH < 450 then 0.62 else 0.58
		boostCluster.Position = UDim2.new(1, -14, boostAnchorY, 0)
		leftBoostScale.Scale = bScale

		local showPcTelemetry = isSeatedInBoat and (not hideAll) and (not isTouch)
		pcSpeedoPill.Visible = showPcTelemetry
		if showPcTelemetry then
			local speedYOff = if showBoost then math.floor(86 * bScale) + 6 else 0
			pcSpeedoPill.Position = UDim2.new(1, -14, boostAnchorY, speedYOff)
		end

		-- Responsive ergonomic mobile driving cluster scaling & inward/upward thumb-zone padding!
		lv1ArrowScale.Scale = mobileScale
		helmScale.Scale = mobileScale
		joystickScale.Scale = mobileScale
		rightDriveScale.Scale = mobileScale
		local sidePad = math.clamp(math.floor(vpW * 0.042), 26, 44)
		local driveBottomOff = if vpH < 440 then 32 else 38
		lv1ArrowBox.Position = UDim2.new(0, sidePad, 1, -driveBottomOff)
		helmContainer.Position = UDim2.new(0, sidePad, 1, -driveBottomOff)
		joystickContainer.Position = UDim2.new(0, sidePad, 1, -driveBottomOff)
		rightDriveBox.Position = UDim2.new(1, -sidePad, 1, -driveBottomOff)
		local scaledDriveH = if ctrlMode == "Joystick"
			then (if currentBoatHasBoost then math.floor(92 * mobileScale) else 0)
			else math.floor(156 * mobileScale)

		local lightOffsetY = if showBoost
			then math.floor(86 * bScale) + 6
			else 0
		lightScale.Scale = if isTouch then math.clamp(mobileScale * 1.06, 0.78, 1.0) else bScale

		local showLightBtn = isSeatedInBoat and isBoatDriver and (not hideAll)
		boatLightToggleBtn.Visible = showLightBtn
		if showLightBtn then
			if isTouch then
				-- Right edge cleanly above mobile throttle/boost console!
				boatLightToggleBtn.AnchorPoint = Vector2.new(1, 1)
				boatLightToggleBtn.Position = UDim2.new(1, -sidePad, 1, -(driveBottomOff + scaledDriveH + 10))
			else
				-- Cleanly left of the PC Speedometer pill so Boost, Speedo, Lights & Courier never collide!
				boatLightToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
				boatLightToggleBtn.Position = UDim2.new(1, -138, boostAnchorY, lightOffsetY)
			end
			refreshBoatLightButtonStyle()
		end

		-- Right-edge Ghost Courier button positioning (responsive on phones & clear of mobile drive cluster!)
		if deliverCourierBtn then
			if courierScale then
				courierScale.Scale = if isTouch then math.clamp(mobileScale, 0.76, 0.94) else 1.0
			end
			deliverCourierBtn.AnchorPoint = Vector2.new(1, 1)
			if isTouch and showMobileDrive then
				local lightW = if showLightBtn then (math.floor(38 * lightScale.Scale) + 8) else 0
				deliverCourierBtn.Position = UDim2.new(1, -(sidePad + lightW), 1, -(driveBottomOff + scaledDriveH + 10))
			elseif isTouch then
				deliverCourierBtn.Position = UDim2.new(1, -sidePad, 1, -92)
			else
				deliverCourierBtn.Position = UDim2.new(1, -14, 1, -86)
			end
		end
	end

	local function toggleBoatLights()
		local canToggle = (isSeatedInBoat and isBoatDriver) or isStandingOnOwnBoat()
		if not canToggle then
			return
		end
		local ownBoat = getOwnBoatModel()
		local boatId = if ownBoat and type(ownBoat:GetAttribute("BoatId")) == "string"
			then tostring(ownBoat:GetAttribute("BoatId"))
			else currentBoatId
		local nextOn = not (if ownBoat then ownBoat:GetAttribute("LightsOn") == true else currentBoatLightsOn)
		currentBoatLightsOn = nextOn
		refreshBoatLightButtonStyle()
		EffectsController.playSound(if nextOn then "ToggleOn" else "ToggleOff")
		Net.get("ToggleBoatLights"):FireServer()
		local lightLabel = BoatBuilder.getLightLabel(boatId)
		ToastQueue.push({
			text = string.format(
				"💡 %s: %s%s",
				lightLabel,
				if nextOn then "ON" else "OFF",
				if InputMode.isPC() then "  [K]" else ""
			),
			color = if nextOn then Palette.Colors.HarborBrass else Palette.Colors.DarkMutedText,
			duration = 1.8,
			mergeKey = "BoatLightsToggle",
		})
	end

	boatLightToggleBtn.Activated:Connect(toggleBoatLights)

	-- ALWAYS-VISIBLE MARITIME WIND & OCEAN CURRENT WIDGET (Top-Left below Currency Bar / Auto-Fish on Mobile)
	local windCurrFrame = Instance.new("Frame")
	windCurrFrame.Name = "WindCurrentHud"
	windCurrFrame.Size = UDim2.fromOffset(186, 30)
	windCurrFrame.Position = UDim2.new(0, 12, 0, 104)
	windCurrFrame.BackgroundColor3 = Palette.HudGlass.Bg
	windCurrFrame.BackgroundTransparency = 0.18
	windCurrFrame.BorderSizePixel = 0
	windCurrFrame.Visible = false
	windCurrFrame.ZIndex = 12
	windCurrFrame.Parent = maritimeHudGui
	local windCurrStroke = ChunkyUI.applyPixelChrome(windCurrFrame, {
		steps = 2,
		pixelSize = Palette.UI.PixelStep,
		bgColor = Palette.HudGlass.Bg,
		bgTransparency = 0.18,
		borderColor = Palette.HudGlass.Border,
		strokeThickness = 1.4,
	})
	local windCurrScale = Instance.new("UIScale")
	windCurrScale.Scale = 1
	windCurrScale.Parent = windCurrFrame

	-- Pure-Roblox vector pixel chevron pointing right at Rotation = 0 (zero font-glyph dependency!)
	local function createDirectionalArrow(parent: Instance, color: Color3, zIndex: number): Frame
		local holder = Instance.new("Frame")
		holder.Name = "DirectionArrow"
		holder.Size = UDim2.fromOffset(16, 16)
		holder.Position = UDim2.fromOffset(0, 3)
		holder.BackgroundTransparency = 1
		holder.ZIndex = zIndex
		holder.Parent = parent

		local shaft = Instance.new("Frame")
		shaft.Size = UDim2.fromOffset(8, 2)
		shaft.Position = UDim2.new(0, 2, 0.5, 0)
		shaft.AnchorPoint = Vector2.new(0, 0.5)
		shaft.BackgroundColor3 = color
		shaft.BorderSizePixel = 0
		shaft.ZIndex = zIndex
		shaft.Parent = holder

		local topWing = Instance.new("Frame")
		topWing.Size = UDim2.fromOffset(7, 2)
		topWing.Position = UDim2.new(0, 7, 0.5, -2)
		topWing.AnchorPoint = Vector2.new(0, 0.5)
		topWing.Rotation = 38
		topWing.BackgroundColor3 = color
		topWing.BorderSizePixel = 0
		topWing.ZIndex = zIndex
		topWing.Parent = holder

		local botWing = Instance.new("Frame")
		botWing.Size = UDim2.fromOffset(7, 2)
		botWing.Position = UDim2.new(0, 7, 0.5, 2)
		botWing.AnchorPoint = Vector2.new(0, 0.5)
		botWing.Rotation = -38
		botWing.BackgroundColor3 = color
		botWing.BorderSizePixel = 0
		botWing.ZIndex = zIndex
		botWing.Parent = holder

		local tip = Instance.new("Frame")
		tip.Size = UDim2.fromOffset(3, 2)
		tip.Position = UDim2.new(0, 12, 0.5, 0)
		tip.AnchorPoint = Vector2.new(0, 0.5)
		tip.BackgroundColor3 = color
		tip.BorderSizePixel = 0
		tip.ZIndex = zIndex
		tip.Parent = holder

		return holder
	end

	local windRow = Instance.new("Frame")
	windRow.Size = UDim2.new(1, -12, 0, 22)
	windRow.Position = UDim2.fromOffset(6, 4)
	windRow.BackgroundTransparency = 1
	windRow.ZIndex = 13
	windRow.Parent = windCurrFrame

	local windArrowIcon = createDirectionalArrow(windRow, Palette.HarborModal.BrassGold, 14)

	local windTextLbl = Instance.new("TextLabel")
	windTextLbl.Size = UDim2.new(1, -22, 1, 0)
	windTextLbl.Position = UDim2.fromOffset(22, 0)
	windTextLbl.BackgroundTransparency = 1
	windTextLbl.FontFace = Palette.Fonts.Body
	windTextLbl.TextSize = 11
	windTextLbl.TextColor3 = Color3.new(1, 1, 1)
	windTextLbl.TextXAlignment = Enum.TextXAlignment.Left
	windTextLbl.Text = "WIND  NE • 6 KTS"
	windTextLbl.ZIndex = 14
	windTextLbl.Parent = windRow

	local currRow = Instance.new("Frame")
	currRow.Size = UDim2.new(1, -12, 0, 22)
	currRow.Position = UDim2.fromOffset(6, 28)
	currRow.BackgroundTransparency = 1
	currRow.Visible = false
	currRow.ZIndex = 13
	currRow.Parent = windCurrFrame

	local currArrowIcon = createDirectionalArrow(currRow, Color3.fromRGB(92, 232, 255), 14)

	local currTextLbl = Instance.new("TextLabel")
	currTextLbl.Size = UDim2.new(1, -22, 1, 0)
	currTextLbl.Position = UDim2.fromOffset(22, 0)
	currTextLbl.BackgroundTransparency = 1
	currTextLbl.FontFace = Palette.Fonts.Body
	currTextLbl.TextSize = 11
	currTextLbl.TextColor3 = Color3.fromRGB(162, 238, 255)
	currTextLbl.TextXAlignment = Enum.TextXAlignment.Left
	currTextLbl.Text = "CURR  SW • 4 KTS"
	currTextLbl.ZIndex = 14
	currTextLbl.Parent = currRow

	local lastWindUiAt = 0
	local function updateWindAndCurrentHud(forceSample: boolean)
		local showComp = if localPlayer then (localPlayer:GetAttribute("ShowCompass") ~= false) else true
		local uiSnap = UIState.get()
		local inMaze = tostring(Lighting:GetAttribute("_ActiveMazeZone") or "") ~= ""
		local isTouch = InputMode.isTouch()
		local mobileReelFocus = isTouch and uiSnap.isFishing
		local hudOff = uiSnap.hudHidden or uiSnap.hudDimmed or uiSnap.isCutscene or inMaze or mobileReelFocus
		windCurrFrame.Visible = showComp and (not hudOff)
		if not windCurrFrame.Visible then
			return
		end
		if not forceSample then
			return
		end
		local camVP = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local topSc = if isTouch
			then math.clamp(math.min(camVP.X / 1080, camVP.Y / 520), 0.56, 0.78)
			else math.clamp(math.min(camVP.X / 860, camVP.Y / 440), 0.64, 1.0)
		local topInset = GuiService:GetGuiInset()
		local sY = math.clamp(math.floor(topInset.Y) + 4, 46, 68)
		local topLeftBottomY = if localPlayer and type(localPlayer:GetAttribute("_TopLeftBarBottomY")) == "number"
			then tonumber(localPlayer:GetAttribute("_TopLeftBarBottomY")) :: number
			else (sY + math.floor(38 * topSc))
		local autoRowVis = isTouch and localPlayer ~= nil and (localPlayer:GetAttribute("_MobileAutoFishRowVisible") == true)
		local autoBottomY = if localPlayer and type(localPlayer:GetAttribute("_MobileAutoFishBottomY")) == "number"
			then tonumber(localPlayer:GetAttribute("_MobileAutoFishBottomY")) :: number
			else (topLeftBottomY + 34)
		local posX = if isTouch and uiSnap.isInBoat and not autoRowVis then 58 elseif isTouch then 10 else 12
		local posY = if autoRowVis then (autoBottomY + 5) else (topLeftBottomY + 6)
		windCurrFrame.Position = UDim2.new(0, posX, 0, posY)
		windCurrScale.Scale = if isTouch then math.clamp(topSc * 0.90, 0.66, 0.84) else math.clamp(topSc * 0.96, 0.66, 0.96)
		windTextLbl.TextSize = if isTouch then 10 else 11
		currTextLbl.TextSize = if isTouch then 10 else 11

		local lpHrpW = if localPlayer and localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local samplePos = if lpHrpW then lpHrpW.Position else Vector3.zero
		local wc = WhirlpoolMath.sampleWindAndCurrent(samplePos, if isSeatedInBoat then currentBoatId else nil, isBoosting, nil)
		windArrowIcon.Rotation = wc.windHeadingDeg - 90
		windTextLbl.Text = string.format("WIND  %s • %d KTS", wc.windCardinal, wc.windKnots)
		windTextLbl.TextColor3 = if wc.windTier == "Gale" then Color3.fromRGB(255, 138, 86)
			elseif wc.windTier == "Fresh" then Palette.HarborModal.BrassGold
			elseif wc.windTier == "Breeze" then Color3.fromRGB(168, 232, 255)
			else Color3.new(1, 1, 1)

		local showCurr = wc.hasCurrent or isSeatedInBoat
		currRow.Visible = showCurr
		local baseW = if wc.inMaelstrom then (if isTouch then 176 else 204) else (if isTouch then 160 else 186)
		windCurrFrame.Size = UDim2.fromOffset(baseW, if showCurr then (if isTouch then 50 else 54) else (if isTouch then 26 else 30))
		if showCurr then
			currArrowIcon.Rotation = wc.currentHeadingDeg - 90
			if wc.inMaelstrom then
				currTextLbl.Text = string.format("⚠ MAELSTROM %d KTS", wc.currentKnots)
				currTextLbl.TextColor3 = Color3.fromRGB(255, 108, 92)
				windCurrStroke.Color = Color3.fromRGB(255, 84, 72)
			else
				currTextLbl.Text = string.format("CURR  %s • %d KTS (%s)", wc.currentCardinal, wc.currentKnots, string.upper(wc.tidalSurge))
				currTextLbl.TextColor3 = Color3.fromRGB(142, 236, 255)
				windCurrStroke.Color = Palette.HudGlass.Border
			end
		else
			windCurrStroke.Color = Palette.HudGlass.Border
		end
	end

	UIState.onChanged(function()
		updateWindAndCurrentHud(true)
	end)
	InputMode.onChanged(function()
		updateWindAndCurrentHud(true)
	end)
	if localPlayer then
		localPlayer:GetAttributeChangedSignal("_MobileAutoFishRowVisible"):Connect(function()
			updateWindAndCurrentHud(true)
		end)
		localPlayer:GetAttributeChangedSignal("ShowCompass"):Connect(function()
			updateWindAndCurrentHud(true)
		end)
	end
	Lighting:GetAttributeChangedSignal("_ActiveMazeZone"):Connect(function()
		updateWindAndCurrentHud(true)
	end)

	-- Keep 💡 button indicator synced whenever Night Tide auto-toggles own boat lights!
	local function watchOwnBoatLights(m: Instance)
		if m:IsA("Model") and m.Name == "Boat_" .. tostring(localPlayer.UserId) then
			currentBoatLightsOn = (m:GetAttribute("LightsOn") == true)
			refreshBoatLightButtonStyle()
			m:GetAttributeChangedSignal("LightsOn"):Connect(function()
				currentBoatLightsOn = (m:GetAttribute("LightsOn") == true)
				refreshBoatLightButtonStyle()
			end)
		end
	end
	local function hookPlayerBoatsFolder(folder: Instance)
		for _, ch in ipairs(folder:GetChildren()) do
			watchOwnBoatLights(ch)
		end
		folder.ChildAdded:Connect(watchOwnBoatLights)
	end
	local existingBoatsFolder = workspace:FindFirstChild("PlayerBoats")
	if existingBoatsFolder then
		hookPlayerBoatsFolder(existingBoatsFolder)
	else
		workspace.ChildAdded:Connect(function(ch)
			if ch.Name == "PlayerBoats" then
				hookPlayerBoatsFolder(ch)
			end
		end)
	end

	UIState.onChanged(applyDrivingHudVisibility)
	State.onChanged(applyDrivingHudVisibility)
	Lighting:GetAttributeChangedSignal("_ActiveMazeZone"):Connect(applyDrivingHudVisibility)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.K and not UIState.get().hudDimmed then
			toggleBoatLights()
		end
	end)

	local function releaseLeftBoost()
		BoatMotionController.setMobileBoostHeld(false)
		leftBoostScale.Scale = 1.0
	end
	leftBoostBtn.MouseButton1Down:Connect(function()
		if not (isSeatedInBoat and isBoatDriver and currentBoatHasBoost) then
			return
		end
		BoatMotionController.setMobileBoostHeld(true)
		leftBoostScale.Scale = 0.93
	end)
	leftBoostBtn.MouseButton1Up:Connect(releaseLeftBoost)
	leftBoostBtn.MouseLeave:Connect(releaseLeftBoost)

	local function refreshLeftBoostVisibility()
		applyDrivingHudVisibility()
	end
	InputMode.onChanged(refreshLeftBoostVisibility)
	UIState.onChanged(refreshLeftBoostVisibility)
	State.onChanged(refreshLeftBoostVisibility)
	localPlayer:GetAttributeChangedSignal("BoatControlMode"):Connect(refreshLeftBoostVisibility)
	localPlayer:GetAttributeChangedSignal("ShowCompass"):Connect(refreshLeftBoostVisibility)

	-- Network Listeners
	Net.get("SharkWarning").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Bite")
		local sp = if type(payload) == "table" and type(payload.species) == "string" then payload.species else "GreatWhite"
		local meta = SharkModelBuilder.getMetadata(sp)
		ToastQueue.push({
			text = meta.warningToast,
			color = Palette.Colors.DangerAlert,
			duration = 2.0,
			priority = "High",
		})
		if type(payload) == "table" and payload.pos then
			local lungeOrigin: Vector3? = nil
			if stalker.model and stalker.model.Parent and stalker.state ~= "Hidden" then
				lungeOrigin = stalker.pos
				clearStalkerShark(5.0)
				workspace:SetAttribute("_ClientStalkerSharkState", "Lunging")
			end
			animateSharkCharge(payload.pos, if payload.isFirstBump then 0.95 else 1.45, lungeOrigin, sp)
		end
	end)

	Net.get("SharkBump").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Splash")
		if type(payload) == "table" and payload.pos then
			EffectsController.spawnSplash(payload.pos, 2.5)
		end
		local sp = if type(payload) == "table" and type(payload.species) == "string" then payload.species else "GreatWhite"
		local meta = SharkModelBuilder.getMetadata(sp)
		local rb = BoatsConfig.ById.Rowboat
		showOneTimeSharkPopup(
			"SharkBump",
			meta.bumpTitle,
			string.format(
				"That %s bumped you back to safety! Walk to the Harbor Shop to buy a %s (%s + %d Pearls) or stay on dry land.",
				meta.displayName,
				rb.displayName,
				Format.money(rb.price),
				rb.pearlCost
			)
		)
	end)

	Net.get("SharkChomp").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Chomp")
		EffectsController.triggerShake(1.0, 0.45)
		if type(payload) == "table" and payload.pos then
			EffectsController.spawnSplash(payload.pos, 3.0)
		end
		local sp = if type(payload) == "table" and type(payload.species) == "string" then payload.species else "GreatWhite"
		local meta = SharkModelBuilder.getMetadata(sp)
		task.delay(0.55, function()
			showOneTimeSharkPopup(
				"SharkChomp",
				meta.chompTitle,
				"Zero coins or fish lost! Stay aboard your Boat or climb onto island beaches, harbors, or lagoons to stay safe."
			)
		end)
	end)

	Net.get("MythicWhirlpool").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or typeof(payload.pos) ~= "Vector3" then
			return
		end
		local dur = math.max(0.8, tonumber(payload.duration) or 1.55)
		local uid = tonumber(payload.userId)
		local isVictim = (uid == Players.LocalPlayer.UserId)
		local victimPlayer = if uid then Players:GetPlayerByUserId(uid) else nil
		EffectsController.postChatAnnouncement("Whirlpool", {
			playerName = if victimPlayer then victimPlayer.DisplayName else "An angler",
		})
		spawnMythicWhirlpoolVfx(payload.pos, dur, isVictim)
	end)

	Net.get("WhirlpoolEject").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Splash")
		if type(payload) == "table" and typeof(payload.slingshotVel) == "Vector3" then
			BoatMotionController.applyWhirlpoolSlingshot(payload.slingshotVel)
		end
	end)

	Net.get("BoatDropped").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and typeof(payload.berthPos) == "Vector3" then
			EffectsController.playSoundAt("Horn", payload.berthPos)
			EffectsController.playSoundAt("Splash", payload.berthPos, { pitch = 0.85, volume = 0.40 })
			EffectsController.spawnSplash(payload.berthPos, 2.4)
		else
			EffectsController.playSound("Horn")
		end
	end)

	Net.get("BoatStateSync").OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" or not payload.seated then
			isSeatedInBoat = false
			isBoatDriver = false
			currentBoatHasBoost = false
			Players.LocalPlayer:SetAttribute("_CompassDialVisible", false)
			resetMobileDriveInputs()
			applyDrivingHudVisibility()
			return
		end
		resetMobileDriveInputs()
		isSeatedInBoat = true
		isBoatDriver = payload.isDriver == true
		currentBoatLocation = tostring(payload.location or "Home")
		currentBoatId = tostring(payload.boatId or "Rowboat")
		local bInfo = BoatsConfig.ById[currentBoatId]
		currentBoatHasBoost = (bInfo ~= nil and bInfo.boost ~= nil)
		currentBoatName = string.upper(tostring(payload.boatName or "YOUR BOAT"))
		if payload.lightsOn ~= nil then
			currentBoatLightsOn = payload.lightsOn == true
		end
		Players.LocalPlayer:SetAttribute("_CompassDialVisible", true)
		applyDrivingHudVisibility()
	end)

	-- Instant Touch Helm Arming on SeatPart change (zero wait for BoatStateSync round-trip!)
	local function bindImmediateTouchSeat(char: Model)
		local hum = char:WaitForChild("Humanoid", 6) :: Humanoid?
		if not hum then
			return
		end
		hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
			if InputMode.isTouch() then
				local sp = hum.SeatPart
				if sp and sp:IsA("VehicleSeat") and sp.Parent and sp.Parent:GetAttribute("OwnerUserId") == localPlayer.UserId then
					BoatMotionController.setMobileHelmInput(true, 0, 0)
				elseif not sp then
					resetMobileDriveInputs()
				end
			end
		end)
	end
	if localPlayer.Character then
		task.spawn(bindImmediateTouchSeat, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(function(newChar)
		isSeatedInBoat = false
		isBoatDriver = false
		currentBoatHasBoost = false
		localPlayer:SetAttribute("_CompassDialVisible", false)
		resetMobileDriveInputs()
		applyDrivingHudVisibility()
		task.spawn(bindImmediateTouchSeat, newChar)
	end)

	-- R6 & R15 Water-Exit Dock/Boat Hop Assist: pressing Jump while swimming against a pier/boat ledge gives a crisp hop-out!
	local lastWaterHopAt = 0
	local hopRayParams = RaycastParams.new()
	hopRayParams.FilterType = Enum.RaycastFilterType.Exclude
	hopRayParams.IgnoreWater = true
	UserInputService.JumpRequest:Connect(function()
		local nowT = os.clock()
		if (nowT - lastWaterHopAt) < 0.45 then
			return
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not char or not hum or not hrp or hum:GetState() ~= Enum.HumanoidStateType.Swimming then
			return
		end
		if hrp.Position.Y < -1.8 then
			return
		end
		hopRayParams.FilterDescendantsInstances = { char }
		local fwd = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		if fwd.Magnitude < 0.05 then
			return
		end
		local hit = workspace:Raycast(hrp.Position + Vector3.new(0, 1.4, 0), fwd.Unit * 4.5, hopRayParams)
		if hit and hit.Instance and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide then
			lastWaterHopAt = nowT
			hrp.AssemblyLinearVelocity = Vector3.new(fwd.Unit.X * 12, 38, fwd.Unit.Z * 12)
		end
	end)

	Net.get("AchievementUnlocked").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" then
			EffectsController.playSound("MilestoneClaim")
			EffectsController.postChatAnnouncement("Achievement", payload)
			ToastQueue.push({
				text = string.format("🏆 %s — %s", tostring(payload.title or "BADGE!"), tostring(payload.subtitle or "")),
				color = Palette.Colors.Highlight,
				duration = 3.2,
				priority = "High",
			})
		end
	end)

	Net.get("HotSpotChanged").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.spotIndex then
			updateHotSpotVisual(tonumber(payload.spotIndex) or 1)
		end
	end)

	-- Drifting Deep-Sea Hotspot Horizon Beacons (3 rotating open-sea golden-cyan rings + sky beacons!)
	local function rebuildDeepHotspotVisuals()
		for _, m in ipairs(deepHotspotModels) do
			if m.Parent then
				m:Destroy()
			end
		end
		table.clear(deepHotspotModels)
		table.clear(deepHotspotPositions)

		local rawJson = workspace:GetAttribute("DeepOceanHotspotsJson")
		if type(rawJson) ~= "string" or rawJson == "" then
			return
		end
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, rawJson)
		if not ok or type(decoded) ~= "table" then
			return
		end
		for idx, pt in ipairs(decoded) do
			if type(pt) == "table" and tonumber(pt.x) and tonumber(pt.z) then
				local pos = Vector3.new(tonumber(pt.x) :: number, tonumber(pt.y) or 0.5, tonumber(pt.z) :: number)
				table.insert(deepHotspotPositions, pos)

				local m = Instance.new("Model")
				m.Name = "DeepOceanHotspot_" .. tostring(idx)

				local outer = Instance.new("Part")
				outer.Name = "OuterRing"
				outer.Shape = Enum.PartType.Cylinder
				outer.Size = Vector3.new(0.24, 52, 52)
				outer.CFrame = CFrame.new(pos + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90))
				outer.Color = Color3.fromRGB(58, 224, 255)
				outer.Material = Enum.Material.Neon
				outer.Transparency = 0.62
				outer.Anchored = true
				outer.CanCollide = false
				outer.CanQuery = false
				outer.CanTouch = false
				outer.CastShadow = false
				outer.Parent = m

				local inner = Instance.new("Part")
				inner.Name = "InnerRing"
				inner.Shape = Enum.PartType.Cylinder
				inner.Size = Vector3.new(0.24, 20, 20)
				inner.CFrame = CFrame.new(pos + Vector3.new(0, 0.44, 0)) * CFrame.Angles(0, 0, math.rad(90))
				inner.Color = Color3.fromRGB(255, 206, 56)
				inner.Material = Enum.Material.Neon
				inner.Transparency = 0.52
				inner.Anchored = true
				inner.CanCollide = false
				inner.CanQuery = false
				inner.CanTouch = false
				inner.CastShadow = false
				inner.Parent = m

				-- Subtle translucent golden sea-mist (strictly above rings with zero overlap; barely visible on the distant Deep-Sea horizon!)
				local beacon = Instance.new("Part")
				beacon.Name = "SeaBeacon"
				beacon.Shape = Enum.PartType.Cylinder
				beacon.Size = Vector3.new(42, 6.5, 6.5)
				beacon.CFrame = CFrame.new(pos + Vector3.new(0, 22.0, 0)) * CFrame.Angles(0, 0, math.rad(90))
				beacon.Color = Color3.fromRGB(255, 224, 118)
				beacon.Material = Enum.Material.Neon
				beacon.Transparency = 0.85
				beacon.Anchored = true
				beacon.CanCollide = false
				beacon.CanQuery = false
				beacon.CanTouch = false
				beacon.CastShadow = false
				beacon.Parent = m

				local sp = Instance.new("ParticleEmitter")
				sp.Color = ColorSequence.new(Color3.fromRGB(255, 228, 112), Color3.fromRGB(82, 232, 255))
				sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
				sp.Lifetime = NumberRange.new(1.4, 2.4)
				sp.Rate = 12
				sp.Speed = NumberRange.new(5, 11)
				sp.EmissionDirection = Enum.NormalId.Top
				sp.LightEmission = 0.85
				sp.Parent = inner

				local bb = Instance.new("BillboardGui")
				bb.Name = "HotspotSign"
				bb.Size = UDim2.fromOffset(210, 44)
				bb.StudsOffset = Vector3.new(0, 11, 0)
				bb.MaxDistance = 190
				bb.AlwaysOnTop = false
				bb.Parent = inner
				local lbl = ChunkyUI.createLabel({
					name = "Text",
					text = "🌟 DEEP-SEA HOTSPOT\n+Luck • ×3 Legendary • +25% Val",
					size = UDim2.fromScale(1, 1),
					textColor = Color3.fromRGB(255, 224, 92),
					textSize = 12,
					font = Palette.Fonts.Heading,
					parent = bb,
					zIndex = 2,
					stroke = true,
				})
				lbl.BackgroundColor3 = Color3.fromRGB(14, 24, 44)
				lbl.BackgroundTransparency = 0.18
				ChunkyUI.addCorner(lbl, UDim.new(0, 8))
				ChunkyUI.addStroke(lbl, 2, Color3.fromRGB(255, 206, 56))

				m.Parent = fxFolder
				table.insert(deepHotspotModels, m)
			end
		end
	end

	spawnAmbientSharks()
	rebuildDeepHotspotVisuals()
	workspace:GetAttributeChangedSignal("DeepOceanHotspotsJson"):Connect(function()
		rebuildDeepHotspotVisuals()
		EffectsController.postChatAnnouncement("HotSpot", {
			text = "Deep-Sea Legendary Hotspots have drifted to new open-ocean coordinates!",
		})
	end)

	-- Live Marine Compass + Mythic Zone & Deep Ocean Arrival Atmosphere loop!
	task.spawn(function()
		local function cardinalDir(dx: number, dz: number): string
			if math.abs(dx) < 25 and math.abs(dz) < 25 then
				return "Here"
			end
			local ns = if dz > 20 then "S" elseif dz < -20 then "N" else ""
			local ew = if dx > 20 then "E" elseif dx < -20 then "W" else ""
			return ns .. ew
		end
		while true do
			task.wait(0.25)
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hrp then
				local p = hrp.Position
				local mythicIsland = workspace:FindFirstChild("MythicZoneIsland")
				local mythicDock = if mythicIsland then mythicIsland:FindFirstChild("MythicBoatParking", true) else nil
				local mythicPos = if mythicDock and mythicDock:IsA("BasePart") then mythicDock.Position + Vector3.new(0, 0, 50) else Vector3.new(190, 0, 760)
				local mythicDelta = mythicPos - p
				local mythicDist = math.floor(Vector3.new(mythicDelta.X, 0, mythicDelta.Z).Magnitude)
				local inMythicNow = mythicDist < 115

				-- Subtle Poseidon's Blessing biome lighting shift + arrival banner when entering Mythic Zone!
				if inMythicNow ~= wasInMythicZone then
					wasInMythicZone = inMythicNow
					if not mythicColorCorr or not mythicColorCorr.Parent then
						local cc = Instance.new("ColorCorrectionEffect")
						cc.Name = "MythicZoneAtmosphere"
						cc.Saturation = 0
						cc.Contrast = 0
						cc.TintColor = Color3.fromRGB(255, 255, 255)
						cc.Parent = Lighting
						mythicColorCorr = cc
					end
					if inMythicNow then
						EffectsController.playSound("MythicChord")
						ToastQueue.push({
							text = "🔱 Entered Mythic Zone — Boosted Mythic Chances Active!",
							color = Color3.fromRGB(58, 224, 255),
							duration = 3.2,
							channel = "Center",
							priority = "High",
						})
						TweenService:Create(mythicColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = 0.14,
							Contrast = 0.06,
							TintColor = Color3.fromRGB(224, 244, 255),
						}):Play()
					else
						TweenService:Create(mythicColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = 0,
							Contrast = 0,
							TintColor = Color3.fromRGB(255, 255, 255),
						}):Play()
					end
				end

				local inDeepOceanNow = (not inMythicNow) and ZonesConfig.isDeepOceanPosition(p)
				local nearestHotspotDist = math.huge
				local nearestHotspotDelta = Vector3.zero
				for _, hp in ipairs(deepHotspotPositions) do
					local dVec = hp - p
					local dMag = Vector3.new(dVec.X, 0, dVec.Z).Magnitude
					if dMag < nearestHotspotDist then
						nearestHotspotDist = dMag
						nearestHotspotDelta = dVec
					end
				end
				local inDeepHotspotNow = inDeepOceanNow and (nearestHotspotDist <= (ZonesConfig.DeepOcean.HotspotRadius or 60))

				-- Deep Ocean biome lighting & subtle horizon mist shift (makes the distant Harbor barely visible!)
				if inDeepOceanNow ~= wasInDeepOcean then
					wasInDeepOcean = inDeepOceanNow
					if not deepOceanColorCorr or not deepOceanColorCorr.Parent then
						local cc = Instance.new("ColorCorrectionEffect")
						cc.Name = "DeepOceanAtmosphere"
						cc.Saturation = 0
						cc.Contrast = 0
						cc.TintColor = Color3.fromRGB(255, 255, 255)
						cc.Parent = Lighting
						deepOceanColorCorr = cc
					end
					local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
					if atmo and baseAtmoDensity == nil then
						baseAtmoDensity = atmo.Density
						baseAtmoHaze = atmo.Haze
					end
					if inDeepOceanNow then
						ToastQueue.push({
							text = "🌊 Entered Deep Ocean — Legendary & Mythic Waters! (×2 Legendary)",
							color = Color3.fromRGB(72, 186, 255),
							duration = 3.0,
							channel = "Center",
							priority = "High",
							mergeKey = "DeepOceanEnter",
						})
						TweenService:Create(deepOceanColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = 0.08,
							Contrast = 0.05,
							TintColor = Color3.fromRGB(218, 232, 255),
						}):Play()
						if atmo then
							TweenService:Create(atmo, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								Density = 0.24,
								Haze = 1.45,
							}):Play()
						end
					else
						TweenService:Create(deepOceanColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = 0,
							Contrast = 0,
							TintColor = Color3.fromRGB(255, 255, 255),
						}):Play()
						if atmo then
							TweenService:Create(atmo, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								Density = baseAtmoDensity or 0.10,
								Haze = baseAtmoHaze or 0.60,
							}):Play()
						end
					end
				end
				if inDeepHotspotNow ~= wasInDeepHotspot then
					wasInDeepHotspot = inDeepHotspotNow
					if inDeepHotspotNow then
						EffectsController.playSound("RareHarmonic")
						ToastQueue.push({
							text = "🌟 Deep-Sea Hotspot! Stop your boat & cast for +Luck, ×3 Legendary & +25% Value!",
							color = Color3.fromRGB(255, 224, 92),
							duration = 3.2,
							channel = "Center",
							priority = "High",
							mergeKey = "DeepHotspotEnter",
						})
					end
				end

				-- Straits of Messina biome shift + arrival banner
				local mCenter = ZonesConfig.MessinaStraits.Center
				local inMessinaNow = math.abs(p.X - mCenter.X) <= (ZonesConfig.MessinaStraits.BasinHalfX or 950)
					and math.abs(p.Z - mCenter.Z) <= (ZonesConfig.MessinaStraits.BasinHalfZ or 950)
				if inMessinaNow ~= wasInMessinaZone then
					wasInMessinaZone = inMessinaNow
					if not messinaColorCorr or not messinaColorCorr.Parent then
						local cc = Instance.new("ColorCorrectionEffect")
						cc.Name = "MessinaStraitsAtmosphere"
						cc.Saturation = 0
						cc.Contrast = 0
						cc.TintColor = Color3.fromRGB(255, 255, 255)
						cc.Parent = Lighting
						messinaColorCorr = cc
					end
					if inMessinaNow then
						EffectsController.playSound("RareHarmonic")
						ToastQueue.push({
							text = "🌀 Entered Straits of Messina — Swordfish Trench & Aeolian Treasure Island! (×3 Species Value)",
							color = Color3.fromRGB(68, 244, 198),
							duration = 3.5,
							channel = "Center",
							priority = "High",
							mergeKey = "MessinaEnter",
						})
						TweenService:Create(messinaColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = 0.12,
							Contrast = 0.05,
							TintColor = Color3.fromRGB(228, 246, 255),
						}):Play()
					else
						TweenService:Create(messinaColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = 0,
							Contrast = 0,
							TintColor = Color3.fromRGB(255, 255, 255),
						}):Play()
					end
				end

				-- Modular Island Biomes (El Nido Islands, Trading Island, & future islands) + Secret Lagoon & Locked Barrier warnings!
				local curModId = IslandRegistry.resolveIslandZoneAt(p)
				if curModId ~= activeModularBiomeId then
					activeModularBiomeId = curModId
					activeLuckPocketId = nil
					if not modularColorCorr or not modularColorCorr.Parent then
						local cc = Instance.new("ColorCorrectionEffect")
						cc.Name = "ModularIslandAtmosphere"
						cc.Saturation = 0
						cc.Contrast = 0
						cc.TintColor = Color3.fromRGB(255, 255, 255)
						cc.Parent = Lighting
						modularColorCorr = cc
					end
					local spec = if curModId then IslandRegistry.ById[curModId] else nil
					if spec and spec.biome then
						EffectsController.playSound("RareHarmonic")
						ToastQueue.push({
							text = spec.biome.enterToast,
							color = spec.biome.bannerColor,
							duration = 3.5,
							channel = "Center",
							priority = "High",
							mergeKey = "ModularIslandEnter_" .. spec.id,
						})
						TweenService:Create(modularColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = spec.biome.ccSaturation,
							Contrast = spec.biome.ccContrast,
							TintColor = spec.biome.ccTint,
						}):Play()
					else
						TweenService:Create(modularColorCorr :: ColorCorrectionEffect, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							Saturation = 0,
							Contrast = 0,
							TintColor = Color3.fromRGB(255, 255, 255),
						}):Play()
					end
				end

				-- Hidden Lagoon / Secret Beach luck pocket discovery banner (e.g. El Nido Miniloc/Matinloc!)
				if curModId then
					local pocket = IslandRegistry.getActiveLuckPocket(curModId, p)
					local nextPocketId = if pocket then pocket.id else nil
					if nextPocketId ~= activeLuckPocketId then
						activeLuckPocketId = nextPocketId
						if pocket and pocket.toastText then
							EffectsController.playSound("RareHarmonic")
							ToastQueue.push({
								text = pocket.toastText,
								color = Color3.fromRGB(76, 248, 214),
								duration = 3.0,
								channel = "Side",
								priority = "Normal",
								mergeKey = "LuckPocket_" .. pocket.id,
							})
						end
					end
				end

				-- Approaching Sealed Future Island Barrier warning (e.g. Isla de Muerta!)
				local warnLock = IslandRegistry.getWarningLockedIslandAt(p)
				if warnLock and (os.clock() - lastLockedWarnAt) > 10 then
					lastLockedWarnAt = os.clock()
					ToastQueue.push({
						text = warnLock.warningMessage or warnLock.message,
						color = Color3.fromRGB(84, 246, 216),
						duration = 3.2,
						channel = "Center",
						priority = "High",
						mergeKey = "LockedIslandWarn_" .. warnLock.id,
					})
				end

				-- 90-stud Aeolian Treasure Island shimmer cue (gentle chime + toast when approaching a randomized chest!)
				local aeolianCenter = ZonesConfig.MessinaStraits.AeolianIslandCenter
				if (Vector3.new(p.X - aeolianCenter.X, 0, p.Z - aeolianCenter.Z)).Magnitude <= 420 then
					local tJson = workspace:GetAttribute("MessinaTreasuresJson")
					if type(tJson) == "string" and tJson ~= "" then
						local okT, list = pcall(HttpService.JSONDecode, HttpService, tJson)
						if okT and type(list) == "table" then
							for _, entry in ipairs(list) do
								if type(entry) == "table" and entry.x and entry.z then
									local d = math.sqrt((p.X - entry.x) ^ 2 + (p.Z - entry.z) ^ 2)
									if d <= 90 and d > 18 and (os.clock() - lastTreasureShimmerAt) > 12 then
										lastTreasureShimmerAt = os.clock()
										EffectsController.playSound("RareHarmonic")
										ToastQueue.push({
											text = "✨ Golden shimmer nearby! An Aeolian Treasure chest is within 90m!",
											color = Color3.fromRGB(255, 218, 72),
											duration = 2.6,
											channel = "Side",
											priority = "Normal",
											mergeKey = "AeolianShimmer",
										})
										break
									end
								end
							end
						end
					end
				end

				-- (Whirlpool intensity warning modal removed for clean sailing UI!)

				-- (60 FPS compass dial & vertical left-side boost updates run in RenderStepped below!)
			end
		end
	end)

	-- Smooth 60 FPS Upscaled Top-Left Compass + Left-Side Clean Boost Bar + 5Hz Offshore Ghost Courier Button updater
	local lastCourierCheck = 0
	RunService.RenderStepped:Connect(function()
		-- Update Offshore Ghost Courier HUD button visibility & live unlocked bag count / cooldown at 5Hz!
		local nowHud = os.clock()
		if deliverCourierBtn and (nowHud - lastCourierCheck) >= 0.2 then
			lastCourierCheck = nowHud
			local st = State.get()
			local uiSnap = UIState.get()
			local chestLvl = math.floor(tonumber(st and st.chestLevel) or 0)
			local eqBoat = st and st.equippedBoat
			local bInfo = if type(eqBoat) == "string" then BoatsConfig.ById[eqBoat] else nil
			local courierUnlocked = chestLvl >= 1 and bInfo ~= nil and (bInfo.order or 0) >= (HarborConfig.Chest.minCourierBoatOrder or 3)
			local lpChar = localPlayer.Character
			local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") else nil
			local isOffshore = false
			if lpChar and lpHrp and lpHrp:IsA("BasePart") then
				local p = lpHrp.Position
				local inBasin = p.X >= -442 and p.X <= 175 and p.Z >= -93 and p.Z <= 93
				isOffshore = isSeatedInBoat or (lpChar:GetAttribute("OnBoat") == true) or (st and st.onCoralBay == true) or (not inBasin)
			end
			local unlockedCount = 0
			for _, bf in ipairs((st and st.bagContents) or {}) do
				if type(bf) == "table" and bf.locked ~= true then
					unlockedCount += 1
				end
			end
			local cdRem = deliverCourierCooldownEndsAt - os.clock()
			local chestCount = tonumber(st and st.chestCount) or 0
			local chestCap = math.max(1, tonumber(st and st.chestCapacity) or 40)
			local hideEmptyMobile = InputMode.isTouch() and unlockedCount == 0 and cdRem <= 0.1 and chestCount < chestCap
			local showCourier = courierUnlocked and isOffshore and (not uiSnap.hudHidden) and (not uiSnap.hudDimmed) and (not hideEmptyMobile)
			deliverCourierBtn.Visible = showCourier
			if showCourier then
				local bagCap = math.max(1, tonumber(st and st.bagCapacity) or 5)
				if cdRem > 0.1 then
					deliverCourierLbl.Text = string.format("SAILING (%ds)", math.ceil(cdRem))
					deliverCourierBtn.BackgroundColor3 = Palette.HudGlass.BgDark
					deliverCourierStroke.Color = Palette.HudGlass.Border
				elseif chestCount >= chestCap then
					deliverCourierLbl.Text = "CHEST FULL"
					deliverCourierBtn.BackgroundColor3 = Color3.fromRGB(72, 22, 28)
					deliverCourierStroke.Color = Palette.Colors.DangerAlert
				elseif unlockedCount > 0 then
					deliverCourierLbl.Text = string.format("COURIER (%d)", unlockedCount)
					local bagNearlyFull = (tonumber(st and st.bagCount) or 0) / bagCap >= 0.80
					deliverCourierBtn.BackgroundColor3 = if bagNearlyFull then Color3.fromRGB(22, 72, 92) else Color3.fromRGB(18, 48, 72)
					if bagNearlyFull then
						local pulse = 0.5 + 0.5 * math.sin(os.clock() * 8)
						deliverCourierStroke.Color = Color3.fromRGB(112, 242, 255):Lerp(Palette.Colors.HeaderGold, pulse)
					else
						deliverCourierStroke.Color = Color3.fromRGB(98, 212, 246)
					end
				else
					deliverCourierLbl.Text = "COURIER (0)"
					deliverCourierBtn.BackgroundColor3 = Palette.HudGlass.Bg
					deliverCourierStroke.Color = Palette.HudGlass.Border
				end
			end
		end

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if compassOrbitContainer.Visible and hrp and hrp:IsA("BasePart") then
			local p = hrp.Position
			local look = hrp.CFrame.LookVector
			if isSeatedInBoat then
				local boatsFolder = workspace:FindFirstChild("PlayerBoats")
				local myBoat = if boatsFolder then boatsFolder:FindFirstChild("Boat_" .. tostring(localPlayer.UserId)) else nil
				if myBoat and myBoat:IsA("Model") and myBoat.PrimaryPart then
					look = myBoat.PrimaryPart.CFrame.LookVector
				end
			else
				local cam = workspace.CurrentCamera
				if cam then
					local cl = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
					if cl.Magnitude > 0.01 then
						look = cl.Unit
					end
				end
			end
			local headingRad = math.atan2(look.X, -look.Z)
			local headingDeg = math.deg(headingRad)

			-- Horizontal Compass Tape Scrolling (180px per 90° so W | NW | N | NE | E fits crisply!)
			local pxPerDeg = 1.75
			local halfW = 187
			for _, cEntry in ipairs(compassCardinals) do
				local diff = ((cEntry.deg - headingDeg + 180) % 360) - 180
				local xPos = halfW + diff * pxPerDeg
				local visible = math.abs(diff) <= 108
				cEntry.lbl.Visible = visible
				cEntry.tick.Visible = visible
				if visible then
					cEntry.lbl.Position = UDim2.new(0, math.floor(xPos + 0.5), 0.5, 0)
					cEntry.tick.Position = UDim2.new(0, math.floor(xPos + 22.5 * pxPerDeg + 0.5), 0.5, 0)
					local isCenter = math.abs(diff) <= 16
					local isMajor = (cEntry.deg % 90 == 0)
					if isCenter then
						cEntry.lbl.TextColor3 = Color3.fromRGB(255, 224, 112)
					elseif isMajor then
						cEntry.lbl.TextColor3 = Color3.fromRGB(236, 246, 255)
					else
						cEntry.lbl.TextColor3 = Color3.fromRGB(154, 186, 218)
					end
					local edgeFade = math.clamp((math.abs(diff) - 74) / 34, 0, 1)
					cEntry.lbl.TextTransparency = edgeFade
					cEntry.tick.BackgroundTransparency = 0.45 + edgeFade * 0.55
				end
			end

			local deg360 = math.floor((headingDeg % 360) + 0.5) % 360
			local dirNames = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
			local dirIdx = (math.floor((deg360 + 22.5) / 45) % 8) + 1
			compassHeadingBadge.Text = string.format("%s • %03d°", dirNames[dirIdx], deg360)

			local function angleToRibbonX(targetRad: number): number
				local dDeg = ((math.deg(targetRad - headingRad) + 180) % 360) - 180
				return math.clamp(195 + dDeg * pxPerDeg, 46, 344)
			end

			local st = State.get()
			local discovered = if st and type(st.discoveredLandmarks) == "table" then st.discoveredLandmarks else {}
			local pinOrder: { { x: number, prio: number, lbl: TextLabel } } = {}

			for id, entry in pairs(compassPinsById) do
				local lm = entry.info
				local unlocked = lm.unlockedByDefault or (discovered[id] == true)
				entry.pin.Visible = unlocked
				if unlocked then
					local dist = 0
					local ang = 0
					if lm.mode == "DeepOceanRing" then
						dist = math.floor(ZonesConfig.distanceToDeepOcean(p) + 0.5)
						local outward = Vector3.new(p.X - (-134), 0, p.Z)
						local deepDir = if outward.Magnitude >= 120 then outward.Unit else Vector3.new(0, 0, -1)
						ang = math.atan2(deepDir.X, -deepDir.Z)
						entry.lbl.Text = if dist <= 0 then "Deep Ocean • 0m" else string.format("Deep Ocean • %dm", dist)
						entry.lbl.TextTransparency = if dist <= 0 then 0.30 else 0
					else
						local targetPos = lm.position or Vector3.zero
						local delta = targetPos - p
						dist = math.floor(Vector3.new(delta.X, 0, delta.Z).Magnitude + 0.5)
						ang = if dist >= 5 then math.atan2(delta.X, -delta.Z) else math.pi
						if dist >= 1000 then
							entry.lbl.Text = string.format("%s • %.1fkm", lm.label, dist / 1000)
						else
							entry.lbl.Text = string.format("%s • %dm", lm.label, dist)
						end
						local fadeDist = if id == "Messina" then 220 else 90
						entry.lbl.TextTransparency = if dist < fadeDist then 0.35 else 0
					end
					local rx = angleToRibbonX(ang)
					entry.pin.Position = UDim2.fromOffset(math.floor(rx + 0.5), 50)
					table.insert(pinOrder, { x = rx, prio = math.max(1, dist), lbl = entry.lbl })
				end
			end

			-- Dynamic Current-Island Shipwright NPC Pin (visible while stepped onto Capo Peloro / Aeolian / Calabria!)
			if compassShipwrightPin and compassShipwrightLbl then
				local curDock = if not isSeatedInBoat then ShipwrightsConfig.findCurrentIslandDock(p) else nil
				if curDock then
					local delta = curDock.npcPosition - p
					local dist = math.floor(Vector3.new(delta.X, 0, delta.Z).Magnitude + 0.5)
					local ang = if dist >= 4 then math.atan2(delta.X, -delta.Z) else math.pi
					local rx = angleToRibbonX(ang)
					compassShipwrightPin.Visible = true
					compassShipwrightPin.Position = UDim2.fromOffset(math.floor(rx + 0.5), 50)
					compassShipwrightLbl.Text = string.format("%s • %dm", curDock.npcName, dist)
					compassShipwrightLbl.TextTransparency = if dist < 16 then 0.25 else 0
					table.insert(pinOrder, { x = rx, prio = 0, lbl = compassShipwrightLbl })
				else
					compassShipwrightPin.Visible = false
				end
			end

			table.sort(pinOrder, function(a, b)
				return a.prio < b.prio
			end)
			local placedXs: { number } = {}
			for _, item in ipairs(pinOrder) do
				local collides = false
				for _, px in ipairs(placedXs) do
					if math.abs(item.x - px) < 86 then
						collides = true
						break
					end
				end
				item.lbl.Visible = not collides
				if not collides then
					table.insert(placedXs, item.x)
				end
			end
		end

		local tNow = os.clock()
		if (tNow - lastWindUiAt) >= 0.20 then
			lastWindUiAt = tNow
			updateWindAndCurrentHud(true)
		end

		if not isSeatedInBoat then
			workspace:SetAttribute("_LocalBoatSpeedKnots", 0)
			workspace:SetAttribute("_LocalBoatBoostActive", false)
			return
		end

		local liveSpd = math.floor(BoatMotionController.getLocalBoatSpeed() + 0.5)
		local _, _, liveBoostActive = BoatMotionController.getLocalBoostStatus()
		workspace:SetAttribute("_LocalBoatSpeedKnots", if isSeatedInBoat then liveSpd else 0)
		workspace:SetAttribute("_LocalBoatBoostActive", isSeatedInBoat and liveBoostActive)

		local boatsFSpd = workspace:FindFirstChild("PlayerBoats")
		local myBSpd = if boatsFSpd then boatsFSpd:FindFirstChild("Boat_" .. tostring(localPlayer.UserId)) else nil
		local wpIntSpd = if myBSpd then tonumber(myBSpd:GetAttribute("WhirlpoolIntensity")) or 0 else 0

		-- Messina Outer-Current Compass Pulse + Client-Side Water-Flow Foam Streaks (PerfTier 0-1)
		local charCur = localPlayer.Character
		local hrpCur = if charCur then charCur:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hrpCur then
			local mCur = WhirlpoolMath.computeCurrentForce(hrpCur.Position, currentBoatId, liveBoostActive, workspace:GetServerTimeNow())
			local mCenterXZ = ZonesConfig.MessinaStraits.Center
			local mRadial = Vector3.new(hrpCur.Position.X - mCenterXZ.X, 0, hrpCur.Position.Z - mCenterXZ.Z).Magnitude
			local inApproach = isSeatedInBoat and mRadial <= (ZonesConfig.MessinaStraits.RingSafeRadius or 3750) and mRadial >= (ZonesConfig.MessinaStraits.RingInnerRadius or 2050) and mCur.intensity >= 0.08
			if inApproach and not wasInMessinaApproach and compassRibbonStroke then
				compassRibbonStroke.Color = Color3.fromRGB(222, 164, 255)
				compassRibbonStroke.Transparency = 0.05
				TweenService:Create(compassRibbonStroke, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Color = Palette.HudGlass.Border,
					Transparency = 0.45,
				}):Play()
			end
			wasInMessinaApproach = inApproach

			local perfTier = PerfConfig.getTier(localPlayer)
			local streakFolder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("MessinaCurrentStreaks") :: Folder?
			if perfTier < 2 and isSeatedInBoat and mCur.velocity.Magnitude >= 4 and mCur.intensity >= 0.08 then
				if not streakFolder and workspace.CurrentCamera then
					local sf = Instance.new("Folder")
					sf.Name = "MessinaCurrentStreaks"
					sf.Parent = workspace.CurrentCamera
					streakFolder = sf
					for i = 1, 14 do
						local st = Instance.new("Part")
						st.Name = "Streak_" .. tostring(i)
						st.Anchored = true
						st.CanCollide = false
						st.CanQuery = false
						st.CanTouch = false
						st.CastShadow = false
						st.Material = Enum.Material.SmoothPlastic
						st.Color = Color3.fromRGB(220, 246, 255)
						st.Size = Vector3.new(0.42, 0.08, 4.6)
						st.Transparency = 0.45
						st:SetAttribute("Phase", (i - 1) / 14)
						st:SetAttribute("Side", ((i % 7) - 3) * 14)
						st:SetAttribute("Fwd", ((i % 3) - 1) * 16)
						st.Parent = sf
					end
				end
				if streakFolder then
					local dir = Vector3.new(mCur.velocity.X, 0, mCur.velocity.Z)
					local unitDir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, -1)
					local rightDir = Vector3.new(-unitDir.Z, 0, unitDir.X)
					local tNow = os.clock()
					local flowSpd = math.clamp(dir.Magnitude * 0.45, 4, 26)
					for _, ch in ipairs(streakFolder:GetChildren()) do
						if ch:IsA("BasePart") then
							local ph = ((tonumber(ch:GetAttribute("Phase")) or 0) + tNow * (flowSpd / 52)) % 1
							local side = tonumber(ch:GetAttribute("Side")) or 0
							local fwd = tonumber(ch:GetAttribute("Fwd")) or 0
							local along = (ph - 0.5) * 68 + fwd
							local wPos = Vector3.new(hrpCur.Position.X, 0.40, hrpCur.Position.Z) + unitDir * along + rightDir * side
							ch.CFrame = CFrame.lookAt(wPos, wPos + unitDir)
							local env = math.sin(ph * math.pi)
							ch.Transparency = math.clamp(0.92 - env * 0.58 * math.clamp(mCur.intensity * 1.4, 0.25, 1), 0.28, 0.96)
						end
					end
				end
			elseif streakFolder then
				for _, ch in ipairs(streakFolder:GetChildren()) do
					if ch:IsA("BasePart") then
						ch.Transparency = 1
					end
				end
			end
		end

		if pcSpeedoPill and pcSpeedoPill.Visible then
			pcSpeedoLbl.Text = string.format("%d KTS", liveSpd)
			pcSpeedoStroke.Color = if wpIntSpd >= 0.25 then Color3.fromRGB(72, 228, 255) else Palette.HudGlass.Border
		end

		if mobileDriveHud.Visible and isBoatDriver then
			local bInfoSpd = BoatsConfig.ById[currentBoatId]
			local maxRefSpd = math.max(20, if bInfoSpd then (bInfoSpd.speed or 32) else 32)
			local spdFrac = math.clamp(liveSpd / maxRefSpd, 0, 1)
			local isReversing = mobileRevHeld
			if isReversing then
				speedoLbl.Text = string.format("REV %d KTS", liveSpd)
				speedoLbl.TextColor3 = Color3.fromRGB(255, 198, 92)
				speedoMicroFill.BackgroundColor3 = Color3.fromRGB(255, 174, 58)
				speedoStroke.Color = Color3.fromRGB(255, 174, 58)
			elseif liveBoostActive then
				speedoLbl.Text = string.format("%d KTS", liveSpd)
				speedoLbl.TextColor3 = Color3.fromRGB(255, 232, 128)
				speedoMicroFill.BackgroundColor3 = Color3.fromRGB(255, 206, 56)
				speedoStroke.Color = Color3.fromRGB(255, 206, 56)
			elseif mobileCruiseOn then
				speedoLbl.Text = string.format("%d KTS", liveSpd)
				speedoLbl.TextColor3 = Color3.fromRGB(168, 255, 198)
				speedoMicroFill.BackgroundColor3 = Palette.Colors.Success
				speedoStroke.Color = Palette.Colors.Success
			else
				speedoLbl.Text = string.format("%d KTS", liveSpd)
				speedoLbl.TextColor3 = Color3.fromRGB(238, 246, 255)
				speedoMicroFill.BackgroundColor3 = if wpIntSpd >= 0.25 then Color3.fromRGB(72, 228, 255) else Color3.fromRGB(82, 218, 255)
				speedoStroke.Color = if wpIntSpd >= 0.25 then Color3.fromRGB(72, 228, 255) else Palette.HarborModal.BrassGold
			end
			speedoMicroFill.Size = UDim2.fromScale(spdFrac, 1)

			if rightBoostBtn.Visible then
				local _, bFuel, bActive = BoatMotionController.getLocalBoostStatus()
				local fuelClamped = math.clamp(bFuel, 0, 1)
				rightBoostFill.Size = UDim2.fromScale(1, fuelClamped)
				if bActive then
					rightBoostFill.BackgroundColor3 = Color3.fromRGB(255, 206, 56)
					rightBoostStroke.Color = Color3.fromRGB(255, 232, 128)
				elseif fuelClamped < 0.25 then
					rightBoostFill.BackgroundColor3 = Palette.Colors.DangerAlert
					rightBoostStroke.Color = Palette.Colors.OutlineDark
				else
					rightBoostFill.BackgroundColor3 = Palette.Colors.HeaderSky
					rightBoostStroke.Color = Palette.Colors.OutlineDark
				end
			end
		end

		if boostCluster and boostCluster.Visible and isBoatDriver then
			local _, bFuel, bActive, bLabel = BoatMotionController.getLocalBoostStatus()
			local fuelClamped = math.clamp(bFuel, 0, 1)
			local pctInt = math.floor(fuelClamped * 100 + 0.5)
			leftBoostFill.Size = UDim2.fromScale(1, fuelClamped)
			if type(bLabel) == "string" and bLabel ~= "" then
				boostTitleLbl.Text = string.upper(bLabel)
			end
			if bActive then
				boostPctLbl.Text = string.format("%d%% ACTIVE", pctInt)
				boostPctLbl.TextColor3 = Color3.fromRGB(255, 234, 118)
				leftBoostStroke.Color = Color3.fromRGB(255, 224, 108)
				leftBoostIcon.ImageColor3 = Color3.fromRGB(255, 250, 210)
				leftBoostIconScale.Scale = 1.12 + 0.08 * math.sin(os.clock() * 14)
			elseif fuelClamped < 0.25 then
				boostPctLbl.Text = string.format("%d%% LOW", pctInt)
				boostPctLbl.TextColor3 = Color3.fromRGB(255, 134, 134)
				leftBoostStroke.Color = Palette.Colors.DangerAlert
				leftBoostIcon.ImageColor3 = Color3.fromRGB(224, 180, 180)
				leftBoostIconScale.Scale = 0.94
			else
				boostPctLbl.Text = if pctInt >= 99 then "100% READY" else string.format("%d%% CHARGING", pctInt)
				boostPctLbl.TextColor3 = if pctInt >= 99 then Color3.fromRGB(234, 246, 255) else Color3.fromRGB(168, 218, 246)
				leftBoostStroke.Color = if pctInt >= 99 then Color3.fromRGB(116, 220, 255) else Palette.HudGlass.Border
				leftBoostIcon.ImageColor3 = Color3.fromRGB(255, 255, 255)
				if fuelClamped >= 0.99 then
					if not wasBoostFull then
						wasBoostFull = true
						TweenService:Create(leftBoostIconScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.24 }):Play()
						task.delay(0.18, function()
							if leftBoostIconScale then
								TweenService:Create(leftBoostIconScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
							end
						end)
					else
						leftBoostIconScale.Scale = 1.0 + 0.05 * math.sin(os.clock() * 3.5)
					end
				else
					wasBoostFull = false
					leftBoostIconScale.Scale = 1.0
				end
			end
		end

		-- Whirlpool Eye 5-Second Danger Countdown HUD
		local wpEyeSec = tonumber(localPlayer:GetAttribute("WhirlpoolEyeSec")) or 0
		if wpEyeSec > 0.15 then
			local rem = math.max(0, 5.0 - wpEyeSec)
			wpWarnFrame.Visible = true
			wpWarnLbl.Text = string.format("🌀 CHARYBDIS EYE — ESCAPE IN %.1fs!", rem)
			wpWarnFill.Size = UDim2.fromScale(math.clamp(rem / 5.0, 0, 1), 1)
			local pulse = 0.5 + 0.5 * math.sin(os.clock() * (6 + wpEyeSec * 2))
			wpWarnFill.BackgroundColor3 = Color3.fromRGB(255, math.floor(64 + pulse * 60), 72)
			if wpEyeSec >= 1.5 and (os.clock() - lastWpPingAt) >= (if wpEyeSec >= 3.5 then 0.55 else 1.0) then
				lastWpPingAt = os.clock()
				EffectsController.playSound("WhirlpoolRoar", {
					volumeScale = 0.45,
					pitchOverride = 0.85 + (wpEyeSec / 5.0) * 0.45,
				})
				if wpEyeSec >= 3.0 then
					pcall(function() EffectsController.triggerScreenShake(0.28, 0.16) end)
				end
			end
		elseif wpWarnFrame.Visible then
			wpWarnFrame.Visible = false
		end
	end)
	local initSpot = tonumber(workspace:GetAttribute("CoralHotSpotIndex")) or 1
	task.delay(1.0, function()
		updateHotSpotVisual(initSpot)
	end)
	workspace:GetAttributeChangedSignal("CoralHotSpotIndex"):Connect(function()
		updateHotSpotVisual(tonumber(workspace:GetAttribute("CoralHotSpotIndex")) or 1)
	end)

	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") then
			wireCoralPrompt(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("ProximityPrompt") then
			wireCoralPrompt(d)
		end
	end)
end

return BoatAndSharkController
