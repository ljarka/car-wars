# game/sim/vfx

## Scope
Presentation-only vehicle juice and explosions (ADR 0016 item 2): tyre dust, skid marks, boost
exhaust flames, and layered barrel explosions with `vfx.low_quality` support.

## Files
- `car_vfx.tscn` / `car_vfx.gd` — per-car dust, boost flame + glow, rear wheel `SkidMarks`.
- `explosion.tscn` / `explosion.gd` (`Explosion`) — flash, fireball, smoke, debris, scorch decal
  on real-time `Tween`, frees itself and emits `finished`.
- `particle_presets.gd` (`ParticlePresets`) — runtime `ParticleProcessMaterial` builder.
- `skid_marks.gd` (`SkidMarks`) — ring-buffered tyre-mark ribbon mesh.

## Public API
- `Explosion`: `SCENE`, `play()`, signal `finished`.
- `ParticlePresets.build(spec: Dictionary) -> ParticleProcessMaterial`.
- `SkidMarks.track(slot: int, world_pos: Vector3, active: bool)`.

## Tests
- `tests/unit/test_look_vfx.gd` (`test_particle_presets_*`, `test_skid_marks_*`,
  `test_explosion_plays_and_frees_itself`, `test_sandbox_explosion_hook`).
