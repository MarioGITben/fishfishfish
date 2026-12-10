--!strict

-- Centralized Cozy Music Playlists & Coastal/Weather Ambience Registry
-- All tracks are verified free official Roblox Creator Store assets (APMOfficial, TooLostOfficial, DistrokidOfficial, ProSoundEffects).
-- Swap any rbxassetid:// here to customize your soundtrack without touching controller logic!

export type MusicTrack = {
	id: string,
	title: string,
	volume: number,
}

local AudioConfig = {}

AudioConfig.CROSSFADE_SECONDS = 4.0

-- Volume steps cycled in Settings -> Music (0 = OFF, 0.35 = LOW, 0.65 = MED, 1.0 = HIGH)
AudioConfig.MUSIC_VOLUME_LEVELS = {
	{ key = "High", label = "🎵 MUSIC: HIGH", mult = 1.0 },
	{ key = "Med", label = "🎵 MUSIC: MED", mult = 0.65 },
	{ key = "Low", label = "🎵 MUSIC: LOW", mult = 0.35 },
	{ key = "Off", label = "🔇 MUSIC: OFF", mult = 0.0 },
}

AudioConfig.Playlists = {
	Day = {
		{ id = "rbxassetid://1836904118", title = "Simple Round (Harbor Acoustic)", volume = 0.24 },
		{ id = "rbxassetid://121567053579603", title = "A Fresh Start (Harp & Nature)", volume = 0.22 },
	},
	Night = {
		{ id = "rbxassetid://1837523950", title = "Reminiscence (Night Tide)", volume = 0.22 },
		{ id = "rbxassetid://89891690428711", title = "Canyon Dream I (Starlight)", volume = 0.20 },
	},
	Storm = {
		{ id = "rbxassetid://89891690428711", title = "Canyon Dream I (Cozy Rain)", volume = 0.19 },
		{ id = "rbxassetid://1837523950", title = "Reminiscence (Storm Shelter)", volume = 0.20 },
	},
} :: { [string]: { MusicTrack } }

AudioConfig.Ambience = {
	OceanWaves = { id = "rbxassetid://9112871350", baseVolume = 0.09, deepVolume = 0.14, playbackSpeed = 0.92 },
	DayBirds = { id = "rbxassetid://9112832297", volume = 0.065, playbackSpeed = 1.0 },
	Wind = { id = "rbxassetid://9125742262", volume = 0.12, playbackSpeed = 0.95 },
	Rain = { id = "rbxassetid://9112856553", volume = 0.16, playbackSpeed = 1.0 },
	HeavyRain = { id = "rbxassetid://9112853286", volume = 0.21, playbackSpeed = 1.0 },
	HullWake = { id = "rbxassetid://9112871350", maxVolume = 0.15, playbackSpeed = 1.32 },
	Thunder = {
		"rbxassetid://9120015808",
		"rbxassetid://9113169432",
	},
}

return AudioConfig
