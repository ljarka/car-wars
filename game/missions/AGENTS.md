# game/missions

## Scope
Mission Mode (T-054): single-player learning missions for a 2nd-grader — read a short task, drive it,
the math lives inside the goal (count of knocked props, lane / zone with the answer). No combat, no
bot, no 2P. Plan and progress: `docs/tasks/T-054-plan.md`.

## Files
- `mission_goal.gd` (`MissionGoal`) — pure goal logic: `knock_count`, `pick_zone` (gate / spots),
  `reach_zone`, `pickup`, `fly_rings` (ordered sky-rings), `paint_shop` (3-step shop→coins→paint).
- `mission_catalog.gd` (`MissionCatalog`) — loads/validates `missions/<arena>/missions.json`, `text_for`.
- `warsaw_bemowo/missions.json`, `education_town/missions.json` — arena mission lists.
- Question generator lives in `game/core/math_quiz.gd` (`MathQuiz`, pure).
- `mission_director.gd` (`MissionDirector`) — RUNNING → RESULT (2.5 s top-bar banner, auto-advance/retry) → … → SUMMARY.
- `mission_markers.gd` (`MissionMarkers`) — framed glowing plaques for gate question & answer choices, circles/beam, `fly_rings` numbered sky-rings, `paint_shop` shop/coin discs, `update_progress`, `show_answer`, `target_position`.
- `mission_hud.gd` (`MissionHud`) — auto-collapsing clickable top bar (5 s → compact pill), `MissionMinimap`, DONE, final summary card, `DriveControls`, `EdgeArrow`.
- `mission_paint_picker.gd` (`MissionPaintPicker`) — 6-colour Paint Workshop modal + `apply_paint(car, color)` for built-in & pack cars.
- `mission_minimap.gd` (`MissionMinimap`) — top-left 2D arena map (roads, water, blocks, player arrow, pulsing mission target).
- `mission_scene.gd` + `.tscn` (`MissionScene`, `ui:missions`) — host: 1 car, `CombatRig` (boost/drone
  pads only), director, markers, HUD, Pause. Title `MISJE` → Garage → Mission Arena Select → `MissionScene`.

## Public API
- `MissionCatalog.load_missions(arena_id)`, `validate(data)`, `text_for(mission, quiz, locale)`, `path_for`.
- `MathQuiz.make(level, rng, min_answer, max_answer) -> MathQuiz`; fields `a`, `b`, `op`, `answer`,
  `choices` (3), `correct_index`; `text()` ("7 + 8"), `equation()` ("7 + 8 = 15"), `clamp_level`.
- `MissionGoal.create(spec, quiz)`; `on_prop_destroyed(kind)`, `on_pickup(kind)`, `press_done()`,
  `tick(car_pos)`; `state` (`RUNNING`/`PASSED`/`FAILED`), `count`, `picked_value`, `zones`,
  `target()`, `needs_done_button()`; static `uses_math(spec)`, `quiz_range(spec)`.
- `MissionDirector`: `setup(missions, profile, spawn, seed)`, `show_mission(i)`, `go()`, `press_done()`, `retry()`,
  `next()`, `restart_attempt()`, `tick(pos, delta)`, `on_sim_event(kind, data)`; signals `mission_shown`,
  `goal_started`, `progress_changed`, `result_shown(info)`, `summary_shown`, `reset_requested(spawn)`.
- Tuning: `match.mission_zone_radius_m`, `match.mission_gate_lane_width_m`, `match.mission_gate_depth_m`,
  `match.mission_level_up_streak`, `match.mission_level_down_streak`.

## Tests
- `tests/unit/test_math_quiz.gd`, `tests/unit/test_mission_goal.gd`, `tests/unit/test_mission_catalog.gd`,
  `tests/unit/test_mission_director.gd`, `tests/unit/test_mission_markers.gd`,
  `tests/unit/test_mission_hud.gd`, `tests/sim/test_mission_scene.gd`,
  `tests/sim/test_mission_playthrough.gd` (every Education Town mission can be passed in order).
