# game/ui

## Scope
Menus, HUD (`ui/hud/`), `DBG` overlay, `TUNE` panel, Pause, Garage, 2P Lobby. Every
player-facing string goes through `tr("KEY")` with the key in `translations/strings.csv`
(checked by `check-boundaries.sh`). One look: shared UI theme from T-007c (ADR 0016).

## Files
- `boot_placeholder.tscn` + `.gd` — main scene until the Title menu (T-019): translated title
  + engine version. Look at it with `./scripts/capture-scene.sh res://ui/boot_placeholder.tscn boot.png`.
- `tuning_panel.tscn` + `.gd` — autoload `TuningPanel` (`ui:tuning_panel`, docs/tuning-panel.md);
  rows from `tuning_row.tscn`. Capture: `res://tests/capture/tuning_panel_capture.tscn`.
- `hud/hud_sample.tscn` + `.gd` — legacy sample HUD (kept for T-010/T-013b loopback tests).
- `hud/battle_hud.tscn` + `.gd` (`BattleHud`, `hud:battle`, T-017b) — full Battle HUD: mirrored HP
  bars with delayed drain + flash, timer & round pips, weapon card + pickup pop, Golden Special
  button (charge pips, pulse, rect → `TouchZones`), `DriveControls`, `FaceCamPip`, `EdgeArrow`
  (`hud/edge_arrow.gd`), `INCOMING!` warning, countdown/KO banners. Driven by `sim_event`/snapshots.
- `pause_menu.tscn` + `.gd` (`PauseMenu`, `ui:pause`, T-017b) — Resume, Controls ▸ (submenu page),
  `TUNE`, `COPY FOR AI`, Music toggle/track, Quit; overlay-only in 2P.
- `controls_submenu.tscn` + `.gd` (`ControlsSubmenu`) — shared "Change controls" page used by
  `PauseMenu` and `SandboxPause`: tilt/stick toggle (writes `controls.tilt_enabled` via `Tuning`,
  saved immediately) + Re-center tilt, **disabled while tilt is off**, + Back.
- `debug_overlay.tscn` + `.gd` — autoload `DebugOverlay` (`ui:debug_overlay`, docs/debug-protocol.md):
  `DBG` panel + `COPY FOR AI` (appends the newest plugin `crash_*.txt`, §7). Capture: `res://tests/capture/debug_overlay_capture.tscn`.
- `net_spike.tscn` + `.gd` — `NetSpike` (`ui:net_spike`, T-008c/T-022): Host / Join-by-IP, live
  telemetry, `IMPULSE`/`SLOW-MO`. `MatchSession` handshake; Host picks arena (`ArenaBtn`) + `StartBtn`;
  `match_start` launches a real `BattleScene` via `NetBattle` (not sandbox); rematch; double Host tap
  = no-op. `net_host_list.gd` (`NetHostList`) builds the discovered-host buttons (`join_requested`).
- `battle_scene.tscn` + `.gd` (`BattleScene`, `ui:battle`, T-017a) — hosts a Best-of-3 match on any
  `ArenaRegistry` arena with 2 cars, `CombatRig`, `MatchController`, `BattleHud` and Pause.
- `title_screen.tscn` + `.gd` (`TitleScreen`, `ui:title`, T-019) — nickname, W/L stats, Solo / 2P / Settings / Sandbox, `DBG` & `TUNE`.
- `settings_screen.tscn` + `.gd` (`SettingsScreen`, `ui:settings`, T-019) — edits `ProfileStore` + local `Tuning` keys, live EN/PL switch.
- `results_screen.tscn` + `.gd` (`ResultsScreen`, `ui:results`, T-019) — outcome, round score, damage, career W/L, Rematch / Back.
- `garage_screen.tscn` + `.gd` (`GarageScreen`, `ui:garage`, T-020) — 3D SubViewport turntable for all 5 cars (incl. Nova), bottom thumbnail carousel with `◀`/`▶` arrows (`step_car`), drop-in & suspension bounce (`garage_drop_anim.gd`) with landing SFX, live Tuning stats, Special desc.
- `arena_select_screen.tscn` + `.gd` (`ArenaSelectScreen`, `ui:arena_select`, T-020) — 4 `ArenaRegistry` cards + bot difficulty (`Easy/Normal/Hard`).
- `scene_router.gd` (autoload `SceneRouter`, T-020) — Title → Garage → Arena Select → Battle → Results → Rematch/Title; resets time_scale & pause.

## Public API
- Screens expose `const REF_ID: String = "ui:<id>"` (canonical ID; fallback = scene file name).
- `TuningPanel`: `toggle()`, `open()`, `close()`, `handle_input(event)` (F4 / `toggle_tune`),
  `show_tab(category)`, `current_tab`, `row_count()`, `row(key)`, `copy_diff_json()` (envelope
  `car_wars_tuning_patch`), `paste_json(text) -> problems` (envelope or bare map, all-or-nothing),
  `press_sandbox(id)`. Tabs: `TUNE_TAB_<CATEGORY>` keys; sandbox bar slots `refill_boost`,
  `cycle_weapon`, `refill_special`, `dummy_mode`, `toggle_bot` (enabled once registered via
  `Tuning.register_sandbox_action`); `sim` rows read-only and bar hidden in a 2P session.
- `DebugOverlay`: `toggle()`, `handle_input(event)` (F3 / `toggle_debug`, 3-finger tap while
  `controls.debug_gestures`), `attach_input(controller)` (tilt/throttle readout + `[INP]` log),
  `extra_snapshot: Callable -> Dictionary` (arena, round, `players: [{label, veh, details}]`…),
  `category`, `build_markdown()`, `export_report() -> {markdown, md_path, png_path}`,
  `report_dir()` (Android external files dir `/bug_reports`, else `user://bug_reports`; keeps 20).

- `DriveControls`: `bind(controller: PlayerInputController)`; drawing only (knob grows while held).
- `ControlsSubmenu`: signals `recenter_requested`, `back_requested`, `tilt_toggled(on)`; `refresh()`.

## Tests
- Loaded/instantiated by the runner's load check; visuals via `capture-scene.sh`.
- `tests/unit/test_tuning_panel.gd`, `tests/unit/test_debug_overlay.gd`,
  `tests/unit/test_controls_submenu.gd` (tilt toggle + gated re-center);
  `tests/smoke/test_copy_for_ai.gd` (clipboard + PNG, windowed).
