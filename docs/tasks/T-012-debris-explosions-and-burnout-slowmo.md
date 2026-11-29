# T-012 — Debris Explosions, Progressive Hull Damage & `SlowMoDirector`

- **Status:** queued (after T-011)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§3, §4.2, §4.3), `game/core/tuning_config.gd`, `game/sim/chase_camera.gd`, `game/sim/haptics_director.gd`
- **Touch ONLY:** `game/sim/damage_hull.gd`, `game/sim/slow_mo_director.gd`, `game/sim/vfx/`, `game/tests/test_slow_mo_and_damage.gd`

## Goal
Multi-stage explosions, flying debris, progressive smoke/fire hull states, and the
`TuningConfig`-driven `SlowMoDirector`.

## Requirements
1. `damage_hull.gd`: HP, `100 ms` white hit-flash, damage VFX (`≤ 60%` grey smoke/sparks, `≤ 30%`
   black smoke + flames), `0 HP` Total Wreck: blackened chassis + **4 detached wheels + 3–5 primitive
   scrap pieces** (pooled, despawn after `4 s`).
2. Pooled multi-stage explosion scene (`OmniLight3D` flash, shockwave ring, fireball + smoke
   `GPUParticles3D`), particle counts halved in the `Low` quality preset.
3. `SlowMoDirector` on **real time** (`RealClock`): KO `0.22x / 1.6 s` (always, overrides) and Heavy
   Impact `0.35x / 0.6 s` for all triggers in game-design §4.3 with the `8 s` real-time cooldown;
   exposes `request(reason, focus_pos)` so specials/props can trigger it; drives camera framing and
   `HapticsDirector` explosion shock + decaying rumble.
4. Headless `test_slow_mo_and_damage.gd`: thresholds, cooldown, KO override, and guaranteed
   `Engine.time_scale == 1.0` restoration (also when the scene is freed mid-slow-mo).

## Done when
- `./scripts/verify.sh --quick` green; slow-mo duration & scale are live-tunable in `TUNE`.
