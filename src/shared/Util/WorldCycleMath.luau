--!strict

-- Shared continuous 24-hour Day / Sunrise / Sunset / Night Tide cycle evaluator.
-- Consumed by BOTH Server (WorldCycleService for authoritative gameplay state) and
-- Client (DioramaMotionController on RenderStepped at 60-144 FPS for silky-smooth Sun & Moon motion).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RetentionConfig = require(Shared.Config.Retention)

export type SkyPhase = "Sunrise" | "Day" | "Night"

export type SkyPack = {
	Bk: string,
	Dn: string,
	Ft: string,
	Lf: string,
	Rt: string,
	Up: string,
	CelestialBodiesShown: boolean,
	SunAngularSize: number,
	MoonAngularSize: number,
	StarCount: number,
}

export type CycleState = {
	isNight: boolean,
	phaseRemaining: number,
	clockTime: number,
	sunriseBlend: number,
	sunsetBlend: number,
	skyPhase: SkyPhase,
	ambient: Color3,
	outdoorAmbient: Color3,
	brightness: number,
	exposure: number,
	cloudColor: Color3,
	atmoColor: Color3,
	atmoDecay: Color3,
	atmoGlare: number,
	sunRaysIntensity: number,
	sunAngularSize: number,
}

local WorldCycleMath = {}

WorldCycleMath.SUN_TEXTURE_ID = "rbxassetid://6196665106"
WorldCycleMath.MOON_TEXTURE_ID = "rbxassetid://6444320592"

-- Palette stops (Sunrise -> Midday -> Sunset -> Night Tide)
local DAY_AMBIENT = Color3.fromRGB(94, 106, 124)
local DAY_OUTDOOR = Color3.fromRGB(114, 128, 148)

local SUNRISE_AMBIENT = Color3.fromRGB(142, 102, 96)
local SUNRISE_OUTDOOR = Color3.fromRGB(204, 138, 108)

local SUNSET_AMBIENT = Color3.fromRGB(132, 92, 80)
local SUNSET_OUTDOOR = Color3.fromRGB(178, 118, 86)

local NIGHT_AMBIENT = Color3.fromRGB(46, 62, 104)
local NIGHT_OUTDOOR = Color3.fromRGB(56, 78, 126)

local DAY_CLOUD_COLOR = Color3.fromRGB(255, 252, 246)
local SUNRISE_CLOUD_COLOR = Color3.fromRGB(255, 212, 184)
local SUNSET_CLOUD_COLOR = Color3.fromRGB(255, 198, 148)
local NIGHT_CLOUD_COLOR = Color3.fromRGB(116, 144, 196)

local DAY_ATMO_COLOR = Color3.fromRGB(202, 234, 255)
local SUNRISE_ATMO_COLOR = Color3.fromRGB(255, 206, 174)
local SUNSET_ATMO_COLOR = Color3.fromRGB(255, 194, 148)
local NIGHT_ATMO_COLOR = Color3.fromRGB(56, 86, 146)

local DAY_ATMO_DECAY = Color3.fromRGB(142, 206, 248)
local SUNRISE_ATMO_DECAY = Color3.fromRGB(246, 146, 124)
local SUNSET_ATMO_DECAY = Color3.fromRGB(232, 132, 98)
local NIGHT_ATMO_DECAY = Color3.fromRGB(26, 42, 86)

WorldCycleMath.SUNRISE_WATER_TINT = Color3.fromRGB(255, 208, 176)
WorldCycleMath.SUNSET_WATER_TINT = Color3.fromRGB(255, 198, 156)
WorldCycleMath.NIGHT_WATER_TINT = Color3.fromRGB(24, 58, 112)

-- Audited pure skybox texture packs (zero scripts, CelestialBodiesShown = true everywhere so the real moving Sun & Moon glide smoothly!)
-- Sunrise & Day both use the classic coastal rocky-mountains skybox (4524901329..4524901978) tinted warmly by Atmosphere/SunRays/Clouds!
WorldCycleMath.SKY_PACKS = {
	Sunrise = {
		Bk = "rbxassetid://4524901329",
		Dn = "rbxassetid://4524901421",
		Ft = "rbxassetid://4524901557",
		Lf = "rbxassetid://4524901687",
		Rt = "rbxassetid://4524901829",
		Up = "rbxassetid://4524901978",
		CelestialBodiesShown = true,
		SunAngularSize = 17,
		MoonAngularSize = 12,
		StarCount = 1400,
	},
	Day = {
		Bk = "rbxassetid://4524901329",
		Dn = "rbxassetid://4524901421",
		Ft = "rbxassetid://4524901557",
		Lf = "rbxassetid://4524901687",
		Rt = "rbxassetid://4524901829",
		Up = "rbxassetid://4524901978",
		CelestialBodiesShown = true,
		SunAngularSize = 14,
		MoonAngularSize = 11,
		StarCount = 3200,
	},
	-- Seamless starry Night Tide sky dome (vivid moon + 3,800 stars!)
	Night = {
		Bk = "rbxassetid://6444884337",
		Dn = "rbxassetid://6444884785",
		Ft = "rbxassetid://6444884337",
		Lf = "rbxassetid://6444884337",
		Rt = "rbxassetid://6444884337",
		Up = "rbxassetid://6412503613",
		CelestialBodiesShown = true,
		SunAngularSize = 13,
		MoonAngularSize = 15,
		StarCount = 3800,
	},
} :: { [SkyPhase]: SkyPack }

local DAY_START_HOUR = 5.2
local DAY_END_HOUR = 18.6
local DAY_SPAN_HOURS = DAY_END_HOUR - DAY_START_HOUR -- 13.4 continuous hours
local NIGHT_SPAN_HOURS = 24.0 - DAY_SPAN_HOURS -- 10.6 continuous hours

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / math.max(1e-5, edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Pure continuous cycle state calculator for any elapsed seconds in the 10-minute cycle.
function WorldCycleMath.computeCycleState(elapsedSeconds: number): CycleState
	local dayDur = RetentionConfig.NightTide.dayDurationSeconds
	local nightDur = RetentionConfig.NightTide.nightDurationSeconds
	local totalDur = math.max(1, dayDur + nightDur)
	local t = elapsedSeconds % totalDur

	local isNight = (t >= dayDur)
	local phaseRemaining: number
	local clockTime: number

	if not isNight then
		local dayFrac = t / math.max(1, dayDur)
		clockTime = DAY_START_HOUR + dayFrac * DAY_SPAN_HOURS -- Smooth 5.2 -> 18.6
		phaseRemaining = dayDur - t
	else
		local nightElapsed = t - dayDur
		local nightFrac = nightElapsed / math.max(1, nightDur)
		clockTime = (DAY_END_HOUR + nightFrac * NIGHT_SPAN_HOURS) % 24 -- Smooth 18.6 -> 24/0 -> 5.2
		phaseRemaining = nightDur - nightElapsed
	end

	-- Smooth continuous Sunrise (4.4 -> 7.6, peak at 5.8) & Sunset (15.8 -> 19.6, peak at 18.2) blends!
	local sunriseBlend: number
	if clockTime >= 4.4 and clockTime < 5.8 then
		sunriseBlend = smoothstep(4.4, 5.8, clockTime)
	elseif clockTime >= 5.8 and clockTime <= 7.8 then
		sunriseBlend = 1 - smoothstep(5.8, 7.8, clockTime)
	else
		sunriseBlend = 0
	end

	local sunsetBlend: number
	if clockTime >= 15.8 and clockTime < 18.3 then
		sunsetBlend = smoothstep(15.8, 18.3, clockTime)
	elseif clockTime >= 18.3 and clockTime <= 19.7 then
		sunsetBlend = 1 - smoothstep(18.3, 19.7, clockTime)
	else
		sunsetBlend = 0
	end

	-- Continuous night factor (0 during full day, 1 during full night, smooth twilight ramps across 18.0..19.7 & 4.2..5.8)
	local nightFactor: number
	if clockTime >= 5.8 and clockTime <= 18.0 then
		nightFactor = 0
	elseif clockTime > 18.0 and clockTime < 19.7 then
		nightFactor = smoothstep(18.0, 19.7, clockTime)
	elseif clockTime > 4.2 and clockTime < 5.8 then
		nightFactor = 1 - smoothstep(4.2, 5.8, clockTime)
	else
		nightFactor = 1
	end

	-- Blend Day <-> Night base, then tint smoothly with Sunrise & Sunset palettes!
	local ambient = DAY_AMBIENT:Lerp(NIGHT_AMBIENT, nightFactor)
	local outdoor = DAY_OUTDOOR:Lerp(NIGHT_OUTDOOR, nightFactor)
	local cloudColor = DAY_CLOUD_COLOR:Lerp(NIGHT_CLOUD_COLOR, nightFactor)
	local atmoColor = DAY_ATMO_COLOR:Lerp(NIGHT_ATMO_COLOR, nightFactor)
	local atmoDecay = DAY_ATMO_DECAY:Lerp(NIGHT_ATMO_DECAY, nightFactor)

	if sunriseBlend > 0.001 then
		ambient = ambient:Lerp(SUNRISE_AMBIENT, sunriseBlend)
		outdoor = outdoor:Lerp(SUNRISE_OUTDOOR, sunriseBlend)
		cloudColor = cloudColor:Lerp(SUNRISE_CLOUD_COLOR, sunriseBlend)
		atmoColor = atmoColor:Lerp(SUNRISE_ATMO_COLOR, sunriseBlend)
		atmoDecay = atmoDecay:Lerp(SUNRISE_ATMO_DECAY, sunriseBlend)
	end
	if sunsetBlend > 0.001 then
		ambient = ambient:Lerp(SUNSET_AMBIENT, sunsetBlend)
		outdoor = outdoor:Lerp(SUNSET_OUTDOOR, sunsetBlend)
		cloudColor = cloudColor:Lerp(SUNSET_CLOUD_COLOR, sunsetBlend)
		atmoColor = atmoColor:Lerp(SUNSET_ATMO_COLOR, sunsetBlend)
		atmoDecay = atmoDecay:Lerp(SUNSET_ATMO_DECAY, sunsetBlend)
	end

	local brightness = 1.75 - 0.90 * nightFactor - 0.25 * sunsetBlend - 0.16 * sunriseBlend
	local exposure = -0.18 - 0.10 * nightFactor
	local sunRaysIntensity = math.max(0.02, 0.08 * (1 - nightFactor) + 0.09 * sunriseBlend + 0.06 * sunsetBlend)
	local atmoGlare = 0.10 + 0.24 * sunriseBlend + 0.18 * sunsetBlend
	local sunAngularSize = 14 + 3.5 * sunriseBlend + 1.5 * sunsetBlend

	local skyPhase: SkyPhase
	if clockTime >= 4.9 and clockTime < 7.6 then
		skyPhase = "Sunrise"
	elseif clockTime >= 7.6 and clockTime < 18.2 then
		skyPhase = "Day"
	else
		skyPhase = "Night"
	end

	return {
		isNight = isNight,
		phaseRemaining = phaseRemaining,
		clockTime = clockTime,
		sunriseBlend = sunriseBlend,
		sunsetBlend = sunsetBlend,
		skyPhase = skyPhase,
		ambient = ambient,
		outdoorAmbient = outdoor,
		brightness = brightness,
		exposure = exposure,
		cloudColor = cloudColor,
		atmoColor = atmoColor,
		atmoDecay = atmoDecay,
		atmoGlare = atmoGlare,
		sunRaysIntensity = sunRaysIntensity,
		sunAngularSize = sunAngularSize,
	}
end

return WorldCycleMath
