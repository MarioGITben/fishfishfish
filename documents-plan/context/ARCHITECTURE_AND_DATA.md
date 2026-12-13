# Architecture, Data Schema, Remotes & UI Stack

> Attach alongside `@documents-plan/PROJECT_CONTEXT.md` when working on server services, persistence, remotes, client controllers, or UI.

## 1. PlayerData Schema (`DataService.luau` — Schema v10)

- **Store**: `DataStoreService:GetDataStore("RunAFishingHarbor_v1")`, key `"player_" .. UserId`, `UpdateAsync` session lock (`180s` timeout, `60s` autosave, `6.2s` coalesced `saveNow`, synchronous `saveNowBlocking` for Robux `ProcessReceipt`, memory fallback if Studio API access disabled).
- **Schema Migrations**:
  - **v6 → v7 (`DataService.migrateLevelToV7`)**: Converts lifetime XP from the legacy linear curve (`60 + (l-1)*45`) onto the steeper `Progression.xpForNextLevel` curve (`MaxLevel = 40`), then lifts `level` to at least `Progression.computeLegacyLevelFloor(data)` (highest gate among items already owned). All existing owned rods/boats/bags/upgrades remain usable; gates apply only to future purchases (except `MythicZone`, which requires Lv.25 for everyone).
  - **v7 → v8**: Adds purchasable on-plot Storage Chest persistence (`chestLevel = 0..4`, default `0` unowned; `chestContents = {}`) and `settings.autoStockChest` (`false` default).
- **Sub-types**:
  - `CaughtFish`: `{ uid, fishId, rarity, mutation?, mutations?: {string}?, weight, value, source: "Rod"|"AutoRod"|"Net", locked?: boolean }`
  - `BountyData`: `{ fishId, rarity, reward, completedCount }`
  - `ActiveLuckBoost`: `{ potionId, label, bonus, expiresAt }`
- **Top-Level `PlayerData` Fields**:
  - Currency/Progress: `schemaVersion (11)`, `money (100)`, `pearls (0)`, `firstRarePearlGranted`, `xp`, `level (1..65)`, `stats = { totalCatches, totalEarned }`, `lastOnline`, `offlineCapHours (2..4)`, `autoCollectExpiresAt (epoch sec, max +12h cap)`, `doubleCashExpiresAt (epoch sec, 1h non-stacking)`, `dailyBoostPurchaseDays = { [packId]: utcDayKey }`
  - Gear/Unlocks: `rods`, `rodLevels (1..5)`, `equippedRod ("StarterRod")`, `boats`, `equippedBoat`, `items ({ [itemId]: true })`, `nets`, `netLevels = { [netId]: 1..5 }`, `bag ("PocketBucket")`, `zones`, `badges`, `equippedTitle ("NoviceAngler")`
  - Containers: `bagContents`, `bucketLevel (1..3)`, `bucketContents`, `aquariumLevel (1..4)`, `aquariumContents`, `chestLevel (0..4)`, `chestContents`, `marketStock`, `registerCash`, `customerLevel (1..10)`, `hasEverStocked`
  - Auto-Fishing: `autoRods (0..3)`, `autoRodTier`, `autoRodRods = { [1..3]: rodId }`
  - Retention/Prefs: `index`, `claimedIndexMilestones`, `questStep (1..6)`, `questProgress`, `storyQuestIndex (1..15)`, `storyQuestProgress`, `companyQuestIndex (1..7)`, `companyQuestProgress`, `talkedNpcs`, `acceptedChapters`, `missions = { Catch10, Sell10, CatchRare }`, `bounty`, `dailyStreak`, `lastDailyClaim`, `potions = { LuckPotion, MegaLuckPotion }`, `activeLuckBoost`, `catchFilter`, `marketPressure`, `seenHints` (whitelisted: `SharkBump`, `SharkChomp`), `processedReceipts`, `lastVipCall`, `sharkWarned`, `sharkDeaths`, `lastTreasureClaim`, `discoveredLandmarks = { [landmarkId]: true }`, `discoveredStations = { [stationId]: true }`, `dailyBeggarXpDay`, `dailyBeggarXpCount`, `settings = { sfx, music, shake, autoTap, autoFish, autoStock, autoStockChest, lowVfx, perfMode, perfModeExplicit, mobileSteerSens, boatControlMode, showCompass, showBackRod }` (legacy `bait`/`equippedBait` deprecated; `perfMode` supports `"Ultra" | "High" | "Medium" | "Max"`).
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
- **Global (`workspace`)**: `InDemandFishId`, `InDemandEndsAt`, `IsNightTide`, `NightTideRemaining`, `SunriseBlend`, `SunsetBlend`, `SkyPhase`, `WorldCycleEpochServerTime`.
- **Player attributes**: `ActiveLuckBoost`, `HasNewTitle` (client), `LowVfxMode` (client, mirrored from `settings.lowVfx`).

---

## 3. Networking Contract (`src/shared/Net.luau`)

| Domain | Client → Server | Server → Client |
|---|---|---|
| **Core / State** | `RequestState`, `UpdateSettings`, `MarkHintSeen`, `ResetHints`, `SetSprint`, `RequestLeaderboard` | `StateSync`, `PlotAssigned`, `ActionError`, `UpgradeFeedback`, `RewardClaimed`, `AchievementUnlocked`, `LevelUp`, `LeaderboardSync` |
| **Fishing** | `Cast`, `Reel`, `UpdateCatchFilter`, `EquipFlexItem` | `CastAccepted`, `Bite`, `ReelProgress`, `CatchResult`, `FishEscaped`, `PlayerFishingFx`, `RareAnnouncement`, `PearlDropped`, `FilterSkipped`, `AutoRodCatch` |
| **Plot / NPC Market** | `CollectBucket`, `StockAll`, `StockHeld`, `CollectCash`, `TeleportHome`, `TeleportStation` | `SellFeedback`, `CustomerSpawn`, `CustomerPurchase`, `OfflineReady` |
| **Aquarium** | `AquariumDeposit`, `AquariumWithdraw`, `UpgradeAquarium` | *(via `StateSync`, `UpgradeFeedback`, `ActionError`)* |
| **Storage Chest / Courier** | `ChestDeposit`, `ChestWithdraw`, `ChestStockMarket`, `UpgradeChest`, `DeliverToChest` | `ChestDelivered` |
| **Shop / Inventory** | `BuyItem`, `EquipRod`, `EquipBoat`, `EquipBait`, `ToggleFishLock`, `LockAllRare`, `EquipTitle`, `FuseFish` | `FusionResult` |
| **Boats / Islands** | `BoardBoat`, `SailBoat`, `ResetBoat`, `BoatAnchorToggle`, `IslandQuickSell`, `ClaimTreasure`, `ShipwrightBoatAction` | `BoatDropped`, `BoatStateSync`, `SharkWarning`, `SharkBump`, `SharkChomp`, `MythicWhirlpool`, `WhirlpoolEyeDeath`, `ShipwrightBoatResult`, `HotSpotChanged` |
| **Quests / Daily / VIP** | `ClaimIndexReward`, `ClaimAllIndexRewards`, `ClaimMission`, `ClaimStoryQuest`, `ClaimDailyReward`, `UsePotion`, `CallVipCash`, `RequestCallVipRobux`, `RequestExtraCounterPass`, `RequestAutoCollect12hRobux`, `RequestDoubleCashPass`, `RequestDoubleXpPass` | `BountyCompleted`, `PromptProductPurchase`, `PromptPassPurchase` |

---

## 4. Server Services (`src/server/Services/`, 25 Files: 24 Booted + `RollService`)

Booted sequentially in `src/server/init.server.luau` (`Init()` all → `Start()` all):

1. `DataService` — Profile load/save, schema v8 reconcile (`migrateLevelToV7` + legacy level floor + `chestLevel`/`chestContents`), currency/source-scaled XP (`computeXpGain`, `addXp` with level-up rewards & `LevelUp` event)/capacity (`getChestCapacity`)/bonus helpers, level-aware `computeNextGoal`, scaled `getAutoRodSpotInfo`, per-frame `task.defer`-coalesced `syncClient`.
2. `PlotService` — Assigns `Plot1..8`, teleports on spawn/home, dirty-checked replicated plot attributes (`setAttrIfChanged` + `plotAttrSigCache`, incl. `Chest*`) & nameplates.
3. `CustomerRigService` — Builds 16 R15 catalog avatar rigs + VIP rig in `ReplicatedStorage.Assets.CustomerRigs`.
4. `RodToolService` — Equips 3D MagicaVoxel fishing rod Tools, Flex Hotbar 3D held fish Tools, & equippable Item Tools (`MessinaTorch`) + unified `hotbarSlots["2".."5"]` (`"item:<id>"` & Fish UIDs).
5. `InventoryService` — `addCatch` (updates Bag/Bucket, Index, source-scaled XP via `DataService.computeXpGain`, hooks), `countOwnedSpecies` (incl. `chestContents`), fish locking.
6. `ShopService` — `buyItem` with server-authoritative `Progression` level gates (`LevelLocked`) across Harbor Shop (Rod/Bag/Boat `5 tiers`/Net/`NetUpgrade` Lv.1–5/OfflineCap/Zone), On-plot (AutoRod/AutoRodSpotUpgrade/BucketUpgrade/CustomerUpgrade `1..10` + Quartermaster-only `AutoCollectPass` & **`DoubleCashPass`** with strict 24-stud Quartermaster proximity!), and Anywhere (`RodUpgrade`), server-gated `UpdateSettings.autoStock` on active Auto-Collect pass, plus equip handlers.
7. `FishingService` — Server-validated Cast (via `WaterCheck`, `1.5s` `CastCooldown`, Mythic Zone Lv.25 gate) → Bite (`×1.75` delay, scaled filter re-bite, per-player bad-luck `dryStreak` ramp) → harder multi-tap Tug-of-War Reel loop with deterministic Rare+ **Thrash Surges** (`RodsConfig.getThrashState`), Manual Hot Streak bonus (up to `+12%` Hold), and server-authoritative **Catch Hold Chance** (`LineSnapped` escape risk on under-geared rods).
8. `CoralBayService` — Rotating 5m Hot Spot (`+50%` luck), fading arrival luck (`+35%`), Trawler/SolarYacht/RoyalSchooner lagoon bonus, 70% quick-sell, 10m Treasure Cove chest.
9. `SharkService` — Zero-gap analytic `isInSharkZone` + `BoatService.isPointOnBoatDeck` water rejection, shark water first-bump warning, cartoon chomp respawn (zero loss), **Poseidon Zone (`MythicZone`) Abyss Whirlpool** auto-kill when dropping into Sanctuary water (1.55s spiral pull-in + `MythicWhirlpool` VFX + death), anti-teleport Coral Bay / Mythic Zone bounds checks.
10. `BoatService` — Boat spawning (grand-upscaled 5-tier pier-clear berth offsets `1.5 / 12.5 / 16.5 / 21.0 / 34.0`, `24.0` island parking lane spacing, `38.0` `isPointOnBoatDeck` ceiling for `1.72×` Pirate Schooner, `24..44` `BoardBoatPrompt` range), physics with ownership re-assertion, visibility-graph obstacle-free Auto-Sail (`computeSafeRoute`, `segmentHitsLandBox`), Mythic Zone Lv.25 sailing gate, stop-to-fish & deck-park auto-hold, auto-redock.
11. `BucketService` — Auto-Rod (1..3, `×1.6` interval) & Common-only Net (`×1.5` interval, `Lv.1–5` scooping speed/bonus multipliers, fixed per-net active caps `2h/4h`, replicates `NetCappedIds` on plot) haul loops filling `bucketContents` + `collectBucket` (clears active net cap timer).
12. `AquariumService` — Deposit (`uid` or `"AllRare"`), Withdraw, 4-tier Aquarium upgrades near plot tank with `Progression` level gates (`Lv.8 / 17 / 27`).
13. `ChestService` — Purchasable 4-tier Storage Chest (`Lv.0` unowned → `Lv.1..4`: `40 / 100 / 220 / 450` cap, `Progression` gates `Lv.4 / 10 / 18 / 28`), Bag deposit (`uid`/`"AllUnlocked"`), withdraw (`uid`/`"FillBag"`), direct `stockMarketFromChest`, and offshore **Ghost Courier Boat** (`DeliverToChest`, `12s` CD, strictly gated on `chestLevel >= 1` AND Boat Tier 3+ `order >= 3` + offshore position, broadcasts `ChestDelivered`).
14. `MarketService` — Seamless `stockFishFromBag` + overflow pull from Storage Chest, **Stall-Scaled Bulk & Big Sales** (`computeCustomerBuyCount` scaling Lv.1–10 up to full-stall sweeps + Big Buyer pre-roll + `3..5` dynamic counter slots `+1` with Pass, Market Pressure, In-Demand `+50%`, Aquarium prestige bonus, VIP `+25%`, Quartermaster `2× Cash`), strict `DataService.isAutoCollectActive`-gated in-game Auto-Idle (Bucket + optional `autoStockChest` sweep & cash auto-collect), `collectRegisterCash`.
14. `QuestService` — Sequential 5-step starter tutorial + **11 level-reactive progressive story chapters** (`ClaimStoryQuest`, culminating in `"Next Quest: ???"`) + 3 repeatable Harbor Missions (`Catch10`, `Sell10`, `CatchRare`).
15. `BountyService` — Rotating Rare+ Fish Bounty (manual/auto rods only; awards Coins + 1 Pearl).
16. `IdleService` — Offline earnings strictly gated by Harbor Shop `OfflineCap` (`2h`–`4h`) + per-net fixed caps (`min(offlineCap, net.capHours)`) & `netLevels` scooping (`240s`/rod catch, `300s`/net haul), completely decoupled from the in-game Quartermaster Auto-Collect Pass.
17. `WorldCycleService` — Authoritative `7m` Day (`5.2 → 18.6` Sunrise/Midday/Sunset) / `3m` Night Tide (`18.6 → 24/0 → 5.2`, `1.5×` net speed + 3 Night Glow fish) cycle delegating to shared `WorldCycleMath.luau`; publishes `WorldCycleEpochServerTime` so clients interpolate `Lighting.ClockTime` & sky visuals at 60–144 FPS with zero 1s stalls.
18. `IndexRewardService` — 6 Fish Index milestones (Coins, Pearls, exclusive `PrismaticIndexRod`).
19. `DailyRewardService` — 7-day calendar (24h cooldown / 48h grace) & drinkable Luck Potion activation.
20. `FusionService` — Atomic 3-identical-fish fusion (`70%` avg weight floor, `18%` non-event mutation roll, max 2 stacked).
21. `SprintService` — WalkSpeed `16 ↔ 26` (clamped to `9` in Shark Water, `16` in boat).
22. `TitleService` — Overhead player title pills & unlock detection.
23. `MonetizationService` — `CallVipCash` (`$1,500`) / Robux `ProcessReceipt` (blocking save + spawn verify) + `ExtraCounterSlot` Game Pass (`3→4` NPC slots).
24. `LeaderboardService` — `OrderedDataStore` Global Top 25 + live Server rankings (`TotalEarned`, `TotalCatches`, `Level`) with rate-limited pushes, Studio offline fallback & `LeaderboardSync`.

*Pure Server Logic & Utility*:
- `src/server/Services/RollService.luau` — Pure roll math (`rollCatch`, `rollRarity` with shared `RarityConfig.LuckSlope = 0.30` & optional `rareBoost`, `rollMutation`, `rollPearlDrop`, `computeValue`, `computeMutationMultiplier`, `getMythicChance`).
- `src/server/Util/RateLimiter.luau` — `RateLimiter.allow(player, key, cooldownSec)`.

*Shared Utilities (`src/shared/Util/`, 13 Files)*:
- Logic/Helpers: `CatchRates.luau` (mirrors `RollService` for UI % chances), `CatchFilter.luau` (unified Rarity + Min Weight `kg` + Mutated/Giant/New-Index/Active-Bounty safety auto-skip evaluator & HUD summarizer), `WaterCheck.luau` (6-layer open-water & inland lake/fountain/well cast validator via `registerInlandWaterParts`), `WorldCycleMath.luau` (shared continuous 24h Sunrise/Day/Sunset/Night cycle evaluator & skybox packs), `WhirlpoolMath.luau` (360° Charybdis vortices + global open-ocean `sampleOceanWave` & Messina directional drift current w/ pier calm pockets, `isOverAnyIsland`, dynamic Clear/Windy/Rain/Storm scaling), `Format.luau` (`money`/`weight`/`duration`), `WeightedRandom.luau` (`pick`/`uniform`), `Pool.luau` (generic object pool).
- 3D Asset Builders *(details in `WORLD_AND_ASSETS.md`)*: `VoxelFishEngine.luau`, `BrickFishBuilder.luau`, `MagicaVoxelKit.luau`, `RodModelBuilder.luau`, `BoatBuilder.luau`, `MarketStallBuilder.luau`, `HarborPropBuilder.luau` (delegates Bucket/Aquarium/Chest to `Util/PropModels/`), `ShopPreviewBuilder.luau` (delegates Bag/Bucket/Chest/Aquarium/Station/Podium/Net/OfflineCap/VIP + `ShopPedestal` to `Util/PropModels/`), `HudIconBuilder.luau` (auto-discovers `Util/HudIconModels/`).

---

## 5. Client Controllers (`23`), State & UI Architecture

### Entry & State
- `src/client/init.client.luau` — Enforces mobile auto-landscape (`Enum.ScreenOrientation.LandscapeSensor`), mounts the skippable `LoadingScreenController` (`DisplayOrder = 100`, 4-stage world/asset/3D Fish & Rod cache warmup + `[Space]`/`SKIP`), initializes all UI modules & controllers, then calls `State.init()`.
- `src/client/State.luau` — Reactive client mirror of `StateSync` & `PlotAssigned` (`State.get()`, `getPlotId()`, `getOwnPlotModel()`, `onChanged`).

### Client Controllers (`src/client/Controllers/`)
- **Core HUD & Prompts**: `LoadingScreenController`, `HudController` (Maritime Dark-Navy Glass HUD w/ top-left 3D-icon Cash & PearlShell pills + passive `2× Cash` countdown chip, top-right glass status bar `Off Xh` / Weather / `Auto-Idle` / Tide timer + circular Eye toggle, frosted collapsible right-side `QUESTS` card, ultra-slim full-width golden bottom XP bar, tab-scoped Harbor Shop & Quartermaster, Settings drawer w/ **`⚡ Performance Mode` (`LowVfxMode`)**, Wood-and-Brass **Missions & Quests** modal w/ `QUESTLINES`/`DAILIES`/`BOUNTIES` 3D left-rail, Starter Tutorial (3D guide arrow reserved exclusively here) / collapsible Chapter Subsection Drill-Down (`Ch.X.1`, `Ch.X.2`), `Daily Mastery Bonus`, live 3D `QuestDiorama` & `FishTankStage` inspector, pure-exploration quest/daily/bounty UX (zero NPC/waypoint track helpers), `wirePrompt` incl. `ChestPrompt`), `PcHotbarController` (floating 5+4 Maritime Glass dock wings w/ modular 3D icons from `HudIconModels/` & clean borderless helper letters), `ContextActionController`, `CustomPromptController` (incl. `ChestPrompt` & Bag+Chest `StockMarketPrompt`), `FlexHotbarController` (beveled metallic-slate riveted 5-slot hotbar w/ sky-blue active glow, permanent 3D `LockPadlock` on Slot 1, centered dots in empty slots).
- **Fishing & Movement**: `FishingController` (3-band zero-overlap **Mystery Bite** Tug-of-War Reeling Bar + **unified Lv.1+ Player Auto-Fishing `[Z]` + Catch Filter**), `R6SwimController` (procedural R6 `Motor6D.Transform` swim & swim-idle), `CatchPopupController`, `SprintController`, `BoatAndSharkController` (always-on top-center horizontal Compass Ribbon w/ `CompassLandmarks` + **always-visible Wind & Ocean Current HUD widget** + `Wheel`/`Arrows`/`Joystick` steering modes via Settings PREFERENCES + right-side Boost Gauge, PC `KTS` Speedometer, offshore `COURIER` pill & Ghost Courier Skiff + Stalker Great White Shark + Poseidon whirlpool VFX), `BoatMotionController` (R6 `HipHeight == 0` deck-height fix, position-only deck carry, `PersistentPerPlayer` boat tracking).
- **Plot & World Visuals**: `PlotController` (all 8 plots' 3D Auto-Rods, unified Pier Net, Quartermaster NPC, Aquarium swimmers, Bucket, **purchasable 4-tier 3D MagicaVoxel Storage Chest** w/ delivery lid-pop burst, Market upgrades Lv.1–10, Cash pile, side-space showcase, pooled NPC shoppers w/ **`🛒 BIG BUYER!` approach cue & `🔥 BOUGHT OUT!` multi-coin fountain celebrations**), `PlotUpgradeController`, `DioramaMotionController` (strict **dark-only `NightLantern` / `NightLanternLight` daytime-off** system [unlit `SmoothPlastic` glass + `Enabled = false` in sunny day, warm `Neon` + `PointLight`s at Night Tide/dark Storm], `PerfTier`-scaled all-island-masked 3D `OceanWaveCrests`, weather-reactive `CastelloBanner` flutter, & distance-culled `MessinaLakeAmbience`/`MessinaVolcanoAmbience`), `WeatherAndAudioController` (open-ocean + Messina + Rain/Storm `Terrain.WaterWaveSize`/`WaterWaveSpeed` & swell audio scaling), `MessinaTownNpcController` (~28 autonomous living Capo Peloro NPCs w/ street-walking loops, proximity-gated speech, & Messina lore/waystone/spyglass prompts), `EffectsController`.
- **Feature Panels**: `BagController` (Wood-and-Brass Inventory w/ 6 left-rail 3D tabs `Fish`/`Rods`/`Boats`/`Gear`/`Items`/`Titles`, header capacity bar, per-tab status/sort sub-header, Fish & owned-only Items 3D card grids, brass-cornered 3D Showcase Inspector w/ glow pad & drag-spin [4-row delta table on `Rods`; 2×2 real-stat grids on `Boats`/`Gear`/`Titles`], & unified detached 5-slot hotbar tray for Fish & Items), `ShopController` (Wood-and-Brass Harbor Shop 5-tab `Bags`/`Boats`/`Nets`/`Rods`/`VIP` & Quartermaster 4-tab `Bags`/`AutoCollect`/`DoubleCash`/`DoubleXp`, live `$ Cash | Pearls` pill, smart default selection, persistent 3D thumbnail cache w/ Gold-to-Cyan highlight, right 360° Turntable Inspector atop MagicaVoxel `ShopPedestal` [`Stone`/`Water`], live green stat deltas, Owned-Rod `UPGRADE IN INVENTORY →` shortcut, aligned Wood-and-Brass `360° SHOWROOM` w/ wheel zoom & Boat presets, & Purchase Confirm overlay w/ layered `Esc`), `ChestController` (Wood-and-Brass Vault Management modal w/ 3D Chest Hero Card, segmented capacity bar, `Auto-Stall`/`Fill Bag`/`Stock Stall`/`Store Bag`, rarity-tinted fish list & pagination), `IndexController` (Wood-and-Brass Fish Index w/ 7-zone 3D left-rail + claimable dots, Base Odds (`1.00×`) + Live Luck strip / Rarity / Sort bar, 4-col fish grid displaying Base Odds (`1 in X`), 3D `FishTankStage` inspector w/ Base Odds headline + Luck comparison & Smart Hunt Clues on `???`, & Zone Mastery / `CLAIM ALL` card), `AquariumController`, `AutoRodController` (Wood-and-Brass Auto Rods Manager w/ 3 spot cards, rod assignment list & 360° `AutoRodDiorama` station overview), `DailyRewardController`, `LeaderboardController` (Wood-and-Brass Harbor Leaderboards w/ 3 left-rail 3D tabs `Richest`/`Catches`/`Level`, live 3D `ChampionsPodium` w/ Top-3 nameplates, & `YOUR STANDING` gap-to-next-rank card), `TeleportController` (Wood-and-Brass Harbor Station Travel w/ 2 active Harbor stations + 3 discoverable Messina docks, 3D `StationDiorama` thumbnails & interactive `STATION PREVIEW` stage; pure Station Travel without 3D merchant wayfinder), `QuestController` (strictly 5-step Starter Tutorial 3D guide arrow; post-tutorial guide calls guarded as no-ops).

### UI Helpers (`src/client/UI/`) & `DisplayOrder` Stack

| `DisplayOrder` | ScreenGui / Module | Role |
|---|---|---|
| `10` | `HudController` (`HarborHudGui`) | Always-on top pills, tutorial/goal chip, mobile drawer |
| `11` | `BoatAndSharkController` (`HarborMaritimeHudGui`) | Top-center compass ribbon & Wind/Current HUD (below modals/toasts) |
| `13` | `ContextActionController` | Mobile lower-right thumb action button |
| `15` | `CustomPromptController` / `PlotUpgradeController` | World `[E]`/`TAP` prompt card & radius upgrade card |
| `22` | `ToastQueue` | Dual-channel (`Center` / `Side`) non-queuing immediate toasts |
| `25`–`26` | `SidePanel` (`HarborMenusGui`, `Aquarium`, etc.) | Unified modal shell (`layout = "Center" | "Right"`) |
| `30` | `UiArrowTutorial` | Single non-interactive 2D bouncing tutorial pointer |
| `34` | `RewardClaimModal` | Post-claim celebratory reward pop-up |
| `35` | `BoatAndSharkController` overlays | Achievement & Shark tutorial overlays |
| `36` | `RareSaleGuard` | Rare+ sale protection dialog + Inventory Lock coach mark |

- **`UIState.MenuId`**: `"Bag" | "Index" | "Quests" | "Shop" | "Aquarium" | "Chest" | "Settings" | "Daily" | "AutoRods" | "Leaderboard" | "Teleport" | "CatchFilter" | "MazePuzzle" | "Shipwright"`.
- **UI Styling (`ChunkyUI.luau`, `Palette.luau`, `SidePanel.luau`)**: Unified **Rounded Maritime Arcade** styling (`UICorner`, `LineJoinMode.Round`, subtle vertical bevel gradients on all buttons, **Harbor Wood-and-Brass (`theme = "WoodBrass"`)** modal chrome with oak wood-plank header, 4 brass corner L-brackets, clean rounded red `×` close button, deep nautical navy frame, rounded slate-navy cards, left-rail 3D nav tabs, pill toggle switches, `GothamBold` typography, and interactive `bindViewportDragSpin` 3D showcases) alongside `theme = "Voxel"` legacy panels, `ViewportFrame` 3D thumbnails, crisp throttled tactile UI click/hover/menu-swoosh SFX routed to `HarborSfxGroup`, `InputMode.isPC()` / `isTouch()` auto-switching.
