# T-002 — CC0 Kenney Kits, Kotlin v2 Plugin Stub, Gradle Build Environment & APK Export

- **Status:** done (2026-12-02) — owner confirmed APK install; test phones: Nothing Phone 4a Pro, Pixel 6 (everything else done 2026-11-30)
- **Read first (context budget):** [specs/tech-stack.md](../../specs/tech-stack.md), [ADR 0003](../decisions/0003-cc0-glb-and-audio-kits.md), [ADR 0013](../decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md), [ADR 0014](../decisions/0014-godot-v2-android-plugin-and-gradle-build.md), [docs/release-and-obtainium.md](../release-and-obtainium.md) §1, `scripts/verify.sh`
- **Touch ONLY:** `game/assets/`, `game/addons/carwars_nearby/`, `game/platform/`, `game/export_presets.cfg`, `android-plugin/`, `scripts/verify.sh`, `scripts/android-env.sh`, `scripts/check-manifest.sh`, `scripts/check-boundaries.sh` (ADR 0003 asset-listing rule), `scripts/install-godot.sh`, `scripts/lib/`, `game/ui/boot_placeholder.*` (rotation + vibration readout), `game/tests/` (bridge test, `.gdignore` skip), `specs/tech-stack.md` (SDK + target device lines), shared files (ADR 0008)

## Goal
Assets in, Android toolchain reproducible from a clean checkout: v2 plugin stub, `AndroidBridge`,
Gradle build template, two export presets, and a debug APK export checked by `verify.sh`.

## Requirements
1. CC0 Kenney **Car Kit** (incl. garbage truck, wheels as separate nodes), a props kit (barrels,
   cones, crates), and an SFX pack into `game/assets/` + `LICENSE-ASSETS.md` (source URL, version,
   license); commit `.import` files. Record the 4 car file names in `game/assets/AGENTS.md`. If CLI
   downloads are blocked: `waiting for owner: download <kit> zip to ~/Downloads`, continue with the rest.
2. `scripts/android-env.sh` (ADR 0014 item 4): export templates for `.godot-version` (reuse
   `./scripts/install-godot.sh --templates`, already SHA-512 checked, from T-001), build template
   install, `sdkmanager` install of the exact platform / build-tools / NDK named in the template's
   `config.gradle`, JDK major-version check against the template's `javaVersion`, generated editor
   settings (SDK/JDK paths), debug keystore + env vars.
3. `android-plugin/`: AGP/Gradle/Kotlin/JDK versions **taken from the installed build template** and
   recorded in `android-plugin/AGENTS.md`; `compileOnly org.godotengine:godot:<mapped version>`;
   `CarWarsNearby` `GodotPlugin` with working `vibrateWaveform`, `getExternalFilesDir`,
   `acquireMulticastLock` / `releaseMulticastLock`, `getDisplayRotation` (orientation lock,
   ADR 0011); `android-plugin/src/main/AndroidManifest.xml` declares the **complete permission
   set** of specs/networking.md §6 (normal + Bluetooth/Location/Nearby with `maxSdkVersion` /
   `neverForLocation`) — never in gitignored `game/android/build/`, and **no `appCategory`** here
   (export preset, item 6); the `play-services-nearby` dependency is already declared by the
   export plugin so the manifest merge is proven now; JUnit smoke test; debug + release AARs.
4. `game/addons/carwars_nearby/plugin.cfg` + `carwars_nearby_export_plugin.gd` (`EditorExportPlugin`:
   AAR by debug flag, Maven deps; **no `.gdap`**), enabled in `project.godot` `[editor_plugins]`.
5. `game/platform/android_bridge.gd` (autoload `AndroidBridge`): typed wrappers that no-op on
   desktop/headless; signals connected `CONNECT_DEFERRED`; unit test of the no-op path.
6. `game/export_presets.cfg`: `Android` (release, `io.carwars.game`, "Car Wars") and `Android Debug`
   (`io.carwars.game.debug`, "Car Wars DEV"); Gradle build on, `arm64-v8a` + `x86_64`, `minSdk 26`,
   `targetSdk 36` if supported (else template default), `sensor_landscape`,
   `package/app_category = Game`, immersive mode, `exclude_filter="tests/*"`; release keystore fields left empty so
   `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars apply; Nearby/BT/Location permissions are **never**
   added here (owned exclusively by `android-plugin/src/main/AndroidManifest.xml`, ADR 0014).
7. Full `verify.sh`: builds AARs, copies them to `addons/carwars_nearby/bin/`, exports
   `build/car-wars-debug.apk`, runs `scripts/check-manifest.sh` (`appCategory="game"`,
   `sensorLandscape`, expected permission set **per preset** — Godot adds `INTERNET` to debug
   exports itself — package name, zero merger conflicts, no `tests/` files in the APK).
8. Ask the owner for test phone model(s) → tech-stack (`waiting for owner` allowed).

## Done when
- From a clean clone: `./scripts/android-env.sh && ./scripts/verify.sh` exits `0` and produces an
  installable `build/car-wars-debug.apk`. **Owner step** (`waiting for owner` allowed): install it;
  the placeholder scene shows the display rotation and vibrates on tap.

## Hand-off notes (2026-11-30)
- **Waiting for owner:** test phone model(s), and install `build/car-wars-debug.apk` once (rotation
  readout + tap vibration).
- Kenney kits imported 2026-11-30 from owner-downloaded zips (kenney.nl answers `403` to CLI):
  GLB + `Textures/colormap.png` + `.ogg` only. Car models and per-kit scale notes are in
  `game/assets/AGENTS.md`; `tests/capture/kenney_preview.tscn` renders them (checked by eye).
- Verified on the emulator (API 37, arm64): app launches landscape + immersive, plugin initialises,
  rotation readout `90°` matches the system, one tap = one waveform vibration in `dumpsys`.
- Template 4.6.3: targetSdk/compileSdk **36**, JDK 17, AGP 8.6.1, Kotlin 2.1.21, NDK 29.
  `play-services-nearby` pinned to **19.3.0**: 19.4.0/19.5.x carry Kotlin 2.3/2.4 metadata that the
  template's Kotlin 2.1 cannot read.
- `--install-android-build-template` only works together with `--export-*` (alone it runs the
  editor forever); `android-env.sh` unpacks `android_source.zip` itself.
- Headless Android export needs `rendering/textures/vram_compression/import_etc2_astc=true` and a
  project icon; without ETC2/ASTC the export fails with an **empty** configuration error.
- Godot 4.6 writes `screenOrientation=userLandscape` (11) for `sensor_landscape`;
  `check-manifest.sh` accepts 6 or 11. `play-services-nearby` adds `ACCESS_NETWORK_STATE`.
- The debug APK is ~160 MB (unstripped debug engine libs for two ABIs); the release size is checked in T-003.
