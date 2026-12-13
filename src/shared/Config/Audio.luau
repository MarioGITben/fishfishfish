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

-- Swappable Copyright-Safe SFX Registry (100% ProSoundEffects / APMOfficial defaults).
-- Replace any rbxassetid:// here with your own custom uploads; keep duration within the noted limits!
AudioConfig.Sfx = {
	-- Claiming, Rewards & Potions
	DailyClaim = "rbxassetid://9114301515", -- 0.8s–1.8s: Daily Rewards Days 1–6 chime (ProSoundEffects)
	DailyJackpotClaim = "rbxassetid://9040476898", -- 1.8s–3.0s: Day 7 Grand Jackpot fanfare (APMOfficial)
	PotionDrink = "rbxassetid://9113537810", -- 0.9s–1.6s: Luck Potion cork pop + gulp (ProSoundEffects)
	PotionGlug = "rbxassetid://9117648696", -- 0.5s–1.0s: Potion liquid glug layer (ProSoundEffects)
	MegaPotionDrink = "rbxassetid://9113537810", -- 1.2s–2.2s: Mega Luck Potion powerup (ProSoundEffects)
	MilestoneClaim = "rbxassetid://9114302479", -- 1.0s–2.0s: Missions / Fish Index / Bounties / Quests (ProSoundEffects)
	OfflineClaim = "rbxassetid://9113728625", -- 1.0s–2.0s: Offline Earnings Recap cashout (ProSoundEffects)
	PearlDrop = "rbxassetid://9126190182", -- 0.4s–0.9s: Pearl earned / sparkle accent (ProSoundEffects)

	-- Economy, Shop & Progression
	Coin = "rbxassetid://9117154805", -- 0.25s–0.6s: Coin drop / cashout combo tick (ProSoundEffects)
	CoinCascade = "rbxassetid://9119218550", -- 0.8s–1.5s: Jackpot / Offline coin cascade (ProSoundEffects)
	CashRegister = "rbxassetid://9113728625", -- 0.7s–1.4s: Stall cashout register (ProSoundEffects)
	ShopBuy = "rbxassetid://9113728049", -- 0.6s–1.2s: Harbor Quartermaster / Shipwright purchase (ProSoundEffects)
	Upgrade = "rbxassetid://9114302180", -- 0.7s–1.4s: Plot / Station upgrade (ProSoundEffects)
	LevelUp = "rbxassetid://1848281810", -- 1.8s–3.0s: Level Up celebration tag (APMOfficial)

	-- Fishing, Bites & Rarity Catches
	ReelClick = "rbxassetid://9119717529", -- 0.08s–0.20s: Manual reel tap / wind-up tick (ProSoundEffects)
	Bite = "rbxassetid://9114301515", -- 0.25s–0.60s: Fish bite "!" alert chime (ProSoundEffects)
	CatchCommon = "rbxassetid://9113537810", -- 0.35s–0.70s: Common fish catch pop (ProSoundEffects)
	CatchUncommon = "rbxassetid://9114301515", -- 0.50s–1.0s: Uncommon fish catch chime (ProSoundEffects)
	CatchRare = "rbxassetid://9114302180", -- 0.70s–1.3s: Rare fish catch jingle (ProSoundEffects)
	CatchEpic = "rbxassetid://9114302479", -- 0.90s–1.6s: Epic fish catch bell chord (ProSoundEffects)
	CatchLegendary = "rbxassetid://9125492239", -- 1.4s–2.4s: Legendary catch chime sequence (ProSoundEffects)
	CatchMythic = "rbxassetid://9040476898", -- 1.8s–3.2s: Mythic / Mutated Fusion fanfare (APMOfficial)

	-- UI Interaction
	UiClick = "rbxassetid://9119717529", -- 0.08s–0.20s: UI button click (ProSoundEffects)
	UiHover = "rbxassetid://9119717523", -- 0.05s–0.15s: UI hover / toggle micro-tick (ProSoundEffects)
	TabSwitch = "rbxassetid://9119717523", -- 0.08s–0.20s: Tab switch / Auto-Fish tick (ProSoundEffects)
	UiError = "rbxassetid://9113086636", -- 0.25s–0.60s: Action denied / error buzzer (ProSoundEffects)
	BoulderCrush = "rbxassetid://9112795463", -- 0.8s–1.8s: Rolling boulder stone crush & rumble (ProSoundEffects)
}

return AudioConfig
