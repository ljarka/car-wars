# 2P Wireless Verification Playbook (`v1.0.0` Sign-Off)

Two-phone acceptance checklist for **Car Wars `v1.0.0`** (specs/mission.md, specs/networking.md,
T-024, T-025). Run on two physical Android phones in the same room (e.g. Nothing Phone 4a Pro +
Google Pixel 8).

## Prerequisites

- Both phones have the same release APK installed via **Obtainium** (`io.carwars.game`) or the
  same debug build (`io.carwars.game.debug`).
- Record any failure immediately with `DBG` → **`COPY FOR AI`** (3-finger tap or Pause → `COPY FOR AI`)
  and pull with `./scripts/pull-bug-report.sh` (or `./scripts/pull-crash-report.sh` after a force-close).

## 1. Permissions & OEM UX (T-024)

1. Fresh install or cleared app permissions on Phone 2.
2. Tap **2P Wireless → FIND HOST** → **Deny** wireless permissions.
   - Verify localized OEM hint appears (`Wireless permissions denied — using Wi-Fi (LAN) only`)
     with **OPEN SETTINGS** button; app does not crash and still scans LAN.
3. Tap **OPEN SETTINGS**, grant Bluetooth / Nearby permissions, return to Car Wars.
   - Verify the OEM hint clears automatically on resume.
4. Briefly toggle **Bluetooth OFF** → verify `Bluetooth is off` hint + **TURN ON BLUETOOTH** button.
   Toggle back ON.
5. On API ≤ 32 (if applicable), toggle **Location OFF** → verify `Location is off` hint + **TURN ON LOCATION**.

## 2. 1-Tap Pairing, Bandwidth Gate & Match Start

1. Phone 1 (Host): Title → **2P WIRELESS** → **HOST**.
2. Phone 2 (Guest): Title → **2P WIRELESS** → **FIND HOST**.
3. Verify Phone 1 appears in under 5 s with `Nearby` (and `Wi-Fi` if on same network) badge; tap once.
4. Both phones switch to the Garage once connected. Host: **Crusher** → **NEXT: ARENA** →
   **Rooftop Helipad** → **READY**. Guest: **Interceptor** → **READY** (no Arena Select).
   The waiting panel shows both cars + arena; **◀ CHANGE PICK** returns to the Garage.
   - Over Nearby: verify `"Optimizing connection…"` clears cleanly once upgraded to `HIGH` (or after `net.nearby_upgrade_wait_s`).
   - Match launches on Host's arena (**Rooftop Helipad**) in under 15 s from tapping 2P Wireless.

## 3. Combat, Audio, Haptics & Slow-Mo Parity (T-013b / T-025)

Play a full Best-of-3 match and verify on **both** phones:
- [ ] Guest steering feels immediate (~0 ms perceived), no rubber-banding on straight driving.
- [ ] Head-on and side rams resolve cleanly within ~300 ms; both phones feel `ram_thud` haptic.
- [ ] Standard weapons (`weapon_recoil` haptic + SFX on Guest too), `?` crates, explosive barrels,
      and breakable rooftop guardrails stay in sync.
- [ ] **Crusher Compactor grab & crush:** victim attaches smoothly to the Compactor bay, both feel
      `compactor_crunch` (4 pulses) + `spc_compactor_crush` SFX; eject launches cleanly.
- [ ] **`INCOMING!` lock warning:** targeted player hears the radar alarm beep and feels the
      `incoming_heartbeat` haptic pulse.
- [ ] **Slow-mo & KO:** first KO triggers without a visible hitch (pre-warmed); `AudioServer.playback_speed_scale`
      pitches audio down, music ducks smoothly, and both phones feel `ko_rumble`.
- [ ] **Degraded link (if induced by walking apart):** `"Connection degraded"` appears while
      degraded and clears once back in range; `COPY FOR AI` shows structured `Net diagnostics` counters.

## 4. Stall Recovery, Disconnect & 10-Cycle Soak (T-024)

1. Mid-round, press Home on Phone 2 for ~4 s, then return:
   - Verify `"Waiting for opponent..."` pauses sim (`time_scale = 1.0`) and resumes cleanly.
2. Press Home for > 9 s (or force-close Phone 2):
   - Verify Phone 1 returns cleanly to Lobby setup without hanging or crashing.
3. Run **10 consecutive connect → match → rematch** cycles (including Back to Title and re-hosting):
   - Zero stuck lobby states, zero force-closes on **Host → Back**, zero leaked endpoints.

## 5. Obtainium In-Place Upgrade Check

1. Set a custom nickname, change one `TUNE` key (e.g. `audio.music_volume_db`), and finish 1 Solo match (W/L recorded).
2. Update the app in place via **Obtainium** to the `v1.0.0` release APK.
3. Verify nickname, career W/L stats, and `TUNE` override survived the upgrade intact.
