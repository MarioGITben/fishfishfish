# Modular Per-Model Architecture & AI Asset Authoring Guide

> **How to Use This Doc**: Attach `@documents-plan/MODULAR_MODELS_ARCHITECTURE.md` whenever you ask an AI to **create a new Rod, Boat, Market Stall, Fish, or Harbor Prop**, or when migrating any legacy monolith builder into clean per-model folders.
> **Rojo Note**: `src/shared` already syncs recursively to `ReplicatedStorage.Shared` in `default.project.json` — creating new subfolders under `src/shared/Util/` requires **zero** `default.project.json` changes.

---

## 1. Current Monolith Audit vs. Target Modular Layout

Four legacy builders currently account for **16,383 lines** of monolithic code, whereas `FishModels/` already proves the per-model folder + auto-discovery facade pattern works cleanly:

| Category | Current Builder | Lines | Target Per-Model Folder | Thin Facade / Shared Kit |
| :--- | :--- | ---: | :--- | :--- |
| **Fish (Done — 53/53!)** | `BrickFishBuilder.luau` | 371 | `src/shared/Util/FishModels/` (`53` files) | `BrickFishBuilder.luau` + `VoxelFishEngine.luau` |
| **Ocean Sharks (Done!)** | `SharkModelBuilder.luau` | 193 | `src/shared/Util/SharkModels/` (`3` files) | `SharkModelBuilder.luau` + `SharkNavigation.luau` |
| **3D HUD Icons (Done!)** | `HudIconBuilder.luau` | — | `src/shared/Util/HudIconModels/` (`57` files) | `HudIconBuilder.luau` + `IconVoxelKit.luau` |
| **Items (Done!)** | `ItemModelBuilder.luau` | — | `src/shared/Util/ItemModels/` (`MessinaTorch`) | `ItemModelBuilder.luau` (facade) |
| **Harbor Props (Done!)** | `HarborPropBuilder.luau` | — | `src/shared/Util/PropModels/` (`18` files incl. `IslandWaterBuilder`, `MazeProps`, `AutoRodRig`) | `HarborPropBuilder.luau` + `MagicaVoxelKit.luau` + `PropKit.luau` |
| **Rods** | `RodModelBuilder.luau` | 1,370 | `src/shared/Util/RodModels/` | `RodModelBuilder.luau` (facade) |
| **Boats** | `BoatBuilder.luau` | 4,881 | `src/shared/Util/BoatModels/` | `BoatBuilder.luau` + `BoatKit.luau` |
| **Market Stalls** | `MarketStallBuilder.luau` | 7,537 | `src/shared/Util/StallModels/` | `MarketStallBuilder.luau` + `StallKit.luau` |

```text
src/shared/Util/
├── MagicaVoxelKit.luau          # Shared greedy-merged voxel grid compiler
├── VoxelFishEngine.luau         # Shared fish grid & swim/tail animation engine
├── IconVoxelKit.luau            # Shared 3D HUD icon voxel helper
├── SharkNavigation.luau         # Shared island AABBs, LOS guards & 27 patrol orbits
├── BoatKit.luau                 # (Phase 2) Shared welds, deck colliders, Z-fight solver, sails
├── StallKit.luau                # (Phase 3) Shared FLOOR_Y, DisplaySlot alignment, beams/awnings
│
├── BrickFishBuilder.luau        # Thin auto-discovering facade (53/53 modular!)
├── FishModels/<FishId>.luau
│
├── SharkModelBuilder.luau       # Thin auto-discovering ocean shark facade
├── SharkModels/<SharkId>.luau   # TigerShark, BullShark, AbyssalMako
│
├── ItemModelBuilder.luau        # Thin auto-discovering equippable item facade
├── ItemModels/<ItemId>.luau     # MessinaTorch
│
├── HudIconBuilder.luau          # Thin auto-discovering 3D HUD icon facade (57 icons)
├── HudIconModels/<IconId>.luau
│
├── RodModelBuilder.luau         # Facade (keeps buildRodTool, buildShowcaseModel, getTheme, getEnergyPalette)
├── RodModels/<RodId>.luau
│
├── BoatBuilder.luau             # Facade (keeps build, getLightLabel, templateCache)
├── BoatModels/<BoatId>.luau
│
├── MarketStallBuilder.luau      # Facade (keeps build, MaxLevel, templateCache)
├── StallModels/Tier<NN>_<Name>.luau
│
├── HarborPropBuilder.luau       # Facade delegating to categorized prop builders (18 modules)
└── PropModels/<PropName>.luau
```

---

## 2. Hybrid Rule: Add New Models Modularly *Before* Refactoring Old Ones

You do **not** need to migrate old models before creating new ones cleanly. Drop this 12-line auto-discovery hook into any facade (modeled directly on `BrickFishBuilder.luau:25-43`) so **new files in `<Category>Models/` take priority automatically** while old models keep working untouched:

```lua
local CUSTOM_MODULES: { [string]: any } = {}
local modelsFolder = script.Parent:FindFirstChild("RodModels") -- or BoatModels / StallModels
if modelsFolder then
	for _, child in ipairs(modelsFolder:GetChildren()) do
		if child:IsA("ModuleScript") then
			local ok, mod = pcall(require, child)
			if ok and type(mod) == "table" then
				CUSTOM_MODULES[child.Name] = mod
			end
		end
	end
end
-- Lookup order: check CUSTOM_MODULES[id] first, then fall back to legacy table!
```

---

## 3. Global Visual, Scale & Anti-Bug Guardrails (Read Before Building!)

### Visual & Performance Rules
1. **0-Stud Matte MagicaVoxel Aesthetic**: Use `Enum.Material.SmoothPlastic` (with `Metal` hardware & `Neon` emissives), `TopSurface = Smooth`, `BottomSurface = Smooth`, and **zero black `Highlight` outlines**.
2. **Zero Z-Fighting**: Never place two faces coplanar (`< 0.02` studs). Inset intersecting trims/walls by `0.04–0.08` studs (e.g., wall height `11.94` between `12.0` corner pillars) and run `resolveBoatZFighting` on every boat template.
3. **Performance & Collision Budgets**:
   - Set `CanTouch = false`, `CanQuery = false`, and `CastShadow = false` on small decorative trims (bolts, shutters, ropes, flowers, bunting).
   - **Part Budgets**: Rods `< 60` parts | Fish & Ocean Sharks `25–450` | Single-Story Stalls `< 480` | Walkable 2-Story Stalls `< 650–750` | Walkable 3-Story Stalls `< 800` (Lv.9) / `< 900` (Lv.10) | Boats `< 550` (cached via `:Clone()` for `< 2ms` spawns).
4. **Night Lighting**: Tag all glowing lamps, windows, and lanterns with `CollectionService:AddTag(part, "NightLantern")`.
5. **Studio Cache Caveat**: Studio's `Edit` DataModel caches `require()`d modules. Always test new/edited builders in fresh **Play Solo** (or `:Clone()` the `ModuleScript` in Edit scripts).

### Scale Reference Cheat-Sheet (Studs)
| Asset | Real Dimensions in *Run a Fishing Harbor* |
| :--- | :--- |
| **Player Avatar (R6 / R15)** | `~5.5` studs tall (`HipHeight` / R6 foot offset `3.0`, max jump `~7.2`, climbable step `<= 4.0`) |
| **Held Fishing Rod** | `~7.0 – 9.5` studs long (`ROD_GRIP_POS = Vector3.new(0, -0.02, -0.22)`) |
| **Lv.1 Rowboat → Lv.5 Pirate Schooner** | `Rowboat ~19.8L` → `RoyalSchooner` (`boatScale = 1.90`, `9` seats, 3-Mast Galleon) |
| **Market Stalls (Lv.1 → Lv.10)** | `Lv.1 13.7W` → `Lv.5 25.1W × 19.2H` → `Lv.10 41.8W × 23.6D × 40.5H` |
| **Messina Port Buildings** | 2-Story Townhouse `26W × 34H × 22D` | Grand HQ `70W × 62H × 52D` | `CastelloRuffo 165 × 118 × 175` |

---

## 4. Per-Category Contracts, Copy-Paste Skeletons & Config Checklists

### A. Creating a New Fishing Rod (`src/shared/Util/RodModels/<RodId>.luau`)

**Preserved Public Facade API** (`RodModelBuilder.luau`):
`buildRodTool(rodId, rodLevel)`, `buildShowcaseModel(rodId, rodLevel, anchored)`, `getTheme(rodId)`, `getEnergyPalette(rodId)`, `ROD_GRIP_POS`.

**Required Invariants**:
- Must preserve `Handle` (anchored=false, massless=true, right-hand grip) and `Tip` with a child `Attachment` named **`RodTip`** (used by `FishingController` / `EffectsController` for casting lines & bobbers!).
- Must support Permanent Rod Upgrade visual tiers (`Lv.3` glowing tip, `Lv.4` glowing guide cores, `Lv.5` MAX sparkle aura).

**Starter Skeleton (`src/shared/Util/RodModels/<RodId>.luau`)**:
```lua
--!strict
local RodDef = {}

RodDef.id = "AbyssalTridentRod"

RodDef.theme = {
	id = "AbyssalTridentRod",
	archetype = "TopBaitcaster", -- "PierSpinning" | "SplitSpinning" | "TopBaitcaster"
	guidesOnTop = true,
	buttColor = Color3.fromRGB(32, 46, 72),
	buttMat = Enum.Material.Metal,
	gripColorA = Color3.fromRGB(28, 72, 108),
	gripColorB = Color3.fromRGB(18, 48, 76),
	wrapColor = Color3.fromRGB(64, 224, 246),
	wrapAccent = Color3.fromRGB(242, 198, 72),
	seatColor = Color3.fromRGB(218, 174, 62),
	seatMat = Enum.Material.Metal,
	reelBody = Color3.fromRGB(24, 38, 62),
	reelMetal = Color3.fromRGB(218, 178, 72),
	reelLine = Color3.fromRGB(82, 242, 255),
	reelLineNeon = true,
	blankLowerA = Color3.fromRGB(36, 92, 148),
	blankLowerB = Color3.fromRGB(24, 64, 108),
	blankUpperA = Color3.fromRGB(62, 188, 224),
	blankUpperB = Color3.fromRGB(38, 128, 178),
	ferruleColor = Color3.fromRGB(238, 194, 72),
	ferruleMat = Enum.Material.Metal,
	guideFrame = Color3.fromRGB(238, 194, 72),
	guideBind = Color3.fromRGB(64, 224, 246),
	tipColor = Color3.fromRGB(118, 248, 255),
	glowColor = Color3.fromRGB(82, 242, 255),
	sparkleColorA = Color3.fromRGB(118, 248, 255),
	sparkleColorB = Color3.fromRGB(255, 224, 112),
	baseSparkles = 6,
	trailColorA = Color3.fromRGB(82, 242, 255),
	trailColorB = Color3.fromRGB(255, 224, 112),
	tipLightRange = 10,
	outlineColor = Color3.fromRGB(12, 18, 28),
}

RodDef.energyPalette = {
	core = Color3.fromRGB(168, 252, 255),
	mid = Color3.fromRGB(64, 212, 248),
	edge = Color3.fromRGB(24, 96, 178),
}

-- Optional bespoke 3D accents welded onto the rod (e.g., trident prongs, crystal orb):
function RodDef.buildCustomAccents(_parent: Instance, _tipCF: CFrame, _gripCF: CFrame, _level: number)
	-- Add custom Parts welded to Handle here (CanCollide = false, Massless = true, CastShadow = false)
end

return RodDef
```

**Config & Wiring Checklist (New Rod)**:
1. `src/shared/Config/Rods.luau` — Add rod entry (`id`, `displayName`, `price`, `luck`, `power`, `biteMin/Max`, `mutationMultiplier`, `pearlChanceBonus`).
2. `src/shared/Config/Progression.luau` — Add level unlock gate if applicable.
3. `src/shared/Util/RodModels/<RodId>.luau` — Create modular rod file (auto-discovered by `RodModelBuilder`).
4. Verify in Play Solo:
   ```lua
   local RMB = require(game.ReplicatedStorage.Shared.Util.RodModelBuilder)
   local tool = RMB.buildRodTool("<RodId>", 5)
   assert(tool:FindFirstChild("Handle") and tool:FindFirstChild("RodTip", true), "Missing Handle or RodTip!")
   tool:Destroy()
   ```

---

### B. Creating a New Boat (`src/shared/Util/BoatModels/<BoatId>.luau`)

**Preserved Public Facade API** (`BoatBuilder.luau`):
`BoatBuilder.build(boatId, originCF)`, `BoatBuilder.getLightLabel(boatId)`.

**Critical Anti-Bug Guardrails**:
- **Orientation**: Bow MUST face **`-Z`** (standard Roblox `LookVector`).
- **Physics vs. Visuals**: `HullBase` (`PrimaryPart`) is invisible (`Transparency = 1`, `CanCollide = false`), coupled to `BoatVisualRoot` via `Motor6D` named **`HullMotionJoint`**. All walkable deck/stair/rail colliders weld to `HullBase`.
- **Multi-Deck Bow Walkability**: If the boat has a raised forecastle/bow deck with tapered side rails, pass **`skipBowRail = true`** to `addDeckGuardrails` so no invisible wall blocks walking to the bow!
- **Zero Boost Gaps**: Animated square-sail pivots (`SailBoomPivot_*`) must rotate **strictly on Y-axis yaw (`forwardBillowPitch = 0`)** clamped to `±8.5°` so tall yards/sails never rip forward off their masts during boost!
- **Zero Flickering Rigging**: Make all shrouds, stays, and ratlines **`>= 0.14` unscaled studs thick** (`>= 0.22` scaled) to eliminate sub-pixel temporal shimmer while moving.

**Starter Skeleton (`src/shared/Util/BoatModels/<BoatId>.luau`)**:
```lua
--!strict
local BoatDef = {}

BoatDef.id = "CelestialGalleon"
BoatDef.scale = 1.65
BoatDef.lightLabel = "Arcane Deck Lanterns"
BoatDef.hullSize = Vector3.new(12.2, 2.3, 34.0)

function BoatDef.buildVoxels(originCF: CFrame, info: any, visualContainer: Folder, kit: any)
	-- Build matte SmoothPlastic hull, decks, masts, shrouds (>= 0.14 thick), and sails inside visualContainer
end

function BoatDef.buildCollidersAndSeats(originCF: CFrame, hull: BasePart, model: Model, boatScale: number, kit: any)
	kit.addWalkableMainDeck(originCF, hull, 10.8 * boatScale, 31.0 * boatScale, 2.2 * boatScale, 0)
	kit.addDeckGuardrails(originCF, hull, 5.6 * boatScale, -10.0 * boatScale, 16.5 * boatScale, 2.2 * boatScale, 4.0, true)
	-- Add DriverSeat + PassengerSeat1..N
end

function BoatDef.attachRigs(visualRoot: BasePart, visualContainer: Folder, boatScale: number, kit: any)
	-- Attach Motor6D rigs (SternFlag, SailBoomPivot_*, HelmWheel, Rudder) onto visualRoot
end

return BoatDef
```

**Config & Wiring Checklist (New Boat)**:
1. `src/shared/Config/Boats.luau` — Add speed, turnSpeed, seatCount, `currentResistance`, boost spec, price.
2. `src/client/Controllers/BoatMotionController.luau` — Add entry to `BOAT_AUDIO_PROFILES[<BoatId>]`.
3. `src/shared/Util/BoatModels/<BoatId>.luau` — Create modular boat file.
4. Verify in Play Solo: build model, confirm `PrimaryPart`, `DriverSeat`, `HullMotionJoint`, unobstructed forward deck raycast, and `shroudThick >= 0.20`.

---

### C. Creating a New Market Stall Tier (`src/shared/Util/StallModels/Tier<NN>_<Name>.luau`)

**Preserved Public Facade API** (`MarketStallBuilder.luau`):
`MarketStallBuilder.build(level, counterCFrame)`, `MarketStallBuilder.MaxLevel`.

**Required Invariants**:
- Anchored strictly local to `MarketCounter.CFrame` (`+Z` faces Harbor Boulevard / NPC customers; `Plot5..8` mirror automatically).
- Floor sits at **`FLOOR_Y = -1.55`** relative to `MarketCounter.CFrame`.
- **Never obstruct** `DisplaySlot_1..12` on the crushed-ice bed (`local Y ≈ +1.65`), `CashRegister` (`+X`), `NpcCounter` (`+Z`), or rear patio walkway (`-Z`).
- Stay under `< 480` parts (single-story) or `< 650` parts (walkable 2–3 story landmarks).

**Starter Skeleton (`src/shared/Util/StallModels/Tier11_PoseidonCitadel.luau`)**:
```lua
--!strict
local StallDef = {}

StallDef.level = 11
StallDef.name = "PoseidonCitadel"

StallDef.theme = {
	awningA = Color3.fromRGB(36, 152, 224),
	awningB = Color3.fromRGB(246, 238, 214),
	chalkTitle = "POSEIDON CITADEL",
	chalkSub = "MYTHIC MARKET",
	chalkAccent = Color3.fromRGB(112, 242, 255),
}

function StallDef.build(originCF: CFrame, kit: any): Model
	local model = Instance.new("Model")
	model.Name = "MarketStall_Lv11"
	-- Build using MagicaVoxelKit / kit helpers relative to originCF & kit.FLOOR_Y (-1.55)
	-- Keep DisplaySlot_1..12 ice bed clear!
	return model
end

return StallDef
```

**Config & Wiring Checklist (New Stall Tier)**:
1. `src/shared/Config/Harbor.luau` — Add tier cost, capacity, `bigSaleChance`, display name.
2. `src/shared/Util/StallModels/Tier<NN>_<Name>.luau` — Create modular stall file & bump `MAX_STALL_LEVEL`.
3. Verify in Play Solo: verify part count budget, `DisplaySlot` clearance, and mirror alignment on both `Plot1` and `Plot5`.

---

### D. Creating a New Harbor Prop / Landmark (`src/shared/Util/PropModels/<PropName>.luau`)

- Build via `MagicaVoxelKit.createGrid` + `MagicaVoxelKit.compile` (0-stud matte `SmoothPlastic`, single `colliderBox` for non-walkable props, or open doorway walls for walkable interiors).
- Export a single clean `build(anchorCF: CFrame, ...)` returning `{ model: Model, promptPart: BasePart?, ... }`.
- Re-export through `HarborPropBuilder.luau` so `PlotController` / `LeaderboardController` callers never break.
- If placed on a player plot, register cleanup in `PlotController.clearPlotDynamicProps`.

---

## 5. Phased Migration Roadmap (Future Implementation)

Refactor one monolith at a time — never all four in one PR:

| Phase | Target | Effort | Verification Gate |
| :--- | :--- | :--- | :--- |
| **Phase 1** | `RodModelBuilder.luau` (1,370 lines) → `RodModels/` (6 files) | Low | Play Solo: spawn all 6 rods as Tools & Showcase models; run `HarborTests.spec.luau`. |
| **Phase 2** | `BoatBuilder.luau` (4,881 lines) → `BoatKit.luau` + `BoatModels/` (5 files) | Medium | Play Solo: spawn all 5 boats; test `RoyalSchooner` bow walkability, sail boost, & `0` Z-fight pairs. |
| **Phase 3** | `MarketStallBuilder.luau` (7,537 lines) → `StallKit.luau` + `StallModels/` (10 files) | High | Play Solo: cycle Stall Lv.1→10 on `Plot1` & `Plot5`; verify `DisplaySlot_1..12` & `< 650` parts. |
| **Phase 4 (Done — Props)** | `HarborPropBuilder.luau` + `ShopPreviewBuilder.luau` → `PropModels/` (`PropKit`, `StorageChest`, `HarborBucket`, `AquariumTank`, `BagPack`, `StationDiorama`, `ChampionsPodium`) | Medium | Play Solo: verify Plot stations, Chest, Bucket, Aquarium, Bag, Station Dioramas & Leaderboard Victory Stage. |

---

## 6. Copy-Paste Prompt Templates for Future AI Sessions

### Create a New Rod
> Read `@documents-plan/MODULAR_MODELS_ARCHITECTURE.md` (Sections 2, 3, and 4A) and `@src/shared/Config/Rods.luau`. Create a new fishing rod `<RodId>` in its own modular file `src/shared/Util/RodModels/<RodId>.luau` (adding the hybrid auto-discovery hook in `RodModelBuilder.luau` if not present yet), wire its config in `Rods.luau`, and verify `Handle` + `Tip.RodTip` in Play Solo.

### Create a New Boat
> Read `@documents-plan/MODULAR_MODELS_ARCHITECTURE.md` (Sections 2, 3, and 4B) and `@src/shared/Config/Boats.luau`. Create a new boat `<BoatId>` in `src/shared/Util/BoatModels/<BoatId>.luau` following all bow-walkability, sail-bracing, and rigging-thickness guardrails, add its audio profile in `BoatMotionController.luau`, and verify in Play Solo.

### Create a New Market Stall Tier
> Read `@documents-plan/MODULAR_MODELS_ARCHITECTURE.md` (Sections 2, 3, and 4C) and `@src/shared/Config/Harbor.luau`. Create Market Stall Lv.<N> in `src/shared/Util/StallModels/Tier<NN>_<Name>.luau`, preserve `FLOOR_Y = -1.55` and `DisplaySlot_1..12` clearance, and verify part count & Plot1/Plot5 alignment in Play Solo.

### Execute a Migration Phase
> Read `@documents-plan/MODULAR_MODELS_ARCHITECTURE.md` (Section 5). Execute **Phase 1** (migrate `RodModelBuilder.luau` into `src/shared/Util/RodModels/` keeping 100% identical public exports) and verify all 6 rods in Play Solo with zero console errors.
