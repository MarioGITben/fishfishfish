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
local Progression = require(Shared.Config.Progression)
local Format = require(Shared.Util.Format)
local BoatBuilder = require(Shared.Util.BoatBuilder)
local HarborPropBuilder = require(Shared.Util.HarborPropBuilder)
local VoxelFishEngine = require(Shared.Util.VoxelFishEngine)
local GreatWhiteShark = require(Shared.Util.FishModels.GreatWhiteShark)
local MessinaHammerhead = require(Shared.Util.FishModels.MessinaHammerhead)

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
local leftBoostIcon: TextLabel
local leftBoostIconScale: UIScale
local leftBoostStroke: UIStroke
local leftBoostScale: UIScale
local wasBoostFull = true
local boatLightToggleBtn: TextButton
local boatLightStroke: UIStroke
local currentBoatLightsOn = false
local deliverCourierBtn: TextButton
local deliverCourierStroke: UIStroke
local deliverCourierCooldownEndsAt = 0
local compassOrbitContainer: Frame
local compassDial: Frame
local compassNeedlePivot: Frame
local compassHomePip: Frame
local compassDeepPip: Frame
local compassMessinaPip: Frame
local compassHarborLbl: TextLabel
local compassDeepLbl: TextLabel
local compassMessinaLbl: TextLabel
local currentBoatLocation = "Home"
local currentBoatName = "YOUR BOAT"
local currentBoatId = "Rowboat"
local currentBoatHasBoost = false
local isBoatDriver = false
local isSeatedInBoat = false
local wasInMythicZone = false
local wasInMessinaZone = false
local messinaColorCorr: ColorCorrectionEffect? = nil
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
	model: Model,
	swimRig: VoxelFishEngine.FastSwimRig?,
	wakeTrail: Trail?,
	center: Vector3,
	radius: number,
	speed: number,
	angle: number,
} } = {}

-- Dynamic Open-Water Stalker Great White Shark:
-- Emerges behind boats sailing far from Harbor (>= 420m), TAILGATES their wake while moving forward,
-- executes a fluid predatory FLANKING bank-turn sidestep whenever the player reverses/pulls back the boat (never flips backwards or clips the stern!),
-- transitions smoothly into menacing CIRCLING when the boat stops, dives away near Harbor/islands, and lunges out of orbit on SharkWarning!
type StalkerStateName = "Hidden" | "Emerging" | "Tailgating" | "Flanking" | "Circling" | "Diving"
local stalker = {
	state = "Hidden" :: StalkerStateName,
	model = nil :: Model?,
	swimRig = nil :: VoxelFishEngine.FastSwimRig?,
	pos = Vector3.zero,
	heading = Vector3.new(0, 0, -1),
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
	stalker.state = "Hidden"
	stalker.circleElapsed = 0
	if cooldownSec and cooldownSec > 0 then
		stalker.cooldownUntil = os.clock() + cooldownSec
	end
end

local function attachWaterlineWake(sharkModel: Model, scale: number): Trail?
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
	trail.Color = ColorSequence.new(Color3.fromRGB(228, 248, 255), Color3.fromRGB(82, 206, 244))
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
	-- Spread full armored stud-voxel Great White Sharks patrolling the Deep Ocean toward Coral Bay & Mythic Zone!
	-- Seated at Y = -0.45 so their tall cyan-veined dorsal fin slices cleanly above the unified Y=+0.32 waves while their glowing body shows below!
	local orbits = {
		{ center = Vector3.new(-320, -0.45, 190), radius = 28, speed = 0.58, angle = 0 },
		{ center = Vector3.new(-150, -0.45, 290), radius = 34, speed = -0.52, angle = 1.5 },
		{ center = Vector3.new(-40,  -0.45, 420), radius = 32, speed = 0.60, angle = 3.1 },
		{ center = Vector3.new(-260, -0.45, 480), radius = 30, speed = -0.55, angle = 4.6 },
		{ center = Vector3.new(-160, -0.45, -240), radius = 36, speed = 0.50, angle = 2.0 },
		{ center = Vector3.new(310,  -0.45, 160), radius = 34, speed = -0.54, angle = 0.8 },
		{ center = Vector3.new(-520, -0.45, 80),  radius = 34, speed = 0.54, angle = 3.9 },
		-- 2 Mythic Zone perimeter sentinel sharks
		{ center = Vector3.new(95,   -0.45, 625), radius = 32, speed = 0.56, angle = 1.1 },
		{ center = Vector3.new(305,  -0.45, 665), radius = 34, speed = -0.54, angle = 4.2 },
		-- 4 Far Deep-Sea patrol sharks (R ~ 1,500 studs in N, E, W, Far-S!)
		{ center = Vector3.new(-134, -0.45, -1520), radius = 42, speed = 0.50, angle = 0.4 },
		{ center = Vector3.new(1420, -0.45, 40),    radius = 42, speed = -0.52, angle = 2.1 },
		{ center = Vector3.new(-1680,-0.45, -60),   radius = 42, speed = 0.52, angle = 3.7 },
		{ center = Vector3.new(-120, -0.45, 1520),  radius = 42, speed = -0.50, angle = 5.0 },
		-- 4 Messina Straits Mediterranean Hammerhead Sharks patrolling the trench & channels!
		{ center = Vector3.new(3850, -0.45, -4020), radius = 48, speed = 0.56, angle = 0.6, species = "MessinaHammerhead" },
		{ center = Vector3.new(4180, -0.45, -4320), radius = 52, speed = -0.54, angle = 2.4, species = "MessinaHammerhead" },
		{ center = Vector3.new(4520, -0.45, -4120), radius = 46, speed = 0.58, angle = 4.1, species = "MessinaHammerhead" },
		{ center = Vector3.new(4020, -0.45, -4680), radius = 50, speed = -0.52, angle = 5.3, species = "MessinaHammerhead" },
	}
	for i, orb in ipairs(orbits) do
		local isHammerhead = (orb :: any).species == "MessinaHammerhead"
		local shark = if isHammerhead then MessinaHammerhead.buildOceanShark(1.05, false) else GreatWhiteShark.buildOceanShark(1.0, false)
		shark.Name = (if isHammerhead then "AmbientHammerhead_" else "AmbientGreatWhite_") .. tostring(i)
		local swimRig = VoxelFishEngine.rigForFastSwimming(shark)
		local wakeTrail = attachWaterlineWake(shark, 1.0)
		shark.Parent = fxFolder
		table.insert(ambientSharks, {
			model = shark,
			swimRig = swimRig,
			wakeTrail = wakeTrail,
			center = orb.center,
			radius = orb.radius,
			speed = orb.speed,
			angle = orb.angle,
		})
	end

	local sharkFrame = 0
	RunService.RenderStepped:Connect(function(dt)
		sharkFrame += 1
		local tNow = os.clock()
		local perfTier = math.clamp(math.floor(tonumber(localPlayer:GetAttribute("PerfTier")) or (if localPlayer:GetAttribute("LowVfxMode") == true then 2 else 0)), 0, 2)
		local maxSharkDist = if perfTier >= 2 then 160 elseif perfTier == 1 then 240 else 340
		local maxWakeDist = if perfTier >= 2 then 0 elseif perfTier == 1 then 120 else 180
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local vpSize = if cam then cam.ViewportSize else Vector2.zero

		for idx, s in ipairs(ambientSharks) do
			if s.model.Parent then
				local dist = if camPos then (camPos - s.center).Magnitude else 0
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
				local stepDiv = if perfTier >= 2 then 4 elseif perfTier == 1 then 3 elseif dist > 140 then 3 else 1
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
					VoxelFishEngine.stepFastSwim(s.swimRig, cf, tNow, idx, 6.0, math.rad(18), false)
				else
					s.model:PivotTo(cf)
				end
			end
		end

		-- Dynamic Open-Water Stalker Great White Shark (Emerges -> Tailgates wake -> Circles stopped boat -> Dives!)
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local boatsFolder = workspace:FindFirstChild("PlayerBoats")
		local seatedInBoat = hum ~= nil and hum.SeatPart ~= nil and boatsFolder ~= nil and hum.SeatPart:IsDescendantOf(boatsFolder)
		local onBoatNow = if char then (char:GetAttribute("OnBoat") == true or isSeatedInBoat or seatedInBoat) else false
		local activeBoat = if hrp and onBoatNow then findPlayerActiveBoat(hrp.Position) else nil
		local boatHull = if activeBoat then activeBoat.PrimaryPart else nil
		local shouldStalk = false
		if boatHull then
			local distHarbor = ZonesConfig.distanceFromHarbor(boatHull.Position)
			local outsideIslands = not ZonesConfig.isInsideIslandExclusion(boatHull.Position)
			local threshold = if stalker.state == "Hidden" then STALKER_ENGAGE_DIST else STALKER_DISENGAGE_DIST
			shouldStalk = outsideIslands and distHarbor >= threshold
		end

		if stalker.state == "Hidden" then
			if shouldStalk and boatHull and tNow >= stalker.cooldownUntil then
				local shark = GreatWhiteShark.buildOceanShark(1.18, false)
				shark.Name = "StalkerGreatWhite"
				local sr = VoxelFishEngine.rigForFastSwimming(shark)
				attachWaterlineWake(shark, 1.18)
				shark.Parent = fxFolder

				local fwd = Vector3.new(boatHull.CFrame.LookVector.X, 0, boatHull.CFrame.LookVector.Z)
				if fwd.Magnitude < 0.01 then fwd = Vector3.new(0, 0, -1) else fwd = fwd.Unit end
				local trailDist = boatHull.Size.Z * 0.5 + 16.5
				local startP = Vector3.new(boatHull.Position.X, -7.8, boatHull.Position.Z) - fwd * trailDist
				stalker.model = shark
				stalker.swimRig = sr
				stalker.pos = startP
				stalker.heading = fwd
				stalker.emergeY = -7.8
				stalker.circleElapsed = 0
				stalker.state = "Emerging"
				shark:PivotTo(CFrame.lookAt(startP, startP + fwd))
				workspace:SetAttribute("_ClientStalkerSharkState", "Emerging")

				if (tNow - stalker.lastTailgateToast) > 45 then
					stalker.lastTailgateToast = tNow
					ToastQueue.push({
						text = "🦈 A Great White Shark is stalking your wake — stay on board!",
						color = Palette.Colors.DangerAlert,
						duration = 3.2,
						channel = "Center",
						priority = "High",
						mergeKey = "StalkerSharkTailgate",
					})
				end
			end
		elseif stalker.model and stalker.model.Parent then
			local safeDt = math.min(dt, 0.05)
			if not shouldStalk and stalker.state ~= "Diving" then
				stalker.state = "Diving"
				workspace:SetAttribute("_ClientStalkerSharkState", "Diving")
			end

			if stalker.state == "Diving" then
				stalker.emergeY -= safeDt * 6.5
				local nextPos = stalker.pos + stalker.heading * (safeDt * 18)
				stalker.pos = Vector3.new(nextPos.X, stalker.emergeY, nextPos.Z)
				local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(math.rad(-22), 0, 0)
				if stalker.swimRig then
					VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 6.5, math.rad(16), false)
				else
					stalker.model:PivotTo(cf)
				end
				if stalker.emergeY <= -10.5 then
					clearStalkerShark(2.0)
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

				-- Prevent shark from ever clipping inside the hull footprint when reversing or tight-circling
				local function clampOutsideHull(candPos: Vector3): Vector3
					local rel = Vector3.new(candPos.X - bPos.X, 0, candPos.Z - bPos.Z)
					local locX = rel:Dot(bRight)
					local locZ = rel:Dot(bFwd)
					local minX = boatHalfW + 6.8
					local minZ = boatHalfL + 7.2
					local normSq = (locX / minX) ^ 2 + (locZ / minZ) ^ 2
					if normSq < 1.0 then
						local pushScale = 1.0 / math.max(0.15, math.sqrt(normSq))
						locX *= pushScale
						locZ *= pushScale
						return Vector3.new(bPos.X + bRight.X * locX + bFwd.X * locZ, candPos.Y, bPos.Z + bRight.Z * locX + bFwd.Z * locZ)
					end
					return candPos
				end

				if stalker.state == "Emerging" then
					stalker.emergeY = math.min(-0.45, stalker.emergeY + safeDt * 5.8)
					local trailDist = boatHalfL + 15.0
					local targetXZ = Vector3.new(bPos.X, stalker.emergeY, bPos.Z) - bFwd * trailDist
					stalker.pos = stalker.pos:Lerp(targetXZ, math.min(1, safeDt * 3.8))
					local nextH, turnRate = steerHeadingSmooth(stalker.heading, bFwd, 3.2, safeDt)
					stalker.heading = nextH
					stalker.bankRoll += (math.clamp(-turnRate * 0.24, -math.rad(20), math.rad(20)) - stalker.bankRoll) * math.min(1, safeDt * 6.0)
					local risePitch = math.rad(14 * math.clamp((-0.45 - stalker.emergeY) / 7.0, 0, 1))
					local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(risePitch, 0, stalker.bankRoll)
					if stalker.swimRig then
						VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 7.8, math.rad(22), false)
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
						-- Boat is pulling back / reversing toward the shark: peel out in a dramatic predatory Flanking bank-turn!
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
						local trailDist = boatHalfL + 13.5 + math.clamp(boatSpeed * 0.08, 0, 5.5)
						local weave = math.sin(tNow * 1.65) * 2.8
						local bobY = -0.45 + math.sin(tNow * 2.8) * 0.16
						local targetPos = clampOutsideHull(Vector3.new(bPos.X, bobY, bPos.Z) - bFwd * trailDist + bRight * weave)
						local prevPos = stalker.pos
						stalker.pos = stalker.pos:Lerp(targetPos, math.min(1, safeDt * 4.4))
						local moveDir = Vector3.new(stalker.pos.X - prevPos.X, 0, stalker.pos.Z - prevPos.Z)
						local aimDir = if moveDir.Magnitude > 0.04 and moveDir:Dot(bFwd) > -0.2 then moveDir.Unit else bFwd
						local nextH, turnRate = steerHeadingSmooth(stalker.heading, aimDir, 3.6, safeDt)
						stalker.heading = nextH
						stalker.bankRoll += (math.clamp(-turnRate * 0.22, -math.rad(20), math.rad(20)) - stalker.bankRoll) * math.min(1, safeDt * 7.0)
						local swayYaw = math.sin(tNow * 5.2) * math.rad(4.2)
						local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(0, swayYaw, stalker.bankRoll)
						local tailFreq = 7.4 + math.clamp(boatSpeed * 0.06, 0, 3.6)
						if stalker.swimRig then
							VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, tailFreq, math.rad(24), false)
						else
							stalker.model:PivotTo(cf)
						end
					end
				elseif stalker.state == "Flanking" then
					-- Smooth sweeping predatory flank arc when the player pulls back / reverses the boat:
					-- Shark banks sharply outward past the stern, glides along the beam, and NEVER flips backwards or clips!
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
						local bobY = -0.32 + math.sin(tNow * 3.6) * 0.22 -- Dorsal fin cuts slightly higher in aggressive sidestep!
						local targetPos = clampOutsideHull(
							Vector3.new(bPos.X, bobY, bPos.Z)
								+ bRight * (stalker.flankSide * latOffset)
								+ bFwd * alongOffset
						)
						local toTarget = Vector3.new(targetPos.X - stalker.pos.X, 0, targetPos.Z - stalker.pos.Z)
						local desiredDir = if toTarget.Magnitude > 1.2 then toTarget.Unit else bFwd
						local nextH, turnRate = steerHeadingSmooth(stalker.heading, desiredDir, 3.4, safeDt)
						stalker.heading = nextH

						-- Swim smoothly forward along actual heading + gentle pull toward flank rail (zero backward sliding!)
						local swimSpd = math.max(22, math.abs(signedBoatSpeed) * 1.35 + 14)
						local stepPos = stalker.pos + stalker.heading * (swimSpd * safeDt)
						stepPos = stepPos:Lerp(targetPos, math.min(1, safeDt * 2.8))
						stalker.pos = clampOutsideHull(Vector3.new(stepPos.X, bobY, stepPos.Z))

						-- Dramatic marine banking roll into the sidestep + slight aggressive pitch dip!
						local targetBank = math.clamp(-turnRate * 0.28 + stalker.flankSide * math.rad(-14) * (1 - sweepAlpha * 0.5), -math.rad(26), math.rad(26))
						stalker.bankRoll += (targetBank - stalker.bankRoll) * math.min(1, safeDt * 7.5)
						local divePitch = math.rad(-5.5 * math.sin(sweepAlpha * math.pi))
						local swayYaw = math.sin(tNow * 7.2) * math.rad(5.0)
						local cf = CFrame.lookAt(stalker.pos, stalker.pos + stalker.heading) * CFrame.Angles(divePitch, swayYaw, stalker.bankRoll)
						if stalker.swimRig then
							VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 11.4, math.rad(29), false)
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
						-- Gradually tighten circle as it prowls around the stopped boat!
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
							VoxelFishEngine.stepFastSwim(stalker.swimRig, cf, tNow, 0, 6.8, math.rad(20), false)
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

-- Dramatic breaching Great White Shark attack animation with open toothed jaws, wake trail & live target homing!
-- If `startOrigin` is supplied (from an active circling/tailgating Stalker Shark), the shark lunges directly out of its orbit!
local function animateSharkCharge(targetPos: Vector3, duration: number, startOrigin: Vector3?, species: string?)
	local isHammerhead = (species == "MessinaHammerhead")
	local shark = if isHammerhead
		then MessinaHammerhead.buildOceanShark(1.30, true)
		else GreatWhiteShark.buildOceanShark(1.25, true)
	shark.Name = if isHammerhead then "ChargingHammerhead" else "ChargingGreatWhite"
	local tailWag = VoxelFishEngine.captureTailWagState(shark)
	attachWaterlineWake(shark, if isHammerhead then 1.30 else 1.25)
	shark.Parent = fxFolder

	local startPos = if startOrigin
		then Vector3.new(startOrigin.X, -0.8, startOrigin.Z)
		else Vector3.new(targetPos.X + 24, -1.2, targetPos.Z + 20)
	local startTime = os.clock()

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - startTime) / math.max(0.25, duration), 0, 1)
		-- Track the victim's live position so swimming sideways can't dodge the jaws!
		local liveChar = localPlayer.Character
		local liveHrp = if liveChar then liveChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local aimXZ = if liveHrp then liveHrp.Position else targetPos
		local endPos = Vector3.new(aimXZ.X, 0.9, aimXZ.Z)

		if t >= 1 or not shark.Parent then
			conn:Disconnect()
			EffectsController.spawnSplash(endPos, 3.0)
			if shark.Parent then
				shark:Destroy()
			end
			return
		end
		-- Accelerate into the breach so the shark leaps jaw-first out of the waves at impact!
		local ease = t * t * (3 - 2 * t)
		local pos = startPos:Lerp(endPos, ease)
		local breachY = if t > 0.65 then math.sin(((t - 0.65) / 0.35) * math.pi) * 2.4 else 0
		pos = Vector3.new(pos.X, pos.Y + breachY, pos.Z)
		local pitchUp = if t > 0.62 then math.rad(((t - 0.62) / 0.38) * 28) else math.rad(-4)
		local lookTarget = Vector3.new(endPos.X, pos.Y, endPos.Z)
		if (lookTarget - pos).Magnitude > 0.05 then
			shark:PivotTo(CFrame.lookAt(pos, lookTarget) * CFrame.Angles(pitchUp, 0, 0))
		end
		if tailWag then
			VoxelFishEngine.applyTailWag(tailWag, math.sin(t * math.pi * 14) * math.rad(26))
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
	overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "HarborBoatSharkGui"
	overlayGui.ResetOnSpawn = false
	overlayGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	overlayGui.DisplayOrder = 33
	overlayGui.Parent = playerGui

	-- 1. One-time Shark Tutorial Popup (with "WHERE'S THE SHOP?" glowing path button — no teleport!)
	sharkPopup = ChunkyUI.createPanel({
		name = "SharkPopup",
		size = UDim2.fromOffset(370, 224),
		position = UDim2.fromScale(0.5, 0.5),
		anchorPoint = Vector2.new(0.5, 0.5),
		bgColor = Palette.Colors.DarkPanelBg,
		parent = overlayGui,
		zIndex = 36,
	})
	sharkPopup.Visible = false
	local sharkPopupScale = Instance.new("UIScale")
	sharkPopupScale.Scale = 1
	sharkPopupScale.Parent = sharkPopup
	ChunkyUI.bindViewportFit(sharkPopup, sharkPopupScale, 370, 224)

	sharkPopupTitle = ChunkyUI.createLabel({
		name = "Title",
		text = "SHARKS IN DEEP WATER!",
		size = UDim2.new(1, -20, 0, 34),
		position = UDim2.new(0, 10, 0, 14),
		textColor = Palette.Colors.DangerAlert,
		textSize = 22,
		font = Palette.Fonts.Banner,
		parent = sharkPopup,
		zIndex = 37,
		stroke = true,
	})

	sharkPopupBody = ChunkyUI.createLabel({
		name = "Body",
		text = "",
		size = UDim2.new(1, -28, 0, 86),
		position = UDim2.new(0, 14, 0, 52),
		textColor = Color3.fromRGB(232, 238, 248),
		textSize = 15,
		parent = sharkPopup,
		zIndex = 37,
		stroke = true,
	})

	ChunkyUI.createGlossyButton({
		name = "ShopPathBtn",
		text = "🧭 SHOP PATH",
		size = UDim2.fromOffset(172, 48),
		position = UDim2.new(0, 14, 1, -14),
		anchorPoint = Vector2.new(0, 1),
		color = Palette.Colors.Success,
		textSize = 16,
		parent = sharkPopup,
		zIndex = 37,
		onClick = function()
			sharkPopup.Visible = false
			QuestController.showShopGuide()
		end,
	})

	ChunkyUI.createGlossyButton({
		name = "OkBtn",
		text = "GOT IT",
		size = UDim2.fromOffset(152, 48),
		position = UDim2.new(1, -14, 1, -14),
		anchorPoint = Vector2.new(1, 1),
		color = Palette.Colors.Water,
		textSize = 17,
		parent = sharkPopup,
		zIndex = 37,
		onClick = function()
			sharkPopup.Visible = false
		end,
	})

	-- 2. Upscaled Circular Nautical Compass Dial (Top-Left, directly below Currency!) + Outer Meters-Only Zone Labels (Harbor & Deep Ocean)
	compassOrbitContainer = Instance.new("Frame")
	compassOrbitContainer.Name = "CompassOrbitContainer"
	compassOrbitContainer.Size = UDim2.fromOffset(244, 184)
	compassOrbitContainer.Position = UDim2.new(0, 4, 0, 100)
	compassOrbitContainer.AnchorPoint = Vector2.new(0, 0)
	compassOrbitContainer.BackgroundTransparency = 1
	compassOrbitContainer.Visible = false
	compassOrbitContainer.ZIndex = 30
	compassOrbitContainer.Parent = overlayGui

	compassDial = Instance.new("Frame")
	compassDial.Name = "NauticalCompassDial"
	compassDial.Size = UDim2.fromOffset(104, 104)
	compassDial.Position = UDim2.fromScale(0.5, 0.5)
	compassDial.AnchorPoint = Vector2.new(0.5, 0.5)
	compassDial.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	compassDial.BorderSizePixel = 0
	compassDial.ZIndex = 30
	compassDial.Parent = compassOrbitContainer
	local dialCorner = Instance.new("UICorner")
	dialCorner.CornerRadius = UDim.new(1, 0)
	dialCorner.Parent = compassDial
	local dialStroke = Instance.new("UIStroke")
	dialStroke.Thickness = 3.4
	dialStroke.Color = Palette.Colors.HarborBrass
	dialStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	dialStroke.Parent = compassDial

	-- Inner engraved compass bezel ring
	local innerRing = Instance.new("Frame")
	innerRing.Name = "InnerRing"
	innerRing.Size = UDim2.new(1, -12, 1, -12)
	innerRing.Position = UDim2.fromScale(0.5, 0.5)
	innerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRing.BackgroundColor3 = Color3.fromRGB(22, 34, 58)
	innerRing.BackgroundTransparency = 0.25
	innerRing.BorderSizePixel = 0
	innerRing.ZIndex = 31
	innerRing.Parent = compassDial
	local irCorner = Instance.new("UICorner")
	irCorner.CornerRadius = UDim.new(1, 0)
	irCorner.Parent = innerRing
	local irStroke = Instance.new("UIStroke")
	irStroke.Thickness = 1.6
	irStroke.Color = Color3.fromRGB(110, 152, 204)
	irStroke.Transparency = 0.35
	irStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	irStroke.Parent = innerRing

	-- Crisp Cardinal Letters (N/E/S/W) around the upscaled circular dial
	local cardinals = {
		{ text = "N", pos = UDim2.new(0.5, 0, 0, 6), anc = Vector2.new(0.5, 0), col = Color3.fromRGB(255, 92, 92) },
		{ text = "S", pos = UDim2.new(0.5, 0, 1, -6), anc = Vector2.new(0.5, 1), col = Color3.fromRGB(200, 218, 240) },
		{ text = "E", pos = UDim2.new(1, -7, 0.5, 0), anc = Vector2.new(1, 0.5), col = Color3.fromRGB(200, 218, 240) },
		{ text = "W", pos = UDim2.new(0, 7, 0.5, 0), anc = Vector2.new(0, 0.5), col = Color3.fromRGB(200, 218, 240) },
	}
	for _, c in ipairs(cardinals) do
		local cl = ChunkyUI.createLabel({
			name = "Card_" .. c.text,
			text = c.text,
			size = UDim2.fromOffset(18, 18),
			position = c.pos,
			anchorPoint = c.anc,
			textColor = c.col,
			textSize = 12,
			font = Palette.Fonts.Heading,
			parent = compassDial,
			zIndex = 33,
			stroke = true,
		})
		cl.TextScaled = false
	end

	-- Rotating Compass Needle (Crimson North Tip + Cream South Tail)
	compassNeedlePivot = Instance.new("Frame")
	compassNeedlePivot.Name = "NeedlePivot"
	compassNeedlePivot.Size = UDim2.fromOffset(8, 62)
	compassNeedlePivot.Position = UDim2.fromScale(0.5, 0.5)
	compassNeedlePivot.AnchorPoint = Vector2.new(0.5, 0.5)
	compassNeedlePivot.BackgroundTransparency = 1
	compassNeedlePivot.ZIndex = 34
	compassNeedlePivot.Parent = compassDial

	local needleNorth = Instance.new("Frame")
	needleNorth.Name = "NeedleNorth"
	needleNorth.Size = UDim2.new(0, 6, 0.5, -2)
	needleNorth.Position = UDim2.new(0.5, 0, 0, 2)
	needleNorth.AnchorPoint = Vector2.new(0.5, 0)
	needleNorth.BackgroundColor3 = Color3.fromRGB(246, 72, 72)
	needleNorth.BorderSizePixel = 0
	needleNorth.ZIndex = 34
	needleNorth.Parent = compassNeedlePivot
	local nnCorner = Instance.new("UICorner")
	nnCorner.CornerRadius = UDim.new(1, 0)
	nnCorner.Parent = needleNorth

	local needleSouth = Instance.new("Frame")
	needleSouth.Name = "NeedleSouth"
	needleSouth.Size = UDim2.new(0, 5, 0.5, -4)
	needleSouth.Position = UDim2.new(0.5, 0, 1, -4)
	needleSouth.AnchorPoint = Vector2.new(0.5, 1)
	needleSouth.BackgroundColor3 = Color3.fromRGB(224, 232, 246)
	needleSouth.BorderSizePixel = 0
	needleSouth.ZIndex = 34
	needleSouth.Parent = compassNeedlePivot
	local nsCorner = Instance.new("UICorner")
	nsCorner.CornerRadius = UDim.new(1, 0)
	nsCorner.Parent = needleSouth

	local centerPin = Instance.new("Frame")
	centerPin.Name = "CenterPin"
	centerPin.Size = UDim2.fromOffset(11, 11)
	centerPin.Position = UDim2.fromScale(0.5, 0.5)
	centerPin.AnchorPoint = Vector2.new(0.5, 0.5)
	centerPin.BackgroundColor3 = Palette.Colors.HarborBrass
	centerPin.BorderSizePixel = 0
	centerPin.ZIndex = 36
	centerPin.Parent = compassDial
	local cpCorner = Instance.new("UICorner")
	cpCorner.CornerRadius = UDim.new(1, 0)
	cpCorner.Parent = centerPin

	-- Rim pips (Gold = Harbor, Ocean Cyan = Deep Ocean) + Outer Meters-Only Direction Labels orbiting outside the compass!
	local function makeRimPip(name: string, col: Color3): Frame
		local pip = Instance.new("Frame")
		pip.Name = name
		pip.Size = UDim2.fromOffset(9, 9)
		pip.Position = UDim2.fromScale(0.5, 0.05)
		pip.AnchorPoint = Vector2.new(0.5, 0.5)
		pip.BackgroundColor3 = col
		pip.BorderSizePixel = 0
		pip.ZIndex = 37
		pip.Parent = compassDial
		local pc = Instance.new("UICorner")
		pc.CornerRadius = UDim.new(1, 0)
		pc.Parent = pip
		local ps = Instance.new("UIStroke")
		ps.Thickness = 1.4
		ps.Color = Palette.Colors.OutlineDark
		ps.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		ps.Parent = pip
		return pip
	end
	compassHomePip = makeRimPip("HomeHarborPip", Color3.fromRGB(255, 214, 56))
	compassDeepPip = makeRimPip("DeepOceanPip", Color3.fromRGB(82, 224, 255))
	compassMessinaPip = makeRimPip("MessinaPip", Color3.fromRGB(68, 244, 198))

	local function makeOuterZoneLabel(name: string, col: Color3, width: number): TextLabel
		local lbl = Instance.new("TextLabel")
		lbl.Name = name
		lbl.Size = UDim2.fromOffset(width, 20)
		lbl.Position = UDim2.fromOffset(122, 16)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.BackgroundTransparency = 1
		lbl.Text = ""
		lbl.FontFace = Palette.Fonts.Heading
		lbl.TextSize = 11
		lbl.TextColor3 = col
		lbl.ZIndex = 38
		lbl.Parent = compassOrbitContainer
		ChunkyUI.addTextStroke(lbl, 1.8, Color3.fromRGB(8, 12, 22))
		return lbl
	end
	compassHarborLbl = makeOuterZoneLabel("HarborZoneDir", Color3.fromRGB(255, 220, 88), 96)
	compassDeepLbl = makeOuterZoneLabel("DeepOceanZoneDir", Color3.fromRGB(92, 232, 255), 118)
	compassMessinaLbl = makeOuterZoneLabel("MessinaZoneDir", Color3.fromRGB(98, 252, 212), 118)

	local compassOrbitScale = Instance.new("UIScale")
	compassOrbitScale.Scale = 1
	compassOrbitScale.Parent = compassOrbitContainer

	local function updateCompassPosition()
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		local topScale = math.clamp(math.min(vpW / 860, vpH / 440), 0.64, 1.0)
		local cScale = math.clamp(math.min(vpW / 920, vpH / 520), 0.58, 1.0)
		compassOrbitScale.Scale = cScale

		local sideY = 56
		local okInset, topLeftInset = pcall(function()
			return GuiService:GetGuiInset()
		end)
		if okInset and typeof(topLeftInset) == "Vector2" then
			sideY = math.clamp(math.floor(topLeftInset.Y) + 4, 46, 68)
		end
		compassOrbitContainer.Position = UDim2.new(0, 4, 0, sideY + math.floor(42 * topScale) + 2)
		if leftBoostScale then
			leftBoostScale.Scale = math.clamp(vpH / 520, 0.68, 1.0)
		end
		if leftBoostBtn then
			local boostAnchorY = if vpH < 450 then 0.60 else 0.56
			leftBoostBtn.Position = UDim2.new(1, -14, boostAnchorY, 0)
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

	-- 2B. Minimal Right-Side Vertical Icon-Only Boost Bar (PC Shift, Click/Hold!)
	leftBoostBtn = Instance.new("TextButton")
	leftBoostBtn.Name = "LeftBoatBoostBtn"
	leftBoostBtn.Size = UDim2.fromOffset(44, 154)
	leftBoostBtn.Position = UDim2.new(1, -14, 0.56, 0)
	leftBoostBtn.AnchorPoint = Vector2.new(1, 0.5)
	leftBoostBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
	leftBoostBtn.BorderSizePixel = 0
	leftBoostBtn.Text = ""
	leftBoostBtn.AutoButtonColor = false
	leftBoostBtn.ClipsDescendants = true
	leftBoostBtn.Visible = false
	leftBoostBtn.ZIndex = 34
	leftBoostBtn.Parent = overlayGui
	local lbCorner = Instance.new("UICorner")
	lbCorner.CornerRadius = UDim.new(0, 22)
	lbCorner.Parent = leftBoostBtn
	leftBoostStroke = Instance.new("UIStroke")
	leftBoostStroke.Thickness = 2.2
	leftBoostStroke.Color = Palette.Colors.OutlineDark
	leftBoostStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	leftBoostStroke.Parent = leftBoostBtn

	leftBoostScale = Instance.new("UIScale")
	leftBoostScale.Scale = 1
	leftBoostScale.Parent = leftBoostBtn

	local boostTrack = Instance.new("Frame")
	boostTrack.Name = "BoostTrack"
	boostTrack.Size = UDim2.new(1, -8, 1, -8)
	boostTrack.Position = UDim2.fromOffset(4, 4)
	boostTrack.BackgroundColor3 = Palette.Colors.DarkInnerBg
	boostTrack.BorderSizePixel = 0
	boostTrack.ClipsDescendants = true
	boostTrack.ZIndex = 35
	boostTrack.Parent = leftBoostBtn
	local btCorner = Instance.new("UICorner")
	btCorner.CornerRadius = UDim.new(0, 18)
	btCorner.Parent = boostTrack

	leftBoostFill = Instance.new("Frame")
	leftBoostFill.Name = "BoostFill"
	leftBoostFill.Size = UDim2.fromScale(1, 1)
	leftBoostFill.Position = UDim2.fromScale(0, 1)
	leftBoostFill.AnchorPoint = Vector2.new(0, 1)
	leftBoostFill.BackgroundColor3 = Palette.Colors.HeaderSky
	leftBoostFill.BorderSizePixel = 0
	leftBoostFill.ZIndex = 36
	leftBoostFill.Parent = boostTrack
	local bfCorner = Instance.new("UICorner")
	bfCorner.CornerRadius = UDim.new(0, 18)
	bfCorner.Parent = leftBoostFill

	leftBoostIcon = Instance.new("TextLabel")
	leftBoostIcon.Name = "BoostIcon"
	leftBoostIcon.Size = UDim2.fromScale(1, 1)
	leftBoostIcon.BackgroundTransparency = 1
	leftBoostIcon.Text = "⚡"
	leftBoostIcon.FontFace = Palette.Fonts.Banner
	leftBoostIcon.TextSize = 24
	leftBoostIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
	leftBoostIcon.ZIndex = 38
	leftBoostIcon.Parent = leftBoostBtn
	ChunkyUI.addTextStroke(leftBoostIcon, 2.2, Palette.Colors.OutlineDark)

	leftBoostIconScale = Instance.new("UIScale")
	leftBoostIconScale.Scale = 1
	leftBoostIconScale.Parent = leftBoostIcon

	-- 2D. Model-Specific Toggleable Boat Lights Button (💡 + [K] hotkey on PC — Right-Side Stack!)
	boatLightToggleBtn = Instance.new("TextButton")
	boatLightToggleBtn.Name = "BoatLightToggleBtn"
	boatLightToggleBtn.Size = UDim2.fromOffset(36, 36)
	boatLightToggleBtn.Position = UDim2.new(1, -18, 0.56, 104)
	boatLightToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
	boatLightToggleBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
	boatLightToggleBtn.BackgroundTransparency = 0.16
	boatLightToggleBtn.BorderSizePixel = 0
	boatLightToggleBtn.Text = "💡"
	boatLightToggleBtn.FontFace = Palette.Fonts.Body
	boatLightToggleBtn.TextSize = 18
	boatLightToggleBtn.TextColor3 = Color3.fromRGB(240, 246, 255)
	boatLightToggleBtn.AutoButtonColor = false
	boatLightToggleBtn.Visible = false
	boatLightToggleBtn.ZIndex = 44
	boatLightToggleBtn.Parent = overlayGui
	local lightScale = Instance.new("UIScale")
	lightScale.Name = "LightScale"
	lightScale.Scale = 1
	lightScale.Parent = boatLightToggleBtn
	local lightCorner = Instance.new("UICorner")
	lightCorner.CornerRadius = UDim.new(1, 0)
	lightCorner.Parent = boatLightToggleBtn
	boatLightStroke = Instance.new("UIStroke")
	boatLightStroke.Thickness = 2.2
	boatLightStroke.Color = Palette.Colors.OutlineDark
	boatLightStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	boatLightStroke.Parent = boatLightToggleBtn

	-- 2E. Offshore Ghost Courier Button (Right-Side Responsive — Strictly shown ONLY when Chest Lv.1+ AND Boat Tier 3+ AND offshore!)
	deliverCourierBtn = ChunkyUI.createGlossyButton({
		name = "DeliverCourierBtn",
		text = "👻 COURIER (0)",
		size = UDim2.fromOffset(136, 38),
		position = UDim2.new(1, -14, 1, -108),
		anchorPoint = Vector2.new(1, 1),
		color = Color3.fromRGB(36, 154, 194),
		textSize = 12,
		parent = overlayGui,
		zIndex = 44,
		onClick = function()
			if os.clock() < deliverCourierCooldownEndsAt then
				return
			end
			EffectsController.playSound("Click")
			Net.get("DeliverToChest"):FireServer()
		end,
	})
	deliverCourierBtn.Visible = false
	deliverCourierStroke = ChunkyUI.addStroke(deliverCourierBtn, 2.2, Color3.fromRGB(112, 242, 255))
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
			boatLightToggleBtn.BackgroundColor3 = Color3.fromRGB(62, 50, 22)
			boatLightToggleBtn.TextColor3 = Palette.Colors.HarborBrass
			boatLightStroke.Color = Palette.Colors.HarborBrass
			boatLightToggleBtn.TextTransparency = 0
		else
			boatLightToggleBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
			boatLightToggleBtn.TextColor3 = Color3.fromRGB(162, 174, 194)
			boatLightStroke.Color = Palette.Colors.OutlineDark
			boatLightToggleBtn.TextTransparency = 0.22
		end
	end

		-- 2C. Dedicated Tiered Mobile Driving HUD (Level 1 Arrows | Level 2-5 Interactive Rotating Helm + Right-Side Boost & Throttle + Cruise + Speedometer)
		local mobileDriveHud = Instance.new("Frame")
		mobileDriveHud.Name = "MobileDriveHud"
		mobileDriveHud.Size = UDim2.fromScale(1, 1)
		mobileDriveHud.BackgroundTransparency = 1
		mobileDriveHud.Visible = false
		mobileDriveHud.ZIndex = 34
		mobileDriveHud.Parent = overlayGui

		-- Speedometer Pill (Center-Bottom)
		local speedoPill = Instance.new("Frame")
		speedoPill.Name = "SpeedometerPill"
		speedoPill.Size = UDim2.fromOffset(104, 30)
		speedoPill.Position = UDim2.new(0.5, 0, 1, -22)
		speedoPill.AnchorPoint = Vector2.new(0.5, 1)
		speedoPill.BackgroundColor3 = Palette.Colors.DarkPanelBg
		speedoPill.BorderSizePixel = 0
		speedoPill.ZIndex = 35
		speedoPill.Parent = mobileDriveHud
		local speedoStroke = ChunkyUI.addStroke(speedoPill, 2, Palette.Colors.OutlineDark)
		local speedoLbl = ChunkyUI.createLabel({
			name = "SpeedText",
			text = "0 KTS",
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(232, 244, 255),
			textSize = 14,
			font = Palette.Fonts.Heading,
			parent = speedoPill,
			zIndex = 36,
			stroke = true,
		})

		-- Level 1 Boat: Left/Right Arrow Steering Cluster (Bottom-Left, responsive mobile UIScale)
		local lv1ArrowBox = Instance.new("Frame")
		lv1ArrowBox.Name = "Lv1ArrowSteer"
		lv1ArrowBox.Size = UDim2.fromOffset(144, 68)
		lv1ArrowBox.Position = UDim2.new(0, 16, 1, -20)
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
			btn.TextSize = 22
			btn.TextColor3 = Color3.fromRGB(246, 250, 255)
			btn.AutoButtonColor = false
			btn.ZIndex = 36
			btn.Parent = parentInst
			local st = ChunkyUI.addStroke(btn, 2.5, Palette.Colors.OutlineDark)
			return btn, st
		end

		local arrowLeftBtn, arrowLeftStroke = mkDriveBtn("ArrowLeftBtn", "◀", UDim2.fromOffset(66, 66), UDim2.fromOffset(0, 0), Vector2.new(0, 0), Palette.Colors.DarkCardBg, lv1ArrowBox)
		local arrowRightBtn, arrowRightStroke = mkDriveBtn("ArrowRightBtn", "▶", UDim2.fromOffset(66, 66), UDim2.fromOffset(76, 0), Vector2.new(0, 0), Palette.Colors.DarkCardBg, lv1ArrowBox)

		-- Level 2-5 Boats: Interactive Rotating Ship's Helm (Bottom-Left, responsive mobile UIScale)
		local helmContainer = Instance.new("Frame")
		helmContainer.Name = "HelmSteerContainer"
		helmContainer.Size = UDim2.fromOffset(140, 152)
		helmContainer.Position = UDim2.new(0, 16, 1, -18)
		helmContainer.AnchorPoint = Vector2.new(0, 1)
		helmContainer.BackgroundTransparency = 1
		helmContainer.ZIndex = 35
		helmContainer.Parent = mobileDriveHud
		local helmScale = Instance.new("UIScale")
		helmScale.Scale = 1
		helmScale.Parent = helmContainer

		local rudderBg = Instance.new("Frame")
		rudderBg.Name = "RudderTrack"
		rudderBg.Size = UDim2.fromOffset(100, 8)
		rudderBg.Position = UDim2.new(0.5, 0, 0, 2)
		rudderBg.AnchorPoint = Vector2.new(0.5, 0)
		rudderBg.BackgroundColor3 = Palette.Colors.DarkInnerBg
		rudderBg.BorderSizePixel = 0
		rudderBg.ZIndex = 36
		rudderBg.Parent = helmContainer
		ChunkyUI.addStroke(rudderBg, 1.5, Palette.Colors.OutlineDark)
		local rudderPip = Instance.new("Frame")
		rudderPip.Name = "RudderPip"
		rudderPip.Size = UDim2.fromOffset(10, 10)
		rudderPip.Position = UDim2.fromScale(0.5, 0.5)
		rudderPip.AnchorPoint = Vector2.new(0.5, 0.5)
		rudderPip.BackgroundColor3 = Palette.Colors.HeaderSky
		rudderPip.BorderSizePixel = 0
		rudderPip.ZIndex = 37
		rudderPip.Parent = rudderBg

		local helmTouchPad = Instance.new("TextButton")
		helmTouchPad.Name = "HelmTouchPad"
		helmTouchPad.Size = UDim2.fromOffset(132, 132)
		helmTouchPad.Position = UDim2.new(0.5, 0, 1, 0)
		helmTouchPad.AnchorPoint = Vector2.new(0.5, 1)
		helmTouchPad.BackgroundColor3 = Palette.Colors.DarkPanelBg
		helmTouchPad.BackgroundTransparency = 0.25
		helmTouchPad.BorderSizePixel = 0
		helmTouchPad.Text = ""
		helmTouchPad.AutoButtonColor = false
		helmTouchPad.ZIndex = 36
		helmTouchPad.Parent = helmContainer
		local helmCorner = Instance.new("UICorner")
		helmCorner.CornerRadius = UDim.new(1, 0)
		helmCorner.Parent = helmTouchPad
		local helmPadStroke = ChunkyUI.addStroke(helmTouchPad, 2.5, Palette.Colors.OutlineDark)

		local helmWheel = Instance.new("Frame")
		helmWheel.Name = "HelmWheelGraphic"
		helmWheel.Size = UDim2.fromOffset(112, 112)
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
		local helmRimStroke = ChunkyUI.addStroke(helmRim, 6, Color3.fromRGB(168, 186, 208))

		local helmSpokes: { Frame } = {}
		for sIdx = 1, 4 do
			local spoke = Instance.new("Frame")
			spoke.Name = "Spoke_" .. sIdx
			spoke.Size = UDim2.fromOffset(106, 6)
			spoke.Position = UDim2.fromScale(0.5, 0.5)
			spoke.AnchorPoint = Vector2.new(0.5, 0.5)
			spoke.Rotation = (sIdx - 1) * 45
			spoke.BackgroundColor3 = Color3.fromRGB(168, 186, 208)
			spoke.BorderSizePixel = 0
			spoke.ZIndex = 36
			spoke.Parent = helmWheel
			table.insert(helmSpokes, spoke)
		end

		local helmHub = Instance.new("Frame")
		helmHub.Name = "HelmHub"
		helmHub.Size = UDim2.fromOffset(26, 26)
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

		local function applyHelmTheme(boatId: string)
			local rimCol = Color3.fromRGB(168, 186, 208)
			local hubCol = Palette.Colors.HeaderSky
			if boatId == "SolarYacht" then
				rimCol = Color3.fromRGB(244, 246, 250)
				hubCol = Palette.Colors.HarborBrass
			elseif boatId == "RoyalSchooner" then
				rimCol = Color3.fromRGB(148, 86, 42)
				hubCol = Palette.Colors.HarborBrass
			end
			helmRimStroke.Color = rimCol
			helmHub.BackgroundColor3 = hubCol
			for _, sp in ipairs(helmSpokes) do
				sp.BackgroundColor3 = rimCol
			end
		end

		-- Right-Side Throttle + Cruise + Boost Cluster (Bottom-Right, clear of Roblox Jump, responsive mobile UIScale)
		local rightDriveBox = Instance.new("Frame")
		rightDriveBox.Name = "RightDriveCluster"
		rightDriveBox.Size = UDim2.fromOffset(154, 154)
		rightDriveBox.Position = UDim2.new(1, -14, 1, -88)
		rightDriveBox.AnchorPoint = Vector2.new(1, 1)
		rightDriveBox.BackgroundTransparency = 1
		rightDriveBox.ZIndex = 35
		rightDriveBox.Parent = mobileDriveHud
		local rightDriveScale = Instance.new("UIScale")
		rightDriveScale.Scale = 1
		rightDriveScale.Parent = rightDriveBox

		local cruiseBtn, cruiseStroke = mkDriveBtn("CruiseBtn", "CRUISE", UDim2.fromOffset(72, 26), UDim2.fromOffset(82, 0), Vector2.new(0, 0), Palette.Colors.DarkPanelBg, rightDriveBox)
		cruiseBtn.TextSize = 11
		local fwdBtn, fwdStroke = mkDriveBtn("ThrottleFwdBtn", "▲", UDim2.fromOffset(72, 66), UDim2.fromOffset(82, 32), Vector2.new(0, 0), Palette.Colors.DarkCardBg, rightDriveBox)
		local revBtn, revStroke = mkDriveBtn("ThrottleRevBtn", "▼", UDim2.fromOffset(72, 48), UDim2.fromOffset(82, 104), Vector2.new(0, 0), Palette.Colors.DarkCardBg, rightDriveBox)
		revBtn.TextSize = 18

		-- Right-Side Boost Button (directly beside Forward Throttle!)
		local rightBoostBtn = Instance.new("TextButton")
		rightBoostBtn.Name = "RightMobileBoostBtn"
		rightBoostBtn.Size = UDim2.fromOffset(68, 120)
		rightBoostBtn.Position = UDim2.fromOffset(4, 32)
		rightBoostBtn.BackgroundColor3 = Palette.Colors.DarkPanelBg
		rightBoostBtn.BorderSizePixel = 0
		rightBoostBtn.Text = ""
		rightBoostBtn.AutoButtonColor = false
		rightBoostBtn.ClipsDescendants = true
		rightBoostBtn.ZIndex = 36
		rightBoostBtn.Parent = rightDriveBox
		local rightBoostStroke = ChunkyUI.addStroke(rightBoostBtn, 2.5, Palette.Colors.OutlineDark)
		local rightBoostTrack = Instance.new("Frame")
		rightBoostTrack.Size = UDim2.new(1, -8, 1, -8)
		rightBoostTrack.Position = UDim2.fromScale(0.5, 0.5)
		rightBoostTrack.AnchorPoint = Vector2.new(0.5, 0.5)
		rightBoostTrack.BackgroundColor3 = Palette.Colors.DarkInnerBg
		rightBoostTrack.BorderSizePixel = 0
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
		ChunkyUI.createLabel({
			name = "BoostLbl",
			text = "⚡\nBOOST",
			size = UDim2.fromScale(1, 1),
			textColor = Color3.fromRGB(255, 255, 255),
			textSize = 13,
			font = Palette.Fonts.Heading,
			parent = rightBoostBtn,
			zIndex = 38,
			stroke = true,
		})

		-- Multi-Touch Input State for Mobile Driving
		local mobileSteerLeftHeld = false
		local mobileSteerRightHeld = false
		local mobileFwdHeld = false
		local mobileRevHeld = false
		local mobileCruiseOn = false
		local mobileHelmDragSteer = 0
		local helmTouchInput: InputObject? = nil
		local leftArrowInput: InputObject? = nil
		local rightArrowInput: InputObject? = nil
		local fwdTouchInput: InputObject? = nil
		local revTouchInput: InputObject? = nil
		local boostTouchInput: InputObject? = nil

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
			local bInfo = BoatsConfig.ById[currentBoatId]
			local boatOrder = if bInfo then (bInfo.order or 1) else 1
			local throttle = 0
			if mobileRevHeld then
				mobileCruiseOn = false
				throttle = -1
			elseif mobileFwdHeld or mobileCruiseOn then
				throttle = 1
			end
			local steer = 0
			if boatOrder <= 1 then
				if mobileSteerLeftHeld then steer -= 1 end
				if mobileSteerRightHeld then steer += 1 end
			else
				steer = mobileHelmDragSteer
			end
			BoatMotionController.setMobileHelmInput(true, throttle, steer)
			cruiseBtn.BackgroundColor3 = if mobileCruiseOn then Palette.Colors.Success else Palette.Colors.DarkPanelBg
			cruiseStroke.Color = if mobileCruiseOn then Color3.fromRGB(168, 255, 198) else Palette.Colors.OutlineDark
		end

		local function resetMobileDriveInputs()
			mobileSteerLeftHeld = false
			mobileSteerRightHeld = false
			mobileFwdHeld = false
			mobileRevHeld = false
			mobileCruiseOn = false
			mobileHelmDragSteer = 0
			helmTouchInput = nil
			leftArrowInput = nil
			rightArrowInput = nil
			fwdTouchInput = nil
			revTouchInput = nil
			boostTouchInput = nil
			helmWheel.Rotation = 0
			rudderPip.Position = UDim2.fromScale(0.5, 0.5)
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

		local function updateHelmFromPos(pos: Vector3)
			local centerX = helmTouchPad.AbsolutePosition.X + helmTouchPad.AbsoluteSize.X * 0.5
			local dx = pos.X - centerX
			local sens = math.clamp(tonumber(localPlayer:GetAttribute("MobileSteerSens")) or 1.0, 0.5, 1.8)
			local effectiveThrow = 52 / math.sqrt(sens)
			local raw = math.clamp(dx / effectiveThrow, -1, 1)
			local steer = 0
			if math.abs(raw) >= 0.08 then
				local sign = if raw >= 0 then 1 else -1
				steer = sign * (math.abs(raw) ^ 1.25)
			end
			mobileHelmDragSteer = steer
			helmWheel.Rotation = steer * 75
			rudderPip.Position = UDim2.fromScale(0.5 + steer * 0.44, 0.5)
			pushMobileHelmState()
		end

		helmTouchPad.InputBegan:Connect(function(inp)
			if isTouchOrClick(inp) and not helmTouchInput then
				helmTouchInput = inp
				helmPadStroke.Color = Palette.Colors.HeaderSky
				updateHelmFromPos(inp.Position)
			end
		end)

		UserInputService.InputChanged:Connect(function(inp)
			if helmTouchInput ~= nil and inp == helmTouchInput then
				updateHelmFromPos(inp.Position)
			end
		end)

		UserInputService.InputEnded:Connect(function(inp)
			if inp == leftArrowInput then
				leftArrowInput = nil
				mobileSteerLeftHeld = false
				arrowLeftBtn.BackgroundColor3 = Palette.Colors.DarkCardBg
				arrowLeftStroke.Color = Palette.Colors.OutlineDark
				pushMobileHelmState()
			elseif inp == rightArrowInput then
				rightArrowInput = nil
				mobileSteerRightHeld = false
				arrowRightBtn.BackgroundColor3 = Palette.Colors.DarkCardBg
				arrowRightStroke.Color = Palette.Colors.OutlineDark
				pushMobileHelmState()
			elseif inp == fwdTouchInput then
				fwdTouchInput = nil
				mobileFwdHeld = false
				fwdBtn.BackgroundColor3 = Palette.Colors.DarkCardBg
				fwdStroke.Color = Palette.Colors.OutlineDark
				pushMobileHelmState()
			elseif inp == revTouchInput then
				revTouchInput = nil
				mobileRevHeld = false
				revBtn.BackgroundColor3 = Palette.Colors.DarkCardBg
				revStroke.Color = Palette.Colors.OutlineDark
				pushMobileHelmState()
			elseif inp == boostTouchInput then
				boostTouchInput = nil
				BoatMotionController.setMobileBoostHeld(false)
			elseif inp == helmTouchInput then
				helmTouchInput = nil
				mobileHelmDragSteer = 0
				helmPadStroke.Color = Palette.Colors.OutlineDark
				helmWheel.Rotation = 0
				rudderPip.Position = UDim2.fromScale(0.5, 0.5)
				pushMobileHelmState()
			end
		end)

	local function applyDrivingHudVisibility()
		local hideAll = UIState.get().hudHidden
		local isTouch = InputMode.isTouch()
		compassOrbitContainer.Visible = isSeatedInBoat and (not hideAll)

		local showMobileDrive = isSeatedInBoat and isBoatDriver and isTouch and (not hideAll)
		mobileDriveHud.Visible = showMobileDrive
		syncTouchGuiThumbstick(showMobileDrive)
		if showMobileDrive then
			local bInfo = BoatsConfig.ById[currentBoatId]
			local boatOrder = if bInfo then (bInfo.order or 1) else 1
			lv1ArrowBox.Visible = (boatOrder <= 1)
			helmContainer.Visible = (boatOrder >= 2)
			applyHelmTheme(currentBoatId)
			rightBoostBtn.Visible = currentBoatHasBoost
			pushMobileHelmState()
		else
			resetMobileDriveInputs()
		end

		local showBoost = isSeatedInBoat and isBoatDriver and currentBoatHasBoost and (not hideAll) and (not isTouch)
		leftBoostBtn.Visible = showBoost
		if not showBoost and not showMobileDrive then
			BoatMotionController.setMobileBoostHeld(false)
			leftBoostScale.Scale = 1.0
		end
		local cam = workspace.CurrentCamera
		local vpW = if cam then cam.ViewportSize.X else 1280
		local vpH = if cam then cam.ViewportSize.Y else 720
		local bScale = math.clamp(vpH / 520, 0.68, 1.0)
		local mobileScale = math.clamp(math.min(vpW / 860, vpH / 460), 0.68, 1.0)
		local boostAnchorY = if vpH < 450 then 0.60 else 0.56
		leftBoostBtn.Position = UDim2.new(1, -14, boostAnchorY, 0)
		leftBoostScale.Scale = bScale

		-- Responsive mobile driving cluster scaling (zero overlap on compact 667x375 / 844x390 phones!)
		lv1ArrowScale.Scale = mobileScale
		helmScale.Scale = mobileScale
		rightDriveScale.Scale = mobileScale
		local driveBottomOff = if vpH < 440 then 78 else 96
		rightDriveBox.Position = UDim2.new(1, -14, 1, -driveBottomOff)
		local scaledDriveH = math.floor(154 * mobileScale)

		local lightOffsetY = if showBoost
			then math.floor(96 * bScale) + 8
			else 0
		lightScale.Scale = if isTouch then math.clamp(mobileScale * 1.06, 0.78, 1.0) else bScale

		local showLightBtn = isSeatedInBoat and isBoatDriver and (not hideAll)
		boatLightToggleBtn.Visible = showLightBtn
		if showLightBtn then
			if isTouch then
				-- Right edge cleanly above mobile throttle/boost cluster!
				boatLightToggleBtn.AnchorPoint = Vector2.new(1, 1)
				boatLightToggleBtn.Position = UDim2.new(1, -14, 1, -(driveBottomOff + scaledDriveH + 10))
			else
				-- Right edge directly centered beneath the vertical boost bar (or mid-right when no boost)
				boatLightToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
				boatLightToggleBtn.Position = UDim2.new(1, -18, boostAnchorY, lightOffsetY)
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
				local lightW = if showLightBtn then (math.floor(36 * lightScale.Scale) + 8) else 0
				deliverCourierBtn.Position = UDim2.new(1, -(14 + lightW), 1, -(driveBottomOff + scaledDriveH + 10))
			elseif isTouch then
				deliverCourierBtn.Position = UDim2.new(1, -14, 1, -92)
			else
				deliverCourierBtn.Position = UDim2.new(1, -14, 1, -108)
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

	-- Network Listeners
	Net.get("SharkWarning").OnClientEvent:Connect(function(payload)
		EffectsController.playSound("Bite")
		local sp = if type(payload) == "table" and type(payload.species) == "string" then payload.species else "GreatWhite"
		ToastQueue.push({
			text = if sp == "MessinaHammerhead"
				then "⚠ MESSINA HAMMERHEAD! Climb onto land or your boat!"
				else "⚠ SHARK NEARBY! Step back to safe water!",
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
		local rb = BoatsConfig.ById.Rowboat
		showOneTimeSharkPopup(
			"SharkBump",
			if sp == "MessinaHammerhead" then "MESSINA HAMMERHEADS!" else "SHARKS IN DARK WATER!",
			string.format(
				"That shark bumped you back to safety! Walk to the Harbor Shop to buy a %s (%s + %d Pearls) or stay on dry land.",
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
		task.delay(0.55, function()
			showOneTimeSharkPopup(
				"SharkChomp",
				if sp == "MessinaHammerhead" then "CHOMP! BITTEN BY A MESSINA HAMMERHEAD!" else "CHOMP! EATEN BY A SHARK!",
				"Zero coins or fish lost! Stay aboard your Boat or climb onto Harbor/Messina islands to stay safe."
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
			applyDrivingHudVisibility()
			return
		end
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

	localPlayer.CharacterAdded:Connect(function()
		isSeatedInBoat = false
		isBoatDriver = false
		currentBoatHasBoost = false
		localPlayer:SetAttribute("_CompassDialVisible", false)
		applyDrivingHudVisibility()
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
			local showCourier = courierUnlocked and isOffshore and (not uiSnap.hudHidden) and (not uiSnap.hudDimmed)
			deliverCourierBtn.Visible = showCourier
			if showCourier then
				local cdRem = deliverCourierCooldownEndsAt - os.clock()
				local unlockedCount = 0
				for _, bf in ipairs((st and st.bagContents) or {}) do
					if type(bf) == "table" and bf.locked ~= true then
						unlockedCount += 1
					end
				end
				local bagCap = math.max(1, tonumber(st and st.bagCapacity) or 5)
				local chestCount = tonumber(st and st.chestCount) or 0
				local chestCap = math.max(1, tonumber(st and st.chestCapacity) or 40)
				if cdRem > 0.1 then
					deliverCourierBtn.Text = string.format("👻 SAILING (%ds)", math.ceil(cdRem))
					deliverCourierBtn.BackgroundColor3 = Color3.fromRGB(48, 62, 78)
					deliverCourierStroke.Color = Palette.Colors.OutlineDark
				elseif chestCount >= chestCap then
					deliverCourierBtn.Text = "📦 CHEST FULL"
					deliverCourierBtn.BackgroundColor3 = Palette.Colors.DangerAlert
					deliverCourierStroke.Color = Palette.Colors.OutlineDark
				elseif unlockedCount > 0 then
					deliverCourierBtn.Text = string.format("👻 COURIER (%d)", unlockedCount)
					local bagNearlyFull = (tonumber(st and st.bagCount) or 0) / bagCap >= 0.80
					deliverCourierBtn.BackgroundColor3 = if bagNearlyFull then Color3.fromRGB(52, 198, 224) else Color3.fromRGB(36, 154, 194)
					if bagNearlyFull then
						local pulse = 0.5 + 0.5 * math.sin(os.clock() * 8)
						deliverCourierStroke.Color = Color3.fromRGB(112, 242, 255):Lerp(Palette.Colors.HeaderGold, pulse)
					else
						deliverCourierStroke.Color = Color3.fromRGB(112, 242, 255)
					end
				else
					deliverCourierBtn.Text = "👻 COURIER (0)"
					deliverCourierBtn.BackgroundColor3 = Color3.fromRGB(44, 56, 72)
					deliverCourierStroke.Color = Palette.Colors.OutlineDark
				end
			end
		end

		if not isSeatedInBoat then
			return
		end
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if compassOrbitContainer.Visible and hrp and hrp:IsA("BasePart") then
			local p = hrp.Position
			local look = hrp.CFrame.LookVector
			local boatsFolder = workspace:FindFirstChild("PlayerBoats")
			local myBoat = if boatsFolder then boatsFolder:FindFirstChild("Boat_" .. tostring(localPlayer.UserId)) else nil
			if myBoat and myBoat:IsA("Model") and myBoat.PrimaryPart then
				look = myBoat.PrimaryPart.CFrame.LookVector
			end
			local headingRad = math.atan2(look.X, -look.Z)
			compassNeedlePivot.Rotation = math.deg(headingRad)

			-- Exact bearing & meters for Harbor and Deep Ocean ONLY!
			local homeDelta = Vector3.new(-134, 0, 0) - p
			local homeDist = math.floor(Vector3.new(homeDelta.X, 0, homeDelta.Z).Magnitude + 0.5)
			local homeAng = if homeDist >= 5 then math.atan2(homeDelta.X, -homeDelta.Z) else math.pi

			local deepRem = math.floor(ZonesConfig.distanceToDeepOcean(p) + 0.5)
			local outward = Vector3.new(p.X - (-134), 0, p.Z)
			local deepDir = if outward.Magnitude >= 120 then outward.Unit else Vector3.new(0, 0, -1)
			local deepAng = math.atan2(deepDir.X, -deepDir.Z)

			-- Rim dots exact on bezel edge
			compassHomePip.Position = UDim2.fromScale(0.5 + math.sin(homeAng) * 0.46, 0.5 - math.cos(homeAng) * 0.46)
			compassDeepPip.Position = UDim2.fromScale(0.5 + math.sin(deepAng) * 0.46, 0.5 - math.cos(deepAng) * 0.46)

			-- Messina Straits bearing & distance pip
			local mCenter = ZonesConfig.MessinaStraits.TrenchCenter
			local mDelta = mCenter - p
			local mDist = math.floor(Vector3.new(mDelta.X, 0, mDelta.Z).Magnitude + 0.5)
			local mAng = if mDist >= 5 then math.atan2(mDelta.X, -mDelta.Z) else 0
			compassMessinaPip.Position = UDim2.fromScale(0.5 + math.sin(mAng) * 0.46, 0.5 - math.cos(mAng) * 0.46)

			-- 3-Way Anti-Overlap angular spread (>= 32 deg) across Harbor, Deep Ocean & Messina
			local lblHomeAng = homeAng
			local lblDeepAng = deepAng
			local lblMessinaAng = mAng
			local minSep = math.rad(34)
			local function separatePair(a: number, b: number): (number, number)
				local d = math.atan2(math.sin(b - a), math.cos(b - a))
				if math.abs(d) < minSep then
					local push = (minSep - math.abs(d)) * 0.5
					local sgn = if d >= 0 then 1 else -1
					return a - sgn * push, b + sgn * push
				end
				return a, b
			end
			for _ = 1, 2 do
				lblHomeAng, lblDeepAng = separatePair(lblHomeAng, lblDeepAng)
				lblDeepAng, lblMessinaAng = separatePair(lblDeepAng, lblMessinaAng)
				lblHomeAng, lblMessinaAng = separatePair(lblHomeAng, lblMessinaAng)
			end

			local cx, cy = 122, 92
			local rx, ry = 76, 68
			local hx = math.clamp(cx + math.sin(lblHomeAng) * rx, 50, 194)
			local hy = math.clamp(cy - math.cos(lblHomeAng) * ry, 14, 170)
			compassHarborLbl.Position = UDim2.fromOffset(hx, hy)
			compassHarborLbl.Text = string.format("Harbor %dm", homeDist)
			compassHarborLbl.TextTransparency = if homeDist < 90 then 0.42 else 0

			local dx = math.clamp(cx + math.sin(lblDeepAng) * rx, 60, 184)
			local dy = math.clamp(cy - math.cos(lblDeepAng) * ry, 14, 170)
			compassDeepLbl.Position = UDim2.fromOffset(dx, dy)
			compassDeepLbl.Text = if deepRem <= 0 then "Deep Ocean 0m" else string.format("Deep Ocean %dm", deepRem)
			compassDeepLbl.TextTransparency = if deepRem <= 0 then 0.35 else 0

			local mx = math.clamp(cx + math.sin(lblMessinaAng) * rx, 55, 189)
			local my = math.clamp(cy - math.cos(lblMessinaAng) * ry, 14, 170)
			compassMessinaLbl.Position = UDim2.fromOffset(mx, my)
			compassMessinaLbl.Text = if mDist >= 1000 then string.format("Messina %.1fkm", mDist / 1000) else string.format("Messina %dm", mDist)
			compassMessinaLbl.TextTransparency = if mDist < 220 then 0.35 else 0
		end

		if mobileDriveHud.Visible and isBoatDriver then
			local spd = math.floor(BoatMotionController.getLocalBoatSpeed() + 0.5)
			speedoLbl.Text = string.format("%d KTS", spd)
			local boatsF = workspace:FindFirstChild("PlayerBoats")
			local myB = if boatsF then boatsF:FindFirstChild("Boat_" .. tostring(localPlayer.UserId)) else nil
			local wpInt = if myB then tonumber(myB:GetAttribute("WhirlpoolIntensity")) or 0 else 0
			speedoStroke.Color = if wpInt >= 0.25 then Color3.fromRGB(72, 228, 255) else Palette.Colors.OutlineDark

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

		if leftBoostBtn.Visible and isBoatDriver then
			local _, bFuel, bActive = BoatMotionController.getLocalBoostStatus()
			local fuelClamped = math.clamp(bFuel, 0, 1)
			leftBoostFill.Size = UDim2.fromScale(1, fuelClamped)
			leftBoostStroke.Color = Palette.Colors.OutlineDark
			if bActive then
				leftBoostFill.BackgroundColor3 = Color3.fromRGB(255, 206, 56)
				leftBoostIcon.TextColor3 = Color3.fromRGB(255, 250, 210)
				leftBoostIconScale.Scale = 1.12 + 0.08 * math.sin(os.clock() * 14)
			elseif fuelClamped < 0.25 then
				leftBoostFill.BackgroundColor3 = Palette.Colors.DangerAlert
				leftBoostIcon.TextColor3 = Color3.fromRGB(210, 180, 180)
				leftBoostIconScale.Scale = 0.94
			else
				leftBoostFill.BackgroundColor3 = Palette.Colors.HeaderSky
				leftBoostIcon.TextColor3 = Color3.fromRGB(255, 255, 255)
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
