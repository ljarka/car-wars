# T-017 — 3D Turntable Vehicle Garage & Arena Select UI

- **Status:** queued (after T-016)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Sections 1 & 4), `game/vehicles/vehicle_registry.gd`, `game/arenas/arena_registry.gd`, `game/ui/title_screen.gd`
- **Touch ONLY:** `game/ui/garage_screen.*`, `game/ui/arena_select_screen.*`, `game/ui/scene_router.gd`

## Goal
Build the live 3D rotating Vehicle Garage (`ui:garage`), Arena & Bot Difficulty selector
(`ui:arena_select`), and wire the complete Solo navigation loop.

## Requirements
1. `ui:garage`: `SubViewport` 3D rotating turntable displaying **Crusher**, **Interceptor**, **Bruiser**, and **Viper** (all unlocked), stat bars reflecting active `TuningConfig`, and signature **Special** preview.
2. `ui:arena_select`: cards for *Desert Canyon*, *Scrapyard Ring*, and *Rooftop Helipad* + Solo Bot difficulty selector (`Easy / Normal / Hard`).
3. `scene_router.gd`: clean transitions across the full Solo loop with zero orphan nodes.

## Done when
- `./scripts/verify.sh --quick` green; Solo flow works end-to-end from Title to Rematch.
