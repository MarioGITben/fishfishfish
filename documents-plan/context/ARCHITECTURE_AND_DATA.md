# Architecture, Data Schema, Remotes & UI Stack

> Attach alongside `@documents-plan/PROJECT_CONTEXT.md` when working on server services, persistence, remotes, client controllers, or UI.

## 1. PlayerData Schema (`DataService.luau` — Schema v7)

- **Store**: `DataStoreService:GetDataStore("RunAFishingHarbor_v1")`, key `"player_" .. UserId`, `UpdateAsync` session lock (`180s` timeout, `60s` autosave, `6.2s` coalesced `saveNow`, synchronous `saveNowBlocking` for Robux `ProcessReceipt`, memory fallback if Studio API access disabled).
- **Schema v6 → v7 Migration (`DataService.migrateLevelToV7`)**: Converts lifetime XP from the legacy linear curve (`60 + (l-1)*45`) onto the steeper `Progression.xpForNextLevel` curve (`MaxLevel = 40`), then lifts `level` to at least `Progression.computeLegacyLevelFloor(data)` (highest gate among items already owned). All existing owned rods/boats/bags/upgrades remain usable; gates apply only to future purchases (except `MythicZone`, which requires Lv.25 for everyone).
- **Sub-types**:
  - `CaughtFish`: `{ uid, fishId, rarity, mutation?, mutations?: {string}?, weight, value, source: "Rod"|"AutoRod"|"Net", locked?: boolean }`
  - `BountyData`: `{ fishId, rarity, reward, completedCount }`
  - `ActiveLuckBoost`: `{ potionId, label, bonus, expiresAt }`
- **Top-Level `PlayerData` Fields**:
  - Currency/Progress: `schemaVersion (7)`, `money (100)`, `pearls (0)`, `firstRarePearlGranted`, `xp`, `level (1..40)`, `stats = { totalCatches, totalEarned }`, `lastOnline`, `offlineCapHours (2..4)`, `autoCollectExpiresAt (epoch sec, max +8h cap)`
  - Gear/Unlocks: `rods`, `rodLevels (1..5)`, `equippedRod ("StarterRod")`, `boats`, `equippedBoat`, `nets`, `netLevels = { [netId]: 1..5 }`, `bag ("PocketBucket")`, `zones`, `badges`, `equippedTitle ("NoviceAngler")`
  - Containers: `bagContents`, `bucketLevel (1..3)`, `bucketContents`, `aquariumLevel (1..4)`, `aquariumContents`, `marketStock`, `registerCash`, `customerLevel (1..10)`, `hasEverStocked`
  - Auto-Fishing: `autoRods (0..3)`, `autoRodTier`, `autoRodRods = { [1..3]: rodId }`
  - Retention/Prefs: `index`, `claimedIndexMilestones`, `questStep (1..6)`, `questProgress`, `storyQuestIndex (1..12)`, `storyQuestProgress`, `missions = { Catch10, Sell10, CatchRare }`, `bounty`, `dailyStreak`, `lastDailyClaim`, `potions = { LuckPotion, MegaLuckPotion }`, `activeLuckBoost`, `catchFilter`, `marketPressure`, `seenHints` (whitelisted: `SharkBump`, `SharkChomp`), `processedReceipts`, `lastVipCall`, `sharkWarned`, `sharkDeaths`, `lastTreasureClaim`, `settings = { sfx, music, shake, autoTap, autoFish, autoStock }` (legacy `bait`/`equippedBait` deprecated; in-game `⚡ Auto-Idle` toggle `autoStock` is strictly server-gated on active `autoCollectExpiresAt` pass).
- **Hooks**: `DataService.onProfileLoaded(cb)`, `DataService.onStateSynced(cb)` (automatically invokes `PlotService.updatePlotAttributes`).

---

## 2. Replicated World & Plot Attributes

- **Per-Plot (`Workspace.Plots.Plot1..Plot8`, set by `PlotService.updatePlotAttributes`)**:
  - Ownership: `PlotId`, `OwnerUserId`, `OwnerName`
  - Auto-Rods, Nets & Bucket: `AutoRods`, `AutoRodTier`, `AutoRod1Id..3Id`, `AutoRod1Level..3Level`, `BucketLevel`, `BucketCount`, `BucketCapacity`, `PierNetSpec` (`"<tier>:<smallLvl>:<trawlLvl>"`, multiplayer-replicated unified pier net tier/levels), `NetCappedIds` (comma-separated capped net IDs, cleared on `collectBucket`)
  - NPC Market Stall: `CustomerLevel (1..10)`, `StockCount`, `StockCapacity`, `StockIds` (JSON, max 12 display fish), `RegisterCash`
  - Aquarium: `AquariumLevel`, `AquariumCount`, `AquariumCapacity`, `AquariumBonusPct`, `AquariumFishJson` (JSON, max 14 swimmers)
  - Side-Space Showcase: `OwnerLevel`, `TopOwnedRodsJson` (JSON, top 3 owned `{ id, level }`), `TrophyFishId`
- **Global (`workspace`)**: `InDemandFishId`, `InDemandEndsAt`, `IsNightTide`, `NightTideRemaining`.
- **Player attributes**: `ActiveLuckBoost`, `HasNewTitle` (client).

---

## 3. Networking Contract (`src/shared/Net.luau`)

| Domain | Client → Server | Server → Client |
|---|---|---|
| **Core / State** | `RequestState`, `UpdateSettings`, `MarkHintSeen`, `ResetHints`, `SetSprint`, `RequestLeaderboard` | `StateSync`, `PlotAssigned`, `ActionError`, `UpgradeFeedback`, `RewardClaimed`, `AchievementUnlocked`, `LevelUp`, `LeaderboardSync` |
| **Fishing** | `Cast`, `Reel`, `UpdateCatchFilter`, `EquipFlexItem` | `CastAccepted`, `Bite`, `ReelProgress`, `CatchResult`, `FishEscaped`, `PlayerFishingFx`, `RareAnnouncement`, `PearlDropped`, `FilterSkipped`, `AutoRodCatch` |
| **Plot / NPC Market** | `CollectBucket`, `StockAll`, `StockHeld`, `CollectCash`, `TeleportHome`, `TeleportStation` | `SellFeedback`, `CustomerSpawn`, `CustomerPurchase`, `OfflineReady` |
| **Aquarium** | `AquariumDeposit`, `AquariumWithdraw`, `UpgradeAquarium` | *(via `StateSync`, `UpgradeFeedback`, `ActionError`)* |
| **Shop / Inventory** | `BuyItem`, `EquipRod`, `EquipBoat`, `EquipBait`, `ToggleFishLock`, `LockAllRare`, `EquipTitle`, `FuseFish` | `FusionResult` |
| **Boats / Islands** | `BoardBoat`, `SailBoat`, `ResetBoat`, `BoatAnchorToggle`, `IslandQuickSell`, `ClaimTreasure` | `BoatDropped`, `BoatStateSync`, `SharkWarning`, `SharkBump`, `SharkChomp`, `MythicWhirlpool`, `HotSpotChanged` |
| **Quests / Daily / VIP** | `ClaimIndexReward`, `ClaimAllIndexRewards`, `ClaimMission`, `ClaimStoryQuest`, `ClaimDailyReward`, `UsePotion`, `CallVipCash`, `RequestCallVipRobux`, `RequestExtraCounterPass` | `BountyCompleted`, `PromptProductPurchase`, `PromptPassPurchase` |

---

## 4. Server Services (`src/server/Services/`, 25 Files: 24 Booted + `RollService`)

Booted sequentially in `src/server/init.server.luau` (`Init()` all → `Start()` all):

1. `DataService` — Profile load/save, schema v7 reconcile (`migrateLevelToV7` + legacy level floor), currency/source-scaled XP (`computeXpGain`, `addXp` with level-up rewards & `LevelUp` event)/capacity/bonus helpers, level-aware `computeNextGoal`, scaled `getAutoRodSpotInfo`, `syncClient`.
2. `PlotService` — Assigns `Plot1..8`, teleports on spawn/home, syncs replicated plot attributes & nameplates.
3. `CustomerRigService` — Builds 16 R15 catalog avatar rigs + VIP rig in `ReplicatedStorage.Assets.CustomerRigs`.
4. `RodToolService` — Equips 3D MagicaVoxel fishing rod Tools & Flex Hotbar 3D held fish Tools.
5. `InventoryService` — `addCatch` (updates Bag/Bucket, Index, source-scaled XP via `DataService.computeXpGain`, hooks), `countOwnedSpecies`, fish locking.
6. `ShopService` — `buyItem` with server-authoritative `Progression` level gates (`LevelLocked`) across Harbor Shop (Rod/Bag/Boat `5 tiers`/Net/`NetUpgrade` Lv.1–5/OfflineCap/Zone), On-plot (AutoRod/AutoRodSpotUpgrade/BucketUpgrade/CustomerUpgrade `1..10` + Quartermaster Auto-Collect Pass), and Anywhere (`RodUpgrade`), server-gated `UpdateSettings.autoStock` on active Auto-Collect pass, plus equip handlers.
7. `FishingService` — Server-validated Cast (via `WaterCheck`, `1.5s` `CastCooldown`, Mythic Zone Lv.25 gate) → Bite (`×1.75` delay, scaled filter re-bite, per-player bad-luck `dryStreak` ramp) → multi-tap Reel loop.
8. `CoralBayService` — Rotating 5m Hot Spot (`+50%` luck), fading arrival luck (`+35%`), Trawler/SolarYacht/RoyalSchooner lagoon bonus, 70% quick-sell, 10m Treasure Cove chest.
9. `SharkService` — Zero-gap analytic `isInSharkZone` + `BoatService.isPointOnBoatDeck` water rejection, shark water first-bump warning, cartoon chomp respawn (zero loss), **Poseidon Zone (`MythicZone`) Abyss Whirlpool** auto-kill when dropping into Sanctuary water (1.55s spiral pull-in + `MythicWhirlpool` VFX + death), anti-teleport Coral Bay / Mythic Zone bounds checks.
10. `BoatService` — Boat spawning (grand-upscaled 5-tier pier-clear berth offsets `1.5 / 12.5 / 16.5 / 21.0 / 27.0`, `24.0` island parking lane spacing, `24.0` `isPointOnBoatDeck` ceiling, `24..38` `BoardBoatPrompt` range), physics with ownership re-assertion, visibility-graph obstacle-free Auto-Sail (`computeSafeRoute`, `segmentHitsLandBox`), Mythic Zone Lv.25 sailing gate, stop-to-fish & deck-park auto-hold, auto-redock.
11. `BucketService` — Auto-Rod (1..3, `×1.6` interval) & Common-only Net (`×1.5` interval, `Lv.1–5` scooping speed/bonus multipliers, fixed per-net active caps `2h/4h`, replicates `NetCappedIds` on plot) haul loops filling `bucketContents` + `collectBucket` (clears active net cap timer).
12. `AquariumService` — Deposit (`uid` or `"AllRare"`), Withdraw, 4-tier Aquarium upgrades near plot tank with `Progression` level gates (`Lv.8 / 17 / 27`).
13. `MarketService` — `stockFishFromBag`, NPC customer spawn/purchase loop (`executeCustomerPurchase`, Market Pressure, In-Demand `+50%`, Aquarium prestige bonus, VIP `+25%`), strict `DataService.isAutoCollectActive`-gated in-game Auto-Idle (both sale auto-collect & stock sweep), `collectRegisterCash`.
14. `QuestService` — Sequential 5-step starter tutorial + **11 level-reactive progressive story chapters** (`ClaimStoryQuest`, culminating in `"Next Quest: ???"`) + 3 repeatable Harbor Missions (`Catch10`, `Sell10`, `CatchRare`).
15. `BountyService` — Rotating Rare+ Fish Bounty (manual/auto rods only; awards Coins + 1 Pearl).
16. `IdleService` — Offline earnings strictly gated by Harbor Shop `OfflineCap` (`2h`–`4h`) + per-net fixed caps (`min(offlineCap, net.capHours)`) & `netLevels` scooping (`240s`/rod catch, `300s`/net haul), completely decoupled from the in-game Quartermaster Auto-Collect Pass.
17. `WorldCycleService` — `7m` Day / `3m` Night Tide lighting cycle (`1.5×` net speed + 3 Night Glow fish).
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

*Shared Utilities (`src/shared/Util/`, 11 Files)*:
- Logic/Helpers: `CatchRates.luau` (mirrors `RollService` for UI % chances), `CatchFilter.luau` (unified Rarity + Min Weight `kg` + Mutated/Giant/New-Index/Active-Bounty safety auto-skip evaluator & HUD summarizer), `WaterCheck.luau` (6-layer open-water cast validator), `Format.luau` (`money`/`weight`/`duration`), `WeightedRandom.luau` (`pick`/`uniform`), `Pool.luau` (generic object pool).
- 3D Asset Builders *(details in `WORLD_AND_ASSETS.md`)*: `VoxelFishEngine.luau`, `BrickFishBuilder.luau`, `MagicaVoxelKit.luau`, `RodModelBuilder.luau`, `BoatBuilder.luau`, `HarborPropBuilder.luau`.

---

## 5. Client Controllers (`23`), State & UI Architecture

### Entry & State
- `src/client/init.client.luau` — Enforces mobile auto-landscape (`Enum.ScreenOrientation.LandscapeSensor`), mounts the skippable `LoadingScreenController` (`DisplayOrder = 100`, 4-stage world/asset/3D Fish & Rod cache warmup + `[Space]`/`SKIP`), initializes all UI modules & controllers, then calls `State.init()`.
- `src/client/State.luau` — Reactive client mirror of `StateSync` & `PlotAssigned` (`State.get()`, `getPlotId()`, `getOwnPlotModel()`, `onChanged`).

### Client Controllers (`src/client/Controllers/`)
- **Core HUD & Prompts**: `LoadingScreenController` (skippable full-screen Dark Voxel Harbor preloader w/ 20-segment bar, live stage %, rotating tips & silent background cache warmup), `HudController` (Clean Dark Voxel 0px HUD w/ top-center Tutorial Progress bar strictly for Steps 1–5 that flashes `"✅ HARBOR TUTORIAL COMPLETE!"` and fades out permanently once done, Cash/Pearls top-left, merged top-right bar w/ tiny `⏱ Off Xh` `OfflineCapChip` + **`⚡ Auto-Idle` `AutoIdleBtn`** [toggleable `ON ↔ PAUSED` only while pass active; non-toggleable when expired + attaches 3D Quartermaster guide arrow] + `TideChip` + Potion pill below live `TopbarInset`, **minimal floating right-side `Quests` HUD tracker** w/ horizontal fade scrim, collapse chevron, smart tutorial/story-chapter/`Next Quest: ???`/mission/bounty priority, sleek cyan/green bars, Cash+XP+Pearl rewards & `ZIndex = 31` 1-tap direct Claim, `SideToastCard` top-left, full-width bottom EXP bar, **anti-flicker tab-scoped Harbor Shop & Quartermaster** w/ preserved `CanvasPosition` + clickable **360° Drag-to-Rotate `ShopShowroomOverlay`** on every 3D Shop row, Missions w/ `computeMissionsSignature`, Settings, `wirePrompt`), `PcHotbarController` (PC-only **Bottom-Docked Open-Sides Voxel Bar** — 5 left + 5 right pixel icon tiles flanking the center hotbar so left/right harbor sides stay 100% open), `ContextActionController` (mobile thumb action button w/ cast cooldown fill), `CustomPromptController` (0px Miter double-bordered dark voxel `[E]`/`TAP` prompts), `FlexHotbarController` (bottom-center square voxel tray w/ `[1]` Rod + `[2..5]` top 4 caught 3D fish w/ mutation preview & gold pixel active frame).
- **Fishing & Movement**: `FishingController` (bite timing bar, Lv.1+ **Player Auto-Fishing** toggle pill + `[Z]` shortcut w/ uncapped full rarity table incl. Legendary/Mythic that **persists smoothly while HUD menus/tabs are open** [hides `biteBarBtn` behind open menus & routes catches to subtle toasts], **clickable Auto-Skip Catch Filter info/guide pill** w/ live skip counter & 6-skip anti-overfilter nudge, strict held-Rod `[1]` guard that pauses Auto-Fish & cancels active casts whenever switching to hotbar `[2..5]` or empty hand, and co-op boat-stopped fishing from seats or deck, high-tier Captain+ Auto-Tap assist, `1.5s` `CastCooldownPill` re-baiting bar), `CatchPopupController` (3D fish catch modal w/ sunburst glow & value count-up), `SprintController` (Left/RightShift), `BoatAndSharkController` (co-op crew passenger HUD w/ touch-only **`MobileBoatBoostBtn`**, Return-to-Dock button removed, Tailgating→Circling→Lunging `StalkerGreatWhite` open-water shark, shark tutorial, Poseidon whirlpool VFX), `BoatMotionController` (60–144 FPS local helm steering, **per-model Boat Boost** via PC `LeftShift`/`RightShift` & mobile boost button, wave bob/roll/pitch via `HullMotionJoint`, animated oars/sails/radar/crane, spinning propellers & bow spray).
- **Plot & World Visuals**: `PlotController` (all 8 plots' 3D Auto-Rods w/ spatial `AutoRodPlop` audio, **single unified shoreline-mounted 3D Pier Net** [`PierNet_Unified` at `MarketCounter`-local `(28.8, -1.7, -31.8)` facing `-Z` over `PlotWater`, replicated multiplayer via `PierNetSpec`, scaling across 3 visual tiers + Scoop Lv.1–5 with water-surface foam ripple, `1–3` visible basket haul fish & owner-only `NetCapBillboard`], Quartermaster NPC, Aquarium swimmers, Bucket, Market upgrades w/ Lv.6–8 live animations, Cash pile, side-space Rod Rack / Trophy Pedestal / Nautical Stand, Harbor Plaza showcase pedestals, pooled NPC customers, ambient townsfolk), `PlotUpgradeController` (level-aware radius rings + upgrade card), `DioramaMotionController` (lanterns, lighthouse beam, wave bobbers, clouds), `EffectsController` (35+ cue unique SFX engine routed via `SoundService.HarborSfxGroup` w/ DSP reverb/chorus/EQ layers, `minGap` per-cue spam throttling, musical combo pitch-climbing, 3D spatial `playSoundAt`, 5 distinct rod-tier casts, 6 distinct rarity catch fanfares & bite signatures, Poseidon whirlpool/fusion/pearl/level-up/UI cues + RichText color-coded `TextChatService` system announcements by rarity/type + pooled VFX, rod tier/upgrade FX, water geyser + trophy hoist + sunburst catch animations, merged `ActionError` toasts, splash, bobber, camera shake, floating text).
- **Feature Panels**: `BagController` (centered 0px pixel-RPG Inventory w/ anti-flicker upgrade-affordability & unlocked-title bitmasks, deterministic `ipairs` signatures incl. `netLevels`/`offlineCapHours` & preserved `CanvasPosition`, header Search bar, Fish/Rods/Boats/Gear [with Scoop Lv & fixed net cap]/Titles tabs, full-width Rarity filter pills, dedicated Bag **Weight Filter** (`All / 5kg+ / 15kg+ / 50kg+ / Giants Only`), 4-way **Sort** (`Value / Rarity / Weight ↓ / Weight ↑`), upgraded Lv.1+ **Catch Filter Drawer** w/ 1-tap presets, Rarity toggles, Min Weight `kg` presets + custom numeric input, Mutated/Giant/New-Index safety keeps & inline Auto-Fish filter guide, responsive 3D fish card grid w/ live animated rotating sunbursts on Top-4 & Rare+ cards), `IndexController` (signature-fingerprinted zero-reload-loop grid w/ `computeGridSignature`, in-place tile selection without viewport destruction, memoized 3D Inspector, preserved scroll offset, top Zone pill strip + detached right-side square Rarity rail + live `% Catch Chance`), `AquariumController` (level-gated tank upgrades), `AutoRodController`, `FusionController`, `DailyRewardController`, `LeaderboardController` (3D Harbor Pavilion + Global/Server rankings modal), `TeleportController` (3-station Harbor Travel modal: My Plot, unified Harbor Plaza, Shallow Dock), `QuestController` (player-attached 3D guide arrow + `showQuartermasterGuide()`).

### UI Helpers (`src/client/UI/`) & `DisplayOrder` Stack

| `DisplayOrder` | ScreenGui / Module | Role |
|---|---|---|
| `10` | `HudController` (`HarborHudGui`) | Always-on top pills, tutorial/goal chip, mobile drawer |
| `13` | `ContextActionController` | Mobile lower-right thumb action button |
| `15` | `CustomPromptController` / `PlotUpgradeController` | World `[E]`/`TAP` prompt card & radius upgrade card |
| `22` | `ToastQueue` | Dual-channel (`Center` / `Side`) non-queuing immediate toasts |
| `25`–`26` | `SidePanel` (`HarborMenusGui`, `Aquarium`, etc.) | Unified modal shell (`layout = "Center" | "Right"`) |
| `30` | `UiArrowTutorial` | Single non-interactive 2D bouncing tutorial pointer |
| `34` | `RewardClaimModal` | Post-claim celebratory reward pop-up |
| `35` | `BoatAndSharkController` overlays | Achievement & Shark tutorial overlays |
| `36` | `RareSaleGuard` | Rare+ sale protection dialog + Inventory Lock coach mark |

- **`UIState.MenuId`**: `"Bag" | "Index" | "Quests" | "Shop" | "Fusion" | "Aquarium" | "Settings" | "Daily" | "AutoRods" | "Leaderboard" | "Teleport"`.
- **UI Styling (`ChunkyUI.luau`, `Palette.luau`, `SidePanel.luau`)**: **MagicaVoxel Clean Dark Voxel (Flat Retro Pixel-RPG)** system — strictly `0px` square boxes with `LineJoinMode.Miter` double pixel borders, `4×4` corner pixel rivets, flat matte solid color blocks (zero gloss/gradients), `Enum.Font.Arcade` pixel headers/badges/numbers + `Enum.Font.GothamBold` readable body copy, shared live rotating `SunburstSpinner` light-ray engine (`addCardAura` / `tintCardAura`), segmented pixel progress bars (`addPixelProgressSegments`), responsive auto-fitting `bindResponsiveGrid`, `ViewportFrame` fish thumbnails w/ mutation support, crisp throttled tactile UI click/hover/menu-swoosh SFX routed to `HarborSfxGroup`, `InputMode.isPC()` / `isTouch()` auto-switching.
