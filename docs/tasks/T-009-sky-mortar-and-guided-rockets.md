# T-009 — Guided Ordnance: **Sky Mortar**, **Homing Missile** & **Rocket Salvo**

- **Status:** queued (after T-008)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 5.1), `game/core/tuning_config.gd`, `game/sim/weapons/weapon_registry.gd`
- **Touch ONLY:** `game/sim/weapons/sky_mortar.gd`, `game/sim/weapons/homing_missile.gd`, `game/sim/weapons/rocket_salvo.gd`, `game/sim/weapons/weapon_registry.gd`, `game/tests/test_guided_weapons.gd`

## Goal
Implement the 3 guided/rocket Standard Weapons — headlined by the vertical-launch self-guiding
**Sky Mortar** (~72% hit probability + ground target warning ring) — reading scatter/speed/damage from `TuningConfig`.

## Requirements
1. **`wpn:sky_mortar`:** Launches shell skyward (`sky_mortar_apex_m`), predicts enemy position with `sky_mortar_scatter_m` (`~72%` hit rate), projects a pulsing red ground target ring `sky_mortar_warning_s` before impact (`sky_mortar_damage` + blast), emits HUD threat signal.
2. **`wpn:homing_missile`:** `±45°` lock-on seeker rocket with smoke trail (`homing_turn_rate_deg`, `homing_damage` + knockback), emits `"INCOMING!"` lock warning.
3. **`wpn:rocket_salvo`:** Rapid 3-rocket burst (`rocket_salvo_damage`, `±18°` micro-homing).
4. Headless `test_guided_weapons.gd` verifying Sky Mortar scatter/hit-rate, Homing Missile tracking & evasion, and 3-rocket salvo hits.

## Done when
- `./scripts/verify.sh --quick` green; all 5 Standard Weapons work cleanly and respond to `TUNE` sliders.
