# T-019 — 3D Turntable Vehicle Garage & Arena Select UI

- **Status:** queued (after T-018)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1 & §5), `game/vehicles/vehicle_registry.gd`, `game/arenas/arena_registry.gd`, `game/ui/title_screen.gd`
- **Touch ONLY:** `game/ui/garage_screen.*`, `game/ui/arena_select_screen.*`, `game/ui/scene_router.gd`

## Goal
3D rotating Vehicle Garage (`ui:garage`), Arena & Bot Difficulty selector (`ui:arena_select`), and
the complete Solo navigation loop. (Cut-line item #1: a static car list is acceptable if behind.)

## Requirements
1. `ui:garage`: `SubViewport` turntable for all 4 cars, stat bars from the active `TuningConfig`,
   Special description.
2. `ui:arena_select`: 3 arena cards + bot difficulty (`Easy / Normal / Hard`).
3. `scene_router.gd`: transitions across the Solo loop with zero orphan nodes (asserted in a test).

## Done when
- `./scripts/verify.sh --quick` green; Solo flow works end-to-end from Title to Rematch.
