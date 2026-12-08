--!strict

-- Client-Side Boat Motion & Animation Controller (60-144 FPS):
-- 1. Drives smooth zero-latency local helm physics (LinearVelocity + AlignOrientation) when local player owns & drives in "Manual" mode.
-- 2. Animates HullMotionJoint (wave heave, banking roll, bow pitch), Rowboat Oars, Motorboat/Trawler Propellers,
--    and BowSpray / BoatWakeTrail smoothly on RenderStepped for EVERY nearby boat with zero server PivotTo jitter!

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoatsConfig = require(Shared.Config.Boats)
local WeatherConfig = require(Shared.Config.Weather)
local ZonesConfig = require(Shared.Config.Zones)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)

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
local MAX_BOOST_FOV = 82
local boatFovActive = false

local mobileBoostHeld = false
local mobileHelmActive = false
local mobileHelmThrottle = 0
local mobileHelmSteer = 0
local localBoostCan = false
local localBoostFuel = 1.0
local localBoostActive = false
local localBoostLabel = ""
local localBoatSpeed = 0

function BoatMotionController.setMobileBoostHeld(held: boolean)
	mobileBoostHeld = held == true
end

function BoatMotionController.setMobileHelmInput(active: boolean, throttle: number?, steer: number?)
	mobileHelmActive = active == true
	if mobileHelmActive then
		mobileHelmThrottle = math.clamp(throttle or 0, -1, 1)
		mobileHelmSteer = math.clamp(steer or 0, -1, 1)
	else
		mobileHelmThrottle = 0
		mobileHelmSteer = 0
	end
end

local slingVelActive = Vector3.zero
local slingSpinDir = 1
local slingEndsAt = 0

function BoatMotionController.applyWhirlpoolSlingshot(slingshotVel: Vector3, spinDir: number?)
	slingVelActive = Vector3.new(slingshotVel.X, 0, slingshotVel.Z)
	slingSpinDir = spinDir or 1
	slingEndsAt = os.clock() + 1.15
end

function BoatMotionController.getLocalBoatSpeed(): number
	return localBoatSpeed
end

function BoatMotionController.getLocalBoostStatus(): (boolean, number, boolean, string)
	return localBoostCan, localBoostFuel, localBoostActive, localBoostLabel
end

type BoatAudioProfile = {
	engineId: string,
	idlePitch: number,
	idleVol: number,
	idlePulseHz: number,
	basePitch: number,
	pitchSpan: number,
	boostPitch: number,
	baseVol: number,
	volSpan: number,
	lowPassGain: number?,
	wakeMult: number,
	fxMult: number,
}

local BOAT_AUDIO_PROFILES: { [string]: BoatAudioProfile } = {
	Rowboat = {
		engineId = "rbxassetid://9114455247",
		idlePitch = 0.66,
		idleVol = 0.025,
		idlePulseHz = 1.2,
		basePitch = 0.78,
		pitchSpan = 0.28,
		boostPitch = 0.10,
		baseVol = 0.04,
		volSpan = 0.11,
		lowPassGain = -6,
		wakeMult = 0.65,
		fxMult = 0.65,
	},
	Motorboat = {
		engineId = "rbxasset://sounds/action_swim.mp3",
		idlePitch = 0.38,
		idleVol = 0.032,
		idlePulseHz = 7.5,
		basePitch = 0.56,
		pitchSpan = 0.62,
		boostPitch = 0.28,
		baseVol = 0.05,
		volSpan = 0.16,
		lowPassGain = -8,
		wakeMult = 1.0,
		fxMult = 1.05,
	},
	Trawler = {
		engineId = "rbxassetid://9126194638",
		idlePitch = 0.25,
		idleVol = 0.042,
		idlePulseHz = 4.2,
		basePitch = 0.34,
		pitchSpan = 0.26,
		boostPitch = 0.12,
		baseVol = 0.06,
		volSpan = 0.16,
		lowPassGain = -12,
		wakeMult = 1.20,
		fxMult = 1.35,
	},
	SolarYacht = {
		engineId = "rbxasset://sounds/action_swim.mp3",
		idlePitch = 0.72,
		idleVol = 0.016,
		idlePulseHz = 1.8,
		basePitch = 0.90,
		pitchSpan = 0.48,
		boostPitch = 0.24,
		baseVol = 0.025,
		volSpan = 0.09,
		lowPassGain = -10,
		wakeMult = 0.95,
		fxMult = 1.40,
	},
	RoyalSchooner = {
		engineId = "rbxassetid://9126015484",
		idlePitch = 0.46,
		idleVol = 0.028,
		idlePulseHz = 0.9,
		basePitch = 0.60,
		pitchSpan = 0.34,
		boostPitch = 0.16,
		baseVol = 0.05,
		volSpan = 0.15,
		lowPassGain = -4,
		wakeMult = 1.35,
		fxMult = 1.75,
	},
}

type BoatAnimEntry = {
	model: Model,
	hull: BasePart,
	driverSeat: VehicleSeat?,
	linVel: LinearVelocity?,
	alignOri: AlignOrientation?,
	hullJoint: Motor6D?,
	oarL: Motor6D?,
	oarLBase: CFrame?,
	oarLRow: CFrame?,
	oarR: Motor6D?,
	oarRBase: CFrame?,
	oarRRow: CFrame?,
	oarDeploy: number,
	sternFlag: Motor6D?,
	sternFlagBase: CFrame?,
	radar: Motor6D?,
	radarBase: CFrame?,
	craneNet: Motor6D?,
	craneNetBase: CFrame?,
	sailBooms: { { motor: Motor6D, base: CFrame, idx: number } }?,
	jibRig: Motor6D?,
	jibRigBase: CFrame?,
	helmWheel: Motor6D?,
	helmWheelBase: CFrame?,
	rudder: Motor6D?,
	rudderBase: CFrame?,
	mastFlags: { { motor: Motor6D, base: CFrame, idx: number } }?,
	propeller: Motor6D?,
	propBase: CFrame?,
	wakeTrail: Trail?,
	wakeTrailPort: Trail?,
	wakeTrailStarboard: Trail?,
	bowSpray: ParticleEmitter?,
	bowSprayPort: ParticleEmitter?,
	bowSprayStarboard: ParticleEmitter?,
	idleRipple: ParticleEmitter?,
	sternChurn: ParticleEmitter?,
	lastWaveSlapAt: number,
	lastThrottle: number,
	wakeSound: Sound?,
	engineSound: Sound?,
	whirlpoolSound: Sound?,
	audioProfile: BoatAudioProfile,
	isMotorized: boolean,
	boatId: string,
	slotHash: number,
	refsSettled: boolean,
	nextRefScanAt: number,
	boostSpec: BoatsConfig.BoatBoostSpec?,
	boostFuel: number,
	boostLockUntil: number,
	isBoosting: boolean,
	phase: number,
	-- Local driver helm smoothing state
	helmSpeed: number,
	helmTurnRate: number,
	helmYaw: number,
	-- Visual smoothing state
	visRoll: number,
	visPitch: number,
	wpIntensity: number,
	wpHeel: number,
	oarPhase: number,
	propAngle: number,
	radarAngle: number,
	helmWheelAngle: number,
	rudderAngle: number,
	driverSightlineParts: { BasePart }?,
	driverSightlineAlpha: number,
}

local trackedBoats: { [Model]: BoatAnimEntry } = {}

-- Standing Deck Rider Stabilizer state (keeps standing players 100% steady & following boat wave bob + sailing motion!)
local riderBoat: Model? = nil
local riderDeckPart: BasePart? = nil
local riderLastDeckCF: CFrame? = nil
local riderLocalPos: Vector3? = nil
local riderRayParams: RaycastParams? = nil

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
	local ob = ZonesConfig.OceanBounds
	if pos.X < ob.minX or pos.X > ob.maxX or pos.Z < ob.minZ or pos.Z > ob.maxZ then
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

local function refreshBoatRefs(entry: BoatAnimEntry, tNow: number?)
	if entry.refsSettled then
		return
	end
	local now = tNow or os.clock()
	if now < entry.nextRefScanAt then
		return
	end
	local model = entry.model
	local hull = entry.hull
	local attrBoatId = model:GetAttribute("BoatId")
	if type(attrBoatId) == "string" and attrBoatId ~= "" then
		entry.boatId = attrBoatId
		local bInfo = BoatsConfig.ById[attrBoatId]
		entry.boostSpec = if bInfo then bInfo.boost else nil
		entry.isMotorized = (entry.boostSpec ~= nil) or (attrBoatId ~= "Rowboat")
	end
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
	if not entry.wakeTrailPort or not entry.wakeTrailPort.Parent then
		local wtp = hull:FindFirstChild("WakeTrailPort")
		entry.wakeTrailPort = if wtp and wtp:IsA("Trail") then wtp else nil
	end
	if not entry.wakeTrailStarboard or not entry.wakeTrailStarboard.Parent then
		local wts = hull:FindFirstChild("WakeTrailStarboard")
		entry.wakeTrailStarboard = if wts and wts:IsA("Trail") then wts else nil
	end
	if not entry.bowSpray or not entry.bowSpray.Parent then
		local bowAtt = hull:FindFirstChild("BowSprayAtt")
		local bs = if bowAtt then bowAtt:FindFirstChild("BowSpray") else nil
		entry.bowSpray = if bs and bs:IsA("ParticleEmitter") then bs else nil
	end
	if not entry.bowSprayPort or not entry.bowSprayPort.Parent then
		local bowAttP = hull:FindFirstChild("BowSprayAtt_Port")
		local bsp = if bowAttP then bowAttP:FindFirstChild("BowSprayPort") else nil
		entry.bowSprayPort = if bsp and bsp:IsA("ParticleEmitter") then bsp else nil
	end
	if not entry.bowSprayStarboard or not entry.bowSprayStarboard.Parent then
		local bowAttS = hull:FindFirstChild("BowSprayAtt_Starboard")
		local bss = if bowAttS then bowAttS:FindFirstChild("BowSprayStarboard") else nil
		entry.bowSprayStarboard = if bss and bss:IsA("ParticleEmitter") then bss else nil
	end
	if not entry.idleRipple or not entry.idleRipple.Parent then
		local ripAtt = hull:FindFirstChild("WaterRippleAtt")
		local rip = if ripAtt then ripAtt:FindFirstChild("IdleWaterRipple") else nil
		entry.idleRipple = if rip and rip:IsA("ParticleEmitter") then rip else nil
	end
	if not entry.sternChurn or not entry.sternChurn.Parent then
		local stAtt = hull:FindFirstChild("SternChurnAtt")
		local sc = if stAtt then stAtt:FindFirstChild("SternChurn") else nil
		entry.sternChurn = if sc and sc:IsA("ParticleEmitter") then sc else nil
	end

	local vr = model:FindFirstChild("BoatVisualRoot")
	local bid = entry.boatId
	local allOk = entry.driverSeat ~= nil and entry.hullJoint ~= nil and vr ~= nil
	if vr then
		if bid == "Rowboat" then
			if not entry.oarL then
				local oL = vr:FindFirstChild("OarPivotL")
				if oL and oL:IsA("Motor6D") then
					entry.oarL = oL
					entry.oarLBase = oL.C0
					local rc = oL:GetAttribute("RowC0")
					entry.oarLRow = if typeof(rc) == "CFrame" then rc else oL.C0
				end
			end
			if not entry.oarR then
				local oR = vr:FindFirstChild("OarPivotR")
				if oR and oR:IsA("Motor6D") then
					entry.oarR = oR
					entry.oarRBase = oR.C0
					local rc = oR:GetAttribute("RowC0")
					entry.oarRRow = if typeof(rc) == "CFrame" then rc else oR.C0
				end
			end
			if not entry.sternFlag then
				local sf = vr:FindFirstChild("SternFlagPivot")
				if sf and sf:IsA("Motor6D") then
					entry.sternFlag = sf
					entry.sternFlagBase = sf.C0
				end
			end
			allOk = allOk and entry.oarL ~= nil and entry.oarR ~= nil and entry.sternFlag ~= nil
		elseif bid == "Motorboat" or bid == "Trawler" or bid == "SolarYacht" then
			if not entry.propeller then
				local pr = vr:FindFirstChild("PropellerPivot")
				if pr and pr:IsA("Motor6D") then
					entry.propeller = pr
					entry.propBase = pr.C0
				end
			end
			if not entry.radar then
				local rd = vr:FindFirstChild("RadarPivot")
				if rd and rd:IsA("Motor6D") then
					entry.radar = rd
					entry.radarBase = rd.C0
				end
			end
			if bid == "Motorboat" and not entry.craneNet then
				local cn = vr:FindFirstChild("CraneNetPivot")
				if cn and cn:IsA("Motor6D") then
					entry.craneNet = cn
					entry.craneNetBase = cn.C0
				end
			end
			if (bid == "Motorboat" or bid == "SolarYacht") and not entry.sternFlag then
				local sf = vr:FindFirstChild("SternFlagPivot")
				if sf and sf:IsA("Motor6D") then
					entry.sternFlag = sf
					entry.sternFlagBase = sf.C0
				end
			end
			allOk = allOk and entry.propeller ~= nil and entry.radar ~= nil
		else
			-- RoyalSchooner (3-Mast Galleon Rig: Fore Square, Main Square, Mizzen Gaff + 3 Mast Flags + Driver Sightline Fade)
			if not entry.sailBooms then
				local foundBooms: { { motor: Motor6D, base: CFrame, idx: number } } = {}
				for idx = 1, 3 do
					local sb = vr:FindFirstChild("SailBoomPivot_" .. tostring(idx))
					if sb and sb:IsA("Motor6D") then
						table.insert(foundBooms, { motor = sb, base = sb.C0, idx = idx })
					end
				end
				if #foundBooms > 0 then
					entry.sailBooms = foundBooms
				end
			end
			if not entry.jibRig then
				local jr = vr:FindFirstChild("JibRigPivot")
				if jr and jr:IsA("Motor6D") then
					entry.jibRig = jr
					entry.jibRigBase = jr.C0
				end
			end
			if not entry.helmWheel then
				local hw = vr:FindFirstChild("HelmWheelPivot")
				if hw and hw:IsA("Motor6D") then
					entry.helmWheel = hw
					entry.helmWheelBase = hw.C0
				end
			end
			if not entry.rudder then
				local ru = vr:FindFirstChild("RudderPivot")
				if ru and ru:IsA("Motor6D") then
					entry.rudder = ru
					entry.rudderBase = ru.C0
				end
			end
			if not entry.mastFlags then
				local foundFlags: { { motor: Motor6D, base: CFrame, idx: number } } = {}
				for idx = 1, 3 do
					local mf = vr:FindFirstChild("MastFlagPivot_" .. tostring(idx))
					if mf and mf:IsA("Motor6D") then
						table.insert(foundFlags, { motor = mf, base = mf.C0, idx = idx })
					end
				end
				if #foundFlags > 0 then
					entry.mastFlags = foundFlags
				end
			end
			if not entry.driverSightlineParts then
				local bv = model:FindFirstChild("BoatVisuals")
				if bv then
					local foundSight: { BasePart } = {}
					for _, desc in ipairs(bv:GetDescendants()) do
						if desc:IsA("BasePart") and desc:GetAttribute("DriverSightlineFade") == true then
							table.insert(foundSight, desc)
						end
					end
					entry.driverSightlineParts = foundSight
				end
			end
			if not entry.sternFlag then
				local sf = vr:FindFirstChild("SternFlagPivot")
				if sf and sf:IsA("Motor6D") then
					entry.sternFlag = sf
					entry.sternFlagBase = sf.C0
				end
			end
			allOk = allOk and entry.sailBooms ~= nil and entry.jibRig ~= nil and entry.helmWheel ~= nil and entry.rudder ~= nil and entry.mastFlags ~= nil and entry.sternFlag ~= nil
		end
	end
	if allOk then
		entry.refsSettled = true
	else
		entry.nextRefScanAt = now + 1.0
	end
end

-- Reads VehicleSeat input first (PC/Mobile/Gamepad), with direct PC WASD/Arrow + ControlModule Touch fallback!
local function readHelmInput(seat: VehicleSeat?): (number, number)
	if mobileHelmActive then
		return math.clamp(mobileHelmThrottle, -1, 1), math.clamp(mobileHelmSteer, -1, 1)
	end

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
	local isMobileInput = false
	if math.abs(throttle) < 0.05 and math.abs(steer) < 0.05 and controlModule and type(controlModule.GetMoveVector) == "function" then
		local ok, mv = pcall(controlModule.GetMoveVector, controlModule)
		if ok and typeof(mv) == "Vector3" and mv.Magnitude > 0.12 then
			throttle = math.clamp(-mv.Z, -1, 1)
			steer = math.clamp(mv.X, -1, 1)
			if UserInputService.TouchEnabled then
				isMobileInput = true
			end
		end
	end

	return math.clamp(throttle, -1, 1), math.clamp(steer, -1, 1), isMobileInput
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
	local sternFlag = if visualRoot then visualRoot:FindFirstChild("SternFlagPivot") else nil
	local radar = if visualRoot then visualRoot:FindFirstChild("RadarPivot") else nil
	local craneNet = if visualRoot then visualRoot:FindFirstChild("CraneNetPivot") else nil
	local prop = if visualRoot then visualRoot:FindFirstChild("PropellerPivot") else nil
	local bowAtt = hull:FindFirstChild("BowSprayAtt")
	local bowSpray = if bowAtt then bowAtt:FindFirstChild("BowSpray") else nil
	local bowAttP = hull:FindFirstChild("BowSprayAtt_Port")
	local bowSprayPort = if bowAttP then bowAttP:FindFirstChild("BowSprayPort") else nil
	local bowAttS = hull:FindFirstChild("BowSprayAtt_Starboard")
	local bowSprayStarboard = if bowAttS then bowAttS:FindFirstChild("BowSprayStarboard") else nil
	local ripAtt = hull:FindFirstChild("WaterRippleAtt")
	local idleRipple = if ripAtt then ripAtt:FindFirstChild("IdleWaterRipple") else nil
	local stAtt = hull:FindFirstChild("SternChurnAtt")
	local sternChurn = if stAtt then stAtt:FindFirstChild("SternChurn") else nil
	local plotId = tonumber(model:GetAttribute("PlotId")) or math.random(1, 8)
	local boatId = tostring(model:GetAttribute("BoatId") or "Rowboat")
	local boatInfo = BoatsConfig.ById[boatId]
	local boostSpec = if boatInfo then boatInfo.boost else nil
	local isMotorized = (boostSpec ~= nil) or (boatId ~= "Rowboat")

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

	local audioProfile = BOAT_AUDIO_PROFILES[boatId] or BOAT_AUDIO_PROFILES.Motorboat

	local engineSound: Sound? = nil
	local es = hull:FindFirstChild("BoatEngineHum") :: Sound?
	if not es then
		local hum = Instance.new("Sound")
		hum.Name = "BoatEngineHum"
		hum.SoundId = audioProfile.engineId
		hum.Looped = true
		hum.Volume = 0
		hum.PlaybackSpeed = audioProfile.basePitch
		hum.RollOffMode = Enum.RollOffMode.Linear
		hum.RollOffMinDistance = 12
		hum.RollOffMaxDistance = 65
		if audioProfile.lowPassGain then
			local eq = Instance.new("EqualizerSoundEffect")
			eq.HighGain = audioProfile.lowPassGain
			eq.MidGain = -2
			eq.LowGain = 3
			eq.Parent = hum
		end
		hum.Parent = hull
		pcall(function()
			hum:Play()
		end)
		es = hum
	end
	engineSound = es

	local whirlpoolSound: Sound? = hull:FindFirstChild("CharybdisRoarSound") :: Sound?
	if not whirlpoolSound then
		local wpSnd = Instance.new("Sound")
		wpSnd.Name = "CharybdisRoarSound"
		wpSnd.SoundId = "rbxassetid://9126194638"
		wpSnd.Looped = true
		wpSnd.Volume = 0
		wpSnd.PlaybackSpeed = 0.68
		wpSnd.RollOffMode = Enum.RollOffMode.Linear
		wpSnd.RollOffMinDistance = 16
		wpSnd.RollOffMaxDistance = 90
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain = -10
		eq.MidGain = 0
		eq.LowGain = 4
		eq.Parent = wpSnd
		wpSnd.Parent = hull
		pcall(function()
			wpSnd:Play()
		end)
		whirlpoolSound = wpSnd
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
		oarLRow = if oarL and oarL:IsA("Motor6D") and typeof(oarL:GetAttribute("RowC0")) == "CFrame" then oarL:GetAttribute("RowC0") :: CFrame else (if oarL and oarL:IsA("Motor6D") then oarL.C0 else nil),
		oarR = if oarR and oarR:IsA("Motor6D") then oarR else nil,
		oarRBase = if oarR and oarR:IsA("Motor6D") then oarR.C0 else nil,
		oarRRow = if oarR and oarR:IsA("Motor6D") and typeof(oarR:GetAttribute("RowC0")) == "CFrame" then oarR:GetAttribute("RowC0") :: CFrame else (if oarR and oarR:IsA("Motor6D") then oarR.C0 else nil),
		oarDeploy = 0,
		sternFlag = if sternFlag and sternFlag:IsA("Motor6D") then sternFlag else nil,
		sternFlagBase = if sternFlag and sternFlag:IsA("Motor6D") then sternFlag.C0 else nil,
		radar = if radar and radar:IsA("Motor6D") then radar else nil,
		radarBase = if radar and radar:IsA("Motor6D") then radar.C0 else nil,
		craneNet = if craneNet and craneNet:IsA("Motor6D") then craneNet else nil,
		craneNetBase = if craneNet and craneNet:IsA("Motor6D") then craneNet.C0 else nil,
		propeller = if prop and prop:IsA("Motor6D") then prop else nil,
		propBase = if prop and prop:IsA("Motor6D") then prop.C0 else nil,
		wakeTrail = hull:FindFirstChild("BoatWakeTrail") :: Trail?,
		wakeTrailPort = hull:FindFirstChild("WakeTrailPort") :: Trail?,
		wakeTrailStarboard = hull:FindFirstChild("WakeTrailStarboard") :: Trail?,
		bowSpray = if bowSpray and bowSpray:IsA("ParticleEmitter") then bowSpray else nil,
		bowSprayPort = if bowSprayPort and bowSprayPort:IsA("ParticleEmitter") then bowSprayPort else nil,
		bowSprayStarboard = if bowSprayStarboard and bowSprayStarboard:IsA("ParticleEmitter") then bowSprayStarboard else nil,
		idleRipple = if idleRipple and idleRipple:IsA("ParticleEmitter") then idleRipple else nil,
		sternChurn = if sternChurn and sternChurn:IsA("ParticleEmitter") then sternChurn else nil,
		lastWaveSlapAt = 0,
		lastThrottle = 0,
		wakeSound = wakeSound,
		engineSound = engineSound,
		whirlpoolSound = whirlpoolSound,
		audioProfile = audioProfile,
		isMotorized = isMotorized,
		boatId = boatId,
		slotHash = plotId,
		refsSettled = false,
		nextRefScanAt = 0,
		boostSpec = boostSpec,
		boostFuel = 1.0,
		boostLockUntil = 0,
		isBoosting = false,
		phase = plotId * 1.15,
		helmSpeed = 0,
		helmTurnRate = 0,
		helmYaw = extractYaw(hull.CFrame),
		visRoll = 0,
		visPitch = 0,
		wpIntensity = 0,
		wpHeel = 0,
		oarPhase = 0,
		propAngle = 0,
		radarAngle = 0,
		helmWheelAngle = 0,
		rudderAngle = 0,
		driverSightlineParts = nil,
		driverSightlineAlpha = 0,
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
		local hbNow = os.clock()
		local foundLocalDriverBoat = false
		for model, entry in pairs(trackedBoats) do
			if not model.Parent or not entry.hull.Parent then
				trackedBoats[model] = nil
				continue
			end
			refreshBoatRefs(entry, hbNow)
			local ownerId = tonumber(model:GetAttribute("OwnerUserId")) or 0
			local mode = tostring(model:GetAttribute("BoatMode") or "Idle")
			local seat = entry.driverSeat
			local occ = if seat then seat.Occupant else nil
			local isSeated = occ ~= nil and occ.Parent == localPlayer.Character
			if ownerId ~= localPlayer.UserId or (mode ~= "Manual" and not isSeated) then
				entry.helmSpeed = 0
				entry.helmTurnRate = 0
				entry.helmYaw = extractYaw(entry.hull.CFrame)
				entry.isBoosting = false
				continue
			end
			if entry.hull.Anchored then
				entry.helmSpeed = 0
				entry.helmTurnRate = 0
				entry.helmYaw = extractYaw(entry.hull.CFrame)
				entry.isBoosting = false
				if isSeated and entry.boostSpec ~= nil then
					foundLocalDriverBoat = true
					localBoostCan = true
					localBoostFuel = entry.boostFuel
					localBoostActive = false
					localBoostLabel = entry.boostSpec.label
				end
				continue
			end

			local throttle, steer, usedTouchFallback = 0, 0, false
			if isSeated then
				throttle, steer, usedTouchFallback = readHelmInput(seat)
			end
			entry.lastThrottle = throttle
			local isMobileSteer = mobileHelmActive or usedTouchFallback
			local mobileSens = if isMobileSteer then math.clamp(tonumber(localPlayer:GetAttribute("MobileSteerSens")) or 1.0, 0.5, 1.8) else 1.0

			-- Model-Specific Turbo / Sail Boost (PC LeftShift/RightShift OR Mobile Boost Hold Button — based strictly on Boat Model!)
			local boostSpec = entry.boostSpec
			local nowT = os.clock()
			if isSeated and boostSpec ~= nil then
				foundLocalDriverBoat = true
				local pcShift = (UserInputService:GetFocusedTextBox() == nil)
					and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift))
				local wantBoost = (pcShift or mobileBoostHeld) and (throttle > 0.05)
				if wantBoost and entry.boostFuel > 0.01 and nowT >= entry.boostLockUntil then
					entry.isBoosting = true
					entry.boostFuel = math.max(0, entry.boostFuel - safeDt / math.max(0.5, boostSpec.duration))
					if entry.boostFuel <= 0.001 then
						entry.boostLockUntil = nowT + 0.8
					end
				else
					entry.isBoosting = false
					entry.boostFuel = math.min(1, entry.boostFuel + safeDt / math.max(0.5, boostSpec.recharge))
				end
				localBoostCan = true
				localBoostFuel = entry.boostFuel
				localBoostActive = entry.isBoosting
				localBoostLabel = boostSpec.label
			else
				entry.isBoosting = false
				if boostSpec ~= nil then
					entry.boostFuel = math.min(1, entry.boostFuel + safeDt / math.max(0.5, boostSpec.recharge))
				end
			end

			-- Smooth +15% Open-Sea Tailwind past 500m, ramping up to +25% past 2,000m for 5,500m+ voyages!
			local dxHarbor = entry.hull.Position.X - (-134)
			local dzHarbor = entry.hull.Position.Z
			local distHarbor = math.sqrt(dxHarbor * dxHarbor + dzHarbor * dzHarbor)
			local tailwindMult = 1.0
				+ 0.15 * math.clamp((distHarbor - 450) / 200, 0, 1)
				+ 0.10 * math.clamp((distHarbor - 2000) / 600, 0, 1)
			local boostMult = if entry.isBoosting and boostSpec ~= nil then boostSpec.speedMult else 1.0

			local weatherSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
			local maxFwd = (tonumber(model:GetAttribute("MaxFwdSpeed")) or 32) * tailwindMult * weatherSpec.boatTailwindMult * boostMult
			local maxRev = tonumber(model:GetAttribute("MaxRevSpeed")) or 14
			local maxTurnRate = math.clamp(1.78 * mobileSens, 1.05, 2.85)

			local targetSpeed = 0
			if throttle > 0.05 then
				targetSpeed = throttle * maxFwd
			elseif throttle < -0.05 then
				targetSpeed = throttle * maxRev
			end
			-- Hydrodynamic Coasting Inertia: releasing throttle glides forward smoothly on water (~2.5-3.8s);
			-- active reverse (S / Mobile REV) brakes crisply so players can still stop on a dime!
			if entry.isBoosting then
				entry.helmSpeed += (targetSpeed - entry.helmSpeed) * math.min(1, safeDt * 5.0)
			elseif throttle > 0.05 then
				local accelLerp = if targetSpeed > entry.helmSpeed then 2.8 else 4.0
				entry.helmSpeed += (targetSpeed - entry.helmSpeed) * math.min(1, safeDt * accelLerp)
			elseif throttle < -0.05 then
				local brakeLerp = if entry.helmSpeed > 1.5 then 5.4 else 3.4
				entry.helmSpeed += (targetSpeed - entry.helmSpeed) * math.min(1, safeDt * brakeLerp)
			else
				local HULL_DRAG_MULT: { [string]: number } = {
					Rowboat = 1.22,
					Motorboat = 1.0,
					Trawler = 0.88,
					SolarYacht = 0.88,
					RoyalSchooner = 0.78,
				}
				local dragMult = HULL_DRAG_MULT[entry.boatId] or 1.0
				local v = entry.helmSpeed
				local dragDecel = (0.36 * math.abs(v) + 0.008 * v * v) * dragMult
				if v > 0 then
					entry.helmSpeed = math.max(0, v - dragDecel * safeDt)
				elseif v < 0 then
					entry.helmSpeed = math.min(0, v + dragDecel * safeDt)
				end
				if math.abs(entry.helmSpeed) < 0.25 then
					entry.helmSpeed = 0
				end
			end
			localBoatSpeed = math.abs(entry.helmSpeed)

			local turnSign = if entry.helmSpeed < -1.5 then -1 else 1
			local targetTurn = -steer * maxTurnRate * turnSign
			local steerResp = 6.5 * math.clamp(mobileSens, 0.75, 1.35)
			entry.helmTurnRate += (targetTurn - entry.helmTurnRate) * math.min(1, safeDt * steerResp)
			if math.abs(entry.helmTurnRate) < 0.01 and math.abs(steer) < 0.05 then
				entry.helmTurnRate = 0
			end

			local nextYaw = wrapAngle(entry.helmYaw + entry.helmTurnRate * safeDt)
			local fwdDir = Vector3.new(-math.sin(nextYaw), 0, -math.cos(nextYaw))
			local curPos = Vector3.new(entry.hull.Position.X, WATER_Y, entry.hull.Position.Z)
			local probeDist = math.max(1.5, math.abs(entry.helmSpeed) * 0.14)
			local signDir = if entry.helmSpeed >= 0 then 1 else -1
			local desiredVel = fwdDir * entry.helmSpeed

			-- Obstacle-escape wall-sliding + smooth Reverse (S) unstuck recovery:
			-- Always allows moves that stay clear OR reduce obstacle overlap, and when touching a pier/island,
			-- reversing (S) or pushing out smoothly glides toward open water so boats can never get pinned!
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
						desiredVel = Vector3.new(desiredVel.X * 0.88, 0, 0)
						entry.helmSpeed *= 0.90
					elseif math.abs(fwdDir.Z) > 0.05 and (blkZ == 0 or (curBlocked > 0 and blkZ < curBlocked)) then
						desiredVel = Vector3.new(0, 0, desiredVel.Z * 0.88)
						entry.helmSpeed *= 0.90
					elseif curBlocked > 0 or throttle < -0.05 then
						-- Find the clearest radial escape vector (favoring alignment with player's intended direction)
						local escapeDist = math.max(probeDist * 1.8, 4.5)
						local intentDir = fwdDir * signDir
						local bestEscapeDir: Vector3? = nil
						local bestScore = -999
						local candidates = {
							intentDir,
							Vector3.new(1, 0, 0),
							Vector3.new(-1, 0, 0),
							Vector3.new(0, 0, 1),
							Vector3.new(0, 0, -1),
							Vector3.new(0.707, 0, 0.707),
							Vector3.new(0.707, 0, -0.707),
							Vector3.new(-0.707, 0, 0.707),
							Vector3.new(-0.707, 0, -0.707),
						}
						for _, dir in ipairs(candidates) do
							local candPos = curPos + dir * escapeDist
							local blk = countBlockedWaterPoints(model, entry.hull, CFrame.new(candPos) * CFrame.Angles(0, nextYaw, 0))
							if blk < curBlocked or blk == 0 then
								local align = dir:Dot(intentDir)
								local score = (if blk == 0 then 10 else (curBlocked - blk) * 3) + align * 1.5
								if score > bestScore then
									bestScore = score
									bestEscapeDir = dir
								end
							end
						end
						if bestEscapeDir then
							local glideSpd = math.max(math.abs(entry.helmSpeed) * 0.85, 9.0)
							desiredVel = bestEscapeDir * glideSpd
						else
							desiredVel = Vector3.zero
							entry.helmSpeed *= 0.35
						end
					else
						desiredVel = Vector3.zero
						entry.helmSpeed *= 0.35
					end
				end
			end

			entry.helmYaw = nextYaw

			-- Layer Charybdis Whirlpool current force (tangential swirl + inward pull + yaw tug)
			local wpForce = WhirlpoolMath.computeCurrentForce(curPos, entry.boatId, entry.isBoosting, workspace:GetServerTimeNow())
			if wpForce.intensity > 0.01 then
				desiredVel += wpForce.velocity
				entry.helmYaw = wrapAngle(entry.helmYaw + wpForce.yawTorque * safeDt)
			end
			entry.wpIntensity = wpForce.intensity
			entry.wpHeel = if wpForce.intensity > 0.12
				then math.clamp(-wpForce.yawTorque * 0.14, -math.rad(12.5), math.rad(12.5))
				else 0
			model:SetAttribute("WhirlpoolIntensity", wpForce.intensity)
			if isSeated then
				workspace:SetAttribute("_LocalMessinaCurrentIntensity", wpForce.intensity)
			end

			-- Client-synced Tangential Slingshot (whips hull around & flings out organically without server/client velocity fighting!)
			local slingRem = slingEndsAt - os.clock()
			if slingRem > 0 then
				local alpha = math.clamp(slingRem / 1.15, 0, 1)
				desiredVel += slingVelActive * alpha
				entry.helmYaw = wrapAngle(entry.helmYaw + slingSpinDir * 4.5 * alpha * safeDt)
			end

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
		if not foundLocalDriverBoat then
			localBoostCan = false
			localBoostActive = false
			localBoostLabel = ""
			mobileBoostHeld = false
		end
	end)

	-- Standing Deck Rider Stabilizer helper:
	-- Keeps standing (unseated) avatars 100% steady on any boat deck — BOTH while idle bobbing on ocean waves
	-- AND while cruising/turning at speed — with zero auto-sliding, zero 1-frame bob lag, and full walking/jumping freedom!
	local function clearRiderState()
		riderBoat = nil
		riderDeckPart = nil
		riderLastDeckCF = nil
		riderLocalPos = nil
	end

	local function stepStandingDeckRider(applyVel: boolean)
		local char = localPlayer.Character
		if not char then
			clearRiderState()
			return
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not hrp or hum.Health <= 0 then
			clearRiderState()
			return
		end

		-- Seated, jumping, climbing, or swimming -> release deck carry immediately!
		local state = hum:GetState()
		if hum.SeatPart ~= nil
			or state == Enum.HumanoidStateType.Jumping
			or state == Enum.HumanoidStateType.Swimming
			or state == Enum.HumanoidStateType.Climbing
			or hrp.AssemblyLinearVelocity.Y > 4.5
		then
			clearRiderState()
			return
		end

		local boatsFolder = workspace:FindFirstChild("PlayerBoats")
		if not boatsFolder then
			clearRiderState()
			return
		end
		if not riderRayParams then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.IgnoreWater = true
			riderRayParams = rp
		end
		(riderRayParams :: RaycastParams).FilterDescendantsInstances = { boatsFolder }
		local rayLen = hum.HipHeight + hrp.Size.Y * 0.5 + 2.4
		local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -rayLen, 0), riderRayParams :: RaycastParams)
		if not hit or not hit.Instance:IsA("BasePart") then
			clearRiderState()
			return
		end
		-- Strictly lock standing deck carry to Walkable* colliders (never HullBase or Seat parts, preventing moonwalk resets!)
		local hitName = hit.Instance.Name
		if hitName == "HullBase" or hit.Instance:IsA("Seat") or hit.Instance:IsA("VehicleSeat") or string.sub(hitName, 1, 8) ~= "Walkable" then
			clearRiderState()
			return
		end

		local hitModel: Model? = nil
		local cur: Instance? = hit.Instance
		while cur and cur ~= boatsFolder do
			if cur:IsA("Model") and trackedBoats[cur] then
				hitModel = cur
				break
			end
			cur = cur.Parent
		end
		if not hitModel then
			clearRiderState()
			return
		end

		local entry = trackedBoats[hitModel]
		local deckRef: BasePart = hit.Instance
		local curDeckCF = deckRef.CFrame

		if riderBoat ~= hitModel or riderDeckPart ~= deckRef or not riderLastDeckCF then
			riderBoat = hitModel
			riderDeckPart = deckRef
			riderLastDeckCF = curDeckCF
			riderLocalPos = curDeckCF:PointToObjectSpace(hrp.Position)
			return
		end

		local prevDeckCF = riderLastDeckCF :: CFrame
		local prevYaw = extractYaw(prevDeckCF)
		local curYaw = extractYaw(curDeckCF)
		local deltaYaw = wrapAngle(curYaw - prevYaw)
		local charYaw = extractYaw(hrp.CFrame)
		local isWalking = hum.MoveDirection.Magnitude > 0.04

		local hullVel = entry.hull.AssemblyLinearVelocity
		if not isWalking and riderLocalPos then
			-- IDLE ON DECK: lock strictly to exact local spot on the animated deck (zero 1-frame lag, follows wave heave + boat motion!)
			local lockedWorldPos = curDeckCF:PointToWorldSpace(riderLocalPos)
			hrp.CFrame = CFrame.new(lockedWorldPos) * CFrame.Angles(0, charYaw + deltaYaw, 0)
			if applyVel then
				hrp.AssemblyLinearVelocity = Vector3.new(hullVel.X, 0, hullVel.Z)
				hrp.AssemblyAngularVelocity = Vector3.zero
			end
		else
			-- WALKING ON DECK: carry player cleanly by rigid boat frame delta while allowing full WASD/thumbstick walking!
			local deckDelta = curDeckCF * prevDeckCF:Inverse()
			local carriedPos = deckDelta * hrp.Position
			hrp.CFrame = CFrame.new(carriedPos) * CFrame.Angles(0, charYaw + deltaYaw, 0)
			riderLocalPos = curDeckCF:PointToObjectSpace(hrp.Position)
		end

		riderLastDeckCF = curDeckCF
	end

	-- 2. 60-144 FPS Visual Motion Loop (with 3-tier PerfTier + Frustum + Parked-Boat LOD!)
	local animFrameCounter = 0
	RunService.RenderStepped:Connect(function(dt)
		animFrameCounter += 1
		local safeDt = math.min(dt, 0.05)
		local tNow = os.clock()
		local perfTier = math.clamp(math.floor(tonumber(localPlayer:GetAttribute("PerfTier")) or (if localPlayer:GetAttribute("LowVfxMode") == true then 2 else 0)), 0, 2)
		local nearDist = if perfTier >= 2 then 65 elseif perfTier == 1 then 95 else 140
		local farDist = if perfTier >= 2 then 120 elseif perfTier == 1 then 180 else 280
		local fxScale = if perfTier >= 2 then 0.25 elseif perfTier == 1 then 0.5 else 1.0
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local vpSize = if cam then cam.ViewportSize else Vector2.zero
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
			refreshBoatRefs(entry, tNow)
			local isLocalBoat = (localSeatedPart ~= nil and localSeatedPart:IsDescendantOf(model)) or (riderBoat == model)
			local dist = if camPos then (camPos - entry.hull.Position).Magnitude else 0
			if not isLocalBoat and dist > farDist then
				if entry.wakeSound then entry.wakeSound.Volume = 0 end
				if entry.engineSound then entry.engineSound.Volume = 0 end
				if entry.wakeTrail and entry.wakeTrail.Enabled then entry.wakeTrail.Enabled = false end
				if entry.wakeTrailPort and entry.wakeTrailPort.Enabled then entry.wakeTrailPort.Enabled = false end
				if entry.wakeTrailStarboard and entry.wakeTrailStarboard.Enabled then entry.wakeTrailStarboard.Enabled = false end
				if entry.bowSpray and entry.bowSpray.Rate > 0 then entry.bowSpray.Rate = 0 end
				if entry.bowSprayPort and entry.bowSprayPort.Rate > 0 then entry.bowSprayPort.Rate = 0 end
				if entry.bowSprayStarboard and entry.bowSprayStarboard.Rate > 0 then entry.bowSprayStarboard.Rate = 0 end
				if entry.idleRipple and entry.idleRipple.Rate > 0 then entry.idleRipple.Rate = 0 end
				if entry.sternChurn and entry.sternChurn.Rate > 0 then entry.sternChurn.Rate = 0 end
				continue
			end

			local vel = entry.hull.AssemblyLinearVelocity
			local fwd = entry.hull.CFrame.LookVector
			local signedSpeed = vel.X * fwd.X + vel.Z * fwd.Z
			local speedMag = Vector3.new(vel.X, 0, vel.Z).Magnitude
			local isParked = speedMag < 1.0

			if not isLocalBoat then
				if perfTier >= 2 and isParked and dist > nearDist then
					if entry.wakeTrail and entry.wakeTrail.Enabled then entry.wakeTrail.Enabled = false end
					if entry.wakeTrailPort and entry.wakeTrailPort.Enabled then entry.wakeTrailPort.Enabled = false end
					if entry.wakeTrailStarboard and entry.wakeTrailStarboard.Enabled then entry.wakeTrailStarboard.Enabled = false end
					if entry.bowSpray and entry.bowSpray.Rate > 0 then entry.bowSpray.Rate = 0 end
					if entry.bowSprayPort and entry.bowSprayPort.Rate > 0 then entry.bowSprayPort.Rate = 0 end
					if entry.bowSprayStarboard and entry.bowSprayStarboard.Rate > 0 then entry.bowSprayStarboard.Rate = 0 end
					if entry.idleRipple and entry.idleRipple.Rate > 0 then entry.idleRipple.Rate = 0 end
					if entry.sternChurn and entry.sternChurn.Rate > 0 then entry.sternChurn.Rate = 0 end
					continue
				end
				if cam and vpSize.X > 0 and dist > 45 then
					local vp, inFront = cam:WorldToViewportPoint(entry.hull.Position)
					if (not inFront and vp.Z > 35) or vp.X < -240 or vp.X > (vpSize.X + 240) then
						continue
					end
				end
				local stepDiv = if isParked then (if perfTier >= 2 then 6 elseif perfTier == 1 then 5 else 3) elseif dist > nearDist then 2 else 1
				if (animFrameCounter + entry.slotHash) % stepDiv ~= 0 then
					continue
				end
			end
			local angVelY = entry.hull.AssemblyAngularVelocity.Y
			local maxFwd = math.max(10, tonumber(model:GetAttribute("MaxFwdSpeed")) or 36)
			local speedFrac = math.clamp(speedMag / maxFwd, 0, 1)

			if localSeatedPart and localSeatedPart:IsDescendantOf(model) then
				ridingSpeedFrac = speedFrac
			end

			-- Silky 60-144 FPS dual-harmonic idle ocean swell + Messina Straits current heave/roll + turn banking!
			local wpMotion = math.max(entry.wpIntensity or 0, tonumber(model:GetAttribute("WhirlpoolIntensity")) or 0)
			local currentHeave = 1.0 + wpMotion * 1.45
			local waveBob = (math.sin(tNow * 1.95 + entry.phase) * (0.22 + speedFrac * 0.08)
				+ math.sin(tNow * 3.15 + entry.phase * 1.7) * 0.06) * currentHeave
			local waveRoll = (math.sin(tNow * 1.35 + entry.phase) * math.rad(3.1)
				+ math.cos(tNow * 2.25 + entry.phase) * math.rad(0.9)) * (1.0 + wpMotion * 1.6)
			local wavePitch = (math.cos(tNow * 1.18 + entry.phase) * math.rad(2.1)
				+ math.sin(tNow * 2.05 + entry.phase) * math.rad(0.6)) * (1.0 + wpMotion * 1.4)
			local waveSway = math.sin(tNow * 0.95 + entry.phase) * (0.10 * (1 - speedFrac * 0.7))

			local targetRoll = math.clamp(-angVelY * 0.14, -math.rad(7.5), math.rad(7.5)) * math.max(0.25, speedFrac) + entry.wpHeel
			local boostPitchBonus = if entry.isBoosting then math.rad(2.2) else 0
			local isCoastingForward = (not isLocalBoat or math.abs(entry.lastThrottle) <= 0.05) and signedSpeed > 3.5
			local targetPitch = if isCoastingForward
				then -math.rad(1.3) * speedFrac
				else math.rad(3.2) * math.clamp(signedSpeed / maxFwd, -0.35, 1) + boostPitchBonus
			entry.visRoll += (targetRoll - entry.visRoll) * math.min(1, safeDt * 7.5)
			entry.visPitch += (targetPitch - entry.visPitch) * math.min(1, safeDt * 6.0)

			if entry.hullJoint then
				entry.hullJoint.C0 = CFrame.new(waveSway, waveBob, 0)
					* CFrame.Angles(entry.visPitch + wavePitch, 0, entry.visRoll + waveRoll)
			end

			-- Skip detailed rigging math on parked non-local boats!
			if isLocalBoat or not isParked then
				-- Articulated Rowboat Oars: dual stow-to-row mode!
			-- Stows neatly lengthwise on the wooden benches when docked, smoothly swings out & rows when sailing!
			if entry.oarL and entry.oarLBase and entry.oarR and entry.oarRBase then
				local rowL = entry.oarLRow or entry.oarLBase
				local rowR = entry.oarRRow or entry.oarRBase
				local targetDeploy = if speedMag > 1.2 then 1 else 0
				local deployRate = if targetDeploy > entry.oarDeploy then 4.8 else 3.2
				entry.oarDeploy += (targetDeploy - entry.oarDeploy) * math.min(1, safeDt * deployRate)

				if speedMag > 1.2 then
					local dir = if signedSpeed >= -0.5 then 1 else -1
					entry.oarPhase += safeDt * (3.2 + speedFrac * 4.8) * dir
				end

				local sweep = math.sin(entry.oarPhase) * math.rad(28) * entry.oarDeploy
				local dip = math.cos(entry.oarPhase) * math.rad(14) * entry.oarDeploy
				local activeL = rowL * CFrame.Angles(0, sweep, dip)
				local activeR = rowR * CFrame.Angles(0, -sweep, -dip)
				entry.oarL.C0 = entry.oarLBase:Lerp(activeL, entry.oarDeploy)
				entry.oarR.C0 = entry.oarRBase:Lerp(activeR, entry.oarDeploy)
			end

			-- Articulated Stern Pennant / Royal Ensign Flag (multi-harmonic breeze flutter -> brisk gale snap!)
			if entry.sternFlag and entry.sternFlagBase then
				local flutterFreq = 3.2 + speedFrac * 6.5 + (if entry.isBoosting then 2.8 else 0)
				local flutterAmp = math.rad(8 + speedFrac * 15 + (if entry.isBoosting then 5 else 0))
				local flutter = (math.sin(tNow * flutterFreq + entry.phase) + 0.35 * math.sin(tNow * flutterFreq * 1.92 + entry.phase * 1.4)) * flutterAmp
				entry.sternFlag.C0 = entry.sternFlagBase * CFrame.Angles(0, flutter, 0)
			end

			-- Articulated Twin Deep Red Masthead Pennant Burgees (independent phase-shifted wind flutter!)
			if entry.mastFlags then
				local mFreq = 3.6 + speedFrac * 7.2 + (if entry.isBoosting then 3.2 else 0)
				local mAmp = math.rad(9 + speedFrac * 16 + (if entry.isBoosting then 5 else 0))
				for _, mf in ipairs(entry.mastFlags) do
					local pOff = entry.phase + mf.idx * 1.35
					local mFlut = (math.sin(tNow * mFreq + pOff) + 0.35 * math.sin(tNow * mFreq * 1.85 + pOff * 0.7)) * mAmp
					mf.motor.C0 = mf.base * CFrame.Angles(0, mFlut, 0)
				end
			end

			-- Articulated Spinning Rooftop Radar Scanner Bar (continuous live sweep!)
			if entry.radar and entry.radarBase then
				entry.radarAngle = (entry.radarAngle + safeDt * (2.2 + speedFrac * 1.4)) % (math.pi * 2)
				entry.radar.C0 = entry.radarBase * CFrame.Angles(0, entry.radarAngle, 0)
			end

			-- Articulated Swaying Hanging Crane Fish Net (natural wave pendulum + turn inertia swing!)
			if entry.craneNet and entry.craneNetBase then
				local swayZ = math.sin(tNow * 1.55 + entry.phase) * math.rad(6.5) + math.clamp(angVelY * 0.20, -math.rad(14), math.rad(14))
				local swayX = math.cos(tNow * 1.25 + entry.phase * 1.3) * math.rad(4.2) + math.rad(7.0) * speedFrac
				entry.craneNet.C0 = entry.craneNetBase * CFrame.Angles(swayX, 0, swayZ)
			end

			-- Articulated 3-Mast Pirate Galleon Hybrid Rig:
			-- • Foremast (idx == 1) & Mainmast (idx == 2): Forward-facing square yards w/ turn bracing & forward gale pitch billow!
			-- • Mizzenmast (idx == 3): Classic Pirate Gaff Spanker w/ smooth breeze sway & windward tack!
			if entry.sailBooms then
				local turnSignal = if math.abs(entry.helmTurnRate) > 0.04 then entry.helmTurnRate else angVelY
				for _, sb in ipairs(entry.sailBooms) do
					if sb.idx == 1 or sb.idx == 2 then
						local phaseOff = if sb.idx == 2 then 0.55 else 0
						local braceYaw = math.clamp(-turnSignal * (if sb.idx == 1 then 0.16 else 0.13), -math.rad(10), math.rad(10))
						local breezeBreath = math.sin(tNow * (1.35 + speedFrac * 1.4) + entry.phase + phaseOff) * math.rad(1.8 + speedFrac * 1.4)
						local forwardBillowPitch = -math.rad(1.5 + speedFrac * 4.5 + (if entry.isBoosting then 4.2 else 0))
							+ math.sin(tNow * 2.1 + phaseOff) * math.rad(1.0 + (if entry.isBoosting then 1.4 else 0))
						sb.motor.C0 = sb.base * CFrame.Angles(forwardBillowPitch, braceYaw + breezeBreath, 0)
					else
						local boostLean = if entry.isBoosting then math.rad(1.2) else 0
						local windBase = math.rad(0.6 + speedFrac * 0.8) + boostLean
						local breezeSway = math.sin(tNow * (1.30 + speedFrac * 1.55) + entry.phase + 0.8) * math.rad(0.9 + speedFrac * 0.6)
						local turnTack = math.clamp(-turnSignal * 0.04, -math.rad(1.2), math.rad(1.2))
						local galeRoll = (if entry.isBoosting then math.rad(1.6) else math.rad(0.7 * speedFrac)) * math.sin(tNow * 2.2)
						sb.motor.C0 = sb.base * CFrame.Angles(0, math.clamp(windBase + breezeSway + turnTack, -math.rad(2.2), math.rad(2.2)), galeRoll)
					end
				end
			end

			-- Driver-only local sightline fade on lower-center Course canvas when steering from DriverSeat
			if entry.driverSightlineParts and #entry.driverSightlineParts > 0 then
				local occ = if entry.driverSeat then entry.driverSeat.Occupant else nil
				local isDriving = occ ~= nil and localChar ~= nil and occ.Parent == localChar
				local targetAlpha = if isDriving then 0.32 else 0
				if math.abs(entry.driverSightlineAlpha - targetAlpha) > 0.004 then
					entry.driverSightlineAlpha += (targetAlpha - entry.driverSightlineAlpha) * math.min(1, safeDt * 7.5)
					if math.abs(entry.driverSightlineAlpha - targetAlpha) <= 0.004 then
						entry.driverSightlineAlpha = targetAlpha
					end
					for _, sp in ipairs(entry.driverSightlineParts) do
						if sp.Parent then
							sp.LocalTransparencyModifier = entry.driverSightlineAlpha
						end
					end
				end
			end

			-- Articulated Twin 3D Sculpted Triangular Bow Jibs (taut windward lean & gentle luff while sailing/boosting!)
			if entry.jibRig and entry.jibRigBase then
				local turnSignal = if math.abs(entry.helmTurnRate) > 0.04 then entry.helmTurnRate else angVelY
				local jibLuff = math.sin(tNow * (2.2 + speedFrac * 2.4) + entry.phase) * math.rad(3.2 * (1 - speedFrac * 0.4) + (if entry.isBoosting then 1.8 else 0))
				local jibLean = math.rad(2.8 + speedFrac * 6.5 + (if entry.isBoosting then 4.0 else 0)) + math.clamp(-turnSignal * 0.14, -math.rad(9), math.rad(9))
				entry.jibRig.C0 = entry.jibRigBase * CFrame.Angles(0, jibLean + jibLuff, math.rad(1.2) * speedFrac)
			end

			-- Articulated 8-Spoke Helm Steering Wheel & Stern Rudder (mechanically coupled to left/right steering!)
			if entry.helmWheel or entry.rudder then
				local steerSignal = if math.abs(entry.helmTurnRate) > 0.03 then entry.helmTurnRate else angVelY
				local waveTorque = math.sin(tNow * 1.9 + entry.phase) * math.rad(4.5) * speedFrac
				local targetWheel = math.clamp(steerSignal * 1.55, -math.rad(165), math.rad(165)) + waveTorque
				local targetRudder = math.clamp(-steerSignal * 0.34, -math.rad(32), math.rad(32))
				entry.helmWheelAngle += (targetWheel - entry.helmWheelAngle) * math.min(1, safeDt * 8.5)
				entry.rudderAngle += (targetRudder - entry.rudderAngle) * math.min(1, safeDt * 9.0)
				if entry.helmWheel and entry.helmWheelBase then
					entry.helmWheel.C0 = entry.helmWheelBase * CFrame.Angles(0, 0, entry.helmWheelAngle)
				end
				if entry.rudder and entry.rudderBase then
					entry.rudder.C0 = entry.rudderBase * CFrame.Angles(0, entry.rudderAngle, 0)
				end
			end

			-- Articulated Motorboat / Trawler Propeller spin
			if entry.propeller and entry.propBase then
				local rpm = 1.5 + speedFrac * 26.0 + (if entry.isBoosting then 16.0 else 0)
				entry.propAngle = (entry.propAngle + safeDt * rpm) % (math.pi * 2)
				entry.propeller.C0 = entry.propBase * CFrame.Angles(entry.propAngle, 0, 0)
			end
			end

			-- Smooth client-side Waterline Idle Ripples, Stern Churn, Twin V-Wake Trails, Dual Bow Spray & Decoupled Coasting Audio!
			local prof = entry.audioProfile
			local tierMult = if isLocalBoat then fxScale elseif perfTier >= 2 then 0 else fxScale
			local currentSprayBoost = 1.0 + (entry.wpIntensity or 0) * 1.35
			local boostFxMult = (if entry.isBoosting then 1.65 else 1.0) * prof.fxMult * tierMult * currentSprayBoost
			local wakeEnabled = (speedMag > 3.2) and (tierMult > 0)
			local sideWakeEnabled = wakeEnabled and (perfTier <= 1)
			local wakeLifetime = 0.95 + speedFrac * 0.75 + (if entry.isBoosting then 0.25 else 0)
			if entry.wakeTrail then
				entry.wakeTrail.Enabled = wakeEnabled
				entry.wakeTrail.Lifetime = wakeLifetime
			end
			if entry.wakeTrailPort then
				entry.wakeTrailPort.Enabled = sideWakeEnabled
				entry.wakeTrailPort.Lifetime = wakeLifetime + 0.15
			end
			if entry.wakeTrailStarboard then
				entry.wakeTrailStarboard.Enabled = sideWakeEnabled
				entry.wakeTrailStarboard.Lifetime = wakeLifetime + 0.15
			end
			if entry.bowSpray then
				entry.bowSpray.Rate = if speedMag > 6.5 and tierMult > 0 then math.floor((7 + speedFrac * 28) * boostFxMult) else 0
			end
			local turnBias = math.clamp(angVelY * 0.45, -0.45, 0.45)
			if entry.bowSprayPort then
				local portMult = 1.0 + math.max(0, -turnBias)
				entry.bowSprayPort.Rate = if speedMag > 5.0 and perfTier <= 1 and tierMult > 0 then math.floor((6 + speedFrac * 24) * boostFxMult * portMult) else 0
			end
			if entry.bowSprayStarboard then
				local stbdMult = 1.0 + math.max(0, turnBias)
				entry.bowSprayStarboard.Rate = if speedMag > 5.0 and perfTier <= 1 and tierMult > 0 then math.floor((6 + speedFrac * 24) * boostFxMult * stbdMult) else 0
			end
			-- Rhythmic wave-slap splash bursts when slicing through swells at cruising/boost speed
			if isLocalBoat and speedFrac > 0.35 and tierMult > 0 and wavePitch < -math.rad(1.1) and (tNow - entry.lastWaveSlapAt) > 0.55 then
				entry.lastWaveSlapAt = tNow
				local burstCnt = math.max(1, math.floor((3 + speedFrac * 5) * tierMult))
				if entry.bowSpray then entry.bowSpray:Emit(burstCnt) end
				if perfTier <= 1 then
					if entry.bowSprayPort then entry.bowSprayPort:Emit(burstCnt) end
					if entry.bowSprayStarboard then entry.bowSprayStarboard:Emit(burstCnt) end
				end
			end
			if entry.idleRipple then
				entry.idleRipple.Rate = if tierMult > 0 then math.floor((5 + speedFrac * 7) * math.max(0.8, prof.fxMult * 0.7) * tierMult) else 0
			end
			local isReverseBraking = isLocalBoat and entry.lastThrottle < -0.15 and signedSpeed > 4.0
			if entry.sternChurn then
				local brakeMult = if isReverseBraking then 1.75 else 1.0
				entry.sternChurn.Rate = if tierMult <= 0 then 0
					elseif speedMag > 2.0 then math.floor((9 + speedFrac * 26) * boostFxMult * brakeMult)
					elseif entry.isMotorized then math.max(1, math.floor(2 * tierMult))
					else 0
			end
			if entry.wakeSound and entry.wakeSound.Parent then
				local targetVol = if sfxMuted or speedMag < 2.0 then 0 else (0.04 + speedFrac * 0.20) * prof.wakeMult * (if entry.isBoosting then 1.25 else 1.0)
				entry.wakeSound.Volume += (targetVol - entry.wakeSound.Volume) * math.min(1, safeDt * 6)
				entry.wakeSound.PlaybackSpeed = 0.65 + speedFrac * 0.56 + (if entry.isBoosting then 0.22 else 0)
			end
			if entry.engineSound and entry.engineSound.Parent then
				local throttleEffort = if isLocalBoat then math.abs(entry.lastThrottle) else speedFrac
				if speedMag < 1.8 or throttleEffort < 0.05 then
					local idlePulse = 0.78 + 0.22 * math.sin(tNow * prof.idlePulseHz * math.pi * 2)
					local targetIdle = if sfxMuted then 0 else prof.idleVol * idlePulse
					entry.engineSound.Volume += (targetIdle - entry.engineSound.Volume) * math.min(1, safeDt * 5)
					entry.engineSound.PlaybackSpeed = prof.idlePitch
				else
					local oarPulse = if entry.boatId == "Rowboat" then (0.55 + 0.45 * math.max(0, math.sin(tNow * 6.5))) else 1.0
					local targetEng = if sfxMuted then 0 else (prof.baseVol + speedFrac * prof.volSpan) * oarPulse * (if entry.isBoosting then 1.35 else 1.0)
					entry.engineSound.Volume += (targetEng - entry.engineSound.Volume) * math.min(1, safeDt * 6)
					entry.engineSound.PlaybackSpeed = prof.basePitch + speedFrac * prof.pitchSpan + (if entry.isBoosting then prof.boostPitch else 0)
				end
			end
			if entry.whirlpoolSound and entry.whirlpoolSound.Parent then
				local wpInt = tonumber(model:GetAttribute("WhirlpoolIntensity")) or entry.wpIntensity or 0
				local targetWpVol = if sfxMuted or wpInt < 0.08 then 0 else math.clamp(wpInt * 0.34, 0, 0.34)
				entry.whirlpoolSound.Volume += (targetWpVol - entry.whirlpoolSound.Volume) * math.min(1, safeDt * 5)
				entry.whirlpoolSound.PlaybackSpeed = 0.64 + wpInt * 0.26
			end
		end

		-- Subtle Dynamic Cruise FOV (70 -> 76, or -> 82 while Boosting!); strictly yields during CatchZoomActive!
		if cam and cam:GetAttribute("CatchZoomActive") ~= true then
			if ridingSpeedFrac ~= nil then
				boatFovActive = true
				local maxFov = if localBoostActive then MAX_BOOST_FOV else MAX_BOAT_FOV
				local targetFov = BASE_FOV + ridingSpeedFrac * (maxFov - BASE_FOV) + (if localBoostActive then 2.5 else 0)
				cam.FieldOfView += (targetFov - cam.FieldOfView) * math.min(1, safeDt * 5.5)
			elseif boatFovActive then
				cam.FieldOfView += (BASE_FOV - cam.FieldOfView) * math.min(1, safeDt * 6.0)
				if math.abs(cam.FieldOfView - BASE_FOV) < 0.08 then
					cam.FieldOfView = BASE_FOV
					boatFovActive = false
				end
			end
		end

		-- Sync standing avatar flush to newly-animated HullMotionJoint deck on the exact render frame (zero 1-frame bob lag!)
		stepStandingDeckRider(false)
	end)

	-- 3. Physics-Frame Velocity Match for Standing Boat Riders
	RunService.Heartbeat:Connect(function()
		stepStandingDeckRider(true)
	end)
end

return BoatMotionController
