# T-010 — HP Core, Dual Weapon Slots, `WeaponRegistry`, `?` Crates, Auto-Cannon, Mine & Mini HUD

- **Status:** done (Antigravity + Claude Code, 2026-12-01); waiting for owner: phone combat check.
  Mini HUD lives in the existing themed `ui/hud/hud_sample.tscn` (`bind_combat`) instead of a
  separate `mini_hud.tscn` — one look (ADR 0016), replaced by the Battle HUD in T-017b.
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1.1, §2.3, §6), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/core/AGENTS.md`, `game/sim/AGENTS.md`, `game/sim/chassis/AGENTS.md`, `game/arenas/AGENTS.md` (sandbox API)
- **Touch ONLY:** `game/core/aim_assist.gd`, `game/sim/damage_hull.gd`, `game/sim/weapon_loadout.gd`, `game/sim/weapons/` (`weapon_registry.gd`, `weapon_base.gd`, `autocannon.gd`, `proximity_mine.gd`, `projectile_pool.gd`, `projectile_view.gd`), `game/sim/pickups/`, `game/ui/hud/mini_hud.tscn` (+ `.gd`), `game/arenas/sandbox/` (pads, HUD), `game/tests/unit/test_aim_assist.gd`, `game/tests/sim/test_base_weapons.gd`, `game/tests/sim/test_loopback_weapons.gd`, shared files

## Goal
The combat foundation: HP, the dual-slot `WeaponLoadout` + `WeaponRegistry`, pickups, the first 2
Standard Weapons, and just enough HUD to playtest — authority-aware and visible on a Guest.

## Requirements
1. `damage_hull.gd` (logic only; VFX/wreck in T-012): HP from `vehicles.<id>.max_hp`,
   `apply_damage(amount, source)` (authority-guarded, invulnerability, emits `hit_confirmed`),
   `heal()`, consumes `ram_detected` from the chassis; snapshot writer/reader for `hp`.
2. `AimAssist` (`RefCounted`): ballistic (`±15°`, `45 m`, LOS) & homing (`±45°`) cones.
3. `WeaponLoadout`: independent **Slot 1** (Standard) & **Slot 2** (Special), pod mesh on
   `HoodMount` / `RoofMount`; no Standard Weapon at round start (§1.1). `WeaponRegistry`: stable
   `u8` weapon ids and projectile type ids, never reused.
4. `wpn:autocannon` — hitscan (one ray per shot, cosmetic tracers); `wpn:mine` — pooled swept
   query, `0.6 s` arm (`SimClock`), `3.8 m` trigger, `25 s` lifetime, max 3 active per player.
5. Pickups on the `pickups` layer, resolved only by the authority: `?` Crate, Repair Kit, Boost Pad
   per §6.2; pads added to the sandbox.
6. **Authority + Guest view (ADR 0015):** events `weapon_fired`, `hit_confirmed` (Auto-Cannon
   aggregated per `100 ms`), `pickup_collected`, `boost_denied`; snapshot writers/readers for
   weapon id/ammo, pickups bitmask and projectiles — `projectile_view.gd` renders projectiles from
   snapshots on a Guest, pads hide from the bitmask. `CYCLE WEAPON` sandbox action.
7. `mini_hud.tscn` (≤ 250 lines, safe area, reads only `sim_event` / replicated state): two HP
   bars, weapon card with ammo, Golden Special button (its rect feeds `TouchZones`). Replaced by
   the Battle HUD in T-017b.
8. Tests: damage/heal/invulnerability, crate rules, mounts, aim-assist edges, Auto-Cannon hits,
   Mine + 3-mine cap; `test_loopback_weapons.gd` — on the Guest the pad node is hidden, a mine
   node exists at the right place, and the Guest HP bar value matches the Host.
9. Capture the sandbox with HUD (`capture-scene.sh`) and inspect.

## Done when
- `./scripts/verify.sh` green; all numbers from `TuningConfig`; guard rule passes.
