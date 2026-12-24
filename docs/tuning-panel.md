# Live Game-Feel Tuning Panel & JSON Patch Workflow

Because the decisive "last 20%" of a 3D vehicular combat game is **game feel** (tilt sensitivity,
suspension bounce, drift grip, *Burnout* slow-mo timing, Sky Mortar scatter, Garbage Truck ejection
force), **Car Wars** ships with a built-in **Live Tuning Lab (`ui:tuning_panel`)** so the owner can
tune parameters directly on the phone and hand the exact delta JSON to an AI agent (ADR 0009).

## 1. Core Architecture (`TuningConfig`)

1. **Zero hardcoded gameplay magic numbers:** physics (`chassis_physics.gd` + parts), input
   (`gyro_processor.gd`, `gesture_recognizer.gd`), camera (`chase_camera.gd`), slow-mo
   (`slow_mo_director.gd`), vehicle stats, weapons/Specials, bot and net parameters read their
   constants from `TuningConfig` (`game/core/tuning_config.gd`, `RefCounted`) through the `Tuning`
   autoload (`game/config/tuning.gd`).
2. **Two data files (not code, so not limited by the 300-line `.gd` cap):**
   - `game/config/default_tuning.json` — committed default values (source of truth in git), keyed
     `"<category>.<name>"` (e.g. `"driving.lateral_grip"`, `"vehicles.crusher.max_speed"`).
   - `game/config/tuning_schema.json` — per key: `type` (`float` | `int` | `bool`), `min`, `max`,
     `step`, `unit`, `label_en`, `label_pl`. Every default has exactly one schema entry and vice versa.
   - JSON numbers are always parsed as floats: `TuningConfig` coerces `int` keys and rejects
     non-integral values for them; `bool` keys accept only `true`/`false`.
3. **Device overrides:** `user://tuning_overrides.json` stores *only* keys modified on the device;
   survives app restarts and Obtainium upgrades (same signing key, ADR 0010). On load they are
   sanitized against the current schema (unknown keys / wrong types dropped, values clamped,
   entries equal to the default removed). Every numeric value is quantized to its schema `step` and
   JSON is written with full float precision, so values survive any round trip exactly (ADR 0009).
4. **Scopes (fixed per category):**

   | Scope | Categories | Meaning |
   |---|---|---|
   | **`sim`** | `driving`, `vehicles`, `weapons`, `slowmo`, `match`, `train` | Changes outcomes; identical on both phones in 2P (sent by Host) |
   | **`local`** | `controls`, `camera`, `haptics`, `net`, `audio`, `bot` | Personal feel / device / Solo-only; never synced |

5. **Instant live application:** editing a value saves overrides (debounced, real time) and emits
   `Tuning.tuning_changed(key, value)` so active cars, cameras, weapons update **live in the running
   arena** without restarting the match.

## 2. Opening & Using the `TUNE` Drawer (`ui:tuning_panel`)

- **Entry points** (added as the screens exist): `DBG` overlay → **`TUNE`** pill / `F4` (T-007b),
  sandbox Pause button (T-007b), battle Pause menu → **`TUNE GAME FEEL`** (T-017b), Title / Garage
  **`TUNE`** icon (T-019/T-020).
- **UI controls per parameter:**
  - Category tabs generated from the schema categories (`Controls`, `Driving`, `Vehicles`,
    `Weapons`, `Slow-Mo`, `Camera`, `Haptics`, `Bot`, `Net` — `Net` only in debug builds).
  - Touch-friendly slider (or toggle for `bool`) + `-` / `+` fine-step buttons + exact value badge.
  - Modified parameters highlight in **amber** with a `*` badge and an inline `↺` reset.
- **Solo Sandbox quick-test bar** (hidden in 2P). Features register their own action callbacks via
  `Tuning.register_sandbox_action(id, callable)` so later tasks enable buttons without editing
  `tuning_panel.gd`; unregistered buttons appear disabled until their feature exists:
  - **`REFILL BOOST`** (T-007b), **`CYCLE WEAPON`** through Sky Mortar / Homing Missile / Rocket Salvo /
    Auto-Cannon / Mine (T-010/T-011), **`REFILL SPECIAL`** (T-013),
    **`DUMMY: IDLE / CIRCLE`** for the sandbox target car (T-007b),
    **`TOGGLE BOT AI (IDLE / ACTIVE)`** (T-018), **`EXPLODE BARREL`** (T-007c), **`HIT TARGET −25`**
    (T-012: smoke → fire → KO Takedown with slow-mo; `Reset cars` brings the target back),
    **`NEXT CAR ▸`** (T-013: reloads the sandbox with the player in the next roster car, all 5).

## 3. Sharing Changes with AI Agents (`COPY DIFF JSON` / `PASTE JSON`)

### Exporting Tweaks Phone → AI Agent
Tap **`COPY DIFF JSON`**. It copies **only the changed keys** (both scopes) to the clipboard:

```json
{
  "car_wars_tuning_patch": 1,
  "app_version": "0.2.0",
  "sim_schema_hash": "9b7a…",
  "sim_defaults_hash": "3f1c…",
  "changes": {
    "controls.gyro_deadzone_deg": 5.0,
    "controls.gyro_max_tilt_deg": 32.0,
    "controls.gyro_curve_exp": 1.5,
    "driving.body_roll_scale": 1.25,
    "driving.lateral_grip": 8.5,
    "slowmo.ko_scale": 0.18,
    "slowmo.ko_ms": 1800,
    "vehicles.crusher.turn_speed": 2.35,
    "weapons.compactor_eject_impulse": 26.0,
    "weapons.sky_mortar_scatter_m": 3.0
  }
}
```

When the owner sends this JSON to an agent ("zapisz te ustawienia jako domyślne"), the agent merges
`changes` into `game/config/default_tuning.json` (validating against the schema), runs
`./scripts/verify.sh --quick`, and commits. If `sim_defaults_hash` differs from the current
defaults' hash, the agent first reports which keys changed in git since that build.

### Importing Presets AI Agent → Phone (`PASTE JSON`)
**`PASTE JSON`** reads a `car_wars_tuning_patch` from the clipboard, validates every key
(known key, correct type, in range) and applies it immediately — or rejects the whole patch with a
list of offending keys. Lets the owner test a proposed preset in 5 seconds without a new APK.

### Resetting
- **`RESET TAB`** — clears overrides in the active category.
- **`RESET ALL TO DEFAULTS`** — deletes `user://tuning_overrides.json` and restores `default_tuning.json`.

## 4. Tunable Parameter Catalog (MVP Baseline)

| Category (scope) | Key examples | Purpose |
|---|---|---|
| `controls` (local) | `tilt_enabled`, `debug_gestures`, `gyro_deadzone_deg`, `gyro_max_tilt_deg`, `gyro_curve_exp`, `gyro_smoothing_hz`, `gyro_blend`, `tilt_invert`, `touch_split_x`, `throttle_*` (slider size, deadzone, spring return, boost tap), `stick_*`, `tilt_indicator_dp` | Tilt steering feel, throttle slider & stick (`tilt_enabled` / `debug_gestures` are the pre-Settings toggles; T-019's Settings screen edits the same keys) |
| `driving` (sim) | `gravity`, `suspension_rest_m`, `suspension_stiffness`, `suspension_damping`, `body_roll_scale`, `lateral_grip`, `drift_grip`, `boost_speed_mult`, `boost_duration_s`, `boost_cost`, `boost_recharge_per_s`, `ram_damage_scale`, `ram_cooldown_s`, `auto_right_torque` | Chassis bounce, cornering slide, boost kick & ramming weight |
| `vehicles.<id>` (sim) | `max_speed`, `reverse_speed`, `engine_force`, `brake_force`, `turn_speed`, `max_hp`, `mass_kg` | Per-car balance for `prototype` (T-004b/T-007a, until the roster exists), `crusher`, `interceptor`, `bruiser`, `viper` |
| `weapons` (sim) | `aim_assist_ballistic_deg`, `aim_assist_homing_deg`, `sky_mortar_apex_m`, `sky_mortar_scatter_m`, `sky_mortar_warning_s`, `sky_mortar_damage`, `homing_missile_speed`, `homing_turn_rate_deg`, `homing_damage`, `rocket_salvo_damage`, `autocannon_damage`, `mine_damage`, `compactor_range_m`, `compactor_crush_ms`, `compactor_damage`, `compactor_drive_scale`, `compactor_eject_impulse`, `compactor_timeout_ms`, `bass_quake_radius_m`, `bass_quake_damage`, `bass_quake_up_impulse`, `swarm_missile_damage`, `barrel_damage`, `guardrail_break_speed_mps`, `rooftop_fall_damage` | Weapon accuracy, Special devastation & hazard lethality |
| `slowmo` (sim) | `ko_scale`, `ko_ms`, `impact_scale`, `impact_ms`, `cooldown_ms`, `min_damage`, `burst_window_ms` | *Burnout* slow-mo drama (host-decided in 2P) |
| `match` (sim) | `round_s`, `sudden_death_s`, `sudden_death_dmg_mult`, `crate_respawn_s`, `golden_first_s`, `golden_respawn_s`, `repair_hp`, `repair_respawn_s` | Round flow & pickup economy |
| `train` (sim) | `interval_s`, `speed_mps`, `warning_s`, `damage_frac`, `throw_side_mps`, `throw_up_mps` | Frost Pass train: how often, how fast, how hard it hits |
| `camera` (local) | `distance_m`, `height_m`, `pitch_deg`, `follow_lerp_speed`, `boost_fov_add_deg`, `shake_intensity` | Chase cam framing & shake |
| `haptics` (local) | `master_strength`, `gesture_tick_strength`, `throttle_rumble_strength`, `detent_strength`, `hard_launch_accel_mps2`, `hard_brake_decel_mps2`, `hard_brake_min_mps`, `accel_smoothing_hz`, `boost_kick_strength`, `weapon_recoil_strength`, `impact_and_explosion_strength` | Tactile punch |
| `net` (local, debug builds only) | `input_send_hz`, `interp_buffer_ms`, `prediction_blend`, `prediction_blend_slowmo`, `slowmo_resync_ms`, `prediction_snap_m`, `prediction_vel_snap_mps`, `impulse_flag_ticks`, `prediction_history`, `host_input_queue_target`, `input_starved_neutral_ticks`, `nearby_max_in_flight`, `nearby_upgrade_wait_s`, `host_list_empty_after_s`, `nearby_degrade_drop_pct`, `nearby_degrade_rtt_ms`, `nearby_degrade_hold_s`, `nearby_recover_hold_s` | Guest prediction & link behavior (ADR 0012) |
| `audio` (local) | `master_db`, `music_db`, `sfx_db`, `engine_pitch_range` | Mix |
| `bot.<difficulty>` (local, Solo only) | `reaction_s`, `aim_noise_deg`, `speed_scale`, `dodge_chance` | Solo bot difficulty (game-design §9) |

## 5. Multiplayer Consistency Rules (ADR 0009, specs/networking.md §4.3)

In **2P Wireless** matches:
- Sandbox bar hidden; `sim` categories read-only on both phones; `local` stays editable.
- `hello` carries `protocol_version` + `sim_schema_hash` + `sim_defaults_hash`; any mismatch →
  `reject` ("Update the app on both phones").
- **Host's `sim`-scope overrides are sent as `tuning_diff` inside `match_start`.** Guest builds its
  session config as **defaults + Host diff** in memory (its own `sim` overrides are ignored for the
  session, never overwritten in `user://tuning_overrides.json`), so both phones simulate identical
  physics and weapon numbers while each player keeps their own controls, camera, and haptics.
  `match_start.sim_config_hash` (Host's effective `sim` config) is verified by the Guest after
  applying the diff; a mismatch is a `reject` (`incompatible_session_tuning`).
- On 2P session teardown (`ENDED`, `leave_lobby`, disconnect), Guest restores its own local `sim`
  overrides in memory so subsequent Solo play uses the player's saved overrides again.
