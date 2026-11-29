# Live Game-Feel Tuning Panel & JSON Patch Workflow

Because the decisive "last 20%" of a 3D vehicular combat game is **game feel** (gyro sensitivity,
suspension bounce, drift grip, *Burnout* slow-mo timing, Sky Mortar scatter, Garbage Truck ejection
force), **Car Wars** ships with a built-in **Live Tuning Lab (`ui:tuning_panel`)** so the owner can
tune parameters directly on the phone and hand the exact delta JSON to an AI agent.

## 1. Core Architecture (`TuningConfig`)

1. **Zero Hardcoded Gameplay Magic Numbers:**
   - Physics (`chassis_physics.gd`), input (`gyro_processor.gd`, `gesture_recognizer.gd`), camera &
     slow-mo (`chase_camera.gd`, `slow_mo_director.gd`), vehicle stats, and weapons/Specials read
     their constants from `TuningConfig` (`game/core/tuning_config.gd`).
2. **Two-Layer JSON Storage:**
   - **Committed defaults:** `game/config/default_tuning.json` (source of truth in git).
   - **Local tester overrides:** `user://tuning_overrides.json` (stores *only* keys modified on the
     device; survives app restarts and Obtainium APK upgrades!).
3. **Schema-Driven Sliders (`game/config/tuning_schema.gd`):**
   - Every parameter declares `key`, `category`, `label_en`, `label_pl`, `min`, `max`, `step`, and
     `unit`. Adding a new tunable parameter to the schema automatically renders its slider in the
     in-game `TUNE` drawer with zero manual UI layout edits.
4. **Instant Live Application:**
   - Adjusting any slider saves `user://tuning_overrides.json` (debounced) and emits
     `Tuning.tuning_changed(key, new_value)` so active cars, cameras, and weapons update **live in
     the running arena without restarting the match**.

## 2. Opening & Using the `TUNE` Drawer (`ui:tuning_panel`)

- **Entry points:**
  - **Pause Menu** during any Solo/Sandbox battle → **`TUNE GAME FEEL`** button.
  - **Title Screen / Garage** → **`TUNE`** icon button.
  - **`DBG` Overlay** → **`TUNE`** pill next to `COPY FOR AI` (or `F4` on desktop Mac).
- **UI Controls per Parameter:**
  - Category tabs: **`Controls`**, **`Driving`**, **`Camera & Slow-Mo`**, **`Vehicles`**, **`Weapons`**, **`Haptics`**.
  - Touch-friendly horizontal slider + `-` / `+` fine-step buttons + exact numeric badge.
  - Modified parameters highlight in **amber** with a `*` badge and an inline `↺` single-field reset button.
- **Solo Sandbox Quick-Test Bar (disabled in 2P Wireless):**
  - **`REFILL SPECIAL & BOOST`** — instantly loads full Special charges & 100% Boost for rapid testing.
  - **`CYCLE WEAPON`** — cycles Slot 1 through `Sky Mortar`, `Homing Missile`, `Rocket Salvo`, `Auto-Cannon`, `Mine`.
  - **`TOGGLE BOT AI (IDLE / ACTIVE)`** — freezes/unfreezes the opponent bot as a stationary crash-test dummy or active fighter.

## 3. Sharing Changes with AI Agents (`COPY DIFF JSON` / `PASTE JSON`)

### Exporting Tweaks Phone → AI Agent
Tap **`COPY DIFF JSON`** in the `TUNE` drawer. It copies **only the changed keys** to the Android
clipboard in a compact, self-describing JSON patch:

```json
{
  "car_wars_tuning_patch": 1,
  "app_version": "v0.2.0",
  "changes": {
    "controls.gyro_deadzone_deg": 5.0,
    "controls.gyro_max_tilt_deg": 32.0,
    "controls.gyro_curve_exp": 1.5,
    "driving.body_roll_scale": 1.25,
    "driving.lateral_grip": 8.5,
    "camera.slowmo_ko_scale": 0.18,
    "camera.slowmo_ko_ms": 1800,
    "vehicles.crusher.turn_speed": 2.35,
    "weapons.compactor_eject_impulse": 26.0,
    "weapons.sky_mortar_scatter_m": 3.0
  }
}
```

When the owner sends this JSON to Antigravity or Claude Code ("zapisz te ustawienia jako domyślne"),
the agent merges `changes` directly into `game/config/default_tuning.json`, runs
`./scripts/verify.sh --quick`, and commits!

### Importing Presets AI Agent → Phone (`PASTE JSON`)
Tapping **`PASTE JSON`** reads a `car_wars_tuning_patch` JSON from the phone clipboard, validates
keys/ranges against `tuning_schema.gd`, and applies it immediately — letting the owner test a
proposed AI tuning preset in 5 seconds without waiting for a new APK build.

### Resetting
- **`RESET TAB`** — clears overrides in the active category.
- **`RESET ALL TO DEFAULTS`** — deletes `user://tuning_overrides.json` and restores `default_tuning.json`.

## 4. Tunable Parameter Catalog (MVP Baseline)

| Category | Key Examples | Purpose |
|---|---|---|
| `controls` | `gyro_deadzone_deg`, `gyro_max_tilt_deg`, `gyro_curve_exp`, `gyro_smoothing_hz`, `touch_split_x`, `swipe_min_dp`, `double_swipe_ms` | Tilt steering feel & gesture responsiveness |
| `driving` | `gravity`, `suspension_rest_m`, `suspension_stiffness`, `suspension_damping`, `body_roll_scale`, `lateral_grip`, `drift_grip`, `boost_speed_mult`, `boost_duration_s`, `boost_recharge_per_s`, `ram_damage_scale`, `auto_right_torque` | *Vigilante 8* chassis bounce, cornering slide, boost kick & ramming weight |
| `camera` | `distance_m`, `height_m`, `pitch_deg`, `follow_lerp_speed`, `boost_fov_add_deg`, `shake_intensity`, `slowmo_impact_scale`, `slowmo_impact_ms`, `slowmo_ko_scale`, `slowmo_ko_ms`, `slowmo_min_damage` | Chase cam framing, explosion shake & *Burnout* slow-mo drama |
| `vehicles.<id>` | `max_speed`, `reverse_speed`, `engine_force`, `brake_force`, `turn_speed`, `max_hp`, `mass_kg` | Per-car balance for `crusher`, `interceptor`, `bruiser`, `viper` |
| `weapons` | `aim_assist_ballistic_deg`, `aim_assist_homing_deg`, `sky_mortar_apex_m`, `sky_mortar_scatter_m`, `sky_mortar_warning_s`, `sky_mortar_damage`, `homing_missile_speed`, `homing_turn_rate_deg`, `homing_damage`, `rocket_salvo_damage`, `autocannon_damage`, `mine_damage`, `compactor_range_m`, `compactor_crush_ms`, `compactor_damage`, `compactor_eject_impulse`, `bass_quake_radius_m`, `bass_quake_damage`, `bass_quake_up_impulse`, `swarm_missile_damage`, `barrel_damage`, `rooftop_fall_damage` | Weapon accuracy, Special devastation & arena hazard lethality |
| `haptics` | `master_strength`, `gesture_tick_strength`, `boost_kick_strength`, `weapon_recoil_strength`, `impact_and_explosion_strength` | Live tuning of tactile vibration punch for swipes, boost, gunfire, Compactor crunches & Slow-Mo blasts |
| `net` *(debug builds only, hidden in `TUNE` during a 2P match)* | `input_send_hz`, `interp_buffer_ms`, `prediction_blend`, `prediction_snap_m` | Guest prediction & interpolation feel (ADR 0012) |
| `bot.<difficulty>` | `reaction_s`, `aim_noise_deg`, `speed_scale`, `dodge_chance` | Solo bot difficulty (game-design §9) |

## 5. Multiplayer Consistency Rule

In **2P Wireless** matches:
- Sandbox cheats (`Refill Special`, `Cycle Weapon`, `Freeze Bot`) are completely hidden/disabled.
- **Host's active `tuning_diff` is sent inside `match_start`** and applied transiently in memory on
  Guest for that lobby session (never overwriting Guest's saved `user://tuning_overrides.json`),
  guaranteeing both phones simulate identical physics and weapon numbers!
