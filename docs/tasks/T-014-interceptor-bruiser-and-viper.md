# T-014 — Remaining 3 Vehicles & Specials (*Interceptor*, *Bruiser*, *Viper*)

- **Status:** done (2026-12-02; waiting for owner: phone feel)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§5), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/vehicles/AGENTS.md`, `game/sim/AGENTS.md` (specials Public API), `game/vehicles/crusher/crusher.tscn` (as a template)
- **Touch ONLY:** `game/vehicles/interceptor/`, `game/vehicles/bruiser/`, `game/vehicles/viper/`, `game/sim/specials/` (new files only), `game/vehicles/vehicle_registry.gd`, `game/tests/sim/test_roster_specials.gd`, `game/tests/sim/test_loopback_specials.gd`, shared files

## Goal
Add the remaining 3 vehicles and their Specials as isolated plug-ins in `VehicleRegistry`.
(Cut-line item: Viper may be dropped if behind schedule — roadmap.)

## Requirements
1. **`veh:interceptor` + `spc:twin_plasma`:** 2 charges, twin cyan plasma **beams** (hitscan from
   the hood emitters — built that way before this task; damage on the authority, beams drawn on
   every peer from `special_fired`) with `±15°` aim-assist and backward knockback.
2. **`veh:bruiser` + `spc:bass_quake`:** 2 charges, `bass_quake_radius_m` ring, full damage inside
   `6 m` and linear falloff to `50%`; launches cars `bass_quake_up_impulse`; damages every node
   in group `destructible_props` within the radius via `apply_prop_damage(amount, source)` (props
   landed early with `DestructibleProp`; contract in `game/sim/AGENTS.md`), valid with zero members.
3. **`veh:viper` + `spc:swarm_storm`:** 1 salvo of 6 vertical-launch micro-missiles that home from
   above (`±45°` lock each; unlocked ones scatter); each counts toward the snapshot projectile cap.
4. **Built-in Machine Gun + individual damage stages on every car:** Interceptor, Bruiser, and
   Viper must each be designed with a well-integrated, permanently mounted Machine Gun (`RightMount`
   flush on the chassis, clear forward line of fire, no clipping), a `DamageAnchor` marker on its
   actual engine bay (e.g. **rear** engine bay on Viper!), and individual `apply_damage_stage(stage)`
   visual wear (bent spoiler / flickering lights / sparking subwoofers / drooping parts). Verify
   both the Machine Gun and damaged look in each car's `capture-scene.sh` PNG.
5. Each Special requests Heavy Impact slow-mo once per activation on hit; all via `Authority`;
   knockbacks/launches via `chassis.apply_external_impulse`; new projectile types go through the
   snapshot writer + `projectile_view` reader (Guest view). Each car/Special gets a
   `capture-scene.sh` PNG (model on wheels, P1/P2 trims distinct, Special VFX mid-effect) that is
   inspected before done.
5. Tests: all 4 vehicles spawn with P1/P2 trims; each Special's max damage stays within `35–70%` of
   the lightest car's HP (balance guard); Bass Quake triggers a fake `explosive_props` fixture via
   the contract; `test_loopback_specials.gd` — on the Guest each Special's projectile/VFX nodes
   appear, HP matches the Host, and a Bass Quake launch / Plasma knockback on the Guest car
   re-converges within `300 ms`.

## Done when
- `./scripts/verify.sh` green; every `.gd` ≤ 300 lines and `.tscn` ≤ 250 lines.
