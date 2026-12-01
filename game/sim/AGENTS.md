# game/sim

## Scope
Authoritative simulation: `Authority` (+ snapshot hooks), `HapticsDirector`, audio,
`SlowMoDirector`, chase camera. Sub-folders have their own `AGENTS.md` (ADR 0008 item 6).
Physics rules: ADR 0002 (time-scale safety, collision layers, control modes).

## Files
- `chase_camera.gd` (`ChaseCamera`) — chase rig, see Public API.
- `authority.gd` — autoload `Authority` (ADR 0015); `flight_log.gd` — autoload `FlightLog`.
- `haptics_director.gd` — autoload `HapticsDirector`.
- `dummy_driver.gd` (`DummyDriver`: `IDLE` / `CIRCLE`, `bot.dummy_*`), `audio_director.gd`
  (`AudioDirector`, minimal engine loop + boost whoosh, `audio.*`; full mix T-025).
- `damage_hull.gd` (`DamageHull`), `weapon_loadout.gd` (`WeaponLoadout`) — T-010 HP & dual slots.
- Sub-folders: `chassis/`, `weapons/`, `pickups/` (read their `AGENTS.md`); later `specials/`,
  `props/`, `vfx/`, `match/`, `bot/`.

## Public API
- `Authority`: `is_authority`, `local_slot`, `match_id`, `event_seq`, `tick_source`; signals
  `sim_event(kind, data)`, `envelope_emitted(envelope)`, `stale_event_dropped(envelope)`;
  `begin_match(id)`, `emit(kind, data) -> bool` (authority only, normalized + validated),
  `deliver_remote(wire_envelope) -> bool` (Guest; dedups `event_seq`, out-of-order OK within 256), `require(api) -> bool` — **every mutation API
  starts with `if not Authority.require(&"x"): return`**; `register/unregister_snapshot_writer/
  reader`, `collect_snapshot(state)`, `apply_snapshot(playout, newest)`, `set_position_source`,
  `set_history_provider`, `rewound_position(slot, ms)`, `reset()`. UI/input never call mutation
  APIs (`check-boundaries.sh` rule 11).
- `FlightLog`: `recorder` (`FlightRecorder`), `note(category, text)`, `attach_input(controller)`;
  fed by `Authority.sim_event`, stale drops (`[NET]`) and engine errors (`[ERR]`).
- `ChaseCamera` (`Node3D`): `target` (Node3D; a `ChassisPhysics` enables the Boost FOV kick),
  `add_trauma(amount 0..1)`, `snap()`, `camera` (`Camera3D` child, made current). Follows the
  target's interpolated transform; physics interpolation OFF; collision ray (mask `world`,
  excluding the car) + smoothing in `_process` with **unscaled** delta (real-time during
  slow-mo). Live `camera.*` tuning. Look-around: `orbit(relative)` swings the camera around a
  stopped target (`can_orbit()`; `orbit_yaw_deg` / `orbit_pitch_deg`, 0 = classic chase); the
  orbit eases back once the target moves again.
- `HapticsDirector.play(effect) -> bool` — `gear_tick`, `denied_blip`, `boost_kick`,
  `weapon_recoil`, `landing_thud`, `ram_thud`; priority guard on RealClock (a weaker effect never
  interrupts a stronger running one), amplitudes x `haptics.master_strength` x category strength;
  `sink` Callable replaceable in tests. Listens to `Authority.sim_event` (ram/hit/boost/denied).
- `DummyDriver.new(mode)`: `mode`, `next_input(car, sim_delta)` (sets `car.drive_scale`).
- `AudioDirector`: `follow(car, slot)`, `engine_pitch()`, `is_boost_active()`, `impacts_played`;
  boost whoosh fades out with `car.boosting`/`boost_duration_s`; plays metallic impact SFX on
  `car.impact_detected`; silent on headless `Dummy` driver.
- Chassis: see `chassis/AGENTS.md`.

## Tests
- `tests/sim/` (+ `test_loopback_<feature>.gd` per feature, ADR 0015); `tests/unit/test_haptics.gd`, `test_authority_hooks.gd`,
  `test_flight_recorder.gd`. Camera is exercised by `tests/sim/test_orbit_camera.gd` (look-around
  orbit) and `tests/capture/chassis_ramp_capture.tscn` (look at it with `capture-scene.sh`).
