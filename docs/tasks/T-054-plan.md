# T-054 / T-055 — detailed implementation plan (hand-off)

Written 2026-12-13 by Claude Code so any agent can continue if the session is dropped. Briefs:
[T-054](T-054-math-gate-learning-mode.md) (Mission Mode engine) and
[T-055](T-055-education-town-arena.md) (Education Town arena). This file is the "how"; the briefs are the "what".

## Progress log
- 2026-12-13: `MathQuiz` + `MissionGoal` + their unit tests (`test_math_quiz.gd`, `test_mission_goal.gd`, green),
  5 `match.mission_*` tuning keys, `game/missions/AGENTS.md`. **Next step:** emulator check — see "Emulator check" below (handed to Antigravity); then mark T-054 done (STATUS.md, CHANGELOG.md, README row) and start T-055.
- Godot binary on the owner's Mac: `/Applications/Godot.app/Contents/MacOS/Godot` (not on PATH).

- 2026-12-13: `MissionCatalog` + `missions/warsaw_bemowo/missions.json` + `test_mission_catalog.gd` (green).
- 2026-12-13: `ProfileStore.mission_stars` + `learn_level`; `MissionDirector` + `test_mission_director.gd` (green).
- 2026-12-13: `MissionMarkers` + `test_mission_markers.gd` (green).
- 2026-12-13: `MissionHud` + `test_mission_hud.gd` (green); 14 `TITLE_MISSIONS`/`MISSION_*` strings in `strings.csv`.
- 2026-12-13: `MissionScene` (+ `.tscn`), Title `MissionsBtn`, `SceneRouter.goto_missions`, `tests/sim/test_mission_scene.gd` (green). Mission Mode is playable on Warsaw.
- 2026-12-13: `tests/capture/mission_capture.tscn` (`CW_MISSION_VIEW=intro|gate|wrong`) captured + inspected;
  gates moved off the Warsaw conveyor belts (west gate z = +24, east gate z = -24); result card in the lower half
  so the green/red lanes stay visible.
- 2026-12-13: fix — `MissionDirector.SETTLE_TICKS` (3) ignores ticks right after a reset (the teleport lands a
  tick later; a retry used to re-pick the old wrong lane at once). Full `./scripts/verify.sh` green (121 s).
- 2026-12-13 (Antigravity): **Emulator check PASS** on `Medium_Phone_API_37.0` (`build/car-wars-debug.apk` rebuilt & installed).
  Title shows `MISSIONS` under `SOLO VS BOT`; tapping `MISSIONS` loads Warsaw Bemowo with intro card (`Mission 1 / 6`,
  `Drive through the gate with the answer: 19 - 6`, `GO!`); tapping `GO!` closes the card, shows the top task bar,
  driving controls, and `24m` edge arrow to the gate; `PAUSE → BACK TO MENU` returns cleanly to Title.
  `SCRIPT ERROR` count in logcat: `0` (and 0 `godot:E` errors). Screenshots saved in `docs/screenshots/t054/`
  (`01_title.png`, `02_intro.png`, `03_running.png`). T-054 marked `done`.

## Emulator check (hand-off to Antigravity, 2026-12-13)
1. `git pull`; build the debug APK the usual way (`build/car-wars-debug.apk`); AVD `Medium_Phone_API_37.0`.
   Before starting: `adb shell dumpsys activity activities | grep topResumedActivity` — the AVD is shared
   with another project; do not kill it while another app is in front. If install fails with
   INSTALL_FAILED_UPDATE_INCOMPATIBLE: `adb uninstall io.carwars.game.debug` first.
2. Title: the **MISJE / MISSIONS** button is under SOLO VS BOT. Tap it (taps get lost at ~1 FPS: use
   `input motionevent DOWN x y; sleep 3; input motionevent UP x y`, landscape 2400x1080 coords).
3. Expect: Warsaw loads, the intro card "Misja 1 / 6" with the task text and **JEDŹ!**. Tap it: the card
   closes, the top bar shows the task, the gate with `a + b = ?` and 3 numbers is ahead-left (edge arrow).
4. Screenshots (`adb exec-out screencap -p > x.png`) of the Title, the intro card and the running HUD;
   `adb logcat -d | grep -c "SCRIPT ERROR"` must be 0. Pause → Quit returns to the Title.
5. Report in this log (pass/fail + screenshots in `docs/screenshots/t054/`); fix errors; then mark T-054
   done (README row, `docs/STATUS.md`, `docs/CHANGELOG.md`) and `adb emu kill` if nothing else uses it.
   Driving to the gate is unreliable at ~1 FPS — not required; the sim test covers it.

## Owner decisions (do not re-litigate)
- The owner's son is in 2nd grade (Polish primary school). Learning is **not** part of combat: math
  under time pressure in a fight was rejected. Combat stays exactly as it is.
- Separate **Mission Mode** (Title → `MISJE`): single player, no bot, no 2P, no replication.
- A mission = short text to read + a driving goal; math lives **inside** the goal (the count of
  knocked lamps is the answer, the lane / zone you drive into is the answer).
- No time pressure. A wrong answer shows the right result (`2 + 3 = 5 — przewróciłeś 4`) and the same
  equation can be retried once right away, no penalty. Answer choices sit side by side (3 lanes) —
  a choice, not a search.
- Mission Mode spawns **no weapon crates** (no `crate`/`repair`/`special` pads; boost + drone stay).
- Educational arenas must be **bigger** (~300 x 300 m) with **inventive** mechanics (T-055).
- T-055 zones picked by the owner: 3 number islands, 4 numbered rooftops (lift + Drone Crate),
  6 number skittles, 8 answer drawbridge, 10 coin street, 11 **paint workshop** (pay the exact amount
  for a repaint, later pick the change). Wallet + paint persist; own paint shows in battles too.
- Stars: 1 = done, +1 = no mistakes, +1 = under par time (bonus only).
- Adaptive level: 3 right in a row → level up, 2 wrong in a row → down; saved in the profile.

## Architecture (T-054)
| File | Class | Role | State |
|---|---|---|---|
| `game/core/math_quiz.gd` | `MathQuiz` | pure question generator, levels 1–4, 3 choices (±1/±2/±10 mistakes) | **done + tested** |
| `game/missions/mission_goal.gd` | `MissionGoal` | pure goal logic: `knock_count`, `pick_zone` (gate/spots), `reach_zone`, `pickup` | **done + tested** |
| `game/missions/mission_catalog.gd` | `MissionCatalog` | load + validate `res://missions/<arena>/missions.json` | **done + tested** |
| `game/missions/mission_director.gd` | `MissionDirector` (Node) | state machine: intro → running → result → retry/next → summary; listens to `Authority.sim_event`; stars, level, profile save | **done + tested** (scene must forward `Authority.sim_event` to `on_sim_event` and handle `reset_requested`) |
| `game/missions/mission_markers.gd` | `MissionMarkers` | 3D markers: gate posts + board (`Label3D` question) + 3 lane numbers; spot rings with numbers; reach beacon | **done + tested** (`build(goal)`, `show_answer(goal)`, `target_position()`) |
| `game/missions/mission_scene.gd` + `.tscn` | `MissionScene` (`ui:missions`) | host like `BattleScene` but 1 car, no `MatchController`; reuse `pause_menu.tscn` | **done + sim-tested**; Title `MISJE` → `SceneRouter.goto_missions()` (Warsaw, selected car) |
| `game/missions/mission_hud.gd` | `MissionHud` | `CanvasLayer`: task card, counter, DONE button, result card, stars, summary; `DriveControls`; `EdgeArrow` to the target | **done + tested** (`bind(host)`, `set_target(node3d)`, `show_intro/running/result/summary`) |
| `game/missions/warsaw_bemowo/missions.json` | data | first 6 missions (below) | **done** (hill mission spawns on the roof drone pad) |
| `game/missions/AGENTS.md` | docs | < 60 lines, Scope/Files/Public API/Tests | todo |

### Hooks into existing code
- `MissionScene._ready` copies `BattleScene._ready` (arena, 1 car, `PlayerInputController`,
  `ChaseCamera`, `AudioDirector`, `CombatRig`) **without** bot/`MatchController`. Pads:
  `ArenaBuilder.pad_specs(layout)` filtered to kinds `boost` and `drone`. Props:
  `ArenaBuilder.prop_specs(layout)` (Warsaw: 18 `lamp_post`, 16 `fuel_barrel`).
- `_physics_process`: same loop as `BattleScene` for slot 0 (meter tick, `car.set_input`,
  `combat.step_slot`), then `director.tick(car.global_position, delta)`. While a card is open the
  driver input is a neutral `PlayerInput.new()`.
- Events: `Authority.sim_event` → `prop_destroyed` (`data.kind` = `lamp_post`) → `goal.on_prop_destroyed`;
  `pickup_collected` (`data.kind` = `drone`) → `goal.on_pickup`. Solo: `Authority.is_authority` is true.
- Mission start / retry: `MatchRoundReset.reset_entities([car], [spawn], [meter], combat, true,
  controller, camera)` → car at the mission's spawn, lamps revived, hull healed, pickups back.
  Each mission may give its own `spawn` `{pos, yaw_deg}`; default = layout spawn slot 0.
- Wreck (hull `hp <= 0`, barrels can do it): reset as above and restart the attempt, no penalty.
- `SceneRouter.goto_missions()` (+ title signal `missions_pressed`, `MissionsBtn` in
  `ui/title_screen.tscn` CardBox after SoloBtn, string `TITLE_MISSIONS` = `MISSIONS` / `MISJE`).
  Car = `SceneRouter.selected_car`. Quit from Pause / summary → `goto_title`.
- `ProfileStore` (additive, no schema bump): `mission_stars: Dictionary` (id → best 0..3),
  `learn_level: int` (1..4, default 1); in `to_dict`/`from_dict`. T-055 adds `wallet_zl: int`,
  `car_paints: Dictionary` (car id → `"#rrggbb"`).
- Tuning (`match.*` = sim category, keeps the TUNE tab list unchanged): `match.mission_zone_radius_m`
  (3.5), `match.mission_gate_lane_width_m` (4.5), `match.mission_gate_depth_m` (3.0),
  `match.mission_level_up_streak` (3), `match.mission_level_down_streak` (2) — values +
  schema entries (label_en/label_pl) appended to `game/config/*.json`.
- Strings (`game/translations/strings.csv`, en,pl): `TITLE_MISSIONS`, `MISSION_GO` (GO! / JEDŹ!),
  `MISSION_DONE` (DONE / GOTOWE), `MISSION_RETRY` (TRY AGAIN / JESZCZE RAZ), `MISSION_NEXT`
  (NEXT / DALEJ), `MISSION_BRAVO` (GREAT! / BRAWO!), `MISSION_HEADER` (Mission %d/%d / Misja %d/%d),
  `MISSION_KNOCK_WRONG` (`%s — you knocked %d` / `%s — przewróciłeś %d`), `MISSION_PICK_WRONG`
  (`%s — you picked %d` / `%s — wybrałeś %d`), `MISSION_ALL_DONE`, `MISSION_BACK`.

### Mission JSON (`game/missions/<arena>/missions.json`)
```json
{"arena": "warsaw_bemowo", "missions": [
  {"id": "w_gate_1", "kind": "pick_zone", "pos": [-62, 4.4, -24], "yaw_deg": 0, "par_s": 40,
   "text": {"pl": "Przejedź przez bramkę z wynikiem {q}.", "en": "Drive through the gate showing {q}."}}
]}
```
`{q}` = `quiz.text()`. Text is shown big (≥ 40 px), plain words, short sentences (the reader is 8).

### First Warsaw missions (coordinates from `arenas/warsaw_bemowo/layout.json`; street level y = 4.4)
1. `w_gate_1` pick_zone gate on the west street x = -62 at z = +24 (belts occupy z -50..-10), yaw 0 (lanes across x). Spawn slot 0 is (-62, 5.6, 0) yaw 270.
2. `w_lamps` knock_count `lamp_post`, max 6 — 10 lamps on the boulevard z = ±6.5, x -50..50 near the spawn.
3. `w_drone` pickup `drone` — "Wjedź windą na dach wieżowca i weź skrzynkę-drona" (lift at (0, 4.4, -59.6), pad at (-8, 36.7, -68.5)).
4. `w_hill` reach_zone hill crest (-18, 8.4, -39), radius 6 — "Sfruń dronem na górkę saneczkową" (spawn on the roof would be nicer: give a `spawn` near the drone pad).
5. `w_spots` pick_zone spots on the centre street x = 0: (0, 4.4, -36), (0, 4.4, 0), (0, 4.4, 36).
6. `w_gate_2` pick_zone gate on the east street x = 62 at z = -24 (belts occupy z 10..50), yaw 0.

### Tests (each feature its own file, ADR 0008)
- `tests/unit/test_math_quiz.gd`: per level the answer range, 3 distinct non-negative choices with the
  answer at `correct_index`, same seed → same question, `make(…, 1, 6)` stays in 1..6.
- `tests/unit/test_mission_goal.gd`: knock (exact + DONE passes, one too many fails at once, too few
  fails on DONE), gate lanes (local x → lane, outside depth ignored), spots, reach (height window), pickup.
- `tests/unit/test_mission_catalog.gd`: the Warsaw JSON validates; bad kinds rejected.
- `tests/sim/test_mission_scene.gd`: load `MissionScene` on Warsaw, teleport the car into the right
  gate lane → PASSED + stars saved to a temp `ProfileStore` path; wrong lane → result card shows the equation.
- Capture: `res://tests/capture/mission_capture.tscn` (intro card, running HUD, wrong-answer card).
- `./scripts/verify.sh` green; then emulator check (see the memory notes on emulator driving), push.

## T-055 Education Town (after T-054)
- New `tools/assets/education_town/make_layout.py` (pattern: `tools/assets/warsaw_kit/make_layout.py`)
  → `game/arenas/education_town/layout.json`; arena folder like `warsaw_bemowo/`.
- `ArenaRegistry` entry flagged `missions_only` (hidden from battle Arena Select);
  `LayoutSchema.validate` allows 300 m only for that flag (contract is 110–180 m).
- New goal kinds as needed: `collect` (coins, sum must equal the target), `stop_at` (later, number
  line), `spell` (letter blocks in order); drawbridge = `GarageDoor`-like body that opens on a passed goal.
- Paint workshop: garage interior trigger → `PaintShopPanel` (UI, no timer): price list, wallet coins,
  tap coins onto the counter, live sum, exact amount → `PrototypeVisual.set_paint(color)`; pack cars
  may not support repainting (own textures) — show "not available for this car".
- Phone performance: owner phone is GPU-bound; batch scenery (`SceneryBatcher`), check FPS on device.
