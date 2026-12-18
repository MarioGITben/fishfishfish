# Reusable UI Component Architecture (Wood-and-Brass Pixel Chrome)

> **Purpose**: Single-source-of-truth design system and component registry for *Run a Fishing Harbor* (`--!strict`). Any human developer or AI agent adding or editing UI **must** use the shared factories listed here instead of hand-rolling bespoke `Frame` / `UICorner` / `UIStroke` / `BillboardGui` boilerplate.

---

## 1. Visual Invariants & Design Tokens

1. **Theme**: **Wood-and-Brass Pixelated Chrome** (`Palette.HarborModal` in [Palette.luau](file:///c:/backendProperty/roblox_projects/vendor/src/shared/Config/Palette.luau)):
   - `FrameBg`: Deep Maritime Navy (`#162238`)
   - `WoodMid`: Warm Harbor Plank (`#784622`)
   - `BrassGold` / `BrassDark`: Antique Brass Rivets & Borders (`#E6B84C` / `#9E7428`)
   - `CardDark` / `CardBg` / `CardBorder`: Recessed slate cards & stat wells
   - `ActiveTabBorder`: Bright Cyan selection rim (`#46E0FF`)
2. **0px Sharp Stepped-Pixel Geometry**:
   - All `applyPixelChrome` / `WoodBrass` panels, popups, toasts, buttons, and world signboards use `LineJoinMode.Miter` and **0 `UICorner`**.
   - **Never** add `ESC` hint tags on crimson `×` close buttons.
3. **Canonical Rarity Colors** ([Rarity.luau](file:///c:/backendProperty/roblox_projects/vendor/src/shared/Config/Rarity.luau)):
   - **Epic = Red**, **Mythic = Violet**. Reserve Rainbow strictly for the `Rainbow` mutation and `PrismaticIndexRod`.
4. **ScreenGui Layering Stack (`DeviceSafeInsets`)**:
   - `10` `HarborHudGui` (HUD pills, quest tracker, goal ribbon, XP bar)
   - `11` `HarborMaritimeHudGui` (top-center Compass Ribbon & Wind/Current HUD)
   - `15` `HarborPromptsGui` & `HarborRadiusUpgradeGui`
   - `25` `HarborMenusGui` (All `UIState.openMenu` modals — strictly 1 open at a time)
   - `28` `HarborNpcDialogueGui`
   - `31` `HarborUiArrowGui`
   - `33` `HarborLevelUpGui`
   - `34` `HarborRewardClaimGui`
   - `35` `HarborOfflineGui` (Offline Earnings summary; sets `_OfflineModalOpen` attribute to defer auto-popups)
   - `36` `HarborRareSaleGuardGui`
   - `38` `HarborToastGui` (Center & Side immediate non-queuing toasts — floats cleanly above open modals!)
   - `100` `HarborLoadingScreenGui` (`IgnoreGuiInset = true`)

---

## 2. Component Decision Matrix ("Need X? Call Y!")

| UI Need | Canonical Shared Factory | File |
|---|---|---|
| **Full Tabbed Modal** (`Bag`, `Shop`, `Index`, `Quests`, `CatchFilter`, `Settings`, `Daily`, `AutoRods`, `Chest`, `Leaderboard`, `Teleport`, `Shipwright`, `MazePuzzle`) | `SidePanel.create({ theme = "WoodBrass", ... })` | [SidePanel.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/SidePanel.luau) |
| **Left Icon Tab Rail Button** | `ChunkyUI.createLeftNavTab(props)` (Quartermaster uses `AutoIdleGear`/`Boost2xCash`/`Boost2xExp`) | [ChunkyUI.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/ChunkyUI.luau) |
| **Celebration / Dialog / Alert Popup** (`CatchPopup`, `LevelUp`, `RewardClaim`, `Offline`, `Shark`, `RareSaleGuard`, `Confirm`) | `ChunkyUI.createWoodBrassPopup(props)` (supports `subtitleBadgeText`, `cautionTrim`) | [ChunkyUI.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/ChunkyUI.luau) |
| **Semantic Stepped-Pixel Button** (`"Primary"` / `"Gold"` / `"Secondary"` / `"Danger"` / `"Muted"`) | `ChunkyUI.createActionButton(props)` + `ChunkyUI.setActionButtonVariant(...)` | [ChunkyUI.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/ChunkyUI.luau) |
| **Stepped-Pixel Draggable Slider** (`SFX`, `Music`, `Steer Sensitivity`) | `ChunkyUI.createPixelSlider(props)` | [ChunkyUI.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/ChunkyUI.luau) |
| **Toast / Notification Banner** (gameplay feedback, errors, catches) | `ToastQueue.push(item)` (built with `ChunkyUI.createToastRibbon`) | [ToastQueue.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/ToastQueue.luau) |
| **Inspector Stat Tile** (2×2 or 2×3 grids) | `ChunkyUI.createInspectorStatTile(props)` | [ChunkyUI.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/ChunkyUI.luau) |
| **3D MagicaVoxel HUD Icon Embed** | `ChunkyUI.attachHudIcon3D(parent, iconId, ...)` | [ChunkyUI.luau](file:///c:/backendProperty/roblox_projects/vendor/src/client/UI/ChunkyUI.luau) |
| **Interactive 360° Model Turntable** | `ShopPreviewBuilder.buildWithPedestal` + `ChunkyUI.setViewportModel` + `ChunkyUI.bindViewportDragSpin` | [ShopPreviewBuilder.luau](file:///c:/backendProperty/roblox_projects/vendor/src/shared/Util/ShopPreviewBuilder.luau) |
| **Floating 3D World Signboard** (`AutoRod`, `Aquarium`, `Bucket`, `Chest`, `Cashout`, `Quartermaster`, `RodPedestal`, `TeleportPad`) | `PropKit.createWorldSignboard(props)` | [PropKit.luau](file:///c:/backendProperty/roblox_projects/vendor/src/shared/Util/PropModels/PropKit.luau) |

---

## 3. Quick Usage Patterns

### Popup / Dialog (`ChunkyUI.createWoodBrassPopup`)
```lua
local pop = ChunkyUI.createWoodBrassPopup({
	name = "MyRewardPopup",
	size = UDim2.fromOffset(420, 240),
	title = "REWARD CLAIMED",
	icon3D = "TitleCrown",
	badgeText = "DAILY",
	showClose = true,
	parent = container,
	zIndex = 34,
	onClose = hideFn,
})
-- Mount content inside pop.body, tint dynamically with pop.setAccentColor(col), animate with pop.popIn(fitScale)
-- Use ChunkyUI.addMiniBrassCorners(card) for inner showcase card brackets
```

### Semantic Action Button (`ChunkyUI.createActionButton`)
```lua
local btn, lbl = ChunkyUI.createActionButton({
	name = "ConfirmBtn",
	text = "PURCHASE • $200",
	variant = "Primary", -- "Primary" | "Gold" | "Secondary" | "Danger" | "Muted"
	size = UDim2.fromOffset(180, 40),
	parent = pop.body,
	zIndex = 36,
	onClick = onConfirm,
})
```

### Floating 3D World Signboard (`PropKit.createWorldSignboard`)
```lua
local sign = PropKit.createWorldSignboard({
	name = "StationSign",
	parent = anchorPart,
	size = UDim2.fromOffset(190, 46),
	studsOffset = Vector3.new(0, 4.0, 0),
	maxDistance = 32,
	text = "AUTO ROD #1\n$650",
	accentColor = Palette.Colors.HarborBrass,
})
-- Re-tint dynamically: sign.accentStroke.Color = newColor; sign.label.TextColor3 = newTextColor
```

---

## 4. Anti-Patterns (Never Do)

- **Never** create bespoke `BillboardGui` frames with `UICorner` — always call `PropKit.createWorldSignboard`.
- **Never** create new `ScreenGui` notification banners outside `ToastQueue.push` — it owns immediate zero-queue replacement and HUD-hidden checks.
- **Never** build a new tabbed modal without `SidePanel.create({ theme = "WoodBrass", ... })` and `UIState.openMenu`.
- **Never** add `ESC` badges on close buttons.
- **Never** put Rainbow gradients on `Epic` or `Mythic` rarity cards/badges.
- **Mobile HUD & Sailing Controls**: Use centered `3 × 3` Wood-and-Brass `MenuDock` (`MenuBtn` stepped-pixel trigger), stepped-pixel `Auto`/`Filter` pills (`0.08` transparency), single-chevron compact Quest pill with `3px` progress strip, and ergonomic inward/upward Sailing HUD (`HelmSteerContainer` / `RightDriveCluster` with `>= 26px` side margin and `>= 32px` bottom clearance above the XP bar).
- **Tab Onboarding & Wayfinder**: `SidePanel` automatically adds a `?` replay button when `OnboardingHints.ByMenuId[menuId]` exists (`TabOnboardingController` auto-shows once per tab for Lv.1–8 post-tutorial); use `QuestController.guideToWaypoint(id)` for 3D + HUD merchant/NPC directions.
- **First-Person Cursor Unlock (`Modal = true`)**: Because `CameraMinZoomDistance = 0.5` allows First-Person, every interactive modal/backdrop (`SidePanel` backdrop, `ChunkyUI.createWoodBrassPopup` when `modal ~= false`, `NpcDialogueController` `modalCard`, `TabOnboarding`, `RareSaleGuard`, `RewardClaimModal`, `OfflineBackdrop`, `MenuDockDismiss`) must keep a visible `GuiButton` with `Modal = true` so PC players can move their mouse to click `X` / controls; non-blocking celebration banners (`CatchPopup`, `LevelUpBanner`) pass `modal = false`.
- **BillboardGui Layering**: Always use `ZIndexBehavior = Enum.ZIndexBehavior.Sibling` on world `BillboardGui`s (`ShopStall.SignGui`, `DemandBillboard`, `SharkEdgeSign`) so background frames never occlude `TextLabel`s.
- **Single-Click UI SFX Debounce**: All tactile UI clicks across `ChunkyUI`, `EffectsController` (`UiClick`, `TabSwitch`, `ToggleOn/Off`, `SettingsOn/Off`), and `ChestController` share a `90ms` `SoundService` `_HarborLastUiClickAt` timestamp so tab panels and toggle buttons never fire double click SFX.
- **Auto-Popup Modal Coordination (`DailyRewardController`)**: Any automatic join/post-tutorial modal must gate on `State.isSynced()`, wait while `LoadingScreenController.isVisible()`, `LocalPlayer:GetAttribute("_OfflineModalOpen") == true`, `UIState.get().activeMenu ~= nil`, `menuDockOpen`, `isFishing`, `isInBoat`, or `isCutscene`, and fire at most once per session.
