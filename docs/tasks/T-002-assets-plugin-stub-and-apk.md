# T-002 — CC0 Kenney Kits, Kotlin Plugin Stub, Gradle Build & Headless APK Export

- **Status:** queued (after T-001)
- **Read first (context budget):** [specs/tech-stack.md](../../specs/tech-stack.md), [ADR 0003](../decisions/0003-cc0-glb-and-audio-kits.md), [ADR 0013](../decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md), `scripts/verify.sh`
- **Touch ONLY:** `game/assets/`, `game/addons/carwars_nearby/`, `game/android/` (build template), `game/export_presets.cfg`, `android-plugin/`, `scripts/verify.sh`, `specs/tech-stack.md` (target device line)

## Goal
Import CC0 Kenney `.glb` and `.ogg` kits, scaffold the `android-plugin/` Gradle module
(`CarWarsNearby` stub + haptics), install the Android Gradle build template, and wire headless
debug APK export into `./scripts/verify.sh`.

## Requirements
1. Download CC0 Kenney **Car Kit** (vehicles incl. `garbage-truck.glb`, wheels as separate nodes),
   a props kit (barrels, cones, crates), and an SFX pack into `game/assets/` + `LICENSE-ASSETS.md`.
   Record actual file names used for the 4 cars. If downloads are blocked from the CLI:
   `waiting for owner: download <kit> zip to ~/Downloads` and continue with the plugin part.
2. Android export templates for the pinned version + `godot --headless --install-android-build-template`
   (v2 Android plugins require the Gradle build). Use the SDK levels the template supports
   (`minSdk 26`; `targetSdk`/`compileSdk` = template default, recorded in tech-stack).
3. `android-plugin/` (Gradle, AGP, Kotlin 2.x, JDK 21) building `CarWarsNearby` (`GodotPlugin` v2
   stub + working `vibrateWaveform(timingsMs, amplitudes)` via `VibrationEffect` + `VIBRATE`
   permission) + JUnit smoke test + `android-plugin/AGENTS.md`; copies `.aar` & plugin config to
   `game/addons/carwars_nearby/`.
4. `game/export_presets.cfg` (`io.carwars.game`, `arm64-v8a` + `x86_64`, Gradle build on) and full
   `./scripts/verify.sh` builds the plugin and exports `build/car-wars-debug.apk`.
5. Ask the owner for the model(s) of their test phone(s); record as the performance target in
   tech-stack (`waiting for owner` allowed).

## Done when
- `./scripts/verify.sh` exits `0` and produces an installable `build/car-wars-debug.apk`.
