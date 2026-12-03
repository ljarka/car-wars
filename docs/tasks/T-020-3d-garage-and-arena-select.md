# T-020 — 3D Turntable Vehicle Garage, Arena Select & Scene Router

- **Status:** done (Antigravity, 2026-12-03)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1 & §5), `game/vehicles/AGENTS.md`, `game/arenas/AGENTS.md`, `game/ui/AGENTS.md`
- **Touch ONLY:** `game/ui/garage_screen.*`, `game/ui/arena_select_screen.*`, `game/ui/scene_router.gd`, `game/tests/sim/test_solo_flow.gd`, shared files

## Goal
3D rotating Vehicle Garage (`ui:garage`), Arena & Bot Difficulty selector (`ui:arena_select`), and
the complete Solo navigation loop. (Cut-line item #1: a static car list is acceptable if behind.)

## Requirements
1. `ui:garage`: `SubViewport` turntable for all 4 cars (P1 trim), stat bars from the active
   `TuningConfig`, Special description, `TUNE` icon.
2. `ui:arena_select`: one card per arena registered in `ArenaRegistry` (MVP: 4 — Desert Canyon,
   Scrapyard Ring, Rooftop Helipad, Prairie Farm; game-design §7.2) + bot difficulty (`Easy / Normal / Hard`).
3. `scene_router.gd` (autoload): Title → Garage → Arena Select → Battle → Results → Rematch/Title;
   resets `Engine.time_scale` and unpauses on every transition; zero orphan nodes.
4. Test: scripted Solo flow from Title to Rematch;
   `Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)` is unchanged after a full loop.

5. Capture Garage (each car) and Arena Select (all 4 cards) with `capture-scene.sh`; inspect.

## Done when
- `./scripts/verify.sh` green; Solo flow works end-to-end from Title to Rematch on the phone.
