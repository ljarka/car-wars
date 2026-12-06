# AI Debug Overlay & Bug-Report Protocol (`FlightRecorder`)

Because 3D physics, tilt feel, aim-assist, and room-scale wireless sync happen in real time on
physical phones, **Car Wars** includes a built-in **Flight Recorder & Debug Overlay** (inspired by
`compose-cast`'s `admin:…` reference IDs) so the owner can hand an AI agent exact telemetry in one
tap (ADR 0007).

## 1. Activating Debug Mode

- **In Settings:** Toggle `AI Debug Overlay (DBG)` on/off (persisted in `user://profile.json`).
- **Quick Gesture in any screen/battle:** **3-finger tap** on Android screen while "Debug gestures" is enabled in
  Settings (default on for builds `< v1.0.0`), or **`F3`** on desktop Mac.
- When active, a compact semi-transparent `DBG` pill appears in the top strip (inside the safe area);
  tapping `DBG` expands/collapses the live telemetry panel and exposes **`COPY FOR AI`** and the
  **`TUNE`** pill (also accessible from the **Pause** menu during a match).

## 2. Canonical Reference IDs

Every UI screen, HUD widget, vehicle, weapon, and arena has a unique grep-friendly string ID stored
directly in its `.tscn`/`.gd` script so an AI agent can jump straight to the exact file:

| Prefix | Examples | Where it lives |
|---|---|---|
| `ui:*` | `ui:title`, `ui:garage`, `ui:arena_select`, `ui:lobby.nearby`, `ui:results`, `ui:settings`, `ui:tuning_panel`, `ui:sandbox` | `game/ui/` |
| `hud:*` | `hud:hp_p1`, `hud:boost_bar`, `hud:std_weapon`, `hud:special_btn`, `hud:missile_alarm`, `hud:edge_arrow` | `game/ui/hud/` |
| `veh:*` | `veh:crusher`, `veh:interceptor`, `veh:bruiser`, `veh:viper`, `veh:prototype` | `game/vehicles/` |
| `wpn:*` | `wpn:sky_mortar`, `wpn:homing_missile`, `wpn:rocket_salvo`, `wpn:autocannon`, `wpn:mine` | `game/sim/weapons/` |
| `spc:*` | `spc:compactor`, `spc:twin_plasma`, `spc:bass_quake`, `spc:swarm_storm` | `game/sim/specials/` |
| `arena:*` | `arena:sandbox`, `arena:desert_canyon`, `arena:scrapyard_ring`, `arena:rooftop_helipad` | `game/arenas/` |

## 3. `FlightRecorder` Ring Buffer (`game/core/flight_recorder.gd`)

- Keeps the **last 150 structured events** in a pre-allocated circular buffer (zero per-frame heap churn).
- Gameplay events arrive through `Authority.sim_event` (ADR 0015), so Host and Guest record the same
  combat events; input, net, and error hooks add the rest. Timestamps use **real time** plus the
  current physics tick.
- Event categories:
  - `[INP]` — gesture recognized (`knob_grab`, `boost_tap`, `hard_launch`, `hard_brake`, `special`), tilt re-zeroed, orientation lock.
  - `[PHY]` — car-to-car ram (`rel_speed`, `dmg`), ramp launch, upside-down auto-righting, rooftop fall-off (`-35 HP`), anomaly warning (e.g. `speed > 60 m/s` or `NaN` guard).
  - `[WPN]` — weapon/special fired (`id`, `aim_assist_deg`, `lock_target`, `scatter_m`), hit confirmed, crate collected, compactor grab/crush/eject/cancel/whiff, boost/special denied.
  - `[VFX]` — slow-mo triggered/ended (`time_scale`, `reason`), barrel/guardrail destroyed (`prop_id`).
  - `[NET]` — transport state change (`Nearby` / `LAN`), Nearby bandwidth quality change, RTT sample, packet gap `> 150 ms`,
    snapshot out-of-order, Guest prediction correction `> 1 m` / hard snap, Host `input_starved`, Nearby `backpressure_drop`, `reject` reason.
  - `[ERR]` — any script warning, missing resource, schema/patch rejection, or permission denial.

## 4. One-Tap `"COPY FOR AI"` Diagnostic Bundle

Tapping **`COPY FOR AI`** opens quick optional category chips (`Physics/Controls`, `Weapon/Special`,
`Camera/SlowMo`, `Network/2P`, `UI/Visual`) and immediately:

1. **Copies a structured Markdown snippet to the phone/OS clipboard** (`DisplayServer.clipboard_set`), ready to paste into chat.
2. **Saves the full report + a PNG viewport screenshot** in the **bug-report directory**:
   - Android: `AndroidBridge.get_external_files_dir() + "/bug_reports/"`
     (= `/sdcard/Android/data/<package>/files/bug_reports/`; no storage permission needed and
     pullable over `adb` even from the signed release build — `user://` is not, see ADR 0007);
   - desktop: `user://bug_reports/`.
   Files: `report_<YYYYMMDD_HHMMSS>.md` and `.png`. The directory keeps the newest 20 pairs.

### Clipboard Snippet Format

```markdown
### Car Wars Diagnostic Report
- **Version:** 0.1.0 (`a1b2c3d`, package `io.carwars.game`) | **Device:** Pixel 8 (Android 16) | **FPS:** 59.7 (`16.7 ms`)
- **Screen / Arena:** `ui:battle` / `arena:rooftop_helipad` | **Round:** 2/3 (`01:18` left) | **TimeScale:** `0.35` (`compactor`)
- **Mode:** `2P_NEARBY (HOST)` | **RTT:** `19 ms` | **Bandwidth:** `HIGH` | **Category:** `Weapon/Special`
- **Session tuning:** `sim_schema_hash=9b7a…` `sim_defaults_hash=3f1c…` `tuning_diff_keys=2`
- **Input:** `gravity_raw=(0.12, 9.71, 0.84)` `orientation=LANDSCAPE` `screen_aligned=true` `tilt=+14.2°` `zero=+2.1°` `steer=+0.38` `throttle=DRIVE` `boost=64`
- **P1 (`veh:crusher`):** `pos=(8.2, 0.5, -4.1)` `vel=(5.1, 0.0, -1.2)` `rot=(-2°, 44°, 1°)` `hp=128/165` `std=wpn:sky_mortar(2)` `spc=spc:compactor(0)`
- **P2 (`veh:viper`):** `pos=(6.9, 0.8, -3.4)` `vel=(0.0, 0.0, 0.0)` `hp=35/90` `flags=[grabbed_in_compactor]`
- **Events (last 20):**
  - `[00:41.110] [INP] SwipeUp -> throttle=DRIVE`
  - `[00:41.840] [INP] SpecialTap -> spc:compactor`
  - `[00:41.845] [WPN] spc:compactor captured target=P2 dist=6.4m`
  - `[00:41.846] [WPN] spc:compactor grab -> crush (1300ms sim)`
  - `[00:42.196] [VFX] slow_mo_trigger scale=0.35 dur=600ms reason=compactor`
```

## 5. Pulling Device Reports via ADB (`./scripts/pull-bug-report.sh`)

When the phone is connected via USB or Wireless ADB, an AI agent (or the owner) can run:

```bash
./scripts/pull-bug-report.sh                          # release build (io.carwars.game)
./scripts/pull-bug-report.sh --package io.carwars.game.debug
```

This pulls the newest `report_*.md` and `report_*.png` from
`/sdcard/Android/data/<package>/files/bug_reports/` into local `.bug-reports/latest/` (gitignored)
so the agent can inspect both the exact event trace and the screenshot captured at the moment of
the issue. It fails with a clear message when no device or no report is found.

## 6. "Fine on desktop, wrong on the phone" — check the phone's tuning first

Desktop captures (`capture-scene.sh`) always run with the **default** tuning and a fixed 60 FPS.
The phone app keeps the owner's `TUNE` overrides in `user://tuning_overrides.json` (release and
debug apps have separate data; the release one is not readable via adb). Before suspecting the
build, the renderer or physics interpolation, compare the phone's `TUNE` values (or `COPY DIFF
JSON`) with `game/config/default_tuning.json`, and reproduce with the same override on desktop.

Case 2026-12-02: weapon pods "floated above the car" only on the owner's phone. Cause: a raised
suspension (`driving.suspension_*`) — `prototype_visual.gd` hangs the model `ride_height()` below
the body, while the mount markers were fixed to the body at positions authored for the default
ride height. Fix: the markers now follow the model (`_capture_markers`), and `ChassisPhysics`
wakes a sleeping body on every tuning change (a resting car otherwise "floats" after a reset).
Regression test: `tests/sim/test_mount_ride_height.gd`. Rule: anything attached to the car body
that must sit on the visible model has to account for the tuned ride height.

## 7. Hard crashes (app force-closes) — `crash_*.txt` + `pull-crash-report.sh`

`COPY FOR AI` captures script errors and telemetry, but a **hard crash** kills the process before
anything is written. Two layers cover it:

1. **Java/Kotlin uncaught exceptions** — the plugin installs `CrashReport.install(...)`
   (`android-plugin/.../CrashReport.kt`) in `onMainCreate`: before the process dies it writes
   `crash_<epoch_ms>.txt` (thread, device, plugin version, full stack trace) into the same
   pullable `bug_reports/` dir (newest 20 kept). Works on **release** builds. The next session's
   `COPY FOR AI` appends the newest crash file under `## Last hard crash (previous session)`.
2. **Native engine crashes** — tombstones. `./scripts/pull-crash-report.sh [--package …] [--serial …]`
   collects into `.bug-reports/crash-<ts>/`: the newest `crash_*.txt`, the newest `COPY FOR AI`
   pair, `adb logcat -b crash -d`, and `/data/tombstones` when `adb root` works (emulator). On a
   production phone run `adb bugreport <zip>` — it contains the tombstones.

Owner workflow after a force-close: relaunch the game → `COPY FOR AI` (carries the previous
crash), or just run `./scripts/pull-crash-report.sh --package io.carwars.game.debug` with the
phone connected and hand the folder to the agent.

Case 2026-12-05: a `COPY FOR AI` with **no crash section** after a force-close usually means the
installed APK **predates v0.4.0** (the plugin handler shipped there) — or the crash is native.
Reproduce with the published release APK of the suspected version on the API 37 emulator and
read `adb logcat -b crash` / the tombstone: the v0.3.3 "2P Host → Back" force-close was a native
`CowData` index `-2` SIGTRAP (mid-stack `remove_child` re-entering transport teardown), fixed by
the deferred scene swap in `SceneRouter._swap_to` (see `docs/CHANGELOG.md`).
