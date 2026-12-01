# T-026a — Circular Face-Cam PiP HUD (Stage 1: Local Camera & Face Crop)

- **Status:** done (Antigravity, 2026-12-01); waiting for owner: on-device front-camera & face-crop check
- **Read first (context budget):** [ADR 0020](../decisions/0020-face-cam-pip-hud.md), `android-plugin/AGENTS.md`, `game/platform/AGENTS.md`, `game/ui/hud/AGENTS.md` (or `game/ui/AGENTS.md`)
- **Touch ONLY:** `android-plugin/`, `game/platform/android_bridge.gd`, `game/ui/hud/face_cam_pip.*`, `game/core/face_cam_mode.gd`, `scripts/check-manifest.sh` (+ shared files: tuning JSONs, `strings.csv`, `game/tests/`)

## Goal
Ship Stage 1 of the Face-Cam PiP (ADR 0020): a single circular front-camera widget in the top-left
HUD corner that smoothly tracks and crops the player's face at 15 FPS with subtle retro styling
and horizontal swipe toggling (`SELF ↔ OFF`).

## Requirements
1. **Android plugin (`android-plugin/`):** add CameraX front-camera capture at low res (`320×240`,
   capped at `facecam.target_fps`, default `15`), lightweight/hardware face detection, smoothed
   square crop (`128×128`), optional roll counter-rotation (`facecam.level_horizon`), and fallback
   to last-good → centered crop when no face is found.
2. **Lazy permission & manifest:** declare `CAMERA` and `<uses-feature android:name="android.hardware.camera.front" android:required="false" />` in `android-plugin/src/main/AndroidManifest.xml`; request `CAMERA` only when the user enables Face-Cam. Expose `hasCameraPermission()`, `requestCameraPermission()`, `startFaceCam(fps, quality, levelHorizon)`, `stopFaceCam()`, and `face_cam_frame(jpeg_bytes)` via `AndroidBridge` (with a deterministic mock frame generator on desktop/headless).
3. **HUD widget (`face_cam_pip.tscn`/`.gd` + shader):** top-left safe area, circular mask, P1/P2
   ring color, subtle 1970s warm grade + scanlines (`facecam.retro_fx_strength`), brief hit flash
   on `hit_confirmed` for own car. Swipe left/right cycles `SELF ↔ OFF` (collapsed corner tab when
   `OFF`, plus Pause toggle). Consumes touch only inside its bounds.
4. **Local tuning (`facecam.*`):** add all ADR 0020 `local`-scope keys to `default_tuning.json` +
   `tuning_schema.json`.
5. **Tests & capture:** unit tests for `face_cam_mode.gd` (swipe cycling, Solo vs 2P) and Kotlin
   face-crop smoothing math; `capture-scene.sh` showing the circular PiP in HUD (compared with
   `docs/screenshots/look-target/`).

## Done when
- `./scripts/verify.sh` green (incl. Kotlin plugin tests, manifest check, unit tests, APK export),
  captured HUD PNG inspected, and on-device smoke check noted (`waiting for owner` if no phone).
