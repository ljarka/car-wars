# android-plugin

## Scope
Kotlin Godot **v2** Android plugin `CarWarsNearby` (ADR 0014): haptics, external files dir,
multicast lock, display rotation; Nearby Connections in T-009. Owns the **complete** permission
manifest (specs/networking.md §6). Built into `carwars-nearby-{debug,release}.aar`, copied by
`scripts/verify.sh` to `game/addons/carwars_nearby/bin/` (gitignored).

## Files
- `src/main/AndroidManifest.xml` — Nearby/BT/Location/Wi-Fi + `CAMERA` permissions + v2 meta-data.
- `src/main/java/io/carwars/nearby/CarWarsNearbyPlugin.kt` — the `GodotPlugin`.
- `src/main/java/io/carwars/nearby/Waveform.kt` — pure waveform validation.
- `src/main/java/io/carwars/nearby/FaceCropMath.kt` — pure smoothed face-centered square crop math.
- `src/main/java/io/carwars/nearby/FaceCamController.kt` — Camera2 front-cam + hardware face detect → 128×128 JPEG.
- `src/main/java/io/carwars/nearby/QrDecoder.kt`, `QrScannerController.kt`, `QrScannerOverlay.kt`, `PluginSignals.kt` — Camera2 rear-cam + ZXing QR scanner overlay.
- `src/main/java/io/carwars/nearby/NearbyPermissions.kt`, `NearbyController.kt`, `NearbyErrorMapper.kt`, `AndroidSystemChecks.kt` — Nearby `P2P_POINT_TO_POINT` + in-flight backpressure, generation guards, OEM/GMS checks (T-009, T-024).
- `src/main/java/io/carwars/nearby/CrashReport.kt` — uncaught-exception handler writes `crash_<ts>.txt`
  into the pullable `bug_reports/` dir before the process dies (docs/debug-protocol.md §7).
- `src/test/.../WaveformTest.kt`, `FaceCropMathTest.kt`, `NearbyPermissionsTest.kt`, `NearbyErrorMapperTest.kt`, `CrashReportTest.kt`, `QrDecoderTest.kt` — JUnit 5.
- `build.gradle`, `settings.gradle`, `gradle.properties` (all versions), Gradle wrapper copied
  from the build template.

## Public API
Godot singleton `CarWarsNearby` (use only via `AndroidBridge`): `getPluginVersion()`,
`hasVibrator()`, `vibrateWaveform(int[] timingsMs, int[] amplitudes, int repeat)`,
`cancelVibration()`, `getExternalFilesDir()`, `acquireMulticastLock()`, `releaseMulticastLock()`,
`getDisplayRotation()`, `hasCameraPermission()`, `requestCameraPermission()`, `hasFrontCamera()`,
`startFaceCam(fps, jpegQuality, smoothing)`, `stopFaceCam()`, `updateFaceCamConfig(...)`,
`getNearbyAvailability()`, `openAppSettings()`, `openLocationSettings()`, `setNearbyMaxInFlight(n)`,
`hasQrScanner()`, `startQrScan()`, `cancelQrScan()`.
Signals: `camera_permission_result(bool)`, `face_cam_frame(ByteArray)`, `app_resumed()`,
`qr_scanned(String)`, `qr_scan_cancelled()`, `qr_scan_error(String)` (emitted via `runOnRenderThread`).

## Versions (from the Godot 4.8 build template `config.gradle`; verify.sh fails on drift)
- AGP `8.13.2`, Gradle `8.14.5`, Kotlin `2.1.21`, compileSdk/targetSdk `36`, buildTools `36.1.0`,
  NDK `29.0.14206865`, JDK `17`; `org.godotengine:godot:4.8.0.stable` (`compileOnly`).
- `play-services-nearby:19.3.0` — newest release whose Kotlin metadata Kotlin 2.1 can read
  (19.4.0 needs 2.3, 19.5.x needs 2.4). Re-check on every engine upgrade.

## Tests
- `./gradlew -p android-plugin test assembleDebug assembleRelease` (part of full `verify.sh`).
- `scripts/check-manifest.sh` on the exported APK (permissions, `appCategory`, orientation).
