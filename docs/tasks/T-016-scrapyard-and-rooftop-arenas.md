# T-016 — *Scrapyard Ring* & *Rooftop Helipad* Arenas

- **Status:** queued (after T-015)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§7), `game/arenas/arena_builder.gd`, `game/arenas/desert_canyon/layout.json`
- **Touch ONLY:** `game/arenas/scrapyard_ring/`, `game/arenas/rooftop_helipad/`, `game/arenas/arena_registry.gd`, `game/tests/test_all_arenas.gd`

## Goal
Build the remaining 2 arenas as `layout.json` files for the existing builder.
(Cut-line item: Rooftop Helipad may be dropped if behind schedule — roadmap.)

## Requirements
1. **`arena:scrapyard_ring`** and **`arena:rooftop_helipad`** per game-design §7.2, both inside the
   §7.1 contract (Rooftop uses guardrails + `FallOffZone` instead of outer walls).
2. Headless `test_all_arenas.gd`: loads all 3 arenas, validates contract, spawns, pads, `prop_id < 48`
   uniqueness, waypoint connectivity, and rooftop guardrail break + respawn.

## Done when
- `./scripts/verify.sh --quick` green; screenshots of both arenas inspected.
