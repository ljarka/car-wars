# game/sim

## Scope
Authoritative simulation: `Authority` (+ snapshot hooks), `HapticsDirector`, audio,
`SlowMoDirector`. Sub-folders get their own `AGENTS.md` when created: `chassis/`,
`weapons/`, `specials/`, `pickups/`, `props/`, `vfx/`, `match/`, `bot/` (ADR 0008 item 6).
Physics rules: ADR 0002 (time-scale safety, collision layers, control modes).

## Files
- _(empty — created from T-004b on)_

## Public API
- _(none yet)_

## Tests
- `tests/sim/` (+ `test_loopback_<feature>.gd` per feature, ADR 0015).
