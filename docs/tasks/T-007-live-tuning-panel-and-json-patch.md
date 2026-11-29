# T-007 — Prototype Car, Sandbox Arena & Live **`TUNE` Panel** (`COPY DIFF JSON`, `PASTE JSON`)

- **Status:** queued (after T-006) — **completes `v0.1.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [docs/tuning-panel.md](../tuning-panel.md), [ADR 0009](../decisions/0009-live-tuning-panel-and-json-patch.md), `game/config/AGENTS.md`, `game/sim/AGENTS.md`, `game/input/AGENTS.md`, `game/ui/AGENTS.md`, `game/assets/AGENTS.md`
- **Touch ONLY:** `game/vehicles/prototype/`, `game/arenas/prefabs/` (`ramp.tscn`, `crate_pad.tscn`, `pillar.tscn`, `wall.tscn`), `game/arenas/sandbox/`, `game/sim/dummy_driver.gd`, `game/ui/tuning_panel.gd`, `game/ui/tuning_panel.tscn`, `game/ui/tuning_row.tscn`, `game/tests/sim/test_sandbox.gd`, `game/tests/unit/test_tuning_panel.gd`, shared files
- **Subsystems:** scene assembly (`vehicles/prototype`, `arenas/`) + `ui/`

## Goal
Make `v0.1.0` drivable and tunable on the phone: a prototype car scene, a sandbox arena with a
target car as the main scene, and the schema-driven **`TUNE` drawer (`ui:tuning_panel`)**.

## Requirements
1. `game/vehicles/prototype/prototype_car.tscn` (`veh:prototype`, ≤ 250 lines): Kenney car model,
   chassis parts, `HoodMount` / `RoofMount` / `CompactorBay` markers, P1/P2 material override slot.
   Used by later tasks until the real roster exists.
2. Reusable prefabs in `game/arenas/prefabs/` (primitive meshes + primitive shapes, no inline hulls).
3. `game/arenas/sandbox/sandbox.tscn` (`arena:sandbox`, ≤ 250 lines, main scene): flat ground, walls,
   2 ramps, pillars, a player car with chase cam + input + `DBG` overlay + a sandbox Pause button,
   and a **target car** driven by `DummyDriver` (`IDLE` / `CIRCLE`). Orientation locked while
   driving, unlocked in Pause.
4. `tuning_panel.tscn` + `.gd` (from `DBG` `TUNE` pill, `F4`, sandbox Pause):
   - Tabs generated from schema categories; rows from `tuning_row.tscn` (slider/toggle, `-`/`+`,
     value, amber `*`, `↺`); `sim` categories read-only when `Authority` reports a 2P session.
   - `COPY DIFF JSON`, `PASTE JSON` (all-or-nothing, lists rejected keys), `RESET TAB`, `RESET ALL`.
   - Sandbox bar per docs/tuning-panel.md §2: reads registered callbacks from
     `Tuning.register_sandbox_action(id, callable)` so later tasks enable `CYCLE WEAPON`,
     `REFILL SPECIAL`, and `TOGGLE BOT AI` without editing `tuning_panel.gd`; T-007 registers
     `REFILL BOOST` and `DUMMY: IDLE / CIRCLE` (unregistered buttons stay disabled).
5. Tests: sim (sandbox loads, player car drives `10 s` without anomaly, dummy circles); unit/scene
   (row count matches schema, edit → diff contains exactly the key, paste rejects bad patches,
   `RESET ALL` clears).

## Done when
- `./scripts/verify.sh` green; APK on the phone: drive, tune, copy diff, `COPY FOR AI`.
  Tag **`v0.1.0`** (owner). **Owner step:** confirm tilt direction in both landscape orientations
  via the `DBG` readout → commit `sensor_screen_aligned` (`waiting for owner` allowed).
