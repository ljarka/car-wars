# T-007a — Prototype Car, Prefabs & Drivable Sandbox (First Phone Build)

- **Status:** in progress (Claude Code, 2026-11-30)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§2, §10), `game/sim/AGENTS.md`, `game/sim/chassis/AGENTS.md`, `game/input/AGENTS.md`, `game/ui/AGENTS.md`, `game/assets/AGENTS.md`
- **Touch ONLY:** `game/vehicles/prototype/`, `game/arenas/prefabs/` (`ramp.tscn`, `crate_pad.tscn`, `pillar.tscn`, `wall.tscn`), `game/arenas/sandbox/`, `game/sim/dummy_driver.gd`, `game/sim/audio_director.gd` (minimal), `game/tests/sim/test_sandbox.gd`, shared files
- **Subsystems:** scene assembly (`vehicles/prototype`, `arenas/`)

## Goal
The first build the owner can drive on the phone: prototype car + sandbox with a target car as the
main scene. Everything later is tuned and tested here.

## Requirements
1. `game/vehicles/prototype/prototype_car.tscn` (`veh:prototype`, ≤ 250 lines): Kenney car model,
   chassis parts, `HoodMount` / `RoofMount` / `CompactorBay` markers, P1/P2 material override slot;
   stats from `vehicles.prototype.*`.
2. Reusable prefabs in `game/arenas/prefabs/` (primitive meshes + primitive shapes, no inline hulls).
3. `game/arenas/sandbox/sandbox.tscn` + `sandbox.gd` (`arena:sandbox`, ≤ 250 lines, main scene):
   flat ground, walls, 2 ramps, pillars, a player car with chase cam + input + `DBG` overlay + a
   sandbox Pause button, and a **target car** driven by `DummyDriver` (`IDLE` / `CIRCLE`).
   **Public API for later tasks (net, weapons, bot):** `get_car(slot) -> ChassisPhysics`,
   `set_car_driver(slot, driver)` (local input / dummy / bot / net), `spawn_points`.
4. Tilt neutral captured on scene start and on Pause → "Re-center"; orientation locked while
   driving (`AndroidBridge.get_display_rotation()`), unlocked in Pause; Android back = Pause.
5. Minimal `audio_director.gd`: speed-modulated engine loop + boost whoosh (CC0 SFX from T-002),
   `AudioServer.playback_speed_scale` follows `Engine.time_scale`. Full mix comes in T-025.
6. Tests: sandbox loads, player car drives `10 s` without anomaly, dummy circles, driver swap works.
7. `./scripts/capture-scene.sh` of the sandbox + car; inspect the PNGs (car sits on its wheels,
   materials visible, lighting readable).

## Done when
- `./scripts/verify.sh` green; debug APK drives on the phone. Report **ready to tag
  `v0.1.0-alpha.1`** (owner tags). **Owner step:** tilt feels right in both landscape
  orientations (`waiting for owner` allowed; not a gate for T-007b).
