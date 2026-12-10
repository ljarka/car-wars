# T-034 — Sandbox: pick any arena and any car

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/arenas/sandbox/sandbox.gd`, `game/ui/scene_router.gd`, `game/ui/arena_select_screen.gd`
- **Touch ONLY:** `game/arenas/sandbox/`, `game/ui/scene_router.gd`, `game/ui/arena_select_screen.*`, `game/translations/strings.csv` (append), `game/tests/`, docs

## Goal
Owner request: "W sandbox chciałbym móc wybrać dowolną arenę i dowolny samochód tak żeby się pobawić".
Title → SANDBOX opens the Garage (any roster car or installed pack), then Arena Select with an extra
"Test field" card (the old sandbox ground) first; PLAY drops the car into that arena with no match.

## Requirements
1. Garage and Arena Select reused; in sandbox mode no difficulty row, button reads PLAY.
2. A chosen arena replaces the test field's ground, walls and scenery; spawns, pads, props and
   hazards come from that arena's layout; the TUNE bot toggle uses its waypoints.
3. Pause → back returns to the title; the test field and net spike keep working as before.

## Done when
- `./scripts/verify.sh` green; sim test drives in a chosen arena; capture.
