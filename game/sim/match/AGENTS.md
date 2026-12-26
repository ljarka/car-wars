# game/sim/match

## Scope
Authoritative Best-of-3 match loop and pure round rules (T-017a, specs/game-design.md §1.1, §4.3,
§8, ADR 0015).

## Files
- `round_rules.gd` (`RoundRules`) — pure `RefCounted` rules: KO winner, timeout by HP percentage,
  Sudden Death trigger, drawn round, `match.max_rounds` cap and total-damage tiebreak.
- `match_controller.gd` (`MatchController`) — authority-guarded round state machine (`IDLE`,
  `COUNTDOWN`, `FIGHTING`, `SUDDEN_DEATH`, `TAKEDOWN_WAIT`, `ROUND_OVER`, `MATCH_OVER`),
  `3-2-1` on `RealClock` (orientation lock + tilt zero at `1`, cars `FROZEN`), `match.round_s` on
  `SimClock`, waits for Takedown slow-mo before `round_over`, snapshot writer/reader for
  `match_phase`, `round_index`, `round_time_ms` and `Flag.FROZEN`.

- `teams.gd` (`Teams`, T-059) — duel vs. co-op (players 0 / 1 against bots 2+): allies, targets, team HP, spawns.
- `spawn_picker.gd` (`SpawnPicker`) — static `pick(spawns, near, slot, cars, taken, fallback)`: nearest spawn free of other cars (mid-round returns).
- `match_round_reset.gd` (`MatchRoundReset`) — static spawn/meter/rig/camera reset + freeze helpers.

## Public API
- `RoundRules`: `DRAW` (`-1`), `Reason`, `ko_winner(hp0, hp1)`, `timeout_winner(hp0, max0, hp1,
  max1, in_sudden_death)`, `apply_round_result(wins, winner, round_index, total_damage,
  wins_needed, max_rounds)`.
- `Teams` (static): `is_coop(count)`, `team_of`, `are_allies`, `ally_slot`, `team_hp`, `aim_target`,
  `nearest_enemy`, `spawn_points(base, count)`. Wins / winner / `total_damage` index = team, not slot.
- `MatchController`: `Phase`, `phase`, `round_index`, `round_time_left_s`, `countdown_left_s`,
  `host_wins`, `guest_wins`, `match_winner`, `total_damage`, `sudden_death`, `fought_s`; `setup(cars, combat,
  meters, spawns, controller, camera, authority)`, `teardown()`, `start_match(match_id)`,
  `start_from_net(match_start)`, `is_cars_frozen()`, `set_paused(on, is_networked)`; signals
  `phase_changed`, `countdown_tick`, `round_started`, `round_ended`, `match_finished`.

## Tests
- `tests/unit/test_round_rules.gd` (KO, HP % timeout, Sudden Death, draw, 5-round cap, damage tiebreak).
- `tests/unit/test_coop_rules.gd`, `tests/sim/test_loopback_coop.gd`, `test_coop_spawns.gd` (T-059), `test_free_spawn.gd` (`SpawnPicker`).
- `tests/sim/test_match_flow.gd` (scripted KO + timeout Best-of-3, Takedown not cut short, pause).
- `tests/sim/test_loopback_match.gd` (Guest `round_start`/`round_over`, matching score, prop/pickup reset).
