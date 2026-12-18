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
local Net = require(Shared.Net)
local BoatsConfig = require(Shared.Config.Boats)
local WeatherConfig = require(Shared.Config.Weather)
local ZonesConfig = require(Shared.Config.Zones)
local PerfConfig = require(Shared.Config.PerfConfig)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)

local InputMode = require(script.Parent.Parent.UI.InputMode)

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
	hasEngine: boolean,
	engineId: string?,
	acousticId: string?,
	sloshId: string?,
	idlePitch: number,
	idleVol: number,
	idlePulseHz: number,
	basePitch: number,
	pitchSpan: number,
	boostPitch: number,
	baseVol: number,
	volSpan: number,
	lowPassGain: number?,
	midGain: number?,
	lowGain: number?,
	wakeId: string,
	wakeMult: number,
	fxMult: number,
}

local function isEngineBoat(boatId: string): boolean
	return boatId == "Motorboat" or boatId == "Trawler" or boatId == "SolarYacht"
end

local BOAT_AUDIO_PROFILES: { [string]: BoatAudioProfile } = {
	Rowboat = {
		hasEngine = false,
		engineId = nil,
		acousticId = "rbxassetid://9114848779", -- Hull water lap (zero engine!)
		sloshId = "rbxassetid://9114455247", -- Rhythmic oar dip splash
		idlePitch = 0.88,
		idleVol = 0.025,
		idlePulseHz = 0.8,
		basePitch = 0.94,
		pitchSpan = 0.22,
		boostPitch = 0.0,
		baseVol = 0.04,
		volSpan = 0.09,
		lowPassGain = -6,
		wakeId = "rbxasset://sounds/action_swim.mp3",
		wakeMult = 0.65,
		fxMult = 0.65,
	},
	Motorboat = {
		hasEngine = true,
		engineId = "rbxassetid://9112787518", -- Crisp 4-stroke outboard motor loop
		acousticId = nil,
		sloshId = nil,
		idlePitch = 0.62,
		idleVol = 0.048,
		idlePulseHz = 6.5,
		basePitch = 0.68,
		pitchSpan = 0.74,
		boostPitch = 0.26,
		baseVol = 0.075,
		volSpan = 0.16,
		lowPassGain = -4,
		midGain = 1,
		lowGain = 3,
		wakeId = "rbxasset://sounds/action_swim.mp3",
		wakeMult = 1.0,
		fxMult = 1.05,
	},
	Trawler = {
		hasEngine = true,
		engineId = "rbxassetid://9112750624", -- Heavy 40ft marine diesel rumble
		acousticId = nil,
		sloshId = nil,
		idlePitch = 0.78,
		idleVol = 0.060,
		idlePulseHz = 3.8,
		basePitch = 0.84,
		pitchSpan = 0.40,
		boostPitch = 0.18,
		baseVol = 0.09,
		volSpan = 0.16,
		lowPassGain = -10,
		midGain = 0,
		lowGain = 5,
		wakeId = "rbxassetid://9112750448",
		wakeMult = 1.20,
		fxMult = 1.35,
	},
	SolarYacht = {
		hasEngine = true,
		engineId = "rbxassetid://9117340096", -- Smooth luxury electric/hybrid turbine hum
		acousticId = nil,
		sloshId = nil,
		idlePitch = 1.22,
		idleVol = 0.032,
		idlePulseHz = 1.6,
		basePitch = 1.30,
		pitchSpan = 0.58,
		boostPitch = 0.34,
		baseVol = 0.048,
		volSpan = 0.11,
		lowPassGain = -7,
		midGain = 2,
		lowGain = -2,
		wakeId = "rbxassetid://9112750448",
		wakeMult = 0.95,
		fxMult = 1.40,
	},
	RoyalSchooner = {
		hasEngine = false,
		engineId = nil,
		acousticId = "rbxassetid://9125742262", -- Billowing canvas sail wind (zero engine!)
		sloshId = "rbxassetid://9114848779", -- Timber hull slosh & creak
		idlePitch = 0.86,
		idleVol = 0.022,
		idlePulseHz = 0.65,
		basePitch = 0.92,
		pitchSpan = 0.32,
		boostPitch = 0.22,
		baseVol = 0.055,
		volSpan = 0.16,
		lowPassGain = -5,
		wakeId = "rbxassetid://9112750448", -- Heavy bow wash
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
	acousticSound: Sound?,
	sloshSound: Sound?,
	whirlpoolSound: Sound?,
	audioProfile: BoatAudioProfile,
	isMotorized: boolean,
	driverSeatedPrev: boolean,
	ignitionTimer: number,
	wasBoostingPrev: boolean,
	lastOarDipSign: number,
	anchoredWhileSeatedSec: number,
	lastRecoveryPingAt: number,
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
	wasLocalSeated: boolean,
	boardInputGraceUntil: number,
	-- Visual smoothing state
	visRoll: number,
	visPitch: number,
	visWaveHeave: number?,
	visWavePitch: number?,
	visWaveRoll: number?,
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

-- Standing Deck Rider Stabilizer state (keeps standing players 100% planted on any moving/turning boat!)
local riderBoat: Model? = nil
local riderLastHullCF: CFrame? = nil
local riderHullLocalPos: Vector3? = nil
local riderLastEffVel: Vector3 = Vector3.zero
local riderWasCarried = false
local riderWasWalking = false
local riderRayParams: RaycastParams? = nil

-- Pure testable horizontal rigid-body surface velocity at `worldPos` on a hull (linear + ω × r, 0 when anchored).
function BoatMotionController.computeHullPointVelocity(
	hullPos: Vector3,
	hullLinVel: Vector3,
	hullAngVel: Vector3,
	worldPos: Vector3,
	isAnchored: boolean
): Vector3
	if isAnchored then
		return Vector3.zero
	end
	local r = worldPos - hullPos
	local rotVel = hullAngVel:Cross(r)
	return Vector3.new(hullLinVel.X + rotVel.X, 0, hullLinVel.Z + rotVel.Z)
end

local function isValidDeckSurfacePart(inst: BasePart): boolean
	if not inst.CanCollide then
		return false
	end
	local name = inst.Name
	if name == "HullBase" or inst:IsA("Seat") or inst:IsA("VehicleSeat") then
		return false
	end
	if string.sub(name, 1, 13) == "DeckGuardrail" then
		return false
	end
	return true
end

local function zeroAnchoredBoatConveyor(model: Model, hull: BasePart)
	if not hull.Anchored then
		return
	end
	local lv = hull.AssemblyLinearVelocity
	local av = hull.AssemblyAngularVelocity
	local needsZero = (lv.X * lv.X + lv.Y * lv.Y + lv.Z * lv.Z) > 0.0004
		or (av.X * av.X + av.Y * av.Y + av.Z * av.Z) > 0.0004
	if not needsZero then
		-- Also check primary deck collider in case Roblox retained a conveyor velocity on a welded part
		local deck = model:FindFirstChild("WalkableMainDeckCollider")
		if deck and deck:IsA("BasePart") then
			local dlv = deck.AssemblyLinearVelocity
			if (dlv.X * dlv.X + dlv.Y * dlv.Y + dlv.Z * dlv.Z) > 0.0004 then
				needsZero = true
			end
		end
	end
	if not needsZero then
		return
	end
	hull.AssemblyLinearVelocity = Vector3.zero
	hull.AssemblyAngularVelocity = Vector3.zero
	for _, ch in ipairs(model:GetChildren()) do
		if ch:IsA("BasePart") then
			ch.AssemblyLinearVelocity = Vector3.zero
			ch.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

local function suppressGhostWalkTracks(hum: Humanoid)
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		local n = string.lower(track.Name)
		if string.find(n, "walk", 1, true) ~= nil or string.find(n, "run", 1, true) ~= nil then
			track:Stop(0.08)
		end
	end
end

local TILT_BY_BOAT: { [string]: number } = {
	Rowboat = 1.0,
	Motorboat = 0.78,
	Trawler = 0.65,
	SolarYacht = 0.45,
	RoyalSchooner = 0.34,
}

local function getCharacterFootHeight(hum: Humanoid, hrp: BasePart): number
	if hum.RigType == Enum.HumanoidRigType.R6 then
		return 2.0 + hrp.Size.Y * 0.5
	end
	return hum.HipHeight + hrp.Size.Y * 0.5
end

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
	if ZonesConfig.getLockedIslandAt(pos) ~= nil then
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
	local model = entry.model
	local hull = entry.hull
	-- Always verify critical driving/physics refs haven't gone stale across respawn or StreamingEnabled
	local criticalMissing = (not entry.driverSeat or not entry.driverSeat.Parent)
		or (not entry.linVel or not entry.linVel.Parent)
		or (not entry.alignOri or not entry.alignOri.Parent)
	if entry.refsSettled and not criticalMissing then
		return
	end
	local now = tNow or os.clock()
	if not criticalMissing and now < entry.nextRefScanAt then
		return
	end
	local attrBoatId = model:GetAttribute("BoatId")
	if type(attrBoatId) == "string" and attrBoatId ~= "" then
		entry.boatId = attrBoatId
		local bInfo = BoatsConfig.ById[attrBoatId]
		entry.boostSpec = if bInfo then bInfo.boost else nil
		entry.isMotorized = isEngineBoat(attrBoatId)
		entry.audioProfile = BOAT_AUDIO_PROFILES[attrBoatId] or BOAT_AUDIO_PROFILES.Motorboat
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

-- Reads VehicleSeat input first (PC/Gamepad), with direct PC WASD/Arrow + Mobile Helm ownership!
local function readHelmInput(seat: VehicleSeat?): (number, number, boolean)
	if mobileHelmActive then
		return math.clamp(mobileHelmThrottle, -1, 1), math.clamp(mobileHelmSteer, -1, 1), true
	end

	-- On Touch devices, never leak the camera-relative walking thumbstick into boat steering before mobileHelmActive arms!
	if InputMode.isTouch() then
		return 0, 0, true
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
	local hull = (model.PrimaryPart or model:FindFirstChild("HullBase")) :: BasePart?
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
	local hasEngine = isEngineBoat(boatId)
	local audioProfile = BOAT_AUDIO_PROFILES[boatId] or BOAT_AUDIO_PROFILES.Motorboat
	local sfxGroup = SoundService:FindFirstChild("HarborSfxGroup") :: SoundGroup?

	-- Local speed-scaled boat audio (volume & pitch driven on RenderStepped, routed through HarborSfxGroup!)
	local wakeSound = hull:FindFirstChild("BoatWakeSound") :: Sound?
	if not wakeSound then
		local ws = Instance.new("Sound")
		ws.Name = "BoatWakeSound"
		ws.SoundId = audioProfile.wakeId
		ws.Looped = true
		ws.Volume = 0
		ws.PlaybackSpeed = 0.7
		ws.RollOffMode = Enum.RollOffMode.Linear
		ws.RollOffMinDistance = 12
		ws.RollOffMaxDistance = 75
		if sfxGroup then
			ws.SoundGroup = sfxGroup
		end
		ws.Parent = hull
		pcall(function()
			ws:Play()
		end)
		wakeSound = ws
	end

	-- Engine audio ONLY for motorized Lv.2 / Lv.3 / Lv.4 boats (Lv.1 Rowboat & Lv.5 RoyalSchooner never have an engine!)
	local engineSound: Sound? = nil
	if hasEngine and audioProfile.engineId then
		local es = hull:FindFirstChild("BoatEngineHum") :: Sound?
		if not es then
			local hum = Instance.new("Sound")
			hum.Name = "BoatEngineHum"
			hum.SoundId = audioProfile.engineId
			hum.Looped = true
			hum.Volume = 0
			hum.PlaybackSpeed = audioProfile.idlePitch
			hum.RollOffMode = Enum.RollOffMode.Linear
			hum.RollOffMinDistance = 14
			hum.RollOffMaxDistance = 75
			if sfxGroup then
				hum.SoundGroup = sfxGroup
			end
			if audioProfile.lowPassGain then
				local eq = Instance.new("EqualizerSoundEffect")
				eq.HighGain = audioProfile.lowPassGain
				eq.MidGain = audioProfile.midGain or -2
				eq.LowGain = audioProfile.lowGain or 3
				eq.Parent = hum
			end
			hum.Parent = hull
			pcall(function()
				hum:Play()
			end)
			es = hum
		end
		engineSound = es
	else
		local strayEngine = hull:FindFirstChild("BoatEngineHum")
		if strayEngine then
			strayEngine:Destroy()
		end
	end

	-- Non-engine acoustic audio for Lv.1 Rowboat (hull lap + oar dip) and Lv.5 Pirate Schooner (billowing sails + hull slosh/creak)
	local acousticSound: Sound? = nil
	local sloshSound: Sound? = nil
	if not hasEngine and audioProfile.acousticId then
		local ac = hull:FindFirstChild("BoatAcousticSound") :: Sound?
		if not ac then
			local snd = Instance.new("Sound")
			snd.Name = "BoatAcousticSound"
			snd.SoundId = audioProfile.acousticId
			snd.Looped = true
			snd.Volume = 0
			snd.PlaybackSpeed = audioProfile.idlePitch
			snd.RollOffMode = Enum.RollOffMode.Linear
			snd.RollOffMinDistance = 14
			snd.RollOffMaxDistance = 85
			if sfxGroup then
				snd.SoundGroup = sfxGroup
			end
			if audioProfile.lowPassGain then
				local eq = Instance.new("EqualizerSoundEffect")
				eq.HighGain = audioProfile.lowPassGain
				eq.MidGain = 0
				eq.LowGain = 1
				eq.Parent = snd
			end
			snd.Parent = hull
			pcall(function()
				snd:Play()
			end)
			ac = snd
		end
		acousticSound = ac
	end
	if not hasEngine and audioProfile.sloshId then
		local sl = hull:FindFirstChild("BoatHullSloshSound") :: Sound?
		if not sl then
			local snd = Instance.new("Sound")
			snd.Name = "BoatHullSloshSound"
			snd.SoundId = audioProfile.sloshId
			snd.Looped = (boatId ~= "Rowboat")
			snd.Volume = if boatId == "Rowboat" then 0.24 else 0
			snd.PlaybackSpeed = 0.92
			snd.RollOffMode = Enum.RollOffMode.Linear
			snd.RollOffMinDistance = 12
			snd.RollOffMaxDistance = 75
			if sfxGroup then
				snd.SoundGroup = sfxGroup
			end
			snd.Parent = hull
			if boatId ~= "Rowboat" then
				pcall(function()
					snd:Play()
				end)
			end
			sl = snd
		end
		sloshSound = sl
	end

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
		if sfxGroup then
			wpSnd.SoundGroup = sfxGroup
		end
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
		idleRipple = if ripAtt and idleRipple and idleRipple:IsA("ParticleEmitter") then idleRipple else nil,
		sternChurn = if stAtt and sternChurn and sternChurn:IsA("ParticleEmitter") then sternChurn else nil,
		lastWaveSlapAt = 0,
		lastThrottle = 0,
		wakeSound = wakeSound,
		engineSound = engineSound,
		acousticSound = acousticSound,
		sloshSound = sloshSound,
		whirlpoolSound = whirlpoolSound,
		audioProfile = audioProfile,
		isMotorized = hasEngine,
		driverSeatedPrev = false,
		ignitionTimer = 0,
		wasBoostingPrev = false,
		lastOarDipSign = 0,
		anchoredWhileSeatedSec = 0,
		lastRecoveryPingAt = 0,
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
		wasLocalSeated = false,
		boardInputGraceUntil = 0,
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

	-- Instantly strip any frozen conveyor-belt velocity whenever the hull anchors on the client!
	zeroAnchoredBoatConveyor(model, hull)
	hull:GetPropertyChangedSignal("Anchored"):Connect(function()
		if hull.Anchored and model.Parent then
			zeroAnchoredBoatConveyor(model, hull)
		end
	end)
end

local function untrackBoat(model: Instance)
	if model:IsA("Model") then
		trackedBoats[model] = nil
	end
end

function BoatMotionController.Init()
	local function rescanBoatsFolder()
		local folder = workspace:FindFirstChild("PlayerBoats")
		if not folder then
			return
		end
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Model") and not trackedBoats[child] then
				task.spawn(trackBoat, child)
			end
		end
	end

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

	Net.get("BoatStateSync").OnClientEvent:Connect(function(payload)
		if type(payload) == "table" and payload.seated == true then
			rescanBoatsFolder()
		end
	end)

	local nextRescanAt = 0
	-- 1. Zero-latency Client Helm Physics Loop (runs ONLY for local driver's Manual-mode boat!)
	RunService.Heartbeat:Connect(function(dt)
		local safeDt = math.min(dt, 0.06)
		local hbNow = os.clock()
		if hbNow >= nextRescanAt then
			nextRescanAt = hbNow + 1.0
			rescanBoatsFolder()
		end
		local foundLocalDriverBoat = false
		for model, entry in pairs(trackedBoats) do
			if not model.Parent then
				trackedBoats[model] = nil
				continue
			end
			if not entry.hull or not entry.hull.Parent then
				local newHull = model.PrimaryPart or model:FindFirstChild("HullBase")
				if newHull and newHull:IsA("BasePart") then
					entry.hull = newHull
					entry.refsSettled = false
					entry.nextRefScanAt = 0
				else
					continue
				end
			end
			refreshBoatRefs(entry, hbNow)
			local ownerId = tonumber(model:GetAttribute("OwnerUserId")) or 0
			local mode = tostring(model:GetAttribute("BoatMode") or "Idle")
			if entry.hull.Anchored then
				zeroAnchoredBoatConveyor(model, entry.hull)
			end
			local seat = entry.driverSeat
			local occ = if seat then seat.Occupant else nil
			local lpChar = localPlayer.Character
			local lpHum = if lpChar then lpChar:FindFirstChildOfClass("Humanoid") else nil
			local isSeated = (occ ~= nil and lpChar ~= nil and occ.Parent == lpChar) or (lpHum ~= nil and seat ~= nil and lpHum.SeatPart == seat)
			if ownerId ~= localPlayer.UserId or (mode ~= "Manual" and not isSeated) then
				entry.helmSpeed = 0
				entry.helmTurnRate = 0
				entry.helmYaw = extractYaw(entry.hull.CFrame)
				entry.wasLocalSeated = false
				entry.boardInputGraceUntil = 0
				entry.isBoosting = false
				entry.anchoredWhileSeatedSec = 0
				continue
			end
			if isSeated and not entry.wasLocalSeated then
				-- Freshly boarded helm: hard-sync helmYaw to hull orientation & hold brief 0.18s settle grace!
				entry.wasLocalSeated = true
				entry.helmYaw = extractYaw(entry.hull.CFrame)
				entry.helmSpeed = 0
				entry.helmTurnRate = 0
				entry.isBoosting = false
				entry.boardInputGraceUntil = hbNow + 0.18
			elseif not isSeated then
				entry.wasLocalSeated = false
			end
			if entry.hull.Anchored then
				entry.helmSpeed = 0
				entry.helmTurnRate = 0
				entry.helmYaw = extractYaw(entry.hull.CFrame)
				entry.isBoosting = false
				if isSeated then
					entry.anchoredWhileSeatedSec += safeDt
					if entry.anchoredWhileSeatedSec >= 0.35 and (hbNow - entry.lastRecoveryPingAt) >= 1.5 then
						entry.lastRecoveryPingAt = hbNow
						Net.get("BoardBoat"):FireServer()
					end
					if entry.boostSpec ~= nil then
						foundLocalDriverBoat = true
						localBoostCan = true
						localBoostFuel = entry.boostFuel
						localBoostActive = false
						localBoostLabel = entry.boostSpec.label
					end
				else
					entry.anchoredWhileSeatedSec = 0
				end
				continue
			end
			entry.anchoredWhileSeatedSec = 0

			local throttle, steer, usedTouchFallback = 0, 0, false
			if isSeated and hbNow >= entry.boardInputGraceUntil then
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
							local glideSpd = math.clamp(math.abs(entry.helmSpeed) * 0.85, 4.5, 18.0)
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

			-- Closed-loop yaw reconciliation: prevents open-loop drift if hull lagged or collided during turns
			local actualYaw = extractYaw(entry.hull.CFrame)
			local yawErr = wrapAngle(actualYaw - entry.helmYaw)
			local yawThresh = if math.abs(steer) < 0.05 then math.rad(14) else math.rad(28)
			if math.abs(yawErr) > yawThresh then
				entry.helmYaw = wrapAngle(entry.helmYaw + yawErr * math.min(1, safeDt * 5.0))
			end

			-- Layer Charybdis Whirlpool + Open-Ocean & Messina Strait Wave Drift Current (land-safe!)
			local wpForce = WhirlpoolMath.computeCurrentForce(curPos, entry.boatId, entry.isBoosting, workspace:GetServerTimeNow())
			if wpForce.intensity > 0.01 or wpForce.velocity.Magnitude > 0.05 then
				local driftV = wpForce.velocity
				if driftV.Magnitude > 0.15 then
					local driftProbe = curPos + driftV.Unit * math.clamp(driftV.Magnitude * 0.22, 2.0, 7.0)
					if countBlockedWaterPoints(model, entry.hull, CFrame.new(driftProbe) * CFrame.Angles(0, entry.helmYaw, 0)) > 0 then
						-- Slide along coast axis that remains open water so currents NEVER shove hulls onto islands!
						local driftX = Vector3.new(curPos.X + (if driftV.X >= 0 then 3.0 else -3.0), WATER_Y, curPos.Z)
						local driftZ = Vector3.new(curPos.X, WATER_Y, curPos.Z + (if driftV.Z >= 0 then 3.0 else -3.0))
						local okX = math.abs(driftV.X) > 0.1 and countBlockedWaterPoints(model, entry.hull, CFrame.new(driftX) * CFrame.Angles(0, entry.helmYaw, 0)) == 0
						local okZ = math.abs(driftV.Z) > 0.1 and countBlockedWaterPoints(model, entry.hull, CFrame.new(driftZ) * CFrame.Angles(0, entry.helmYaw, 0)) == 0
						if okX and not okZ then
							driftV = Vector3.new(driftV.X, 0, 0)
						elseif okZ and not okX then
							driftV = Vector3.new(0, 0, driftV.Z)
						else
							driftV = Vector3.zero
						end
					end
				end
				desiredVel += driftV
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
	-- Keeps standing (unseated) avatars 100% planted on ANY boat surface (including moving/turning & friend boats)
	-- with zero slipping backward, zero ghost sliding when stopping/dismounting, and zero ghost-walk moonwalking!
	local function clearRiderState()
		riderBoat = nil
		riderLastHullCF = nil
		riderHullLocalPos = nil
		riderLastEffVel = Vector3.zero
		riderWasCarried = false
		riderWasWalking = false
	end

	local function preStepStandingDeckRider()
		if not riderBoat or not riderBoat.Parent then
			return
		end
		local entry = trackedBoats[riderBoat]
		if not entry or not entry.hull or not entry.hull.Parent then
			return
		end
		local char = localPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hum or not hrp or hum.Health <= 0 or hum.SeatPart ~= nil then
			return
		end
		local state = hum:GetState()
		if state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Climbing then
			return
		end

		local hull = entry.hull
		if hull.Anchored then
			zeroAnchoredBoatConveyor(riderBoat, hull)
		end
		local livePointVel = BoatMotionController.computeHullPointVelocity(
			hull.Position,
			hull.AssemblyLinearVelocity,
			hull.AssemblyAngularVelocity,
			hrp.Position,
			hull.Anchored
		)
		local moveDir = hum.MoveDirection
		local isWalkingNow = moveDir.Magnitude > 0.04

		if livePointVel.Magnitude >= 0.35 then
			local walkVel = if isWalkingNow
				then Vector3.new(moveDir.X, 0, moveDir.Z).Unit * hum.WalkSpeed
				else Vector3.zero
			hrp.AssemblyLinearVelocity = Vector3.new(
				livePointVel.X + walkVel.X,
				hrp.AssemblyLinearVelocity.Y,
				livePointVel.Z + walkVel.Z
			)
			if not isWalkingNow then
				hrp.AssemblyAngularVelocity = Vector3.zero
				suppressGhostWalkTracks(hum)
			end
		elseif riderWasCarried and not isWalkingNow then
			-- Boat just stopped or anchored: strip leftover horizontal carry velocity BEFORE physics step so player never slides!
			hrp.AssemblyLinearVelocity = Vector3.new(0, hrp.AssemblyLinearVelocity.Y, 0)
			hrp.AssemblyAngularVelocity = Vector3.zero
			suppressGhostWalkTracks(hum)
		end
	end

	local function stepStandingDeckRider(dt: number)
		local safeDt = math.clamp(dt, 0.008, 0.05)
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

		-- Seated, climbing, or swimming -> release deck carry immediately!
		local state = hum:GetState()
		if hum.SeatPart ~= nil
			or state == Enum.HumanoidStateType.Swimming
			or state == Enum.HumanoidStateType.Climbing
		then
			clearRiderState()
			return
		end

		-- Jumping on a moving boat: impart live boat horizontal velocity once on takeoff, then release carry cleanly
		if state == Enum.HumanoidStateType.Jumping or hrp.AssemblyLinearVelocity.Y > 4.5 then
			if riderBoat and riderLastEffVel.Magnitude >= 0.6 then
				local vNow = hrp.AssemblyLinearVelocity
				hrp.AssemblyLinearVelocity = Vector3.new(riderLastEffVel.X + vNow.X * 0.35, vNow.Y, riderLastEffVel.Z + vNow.Z * 0.35)
			end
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
		local rayLen = getCharacterFootHeight(hum, hrp) + 2.6
		local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -rayLen, 0), riderRayParams :: RaycastParams)

		local hitModel: Model? = nil
		local hitFloorY: number? = nil
		if hit and hit.Instance:IsA("BasePart") then
			if isValidDeckSurfacePart(hit.Instance) then
				local cur: Instance? = hit.Instance
				while cur and cur ~= boatsFolder do
					if cur:IsA("Model") and trackedBoats[cur] then
						hitModel = cur
						hitFloorY = hit.Position.Y
						break
					end
					cur = cur.Parent
				end
			end
		end

		-- Sticky boat-bounds grace: if ray momentarily misses a deck seam on a moving/turning boat, keep carry locked while inside hull XZ bounds!
		if not hitModel and riderBoat and riderBoat.Parent and trackedBoats[riderBoat] then
			local prevEntry = trackedBoats[riderBoat]
			if prevEntry and prevEntry.hull and prevEntry.hull.Parent then
				local rel = prevEntry.hull.CFrame:PointToObjectSpace(hrp.Position)
				local half = prevEntry.hull.Size * 0.5
				if math.abs(rel.X) <= (half.X + 0.75) and math.abs(rel.Z) <= (half.Z + 0.75) and rel.Y >= 0.5 and rel.Y <= 40 then
					hitModel = riderBoat
				end
			end
		end

		if not hitModel then
			clearRiderState()
			return
		end

		local entry = trackedBoats[hitModel]
		local curHullCF = entry.hull.CFrame

		if riderBoat ~= hitModel or not riderLastHullCF then
			riderBoat = hitModel
			riderLastHullCF = curHullCF
			riderHullLocalPos = curHullCF:PointToObjectSpace(hrp.Position)
			riderLastEffVel = Vector3.zero
			riderWasCarried = false
			riderWasWalking = hum.MoveDirection.Magnitude > 0.04
			return
		end

		local prevHullCF = riderLastHullCF :: CFrame
		local prevYaw = extractYaw(prevHullCF)
		local curYaw = extractYaw(curHullCF)
		local deltaYaw = wrapAngle(curYaw - prevYaw)
		local isWalking = hum.MoveDirection.Magnitude > 0.04

		local hull = entry.hull
		if hull.Anchored then
			zeroAnchoredBoatConveyor(riderBoat, hull)
		end
		local livePointVel = BoatMotionController.computeHullPointVelocity(
			hull.Position,
			hull.AssemblyLinearVelocity,
			hull.AssemblyAngularVelocity,
			hrp.Position,
			hull.Anchored
		)
		local pointSpeed = livePointVel.Magnitude
		local frameDisp = curHullCF.Position - prevHullCF.Position
		local frameHorizSpeed = Vector3.new(frameDisp.X, 0, frameDisp.Z).Magnitude / safeDt
		local effSpeed = if hull.Anchored then 0 else math.max(pointSpeed, frameHorizSpeed)
		local effVel = if hull.Anchored
			then Vector3.zero
			elseif pointSpeed >= 0.35 then livePointVel
			else Vector3.new(frameDisp.X / safeDt, 0, frameDisp.Z / safeDt)
		riderLastEffVel = effVel

		local isBoatMovingOrTurning = (not hull.Anchored) and (effSpeed >= 0.35 or math.abs(deltaYaw) >= 0.0008)

		if not isWalking and riderHullLocalPos then
			-- Transition from walking -> standing still: capture exact stop spot immediately (zero walk-stop overshoot!)
			if riderWasWalking then
				riderHullLocalPos = curHullCF:PointToObjectSpace(hrp.Position)
			end
			if isBoatMovingOrTurning then
				-- IDLE ON MOVING/TURNING BOAT: lock strictly to exact local spot on hull + suppress ghost walk tracks!
				local lockedWorldPos = curHullCF:PointToWorldSpace(riderHullLocalPos)
				local yPos = if hitFloorY then (hitFloorY + getCharacterFootHeight(hum, hrp)) else lockedWorldPos.Y
				hrp.CFrame = CFrame.new(lockedWorldPos.X, yPos, lockedWorldPos.Z) * CFrame.Angles(0, deltaYaw, 0) * hrp.CFrame.Rotation
				hrp.AssemblyLinearVelocity = Vector3.new(effVel.X, 0, effVel.Z)
				hrp.AssemblyAngularVelocity = Vector3.zero
				suppressGhostWalkTracks(hum)
				riderWasCarried = true
			else
				-- BOAT STOPPED / ANCHORED WHILE IDLE: cancel any residual carry velocity immediately so avatar never ghost-slides!
				if riderWasCarried then
					local lockedWorldPos = curHullCF:PointToWorldSpace(riderHullLocalPos)
					local yPos = if hitFloorY then (hitFloorY + getCharacterFootHeight(hum, hrp)) else hrp.Position.Y
					hrp.CFrame = CFrame.new(lockedWorldPos.X, yPos, lockedWorldPos.Z) * hrp.CFrame.Rotation
					hrp.AssemblyLinearVelocity = Vector3.new(0, math.min(0, hrp.AssemblyLinearVelocity.Y), 0)
					hrp.AssemblyAngularVelocity = Vector3.zero
					suppressGhostWalkTracks(hum)
					riderWasCarried = false
				else
					-- Even on a stationary parked boat, damp tiny phantom horizontal slide (<0.05 move input)
					local curV = hrp.AssemblyLinearVelocity
					if (curV.X * curV.X + curV.Z * curV.Z) > 0.25 then
						hrp.AssemblyLinearVelocity = Vector3.new(0, curV.Y, 0)
						hrp.AssemblyAngularVelocity = Vector3.zero
					end
					riderHullLocalPos = curHullCF:PointToObjectSpace(hrp.Position)
				end
			end
		else
			-- WALKING ON FAST-MOVING DECK: integrate walk displacement directly in hull-local frame so fast boats
			-- NEVER drag the avatar backward during physics and snap/boost them forward on Heartbeat!
			if isBoatMovingOrTurning and riderHullLocalPos then
				local moveFlat = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
				local worldWalkStep = if moveFlat.Magnitude > 0.01
					then moveFlat.Unit * (hum.WalkSpeed * safeDt)
					else Vector3.zero
				local localWalkStep = curHullCF:VectorToObjectSpace(worldWalkStep)
				local nextLocal = riderHullLocalPos + Vector3.new(localWalkStep.X, 0, localWalkStep.Z)
				-- Gently blend in any valid local lateral deflection from deck guardrails/stairs without backward drag
				local physLocal = curHullCF:PointToObjectSpace(hrp.Position)
				local half = entry.hull.Size * 0.5
				nextLocal = Vector3.new(
					math.clamp(nextLocal.X, -(half.X + 0.65), half.X + 0.65),
					physLocal.Y,
					math.clamp(nextLocal.Z, -(half.Z + 0.65), half.Z + 0.65)
				)
				local carriedWorld = curHullCF:PointToWorldSpace(nextLocal)
				local yPos = if hitFloorY then (hitFloorY + getCharacterFootHeight(hum, hrp)) else hrp.Position.Y
				if math.abs(deltaYaw) >= 0.002 then
					hrp.CFrame = CFrame.new(carriedWorld.X, yPos, carriedWorld.Z) * CFrame.Angles(0, deltaYaw, 0) * hrp.CFrame.Rotation
				else
					hrp.CFrame = CFrame.new(carriedWorld.X, yPos, carriedWorld.Z) * hrp.CFrame.Rotation
				end
				riderHullLocalPos = nextLocal
				riderWasCarried = true
			else
				riderHullLocalPos = curHullCF:PointToObjectSpace(hrp.Position)
				riderWasCarried = false
			end
		end

		riderWasWalking = isWalking
		riderLastHullCF = curHullCF
	end

	local function resetOnRespawn()
		clearRiderState()
		mobileHelmActive = false
		mobileBoostHeld = false
		for _, entry in pairs(trackedBoats) do
			entry.helmSpeed = 0
			entry.helmTurnRate = 0
			entry.isBoosting = false
			entry.anchoredWhileSeatedSec = 0
			entry.wasLocalSeated = false
			entry.boardInputGraceUntil = 0
			entry.refsSettled = false
			entry.nextRefScanAt = 0
			if entry.hull and entry.hull.Parent then
				entry.helmYaw = extractYaw(entry.hull.CFrame)
			end
		end
		task.defer(rescanBoatsFolder)
	end
	localPlayer.CharacterAdded:Connect(resetOnRespawn)

	-- 2. 60-144 FPS Visual Motion Loop (with 4-tier PerfTier + Frustum + Parked-Boat LOD!)
	local animFrameCounter = 0
	RunService.RenderStepped:Connect(function(dt)
		animFrameCounter += 1
		local safeDt = math.min(dt, 0.05)
		local tNow = os.clock()
		local perfTier = PerfConfig.getTier(localPlayer)
		local perfSpec = PerfConfig.getSpec(perfTier)
		local nearDist = perfSpec.boatNearDist
		local farDist = perfSpec.boatFarDist
		local fxScale = perfSpec.boatFxScale
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local vpSize = if cam then cam.ViewportSize else Vector2.zero
		local sfxMuted = SoundService:GetAttribute("_HarborSfxMuted") == true
		local localChar = localPlayer.Character
		local localHum = if localChar then localChar:FindFirstChildOfClass("Humanoid") else nil
		local localSeatedPart = if localHum then localHum.SeatPart else nil
		local ridingSpeedFrac: number? = nil

		for model, entry in pairs(trackedBoats) do
			if not model.Parent then
				trackedBoats[model] = nil
				continue
			end
			if not entry.hull or not entry.hull.Parent then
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

			-- 3-Point Bow/Stern/Beam World-Space Ocean Wave Buoyancy + Organic Cross-Swell + Calm Harbor Masking!
			local wpMotion = math.max(entry.wpIntensity or 0, tonumber(model:GetAttribute("WhirlpoolIntensity")) or 0)
			local srvNow = workspace:GetServerTimeNow()
			local hullPos = entry.hull.Position
			local hullLook = entry.hull.CFrame.LookVector
			local hullRight = entry.hull.CFrame.RightVector
			local hullSize = entry.hull.Size
			local halfLen = math.max(3.5, hullSize.Z * 0.44)
			local halfWid = math.max(1.8, hullSize.X * 0.42)

			local wCenter = WhirlpoolMath.sampleOceanWave(hullPos, srvNow)
			local wBow, wStern, wPort, wStbd = wCenter, wCenter, wCenter, wCenter
			if isLocalBoat or perfSpec.boatWaveSamples >= 5 then
				wBow = WhirlpoolMath.sampleOceanWave(hullPos + hullLook * halfLen, srvNow)
				wStern = WhirlpoolMath.sampleOceanWave(hullPos - hullLook * halfLen, srvNow)
				wPort = WhirlpoolMath.sampleOceanWave(hullPos - hullRight * halfWid, srvNow)
				wStbd = WhirlpoolMath.sampleOceanWave(hullPos + hullRight * halfWid, srvNow)
			end

			local currentHeave = 1.0 + wpMotion * 1.15
			local baseTiltScale = TILT_BY_BOAT[entry.boatId] or 0.8
			local tiltScale = if entry.boatId == "RoyalSchooner" and speedMag > 2.0 then 0.48 else baseTiltScale
			local calmMask = math.clamp(math.max(wCenter.openSeaMask, wCenter.messinaMask) * wCenter.pierCalmMask, 0.10, 1.0)
			local crossSwell = math.sin(srvNow * 1.45 + hullPos.X * 0.042 - hullPos.Z * 0.036) * 0.14 * calmMask * tiltScale

			local physHeave = ((wBow.height + wStern.height + wCenter.height) / 3) * (0.60 + 0.40 * tiltScale) + crossSwell
			local physPitch = math.clamp(math.atan2(wBow.height - wStern.height, halfLen * 2) * (0.85 + 0.45 * tiltScale), -math.rad(12), math.rad(12))
			local physRoll = math.clamp(math.atan2(wPort.height - wStbd.height, halfWid * 2) * (0.85 + 0.55 * tiltScale), -math.rad(13), math.rad(13))

			local waveDamp = if tiltScale >= 0.7 then 7.2 else 4.4
			local wAlpha = math.min(1, safeDt * waveDamp)
			local curWHeave = (entry.visWaveHeave or physHeave) + (physHeave - (entry.visWaveHeave or physHeave)) * wAlpha
			local curWPitch = (entry.visWavePitch or physPitch) + (physPitch - (entry.visWavePitch or physPitch)) * wAlpha
			local curWRoll = (entry.visWaveRoll or physRoll) + (physRoll - (entry.visWaveRoll or physRoll)) * wAlpha
			entry.visWaveHeave = curWHeave
			entry.visWavePitch = curWPitch
			entry.visWaveRoll = curWRoll

			local harborIdleBob = (math.sin(tNow * 1.85 + entry.phase) * (0.14 + speedFrac * 0.05)) * currentHeave * (0.55 + 0.45 * tiltScale)
			local waveBob = math.clamp(harborIdleBob + curWHeave, -1.85, 2.05)
			local waveRoll = (math.sin(tNow * 1.30 + entry.phase) * math.rad(1.4)) * (1.0 + wpMotion * 1.1) * tiltScale + curWRoll
			local wavePitch = (math.cos(tNow * 1.12 + entry.phase) * math.rad(1.0)) * (1.0 + wpMotion * 1.0) * tiltScale + curWPitch
			local waveSway = math.sin(tNow * 0.92 + entry.phase) * (0.08 * (1 - speedFrac * 0.7)) * tiltScale

			-- Crest-slap bow spray when cutting through open-ocean wave crests at speed
			if speedFrac > 0.25 and wBow.crest01 > 0.62 and (tNow - (entry.lastWaveSlapAt or 0)) > 0.65 then
				entry.lastWaveSlapAt = tNow
				if entry.bowSpray and perfTier < 2 then
					entry.bowSpray:Emit(if perfTier == 1 then 2 else 4)
				end
			end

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

			local driverSeatedNow = entry.driverSeat ~= nil and entry.driverSeat.Occupant ~= nil
			local isActivelyRowing = driverSeatedNow and ((isLocalBoat and math.abs(entry.lastThrottle) > 0.05) or speedMag > 2.4)

			-- Skip detailed rigging math on parked non-local boats!
			if isLocalBoat or not isParked then
				-- Articulated Rowboat Oars: dual stow-to-row mode!
				-- Stays 100% motionless & stowed on benches when idle/unoccupied; swings out & rows ONLY when actively rowing!
				if entry.oarL and entry.oarLBase and entry.oarR and entry.oarRBase then
					local rowL = entry.oarLRow or entry.oarLBase
					local rowR = entry.oarRRow or entry.oarRBase
					if isActivelyRowing then
						entry.oarDeploy = math.min(1, entry.oarDeploy + safeDt * 4.8)
						local dir = if signedSpeed >= -0.5 then 1 else -1
						entry.oarPhase += safeDt * (3.2 + speedFrac * 4.8) * dir
					else
						entry.oarDeploy = math.max(0, entry.oarDeploy - safeDt * 6.0)
						if entry.oarDeploy < 0.015 then
							entry.oarDeploy = 0
						end
					end

					if entry.oarDeploy <= 0 then
						entry.oarL.C0 = entry.oarLBase
						entry.oarR.C0 = entry.oarRBase
					else
						local sweep = math.sin(entry.oarPhase) * math.rad(28) * entry.oarDeploy
						local dip = math.cos(entry.oarPhase) * math.rad(14) * entry.oarDeploy
						local activeL = rowL * CFrame.Angles(0, sweep, dip)
						local activeR = rowR * CFrame.Angles(0, -sweep, -dip)
						entry.oarL.C0 = entry.oarLBase:Lerp(activeL, entry.oarDeploy)
						entry.oarR.C0 = entry.oarRBase:Lerp(activeR, entry.oarDeploy)
					end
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
						local braceYaw = math.clamp(-turnSignal * (if sb.idx == 1 then 0.12 else 0.10), -math.rad(8), math.rad(8))
						local breezeBreath = math.sin(tNow * (1.35 + speedFrac * 1.4) + entry.phase + phaseOff) * math.rad(1.4 + speedFrac * 1.0)
						-- Keep square-sail pitch locked to 0 around deck-level pivot so tall yards/sails never gap off masts when boosting!
						sb.motor.C0 = sb.base * CFrame.Angles(0, math.clamp(braceYaw + breezeBreath, -math.rad(8.5), math.rad(8.5)), 0)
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

			-- Articulated Twin 3D Sculpted Triangular Bow Jibs (damped windward lean & luff so jibs stay locked to forestays when boosting!)
			if entry.jibRig and entry.jibRigBase then
				local turnSignal = if math.abs(entry.helmTurnRate) > 0.04 then entry.helmTurnRate else angVelY
				local jibLuff = math.sin(tNow * (2.2 + speedFrac * 2.2) + entry.phase) * math.rad(1.6 * (1 - speedFrac * 0.4))
				local jibLean = math.rad(1.4 + speedFrac * 2.4) + math.clamp(-turnSignal * 0.08, -math.rad(3.5), math.rad(3.5))
				entry.jibRig.C0 = entry.jibRigBase * CFrame.Angles(0, math.clamp(jibLean + jibLuff, -math.rad(5), math.rad(5)), 0)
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

			-- Articulated Motorboat / Trawler / SolarYacht Propeller spin (still when unoccupied & parked!)
			if entry.propeller and entry.propBase then
				if driverSeatedNow or speedMag >= 1.5 then
					local rpm = 1.5 + speedFrac * 26.0 + (if entry.isBoosting then 16.0 else 0)
					entry.propAngle = (entry.propAngle + safeDt * rpm) % (math.pi * 2)
					entry.propeller.C0 = entry.propBase * CFrame.Angles(entry.propAngle, 0, 0)
				end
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
				local targetVol = if sfxMuted or speedMag < 2.0 then 0 else (0.04 + speedFrac * 0.20) * prof.wakeMult * (if entry.isBoosting then 1.28 else 1.0)
				entry.wakeSound.Volume += (targetVol - entry.wakeSound.Volume) * math.min(1, safeDt * 6)
				entry.wakeSound.PlaybackSpeed = 0.65 + speedFrac * 0.56 + (if entry.isBoosting then 0.22 else 0)
			end
			if driverSeatedNow and not entry.driverSeatedPrev and entry.isMotorized then
				entry.ignitionTimer = 0.65
			end
			entry.driverSeatedPrev = driverSeatedNow
			if entry.ignitionTimer > 0 then
				entry.ignitionTimer = math.max(0, entry.ignitionTimer - safeDt)
			end
			if isLocalBoat and entry.isBoosting and not entry.wasBoostingPrev and not sfxMuted then
				local cue = Instance.new("Sound")
				cue.Name = "BoatBoostCue"
				cue.SoundId = if entry.isMotorized then "rbxassetid://9126194638" else "rbxassetid://9126015484"
				cue.Volume = if entry.isMotorized then 0.14 else 0.18
				cue.PlaybackSpeed = if entry.isMotorized then 1.35 else 1.12
				local sfxGroup = SoundService:FindFirstChild("HarborSfxGroup")
				if sfxGroup and sfxGroup:IsA("SoundGroup") then
					cue.SoundGroup = sfxGroup
				end
				cue.Parent = entry.hull
				pcall(function() cue:Play() end)
				task.delay(1.8, function()
					if cue.Parent then cue:Destroy() end
				end)
			end
			entry.wasBoostingPrev = entry.isBoosting

			if entry.engineSound and entry.engineSound.Parent then
				local throttleEffort = if isLocalBoat then math.abs(entry.lastThrottle) else speedFrac
				if not driverSeatedNow and speedMag < 1.5 then
					-- Unoccupied & parked: engine shut down cleanly!
					entry.engineSound.Volume += (0 - entry.engineSound.Volume) * math.min(1, safeDt * 4)
					entry.engineSound.PlaybackSpeed += (prof.idlePitch * 0.72 - entry.engineSound.PlaybackSpeed) * math.min(1, safeDt * 4)
				elseif entry.ignitionTimer > 0 and speedMag < 2.2 then
					local ignFrac = 1 - (entry.ignitionTimer / 0.65)
					local revSweep = math.sin(ignFrac * math.pi) * 0.20
					entry.engineSound.Volume += (prof.idleVol * 1.45 * (if sfxMuted then 0 else 1) - entry.engineSound.Volume) * math.min(1, safeDt * 10)
					entry.engineSound.PlaybackSpeed = (prof.idlePitch * 0.85) + revSweep
				elseif speedMag < 1.8 or throttleEffort < 0.05 then
					local idlePulse = 0.84 + 0.16 * math.sin(tNow * prof.idlePulseHz * math.pi * 2)
					local targetIdle = if sfxMuted then 0 else prof.idleVol * idlePulse
					entry.engineSound.Volume += (targetIdle - entry.engineSound.Volume) * math.min(1, safeDt * 5)
					entry.engineSound.PlaybackSpeed = prof.idlePitch
				else
					local targetEng = if sfxMuted then 0 else (prof.baseVol + speedFrac * prof.volSpan) * (if entry.isBoosting then 1.35 else 1.0)
					entry.engineSound.Volume += (targetEng - entry.engineSound.Volume) * math.min(1, safeDt * 6)
					entry.engineSound.PlaybackSpeed = prof.basePitch + speedFrac * prof.pitchSpan + (if entry.isBoosting then prof.boostPitch else 0)
				end
			end

			if entry.acousticSound and entry.acousticSound.Parent then
				if speedMag < 1.5 then
					local targetAcIdle = if sfxMuted then 0 else prof.idleVol
					entry.acousticSound.Volume += (targetAcIdle - entry.acousticSound.Volume) * math.min(1, safeDt * 4)
					entry.acousticSound.PlaybackSpeed = prof.idlePitch
				else
					local targetAc = if sfxMuted then 0 else (prof.baseVol + speedFrac * prof.volSpan) * (if entry.isBoosting then 1.40 else 1.0)
					entry.acousticSound.Volume += (targetAc - entry.acousticSound.Volume) * math.min(1, safeDt * 5)
					entry.acousticSound.PlaybackSpeed = prof.basePitch + speedFrac * prof.pitchSpan + (if entry.isBoosting then prof.boostPitch else 0)
				end
			end
			if entry.sloshSound and entry.sloshSound.Parent then
				if entry.boatId == "Rowboat" then
					if isActivelyRowing then
						local dipSin = math.sin(entry.oarPhase)
						local curSign = if dipSin >= 0 then 1 else -1
						if curSign ~= entry.lastOarDipSign and not sfxMuted then
							entry.sloshSound.PlaybackSpeed = 1.10 + speedFrac * 0.28
							entry.sloshSound.Volume = math.clamp(0.14 + speedFrac * 0.12, 0.10, 0.28)
							pcall(function() entry.sloshSound:Play() end)
						end
						entry.lastOarDipSign = curSign
					else
						entry.lastOarDipSign = 0
					end
				else
					local targetSlosh = if sfxMuted then 0 else (0.025 + speedFrac * 0.055)
					entry.sloshSound.Volume += (targetSlosh - entry.sloshSound.Volume) * math.min(1, safeDt * 4)
					entry.sloshSound.PlaybackSpeed = 0.85 + speedFrac * 0.25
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

		-- Standing avatar deck carry runs cleanly once per physics step on Heartbeat (zero double-CFrame / moonwalk conflicts!)
	end)

	-- 3. Two-Phase Physics Carry for Standing Boat Riders (PreSimulation velocity match + PostSimulation hull lock)
	RunService.Stepped:Connect(function()
		preStepStandingDeckRider()
	end)
	RunService.Heartbeat:Connect(function(dt)
		stepStandingDeckRider(dt)
	end)
end

return BoatMotionController
