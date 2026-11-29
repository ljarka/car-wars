# T-013 — Chain-Exploding Barrels, Breakable Rails, `ArenaRegistry` & *Desert Canyon*

- **Status:** queued (after T-012)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 6), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), `game/sim/damage_hull.gd`
- **Touch ONLY:** `game/sim/props/`, `game/arenas/arena_registry.gd`, `game/arenas/desert_canyon/`, `game/tests/test_desert_and_props.gd`

## Goal
Build reusable interactive arena prefabs (`ExplosiveBarrel`, `BreakableGuardrail`, `FallOffZone` with
`prop_id: 0..31`), `ArenaRegistry`, and our first complete 3D arena: **Desert Canyon**.

## Requirements
1. `ExplosiveBarrel` (`prop_id`): detonates on shot/ram (`weapons.barrel_damage` AoE), chain-detonating nearby barrels after `0.12 s`; resets between rounds.
2. `BreakableGuardrail` (`prop_id`) & `FallOffZone` (`weapons.rooftop_fall_damage` `-35 HP` + safe rooftop respawn with `1.0 s` invulnerability).
3. `ArenaRegistry` + **`arena:desert_canyon`** (`≤ 250` lines `.tscn` composed of prefabs): sandstone mesas, 2 opposing jump ramps over central Golden Crate plateau, cover pillars, barrel clusters.
4. Headless `test_desert_and_props.gd` verifying unique `prop_id < 32`, chain barrel AoE, fall-off respawn, and round prop reset.

## Done when
- `./scripts/verify.sh --quick` green; *Desert Canyon* `.tscn` ≤ `250` lines with zero inline blobs.
