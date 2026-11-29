# game/core

## Scope
Pure `RefCounted` models and math: `TuningConfig`, clocks (`SimClock`/`RealClock`),
`PlayerInput`, `CarState`, gesture/tilt/aim math, `FlightRecorder`, sim event schema,
`SnapshotState`, net codecs (`net_codec*.gd`, pre-split), profile.
**Purity rule:** no `Node`/`Node3D`/`Control`, `Engine.get_singleton` or `get_tree`
(enforced by `scripts/check-boundaries.sh`).

## Files
- _(empty — created from T-004a on)_

## Public API
- _(none yet)_

## Tests
- `tests/unit/test_*.gd` per model (no scene tree needed).
