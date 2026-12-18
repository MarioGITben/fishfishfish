# Run a Fishing Harbor — Project Context Hub

> **Purpose**: Attach `@documents-plan/PROJECT_CONTEXT.md` (+ **one** relevant sub-doc below) on future prompts to eliminate codebase exploration reads and keep token usage low.

## 1. Sub-Document Routing (Attach Only What You Need)

| Task Type | Attach Sub-Document | What's Inside |
|---|---|---|
| Systems, remotes, DataStore, services, UI menus/prompts | [ARCHITECTURE_AND_DATA.md](context/ARCHITECTURE_AND_DATA.md) | `PlayerData` v13 schema (level-curve migration + legacy floor + Storage Chest + Aeolian/Maze Relics + Compass Landmarks + `acceptedChapters` + Daily Boost Caps + Island Bait & 4-Tier Potions + Settings Preferences), replicated attributes (incl. `WindHeadingDeg`, `WindKnots`, `VolcanoShiftEpoch`, `VolcanoMazeSeed`, `MountainMazeSeed`, `PerfTier`/`PerfMode`, `BoatControlMode`, `ShowCompass`, `_OfflineModalOpen`, `_IsAdmin`, `_AdminWalkSpeed`), `Net.luau` remotes, all `30` server service files (`29` booted + `RollService`, incl. `AdminService` + server-only `Config/AdminAccess.luau`), `35` client controllers (incl. lazy-mounted `AdminController`), `8` UI helpers, `25` top-level shared utils (incl. `AdminCatalog.luau`, `MazeGenerator.luau`, `WhirlpoolMath.luau`, `SharkNavigation.luau`), `DisplayOrder` stack. |
| 3D models, MagicaVoxel fish remodels, plot placement, map | [WORLD_AND_ASSETS.md](context/WORLD_AND_ASSETS.md) | World landmarks (incl. **18,200 × 18,200** ocean, **`Workspace.Islands`** modular island folder housing **El Nido Islands**, **Trading Island** [gap-free fishable flowing Spring & 4 Cascade Pools], **Isla de Muerta** + sealed **`IslaDeMuertaBarrier`**, and **MessinaStraitsZone**), `Plot1..8` geometry, exact `MarketCounter`-local CFrame offsets, MagicaVoxel pipeline rules, `5/5` boats, `10/10` stalls, **`5` ocean predator sharks**, **Fish Remodel Tracker** (**`53 / 53` = 100% Complete!**). |
| Creating new Rods/Boats/Stalls/Props/Sharks/Items or splitting model monoliths | [MODULAR_MODELS_ARCHITECTURE.md](MODULAR_MODELS_ARCHITECTURE.md) | Per-model folder architecture (`FishModels/`, `SharkModels/`, `ItemModels/`, `RodModels/`, `PropModels/`, `HudIconModels/`, plus future `BoatModels/`, `StallModels/`), hybrid auto-discovery hook, `--!strict` copy-paste skeletons, anti-bug guardrails, scale table, phased migration roadmap & AI prompt templates. |
| Performance, FPS, graphic tiers, streaming, VFX/lighting budgets | [OPTIMIZATION_ARCHITECTURE.md](OPTIMIZATION_ARCHITECTURE.md) | 4-tier `PerfTier` (`Ultra` / `High` / `Medium` / `Low`) matrix (`PerfConfig.luau`), `StreamingEnabled` & camera/fog rules (First-Person `0.5` + smart max zoom caps), concrete part/light/particle budgets, red-flag anti-patterns, Play Solo perf audit snippet & pre-ship checklist. |
| Prices, drop rates, fish catalog, rods, boats, progression | [CONTENT_AND_ECONOMY.md](context/CONTENT_AND_ECONOMY.md) | All `53` fish (incl. 9 **MessinaStraits** `~3×`, 8 **TradingIsland** `~1.9×`, & 8 **ElNido** `~2.5×` species), `6` rarities (+ bad-luck ramp), `5` sea-only mutations, `Progression.luau` level gates, `8` rods (incl. Trading Island secret hermit **`AquaRod`** & Mountain Vault **`PoseidonRod`**) + Lv.1–5 upgrades + harder Thrash-Surge & Hold-Chance reeling, `5` bags, **4-tier purchasable Storage Chest + Ghost Courier Boat (Chest Lv.1+ & Boat Lv.3+)**, `5` boats w/ `currentResistance`, unified `HarborTrawlNet`, `10` stalls w/ **Stall-Scaled Big/Bulk Sales**, Merchant-only `2× Cash`, Aquarium/Market/Quests/Daily/Titles/Monetization. |
| All questlines, Story NPCs, Dailies & future chapter expansion | [QUESTLINES.md](QUESTLINES.md) | Master reference for Tutorial Steps 1–5, Island 1 (`Harbor Island Story` Ch.1–14), Island 2 (`Messina Trading Co.` Co.1–6), Story NPC directory & strict gating rules, Daily Missions, Bounties, and Future Island/Chapter expansion playbook. |
| Pre-launch deploy, private IDs, security & future patches | [DEPLOY_PLAN.md](DEPLOY_PLAN.md) | Creator Dashboard IDs checklist (`Monetization.luau`, `Badges.luau`), Studio API settings, security hardening status, QA checklist, Patch 1.1 Trading System roadmap. |
| UX principles & mobile/PC visual rules | [design.md](design.md) | Existing harbor UX/UI design principles (3 UI layers, world-first clutter rules, thumb zones, safe areas). |
| Reusable UI components, popups, toasts, world signboards | [UI_COMPONENTS_ARCHITECTURE.md](UI_COMPONENTS_ARCHITECTURE.md) | Wood-and-Brass component registry (`SidePanel`, `createWoodBrassPopup`, `createActionButton`, `createToastRibbon`, `PropKit.createWorldSignboard`), layering map & anti-patterns. |

---

## 2. Project Identity, Stack & Rojo Map

- **Game**: *Run a Fishing Harbor* (Roblox Studio PlaceId `70466078919256`, UniverseId `10780718902`).
- **Language**: Strict Luau (`--!strict`) synced live via **Rojo 7.7.1**.
- **Rojo Tree (`default.project.json`)**:
  - `src/shared` → `ReplicatedStorage.Shared` (`Config/` [34 configs incl. `Admin.luau`, `TradingBeggar.luau` + `Config/Islands/`], `Util/`, `Util/FishModels/` [53 modular catchable fish], `Util/SharkModels/` [3 modular ocean predators: `TigerShark`, `BullShark`, `AbyssalMako`, auto-discovered by `SharkModelBuilder.luau` + shared `SharkNavigation.luau`], `Util/ItemModels/` [1 modular equippable item: `MessinaTorch`], `Util/RodModels/` [2 modular articulated PBR+VFX rods: `AquaRod`, `PoseidonRod`, auto-discovered by `RodModelBuilder.luau`], `Util/HudIconModels/` [60 modular 3D icons incl. `Bag`/`Index`/`Quests`/`Plot`/`Ranks`/`Setup`/`ItemsTab`/`BaitLureIcon`, `ZoneElNidoPalm`, `ZoneTradingCoin`, `SolarSurgeBolt`, `WarningTriangle`, `StorageChestIcon`, `AutoIdleGear`, `Boost2xCash`, `Boost2xExp`, `DailyGiftBox`, `LuckPotionFlask`, `DualLuckPotions`, `MegaLuckFlask`, `SovereignElixirFlask`, `AbyssalElixirFlask`, `JackpotChestCrown`, `MoneyBag`], `Util/PropModels/` [19 reusable prop modules incl. `BaitPotionStall`, `IslandWaterBuilder`, `CoralLagoonBasin`, `MazeProps`, `ShopPedestal`, `VipCrown`, `OfflineHourglass`, `TrawlNetProp`, `TitleCrest`, `FishTankStage`, `QuestDiorama`, `AutoRodRig`, `StationDiorama`, `ChampionsPodium`, `StorageChest`, `HarborBucket`, `AquariumTank`, `BagPack`, `PropKit`], `Net.luau`)
  - `src/server` → `ServerScriptService.Server` (`init.server.luau`, `Config/AdminAccess.luau`, `Services/`, `Util/RateLimiter.luau`, `Util/MazeBuilder.luau`)
  - `src/client` → `StarterPlayer.StarterPlayerScripts.Client` (`init.client.luau`, `State.luau`, `Controllers/`, `UI/`)
  - `tests/HarborTests.spec.luau` → `ServerStorage.Tests` (via `test.project.json`)
- **Workspace Settings**: `StreamingEnabled = true`, `Lighting.Technology = Future` (in `default.project.json`).
- **Module Counts**: `30` server service files (`29` booted incl. `IslandZoneService`, `MessinaService`, `MazeService`, `NpcService`, `ChestService`, `AdminService` + pure `RollService`; `FusionService` retired — mutated fish are strictly sea-only!), `35` client controllers (incl. `AdminController`, `ShopController`, `BaitShopController`, `ChestController`, `ShipwrightController`, `MazeController`, `NpcDialogueController`, `TabOnboardingController`, `CatchFilterController`), `8` UI helpers, `33` shared configs + modular `src/shared/Config/Islands/` (`ElNido`, `TradingIsland`, `IslaDeMuerta` auto-discovered by `IslandRegistry.luau`), **`53` MagicaVoxel catchable fish blueprints (`100%` complete!) + `5` ocean patrol/stalker predator sharks**, `25` top-level shared utils (incl. `AdminCatalog.luau`), plus `tools/pacing_sim.py` economy simulator & `tests/HarborTests.spec.luau`.

---

## 3. Core Architectural Invariants (Never Break These)

1. **100% Server-Authoritative Economy & Ownership**: Server validates proximity, rate limits (`RateLimiter.allow`), tutorial gates (`QuestConfig.checkActionGate`), **player level gates** (`Progression.luau`), cast cooldown (`FishingService`), currency, inventory capacity, and sea-only mutation/giant rolls. Clients only render, animate, and display state from `StateSync` & plot attributes.
2. **DataStore Session Locking & Throttled Saves**: `DataService.luau` (`STORE_NAME = "RunAFishingHarbor_v1"`, `CURRENT_SCHEMA_VERSION = 13`) uses `UpdateAsync` session locks, pure `reconcile(saved)` (including v6→v7 XP-curve conversion with legacy owned-item level floor, v7→v8 `chestLevel`/`chestContents`, v9–v12 Messina/Maze/Compass/Settings migrations, and v13 Island Bait + 4-tier Luck Potions), `syncClient(player)`, `6.2s` coalesced `saveNow(player)`, and synchronous `saveNowBlocking(player)` for `ProcessReceipt`. Always sanitize arrays and whitelist `seenHints` (`SharkBump`, `SharkChomp`, `SkipAllTabGuides`, + `OnboardingHints.ByHintId`) in `reconcile`.
3. **Permanent Fish Index Policy**: Once caught via `InventoryService.addCatch`, species stay permanently discovered in `data.index` even after selling (`InventoryService.onHighRaritySold` is intentionally a no-op).
4. **UI Layering & Clutter Discipline (`design.md`)**:
   - Strictly **one** modal menu open at a time (`UIState.openMenu` dims HUD & disables world prompts).
   - Strictly **one** custom world prompt (`CustomPromptController`, range ≤ 12–18 studs) and non-queuing immediate toasts (`ToastQueue.push`).
   - `InputMode` locks cleanly into `"Touch"` on phones/tablets/Studio Mobile Emulator and `"PC"` on desktop (no flickering).
5. **Unified MagicaVoxel Standard**: All custom voxel fish (`VoxelFishEngine`), rods (`RodModelBuilder`), and architecture (`MagicaVoxelKit`) use **matte `SmoothPlastic`** (plus `Neon` emissives / `Metal` mutations), **`0` Studs surfaces**, **zero black `Highlight` outlines**, articulated `TailPivot` + `TailSegment`, and `25 <= parts < 500`.
6. **Testing & Studio MCP Caveat**:
   - Automated unit suite lives in `tests/HarborTests.spec.luau` (tests pure functions without needing live Players/Remotes).
   - **Important**: Roblox Studio's `Edit` DataModel caches `require()`d modules across edits. Always verify edited/new modules via fresh Play Solo (`start_stop_play` → `execute_luau` on `Server` DataModel), and note that `execute_luau` runs in command-bar identity with a separate module cache from `init.server.luau`.

---

## 4. Quick "How to Extend" Recipes

### Add / Remodel a MagicaVoxel Fish
1. Create `src/shared/Util/FishModels/<FishId>.luau` matching `FishConfig.ById.<FishId>` using `VoxelFishEngine.createGrid` + `VoxelFishEngine.compile` (with `tailSplitZ`, `swimStyle`, `includeHighlight`).
2. `BrickFishBuilder` **auto-discovers** it—zero manual wiring needed!
3. Optionally update `bodyColor`/`accentColor`/`description` in `src/shared/Config/Fish.luau` and add `<FishId>` to `allCustomFish` in `tests/HarborTests.spec.luau`.

### Add a Server System & Remote
1. Register `RemoteEvent` name(s) in `src/shared/Net.luau` (`REMOTE_NAMES`).
2. Add config in `src/shared/Config/` and pure testable + runtime handlers in `src/server/Services/<Name>Service.luau` (with `RateLimiter.allow`).
3. If persisted, bump `CURRENT_SCHEMA_VERSION`, update `PlayerData`, `createDefaultData`, `reconcile`, and `syncClient` in `DataService.luau`.
4. Register in `orderedServices` in `src/server/init.server.luau` and add pure unit tests in `tests/HarborTests.spec.luau`.

### Add a Client Modal Menu
1. Add the menu ID to `export type MenuId` in `src/client/UI/UIState.luau`.
2. Build controller in `src/client/Controllers/<Name>Controller.luau` using `SidePanel.create` + `ChunkyUI`, initialized in `src/client/init.client.luau`.
3. If opened via a world prompt, add metadata/labels in `CustomPromptController.luau` and route `prompt.Name` in `HudController.luau` (`wirePrompt`).

### Add an On-Plot 3D Station / Prop
1. Check exact local offsets in [WORLD_AND_ASSETS.md](context/WORLD_AND_ASSETS.md) relative to `MarketCounter.CFrame` (automatically mirrors for `Plot5..8`).
2. Add builder in `src/shared/Util/HarborPropBuilder.luau`, sync + cleanup in `PlotController.luau` (`PlotVisuals`, `clearPlotDynamicProps`, `refreshPlotVisuals`), and replicate needed state via `PlotService.updatePlotAttributes`.

---

## 5. Maintenance Rule
When adding/renaming services, remotes, `PlayerData` fields, plot stations, or MagicaVoxel fish blueprints, update the relevant line(s) in this hub and its 3 sub-documents in `documents-plan/context/` in the same commit/task so future prompts stay 100% accurate.
