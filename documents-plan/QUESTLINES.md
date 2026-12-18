# Run a Fishing Harbor — Questlines Master Reference

> **Purpose**: Single source of truth for **all Tutorial Steps, Island Storylines, Story NPCs, Daily Missions, Bounties, and Future Chapter/Island Expansion**. Attach `@documents-plan/QUESTLINES.md` whenever planning or implementing new quests, NPCs, or islands.

---

## 1. Architecture & Progression Flow

All questlines are defined declaratively in [Quest.luau](../src/shared/Config/Quest.luau), paired with NPC specs in [Npcs.luau](../src/shared/Config/Npcs.luau), enforced on the server by [QuestService.luau](../src/server/Services/QuestService.luau), and rendered on the client by [HudController.luau](../src/client/Controllers/HudController.luau), [NpcDialogueController.luau](../src/client/Controllers/NpcDialogueController.luau), and [QuestController.luau](../src/client/Controllers/QuestController.luau).

```mermaid
flowchart TD
    T["Harbor Basics Tutorial\n(Steps 1–5: Catch5 -> BuyAutoRod)"] -->|"questStep > 5"| P1 & P2
    P1["Island 1: Harbor Island Story\n(StoryQuests Ch.1–14)"]
    P2["Island 2: Messina Trading Co.\n(CompanyQuests Co.1–6, Lv.12+)"]
    D["Daily Harbor Missions (4× 3/day)\n+ Daily Mastery Bonus + Bounty/Demand"]
    F["Future Island 3+\n(<Island>Quests + <island>QuestIndex)"]
    P1 -.->|"Future chapters"| F
    P2 -.->|"Future contracts"| F
```

### Persistence & Replicated State (`PlayerData`)
- `questStep` (`number`, `1..6`): Active tutorial step (`6` = `CompletedStepIndex`, tutorial complete).
- `questProgress` (`number`): Progress within the active tutorial step.
- `hasEverStocked` (`boolean`) / `hasEverCollectedCash` (`boolean`): Prevents tutorial steps from skipping ahead on unrelated coin rewards.
- `storyQuestIndex` (`number`, `1..15`): Active chapter index in `QuestConfig.StoryQuests` (`15` = `AllStoryCompleteIndex`).
- `storyQuestProgress` (`{ [string]: number }`): Per-chapter progress counters keyed by `StoryQuest.id`.
- `companyQuestIndex` (`number`, `1..7`): Active contract index in `QuestConfig.CompanyQuests` (`7` = `AllCompanyCompleteIndex`).
- `companyQuestProgress` (`{ [string]: number }`): Per-contract progress counters keyed by `CompanyQuest.id`.
- `talkedNpcs` (`{ [string]: boolean }`): Tracks Story NPCs spoken to while connected to an active unlocked questline.
- `acceptedChapters` (`{ [string]: boolean }`): **Two-Phase Chapter Gate** — tracks which Story/Company chapters have had their Phase 1 NPC Briefing completed (auto-migrated for active in-progress chapters; Ch.14 honors prior `volcanoMazeClears >= 1` once Sofia is spoken to).
- **Chapter Subsections (`QuestConfig.getChapterSubSteps`)**: Multi-step Story & Company chapters automatically render indented collapsible subsection cards with human-readable **`Step 1/2`** (NPC Briefing) and **`Step 2/2`** (Objective) badges, auto-expanded for the active chapter with `▼ / ▶` toggle (extensible via optional `subSteps` arrays).
- **Quest Clarity & Waypoint Guidance**: Every Story (`Ch.1–14`) and Company (`Co.1–6`) chapter defines `locationHint` and `guideTarget` metadata in `Quest.luau`; Questlines overview cards surface pending NPC briefings first and provide one-click **`🧭 TRACK NPC`** / **`🧭 TRACK GOAL`** buttons wired to `QuestController`.
- `missions` / `missionCompletions` / `missionResetDay` / `dailyAllMissionsBonusClaimed`: Daily repeatable missions (`MaxDailyRepeats = 3`, UTC midnight reset).
- `bounty`: Current active Rare+ catch bounty (`fishId`, `reward`).

### Remotes ([Net.luau](../src/shared/Net.luau))
- `ClaimStoryQuest`: Claims active `StoryQuests[storyQuestIndex]` when `ready == true`, advances `storyQuestIndex += 1`.
- `ClaimCompanyQuest`: Claims active `CompanyQuests[companyQuestIndex]` when `ready == true`, advances `companyQuestIndex += 1`.
- `ClaimMission`: Claims a completed daily mission round (or `DailyAllCompleteBonus` when all 4×3 rounds finish).
- `TalkToNpc`: Client notifies server when opening dialogue with an active Story NPC; server validates `isNpcActiveForPlayer` before recording `talkedNpcs[npcId] = true`.

---

## 2. Harbor Basics Tutorial (Steps 1–5)

Strict sequential onboarding (`QuestConfig.Steps`). `QuestConfig.checkActionGate` blocks out-of-order actions (`Stock`, `CollectCash`, `BuyShop`, `BuyAutoRod`) until prior steps finish.

| Step | ID | Title | Objective | `arrowTarget` | Rewards |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | `Catch5` | Catch 5 Fish | Walk to your pier, face the water & catch 5 fish | `Plot:PlotWater` | `$25`, `20 XP` |
| **2** | `StockFish` | Stock Your Stall | Walk to your Market Stall & stock your fish | `Plot:MarketCounter` | `$30`, `25 XP` |
| **3** | `CollectCash` | Collect Register Cash | Wait for a customer & collect cash from your Cash Register | `Plot:CashRegister` | `$35`, `30 XP` |
| **4** | `BuyBag` | Upgrade Your Bag | Walk to your plot's Harbor Quartermaster NPC & buy Canvas Sack (`$200`) | `Plot:BagMerchant` | `$50`, `40 XP` |
| **5** | `BuyAutoRod` | Plant Auto Rod #1 | Step on your orange Rod Spot & plant Spring Auto Rod #1 | `Plot:RodSpot1` | `$100`, `75 XP`, `+1 Pearl` |

> **Note**: In `Progression.luau`, `Gates.Bag.CanvasSack = 1` and `Gates.AutoRodSpot[1] = 1` unlock at `Lv.1` so Steps 4–5 never stall on level gates. Completing Step 5 (`questStep → 6`) also unlocks the **Daily Reward** once-per-session auto-popup (`DailyRewardController` / `DailyRewards.shouldAutoPopup`) once the player is clear of active modals.

---

## 3. Island 1 — Harbor Island Story (`StoryQuests`, Ch.1–14)

Unlocks immediately after `questStep > 5`. Evaluated via `QuestConfig.getStoryProgress(quest, data)`.

| Ch. | ID | Min Lv | Title | Objective | Connected NPC | Rewards |
| :---: | :--- | :---: | :--- | :--- | :--- | :--- |
| **1** | `Story_FirstRodUpgrade` | `1` | Harbor Briefing & Rod Upgrade | Speak with Barnaby & own an extra rod or upgrade any Rod to `Lv.2+` | `HarbormasterBarnaby` | `$350`, `90 XP`, `+1 Pearl` |
| **2** | `Story_RareCatch3` | `3` | Chasing Shimmer | Catch 3 Rare or better fish | `OldAnglerSal` | `$650`, `160 XP`, `+2 Pearls` |
| **3** | `Story_StallLv3` | `8` | Growing Harbor Market | Upgrade Market Stall to Level 3 | `HarbormasterBarnaby` | `$1,500`, `260 XP`, `+2 Pearls` |
| **4** | `Story_FirstBoat` | `10` | Set Sail with Captain Maris! | Talk to Captain Maris & unlock your first Boat | `CaptainMaris` | `$3,500`, `420 XP`, `+3 Pearls` |
| **5** | `Story_CoralVoyage` | `10` | Coral Bay Explorer | Sail to Coral Bay Island & catch 8 Coral Bay fish | `CaptainMaris` | `$8,000`, `650 XP`, `+4 Pearls`, `1× LuckPotion` |
| **6** | `Story_Index10` | `14` | Master Naturalist | Discover 10 unique species in your Fish Index | `OldAnglerSal` | `$18,000`, `950 XP`, `+5 Pearls` |
| **7** | `Story_EpicCatch` | `18` | Deep-Sea Trophy | Catch an Epic or better fish | `OldAnglerSal` | `$35,000`, `1,400 XP`, `+6 Pearls`, `1× LuckPotion` |
| **8** | `Story_StallLv6` | `20` | Oceanic Bazaar | Upgrade Market Stall to Level 6 | `HarbormasterBarnaby` | `$75,000`, `2,000 XP`, `+8 Pearls` |
| **9** | `Story_MythicVoyage` | `25` | Enter the Mythic Zone | Catch 5 fish in the Mythic Zone | `CaptainMaris` | `$160,000`, `3,200 XP`, `+10 Pearls`, `1× MegaLuckPotion` |
| **10** | `Story_LegendaryCatch` | `30` | Harbor Legend | Catch a Legendary or Mythic trophy fish | `OldAnglerSal` | `$400,000`, `5,000 XP`, `+15 Pearls`, `1× MegaLuckPotion` |
| **11** | `Story_MasterFleet` | `34` | Fleet Admiral | Own the `SolarYacht` or `RoyalSchooner` | `CaptainMaris` | `$900,000`, `8,000 XP`, `+20 Pearls` |
| **12** | `Story_WeatherHunter` | `14` | Storm & Night Angler | Catch 5 fish during Rain, Storm, Windy seas, or Night Tide | `OldAnglerSal` | `$25,000`, `1,200 XP`, `+5 Pearls`, `1× LuckPotion` |
| **13** | `Story_StorageChest` | `16` | Harbor Vault & Logistics | Build a Harbor Storage Chest (`Lv.1+`) on your plot | `HarbormasterBarnaby` | `$35,000`, `1,600 XP`, `+6 Pearls` |
| **14** | `Story_AncientVault` | `22` | Secrets Beneath the Volcano | Explore Aeolian Island's hidden tunnel & claim the Aeolian Grand Vault | `ExplorerSofia` | `$150,000`, `4,000 XP`, `+12 Pearls`, `2× MegaLuckPotion` |

> **Save-Compatibility Warning**: Never insert new chapters *before* existing indices in `StoryQuests` without writing a `DataService.reconcile` migration, because live player saves store numeric `storyQuestIndex`. Always append new chapters at the end (`#15+`)!

---

## 4. Island 2 — Messina Trading Co. (`CompanyQuests`, Co.1–6)

Parallel company questline (`QuestConfig.CompanyQuests`), unlocking at **Lv.12+**. Evaluated via `QuestConfig.getCompanyProgress(quest, data)`.

| Co. | ID | Min Lv | Title | Objective | Connected NPC | Rewards |
| :---: | :--- | :---: | :--- | :--- | :--- | :--- |
| **1** | `Company_Charter` | `12` | Messina Charter | Speak with Captain Maris at Harbor East Dock | `CaptainMaris` | `$2,500`, `320 XP`, `+2 Pearls` |
| **2** | `Company_ReportHQ` | `12` | Welcome to Messina Co. | Sail northeast to Capo Peloro & report to Director Lorenzo | `DirectorLorenzo` | `$5,000`, `520 XP`, `+3 Pearls` |
| **3** | `Company_TameStrait` | `14` | Taming the Strait | Speak with Keeper Elena & catch 5 Straits of Messina fish | `KeeperElena` | `$12,000`, `850 XP`, `+4 Pearls` |
| **4** | `Company_AeolianRelic` | `16` | Aeolian Expedition | Meet Explorer Sofia on Aeolian Island & claim 1 Aeolian Relic Chest or Grand Vault | `ExplorerSofia` | `$22,000`, `1,300 XP`, `+5 Pearls`, `1× LuckPotion` |
| **5** | `Company_BoilingRare` | `18` | Boiling Current Manifest | Catch 3 Rare or better fish in the Straits of Messina | `DirectorLorenzo` | `$42,000`, `2,000 XP`, `+6 Pearls` |
| **6** | `Company_Partner` | `22` | Messina Company Partner | Own a `Trawler` (or higher boat) & report to Director Lorenzo | `DirectorLorenzo` | `$95,000`, `3,600 XP`, `+10 Pearls`, `1× MegaLuckPotion`, **`MessinaTorch`** |

> **Permanent Perk (`Co.3+`)**: Once `companyQuestIndex >= 3`, `DirectorLorenzo`'s prompt becomes `"Export Desk"` and offers the `+10%` Messina Export Desk alongside quest dialogue.

---

## 5. Story NPC Directory & Strict Questline Gating

Defined in `src/shared/Config/Npcs.luau`. Both `NpcDialogueController` (client prompt/bubble visibility) and `QuestService` (`TalkToNpc` validation) enforce **Strict Questline Gating**:
- A Story NPC only enables `TalkNpcPrompt`, overhead ambient speech bubbles, and `!`/`★` markers when `npcId` matches the player's **currently active AND level-unlocked** `StoryQuests[storyQuestIndex]` or `CompanyQuests[companyQuestIndex]` (or `DirectorLorenzo` at `Co.3+` for the Export Desk).

| NPC ID | Display Name | Zone | Position `(X, Y, Z)` | Connected Chapters / Contracts |
| :--- | :--- | :--- | :--- | :--- |
| `HarbormasterBarnaby` | Harbormaster Barnaby | `Harbor` | `(36, 3.70, -14)` | Harbor Ch.1, Ch.3, Ch.8, Ch.13 |
| `CaptainMaris` | Captain Maris | `Harbor` | `(88, 3.85, -2)` | Harbor Ch.4, Ch.5, Ch.9, Ch.11; Messina Co.1 |
| `OldAnglerSal` | Old Angler Sal | `Harbor` | `(10, 3.70, 14)` | Harbor Ch.2, Ch.6, Ch.7, Ch.10, Ch.12 |
| `DirectorLorenzo` | Director Lorenzo | `Messina` | `(3825, 10.80, -4378)` | Messina Co.2, Co.5, Co.6 (+ Export Desk at `Co.3+`) |
| `KeeperElena` | Keeper Elena | `Messina` | `(3955, 6.30, -4188)` | Messina Co.3 |
| `ExplorerSofia` | Explorer Sofia | `Messina` | `(4530, 5.80, -5350)` | Harbor Ch.14; Messina Co.4 |
| `OldExplorerRemo` | Old Explorer Remo | `Harbor` (`WestSpawnPlaza`) | `(-414.2, 3.70, 9.2)` | *None — Retired explorer giving Messina NE hints* |

---

## 6. Daily Missions, Bounties & Hot Market Demand

- **Daily Harbor Missions (`QuestConfig.RepeatableMissions`)** — each repeatable **3×/day** (`MaxDailyRepeats = 3`), resetting at UTC `00:00`, with level-scaled cash (`baseMoney * (1 + (level - 1) * 0.18)`):
  1. `Catch10` (**Harbor Angler**): Catch 10 fish (`$120` base, `45 XP`)
  2. `Sell10` (**Market Mogul**): Sell 10 fish (`$180` base, `65 XP`, `+1 Pearl`)
  3. `CatchRare` (**Rare Hunter**): Catch 1 Rare+ fish (`$220` base, `80 XP`, `+1 Pearl`)
  4. `MessinaCatch5` (**Messina Manifest**): Catch 5 Messina fish (`$950` base, `220 XP`, `+2 Pearls`)
- **Daily Mastery Bonus (`DailyAllCompleteBonus`)**: Completing all `12/12` daily rounds grants `+$1,500` and `+2 Pearls`.
- **Bounty & Hot Market Demand**: Displayed on the `BOUNTIES` tab (active Rare+ catch bounty + `+50%` Hot Demand species at your Market Stall).

---

## 7. Future-Proofing Expansion Playbook

### A. Adding a New Chapter to an Existing Island
1. **Append** a new `StoryQuest` entry to the **end** of `StoryQuests` (or `CompanyQuests`) in [Quest.luau](../src/shared/Config/Quest.luau) with a unique `id`, sequential `chapter` number, `minLevel`, `npcId`, and rewards.
2. If progress is computed dynamically from `PlayerData` (e.g. owning a boat/upgrade), add the branch in `getStoryProgress` / `getCompanyProgress`. If event-driven (e.g. catching fish in a new zone), increment `storyQuestProgress[q.id]` in `QuestService`.
3. Add NPC dialogue flavor lines in [NpcDialogueController.luau](../src/client/Controllers/NpcDialogueController.luau) for that `npcId` + `q.id`.
4. Add unit assertions in [HarborTests.spec.luau](../tests/HarborTests.spec.luau).

### B. Adding a New Island Questline (Island #3+)
1. **Data Schema (`DataService.luau`)**: Add `<island>QuestIndex: number` (default `1`) and `<island>QuestProgress: { [string]: number }` (default `{}`) to `PlayerData`, `createDefaultData`, `reconcile`, and `syncClient`.
2. **Config (`Quest.luau`)**: Add `<Island>Quests: { StoryQuest }`, `<Island>ById`, `All<Island>CompleteIndex`, and `get<Island>Progress(quest, data)`.
3. **NPCs (`Npcs.luau`)**: Add new Island NPCs with `zone = "<Island>"`; update `isNpcActiveForPlayer` in `NpcDialogueController` & `QuestService`.
4. **Remotes & Server (`Net.luau` + `QuestService.luau`)**: Register `Claim<Island>Quest` and its server handler + progress hooks.
5. **UI (`HudController.luau`)**:
   - Add a 3rd selectable Island Card in the `MISSIONS & QUESTS` → `Questlines` overview + drill-down branch.
   - Add an entry to the HUD right-side rotating quest list (with its own colored tag pill, e.g., **`<ISLAND> QUEST`**) so players can rotate across all active islands seamlessly.
