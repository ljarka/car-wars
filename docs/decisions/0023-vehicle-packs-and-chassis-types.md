# 0023 — Vehicle packs (data-only) & built-in chassis types

- Status: Proposed (owner request, 2026-12-09; accept before T-027a starts)
- Date: 2026-12-09

## Context

The owner wants players to add vehicles downloaded from a server (an online library), possibly
with different physics. Importing a model file on the phone is out of scope (owner, 2026-12-09).
Today every car is a folder under `game/vehicles/` plus a `const` entry in `VehicleRegistry`; its physics are 13 `sim` tuning keys
`vehicles.<id>.*` in the static schema (ADR 0009), and the visual relies on named `.glb` nodes
(wheels, `body` with `dmg_1..4`, `detach_1..3`, `builtin_mg`) and hand-placed mount markers.
The chassis (ADR 0002) is one algorithm: 4 suspension rays + a car drive model.

## Decision

1. **Packs come only from the owner's curated server** (no on-device file import).
   **A vehicle pack is data only:** `manifest.json` (format, id, name, version, `base` roster
   car, `chassis` type, Special, physics values) + `model.glb` (+ optional `thumb.png`). Packs
   never ship code: no `.gd`, no `.pck`, no resource packs. A `.glb` loaded with
   `GLTFDocument` at runtime is data.
2. **Pack ids are namespaced** `pack.<id>` (ref `veh:pack.<id>`) and live in
   `user://vehicle_packs/<id>/`; roster ids never change.
3. **Pack physics are not tuning keys.** They are a runtime overlay in `TuningConfig` validated
   against the template entries `vehicles.prototype.<field>` (same min / max / step), excluded
   from `sim_schema_hash` / `sim_defaults_hash`, and covered by a separate `pack_hash`.
4. **Everything else comes from the `base` car:** scene, mount markers (scaled to the pack's
   dimensions), engine audio, Special presentation. A Special that needs car-specific nodes
   (e.g. `CrusherJaws`) is only valid with that base car.
5. **Missing model conventions degrade, never fail:** no wheels found → no wheel spin; no
   `dmg_*` morphs → paint wear + sag only; no `builtin_mg` → the base car's MG is attached.
6. **2P:** the pack's physics and Special travel in the lobby (small, reliable); the model does
   not go over the 2P link. A peer without the same pack (`id` + `sha256`) downloads it from
   the library in the background; until then, or offline, it shows the base car's visual with
   the pack's dimensions. The simulation is identical on both sides either way.
7. **Chassis types are built-in code** selected by name (`car` today). A new type (hover, tank,
   motorbike, 6x6) is a game update with its own task, tests (time-scale invariance, loopback)
   and, if needed, new snapshot fields. Packs may only pick an existing type. This amends
   ADR 0002 (the 4-ray car stays the `car` type).
8. **Limits are `local` tuning keys** (file size, triangles, texture size); the online library
   is a curated static catalog with `sha256` per pack, verified before install.

## Consequences

- Players get new looks and handling without any untrusted code on the device; every car is
  reviewed by the owner before it reaches the catalog.
- Packs cannot add new mechanics; those need a release (Specials and chassis types).
- `VehicleRegistry` becomes partly dynamic; roster entries stay `const`.
