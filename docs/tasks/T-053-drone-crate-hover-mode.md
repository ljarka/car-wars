# T-053 — Drone Crate: the car turns into a low-flying hover drone

- **Status:** done (Claude Code, 2026-12-12; waiting for owner: phone feel check)
- **Read first (context budget):** `game/sim/chassis/chassis_physics.gd`, `game/sim/chassis/drive_model.gd`,
  `game/sim/pickups/pickup_manager.gd`, `game/vehicles/prototype/prototype_visual.gd`,
  `tools/assets/crates/generate.py`, `tools/assets/warsaw_kit/make_layout.py` (`pads()`)
- **Touch ONLY:** `game/sim/chassis/`, `game/sim/pickups/`, `game/vehicles/prototype/`, `game/arenas/`,
  `game/sim/weapons/combat_rig.gd` (sandbox pad), `tools/assets/crates/`, `tools/assets/warsaw_kit/`,
  `game/assets/generated/crates/`, `game/config/`, `game/core/snapshot_state.gd` (append), `game/tests/`, docs

## Goal
Owner: "Skrzynka, która przemienia zachowanie samochodu w poduszkowiec albo nisko latający dron.
Koła obracają się tak, że są w poziomie i w środku pojawiają się śmigła. Samochód unosi się nad
ziemią, sterowanie jak poduszkowiec. Gdy zlatuje z dużych budynków, powoli opada. Skrzynka np. na
dachu budynku, do którego prowadzi winda."

- New pad kind `"drone"` (`drone_crate.glb`: hi-vis crate with a quadcopter emblem + `DRONE`).
- `ChassisPhysics.hovering` (2P flag like `boosting`, snapshot `Flag.DRONE`): `HoverModel`
  replaces suspension + drive: holds `driving.hover_height_m` over the ground, sinks at most
  `driving.hover_fall_mps` with no ground below, slides like a hovercraft (low lateral grip, coasts),
  turns on the spot, leans into turns / acceleration.
- `DroneCrate` timers: `match.drone_duration_s`, then the car lands (switches back only once there
  is ground under it, so it never drops from a roof); respawn `match.drone_respawn_s`; round reset clears.
- `DroneRig` (visual, every peer): wheels roll flat over `vfx.drone_morph_s`, rotors spin in them.
- Warsaw: drone pad on the tower roof served by the car lift. Sandbox: one drone pad.

## Done when
- Sim test: hovering car holds its height, coasts, falls slower than `hover_fall_mps` off a ledge,
  timer lands it; loopback test: the Guest's own and remote car see the flag and the rig.
- `./scripts/verify.sh` green; crate + rig captured and inspected.
