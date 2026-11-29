# T-011 — Guided Ordnance: **Sky Mortar**, **Homing Missile** & **Rocket Salvo**

- **Status:** queued (after T-010)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§2.3 & §6.1), `game/core/tuning_config.gd`, `game/sim/weapons/weapon_registry.gd`
- **Touch ONLY:** `game/sim/weapons/sky_mortar.gd`, `game/sim/weapons/homing_missile.gd`, `game/sim/weapons/rocket_salvo.gd`, `game/sim/weapons/weapon_registry.gd`, `game/tests/test_guided_weapons.gd`

## Goal
Implement the 3 guided/rocket Standard Weapons, headlined by the vertical-launch **Sky Mortar**
(lead prediction + random scatter + dodgeable ground warning ring), all numbers from `TuningConfig`.

## Requirements
1. **`wpn:sky_mortar`:** shell to `sky_mortar_apex_m`, lands on the target's **predicted** position
   (lead from velocity) + uniform scatter in a `sky_mortar_scatter_m` disc; pulsing ground ring
   `sky_mortar_warning_s` before impact; `sky_mortar_damage` + upward blast; emits HUD threat signal.
   No hard-coded hit probability.
2. **`wpn:homing_missile`:** `±45°` lock-on seeker (`homing_turn_rate_deg`, `homing_damage` +
   knockback), smoke trail, emits `INCOMING!` lock warning; flies straight without lock.
3. **`wpn:rocket_salvo`:** 3-rocket burst (`rocket_salvo_damage`, `±18°` micro-homing).
4. Headless `test_guided_weapons.gd`: Sky Mortar statistical test (200 shots vs. a target moving
   straight at `20 m/s` → hit rate `60–80%`; vs. a target boosting sideways at the warning → clearly
   lower), homing tracking & evasion, salvo hits.

## Done when
- `./scripts/verify.sh --quick` green; all 5 Standard Weapons work and respond to `TUNE` sliders.
