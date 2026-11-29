# 0014 — Godot v2 Android Plugin Packaging & Gradle Build Export

- Status: Accepted (details ADR 0013 item 3)
- Date: 2026-11-29

## Context

Godot 4.2+ uses the **v2 Android plugin** format: an editor `EditorExportPlugin` that injects AARs
and Maven dependencies into a **Gradle build** export. The v1 `.gdap` descriptor is obsolete. A
Gradle build export needs the Android build template installed in `game/android/build/`, Android SDK
and JDK paths in Godot's editor settings, and a debug keystore — none of which exist on a clean CI
runner. Version skew between the plugin's Kotlin/AGP and Godot's template causes stdlib/manifest
merge failures.

## Decision

1. **Packaging** under `game/addons/carwars_nearby/`:
   - `plugin.cfg` + `carwars_nearby_export_plugin.gd` (`EditorPlugin` registering an
     `EditorExportPlugin`): `_supports_platform` → Android only; `_get_android_libraries` →
     `bin/carwars-nearby-debug.aar` or `bin/carwars-nearby-release.aar` by the `debug` flag;
     `_get_android_dependencies` → `com.google.android.gms:play-services-nearby:<pinned>` and
     `org.jetbrains.kotlin:kotlin-stdlib:<template's Kotlin version>`.
   - Enabled in `project.godot` `[editor_plugins]`. AARs are build outputs (gitignored), produced by
     `./gradlew -p android-plugin assembleDebug assembleRelease` + a copy step in `verify.sh`.
2. **Version alignment:** `android-plugin/` uses the **same AGP, Gradle, and Kotlin versions** as the
   pinned Godot's Android build template (read from `game/android/build/config.gradle` after
   installation) and depends on `org.godotengine:godot:<.godot-version>` (`compileOnly`). The versions
   are recorded in `android-plugin/AGENTS.md`; `verify.sh` fails if they drift.
3. **SDK levels:** app `minSdk 26`, `targetSdk 36` set in the export preset; compileSdk = the
   template's value (must be ≥ targetSdk). Plugin `compileSdk` = template's value.
4. **Headless export prerequisites** (scripted in `scripts/android-env.sh`, used locally and in CI):
   - export templates for `.godot-version` installed;
   - `godot --headless --path game --install-android-build-template` (idempotent);
   - editor settings file generated with `export/android/android_sdk_path` and
     `export/android/java_sdk_path` (never rely on auto-detection);
   - debug keystore created if missing and passed via `GODOT_ANDROID_KEYSTORE_DEBUG_PATH/USER/PASSWORD`.
5. **Single native bridge:** GDScript reaches the plugin only through `game/platform/android_bridge.gd`
   (autoload `AndroidBridge`), which no-ops on desktop/headless. Plugin callbacks from Play Services
   threads are posted with `runOnRenderThread { emitSignal(...) }`; GDScript connects with
   `CONNECT_DEFERRED`.
6. **Manifest ownership & merged manifest checks** (full `verify.sh`, via `aapt2 dump xmltree` /
   `apkanalyzer`): `android:appCategory="game"` (with `tools:replace="android:appCategory"`, Android
   16 large-screen orientation exemption) and **all** Nearby/Bluetooth/Location permissions (with
   exact `maxSdkVersion` and `usesPermissionFlags="neverForLocation"`) live **exclusively** in
   `android-plugin/src/main/AndroidManifest.xml` — never in `game/export_presets.cfg` (which cannot
   express those attributes) and never in the gitignored `game/android/build/`. The merged manifest
   check asserts `appCategory="game"`, `sensorLandscape`, and the exact permission set of
   specs/networking.md § Permissions with zero merger conflicts.

## Consequences

- Debug and release APKs build identically on Mac and Ubuntu from a clean checkout.
- Engine upgrades also update plugin build versions in the same task.

## How to verify it still holds

- `./scripts/verify.sh` (full) builds both AARs, exports the debug APK, and runs the manifest checks.
