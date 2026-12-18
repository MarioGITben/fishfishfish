# Run a Fishing Harbor — Pre-Launch Deploy Plan & Private Config Checklist

> **For Next Session**: Follow this checklist before publishing v1.0 publicly on Roblox. All server-side security blockers are already fixed in code; only your private Creator Dashboard IDs & final Studio QA remain.

---

## 1. Private Configuration & Creator Dashboard IDs (Manual — Required Before Publish)

> **Never commit secret keys or wrong IDs.** Replace the `0` placeholders below using IDs from **Roblox Creator Dashboard → Creations → Run a Fishing Harbor (PlaceId `70466078919256`, UniverseId `10780718902`)**:

| File | Field | Current | Action Required |
|---|---|---|---|
| `src/shared/Config/Monetization.luau` | `CallVipProductId` | `0` | Create a **Developer Product** ("Call a VIP Buyer") on Creator Dashboard and paste its numeric Product ID. |
| `src/shared/Config/Monetization.luau` | `ExtraCounterGamePassId` | `0` | Create a **Game Pass** ("Extra Counter Slot") on Creator Dashboard and paste its numeric Game Pass ID. |
| `src/shared/Config/Monetization.luau` | `AutoCollect12hProductId` | `3744924209` | **Configured** (`49 R$` Developer Product — verify **On Sale** & linked to UniverseId `10780718902`). |
| `src/shared/Config/Monetization.luau` | `DoubleCashGamePassId` | `2122091476` | **Configured** (`299 R$` Game Pass — verify **On Sale** & linked to UniverseId `10780718902`). |
| `src/shared/Config/Monetization.luau` | `DoubleXpGamePassId` | `2122085732` | **Configured** (`199 R$` Game Pass — verify **On Sale** & linked to UniverseId `10780718902`). |
| `src/shared/Config/Badges.luau` | `FishFood.robloxBadgeId` | `0` | *(Optional)* Create Roblox Badge for shark chomp and paste Badge ID. Leave `0` to keep in-game toast only. |
| `src/shared/Config/Badges.luau` | `FirstVoyage.robloxBadgeId` | `0` | *(Optional)* Create Roblox Badge for reaching Coral Bay and paste Badge ID. Leave `0` to keep in-game toast only. |

### Roblox Studio Game Settings Checklist
- [ ] **Game Settings → Security**: Enable **Enable Studio Access to API Services** (required to test real DataStore persistence in Studio).
- [ ] **Game Settings → Places**: Confirm Max Players = `8` (matches `HarborConfig.MaxPlots = 8` so every player always gets a plot!).
- [ ] **Game Settings → Monetization**: Verify Developer Product & Game Pass are **On Sale** and linked to UniverseId `10780718902`.
- [ ] **Sync & Save**: Run Rojo sync (`rojo serve`) or `rojo build -o "vendor.rbxlx"`, confirm all latest scripts are synced into Studio, then **Publish to Roblox**.

---

## 2. Security & Stability Hardening (Already Implemented in Code)

| Protection | File(s) | Status |
|---|---|---|
| **6s Coalescing DataStore Saves** (prevents `Error 502` per-key throttle) | `DataService.luau` (`saveNow`, `MIN_SAVE_INTERVAL = 6.2`) | Done |
| **Blocking Robux `ProcessReceipt` Verification** (verifies VIP spawned + synchronous `saveNowBlocking` before `PurchaseGranted`) | `MonetizationService.luau`, `DataService.luau` | Done |
| **`MarkHintSeen` Strict Whitelist** (`SharkBump`, `SharkChomp`, `SkipAllTabGuides`, + `OnboardingHints.ByHintId` — blocks DataStore bloat exploit) | `DataService.luau` (`VALID_HINT_IDS`, `isValidHintId`) | Done |
| **`RequestState` Rate Limiting** (`2.0s` cooldown — blocks 60 Hz `StateSync`/`JSONEncode` DoS) | `DataService.luau`, `PlotService.luau` | Done |
| **Fail-Closed Aquarium Proximity** (`return false` if `MarketCounter` missing) | `AquariumService.luau` | Done |
| **Server-Authoritative Level Gates, Cast Cooldown & Schema v12 Migrations** (legacy owned-item floor + Chest/Messina/Maze/Compass/Settings + `Progression.Enabled` hotfix switch) | `Progression.luau`, `ShopService.luau`, `AquariumService.luau`, `FishingService.luau`, `BoatService.luau`, `DataService.luau` | Done |
| **Core Server-Authoritative Gates** (6-layer `WaterCheck`, `SharkService` anti-teleport, `RateLimiter`, `UpdateAsync` session locks) | All server services | Verified |

---

## 3. Final Pre-Publish QA Checklist (Next Session)

- [ ] **Live DataStore Test** (with Studio API Services enabled): Join → catch 3 fish → upgrade Bag → place 1 fish in Aquarium → Stop Play → Join again → confirm coins, fish, bag, and Aquarium swimmers persisted intact.
- [ ] **2-Player Local Server Test**: Verify two players get facing plots (`Plot4` and `Plot8`), can ride a 2-seat Motorboat together to Coral Bay, and cannot interact with each other's owner-only prompts.
- [ ] **Robux Checkout Test (Studio Test Mode)**: Stock ≥1 fish → trigger `CallVipRobux` & `ExtraCounterPass` → confirm VIP spawns, receipt records in `processedReceipts`, and 4th customer slot unlocks.
- [ ] **Mobile / Tablet Emulator Pass**: Test Phone (landscape) & iPad emulator — verify `InputMode` locks cleanly to Touch, action button stays clear of Jump button, and no menus/prompts overlap.
- [ ] **Console Check**: Confirm zero red errors on Server and Client. *(Note: minor `ContentId: rbxassetid://203785492` warning on startup is from a Workspace asset or catalog item; harmless, optional cleanup in Studio Explorer).*

---

## 4. Deferred for Future Patches (Post-Launch Roadmap)

### Patch 1.1 — Player-to-Player Trading System (Deferred)
- Removed cleanly from v1.0 so launch has zero P2P dupe/scam risk.
- **Planned design** (when ready for Patch 1.1):
  - Dedicated Royal Purple & Gold **Player Trade Stall** placed beside each plot's Fish Aquarium (`MarketCounter.CFrame * CFrame.new(34.5, -1.65, 8.2)`, `2.73` studs clear of Lv.4 Aquarium).
  - Supports listing unlocked Bag fish, Aquarium fish directly, and Luck Potions at custom Coin prices (`$1`–`$10M`, `0%` tax, 6 persistent slots), with buyer Deal Indicator, Active Stalls directory + 3D Waypoint Beam, Rarity Glow Beacon, and server-side atomic mutex swap + `expectedPrice` anti-bait-and-switch protection.

### MagicaVoxel Fish & Ocean Predator Remodels — **Complete!**
- **`53 / 53` (100%)** catchable fish species across all zones (`ShallowDock`, `DeepOcean`, `CoralBay`, `NightTide`, `MythicZone`, `MessinaStraits`, `TradingIsland`, `ElNido`) plus all **5** ocean patrol/stalker predator sharks (`GreatWhite`, `MessinaHammerhead`, `TigerShark`, `BullShark`, `AbyssalMako`) now have dedicated handcrafted MagicaVoxel models — tracked in [WORLD_AND_ASSETS.md](context/WORLD_AND_ASSETS.md).
