# Game Optimization Architecture & Performance Guidelines

> **How to Use This Doc**: Attach `@documents-plan/OPTIMIZATION_ARCHITECTURE.md` whenever you ask an AI to build a **new Island, Event, Boat, Rod, Weather State, NPC System, or Visual Effect** in *Run a Fishing Harbor*, so every future update preserves smooth FPS across mobile & desktop without sacrificing High-Graphics visual quality.

---

## 1. 3-Tier Graphic Settings System (`PerfTier`)

All client-side visual fidelity and throttling is unified around a single replicated player attribute set by [HudController.luau](../src/client/Controllers/HudController.luau) and persisted in [DataService.luau](../src/server/Services/DataService.luau):

| Saved `perfMode` | `PerfTier` | UI Label | Description | Target Hardware |
| :--- | :---: | :--- | :--- | :--- |
| `"High"` | `0` | `🎨 GRAPHIC SETTINGS: HIGH` | Full Fog, Distance Blur, Mood Lighting & Shadows | Desktop / High-End Mobile |
| `"Medium"` | `1` | `🎨 GRAPHIC SETTINGS: PERFORMANCE` | Balanced Clouds, Weather Fog & Smooth FPS | Mid-Range Mobile / Laptops |
| `"Max"` | `2` | `🎨 GRAPHIC SETTINGS: LOW` | Max FPS + Essential Weather & Light Fog | Low-End Mobile / Older Devices |

### What Each `PerfTier` Controls (Current Live Matrix)

| System | `Tier 0` (**High**) | `Tier 1` (**Performance**) | `Tier 2` (**Low**) | Owner Module |
| :--- | :--- | :--- | :--- | :--- |
| `Lighting.GlobalShadows` | `true` | `true` | `false` | `DioramaMotionController` |
| `Lighting.SunRaysEffect` | `true` | `false` | `false` | `DioramaMotionController` |
| `Lighting.BloomEffect` | `true` | `true` | `false` | `DioramaMotionController` |
| `Terrain.Clouds` | `true` | `true` | `false` | `DioramaMotionController` |
| `Lighting.Atmosphere` Fog | `100%` Density/Haze | `90%` Density/Haze | `75%` Density/Haze | `DioramaMotionController` |
| `HarborWeatherDOF` (Distance Blur) | `true` (`NearIntensity = 0`) | `false` | `false` | `DioramaMotionController` |
| `HarborWeatherCC` (Mood Tint) | `true` | `false` | `false` | `DioramaMotionController` |
| Sky/Lighting Update Interval | `0.10s` (10 Hz) | `0.20s` (5 Hz) | `0.50s` (2 Hz) | `DioramaMotionController` |
| Weather Particles (`Rain`/`Wind`/`Splash`) | Full (`110–210` rain) | `50%` (`55–105` rain) | Light (`25–45` rain, `5–6` wind) | `WeatherAndAudioController` |
| Terrain Water Waves & Reflectance | `100%` | `65%` waves / `70%` refl | `25%` waves / `30%` refl | `WeatherAndAudioController` |
| Water Texture Scroll & Distance | Every frame (`480` st) | Every 2nd (`300` st) | Every 4th (`180` st) | `DioramaMotionController` |
| Harbor Diorama Anim & Lights | `220` st / `175` st lights | `140` st / `110` st lights | `95` st / `60` st lights | `DioramaMotionController` |
| Boat Motion & Wake LOD (`near`/`far`) | `140` / `280` st (`100%` FX) | `95` / `180` st (`50%` FX) | `65` / `120` st (`25%` FX) | `BoatMotionController` |
| Shark & Offshore VFX Cull Radius | `340` st | `240` st | `160` st | `BoatAndSharkController` |
| Catch / Burst VFX Max Distance | `110` st | `65` st | `35` st | `EffectsController` |
| Aquarium Glass Material & Swimmers | `Glass` / `99` neighbors | `Glass` / `6` neighbors | `SmoothPlastic` / `3` neighbors | `PlotController` |

### Golden Rules for Graphic Settings
1. **Never break gameplay or weather readability on `Performance` or `Low`**: Every weather state (`Clear`, `Windy`, `Rain`, `Storm`) must stay visually clear on all 3 tiers (light fog + reduced particles on `Low`, clouds + fog + particles on `Performance`, full cinematic post-FX on `High`).
2. **Optimistic instant switching**: `HudController` updates `LocalPlayer` attributes immediately on click before `UpdateSettings` hits the server so graphic changes apply with zero latency.
3. **Never write `Lighting.Atmosphere` directly from side controllers**: Coordinate via `Lighting` attributes:
   - `_CameraUnderwater` (`boolean` — set by `BoatAndSharkController`)
   - `_PlayerSheltered` (`boolean` — set by `WeatherAndAudioController` upward shelter raycast)
   - `_FirstPersonView` (`boolean` — set by `DioramaMotionController` when camera distance `< 1.25` studs)
   - `_WeatherLightningFlash` (`number` — set by `WeatherAndAudioController`)

---

## 2. Streaming, Camera & Fog Strategy

- **`Workspace.StreamingEnabled = true`** is required for our `15,000 × 15,000` ocean and multi-island world (`Harbor`, `CoralBayIsland`, `MythicZoneIsland`, `MessinaStraitsZone`).
- **Camera Zoom Bounds** ([DioramaMotionController.luau](../src/client/Controllers/DioramaMotionController.luau)):
  - **`CameraMinZoomDistance = 0.5`** — **Always allow First-Person View**! When zoomed into First-Person (`< 1.25` studs), `DioramaMotionController` automatically hides the player's own `HarborPlayerTitle` billboard, `TitleAuraWisps`, `TitleSparkles`, and `TitleShimmerRibbon` beams so nothing clips into the camera lens.
  - **`CameraMaxZoomDistance`** is smoothly capped (`46` on foot, `62` on Lv.1–4 boats, `86` on Lv.5 `RoyalSchooner`) so players on High Graphics cannot zoom 200–400 studs into the sky and expose raw unloaded streaming borders.
- **Altitude-Aware Horizon Fog**: `DioramaMotionController` scales `Atmosphere.Density` (`+0.07`) and `Atmosphere.Haze` (`+1.1`) gently with camera elevation (`altFrac = clamp((camY - 22) / 90, 0, 1)`), keeping distant unloaded islands naturally veiled in coastal mist even from mountain peaks while keeping foreground & fishing crisp (`HarborWeatherDOF.NearIntensity = 0`).
- **Streaming-Safe Client Controllers**: Never assume child parts/constraints exist forever on replicated models (especially `PlayerBoats`). Always re-verify `.Parent ~= nil` on critical refs (`DriverSeat`, `BoatLinVel`, `BoatAlignOri`, `HullMotionJoint`) before skipping ref refreshes!

---

## 3. Concrete Numeric Budgets & Anti-Patterns

### Asset & Runtime Budgets
| Category | Hard Budget | Rules |
| :--- | :--- | :--- |
| **Fishing Rod** | `< 60` parts | `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true` |
| **MagicaVoxel Fish** | `25 – 450` parts | Compiled via `VoxelFishEngine` greedy meshing; matte `SmoothPlastic` (`0` studs) |
| **Market Stall (Single-Story)** | `< 480` parts | Cached via `templateCache:Clone()`; `CastShadow = false` on small trims |
| **Market Stall (Walkable 2–3F)** | `< 650` parts | Simplified invisible floor/stair colliders; decorative voxels `CanCollide = false` |
| **Player Boat** | `< 550` parts | Cached template (`< 2ms` spawn); all visuals `Massless = true`, `CanCollide = false`, welded to `BoatVisualRoot` |
| **Island / Town Zone** | Batch-parented (`≤ 1,000` parts/yield) | Use `task.wait()` between region chunks during server boot; `CanQuery = false` & `CanTouch = false` on decorative rocks/foliage |
| **Lights (`PointLight`/`SpotLight`)** | `≤ 4–6` active per hero structure | Keep `Range ≤ 60`, `Shadows = false` on decorative lights; distance-culled via `NightLanternLight` |
| **Ambient Particle Emitters** | `Rate ≤ 20` per emitter | Always scale by `PerfTier` (`1.0 / 0.5 / 0.25 or 0`) and distance-cull in `DioramaMotionController` / `EffectsController` |
| **3D World Audio** | `RollOffMode = Linear`, `RollOffMaxDistance = 65–90` | Route ALL SFX through `SoundService.HarborSfxGroup` and music through `HarborMusicGroup` |

### Red-Flag Anti-Patterns (Never Ship These!)
| Anti-Pattern | Why It Hurts FPS / Quality | Required Pattern |
| :--- | :--- | :--- |
| Server-side `Model:PivotTo()` inside `Heartbeat` for idle bobbing / waves / clouds / fish | Floods network replication (`Send/Recv KB/s` spike) & causes client jitter | Drive visual motion strictly client-side via `Motor6D` (`HullMotionJoint`, `TailPivot`) or client-owned `DioramaMotionController` |
| Leaving `CanTouch = true` & `CanQuery = true` on thousands of decorative voxel parts | Bloats Roblox broadphase spatial hash and slows every fishing/boat raycast | Set `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false` on all non-interactive decor |
| Parenting a 5,000-part generated model in one unyielding frame | Freezes Studio & server startup; triggers MCP/client timeouts | Build chunked containers outside `workspace` and yield (`task.wait()`) per region |
| Running heavy `RenderStepped` loops without `PerfTier` step dividers or frustum checks | Drains mobile battery and drops FPS below 30 on busy 8-player servers | Throttle with `stepDiv`, `nearDist`/`farDist`, and `cam:WorldToViewportPoint()` frustum checks |
| Double-updating `HumanoidRootPart.CFrame` in both `RenderStepped` and `Heartbeat` | Fights `Humanoid.AutoRotate` and causes character moonwalking/flicker | Run character deck carry **once** per physics step in `Heartbeat` |
| Cloning or creating `Instance.new()` inside `RenderStepped` every frame | Triggers Luau GC stutter spikes | Pre-allocate pools/reusable `RaycastParams` outside loops |
| Leaving connections / sounds / temp models uncleaned on `PlayerRemoving` / `CharacterAdded` | Causes server & client memory leaks over multi-hour sessions | Always disconnect/destroy on `PlayerRemoving`, `CharacterAdded`, and `Destroying` |

---

## 4. Play Solo Performance Audit Snippet

Run this snippet in Roblox Studio **Play Solo (Client)** via Command Bar or MCP `execute_luau` after any major content update to verify scene budgets:

```lua
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local lp = Players.LocalPlayer

local totalParts, shadowParts, queryParts, touchParts = 0, 0, 0, 0
local totalLights, shadowLights, totalEmitters, activeEmitters = 0, 0, 0, 0
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		totalParts += 1
		if d.CastShadow then shadowParts += 1 end
		if d.CanQuery then queryParts += 1 end
		if d.CanTouch then touchParts += 1 end
	elseif d:IsA("Light") then
		totalLights += 1
		if d.Shadows then shadowLights += 1 end
	elseif d:IsA("ParticleEmitter") then
		totalEmitters += 1
		if d.Enabled and d.Rate > 0 then activeEmitters += 1 end
	end
end

print(string.format(
	"[PERF AUDIT] Parts=%d (Shadow=%d Query=%d Touch=%d) | Lights=%d (Shadows=%d) | Emitters=%d (Active=%d) | Tier=%s | Zoom=[%.1f..%.1f]",
	totalParts, shadowParts, queryParts, touchParts,
	totalLights, shadowLights, totalEmitters, activeEmitters,
	tostring(lp:GetAttribute("PerfTier")),
	lp.CameraMinZoomDistance, lp.CameraMaxZoomDistance
))
```

---

## 5. Pre-Ship Optimization Checklist (Future Updates)

Before shipping any new island, boat, rod, stall, NPC, or VFX feature:
- [ ] **Graphic Tiers**: Tested on **High (`0`)**, **Performance (`1`)**, and **Low (`2`)** — weather, lighting, and core gameplay remain readable on all 3.
- [ ] **First-Person & Max Zoom**: Tested zooming all the way into First-Person (`0.5`) and out to max cap (`46`/`62`/`86`) — no local VFX/titles clipping into eyes, no unloaded island edges snapping harshly.
- [ ] **Part & Light Flags**: Decorative parts have `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false`; strict **Zero Z-Fighting Tolerance** (`≥ 0.06` stud separation on all terrain slabs, mountain ridges, and attached building party walls).
- [ ] **Ocean Waves & Messina Budgets**: `OceanWaveCrests` pool scales `36 / 20 / 10` (`High / Performance / Low`) and parks when inside Main Harbor; `MessinaLakeAmbience`/`MessinaVolcanoAmbience` cull at `260` studs and disable on `Low`; Messina's ~28 autonomous R6 NPCs cull completely outside `MessinaStraitsZone`; `NightLantern` / `NightLanternLight` stay strictly off (`Enabled = false`, `SmoothPlastic`) during sunny daylight and ignite at soft glare-free `NightBrightness` (`0.62–0.85`, indoor `Range ≤ 14–18`, ~20% unlit window variation) at Night Tide.
- [ ] **Template Caching**: Repeated runtime spawns (boats, stalls, fish, NPCs) clone cached templates rather than rebuilding from scratch.
- [ ] **Audio Groups & Roll-Off**: All new `Sound`s use `HarborSfxGroup` or `HarborMusicGroup`, verified free `rbxassetid://`, and linear distance roll-off.
- [ ] **Zero Leaks & Zero Console Errors**: Checked `get_console_output` across Client & Server after spawn, respawn, and zone travel.
