# T-011 — Guided Ordnance: **Sky Mortar**, **Homing Missile** & **Rocket Salvo**

- **Status:** done (Claude Code, 2026-12-01); waiting for owner: phone combat check
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§2.3 & §6.1), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/sim/AGENTS.md` (weapons Public API), `game/net/AGENTS.md`
- **Touch ONLY:** `game/sim/weapons/sky_mortar.gd`, `game/sim/weapons/homing_missile.gd`, `game/sim/weapons/rocket_salvo.gd`, `game/sim/weapons/weapon_registry.gd`, `game/sim/vfx/mortar_warning_ring.tscn`, `game/tests/unit/test_mortar_math.gd`, `game/tests/sim/test_guided_weapons.gd`, `game/tests/sim/test_loopback_guided.gd`, shared files

## Goal
The 3 guided/rocket Standard Weapons, headlined by the vertical-launch **Sky Mortar** (lead
prediction + random scatter + dodgeable ground warning ring), all numbers from `TuningConfig`.

## Requirements
1. **`wpn:sky_mortar`:** shell to `sky_mortar_apex_m`, lands on the target's **predicted** position
   (lead from velocity) + uniform scatter in a `sky_mortar_scatter_m` disc (match RNG); pulsing ground
   ring `sky_mortar_warning_s` before impact (driven by `weapon_fired.target_pos`, so the Guest shows
   it too); `sky_mortar_damage` + upward blast. No hard-coded hit probability. Pure lead/scatter math
   in a `RefCounted` helper.
2. **`wpn:homing_missile`:** `±45°` lock-on seeker (`homing_turn_rate_deg`, `homing_damage` +
   knockback), smoke trail, sets the target's `missile_locked_warning` flag; flies straight unlocked.
3. **`wpn:rocket_salvo`:** 3-rocket burst (`rocket_salvo_damage`, `±18°` micro-homing).
4. All projectiles are pooled swept queries on the `projectiles` layer with registry type ids;
   damage via `Authority`, knockback/blast via `chassis.apply_external_impulse` (which makes the
   Host flag `external_impulse` for the Guest's authority-follow). Each weapon's projectiles go
   through the T-010 snapshot writer and `projectile_view` reader (Guest view).
5. Tests: unit — Sky Mortar statistical test on the pure math (2 000 seeded samples vs. a target at
   `20 m/s` straight → hit rate `60–80%`; vs. a target boosting sideways at the warning → `< 40%`);
   sim — homing tracking & evasion, salvo hits; `test_loopback_guided.gd` — on the Guest the
   warning ring node appears at `target_pos`, projectile nodes follow the Host's, the explosion is
   presented no earlier than the projectile's arrival on the playhead, and a Homing knockback on
   the Guest car re-converges within `300 ms`.
6. Capture a mortar launch + warning ring with `capture-scene.sh`; inspect.

## Done when
- `./scripts/verify.sh` green; all 5 Standard Weapons work and respond to `TUNE` sliders.
