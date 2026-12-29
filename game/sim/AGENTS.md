# game/sim

## Scope
Authoritative simulation: `Authority` (+ snapshot hooks), `HapticsDirector`, audio, `SlowMoDirector`,
damage presentation, chase camera. Physics rules: ADR 0002 (time scale, layers, control modes).

## Files
- `chase_camera.gd` (`ChaseCamera`) + `combat_shake.gd` (`CombatShake`, T-067: blasts by distance, own hits by damage); autoloads `authority.gd` (`Authority`, ADR 0015),
  `flight_log.gd` (`FlightLog`), `haptics_director.gd` (`HapticsDirector`).
- `dummy_driver.gd` (`DummyDriver`), `audio_director.gd` (`AudioDirector`) + `audio_mix.gd` (`AudioMix`) + `audio_catalog.gd`
  (`AudioCatalog`: ElevenLabs engines, weapons, Specials, impacts, alarms, music; slow-mo ducking/pitch) + `combat_voices.gd` (`CombatVoices`, T-067: positioned shots / blasts, hit ticks, KO crack); `hit_attribution.gd` (`HitAttribution`: who hit whom, presentation only). Master limiter + `SFX` bus: `default_bus_layout.tres`; every new sound player except music sets `bus = AudioCatalog.SFX_BUS` (Settings mutes it).
- `damage_hull.gd` (`DamageHull`), `weapon_loadout.gd` (`WeaponLoadout`) + `weapon_pod_rack.gd` (`WeaponPodRack`) — HP, infinite built-in MG + 3-slot inventory (all carried pods visible simultaneously) & Special slot.
- T-012: autoload `slow_mo_director.gd` (`SlowMoDirector`); `damage_vfx.gd` (`DamageVfx`: hit flash,
  smoke / flames by HP share), `wreck.gd` (`Wreck`: blackened chassis, 4 wheels + 3–5 scrap,
  pooled, `debris` layer), `vfx_prewarm.gd` (`VfxPrewarm`); `CombatRig` creates them per arena.
- Sub-folders (own `AGENTS.md`): `chassis/`, `weapons/`, `pickups/`, `props/`, `vfx/`, `specials/`, `match/`.

## Public API
- `Authority`: `is_authority`, `local_slot`, `match_id`, `event_seq`, `tick_source`, `world_tick()`
  (2P shared clock, slowed by slow-mo: Host `world_ticks`, Guest `WorldClock`); signals
  `sim_event(kind, data)`, `envelope_emitted(envelope)`, `stale_event_dropped(envelope)`;
  `begin_match(id)`, `emit(kind, data) -> bool` (authority only, normalized + validated),
  `deliver_remote(wire_envelope) -> bool` (Guest; dedups `event_seq`, out-of-order OK within 256), `require(api) -> bool` — **every mutation API
  starts with `if not Authority.require(&"x"): return`**; `register/unregister_snapshot_writer/
  reader`, `collect_snapshot(state)`, `apply_snapshot(playout, newest)`, `set_position_source`,
  `set_history_provider`, `rewound_position(slot, ms)`, `reset()`. UI/input never call mutation
  APIs (`check-boundaries.sh` rule 11).
- `FlightLog`: `recorder` (`FlightRecorder`), `note(category, text)`, `attach_input(controller)`;
  fed by `Authority.sim_event`, stale drops (`[NET]`) and engine errors (`[ERR]`).
- `ChaseCamera` (`Node3D`): `target` (Node3D; a `ChassisPhysics` enables the Boost FOV kick), `local_slot`,
  `add_trauma(amount 0..1)`, `raise_trauma(amount)` (strongest wins; `camera.shake_enabled` = Settings switch), `snap()`, `camera` (`Camera3D` child, made current). Follows the
  target's interpolated transform; physics interpolation OFF; collision ray (mask `world`,
  excluding the car) + smoothing in `_process` with **unscaled** delta (real-time during
  slow-mo). Live `camera.*`. Slow-mo: look swings to the focus (`focus_blend()`), KO trauma.
  Look-around: `orbit(relative)` around a stopped target (`can_orbit()`, `orbit_yaw_deg` /
  `orbit_pitch_deg`, 0 = classic chase), eases back once it moves.
- `HapticsDirector.play(effect) -> bool` — `gear_tick`, `denied_blip`, `boost_kick`, `weapon_recoil`,
  `landing_thud`, `ram_thud`, `ko_rumble`, `compactor_crunch`, `incoming_heartbeat`; `reset()`, priority guard, `sink`.
- `SlowMoDirector` (real time, Host/Solo decide): `request(reason, focus_pos) -> bool` (authority;
  `ko` always + overrides, others `slowmo.cooldown_ms`), `cancel(why)`, `is_active()`,
  `is_takedown_active()` (match flow waits before `round_over`), `current_time_scale_percent()`,
  `bind_authority(auth)`; signals `started(reason, focus, scale, ms)` / `ended(reason)`. Auto: KO on
  `hit_confirmed.hp_after == 0`, Heavy Impact on a burst `>= slowmo.min_damage`; restores `1.0` on
  pause, scene / match / authority change, `round_start`, arena teardown, `_exit_tree`. Guest: only
  presents `slow_mo_trigger`; `GuestSession` applies snapshot `time_scale_percent`.
- `DamageVfx.setup(car, hull, slot, explosions, auth)`: `stage`, `wreck`, `flash_left_ms()`,
  `smoke_emitting()`, `fire_emitting()`; driven by `hp_changed` + `hit_confirmed` only (Guest-safe).
  `Wreck`: `active`, `trigger()`, `restore()`, `active_debris()`, static `car_meshes(car)`.
- Props contract (T-014): blast Specials call `apply_prop_damage(amount, source)` on `destructible_props` in radius (authority; none is valid).
- `DummyDriver.new(mode)`: `mode`, `next_input(car, sim_delta)`.
- `AudioDirector`: `follow(car, slot, car_count)`, `engine_pitch()`, `is_boost_active()`, `music_duck_db()`,
  `set_incoming_warning(on)`; counters `impacts_played`, `hits_played`, `explosions_played`, `kos_played`, `incoming_beeps_played`, `denied_played`.

## Tests
- `tests/sim/` (+ `test_loopback_<feature>.gd`, ADR 0015; T-012 `test_slow_mo_and_damage.gd`,
  `test_loopback_slowmo_damage.gd`, captures `tests/capture/damage_{smoke,fire,wreck}.tscn`);
  `tests/unit/test_haptics.gd`, `test_authority_hooks.gd`, `test_flight_recorder.gd`;
  camera: `tests/sim/test_orbit_camera.gd`, `tests/capture/chassis_ramp_capture.tscn`.
