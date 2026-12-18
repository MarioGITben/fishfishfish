# Game Content, Catalog & Economy Tuning

> Attach alongside `@documents-plan/PROJECT_CONTEXT.md` when balancing economy, tuning prices/drop rates, or adding fish, gear, or progression content.

## 1. Fish Catalog (`src/shared/Config/Fish.luau` — 53 Fish Total)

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
| **MythicZone (2)** | `PoseidonsTridentFish` | Mythic | 38000 | 35.0–90.0 |
| | `CelestialWhale` (colossal `heldScaleMult = 1.15` × `1.65` global held upscale, unlocks Stall Lv.10!) | Mythic | 55000 | 180.0–520.0 |
| **MessinaStraits (9)** | `SicilianAnchovy`, `AeolianBream` / `VolcanicGrouper` / `MessinaAmberjack`, `ScyllaFangtooth` / `CalderaScorpionfish`, `MessinaHammerhead` / `MessinaSwordfish` / `CharybdisLeviathan` | Common → Mythic | 100 → 82000 | 0.5–360.0 |
| **TradingIsland (8)** | `SpicefinDamsel`, `BazaarSnapper` (Common) / `SilkfinWrasse` (Uncommon) / `LanternTrevally`, `GildedNautilus` (Rare) / `SaffronManta` (Epic) / `SovereignCoinfish` (Legendary) / `MerchantKoiDragon` (Mythic) | Common → Mythic | 68 → 48000 | 0.6–185.0 |
| **ElNido (8)** | `PalawanFusilier`, `LimestoneGoby` (Common) / `LagoonButterfly` (Uncommon) / `CadlaoGrouper`, `EmeraldBarramundi` (Rare) / `PalawanEagleRay` (Epic) / `BacuitNapoleonWrasse` (Legendary) / `PalawanButanding` (Mythic) | Common → Mythic | 88 → 68000 | 0.6–440.0 |

---

## 2. Rarities, Mutations & Drop-Rate Formulas

- **Rarities (`Rarity.luau`, `LuckSlope = 0.30`)**: `Common` (wt `640`, 10 XP), `Uncommon` (`255`, 20 XP), `Rare` (`75`, 40 XP), `Epic` (`20`, 80 XP), `Legendary` (`13`, 180 XP, server announce), `Mythic` (`3`, 400 XP, rainbow + server announce).
  - Effective non-Mythic odds: at Luck `1.0` → Rare `7.5%`, Epic `2.0%`, Legendary `1.3%`; at Luck `3.8` → Rare `14.0%`, Epic `4.9%`, Legendary `3.9%`.
  - **Bad-Luck Protection (`Progression.BadLuck`)**: After `40` consecutive manual catches with no Rare+, Rare and Epic weights ramp `+3%` per extra dry catch (capped at `×2.0`) and reset to `0` on any Rare+ catch.
- **Mythic Rate (`Zones.luau` / `RollService.luau` / `CatchRates.luau`)**:
  - `ShallowDock`: `0%` (Legendary & Mythic are strictly offshore).
  - `DeepOcean` & `CoralBay`: `0.05%` (`0.0005`, 1 in 2,000).
  - Inside `MythicZone`: `2.5%` base scaling up to `6.5%` with luck; `PoseidonsTridentFish` gets `60%` featured weight (`1.50%` base).
- **Mutations (`Mutations.luau`)**: Strictly sea-caught (`FusionService` retired), rolled rarest-first (`Glitched` 0.05% `×25` eventOnly, `Rainbow` 0.3% `×12`, `Giant` 1% `×7` + 2× scale, `Golden` 2% `×4.5`, `Shiny` 5% `×2.5`). Legacy stacked-mutation saves retain additive multiplier evaluation (`1 + Σ(mult_i - 1)`, max 2).
- **Value Formula (`RollService.computeValue`)**: Weight scales base value linearly from `0.8×` (min weight) to `1.2×` (max weight), multiplied by mutation multiplier.

---

## 3. Gear, Boats, Level Gates & Plot Upgrades (`Progression.luau`)

> All level gates (`Progression.Gates`), XP curve (`MaxLevel = 65`, with all current content gates in Lv.1–40 and Lv.41–65 reserved for future island updates), waiting-time multipliers (`Progression.Wait`), and the `Progression.Enabled` kill-switch live centrally in `src/shared/Config/Progression.luau` (tuned via `tools/pacing_sim.py`).

- **Rods (`Rods.luau`, 7 total — `MaxLuckCap = 500.0`, `MaxPotionLuckCap = 1000.0`)**:
  - `StarterRod` ($0, Lv.1, Luck 1.0, bite `3.5–7.0s`), `TealSpinner` ($300, **Lv.3**, Luck 1.25), `CoralStriker` ($1,400, **Lv.8**, Luck 1.55), `CaptainRod` ($7,500, **Lv.15**, Luck 1.95 — **unlocks Rarity Catch Filter & High-Tier Auto-Tap**), `GoldenBrickRod` ($120,000, **Lv.25**, Luck 2.50 — **Auto-Tap**), `PrismaticIndexRod` (Index Milestone 20 unique fish only, ungated, Luck 2.85 — **Auto-Tap**), **`AquaRod` ("Aqua Tide Rod", Tier 7 — Trading Island secret `hiddenInShop = true`, `beggarShopOnly = true`, `$250,000`, Luck `3.15 → 4.10` MAX, bite `0.80–1.65s` raw, Auto-Tap `0.36s→0.28s`, Auto-Fish `0.30s→0.25s`, Spring Auto-Rod Tier 7 `1.95s` / `$36,000`; sold exclusively by the hidden laying-down beggar NPC Old Tideo behind Custom House on Trading Island after offering `15` Pearls)**, **`PoseidonRod` ("Poseidon's Trident Rod", Tier 8 — secret `hiddenInShop = true`, `mazeRewardOnly = true`, Luck `3.40 → 4.35` MAX, bite `0.72–1.55s` raw, Auto-Tap `0.34s→0.26s`, Auto-Fish `0.28s→0.24s`, Spring Auto-Rod Tier 8 `1.8s` / `$48,000`; claimed exclusively from the Capo Peloro Mountain Maze Vault after completing all 6 Messina Trading Co. contracts — fallback chest gives Cash `$15K–$25K` + `5` Pearls + `2× LuckPotion` + `15× GoldenLure` without burning rod eligibility)**.
  - **High-Tier-Only Auto-Tap (`Rods.canUseAutoTap`)**: Exclusively unlocked on `order >= 4` (`CaptainRod` `0.52s`, `GoldenBrickRod` `0.44s`, `PrismaticIndexRod` `0.38s`, `AquaRod` `0.36s`, `PoseidonRod` `0.34s`, scaling faster per upgrade level down to `0.26s`), with a persistent held-rod toggle pill visible whenever holding an eligible rod in hand. Low-tier rods (`StarterRod`, `TealSpinner`, `CoralStriker`) require manual tapping.
  - **Permanent Per-Rod Upgrades (`Lv.1..5`, gated at Player Lv.`5 / 12 / 20 / 30`)**: Base cost `price × 0.35` (`20,000` for Prismatic, `36,000` for `PoseidonRod`) × curve (`1.0 / 2.2 / 4.5 / 8.5`). Boosts Luck (`+0..+0.95`), bite speed (`1.0×..0.68×`, floor `0.8–1.7s`), mutation mult (`1.0×..2.05×`), Pearl bonus (`+0..+14%`), and inherited by planted Auto-Rods!
  - **Challenging Tug-of-War Reeling, Thrash Surges & Hold Chance (`Rods.luau` / `FishingService.luau`)**:
    - Base taps by rarity: `4 / 6 / 9 / 14 / 20 / 28`; base pullback: `0.14 / 0.22 / 0.31 / 0.43 / 0.56 / 0.70` per sec (`startProgress = 0.22`; first-ever catch stays guaranteed `1` tap / `100%` hold).
    - **Rare+ Thrash Surges (`Rods.getThrashState`)**: `0.45s` telegraph followed by periodic pullback spikes (`1.45×` Rare → `2.10×` Mythic; `+0.18×` on Giants).
    - **Catch Hold Chance (`LineSnapped` Escape Risk)**: Base hold `92% / 82% / 66% / 50% / 36% / 24%`, boosted `+7%` per Rod Tier & `+4.5%` per Rod Upgrade Level (minus Giant penalty, clamped `15%..96%`). Active **Manual Hot Streak** adds `+8%` (streak 4–5) or **`+12%` (streak 6+)** up to `98%` — Auto-Reel does not gain manual Hot Streak surge.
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
  - **NPC Market Stall (`Lv.1..10`) & Stall-Scaled Big Sales**: Scales from Lv.1 (`6` stock, `4.2s`, $0) through Lv.10 (`75` stock, `0.95s`, $900K + 26 Pearls + Mythic `CelestialWhale` unlock). Every stall tier scales customer bulk sizes (`1–2` Lv.1 → `8–16` Lv.10), dynamic counter slots (`3` Lv.1–4, `4` Lv.5–7, `5` Lv.8–10, `+1` with Pass), VIP max buy (`1` Lv.1–3 → `8` Lv.10), and **random Big Buyer / Bulk Sweep sales** (`16%` chance up to `65%` cap at Lv.1 → `45%` chance up to **`100%` full-stall sweep** at Lv.9–10!). Interacting with `StockMarketPrompt` seamlessly pulls from Bag + overflow from Storage Chest.
  - **Harbor Storage Chest (`Lv.0` Pad → `Lv.1..4`, `Harbor.luau` / `ChestService.luau`)**: Starts unowned (`Lv.0` blueprint pad on plot); buy & upgrade through 4 MagicaVoxel tiers:
    - Lv.1 **Wooden Harbor Chest** (`$2,500`, **Lv.4**, `40` fish)
    - Lv.2 **Ironbound Sea Locker** (`$12,000`, **Lv.10**, `100` fish)
    - Lv.3 **Captain's Golden Vault** (`$45,000 + 2 Pearls`, **Lv.18**, `220` fish)
    - Lv.4 **Abyssal Relic Vault** (`$160,000 + 8 Pearls`, **Lv.28**, `450` fish)
    - **Offshore Ghost Courier Boat (`DeliverToChest`, `12s` CD)**: Strictly unlocked when owning a **Storage Chest (`Lv.1+`) AND a Boat Tier 3+ (`Trawler`, `SolarYacht`, or `RoyalSchooner`)**! Summons a live-tracking spectral MagicaVoxel Courier Skiff offshore to ship all unlocked Bag fish directly to your plot Chest (keeping locked trophies in Bag).
  - **Fish Aquarium (`Lv.1..4`)**: Cap `4` (`+10%` max Market bonus, $0) → `8` (`+20%`, $2,500, **Lv.8**) → `14` (`+35%`, $11,000, **Lv.17**) → `24` (`+50%`, $80,000, **Lv.27**). Per-fish bonus: Common `0.5%`, Uncommon `1%`, Rare `2%`, Epic `5%`, Legendary `10%`, Mythic `18%`.
- **Player Trade Stall**: Deferred to Patch 1.1 (see `../DEPLOY_PLAN.md`); not active in Launch v1.0.

---

## 4. Economy Loops, Retention & Progression

- **Player Leveling, Sale XP & Market Automation (`Progression.luau`)**:
  - **XP Curve (`MaxLevel = 65`)**: `xpForNextLevel(l) = round5(50 + 50·l^1.55 + 4.8·l^2.55)` (`110` Lv.1→2, `3,640` Lv.10→11, `22,690` Lv.25→26, `62,055` Lv.40→41, `176,270` Lv.64→65). All existing gates remain in Lv.1–40; Lv.41–65 are reserved for future island updates (`+2 Pearls` milestone bonus at Lv.50/55/60/65).
  - **Source XP Scaling**: Manual Rod `100%`, Auto-Rod `20%`, Net `12%`, **Fish Sales (`DataService.computeSaleXp(rarity, source)`)**: Manual Rod `25%`, Auto-Rod `6%`, Net `4%` (plus Old Matteo Beggar XP capped at `5/day` UTC). Mutation multipliers rebalanced (`Shiny ×2.5`, `Golden ×4.5`, `Giant ×7`, `Rainbow ×12`, `Glitched ×25`) and `Fish.luau` `baseValue`s tightened (~10–15% early, ~35–40% mid/late).
  - **In-Game `⚡ Auto-Idle` vs Offline Earnings Separation**:
    - **In-Game Auto-Idle (`⚡ Auto-Idle` top-right button), `2× Cash`, & `2× EXP`**: Sold **exclusively at the on-plot Harbor Quartermaster Merchant** (24-stud server proximity enforced): `Auto-Idle Boosts` (`1h` `$2.5K+1P` & `4h` `$8.5K+3P`, strictly **1/pack/day & non-stacking**; `12h` `49 R$` Dev Product up to `12h` cap, Lv.12+), `2× Cash` (`Permanent 2× Cash Pass` `299 R$` + `1h` `$20K+6P` strictly **1/day & non-stacking**), and `Permanent 2× EXP Pass` (`199 R$` Robux-only). While active, passive HUD badges show `💰 2× CASH ∞` (or countdown) and `★ 2× EXP ∞`. Auto-Idle supports Bucket auto-stocking + optional `autoStockChest` toggle inside the Chest UI.
    - **Offline Earnings (`⏱ Off Xh` top-right chip & `IdleService.luau`)**: Strictly governed by the **Harbor Shop `OfflineCap`** (`2h`–`4h`) and each Pier Net's fixed time cap (`2h`/`4h`, enhanced by `netLevels` scooping) — completely decoupled from the in-game Auto-Collect Pass.
  - **Level-Up Rewards**: `+$25 × newLevel` coins on every level-up, plus `+1 Pearl` every 5th level (`Lv.5, 10, 15, ...`), celebrated with an animated Level-Up VFX banner (with story-chapter unlock callouts), bottom EXP bar wave, and 3D golden pillar/ring burst.
  - **Waiting Times & Offline Helpers (`IdleService.luau`)**: `×1.75` bite delay (and CaptainRod+ filter re-bite), `1.5s` cast cooldown (`CastCooldown`) after each cast ends, `×1.6` Auto-Rod interval, `×1.5` Net interval, and capped offline earnings (`240s` per planted Auto-Rod honoring assigned rod & `rodLevels` with filter re-roll, `300s` per net haul capped at `min(offlineCap, net.capHours)` with `netLevels` scoop bonus, plus gentle offline Market Stall sales from stocked fish into Register with Aquarium bonus).
- **NPC Market Dynamics (`Retention.luau` / `MarketService`)**: Rotating **In-Demand Fish** (`+50%` every `15m`); Market Pressure `-5%` per repeat species sale (floor `-25%`, recovers `1` stack/`60s`); Coral Bay quick-sell pays `70%`.
- **Pearls (`Retention.luau`)**: First Rare+ catch guaranteed 1 Pearl; drop chances Rare `3.5%` (1), Epic `15%` (1), Legendary `50%` (1), Mythic `100%` (2); also earned from Bounties, Missions, Quest Step 5, Index Milestones, and every 5th Player Level.
- **World Cycle (`Retention.luau`)**: `7m` Day / `3m` Night Tide (`1.5×` Net haul speed + 3 Night Glow fish).
- **Tutorial, Progressive Story & Missions (`Quest.luau`)**: 5 sequential gated starter steps (`Catch5` → `StockFish` → `CollectCash` → `BuyBag` → `BuyAutoRod`, awards `$240 + 1 Pearl` total) + **14 Harbor Island Story chapters** (`Story_FirstRodUpgrade` Ch.1 → `Story_AncientVault` Ch.14) + **6 Messina Trading Co. contracts** (`Co.1–6`, awarding `MessinaTorch` on `Co.6`) + **4 repeatable daily missions** (`Catch10`, `Sell10`, `CatchRare`, `MessinaCatch5`, 3×/day + `DailyAllCompleteBonus`), all with `Step 1/2` / `Step 2/2` sub-steps, `locationHint`, and one-click `TRACK` buttons.
- **Index Milestones (`Retention.luau`, 10 total)**: `Collector10`, `ShallowDockComplete`, `NightGlowComplete`, `CoralBayComplete`, `Collector20` (awards `PrismaticIndexRod`), `MythicZoneComplete` (`Mythic Master` — all 7 Mythics), `DeepOceanComplete`, `MessinaStraitsComplete`, `TradingIslandComplete` (`$6,500 + 6 Pearls`), `ElNidoComplete` (`$11,000 + 7 Pearls`).
- **Daily Rewards, Island Bait & Luck Potions (`DailyRewards.luau` / `Bait.luau`)**:
  - 7-day calendar (`$250` → `1× LuckPotion` → `$600` → `2× LuckPotion` → `$1,200` → `1× MegaLuckPotion` → `$2,500 + 2× MegaLuckPotion`); **Auto-Popup (`DailyRewards.shouldAutoPopup`)** opens once per session post-Tutorial Step 5. Claimed/purchased Potions & Bait live in **Inventory → `ITEMS` (2nd tab)** when owned (`count > 0`).
  - **Consumable Bait (5 tiers, sold at Island Bait & Elixir Stalls with per-island `stores` exclusivity; 1 unit consumed strictly on valid non-filtered bites)**: `PierWorms` (`×15`, `$450`, Lv.1, `+0.30` Luck, `0.92×` bite, `1.15×` Mut — Both), `GlowingShrimp` (`×15`, `$1,800`, Lv.10, `+0.65` Luck, `0.86×` bite, `1.35×` Mut, `+3%` Pearl — Both), `SpicedSquid` (`×15`, `$5,400`, Lv.16, `+1.15` Luck, `0.82×` bite, `1.60×` Mut, `+6%` Hold — **Trading Island Exclusive**), `GoldenLure` (`×10`, `$12,000 + 1P`, Lv.24, `+1.85` Luck, `0.78×` bite, `1.95×` Mut, `+8%` Pearl, `+10%` Hold — **Messina Town Exclusive**), `LeviathanChum` (`×10`, `$35,000 + 3P`, Lv.32, `+2.80` Luck, `0.74×` bite, `2.35×` Mut, `+12%` Pearl, `+14%` Hold, `1.40×` Giant — **Messina Town Exclusive**).
  - **Luck Potions & Elixirs (4 tiers, anti-exploit stronger-tier guard + `60m` max stacked cap)**: `LuckPotion` (`$2,500`, Lv.1, `+35%` Luck, `5m` — Both + Daily), `MegaLuckPotion` (`$9,500 + 1P`, Lv.12, `+65%` Luck, `8m` — Both + Daily), `SovereignLuckElixir` (`$32,000 + 3P`, Lv.22, `+125%` Luck, `12m`, `+15%` Mut — Both), `AbyssalMythicElixir` (`$95,000 + 8P`, Lv.32, `+220%` Luck, `15m`, `+30%` Mut, `1.25×` Giant — **Messina Town Exclusive**).
- **Titles (`Titles.luau`, 6 exclusive prestige titles — background-free floating gradient text + per-title 3D VFX)**: `HarborArchivist` (15 Fish Index species; migrates legacy `MasterCollector`), `SovereignOfTheTides` (any Legendary fish), `OceanLegend` (Lv.12 or Golden/Prismatic Rod), `MythicChampion` (any Mythic fish), `PrismOfTheFirstSea` (any `0.05%` base Mythic: `HarborKingKoi` or `PrismaticLeviathan`), `AbyssalLaureate` (any `1.50%` base Mythic: `PoseidonsTridentFish`). Default `equippedTitle` is `nil` (no overhead title until unlocked).
- **Badges (`Badges.luau`, 2 total)**: `FishFood`, `FirstVoyage`.
- **Fair Monetization (`Monetization.luau`)**: `CallVip` (`$1,500` Cash OR Dev Product, `120s` CD, `+25%` best-fish tip — same as natural `10%` VIPs), `ExtraCounterSlot` Game Pass (`3→4` NPC slots), `AutoCollect12h` (`49 R$` Dev Product, ID `3744924209`, Quartermaster-only), `DoubleCash` Game Pass (`299 R$`, ID `2122091476`, Quartermaster-only), `DoubleXp` Game Pass (`199 R$`, ID `2122085732`, Quartermaster-only).
