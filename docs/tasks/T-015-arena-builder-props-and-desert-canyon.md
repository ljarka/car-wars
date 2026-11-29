# T-015 — Arena Builder, Barrels, Rails, `ArenaRegistry` & *Desert Canyon*

- **Status:** queued (after T-014)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§7), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), `game/sim/damage_hull.gd`
- **Touch ONLY:** `game/sim/props/`, `game/arenas/arena_builder.gd`, `game/arenas/arena_registry.gd`, `game/arenas/prefabs/`, `game/arenas/desert_canyon/`, `game/tests/test_desert_and_props.gd`

## Goal
Data-driven arenas: a shared `arena_builder.gd` that places prefabs from `layout.json`, interactive
props, `ArenaRegistry`, and the first full arena, **Desert Canyon**.

## Requirements
1. `layout.json` schema: bounds, spawn points, pickup pads, Golden hotspot, prop list (`prop_id`),
   terrain primitives (box/ramp/cylinder + material), bot waypoint graph. Validated on load.
2. `ExplosiveBarrel`: detonates on shot/ram (`weapons.barrel_damage` AoE, falloff), chain-detonates
   neighbours after `0.15 s`, resets between rounds; chains of 2+ hitting a car request slow-mo.
3. `BreakableGuardrail` & `FallOffZone` (`weapons.rooftop_fall_damage`, respawn + `1.0 s` invulnerability).
4. **`arena:desert_canyon`** per §7.2 within the common arena contract (§7.1).
5. Headless `test_desert_and_props.gd`: layout validation (contract counts, unique `prop_id < 48`,
   waypoint graph connected), chain AoE, fall-off respawn, prop reset.

## Done when
- `./scripts/verify.sh --quick` green; screenshot of Desert Canyon inspected (windowed run).
