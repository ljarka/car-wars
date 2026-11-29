# T-010 — Dual Weapon Slots, `WeaponRegistry`, `?` Crates, Auto-Cannon & Mine

- **Status:** queued (after T-009)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Sections 2.3 & 6), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), `game/core/tuning_config.gd`
- **Touch ONLY:** `game/core/aim_assist.gd`, `game/sim/weapon_loadout.gd`, `game/sim/weapons/weapon_registry.gd`, `game/sim/weapons/autocannon.gd`, `game/sim/weapons/proximity_mine.gd`, `game/sim/pickups/`, `game/tests/test_base_weapons.gd`

## Goal
Build the modular dual-slot `WeaponLoadout` + `WeaponRegistry` plug-in system, visible roof/hood
3D mounts, arena `?` Crates / Repair Kits / Boost Pads, and the first 2 Standard Weapons.

## Requirements
1. `AimAssist` (`RefCounted`): `TuningConfig`-driven ballistic (`±15°`) & homing (`±45°`) cones.
2. `WeaponLoadout`: independent **Slot 1** (Standard, right-tap) & **Slot 2** (Special, Golden HUD button), attaching active 3D weapon pod mesh to `HoodMount` / `RoofMount`.
3. `WeaponRegistry` + `wpn:autocannon` (`40` rds, tracers) & `wpn:mine` (`3` mines, `0.6 s` arm, launch).
4. Spinning `?` Crate (`8 s` respawn, Host-seeded random), Repair Kit (`+40 HP`, `14 s`, not consumed at full HP), and Boost Pad (`+50` boost, `3 s` per-car cooldown) following the **pickup rules** in game-design §6.2 (same weapon → ammo refill, different → replace). Cars start each round with no Standard Weapon (§1.1).
5. Headless `test_base_weapons.gd` verifying crate pickup, mount attachment, aim-assist, Auto-Cannon hits, and Mine detonation (incl. max 3 active mines per player).

## Done when
- `./scripts/verify.sh --quick` green; all weapon damage/cooldown numbers read from `TuningConfig`.
