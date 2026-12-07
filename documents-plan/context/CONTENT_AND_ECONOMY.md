# Game Content, Catalog & Economy Tuning

> Attach alongside `@documents-plan/PROJECT_CONTEXT.md` when balancing economy, tuning prices/drop rates, or adding fish, gear, or progression content.

## 1. Fish Catalog (`src/shared/Config/Fish.luau` — 28 Fish Total)

| Zone (Count) | Fish ID | Rarity | Base `$` | Weight Range |
|---|---|---|---:|---|
| **ShallowDock (10)** | `SunnyMinnow`, `HarborSardine`, `BrickPerch` | Common | 12 / 14 / 16 | 0.4–1.4 / 0.5–1.6 / 0.8–2.2 |
| | `DockFlounder`, `PierBass` | Uncommon | 26 / 32 | 1.2–3.4 / 2.0–5.2 |
| | `AzureSnapper`, `HarborPuffer` | Rare | 62 / 74 | 3.0–7.5 / 2.5–6.0 |
| | `VioletTuna` | Epic | 155 | 8.0–18.0 |
| | `SunburstMarlin` | Legendary | 420 | 18.0–38.0 |
| | `HarborKingKoi` | Mythic | 1250 | 12.0–26.0 |
| **CoralBay (13)** | `ReefClownfish`, `CoralTang`, `PinkParrotfish` | Common | 36 / 42 / 48 | 0.5–1.5 / 0.8–2.2 / 1.5–4.0 |
| | `LagoonTrigger`, `EmeraldMoray`, `CoralPufferfish` | Uncommon | 78 / 94 / 105 | 2.0–5.5 / 4.0–9.5 / 2.0–5.0 |
| | `SapphireLionfish`, `TealBarracuda`, `RainbowParrotfish` | Rare | 175 / 210 / 235 | 2.5–6.2 / 6.0–14.0 / 3.5–8.5 |
| | `AmethystManta`, `StarlightSeahorse` | Epic | 440 / 520 | 14.0–32.0 / 1.8–4.4 |
| | `GoldenReefShark` | Legendary | 1150 | 25.0–60.0 |
| | `PrismaticLeviathan` ("Prismatic Coral Dragon") | Mythic | 3400 | 30.0–75.0 |
| **NightTide (3)** | `LanternTetra` / `MoonlightJelly` / `AbyssalStarfin` | Uncommon / Rare / Epic | 48 / 145 / 390 | 1.0–2.8 / 1.8–4.6 / 7.5–17.5 |
| **MythicZone (2)** | `PoseidonsTridentFish` | Mythic | 4800 | 35.0–90.0 |
| | `CelestialWhale` (colossal `heldScaleMult = 1.15` × `1.65` global held upscale, unlocks Stall Lv.10!) | Mythic | 6800 | 180.0–520.0 |

---

## 2. Rarities, Mutations & Drop-Rate Formulas

- **Rarities (`Rarity.luau`, `LuckSlope = 0.30`)**: `Common` (wt `640`, 10 XP), `Uncommon` (`255`, 20 XP), `Rare` (`75`, 40 XP), `Epic` (`20`, 80 XP), `Legendary` (`13`, 180 XP, server announce), `Mythic` (`3`, 400 XP, rainbow + server announce).
  - Effective non-Mythic odds: at Luck `1.0` → Rare `7.5%`, Epic `2.0%`, Legendary `1.3%`; at Luck `3.8` → Rare `14.0%`, Epic `4.9%`, Legendary `3.9%`.
  - **Bad-Luck Protection (`Progression.BadLuck`)**: After `40` consecutive manual catches with no Rare+, Rare and Epic weights ramp `+3%` per extra dry catch (capped at `×2.0`) and reset to `0` on any Rare+ catch.
- **Mythic Rate (`Zones.luau` / `RollService.luau` / `CatchRates.luau`)**:
  - `ShallowDock`: `0%` (Legendary & Mythic are strictly offshore).
  - `DeepOcean` & `CoralBay`: `0.05%` (`0.0005`, 1 in 2,000).
  - Inside `MythicZone`: `2.5%` base scaling up to `6.5%` with luck; `PoseidonsTridentFish` gets `60%` featured weight (`1.50%` base).
- **Mutations (`Mutations.luau`)**: Rolled rarest-first (`Glitched` 0.05% ×25 eventOnly, `Rainbow` 0.3% ×10, `Giant` 1% ×6 + 2× scale, `Golden` 2% ×4, `Shiny` 5% ×2).
  - **Additive 2-Mutation Stacking** (Fusion): `1 + Σ(mult_i - 1)`, max 2 (e.g., Shiny ×2 + Golden ×4 = `×5`; Golden ×4 + Rainbow ×10 = `×13`).
- **Value Formula (`RollService.computeValue`)**: Weight scales base value linearly from `0.8×` (min weight) to `1.2×` (max weight), multiplied by mutation multiplier.

---

## 3. Gear, Boats, Level Gates & Plot Upgrades (`Progression.luau`)

> All level gates (`Progression.Gates`), XP curve (`MaxLevel = 40`), waiting-time multipliers (`Progression.Wait`), and the `Progression.Enabled` kill-switch live centrally in `src/shared/Config/Progression.luau` (tuned via `tools/pacing_sim.py`).

- **Rods (`Rods.luau`, 6 total — `MaxLuckCap = 3.8`, `MaxPotionLuckCap = 4.5`)**:
  - `StarterRod` ($0, Lv.1, Luck 1.0, bite `3.5–7.0s`), `TealSpinner` ($300, **Lv.3**, Luck 1.25), `CoralStriker` ($1,400, **Lv.8**, Luck 1.55), `CaptainRod` ($7,500, **Lv.15**, Luck 1.95 — **unlocks Rarity Catch Filter & High-Tier Auto-Tap**), `GoldenBrickRod` ($45,000, **Lv.25**, Luck 2.50 — **Auto-Tap**), `PrismaticIndexRod` (Index Milestone 20 unique fish only, ungated, Luck 2.85 — **Auto-Tap**).
  - **High-Tier-Only Auto-Tap (`Rods.canUseAutoTap`)**: Exclusively unlocked on `order >= 4` (`CaptainRod` `0.52s`, `GoldenBrickRod` `0.44s`, `PrismaticIndexRod` `0.38s`, scaling faster per upgrade level down to `0.28s`), with a persistent held-rod toggle pill visible whenever holding an eligible rod in hand. Low-tier rods (`StarterRod`, `TealSpinner`, `CoralStriker`) require manual tapping.
  - **Permanent Per-Rod Upgrades (`Lv.1..5`, gated at Player Lv.`5 / 12 / 20 / 30`)**: Base cost `price × 0.35` (`20,000` for Prismatic) × curve (`1.0 / 2.2 / 4.5 / 8.5`). Boosts Luck (`+0..+0.95`), bite speed (`1.0×..0.68×`, floor `0.8–1.7s`), mutation mult (`1.0×..2.05×`), Pearl bonus (`+0..+14%`), and inherited by planted Auto-Rods!
  - **Multi-Tap Struggle**: Base taps by rarity `2 / 3 / 4 / 7 / 10 / 14` (windows `2.4s..6.5s`; first-ever catch stays `1` tap / `1.5s` bite).
- **Bags (`Bags.luau`, 5 total)**: `PocketBucket` ($0, Lv.1, cap 5), `CanvasSack` ($200, **Lv.2**, cap 12), `WoodenCrate` ($2,200, **Lv.6**, cap 25), `CoolerBox` ($12,000, **Lv.14**, cap 50), `CargoContainer` ($90,000, **Lv.24**, cap 100). Buyable at Harbor Shop or on-plot Bag Merchant.
- **Boats (`Boats.luau`, 5 total — Per-Model Boost via PC `Shift` / Mobile Boost button)**:
  - `Rowboat`: `$14,000 + 3 Pearls` (**Lv.10**; 1 seat, speed 34, `+5` cooler; oar-powered, no boost)
  - `Motorboat`: `$150,000 + 8 Pearls` (**Lv.20**; 2 seats, speed 56, `+12` cooler; **`DIESEL OVERDRIVE`** `1.32×` / `4.2s` / `6.2s` CD)
  - `Trawler`: `$750,000 + 15 Pearls + 15 Index` (**Lv.32**; 4 seats, speed 76, `+25` cooler, `+15%` Calm Lagoon; **`OUTBOARD NITRO`** `1.52×` / `5.0s` / `5.0s` CD)
  - `SolarYacht` ("Solar Flybridge Yacht"): `$2,200,000 + 28 Pearls + 20 Index` (**Lv.34**; 6 seats, speed 92, `+45` cooler, `+25%` Calm Lagoon; **`SOLAR SURGE`** `1.42×` / `6.2s` / `4.4s` CD)
  - `RoyalSchooner` ("Grand Harbor Schooner"): `$4,800,000 + 42 Pearls + 24 Index` (**Lv.38**; 8 seats, speed 108, `+70` cooler, `+35%` Calm Lagoon; **`FULL-SAIL GALE`** `1.48×` / `7.0s` / `5.5s` CD)
- **Mythic Zone Access**: Requires a Boat **and Player Lv.25** (enforced in both `BoatService` and `FishingService`).
- **Net (`Nets.luau`, Single Unified Net, Common-only, no mutations, `×1.5` interval scale, Fixed `4h` Time Cap + `Lv.1..5` Scooping Upgrades)**:
  - `HarborTrawlNet` ($1,200, **Lv.4**, 1 fish/`11s` base, **fixed `4h` cap**; upgrades `Scoop Lv.1 → Lv.5` in Harbor Shop up to `1.80×` speed & `+2` bonus fish/haul; resets active cap timer on `collectBucket`; legacy `SmallPierNet` saves seamlessly migrate to `HarborTrawlNet`).
  - **Harbor Shop Offline Cap** (strictly Harbor Shop, decoupled from in-game Auto-Collect Pass): `2h` ($0) → `3h` ($900) → `4h` ($3,000).
- **On-Plot Upgrades (`Harbor.luau`)**:
  - **Spring Auto-Rods (3 spots)**: Spot prices `$800` (**Lv.3**) / `$5,000` (**Lv.12**) / `$24,000` (**Lv.22**); each spot independently assigns any owned rod (upgrade fees `$0 / $900 / $3,000 / $10,000 / $40,000 / $36,000`, scaled `×1.6` intervals `12.8s..5.4s`, floor `2.0s`).
  - **Harbor Bucket (`Lv.1..3`)**: `10` ($0) → `20` ($2,500, **Lv.7**) → `40` ($12,000, **Lv.16**).
  - **NPC Market Stall (`Lv.1..10`)**: Scales from Lv.1 (`5` stock, `5.0s`, $0) through Lv.4 (`25` stock, `2.0s`, $45K, Lv.22) up to prestige multi-story tiers Lv.5–10 (Pearl costs on Lv.8–10, Mythic `CelestialWhale` unlock gate on Lv.10 `The Oceanic Atlas`).
  - **Fish Aquarium (`Lv.1..4`)**: Cap `4` (`+10%` max Market bonus, $0) → `8` (`+20%`, $2,500, **Lv.8**) → `14` (`+35%`, $11,000, **Lv.17**) → `24` (`+50%`, $80,000, **Lv.27**). Per-fish bonus: Common `0.5%`, Uncommon `1%`, Rare `2%`, Epic `5%`, Legendary `10%`, Mythic `18%`.
- **Player Trade Stall**: Deferred to Patch 1.1 (see `../DEPLOY_PLAN.md`); not active in Launch v1.0.

---

## 4. Economy Loops, Retention & Progression

- **Player Leveling, Sale XP & Market Automation (`Progression.luau`)**:
  - **XP Curve (`MaxLevel = 40`)**: `xpForNextLevel(l) = round5(40 + 35·l^1.5 + 3·l^2.5)` (`80` Lv.1→2, `2,095` Lv.10→11, `13,790` Lv.25→26, `37,060` Lv.39→40; ~471k total XP, ~24h active play to Lv.40).
  - **Source XP Scaling**: Manual Rod `100%`, Auto-Rod `40%`, Net `25%`, **Fish Sales `40%`** (`DataService.computeSaleXp` — Common `4`, Uncommon `8`, Rare `16`, Epic `32`, Legendary `72`, Mythic `160` XP on Market Stall, Coral Bay & Offline sales).
  - **In-Game `⚡ Auto-Idle` vs Offline Earnings Separation**:
    - **In-Game Auto-Idle (`⚡ Auto-Idle` top-right button)**: Powered by the timed Quartermaster **Auto-Collect Pass** (buyable with Cash/Pearls up to `8h` max at the on-plot Harbor Quartermaster). While active, toggles `ON ↔ PAUSED` for in-game Auto-Stocking (unlocked Lv.8, skips locked trophies) + Auto-Collect Register Cash into Wallet; when expired, non-toggleable and clicking attaches a 3D gold guide arrow straight to the Quartermaster.
    - **Offline Earnings (`⏱ Off Xh` top-right chip & `IdleService.luau`)**: Strictly governed by the **Harbor Shop `OfflineCap`** (`2h`–`4h`) and each Pier Net's fixed time cap (`2h`/`4h`, enhanced by `netLevels` scooping) — completely decoupled from the in-game Auto-Collect Pass.
  - **Level-Up Rewards**: `+$25 × newLevel` coins on every level-up, plus `+1 Pearl` every 5th level (`Lv.5, 10, 15, ...`), celebrated with an animated Level-Up VFX banner (with story-chapter unlock callouts), bottom EXP bar wave, and 3D golden pillar/ring burst.
  - **Waiting Times & Offline Helpers (`IdleService.luau`)**: `×1.75` bite delay (and CaptainRod+ filter re-bite), `1.5s` cast cooldown (`CastCooldown`) after each cast ends, `×1.6` Auto-Rod interval, `×1.5` Net interval, and capped offline earnings (`240s` per planted Auto-Rod honoring assigned rod & `rodLevels` with filter re-roll, `300s` per net haul capped at `min(offlineCap, net.capHours)` with `netLevels` scoop bonus, plus gentle offline Market Stall sales from stocked fish into Register with Aquarium bonus).
- **NPC Market Dynamics (`Retention.luau` / `MarketService`)**: Rotating **In-Demand Fish** (`+50%` every `15m`); Market Pressure `-5%` per repeat species sale (floor `-25%`, recovers `1` stack/`60s`); Coral Bay quick-sell pays `70%`.
- **Pearls (`Retention.luau`)**: First Rare+ catch guaranteed 1 Pearl; drop chances Rare `3.5%` (1), Epic `15%` (1), Legendary `50%` (1), Mythic `100%` (2); also earned from Bounties, Missions, Quest Step 5, Index Milestones, and every 5th Player Level.
- **Fish Fusion (`Retention.luau` / `FusionService`)**: 3 identical fish + rarity fee (`$30 / $75 / $180 / $450 / $1,200 / $3,000`) → 1 fish (`≥70%` avg weight, `18%` non-event mutation roll, max 2 stacked).
- **World Cycle (`Retention.luau`)**: `7m` Day / `3m` Night Tide (`1.5×` Net haul speed + 3 Night Glow fish).
- **Tutorial, Progressive Story & Missions (`Quest.luau`)**: 5 sequential gated starter steps (`Catch5` → `StockFish` → `CollectCash` → `BuyBag` → `BuyAutoRod`, awards `$240 + 1 Pearl` total) + **11 level-reactive progressive story chapters** (`Story_FirstRodUpgrade` Lv.1 → `Story_MasterFleet` Lv.34, displaying **`Next Quest: ???`** in HUD & Quests tab once all 11 complete) + 3 repeatable missions (`Catch10`, `Sell10`, `CatchRare`).
- **Index Milestones (`Retention.luau`, 7 total)**: `Collector10`, `ShallowDockComplete`, `NightGlowComplete`, `CoralBayComplete`, `Collector20` (awards `PrismaticIndexRod`), `MythicZoneComplete` (`Mythic Master 4/4` — all 4 Mythics), `DeepOceanComplete`.
- **Daily Rewards & Potions (`DailyRewards.luau`)**: 7-day calendar (`$150` → `1× LuckPotion` → `$350` → `2× LuckPotion` → `$600` → `1× MegaLuckPotion` → `$1,000 + 2× MegaLuckPotion`). `LuckPotion` (`+0.35` Luck, `5m`), `MegaLuckPotion` (`+0.65` Luck, `8m`).
- **Titles (`Titles.luau`, 6 exclusive prestige titles — background-free floating gradient text + per-title 3D VFX)**: `HarborArchivist` (15 Fish Index species; migrates legacy `MasterCollector`), `SovereignOfTheTides` (any Legendary fish), `OceanLegend` (Lv.12 or Golden/Prismatic Rod), `MythicChampion` (any Mythic fish), `PrismOfTheFirstSea` (any `0.05%` base Mythic: `HarborKingKoi` or `PrismaticLeviathan`), `AbyssalLaureate` (any `1.50%` base Mythic: `PoseidonsTridentFish`). Default `equippedTitle` is `nil` (no overhead title until unlocked).
- **Badges (`Badges.luau`, 2 total)**: `FishFood`, `FirstVoyage`.
- **Fair Monetization (`Monetization.luau`)**: `CallVip` (`$1,500` Cash OR Dev Product, `120s` CD, `+25%` best-fish tip — same as natural `10%` VIPs), `ExtraCounterSlot` Game Pass (`3→4` NPC slots).
