--!strict

-- 10-Minute Day / Night Tide world cycle (Retention Plan §5):
-- 7 minutes bright sunny Day + warm sunset -> 3 minutes vivid starry Night Tide.
-- During Night Tide: 3 Night Glow Fish join catch pools & Nets haul 1.5x faster!

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RetentionConfig = require(Shared.Config.Retention)

export type CycleState = {
	isNight: boolean,
	phaseRemaining: number,
	clockTime: number,
	sunsetBlend: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	brightness: number,
	cloudColor: Color3,
	atmoColor: Color3,
	atmoDecay: Color3,
	sunRaysIntensity: number,
}

local WorldCycleService = {}

local DAY_AMBIENT = Color3.fromRGB(94, 106, 124)
local DAY_OUTDOOR = Color3.fromRGB(114, 128, 148)
local SUNSET_AMBIENT = Color3.fromRGB(132, 92, 80)
local SUNSET_OUTDOOR = Color3.fromRGB(178, 118, 86)
local NIGHT_AMBIENT = Color3.fromRGB(46, 62, 104)
local NIGHT_OUTDOOR = Color3.fromRGB(56, 78, 126)

local DAY_CLOUD_COLOR = Color3.fromRGB(255, 252, 246)
local SUNSET_CLOUD_COLOR = Color3.fromRGB(255, 198, 148)
local NIGHT_CLOUD_COLOR = Color3.fromRGB(116, 144, 196)

local DAY_ATMO_COLOR = Color3.fromRGB(202, 234, 255)
local SUNSET_ATMO_COLOR = Color3.fromRGB(255, 194, 148)
local NIGHT_ATMO_COLOR = Color3.fromRGB(56, 86, 146)

local DAY_ATMO_DECAY = Color3.fromRGB(142, 206, 248)
local SUNSET_ATMO_DECAY = Color3.fromRGB(232, 132, 98)
local NIGHT_ATMO_DECAY = Color3.fromRGB(26, 42, 86)

local SUNSET_WATER_TINT = Color3.fromRGB(255, 198, 156)
local NIGHT_WATER_TINT = Color3.fromRGB(24, 58, 112)

-- Audited pure skybox texture sets (zero third-party scripts!)
local DAY_SKY_TEXTURES = {
	Bk = "rbxassetid://4524901329",
	Dn = "rbxassetid://4524901421",
	Ft = "rbxassetid://4524901557",
	Lf = "rbxassetid://4524901687",
	Rt = "rbxassetid://4524901829",
	Up = "rbxassetid://4524901978",
	CelestialBodiesShown = false, -- Day coastal skybox already has a baked sun (prevents 2 suns!)
	SunAngularSize = 14,
	MoonAngularSize = 11,
	StarCount = 3200,
}

-- Seamless vivid starry night sky (zero cube-corner seams, pairs with indigo Atmosphere + Moon + 3,600 stars!)
local NIGHT_SKY_TEXTURES = {
	Bk = "rbxassetid://6444884337",
	Dn = "rbxassetid://6444884785",
	Ft = "rbxassetid://6444884337",
	Lf = "rbxassetid://6444884337",
	Rt = "rbxassetid://6444884337",
	Up = "rbxassetid://6412503613",
	CelestialBodiesShown = true,
	SunAngularSize = 11,
	MoonAngularSize = 15,
	StarCount = 3800,
}

local cycleStartTime = os.clock()
local lastAppliedSkyNight: boolean? = nil

-- Pure testable state calculator for any elapsed time (seconds) in the cycle.
function WorldCycleService.computeCycleState(elapsedSeconds: number): CycleState
	local dayDur = RetentionConfig.NightTide.dayDurationSeconds
	local nightDur = RetentionConfig.NightTide.nightDurationSeconds
	local totalDur = math.max(1, dayDur + nightDur)
	local t = elapsedSeconds % totalDur

	if t < dayDur then
		local dayFrac = t / math.max(1, dayDur)
		local clockTime = 8.0 + dayFrac * 9.8 -- 8:00 AM -> 5:48 PM sunset
		local sunsetBlend = math.clamp((dayFrac - 0.80) / 0.20, 0, 1)
		return {
			isNight = false,
			phaseRemaining = dayDur - t,
			clockTime = clockTime,
			sunsetBlend = sunsetBlend,
			ambient = DAY_AMBIENT:Lerp(SUNSET_AMBIENT, sunsetBlend),
			outdoorAmbient = DAY_OUTDOOR:Lerp(SUNSET_OUTDOOR, sunsetBlend),
			brightness = 1.75 - 0.40 * sunsetBlend,
			cloudColor = DAY_CLOUD_COLOR:Lerp(SUNSET_CLOUD_COLOR, sunsetBlend),
			atmoColor = DAY_ATMO_COLOR:Lerp(SUNSET_ATMO_COLOR, sunsetBlend),
			atmoDecay = DAY_ATMO_DECAY:Lerp(SUNSET_ATMO_DECAY, sunsetBlend),
			sunRaysIntensity = 0.08 + 0.05 * sunsetBlend,
		}
	else
		local nightElapsed = t - dayDur
		local nightFrac = nightElapsed / math.max(1, nightDur)
		-- 19.2 (7:12 PM) -> 24.0 -> 4.6 (4:36 AM)
		local rawHour = 19.2 + nightFrac * 9.4
		local clockTime = rawHour % 24
		return {
			isNight = true,
			phaseRemaining = nightDur - nightElapsed,
			clockTime = clockTime,
			sunsetBlend = 0,
			ambient = NIGHT_AMBIENT,
			outdoorAmbient = NIGHT_OUTDOOR,
			brightness = 0.85,
			cloudColor = NIGHT_CLOUD_COLOR,
			atmoColor = NIGHT_ATMO_COLOR,
			atmoDecay = NIGHT_ATMO_DECAY,
			sunRaysIntensity = 0.02,
		}
	end
end

function WorldCycleService.isNightTide(): boolean
	return workspace:GetAttribute("IsNightTide") == true
end

local function syncSkyTextures(isNight: boolean)
	if lastAppliedSkyNight == isNight then
		return
	end
	lastAppliedSkyNight = isNight
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Name = "HarborSky"
		sky.Parent = Lighting
	end
	local pack = if isNight then NIGHT_SKY_TEXTURES else DAY_SKY_TEXTURES
	sky.SkyboxBk = pack.Bk
	sky.SkyboxDn = pack.Dn
	sky.SkyboxFt = pack.Ft
	sky.SkyboxLf = pack.Lf
	sky.SkyboxRt = pack.Rt
	sky.SkyboxUp = pack.Up
	sky.CelestialBodiesShown = pack.CelestialBodiesShown
	sky.SunAngularSize = pack.SunAngularSize
	sky.MoonAngularSize = pack.MoonAngularSize
	sky.StarCount = pack.StarCount
end

local function applyState(st: CycleState)
	workspace:SetAttribute("IsNightTide", st.isNight)
	workspace:SetAttribute("NightTideRemaining", math.max(0, math.ceil(st.phaseRemaining)))
	workspace:SetAttribute("SunsetBlend", st.sunsetBlend)
	Lighting.ClockTime = st.clockTime
	Lighting.Ambient = st.ambient
	Lighting.OutdoorAmbient = st.outdoorAmbient
	Lighting.Brightness = st.brightness
	Lighting.ExposureCompensation = if st.isNight then -0.28 else -0.18

	syncSkyTextures(st.isNight)

	-- Harmonize Atmosphere Color & Decay (never touch Density/Haze so client Deep Ocean horizon mist stays untouched!)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		atmo.Color = st.atmoColor
		atmo.Decay = st.atmoDecay
	end

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		sunRays.Intensity = st.sunRaysIntensity
	end

	-- Volumetric coastal clouds across the entire 5400x5400 sky dome
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	local clouds = if terrain then terrain:FindFirstChildOfClass("Clouds") else nil
	if clouds then
		clouds.Color = st.cloudColor
	end

	-- Match Harbor overhead BlockyClouds to Day / Sunset / Night Tide
	local hw = workspace:FindFirstChild("HarborWorld")
	local blockyClouds = if hw then hw:FindFirstChild("BlockyClouds") else nil
	if blockyClouds then
		for _, d in ipairs(blockyClouds:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Color = st.cloudColor
			end
		end
	end

	-- Subtle time-of-day water tinting (warm golden-teal at Sunset, deep moonlit navy at Night Tide)
	for _, wp in ipairs(CollectionService:GetTagged("HarborWaterSurface")) do
		if wp:IsA("BasePart") then
			local dayCol = wp:GetAttribute("DayWaterColor")
			local baseCol = if typeof(dayCol) == "Color3" then dayCol else wp.Color
			if st.isNight then
				wp.Color = baseCol:Lerp(NIGHT_WATER_TINT, 0.45)
			elseif st.sunsetBlend > 0.01 then
				wp.Color = baseCol:Lerp(SUNSET_WATER_TINT, 0.22 * st.sunsetBlend)
			else
				wp.Color = baseCol
			end
		end
	end
end

local function tunePostProcessing()
	-- Balanced cozy harbor daylight: prevents washed-out white stalls/shops/boardwalk!
	Lighting.ExposureCompensation = -0.18
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.45
	for _, c in ipairs(Lighting:GetChildren()) do
		if c:IsA("BloomEffect") then
			c.Intensity = 0.06
			c.Threshold = 2.2
			c.Size = 12
		elseif c:IsA("ColorCorrectionEffect") then
			c.Brightness = -0.02
			c.Contrast = 0.05
			c.Saturation = 0.10
		end
	end
end

function WorldCycleService.Init()
	cycleStartTime = os.clock()
	tunePostProcessing()
	applyState(WorldCycleService.computeCycleState(0))
end

function WorldCycleService.Start()
	task.spawn(function()
		while true do
			local forceNight = workspace:GetAttribute("_DebugForceNightTide")
			local elapsed = if forceNight == true
				then RetentionConfig.NightTide.dayDurationSeconds + 60
				elseif forceNight == false then 120
				else os.clock() - cycleStartTime
			local st = WorldCycleService.computeCycleState(elapsed)
			applyState(st)
			task.wait(1)
		end
	end)
end

return WorldCycleService
