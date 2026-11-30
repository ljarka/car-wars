# T-016b — *Prairie Farm* Arena (Drive-Through Barns, Shallow Water)

- **Status:** queued (after T-016)
- **Read first (context budget):** [ADR 0017](../decisions/0017-prairie-farm-arena-water-and-drive-through-buildings.md), [specs/game-design.md](../../specs/game-design.md) (§7.1, §7.2 item 4), `game/arenas/AGENTS.md`, `game/sim/props/AGENTS.md`, `game/arenas/desert_canyon/layout.json` (as a template)
- **Touch ONLY:** `game/arenas/prairie_farm/`, `game/arenas/arena_registry.gd`, `game/assets/look/farm_palette.tres`, `tools/assets/farm_kit/` (+ outputs), `game/tests/sim/test_all_arenas.gd`

## Goal
The fourth arena: a 1970s Midwest farm where barns are drive-through cover and ponds are slow
ground — built from the existing builder and the prefabs that already exist.

## Requirements
1. `arena:prairie_farm` per game-design §7.1/§7.2 item 4 as `layout.json` + a small `.tscn`
   (environment `farm_palette.tres`, ground, scenery): 2 × `barn.tscn` (one central with the
   Golden Crate, one off-axis), 3 × `water_pool.tscn` placed so the fastest line crosses at least
   one, silos / windmill / hay bales from `assets/generated/farm_kit/`, ranch-fence perimeter on
   the `wall.tscn` collision, barrels, crate pads, repair pads, boost pads.
2. Bot waypoints through both barns (door-to-door links) and around the ponds (T-019 uses them).
3. Camera check: the chase camera inside a barn must not clip the roof (add an occlusion pull-in
   in `chase_camera.gd` only if the capture shows it).
4. Captures (`capture-scene.sh`): wide, chase through a barn, splash through a pond; compare with
   `docs/screenshots/look-target/`.

## Done when
- `./scripts/verify.sh` green incl. `test_all_arenas.gd` (loads, spawns, waypoint graph links),
  and the existing `test_water.gd` / `test_loopback_water.gd` / `test_barn.gd` stay green.
