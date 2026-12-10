# T-033 — Warsaw Bemowo arena (housing estate)

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/arenas/AGENTS.md`, `game/arenas/layout_schema.gd`, `tools/assets/README.md`, `specs/game-design.md` §7.1
- **Touch ONLY:** `game/arenas/warsaw_bemowo/`, `game/arenas/arena_registry.gd` (one entry), `game/arenas/arena_decor.gd` (collider entries), `tools/assets/warsaw_kit/`, `game/assets/generated/warsaw_kit/`, `game/translations/strings.csv`, `game/ui/arena_select_screen.gd` (desc key), `game/tests/`, docs

## Goal
Owner request (aerial plan + photos of a Bemowo estate): a daytime Warsaw housing-estate arena.
Rows of tall 1970s prefab blocks ("wielka płyta": cream panels, blue balconies) around a park
with a web of footpaths, a basketball court and a playground; parking lots and trees; one modern
white block with a deep balcony grid on a podium with a drive-through underground car park
(owner: "podziemny parking, na który można wjechać"; the arena ground is y = 0, so the podium
holds the park at street level, its green roof courtyard is reachable by a ramp). Stylized, original geometry (no real-building copies).

## Requirements
1. `warsaw_kit` generator (Blender): `block_tall` (cream, blue balcony bands), `block_modern`
   (white frame grid, dark recesses), `basketball_court`, `playground`, `parked_car`, `bench`,
   `lamp_post`; budgets per README.
2. `layout.json` 164 x 164 m, §7.1 contract (pads, spawns, ≥ 16 waypoints), blocks as solid
   obstacles (primitive colliders), park paths as roads, trees; day light.
3. Registry entry, EN + PL name / description, arena thumbnail, `test_all_arenas.gd` covers it.

## Done when
- `./scripts/verify.sh` green; captures (wide + drive) compared with the look target; emulator.
