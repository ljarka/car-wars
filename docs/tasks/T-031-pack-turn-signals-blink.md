# T-031 — Vehicle packs: turn signals blink while steering

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/vehicles/AGENTS.md`, `game/vehicles/pack/AGENTS.md`, `game/vehicles/prototype/prototype_visual.gd`, `game/config/AGENTS.md`
- **Touch ONLY:** `game/vehicles/prototype/` (new `turn_signals.gd`), `game/config/` tuning JSONs (own keys), `game/tests/`, docs

## Goal
Owner request: a pack car's amber turn signals blink on the side it steers to.

## Requirements
1. Model surface materials `turn_signal_left` / `turn_signal_right` (on `body` / detachable
   parts, like `taillight`) blink amber on that side while the smoothed steer passes
   `vfx.turn_signal_steer_min`, at `vfx.turn_signal_blink_hz`; otherwise a dim amber glow.
   Left = steer < 0. PUPPET cars (Guest / remote view) use the estimated steer, like the wheels.
2. Visual only (no sim state, no snapshot): the blink follows the already replicated transforms.
3. Models without the materials are unchanged. Tuning keys are `local` (`vfx`).
4. Document in `docs/vehicle-library.md` and `game/vehicles/pack/AGENTS.md`.

## Done when
- `./scripts/verify.sh` green; test: steering right blinks only the right material; capture.
