# game/sim/vfx

## Scope
Presentation-only vehicle juice and explosions (ADR 0016 item 2): tyre dust, skid marks, boost
exhaust flames, and layered barrel explosions with `vfx.low_quality` support.

## Files
- `car_vfx.tscn` / `car_vfx.gd` — per-car dust, boost flame + glow, rear wheel `SkidMarks`.
- `explosion.tscn` / `explosion.gd` (`Explosion`) — flash, fireball, unshaded smoke, debris, ground
  scorch quad (raycast-snapped to world) on real-time `Tween`, frees itself and emits `finished`.
  `FlashLight` hides as soon as the flash fades so it never lingers in the mobile light cluster.
- `shadow_merge.gd` (`ShadowMerge`, T-061) — cars / crates: one shadow-only child per multi-material mesh.
- `particle_presets.gd` (`ParticlePresets`) — runtime `ParticleProcessMaterial` builder.
- `skid_marks.gd` (`SkidMarks`) — ring-buffered tyre-mark ribbon mesh.
- `mortar_warning_ring.tscn` / `.gd` (`MortarWarningRing`) — pulsing Sky Mortar ground ring (T-011).
- `ordnance_fx.gd` (`OrdnanceFx`) — rings from `weapon_fired`, blasts from `projectile_exploded`
  (from the rig's `ExplosionPool` via `explosions`; no scene instantiated per shell, T-013b).
  `ExplosionPool.spawn` resets physics interpolation (a reused blast must not start at its last spot).
- `explosion_pool.gd` (`ExplosionPool`, T-012) — reusable `Explosion`s for KOs/props/ordnance
  (cap `MAX_SIZE`, keeps at most one active `FlashLight` across concurrent blasts).
- `damage_vfx_builders.gd` (`DamageVfxBuilders`) — particle/overlay builders extracted from `DamageVfx` (`HIT_SPARKS`: car hits, T-067).
- `slow_mo_vignette.gd` (`SlowMoVignette`, T-012) — real-time screen vignette owned by `SlowMoDirector`.

## Public API
- `Explosion`: `SCENE`, `play(size = 1.0)` (flash, shockwave ring, fireball, smoke, debris, scorch),
  `mute_light()`, `pooled` (hide instead of free), `busy`, signal `finished`.
- `ExplosionPool`: `setup(capacity)`, `spawn(pos, size) -> Explosion`, `size()`, `busy_count()`.
- `SlowMoVignette`: `pulse(strength, ms)`, `clear()`, `strength()`, static `shader()`.
- `ShadowMerge.apply(root)` (after material overrides), `sync_blend_shapes(mi)`.
- `ParticlePresets.build(spec: Dictionary) -> ParticleProcessMaterial`.
- `SkidMarks.track(slot: int, world_pos: Vector3, active: bool)`.
- `MortarWarningRing`: `SCENE`, `setup(show_after_s, impact_after_s, radius_m)`, `finish()`, `shown`.
- `OrdnanceFx`: `setup(authority)`, `teardown()`, `ring_node(proj_id)`, `explosions` (pool), `explosions_presented`,
  signal `explosion_presented(proj_id, type, pos)` (Guest: at the playhead, never early).

## Tests
- `tests/unit/test_look_vfx.gd` (`test_particle_presets_*`, `test_skid_marks_*`,
  `test_explosion_plays_and_frees_itself`, `test_sandbox_explosion_hook`); `tests/sim/test_guided_weapons.gd`,
  `tests/sim/test_loopback_guided.gd`, `tests/sim/test_slow_mo_and_damage.gd` (pool, vignette). Gotcha (4.6.3): set a runtime `GPUParticles3D.process_material`
  only once the node is in the tree, or a particle shader leaks at exit.
  Gotcha (4.8): `Explosion` shares its three materials; per-instance ones leak a shader at exit.
