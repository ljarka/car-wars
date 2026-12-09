# T-027a — Vehicle pack format, runtime `.glb` loader & dynamic `VehicleRegistry`

- **Status:** done (Claude Code, 2026-12-09)
- **Read first (context budget):** [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md), `game/vehicles/AGENTS.md`, `game/core/AGENTS.md` (`TuningConfig`), `game/sim/chassis/AGENTS.md`, `game/sim/specials/AGENTS.md`
- **Touch ONLY:** `game/vehicles/` (new `pack/` folder, `vehicle_registry.gd`, `prototype/prototype_visual.gd`, `prototype/damage_rig.gd`), `game/core/tuning_config.gd` + `tuning_pack_overlay.gd`, `game/sim/audio_catalog.gd` (pack engine = base car's) (+ shared files: tuning JSONs, `tuning_schema.gd` category list, `strings.csv`, `game/tests/`)

## Goal
Load a vehicle pack from `user://vehicle_packs/<id>/` at runtime and drive it like any roster car:
its own model and physics values, everything else from its `base` car. No UI or download yet
(T-027b installs packs from the server into the same folder).

## Requirements
1. **Format v1** (`pack/pack_manifest.gd`, `PackManifest`): `format`, `id`, `name`, `version`,
   `base` (roster id), `chassis` (only `"car"`), `special` + `charges`, `model`, `model_forward`
   (`-z` / `+z`), `physics` (the 13 `vehicles.<id>.*` fields). `parse(text) -> problems`.
2. **Physics overlay:** `TuningConfig.register_pack_vehicle(id, physics) -> PackedStringArray`;
   each field coerced against `vehicles.prototype.<field>`; `get_*("vehicles.pack.<id>.<f>")`
   returns it; excluded from `sim_*_hash`; `pack_hash(id)` over the canonical values.
3. **Registry:** `VehicleRegistry.register_pack(manifest)` / `unregister_pack(id)` /
   `pack_ids()`; `ids()` stays roster-only; `has`, `ref_id` (`veh:pack.<id>`), `tuning_prefix`,
   `special_id`, `special_charges`, `name_key` (raw pack name) and `instantiate` work for packs.
   A Special that needs base-car nodes is rejected unless `special == base`'s Special.
4. **Loader** (`pack/pack_loader.gd`): scans `user://vehicle_packs/`, validates, registers; model via
   `GLTFDocument.append_from_file` + `generate_scene`; rejects over the `local` limits
   (`packs.max_glb_mb`, `packs.max_triangles`, `packs.max_texture_px`; new `packs` category).
5. **Visual** (`pack/pack_visual_fit.gd`): replaces the base car's model; scales to
   `2 * half_length_m`, turns to the car's forward axis, rests the wheels on the ground; base
   car mount markers, `DamageAnchor`, `CompactorBay` scaled to the pack dimensions.
6. **Fallbacks (ADR 0023 item 5)** in `prototype_visual.gd` / `damage_rig.gd`: no wheel nodes →
   no spin/steer; no `dmg_*` → paint wear + sag; no `builtin_mg` → the base car's MG on `RightMount`.
7. **Tests:** unit (manifest parse, overlay clamp + hashes unchanged, registry); sim test drives
   a fixture pack (prototype `.glb` copied to `user://` by the test) with heavier `mass_kg`.

## Done when
- Size caps: `prototype_visual.gd` is at 290 lines — put the fallbacks in `pack/` helpers or split first.
- `./scripts/verify.sh` green; capture of a fixture pack car on its wheels in the sandbox with
  correct mounts; roster cars and `sim_schema_hash` unchanged.
