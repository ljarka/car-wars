# 0002 — Arcade `RigidBody3D` + 4-Raycast Suspension Physics & Headless Simulation Tests

- Status: Accepted
- Date: 2026-11-29

## Context

*Vigilante 8* has weighty suspension pitch/roll and satisfying car-to-car ramming, while *Mario Kart*
has responsive turning and never leaves the player helplessly stuck upside-down. Godot's built-in
`VehicleBody3D` simulates realistic tire slip curves that easily spin out or flip cars onto their
roofs during explosions and heavy ramming.

## Decision

1. Implement vehicles in `game/sim/` using `RigidBody3D` (`60 Hz` physics tick) with **4 corner
   `RayCast3D` suspension springs** + arcade lateral grip, forward/reverse thrust, boost impulse,
   and **auto-righting torque** when flipped past `75°` for `> 0.8 s`.
2. Keep pure state machines, math, weapon stats, aim-assist calculations, and packet codecs in
   `game/core/` (`RefCounted` classes with zero scene-tree UI dependencies).
3. Test both pure `game/core/` logic and `game/sim/` 3D physics scenes headlessly via
   `godot --headless --path game -s res://tests/run_tests.gd`.

## Consequences

- Cars lean visibly into turns, bounce off ramps, and slam opponents with real momentum while
  staying responsive on gyroscope steering and recovering cleanly after explosions.
- Agents can tune vehicle stats in `.tres` files and verify driving/combat behavior in ~2 seconds
  from the CLI.

## How to verify it still holds

- `game/tests/` includes headless physics tests asserting acceleration, braking, reverse, boost,
  ramp launch, ram damage, and upside-down auto-recovery.
