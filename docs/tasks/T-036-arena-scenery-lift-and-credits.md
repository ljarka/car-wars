# T-036 — Denser arena scenery, Warsaw car lift & parked cars, in-game credits for CC BY assets

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/arenas/AGENTS.md`, `game/arenas/arena_decor.gd`, `game/ui/settings_screen.gd`, `docs/decisions/0003-cc0-glb-and-audio-kits.md`
- **Touch ONLY:** `game/arenas/`, `game/assets/`, `game/sim/props/`, `game/sim/chassis/`, `game/ui/`, `game/translations/`, `tools/assets/`, tuning json, `game/tests/`, docs

## Goal
Owner request: arenas look richer (dense CC0 trees, grass, flowers, rocks, reeds; batched with
`MultiMeshInstance3D` so phones keep their frame rate), Warsaw gets parked cars and a car lift to a
roof, and the two CC BY 4.0 model sets the owner approved (Sketchfab "Car" by Elbolillo, "High Detail
Elm Tree Collection" by Jagobo) are credited in the game.

## Requirements
1. `SceneryBatcher` batches repeated scenery; colliders unchanged inside the playable bound.
2. `CarLift` prefab (`AnimatableBody3D`, deterministic cycle) on Warsaw; suspension reads the
   platform's `surface_velocity`.
3. ADR 0003 amended: CC BY 4.0 allowed when the author is credited in the game; every CC BY entry in
   `LICENSE-ASSETS.md` appears on the Settings → Credits panel (EN/PL).

## Done when
- `./scripts/verify.sh` green; the Credits panel opens from Settings and lists both CC BY authors.
