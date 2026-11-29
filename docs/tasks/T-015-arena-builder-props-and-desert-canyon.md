# T-015 — Arena Builder, Static Barrels, Rails, `ArenaRegistry` & *Desert Canyon*

- **Status:** queued (after T-014)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§7), [specs/networking.md](../../specs/networking.md) §3.5 (props), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/arenas/AGENTS.md`, `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/props/`, `game/arenas/arena_builder.gd`, `game/arenas/layout_schema.gd`, `game/arenas/arena_registry.gd`, `game/arenas/prefabs/`, `game/arenas/desert_canyon/`, `game/tests/sim/test_desert_and_props.gd`, `game/tests/sim/test_net_loopback.gd` (append), shared files

## Goal
Data-driven arenas: a shared `arena_builder.gd` that places prefabs from `layout.json`, interactive
props that never diverge between phones, `ArenaRegistry`, and the first full arena, **Desert Canyon**.

## Requirements
1. `layout.json` schema (`layout_schema.gd`): bounds, spawn points, pickup pads (`pad_id < 16`),
   Golden hotspot, prop list (`prop_id 0..47`, unique), terrain primitives (box/ramp/cylinder +
   material, primitive collision), bot waypoint graph (≥ 16 nodes, jump/ramp links). Validated on load.
2. `ExplosiveBarrel`: **static body** on the `props` layer until destroyed; detonates on hit/ram
   (`weapons.barrel_damage` AoE, falloff), chain-detonates neighbours after `0.15 s` (`SimClock`),
   emits `prop_destroyed` with `round_index`; chains of 2+ hitting a car request slow-mo; joins group
   `explosive_props` using the T-014 contract (`detonate(source_slot, match_tick)`, used by Bass Quake);
   destruction spawns cosmetic debris only; resets per round.
3. `BreakableGuardrail` (static until broken) & `FallOffZone` (`hazards` layer,
   `weapons.rooftop_fall_damage`, respawn + `1.0 s` invulnerability, `fall_off_respawn` event).
4. **`arena:desert_canyon`** per §7.2 within the §7.1 contract; `.tscn` holds only environment,
   lighting, and terrain primitives.
5. Tests: layout validation (contract counts, unique ids, connected waypoint graph), chain AoE, Bass
   Quake detonation, fall-off respawn, prop reset; loopback — Guest bitmask never resurrects a prop
   destroyed by event in the same round, new `round_index` resets.

## Done when
- `./scripts/verify.sh` green; Desert Canyon screenshot inspected (windowed run on the Mac).
