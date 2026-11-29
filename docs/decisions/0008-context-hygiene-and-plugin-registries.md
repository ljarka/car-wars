# 0008 — AI Context Hygiene, File-Size Limits & Plug-in Registries

- Status: Accepted
- Date: 2026-11-29

## Context

3D game projects fail with AI coding agents (Antigravity, Claude Code) when individual files or
tasks grow too large for clean context windows:
1. Godot `.tscn` / `.tres` files can balloon to 10,000+ lines if binary/float-array sub-resources
   (`PackedVector3Array` collision hulls, embedded meshes, inline textures) are saved inline.
2. Monolithic vehicle, weapon, or match scripts (`> 800` lines) force agents to read unrelated code
   and risk regressions.
3. Broad tasks touching 5 subsystems at once cause context compaction mid-task.

## Decision

1. **Hard File-Size Limits (enforced by `scripts/check-boundaries.sh`):**
   - **GDScript (`.gd`) & Kotlin (`.kt`):** max **300 lines** per file.
   - **Godot Scenes & Resources (`.tscn`, `.tres`):** max **250 lines** per file, and **forbid
     inline binary/array blobs** (`PackedByteArray`, `PoolByteArray`, inline `ArrayMesh` vertex
     dumps `> 20` lines). Reference external `.glb` files and compose arenas out of small reusable
     child `.tscn` prefabs (`barrel.tscn`, `ramp.tscn`, `crate.tscn`).
   - **Documentation indexes:** root `AGENTS.md` `< 140` lines; subsystem `<dir>/AGENTS.md` `< 60` lines.
2. **Component Composition & Plug-in Registries:**
   - Vehicles are composed of small focused scripts (`chassis_physics.gd`, `weapon_loadout.gd`,
     `damage_hull.gd`, `vehicle_vfx.gd`).
   - Every vehicle (`game/vehicles/<id>/`), standard weapon (`game/sim/weapons/<id>.gd`), Special
     (`game/sim/specials/<id>.gd`), and arena (`game/arenas/<id>/`) is self-contained and registered
     in a tiny manifest (`VehicleRegistry`, `WeaponRegistry`, `ArenaRegistry`). Adding or modifying
     one vehicle, weapon, or arena never requires reading the others.
3. **Explicit Context Budget per Task (`docs/tasks/T-XXX-*.md`):**
   - Every task touches at most **1–2 subsystems** (~3–8 files) and starts with an explicit
     **`Read first (context budget)`** list naming the exact 3–6 files the agent needs to load.

## Consequences

- Any single task executes well under 15–20% of an agent's context window — both during MVP and
  later when expanding to 10+ cars or arenas.
- If a file approaches 300 lines, splitting it into focused components is mandatory before `verify.sh`
  will pass.

## How to verify it still holds

- `./scripts/check-boundaries.sh` fails immediately if any `.gd`/`.kt` exceeds 300 lines, any
  `.tscn`/`.tres` exceeds 250 lines or contains inline mesh/byte blobs, or any `AGENTS.md` exceeds
  its cap.
