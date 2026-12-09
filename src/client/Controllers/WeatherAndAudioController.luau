--!strict

-- Dynamic Weather VFX, Realistic Terrain Wave Response, Cozy Adaptive Music & Coastal Soundscape:
-- • Camera-attached lightweight Rain/Wind/Splash emitters scaled cleanly by PerfTier (0=High, 1=Medium, 2=Max).
-- • Smooth Terrain.WaterWaveSize / WaterWaveSpeed / WaterReflectance / WaterColor modulation (including Messina Straits current swell!).
-- • Gentle Storm lightning exposure pulse + rolling ProSoundEffects thunder.
-- • Adaptive HarborMusicGroup (Day / Night / Rain & Storm playlists) with 3.0s crossfades & Settings volume control.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.Audio)
local WeatherConfig = require(Shared.Config.Weather)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)

local localPlayer = Players.LocalPlayer

local WeatherAndAudioController = {}

local BASE_OCEAN_COLOR = Color3.fromRGB(26, 148, 198)

local function getPerfTier(): number
	if not localPlayer then
		return 0
	end
	return math.clamp(math.floor(tonumber(localPlayer:GetAttribute("PerfTier")) or (if localPlayer:GetAttribute("LowVfxMode") == true then 2 else 0)), 0, 2)
end

local function createCameraWeatherRig(): (Part, Part, ParticleEmitter, ParticleEmitter, ParticleEmitter)
	local existing = workspace:FindFirstChild("ClientWeatherRig")
	if existing then
		existing:Destroy()
	end
	local existingSplash = workspace:FindFirstChild("ClientRainSplashRig")
	if existingSplash then
		existingSplash:Destroy()
	end

	local rig = Instance.new("Part")
	rig.Name = "ClientWeatherRig"
	rig.Size = Vector3.new(32, 1, 32)
	rig.Transparency = 1
	rig.Anchored = true
	rig.CanCollide = false
	rig.CanQuery = false
	rig.CanTouch = false
	rig.CastShadow = false
	rig.Parent = workspace

	local splashRig = Instance.new("Part")
	splashRig.Name = "ClientRainSplashRig"
	splashRig.Size = Vector3.new(28, 0.5, 28)
	splashRig.Transparency = 1
	splashRig.Anchored = true
	splashRig.CanCollide = false
	splashRig.CanQuery = false
	splashRig.CanTouch = false
	splashRig.CastShadow = false
	splashRig.Parent = workspace

	-- 1. Crisp slanted Rain streaks (clearly visible against both bright sky & dark storm fog!)
	local rain = Instance.new("ParticleEmitter")
	rain.Name = "WeatherRain"
	rain.Texture = "rbxasset://textures/whiteSquare.png"
	rain.Color = ColorSequence.new(Color3.fromRGB(224, 240, 255))
	rain.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.85, 0.24),
		NumberSequenceKeypoint.new(1, 1),
	})
	rain.Size = NumberSequence.new(0.28)
	rain.Squash = NumberSequence.new(2.8)
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Speed = NumberRange.new(36, 48)
	rain.Lifetime = NumberRange.new(0.60, 0.85)
	rain.SpreadAngle = Vector2.new(5, 5)
	rain.Acceleration = Vector3.new(2, -12, 0)
	rain.Rate = 0
	rain.LightEmission = 0.50
	rain.Parent = rig

	-- 2. Graceful horizontal Windy breeze streaks
	local wind = Instance.new("ParticleEmitter")
	wind.Name = "WeatherWind"
	wind.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wind.Color = ColorSequence.new(Color3.fromRGB(224, 242, 255))
	wind.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.80),
		NumberSequenceKeypoint.new(0.75, 0.85),
		NumberSequenceKeypoint.new(1, 1),
	})
	wind.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.9),
		NumberSequenceKeypoint.new(1, 0.35),
	})
	wind.Squash = NumberSequence.new(-1.6)
	wind.Orientation = Enum.ParticleOrientation.VelocityParallel
	wind.EmissionDirection = Enum.NormalId.Right
	wind.Speed = NumberRange.new(26, 38)
	wind.Lifetime = NumberRange.new(0.8, 1.3)
	wind.SpreadAngle = Vector2.new(10, 10)
	wind.Rate = 0
	wind.LightEmission = 0.20
	wind.Parent = rig

	-- 3. Crisp ground/water-level raindrop impact splashes
	local splash = Instance.new("ParticleEmitter")
	splash.Name = "WeatherRainSplash"
	splash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	splash.Color = ColorSequence.new(Color3.fromRGB(224, 245, 255))
	splash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	splash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(1, 0.42),
	})
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Speed = NumberRange.new(4, 8)
	splash.Lifetime = NumberRange.new(0.22, 0.36)
	splash.SpreadAngle = Vector2.new(40, 40)
	splash.LightEmission = 0.35
	splash.Rate = 0
	splash.Parent = splashRig

	return rig, splashRig, rain, wind, splash
end

function WeatherAndAudioController.Init()
	local rig, splashRig, rainEm, windEm, splashEm = createCameraWeatherRig()

	-- Dedicated Music SoundGroup (separate from HarborSfxGroup!)
	local musicGroup = SoundService:FindFirstChild("HarborMusicGroup") :: SoundGroup?
	if not musicGroup then
		musicGroup = Instance.new("SoundGroup")
		musicGroup.Name = "HarborMusicGroup"
		musicGroup.Volume = 1.0
		musicGroup.Parent = SoundService
	end

	local ambFolder = SoundService:FindFirstChild("HarborCoastalAmbience")
	if ambFolder then
		ambFolder:Destroy()
	end
	ambFolder = Instance.new("Folder")
	ambFolder.Name = "HarborCoastalAmbience"
	ambFolder.Parent = SoundService

	local function makeLoopSound(name: string, id: string, speed: number, group: SoundGroup?): Sound
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = id
		s.Looped = true
		s.Volume = 0
		s.PlaybackSpeed = speed
		if group then
			s.SoundGroup = group
		end
		s.Parent = ambFolder
		pcall(function() s:Play() end)
		return s
	end

	local waveSound = makeLoopSound("OceanWaves", AudioConfig.Ambience.OceanWaves.id, AudioConfig.Ambience.OceanWaves.playbackSpeed, nil)
	local birdSound = makeLoopSound("DayBirds", AudioConfig.Ambience.DayBirds.id, AudioConfig.Ambience.DayBirds.playbackSpeed, nil)
	local windSound = makeLoopSound("CoastalWind", AudioConfig.Ambience.Wind.id, AudioConfig.Ambience.Wind.playbackSpeed, nil)
	local rainSound = makeLoopSound("HarborRain", AudioConfig.Ambience.Rain.id, AudioConfig.Ambience.Rain.playbackSpeed, nil)
	local heavyRainSound = makeLoopSound("StormRain", AudioConfig.Ambience.HeavyRain.id, AudioConfig.Ambience.HeavyRain.playbackSpeed, nil)

	-- Dual-channel Music Player for seamless 3.0s crossfades across Day / Night / Storm
	local musicChannels = {
		Instance.new("Sound"),
		Instance.new("Sound"),
	}
	for i, ch in ipairs(musicChannels) do
		ch.Name = "HarborMusicCh_" .. tostring(i)
		ch.Looped = false
		ch.Volume = 0
		ch.SoundGroup = musicGroup
		ch.Parent = ambFolder
	end

	local activeCh = 1
	local curPlaylistKey = ""
	local trackIdxByKey: { [string]: number } = { Day = 1, Night = 1, Storm = 1 }
	local chTargetVol = { 0, 0 }
	local chCurVol = { 0, 0 }
	local trackBaseVol = { 0.22, 0.22 }

	local function resolvePlaylistKey(): string
		local wId = tostring(workspace:GetAttribute("WeatherId") or "Clear")
		if wId == "Rain" or wId == "Storm" then
			return "Storm"
		end
		if workspace:GetAttribute("IsNightTide") == true then
			return "Night"
		end
		return "Day"
	end

	local function playNextInPlaylist(key: string, advance: boolean)
		local list = AudioConfig.Playlists[key] or AudioConfig.Playlists.Day
		if #list == 0 then
			return
		end
		local idx = trackIdxByKey[key] or 1
		if advance then
			idx = (idx % #list) + 1
		end
		trackIdxByKey[key] = idx
		local track = list[idx]

		local nextCh = if activeCh == 1 then 2 else 1
		local prevCh = activeCh
		activeCh = nextCh

		local s = musicChannels[nextCh]
		s:Stop()
		s.SoundId = track.id
		s.TimePosition = 0
		trackBaseVol[nextCh] = track.volume
		chTargetVol[nextCh] = track.volume
		chTargetVol[prevCh] = 0
		pcall(function() s:Play() end)
	end

	for i, ch in ipairs(musicChannels) do
		ch.Ended:Connect(function()
			if i == activeCh then
				playNextInPlaylist(curPlaylistKey ~= "" and curPlaylistKey or resolvePlaylistKey(), true)
			end
		end)
	end

	-- Start initial daytime track smoothly
	curPlaylistKey = resolvePlaylistKey()
	playNextInPlaylist(curPlaylistKey, false)

	local function checkPlaylistTransition()
		local wanted = resolvePlaylistKey()
		if wanted ~= curPlaylistKey then
			curPlaylistKey = wanted
			playNextInPlaylist(wanted, false)
		end
	end
	workspace:GetAttributeChangedSignal("WeatherId"):Connect(checkPlaylistTransition)
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(checkPlaylistTransition)

	-- Storm Thunder & Soft Lightning Pulse + Shelter Detection state
	local nextThunderAt = os.clock() + 14
	local lightningFlash = 0
	local thunderList = AudioConfig.Ambience.Thunder
	local isSheltered = false
	local shelterAccum = 0
	local shelterParams = RaycastParams.new()
	shelterParams.FilterType = Enum.RaycastFilterType.Exclude
	shelterParams.IgnoreWater = true

	local function checkPlayerSheltered(): boolean
		local char = if localPlayer then localPlayer.Character else nil
		local head = if char then char:FindFirstChild("Head") :: BasePart? else nil
		local cam = workspace.CurrentCamera
		local origin = if head then head.Position + Vector3.new(0, 0.8, 0) elseif cam then cam.CFrame.Position else nil
		if not origin then
			return false
		end
		local excl: { Instance } = { rig, splashRig }
		if char then
			table.insert(excl, char)
		end
		shelterParams.FilterDescendantsInstances = excl
		local curOrigin = origin
		local remaining = 20
		for _ = 1, 5 do
			local hit = workspace:Raycast(curOrigin, Vector3.new(0, remaining, 0), shelterParams)
			if not hit then
				return false
			end
			local inst = hit.Instance
			if inst:IsA("BasePart") then
				if inst.CanCollide and inst.Transparency < 0.95 and (inst.Size.X >= 3.0 or inst.Size.Z >= 3.0) then
					return true
				end
				table.insert(excl, inst)
				shelterParams.FilterDescendantsInstances = excl
				local used = hit.Position.Y - curOrigin.Y + 0.08
				remaining -= used
				if remaining <= 0.5 then
					return false
				end
				curOrigin = hit.Position + Vector3.new(0, 0.08, 0)
			else
				return false
			end
		end
		return false
	end

	local function syncWeatherParticleRates()
		local tier = getPerfTier()
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
		rainEm.Enabled = true
		windEm.Enabled = true
		splashEm.Enabled = true
		local wantRain = if isSheltered then 0 else (wSpec.rainRate[tier] or 0)
		local wantWind = if isSheltered then 0 else (wSpec.windRate[tier] or 0)
		local wantSplash = if isSheltered then 0 else (wSpec.splashRate[tier] or 0)
		if rainEm.Rate ~= wantRain then rainEm.Rate = wantRain end
		if windEm.Rate ~= wantWind then windEm.Rate = wantWind end
		if splashEm.Rate ~= wantSplash then splashEm.Rate = wantSplash end
	end

	workspace:GetAttributeChangedSignal("WeatherId"):Connect(syncWeatherParticleRates)
	if localPlayer then
		localPlayer:GetAttributeChangedSignal("PerfTier"):Connect(syncWeatherParticleRates)
		localPlayer:GetAttributeChangedSignal("LowVfxMode"):Connect(syncWeatherParticleRates)
	end
	syncWeatherParticleRates()

	local function triggerStormLightning()
		lightningFlash = 0.42
		local delaySec = 1.1 + math.random() * 1.4
		task.delay(delaySec, function()
			if tostring(workspace:GetAttribute("WeatherId") or "Clear") ~= "Storm" then
				return
			end
			if SoundService:GetAttribute("_HarborSfxMuted") == true then
				return
			end
			local sndId = thunderList[math.random(1, #thunderList)]
			local th = Instance.new("Sound")
			th.Name = "StormThunder"
			th.SoundId = sndId
			th.Volume = 0.24
			th.PlaybackSpeed = 0.88 + math.random() * 0.22
			th.Parent = ambFolder
			pcall(function() th:Play() end)
			task.delay(14, function()
				if th.Parent then th:Destroy() end
			end)
		end)
	end

	-- Smooth wave & audio controller (~15 Hz for Terrain waves & audio, 30 Hz for camera weather rig)
	local curWaveSize = 0.14
	local curWaveSpeed = 10.0
	local curWaveRefl = 0.85
	local curWaterCol = BASE_OCEAN_COLOR
	local audioAccum = 0

	RunService.Heartbeat:Connect(function(dt)
		local safeDt = math.min(dt, 0.1)
		local tNow = os.clock()
		local tier = getPerfTier()
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))

		-- 1. Keep WeatherCameraRig above camera + Shelter check (~5 Hz)
		shelterAccum += safeDt
		if shelterAccum >= 0.20 then
			shelterAccum = 0
			local nextShelter = checkPlayerSheltered()
			if nextShelter ~= isSheltered then
				isSheltered = nextShelter
				Lighting:SetAttribute("_PlayerSheltered", isSheltered)
			end
		end

		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local isFP = Lighting:GetAttribute("_FirstPersonView") == true
		if camPos then
			local lookFlat = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
			local aheadDist = if isFP then 11 else 7
			local ahead = if lookFlat.Magnitude > 0.01 then lookFlat.Unit * aheadDist else Vector3.zero
			rig.Position = Vector3.new(camPos.X + ahead.X, camPos.Y + 16, camPos.Z + ahead.Z)
			local charNow = if localPlayer then localPlayer.Character else nil
			local hrpNow = if charNow then charNow:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local splashY = if hrpNow then math.max(1.2, hrpNow.Position.Y - 2.3) else math.max(1.2, camPos.Y - 6)
			splashRig.Position = Vector3.new(camPos.X + ahead.X, splashY, camPos.Z + ahead.Z)
		end

		rainEm.Enabled = true
		windEm.Enabled = true
		splashEm.Enabled = true
		rainEm.Acceleration = if wSpec.id == "Storm" then Vector3.new(14, -18, 5) else Vector3.new(2, -12, 0)
		local wantRain = if isSheltered then 0 else (wSpec.rainRate[tier] or 0)
		local wantWind = if isSheltered then 0 else (wSpec.windRate[tier] or 0)
		local wantSplash = if isSheltered then 0 else (wSpec.splashRate[tier] or 0)
		if rainEm.Rate ~= wantRain then rainEm.Rate = wantRain end
		if windEm.Rate ~= wantWind then windEm.Rate = wantWind end
		if splashEm.Rate ~= wantSplash then splashEm.Rate = wantSplash end

		-- Storm lightning decay
		if wSpec.id == "Storm" then
			if tNow >= nextThunderAt then
				local iv = wSpec.thunderIntervalSec or { 12, 22 }
				nextThunderAt = tNow + math.random(iv[1], iv[2])
				triggerStormLightning()
			end
		else
			nextThunderAt = tNow + 10
		end
		if lightningFlash > 0 then
			lightningFlash = math.max(0, lightningFlash - safeDt * 1.7)
			Lighting:SetAttribute("_WeatherLightningFlash", lightningFlash)
		elseif Lighting:GetAttribute("_WeatherLightningFlash") ~= 0 then
			Lighting:SetAttribute("_WeatherLightningFlash", 0)
		end

		-- 2. Audio Crossfades & Terrain Wave Modulation (~15 Hz)
		audioAccum += safeDt
		if audioAccum < 0.066 then
			return
		end
		local stepDt = audioAccum
		audioAccum = 0

		-- Music volume + crossfade
		local musicMuted = SoundService:GetAttribute("_HarborMusicMuted") == true
		local rawMusicVol = SoundService:GetAttribute("_HarborMusicVolume")
		local userMusicMult = if musicMuted then 0 elseif type(rawMusicVol) == "number" then math.clamp(rawMusicVol, 0, 1) else 1.0
		local fadeRate = stepDt / AudioConfig.CROSSFADE_SECONDS
		for i = 1, 2 do
			local target = chTargetVol[i]
			if chCurVol[i] < target then
				chCurVol[i] = math.min(target, chCurVol[i] + fadeRate * trackBaseVol[i])
			elseif chCurVol[i] > target then
				chCurVol[i] = math.max(target, chCurVol[i] - fadeRate * trackBaseVol[i])
			end
			musicChannels[i].Volume = chCurVol[i] * userMusicMult
		end

		-- Coastal & Weather Ambience
		local sfxMuted = SoundService:GetAttribute("_HarborSfxMuted") == true
		local isNight = workspace:GetAttribute("IsNightTide") == true
		local distFromHarbor = 0
		local lpChar = localPlayer and localPlayer.Character
		local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if lpHrp then
			local dx = lpHrp.Position.X - (-134)
			local dz = lpHrp.Position.Z
			distFromHarbor = math.sqrt(dx * dx + dz * dz)
		end
		local deepFrac = math.clamp((distFromHarbor - 420) / 700, 0, 1)
		local wpInt = tonumber(workspace:GetAttribute("_LocalMessinaCurrentIntensity")) or 0
		local samplePos = if lpHrp then lpHrp.Position elseif camPos then camPos else Vector3.new(-134, 6, 0)
		local oceanSample = WhirlpoolMath.sampleOceanWave(samplePos, workspace:GetServerTimeNow(), wSpec.id)
		local seaOpen = oceanSample.openSeaMask
		local seaMessina = oceanSample.messinaMask
		local weatherHMult, _, weatherSMult = WhirlpoolMath.getWeatherWaveScale(wSpec.id)
		local stormAudioBonus = if wSpec.id == "Storm" then 0.14 elseif wSpec.id == "Rain" then 0.08 elseif wSpec.id == "Windy" then 0.04 else 0

		local shelterAudioMult = if isSheltered then 0.35 else 1.0
		local targetWaveVol = if sfxMuted then 0 else (
			AudioConfig.Ambience.OceanWaves.baseVolume
			+ (AudioConfig.Ambience.OceanWaves.deepVolume - AudioConfig.Ambience.OceanWaves.baseVolume) * math.max(deepFrac, seaOpen)
			+ (seaOpen * 0.05 + seaMessina * 0.09 + wpInt * 0.08 + stormAudioBonus * math.max(0.25, seaOpen))
		) * shelterAudioMult
		local targetBirdVol = if sfxMuted or isNight or wSpec.id == "Rain" or wSpec.id == "Storm" then 0 else AudioConfig.Ambience.DayBirds.volume * (1 - deepFrac * 0.85) * shelterAudioMult
		local targetWindVol = (if sfxMuted then 0 elseif wSpec.id == "Storm" then AudioConfig.Ambience.Wind.volume * 1.25 elseif wSpec.id == "Windy" then AudioConfig.Ambience.Wind.volume else (wpInt * 0.06 + seaMessina * 0.04)) * shelterAudioMult
		local targetRainVol = (if sfxMuted or wSpec.id ~= "Rain" then 0 else AudioConfig.Ambience.Rain.volume) * shelterAudioMult
		local targetHeavyRainVol = (if sfxMuted or wSpec.id ~= "Storm" then 0 else AudioConfig.Ambience.HeavyRain.volume) * shelterAudioMult

		local ambLerp = math.min(1, stepDt * 2.2)
		waveSound.Volume += (targetWaveVol - waveSound.Volume) * ambLerp
		birdSound.Volume += (targetBirdVol - birdSound.Volume) * ambLerp
		windSound.Volume += (targetWindVol - windSound.Volume) * ambLerp
		rainSound.Volume += (targetRainVol - rainSound.Volume) * ambLerp
		heavyRainSound.Volume += (targetHeavyRainVol - heavyRainSound.Volume) * ambLerp

		-- Realistic Terrain Water Wave Response (Calm Harbor -> Rolling Open Ocean -> Peak Messina Straits, scaling dynamically in Rain & Storm!)
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			local perfWaveScale = if tier >= 2 then 0.30 elseif tier == 1 then 0.72 else 1.0
			local perfReflScale = if tier >= 2 then 0.30 elseif tier == 1 then 0.70 else 1.0
			local openSeaBoost = seaOpen * (0.14 * weatherHMult)
			local messinaWaveBoost = seaMessina * (0.20 * weatherHMult) + wpInt * 0.14
			local speedBoost = (seaOpen * 5.0 + seaMessina * 6.5 + wpInt * 5.0) * weatherSMult

			local targetWaveSize = math.clamp((wSpec.waveSize + openSeaBoost + messinaWaveBoost) * perfWaveScale, 0.04, 0.88)
			local targetWaveSpeed = math.clamp(wSpec.waveSpeed + speedBoost, 6.0, 28.0)
			local targetRefl = math.clamp(0.85 * wSpec.reflectanceMult * perfReflScale, 0.20, 0.90)
			local targetColor = if wSpec.waterTintBlend > 0.01
				then BASE_OCEAN_COLOR:Lerp(wSpec.waterTint, wSpec.waterTintBlend)
				else BASE_OCEAN_COLOR

			local wLerp = math.min(1, stepDt * 1.8)
			curWaveSize += (targetWaveSize - curWaveSize) * wLerp
			curWaveSpeed += (targetWaveSpeed - curWaveSpeed) * wLerp
			curWaveRefl += (targetRefl - curWaveRefl) * wLerp
			curWaterCol = curWaterCol:Lerp(targetColor, wLerp)

			terrain.WaterWaveSize = curWaveSize
			terrain.WaterWaveSpeed = curWaveSpeed
			terrain.WaterReflectance = curWaveRefl
			terrain.WaterColor = curWaterCol
		end
	end)
end

return WeatherAndAudioController
