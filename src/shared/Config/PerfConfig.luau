--!strict

-- Centralized 4-Tier Graphics & Performance Configuration:
-- • Tier 0 = "Ultra"  (Opt-in flagship PC: full shadows, SunRays, Bloom, DOF, ColorCorr, Clouds, Glass)
-- • Tier 1 = "High"   (PC Default: shadows, Bloom, ColorCorr, Clouds, own Glass, no DOF/SunRays)
-- • Tier 2 = "Medium" (Mobile/Touch Auto-Default: balanced soft lighting, Clouds, SmoothPlastic, tighter LOD)
-- • Tier 3 = "Max"    (UI "LOW" — Low-end mobile: all PostFX & Clouds off, essential weather fog, strict culling)

export type PerfMode = "Ultra" | "High" | "Medium" | "Max"

export type TierSpec = {
	tier: number,
	mode: PerfMode,
	label: string,
	globalShadows: boolean,
	sunRays: boolean,
	bloom: boolean,
	clouds: boolean,
	dof: boolean,
	colorCorr: boolean,
	skyInterval: number,
	atmoScale: number,
	waterWaveScale: number,
	waterReflScale: number,
	waterScrollDiv: number,
	waterScrollDist: number,
	dioramaAnimDist: number,
	maxDynamicLights: number,
	lightMaxDist: number,
	boatLightDist: number,
	boatNearDist: number,
	boatFarDist: number,
	boatFxScale: number,
	boatWaveSamples: number,
	sharkCullDist: number,
	effectsMaxDist: number,
	ownSwimmers: number,
	neighborSwimmers: number,
	ownDisplayFish: number,
	neighborDisplayFish: number,
	neighborPlotCullDist: number,
	neighborGlass: boolean,
	ownGlass: boolean,
	oceanWaveCount: number,
	bagRenderCap: number,
	aqRenderCap: number,
	pauseNeighborStallFloaters: boolean,
}

local PerfConfig = {}

PerfConfig.Modes = { "Ultra", "High", "Medium", "Max" } :: { PerfMode }

PerfConfig.ModeToTier = {
	Ultra = 0,
	High = 1,
	Medium = 2,
	Max = 3,
	Low = 3,
} :: { [string]: number }

PerfConfig.TierToMode = {
	[0] = "Ultra",
	[1] = "High",
	[2] = "Medium",
	[3] = "Max",
} :: { [number]: PerfMode }

PerfConfig.TierLabels = {
	[0] = "ULTRA",
	[1] = "HIGH",
	[2] = "MEDIUM",
	[3] = "LOW",
} :: { [number]: string }

PerfConfig.Tiers = {
	[0] = {
		tier = 0,
		mode = "Ultra",
		label = "ULTRA",
		globalShadows = true,
		sunRays = true,
		bloom = true,
		clouds = true,
		dof = true,
		colorCorr = true,
		skyInterval = 0.10,
		atmoScale = 1.0,
		waterWaveScale = 1.0,
		waterReflScale = 1.0,
		waterScrollDiv = 1,
		waterScrollDist = 480,
		dioramaAnimDist = 220,
		maxDynamicLights = 28,
		lightMaxDist = 175,
		boatLightDist = 200,
		boatNearDist = 140,
		boatFarDist = 280,
		boatFxScale = 1.0,
		boatWaveSamples = 5,
		sharkCullDist = 340,
		effectsMaxDist = 110,
		ownSwimmers = 14,
		neighborSwimmers = 10,
		ownDisplayFish = 12,
		neighborDisplayFish = 10,
		neighborPlotCullDist = 420,
		neighborGlass = true,
		ownGlass = true,
		oceanWaveCount = 42,
		bagRenderCap = 60,
		aqRenderCap = 48,
		pauseNeighborStallFloaters = false,
	},
	[1] = {
		tier = 1,
		mode = "High",
		label = "HIGH",
		globalShadows = true,
		sunRays = false,
		bloom = true,
		clouds = true,
		dof = false,
		colorCorr = true,
		skyInterval = 0.16,
		atmoScale = 0.95,
		waterWaveScale = 0.80,
		waterReflScale = 0.85,
		waterScrollDiv = 2,
		waterScrollDist = 340,
		dioramaAnimDist = 165,
		maxDynamicLights = 16,
		lightMaxDist = 120,
		boatLightDist = 145,
		boatNearDist = 110,
		boatFarDist = 210,
		boatFxScale = 0.70,
		boatWaveSamples = 5,
		sharkCullDist = 280,
		effectsMaxDist = 85,
		ownSwimmers = 14,
		neighborSwimmers = 6,
		ownDisplayFish = 12,
		neighborDisplayFish = 6,
		neighborPlotCullDist = 260,
		neighborGlass = false,
		ownGlass = true,
		oceanWaveCount = 24,
		bagRenderCap = 48,
		aqRenderCap = 36,
		pauseNeighborStallFloaters = false,
	},
	[2] = {
		tier = 2,
		mode = "Medium",
		label = "MEDIUM",
		globalShadows = false,
		sunRays = false,
		bloom = false,
		clouds = true,
		dof = false,
		colorCorr = false,
		skyInterval = 0.25,
		atmoScale = 0.88,
		waterWaveScale = 0.55,
		waterReflScale = 0.55,
		waterScrollDiv = 3,
		waterScrollDist = 240,
		dioramaAnimDist = 115,
		maxDynamicLights = 8,
		lightMaxDist = 80,
		boatLightDist = 100,
		boatNearDist = 80,
		boatFarDist = 150,
		boatFxScale = 0.40,
		boatWaveSamples = 1,
		sharkCullDist = 210,
		effectsMaxDist = 55,
		ownSwimmers = 10,
		neighborSwimmers = 3,
		ownDisplayFish = 8,
		neighborDisplayFish = 3,
		neighborPlotCullDist = 145,
		neighborGlass = false,
		ownGlass = false,
		oceanWaveCount = 12,
		bagRenderCap = 30,
		aqRenderCap = 24,
		pauseNeighborStallFloaters = true,
	},
	[3] = {
		tier = 3,
		mode = "Max",
		label = "LOW",
		globalShadows = false,
		sunRays = false,
		bloom = false,
		clouds = false,
		dof = false,
		colorCorr = false,
		skyInterval = 0.50,
		atmoScale = 0.75,
		waterWaveScale = 0.25,
		waterReflScale = 0.30,
		waterScrollDiv = 4,
		waterScrollDist = 160,
		dioramaAnimDist = 75,
		maxDynamicLights = 4,
		lightMaxDist = 55,
		boatLightDist = 65,
		boatNearDist = 55,
		boatFarDist = 100,
		boatFxScale = 0.20,
		boatWaveSamples = 1,
		sharkCullDist = 150,
		effectsMaxDist = 32,
		ownSwimmers = 6,
		neighborSwimmers = 0,
		ownDisplayFish = 6,
		neighborDisplayFish = 0,
		neighborPlotCullDist = 85,
		neighborGlass = false,
		ownGlass = false,
		oceanWaveCount = 0,
		bagRenderCap = 18,
		aqRenderCap = 14,
		pauseNeighborStallFloaters = true,
	},
} :: { [number]: TierSpec }

function PerfConfig.normalizeMode(raw: any): PerfMode
	if raw == "Ultra" then
		return "Ultra"
	elseif raw == "High" then
		return "High"
	elseif raw == "Medium" then
		return "Medium"
	elseif raw == "Max" or raw == "Low" then
		return "Max"
	end
	return "High"
end

function PerfConfig.modeToTier(raw: any): number
	if type(raw) == "string" and PerfConfig.ModeToTier[raw] ~= nil then
		return PerfConfig.ModeToTier[raw]
	end
	return 1
end

function PerfConfig.tierToMode(tier: number): PerfMode
	local clamped = math.clamp(math.floor(tonumber(tier) or 1), 0, 3)
	return PerfConfig.TierToMode[clamped] or "High"
end

function PerfConfig.getTier(player: Player?): number
	if player then
		local attrTier = player:GetAttribute("PerfTier")
		if type(attrTier) == "number" then
			return math.clamp(math.floor(attrTier), 0, 3)
		end
		local attrMode = player:GetAttribute("PerfMode")
		if type(attrMode) == "string" and PerfConfig.ModeToTier[attrMode] ~= nil then
			return PerfConfig.ModeToTier[attrMode]
		end
		if player:GetAttribute("LowVfxMode") == true then
			return 3
		end
	end
	return 1
end

function PerfConfig.getSpec(tierOrPlayer: (number | Player)?): TierSpec
	local tier = 1
	if typeof(tierOrPlayer) == "Instance" and tierOrPlayer:IsA("Player") then
		tier = PerfConfig.getTier(tierOrPlayer)
	elseif type(tierOrPlayer) == "number" then
		tier = math.clamp(math.floor(tierOrPlayer), 0, 3)
	end
	return PerfConfig.Tiers[tier] or PerfConfig.Tiers[1]
end

return PerfConfig
