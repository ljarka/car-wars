# T-015 — Arena Builder, Static Barrels, Rails, `ArenaRegistry` & *Desert Canyon*

- **Status:** done (2026-12-02)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§7), [specs/networking.md](../../specs/networking.md) §3.5 (props), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/arenas/AGENTS.md`, `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/props/`, `game/sim/bot/waypoint_path.gd`, `game/sim/bot/waypoint_follower.gd`, `game/arenas/arena_builder.gd`, `game/arenas/layout_schema.gd`, `game/arenas/arena_registry.gd`, `game/arenas/prefabs/`, `game/arenas/desert_canyon/`, `game/tests/sim/test_desert_and_props.gd`, `game/tests/sim/test_loopback_props.gd`, shared files

## Goal
Data-driven arenas: a shared `arena_builder.gd` that places prefabs from `layout.json`, interactive
props that never diverge between phones, `ArenaRegistry`, and the first full arena, **Desert Canyon**.

## Requirements
1. `layout.json` schema (`layout_schema.gd`): bounds, spawn points, pickup pads (`pad_id < 16`),
   Golden hotspot, prop list (`prop_id 0..47`, unique), terrain primitives (box/ramp/cylinder +
   material, primitive collision), bot waypoint graph (≥ 16 nodes, jump/ramp links). Validated on load.
2. `ExplosiveBarrel`: static hit volume on the `props` layer until destroyed (projectiles/hitscan);
   **cars never collide with it** — an authority-side `Area3D` (mask `vehicles`) detonates it on
   any car touch (ADR 0002 item 4); detonates on weapon hit too
   (`weapons.barrel_damage` AoE, falloff, blast via `apply_external_impulse`), chain-detonates neighbours after `0.15 s` (`SimClock`),
   emits `prop_destroyed` (a Guest never revives a prop from a snapshot no newer than the one seen at
   the event — replaces `round_index`); chains of 2+ hitting a car trip the Heavy Impact burst slow-mo;
   joins group `destructible_props` with the T-014 contract (`apply_prop_damage(amount, source)`);
   gas pumps (built before T-015) stay solid and need `weapons.prop_ram_speed_mps`;
   destruction spawns cosmetic debris only; resets per round.
   Snapshot writer/reader for the props bitmask (Guest view: hide destroyed props, play the
   explosion once on `prop_destroyed`).
3. `BreakableGuardrail` (solid collider on `barriers` until broken; an authority-side `Area3D`
   breaks it just before contact at `≥ weapons.guardrail_break_speed_mps`, or by weapon damage) & `FallOffZone` (`hazards` layer,
   `weapons.rooftop_fall_damage`, respawn + `1.0 s` invulnerability, `fall_off_respawn` event).
4. **`arena:desert_canyon`** per §7.2 within the §7.1 contract; `.tscn` holds only environment,
   lighting, and terrain primitives.
5. **Waypoints proven drivable now, not in T-018:** `waypoint_path.gd` (`RefCounted` A* incl.
   jump/ramp links) + `waypoint_follower.gd` (minimal steer-to-node `PlayerInput` driver). A sim
   test drives **every edge** of the graph with the prototype car and fails on any edge not
   completed in time. A debug draw of the graph (lines + node ids) can be toggled for captures.
6. Tests: layout validation (contract counts, unique ids, connected waypoint graph), chain AoE, a
   car driving through a barrel is not slowed before the blast, guardrail solid when slow / breaks
   when fast, Bass Quake detonation, fall-off respawn (incl. Crusher falling with a victim,
   game-design §5.1), prop reset; `test_loopback_props.gd` — Guest prop nodes hide, bitmask never
   resurrects a prop destroyed by event in the same round, new `round_index` resets.

## Done when
- `./scripts/verify.sh` green; Desert Canyon captured with `capture-scene.sh` from 3 camera poses
  (overview, spawn view, central plateau) plus one with the waypoint debug draw; all inspected —
  the arena must read as a place (silhouette, colour, lighting), not a grey box.
