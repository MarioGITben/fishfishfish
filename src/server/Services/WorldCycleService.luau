--!strict

-- 10-Minute Day / Night Tide world cycle (Retention Plan §5):
-- 7 minutes bright sunny Day + warm sunset -> 3 minutes vivid starry Night Tide.
-- During Night Tide: 3 Night Glow Fish join catch pools & Nets haul 1.5x faster!

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RetentionConfig = require(Shared.Config.Retention)

export type CycleState = {
	isNight: boolean,
	phaseRemaining: number,
	clockTime: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	brightness: number,
}

local WorldCycleService = {}

local DAY_AMBIENT = Color3.fromRGB(94, 106, 124)
local DAY_OUTDOOR = Color3.fromRGB(114, 128, 148)
local SUNSET_AMBIENT = Color3.fromRGB(132, 92, 80)
local SUNSET_OUTDOOR = Color3.fromRGB(178, 118, 86)
local NIGHT_AMBIENT = Color3.fromRGB(68, 88, 138)
local NIGHT_OUTDOOR = Color3.fromRGB(78, 104, 162)

local cycleStartTime = os.clock()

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
			ambient = DAY_AMBIENT:Lerp(SUNSET_AMBIENT, sunsetBlend),
			outdoorAmbient = DAY_OUTDOOR:Lerp(SUNSET_OUTDOOR, sunsetBlend),
			brightness = 1.75 - 0.40 * sunsetBlend,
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
			ambient = NIGHT_AMBIENT,
			outdoorAmbient = NIGHT_OUTDOOR,
			brightness = 1.25,
		}
	end
end

function WorldCycleService.isNightTide(): boolean
	return workspace:GetAttribute("IsNightTide") == true
end

local function applyState(st: CycleState)
	workspace:SetAttribute("IsNightTide", st.isNight)
	workspace:SetAttribute("NightTideRemaining", math.max(0, math.ceil(st.phaseRemaining)))
	Lighting.ClockTime = st.clockTime
	Lighting.Ambient = st.ambient
	Lighting.OutdoorAmbient = st.outdoorAmbient
	Lighting.Brightness = st.brightness
end

local function tunePostProcessing()
	-- Balanced cozy harbor daylight: prevents washed-out white stalls/shops/boardwalk!
	Lighting.ExposureCompensation = -0.18
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.45
	for _, c in ipairs(Lighting:GetChildren()) do
		if c:IsA("BloomEffect") then
			c.Intensity = 0.08
			c.Threshold = 2.0
			c.Size = 14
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
			local st = WorldCycleService.computeCycleState(os.clock() - cycleStartTime)
			applyState(st)
			task.wait(1)
		end
	end)
end

return WorldCycleService
