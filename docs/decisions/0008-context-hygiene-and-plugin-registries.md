# 0008 — AI Context Hygiene, File-Size Limits, Shared Files & Plug-in Registries

- Status: Accepted (revised 2026-11-29 after pre-T-001 audit: blob rule by length, shared files, Public API)
- Date: 2026-11-29

## Context

3D game projects fail with AI agents when files or tasks grow too large for clean context windows:
1. `.tscn` / `.tres` files balloon when meshes, collision hulls, or textures are saved inline.
2. Monolithic scripts (`> 800` lines) force agents to read unrelated code.
3. Broad tasks touching 5 subsystems cause context compaction mid-task.
4. Strict "touch only" lists that omit shared registration files (autoloads, input map, strings)
   force agents to either break the rule or leave features unwired.
5. Agents told "do not scan the repo" still need the *interfaces* of earlier work.

## Decision

1. **Hard file-size limits (`scripts/check-boundaries.sh`):**
   - `.gd` / `.kt`: max **300 lines**.
   - `.tscn` / `.tres`: default max **250 lines**. Allowlisted **root composition scenes** may be up
     to **400 lines** when they contain no inline blobs and only compose sub-scenes (allowlist owned
     by `check-boundaries.sh`).
   - **Blob rule (by size, not type):** in `.tscn`/`.tres`, any `Packed*Array(...)` or `Array(...)`
     literal with **more than 64 elements**, any `ArrayMesh` with inline `_surfaces`, any inline
     `Image`/texture data, and any `ConcavePolygonShape3D`/`ConvexPolygonShape3D` with inline points
     fails the check. Short animation tracks (`PackedFloat32Array` keys) are fine.
   - Root `AGENTS.md` `< 140` lines; subsystem `<dir>/AGENTS.md` `< 60` lines.
   - Files expected to grow are split **in the spec**, before implementation (e.g. `chassis_physics`,
     net sessions, HUD sub-scenes).
2. **Arenas are data:** each arena = `game/arenas/<id>/layout.json` (props, pads, spawns, waypoints)
   + a small `<id>.tscn` (environment, lighting, terrain primitives), assembled by the shared
   `game/arenas/arena_builder.gd`. `.json` files are not line-capped but are schema-validated.
3. **HUD and menus are composed of sub-scenes** (`hud_hp_bar.tscn`, `hud_weapon_card.tscn`, …), each
   `≤ 250` lines; root composition scenes can use the allowlisted 400-line exception above.
4. **Plug-in registries:** every vehicle (`game/vehicles/<id>/`), standard weapon
   (`game/sim/weapons/<id>.gd`), Special (`game/sim/specials/<id>.gd`), and arena (`game/arenas/<id>/`)
   is self-contained and registered in a tiny manifest (`VehicleRegistry`, `WeaponRegistry`,
   `ArenaRegistry`). Adding one never requires reading the others.
5. **Shared files (always allowed, append-only, no unrelated edits):**
   - `game/project.godot` — `[autoload]`, `[input]` actions, `[editor_plugins]`, layer names.
   - `game/translations/strings.csv` — new keys with both `en` and `pl`.
   - `game/config/default_tuning.json` + `game/config/tuning_schema.json` — the task's own new keys.
   - `game/core/sim_event_schema.gd` and `game/core/net_codec.gd` — the task's own event kinds,
     snapshot fields, and projectile types (ADR 0015).
   - `game/<dir>/AGENTS.md` of every folder the task touches; `docs/tasks/README.md`, `docs/STATUS.md`.
6. **Public API sections:** every `<dir>/AGENTS.md` has `Scope`, `Files`, **`Public API`** (classes,
   signals, methods, autoload names other subsystems may use), and `Tests`. Task briefs list the
   AGENTS.md files of the subsystems they depend on in `Read first` instead of source files; reading
   a dependency's source is allowed only when its Public API is insufficient (then fix the AGENTS.md).
7. **Explicit context budget per task:** every task touches 1–2 subsystems (+ shared files), ~3–10
   files, and starts with a `Read first (context budget)` list.

## Consequences

- Any single task executes well under 15–20% of an agent's context window, also when the roster grows.
- If a file approaches 300 lines, splitting it is mandatory before `verify.sh` passes.

## How to verify it still holds

- `./scripts/check-boundaries.sh` fails on any cap/blob violation, on a subsystem `AGENTS.md` missing
  one of the four required headings, and on an arena folder without a schema-valid `layout.json`.
