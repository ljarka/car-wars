# 0003 — CC0 `.glb` 3D Kits & CC0 `.ogg` Audio (Kenney) + Visible Weapon Mounts

- Status: Accepted
- Date: 2026-11-29

## Context

Godot 4 imports `.glb` (glTF 2.0) models and `.ogg` audio natively from CLI (`godot --headless --import`).
Using public-domain CC0 low-poly kits (such as Kenney Car Kit, Kenney City/Industrial Kits, and
Kenney Audio packs) gives immediate, cohesive 3D visuals and sound effects without needing Blender
or proprietary asset licenses.

## Decision

1. Use **CC0 `.glb` models** (Kenney Car Kit & modular arena kits) committed under `game/assets/`
   with a `LICENSE-ASSETS.md` attribution note.
2. Customize vehicles in Godot `.tscn` scenes using team/player shader/material overrides (so P1 and
   P2 have distinct colors even when picking the same car) and `Marker3D` attachment points
   (`HoodMount`, `RoofMount`) that display visible 3D weapon pods when a Standard or Special weapon
   is carried.
3. Use **CC0 `.ogg` SFX and music** paired with Godot `AudioStreamPlayer3D` engine RPM pitch
   modulation and `GPUParticles3D` effects.

## Consequences

- High visual appeal right from Phase 1 with zero Blender work required from AI agents.
- Small APK footprint and 60 FPS performance on mid-range Android devices.

## How to verify it still holds

- Every asset directory under `game/assets/` is covered by CC0 license documentation in
  `game/assets/LICENSE-ASSETS.md`, and `godot --headless --path game --import` succeeds cleanly.
