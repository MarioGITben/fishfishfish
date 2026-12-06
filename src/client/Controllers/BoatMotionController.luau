--!strict

-- Client-Side Boat Motion & Animation Controller (60-144 FPS):
-- 1. Drives smooth zero-latency local helm physics (LinearVelocity + AlignOrientation) when local player owns & drives in "Manual" mode.
-- 2. Animates HullMotionJoint (wave heave, banking roll, bow pitch), Rowboat Oars, Motorboat/Trawler Propellers,
--    and BowSpray / BoatWakeTrail smoothly on RenderStepped for EVERY nearby boat with zero server PivotTo jitter!

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local controlModule: any = nil
task.spawn(function()
	local ps = localPlayer:WaitForChild("PlayerScripts", 8)
	local pm = if ps then ps:FindFirstChild("PlayerModule") else nil
	if pm and pm:IsA("ModuleScript") then
		local ok, mod = pcall(require, pm)
		if ok and type(mod) == "table" and type(mod.GetControls) == "function" then
			local ok2, ctrl = pcall(mod.GetControls, mod)
			if ok2 and ctrl then
				controlModule = ctrl
			end
		end
	end
end)

local BoatMotionController = {}

local WATER_Y = 0.85
local MAX_ANIM_DIST = 240
local BASE_FOV = 70
local MAX_BOAT_FOV = 76
local boatFovActive = false

type BoatAnimEntry = {
	model: Model,
	hull: BasePart,
	driverSeat: VehicleSeat?,
	linVel: LinearVelocity?,
	alignOri: AlignOrientation?,
	hullJoint: Motor6D?,
	oarL: Motor6D?,
	oarLBase: CFrame?,
	oarR: Motor6D?,
	oarRBase: CFrame?,
	propeller: Motor6D?,
	propBase: CFrame?,
	wakeTrail: Trail?,
	bowSpray: ParticleEmitter?,
	wakeSound: Sound?,
	engineSound: Sound?,
	isMotorized: boolean,
	phase: number,
	-- Local driver helm smoothing state
	helmSpeed: number,
	helmTurnRate: number,
	helmYaw: number,
	-- Visual smoothing state
	visRoll: number,
	visPitch: number,
	oarPhase: number,
	propAngle: number,
}

local trackedBoats: { [Model]: BoatAnimEntry } = {}

local function extractYaw(cf: CFrame): number
	local lv = cf.LookVector
	return math.atan2(-lv.X, -lv.Z)
end

local function wrapAngle(a: number): number
	while a > math.pi do
		a -= math.pi * 2
	end
	while a < -math.pi do
		a += math.pi * 2
	end
	return a
end

-- Counts how many of the 5 hull probe points hit solid land/piers (returns 99 if outside ocean bounds).
-- Using a count instead of binary pass/fail guarantees reversing or turning AWAY from a dock always frees the boat!
local function countBlockedWaterPoints(boatModel: Model, hull: BasePart, cf: CFrame): number
	local pos = cf.Position
	if pos.X < -2520 or pos.X > 2252 or pos.Z < -2386 or pos.Z > 2386 then
		return 99
	end
	local halfW = hull.Size.X * 0.45
	local halfL = hull.Size.Z * 0.48
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { boatModel }
	local boatsFolder = workspace:FindFirstChild("PlayerBoats")
	if boatsFolder then
		table.insert(ignore, boatsFolder)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true

	local offsets = {
		Vector3.new(0, 0, 0),
		Vector3.new(0, 0, -halfL),
		Vector3.new(0, 0, halfL * 0.85),
		Vector3.new(-halfW, 0, -halfL * 0.65),
		Vector3.new(halfW, 0, -halfL * 0.65),
	}
	local blocked = 0
	for _, off in ipairs(offsets) do
		local pt = cf:PointToWorldSpace(off)
		local hit = workspace:Raycast(Vector3.new(pt.X, 14, pt.Z), Vector3.new(0, -13.2, 0), params)
		if hit and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide and hit.Instance.Transparency < 0.95 then
			blocked += 1
		end
	end
	return blocked
end

local function refreshBoatRefs(entry: BoatAnimEntry)
	local model = entry.model
	local hull = entry.hull
	if not entry.driverSeat or not entry.driverSeat.Parent then
		local ds = model:FindFirstChild("DriverSeat")
		entry.driverSeat = if ds and ds:IsA("VehicleSeat") then ds else nil
	end
	if not entry.linVel or not entry.linVel.Parent then
		local lv = hull:FindFirstChild("BoatLinVel")
		entry.linVel = if lv and lv:IsA("LinearVelocity") then lv else nil
	end
	if not entry.alignOri or not entry.alignOri.Parent then
		local ao = hull:FindFirstChild("BoatAlignOri")
		entry.alignOri = if ao and ao:IsA("AlignOrientation") then ao else nil
	end
	if not entry.hullJoint or not entry.hullJoint.Parent then
		local hj = hull:FindFirstChild("HullMotionJoint")
		entry.hullJoint = if hj and hj:IsA("Motor6D") then hj else nil
	end
	if not entry.wakeTrail or not entry.wakeTrail.Parent then
		local wt = hull:FindFirstChild("BoatWakeTrail")
		entry.wakeTrail = if wt and wt:IsA("Trail") then wt else nil
	end
	if not entry.bowSpray or not entry.bowSpray.Parent then
		local bowAtt = hull:FindFirstChild("BowSprayAtt")
		local bs = if bowAtt then bowAtt:FindFirstChild("BowSpray") else nil
		entry.bowSpray = if bs and bs:IsA("ParticleEmitter") then bs else nil
	end
	if not entry.oarL or not entry.oarR or not entry.propeller then
		local vr = model:FindFirstChild("BoatVisualRoot")
		if vr then
			if not entry.oarL then
				local oL = vr:FindFirstChild("OarPivotL")
				if oL and oL:IsA("Motor6D") then
					entry.oarL = oL
					entry.oarLBase = oL.C0
				end
			end
			if not entry.oarR then
				local oR = vr:FindFirstChild("OarPivotR")
				if oR and oR:IsA("Motor6D") then
					entry.oarR = oR
					entry.oarRBase = oR.C0
				end
			end
			if not entry.propeller then
				local pr = vr:FindFirstChild("PropellerPivot")
				if pr and pr:IsA("Motor6D") then
					entry.propeller = pr
					entry.propBase = pr.C0
				end
			end
		end
	end
end

-- Reads VehicleSeat input first (PC/Mobile/Gamepad), with direct PC WASD/Arrow + ControlModule Touch fallback!
local function readHelmInput(seat: VehicleSeat?): (number, number)
	local throttle = if seat then seat.ThrottleFloat else 0
	local steer = if seat then seat.SteerFloat else 0

	if UserInputService:GetFocusedTextBox() == nil then
		if math.abs(throttle) < 0.05 then
			local kbT = 0
			if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
				kbT += 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
				kbT -= 1
			end
			if kbT ~= 0 then
				throttle = kbT
			end
		end
		if math.abs(steer) < 0.05 then
			local kbS = 0
			if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
				kbS += 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
				kbS -= 1
			end
			if kbS ~= 0 then
				steer = kbS
			end
		end
	end

	-- Touch / Gamepad ControlModule fallback if VehicleSeat failed to populate ThrottleFloat/SteerFloat
	if math.abs(throttle) < 0.05 and math.abs(steer) < 0.05 and controlModule and type(controlModule.GetMoveVector) == "function" then
		local ok, mv = pcall(controlModule.GetMoveVector, controlModule)
		if ok and typeof(mv) == "Vector3" and mv.Magnitude > 0.12 then
			throttle = math.clamp(-mv.Z, -1, 1)
			steer = math.clamp(mv.X, -1, 1)
		end
	end

	return math.clamp(throttle, -1, 1), math.clamp(steer, -1, 1)
end

local function trackBoat(model: Instance)
	if not model:IsA("Model") or trackedBoats[model] then
		return
	end
	local hull = (model.PrimaryPart or model:WaitForChild("HullBase", 4)) :: BasePart?
	if not hull or not hull:IsA("BasePart") then
		return
	end

	-- Wait briefly for StreamingEnabled-replicated seat & physics constraints (also lazily refreshed in Heartbeat!)
	local driverSeatInst = model:FindFirstChild("DriverSeat") or model:WaitForChild("DriverSeat", 3)
	local linVelInst = hull:FindFirstChild("BoatLinVel") or hull:WaitForChild("BoatLinVel", 3)
	local alignOriInst = hull:FindFirstChild("BoatAlignOri") or hull:WaitForChild("BoatAlignOri", 3)
	local hullJoint = hull:FindFirstChild("HullMotionJoint") or hull:WaitForChild("HullMotionJoint", 2)
	local visualRoot = model:FindFirstChild("BoatVisualRoot") or model:WaitForChild("BoatVisualRoot", 2)
	local oarL = if visualRoot then visualRoot:FindFirstChild("OarPivotL") else nil
	local oarR = if visualRoot then visualRoot:FindFirstChild("OarPivotR") else nil
	local prop = if visualRoot then visualRoot:FindFirstChild("PropellerPivot") else nil
	local bowAtt = hull:FindFirstChild("BowSprayAtt")
	local bowSpray = if bowAtt then bowAtt:FindFirstChild("BowSpray") else nil
	local plotId = tonumber(model:GetAttribute("PlotId")) or math.random(1, 8)
	local boatId = tostring(model:GetAttribute("BoatId") or "Rowboat")
	local isMotorized = (boatId ~= "Rowboat")

	-- Local speed-scaled boat audio (volume & pitch driven on RenderStepped, respects settings.sfx!)
	local wakeSound = hull:FindFirstChild("BoatWakeSound") :: Sound?
	if not wakeSound then
		local ws = Instance.new("Sound")
		ws.Name = "BoatWakeSound"
		ws.SoundId = "rbxasset://sounds/action_swim.mp3"
		ws.Looped = true
		ws.Volume = 0
		ws.PlaybackSpeed = 0.7
		ws.RollOffMode = Enum.RollOffMode.Linear
		ws.RollOffMinDistance = 12
		ws.RollOffMaxDistance = 65
		ws.Parent = hull
		pcall(function()
			ws:Play()
		end)
		wakeSound = ws
	end

	local engineSound: Sound? = nil
	if isMotorized then
		local es = hull:FindFirstChild("BoatEngineHum") :: Sound?
		if not es then
			local hum = Instance.new("Sound")
			hum.Name = "BoatEngineHum"
			hum.SoundId = "rbxasset://sounds/action_swim.mp3"
			hum.Looped = true
			hum.Volume = 0
			hum.PlaybackSpeed = 0.36
			hum.RollOffMode = Enum.RollOffMode.Linear
			hum.RollOffMinDistance = 10
			hum.RollOffMaxDistance = 55
			hum.Parent = hull
			pcall(function()
				hum:Play()
			end)
			es = hum
		end
		engineSound = es
	end

	trackedBoats[model] = {
		model = model,
		hull = hull,
		driverSeat = if driverSeatInst and driverSeatInst:IsA("VehicleSeat") then driverSeatInst else nil,
		linVel = if linVelInst and linVelInst:IsA("LinearVelocity") then linVelInst else nil,
		alignOri = if alignOriInst and alignOriInst:IsA("AlignOrientation") then alignOriInst else nil,
		hullJoint = if hullJoint and hullJoint:IsA("Motor6D") then hullJoint else nil,
		oarL = if oarL and oarL:IsA("Motor6D") then oarL else nil,
		oarLBase = if oarL and oarL:IsA("Motor6D") then oarL.C0 else nil,
		oarR = if oarR and oarR:IsA("Motor6D") then oarR else nil,
		oarRBase = if oarR and oarR:IsA("Motor6D") then oarR.C0 else nil,
		propeller = if prop and prop:IsA("Motor6D") then prop else nil,
		propBase = if prop and prop:IsA("Motor6D") then prop.C0 else nil,
		wakeTrail = hull:FindFirstChild("BoatWakeTrail") :: Trail?,
		bowSpray = if bowSpray and bowSpray:IsA("ParticleEmitter") then bowSpray else nil,
		wakeSound = wakeSound,
		engineSound = engineSound,
		isMotorized = isMotorized,
		phase = plotId * 1.15,
		helmSpeed = 0,
		helmTurnRate = 0,
		helmYaw = extractYaw(hull.CFrame),
		visRoll = 0,
		visPitch = 0,
		oarPhase = 0,
		propAngle = 0,
	}
end

local function untrackBoat(model: Instance)
	if model:IsA("Model") then
		trackedBoats[model] = nil
	end
end

function BoatMotionController.Init()
	local function bindFolder(folder: Instance)
		for _, child in ipairs(folder:GetChildren()) do
			task.spawn(trackBoat, child)
		end
		folder.ChildAdded:Connect(function(child)
			task.spawn(trackBoat, child)
		end)
		folder.ChildRemoved:Connect(untrackBoat)
	end

	local existing = workspace:FindFirstChild("PlayerBoats")
	if existing then
		bindFolder(existing)
	else
		workspace.ChildAdded:Connect(function(ch)
			if ch.Name == "PlayerBoats" then
				bindFolder(ch)
			end
		end)
	end

	-- 1. Zero-latency Client Helm Physics Loop (runs ONLY for local driver's Manual-mode boat!)
	RunService.Heartbeat:Connect(function(dt)
		local safeDt = math.min(dt, 0.06)
		for model, entry in pairs(trackedBoats) do
			if not model.Parent or not entry.hull.Parent then
				trackedBoats[model] = nil
				continue
			end
			refreshBoatRefs(entry)
			refreshBoatRefs(entry)
			local ownerId = tonumber(model:GetAttribute("OwnerUserId")) or 0
			local mode = tostring(model:GetAttribute("BoatMode") or "Idle")
			local seat = entry.driverSeat
			local occ = if seat then seat.Occupant else nil
			local isSeated = occ ~= nil and occ.Parent == localPlayer.Character
			if ownerId ~= localPlayer.UserId or (mode ~= "Manual" and not isSeated) then
				entry.helmSpeed = 0
				entry.helmTurnRate = 0
				entry.helmYaw = extractYaw(entry.hull.CFrame)
				continue
			end
			if entry.hull.Anchored then
				entry.helmSpeed = 0
				entry.helmTurnRate = 0
				entry.helmYaw = extractYaw(entry.hull.CFrame)
				continue
			end

			local throttle, steer = 0, 0
			if isSeated then
				throttle, steer = readHelmInput(seat)
			end

			-- Smooth +15% Open-Sea Tailwind once sailing past 500 studs from Harbor (-134, 0)
			local dxHarbor = entry.hull.Position.X - (-134)
			local dzHarbor = entry.hull.Position.Z
			local distHarbor = math.sqrt(dxHarbor * dxHarbor + dzHarbor * dzHarbor)
			local tailwindMult = 1.0 + 0.15 * math.clamp((distHarbor - 450) / 200, 0, 1)

			local maxFwd = (tonumber(model:GetAttribute("MaxFwdSpeed")) or 32) * tailwindMult
			local maxRev = tonumber(model:GetAttribute("MaxRevSpeed")) or 14
			local maxTurnRate = 1.78

			local targetSpeed = 0
			if throttle > 0.05 then
				targetSpeed = throttle * maxFwd
			elseif throttle < -0.05 then
				targetSpeed = throttle * maxRev
			end
			-- Crisp self-stop braking (~0.4s) when releasing throttle so players stop naturally and cast right away!
			local speedLerp = if math.abs(targetSpeed) > math.abs(entry.helmSpeed) then 3.2 else 5.5
			entry.helmSpeed += (targetSpeed - entry.helmSpeed) * math.min(1, safeDt * speedLerp)
			if math.abs(entry.helmSpeed) < 0.35 and math.abs(targetSpeed) < 0.05 then
				entry.helmSpeed = 0
			end

			local turnSign = if entry.helmSpeed < -1.5 then -1 else 1
			local targetTurn = -steer * maxTurnRate * turnSign
			entry.helmTurnRate += (targetTurn - entry.helmTurnRate) * math.min(1, safeDt * 6.5)
			if math.abs(entry.helmTurnRate) < 0.01 and math.abs(steer) < 0.05 then
				entry.helmTurnRate = 0
			end

			local nextYaw = wrapAngle(entry.helmYaw + entry.helmTurnRate * safeDt)
			local fwdDir = Vector3.new(-math.sin(nextYaw), 0, -math.cos(nextYaw))
			local curPos = Vector3.new(entry.hull.Position.X, WATER_Y, entry.hull.Position.Z)
			local probeDist = math.max(1.5, math.abs(entry.helmSpeed) * 0.14)
			local signDir = if entry.helmSpeed >= 0 then 1 else -1
			local desiredVel = fwdDir * entry.helmSpeed

			-- Obstacle-escape wall-sliding: always allows moves that stay clear OR reduce obstacle overlap (never traps at piers!)
			if math.abs(entry.helmSpeed) > 0.2 then
				local curBlocked = countBlockedWaterPoints(model, entry.hull, CFrame.new(curPos) * CFrame.Angles(0, entry.helmYaw, 0))
				local fullProbe = curPos + fwdDir * (signDir * probeDist)
				local fullBlocked = countBlockedWaterPoints(model, entry.hull, CFrame.new(fullProbe) * CFrame.Angles(0, nextYaw, 0))
				if fullBlocked > 0 and not (curBlocked > 0 and fullBlocked < curBlocked) then
					local slideX = Vector3.new(curPos.X + fwdDir.X * signDir * probeDist, WATER_Y, curPos.Z)
					local slideZ = Vector3.new(curPos.X, WATER_Y, curPos.Z + fwdDir.Z * signDir * probeDist)
					local blkX = countBlockedWaterPoints(model, entry.hull, CFrame.new(slideX) * CFrame.Angles(0, nextYaw, 0))
					local blkZ = countBlockedWaterPoints(model, entry.hull, CFrame.new(slideZ) * CFrame.Angles(0, nextYaw, 0))
					if math.abs(fwdDir.X) > 0.05 and (blkX == 0 or (curBlocked > 0 and blkX < curBlocked)) then
						desiredVel = Vector3.new(desiredVel.X * 0.85, 0, 0)
						entry.helmSpeed *= 0.88
					elseif math.abs(fwdDir.Z) > 0.05 and (blkZ == 0 or (curBlocked > 0 and blkZ < curBlocked)) then
						desiredVel = Vector3.new(0, 0, desiredVel.Z * 0.85)
						entry.helmSpeed *= 0.88
					else
						desiredVel = Vector3.zero
						entry.helmSpeed *= 0.35
					end
				end
			end

			entry.helmYaw = nextYaw
			local yVel = (WATER_Y - entry.hull.Position.Y) * 14
			if entry.linVel then
				if not entry.linVel.Enabled then
					entry.linVel.Enabled = true
				end
				entry.linVel.VectorVelocity = Vector3.new(desiredVel.X, yVel, desiredVel.Z)
			end
			if entry.alignOri then
				if not entry.alignOri.Enabled then
					entry.alignOri.Enabled = true
				end
				entry.alignOri.CFrame = CFrame.Angles(0, entry.helmYaw, 0)
			end
		end
	end)

	-- 2. 60-144 FPS Visual Motion Loop (Wave Heave, Banking Roll, Bow Pitch, Oars, Propeller, Bow Spray, Boat Audio & Cruise FOV!)
	RunService.RenderStepped:Connect(function(dt)
		local safeDt = math.min(dt, 0.05)
		local tNow = os.clock()
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local sfxMuted = SoundService:GetAttribute("_HarborSfxMuted") == true
		local localChar = localPlayer.Character
		local localHum = if localChar then localChar:FindFirstChildOfClass("Humanoid") else nil
		local localSeatedPart = if localHum then localHum.SeatPart else nil
		local ridingSpeedFrac: number? = nil

		for model, entry in pairs(trackedBoats) do
			if not model.Parent or not entry.hull.Parent then
				trackedBoats[model] = nil
				continue
			end
			refreshBoatRefs(entry)
			if camPos and (camPos - entry.hull.Position).Magnitude > MAX_ANIM_DIST then
				if entry.wakeSound then entry.wakeSound.Volume = 0 end
				if entry.engineSound then entry.engineSound.Volume = 0 end
				continue
			end

			local vel = entry.hull.AssemblyLinearVelocity
			local fwd = entry.hull.CFrame.LookVector
			local signedSpeed = vel.X * fwd.X + vel.Z * fwd.Z
			local speedMag = Vector3.new(vel.X, 0, vel.Z).Magnitude
			local angVelY = entry.hull.AssemblyAngularVelocity.Y
			local maxFwd = math.max(10, tonumber(model:GetAttribute("MaxFwdSpeed")) or 36)
			local speedFrac = math.clamp(speedMag / maxFwd, 0, 1)

			if localSeatedPart and localSeatedPart:IsDescendantOf(model) then
				ridingSpeedFrac = speedFrac
			end

			-- Silky 60-144 FPS wave bob + dynamic turn banking + throttle bow-lift via HullMotionJoint
			local waveBob = math.sin(tNow * 2.25 + entry.phase) * (0.14 + speedFrac * 0.06)
			local waveRoll = math.sin(tNow * 1.45 + entry.phase) * math.rad(1.4)
			local wavePitch = math.cos(tNow * 1.25 + entry.phase) * math.rad(0.9)

			local targetRoll = math.clamp(-angVelY * 0.14, -math.rad(7.5), math.rad(7.5)) * math.max(0.25, speedFrac)
			local targetPitch = math.rad(3.2) * math.clamp(signedSpeed / maxFwd, -0.35, 1)
			entry.visRoll += (targetRoll - entry.visRoll) * math.min(1, safeDt * 7.5)
			entry.visPitch += (targetPitch - entry.visPitch) * math.min(1, safeDt * 6.0)

			if entry.hullJoint then
				entry.hullJoint.C0 = CFrame.new(0, waveBob, 0)
					* CFrame.Angles(entry.visPitch + wavePitch, 0, entry.visRoll + waveRoll)
			end

			-- Articulated Rowboat Oars: smooth sweeping rowing stroke scaled by speed!
			if entry.oarL and entry.oarLBase and entry.oarR and entry.oarRBase then
				if speedMag > 1.2 then
					local dir = if signedSpeed >= -0.5 then 1 else -1
					entry.oarPhase += safeDt * (3.2 + speedFrac * 4.8) * dir
					local sweep = math.sin(entry.oarPhase) * math.rad(28)
					local dip = math.cos(entry.oarPhase) * math.rad(14)
					entry.oarL.C0 = entry.oarLBase * CFrame.Angles(0, sweep, dip)
					entry.oarR.C0 = entry.oarRBase * CFrame.Angles(0, -sweep, -dip)
				else
					-- Gently return oars to calm resting feather
					local idleDip = math.sin(tNow * 1.6 + entry.phase) * math.rad(3)
					entry.oarL.C0 = entry.oarL.C0:Lerp(entry.oarLBase * CFrame.Angles(0, 0, idleDip), math.min(1, safeDt * 5))
					entry.oarR.C0 = entry.oarR.C0:Lerp(entry.oarRBase * CFrame.Angles(0, 0, -idleDip), math.min(1, safeDt * 5))
				end
			end

			-- Articulated Motorboat / Trawler Propeller spin
			if entry.propeller and entry.propBase then
				local rpm = 1.5 + speedFrac * 26.0
				entry.propAngle = (entry.propAngle + safeDt * rpm) % (math.pi * 2)
				entry.propeller.C0 = entry.propBase * CFrame.Angles(entry.propAngle, 0, 0)
			end

			-- Smooth client-side Wake Trail, Bow Spray & Speed-Scaled Hull/Motor Audio!
			if entry.wakeTrail then
				entry.wakeTrail.Enabled = speedMag > 4.0
			end
			if entry.bowSpray then
				entry.bowSpray.Rate = if speedMag > 8.0 then math.floor(6 + speedFrac * 28) else 0
			end
			if entry.wakeSound and entry.wakeSound.Parent then
				local targetVol = if sfxMuted or speedMag < 2.0 then 0 else (0.04 + speedFrac * 0.22)
				entry.wakeSound.Volume += (targetVol - entry.wakeSound.Volume) * math.min(1, safeDt * 6)
				entry.wakeSound.PlaybackSpeed = 0.65 + speedFrac * 0.58
			end
			if entry.engineSound and entry.engineSound.Parent then
				local targetEng = if sfxMuted or speedMag < 2.0 then 0 else (0.03 + speedFrac * 0.13)
				entry.engineSound.Volume += (targetEng - entry.engineSound.Volume) * math.min(1, safeDt * 6)
				entry.engineSound.PlaybackSpeed = 0.34 + speedFrac * 0.42
			end
		end

		-- Subtle Dynamic Cruise FOV (70 -> 76) when riding a moving boat; strictly yields during CatchZoomActive!
		if cam and cam:GetAttribute("CatchZoomActive") ~= true then
			if ridingSpeedFrac ~= nil then
				boatFovActive = true
				local targetFov = BASE_FOV + ridingSpeedFrac * (MAX_BOAT_FOV - BASE_FOV)
				cam.FieldOfView += (targetFov - cam.FieldOfView) * math.min(1, safeDt * 5.0)
			elseif boatFovActive then
				cam.FieldOfView += (BASE_FOV - cam.FieldOfView) * math.min(1, safeDt * 6.0)
				if math.abs(cam.FieldOfView - BASE_FOV) < 0.08 then
					cam.FieldOfView = BASE_FOV
					boatFovActive = false
				end
			end
		end
	end)
end

return BoatMotionController
