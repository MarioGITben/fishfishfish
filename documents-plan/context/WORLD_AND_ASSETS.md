# World Layout, Coordinates & MagicaVoxel Asset Pipeline

> Attach alongside `@documents-plan/PROJECT_CONTEXT.md` when remodeling fish/props in MagicaVoxel, placing buildings/stalls, or editing 3D plot visuals.

## 1. World Structure & Key Coordinates (`Workspace`)

- **`Workspace.HarborWorld`** (Persistent):
  - **Coastal Water & Sky Atmosphere**: All 14 ocean/island water surfaces use generated PBR `MaterialService.HarborOceanRipple` (`Ice` variant) + dual counter-scrolling `"AnimatedWaterTex"` wave layers + `"HarborShoreFoam"` lapping strips; `Lighting.HarborSky` swaps cleanly between the Coastal Harbor Day skybox (`4524901329..4524901978`) and a seamless starry Night-Tide sky (`6444884337/6412503613`, `3,800` stars, `MoonAngularSize = 15`) alongside volumetric `Terrain.Clouds`, `BlockyClouds`, `SunRays`, `Atmosphere` color/decay, water tints (`WorldCycleService.luau`), 5 circling coastal seagulls, and a mute-respecting wave/swell soundscape (`DioramaMotionController.luau`).
  - **`HarborPlaza` (Expanded `66 × 68` Courtyard, `X=[7..73], Z=[-34..+34]`, top `Y=3.7`, radial cobblestone walkways + ONE unified central `HarborPlaza` Teleport Pad at `(28, 3.7, 0)`)**:
    - `ShopStall` (Physical Harbor Shop): `(50.0, 5.6, 0.0)` facing West — `harborShopRange = 26` (flanked by 3 client-rendered prestige Rod Showcase Pedestals clear of Demand Board)
    - `FusionStation` (South Wing): `(28.0, 4.2, +24.5)` — `stationRange = 20` (flanked symmetrically by 2 Crystal Fish Figurine Pedestals)
    - `HarborLeaderboardPavilion` (North Wing): `(24.0, 3.7, -28.0)` facing `+Z` courtyard — 100% on solid paved plaza floor, 3 live `SurfaceGui` Global Leaderboard boards + Top-3 Avatar Podiums + `LeaderboardPrompt`
    - `MarketDemandBoard` (Northeast Flank): `(50.5, 4.2, -23.5)` angled `+28°` Y into courtyard — unobstructed `+50%` In-Demand fish display (`DemandBoardText`)
  - `WestSpawnPlaza`, `PublicHub`, `HarborBoulevard` (runs along `Z = 0`), `ShallowDock` (spawn `(95, 6, -6)`), `Ocean`, `OceanChannelBuoys`, `SharkZones`, `SharkWaterVisuals`, `BoulevardDecor`, `BlockyClouds`.
- **`Workspace.CoralBayIsland`**: Dock at `(-150, 0.85, 616)`, fishing spawn `(215, 6, -6)` / island bounds; contains `IslandSellStall` (70% quick-sell), `TreasureChest` (10m CD), `ReturnBoatPost`, 12 rotating Hot Spots.
- **Expanded Ocean (`5400 × 5400`) & Open Sea (`DeepOcean`)**: Symmetric 3×3 `OuterOcean_*` / `WaterSafetyFloor_*` / `OceanFloor_*` grid centered on Harbor `(-134, 0)` (`X ∈ [-2834, +2566]`, `Z ∈ [-2700, +2700]`, Boat clamp `±2,386` studs, Walls `±2,466` studs). All 31 visible ocean surface slabs (`ShallowHarborWater`, 4-piece `MidOceanWater` ring, 12-strip `OuterOcean_C_*` cutout + 8 outer tiles, `CoralBayWater`, and 4-piece `MythicOuterWater` frame) sit **100% non-overlapping edge-to-edge** at unified sea level `topY = +0.32` (`Size.Y = 1.0`, `CastShadow = false`) with world-aligned `NormalId.Top` UV offsets (`(-maxX) % tileU`, `(-maxZ) % tileV`) — eliminating all depth-buffer Z-fighting, shadow hairlines, and internal tile wave seams.
  - **Mid-Sea Future Island Belt (`350..1,350` studs, 360°)**: Reserves 1,000 studs in every direction for Coral Bay (`682m S`), Mythic Zone (`826m SE`), and future islands/zones (register new islands in `Zones.IslandExclusions` + tag bounds `"IslandZoneBounds"` with a `ZoneId` attribute).
  - **Deep Ocean (`R >= 1,350` studs, 360°)**: Harbor barely visible through dynamic `Lighting.Atmosphere` horizon mist (`Density 0.10 → 0.24`, `Haze 0.60 → 1.45`); requires Boat + Manual Rod; `+15%` Open-Sea Boat Tailwind past `500` studs; `×2.0` Legendary (`SunburstMarlin`), `0.05%` Mythic (`HarborKingKoi`), and **3 truly random Deep-Sea Hotspots** (`>= 750` studs apart, live obstacle clearance, `+0.60 Luck`, `×3.0` Legendary, `+25%` value, 5-minute rotation with 30s Deep-Sea shift warning, subtle translucent sea-mist visuals + discovery-based Hot/Cold Compass Sonar). Pure manual boat exploration (Auto-Sailing disabled).
- **`Workspace.MythicZoneIsland`**: Dock at `(190, 0.85, 696)`, spawn `(190, 6, 760)` — Poseidon's Sanctuary (boosted Mythic drop rates; requires Boat + **Player Lv.25**).

---

## 2. Harbor Plots (`Workspace.Plots.Plot1..Plot8`)

- **Assignment Order**: `{ 4, 8, 3, 7, 2, 6, 1, 5 }` (closest to Harbor Shop first, facing across the boulevard).
- **Spacing & Symmetry**:
  - `Plot1..4` (North side, `Z < 0`, identity rotation): `MarketCounter` at `X = -328, -236, -144, -52`, `Y = 5.2`, `Z = -20` (`92`-stud spacing; `8`-stud gap between plots).
  - `Plot5..8` (South side, `Z > 0`, **rotated `180°` around Y**): `MarketCounter` at `Z = +20`.
  - **Rule**: Always position procedural plot props via `MarketCounter.CFrame * CFrame.new(x, y, z)` so `Plot5..8` mirror automatically with `+Z` facing the central Harbor Boulevard!
- **`PlotSand` Bounds (Local to `MarketCounter`)**: `Size = (84, 4, 44)`, top surface `Y = -1.7` (`-1.65` for props), `X ∈ [-40, +44]`, `Z ∈ [-33, +11]`.

### Exact Per-Plot Station Offsets (Local to `MarketCounter.CFrame`)

| Station / Prop | Local Offset `(X, Y, Z)` | Size / Notes |
|---|---|---|
| `MarketCounter` (NPC Stall) | `(0, 0, 0)` | Invisible anchor `10 × 2.8 × 3.6` (`StallCollider` on Lv.1–5; walkable 1F/2F/Stairs/Counter colliders on Lv.6–10); dynamic `MarketStallBuilder.getDisplaySlotCFrame` + `getNpcCounterCFrame` for 10-tier stalls (`13.7w` Lv.1 → `41.4w` Lv.10); `MarketPatio` `58 × 30` (`X: -28..+30, Z: -19..+11`, flush to Harbor Boulevard & deep rear promenade!) |
| `CashRegister` | Dynamic per stall tier: `(+10.3, -0.1, +1.2)` (Lv.1) → `(+25.0, -0.1, +8.0)` (Lv.10) | `4.4 × 3.2 × 3.8`; `CollectCashPrompt`; server-authoritatively repositioned alongside `NpcCounter` via `PlotService.syncCashRegisterPosition`! |
| `Nameplate` | `(-30, +3.2, +8.6)` | Physical SurfaceGui owner signboard |
| `BagMerchantStand` (**Harbor Quartermaster**) | `(-36.5, -1.65, +4.8)` | Rotated `-32°` Y; R15 NPC + golden hourglass prop + `"⚓ QUARTERMASTER"` sign + `BagMerchantPrompt` (owner-only; exclusively sells Bags, Lv.12+ Timed Auto-Collect Passes up to 8h, and **2× Cash Boosts up to 4h** with 24-stud server proximity!) |
| `StorageChest` (`Lv.0` Pad → `Lv.1–4`) | `(-27.0, -1.65, -18.0)` | Rotated `+35°` Y; rear-west patio (>4 studs clear of Lv.10 Stall, `PlotSpawn`, Rod Rack & Trophy Pedestal); `ChestPrompt` (owner-only, range `15`, server radius `24`); articulated rear-hinged lid pops open on Ghost Courier deliveries! |
| `PlotSpawn` | `(-20, -1.5, -22)` | Respawn & Teleport Home pad |
| `BucketPad` | `(+25.0, -1.55, -21.5)` | `6.4 × 0.4 × 6.4`; `CollectBucketPrompt` (shifted rear-right for deep rear-scaled Lv.9–10 walkable promenade) |
| `RodSpot1 / 2 / 3` | `(-3.0 / +9.5 / +22.0, -1.6, -29)` | Shoreline Spring Auto-Rod pads facing `-Z` water (shifted west clear of eastern Aquarium strip; normalized in `PlotService.discoverPlots`) |
| `NpcEntrance` / `NpcExit` | `(-24 / +28, -1.6, +14.5)` | Boulevard sidewalk waypoints for NPC shoppers |
| **Fish Aquarium (`Lv.1–4`)** | `(+36.8..+38.1, -1.65, -11.5)` | `-90°` Y along the eastern `PlotSand` strip facing west into the plot; east base edge pinned at `mcX = +43.2` (100% on solid sand, zero water overhang); lengths `22.0 / 26.0 / 31.0 / 36.0` studs (`Lv.4` spans `mcZ = -29.9..+6.9`); ultra-clear glass (`0.90`) & water (`0.88`); fit-to-tank Giant swimmer scaling; `AquariumPrompt` (owner-only, range `18`, server radius `36`). |
| `PlotRodDisplayRack` | `(-34.5, -1.65, -9.5)` | Rotated `+18°` Y; showcases owner's top 3 owned 3D rods |
| `PlotTrophyFigurine` | `(-35.0, -1.65, -25.0)` | Rotated `+28°` Y; evolves Tier 1 Anchor → Tier 2 Lighthouse → Tier 3 Rotating Trophy Fish |
| `SideNauticalStand` | `(-32.0, -1.65, -4.0)` | Rotated `-12°` Y; dockside crate, bronze fish figurine & `NightLantern` (west flank clear of colossal Lv.8–10 stalls & Nameplate) |
| `BoatBerth` | Shore water (`Z ≈ ±82` world) | Owner floating cyan ring + `BoardBoatPrompt` |

---

## 3. MagicaVoxel 3D Asset Pipeline (`src/shared/Util/`)

| Utility | Purpose & Key Exports |
|---|---|
| `VoxelFishEngine.luau` | Unified 3D integer voxel grid (`createGrid`, `set`, `setMirrored`, `fillBox`, `fillEllipsoid`, `drawLine`, `drawFinBlade`, `drawConeSpike`, `drawExpressiveEye`), greedy cuboid merger (`compile`), semantic mutation remapper (`applyMutationPalette`), drift-free `captureTailWagState` / `applyTailWag`. |
| `BrickFishBuilder.luau` | **Auto-discovers** every ModuleScript under `src/shared/Util/FishModels/` by exact `FishConfig` ID (plus `GreatWhiteShark.buildGoldenReefShark` → `GoldenReefShark`). Caches templates per `fishId::mutationId` (`<0.1ms` clone). Falls back to simple brick fish for non-remodeled species. |
| `MagicaVoxelKit.luau` | Shared voxel compiler for matte architecture/props (`createGrid`, `compile`, single-box collision, auto `"NightLantern"` tagging). |
| `RodModelBuilder.luau` | All **6/6** MagicaVoxel fishing rods (`getTheme`, `getEnergyPalette`, `buildRodTool`, `buildShowcaseModel`), zero black `Highlight` outlines, paired with a **stylized non-voxel energy VFX suite** (layered white-hot `TipEnergyCore`/`TipEnergyHalo` plasma orbs, rotating 4-point `RodStarFlare`, smooth tapered curved `RodEnergyRibbon` shaft beams, crackling `RodPlasmaArc` tip arcs, multi-stop `RodEnergyWisps`/`PrismaticAuraMotes`/`RodMasterySparkles`). |
| `BoatBuilder.luau` | All **5/5** grand-upscaled bespoke MagicaVoxel boats (**Lv.1 `Rowboat`** `7.0×6.5×19.8` stow-to-row oars + fluttering flag, **Lv.2 `Motorboat`** `14.9×17.5×34.7` walk-in wheelhouse + spinning radar + crane net, **Lv.3 `Trawler`** `15.4×19.1×41.5` offshore center-console sportfisher + dual screens + baitwell + rocket launchers, **Lv.4 `SolarYacht`** `19.0×24.7×49.3` walkable 2-story flybridge + stairs + 6 solar panels + **Philippine-flag hull livery & 3D PH stern flag w/ 8-ray golden sun & 3 stars**, **Lv.5 `RoyalSchooner`** `20.1×43.9×63.6` 3-mast / 4-sail grand schooner + `SailBoomPivot_1..3` + walk-in Aft Wheelhouse & Forward Grand Salon + watertight 2-tier navy/white hull base); flush `WalkableMainDeckCollider` & `DeckGuardrail_*` welded to `BoatVisualRoot` (follows `HullMotionJoint` wave animation), deterministic `resolveBoatZFighting` pass (`0` Z-fighting across all 5 boats), welded physics rig (`HullBase`, `BoatLinVel`, `BoatAlignOri`, `HullMotionJoint`, `OarPivotL/R` / `PropellerPivot`, universal `IdleWaterRipple` & `SternChurn`/`BowSpray` water FX). |
| `MarketStallBuilder.luau` | Standalone MagicaVoxel Market Stall builder for **10 progressive-scale tiers (`Lv.1–Lv.10`)** (`build`, `getDisplaySlotCFrame`, `getCashRegisterCFrame`, `getNpcCounterCFrame`, floor-anchored scaling `13.7w` Lv.1 → `41.8w` Lv.10 pushed forward toward Harbor Boulevard on Lv.8–10 & scaled deep rearward on Lv.9–10, Pearl currency cost on Lv.8–10, Mythic `CelestialWhale` unlock gate on Lv.10, template-cached, `0` Studs, `NightLantern`/`NightLanternLight` tags w/ Lv.6–10 Night-Tide lighting contrast rebalance & Lv.6–8 live animations; single-story `< 480` Lv.1–5; walkable 2-story `< 650` Lv.6–7 / `< 750` Lv.8; **walkable 3-story** `< 800` Lv.9 / `< 900` Lv.10!). **ALL `10 / 10` BESPOKE COMPLETE**: **Lv.1 (`Harbor Fish Stall`)**, **Lv.2 (`Captain's Wharf Stall`)**, **Lv.3 (`Commodore's Pier Market`)**, **Lv.4 (`Admiral's Watchtower Market`)**, **Lv.5 (`Grand Lighthouse Market`)**, **Lv.6 (`Oceanic Bazaar`)**, **Lv.7 (`Celestial Aquarium`)**, **Lv.8 (`Oceanic Emporium`)**, **Lv.9 (`Ethereal Marine Sanctuary` — Walkable 3-Story Sanctuary + Whale-Bone Arches + Celestial Jellyfish Dome + Ethereal Spire)**, & **Lv.10 (`The Oceanic Atlas` — Walkable 3-Story Mythic Citadel + Colossal 3D Atlas Whale + Infinity Mega Dome + 3-Ring Celestial Orbital Spire + Right Aqua Crystal Beacon + Center Manta Aquarium + Twin Manta Canopies + 4 Infinity Waterfalls + Twin Sailing Skiffs + 8 Night-Tide Lights)**! |
| `HarborPropBuilder.luau` | Plot & Plaza props: `buildSpringAutoRod`, `buildBucket` (Lv.1–3), `buildStorageChest` (Lv.0 Blueprint Pad + Lv.1–4 MagicaVoxel Vaults w/ hinged lid), `buildGhostCourierBoat` (compact `9.6×4.6` spectral courier skiff w/ mini-chest lid, bow lantern & mist trail), `buildMarketUpgrades` (delegates Lv.1–10 to `MarketStallBuilder`), `buildCashPile`, `buildRadiusRing`, `buildBagMerchantStand`, `buildAquariumTank` (Lv.1–4), `buildPlotRodRack`, `buildPlotTrophyFigurine`, `buildSideNauticalStand`, `buildPlazaRodPedestal`, `buildFusionCrystalPedestal`, `buildLeaderboardPavilion`. |

### Mandatory MagicaVoxel Fish Blueprint Rules (Verified by `HarborTests.spec.luau`)
- File path: `src/shared/Util/FishModels/<FishId>.luau`, exporting `build(scale?, mutationId?, includeHighlight?) -> Model`.
- Coordinate convention: **Nose faces `-Z`**, **Tail extends toward `+Z`**, **Up is `+Y`**, mirrored symmetrically on `±X`.
- `compile` requirements: `SmoothPlastic` matte voxels (only `Neon` emissives / `Metal` mutations allowed), **`0` Studs surfaces**, **zero `Highlight` outlines**, `tailSplitZ` set so `TailPivot` + `TailSegment` exist, merged part count strictly `25 <= parts < 500` (`smoothCount >= 20`).
- Optional `swimStyle`: `"Wiggle"` (default) | `"Dart"` | `"FlatGlide"` | `"PuffBob"` | `"Graceful"` | `"Serpent"` (drives Aquarium swimmers & live held Flex Fish tail wiggle!).

---

## 4. Fish MagicaVoxel Remodel Tracker (**`28 / 28` = 100% Complete!** + Ocean & Stalker Great White Shark)

All **28** catchable fish species across **ShallowDock (10)**, **CoralBay (13)**, **NightTide (3)**, and **MythicZone (2)** now have dedicated handcrafted MagicaVoxel blueprints under `src/shared/Util/FishModels/`:

- **ShallowDock (10/10)**: `SunnyMinnow`, `HarborSardine` (`Dart`), `BrickPerch`, `DockFlounder` (`FlatGlide`), `PierBass`, `AzureSnapper`, `HarborPuffer` (`PuffBob`), `VioletTuna` (`Dart`), `SunburstMarlin` (`Dart`), `HarborKingKoi` (Mythic, `Graceful`)
- **CoralBay (13/13)**: `ReefClownfish`, `CoralTang`, `PinkParrotfish`, `LagoonTrigger`, `EmeraldMoray` (`Serpent`), `CoralPufferfish` (`PuffBob`), `SapphireLionfish` (`Graceful`), `TealBarracuda` (`Dart`), `RainbowParrotfish`, `AmethystManta` (`FlatGlide`), `StarlightSeahorse` (`Graceful`), `GoldenReefShark` (via `GreatWhiteShark.buildGoldenReefShark`), `PrismaticLeviathan` ("Prismatic Coral Dragon", Mythic, `Serpent`)
- **NightTide (3/3)**: `LanternTetra` (`Dart`), `MoonlightJelly` (`PuffBob`), `AbyssalStarfin` (`Graceful`)
- **MythicZone (2/2)**: `PoseidonsTridentFish` (Mythic), `CelestialWhale` (Mythic, colossal held scale, unlocks Stall Lv.10)
- **Ocean Patrol & Stalker Creature**: `GreatWhiteShark.buildOceanShark` (patrols + `Emerging → Tailgating ↔ Flanking [smooth banking reverse sidestep] → Circling → Diving` `StalkerGreatWhite`)
