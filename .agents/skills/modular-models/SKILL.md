---
name: modular-models
description: >-
  Use this skill whenever creating a new 3D model (Fishing Rod, Boat, Market Stall,
  Fish, Harbor Prop, or 3D HUD Icon) or migrating a legacy model builder into
  per-model folders in Run a Fishing Harbor.
---

# Modular Per-Model Authoring Runbook

Follow `documents-plan/MODULAR_MODELS_ARCHITECTURE.md` and `documents-plan/OPTIMIZATION_ARCHITECTURE.md` whenever authoring a new 3D model.

## 1. Place Every New Model in Its Dedicated Folder

| Asset Category | Per-Model Folder | Auto-Discovering Facade | Part Budget |
| :--- | :--- | :--- | :--- |
| Fish | `src/shared/Util/FishModels/<FishId>.luau` | `BrickFishBuilder.luau` | `25–450` parts |
| Fishing Rod | `src/shared/Util/RodModels/<RodId>.luau` | `RodModelBuilder.luau` | `< 60` parts |
| Boat | `src/shared/Util/BoatModels/<BoatId>.luau` | `BoatBuilder.luau` | `< 550` parts |
| Market Stall | `src/shared/Util/StallModels/Tier<NN>_<Name>.luau` | `MarketStallBuilder.luau` | `< 480` (1F) / `< 650`–`900` (2–3F) |
| Harbor Prop | `src/shared/Util/PropModels/<PropName>.luau` | `HarborPropBuilder.luau` | Budget-checked |
| 3D HUD Icon | `src/shared/Util/HudIconModels/<IconId>.luau` | `HudIconBuilder.luau` | `8–48` parts (cached once) |

## 2. Hybrid Auto-Discovery Hook (Facades)

Ensure the category facade checks its `<Category>Models` subfolder first, falling back to legacy builders so untouched legacy models continue working:

```lua
local CUSTOM_MODULES: { [string]: any } = {}
local modelsFolder = script.Parent:FindFirstChild("<Category>Models")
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
```

## 3. Mandatory Build Guardrails
1. **0-Stud Matte MagicaVoxel Style**: `SmoothPlastic` (`Neon` emissives / `Metal` hardware), all 6 surfaces `Enum.SurfaceType.Smooth`, zero black `Highlight` outlines.
2. **Zero Z-Fighting**: Inset overlapping trims/walls by `>= 0.04` studs.
3. **Physics & Perf Flags**: Set `CanCollide = false`, `CanTouch = false`, `CanQuery = false`, `CastShadow = false` on decorative/icon parts. Cache runtime templates via `:Clone()`.
4. **Category Contracts**:
   - **Rods**: Preserve `Handle` (`Massless = true`) + `Tip` with child `Attachment` named `RodTip`.
   - **Boats**: Bow faces `-Z`; `HullBase` (`PrimaryPart`) coupled to `BoatVisualRoot` via `Motor6D` `HullMotionJoint`; rigging thickness `>= 0.14` unscaled; `skipBowRail = true` on raised forecastles.
   - **Stalls**: Local to `MarketCounter.CFrame`, `FLOOR_Y = -1.55`, keep `DisplaySlot_1..12` clear.
   - **HUD Icons**: New/upgraded icons must use `IconVoxelKit.sprite` + `IconVoxelKit.finish` (exporting `build(): (Model, Vector3, number)`) with `Anchored = true`, `CanCollide = false`, `CastShadow = false`, `0` Studs, `8–48` parts.

## 4. Verification
1. Add/update unit assertions in `tests/HarborTests.spec.luau`.
2. Verify in fresh **Play Solo** (never rely on cached Edit `require()`) and check `get_console_output` for zero errors.
