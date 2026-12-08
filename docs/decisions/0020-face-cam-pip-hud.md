# 0020 — Circular Face-Cam PiP HUD (Local & 2P Opponent)

- Status: Accepted (owner request, 2026-12-01)
- Date: 2026-12-01

## Context

Car Wars is a room-scale 2-player vehicular combat game with slow-mo knockouts, rams, and the
Crusher Compactor. Seeing the player's or opponent's live facial reaction in a small circular
picture-in-picture (PiP) widget in the top-left corner amplifies the party-duel feel.

Constraints:
- Players steer by tilting the phone in landscape (`sensor_landscape`), so the face moves and tilts
  in the front-camera frame.
- The top-left HUD already hosts the P1 HP bar and sits near the left touch zone; the widget must
  not obscure HP or steal driving/fire touches outside its circle.
- 2P multiplayer runs over Nearby Connections (Wi-Fi Direct or Bluetooth) and LAN ENet
  (ADR 0004, ADR 0012). Camera frames must **never** add latency or starve gameplay inputs/snapshots.
- Camera access requires a runtime `CAMERA` permission and raises privacy expectations in 2P.

## Decision

1. **Single circular PiP in top-left corner.** One circular camera widget sits in the top-left HUD
   safe area (tucked cleanly beside/below the P1 HP bar, never overlapping touch controls).
2. **Swipe left / right to cycle modes.** Swiping horizontally on the circle cycles:
   - **2P:** `SELF → OPPONENT → OFF` (wrap-around in both directions).
   - **Solo:** `SELF ↔ OFF`.
   - **Tap** (amended 2026-12-08, owner request): flips `OPPONENT ↔ SELF` in 2P; 2P starts on
     the **opponent's** camera. Swipe threshold is 64 px so a tap is never read as a swipe, and
     Android's touch→mouse duplicate (`DEVICE_ID_EMULATION`) is ignored so one tap = one flip.
   - When `OFF`, the circle collapses into a small, low-opacity camera tab in the same corner
     (swipe or tap to restore; also toggleable in Pause / Settings).
   - Touch events are consumed **only** when starting inside the circle/tab; drags outside pass
     through to gameplay controls (`PlayerInputController`).
3. **Face-centered crop & 15 FPS target.** The Kotlin Android plugin (`CarWarsNearby`, ADR 0014)
   captures the front camera via CameraX at low resolution (e.g. `320×240`) with hardware/lightweight
   face detection, tracks the primary face with exponential smoothing, optionally counter-rotates
   for device tilt (`facecam.level_horizon`), and crops a `128×128` square at up to `15 FPS`
   (`facecam.target_fps`). If no face is detected briefly, it holds the last crop before falling
   back to a centered crop. Desktop/headless builds use a deterministic mock feed in `AndroidBridge`.
4. **Light retro stylization (ADR 0016).** The HUD circle applies a lightweight shader matching
   the 1970s look: P1/P2 car-color ring border, subtle warm grade + faint scanlines/vignette
   (`facecam.retro_fx_strength`), and a brief static/red flash on `hit_confirmed` for the shown
   player.
5. **Lazy permission & asymmetric 2P privacy.** `CAMERA` is declared in
   `android-plugin/src/main/AndroidManifest.xml` (required=false hardware feature) and requested
   lazily only when the player first enables Face-Cam. Sharing in 2P (`facecam.share_in_2p`) is
   **asymmetric**: a player may disable sending their own feed while still viewing the opponent's
   feed if the opponent shares theirs. When the opponent is not sharing, `OPPONENT` shows a
   stylized static/no-signal avatar.
6. **Non-interfering 2P stream & adaptive FPS step-down.**
   - New fast/droppable binary packet `0x03` (`FaceCamFramePacket`: `u8 type`, `u32 match_id_hash`,
     `u16 frame_seq`, `u16 jpeg_len`, JPEG bytes — `128×128` @ quality `~60`, capped at `≤ 8 192 B`).
   - Strictly lower priority than gameplay: on LAN sent on an unreliable channel; on Nearby sent
     **only** when `in_flight == 0` and RTT is healthy, otherwise dropped silently.
   - Under bandwidth pressure or Bluetooth-only Nearby links, the sender steps down FPS gracefully
     (`15 → 8 → 4 → 2 FPS`) instead of cutting off, and steps back up once RTT/drops recover.
7. **Local tuning keys (`facecam.*`, scope `local`).** `facecam.enabled`, `facecam.share_in_2p`,
   `facecam.target_fps` (15), `facecam.jpeg_quality` (60), `facecam.size_dp` (72),
   `facecam.crop_smoothing`, `facecam.level_horizon`, `facecam.retro_fx_strength`.
8. **Two-stage implementation.**
   - **Stage 1 (`T-026a`):** Local Face-Cam PiP (Kotlin CameraX + face crop, `AndroidBridge`,
     circular retro HUD widget, swipe cycling `SELF ↔ OFF`, mock feed for desktop/tests).
   - **Stage 2 (`T-026b`):** 2P Opponent Face-Cam (packet `0x03`, low-priority transport,
     asymmetric privacy toggle, `SELF → OPPONENT → OFF`, adaptive FPS degradation, loopback test).

## Consequences

- `android-plugin/` gains CameraX dependencies and `android.permission.CAMERA` (manifest check in
  `scripts/check-manifest.sh` updated to allow it while keeping `android.hardware.camera.front`
  `required="false"` so devices without a front camera still install).
- Gameplay netcode remains isolated: Face-Cam never touches `Authority` or `SnapshotState` — it
  is purely presentation + a droppable side-channel on `MatchTransport`.
- Because `facecam.*` keys are `local` scope, they never affect `sim_schema_hash` or 2P sync.

## How to verify it still holds

- Stage 1 (`T-026a`): unit tests for swipe mode FSM & crop smoothing, `capture-scene.sh` of the
  retro-styled circular PiP in HUD, Kotlin unit tests for crop math, and on-device check.
- Stage 2 (`T-026b`): `NetCodecFaceCam` round-trip & size cap test, adaptive FPS ladder unit test,
  and `test_loopback_facecam.gd` proving zero impact on gameplay snapshot/input delivery under
  simulated packet drop and latency.
