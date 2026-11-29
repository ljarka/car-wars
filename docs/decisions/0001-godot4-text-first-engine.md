# 0001 — Godot 4 (Statically Typed GDScript + Plain-Text Scenes) + Kotlin Android Plugin

- Status: Accepted (amended by 0013)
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
   `godot --headless` CLI execution and a ~200-line Kotlin Godot v2 Android plugin (`android-plugin/`)
   for Google Nearby Connections.

## Decision

Build Car Wars in **Godot 4.3+ / 4.4** (`game/`) using **strictly typed GDScript 2.0** and plain-text
`.tscn`/`.tres` files, accompanied by a lightweight **Kotlin + Gradle Godot v2 Android plugin**
(`android-plugin/`) for Android-specific Nearby Connections and `TYPE_GAME_ROTATION_VECTOR` sensors.

## Consequences

- AI agents can create and edit scripts, 3D scenes, vehicles, arenas, UI, and tests directly as text
  files without ever needing manual clicks in the Godot GUI.
- `godot --headless` compiles/type-checks all GDScript and runs automated tests in seconds.
- Requires Godot 4 + Android export templates alongside JDK 21 + Android SDK.

## How to verify it still holds

- `./scripts/verify.sh` runs `godot --headless` import/type-check/tests, builds `android-plugin/`,
  and exports the debug Android APK without GUI interaction.
