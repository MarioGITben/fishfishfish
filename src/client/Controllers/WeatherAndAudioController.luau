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
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.Audio)
local WeatherConfig = require(Shared.Config.Weather)
local ZonesConfig = require(Shared.Config.Zones)
local IslandRegistry = require(Shared.Config.IslandRegistry)
local PerfConfig = require(Shared.Config.PerfConfig)
local WhirlpoolMath = require(Shared.Util.WhirlpoolMath)

local ChunkyUI = require(script.Parent.Parent.UI.ChunkyUI)
local EffectsController = require(script.Parent.EffectsController)
local Palette = require(Shared.Config.Palette)

local localPlayer = Players.LocalPlayer

local WeatherAndAudioController = {}
local skipTrackFn: (() -> ())? = nil

function WeatherAndAudioController.skipTrack()
	if skipTrackFn then
		skipTrackFn()
	end
end

local BASE_OCEAN_COLOR = Color3.fromRGB(26, 148, 198)

-- Biome-specific Terrain Water presets (zero extra parts; smoothly lerped as players sail between islands!)
local BIOME_WATER_PRESETS: { [string]: { color: Color3, transparency: number, reflectance: number, waveMult: number } } = {
	Harbor = { color = Color3.fromRGB(26, 148, 198), transparency = 0.42, reflectance = 0.88, waveMult = 1.0 },
	CoralBay = { color = Color3.fromRGB(24, 194, 190), transparency = 0.52, reflectance = 0.90, waveMult = 0.72 },
	MythicZone = { color = Color3.fromRGB(22, 134, 224), transparency = 0.48, reflectance = 0.92, waveMult = 0.76 },
	MessinaStraits = { color = Color3.fromRGB(14, 72, 148), transparency = 0.34, reflectance = 0.86, waveMult = 1.15 },
	ElNido = { color = Color3.fromRGB(18, 178, 166), transparency = 0.56, reflectance = 0.92, waveMult = 0.65 },
	TradingIsland = { color = Color3.fromRGB(28, 172, 188), transparency = 0.48, reflectance = 0.88, waveMult = 0.68 },
	DeepOcean = { color = Color3.fromRGB(16, 86, 156), transparency = 0.36, reflectance = 0.88, waveMult = 1.05 },
}

local function resolveWaterBiomeKey(pos: Vector3): string
	local modZone = IslandRegistry.resolveIslandZoneAt(pos)
	if modZone and BIOME_WATER_PRESETS[modZone] then
		return modZone
	end
	-- Coral Bay Island region
	if math.abs(pos.X - (-150)) <= 220 and math.abs(pos.Z - 682) <= 180 then
		return "CoralBay"
	end
	-- Mythic Zone Island region
	if math.abs(pos.X - 190) <= 190 and math.abs(pos.Z - 760) <= 190 then
		return "MythicZone"
	end
	-- Straits of Messina region
	local mc = ZonesConfig.MessinaStraits.Center
	if math.abs(pos.X - mc.X) <= 2750 and math.abs(pos.Z - mc.Z) <= 2750 then
		return "MessinaStraits"
	end
	if ZonesConfig.isDeepOceanPosition(pos) then
		return "DeepOcean"
	end
	return "Harbor"
end

local function getPerfTier(): number
	return PerfConfig.getTier(localPlayer)
end

type RainTile = {
	part: Part,
	rainEm: ParticleEmitter,
	dx: number,
	dz: number,
	isCenter: boolean,
	isQuad2x2: boolean,
}

type SplashTile = {
	part: Part,
	splashEm: ParticleEmitter,
	rippleEm: ParticleEmitter,
	dx: number,
	dz: number,
	surfaceY: number,
	overWater: boolean,
}

local function createWorldWeatherGrids(): (Folder, { RainTile }, { SplashTile }, Part, ParticleEmitter)
	for _, oldName in ipairs({ "ClientWeatherRig", "ClientWeatherFarRig", "ClientRainSplashRig", "ClientWorldWeather" }) do
		local existing = workspace:FindFirstChild(oldName)
		if existing then
			existing:Destroy()
		end
	end

	local rootFolder = Instance.new("Folder")
	rootFolder.Name = "ClientWorldWeather"
	rootFolder.Parent = workspace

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
		p.Parent = rootFolder
		return p
	end

	-- 1. World-Snapped 3x3 Sky Rain Canopy (126x126 studs centered on snapped world grid — zero camera swing!)
	local rainTiles: { RainTile } = {}
	local offsets = { -42, 0, 42 }
	local idx = 0
	for _, oz in ipairs(offsets) do
		for _, ox in ipairs(offsets) do
			idx += 1
			local tilePart = makeHost("WorldRainTile_" .. tostring(idx), Vector3.new(42, 1, 42))
			local rainEm = Instance.new("ParticleEmitter")
			rainEm.Name = "WeatherRainCell"
			rainEm.Texture = "rbxasset://textures/whiteSquare.png"
			rainEm.Color = ColorSequence.new(Color3.fromRGB(224, 242, 255))
			rainEm.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.84, 0.24),
				NumberSequenceKeypoint.new(1, 1),
			})
			rainEm.Size = NumberSequence.new(0.48)
			rainEm.Squash = NumberSequence.new(-1.65)
			rainEm.Orientation = Enum.ParticleOrientation.VelocityParallel
			rainEm.EmissionDirection = Enum.NormalId.Bottom
			rainEm.Speed = NumberRange.new(52, 66)
			rainEm.Lifetime = NumberRange.new(0.85, 1.15)
			rainEm.SpreadAngle = Vector2.new(3, 3)
			rainEm.Acceleration = Vector3.new(14, -26, 7)
			rainEm.LockedToPart = false
			rainEm.LightEmission = 0.40
			rainEm.Brightness = 1.35
			rainEm.Enabled = false
			rainEm.Rate = 0
			rainEm.Parent = tilePart

			table.insert(rainTiles, {
				part = tilePart,
				rainEm = rainEm,
				dx = ox,
				dz = oz,
				isCenter = (ox == 0 and oz == 0),
				isQuad2x2 = (ox >= 0 and oz >= 0),
			})
		end
	end

	-- 2. Staggered 2x2 World-Snapped Surface Splash & Water Ripple Grid
	local splashTiles: { SplashTile } = {}
	local sOffsets = { -15, 15 }
	local sIdx = 0
	for _, sz in ipairs(sOffsets) do
		for _, sx in ipairs(sOffsets) do
			sIdx += 1
			local sp = makeHost("WorldSplashTile_" .. tostring(sIdx), Vector3.new(30, 0.5, 30))

			local splash = Instance.new("ParticleEmitter")
			splash.Name = "WeatherRainSplash"
			splash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			splash.Color = ColorSequence.new(Color3.fromRGB(232, 248, 255))
			splash.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.16),
				NumberSequenceKeypoint.new(1, 1),
			})
			splash.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.16),
				NumberSequenceKeypoint.new(1, 0.42),
			})
			splash.EmissionDirection = Enum.NormalId.Top
			splash.Speed = NumberRange.new(5, 9)
			splash.Lifetime = NumberRange.new(0.20, 0.34)
			splash.SpreadAngle = Vector2.new(42, 42)
			splash.LightEmission = 0.40
			splash.Enabled = false
			splash.Rate = 0
			splash.Parent = sp

			local ripples = Instance.new("ParticleEmitter")
			ripples.Name = "WeatherWaterRipples"
			ripples.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			ripples.Color = ColorSequence.new(Color3.fromRGB(224, 246, 255))
			ripples.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.28),
				NumberSequenceKeypoint.new(0.55, 0.50),
				NumberSequenceKeypoint.new(1, 1),
			})
			ripples.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.16),
				NumberSequenceKeypoint.new(1, 0.95),
			})
			ripples.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
			ripples.EmissionDirection = Enum.NormalId.Top
			ripples.Speed = NumberRange.new(0.05, 0.15)
			ripples.Lifetime = NumberRange.new(0.32, 0.48)
			ripples.SpreadAngle = Vector2.new(0, 0)
			ripples.LightEmission = 0.35
			ripples.Enabled = false
			ripples.Rate = 0
			ripples.Parent = sp

			table.insert(splashTiles, {
				part = sp,
				splashEm = splash,
				rippleEm = ripples,
				dx = sx,
				dz = sz,
				surfaceY = 0.45,
				overWater = true,
			})
		end
	end

	-- 3. World-Snapped Wind Breeze Rig (Windy & Storm skies)
	local windHost = makeHost("WorldWindHost", Vector3.new(48, 8, 48))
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
	wind.LockedToPart = false
	wind.Enabled = false
	wind.Rate = 0
	wind.LightEmission = 0.20
	wind.Parent = windHost

	return rootFolder, rainTiles, splashTiles, windHost, wind
end

function WeatherAndAudioController.Init()
	local weatherFolder, rainTiles, splashTiles, windHost, windEm = createWorldWeatherGrids()
	for _, oldGuiName in ipairs({ "HarborStormLensGui" }) do
		local pGui = if localPlayer then localPlayer:FindFirstChildOfClass("PlayerGui") else nil
		local oldG = if pGui then pGui:FindFirstChild(oldGuiName) else nil
		if oldG then oldG:Destroy() end
	end

	-- Dedicated Music SoundGroup with warm mastering EQ + gentle spatial polish!
	local musicGroup = SoundService:FindFirstChild("HarborMusicGroup") :: SoundGroup?
	if not musicGroup then
		musicGroup = Instance.new("SoundGroup")
		musicGroup.Name = "HarborMusicGroup"
		musicGroup.Volume = 1.0
		musicGroup.Parent = SoundService
	end
	if not musicGroup:FindFirstChild("HarborMusicWarmEQ") then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "HarborMusicWarmEQ"
		eq.LowGain = 1.5
		eq.MidGain = -0.8
		eq.HighGain = -1.2
		eq.Parent = musicGroup
	end
	if not musicGroup:FindFirstChild("HarborMusicVerb") then
		local rv = Instance.new("ReverbSoundEffect")
		rv.Name = "HarborMusicVerb"
		rv.DryLevel = 0
		rv.WetLevel = -22
		rv.DecayTime = 1.4
		rv.Parent = musicGroup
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

	local sfxGroup = SoundService:FindFirstChild("HarborSfxGroup")
	local ambSfxGroup: SoundGroup? = if sfxGroup and sfxGroup:IsA("SoundGroup") then sfxGroup else nil

	local waveSound = makeLoopSound("OceanWaves", AudioConfig.Ambience.OceanWaves.id, AudioConfig.Ambience.OceanWaves.playbackSpeed, ambSfxGroup)
	local birdSound = makeLoopSound("DayBirds", AudioConfig.Ambience.DayBirds.id, AudioConfig.Ambience.DayBirds.playbackSpeed, ambSfxGroup)
	local windSound = makeLoopSound("CoastalWind", AudioConfig.Ambience.Wind.id, AudioConfig.Ambience.Wind.playbackSpeed, ambSfxGroup)
	local rainSound = makeLoopSound("HarborRain", AudioConfig.Ambience.Rain.id, AudioConfig.Ambience.Rain.playbackSpeed, ambSfxGroup)
	local heavyRainSound = makeLoopSound("StormRain", AudioConfig.Ambience.HeavyRain.id, AudioConfig.Ambience.HeavyRain.playbackSpeed, ambSfxGroup)
	local hullWakeSound = makeLoopSound("BoatHullWake", AudioConfig.Ambience.HullWake.id, AudioConfig.Ambience.HullWake.playbackSpeed, ambSfxGroup)
	local caveRumbleSound = makeLoopSound("CavernRumble", AudioConfig.Ambience.CaveRumble.id, AudioConfig.Ambience.CaveRumble.playbackSpeed, ambSfxGroup)

	-- Shelter EQ warmth on rain layers (muffles crisp highs when stepping under a roof/awning!)
	local rainShelterEq = Instance.new("EqualizerSoundEffect")
	rainShelterEq.Name = "ShelterWarmthEQ"
	rainShelterEq.HighGain = 0
	rainShelterEq.MidGain = 0
	rainShelterEq.LowGain = 0
	rainShelterEq.Parent = rainSound
	local heavyRainShelterEq = rainShelterEq:Clone()
	heavyRainShelterEq.Parent = heavyRainSound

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
	local pendingPlaylistKey = ""
	local pendingPlaylistSince = 0
	local lastBiomeToastKey = ""
	local trackIdxByKey: { [string]: number } = {
		Day = 1,
		Night = 1,
		Storm = 1,
		OpenSea = 1,
		Messina = 1,
		Maze = 1,
		MountainMaze = 1,
		VolcanoMaze = 1,
		MazeEntrance = 1,
	}
	local chTargetVol = { 0, 0 }
	local chCurVol = { 0, 0 }
	local trackBaseVol = { 0.22, 0.22 }
	local chRepeatCount = { 0, 0 }
	local curDuckMult = 1.0

	-- Subtle Now-Playing Biome Pill (mobile-safe, shown only on new biome entry or manual Skip!)
	local nowPlayingPill: Frame? = nil
	local nowPlayingLbl: TextLabel? = nil
	local nowPlayingToken = 0
	local function showNowPlayingToast(zoneLabel: string, trackTitle: string)
		local pg = if localPlayer then localPlayer:FindFirstChildOfClass("PlayerGui") else nil
		if not pg then return end
		if localPlayer:GetAttribute("_HudHidden") == true then return end
		if not nowPlayingPill or not nowPlayingPill.Parent then
			local sg = Instance.new("ScreenGui")
			sg.Name = "HarborNowPlayingGui"
			sg.ResetOnSpawn = false
			sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
			sg.DisplayOrder = 15
			sg.Parent = pg

			local p = Instance.new("Frame")
			p.Name = "NowPlayingPill"
			p.Size = UDim2.fromOffset(268, 26)
			p.Position = UDim2.new(0.5, 0, 1, -104)
			p.AnchorPoint = Vector2.new(0.5, 1)
			p.BackgroundColor3 = Palette.HarborModal.FrameBg
			p.BackgroundTransparency = 0.10
			p.BorderSizePixel = 0
			p.Visible = false
			p.ZIndex = 16
			p.Parent = sg
			ChunkyUI.applyPixelChrome(p, {
				steps = 1,
				pixelSize = Palette.UI.PixelStep,
				bgColor = Palette.HarborModal.FrameBg,
				bgTransparency = 0.10,
				borderColor = Palette.HarborModal.BrassGold,
				topInnerHighlight = true,
			})
			nowPlayingPill = p

			local lbl = ChunkyUI.createLabel({
				name = "NowPlayingText",
				text = "♪ Harbor Day",
				size = UDim2.new(1, -36, 1, 0),
				position = UDim2.new(0, 7, 0, 0),
				textColor = Palette.HarborModal.BrassGold,
				textSize = 11,
				font = Palette.Fonts.Body,
				parent = p,
				zIndex = 17,
				stroke = true,
			})
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			nowPlayingLbl = lbl

			local skipBtn = Instance.new("TextButton")
			skipBtn.Name = "NowPlayingSkipBtn"
			skipBtn.Size = UDim2.fromOffset(22, 20)
			skipBtn.Position = UDim2.new(1, -4, 0.5, 0)
			skipBtn.AnchorPoint = Vector2.new(1, 0.5)
			skipBtn.BackgroundColor3 = Palette.HarborModal.CardDark
			skipBtn.BorderSizePixel = 0
			skipBtn.AutoButtonColor = false
			skipBtn.Text = "⏭"
			skipBtn.FontFace = Palette.Fonts.Body
			skipBtn.TextSize = 11
			skipBtn.TextColor3 = Palette.HarborModal.BrassGold
			skipBtn.ZIndex = 18
			skipBtn.Parent = p
			ChunkyUI.applyPixelChrome(skipBtn, {
				steps = 1,
				pixelSize = Palette.UI.PixelStep,
				bgColor = Palette.HarborModal.CardDark,
				borderColor = Palette.HarborModal.BrassGold,
				proxyText = true,
			})
			skipBtn.Activated:Connect(function()
				EffectsController.playSound("TabSwitch")
				WeatherAndAudioController.skipTrack()
			end)
		end
		if nowPlayingPill and nowPlayingLbl then
			nowPlayingToken += 1
			local myTok = nowPlayingToken
			nowPlayingLbl.Text = string.format("♪ %s — %s", zoneLabel, trackTitle)
			nowPlayingPill.Visible = true
			task.delay(2.8, function()
				if nowPlayingToken == myTok and nowPlayingPill then
					nowPlayingPill.Visible = false
				end
			end)
		end
	end

	local BIOME_TOAST_KEYS: { [string]: boolean } = {
		OpenSea = true,
		Messina = true,
		MessinaSea = true,
		Maze = true,
		MountainMaze = true,
		VolcanoMaze = true,
		MazeEntrance = true,
	}

	local function isNearMazeEntrance(pos: Vector3?): boolean
		if not pos then
			return false
		end
		-- Studio-verified VolcanoEntryTunnel bounds: X=[5570.1..5711.0], Y=[3.3..25.0], Z=[-5374.0..-4989.5]
		if pos.X >= 5565 and pos.X <= 5716 and pos.Z >= -5374 and pos.Z <= -4975 and pos.Y <= 38 then
			return true
		end
		-- Studio-verified SicilyFramedEntrance + exterior plaza: X=[3075..3165], Z=[-4383.4..-4310], Y<=34
		if pos.X >= 3075 and pos.X <= 3165 and pos.Z >= -4383.4 and pos.Z <= -4310 and pos.Y <= 34 then
			return true
		end
		return false
	end

	local function resolvePlaylistKey(): string
		local lpChar = if localPlayer then localPlayer.Character else nil
		local lpHrp = if lpChar then lpChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local pos = if lpHrp then lpHrp.Position else nil

		-- 1. Volcano / Mountain Maze Cavern (distinct playlists per maze!)
		local activeMazeZone = tostring(Lighting:GetAttribute("_ActiveMazeZone") or "")
		if activeMazeZone == "Volcano" then
			return "VolcanoMaze"
		elseif activeMazeZone == "Mountain" then
			return "MountainMaze"
		elseif activeMazeZone ~= "" or (localPlayer and localPlayer:GetAttribute("InMaze") == true) or (pos and pos.Y < -5.5) then
			return "Maze"
		end
		-- 1b. Maze Entrances (VolcanoEntryTunnel & SicilyFramedEntrance)
		if isNearMazeEntrance(pos) then
			return "MazeEntrance"
		end
		-- 2. Messina Straits / Aeolian Island (Ghost Ship ONLY when aboard a boat!)
		local wpInt = tonumber(workspace:GetAttribute("_LocalMessinaCurrentIntensity")) or 0
		if wpInt > 0.04 or (pos and pos.X > 2000 and pos.Z < -2000) then
			local lpHum = if lpChar then lpChar:FindFirstChildOfClass("Humanoid") else nil
			local isAboardBoat = (lpChar ~= nil and (lpChar:GetAttribute("OnBoat") == true or lpChar:GetAttribute("DrivingBoat") == true))
				or (lpHum ~= nil and lpHum.SeatPart ~= nil)
			return if isAboardBoat then "MessinaSea" else "Messina"
		end
		-- 3. Storm / Rain weather
		local wId = tostring(workspace:GetAttribute("WeatherId") or "Clear")
		if wId == "Rain" or wId == "Storm" then
			return "Storm"
		end
		-- 4. Open Ocean Sailing
		if pos then
			local dx = pos.X - (-134)
			local dz = pos.Z
			if math.sqrt(dx * dx + dz * dz) > 420 then
				return "OpenSea"
			end
		end
		-- 5. Harbor Night Tide / Day
		if workspace:GetAttribute("IsNightTide") == true then
			return "Night"
		end
		return "Day"
	end

	local function playNextInPlaylist(key: string, advance: boolean, showToast: boolean?)
		local list = AudioConfig.Playlists[key] or AudioConfig.Playlists.Day
		if #list == 0 then
			return
		end
		local curIdx = trackIdxByKey[key] or 1
		local idx = curIdx
		if advance and #list > 1 then
			-- Non-repeating shuffle: never play the exact same track back-to-back!
			local pick = math.random(1, #list - 1)
			if pick >= curIdx then
				pick += 1
			end
			idx = pick
		elseif not advance and curPlaylistKey == "" then
			idx = math.random(1, #list)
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
		chRepeatCount[nextCh] = 0
		chCurVol[nextCh] = 0
		trackBaseVol[nextCh] = track.volume
		chTargetVol[nextCh] = track.volume
		chTargetVol[prevCh] = 0
		pcall(function() s:Play() end)

		local zoneLabel = (AudioConfig.PlaylistZoneLabels and AudioConfig.PlaylistZoneLabels[key]) or key
		SoundService:SetAttribute("_NowPlayingTitle", track.title)
		SoundService:SetAttribute("_NowPlayingZone", zoneLabel)

		if showToast then
			showNowPlayingToast(zoneLabel, track.title)
		end
	end

	skipTrackFn = function()
		local key = if curPlaylistKey ~= "" then curPlaylistKey else resolvePlaylistKey()
		playNextInPlaylist(key, true, true)
	end

	for i, ch in ipairs(musicChannels) do
		ch.Ended:Connect(function()
			if i == activeCh then
				-- Smart Short-Track Double-Play: replay shorter (<95s) tracks once so every song feels calming & unhurried
				if ch.TimeLength > 0 and ch.TimeLength < 95 and (chRepeatCount[i] or 0) < 1 then
					chRepeatCount[i] = (chRepeatCount[i] or 0) + 1
					ch.TimePosition = 0
					pcall(function() ch:Play() end)
					return
				end
				playNextInPlaylist(curPlaylistKey ~= "" and curPlaylistKey or resolvePlaylistKey(), true, false)
			end
		end)
	end

	-- Start initial track smoothly (no join-spam toast)
	curPlaylistKey = resolvePlaylistKey()
	lastBiomeToastKey = curPlaylistKey
	playNextInPlaylist(curPlaylistKey, false, false)

	local function checkPlaylistTransition(immediate: boolean?)
		local wanted = resolvePlaylistKey()
		if wanted == curPlaylistKey then
			pendingPlaylistKey = ""
			return
		end
		if immediate then
			curPlaylistKey = wanted
			pendingPlaylistKey = ""
			if wanted == "MessinaSea" then
				trackIdxByKey["MessinaSea"] = 1
			end
			local shouldToast = BIOME_TOAST_KEYS[wanted] == true and wanted ~= lastBiomeToastKey
			if shouldToast then
				lastBiomeToastKey = wanted
			end
			playNextInPlaylist(wanted, false, shouldToast)
			return
		end
		local now = os.clock()
		local hystSec = if (wanted == "MazeEntrance" or curPlaylistKey == "MazeEntrance") then 1.2 else 6.0
		if pendingPlaylistKey ~= wanted then
			pendingPlaylistKey = wanted
			pendingPlaylistSince = now
		elseif (now - pendingPlaylistSince) >= hystSec then
			curPlaylistKey = wanted
			pendingPlaylistKey = ""
			local shouldToast = BIOME_TOAST_KEYS[wanted] == true and wanted ~= lastBiomeToastKey
			if shouldToast then
				lastBiomeToastKey = wanted
			end
			playNextInPlaylist(wanted, false, shouldToast)
		end
	end
	workspace:GetAttributeChangedSignal("WeatherId"):Connect(function() checkPlaylistTransition(true) end)
	workspace:GetAttributeChangedSignal("IsNightTide"):Connect(function() checkPlaylistTransition(true) end)
	Lighting:GetAttributeChangedSignal("_ActiveMazeZone"):Connect(function() checkPlaylistTransition(true) end)
	if localPlayer then
		local function bindBoatAudioSignals(char: Model)
			char:GetAttributeChangedSignal("OnBoat"):Connect(function()
				checkPlaylistTransition(true)
			end)
			char:GetAttributeChangedSignal("DrivingBoat"):Connect(function()
				checkPlaylistTransition(true)
			end)
			local hum = char:WaitForChild("Humanoid", 6)
			if hum and hum:IsA("Humanoid") then
				hum.Seated:Connect(function()
					checkPlaylistTransition(true)
				end)
			end
		end
		if localPlayer.Character then
			task.spawn(bindBoatAudioSignals, localPlayer.Character)
		end
		localPlayer.CharacterAdded:Connect(bindBoatAudioSignals)
	end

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
		local excl: { Instance } = { weatherFolder }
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

	local curRainRate = 0
	local curWindRate = 0
	local curSplashRate = 0
	local curRippleRate = 0

	local function syncWeatherParticleRates(stepDt: number?)
		local tier = getPerfTier()
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))
		local totalRain = wSpec.rainRate[tier] or 0
		local activeTiles = if tier >= 3 then 4 else 9
		local targetPerTile = if totalRain > 0 then math.max(1, math.floor(totalRain / activeTiles + 0.5)) else 0
		local targetWind = if isSheltered then 0 else (wSpec.windRate[tier] or 0)
		local totalSplash = wSpec.splashRate[tier] or 0
		local targetSplash = if totalRain > 0 and tier < 3 and totalSplash > 0 then math.max(1, math.floor(totalSplash / 4 + 0.5)) else 0
		local targetRipple = if targetSplash > 0 and tier == 0 then math.max(1, math.floor(targetSplash * 0.65)) else 0

		local lerpAmt = if stepDt then (1 - math.exp(-stepDt * 0.55)) else 1
		curRainRate += (targetPerTile - curRainRate) * lerpAmt
		curWindRate += (targetWind - curWindRate) * lerpAmt
		curSplashRate += (targetSplash - curSplashRate) * lerpAmt
		curRippleRate += (targetRipple - curRippleRate) * lerpAmt

		if curRainRate < 0.15 and targetPerTile == 0 then curRainRate = 0 end
		if curWindRate < 0.15 and targetWind == 0 then curWindRate = 0 end
		if curSplashRate < 0.15 and targetSplash == 0 then curSplashRate = 0 end
		if curRippleRate < 0.15 and targetRipple == 0 then curRippleRate = 0 end

		local rainAccel = if wSpec.id == "Storm" then Vector3.new(34, -24, 16) else Vector3.new(14, -26, 7)
		local rRounded = math.floor(curRainRate + 0.5)
		local wRounded = math.floor(curWindRate + 0.5)
		local sRounded = math.floor(curSplashRate + 0.5)
		local ripRounded = math.floor(curRippleRate + 0.5)

		for _, rt in ipairs(rainTiles) do
			local tileOn = (rRounded > 0) and (tier < 3 or rt.isQuad2x2) and (not (isSheltered and rt.isCenter))
			rt.rainEm.Enabled = tileOn
			rt.rainEm.Acceleration = rainAccel
			local wantR = if tileOn then rRounded else 0
			if rt.rainEm.Rate ~= wantR then rt.rainEm.Rate = wantR end
		end

		windEm.Enabled = wRounded > 0
		if windEm.Rate ~= wRounded then windEm.Rate = wRounded end
		local windDeg = tonumber(workspace:GetAttribute("WindHeadingDeg"))
		if windDeg and windEm.Parent and windEm.Parent:IsA("BasePart") then
			local wp = windEm.Parent :: BasePart
			wp.CFrame = CFrame.new(wp.Position) * CFrame.Angles(0, math.rad(90 - windDeg), 0)
		end

		for _, st in ipairs(splashTiles) do
			local tileSpOn = (sRounded > 0) and (not isSheltered)
			st.splashEm.Enabled = tileSpOn
			local wantS = if tileSpOn then sRounded else 0
			if st.splashEm.Rate ~= wantS then st.splashEm.Rate = wantS end
			local wantRip = if tileSpOn and tier == 0 and st.overWater then ripRounded else 0
			st.rippleEm.Enabled = wantRip > 0
			if st.rippleEm.Rate ~= wantRip then st.rippleEm.Rate = wantRip end
		end
	end

	workspace:GetAttributeChangedSignal("WeatherId"):Connect(function() syncWeatherParticleRates(0.05) end)
	if localPlayer then
		localPlayer:GetAttributeChangedSignal("PerfTier"):Connect(function() syncWeatherParticleRates(nil) end)
		localPlayer:GetAttributeChangedSignal("LowVfxMode"):Connect(function() syncWeatherParticleRates(nil) end)
	end
	syncWeatherParticleRates(nil)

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
			local rawSfxVol = SoundService:GetAttribute("_HarborSfxVolume")
			local sfxMult = if type(rawSfxVol) == "number" then math.clamp(rawSfxVol, 0, 1) else 1.0
			local sndId = thunderList[math.random(1, #thunderList)]
			local th = Instance.new("Sound")
			th.Name = "StormThunder"
			th.SoundId = sndId
			th.Volume = 0.24 * sfxMult
			th.PlaybackSpeed = 0.88 + math.random() * 0.22
			if ambSfxGroup then
				th.SoundGroup = ambSfxGroup
			end
			th.Parent = ambFolder
			pcall(function() th:Play() end)
			task.delay(14, function()
				if th.Parent then th:Destroy() end
			end)
		end)
	end

	-- Smooth wave & audio controller (~15 Hz for Terrain waves & audio, snapped world grid for rain)
	local curWaveSize = 0.30
	local curWaveSpeed = 13.5
	local curWaveRefl = 0.85
	local curWaterTrans = 0.42
	local curWaterCol = BASE_OCEAN_COLOR
	local audioAccum = 0
	local lastGridX = math.huge
	local lastGridZ = math.huge
	local lastGridY = math.huge
	local splashNextTile = 1
	local splashRayAccum = 0
	local splashRayParams = RaycastParams.new()
	splashRayParams.FilterType = Enum.RaycastFilterType.Exclude
	splashRayParams.IgnoreWater = true

	RunService.Heartbeat:Connect(function(dt)
		local safeDt = math.min(dt, 0.1)
		local tNow = os.clock()
		local tier = getPerfTier()
		local wSpec = WeatherConfig.getSpec(tostring(workspace:GetAttribute("WeatherId") or "Clear"))

		-- 1. Shelter check (~5 Hz) + World-Snapped Rain/Splash Grid (zero camera swing!)
		shelterAccum += safeDt
		if shelterAccum >= 0.20 then
			shelterAccum = 0
			local nextShelter = checkPlayerSheltered()
			if nextShelter ~= isSheltered then
				isSheltered = nextShelter
				Lighting:SetAttribute("_PlayerSheltered", isSheltered)
				if wSpec.id ~= "Clear" or curRainRate > 0 or curWindRate > 0 or curSplashRate > 0 or curRippleRate > 0 then
			syncWeatherParticleRates(safeDt)
		end
			end
		end

		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local charNow = if localPlayer then localPlayer.Character else nil
		local hrpNow = if charNow then charNow:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local anchorPos = if hrpNow then hrpNow.Position elseif camPos then camPos else nil

		local totalRain = wSpec.rainRate[tier] or 0
		if anchorPos and (totalRain > 0 or (wSpec.windRate[tier] or 0) > 0) then
			local gx = math.floor(anchorPos.X / 42 + 0.5) * 42
			local gz = math.floor(anchorPos.Z / 42 + 0.5) * 42
			local gy = math.floor(anchorPos.Y / 16 + 0.5) * 16 + 46
			if gx ~= lastGridX or gz ~= lastGridZ or gy ~= lastGridY then
				lastGridX, lastGridZ, lastGridY = gx, gz, gy
				for _, rt in ipairs(rainTiles) do
					rt.part.Position = Vector3.new(gx + rt.dx, gy, gz + rt.dz)
				end
				for _, st in ipairs(splashTiles) do
					st.part.Position = Vector3.new(gx + st.dx, st.surfaceY, gz + st.dz)
				end
				windHost.Position = Vector3.new(gx, gy - 32, gz)
			end

			-- Staggered surface raycast (1 splash tile per 0.10s/0.15s, disabled on Low or Clear/Windy)
			if totalRain > 0 and tier < 3 then
				local rayStep = if tier == 0 then 0.10 else 0.15
				splashRayAccum += safeDt
				if splashRayAccum >= rayStep then
					splashRayAccum = 0
					local st = splashTiles[splashNextTile]
					splashNextTile = (splashNextTile % #splashTiles) + 1
					if st then
						local excl: { Instance } = { weatherFolder }
						if charNow then table.insert(excl, charNow) end
						splashRayParams.FilterDescendantsInstances = excl
						local probeX, probeZ = st.part.Position.X, st.part.Position.Z
						local hit = workspace:Raycast(Vector3.new(probeX, anchorPos.Y + 24, probeZ), Vector3.new(0, -64, 0), splashRayParams)
						local nextY = if hit and hit.Position.Y >= 0.35 then (hit.Position.Y + 0.12) else 0.45
						local nextOverWater = not (hit and hit.Position.Y >= 0.35)
						st.surfaceY = nextY
						st.overWater = nextOverWater
						st.part.Position = Vector3.new(probeX, nextY, probeZ)
						local totalSplash = wSpec.splashRate[tier] or 0
						local perSplash = if totalSplash > 0 then math.max(1, math.floor(totalSplash / 4 + 0.5)) else 0
						local wantRip = if (not isSheltered) and tier == 0 and nextOverWater and perSplash > 0 then math.max(1, math.floor(perSplash * 0.65)) else 0
						st.rippleEm.Enabled = wantRip > 0
						if st.rippleEm.Rate ~= wantRip then st.rippleEm.Rate = wantRip end
					end
				end
			end
		end

		if wSpec.id ~= "Clear" or curRainRate > 0 or curWindRate > 0 or curSplashRate > 0 or curRippleRate > 0 then
			syncWeatherParticleRates(safeDt)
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

		-- Check biome music transition (6s hysteresis) + contextual ducking (fanfares & Epic+ reeling tension!)
		checkPlaylistTransition(false)
		local musicMuted = SoundService:GetAttribute("_HarborMusicMuted") == true
		local rawMusicVol = SoundService:GetAttribute("_HarborMusicVolume")
		local userMusicMult = if musicMuted then 0 elseif type(rawMusicVol) == "number" then math.clamp(rawMusicVol, 0, 1) else 1.0

		local duckUntil = tonumber(SoundService:GetAttribute("_MusicDuckUntil")) or 0
		local reelDuck = SoundService:GetAttribute("_MusicReelTensionDuck") == true
		local targetDuck = if tNow < duckUntil then (tonumber(SoundService:GetAttribute("_MusicDuckLevel")) or 0.45) elseif reelDuck then 0.75 else 1.0
		local duckSpeed = if targetDuck < curDuckMult then 4.5 else 1.2
		curDuckMult += (targetDuck - curDuckMult) * math.min(1, stepDt * duckSpeed)

		local fadeRate = stepDt / AudioConfig.CROSSFADE_SECONDS
		for i = 1, 2 do
			local target = chTargetVol[i]
			if chCurVol[i] < target then
				chCurVol[i] = math.min(target, chCurVol[i] + fadeRate * trackBaseVol[i])
			elseif chCurVol[i] > target then
				chCurVol[i] = math.max(target, chCurVol[i] - fadeRate * trackBaseVol[i])
			end
			musicChannels[i].Volume = chCurVol[i] * userMusicMult * curDuckMult
		end

		-- Coastal & Weather Ambience
		local sfxMuted = SoundService:GetAttribute("_HarborSfxMuted") == true
		local rawSfxVol = SoundService:GetAttribute("_HarborSfxVolume")
		local userSfxMult = if sfxMuted then 0 elseif type(rawSfxVol) == "number" then math.clamp(rawSfxVol, 0, 1) else 1.0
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

		local shelterAudioMult = (if isSheltered then 0.35 else 1.0) * userSfxMult
		local targetWaveVol = if sfxMuted then 0 else (
			AudioConfig.Ambience.OceanWaves.baseVolume
			+ (AudioConfig.Ambience.OceanWaves.deepVolume - AudioConfig.Ambience.OceanWaves.baseVolume) * math.max(deepFrac, seaOpen)
			+ (seaOpen * 0.05 + seaMessina * 0.09 + wpInt * 0.08 + stormAudioBonus * math.max(0.25, seaOpen))
		) * shelterAudioMult
		local targetBirdVol = if sfxMuted or isNight or wSpec.id == "Rain" or wSpec.id == "Storm" then 0 else AudioConfig.Ambience.DayBirds.volume * (1 - deepFrac * 0.85) * shelterAudioMult
		local targetWindVol = (if sfxMuted then 0 elseif wSpec.id == "Storm" then AudioConfig.Ambience.Wind.volume * 1.25 elseif wSpec.id == "Windy" then AudioConfig.Ambience.Wind.volume else (wpInt * 0.06 + seaMessina * 0.04)) * shelterAudioMult
		local targetRainVol = (if sfxMuted or wSpec.id ~= "Rain" then 0 else AudioConfig.Ambience.Rain.volume) * shelterAudioMult
		local targetHeavyRainVol = (if sfxMuted or wSpec.id ~= "Storm" then 0 else AudioConfig.Ambience.HeavyRain.volume) * shelterAudioMult
		local caveMult = if (curPlaylistKey == "Maze" or curPlaylistKey == "MountainMaze" or curPlaylistKey == "VolcanoMaze")
			then 1.0
			elseif curPlaylistKey == "MazeEntrance" then 0.45
			else 0
		local targetCaveVol = if sfxMuted or caveMult <= 0 then 0 else AudioConfig.Ambience.CaveRumble.volume * caveMult * userSfxMult

		local ambLerp = 1 - math.exp(-stepDt * 0.65)
		waveSound.Volume += (targetWaveVol - waveSound.Volume) * ambLerp
		birdSound.Volume += (targetBirdVol - birdSound.Volume) * ambLerp
		windSound.Volume += (targetWindVol - windSound.Volume) * ambLerp
		rainSound.Volume += (targetRainVol - rainSound.Volume) * ambLerp
		heavyRainSound.Volume += (targetHeavyRainVol - heavyRainSound.Volume) * ambLerp
		caveRumbleSound.Volume += (targetCaveVol - caveRumbleSound.Volume) * ambLerp

		-- Dynamic Messina current roar pitch + wind gust intensity
		local targetWavePitch = AudioConfig.Ambience.OceanWaves.playbackSpeed - math.clamp(wpInt, 0, 1) * 0.14
		waveSound.PlaybackSpeed += (targetWavePitch - waveSound.PlaybackSpeed) * ambLerp
		local targetWindPitch = AudioConfig.Ambience.Wind.playbackSpeed + (if wSpec.id == "Storm" then 0.16 else 0) + math.clamp(wpInt, 0, 1) * 0.08
		windSound.PlaybackSpeed += (targetWindPitch - windSound.PlaybackSpeed) * ambLerp

		-- Speed-scaled Boat Hull Water-Rush & Boost Audio
		local boatKnots = tonumber(workspace:GetAttribute("_LocalBoatSpeedKnots")) or 0
		local boostActive = workspace:GetAttribute("_LocalBoatBoostActive") == true
		local speedFrac = math.clamp((boatKnots - 4) / 38, 0, 1)
		local targetHullVol = if sfxMuted or speedFrac <= 0.02 then 0 else (AudioConfig.Ambience.HullWake.maxVolume * (0.28 + 0.72 * speedFrac) * (if boostActive then 1.28 else 1.0)) * shelterAudioMult
		local targetHullPitch = AudioConfig.Ambience.HullWake.playbackSpeed + speedFrac * 0.34 + (if boostActive then 0.14 else 0)
		hullWakeSound.Volume += (targetHullVol - hullWakeSound.Volume) * math.min(1, stepDt * 5.0)
		hullWakeSound.PlaybackSpeed += (targetHullPitch - hullWakeSound.PlaybackSpeed) * math.min(1, stepDt * 5.0)

		-- Shelter EQ warmth (soften crisp high frequencies when under a roof/awning)
		local targetHighGain = if isSheltered then -9.5 else 0
		local targetMidGain = if isSheltered then -2.0 else 0
		rainShelterEq.HighGain += (targetHighGain - rainShelterEq.HighGain) * ambLerp
		rainShelterEq.MidGain += (targetMidGain - rainShelterEq.MidGain) * ambLerp
		heavyRainShelterEq.HighGain = rainShelterEq.HighGain
		heavyRainShelterEq.MidGain = rainShelterEq.MidGain

		-- Realistic 4-Tier PerfConfig + Per-Island Biome Terrain Water Response!
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			local perfSpec = PerfConfig.getSpec(tier)
			local perfWaveScale = perfSpec.waterWaveScale
			local perfReflScale = perfSpec.waterReflScale
			local biomeKey = resolveWaterBiomeKey(samplePos)
			local biomeSpec = BIOME_WATER_PRESETS[biomeKey] or BIOME_WATER_PRESETS.Harbor
			local calmMask = math.clamp(oceanSample.pierCalmMask, 0.25, 1.0)
			local _, tidalPhase = WhirlpoolMath.getTidalMultiplier(workspace:GetServerTimeNow())
			local tidalBreath = (tidalPhase - 0.5) * 0.12
			local openSeaBoost = seaOpen * (0.20 * weatherHMult)
			local messinaWaveBoost = seaMessina * (0.26 * weatherHMult) + wpInt * 0.16
			local speedBoost = (seaOpen * 5.5 + seaMessina * 7.0 + wpInt * 5.0) * weatherSMult

			local rawWaveSize = (wSpec.waveSize + openSeaBoost + messinaWaveBoost + tidalBreath) * biomeSpec.waveMult * calmMask
			local targetWaveSize = math.clamp(rawWaveSize * perfWaveScale, 0.08, 0.95)
			local targetWaveSpeed = math.clamp((wSpec.waveSpeed + speedBoost) * (0.65 + 0.35 * calmMask), 6.0, 30.0)
			local targetRefl = math.clamp(biomeSpec.reflectance * wSpec.reflectanceMult * perfReflScale, 0.22, 0.92)
			local weatherTransPenalty = if wSpec.id == "Storm" then -0.10 elseif wSpec.id == "Rain" then -0.05 else 0
			local targetTrans = math.clamp(biomeSpec.transparency + weatherTransPenalty, 0.26, 0.62)
			local baseCol = biomeSpec.color
			local targetColor = if wSpec.waterTintBlend > 0.01
				then baseCol:Lerp(wSpec.waterTint, wSpec.waterTintBlend)
				else baseCol

			local wLerp = 1 - math.exp(-stepDt * 0.55)
			curWaveSize += (targetWaveSize - curWaveSize) * wLerp
			curWaveSpeed += (targetWaveSpeed - curWaveSpeed) * wLerp
			curWaveRefl += (targetRefl - curWaveRefl) * wLerp
			curWaterTrans += (targetTrans - curWaterTrans) * wLerp
			curWaterCol = curWaterCol:Lerp(targetColor, wLerp)

			terrain.WaterWaveSize = curWaveSize
			terrain.WaterWaveSpeed = curWaveSpeed
			terrain.WaterReflectance = curWaveRefl
			terrain.WaterColor = curWaterCol
			terrain.WaterTransparency = curWaterTrans
		end
	end)
end

return WeatherAndAudioController
