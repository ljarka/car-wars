# game/sim/bot

## Scope
Bot navigation. T-015: the waypoint graph and a minimal steer-to-node driver, proven drivable on
every edge; the full bot brain (targeting, weapons, difficulty) arrives in T-018.

## Files
- `waypoint_path.gd` (`WaypointPath`) — `RefCounted` graph from a layout's `waypoints`: nodes,
  typed directed links (`drive` / `ramp` / `jump`, `oneway`), A*, strong connectivity.
- `waypoint_follower.gd` (`WaypointFollower`) — driver: steers at the next route node, slows for
  sharp turns, backs up when stuck.

## Public API
- `WaypointPath`: `nodes` (id -> Vector3), static `from_layout(dict)`, `add_node`, `add_edge(a, b,
  type, oneway)`, `edges()`, `neighbours(id)`, `edge_type(a, b)`, `find_path(from, to)`,
  `nearest_node(pos)`, `is_strongly_connected()`.
- `WaypointFollower.new(path)`: `route`, `index`, `reach_m`, `set_route(ids)`, `current_target()`,
  `is_done()`, `next_input(car, sim_delta) -> PlayerInput` (driver contract; `+steer` = right).

## Tests
- `tests/sim/test_desert_and_props.gd::test_prototype_drives_every_waypoint_edge` (every directed
  edge of Desert Canyon, prototype car, time limit per edge; fails on an impossible edge).
