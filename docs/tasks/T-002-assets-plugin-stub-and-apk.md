# T-002 — CC0 Kenney Kits, Kotlin Plugin Stub & Headless APK Export

- **Status:** queued (after T-001)
- **Read first (context budget):** [specs/tech-stack.md](../../specs/tech-stack.md), [ADR 0003](../decisions/0003-cc0-glb-and-audio-kits.md), `scripts/verify.sh`
- **Touch ONLY:** `game/assets/`, `game/addons/carwars_nearby/`, `game/export_presets.cfg`, `android-plugin/`, `scripts/verify.sh`

## Goal
Import CC0 Kenney `.glb` Car/Prop kits & `.ogg` SFX, scaffold the `android-plugin/` Gradle module
(`CarWarsNearby` stub), and wire headless Android debug APK export into `./scripts/verify.sh`.

## Requirements
1. Download/import CC0 Kenney Car Kit `.glb` meshes (including `garbage-truck.glb`, muscle coupe, off-road pickup, buggy, cones/barrels) and Kenney `.ogg` SFX into `game/assets/` + `LICENSE-ASSETS.md`.
2. Ensure Godot Android export templates are installed for the active Godot 4 version.
3. Create `android-plugin/` (Gradle 9, AGP 9, Kotlin 2.x, JDK 21, `minSdk 26`, `compileSdk 37`) building `CarWarsNearby` (`GodotPlugin` v2 stub + working `vibrateWaveform(timingsMs, amplitudes)` via Android `VibrationEffect` & `VIBRATE` manifest permission) + JUnit smoke test + `android-plugin/AGENTS.md`, copying `.aar` & `.gdap` to `game/addons/carwars_nearby/`.
4. Add `game/export_presets.cfg` (`io.carwars.game`, `arm64-v8a` + `x86_64`) and extend `./scripts/verify.sh` (full mode) to build `android-plugin` and export `build/car-wars-debug.apk`.

## Done when
- `./scripts/verify.sh` exits `0` and produces an installable `build/car-wars-debug.apk`.
