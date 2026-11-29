# 0015 — Authority Model & Sim Event Bus From Day One

- Status: Accepted (amends 0004; pass 4: snapshot replication hooks, per-feature Guest views, type normalization)
- Date: 2026-11-29

## Context

ADR 0012 moved the 2P *driving* spike early, but combat sync was still planned as one late task
(T-022) after the whole single-player game (weapons, pickups, props, Compactor, slow-mo, match
flow). Single-player code written without an authority model applies damage inside collision
callbacks, collects pickups on local `Area3D` overlap, and spawns VFX directly — all of which must
be rewritten for a Guest. That retrofit is the biggest remaining schedule risk.

## Decision

1. **`Authority` autoload** (`game/sim/authority.gd`, created in T-006a) exposes
   `is_authority: bool` (Solo and Host: `true`; Guest: `false`), `local_slot: int`, and
   `emit(kind: StringName, data: Dictionary)` → signal `sim_event(kind, data)`. Event kinds and
   their fields are defined once in `game/core/sim_event_schema.gd` and are exactly the reliable
   `combat_event` kinds of specs/networking.md § 4.1 (validated in debug builds). `emit` always
   passes `data` through `SimEventSchema.normalize(kind, data)` so listeners get identical types
   locally and over the network (JSON has only floats). T-006a defines the envelope, the validator
   and the kinds that exist then; each feature task appends its own kinds.
   - **Replication hooks for persistent state:** `register_snapshot_writer(callable)` /
     `register_snapshot_reader(callable)`, `collect_snapshot(state)` / `apply_snapshot(playout,
     newest)` over `SnapshotState` (specs/networking.md §4.2), and `rewound_position(slot, ms)`
     (returns the current position until `host_session` installs a history provider in T-008b).
     `game/net/` calls these; features never edit `game/net/`.
2. **Rules for all gameplay code (from T-006a on):**
   - Every gameplay mutation — damage/HP, ammo, Special charges, Boost meter, pickups, prop
     destruction, slow-mo triggers, Compactor phases, fall-off/respawn, round results — runs only
     where `Authority.is_authority` is `true` and is announced with `Authority.emit(...)`.
   - VFX, SFX, haptics, HUD flashes, camera shake, and `FlightRecorder` react **only** to
     `Authority.sim_event` (never to collision callbacks directly), so a Guest renders the same events
     received over the network with zero extra code paths.
   - Gameplay randomness uses the match RNG seeded by the Host (`match_start.seed`), never the global RNG.
3. **Every gameplay feature task (T-010 → T-018)** must: (a) guard its mutations as above, (b) add its
   event kinds to `sim_event_schema.gd` and, if it has persistent state, its snapshot fields /
   projectile type to `net_codec_snapshot.gd` + `snapshot_state.gd`, (c) register its snapshot
   **writer and reader** — the reader *is* the feature's Guest-side view (spawn/move visual
   projectiles, hide collected pads, hide destroyed props, show HP/ammo), (d) add
   `tests/sim/test_loopback_<feature>.gd` (shared harness `tests/support/loopback_harness.gd`)
   asserting that over lossy loopback the **Guest's scene nodes** end in the right state, not only
   that bytes arrived. T-013b and T-022 are integration and playtest tasks, not a deferred pile of
   Guest presentation.
4. `sim_event_schema.gd`, `snapshot_state.gd` and `net_codec*.gd` are shared append-only files
   (ADR 0008 § Shared files).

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
- `tests/sim/test_loopback_*.gd` together cover every event kind listed in `sim_event_schema.gd`
  (a unit test fails when a kind has no loopback coverage marker).
