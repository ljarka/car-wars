# T-016 — *Scrapyard Ring* & *Rooftop Helipad* Arenas

- **Status:** queued (after T-015)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§7), `game/arenas/AGENTS.md`, `game/arenas/desert_canyon/layout.json` (as a template)
- **Touch ONLY:** `game/arenas/scrapyard_ring/`, `game/arenas/rooftop_helipad/`, `game/arenas/arena_registry.gd`, `game/tests/sim/test_all_arenas.gd`

## Goal
Build the remaining 2 arenas as `layout.json` files for the existing builder.
(Cut-line item: Rooftop Helipad may be dropped if behind schedule — roadmap.)

## Requirements
1. **`arena:scrapyard_ring`** and **`arena:rooftop_helipad`** per game-design §7.2, both inside the
   §7.1 contract (Rooftop uses breakable guardrails + `FallOffZone` instead of outer walls).
2. Each arena's `.tscn` ≤ 250 lines (environment, lighting, terrain primitives only).
3. Tests: loads all 3 arenas, validates contract, spawns, pads, `prop_id < 48` uniqueness, waypoint
   connectivity, **every waypoint edge drivable** (T-015 follower), rooftop guardrail break +
   fall-off + respawn, and a `10 s` drive on each without physics anomalies.

## Done when
- `./scripts/verify.sh` green; both arenas captured with `capture-scene.sh` (3 poses each) and
  inspected; the three arenas are clearly distinct in palette and silhouette.
