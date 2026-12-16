--!strict

-- Centralized Cozy Music Playlists, Coastal/Weather Ambience & Swappable Copyright-Safe SFX Registry
-- All Music tracks are verified official APMOfficial Roblox Creator Store assets.
-- All Ambience & SFX defaults are verified official ProSoundEffects / APMOfficial / Roblox assets.
-- Swap any rbxassetid:// here to customize your soundtrack or SFX without touching controller logic!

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
		{ id = "rbxassetid://1840034734", title = "First Light of Day (Harbor Dawn)", volume = 0.22 },
		{ id = "rbxassetid://9041808141", title = "On Our Way (Harbor Morning)", volume = 0.22 },
	},
	Night = {
		{ id = "rbxassetid://1837523950", title = "Reminiscence (Night Tide)", volume = 0.22 },
		{ id = "rbxassetid://9039615547", title = "Flashbulb Memory (Piano & Chimes)", volume = 0.21 },
		{ id = "rbxassetid://1840052411", title = "Bittersweet Memories (Starlight)", volume = 0.20 },
		{ id = "rbxassetid://71475405880042", title = "Air of Peace (Moonlit Pier)", volume = 0.20 },
		{ id = "rbxassetid://9042152099", title = "Peaceful Grace (Starlight Pier)", volume = 0.21 },
	},
	Storm = {
		{ id = "rbxassetid://1836922577", title = "Droplet (Rainy Harbor)", volume = 0.21 },
		{ id = "rbxassetid://1835322104", title = "Hopeful Contemplation", volume = 0.20 },
		{ id = "rbxassetid://1840052411", title = "Bittersweet Memories (Cozy Rain)", volume = 0.19 },
		{ id = "rbxassetid://9045877512", title = "Eggshell (Rainy Shelter)", volume = 0.21 },
	},
	OpenSea = {
		{ id = "rbxassetid://1837231677", title = "Atlantic Edge (Open Sea)", volume = 0.22 },
		{ id = "rbxassetid://1846800656", title = "Flight Of The Corsairs", volume = 0.22 },
		{ id = "rbxassetid://9043596176", title = "Morning Paper (Fair Winds)", volume = 0.21 },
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
		{ id = "rbxassetid://9045016418", title = "High Whisps (Frost Peak)", volume = 0.22 },
		{ id = "rbxassetid://1840493222", title = "Ghost Child (Ice Cavern)", volume = 0.21 },
		{ id = "rbxassetid://9043630294", title = "Gamma (Frozen Mist)", volume = 0.21 },
	},
	VolcanoMaze = {
		{ id = "rbxassetid://9040211246", title = "Simmering Menace (Caldera)", volume = 0.22 },
		{ id = "rbxassetid://9039689747", title = "Invisible Threat (Deep Magma)", volume = 0.22 },
		{ id = "rbxassetid://9043169852", title = "Defy the Impossible (Volcano Trial)", volume = 0.21 },
	},
	MazeEntrance = {
		{ id = "rbxassetid://9045016418", title = "High Whisps (Ancient Threshold)", volume = 0.22 },
		{ id = "rbxassetid://1840524724", title = "Ghostly Voices (Cavern Gate)", volume = 0.21 },
		{ id = "rbxassetid://9043632712", title = "Gamma (Twilight Echo)", volume = 0.20 },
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

-- Swappable Copyright-Safe SFX Registry (Custom Universe Uploads + verified ProSoundEffects defaults).
-- Replace any rbxassetid:// here to swap SFX without touching controller logic!
AudioConfig.Sfx = {
	-- Claiming, Rewards & Potions
	DailyClaim = "rbxassetid://116574473252046", -- Custom Universe SFX: dailyclaim
	DailyJackpotClaim = "rbxassetid://77441508523733", -- Custom Universe SFX: dailyjackpotclaim
	PotionDrink = "rbxassetid://128365760889573", -- Custom Universe SFX: potiondrink1
	PotionGlug = "rbxassetid://138526107664208", -- Custom Universe SFX: potionglug
	MegaPotionDrink = "rbxassetid://128365760889573", -- Custom Universe SFX: potiondrink1 (deeper pitch/chorus layer)
	MilestoneClaim = "rbxassetid://102939130002498", -- Custom Universe SFX: milestoneclaim
	OfflineClaim = "rbxassetid://127920024606077", -- Custom Universe SFX: offlineclaim
	PearlDrop = "rbxassetid://9126190182", -- Official ProSoundEffects default (safe)

	-- Economy, Shop & Progression
	Coin = "rbxassetid://113128034399171", -- Custom Universe SFX: Coin
	CoinCascade = "rbxassetid://112178027621703", -- Custom Universe SFX: CoinCascade
	CashRegister = "rbxassetid://117408631267699", -- Custom Universe SFX: cashregister
	ShopBuy = "rbxassetid://104395830334069", -- Custom Universe SFX: shopbuy
	Upgrade = "rbxassetid://140420010357892", -- Custom Universe SFX: upgrade
	LevelUp = "rbxassetid://129762062328650", -- Custom Universe SFX: levelup

	-- Fishing, Bites & Rarity Catches
	ReelClick = "rbxassetid://137878464651479", -- Custom Universe SFX: ReelClick
	Bite = "rbxassetid://9114301515", -- Official ProSoundEffects default (safe)
	CatchCommon = "rbxassetid://9113537810", -- Official ProSoundEffects default (safe)
	CatchUncommon = "rbxassetid://9114301515", -- Official ProSoundEffects default (safe)
	CatchRare = "rbxassetid://126591725810852", -- Custom Universe SFX: catchrare
	CatchEpic = "rbxassetid://123649246609584", -- Custom Universe SFX: catchepic
	CatchLegendary = "rbxassetid://100705413467332", -- Custom Universe SFX: catchlegendary
	CatchMythic = "rbxassetid://130063690543337", -- Custom Universe SFX: catchmythic

	-- UI Interaction & World
	UiClick = "rbxassetid://84122623339972", -- Custom Universe SFX: UiClick
	UiHover = "rbxassetid://103259480165760", -- Custom Universe SFX: UiHover
	TabSwitch = "rbxassetid://101200093167101", -- Custom Universe SFX: TabSwitch
	UiError = "rbxassetid://128690968051195", -- Custom Universe SFX: UiError
	BoulderCrush = "rbxassetid://118980695036034", -- Custom Universe SFX: boulder
}

return AudioConfig
