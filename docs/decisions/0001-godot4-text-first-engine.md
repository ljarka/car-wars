# 0001 — Godot 4 (Statically Typed GDScript + Plain-Text Scenes) + Kotlin Android Plugin

- Status: Accepted (amended by 0013, 0014; revised 2026-11-29: exact version pin, `.uid`/`.import` files)
- Date: 2026-11-29

## Context

Car Wars is an Android 3D vehicular combat game built primarily by AI coding agents (Antigravity,
Claude Code) targeting a fast, visually polished MVP.

Alternatives evaluated with the owner:
1. **Kotlin + libGDX 3D:** Pure Gradle build, but lacks a modern 3D scene/particle/lighting pipeline
   and requires hand-building 3D engine plumbing. Rejected by the owner in favor of a modern 3D engine.
2. **Kotlin + SceneView (Google Filament):** Modern PBR renderer, but only a viewer — lacks 3D
   physics, spatial audio, camera spring-arms, and GPU particle systems.
3. **Unity (C#):** Heavy multi-GB GUI editor and opaque GUID-based `.unity`/`.prefab` files that
   hinder AI agents and CLI-first workflows.
4. **Godot 4.x + small Kotlin Android plugin:** Complete 3D engine (`RigidBody3D`, `SpringArm3D`,
   `GPUParticles3D`, native `.glb` import, 3D audio, UI, CSV i18n) where **every scene (`.tscn`),
   resource (`.tres`), and script (`.gd`) is clean human-readable text**, paired with first-class
   `godot --headless` CLI execution and a small Kotlin Godot v2 Android plugin (`android-plugin/`).

## Decision

1. Build Car Wars in **Godot 4** (`game/`) using **strictly typed GDScript 2.0** and plain-text
   `.tscn`/`.tres` files, plus a lightweight **Kotlin + Gradle Godot v2 Android plugin**
   (`android-plugin/`, packaging rules in ADR 0014).
2. **Exact engine pin.** Minimum is Godot **4.5** (ADR 0013; built-in Jolt Physics, 3D physics interpolation,
   `.uid` files, `--install-android-build-template`). T-001 sets one **explicit patch-level** version
   in **`.godot-version`** at the repo root (for example `4.6.1-stable`) and the project does not
   auto-follow newer patches. Local installs, CI, export templates, and the
   `org.godotengine:godot` Maven artifact used by `android-plugin/` must all match that file exactly;
   `verify.sh` fails on mismatch. Any upgrade is a dedicated task + ADR.
3. **Generated sidecar files are source.** `*.uid` (Godot ≥ 4.4) and `*.import` files are committed.
   `game/.godot/` stays ignored.

## Consequences

- AI agents create and edit scripts, scenes, vehicles, arenas, UI, and tests as text without the
  Godot GUI. If the editor is ever opened and re-saves a file, the diff is reviewed like code.
- An agent that creates a new `.gd`/`.tscn` must run `verify.sh --quick` (which imports the project)
  and commit the generated `.uid`/`.import` files in the same commit.
- Requires Godot (exact version) + matching Android export templates, the JDK version the pinned
  Android build template declares (`javaVersion` in `config.gradle`; 17 for Godot 4.5), Android SDK.
- The pinned editor binary is installed by `scripts/install-godot.sh` (official release zip for
  `.godot-version` into `~/.local/share/carwars-godot/<version>/`, same script in CI). Homebrew's
  `godot` cask always tracks the latest release and cannot hold a pin.

## How to verify it still holds

- `./scripts/verify.sh` compares `godot --version` with `.godot-version`, imports headlessly, and fails
  if the import leaves untracked `*.uid` / `*.import` files.
