# 0003 — CC0 `.glb` 3D Kits & CC0 `.ogg` Audio (Kenney) + Visible Weapon Mounts

- Status: Accepted (amended by 0016: shared look, more CC0 sources, look-target gate)
- Date: 2026-11-29

## Context

Godot 4 imports `.glb` (glTF 2.0) models and `.ogg` audio natively from the CLI
(`godot --headless --import`). Public-domain CC0 low-poly kits (Kenney Car Kit, Kenney City /
Industrial kits, Kenney audio packs) give immediate, cohesive visuals and sound without Blender or
proprietary licenses.

## Decision

1. Use **CC0 `.glb` models** committed under `game/assets/` with `game/assets/LICENSE-ASSETS.md`
   listing every pack, its source URL, version/date, and license. Their `.import` files are committed
   too (ADR 0001).
2. Customize vehicles in `.tscn` scenes with P1/P2 material overrides (distinct colors in mirror
   matches) and `Marker3D` attachment points (`HoodMount`, `RoofMount`, `CompactorBay`) that show
   visible weapon pods.
3. Collision for terrain/props comes from primitive shapes (`BoxShape3D`, `CylinderShape3D`,
   `CapsuleShape3D`) or from `.glb` import settings — never from inline `ConcavePolygonShape3D` /
   `ConvexPolygonShape3D` data in `.tscn` (ADR 0008 blob rule).
4. Use **CC0 `.ogg` SFX and music** with `AudioStreamPlayer3D` (engine RPM pitch modulation) and
   `GPUParticles3D` effects.

## Consequences

- High visual appeal from Phase 1 with zero Blender work.
- Small APK footprint; 60 FPS on mid-range Android devices.
- Exact Kenney file names are verified when the packs are imported (T-002) and recorded in
  `game/assets/AGENTS.md`; specs refer to logical vehicle IDs, not file names.

## How to verify it still holds

- Every directory under `game/assets/` is listed in `LICENSE-ASSETS.md`; `check-boundaries.sh`
  fails on an unlisted asset directory; `godot --headless --path game --import` succeeds cleanly.
