# T-010 — Debris Explosions, Progressive Hull Damage & *Burnout* `SlowMoDirector`

- **Status:** queued (after T-009)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Sections 3.2 & 3.3), `game/core/tuning_config.gd`, `game/sim/chase_camera.gd`
- **Touch ONLY:** `game/sim/damage_hull.gd`, `game/sim/slow_mo_director.gd`, `game/sim/vfx/`, `game/tests/test_slow_mo_and_damage.gd`

## Goal
Deliver spectacular *Burnout* × *Vigilante 8* destruction: multi-stage explosions, flying car debris,
progressive smoke/fire hull states, and the `TuningConfig`-driven `SlowMoDirector`.

## Requirements
1. `damage_hull.gd`: HP tracking, `100 ms` white hit-flash, progressive damage VFX (`≤ 60% HP` grey smoke/sparks, `≤ 30% HP` black smoke + flames), and `0 HP` Total Wreck KO launching blackened chassis + flying wheels/hood chunks.
2. Pooled multi-stage explosion scene (`OmniLight3D` flash, shockwave ring, fireball + smoke `GPUParticles3D`).
3. `SlowMoDirector`: uses wall-clock `Time.get_ticks_msec()` and reads `camera.slowmo_*` from `TuningConfig` (`0.22x` KO Takedown Cam + `0.35x` Heavy Impact Cam on `≥ slowmo_min_damage` hits), triggering `HapticsDirector` multi-stage explosion shock + decaying slow-mo rumble!
4. Headless `test_slow_mo_and_damage.gd` verifying damage thresholds, cooldown, and guaranteed `Engine.time_scale == 1.0` restoration.

## Done when
- `./scripts/verify.sh --quick` green; slow-mo duration & scale are live-tunable in `TUNE`.
