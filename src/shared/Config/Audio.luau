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

AudioConfig.PlaylistZoneLabels = {
	Day = "Harbor Day",
	Night = "Night Tide",
	Storm = "Storm Shelter",
	OpenSea = "Open Ocean",
	Messina = "Messina Straits",
	MessinaSea = "Charybdis Strait",
	Maze = "Ancient Cavern",
	MountainMaze = "Frost Labyrinth",
	VolcanoMaze = "Caldera Abyss",
	MazeEntrance = "Ancient Threshold",
}

AudioConfig.Playlists = {
	Day = {
		{ id = "rbxassetid://1836904118", title = "Simple Round (Harbor Acoustic)", volume = 0.24 },
		{ id = "rbxassetid://1846180579", title = "Wooden Porch Waltz", volume = 0.22 },
		{ id = "rbxassetid://1845917423", title = "Minho Verde (Coastal Folk)", volume = 0.22 },
		{ id = "rbxassetid://121567053579603", title = "A Fresh Start (Harp & Nature)", volume = 0.22 },
		{ id = "rbxassetid://9041808141", title = "On Our Way (Harbor Morning)", volume = 0.22 },
	},
	Night = {
		{ id = "rbxassetid://1837523950", title = "Reminiscence (Night Tide)", volume = 0.22 },
		{ id = "rbxassetid://101945723048239", title = "Ocean Waltz (Piano & Waves)", volume = 0.21 },
		{ id = "rbxassetid://99678007903413", title = "Somewhere Beyond (Starlight)", volume = 0.20 },
		{ id = "rbxassetid://89891690428711", title = "Canyon Dream I (Moonlit Pier)", volume = 0.20 },
		{ id = "rbxassetid://9042152099", title = "Peaceful Grace (Starlight Pier)", volume = 0.21 },
	},
	Storm = {
		{ id = "rbxassetid://1836922577", title = "Droplet (Rainy Harbor)", volume = 0.21 },
		{ id = "rbxassetid://1835322104", title = "Hopeful Contemplation", volume = 0.20 },
		{ id = "rbxassetid://89891690428711", title = "Canyon Dream I (Cozy Rain)", volume = 0.19 },
		{ id = "rbxassetid://9045877512", title = "Eggshell (Rainy Shelter)", volume = 0.21 },
	},
	OpenSea = {
		{ id = "rbxassetid://1837231677", title = "Atlantic Edge (Open Sea)", volume = 0.22 },
		{ id = "rbxassetid://1846800656", title = "Flight Of The Corsairs", volume = 0.22 },
		{ id = "rbxassetid://71059987802711", title = "Soft Optimistic (Fair Winds)", volume = 0.21 },
		{ id = "rbxassetid://1845248117", title = "The Surge Of The Sea", volume = 0.22 },
	},
	Messina = {
		{ id = "rbxassetid://1841508608", title = "Santa Lucia (Messina Harbor)", volume = 0.23 },
		{ id = "rbxassetid://9044847725", title = "Midsommarvals (Messina Breeze)", volume = 0.21 },
		{ id = "rbxassetid://1845917423", title = "Minho Verde (Sicilian Shore)", volume = 0.21 },
	},
	MessinaSea = {
		{ id = "rbxassetid://9043602056", title = "Ghost Ship (Charybdis Strait)", volume = 0.22 },
		{ id = "rbxassetid://1845248117", title = "The Surge Of The Sea (Strait)", volume = 0.22 },
		{ id = "rbxassetid://1846800656", title = "Flight Of The Corsairs (Messina)", volume = 0.21 },
	},
	Maze = {
		{ id = "rbxassetid://9043169852", title = "Defy the Impossible (Trial)", volume = 0.22 },
		{ id = "rbxassetid://9040211246", title = "Simmering Menace (Cavern)", volume = 0.20 },
	},
	MountainMaze = {
		{ id = "rbxassetid://129209916975143", title = "Breeze Through Frosted Branches", volume = 0.22 },
		{ id = "rbxassetid://91587908006120", title = "Drift Beneath (Ice Cavern)", volume = 0.21 },
		{ id = "rbxassetid://114642820109721", title = "Mist Over the Lake", volume = 0.21 },
	},
	VolcanoMaze = {
		{ id = "rbxassetid://9040211246", title = "Simmering Menace (Caldera)", volume = 0.22 },
		{ id = "rbxassetid://9039689747", title = "Invisible Threat (Deep Magma)", volume = 0.22 },
		{ id = "rbxassetid://9043169852", title = "Defy the Impossible (Volcano Trial)", volume = 0.21 },
	},
	MazeEntrance = {
		{ id = "rbxassetid://118277475533318", title = "Shadows in the Moonlight", volume = 0.22 },
		{ id = "rbxassetid://91020448846549", title = "Secret of the Silence", volume = 0.21 },
		{ id = "rbxassetid://103670885260981", title = "Twilight Harmony (Threshold)", volume = 0.20 },
	},
} :: { [string]: { MusicTrack } }

AudioConfig.Ambience = {
	OceanWaves = { id = "rbxassetid://9112871350", baseVolume = 0.09, deepVolume = 0.14, playbackSpeed = 0.92 },
	DayBirds = { id = "rbxassetid://9112832297", volume = 0.065, playbackSpeed = 1.0 },
	Wind = { id = "rbxassetid://9125742262", volume = 0.12, playbackSpeed = 0.95 },
	Rain = { id = "rbxassetid://9112856553", volume = 0.16, playbackSpeed = 1.0 },
	HeavyRain = { id = "rbxassetid://9112853286", volume = 0.21, playbackSpeed = 1.0 },
	HullWake = { id = "rbxassetid://9112871350", maxVolume = 0.15, playbackSpeed = 1.32 },
	CaveRumble = { id = "rbxassetid://9112795463", volume = 0.09, playbackSpeed = 0.90 },
	Thunder = {
		"rbxassetid://9120015808",
		"rbxassetid://9113169432",
	},
}

return AudioConfig
