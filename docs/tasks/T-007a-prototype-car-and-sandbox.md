# T-007a — Prototype Car, Prefabs & Drivable Sandbox (First Phone Build)

- **Status:** done (Claude Code, 2026-11-30); waiting for owner: tilt feel in both landscape orientations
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

## Hand-off notes (2026-11-30)
- **Ready to tag `v0.1.0-alpha.1`** (owner pushes the tag; release secrets are set).
- Driver contract: any object with `next_input(car, sim_delta) -> PlayerInput`; the sandbox calls
  it every physics tick and owns the per-slot `BoostMeter` (one-shot counters resync on a swap).
- New sim event kind `boost_activated` (`player_slot`); `HapticsDirector` plays `boost_kick` for
  the local slot, `AudioDirector` the whoosh. New tuning: `bot.dummy_circle_steer`,
  `bot.dummy_speed_scale` (CIRCLE uses `drive_scale`, else the radius grows with speed),
  `audio.engine_pitch_idle/max`, `audio.engine_volume_db`, `audio.boost_volume_db`,
  `controls.auto_center_settle_ms`.
- Auto tilt-neutral bug found on the emulator: the first sample was the emulator's portrait
  default and the fused gravity sensor swings slowly into landscape, so neutral landed at
  `+90°` / `+35°`. Now: |roll| <= max tilt **and** held within the deadzone for 500 ms real time.
- `check-boundaries.sh` rule 9 skips `game/arenas/prefabs/` (building blocks, not an arena).
- Engine loop looping is set in `spaceEngineLow_000.ogg.import` (a runtime `duplicate()` of the
  stream leaked on exit). Main scene is now the sandbox; `boot_placeholder` stays for captures.
- The P2 tint only shifts the kit's colour atlas (blue trims); real palettes come with T-007c.
- Emulator: `adb emu sensor set acceleration 9.81:0:0` = landscape upright (ROTATION_90);
  `9.218:3.355:0` = +20° (steer right).
