# T-006a — `Authority`, Sim Event Schema, Replication Hooks & `FlightRecorder`

- **Status:** done (Claude Code, 2026-11-30)
- **Read first (context budget):** [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), [specs/networking.md](../../specs/networking.md) §4.1 (envelope, normalization, event list) and §4.2 (last paragraph: replication hooks), [docs/debug-protocol.md](../debug-protocol.md) §2–§3, `game/core/AGENTS.md`, `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/authority.gd`, `game/sim/haptics_director.gd` (connect `sim_event`), `game/core/sim_event_schema.gd`, `game/core/snapshot_state.gd`, `game/core/flight_recorder.gd`, `scripts/check-boundaries.sh` (authority UI/input ban), `game/tests/unit/test_sim_events.gd`, `game/tests/unit/test_authority_hooks.gd`, `game/tests/unit/test_flight_recorder.gd`, shared files

## Goal
The authority model every later gameplay and net task builds on — no UI in this task.

## Requirements
1. `Authority` autoload (ADR 0015): `is_authority`, `local_slot`, `emit(kind, data)` → signal
   `sim_event(kind, data)`; `emit` passes `data` through `SimEventSchema.normalize` and (debug
   builds) validates it.
2. `sim_event_schema.gd`: envelope (`match_id`, `event_seq`, `sim_tick`, `kind`, `data`), field
   types `int / float / bool / string / vec3`, `normalize(kind, data)`, `validate(kind, data)`.
   Kinds defined now: `hit_confirmed`, `boost_denied`, `special_denied`, `round_start`,
   `round_over`; later tasks append theirs. Test: emit → JSON → parse → normalize is deep-equal
   **including types** to the local path.
3. `snapshot_state.gd` (`RefCounted`): the decoded snapshot per networking §4.2 (header, 2 cars,
   masks, projectiles). Replication hooks on `Authority`: `register_snapshot_writer/reader`,
   `collect_snapshot(state)`, `apply_snapshot(playout, newest)`, and
   `rewound_position(slot, ms)` (returns the current position; T-008b installs a history provider).
4. `check-boundaries.sh` bans calls to mutation APIs (`apply_damage`, `set_hp`, `consume_pickup`,
   `destroy_prop`, `add_charges`, `SlowMoDirector.request`) from `game/ui/` and `game/input/`
   (simple bash-3.2 grep); the APIs themselves `assert(Authority.is_authority)`.
5. `FlightRecorder` (`RefCounted`, owned by a tiny autoload): pre-allocated 150-entry ring
   (`[INP]`, `[PHY]`, `[WPN]`, `[VFX]`, `[NET]`, `[ERR]`) fed by `Authority.sim_event`, input and
   error hooks; `format_markdown_report(category, snapshot)` per docs/debug-protocol.md.
6. `HapticsDirector` connected to `Authority.sim_event`.
7. Tests: schema accept/reject, type normalization round trip, writer/reader registration order and
   call counts, ring wraparound, Markdown format with canonical IDs, haptics + recorder receive an
   emitted event.

## Done when
- `./scripts/verify.sh --quick` green; the guard rule catches a deliberately unguarded mutation
  (checked, then reverted); `game/sim/AGENTS.md` and `game/core/AGENTS.md` list the new Public API.

## Hand-off notes (2026-11-30)
- Mutation guard: `if not Authority.require(&"apply_damage"): return` (asserts in debug, prints a
  script error and returns `false` on a Guest; headless runs continue). Tests wrap it in
  `TestLog.expect_errors_begin/end`.
- Host forwarding (T-008b): connect `Authority.envelope_emitted` (full envelope with `event_seq`,
  `sim_tick` from `Authority.tick_source`, default `Engine.get_physics_frames()`), send
  `SimEventSchema.envelope_to_wire(e)` as JSON. Guest: `Authority.deliver_remote(parsed_json)`
  drops foreign `match_id` / old `event_seq` and emits `stale_event_dropped` (logged as `[NET]`).
- `round_start.spawn_slots` is an `int` (spawn layout id) — the schema has no array type yet.
- Recorder autoload is `FlightLog` (`FlightLog.recorder`), since `FlightRecorder` is the class name;
  T-006b reads it. `FlightLog.attach_input(controller)` must be called by the scene that creates
  the `PlayerInputController` (T-007a sandbox).
- `check-boundaries.sh` rule 11 was proven against a deliberate `car.apply_damage(5)` /
  `SlowMoDirector.request(1)` in `game/input/` (2 violations), then reverted.
- Fixed a runner bug: `before_each`/`after_each` coroutines were not awaited (leaked a
  `GDScriptFunctionState` from `test_haptics`).
