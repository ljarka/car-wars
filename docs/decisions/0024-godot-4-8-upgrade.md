# 0024 — Engine upgrade to Godot 4.8

- Status: Proposed (branch `chore/godot-4.8`; accepted when the owner merges it)
- Date: 2026-12-22

## Context

The project was pinned to `4.6.3-stable` (T-001, ADR 0013). Godot `4.8-stable` was released on
2026-12-10 and the owner asked to move the project to it on a separate branch.

## Decision

1. `.godot-version` = `4.8-stable`; `config/features` in `project.godot` says `4.8`.
2. Android toolchain follows the 4.8 build template: AGP `8.13.2`, Gradle `8.14.5`,
   `org.godotengine:godot:4.8.0.stable`. Kotlin, SDK, NDK, JDK and Nearby are unchanged.
3. macOS editor zips are per architecture since 4.8 (`install-godot.sh`).
4. Code adapted to 4.8 behaviour:
   - `ZIPPacker` now writes parent directory entries; `ArenaPackArchive` skips exactly `assets/`.
   - Per-instance `Explosion` particle materials leaked a shader at headless exit; the three are
     now built once and shared.
5. One engine-noise entry: `EditorSettings not instantiated yet` at the end of an Android export
   (https://github.com/godotengine/godot/issues/126006).

## Consequences

- After switching branches, run `./scripts/android-env.sh` (it rebuilds `game/android/build`);
  Godot re-imports `game/.godot` by itself.
- Not yet verified: physical phones, 2P on two devices, CI on Linux.

## How to verify it still holds

`./scripts/verify.sh` (version pin, template version alignment, tests, APK export).
