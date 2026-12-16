--!strict

-- Lightweight MagicaVoxel Living Diorama Controller:
-- 1. Night-Tide Reactive Lanterns ("NightLanternLight" & "NightLantern") smoothly glow warm amber at dusk/night!
-- 2. Rotating Coral Lighthouse Beam ("LighthouseBeamPivot") sweeps across the sea!
-- 3. Wave-Bobbing Ocean Channel Buoys & Harbor Charter Boat ("WaveBobber")!
-- 4. Gently Spinning Fusion Station Fish & Crystal Core ("FusionSpinner")!
-- 5. Slowly Drifting MagicaVoxel Cumulus Clouds ("VoxelCloud")!
-- 6. Dual Counter-Scrolling Animated Ocean Water Waves ("AnimatedWaterTex") & Lapping Harbor Shore Foam ("HarborShoreFoam")!
-- 7. Gliding Coastal Seagulls circling high above the Harbor skyline + Subtle Coastal Wave Soundscape!

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RetentionConfig = require(Shared.Config.Retention)
local WeatherConfig = require(Shared.Config.Weather)
local PerfConfig = require(Shared.Config.PerfConfig)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)
local WorldCycleMath = require(Shared.Util.WorldCycleMath)
local BrickFishBuilder = require(Shared.Util.BrickFishBuilder)
local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local InputMode = require(script.Parent.Parent.UI.InputMode)

local DioramaMotionController = {}

type Mutated3DEntry = {
	model: Model,
	parts: { BasePart },
	mutId: string,
	phase: number,
}
local mutatedFish3D: { [Instance]: Mutated3DEntry } = {}

type BobEntry = {
	model: Model,
	baseCF: CFrame,
	phase: number,
	ampY: number,
	rollAmp: number,
}

type SpinEntry = {
	model: Model,
	baseCF: CFrame,
	phase: number,
	speed: number,
}

type CloudEntry = {
	model: Model,
	baseCF: CFrame,
	speed: number,
	spanX: number,
	offset: number,
}

type WaterTexEntry = {
	tex: Texture,
	host: BasePart?,
	radius: number,
	scrollU: number,
	scrollV: number,
	dayColor: Color3,
}

type ShoreFoamEntry = {
	part: BasePart,
	basePos: Vector3,
	dirZ: number,
	phase: number,
}

type SeagullEntry = {
	model: Model,
	parts: { BasePart },
	beak: BasePart,
	wingL: BasePart,
	wingR: BasePart,
	center: Vector3,
	radiusX: number,
	radiusZ: number,
	speed: number,
	angle: number,
	phase: number,
}

type NocturnalSeabirdEntry = {
	model: Model,
	species: "Shearwater" | "StormPetrel",
	parts: { BasePart },
	beak: BasePart,
	belly: BasePart,
	rump: BasePart,
	eyeL: BasePart,
	eyeR: BasePart,
	tailL: BasePart,
	tailR: BasePart,
	innerL: BasePart,
	innerR: BasePart,
	outerL: BasePart,
	outerR: BasePart,
	glintEmitter: ParticleEmitter?,
	scale: number,
	center: Vector3,
	radiusX: number,
	radiusZ: number,
	speed: number,
	angle: number,
	phase: number,
}

type BoatLightRig = {
	model: Model,
	lights: { { inst: Light, litB: number, flicker: number, mode: string } },
	glows: { { part: BasePart, litCol: Color3, unlitCol: Color3 } },
	beams: { { inst: Instance, isBeam: boolean, litTrans: number } },
	targetOn: boolean,
	blend: number,
	phase: number,
	fastSnap: boolean,
	connAttr: RBXScriptConnection?,
	connDesc: RBXScriptConnection?,
}

type OrbitalRingEntry = {
	model: Model,
	baseCF: CFrame,
	speed: number,
	phase: number,
}

type StallFloatEntry = {
	inst: Instance,
	isModel: boolean,
	baseCF: CFrame,
	phase: number,
	bobAmp: number,
	bobSpeed: number,
	spinSpeed: number,
	pitchAmp: number,
	swayX: number,
}

local bobbers: { [Instance]: BobEntry } = {}
local charterPatrols: { [Instance]: { model: Model, baseCF: CFrame, wake: Trail? } } = {}
local spinners: { [Instance]: SpinEntry } = {}
local clouds: { [Instance]: CloudEntry } = {}
local lighthouseBeams: { [Instance]: { part: BasePart, baseCF: CFrame } } = {}
local waterTextures: { [Instance]: WaterTexEntry } = {}
local shoreFoams: { [Instance]: ShoreFoamEntry } = {}
local orbitalRings: { [Instance]: OrbitalRingEntry } = {}
local stallFloaters: { [Instance]: StallFloatEntry } = {}
local seagulls: { SeagullEntry } = {}
local nocturnalSeabirds: { NocturnalSeabirdEntry } = {}
local boatLightRigs: { [Model]: BoatLightRig } = {}
local nightLanternLights: { [PointLight]: BasePart } = {}
local plotEmitters: { [ParticleEmitter]: BasePart | Attachment } = {}
local waterfallRibbons: { { part: BasePart, baseCF: CFrame, spanLen: number, phase: number } } = {}
local waterfallMists: { { part: BasePart, basePos: Vector3, phase: number } } = {}
local alpineHawks: { { model: Model, idx: number, orbitY: number, radius: number, phase: number } } = {}
local meadowFlutters: { { model: Model, basePos: Vector3, phase: number } } = {}
local nightFlockAlpha = 0
local lastAppliedDayVis = -1
local lastAppliedNightVis = -1

local cachedSky: Sky? = nil
local cachedAtmo: Atmosphere? = nil
local cachedSunRays: SunRaysEffect? = nil
local cachedBloom: BloomEffect? = nil
local cachedClouds: Clouds? = nil
local cachedWeatherDof: DepthOfFieldEffect? = nil
local cachedWeatherCC: ColorCorrectionEffect? = nil
local lastAtmoTick = os.clock()
local currentCamMaxZoom = 28
local spawnZoomFramesLeft = 0

local function getPerfTier(): number
	return PerfConfig.getTier(Players.LocalPlayer)
end

local function ensureLightingRefs()
	if not cachedSky or not cachedSky.Parent then
		cachedSky = Lighting:FindFirstChildOfClass("Sky")
	end
	if not cachedAtmo or not cachedAtmo.Parent then
		cachedAtmo = Lighting:FindFirstChildOfClass("Atmosphere")
	end
	if not cachedSunRays or not cachedSunRays.Parent then
		cachedSunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	end
	if not cachedBloom or not cachedBloom.Parent then
		cachedBloom = Lighting:FindFirstChildOfClass("BloomEffect")
	end
	if not cachedClouds or not cachedClouds.Parent then
		local t = workspace:FindFirstChildOfClass("Terrain")
		cachedClouds = if t then t:FindFirstChildOfClass("Clouds") else nil
	end
	if not cachedWeatherDof or not cachedWeatherDof.Parent then
		local existingDof = Lighting:FindFirstChild("HarborWeatherDOF")
		if existingDof and existingDof:IsA("DepthOfFieldEffect") then
			cachedWeatherDof = existingDof
		else
			local dof = Instance.new("DepthOfFieldEffect")
			dof.Name = "HarborWeatherDOF"
			dof.NearIntensity = 0
			dof.FarIntensity = 0.08
			dof.FocusDistance = 68
			dof.InFocusRadius = 115
			dof.Enabled = false
			dof.Parent = Lighting
			cachedWeatherDof = dof
		end
	end
	if not cachedWeatherCC or not cachedWeatherCC.Parent then
		local existingCC = Lighting:FindFirstChild("HarborWeatherCC")
		if existingCC and existingCC:IsA("ColorCorrectionEffect") then
			cachedWeatherCC = existingCC
		else
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "HarborWeatherCC"
			cc.TintColor = Color3.fromRGB(255, 252, 246)
			cc.Saturation = 0.06
			cc.Contrast = 0.05
			cc.Brightness = 0.01
			cc.Enabled = false
			cc.Parent = Lighting
			cachedWeatherCC = cc
		end
	end
end

local function applyPerfTierVisuals()
	ensureLightingRefs()
	local tier = getPerfTier()
	local spec = PerfConfig.getSpec(tier)
	local isUnderwater = Lighting:GetAttribute("_CameraUnderwater") == true
	local isSheltered = Lighting:GetAttribute("_PlayerSheltered") == true
	Lighting.GlobalShadows = spec.globalShadows
	if cachedSunRays then
		cachedSunRays.Enabled = spec.sunRays
	end
	if cachedBloom then
		cachedBloom.Enabled = spec.bloom
	end
	if cachedClouds then
		cachedClouds.Enabled = spec.clouds
	end
	if cachedWeatherDof then
		cachedWeatherDof.Enabled = spec.dof and (not isUnderwater) and (not isSheltered)
	end
	if cachedWeatherCC then
		cachedWeatherCC.Enabled = spec.colorCorr and (not isUnderwater)
	end
	-- Downgrade reflective Glass waterfalls & stone fountains to lightweight SmoothPlastic on Medium/Low (PerfTier >= 2)!
	local targetWaterMat = if spec.ownGlass then Enum.Material.Glass else Enum.Material.SmoothPlastic
	for _, glassPart in ipairs(CollectionService:GetTagged("IslandWaterGlass")) do
		if glassPart:IsA("BasePart") and glassPart.Material ~= targetWaterMat then
			glassPart.Material = targetWaterMat
		end
	end
end

local NIGHT_WAVE_TINT = Color3.fromRGB(118, 212, 255)
local SUNRISE_WAVE_TINT = Color3.fromRGB(255, 224, 198)
local SUNSET_WAVE_TINT = Color3.fromRGB(255, 224, 186)

local lastClientSkyPhase: WorldCycleMath.SkyPhase? = nil

local function syncWaterTexColors(isNight: boolean, sunsetBlend: number, sunriseBlend: number?)
	local sr = sunriseBlend or 0
	for _, entry in pairs(waterTextures) do
		if entry.tex.Parent then
			if isNight and sr < 0.05 and sunsetBlend < 0.05 then
				entry.tex.Color3 = entry.dayColor:Lerp(NIGHT_WAVE_TINT, 0.55)
			else
				local col = entry.dayColor
				if isNight then
					col = col:Lerp(NIGHT_WAVE_TINT, 0.40)
				end
				if sr > 0.01 then
					col = col:Lerp(SUNRISE_WAVE_TINT, 0.38 * sr)
				end
				if sunsetBlend > 0.01 then
					col = col:Lerp(SUNSET_WAVE_TINT, 0.35 * sunsetBlend)
				end
				entry.tex.Color3 = col
			end
		end
	end
end

-- Drives Lighting.ClockTime, Sunrise/Day/Night Skybox, Atmosphere Fog, High-Graphics DOF/Mood Tint & Clouds smoothly at 60-144 FPS!
local function updateSmoothSkyAndLighting(instantSnap: boolean?)
	local nowT = os.clock()
	local stepDt = math.clamp(nowT - lastAtmoTick, 0.01, 0.5)
	lastAtmoTick = nowT
	local alpha = if instantSnap then 1 else math.min(1, stepDt * 1.8)
	local weatherAlpha = if instantSnap then 1 else (1 - math.exp(-stepDt * 0.45))

	local forceElapsed = workspace:GetAttribute("_DebugForceElapsed")
	local forceNight = workspace:GetAttribute("_DebugForceNightTide")
	local elapsed: number
	if type(forceElapsed) == "number" then
		elapsed = forceElapsed
	elseif forceNight == true then
		elapsed = RetentionConfig.NightTide.dayDurationSeconds + 60
	elseif forceNight == false then
		elapsed = 120
	else
		local epochAttr = workspace:GetAttribute("WorldCycleEpochServerTime")
		if type(epochAttr) ~= "number" then
			return
		end
		elapsed = math.max(0, workspace:GetServerTimeNow() - epochAttr)
	end

	local st = WorldCycleMath.computeCycleState(elapsed)
	local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
	local flash = tonumber(Lighting:GetAttribute("_WeatherLightningFlash")) or 0
	local tier = getPerfTier()
	local isUnderwater = Lighting:GetAttribute("_CameraUnderwater") == true
	local isSheltered = Lighting:GetAttribute("_PlayerSheltered") == true
	local activeMaze = tostring(Lighting:GetAttribute("_ActiveMazeZone") or "")
	local isNight = (workspace:GetAttribute("IsNightTide") == true) or (forceNight == true)

	Lighting.ClockTime = st.clockTime
	local targetAmbient = if wSpec.ambientBlend > 0.01 then st.ambient:Lerp(wSpec.ambientTint, wSpec.ambientBlend) else st.ambient
	local targetOutdoor = if wSpec.ambientBlend > 0.01 then st.outdoorAmbient:Lerp(wSpec.ambientTint, wSpec.ambientBlend * 0.8) else st.outdoorAmbient
	local targetBright = st.brightness * wSpec.brightnessMult
	local targetExposure = st.exposure + wSpec.exposureDelta
	if activeMaze == "Volcano" then
		targetAmbient = targetAmbient:Lerp(Color3.fromRGB(156, 84, 54), 0.78)
		targetOutdoor = targetOutdoor:Lerp(Color3.fromRGB(128, 66, 44), 0.78)
		targetBright = math.min(targetBright, 1.45)
		targetExposure = math.min(targetExposure, -0.05)
	elseif activeMaze == "Mountain" then
		targetAmbient = targetAmbient:Lerp(Color3.fromRGB(78, 108, 132), 0.68)
		targetOutdoor = targetOutdoor:Lerp(Color3.fromRGB(84, 118, 142), 0.68)
		targetBright = math.min(targetBright, 1.55)
	end
	-- Compensate for disabled GlobalShadows on Low Graphics (PerfTier == 2) so sunlit surfaces stay rich, never bleached!
	if tier >= 2 and activeMaze == "" then
		targetBright *= 0.68
		targetExposure -= 0.24
		targetAmbient = targetAmbient:Lerp(Color3.fromRGB(48, 52, 60), 0.22)
		targetOutdoor = targetOutdoor:Lerp(Color3.fromRGB(64, 72, 82), 0.24)
	end
	Lighting.Ambient = Lighting.Ambient:Lerp(targetAmbient, weatherAlpha)
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(targetOutdoor, weatherAlpha)
	Lighting.Brightness = Lighting.Brightness + (targetBright - Lighting.Brightness) * weatherAlpha + flash * 1.4
	Lighting.ExposureCompensation = Lighting.ExposureCompensation + (targetExposure - Lighting.ExposureCompensation) * weatherAlpha + flash

	ensureLightingRefs()
	local sky = cachedSky
	if not sky then
		sky = Instance.new("Sky")
		sky.Name = "HarborSky"
		sky.Parent = Lighting
		cachedSky = sky
	end
	if lastClientSkyPhase ~= st.skyPhase then
		lastClientSkyPhase = st.skyPhase
		local pack = WorldCycleMath.SKY_PACKS[st.skyPhase] or WorldCycleMath.SKY_PACKS.Day
		sky.SkyboxBk = pack.Bk
		sky.SkyboxDn = pack.Dn
		sky.SkyboxFt = pack.Ft
		sky.SkyboxLf = pack.Lf
		sky.SkyboxRt = pack.Rt
		sky.SkyboxUp = pack.Up
		sky.SunTextureId = WorldCycleMath.SUN_TEXTURE_ID
		sky.MoonTextureId = WorldCycleMath.MOON_TEXTURE_ID
		sky.CelestialBodiesShown = pack.CelestialBodiesShown
		sky.MoonAngularSize = pack.MoonAngularSize
		sky.StarCount = pack.StarCount
	end
	sky.SunAngularSize = st.sunAngularSize

	local camNow = workspace.CurrentCamera
	local camY = if camNow then camNow.CFrame.Position.Y else 12
	local altFrac = math.clamp((camY - 22) / 90, 0, 1)

	if cachedAtmo and not isUnderwater then
		local targetColor = if wSpec.ambientBlend > 0.01 then st.atmoColor:Lerp(wSpec.ambientTint, wSpec.ambientBlend * 0.65) else st.atmoColor
		local targetDecay = if wSpec.ambientBlend > 0.01 then st.atmoDecay:Lerp(wSpec.cloudTint, wSpec.ambientBlend * 0.55) else st.atmoDecay
		local targetGlare = st.atmoGlare * (1 - wSpec.ambientBlend * 0.85)

		local fogTierMult = if tier >= 2 then 0.75 elseif tier == 1 then 0.90 else 1.0
		local nightDens = if isNight then 0.05 else 0
		local nightHaze = if isNight then 0.6 else 0
		local nightOffset = if isNight then -0.02 else 0

		local targetDensity = math.clamp((wSpec.atmoDensity + nightDens + altFrac * 0.07) * fogTierMult, 0.14, 0.68)
		local targetHaze = math.clamp((wSpec.atmoHaze + nightHaze + altFrac * 1.1) * fogTierMult, 0.8, 7.5)
		local targetOffset = math.clamp(wSpec.atmoOffset + nightOffset, 0.05, 0.35)
		if activeMaze == "Volcano" then
			targetColor = Color3.fromRGB(48, 26, 20)
			targetDecay = Color3.fromRGB(28, 14, 12)
			targetGlare = 0
			targetDensity = 0.58
			targetHaze = 1.6
		elseif activeMaze == "Mountain" then
			targetColor = Color3.fromRGB(32, 46, 62)
			targetDecay = Color3.fromRGB(18, 28, 42)
			targetGlare = 0
			targetDensity = 0.55
			targetHaze = 1.5
		end

		cachedAtmo.Color = cachedAtmo.Color:Lerp(targetColor, weatherAlpha)
		cachedAtmo.Decay = cachedAtmo.Decay:Lerp(targetDecay, weatherAlpha)
		cachedAtmo.Glare = cachedAtmo.Glare + (targetGlare - cachedAtmo.Glare) * weatherAlpha
		cachedAtmo.Density = cachedAtmo.Density + (targetDensity - cachedAtmo.Density) * weatherAlpha
		cachedAtmo.Haze = cachedAtmo.Haze + (targetHaze - cachedAtmo.Haze) * weatherAlpha
		cachedAtmo.Offset = cachedAtmo.Offset + (targetOffset - cachedAtmo.Offset) * weatherAlpha
	end

	if cachedWeatherDof then
		local wantDof = (tier == 0) and (not isUnderwater) and (not isSheltered)
		cachedWeatherDof.Enabled = wantDof
		if wantDof then
			local targetFar = wSpec.dofFarIntensity
			local targetFocus = math.max(24, wSpec.dofFocusDistance - altFrac * 10)
			local targetRadius = math.max(36, wSpec.dofInFocusRadius - altFrac * 14)
			cachedWeatherDof.NearIntensity = 0
			cachedWeatherDof.FarIntensity = cachedWeatherDof.FarIntensity + (targetFar - cachedWeatherDof.FarIntensity) * weatherAlpha
			cachedWeatherDof.FocusDistance = cachedWeatherDof.FocusDistance + (targetFocus - cachedWeatherDof.FocusDistance) * weatherAlpha
			cachedWeatherDof.InFocusRadius = cachedWeatherDof.InFocusRadius + (targetRadius - cachedWeatherDof.InFocusRadius) * weatherAlpha
		end
	end

	if cachedWeatherCC then
		local wantCC = (tier == 0) and (not isUnderwater)
		cachedWeatherCC.Enabled = wantCC
		if wantCC then
			cachedWeatherCC.TintColor = cachedWeatherCC.TintColor:Lerp(wSpec.ccTint, weatherAlpha)
			cachedWeatherCC.Saturation = cachedWeatherCC.Saturation + (wSpec.ccSaturation - cachedWeatherCC.Saturation) * weatherAlpha
			cachedWeatherCC.Contrast = cachedWeatherCC.Contrast + (wSpec.ccContrast - cachedWeatherCC.Contrast) * weatherAlpha
			cachedWeatherCC.Brightness = cachedWeatherCC.Brightness + (wSpec.ccBrightness - cachedWeatherCC.Brightness) * weatherAlpha
		end
	end

	if cachedSunRays then
		cachedSunRays.Enabled = (tier == 0)
		local targetRays = st.sunRaysIntensity * (1 - wSpec.ambientBlend * 0.9)
		cachedSunRays.Intensity = cachedSunRays.Intensity + (targetRays - cachedSunRays.Intensity) * weatherAlpha
	end

	if cachedClouds then
		cachedClouds.Enabled = (tier <= 1)
		local targetCloudCol = if wSpec.cloudTintBlend > 0.01 then st.cloudColor:Lerp(wSpec.cloudTint, wSpec.cloudTintBlend) else st.cloudColor
		cachedClouds.Color = cachedClouds.Color:Lerp(targetCloudCol, weatherAlpha)
		cachedClouds.Cover = cachedClouds.Cover + (wSpec.cloudCover - cachedClouds.Cover) * weatherAlpha
		cachedClouds.Density = cachedClouds.Density + (wSpec.cloudDensity - cachedClouds.Density) * weatherAlpha
	end
end

local function registerWaterTex(inst: Instance)
	if not inst:IsA("Texture") or waterTextures[inst] then
		return
	end
	local dc = inst:GetAttribute("DayTexColor")
	local host = if inst.Parent and inst.Parent:IsA("BasePart") then inst.Parent else nil
	local rad = if host then host.Size.Magnitude * 0.5 else 0
	waterTextures[inst] = {
		tex = inst,
		host = host,
		radius = rad,
		scrollU = tonumber(inst:GetAttribute("ScrollU")) or 2.0,
		scrollV = tonumber(inst:GetAttribute("ScrollV")) or 1.2,
		dayColor = if typeof(dc) == "Color3" then dc else inst.Color3,
	}
end

local function registerShoreFoam(inst: Instance)
	if not inst:IsA("BasePart") or shoreFoams[inst] then
		return
	end
	shoreFoams[inst] = {
		part = inst,
		basePos = inst.Position,
		dirZ = tonumber(inst:GetAttribute("LapDirZ")) or 1,
		phase = tonumber(inst:GetAttribute("LapPhase")) or 0,
	}
end

local function spawnCoastalSeagulls()
	local existing = workspace:FindFirstChild("ClientHarborSeagulls")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientHarborSeagulls"
	folder.Parent = workspace

	local routes = {
		{ center = Vector3.new(-160, 44, -20), rx = 140, rz = 72, speed = 0.24, angle = 0.2 },
		{ center = Vector3.new(-40,  52,  10), rx = 165, rz = 88, speed = -0.21, angle = 1.8 },
		{ center = Vector3.new(-260, 48, -30), rx = 120, rz = 65, speed = 0.26, angle = 3.5 },
		{ center = Vector3.new(60,   42, -15), rx = 105, rz = 68, speed = -0.25, angle = 4.9 },
		{ center = Vector3.new(-120, 58,  25), rx = 190, rz = 95, speed = 0.19, angle = 2.6 },
	}

	local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	table.clear(seagulls)
	for i, rt in ipairs(routes) do
		local m = Instance.new("Model")
		m.Name = "CoastalSeagull_" .. tostring(i)
		local body = makePart("Body", Vector3.new(0.85, 0.55, 2.2), Color3.fromRGB(246, 248, 252), m)
		local beak = makePart("Beak", Vector3.new(0.32, 0.24, 0.65), Color3.fromRGB(246, 172, 46), m)
		local wingL = makePart("WingL", Vector3.new(2.2, 0.16, 0.85), Color3.fromRGB(224, 232, 242), m)
		local wingR = makePart("WingR", Vector3.new(2.2, 0.16, 0.85), Color3.fromRGB(224, 232, 242), m)
		beak.CFrame = body.CFrame * CFrame.new(0, -0.04, -1.35)
		m.PrimaryPart = body
		m.Parent = folder
		table.insert(seagulls, {
			model = m,
			parts = { body, beak, wingL, wingR },
			beak = beak,
			wingL = wingL,
			wingR = wingR,
			center = rt.center,
			radiusX = rt.rx,
			radiusZ = rt.rz,
			speed = rt.speed,
			angle = rt.angle,
			phase = i * 1.4,
		})
	end
end

-- Spawns the Night Tide Nocturnal Seabird flock (4 Sooty Shearwaters + 2 nimble wave-skimming Storm-Petrels)
-- replacing daytime white seagulls whenever IsNightTide == true!
local function spawnNocturnalSeabirds()
	local existing = workspace:FindFirstChild("ClientNocturnalSeabirds")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientNocturnalSeabirds"
	folder.Parent = workspace

	local routes: { { species: "Shearwater" | "StormPetrel", center: Vector3, rx: number, rz: number, speed: number, angle: number, scale: number } } = {
		-- 4 Soaring Sooty Shearwaters (high & mid harbor/sea sky arcs)
		{ species = "Shearwater",  center = Vector3.new(-155, 44, -25), rx = 150, rz = 78, speed =  0.27, angle = 0.4, scale = 1.12 },
		{ species = "Shearwater",  center = Vector3.new(-35,  50,   5), rx = 172, rz = 90, speed = -0.24, angle = 2.1, scale = 1.08 },
		{ species = "Shearwater",  center = Vector3.new(-250, 42, -35), rx = 132, rz = 70, speed =  0.29, angle = 3.8, scale = 1.04 },
		{ species = "Shearwater",  center = Vector3.new(55,   38, -20), rx = 115, rz = 72, speed = -0.26, angle = 5.2, scale = 1.06 },
		-- 2 Nimble Storm-Petrels (low graceful wave-skimming arcs closer to the moonlit harbor water!)
		{ species = "StormPetrel", center = Vector3.new(-145, 22, -78), rx = 118, rz = 46, speed =  0.38, angle = 1.2, scale = 0.84 },
		{ species = "StormPetrel", center = Vector3.new(-45,  24,  76), rx = 128, rz = 48, speed = -0.36, angle = 4.3, scale = 0.84 },
	}

	local function makePart(name: string, size: Vector3, color: Color3, parent: Instance, mat: Enum.Material?): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Transparency = 1 -- starts hidden until Night Tide!
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end

	table.clear(nocturnalSeabirds)
	for i, rt in ipairs(routes) do
		local sc = rt.scale
		local isPetrel = (rt.species == "StormPetrel")
		local backCol = if isPetrel then Color3.fromRGB(24, 30, 46) else Color3.fromRGB(32, 42, 66)
		local wingOuterCol = if isPetrel then Color3.fromRGB(18, 22, 36) else Color3.fromRGB(24, 32, 52)
		local bellyCol = if isPetrel then Color3.fromRGB(188, 206, 228) else Color3.fromRGB(206, 222, 242)
		local rumpCol = if isPetrel then Color3.fromRGB(236, 244, 255) else Color3.fromRGB(162, 184, 212)
		local billCol = Color3.fromRGB(64, 72, 92)
		local eyeCol = Color3.fromRGB(214, 236, 255)

		local m = Instance.new("Model")
		m.Name = "NocturnalSeabird_" .. rt.species .. "_" .. tostring(i)
		m:SetAttribute("Species", rt.species)

		local body = makePart("Body", Vector3.new(0.76, 0.48, 2.35) * sc, backCol, m)
		local belly = makePart("Belly", Vector3.new(0.64, 0.22, 1.85) * sc, bellyCol, m)
		local rump = makePart("RumpPatch", Vector3.new(0.66, 0.24, 0.56) * sc, rumpCol, m)
		local beak = makePart("Beak", Vector3.new(0.24, 0.20, 0.72) * sc, billCol, m)
		local eyeL = makePart("EyeL", Vector3.new(0.10, 0.12, 0.14) * sc, eyeCol, m, Enum.Material.Neon)
		local eyeR = makePart("EyeR", Vector3.new(0.10, 0.12, 0.14) * sc, eyeCol, m, Enum.Material.Neon)
		local tailL = makePart("TailL", Vector3.new(0.28, 0.10, 0.96) * sc, wingOuterCol, m)
		local tailR = makePart("TailR", Vector3.new(0.28, 0.10, 0.96) * sc, wingOuterCol, m)
		local innerL = makePart("InnerWingL", Vector3.new(1.85, 0.14, 0.78) * sc, backCol, m)
		local innerR = makePart("InnerWingR", Vector3.new(1.85, 0.14, 0.78) * sc, backCol, m)
		local outerL = makePart("OuterWingL", Vector3.new(1.65, 0.11, 0.52) * sc, wingOuterCol, m)
		local outerR = makePart("OuterWingR", Vector3.new(1.65, 0.11, 0.52) * sc, wingOuterCol, m)

		-- Subtle moonlit stardust glint flecks trailing gently behind nocturnal seabirds at Night Tide!
		local glint = Instance.new("ParticleEmitter")
		glint.Name = "MoonlitGlint"
		glint.Color = ColorSequence.new(Color3.fromRGB(196, 232, 255), Color3.fromRGB(122, 184, 246))
		glint.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18 * sc), NumberSequenceKeypoint.new(1, 0) })
		glint.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		glint.Lifetime = NumberRange.new(0.55, 0.95)
		glint.Speed = NumberRange.new(0.2, 0.7)
		glint.LightEmission = 0.85
		glint.Rate = 4
		glint.Enabled = false
		glint.Parent = rump

		m.PrimaryPart = body
		m.Parent = folder

		table.insert(nocturnalSeabirds, {
			model = m,
			species = rt.species,
			parts = { body, belly, rump, beak, eyeL, eyeR, tailL, tailR, innerL, innerR, outerL, outerR },
			beak = beak,
			belly = belly,
			rump = rump,
			eyeL = eyeL,
			eyeR = eyeR,
			tailL = tailL,
			tailR = tailR,
			innerL = innerL,
			innerR = innerR,
			outerL = outerL,
			outerR = outerR,
			glintEmitter = glint,
			scale = sc,
			center = rt.center,
			radiusX = rt.rx,
			radiusZ = rt.rz,
			speed = rt.speed,
			angle = rt.angle,
			phase = i * 1.7 + 0.5,
		})
	end
end

-- Replicated Per-Model Boat Light Rig Observer (drives PointLights, SpotLights, Neon/Glass lenses & volumetric beams!)
local function collectBoatLightParts(rig: BoatLightRig)
	table.clear(rig.lights)
	table.clear(rig.glows)
	table.clear(rig.beams)
	local hasSnap = false
	for _, d in ipairs(rig.model:GetDescendants()) do
		if d:IsA("Light") and d:GetAttribute("BoatToggleLight") == true then
			local mode = tostring(d:GetAttribute("IgnitionMode") or "Warm")
			if mode == "Snap" then
				hasSnap = true
			end
			table.insert(rig.lights, {
				inst = d,
				litB = tonumber(d:GetAttribute("LitBrightness")) or 1.2,
				flicker = tonumber(d:GetAttribute("FlickerAmp")) or 0,
				mode = mode,
			})
		elseif d:IsA("Beam") and d:GetAttribute("BoatLightBeam") == true then
			table.insert(rig.beams, {
				inst = d,
				isBeam = true,
				litTrans = tonumber(d:GetAttribute("LitTransparency")) or 0.72,
			})
		elseif d:IsA("BasePart") then
			if d:GetAttribute("BoatToggleGlow") == true then
				local lc = d:GetAttribute("LitColor")
				local uc = d:GetAttribute("UnlitColor")
				table.insert(rig.glows, {
					part = d,
					litCol = if typeof(lc) == "Color3" then lc else d.Color,
					unlitCol = if typeof(uc) == "Color3" then uc else Color3.fromRGB(54, 62, 74),
				})
			elseif d:GetAttribute("BoatLightBeam") == true then
				table.insert(rig.beams, {
					inst = d,
					isBeam = false,
					litTrans = tonumber(d:GetAttribute("LitTransparency")) or 0.87,
				})
			end
		end
	end
	rig.fastSnap = hasSnap
end

local function applyBoatLightVisuals(rig: BoatLightRig, t: number)
	local b = rig.blend
	local litNow = (b > 0.02)
	for _, g in ipairs(rig.glows) do
		if g.part.Parent then
			if rig.targetOn and b > 0.15 then
				if g.part.Material ~= Enum.Material.Neon then
					g.part.Material = Enum.Material.Neon
				end
				g.part.Color = g.unlitCol:Lerp(g.litCol, b)
			else
				if g.part.Material ~= Enum.Material.Glass then
					g.part.Material = Enum.Material.Glass
				end
				g.part.Color = g.unlitCol
			end
		end
	end
	for _, l in ipairs(rig.lights) do
		if l.inst.Parent then
			l.inst.Enabled = litNow
			if litNow then
				l.inst.Brightness = math.max(0, l.litB * b)
			else
				l.inst.Brightness = 0
			end
		end
	end
	for _, bm in ipairs(rig.beams) do
		if bm.inst.Parent then
			if bm.isBeam then
				local beamObj = bm.inst :: Beam
				beamObj.Enabled = litNow
				if litNow then
					local t0 = 1 - (1 - bm.litTrans) * b
					local tMid = math.min(0.97, t0 + (1 - t0) * 0.52)
					beamObj.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, t0),
						NumberSequenceKeypoint.new(0.45, tMid),
						NumberSequenceKeypoint.new(1, 1),
					})
				end
			else
				(bm.inst :: BasePart).Transparency = if litNow then (1 - (1 - bm.litTrans) * b) else 1
			end
		end
	end
end

local function registerBoatLightModel(inst: Instance)
	if not inst:IsA("Model") or boatLightRigs[inst] then
		return
	end
	if inst:GetAttribute("LightsOn") == nil then
		return
	end
	local isOn = inst:GetAttribute("LightsOn") == true
	local rig: BoatLightRig = {
		model = inst,
		lights = {},
		glows = {},
		beams = {},
		targetOn = isOn,
		blend = if isOn then 1 else 0,
		phase = math.random() * math.pi * 2,
		fastSnap = false,
		connAttr = nil,
		connDesc = nil,
	}
	collectBoatLightParts(rig)
	applyBoatLightVisuals(rig, os.clock())

	rig.connAttr = inst:GetAttributeChangedSignal("LightsOn"):Connect(function()
		rig.targetOn = (inst:GetAttribute("LightsOn") == true)
		if rig.fastSnap then
			rig.blend = if rig.targetOn then 1 else 0
		end
		applyBoatLightVisuals(rig, os.clock())
	end)
	-- Catch streamed-in descendants on StreamingEnabled places!
	local rescanQueued = false
	rig.connDesc = inst.DescendantAdded:Connect(function(d)
		if d:GetAttribute("BoatToggleLight") == true or d:GetAttribute("BoatToggleGlow") == true or d:GetAttribute("BoatLightBeam") == true then
			if not rescanQueued then
				rescanQueued = true
				task.defer(function()
					rescanQueued = false
					if inst.Parent and boatLightRigs[inst] == rig then
						collectBoatLightParts(rig)
						applyBoatLightVisuals(rig, os.clock())
					end
				end)
			end
		end
	end)
	boatLightRigs[inst] = rig
end

local function unregisterBoatLightModel(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local rig = boatLightRigs[inst]
	if rig then
		if rig.connAttr then rig.connAttr:Disconnect() end
		if rig.connDesc then rig.connDesc:Disconnect() end
		boatLightRigs[inst] = nil
	end
end

local function setupCoastalSoundscape()
	local old = SoundService:FindFirstChild("HarborCoastalAmbience")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "HarborCoastalAmbience"
	folder.Parent = SoundService

	local hw = Instance.new("Sound")
	hw.Name = "HarborWaveLap"
	hw.SoundId = "rbxasset://sounds/action_swim.mp3"
	hw.Looped = true
	hw.Volume = 0
	hw.PlaybackSpeed = 0.24
	hw.Parent = folder
	pcall(function() hw:Play() end)
	harborWaveSound = hw

	local ds = Instance.new("Sound")
	ds.Name = "DeepSeaSwell"
	ds.SoundId = "rbxasset://sounds/action_swim.mp3"
	ds.Looped = true
	ds.Volume = 0
	ds.PlaybackSpeed = 0.16
	ds.Parent = folder
	pcall(function() ds:Play() end)
	deepSwellSound = ds
end

local lanternsDarkNow = false

local function shouldWindowStayUnlitAtNight(inst: BasePart): boolean
	-- Deterministic ~20% unlit window variation at Night Tide so towns feel naturally lived-in!
	local p = inst.Position
	local h = math.floor(math.abs(p.X * 13 + p.Y * 7 + p.Z * 17)) % 10
	return h == 2 or h == 7
end

local function applyLanternPartState(inst: BasePart, isDark: boolean)
	local litCol = inst:GetAttribute("_LitColor")
	if typeof(litCol) ~= "Color3" then
		litCol = inst:GetAttribute("DayColor")
		if typeof(litCol) ~= "Color3" then
			litCol = inst.Color
		end
		inst:SetAttribute("_LitColor", litCol)
	end
	local nm = inst.Name:lower()
	local isWindow = nm:find("win") ~= nil or nm:find("glass") ~= nil or nm:find("skylight") ~= nil
	if isDark then
		if isWindow and shouldWindowStayUnlitAtNight(inst) then
			inst.Material = Enum.Material.SmoothPlastic
			inst.Color = Color3.fromRGB(64, 82, 102)
		else
			inst.Material = Enum.Material.Neon
			-- Soft warm golden-amber (never overexposed bright white-yellow!)
			inst.Color = (litCol :: Color3):Lerp(Color3.fromRGB(238, 186, 98), 0.35)
		end
	else
		inst.Material = Enum.Material.SmoothPlastic
		inst.Color = if isWindow then Color3.fromRGB(92, 124, 152) else Color3.fromRGB(124, 134, 146)
	end
end

local function syncLanterns(isNight: boolean)
	lanternsDarkNow = isNight
	for _, tagged in ipairs(CollectionService:GetTagged("NightLanternLight")) do
		if tagged:IsA("PointLight") and tagged.Parent and tagged.Parent:IsA("BasePart") and not nightLanternLights[tagged] then
			if tagged:GetAttribute("NightBrightness") == nil and tagged.Brightness > 0.05 then
				tagged:SetAttribute("NightBrightness", tagged.Brightness)
			end
			nightLanternLights[tagged] = tagged.Parent
		end
	end
	for light, parentPart in pairs(nightLanternLights) do
		if light.Parent and parentPart.Parent then
			local nightB = tonumber(light:GetAttribute("NightBrightness"))
			if not nightB or nightB <= 0 then
				nightB = if light.Brightness > 0.05 then light.Brightness else 0.85
				light:SetAttribute("NightBrightness", nightB)
			end
			if isNight then
				local stagger = ((math.abs(parentPart.Position.X) + math.abs(parentPart.Position.Z)) % 12) * 0.10
				local twInfo = TweenInfo.new(1.5 + stagger, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				TweenService:Create(light, twInfo, { Brightness = nightB }):Play()
			else
				light.Brightness = 0
				light.Enabled = false
			end
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("NightLantern")) do
		if inst:IsA("BasePart") then
			applyLanternPartState(inst, isNight)
		end
	end
	local twBeam = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, entry in pairs(lighthouseBeams) do
		if entry.part.Parent then
			TweenService:Create(entry.part, twBeam, { Transparency = if isNight then 0.58 else 1.0 }):Play()
		end
	end
end

local function registerCharterPatrol(inst: Instance)
	if not inst:IsA("Model") or charterPatrols[inst] then
		return
	end
	local hull = inst.PrimaryPart
	local wake = if hull then hull:FindFirstChild("CharterWakeTrail") else nil
	charterPatrols[inst] = {
		model = inst,
		baseCF = inst:GetPivot(),
		wake = if wake and wake:IsA("Trail") then wake else nil,
	}
end

local function registerBobber(inst: Instance)
	if not inst:IsA("Model") or bobbers[inst] then
		return
	end
	local piv = inst:GetPivot()
	local isBoat = string.find(inst.Name, "Boat", 1, true) ~= nil
	bobbers[inst] = {
		model = inst,
		baseCF = piv,
		phase = (piv.Position.X * 0.13 + piv.Position.Z * 0.09) % (math.pi * 2),
		ampY = if isBoat then 0.26 else 0.38,
		rollAmp = if isBoat then math.rad(2.2) else math.rad(4.8),
	}
end

local function registerSpinner(inst: Instance)
	if not inst:IsA("Model") or spinners[inst] then
		return
	end
	spinners[inst] = {
		model = inst,
		baseCF = inst:GetPivot(),
		phase = math.random() * math.pi * 2,
		speed = 0.85,
	}
end

local function registerCloud(inst: Instance)
	if not inst:IsA("Model") or clouds[inst] then
		return
	end
	local piv = inst:GetPivot()
	clouds[inst] = {
		model = inst,
		baseCF = piv,
		speed = 1.4 + (math.abs(math.floor(piv.Position.Z)) % 4) * 0.35,
		spanX = 680,
		offset = 0,
	}
end

local function registerLighthouseBeam(inst: Instance)
	if not inst:IsA("BasePart") or lighthouseBeams[inst] then
		return
	end
	lighthouseBeams[inst] = {
		part = inst,
		baseCF = inst.CFrame,
	}
end

local function registerOrbitalRing(inst: Instance)
	if not inst:IsA("Model") or orbitalRings[inst] or not inst:IsDescendantOf(workspace) then
		return
	end
	local piv = inst:GetPivot()
	orbitalRings[inst] = {
		model = inst,
		baseCF = piv,
		speed = tonumber(inst:GetAttribute("SpinSpeed")) or 0.65,
		phase = (piv.Position.X * 0.07 + piv.Position.Z * 0.11) % (math.pi * 2),
	}
end

local function registerStallFloater(inst: Instance)
	if stallFloaters[inst] or not inst:IsDescendantOf(workspace) then
		return
	end
	local isModel = inst:IsA("Model")
	if not isModel and not inst:IsA("BasePart") then
		return
	end
	local baseCF = if isModel then (inst :: Model):GetPivot() else (inst :: BasePart).CFrame
	stallFloaters[inst] = {
		inst = inst,
		isModel = isModel,
		baseCF = baseCF,
		phase = (baseCF.Position.X * 0.17 + baseCF.Position.Z * 0.13) % (math.pi * 2),
		bobAmp = tonumber(inst:GetAttribute("BobAmp")) or 0.40,
		bobSpeed = tonumber(inst:GetAttribute("BobSpeed")) or 1.8,
		spinSpeed = tonumber(inst:GetAttribute("SpinSpeed")) or 0,
		pitchAmp = math.rad(tonumber(inst:GetAttribute("PitchAmp")) or 0),
		swayX = tonumber(inst:GetAttribute("SwayX")) or 0,
	}
end

function DioramaMotionController.Init()
	for _, inst in ipairs(CollectionService:GetTagged("WaveBobber")) do registerBobber(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HarborCharterPatrol")) do registerCharterPatrol(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("FusionSpinner")) do registerSpinner(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("VoxelCloud")) do registerCloud(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("LighthouseBeamPivot")) do registerLighthouseBeam(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("AnimatedWaterTex")) do registerWaterTex(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("HarborShoreFoam")) do registerShoreFoam(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("StallOrbitalRing")) do registerOrbitalRing(inst) end
	for _, inst in ipairs(CollectionService:GetTagged("StallFloatBob")) do registerStallFloater(inst) end

	-- Live Animated Mutation Gradients on overhead 3D BillboardGui tags ("MutatedUiGradient") & 3D held fish shimmer ("MutatedFish3D")!
	local function registerMutatedUi(inst: Instance)
		local m1 = inst:GetAttribute("MutationId")
		local m2 = inst:GetAttribute("MutationId2")
		if type(m1) == "string" and m1 ~= "" then
			local list = if type(m2) == "string" and m2 ~= "" then { m1, m2 } else m1
			ChunkyUI.applyMutationGradient(inst, list, { rotation = 14, speed = 1.4 })
		end
	end
	local function registerMutated3D(inst: Instance)
		if not inst:IsA("Model") then
			return
		end
		local mutId = tostring(inst:GetAttribute("MutationId") or "")
		if mutId ~= "Rainbow" and mutId ~= "Glitched" then
			return
		end
		local bodyParts: { BasePart } = {}
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.9 and not string.find(d.Name, "Eye") and not string.find(d.Name, "Pupil") then
				table.insert(bodyParts, d)
			end
		end
		if #bodyParts > 0 then
			mutatedFish3D[inst] = {
				model = inst,
				parts = bodyParts,
				mutId = mutId,
				phase = math.random() * math.pi * 2,
			}
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MutatedUiGradient")) do registerMutatedUi(inst) end
	CollectionService:GetInstanceAddedSignal("MutatedUiGradient"):Connect(registerMutatedUi)
	for _, inst in ipairs(CollectionService:GetTagged("MutatedFish3D")) do registerMutated3D(inst) end
	CollectionService:GetInstanceAddedSignal("MutatedFish3D"):Connect(function(inst)
		task.defer(registerMutated3D, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("MutatedFish3D"):Connect(function(inst) mutatedFish3D[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("WaveBobber"):Connect(registerBobber)
	CollectionService:GetInstanceRemovedSignal("WaveBobber"):Connect(function(inst) bobbers[inst] = nil end)
	CollectionService:GetInstanceAddedSignal("HarborCharterPatrol"):Connect(registerCharterPatrol)
	CollectionService:GetInstanceRemovedSignal("HarborCharterPatrol"):Connect(function(inst) charterPatrols[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("FusionSpinner"):Connect(registerSpinner)
	CollectionService:GetInstanceRemovedSignal("FusionSpinner"):Connect(function(inst) spinners[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("VoxelCloud"):Connect(registerCloud)
	CollectionService:GetInstanceRemovedSignal("VoxelCloud"):Connect(function(inst) clouds[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("LighthouseBeamPivot"):Connect(registerLighthouseBeam)
	CollectionService:GetInstanceRemovedSignal("LighthouseBeamPivot"):Connect(function(inst) lighthouseBeams[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("AnimatedWaterTex"):Connect(registerWaterTex)
	CollectionService:GetInstanceRemovedSignal("AnimatedWaterTex"):Connect(function(inst) waterTextures[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("HarborShoreFoam"):Connect(registerShoreFoam)
	CollectionService:GetInstanceRemovedSignal("HarborShoreFoam"):Connect(function(inst) shoreFoams[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("IslandWaterGlass"):Connect(function(inst)
		if inst:IsA("BasePart") then
			local spec = PerfConfig.getSpec(getPerfTier())
			inst.Material = if spec.ownGlass then Enum.Material.Glass else Enum.Material.SmoothPlastic
		end
	end)

	CollectionService:GetInstanceAddedSignal("StallOrbitalRing"):Connect(function(inst)
		task.defer(registerOrbitalRing, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("StallOrbitalRing"):Connect(function(inst) orbitalRings[inst] = nil end)

	CollectionService:GetInstanceAddedSignal("StallFloatBob"):Connect(function(inst)
		task.defer(registerStallFloater, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("StallFloatBob"):Connect(function(inst) stallFloaters[inst] = nil end)

	local function trackNightLight(inst: Instance)
		if inst:IsA("PointLight") and inst.Parent and inst.Parent:IsA("BasePart") then
			if inst:GetAttribute("NightBrightness") == nil and inst.Brightness > 0.05 then
				inst:SetAttribute("NightBrightness", inst.Brightness)
			end
			nightLanternLights[inst] = inst.Parent
		end
	end
	local function registerWorldLanternCandidate(inst: Instance)
		if inst:IsA("BasePart") then
			local n = inst.Name
			if n == "LanternCore" or n == "BoothLantern" or n == "LanternL" or n == "LanternR" or n == "MV_LanternLight" or CollectionService:HasTag(inst, "NightLantern") then
				if not CollectionService:HasTag(inst, "NightLantern") then
					CollectionService:AddTag(inst, "NightLantern")
				end
				applyLanternPartState(inst, lanternsDarkNow)
				local pl = inst:FindFirstChildOfClass("PointLight")
				if pl then
					if not CollectionService:HasTag(pl, "NightLanternLight") then
						CollectionService:AddTag(pl, "NightLanternLight")
					end
					trackNightLight(pl)
					if not lanternsDarkNow then
						pl.Brightness = 0
						pl.Enabled = false
					end
				end
			end
		elseif inst:IsA("PointLight") and inst.Parent and inst.Parent:IsA("BasePart") then
			local pn = inst.Parent.Name
			if CollectionService:HasTag(inst.Parent, "NightLantern") or pn == "MV_LanternLight" or pn == "LanternCore" or pn == "BoothLantern" then
				trackNightLight(inst)
				if not lanternsDarkNow then
					inst.Brightness = 0
					inst.Enabled = false
				end
			end
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("NightLanternLight")) do
		trackNightLight(inst)
	end
	local hookedZones: { [Instance]: boolean } = {}
	local function hookWorldZoneLanterns(zRoot: Instance)
		if hookedZones[zRoot] then return end
		hookedZones[zRoot] = true
		for _, d in ipairs(zRoot:GetDescendants()) do
			registerWorldLanternCandidate(d)
		end
		zRoot.DescendantAdded:Connect(registerWorldLanternCandidate)
	end
	for _, zoneName in ipairs({ "HarborWorld", "CoralBayIsland", "MessinaStraitsZone", "Islands" }) do
		local zRoot = workspace:FindFirstChild(zoneName)
		if zRoot then
			hookWorldZoneLanterns(zRoot)
		end
	end
	workspace.ChildAdded:Connect(function(ch)
		if ch.Name == "HarborWorld" or ch.Name == "CoralBayIsland" or ch.Name == "MessinaStraitsZone" or ch.Name == "Islands" then
			hookWorldZoneLanterns(ch)
		end
	end)
	local function shouldLanternsBeLit(): boolean
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
		local clk = Lighting.ClockTime
		local isDuskOrNight = (workspace:GetAttribute("IsNightTide") == true) or (clk < 6.1) or (clk >= 17.6)
		return isDuskOrNight or wSpec.forceLanternsOn or (wSpec.id == "Rain") or (wSpec.id == "Storm")
	end
	local function syncLanternsNow()
		syncLanterns(shouldLanternsBeLit())
	end
	CollectionService:GetInstanceAddedSignal("NightLanternLight"):Connect(function(inst)
		trackNightLight(inst)
		syncLanternsNow()
	end)
	CollectionService:GetInstanceAddedSignal("NightLantern"):Connect(function(inst)
		if inst:IsA("BasePart") then
			applyLanternPartState(inst, lanternsDarkNow)
		end
	end)
	CollectionService:GetInstanceRemovedSignal("NightLanternLight"):Connect(function(inst)
		if inst:IsA("PointLight") then
			nightLanternLights[inst] = nil
		end
	end)

	-- Monte Peloro Waterfall Flow Ribbons, Mist Puffs & Circling Alpine Hawks (PerfTier-scaled)
	local function regRibbon(inst: Instance)
		if inst:IsA("BasePart") then
			table.insert(waterfallRibbons, {
				part = inst,
				baseCF = inst.CFrame,
				spanLen = tonumber(inst:GetAttribute("SpanLen")) or 24,
				phase = tonumber(inst:GetAttribute("Phase")) or 0,
			})
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("WaterfallFlowRibbon")) do regRibbon(inst) end
	CollectionService:GetInstanceAddedSignal("WaterfallFlowRibbon"):Connect(regRibbon)

	local function regMist(inst: Instance)
		if inst:IsA("BasePart") then
			table.insert(waterfallMists, {
				part = inst,
				basePos = inst.Position,
				phase = tonumber(inst:GetAttribute("Phase")) or 0,
			})
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("WaterfallMistPuff")) do regMist(inst) end
	CollectionService:GetInstanceAddedSignal("WaterfallMistPuff"):Connect(regMist)

	local function regHawk(inst: Instance)
		if inst:IsA("Model") then
			table.insert(alpineHawks, {
				model = inst,
				idx = tonumber(inst:GetAttribute("HawkIndex")) or 1,
				orbitY = tonumber(inst:GetAttribute("OrbitY")) or 382,
				radius = tonumber(inst:GetAttribute("OrbitRadius")) or 90,
				phase = tonumber(inst:GetAttribute("Phase")) or 0,
			})
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("AlpineHawk")) do regHawk(inst) end
	CollectionService:GetInstanceAddedSignal("AlpineHawk"):Connect(regHawk)

	local function regFlutter(inst: Instance)
		if inst:IsA("Model") then
			local bp = inst:GetAttribute("BasePos")
			if typeof(bp) == "Vector3" then
				table.insert(meadowFlutters, {
					model = inst,
					basePos = bp,
					phase = tonumber(inst:GetAttribute("Phase")) or 0,
				})
			end
		end
	end
	for _, inst in ipairs(CollectionService:GetTagged("MeadowFlutter")) do regFlutter(inst) end
	CollectionService:GetInstanceAddedSignal("MeadowFlutter"):Connect(regFlutter)

	local function isAquariumEmitter(em: ParticleEmitter): boolean
		local p = em.Parent
		while p and p ~= workspace do
			if string.sub(p.Name, 1, 12) == "AquariumTank" or em.Name == "TierGlowGradient" or em.Name == "TierBokehStardust" then
				return true
			end
			p = p.Parent
		end
		return false
	end
	local function trackPlotEmitter(inst: Instance)
		if inst:IsA("ParticleEmitter") and not isAquariumEmitter(inst) then
			local p = inst.Parent
			if p and (p:IsA("BasePart") or p:IsA("Attachment")) then
				plotEmitters[inst] = p
			end
		end
	end
	local function hookPlotVfxFolder(folder: Instance)
		for _, d in ipairs(folder:GetDescendants()) do
			trackPlotEmitter(d)
		end
		folder.DescendantAdded:Connect(trackPlotEmitter)
		folder.DescendantRemoving:Connect(function(d)
			if d:IsA("ParticleEmitter") then
				plotEmitters[d] = nil
			end
		end)
	end
	local existingPlotVfx = workspace:FindFirstChild("ClientPlotVisuals")
	if existingPlotVfx then
		hookPlotVfxFolder(existingPlotVfx)
	else
		workspace.ChildAdded:Connect(function(ch)
			if ch.Name == "ClientPlotVisuals" then
				hookPlotVfxFolder(ch)
			end
		end)
	end

	local function refreshAtmosphereVisuals()
		local isNight = workspace:GetAttribute("IsNightTide") == true
		local sunsetBlend = tonumber(workspace:GetAttribute("SunsetBlend")) or 0
		local sunriseBlend = tonumber(workspace:GetAttribute("SunriseBlend")) or 0
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
		syncLanterns(shouldLanternsBeLit())
		syncWaterTexColors(isNight, sunsetBlend, sunriseBlend)
	end
	updateSmoothSkyAndLighting(true)
	refreshAtmosphereVisuals()
	task.spawn(function()
		while true do
			task.wait(2.0)
			local wantLit = shouldLanternsBeLit()
			if wantLit ~= lanternsDarkNow then
				syncLanterns(wantLit)
			end
		end
	end)
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(refreshAtmosphereVisuals)
	workspace:GetAttributeChangedSignal("WeatherId"):Connect(refreshAtmosphereVisuals)
	workspace:GetAttributeChangedSignal("SunsetBlend"):Connect(refreshAtmosphereVisuals)
	workspace:GetAttributeChangedSignal("SunriseBlend"):Connect(refreshAtmosphereVisuals)
	Lighting:GetAttributeChangedSignal("_CameraUnderwater"):Connect(function()
		applyPerfTierVisuals()
		if Lighting:GetAttribute("_CameraUnderwater") ~= true then
			updateSmoothSkyAndLighting(true)
		end
	end)
	Lighting:GetAttributeChangedSignal("_PlayerSheltered"):Connect(function()
		applyPerfTierVisuals()
		updateSmoothSkyAndLighting(false)
	end)

	spawnCoastalSeagulls()
	spawnNocturnalSeabirds()
	nightFlockAlpha = if workspace:GetAttribute("IsNightTide") == true then 1 else 0

	-- Observe all player boats (and any standalone boat preview with LightsOn) for live replicated light rendering!
	local function hookBoatsFolder(folder: Instance)
		for _, ch in ipairs(folder:GetChildren()) do
			registerBoatLightModel(ch)
		end
		folder.ChildAdded:Connect(registerBoatLightModel)
		folder.ChildRemoved:Connect(unregisterBoatLightModel)
	end
	local pBoats = workspace:FindFirstChild("PlayerBoats")
	if pBoats then
		hookBoatsFolder(pBoats)
	end
	workspace.ChildAdded:Connect(function(ch)
		if ch.Name == "PlayerBoats" then
			hookBoatsFolder(ch)
		elseif ch:IsA("Model") and ch:GetAttribute("LightsOn") ~= nil then
			registerBoatLightModel(ch)
		end
	end)
	workspace.ChildRemoved:Connect(unregisterBoatLightModel)

	-- Smooth Sun/Moon sky interpolation (throttled for ShadowMap!), distance-culled water fallback + coastal wave ambience
	local lpLocal = Players.LocalPlayer
	local function onPerfTierChanged()
		applyPerfTierVisuals()
		refreshAtmosphereVisuals()
		updateSmoothSkyAndLighting(true)
	end
	onPerfTierChanged()
	if lpLocal then
		lpLocal:GetAttributeChangedSignal("PerfTier"):Connect(onPerfTierChanged)
		lpLocal:GetAttributeChangedSignal("LowVfxMode"):Connect(onPerfTierChanged)
		lpLocal.CameraMinZoomDistance = 0.5
		lpLocal.CameraMaxZoomDistance = 28
		spawnZoomFramesLeft = 3
	end

	local inFirstPersonView = false
	local function applyFirstPersonHeadVisibility(hide: boolean)
		if not lpLocal then
			return
		end
		local char = lpLocal.Character
		local head = if char then char:FindFirstChild("Head") else nil
		if not head then
			return
		end
		for _, desc in ipairs(head:GetDescendants()) do
			if desc:IsA("BillboardGui") and desc.Name == "HarborPlayerTitle" then
				desc.Enabled = not hide
			elseif desc:IsA("ParticleEmitter") and (desc.Name == "TitleAuraWisps" or desc.Name == "TitleSparkles") then
				desc.Enabled = not hide
				if hide then
					desc:Clear()
				end
			elseif desc:IsA("Beam") and (desc.Name == "TitleShimmerRibbon" or desc.Name == "TitleShimmerRibbonB") then
				desc.Enabled = not hide
			end
		end
		local holster = char:FindFirstChild("BackHolsteredRod")
		if holster and holster:IsA("Model") then
			local shouldShow = (holster:GetAttribute("ShouldShow") ~= false) and (not hide)
			for _, hd in ipairs(holster:GetDescendants()) do
				if hd:IsA("BasePart") then
					if hd.Name == "Handle" then
						hd.Transparency = 1
					else
						local baseT = hd:GetAttribute("_BaseTrans")
						hd.Transparency = if shouldShow then (if type(baseT) == "number" then baseT else 0) else 1
					end
				elseif hd:IsA("ParticleEmitter") or hd:IsA("Beam") or hd:IsA("Trail") or hd:IsA("PointLight") then
					hd.Enabled = shouldShow
				end
			end
		end
	end
	if lpLocal then
		local function bindHeadFirstPerson(char: Model)
			local head = char:WaitForChild("Head", 6)
			if not head then
				return
			end
			applyFirstPersonHeadVisibility(inFirstPersonView)
			head.DescendantAdded:Connect(function(desc)
				if not inFirstPersonView then
					return
				end
				if desc:IsA("BillboardGui") and desc.Name == "HarborPlayerTitle" then
					desc.Enabled = false
				elseif desc:IsA("ParticleEmitter") and (desc.Name == "TitleAuraWisps" or desc.Name == "TitleSparkles") then
					desc.Enabled = false
					desc:Clear()
				elseif desc:IsA("Beam") and (desc.Name == "TitleShimmerRibbon" or desc.Name == "TitleShimmerRibbonB") then
					desc.Enabled = false
				end
			end)
		end
		if lpLocal.Character then
			spawnZoomFramesLeft = 3
			task.spawn(bindHeadFirstPerson, lpLocal.Character)
		end
		lpLocal.CharacterAdded:Connect(function(char)
			spawnZoomFramesLeft = 3
			bindHeadFirstPerson(char)
		end)
	end

	local function resolveTargetMaxZoom(): number
		if not lpLocal then
			return 28
		end
		-- Maze zoom cap takes top priority (single authority so RenderStepped never fights MazeController)
		if tostring(Lighting:GetAttribute("_ActiveMazeZone") or "") ~= "" then
			return 14
		end
		local char = lpLocal.Character
		if not char then
			return 28
		end
		local onBoat = (char:GetAttribute("OnBoat") == true) or (char:GetAttribute("DrivingBoat") == true)
		if not onBoat then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if not (hum and hum.SeatPart) then
				return 28
			end
		end
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local boatsF = workspace:FindFirstChild("PlayerBoats")
		if hrp and boatsF then
			for _, b in ipairs(boatsF:GetChildren()) do
				if b:IsA("Model") then
					local hull = (b.PrimaryPart or b:FindFirstChild("HullBase")) :: BasePart?
					if hull then
						local rel = hull.CFrame:PointToObjectSpace(hrp.Position)
						local half = hull.Size * 0.5
						if math.abs(rel.X) <= (half.X + 4) and math.abs(rel.Z) <= (half.Z + 4) then
							if hull.Size.Z >= 80 or string.find(string.lower(tostring(b:GetAttribute("BoatId") or "")), "schooner", 1, true) ~= nil then
								return 86
							end
							return 62
						end
					end
				end
			end
		end
		return 62
	end

	local skyAccum = 0
	local texFrame = 0
	RunService.RenderStepped:Connect(function(dt)
		texFrame += 1
		local tier = getPerfTier()
		local spec = PerfConfig.getSpec(tier)
		local skyInterval = spec.skyInterval
		skyAccum += dt
		if skyAccum >= skyInterval then
			skyAccum = 0
			updateSmoothSkyAndLighting(false)
		end

		if lpLocal then
			if spawnZoomFramesLeft > 0 then
				spawnZoomFramesLeft -= 1
				local spawnDist = if InputMode.isTouch() then 9.0 else 9.5
				currentCamMaxZoom = spawnDist
				lpLocal.CameraMaxZoomDistance = spawnDist
			else
				local targetZoom = resolveTargetMaxZoom()
				if math.abs(currentCamMaxZoom - targetZoom) > 0.05 then
					currentCamMaxZoom += (targetZoom - currentCamMaxZoom) * math.min(1, dt * 5)
					lpLocal.CameraMaxZoomDistance = currentCamMaxZoom
				elseif lpLocal.CameraMaxZoomDistance ~= targetZoom then
					currentCamMaxZoom = targetZoom
					lpLocal.CameraMaxZoomDistance = targetZoom
				end
			end
			if lpLocal.CameraMinZoomDistance ~= 0.5 then
				lpLocal.CameraMinZoomDistance = 0.5
			end
		end

		local camFp = workspace.CurrentCamera
		if camFp then
			local focusDist = (camFp.CFrame.Position - camFp.Focus.Position).Magnitude
			local lpCharFp = if lpLocal then lpLocal.Character else nil
			local lpHeadFp = if lpCharFp then lpCharFp:FindFirstChild("Head") :: BasePart? else nil
			local headDist = if lpHeadFp then (camFp.CFrame.Position - lpHeadFp.Position).Magnitude else 99
			local fpNow = (focusDist < 1.25) or (headDist < 1.55)
			if fpNow ~= inFirstPersonView then
				inFirstPersonView = fpNow
				Lighting:SetAttribute("_FirstPersonView", inFirstPersonView)
				applyFirstPersonHeadVisibility(inFirstPersonView)
			end
		end

		local safeDt = math.min(dt, 0.05)
		local texStep = spec.waterScrollDiv
		if next(waterTextures) ~= nil and (texFrame % texStep == 0) then
			local cam = workspace.CurrentCamera
			local camPos = if cam then cam.CFrame.Position else nil
			local maxTexDist = spec.waterScrollDist
			local wIdTex = tostring(workspace:GetAttribute("WeatherId") or "Clear")
			local texWeatherMult = if wIdTex == "Storm" then 1.65 elseif wIdTex == "Rain" then 1.30 elseif wIdTex == "Windy" then 1.20 else 0.60
			local swayT = os.clock()
			local stepDt = safeDt * texStep * texWeatherMult
			for inst, wt in pairs(waterTextures) do
				if wt.tex.Parent then
					if not camPos or not wt.host or ((camPos - wt.host.Position).Magnitude - wt.radius) <= maxTexDist then
						local tileU = math.max(1, wt.tex.StudsPerTileU)
						local tileV = math.max(1, wt.tex.StudsPerTileV)
						local gustU = 1.0 + 0.16 * math.sin(swayT * 0.37)
						local gustV = 1.0 + 0.16 * math.cos(swayT * 0.29)
						wt.tex.OffsetStudsU = (wt.tex.OffsetStudsU + wt.scrollU * gustU * stepDt) % tileU
						wt.tex.OffsetStudsV = (wt.tex.OffsetStudsV + wt.scrollV * gustV * stepDt) % tileV
					end
				else
					waterTextures[inst] = nil
				end
			end
		end
	end)

	local lodAccum = 0
	local mutAccum = 0
	local hbFrame = 0
	local smoothCrestDensity = 0
	local smoothWaveHMult = 0.68
	local smoothShoreFoamMult = 1.0
	local smoothCloudSpeedMult = 1.0
	local harborCenter = Vector3.new(-134, 4, 0)
	local cachedWaveSets: { { sw: BasePart, sh: BasePart, fm: BasePart } } = {}
	local wavesParked = true
	local coralParked = true
	RunService.Heartbeat:Connect(function(dt)
		hbFrame += 1
		local t = os.clock()
		local lp = Players.LocalPlayer
		local perfTier = getPerfTier()
		local perfSpec = PerfConfig.getSpec(perfTier)
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local harborDist = if camPos then (camPos - harborCenter).Magnitude else 0
		local animHarbor = harborDist <= perfSpec.dioramaAnimDist
		local animStep = if perfTier >= 3 then 6 elseif perfTier == 2 then 5 elseif perfTier == 1 then 3 else 2
		local runAnimNow = (hbFrame % animStep == 0)

		local wIdCur = tostring(workspace:GetAttribute("WeatherId") or "Clear")
		local wSpecCur = WeatherConfig.getSpec(wIdCur)
		local tgtHMult, _, _ = WhirlpoolMath.getWeatherWaveScale(wIdCur)
		local tgtCrest = WhirlpoolMath.getWeatherCrestDensity(wIdCur)
		local wLerp = 1 - math.exp(-dt * 0.45)
		smoothWaveHMult += (tgtHMult - smoothWaveHMult) * wLerp
		smoothCrestDensity += (tgtCrest - smoothCrestDensity) * wLerp
		smoothShoreFoamMult += (wSpecCur.shoreFoamMult - smoothShoreFoamMult) * wLerp
		smoothCloudSpeedMult += (wSpecCur.cloudSpeedMult - smoothCloudSpeedMult) * wLerp
		local pierBobScale = math.clamp(smoothWaveHMult * 0.78, 0.45, 1.55)

		if animHarbor and runAnimNow then
			for inst, b in pairs(bobbers) do
				if b.model.Parent then
					local bob = math.sin(t * 1.85 + b.phase) * b.ampY * pierBobScale
					local roll = math.sin(t * 1.35 + b.phase) * b.rollAmp * pierBobScale
					local pitch = math.cos(t * 1.15 + b.phase) * (b.rollAmp * 0.65) * pierBobScale
					b.model:PivotTo(b.baseCF * CFrame.new(0, bob, 0) * CFrame.Angles(pitch, 0, roll))
				else
					bobbers[inst] = nil
				end
			end

			-- Harbor Charter Boat stays permanently moored idle at its dock berth (zero bay patrol!)
			for inst, ch in pairs(charterPatrols) do
				if ch.model.Parent then
					if ch.wake and ch.wake.Enabled then
						ch.wake.Enabled = false
					end
					if perfTier < 2 then
						local bob = math.sin(t * 1.5) * 0.16 * pierBobScale
						local rollWave = math.sin(t * 1.15) * math.rad(1.2) * pierBobScale
						local pitchWave = math.cos(t * 1.0) * math.rad(0.8) * pierBobScale
						ch.model:PivotTo(ch.baseCF * CFrame.new(0, bob, 0) * CFrame.Angles(pitchWave, 0, rollWave))
					else
						ch.model:PivotTo(ch.baseCF)
					end
				else
					charterPatrols[inst] = nil
				end
			end

			for inst, sp in pairs(spinners) do
				if sp.model.Parent then
					local hover = math.sin(t * 2.4 + sp.phase) * 0.35
					sp.model:PivotTo(sp.baseCF * CFrame.new(0, hover, 0) * CFrame.Angles(0, t * sp.speed + sp.phase, 0))
				else
					spinners[inst] = nil
				end
			end

			-- Gentle Harbor Shoreline Foam wave lapping (smoothly modulated by current weather!)
			local foamAmp = 0.30 * smoothShoreFoamMult
			for inst, sf in pairs(shoreFoams) do
				if sf.part.Parent then
					local wave = math.sin(t * (1.45 * math.min(1.4, smoothShoreFoamMult)) + sf.phase)
					sf.part.Position = sf.basePos + Vector3.new(0, 0, wave * foamAmp * sf.dirZ)
					sf.part.Transparency = math.clamp(0.62 - wave * 0.09 * smoothShoreFoamMult, 0.35, 0.80)
				else
					shoreFoams[inst] = nil
				end
			end
		end

		if perfTier < 2 and (hbFrame % 4 == 0) then
			local cloudDt = dt * 4 * smoothCloudSpeedMult
			for inst, cl in pairs(clouds) do
				if cl.model.Parent then
					cl.offset = (cl.offset + cl.speed * cloudDt) % cl.spanX
					local shift = cl.offset - cl.spanX * 0.5
					cl.model:PivotTo(cl.baseCF + Vector3.new(shift, 0, 0))
				else
					clouds[inst] = nil
				end
			end
		end

		for inst, lb in pairs(lighthouseBeams) do
			if lb.part.Parent then
				lb.part.CFrame = lb.baseCF * CFrame.Angles(0, t * 0.42, 0)
			else
				lighthouseBeams[inst] = nil
			end
		end

		-- Level 9 & Level 10 Animated Landmarks: Spinning 3D Celestial Orbital Rings & Floating/Gliding Mythic Objects!
		if perfTier < 2 and runAnimNow then
			local orbMaxDist = if perfTier == 1 then 110 else 180
			local flMaxDist = if perfTier == 1 then 100 else 165
			for inst, orb in pairs(orbitalRings) do
				if orb.model.Parent then
					if not camPos or (camPos - orb.baseCF.Position).Magnitude <= orbMaxDist then
						orb.model:PivotTo(orb.baseCF * CFrame.Angles(0, t * orb.speed + orb.phase, 0))
					end
				else
					orbitalRings[inst] = nil
				end
			end

			for inst, fl in pairs(stallFloaters) do
				if fl.inst.Parent then
					if not camPos or (camPos - fl.baseCF.Position).Magnitude <= flMaxDist then
						local bob = math.sin(t * fl.bobSpeed + fl.phase) * fl.bobAmp
						local swayX = if fl.swayX ~= 0 then math.sin(t * (fl.bobSpeed * 0.55) + fl.phase) * fl.swayX else 0
						local pitch = if fl.pitchAmp ~= 0 then math.cos(t * fl.bobSpeed + fl.phase) * fl.pitchAmp else 0
						local yaw = if fl.spinSpeed ~= 0 then t * fl.spinSpeed + fl.phase else 0
						local roll = if fl.swayX ~= 0 then -math.cos(t * (fl.bobSpeed * 0.55) + fl.phase) * math.rad(10) else 0
						local targetCF = fl.baseCF * CFrame.new(swayX, bob, 0) * CFrame.Angles(pitch, yaw, roll)
						if fl.isModel then
							(fl.inst :: Model):PivotTo(targetCF)
						else
							(fl.inst :: BasePart).CFrame = targetCF
						end
					end
				else
					stallFloaters[inst] = nil
				end
			end

			-- Monte Peloro Waterfall Flow & Circling Alpine Hawks
			local wfCenter = Vector3.new(2865, 45, -4220)
			if not camPos or (camPos - wfCenter).Magnitude <= 420 then
				for _, r in ipairs(waterfallRibbons) do
					if r.part.Parent then
						local cycle = ((t * 0.55 + r.phase) % 1) - 0.5
						r.part.CFrame = r.baseCF * CFrame.new(0, -cycle * (r.spanLen * 0.35), 0)
						r.part.Transparency = 0.18 + math.abs(cycle) * 0.45
					end
				end
			end
			for _, m in ipairs(waterfallMists) do
				if m.part.Parent then
					if perfTier == 0 and (not camPos or (camPos - m.basePos).Magnitude <= 360) then
						local lift = math.sin(t * 1.3 + m.phase)
						m.part.Position = m.basePos + Vector3.new(0, lift * 1.4, 0)
						m.part.Transparency = math.clamp(0.56 - lift * 0.14, 0.38, 0.76)
					else
						m.part.Transparency = 1
					end
				end
			end
			if perfTier == 0 then
				for _, mf in ipairs(meadowFlutters) do
					if mf.model.Parent and (not camPos or (camPos - mf.basePos).Magnitude <= 220) then
						local a = t * 1.4 + mf.phase
						local ox = math.cos(a) * 4.5
						local oz = math.sin(a * 1.3) * 4.5
						local oy = math.sin(t * 3.2 + mf.phase) * 0.9
						local pos = mf.basePos + Vector3.new(ox, oy, oz)
						mf.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, -a, 0))
					end
				end
			end
			local maxHawks = if perfTier == 0 then 3 else 2
			local sumOrigin = Vector3.new(3120, 0, -4560)
			for _, hk in ipairs(alpineHawks) do
				if hk.model.Parent and hk.idx <= maxHawks then
					local ang = t * 0.18 + hk.phase
					local hx = sumOrigin.X + math.cos(ang) * hk.radius
					local hz = sumOrigin.Z + math.sin(ang) * hk.radius
					local hy = hk.orbitY + math.sin(t * 0.9 + hk.phase) * 3.5
					local tangent = Vector3.new(-math.sin(ang), 0, math.cos(ang))
					hk.model:PivotTo(CFrame.lookAt(Vector3.new(hx, hy, hz), Vector3.new(hx, hy, hz) + tangent) * CFrame.Angles(0, 0, math.rad(10)))
				end
			end
		elseif runAnimNow then
			-- Low Graphics: keep waterfall mist hidden
			for _, m in ipairs(waterfallMists) do
				if m.part.Parent then
					m.part.Transparency = 1
				end
			end
		end

		-- Periodic 0.35s Zero-GetDescendants Distance LOD + Top-N Nearest Dynamic Light Cap!
		lodAccum += dt
		if lodAccum >= 0.35 and camPos then
			lodAccum = 0
			local lightMaxDist = perfSpec.lightMaxDist
			local boatLightDist = perfSpec.boatLightDist
			local maxLights = perfSpec.maxDynamicLights
			local candidates: { { light: Light, distSq: number } } = {}

			for light, p in pairs(nightLanternLights) do
				if light.Parent and p.Parent then
					if lanternsDarkNow then
						local d = p.Position - camPos
						local dSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
						if dSq <= lightMaxDist * lightMaxDist then
							table.insert(candidates, { light = light, distSq = dSq })
						else
							light.Enabled = false
						end
					else
						light.Enabled = false
					end
				else
					nightLanternLights[light] = nil
				end
			end

			for m, rig in pairs(boatLightRigs) do
				if m.Parent then
					local p = m.PrimaryPart
					local isOwn = tonumber(m:GetAttribute("OwnerUserId")) == (if lp then lp.UserId else -1)
					local dSq = if p then ((p.Position - camPos).Magnitude ^ 2) else 0
					local allow = isOwn or not p or dSq <= (boatLightDist * boatLightDist)
					local litNow = allow and (rig.blend > 0.02)
					for _, l in ipairs(rig.lights) do
						if l.inst.Parent then
							if litNow then
								table.insert(candidates, { light = l.inst, distSq = if isOwn then (dSq * 0.25) else dSq })
							else
								l.inst.Enabled = false
							end
						end
					end
				end
			end

			local aqDistMax = if perfTier >= 3 then 35 elseif perfTier == 2 then 55 elseif perfTier == 1 then 80 else 110
			for _, aqL in ipairs(CollectionService:GetTagged("AquariumLight")) do
				if aqL:IsA("PointLight") and aqL.Parent and aqL.Parent:IsA("BasePart") then
					if perfTier < 3 and (lanternsDarkNow or perfTier == 0) then
						local d = aqL.Parent.Position - camPos
						local dSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
						if dSq <= aqDistMax * aqDistMax then
							table.insert(candidates, { light = aqL, distSq = dSq })
						else
							aqL.Enabled = false
						end
					else
						aqL.Enabled = false
					end
				end
			end

			table.sort(candidates, function(a, b)
				return a.distSq < b.distSq
			end)
			for idx, cand in ipairs(candidates) do
				cand.light.Enabled = (idx <= maxLights)
			end

			local emitterDist = if perfTier >= 3 then 35 elseif perfTier == 2 then 55 elseif perfTier == 1 then 85 else 145
			for em, p in pairs(plotEmitters) do
				if em.Parent and p.Parent then
					local pos = if p:IsA("BasePart") then p.Position else (p :: Attachment).WorldPosition
					em.Enabled = (perfTier < 3) and ((camPos - pos).Magnitude <= emitterDist)
				else
					plotEmitters[em] = nil
				end
			end
		end

		-- Live 3D Rainbow / Glitched color-shimmer on held mutated trophy fish (10Hz on High, OFF on Medium/Max!)
		mutAccum += dt
		if perfTier == 0 and mutAccum >= 0.10 then
			mutAccum = 0
			local mutMaxDist = 125
			for inst, entry in pairs(mutatedFish3D) do
				if entry.model.Parent then
					local prim = entry.model.PrimaryPart
					if camPos and prim and (camPos - prim.Position).Magnitude > mutMaxDist then
						continue
					end
					if entry.mutId == "Rainbow" then
						local baseHue = (t * 0.28 + entry.phase) % 1
						for idx, part in ipairs(entry.parts) do
							if part.Parent then
								part.Color = Color3.fromHSV((baseHue + idx * 0.045) % 1, 0.72, 1.0)
							end
						end
					elseif entry.mutId == "Glitched" then
						local pulse = math.floor((t * 7.0 + entry.phase) % 5)
						for idx, part in ipairs(entry.parts) do
							if part.Parent then
								local pick = (pulse + idx) % 3
								if pick == 0 then
									part.Color = Color3.fromRGB(0, 255, 224)
								elseif pick == 1 then
									part.Color = Color3.fromRGB(255, 56, 214)
								else
									part.Color = Color3.fromRGB(235, 255, 255)
								end
							end
						end
					end
				else
					mutatedFish3D[inst] = nil
				end
			end
		end

		-- Per-model Boat Lights smooth ignition fade (rock-steady once settled — zero moving flicker!)
		for m, rig in pairs(boatLightRigs) do
			if m.Parent then
				local target = if rig.targetOn then 1 else 0
				local changed = false
				if math.abs(rig.blend - target) > 0.002 then
					local rate = if rig.fastSnap then 18.0 else 4.2
					if rig.blend < target then
						rig.blend = math.min(target, rig.blend + dt * rate)
					else
						rig.blend = math.max(target, rig.blend - dt * rate)
					end
					changed = true
				elseif rig.blend ~= target then
					rig.blend = target
					changed = true
				end
				if changed then
					applyBoatLightVisuals(rig, t)
				end
			else
				unregisterBoatLightModel(m)
			end
		end

		-- Smooth Day ↔ Night Tide Flying Wildlife Crossfade (Daytime Coastal Seagulls ↔ Night Tide Nocturnal Seabirds!)
		local targetNightAlpha = if workspace:GetAttribute("IsNightTide") == true then 1 else 0
		if nightFlockAlpha ~= targetNightAlpha then
			local stepAlpha = dt * 0.55 -- ~1.8s graceful flock transition
			if nightFlockAlpha < targetNightAlpha then
				nightFlockAlpha = math.min(1, nightFlockAlpha + stepAlpha)
			else
				nightFlockAlpha = math.max(0, nightFlockAlpha - stepAlpha)
			end
		end

		local dayVis = 1 - nightFlockAlpha
		local nightVis = nightFlockAlpha

		-- 1. Daytime Coastal Seagulls (climb away & fade out during Night Tide; paused in Max Performance!)
		if perfTier < 2 and runAnimNow and animHarbor and (dayVis > 0.005 or lastAppliedDayVis ~= 0) then
			local dayTrans = 1 - dayVis
			local climbOff = (1 - dayVis) * 26
			for _, g in ipairs(seagulls) do
				local body = g.model.PrimaryPart
				if g.model.Parent and body then
					if math.abs(dayVis - lastAppliedDayVis) > 0.002 then
						for _, pt in ipairs(g.parts) do
							pt.Transparency = dayTrans
						end
					end
					if dayVis > 0.005 then
						g.angle += g.speed * dt
						local x = g.center.X + math.cos(g.angle) * g.radiusX
						local z = g.center.Z + math.sin(g.angle) * g.radiusZ
						local y = g.center.Y + climbOff + math.sin(t * 0.85 + g.phase) * 2.4
						local step = if g.speed > 0 then 0.08 else -0.08
						local nx = g.center.X + math.cos(g.angle + step) * g.radiusX
						local nz = g.center.Z + math.sin(g.angle + step) * g.radiusZ
						local bank = (if g.speed > 0 then -1 else 1) * math.rad(14)
						local bodyCF = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(nx, y, nz)) * CFrame.Angles(0, 0, bank)
						body.CFrame = bodyCF
						g.beak.CFrame = bodyCF * CFrame.new(0, -0.04, -1.35)
						local flapCycle = math.max(0, math.sin(t * 0.65 + g.phase))
						local flap = math.sin(t * 7.2 + g.phase) * math.rad(24) * flapCycle + math.rad(8) * (1 - flapCycle)
						g.wingL.CFrame = bodyCF * CFrame.new(-1.35, math.sin(flap) * 0.55, 0.05) * CFrame.Angles(0, 0, -flap)
						g.wingR.CFrame = bodyCF * CFrame.new(1.35, math.sin(flap) * 0.55, 0.05) * CFrame.Angles(0, 0, flap)
					end
				end
			end
			lastAppliedDayVis = if dayVis <= 0.005 then 0 else dayVis
		end

		-- 2. Night Tide Nocturnal Seabirds (4 Sooty Shearwaters + 2 low wave-skimming Storm-Petrels!)
		if perfTier < 2 and runAnimNow and animHarbor and (nightVis > 0.005 or lastAppliedNightVis ~= 0) then
			local nightTrans = 1 - nightVis
			local swoopOff = (1 - nightVis) * 24
			local glintOn = (nightVis > 0.45) and (perfTier == 0)
			for _, nb in ipairs(nocturnalSeabirds) do
				local body = nb.model.PrimaryPart
				if nb.model.Parent and body then
					if math.abs(nightVis - lastAppliedNightVis) > 0.002 then
						for _, pt in ipairs(nb.parts) do
							pt.Transparency = nightTrans
						end
						if nb.glintEmitter then
							nb.glintEmitter.Enabled = glintOn
						end
					end
					if nightVis > 0.005 then
						local sc = nb.scale
						local isPetrel = (nb.species == "StormPetrel")
						nb.angle += nb.speed * dt
						local x = nb.center.X + math.cos(nb.angle) * nb.radiusX
						local z = nb.center.Z + math.sin(nb.angle) * nb.radiusZ
						local bobAmp = if isPetrel then 1.65 else 3.2
						local bobFreq = if isPetrel then 1.45 else 0.78
						local y = nb.center.Y + swoopOff + math.sin(t * bobFreq + nb.phase) * bobAmp
						local step = if nb.speed > 0 then 0.08 else -0.08
						local nx = nb.center.X + math.cos(nb.angle + step) * nb.radiusX
						local nz = nb.center.Z + math.sin(nb.angle + step) * nb.radiusZ
						local ny = nb.center.Y + swoopOff + math.sin(t * bobFreq + nb.phase + 0.12) * bobAmp
						local bankAmp = if isPetrel then 22 else 18
						local bank = (if nb.speed > 0 then -1 else 1) * math.rad(bankAmp + math.sin(t * 0.9 + nb.phase) * 6)
						local bodyCF = CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(nx, ny, nz)) * CFrame.Angles(0, 0, bank)

						body.CFrame = bodyCF
						nb.belly.CFrame = bodyCF * CFrame.new(0, -0.22 * sc, 0.04 * sc)
						nb.rump.CFrame = bodyCF * CFrame.new(0, 0.14 * sc, 0.96 * sc)
						nb.beak.CFrame = bodyCF * CFrame.new(0, -0.04 * sc, -1.42 * sc)
						nb.eyeL.CFrame = bodyCF * CFrame.new(-0.34 * sc, 0.08 * sc, -0.82 * sc)
						nb.eyeR.CFrame = bodyCF * CFrame.new(0.34 * sc, 0.08 * sc, -0.82 * sc)
						nb.tailL.CFrame = bodyCF * CFrame.new(-0.24 * sc, 0.04 * sc, 1.48 * sc) * CFrame.Angles(0, math.rad(16), 0)
						nb.tailR.CFrame = bodyCF * CFrame.new(0.24 * sc, 0.04 * sc, 1.48 * sc) * CFrame.Angles(0, math.rad(-16), 0)

						-- Articulated 2-segment swept pelagic wingbeats (Storm-Petrels flutter nimbler; Shearwaters soar & glide!)
						local flapSpeed = if isPetrel then 10.2 else 6.4
						local glideWave = if isPetrel then (0.45 + 0.55 * math.max(0, math.sin(t * 1.15 + nb.phase))) else math.max(0, math.sin(t * 0.55 + nb.phase))
						local innerFlap = math.sin(t * flapSpeed + nb.phase) * math.rad(26) * glideWave + math.rad(6) * (1 - glideWave)
						local outerFlap = math.sin(t * flapSpeed + nb.phase - 0.55) * math.rad(34) * glideWave - math.rad(4) * (1 - glideWave)

						local iSpan = 0.92 * sc
						local oSpan = 0.80 * sc
						local sweepInner = math.rad(10)
						local sweepOuter = math.rad(22)

						local innerLCF = bodyCF
							* CFrame.new(-0.36 * sc, 0.06 * sc, -0.05 * sc)
							* CFrame.Angles(0, sweepInner, -innerFlap)
							* CFrame.new(-iSpan, 0, 0)
						local innerRCF = bodyCF
							* CFrame.new(0.36 * sc, 0.06 * sc, -0.05 * sc)
							* CFrame.Angles(0, -sweepInner, innerFlap)
							* CFrame.new(iSpan, 0, 0)
						nb.innerL.CFrame = innerLCF
						nb.innerR.CFrame = innerRCF

						local elbowL = innerLCF * CFrame.new(-iSpan, 0, 0)
						local elbowR = innerRCF * CFrame.new(iSpan, 0, 0)
						nb.outerL.CFrame = elbowL * CFrame.Angles(0, sweepOuter, -(outerFlap - innerFlap)) * CFrame.new(-oSpan, 0, 0.08 * sc)
						nb.outerR.CFrame = elbowR * CFrame.Angles(0, -sweepOuter, (outerFlap - innerFlap)) * CFrame.new(oSpan, 0, 0.08 * sc)
					end
				end
			end
			lastAppliedNightVis = if nightVis <= 0.005 then 0 else nightVis
		end

		-- 3. Global Open-Ocean & Messina 3D Rolling Wave Swells + Weather-Reactive Castello Banners + Per-Island Ambience!
		-- Lazily initializes lightweight client-only 3D wave ridge pool (PerfTier-scaled: High=36, Perf=20, Low=10; 0 cost in Main Harbor!)
		if camPos then
			local wIdNow = tostring(workspace:GetAttribute("WeatherId") or "Clear")
			local wHMult, _, wSMult = WhirlpoolMath.getWeatherWaveScale(wIdNow)
			local srvT = workspace:GetServerTimeNow()

			-- 3A. Travelling Sculpted 3D Ocean Wave Swell Ridges, Shoulders & Whitecap Foam (all-island masked, zero land clipping!)
			local hx = camPos.X - (-134)
			local hz = camPos.Z
			local camHarborDist = math.sqrt(hx * hx + hz * hz)
			local waveFolder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("OceanWaveCrests") :: Folder?
			local desiredPool = perfSpec.oceanWaveCount

			if desiredPool > 0 and camHarborDist > 95 and smoothCrestDensity >= 0.04 then
				wavesParked = false
				if not waveFolder and workspace.CurrentCamera then
					local nf = Instance.new("Folder")
					nf.Name = "OceanWaveCrests"
					nf.Parent = workspace.CurrentCamera
					waveFolder = nf
					-- Build max 42 reusable sculpted 3-layer wave swell + shoulder + whitecap foam sets once
					for idx = 1, 42 do
						local sw = Instance.new("Part")
						sw.Name = "Swell_" .. tostring(idx)
						sw.Anchored = true
						sw.CanCollide = false
						sw.CanQuery = false
						sw.CanTouch = false
						sw.CastShadow = false
						sw.Material = Enum.Material.SmoothPlastic
						sw.TopSurface = Enum.SurfaceType.Smooth
						sw.BottomSurface = Enum.SurfaceType.Smooth
						sw.Color = Color3.fromRGB(36, 128, 178)
						sw.Transparency = 0.34
						sw.Size = Vector3.new(44 + (idx % 4) * 14, 1.9, 11 + (idx % 3) * 3)
						sw.CFrame = CFrame.new(0, -100, 0)
						sw.Parent = nf

						local sh = Instance.new("Part")
						sh.Name = "Shoulder_" .. tostring(idx)
						sh.Anchored = true
						sh.CanCollide = false
						sh.CanQuery = false
						sh.CanTouch = false
						sh.CastShadow = false
						sh.Material = Enum.Material.SmoothPlastic
						sh.TopSurface = Enum.SurfaceType.Smooth
						sh.BottomSurface = Enum.SurfaceType.Smooth
						sh.Color = Color3.fromRGB(64, 174, 218)
						sh.Transparency = 0.42
						sh.Size = Vector3.new(38 + (idx % 4) * 11, 0.95, 5.8 + (idx % 3) * 1.5)
						sh.CFrame = CFrame.new(0, -100, 0)
						sh.Parent = nf

						local fm = Instance.new("Part")
						fm.Name = "Foam_" .. tostring(idx)
						fm.Anchored = true
						fm.CanCollide = false
						fm.CanQuery = false
						fm.CanTouch = false
						fm.CastShadow = false
						fm.Material = Enum.Material.SmoothPlastic
						fm.TopSurface = Enum.SurfaceType.Smooth
						fm.BottomSurface = Enum.SurfaceType.Smooth
						fm.Color = Color3.fromRGB(238, 248, 255)
						fm.Transparency = 0.22
						fm.Size = Vector3.new(32 + (idx % 4) * 9, 0.46, 3.4 + (idx % 2) * 1.2)
						fm.CFrame = CFrame.new(0, -100, 0)
						fm.Parent = nf
						cachedWaveSets[idx] = { sw = sw, sh = sh, fm = fm }
					end
				elseif #cachedWaveSets == 0 and waveFolder then
					for idx = 1, 42 do
						local sw = waveFolder:FindFirstChild("Swell_" .. tostring(idx)) :: BasePart?
						local sh = waveFolder:FindFirstChild("Shoulder_" .. tostring(idx)) :: BasePart?
						local fm = waveFolder:FindFirstChild("Foam_" .. tostring(idx)) :: BasePart?
						if sw and sh and fm then
							cachedWaveSets[idx] = { sw = sw, sh = sh, fm = fm }
						end
					end
				end

				if waveFolder and runAnimNow then
					-- Organic Perlin-modulated independent wave lifecycles (zero rigid grid looping!)
					local activeCap = math.floor(desiredPool * math.clamp(smoothCrestDensity, 0, 1) + 0.5)
					local dirX, dirZ = -0.62, 0.7846
					local perpX, perpZ = -dirZ, dirX
					local baseYaw = math.atan2(-dirX, -dirZ)
					local driftSpd = 18.0 * (wSMult or 1.0)
					for idx, ws in ipairs(cachedWaveSets) do
						local sw, sh, fm = ws.sw, ws.sh, ws.fm
						if sw.Parent and sh.Parent and fm.Parent then
							if idx > activeCap then
								if sw.Position.Y > -50 then
									sw.CFrame = CFrame.new(0, -100, 0)
									sh.CFrame = CFrame.new(0, -100, 0)
									fm.CFrame = CFrame.new(0, -100, 0)
								end
								continue
							end
							-- Independent irrational wave lifetime (5.5s .. 11.0s) so waves never rise/fade in sync
							local period = 5.5 + ((idx * 1.6180339) % 1) * 5.5
							local phase = (srvT / period) + ((idx * 0.381966) % 1)
							local cycle = math.floor(phase)
							local life = phase - cycle -- 0 -> 1
							local envelope = math.sin(math.pi * life) ^ 1.35

							local nx = math.noise(idx * 1.37, cycle * 2.13, 0.4)
							local nz = math.noise(idx * 2.71, cycle * 1.79, 1.9)
							local spawnX = camPos.X + nx * 210
							local spawnZ = camPos.Z + nz * 210
							local headingJitter = math.noise(idx * 0.83, cycle * 1.41, 3.1) * math.rad(16)
							local wx = spawnX + dirX * (life * period * driftSpd)
							local wz = spawnZ + dirZ * (life * period * driftSpd)

							if envelope < 0.05 or WhirlpoolMath.isOverAnyIsland(wx, wz, 34) then
								if sw.Position.Y > -50 then
									sw.CFrame = CFrame.new(0, -100, 0)
									sh.CFrame = CFrame.new(0, -100, 0)
									fm.CFrame = CFrame.new(0, -100, 0)
								end
							else
								local dxCam = wx - camPos.X
								local dzCam = wz - camPos.Z
								local camDist = math.sqrt(dxCam * dxCam + dzCam * dzCam)
								local distFade = math.clamp(1 - (camDist - 175) / 75, 0, 1)
								local sample = WhirlpoolMath.sampleOceanWave(Vector3.new(wx, 0.32, wz), srvT, wIdNow)
								local coastalMask = math.clamp((math.sqrt((wx + 134) ^ 2 + wz ^ 2) - 190) / 140, 0, 1) * 0.48
								local visMask = math.max(sample.openSeaMask, sample.messinaMask, coastalMask) * sample.pierCalmMask * distFade * envelope * smoothCrestDensity
								if visMask < 0.04 then
									if sw.Position.Y > -50 then
										sw.CFrame = CFrame.new(0, -100, 0)
										sh.CFrame = CFrame.new(0, -100, 0)
										fm.CFrame = CFrame.new(0, -100, 0)
									end
								else
									local crestAmt = math.clamp(visMask * (0.45 + 0.55 * sample.crest01), 0, 1)
									local crestH = 0.22 + math.max(0, sample.height) * 0.88 + crestAmt * 0.60 * smoothWaveHMult
									local wy = 0.22 + crestH * 0.44
									local pitch = math.rad(-9 * crestAmt)
									local baseCF = CFrame.new(wx, wy, wz) * CFrame.Angles(0, baseYaw + headingJitter, 0) * CFrame.Angles(pitch, 0, 0)
									sw.CFrame = baseCF
									sw.Transparency = math.clamp(0.84 - crestAmt * 0.50, 0.24, 0.94)
									sw.Color = if wIdNow == "Storm" then Color3.fromRGB(26, 82, 124) elseif wIdNow == "Rain" then Color3.fromRGB(32, 108, 156) else Color3.fromRGB(36, 138, 192)

									sh.CFrame = baseCF * CFrame.new(0, sw.Size.Y * 0.34, -1.0) * CFrame.Angles(math.rad(-4 * crestAmt), 0, 0)
									sh.Transparency = math.clamp(0.86 - crestAmt * 0.50, 0.26, 0.94)
									sh.Color = if wIdNow == "Storm" then Color3.fromRGB(52, 128, 168) else Color3.fromRGB(78, 186, 228)

									local showFoam = ((wIdNow == "Storm" and crestAmt > 0.22) or crestAmt > 0.38) and distFade > 0.12
									if showFoam then
										fm.CFrame = baseCF * CFrame.new(0, sw.Size.Y * 0.52 + 0.16, -2.0)
										fm.Transparency = math.clamp(0.88 - crestAmt * 0.68, 0.14, 0.94)
									elseif fm.Position.Y > -50 then
										fm.CFrame = CFrame.new(0, -100, 0)
									end
								end
							end
						end
					end
				end
			elseif waveFolder and not wavesParked then
				wavesParked = true
				-- Inside sheltered Main Harbor or Clear glassy weather -> park all 3D wave crests out of sight once (0 draw cost!)
				for _, ws in ipairs(cachedWaveSets) do
					if ws.sw.Parent and ws.sw.Position.Y > -50 then
						ws.sw.CFrame = CFrame.new(0, -100, 0)
					end
					if ws.sh.Parent and ws.sh.Position.Y > -50 then
						ws.sh.CFrame = CFrame.new(0, -100, 0)
					end
					if ws.fm.Parent and ws.fm.Position.Y > -50 then
						ws.fm.CFrame = CFrame.new(0, -100, 0)
					end
				end
			end

			-- 3B. Weather-Reactive Castello Ruffo Banners + Messina Per-Island Ambience Emitters
			if runAnimNow then
				for _, b in ipairs(CollectionService:GetTagged("CastelloBanner")) do
					if b:IsA("BasePart") and (camPos - b.Position).Magnitude <= 520 then
						local baseCF = b:GetAttribute("_BaseCF") :: CFrame?
						if not baseCF then
							baseCF = b.CFrame
							b:SetAttribute("_BaseCF", baseCF)
						end
						local ph = tonumber(b:GetAttribute("BannerPhase")) or 0
						local fSpd = 3.2 * wSMult
						local fAmp = math.rad(7.5 * wHMult)
						local sway = math.sin(t * fSpd + ph) * fAmp + math.sin(t * fSpd * 1.9 + ph) * fAmp * 0.3
						local halfW = b.Size.X * 0.5
						b.CFrame = (baseCF :: CFrame) * CFrame.new(-halfW, 0, 0) * CFrame.Angles(0, sway, 0) * CFrame.new(halfW, 0, 0)
					end
				end
				for _, tagName in ipairs({ "MessinaLakeAmbience", "MessinaVolcanoAmbience" }) do
					for _, host in ipairs(CollectionService:GetTagged(tagName)) do
						if host:IsA("BasePart") then
							local em = host:FindFirstChildOfClass("ParticleEmitter")
							if em then
								local d = (camPos - host.Position).Magnitude
								em.Enabled = (perfTier < 2) and (d <= 260)
							end
						end
					end
				end

				-- Trading Island Flowing Spring Cascade Mist & Shimmer (PerfTier-scaled, distance-culled <= 220 studs, OFF on Low!)
				for _, fallPart in ipairs(CollectionService:GetTagged("TradingCascadeFall")) do
					if fallPart:IsA("BasePart") then
						local d = (camPos - fallPart.Position).Magnitude
						local em = fallPart:FindFirstChild("CascadeMistEmitter") :: ParticleEmitter?
						if d <= 220 and perfTier < 3 then
							if not em then
								local mist = Instance.new("ParticleEmitter")
								mist.Name = "CascadeMistEmitter"
								mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
								mist.Color = ColorSequence.new(Color3.fromRGB(210, 252, 248), Color3.fromRGB(142, 232, 236))
								mist.Size = NumberSequence.new({
									NumberSequenceKeypoint.new(0, 0.8),
									NumberSequenceKeypoint.new(0.45, 2.4),
									NumberSequenceKeypoint.new(1, 0.4),
								})
								mist.Transparency = NumberSequence.new({
									NumberSequenceKeypoint.new(0, 0.92),
									NumberSequenceKeypoint.new(0.35, 0.68),
									NumberSequenceKeypoint.new(1, 1),
								})
								mist.Lifetime = NumberRange.new(0.9, 1.6)
								mist.Speed = NumberRange.new(1.5, 4.2)
								mist.Acceleration = Vector3.new(0, -3.5, -2.5)
								mist.SpreadAngle = Vector2.new(35, 35)
								mist.LightEmission = 0.25
								mist.Rate = 10
								mist.Parent = fallPart
								em = mist
							end
							if em then
								em.Enabled = true
								em.Rate = if perfTier == 0 then 12 elseif perfTier == 1 then 8 else 4
							end
						elseif em then
							em.Enabled = false
						end
					end
				end

				-- Island Water Particles (Sanctuary bubbles, cascade mist) & Underwater Caustic Lights (4-Tier PerfConfig culled!)
				local fxRateMult = if perfTier == 0 then 1.0 elseif perfTier == 1 then 0.70 elseif perfTier == 2 then 0.35 else 0
				local fxCullDist = perfSpec.dioramaAnimDist
				for _, fxInst in ipairs(CollectionService:GetTagged("IslandWaterFx")) do
					if fxInst:IsA("ParticleEmitter") then
						local host = fxInst.Parent
						if host and host:IsA("BasePart") then
							local d = (camPos - host.Position).Magnitude
							if perfTier < 3 and d <= fxCullDist then
								fxInst.Enabled = true
								local baseRate = tonumber(fxInst:GetAttribute("BaseRate")) or 6
								fxInst.Rate = math.max(1, math.floor(baseRate * fxRateMult + 0.5))
							else
								fxInst.Enabled = false
							end
						end
					end
				end

				local waterLightDist = perfSpec.lightMaxDist
				for _, ltInst in ipairs(CollectionService:GetTagged("IslandWaterLight")) do
					if ltInst:IsA("PointLight") then
						local host = ltInst.Parent
						if host and host:IsA("BasePart") then
							local d = (camPos - host.Position).Magnitude
							local wantOn = (perfTier < 3) and (d <= waterLightDist)
							if ltInst.Enabled ~= wantOn then
								ltInst.Enabled = wantOn
							end
						end
					end
				end

				-- 3C. Ambient Swimming Coral Bay Lagoon Reef Fish (PerfTier: 5 High / 3 Perf / 0 Low, distance-culled <= 140 studs)
				local lagoonCenter = Vector3.new(-85, 2.0, 678)
				local lagoonDist = (camPos - lagoonCenter).Magnitude
				local reefFolder = workspace.CurrentCamera and workspace.CurrentCamera:FindFirstChild("CoralLagoonReefFish") :: Folder?
				local maxReefFish = if perfTier >= 3 then 0 elseif perfTier == 2 then 2 elseif perfTier == 1 then 3 else 5
				if lagoonDist <= 140 and maxReefFish > 0 and workspace:FindFirstChild("CoralBayIsland") then
					coralParked = false
					if not reefFolder and workspace.CurrentCamera then
						local nf = Instance.new("Folder")
						nf.Name = "CoralLagoonReefFish"
						nf.Parent = workspace.CurrentCamera
						reefFolder = nf
						local species = { "Clownfish", "CoralTang", "AngelFish", "NeonTetra", "ReefChromis" }
						for idx = 1, 5 do
							local ok, model = pcall(function()
								return BrickFishBuilder.build(species[idx], { scale = 0.46 })
							end)
							if ok and model then
								model.Name = "LagoonReefFish_" .. tostring(idx)
								for _, desc in ipairs(model:GetDescendants()) do
									if desc:IsA("BasePart") then
										desc.Anchored = true
										desc.CanCollide = false
										desc.CanQuery = false
										desc.CanTouch = false
										desc.CastShadow = false
									end
								end
								model:SetAttribute("FishIdx", idx)
								model.Parent = nf
							end
						end
					end
					if reefFolder then
						for _, child in ipairs(reefFolder:GetChildren()) do
							if child:IsA("Model") then
								local idx = tonumber(child:GetAttribute("FishIdx")) or 1
								if idx <= maxReefFish then
									local ph = idx * 1.35
									local spd = 0.42 + (idx % 3) * 0.09
									local ang = t * spd + ph
									local rx = 6.5 + (idx % 2) * 3.0
									local rz = 11.5 + (idx % 3) * 2.5
									local x = lagoonCenter.X + math.cos(ang) * rx
									local z = lagoonCenter.Z + math.sin(ang) * rz
									local y = 1.65 + (idx % 3) * 0.35 + math.sin(t * 1.8 + ph) * 0.16
									local nAng = ang + 0.08
									local nx = lagoonCenter.X + math.cos(nAng) * rx
									local nz = lagoonCenter.Z + math.sin(nAng) * rz
									local ny = 1.65 + (idx % 3) * 0.35 + math.sin((t + 0.08) * 1.8 + ph) * 0.16
									local wiggle = math.sin(t * 7.5 + ph) * math.rad(8)
									child:PivotTo(CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(nx, ny, nz)) * CFrame.Angles(0, wiggle, 0))
								else
									child:PivotTo(CFrame.new(0, -100, 0))
								end
							end
						end
					end
				elseif reefFolder and not coralParked then
					coralParked = true
					for _, child in ipairs(reefFolder:GetChildren()) do
						if child:IsA("Model") then
							child:PivotTo(CFrame.new(0, -100, 0))
						end
					end
				end
			end
		end
	end)
end

return DioramaMotionController
