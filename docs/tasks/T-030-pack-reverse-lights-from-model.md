# T-030 — Vehicle packs: reverse lights from the model's own lamp glass

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/vehicles/AGENTS.md`, `game/vehicles/pack/AGENTS.md`, `game/vehicles/prototype/prototype_visual.gd`
- **Touch ONLY:** `game/vehicles/prototype/prototype_visual.gd`, `game/vehicles/pack/pack_visual_fit.gd` (+ shared files: `game/tests/`, docs, `docs/vehicle-library.md`)

## Goal
Owner request: every car has its own reverse lights. Packs (ADR 0023) get two white box lenses
placed from the model bounds (`PackVisualFit._fit_reverse_lenses`); on a real-car model they float
on the tailgate / plate.

## Requirements
1. A model surface material named `reverse_light` (on `body` or a detachable part, like
   `taillight`) is the reverse light: it glows white while reversing (same colour / energies as
   the lenses) and **no box lenses are built**.
2. Models without that material keep today's box lenses (roster cars and older packs unchanged).
3. Document the material in `docs/vehicle-library.md` and the subsystem `AGENTS.md`.

## Done when
- `./scripts/verify.sh` green; a test covers both paths (material present: no `ReverseLight*`
  nodes, emission follows reversing; absent: two lenses); capture of a pack with the material.
