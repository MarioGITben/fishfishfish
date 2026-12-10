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
local UIState = require(script.Parent.Parent.UI.UIState)

local localPlayer = Players.LocalPlayer

local WeatherAndAudioController = {}

local BASE_OCEAN_COLOR = Color3.fromRGB(26, 148, 198)

local function getPerfTier(): number
	if not localPlayer then
		return 0
	end
	return math.clamp(math.floor(tonumber(localPlayer:GetAttribute("PerfTier")) or (if localPlayer:GetAttribute("LowVfxMode") == true then 2 else 0)), 0, 2)
end

local function createCameraWeatherRig(): (Part, Part, Part, ParticleEmitter, ParticleEmitter, ParticleEmitter, ParticleEmitter, ParticleEmitter)
	for _, oldName in ipairs({ "ClientWeatherRig", "ClientWeatherFarRig", "ClientRainSplashRig" }) do
		local existing = workspace:FindFirstChild(oldName)
		if existing then
			existing:Destroy()
		end
	end

	local function makeHost(name: string, size: Vector3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = workspace
		return p
	end

	local rig = makeHost("ClientWeatherRig", Vector3.new(20, 1, 20))
	local farRig = makeHost("ClientWeatherFarRig", Vector3.new(48, 1, 48))
	local splashRig = makeHost("ClientRainSplashRig", Vector3.new(28, 0.5, 28))

	-- 1A. Crisp Near Camera Rain Streaks (high-visibility streaks against both bright sky & dark ocean!)
	local rainNear = Instance.new("ParticleEmitter")
	rainNear.Name = "WeatherRainNear"
	rainNear.Texture = "rbxasset://textures/whiteSquare.png"
	rainNear.Color = ColorSequence.new(Color3.fromRGB(224, 242, 255))
	rainNear.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.82, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	rainNear.Size = NumberSequence.new(0.42)
	rainNear.Squash = NumberSequence.new(-2.1)
	rainNear.Orientation = Enum.ParticleOrientation.VelocityParallel
	rainNear.EmissionDirection = Enum.NormalId.Bottom
	rainNear.Speed = NumberRange.new(46, 58)
	rainNear.Lifetime = NumberRange.new(0.48, 0.68)
	rainNear.SpreadAngle = Vector2.new(4, 4)
	rainNear.Acceleration = Vector3.new(4, -14, 0)
	rainNear.Rate = 0
	rainNear.LightEmission = 0.42
	rainNear.Brightness = 1.4
	rainNear.Parent = rig

	-- 1B. Atmospheric Midground Rain Curtain (gives deep downpour sheets across the harbor & sea)
	local rainFar = Instance.new("ParticleEmitter")
	rainFar.Name = "WeatherRainFar"
	rainFar.Texture = "rbxasset://textures/whiteSquare.png"
	rainFar.Color = ColorSequence.new(Color3.fromRGB(198, 224, 248))
	rainFar.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34),
		NumberSequenceKeypoint.new(0.85, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	rainFar.Size = NumberSequence.new(0.52)
	rainFar.Squash = NumberSequence.new(-2.3)
	rainFar.Orientation = Enum.ParticleOrientation.VelocityParallel
	rainFar.EmissionDirection = Enum.NormalId.Bottom
	rainFar.Speed = NumberRange.new(44, 56)
	rainFar.Lifetime = NumberRange.new(0.58, 0.82)
	rainFar.SpreadAngle = Vector2.new(5, 5)
	rainFar.Acceleration = Vector3.new(4, -14, 0)
	rainFar.Rate = 0
	rainFar.LightEmission = 0.28
	rainFar.Parent = farRig

	-- 2. Graceful horizontal Windy breeze streaks
	local wind = Instance.new("ParticleEmitter")
	wind.Name = "WeatherWind"
	wind.Texture = "rbxasset://textures/particles/smoke_main.dds"
	wind.Color = ColorSequence.new(Color3.fromRGB(224, 242, 255))
	wind.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.35, 0.78),
		NumberSequenceKeypoint.new(0.75, 0.84),
		NumberSequenceKeypoint.new(1, 1),
	})
	wind.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.5, 0.95),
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
	wind.Parent = farRig

	-- 3A. Crisp surface-aware raindrop impact splashes
	local splash = Instance.new("ParticleEmitter")
	splash.Name = "WeatherRainSplash"
	splash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	splash.Color = ColorSequence.new(Color3.fromRGB(232, 248, 255))
	splash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(1, 1),
	})
	splash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 0.46),
	})
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Speed = NumberRange.new(5, 9)
	splash.Lifetime = NumberRange.new(0.20, 0.34)
	splash.SpreadAngle = Vector2.new(42, 42)
	splash.LightEmission = 0.40
	splash.Rate = 0
	splash.Parent = splashRig

	-- 3B. Expanding horizontal raindrop water-surface ripples (PerfTier 0/1)
	local ripples = Instance.new("ParticleEmitter")
	ripples.Name = "WeatherWaterRipples"
	ripples.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	ripples.Color = ColorSequence.new(Color3.fromRGB(224, 246, 255))
	ripples.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.26),
		NumberSequenceKeypoint.new(0.55, 0.48),
		NumberSequenceKeypoint.new(1, 1),
	})
	ripples.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(1, 1.05),
	})
	ripples.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	ripples.EmissionDirection = Enum.NormalId.Top
	ripples.Speed = NumberRange.new(0.05, 0.15)
	ripples.Lifetime = NumberRange.new(0.32, 0.48)
	ripples.SpreadAngle = Vector2.new(0, 0)
	ripples.LightEmission = 0.35
	ripples.Rate = 0
	ripples.Parent = splashRig

	return rig, farRig, splashRig, rainNear, rainFar, wind, splash, ripples
end

function WeatherAndAudioController.Init()
	local rig, farRig, splashRig, rainNearEm, rainFarEm, windEm, splashEm, rippleEm = createCameraWeatherRig()

	-- Subtle Storm-only screen-edge rain mist sheen (PerfTier 0 High Graphics, auto-hidden under shelter or modals)
	local stormSheenGui: ScreenGui? = nil
	local stormMistTop: Frame? = nil
	local stormMistBot: Frame? = nil
	local pGui = if localPlayer then localPlayer:FindFirstChildOfClass("PlayerGui") else nil
	if pGui then
		local sg = Instance.new("ScreenGui")
		sg.Name = "HarborStormLensGui"
		sg.ResetOnSpawn = false
		sg.IgnoreGuiInset = true
		sg.DisplayOrder = 1
		sg.Parent = pGui
		stormSheenGui = sg

		local function makeEdgeMist(name: string, pos: UDim2, anchor: Vector2, rot: number): Frame
			local f = Instance.new("Frame")
			f.Name = name
			f.Size = UDim2.new(1, 0, 0.18, 0)
			f.Position = pos
			f.AnchorPoint = anchor
			f.BackgroundColor3 = Color3.fromRGB(178, 214, 244)
			f.BackgroundTransparency = 1
			f.BorderSizePixel = 0
			f.Active = false
			f.Parent = sg
			local grad = Instance.new("UIGradient")
			grad.Rotation = rot
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.72),
				NumberSequenceKeypoint.new(0.55, 0.92),
				NumberSequenceKeypoint.new(1, 1),
			})
			grad.Parent = f
			return f
		end
		stormMistTop = makeEdgeMist("StormMistTop", UDim2.new(0, 0, 0, 0), Vector2.new(0, 0), 90)
		stormMistBot = makeEdgeMist("StormMistBot", UDim2.new(0, 0, 1, 0), Vector2.new(0, 1), -90)
	end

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
		local excl: { Instance } = { rig, farRig, splashRig }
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
		rainNearEm.Enabled = true
		rainFarEm.Enabled = true
		windEm.Enabled = true
		splashEm.Enabled = true
		rippleEm.Enabled = true
		local totalRain = if isSheltered then 0 else (wSpec.rainRate[tier] or 0)
		local wantNear = if tier >= 2 then totalRain else math.floor(totalRain * 0.62)
		local wantFar = if tier >= 2 then 0 else math.floor(totalRain * 0.48)
		local wantWind = if isSheltered then 0 else (wSpec.windRate[tier] or 0)
		local wantSplash = if isSheltered then 0 else (wSpec.splashRate[tier] or 0)
		local wantRipple = if isSheltered or tier >= 2 or wantSplash <= 0 then 0 else math.floor(wantSplash * 0.65)
		if rainNearEm.Rate ~= wantNear then rainNearEm.Rate = wantNear end
		if rainFarEm.Rate ~= wantFar then rainFarEm.Rate = wantFar end
		if windEm.Rate ~= wantWind then windEm.Rate = wantWind end
		if splashEm.Rate ~= wantSplash then splashEm.Rate = wantSplash end
		if rippleEm.Rate ~= wantRipple then rippleEm.Rate = wantRipple end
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
	local curWaveSize = 0.30
	local curWaveSpeed = 13.5
	local curWaveRefl = 0.85
	local curWaterCol = BASE_OCEAN_COLOR
	local audioAccum = 0
	local splashSurfaceY = 0.45
	local splashOverWater = true
	local splashRayAccum = 0.25
	local splashRayParams = RaycastParams.new()
	splashRayParams.FilterType = Enum.RaycastFilterType.Exclude
	splashRayParams.IgnoreWater = true

	RunService.Heartbeat:Connect(function(dt)
		local safeDt = math.min(dt, 0.1)
		local tNow = os.clock()
		local tier = getPerfTier()
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))

		-- 1. Keep WeatherCameraRigs above camera + Shelter check + 4 Hz Surface Splash Raycast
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
			local aheadUnit = if lookFlat.Magnitude > 0.01 then lookFlat.Unit else Vector3.zero
			local aheadNear = aheadUnit * (if isFP then 9 else 8)
			local aheadFar = aheadUnit * 18
			rig.Position = Vector3.new(camPos.X + aheadNear.X, camPos.Y + 14, camPos.Z + aheadNear.Z)
			farRig.Position = Vector3.new(camPos.X + aheadFar.X, camPos.Y + 20, camPos.Z + aheadFar.Z)

			splashRayAccum += safeDt
			if splashRayAccum >= 0.25 then
				splashRayAccum = 0
				local charNow = if localPlayer then localPlayer.Character else nil
				local excl: { Instance } = { rig, farRig, splashRig }
				if charNow then
					table.insert(excl, charNow)
				end
				splashRayParams.FilterDescendantsInstances = excl
				local hrpNow = if charNow then charNow:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local probeCenter = if hrpNow then hrpNow.Position else Vector3.new(camPos.X + aheadNear.X, camPos.Y, camPos.Z + aheadNear.Z)
				local hit = workspace:Raycast(Vector3.new(probeCenter.X, probeCenter.Y + 12, probeCenter.Z), Vector3.new(0, -48, 0), splashRayParams)
				if hit and hit.Position.Y >= 0.35 then
					splashSurfaceY = hit.Position.Y + 0.12
					splashOverWater = false
				else
					splashSurfaceY = 0.45
					splashOverWater = true
				end
			end
			splashRig.Position = Vector3.new(camPos.X + aheadNear.X, splashSurfaceY, camPos.Z + aheadNear.Z)
		end

		local rainAccel = if wSpec.id == "Storm" then Vector3.new(24, -22, 10) else Vector3.new(4, -14, 0)
		rainNearEm.Enabled = true
		rainFarEm.Enabled = true
		windEm.Enabled = true
		splashEm.Enabled = true
		rippleEm.Enabled = true
		rainNearEm.Acceleration = rainAccel
		rainFarEm.Acceleration = rainAccel

		local totalRain = if isSheltered then 0 else (wSpec.rainRate[tier] or 0)
		local wantNear = if tier >= 2 then totalRain else math.floor(totalRain * 0.62)
		local wantFar = if tier >= 2 then 0 else math.floor(totalRain * 0.48)
		local wantWind = if isSheltered then 0 else (wSpec.windRate[tier] or 0)
		local wantSplash = if isSheltered then 0 else (wSpec.splashRate[tier] or 0)
		local wantRipple = if isSheltered or tier >= 2 or wantSplash <= 0 or (not splashOverWater) then 0 else math.floor(wantSplash * 0.65)
		if rainNearEm.Rate ~= wantNear then rainNearEm.Rate = wantNear end
		if rainFarEm.Rate ~= wantFar then rainFarEm.Rate = wantFar end
		if windEm.Rate ~= wantWind then windEm.Rate = wantWind end
		if splashEm.Rate ~= wantSplash then splashEm.Rate = wantSplash end
		if rippleEm.Rate ~= wantRipple then rippleEm.Rate = wantRipple end

		if stormSheenGui and stormMistTop and stormMistBot then
			local showSheen = (tier == 0)
				and (wSpec.id == "Storm")
				and (not isSheltered)
				and (Lighting:GetAttribute("_CameraUnderwater") ~= true)
				and (not UIState.get().hudDimmed)
			local targetMistTrans = if showSheen then 0.86 else 1.0
			local curT = stormMistTop.BackgroundTransparency
			local nextT = curT + (targetMistTrans - curT) * math.min(1, safeDt * 3.5)
			stormMistTop.BackgroundTransparency = nextT
			stormMistBot.BackgroundTransparency = nextT
		end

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
			local perfWaveScale = if tier >= 2 then 0.45 elseif tier == 1 then 0.78 else 1.0
			local perfReflScale = if tier >= 2 then 0.35 elseif tier == 1 then 0.72 else 1.0
			local _, tidalPhase = WhirlpoolMath.getTidalMultiplier(workspace:GetServerTimeNow())
			local tidalBreath = (tidalPhase - 0.5) * 0.12
			local openSeaBoost = seaOpen * (0.20 * weatherHMult)
			local messinaWaveBoost = seaMessina * (0.26 * weatherHMult) + wpInt * 0.16
			local speedBoost = (seaOpen * 5.5 + seaMessina * 7.0 + wpInt * 5.0) * weatherSMult

			local targetWaveSize = math.clamp((wSpec.waveSize + openSeaBoost + messinaWaveBoost + tidalBreath) * perfWaveScale, 0.12, 0.95)
			local targetWaveSpeed = math.clamp(wSpec.waveSpeed + speedBoost, 8.0, 30.0)
			local targetRefl = math.clamp(0.88 * wSpec.reflectanceMult * perfReflScale, 0.25, 0.92)
			local targetColor = if wSpec.waterTintBlend > 0.01
				then BASE_OCEAN_COLOR:Lerp(wSpec.waterTint, wSpec.waterTintBlend)
				else BASE_OCEAN_COLOR

			local wLerp = math.min(1, stepDt * 2.2)
			curWaveSize += (targetWaveSize - curWaveSize) * wLerp
			curWaveSpeed += (targetWaveSpeed - curWaveSpeed) * wLerp
			curWaveRefl += (targetRefl - curWaveRefl) * wLerp
			curWaterCol = curWaterCol:Lerp(targetColor, wLerp)

			terrain.WaterWaveSize = curWaveSize
			terrain.WaterWaveSpeed = curWaveSpeed
			terrain.WaterReflectance = curWaveRefl
			terrain.WaterColor = curWaterCol
			terrain.WaterTransparency = if wSpec.id == "Storm" then 0.32 elseif wSpec.id == "Rain" then 0.38 else 0.42
		end
	end)
end

return WeatherAndAudioController
