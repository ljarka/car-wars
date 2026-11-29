# game/platform

## Scope
`AndroidBridge` autoload — the **only** code allowed to call
`Engine.get_singleton("CarWarsNearby")` (enforced by `check-boundaries.sh`); no-ops on
desktop/headless (ADR 0014).

## Files
- _(empty — created by T-002)_

## Public API
- _(none yet — `AndroidBridge` arrives in T-002)_

## Tests
- `tests/unit/` desktop no-op behavior (T-002).
