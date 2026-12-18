# Architecture, Data Schema, Remotes & UI Stack

> Attach alongside `@documents-plan/PROJECT_CONTEXT.md` when working on server services, persistence, remotes, client controllers, or UI.

## 1. PlayerData Schema (`DataService.luau` — Schema v13)

- **Store**: `DataStoreService:GetDataStore("RunAFishingHarbor_v1")`, key `"player_" .. UserId`, `UpdateAsync` session lock (`180s` timeout, `60s` autosave, `6.2s` coalesced `saveNow`, synchronous `saveNowBlocking` for Robux `ProcessReceipt`, memory fallback if Studio API access disabled).
- **Schema Migrations**:
  - **v6 → v7 (`DataService.migrateLevelToV7`)**: Converts lifetime XP from the legacy linear curve (`60 + (l-1)*45`) onto the steeper `Progression.xpForNextLevel` curve (`MaxLevel = 65`), then lifts `level` to at least `Progression.computeLegacyLevelFloor(data)` (highest gate among items already owned). All existing owned rods/boats/bags/upgrades remain usable; gates apply only to future purchases (except `MythicZone`, which requires Lv.25 for everyone).
  - **v7 → v8**: Adds purchasable on-plot Storage Chest persistence (`chestLevel = 0..4`, default `0` unowned; `chestContents = {}`) and `settings.autoStockChest` (`false` default).
  - **v9 → v13**: Adds Messina & Maze progression (`lastMessinaTreasureClaim`, `lastMessinaRelicClaims`, `lastVolcanoMazeClaim`, `lastMountainMazeClaim`, `volcanoMazeClears`, `mountainMazeClears`, `mazeFirstClearClaimed`, `mazeRelics`), `acceptedChapters`, `discoveredLandmarks`, `discoveredStations`, `dailyBoostPurchaseDays`, `hotbarSlots`, Island Bait & 4-Tier Potions (`bait` `0..999`, `equippedBait`, `potions` `0..99`, `activeLuckBoost.mutationMultiplier`/`giantChanceMult`), and extended `settings` preferences (`sfxVolume`, `musicVolume`, `perfMode`, `perfModeExplicit`, `mobileSteerSens`, `boatControlMode`, `showCompass`, `showBackRod`).
- **Sub-types**:
  - `CaughtFish`: `{ uid, fishId, rarity, mutation?, mutations?: {string}?, weight, value, source: "Rod"|"AutoRod"|"Net", locked?: boolean }`
  - `BountyData`: `{ fishId, rarity, reward, completedCount }`
  - `ActiveLuckBoost`: `{ potionId, label, bonus, expiresAt }`
- **Top-Level `PlayerData` Fields**:
  - Currency/Progress: `schemaVersion (12)`, `money (100)`, `pearls (0)`, `firstRarePearlGranted`, `xp`, `level (1..65)`, `stats = { totalCatches, totalEarned }`, `lastOnline`, `offlineCapHours (2..4)`, `autoCollectExpiresAt (epoch sec, max +12h cap)`, `doubleCashExpiresAt (epoch sec, 1h non-stacking)`, `dailyBoostPurchaseDays = { [packId]: utcDayKey }`
  - Gear/Unlocks: `rods`, `rodLevels (1..5)`, `equippedRod ("StarterRod")`, `boats`, `equippedBoat`, `items ({ [itemId]: true })`, `nets`, `netLevels = { [netId]: 1..5 }`, `bag ("PocketBucket")`, `hotbarSlots = { ["2".."5"]: uid | "item:<id>" }`, `zones`, `badges`, `equippedTitle (nil until unlocked)`
  - Containers: `bagContents`, `bucketLevel (1..3)`, `bucketContents`, `aquariumLevel (1..4)`, `aquariumContents`, `chestLevel (0..4)`, `chestContents`, `marketStock`, `registerCash`, `customerLevel (1..10)`, `hasEverStocked`, `hasEverCollectedCash`
  - Auto-Fishing: `autoRods (0..3)`, `autoRodTier`, `autoRodRods = { [1..3]: rodId }`
  - Retention/Prefs: `index`, `claimedIndexMilestones`, `questStep (1..6)`, `questProgress`, `storyQuestIndex (1..15)`, `storyQuestProgress`, `companyQuestIndex (1..7)`, `companyQuestProgress`, `talkedNpcs`, `acceptedChapters`, `missions = { Catch10, Sell10, CatchRare, MessinaCatch5 }`, `missionCompletions`, `missionResetDay`, `dailyAllMissionsBonusClaimed`, `bounty`, `dailyStreak`, `lastDailyClaim`, `potions = { LuckPotion, MegaLuckPotion }`, `activeLuckBoost`, `catchFilter`, `marketPressure`, `seenHints` (whitelisted: `SharkBump`, `SharkChomp`, `SkipAllTabGuides`, + all `OnboardingHints.ByHintId`), `processedReceipts`, `lastVipCall`, `sharkWarned`, `sharkDeaths`, `lastTreasureClaim`, `lastMessinaTreasureClaim`, `lastMessinaRelicClaims`, `lastVolcanoMazeClaim`, `lastMountainMazeClaim`, `volcanoMazeClears`, `mountainMazeClears`, `mazeFirstClearClaimed`, `mazeRelics`, `discoveredLandmarks = { [landmarkId]: true }`, `discoveredStations = { [stationId]: true }`, `dailyBeggarXpDay`, `dailyBeggarXpCount`, `settings = { sfx, sfxVolume, music, musicVolume, shake, autoTap, autoFish, autoStock, autoStockChest, lowVfx, perfMode, perfModeExplicit, mobileSteerSens, boatControlMode, showCompass, showBackRod }` (legacy `bait`/`equippedBait` deprecated; `perfMode` supports `"Ultra" | "High" | "Medium" | "Max"`).
- **Hooks**: `DataService.onProfileLoaded(cb)`, `DataService.onStateSynced(cb)` (automatically invokes `PlotService.updatePlotAttributes`).

---

## 2. Replicated World & Plot Attributes

- **Per-Plot (`Workspace.Plots.Plot1..Plot8`, set by `PlotService.updatePlotAttributes`)**:
  - Ownership: `PlotId`, `OwnerUserId`, `OwnerName`
  - Auto-Rods, Nets & Bucket: `AutoRods`, `AutoRodTier`, `AutoRod1Id..3Id`, `AutoRod1Level..3Level`, `BucketLevel`, `BucketCount`, `BucketCapacity`, `PierNetSpec` (`"<tier>:<smallLvl>:<trawlLvl>"`, multiplayer-replicated unified pier net tier/levels), `NetCappedIds` (comma-separated capped net IDs, cleared on `collectBucket`)
  - NPC Market Stall: `CustomerLevel (1..10)`, `StockCount`, `StockCapacity`, `StockIds` (JSON, max 12 display fish), `RegisterCash`
  - Aquarium: `AquariumLevel`, `AquariumCount`, `AquariumCapacity`, `AquariumBonusPct`, `AquariumFishJson` (JSON, max 14 swimmers)
  - Storage Chest: `ChestLevel (0..4)`, `ChestCount`, `ChestCapacity`
  - Side-Space Showcase: `OwnerLevel`, `TopOwnedRodsJson` (JSON, top 3 owned `{ id, level }`), `TrophyFishId`
- **Global (`workspace`)**: `InDemandFishId`, `InDemandEndsAt`, `IsNightTide`, `NightTideRemaining`, `SunriseBlend`, `SunsetBlend`, `SkyPhase`, `WorldCycleEpochServerTime`, `WindHeadingDeg`, `WindKnots`, `VolcanoShiftEpoch`, `VolcanoMazeSeed`, `MountainMazeSeed`.
- **Player attributes**: `ActiveLuckBoost`, `EquippedTitle`, `WhirlpoolEyeSec`, `PerfTier` (`0..3`), `PerfMode` (`"Ultra"|"High"|"Medium"|"Max"`), `LowVfxMode`, `BoatControlMode`, `ShowCompass`, `MobileSteerSens`, `HasNewTitle` (client), `_OfflineModalOpen` (client, coordinates Daily Reward auto-popup), `_HudHidden` / `_DrivingHudHidden`, `_ShopOverlayOpen`, `_MobileAutoFishRowVisible`, `_CompassDialVisible`.

---

## 3. Networking Contract (`src/shared/Net.luau`)

| Domain | Client → Server | Server → Client |
|---|---|---|
| **Core / State** | `RequestState`, `UpdateSettings`, `MarkHintSeen`, `ResetHints`, `SetSprint`, `RequestLeaderboard`, `UnlockCompassLandmark` | `StateSync`, `PlotAssigned`, `ActionError`, `UpgradeFeedback`, `RewardClaimed`, `AchievementUnlocked`, `LevelUp`, `LeaderboardSync` |
| **Fishing** | `Cast`, `Reel`, `UpdateCatchFilter`, `EquipFlexItem`, `SetHotbarSlot` | `CastAccepted`, `Bite`, `ReelProgress`, `CatchResult`, `FishEscaped`, `PlayerFishingFx`, `RareAnnouncement`, `PearlDropped`, `FilterSkipped`, `AutoRodCatch` |
| **Plot / NPC Market** | `CollectBucket`, `StockAll`, `StockHeld`, `CollectCash`, `TeleportHome`, `TeleportStation` | `SellFeedback`, `CustomerSpawn`, `CustomerPurchase`, `OfflineReady` |
| **Aquarium** | `AquariumDeposit`, `AquariumWithdraw`, `UpgradeAquarium` | *(via `StateSync`, `UpgradeFeedback`, `ActionError`)* |
| **Storage Chest / Courier** | `ChestDeposit`, `ChestWithdraw`, `ChestStockMarket`, `UpgradeChest`, `DeliverToChest` | `ChestDelivered` |
| **Shop / Inventory** | `BuyItem`, `EquipRod`, `EquipBoat`, `EquipBait`, `ToggleFishLock`, `LockAllRare`, `EquipTitle` | *(via `StateSync`, `UpgradeFeedback`, `ActionError`)* |
| **Boats / Islands / Messina** | `BoardBoat`, `SailBoat`, `ResetBoat`, `BoatAnchorToggle`, `ToggleBoatLights`, `IslandQuickSell`, `ClaimTreasure`, `ClaimMessinaTreasure`, `SellToMessinaCompany`, `TipMessinaBeggar`, `ShipwrightBoatAction` | `BoatDropped`, `BoatStateSync`, `SharkWarning`, `SharkBump`, `SharkChomp`, `MythicWhirlpool`, `WhirlpoolEject`, `WhirlpoolEyeDeath`, `MessinaTreasureSync`, `ShipwrightBoatResult`, `HotSpotChanged` |
| **Mazes** | `MazeInteract`, `MazeSubmitPuzzle`, `MazeSubmitQuiz`, `MazeTicTacToeMove`, `MazeClaimVault`, `MazeWaystoneReturn`, `MazeMountaineerChoice` | `MazeStateSync`, `MazeOpenPuzzle`, `MazePuzzleFeedback`, `MazeDeathVfx`, `MazeTrapTriggered`, `MazeConduitSurge`, `MazeNpcEvent`, `MazeShiftWarning` |
| **Quests / Daily / VIP** | `ClaimIndexReward`, `ClaimAllIndexRewards`, `ClaimMission`, `ClaimStoryQuest`, `ClaimCompanyQuest`, `TalkToNpc`, `ClaimDailyReward`, `UsePotion`, `CallVipCash`, `RequestCallVipRobux`, `RequestExtraCounterPass`, `RequestAutoCollect12hRobux`, `RequestDoubleCashPass`, `RequestDoubleXpPass` | `BountyCompleted`, `PromptProductPurchase`, `PromptPassPurchase` |

---

## 4. Server Services (`src/server/Services/`, 29 Files: 28 Booted + `RollService`)

Booted sequentially in `src/server/init.server.luau` (`Init()` all → `Start()` all; legacy `FusionService` / `FusionStation` retired):

1. `DataService` — Profile load/save, schema v12 reconcile (`migrateLevelToV7` + legacy level floor + `chestLevel`/`chestContents` + Messina/Maze/Compass/Settings), currency/source-scaled XP (`computeXpGain`, `computeSaleXp`, `addXp` with level-up rewards & `LevelUp` event)/capacity (`getChestCapacity`)/bonus helpers, level-aware `computeNextGoal`, scaled `getAutoRodSpotInfo`, per-frame `task.defer`-coalesced `syncClient`.
2. `PlotService` — Assigns `Plot1..8`, teleports on spawn/home, dirty-checked replicated plot attributes (`setAttrIfChanged` + `plotAttrSigCache`, incl. `Chest*`) & nameplates.
3. `CustomerRigService` — Builds 16 R15 catalog avatar rigs + VIP rig in `ReplicatedStorage.Assets.CustomerRigs`.
4. `RodToolService` — Equips 3D MagicaVoxel fishing rod Tools, Flex Hotbar 3D held fish Tools, & equippable Item Tools (`MessinaTorch`) + unified `hotbarSlots["2".."5"]` (`"item:<id>"` & Fish UIDs).
5. `InventoryService` — `addCatch` (updates Bag/Bucket, Index, source-scaled XP via `DataService.computeXpGain`, hooks), `countOwnedSpecies` (incl. `chestContents`), fish locking.
6. `ShopService` — `buyItem` with server-authoritative `Progression` level gates (`LevelLocked`) across Harbor Shop (Rod/Bag/Boat `5 tiers`/Net/`NetUpgrade` Lv.1–5/OfflineCap/Zone), On-plot (AutoRod/AutoRodSpotUpgrade/BucketUpgrade/CustomerUpgrade `1..10` + Quartermaster-only `AutoCollectPass` & `DoubleCashPass` with strict 24-stud Quartermaster proximity!), and Anywhere (`RodUpgrade`), server-gated `UpdateSettings.autoStock` on active Auto-Collect pass, plus equip handlers.
7. `FishingService` — Server-validated Cast (via `WaterCheck`, `1.5s` `CastCooldown`, Mythic Zone Lv.25 gate, sealed island barrier check) → Bite (`×1.75` delay, scaled filter re-bite, per-player bad-luck `dryStreak` ramp) → harder multi-tap Tug-of-War Reel loop with deterministic Rare+ **Thrash Surges** (`RodsConfig.getThrashState`), Manual Hot Streak bonus (up to `+12%` Hold), and server-authoritative **Catch Hold Chance** (`LineSnapped` escape risk on under-geared rods).
8. `CoralBayService` — Rotating 5m Hot Spot (`+50%` luck), fading arrival luck (`+35%`), Trawler/SolarYacht/RoyalSchooner lagoon bonus, 70% quick-sell, 10m Treasure Cove chest.
9. `MessinaService` — Straits of Messina zone management, Aeolian `MessinaGrandVault` & `AeolianRelicChest_1..2` cooldown claims, `+10%` Messina Export Desk sales (`SellToMessinaCompany`), and Old Matteo beggar XP tips (`TipMessinaBeggar`, 5/day UTC cap).
10. `IslandZoneService` — Auto-discovers modular far islands from `IslandRegistry` (`ElNido`, `TradingIsland`, `IslaDeMuerta`), enforces `ModelStreamingMode = Default` / `LevelOfDetail = Disabled`, spawns sealed `IslaDeMuertaBarrier`, registers island inland water (`WaterCheck`), and triggers chunked `IslandWaterBuilder.ensureAll()` on boot.
11. `MazeService` — Server-authoritative `StromboliSecretCavern` (15×15 hourly-shifting volcano labyrinth) & `SicilySecretMaze` (11×11 mountain labyrinth) traps, co-op puzzle gates, Tic-Tac-Toe two-door fork, Worthiness Quiz, vault claims, and waystone returns.
12. `SharkService` — Uses shared `SharkNavigation.luau` to protect all island beaches, harbors, lagoons, and `InlandWater` pools; requires unobstructed waterline LOS (`findClearAttackOrigin`) before warning/biting; dispatches 5 regional predator species (`GreatWhite`, `MessinaHammerhead`, `TigerShark`, `BullShark`, `AbyssalMako`); handles shark water bump warning, cartoon chomp respawn (zero loss), **Poseidon Zone (`MythicZone`) Abyss Whirlpool** auto-kill, and anti-teleport island bounds checks.
13. `BoatService` — Boat spawning (grand-upscaled 5-tier pier-clear berth offsets `1.5 / 12.5 / 16.5 / 21.0 / 34.0`, `24.0` island parking lane spacing, `38.0` `isPointOnBoatDeck` ceiling, `24..44` `BoardBoatPrompt` range), physics with ownership re-assertion, fast-boat `maxAllowedSpeed` (`2.35×` normal / `2.75×` whirlpool) & speed-scaled seated weld guard, broadside Messina `ShipwrightBoatAction` spawning, visibility-graph obstacle-free Auto-Sail (`computeSafeRoute`, `segmentHitsLandBox`), Mythic Zone Lv.25 & sealed-island sailing gates, stop-to-fish & deck-park auto-hold, auto-redock.
14. `BucketService` — Auto-Rod (1..3, `×1.6` interval) & Common-only Net (`×1.5` interval, `Lv.1–5` scooping speed/bonus multipliers, fixed per-net active caps `4h`, replicates `NetCappedIds` on plot) haul loops filling `bucketContents` + `collectBucket` (clears active net cap timer).
15. `AquariumService` — Deposit (`uid` or `"AllRare"`), Withdraw, 4-tier Aquarium upgrades near plot tank with `Progression` level gates (`Lv.8 / 17 / 27`).
16. `ChestService` — Purchasable 4-tier Storage Chest (`Lv.0` unowned → `Lv.1..4`: `40 / 100 / 220 / 450` cap, `Progression` gates `Lv.4 / 10 / 18 / 28`), Bag deposit (`uid`/`"AllUnlocked"`), withdraw (`uid`/`"FillBag"`), direct `stockMarketFromChest`, and offshore **Ghost Courier Boat** (`DeliverToChest`, `12s` CD, strictly gated on `chestLevel >= 1` AND Boat Tier 3+ `order >= 3` + offshore position, broadcasts `ChestDelivered`).
17. `MarketService` — Seamless `stockFishFromBag` + overflow pull from Storage Chest, **Stall-Scaled Bulk & Big Sales** (`computeCustomerBuyCount` scaling Lv.1–10 up to full-stall sweeps + Big Buyer pre-roll + `3..5` dynamic counter slots `+1` with Pass, Market Pressure, In-Demand `+50%`, Aquarium prestige bonus, VIP `+25%`, Quartermaster `2× Cash`), strict `DataService.isAutoCollectActive`-gated in-game Auto-Idle (Bucket + optional `autoStockChest` sweep & cash auto-collect), `collectRegisterCash`.
18. `QuestService` — Sequential 5-step starter tutorial + **14 Harbor Island Story chapters (`ClaimStoryQuest`)** + **6 Messina Trading Co. contracts (`ClaimCompanyQuest`)** + strict Story NPC `TalkToNpc` briefing validation (`acceptedChapters`) + 4 repeatable daily Harbor Missions (`Catch10`, `Sell10`, `CatchRare`, `MessinaCatch5`, 3×/day + `DailyAllCompleteBonus`).
19. `NpcService` — Spawns & manages Story NPCs (`HarbormasterBarnaby`, `CaptainMaris`, `OldAnglerSal`, `DirectorLorenzo`, `KeeperElena`, `ExplorerSofia`, `OldExplorerRemo`) and Shipwright NPCs across Harbor & Messina.
20. `BountyService` — Rotating Rare+ Fish Bounty (manual/auto rods only; awards Coins + 1 Pearl).
21. `IdleService` — Offline earnings strictly gated by Harbor Shop `OfflineCap` (`2h`–`4h`) + per-net fixed caps (`min(offlineCap, net.capHours)`) & `netLevels` scooping (`240s`/rod catch, `300s`/net haul), completely decoupled from the in-game Quartermaster Auto-Collect Pass.
22. `WorldCycleService` — Authoritative `7m` Day (`5.2 → 18.6` Sunrise/Midday/Sunset) / `3m` Night Tide (`18.6 → 24/0 → 5.2`, `1.5×` net speed + 3 Night Glow fish) cycle delegating to shared `WorldCycleMath.luau`; publishes `WorldCycleEpochServerTime` + wind attributes so clients interpolate `Lighting.ClockTime` & sky visuals at 60–144 FPS with zero 1s stalls.
23. `IndexRewardService` — 10 Fish Index milestones (Coins, Pearls, exclusive `PrismaticIndexRod`).
24. `DailyRewardService` — 7-day calendar (24h cooldown / 48h grace, cash scaling up to `$2,500`) & drinkable Luck Potion activation.
25. `SprintService` — WalkSpeed `16 ↔ 26` (clamped to `9` in Shark Water, `16` in boat).
26. `TitleService` — Overhead player title pills & unlock detection.
27. `MonetizationService` — `CallVipCash` (`$1,500`) / Robux `ProcessReceipt` (blocking save + spawn verify for `CallVip` & `AutoCollect12h`) + Game Passes (`ExtraCounterSlot`, `DoubleCash` `299 R$`, `DoubleXp` `199 R$`).
28. `LeaderboardService` — `OrderedDataStore` Global Top 25 + live Server rankings (`TotalEarned`, `TotalCatches`, `Level`) with rate-limited pushes, Studio offline fallback & `LeaderboardSync`.

*Pure Server Logic & Utilities*:
- `src/server/Services/RollService.luau` — Pure roll math (`rollCatch`, `rollRarity` with shared `RarityConfig.LuckSlope = 0.30` & optional `rareBoost`, `rollMutation`, `rollPearlDrop`, `computeValue`, `computeMutationMultiplier`, `getMythicChance`).
- `src/server/Util/RateLimiter.luau` — `RateLimiter.allow(player, key, cooldownSec)`.
- `src/server/Util/MazeBuilder.luau` — Procedural server builder for Stromboli Volcano (15×15) & Capo Peloro Mountain (11×11) labyrinths.

*Shared Utilities (`src/shared/Util/`, 24 Top-Level Files + 5 Modular Model Folders)*:
- Logic/Helpers (`10`): `CatchRates.luau` (mirrors `RollService` for UI % chances), `CatchFilter.luau` (unified Rarity + Min Weight `kg` + Mutated/Giant/New-Index/Active-Bounty safety auto-skip evaluator & HUD summarizer), `WaterCheck.luau` (6-layer open-water & inland lake/spring/fountain/well cast validator via `registerInlandWaterParts`), `WorldCycleMath.luau` (shared continuous 24h Sunrise/Day/Sunset/Night cycle evaluator & skybox packs), `WhirlpoolMath.luau` (360° Charybdis vortices + global open-ocean `sampleOceanWave` & Messina directional drift current w/ pier/lagoon calm pockets, `isOverAnyIsland`, dynamic Clear/Windy/Rain/Storm scaling), `SharkNavigation.luau` (single-source island AABBs, safe harbors/lagoons/beaches, waterline LOS raycasts, regional shark species resolver, 27 verified clear patrol orbits), `MazeGenerator.luau` (seeded 15×15 & 11×11 maze layout generator), `Format.luau` (`money`/`weight`/`duration`), `WeightedRandom.luau` (`pick`/`uniform`), `Pool.luau` (generic object pool).
- 3D Asset Builders (`14` + 5 folders, *details in `WORLD_AND_ASSETS.md`*): `VoxelFishEngine.luau`, `BrickFishBuilder.luau` (`FishModels/`, 53), `SharkModelBuilder.luau` (`SharkModels/`, 3), `ItemModelBuilder.luau` (`ItemModels/`, 1), `MagicaVoxelKit.luau`, `IconVoxelKit.luau`, `HudIconBuilder.luau` (`HudIconModels/`, 57), `RodModelBuilder.luau`, `BoatBuilder.luau`, `MarketStallBuilder.luau`, `MessinaVoxelBuilder.luau`, `TitleBadgeBuilder.luau`, `HarborPropBuilder.luau` (`PropModels/`, 18 incl. `IslandWaterBuilder`), `ShopPreviewBuilder.luau`.

---

## 5. Client Controllers (`33`), State & UI Architecture

### Entry & State
- `src/client/init.client.luau` — Enforces mobile auto-landscape (`Enum.ScreenOrientation.LandscapeSensor`), mounts the skippable `LoadingScreenController` (`DisplayOrder = 100`, 4-stage world/asset/3D Fish & Rod cache warmup + `[Space]`/`SKIP`), initializes all UI modules & controllers, then calls `State.init()`.
- `src/client/State.luau` — Reactive client mirror of `StateSync` & `PlotAssigned` (`State.get()`, `isSynced()`, `getServerNow()`, `getPlotId()`, `getOwnPlotModel()`, `onChanged`).

### Client Controllers (`src/client/Controllers/`, 34 Files)
- **Core HUD, Prompts & Onboarding (`8`)**: `LoadingScreenController`, `HudController` (Maritime Dark-Navy Glass HUD w/ top-left 3D-icon Cash & PearlShell pills + passive `2× Cash`/`2× EXP` chips, top-right glass status bar `Off Xh` / Weather / `Auto-Idle` / Tide timer + circular Eye toggle, frosted collapsible right-side `QUESTS` card, ultra-slim full-width golden bottom XP bar, Settings drawer w/ **4-tier `PerfConfig` Graphic Settings (`ULTRA`/`HIGH`/`MED`/`LOW`)**, Offline Earnings modal setting `_OfflineModalOpen` attribute for Daily Reward anti-collision, Wood-and-Brass **Missions & Quests** modal w/ `QUESTLINES`/`DAILIES`/`BOUNTIES` 3D left-rail, clear `Step 1/2` → `Step 2/2` sub-steps + `locationHint` + one-click `🧭 TRACK NPC`/`TRACK GOAL` buttons, `Daily Mastery Bonus`, live 3D `QuestDiorama` & `FishTankStage` inspector, `wirePrompt` incl. `ChestPrompt`), `PcHotbarController` (floating 5+4 Maritime Glass dock wings w/ modular 3D icons from `HudIconModels/`), `ContextActionController`, `CustomPromptController` (incl. `ChestPrompt` & Bag+Chest `StockMarketPrompt`), `FlexHotbarController` (beveled metallic-slate riveted 5-slot hotbar w/ sky-blue active glow, permanent 3D `LockPadlock` on Slot 1, Fish & Item support), `TabOnboardingController` (first-visit Lv.1–8 tab coach marks + `?` replay), `NpcDialogueController` (paginated Wood-and-Brass dialogue w/ live 3D NPC portrait & `📍 TRACK` button).
- **Fishing, Sailing & Movement (`7`)**: `FishingController` (3-band zero-overlap **Mystery Bite** Tug-of-War Reeling Bar + **Lv.1+ Player Auto-Fishing `[Z]` + Catch Filter**), `CatchFilterController`, `R6SwimController` (procedural R6 `Motor6D.Transform` swim & swim-idle), `CatchPopupController`, `SprintController`, `BoatAndSharkController` (always-on top-center horizontal Compass Ribbon w/ `CompassLandmarks` + Wind & Ocean Current HUD + `Wheel`/`Arrows`/`Joystick` steering modes + Boost Gauge, PC `KTS` Speedometer, offshore `COURIER` pill & Ghost Courier Skiff + **4-tier lazy proximity streaming for 27 regional sharks** + terrain-aware anti-clipping Stalker & Breaching Charges + Poseidon whirlpool VFX), `BoatMotionController` (R6 `HipHeight == 0` deck-height fix, **hull-local walking displacement carry** eliminating fast-boat backward slipping / forward snap-boosts, `PersistentPerPlayer` boat tracking).
- **Plot, World & Island Visuals (`7`)**: `PlotController` (all 8 plots' 3D Auto-Rods, unified Pier Net, Quartermaster NPC, Aquarium swimmers, Bucket, 4-tier Storage Chest, Market upgrades Lv.1–10, Cash pile, side-space showcase, pooled NPC shoppers w/ `BIG BUYER!` & `BOUGHT OUT!` celebrations), `PlotUpgradeController`, `DioramaMotionController` (strict dark-only `NightLantern` / `NightLanternLight` daytime-off, `PerfTier`-scaled `OceanWaveCrests`, **4-tier `IslandWaterGlass` / `IslandWaterFx` / `IslandWaterLight` LOD**, weather-reactive `CastelloBanner` flutter, & distance-culled Messina ambience), `WeatherAndAudioController` (**zero-part per-island `Terrain` Water biome blending** + exact 4-tier `PerfConfig` `waterWaveScale`/`waterReflScale` & swell audio scaling), `MessinaTownNpcController` (~35 autonomous Capo Peloro & rural NPCs), `MazeController` (Volcano & Mountain maze puzzles, quiz, Tic-Tac-Toe & trap/death VFX), `EffectsController` (3D VFX + shared `90ms` `_HarborLastUiClickAt` UI click SFX debounce).
- **Feature Panels (`12`)**: `BagController` (`FISH → ITEMS → RODS → BOATS → GEAR → TITLES`; `ITEMS` hosts owned Equippables, Bait, & Potions), `ShopController` (Harbor Shop 5-tab & Quartermaster 4-tab w/ 360° Turntable & Showroom), `BaitShopController` (Island Bait & Elixirs Store for Trading Island & Capo Peloro Messina Town w/ per-island exclusivity & 360° Turntable), `ChestController` (Vault Management modal), `IndexController` (7-zone Fish Index + Base Odds & Smart Hunt Clues), `AquariumController`, `AutoRodController`, `DailyRewardController` (7-day calendar + post-Tutorial Step 5 once-per-session auto-popup), `LeaderboardController`, `TeleportController`, `ShipwrightController` (Messina pier broadside boat spawning), `QuestController` (Starter Tutorial & `TRACK` waypoint 3D guide arrow).

### UI Helpers (`src/client/UI/`, 8 Files) & `DisplayOrder` Stack

| `DisplayOrder` | ScreenGui / Module | Role |
|---|---|---|
| `10` | `HudController` (`HarborHudGui`) | Always-on top pills, tutorial/goal chip, mobile drawer |
| `11` | `BoatAndSharkController` (`HarborMaritimeHudGui`) | Top-center compass ribbon & Wind/Current HUD (below modals/toasts) |
| `13` | `ContextActionController` | Mobile lower-right thumb action button |
| `15` | `CustomPromptController` / `PlotUpgradeController` | World `[E]`/`TAP` prompt card & radius upgrade card |
| `25`–`26` | `SidePanel` (`HarborMenusGui`, `Aquarium`, `Chest`) | Unified modal shell (`layout = "Center" | "Right"`) |
| `28` | `NpcDialogueController` (`HarborNpcDialogueGui`) | Paginated 3D-portrait NPC dialogue card |
| `31` | `UiArrowTutorial` (`HarborUiArrowGui`) | Single non-interactive 2D bouncing tutorial pointer |
| `33` | `HudController` (`HarborLevelUpGui`) | Celebratory level-up banner |
| `34` | `RewardClaimModal` (`HarborRewardClaimGui`) | Post-claim celebratory reward pop-up |
| `35` | `HudController` (`HarborOfflineGui`) / `BoatAndSharkController` | Offline Earnings summary (`_OfflineModalOpen`), Achievement & Shark overlays |
| `36` | `RareSaleGuard` (`HarborRareSaleGuardGui`) | Rare+ sale protection dialog + Inventory Lock coach mark |
| `38` | `ToastQueue` (`HarborToastGui`) | Dual-channel (`Center` / `Side`) non-queuing immediate toasts (above modals) |
| `100` | `LoadingScreenController` (`HarborLoadingScreenGui`) | Fullscreen skippable preload screen (`IgnoreGuiInset = true`) |

- **`UIState.MenuId`**: `"Bag" | "Index" | "Quests" | "Shop" | "BaitShop" | "Aquarium" | "Chest" | "Settings" | "Daily" | "AutoRods" | "Leaderboard" | "Teleport" | "CatchFilter" | "MazePuzzle" | "Shipwright"`.
- **UI Styling (`ChunkyUI.luau`, `Palette.luau`, `SidePanel.luau`)**: Unified **0px Sharp Stepped-Pixel Wood-and-Brass Chrome** (`applyPixelChrome`, `LineJoinMode.Miter`, 0 `UICorner`, oak wood-plank headers, 4 brass corner L-brackets, crimson `×` close buttons without `ESC` tags, deep nautical navy frames, slate-navy cards, left-rail 3D nav tabs, stepped-pixel buttons/sliders/toggles, interactive `bindViewportDragSpin` 3D showcases), `ViewportFrame` 3D thumbnails, shared `90ms` `_HarborLastUiClickAt` UI click SFX debounce (zero double-click SFX on tabs) routed to `HarborSfxGroup`, and `InputMode.isPC()` / `isTouch()` auto-switching.
