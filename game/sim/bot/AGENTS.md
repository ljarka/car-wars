# game/sim/bot

## Scope
AI bot (Solo, 2P co-op: picks its target with `ProjectilePool.nearest_enemy`) navigation & combat (`Easy / Normal / Hard`, T-018, specs/game-design.md §9): drives
strictly through `PlayerInput` using the arena's `WaypointPath` A* graph.

## Files
- `waypoint_path.gd` (`WaypointPath`) — `RefCounted` graph from a layout's `waypoints`: nodes,
  typed directed links (`drive` / `ramp` / `jump`, `oneway`), A*, strong connectivity.
- `waypoint_follower.gd` (`WaypointFollower`) — minimal route driver (kept for arena edge tests).
- `bot_perception.gd` (`BotPerception`) — LOS raycasts, pickup search, missile/mortar threats,
  rooftop drop-edge ground probe.
- `bot_steering.gd` (`BotSteering`) — A* route following, edge avoidance, `RECOVER` reverse,
  human-identical `PlayerInput` builder.
- `arena_nav_map.gd` (`ArenaNavMap`) — auto-probed 2D clearance-weighted A* obstacle grid built
  from arena physics at match start; picks open orbit-breakout targets and steers flank/EVADE
  moves (chase and pickups stay on the `WaypointPath` graph — grid steering lost to it in tests).
- `bot_tactics.gd` (`BotTactics`) — target lead prediction, barrel-trap targeting, per-weapon &
  per-vehicle Special triggers, close-range anti-joust spacing, clear-side missile evasion.
- `bot_rail.gd` (`BotRail`, T-058) — `safe_target(car, target)`: leaves the track / skirts it while a `Train` is near.
- `bot_brain.gd` (`BotBrain`) — `SEEK_PICKUP / CHASE / ATTACK / EVADE / RECOVER` FSM, difficulty
  tuning (`bot.<difficulty>.*`), `SimClock` reaction delay & stuck timer, seeded aim noise.

## Public API
- `WaypointPath`: `nodes`, `from_layout(dict)`, `add_node`, `add_edge`, `edges()`, `neighbours`,
  `edge_type`, `find_path(from, to)`, `nearest_node(pos)`, `is_strongly_connected()`.
- `BotBrain`: `Difficulty` (`EASY`, `NORMAL`, `HARD`), `State`, `difficulty`, `state`, `active`,
  `setup(slot, foe_car, combat, path, difficulty, seed, auth)`, `teardown()`,
  `next_input(car, sim_delta) -> PlayerInput`.
- `ArenaNavMap`: `build_for_path(car, path)`, `build(car, center, half_extent_m, cell_m)`, `is_ready()`, `next_steer_point(from, goal, lookahead)`, `random_open_point(rng, from)`.
- `BotPerception`: `has_los`, `nearest_pickup`, `is_missile_locked`, `active_mortar_threat`, `near_drop_edge`, `wall_avoidance`.
- `BotSteering`: `set_path`, `set_goal`, `next_waypoint`, `build_input`.

## Tests
- `tests/sim/test_train_bot.gd` (bots cross the railway but keep clear of trains).
- `tests/unit/test_waypoint_path.gd` (A*, one-way edges, disconnected, all 4 arenas).
- `tests/sim/test_bot_matches.gd` (Bot vs Bot on all 3 core arenas, Hard vs Easy ≥ 65% over 20 seeded matches, no stuck > 5 s).
