--!strict

-- 10-Minute Continuous Day / Sunrise / Sunset / Night Tide world cycle:
-- 7 minutes Day (5:12 AM Sunrise -> Midday -> 6:36 PM Sunset) -> 3 minutes vivid starry Night Tide (6:36 PM -> 5:12 AM).
-- Server publishes authoritative epoch (`WorldCycleEpochServerTime`) & gameplay attributes (`IsNightTide`, etc.);
-- Clients interpolate Lighting.ClockTime, Atmosphere, SunRays, Clouds & Sky at 60-144 FPS for silky-smooth Sun & Moon motion!

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RetentionConfig = require(Shared.Config.Retention)
local WeatherConfig = require(Shared.Config.Weather)
local WorldCycleMath = require(Shared.Util.WorldCycleMath)

export type CycleState = WorldCycleMath.CycleState

local WorldCycleService = {}

local cycleEpochServerTime = 0
local lastAppliedSkyPhase: WorldCycleMath.SkyPhase? = nil
local lastDebugForceNight: any = nil
local lastDebugForceElapsed: any = nil

local weatherRng = Random.new()
local currentWeatherId: WeatherConfig.WeatherId = "Clear"
local weatherStartedAt = 0
local weatherEndsAt = 0
local lastForcedWeather: any = nil

local function pickNextWeather(prevId: WeatherConfig.WeatherId): WeatherConfig.WeatherId
	local totalWeight = 0
	local pool: { WeatherConfig.WeatherSpec } = {}
	for _, id in ipairs(WeatherConfig.Order) do
		local spec = WeatherConfig.ById[id]
		if spec and (id == "Clear" or id ~= prevId) then
			totalWeight += spec.weight
			table.insert(pool, spec)
		end
	end
	local roll = weatherRng:NextNumber(0, math.max(1, totalWeight))
	local acc = 0
	for _, spec in ipairs(pool) do
		acc += spec.weight
		if roll <= acc then
			return spec.id
		end
	end
	return "Clear"
end

local windHeadingDeg = 55
local windKnots = 6
local lastWindDriftAt = 0

local function resolveWindForWeather(id: WeatherConfig.WeatherId, shiftAngle: boolean): (number, number)
	if shiftAngle then
		windHeadingDeg = (windHeadingDeg + math.random(-35, 35)) % 360
	end
	if id == "Clear" then
		return windHeadingDeg, math.random(4, 8)
	elseif id == "Windy" then
		return windHeadingDeg, math.random(14, 22)
	elseif id == "Rain" then
		return windHeadingDeg, math.random(12, 18)
	else
		return windHeadingDeg, math.random(26, 38)
	end
end

local function applyWeatherAttributes(id: WeatherConfig.WeatherId, startedAt: number, endsAt: number)
	local spec = WeatherConfig.getSpec(id)
	local hd, kts = resolveWindForWeather(id, true)
	windHeadingDeg = hd
	windKnots = kts
	workspace:SetAttribute("WeatherId", spec.id)
	workspace:SetAttribute("WeatherLabel", spec.label)
	workspace:SetAttribute("WeatherStartedAt", startedAt)
	workspace:SetAttribute("WeatherEndsAt", endsAt)
	workspace:SetAttribute("WindHeadingDeg", windHeadingDeg)
	workspace:SetAttribute("WindKnots", windKnots)
end

function WorldCycleService.getCurrentWeather(): WeatherConfig.WeatherSpec
	return WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or currentWeatherId))
end

-- Pure testable state calculator for any elapsed time (seconds) in the cycle.
function WorldCycleService.computeCycleState(elapsedSeconds: number): CycleState
	return WorldCycleMath.computeCycleState(elapsedSeconds)
end

function WorldCycleService.isNightTide(): boolean
	return workspace:GetAttribute("IsNightTide") == true
end

local function syncSkyTextures(phase: WorldCycleMath.SkyPhase, sunAngularSize: number)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Name = "HarborSky"
		sky.Parent = Lighting
	end
	if lastAppliedSkyPhase ~= phase then
		lastAppliedSkyPhase = phase
		local pack = WorldCycleMath.SKY_PACKS[phase] or WorldCycleMath.SKY_PACKS.Day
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
	sky.SunAngularSize = sunAngularSize
end

local function applyLightingSnapshot(st: CycleState)
	Lighting.ClockTime = st.clockTime
	Lighting.Ambient = st.ambient
	Lighting.OutdoorAmbient = st.outdoorAmbient
	Lighting.Brightness = st.brightness
	Lighting.ExposureCompensation = st.exposure

	syncSkyTextures(st.skyPhase, st.sunAngularSize)

	-- Harmonize Atmosphere Color, Decay & Glare (never touch Density/Haze so client Deep Ocean horizon mist stays untouched!)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Color = st.atmoColor
		atmo.Decay = st.atmoDecay
		atmo.Glare = st.atmoGlare
	end

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		sunRays.Intensity = st.sunRaysIntensity
	end

	local terrain = workspace:FindFirstChildOfClass("Terrain")
	local clouds = if terrain then terrain:FindFirstChildOfClass("Clouds") else nil
	if clouds then
		clouds.Color = st.cloudColor
	end
end

local function applyServerGameplayState(st: CycleState, syncLighting: boolean)
	workspace:SetAttribute("IsNightTide", st.isNight)
	workspace:SetAttribute("NightTideRemaining", math.max(0, math.ceil(st.phaseRemaining)))
	workspace:SetAttribute("SunriseBlend", st.sunriseBlend)
	workspace:SetAttribute("SunsetBlend", st.sunsetBlend)
	workspace:SetAttribute("SkyPhase", st.skyPhase)

	if syncLighting then
		applyLightingSnapshot(st)
	end

	-- Match Harbor overhead BlockyClouds to Sunrise / Day / Sunset / Night Tide (only replicate when color actually shifts!)
	local hw = workspace:FindFirstChild("HarborWorld")
	local blockyClouds = if hw then hw:FindFirstChild("BlockyClouds") else nil
	if blockyClouds then
		local c = st.cloudColor
		local prev = blockyClouds:GetAttribute("_LastCloudColor")
		local changed = typeof(prev) ~= "Color3"
			or (math.abs(prev.R - c.R) + math.abs(prev.G - c.G) + math.abs(prev.B - c.B)) > 0.004
		if changed then
			blockyClouds:SetAttribute("_LastCloudColor", c)
			for _, d in ipairs(blockyClouds:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Color = c
				end
			end
		end
	end

	-- Subtle time-of-day water tinting (warm rose-gold Sunrise, amber Sunset, deep moonlit navy Night Tide)
	for _, wp in ipairs(CollectionService:GetTagged("HarborWaterSurface")) do
		if wp:IsA("BasePart") then
			local dayCol = wp:GetAttribute("DayWaterColor")
			local baseCol = if typeof(dayCol) == "Color3" then dayCol else wp.Color
			local targetCol: Color3
			if st.isNight and st.sunriseBlend < 0.05 and st.sunsetBlend < 0.05 then
				targetCol = baseCol:Lerp(WorldCycleMath.NIGHT_WATER_TINT, 0.45)
			else
				local col = baseCol
				if st.isNight then
					col = col:Lerp(WorldCycleMath.NIGHT_WATER_TINT, 0.35)
				end
				if st.sunriseBlend > 0.01 then
					col = col:Lerp(WorldCycleMath.SUNRISE_WATER_TINT, 0.26 * st.sunriseBlend)
				end
				if st.sunsetBlend > 0.01 then
					col = col:Lerp(WorldCycleMath.SUNSET_WATER_TINT, 0.24 * st.sunsetBlend)
				end
				targetCol = col
			end
			local curCol = wp.Color
			if (math.abs(curCol.R - targetCol.R) + math.abs(curCol.G - targetCol.G) + math.abs(curCol.B - targetCol.B)) > 0.004 then
				wp.Color = targetCol
			end
		end
	end
end

local function tunePostProcessing()
	-- Balanced cozy harbor daylight + authentic Mediterranean latitude (Strait of Messina 38.2°N)
	Lighting.GeographicLatitude = 38.2
	Lighting.ExposureCompensation = -0.18
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.45
	for _, c in ipairs(Lighting:GetChildren()) do
		if c:IsA("BloomEffect") then
			c.Intensity = 0.08
			c.Threshold = 2.0
			c.Size = 16
		elseif c:IsA("ColorCorrectionEffect") then
			c.Brightness = -0.02
			c.Contrast = 0.05
			c.Saturation = 0.10
		end
	end
end

function WorldCycleService.Init()
	-- Start server cycle gently in early Sunrise (5:30 AM) so joining players immediately see the golden sunrise unfold!
	cycleEpochServerTime = workspace:GetServerTimeNow() - 10
	workspace:SetAttribute("WorldCycleEpochServerTime", cycleEpochServerTime)
	local nowSrv = workspace:GetServerTimeNow()
	currentWeatherId = "Clear"
	weatherStartedAt = nowSrv
	local clearSpec = WeatherConfig.ById.Clear
	weatherEndsAt = nowSrv + weatherRng:NextNumber(clearSpec.minDurationSec, clearSpec.maxDurationSec)
	applyWeatherAttributes(currentWeatherId, weatherStartedAt, weatherEndsAt)
	tunePostProcessing()
	applyServerGameplayState(WorldCycleService.computeCycleState(10), true)
end

function WorldCycleService.Start()
	task.spawn(function()
		while true do
			local forceNight = workspace:GetAttribute("_DebugForceNightTide")
			local forceElapsed = workspace:GetAttribute("_DebugForceElapsed")
			local elapsed: number
			if type(forceElapsed) == "number" then
				elapsed = forceElapsed
			elseif forceNight == true then
				elapsed = RetentionConfig.NightTide.dayDurationSeconds + 60
			elseif forceNight == false then
				elapsed = 120
			else
				elapsed = math.max(0, workspace:GetServerTimeNow() - cycleEpochServerTime)
			end
			local debugChanged = (forceNight ~= lastDebugForceNight) or (forceElapsed ~= lastDebugForceElapsed)
			lastDebugForceNight = forceNight
			lastDebugForceElapsed = forceElapsed

			local st = WorldCycleService.computeCycleState(elapsed)
			-- Never overwrite Lighting.ClockTime on the 1s server tick during normal play;
			-- clients drive Lighting smoothly on RenderStepped from WorldCycleEpochServerTime!
			applyServerGameplayState(st, debugChanged)

			-- Dynamic 4-State Weather Scheduler
			local nowSrv = workspace:GetServerTimeNow()
			if nowSrv - lastWindDriftAt >= 10 then
				lastWindDriftAt = nowSrv
				windHeadingDeg = (windHeadingDeg + math.random(-6, 6)) % 360
				local _, kts = resolveWindForWeather(currentWeatherId, false)
				windKnots = math.clamp(math.floor((windKnots * 0.6 + kts * 0.4) + 0.5), 3, 42)
				workspace:SetAttribute("WindHeadingDeg", windHeadingDeg)
				workspace:SetAttribute("WindKnots", windKnots)
			end
			local forceW = workspace:GetAttribute("_DebugForceWeather")
			if type(forceW) == "string" and WeatherConfig.ById[forceW :: WeatherConfig.WeatherId] then
				if lastForcedWeather ~= forceW then
					lastForcedWeather = forceW
					currentWeatherId = forceW :: WeatherConfig.WeatherId
					weatherStartedAt = nowSrv
					weatherEndsAt = nowSrv + 300
					applyWeatherAttributes(currentWeatherId, weatherStartedAt, weatherEndsAt)
				end
			else
				lastForcedWeather = nil
				if nowSrv >= weatherEndsAt then
					currentWeatherId = pickNextWeather(currentWeatherId)
					local spec = WeatherConfig.getSpec(currentWeatherId)
					weatherStartedAt = nowSrv
					weatherEndsAt = nowSrv + weatherRng:NextNumber(spec.minDurationSec, spec.maxDurationSec)
					applyWeatherAttributes(currentWeatherId, weatherStartedAt, weatherEndsAt)
				end
			end

			task.wait(1)
		end
	end)
end

return WorldCycleService
