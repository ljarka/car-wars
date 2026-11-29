# 0015 — Authority Model & Sim Event Bus From Day One

- Status: Accepted (amends 0004)
- Date: 2026-11-29

## Context

ADR 0012 moved the 2P *driving* spike early, but combat sync was still planned as one late task
(T-022) after the whole single-player game (weapons, pickups, props, Compactor, slow-mo, match
flow). Single-player code written without an authority model applies damage inside collision
callbacks, collects pickups on local `Area3D` overlap, and spawns VFX directly — all of which must
be rewritten for a Guest. That retrofit is the biggest remaining schedule risk.

## Decision

1. **`Authority` autoload** (`game/sim/authority.gd`, created in T-006) exposes
   `is_authority: bool` (Solo and Host: `true`; Guest: `false`), `local_slot: int`, and
   `emit(kind: StringName, data: Dictionary)` → signal `sim_event(kind, data)`. Event kinds and
   their fields are defined once in `game/core/sim_event_schema.gd` and are exactly the reliable
   `combat_event` kinds of specs/networking.md § 4.1 (validated in debug builds).
2. **Rules for all gameplay code (from T-006 on):**
   - Every gameplay mutation — damage/HP, ammo, Special charges, Boost meter, pickups, prop
     destruction, slow-mo triggers, Compactor phases, fall-off/respawn, round results — runs only
     where `Authority.is_authority` is `true` and is announced with `Authority.emit(...)`.
   - VFX, SFX, haptics, HUD flashes, camera shake, and `FlightRecorder` react **only** to
     `Authority.sim_event` (never to collision callbacks directly), so a Guest renders the same events
     received over the network with zero extra code paths.
   - Gameplay randomness uses the match RNG seeded by the Host (`match_start.seed`), never the global RNG.
3. **Every gameplay feature task (T-010 → T-018)** must: (a) guard its mutations as above, (b) add its
   event kinds to `sim_event_schema.gd` and, if it has persistent state, its snapshot fields /
   projectile type to `net_codec.gd`, (c) extend `tests/sim/test_net_loopback.gd` so a Guest over lossy
   loopback **receives** the feature's events/state. Guest-side presentation of everything is finished
   in T-022.
4. `sim_event_schema.gd` and `net_codec.gd` are shared append-only files (ADR 0008 § Shared files).

## Consequences

- Solo is "Host with no Guest": one code path, no retrofit.
- Feature tasks are slightly larger (events + one loopback assertion each) but never need a rewrite.
- T-022 becomes an integration task instead of a rewrite.

## How to verify it still holds

- Every mutation API (`apply_damage`, `set_hp`, `consume_pickup`, `destroy_prop`, `add_charges`,
  `SlowMoDirector.request`) enforces `assert(Authority.is_authority, ...)` in debug builds and
  early-returns if `not Authority.is_authority`; `check-boundaries.sh` statically bans calls to
  those mutation APIs from `game/ui/` and `game/input/` (simple, bash-3.2-safe grep, no fragile
  GDScript function-body parsing).
- `tests/sim/test_net_loopback.gd` covers every event kind listed in `sim_event_schema.gd`.
