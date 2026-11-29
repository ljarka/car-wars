# T-010 — Dual Weapon Slots, `WeaponRegistry`, `?` Crates, Hitscan Auto-Cannon & Mine

- **Status:** queued (after T-009 implementation)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1.1, §2.3, §6), [ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/core/AGENTS.md`, `game/sim/AGENTS.md`, `game/net/AGENTS.md`
- **Touch ONLY:** `game/core/aim_assist.gd`, `game/sim/weapon_loadout.gd`, `game/sim/weapons/` (`weapon_registry.gd`, `weapon_base.gd`, `autocannon.gd`, `proximity_mine.gd`, `projectile_pool.gd`), `game/sim/pickups/`, `game/arenas/sandbox/` (pads only), `game/tests/unit/test_aim_assist.gd`, `game/tests/sim/test_base_weapons.gd`, `game/tests/sim/test_net_loopback.gd` (append), shared files (incl. `sim_event_schema.gd`, `net_codec.gd`)

## Goal
The modular dual-slot `WeaponLoadout` + `WeaponRegistry` plug-in system, visible roof/hood mounts,
`?` Crates / Repair Kits / Boost Pads, and the first 2 Standard Weapons — authority-aware from the start.

## Requirements
1. `AimAssist` (`RefCounted`): ballistic (`±15°`, `45 m`, LOS) & homing (`±45°`) cones from `TuningConfig`.
2. `WeaponLoadout`: independent **Slot 1** (Standard) & **Slot 2** (Special), weapon pod mesh on
   `HoodMount` / `RoofMount`; cars start each round with no Standard Weapon (§1.1).
3. `WeaponRegistry`: stable `u8` weapon ids and projectile type ids (networking §4.2), never reused.
4. `wpn:autocannon` — **hitscan** (one ray per shot, cosmetic tracers); `wpn:mine` — pooled swept
   query, `0.6 s` arm (`SimClock`), `3.8 m` trigger, `25 s` lifetime, max 3 active per player.
5. Pickups on the `pickups` layer, resolved only by the authority: `?` Crate (`8 s`, match-RNG
   weapon), Repair Kit (`+40 HP`, `14 s`, not consumed at full HP), Boost Pad (`+50`, `3 s` per-car
   cooldown); pickup rules §6.2. Pads added to the sandbox.
6. **Authority (ADR 0015):** all mutations guarded; emits `weapon_fired`, `hit_confirmed`
   (Auto-Cannon aggregated per `100 ms`), `pickup_collected`, `boost_denied`; sandbox `CYCLE WEAPON`
   action registered via `Tuning.register_sandbox_action(...)` (no edit to `tuning_panel.gd`).
   Codec: mines in `ProjectileSnapshot`, pickups bitmask, weapon id/ammo fields.
7. Tests: crate pickup & rules, mount attachment, aim-assist edges, Auto-Cannon hits, Mine detonation
   + 3-mine cap; loopback test asserts the Guest receives `pickup_collected` and sees the mine.

## Done when
- `./scripts/verify.sh` green; all weapon numbers read from `TuningConfig`; guard rule passes.
