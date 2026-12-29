# game/ui

## Scope
Menus, HUD (`ui/hud/`), `DBG`, `TUNE`, Pause, Garage, Vehicle Library, 2P Lobby. Strings via `tr("KEY")`
(`translations/strings.csv`, checked by `check-boundaries.sh`); shared UI theme (ADR 0016).

## Files
- `boot_placeholder.tscn` + `.gd` — legacy boot screen (translated title + engine version).
- `tuning_panel.tscn` + `.gd` — autoload `TuningPanel` (`ui:tuning_panel`, docs/tuning-panel.md);
  rows from `tuning_row.tscn`. Capture: `res://tests/capture/tuning_panel_capture.tscn`.
- `hud/battle_hud.tscn` + `.gd` (`BattleHud`, `hud:battle`, T-017b) — full Battle HUD: mirrored HP
  bars with delayed drain + flash, timer & round pips, weapon card + pickup pop, Golden Special
  button (charge pips, pulse, rect → `TouchZones`), `DriveControls`, `FaceCamPip` (2P: opponent first, tap flips), `EdgeArrow`
  (`hud/edge_arrow.gd`), `hud/coop_hud.gd` (`CoopHud`, T-059: partner bar, car tags), `hud/hit_feedback.gd` (`HitFeedback`, T-067: hit marker + red arc to the attacker, added by `BattleScene`), `INCOMING!` warning, countdown/KO banners. Driven by `sim_event`/snapshots.
- `pause_menu.tscn` + `.gd` (`PauseMenu`, `ui:pause`, T-017b) — Resume, Controls ▸ (submenu page),
  `TUNE`, `COPY FOR AI`, Music toggle/track, Quit; overlay-only in 2P.
- `controls_submenu.tscn` + `.gd` (`ControlsSubmenu`) — "Change controls" page (Pause + Sandbox):
  tilt/stick toggle (`controls.tilt_enabled`, saved now), Re-center tilt (off while tilt is off), Back.
- `debug_overlay.tscn` + `.gd` — autoload `DebugOverlay` (`ui:debug_overlay`, docs/debug-protocol.md):
  `DBG` panel + `COPY FOR AI` (appends the newest plugin `crash_*.txt`, §7). Capture: `res://tests/capture/debug_overlay_capture.tscn`.
- `wireless_lobby.tscn` + `.gd` — `WirelessLobby` (`ui:lobby.nearby`, T-023/T-024): player 2P screen —
  `lobby_join_panel.gd` (1-tap Host/Join, perm gate, deduped list, IP join, empty fallback) + `lobby_oem_hints.gd`
  (BT/Location/GMS hints, diagnostics); connect FIRST, then `lobby_pick_flow.gd` (Garage overlay
  for both, Arena Select for the Host; confirm = READY, ◀ CHANGE PICK) → gate → `NetBattle`.
- `battle_scene.tscn` + `.gd` (`BattleScene`, `ui:battle`, T-017a) — hosts a Best-of-3 match on any
  `ArenaRegistry` arena with 2 cars (4 with `bot_vehicles`, T-059), `CombatRig`, `MatchController`, `BattleHud` and Pause.
- `title_screen.tscn` + `.gd` (`TitleScreen`, `ui:title`, T-019) — nickname, W/L stats, Solo / 2P / Settings / Sandbox, `DBG` & `TUNE`.
- `settings_screen.tscn` + `.gd` (`SettingsScreen`, `ui:settings`, T-019) — `ProfileStore` + local `Tuning`, live EN/PL, Graphics → `graphics_panel.gd` (`GraphicsPanel`, T-068), Credits → `credits_panel.gd` (`CreditsPanel`, T-036, CC BY authors, ADR 0003);
  `results_screen.tscn` + `.gd` (`ResultsScreen`, `ui:results`) — outcome, score, damage, W/L, Rematch / Back.
- `garage_screen.tscn` + `.gd` (`GarageScreen`, `ui:garage`, T-020) — 3D SubViewport turntable for all 5 cars (incl. Nova), bottom thumbnail carousel with `◀`/`▶` arrows (`step_car`), drop-in & suspension bounce (`garage_drop_anim.gd`) with landing SFX (preloaded, started early on phones, T-029), drag-to-turn (`garage_turntable_drag.gd`, T-029), live Tuning stats, Special desc.
- T-027b: `garage_carousel.gd` (`GarageCarousel`), `garage_packs_ui.gd` (`GaragePacksUi`),
  `vehicle_library_screen.tscn` + `.gd` (`VehicleLibraryScreen`, `ui:vehicle_library`; SERVER =
  `library_server_dialog.gd` URL + API key + Share/Scan QR via `library_qr_dialog.gd`, T-027d).
  `GarageScreen.include_packs`, `car_ids()`, `reload_cars()`, `packs_ui`; `SceneRouter` loads packs at boot.
- `arena_select_screen.tscn` + `.gd` (`ArenaSelectScreen`, `ui:arena_select`, T-020) — `ArenaRegistry` cards on pages of 4 (◀ / ▶ or swipe, `page`, `show_page(i)`, `page_of(id)`, T-032) + bot difficulty; `for_2p`: Host pick inside the lobby, `mode_row` (`TwoPlayerModeRow`: duel / vs. bots, T-059) + "READY ▸"; `for_sandbox` (T-034): test field card first, no difficulty, "PLAY ▸".
- T-063: `tournament_flow.gd` (`TournamentFlow`, `SceneRouter.tournament`: `LADDER`, `goto_ladder/garage/fight`), `tournament_screen.tscn` + `.gd` (`TournamentScreen`, `ui:tournament`); results via `ResultsScreen.show_tournament(stars)`.
- `scene_router.gd` (autoload `SceneRouter`, T-020) — Title → Garage → Arena Select → Battle → Results → Rematch/Title; Sandbox (T-034): Title → Garage → Arena Select (`for_sandbox`) → Sandbox; 2P: Title → Lobby (picks inside); `reset_runtime_state()` (public: slow-mo, time_scale, pause, orientation; 2P screens call it on disconnect). `_swap_to` only `queue_free`s the old screen (never `remove_child` mid-stack: re-entrant `_exit_tree` teardown of live transports trapped natively, crash 2026-12-05); lobby/spike Back handlers swap via `call_deferred`.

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
- `DriveControls`: `bind(controller)` (drawing only); `ControlsSubmenu`: signals `recenter_requested`,
  `back_requested`, `tilt_toggled(on)`; `refresh()`.
- `WirelessLobby`: `REF_ID`, `transport`, `is_host`, `pick` (`LobbyPickFlow`: `open_garage`, `open_arena`, `close`, `is_open`, `car`, `arena`, signals `finished`/`cancelled`); picker `configure/set_car/show_peer(session)/car_changed`; join `set_status/update_hosts/set_scanning`.

## Tests
- Load check + `capture-scene.sh`; `tests/unit/test_tuning_panel.gd`, `test_debug_overlay.gd`,
  `test_controls_submenu.gd`, `test_lobby_session.gd` (T-023), `test_vehicle_library_ui.gd`;
  `tests/smoke/test_copy_for_ai.gd` (clipboard + PNG, windowed).
