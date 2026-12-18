# Run a Fishing Harbor — Workspace Rules

> Concise always-on invariants distilled from `documents-plan/`. For full specs, read only the matching sub-doc below on demand.

## Sub-Document Routing (`documents-plan/`)
- Systems, DataStore v12, remotes, services, controllers, UI stack → `documents-plan/context/ARCHITECTURE_AND_DATA.md`
- World coordinates, plots (`MarketCounter`-local), MagicaVoxel pipeline, fish/shark/boat/stall trackers → `documents-plan/context/WORLD_AND_ASSETS.md`
- Creating/migrating Rods, Boats, Stalls, Props, Fish, Sharks, Items, or 3D HUD Icons → `documents-plan/MODULAR_MODELS_ARCHITECTURE.md` (and `.agents/skills/modular-models/SKILL.md`)
- FPS, 4-tier `PerfTier`, streaming, camera/fog, part/light/particle budgets → `documents-plan/OPTIMIZATION_ARCHITECTURE.md`
- Fish catalog, rarities, rods, boats, economy & progression gates → `documents-plan/context/CONTENT_AND_ECONOMY.md`
- All Tutorial steps, Island Storylines, Story NPCs, Daily Missions & future chapter expansion → `documents-plan/QUESTLINES.md`
- UX principles & mobile/PC visual rules → `documents-plan/design.md`
- Reusable Wood-and-Brass UI component library, decision matrix & layering rules → `documents-plan/UI_COMPONENTS_ARCHITECTURE.md`
- Pre-launch IDs & QA → `documents-plan/DEPLOY_PLAN.md`

## Core Architectural Invariants (Never Break)
1. **Strict Luau + Rojo 7.7.1**: Always use `--!strict`. `src/shared` syncs recursively to `ReplicatedStorage.Shared`, `src/server` to `ServerScriptService.Server`, `src/client` to `StarterPlayer.StarterPlayerScripts.Client`, `tests/HarborTests.spec.luau` to `ServerStorage.Tests`. New subfolders under `src/shared/Util/` require zero `default.project.json` edits.
2. **100% Server-Authoritative Economy & Ownership**: Validate proximity, rate limits (`RateLimiter.allow`), tutorial gates (`QuestConfig`), player level gates (`Progression.luau`), currency, inventory capacity, and sea-only mutation/giant rolls strictly on the server. Clients only render and display replicated state.
3. **DataStore Safety (`DataService.luau`)**: Preserve `UpdateAsync` session locks, pure `reconcile(saved)`, `6.2s` coalesced `saveNow`, synchronous `saveNowBlocking` for `ProcessReceipt`, and `VALID_HINT_IDS` whitelisting. Never remove legacy migration paths.
4. **Permanent Fish Index**: Caught species remain permanently discovered in `data.index` even after selling.
5. **Modular Per-Model Folder Rule**: Always place any new specific 3D model (Fish, Shark, Item, Rod, Boat, Market Stall, Harbor Prop, or 3D HUD Icon) in its own module inside its category folder (`src/shared/Util/<Category>Models/<ModelId>.luau`, e.g. `FishModels/`, `SharkModels/`, `ItemModels/`, `PropModels/`, `HudIconModels/`) using the hybrid auto-discovery hook in the category facade rather than growing legacy monoliths.
6. **MagicaVoxel Visual & Perf Guardrails**:
   - Matte `SmoothPlastic` (`Neon` emissives / `Metal` hardware), **0 Studs surfaces**, **zero black `Highlight` outlines**, **zero Z-fighting** (`>= 0.04`–`0.06` stud separation on coplanar trims/walls).
   - Decorative parts must set `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false`.
   - Never run server-side `Model:PivotTo()` inside `Heartbeat` for idle animations; drive motion client-side with 4-tier `PerfTier` (`0 = Ultra`, `1 = High`, `2 = Medium`, `3 = Low` / `"Max"`) scaling and distance culling.
   - Respect `CameraMinZoomDistance = 0.5` (First-Person allowed) and coordinate `Lighting.Atmosphere` exclusively via `DioramaMotionController` attributes.
   - Route all audio through `SoundService.HarborSfxGroup` or `HarborMusicGroup`.
7. **UI Layering & Rarity Conventions**:
   - Strictly one modal menu open at a time (`UIState.openMenu`), one world prompt (`CustomPromptController`), non-queuing immediate toasts (`ToastQueue.push`), and clean `InputMode` (`"PC"` / `"Touch"`) separation respecting `DeviceSafeInsets`.
   - Rarity tier colors are canonical in `src/shared/Config/Rarity.luau` (**Epic = Red**, **Mythic = Violet** — keep Rainbow strictly for the `Rainbow` mutation and `PrismaticIndexRod`).
8. **Studio Verification Caveat**: Roblox Studio's `Edit` DataModel caches `require()`d modules across edits. Always verify edited/new modules via fresh **Play Solo** (`start_stop_play` → `execute_luau` on `Server`/`Client` DataModel) and run `tests/HarborTests.spec.luau`.
9. **Documentation Maintenance**: When adding/renaming services, remotes, `PlayerData` fields, plot stations, or model folders, update `documents-plan/PROJECT_CONTEXT.md` and the relevant sub-doc in the same task.
