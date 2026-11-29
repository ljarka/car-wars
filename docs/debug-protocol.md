# AI Debug Overlay & Bug-Report Protocol (`FlightRecorder`)

Because 3D physics, gyroscope feel, aim-assist, and room-scale wireless sync happen in real time on
physical phones, **Car Wars** includes a built-in **Flight Recorder & Debug Overlay** (inspired by
`compose-cast`'s `admin:…` reference IDs) so the owner can hand an AI agent exact telemetry in one tap.

## 1. Activating Debug Mode

- **In Settings:** Toggle `AI Debug Overlay (DBG)` on/off (persisted in `user://profile.json`).
- **Quick Gesture in any screen/battle:** **3-finger tap** on Android screen while "Debug gestures" is enabled in
  Settings (default on for builds `< v1.0.0`), or **`F3`** on desktop Mac.
- When active, a compact semi-transparent `DBG` pill appears in the top-left/top-center margin;
  tapping `DBG` expands/collapses the live telemetry panel and exposes the **`COPY FOR AI`** button
  (also accessible anytime from the **Pause** menu during a match).

## 2. Canonical Reference IDs

Every UI screen, HUD widget, vehicle, weapon, and arena has a unique grep-friendly string ID stored
directly in its `.tscn`/`.gd` script so an AI agent can jump straight to the exact file:

| Prefix | Examples | Where it lives |
|---|---|---|
| `ui:*` | `ui:title`, `ui:garage`, `ui:arena_select`, `ui:lobby.nearby`, `ui:results`, `ui:settings` | `game/ui/` |
| `hud:*` | `hud:hp_p1`, `hud:boost_bar`, `hud:std_weapon`, `hud:special_btn`, `hud:missile_alarm`, `hud:edge_arrow` | `game/ui/battle_hud.tscn` |
| `veh:*` | `veh:crusher`, `veh:interceptor`, `veh:bruiser`, `veh:viper` | `game/vehicles/` |
| `wpn:*` | `wpn:sky_mortar`, `wpn:homing_missile`, `wpn:rocket_salvo`, `wpn:autocannon`, `wpn:mine` | `game/sim/weapons/` |
| `spc:*` | `spc:compactor`, `spc:twin_plasma`, `spc:bass_quake`, `spc:swarm_storm` | `game/sim/specials/` |
| `arena:*` | `arena:desert_canyon`, `arena:scrapyard_ring`, `arena:rooftop_helipad` | `game/arenas/` |

## 3. `FlightRecorder` Ring Buffer (`game/core/flight_recorder.gd`)

- Keeps the **last 150 structured events** in a pre-allocated circular buffer (zero per-frame heap churn).
- Event categories:
  - `[INP]` — gesture recognized (`SwipeUp`, `DoubleSwipeUp`, `SwipeDown`, `RightTap`, `SpecialTap`), gyro re-zeroed.
  - `[PHY]` — car-to-car ram (`rel_speed`, `dmg`), ramp launch, upside-down auto-righting, rooftop fall-off (`-35 HP`), anomaly warning (e.g. `speed > 60 m/s` or `NaN` guard).
  - `[WPN]` — weapon/special fired (`id`, `aim_assist_deg`, `lock_target`, `scatter_m`), hit confirmed, crate collected, compactor grab/crush/release.
  - `[VFX]` — slow-mo triggered/ended (`time_scale`, `reason`), barrel/guardrail destroyed (`prop_id`).
  - `[NET]` — transport state change (`Nearby` / `LAN`), Nearby bandwidth quality change, RTT sample, packet gap `> 150 ms`,
    snapshot out-of-order, Guest prediction correction `> 1 m` / hard snap.
  - `[ERR]` — any script warning, missing resource, or permission denial.

## 4. One-Tap `"COPY FOR AI"` Diagnostic Bundle

Tapping **`COPY FOR AI`** opens quick optional category chips (`Physics/Controls`, `Weapon/Special`,
`Camera/SlowMo`, `Network/2P`, `UI/Visual`) and immediately:

1. **Copies a structured Markdown snippet to the phone/OS clipboard** (`DisplayServer.clipboard_set`), ready to paste into chat (WhatsApp/Telegram/Mac Universal Clipboard/Antigravity/Claude Code).
2. **Saves the full report + a PNG viewport screenshot** on the device under `user://bug_reports/report_<YYYYMMDD_HHMMSS>.md` and `.png`.

### Clipboard Snippet Format

```markdown
### Car Wars Diagnostic Report
- **Version:** 0.1.0 (`a1b2c3d`) | **Device:** Pixel 8 (Android 16) | **FPS:** 59.7 (`16.7 ms`)
- **Screen / Arena:** `ui:battle` / `arena:rooftop_helipad` | **Round:** 2/3 (`01:18` left) | **TimeScale:** `0.35` (`compactor`)
- **Mode:** `2P_NEARBY (HOST)` | **RTT:** `19 ms` | **Category:** `Weapon/Special`
- **Input:** `gyro_raw=+14.2°` `gyro_zero=+2.1°` `steer=+0.38` `throttle=DRIVE` `boost=64`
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
./scripts/pull-bug-report.sh
```

This pulls the newest `report_*.md` and `report_*.png` from the Android app's `files/bug_reports/`
into local `.bug-reports/latest/` (gitignored) so the agent can inspect both the exact event trace
and the exact screenshot captured at the moment of the issue.
