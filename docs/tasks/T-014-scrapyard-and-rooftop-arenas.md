# T-014 — *Scrapyard Ring* & *Rooftop Helipad* Interactive 3D Arenas

- **Status:** queued (after T-013)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 6), `game/arenas/arena_registry.gd`, `game/arenas/desert_canyon/`
- **Touch ONLY:** `game/arenas/scrapyard_ring/`, `game/arenas/rooftop_helipad/`, `game/arenas/arena_registry.gd`, `game/tests/test_all_arenas.gd`

## Goal
Build the remaining 2 interactive 3D arenas (*Scrapyard Ring* and *Rooftop Helipad*) from modular
prefabs and register them in `ArenaRegistry`.

## Requirements
1. **`arena:scrapyard_ring`:** Cargo-container walls, sunken central crusher pit with 4 ramps & Golden Crate + barrel ring, upper speed track with 4 Boost Pads, steel pillars, sunset lighting.
2. **`arena:rooftop_helipad`:** Dusk/night skyscraper roof, raised `H` helipad (Golden Crate), corner jump ramps, HVAC cover, explosive barrels, **breakable perimeter guardrails** + `-35 HP` `FallOffZone`.
3. Headless `test_all_arenas.gd` loading all 3 arenas and validating spawns, crate pads, `prop_id < 32` uniqueness, and rooftop guardrail break + respawn.

## Done when
- `./scripts/verify.sh --quick` green; both arena `.tscn` files ≤ `250` lines.
