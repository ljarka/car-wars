# 0002 — Arcade `RigidBody3D` + 4-Raycast Suspension Physics & Engine-Level Physics Rules

- Status: Accepted (revised 2026-11-29 after pre-T-001 audit: time-scale, raycast, layer, ram rules;
  pass 4: time-scale behavior corrected from engine source, control modes, barrel triggers)
- Date: 2026-11-29

## Context

*Vigilante 8* has weighty suspension pitch/roll and satisfying car-to-car ramming, while *Mario Kart*
has responsive turning and never leaves the player stuck upside-down. Godot's `VehicleBody3D`
simulates tire slip curves that easily spin out or flip cars during explosions and heavy ramming.
The game also relies on *Burnout*-style slow motion via `Engine.time_scale`, which interacts with
physics in non-obvious ways.

## Decision

1. Vehicles in `game/sim/` are `RigidBody3D` (Jolt, `60` physics ticks/s) with **4 corner suspension
   rays** + arcade lateral grip, forward/reverse thrust, boost, and **auto-righting** (tilt `> 75°`
   for `> 0.8 s`). Low custom center of mass (`center_of_mass_mode = CUSTOM`) to resist flips.
2. **Suspension rays are queried inside `_integrate_forces(state)` only** via
   `state.get_space_state().intersect_ray(...)`. `RayCast3D` nodes may exist only for
   editor/debug visualization and are never the gameplay data source (avoids one-step cache jitter).
3. **Time-scale rules (`Engine.time_scale`, slow-mo):**
   - Engine behavior (read from Godot `main/main.cpp`: `physics_process(physics_step * time_scale)`
     and `PhysicsServer3D::step(physics_step * time_scale)`; asserted by a T-001 spike test): the
     engine keeps running **`60` physics ticks per real second**, and each tick's
     **`delta` / `state.step` = `time_scale / 60`** (e.g. `0.00367 s` at `0.22x`). Tick *count* is
     therefore identical on Host and Guest during slow-mo; only the integration step shrinks.
     Under `--fixed-fps 60` every frame runs exactly one physics tick.
   - Because the integration step changes with `time_scale`, trajectories at `1.0x` and `0.25x` are
     equal only within an explicit tolerance (never bit-identical).
   - Continuous effects (thrust, springs, damping, grip, auto-righting torque) use `apply_force` /
     `apply_torque`, or `impulse * state.step`. **Never** apply a fixed per-tick impulse.
   - One-shot impulses (boost kick, explosion, eject) are applied once per event, not per tick.
   - Simulation time is accumulated from `_physics_process(delta)` (`SimClock`), never derived from
     wall-clock `Time.get_ticks_msec()`.
   - `Engine.time_scale` is never set to `0` (simulation freeze = `get_tree().paused`).
4. **Collision layers** (named in `project.godot` by T-001, never renumbered):

   | Layer | Name | Contents |
   |---|---|---|
   | 1 | `world` | Terrain, walls, ramps, pillars (static) |
   | 2 | `vehicles` | Car chassis bodies |
   | 3 | `props` | Hit volumes of explosive barrels and breakable guardrails for projectile / hitscan / AoE queries (static until destroyed). **Vehicles never collide with this layer** |
   | 4 | `pickups` | Crate / repair / boost `Area3D`s (monitor only) |
   | 5 | `projectiles` | Projectile query shapes |
   | 6 | `debris` | Cosmetic debris (wheels, scrap) — collides with `world` only |
   | 7 | `hazards` | Fall-off zones, mortar impact areas |
   | 8 | `barriers` | Solid colliders of **intact** guardrails (vehicles collide; removed on break) |

   Suspension rays mask **`world` only**. Vehicle bodies mask `world`, `vehicles`, `barriers`.
   Debris never touches vehicles, so local cosmetic physics can never diverge gameplay between Host
   and Guest.
   - **Barrels are triggers for vehicles, not obstacles:** a barrel has an `Area3D` (mask
     `vehicles`) resolved only by the authority; any vehicle overlap detonates it. A car is never
     stopped by a static barrel before the explosion, and a Guest's predicted car never "hits a
     wall" on a barrel the Host already destroyed.
   - **Guardrails** break *before* contact: an authority-side `Area3D` slightly larger than the rail
     breaks it when a vehicle enters with closing speed `≥ weapons.guardrail_break_speed_mps`
     (or by weapon damage); slower cars collide with the `barriers` collider.
5. **Ram damage** uses closing speed computed from each car's velocity **cached at the start of the
   tick** (before the solver resolves the contact), not velocities read in `body_entered`.
6. Fast projectiles are swept queries (ray/shape cast from previous to current position each tick),
   not `RigidBody3D`s. Auto-Cannon is hitscan.
7. **Rendering smoothness:** `physics/common/physics_interpolation = true`. Teleports (respawn, hard
   network snap, compactor grab/eject) call `reset_physics_interpolation()`.
8. Pure state machines, math, weapon stats, aim-assist and codecs live in `game/core/` (`RefCounted`).
   All numbers come from `TuningConfig` JSON (ADR 0009) — not from `.tres` files.
9. **Control modes (built in T-004b, required by netcode — ADR 0012):** `chassis_physics.gd` exposes
   `control_mode`: `AUTHORITATIVE` (Solo/Host: input → forces), `PREDICTED` (Guest's own car: same
   forces + queued corrections), `PUPPET` (remote car on Guest / grabbed victim: frozen kinematic,
   transform set from outside). API: `set_input(PlayerInput)`, `capture_state() -> CarState`
   (position, rotation, linear + angular velocity), `queue_correction(CarState, blend: float)`.
   **All external state writes are applied inside `_integrate_forces` through `state`** — no code
   outside the chassis ever assigns `global_transform` / velocities of a non-frozen car.

## Consequences

- Cars lean into turns, bounce off ramps, and slam opponents with real momentum, yet behave
  identically in slow-mo (only slower) and render smoothly on 90/120 Hz screens.
- `chassis_physics` is split from the start: `suspension.gd`, `drive_model.gd`, `ram_detector.gd`,
  `auto_righting.gd` (each ≤ 300 lines) composed by `chassis_physics.gd`.

## How to verify it still holds

- `game/tests/sim/` asserts acceleration, braking, reverse, boost, ramp launch, ram damage,
  auto-righting, and **equal trajectories within an explicit tolerance at `time_scale` 1.0 vs 0.25
  when compared in simulation time** (flat drive and a ramp jump).
- `game/tests/sim/test_engine_time_scale.gd` (T-001) asserts the behavior above: at
  `time_scale = 0.25` under `--fixed-fps 60`, `60` frames run `60` physics ticks with
  `state.step == 0.25 / 60`.
- `game/tests/sim/test_slow_mo_and_damage.gd` (T-012) asserts pause/resume and disconnect/reconnect
  slow-mo restore paths always return to `Engine.time_scale = 1.0`.
