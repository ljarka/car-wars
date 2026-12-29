# Game Design Specification

Authoritative gameplay, physics, controls, vehicles, weapons, destruction, slow-motion camera,
arenas, HUD, debug telemetry, and match rules specification for **Car Wars** (Godot 4).

> **Numbers rule:** every number in this file is an **initial default**. From T-004 on, the live
> source of truth for numbers is `game/config/default_tuning.json` (ADR 0009). When a tuned value
> diverges from this spec, update the JSON — not this file — unless the *design intent* changes.

## 1. Core Loop & Content Philosophy

- **Everything unlocked from minute one:** All 4 vehicles and all 4 3D arenas are immediately
  playable in both 2P Wireless and Solo modes — zero paywalls or unlock grind.
- **Local player profile:** Saved locally (`user://profile.json`) with player nickname, preferred
  vehicle, settings (gyro sensitivity, tilt on/off, audio toggles, haptics toggle, debug overlay
  toggle, language override), and match win/loss stats.
- **Bilingual UI (`en` + `pl`):** Auto-detected from device locale via `game/translations/strings.csv`
  with manual override in Settings.

```
Title Screen (Nickname + Stats + Quick Debug toggle)
  ├── Solo vs. AI Bot (Easy / Normal / Hard) ──► Garage & Arena Select ──┐
  ├── Tournament (Solo, §1.2) ──► Ladder of 5 fights ──► Battle ──► Results ──► Ladder
  └── 2P Wireless ──► 1-Tap Nearby / LAN List ──► Shared Lobby ──────────┼──► 3-2-1 Countdown
                      (Host advertises,           (Both pick any car,    │    (auto-zeros gyro)
                       Guest taps Host)            Host picks arena and  │           │
                                                   duel / vs. bots,      │           │
                                                   both tap READY)       │           ▼
                                                                         │    3D Arena Battle
                                                                         │   (Best of 3 Rounds)
                                                                         │           │
                                                                         │           ▼
                                                                         └─── Match Results ──► Rematch / Lobby
```

### 1.1 Round Start State
- Both cars spawn at the arena's two opposing spawn points, full HP, with their **built-in
  infinite-ammo Machine Gun** (`wpn:machine_gun`) active and **0 secondary weapons**, **0 Special
  charges**, Boost meter full (`40` = one boost), throttle lever centred (`0` = brake & hold).
- During the `3-2-1` countdown cars are frozen; gyro neutral is captured at `1`.

### 1.2 Solo Tournament (T-063)
Five Best-of-3 fights in a fixed order against named rivals; the last one is the boss.

| Fight | Rival | Car | Arena | Bot |
|---|---|---|---|---|
| 1 | Rookie | Nova | Desert Canyon | Easy |
| 2 | Cobra | Viper | Prairie Farm | Normal |
| 3 | Shadow | Interceptor | Paradise Island | Normal |
| 4 | Ram | Bruiser | Rooftop Helipad | Hard |
| 5 (final) | Scrap King | Crusher, golden paint | Scrapyard Ring | Hard, HP x `bot.boss_hp_mult` |

- Any car, and it can change between fights: the tournament locks and unlocks nothing.
- A lost, drawn or abandoned fight is tried again, as often as needed.
- Stars per won fight: 3, minus 1 when a round was not won, minus 1 when it took more than one try.
- Record: the finished run with the most stars, then the shortest fighting time (lost tries count).
- The run is saved after every fight and continues after the game is closed.

## 2. Controls Specification (Landscape Only)

The game runs in `sensor_landscape`. Controls keep the screen clear of virtual thumbsticks while
remaining intuitive on hardware and 100% testable on desktop/emulator (ADR 0005, amended by ADR 0011).

### 2.0 Touch Zones (multi-touch, ADR 0011)

| Zone | Area | Accepts |
|---|---|---|
| **Top strip** | top `12%` of screen height | Pause / `DBG` / `TUNE` buttons only — no gestures |
| **Fire half** (camera side) | half of the safe area on the front-camera side (below top strip, excluding Special button rect) | Tap / hold = fire Standard Weapon |
| **Special button** | golden button in the fire half's bottom corner (`≥ 96 dp`) | Tap = fire Special |
| **Drive half** (opposite the camera) | the other half (below top strip) | Throttle slider in its bottom corner (tilt ON) or the stick (tilt OFF); the rest is inert |

- **Sides follow the camera:** the driving controls go opposite the front camera — the display
  cutout's side if Android reports one, else the rotation (`ROTATION_90` = camera left → drive
  right, `ROTATION_270` = camera right → drive left); re-checked every `500 ms` (ADR 0018).
- Each touch (`index`) is **owned by the zone where it started** for its whole lifetime, so the left
  thumb holds fire while the right thumb holds the throttle knob (owner swap, ADR 0018). A finger sliding across the center never
  switches zones.
- The split position is tunable (`controls.touch_split_x`, default `0.5`).

### 2.1 Steering — Tilt (ADR 0011)

- **Primary source (all platforms):** Godot `Input.get_gravity()` (on Android backed by the fused
  `TYPE_GRAVITY` sensor) converted to a landscape roll angle, low-pass filtered
  (`controls.gyro_smoothing_hz`) and optionally blended with `Input.get_gyroscope()` for
  responsiveness. No Android plugin is needed for steering.
- **Optional upgrade:** `TYPE_GAME_ROTATION_VECTOR` via the `CarWarsNearby` plugin is added **only**
  if playtests show the gravity path is too noisy or laggy (decision recorded as a new ADR).
- **Mapping:** Tilting phone left steers left (`steer in [-1.0, 0.0)`), tilting right steers right
  (`steer in (0.0, +1.0]`). Handles both landscape orientations (`SCREEN_LANDSCAPE` and
  `SCREEN_REVERSE_LANDSCAPE`). The Android engine code already rotates sensor vectors into screen
  space (`sensor_screen_aligned = true`, verified against the pinned engine source in T-005; the
  `DBG` raw-gravity readout is the owner's sanity check); `controls.tilt_invert` (local) is the
  escape hatch (ADR 0011).
- **Screen side choice (`controls.screen_orientation`, Pause `Screen:` button / `TUNE`):** `auto`
  (default, below), `camera left` (always `SCREEN_LANDSCAPE`) or `camera right` (always
  `SCREEN_REVERSE_LANDSCAPE`); a fixed choice also applies in menus. Saved per device.
- **Orientation lock (`auto`):** at countdown start the screen orientation is locked to the current
  landscape side for the whole round; menus use `sensor_landscape` again. The *current* side comes
  from `AndroidBridge.get_display_rotation()` (Godot's `screen_get_orientation()` only returns the
  requested `sensor_landscape`, ADR 0011).
- **Before Settings exists (T-019):** tilt on/off and debug gestures are the local tuning keys
  `controls.tilt_enabled` / `controls.debug_gestures`, editable in `TUNE`.
- **Calibration:** Neutral tilt is auto-captured at every `3-2-1` round countdown and can be
  re-centered anytime from the Pause overlay.
- **Response curve:**
  - Deadzone: `±4°` → `steer = 0.0`.
  - Full lock: `±35°` default (Settings presets: Low `45°` / Medium `35°` / High `25°`).
  - Curve: `sign(x) * pow(abs(x), 1.35)` applied to the normalized value after the deadzone.
- **Tilt indicator (tilt ON):** a thin horizontal gauge line above the bottom-centre HUD with a
  needle at the current `steer` (no gear pill: the `R / STOP / DRIVE / BOOST` indicator was removed) (centre notch = straight, orange needle = turning). It is a
  read-out, not a control: no knob, no touch area.
- **Tilt OFF mode (Settings, all devices):** the throttle slider is replaced by an on-screen
  **stick** (knob in a ring, `controls.stick_dp`) in the bottom-right corner: x steers, up = throttle,
  down = brake / reverse; it springs back to the centre on release; grab-release-grab within
  `controls.throttle_double_tap_ms` requests a Boost. Also used on the Android emulator.
- **Desktop fallback:** `A / D` steer, `W / S` = lever one step (`controls.throttle_key_step`) up /
  down, `Shift` floors the lever + boost, `Space` fire
  Standard Weapon, `E` fire Special, `F3` toggle Debug Overlay, `F4` toggle `TUNE` panel.

### 2.2 Throttle, Brake, Reverse & Boost — Throttle Slider

A vertical **throttle slider** sits in the bottom-right corner of the right half (tilt ON). Its knob
is a throttle lever (`PlayerInput.throttle`, `-1..+1`) and **stays where it is released**
(`controls.throttle_spring_return` makes it snap back to the centre instead):

| Knob | Effect |
|---|---|
| **Centre** (default, `±controls.throttle_deadzone`) | Brakes to a standstill and holds (not a coast state) |
| **Up** | Drives toward that share of the top speed; at the very top = full speed |
| **Down** | While `forward_speed > driving.brake_to_reverse_speed_mps` (`2.0 m/s`): brakes, harder the lower the knob; below it: reverses toward that share of `reverse_speed` |
| **Double tap on the knob at the top** (`value ≥ controls.throttle_boost_min`, two taps within `controls.throttle_double_tap_ms`) | Requests **Boost** (`1.8 s`, `+55%` top speed, forward impulse, exhaust flames, FOV kick) if meter `≥ 40`; otherwise a "denied" blip |

- Touching the knob grabs it without a jump: it **grows** (`controls.throttle_knob_grab_scale`) and
  gives a short **vibration** (`knob_grab`). Touching the track elsewhere jumps the knob to the
  finger. The top cap of the track is gold (boost zone); the knob turns gold there.
- **Notches:** reaching the bottom, the centre or the top gives a light vibration (`detent_tick`).
- The track is deliberately subtle (thin translucent lane); the knob is the control.
- **Hard launch / hard brake vibration** follows the car's **real** acceleration (`AccelFeel`):
  `≥ haptics.hard_launch_accel_mps2` with the lever forward (`hard_launch`), deceleration
  `≥ haptics.hard_brake_decel_mps2` with the lever back above `hard_brake_min_mps` (`hard_brake`).
  Crashes don't count (lever gating). Local feedback only.
- **Boost meter (`0..40` = one boost, ADR 0018):** shown as the gold fill of the throttle knob
  (no separate bar); starts each round full; recharges passively at `12/s` (`+18/s` extra while
  drifting); Boost Pads refill it; triggering Boost costs `40` and empties the knob.

### 2.3 Dual Weapon Firing & Aim-Assist

Each vehicle holds **two independent weapon slots**:

1. **Slot 1 — Primary & Secondary Inventory (Vigilante 8 style, fire half tap/hold):** every car has
   a permanent **built-in Machine Gun** (`wpn:machine_gun`, infinite ammo) plus up to **3 carried
   secondary weapons** from `?` crates. Tap the HUD weapon card (or press `Q` / `Tab`) to cycle
   between carried weapons and the Machine Gun; picking up a carried weapon stacks its ammo up to
   `weapons.ammo_stack_mult × crate_ammo`, picking up a 4th new weapon replaces the currently
   selected slot, and depleting a weapon removes it and auto-switches to the next one (or back to
   Machine Gun).
2. **Slot 2 — Vehicle Special (golden button):** lights up with charge pips when charges are loaded.
3. **Aim-Assist (all weapons fire along the car's forward axis, then get corrected):**
   - **Ballistic / plasma / rocket-salvo:** snaps toward the opponent within a `±15°` horizontal cone
     and `45 m` when line-of-sight is clear.
   - **Homing weapons** (Homing Missile, Swarm Storm): lock-on within a `±45°` forward cone, shown
     by an on-screen lock diamond. Without lock they fly straight.
   - **Sky Mortar:** auto-targets the opponent anywhere within `75 m` (Section 6.1).

## 3. Clocks: Simulation Time vs. Real Time

Slow-mo uses `Engine.time_scale`, which slows `Timer`s, `Tween`s, `AnimationPlayer`s, and `_process`
delta. In Godot 4 the engine keeps running **`60` physics ticks per real second** and each tick's
`delta` / `state.step` becomes **`time_scale / 60`** (verified in the engine source and asserted by
a T-001 engine test, ADR 0002). Per-tick impulses are therefore forbidden (continuous forces/torques
only) and simulation time is accumulated from `_physics_process(delta)`. Audio pitch is **not** scaled by the engine (the
audio director pitch-shifts during slow-mo). `Engine.time_scale` is never set to `0`; freezing uses
`get_tree().paused`. To stay correct every timed rule declares its clock:

| Clock | Used for |
|---|---|
| **Simulation time** (scaled) | Physics, weapon cooldowns, projectile flight, boost duration, mine arming/lifetime, pickup respawns, round timer, compactor phases, auto-righting |
| **Real time** (`RealClock`, unscaled) | Gesture windows (`300/450 ms`), slow-mo durations and the slow-mo cooldown, network send rates, interpolation buffer, timeouts/heartbeats, countdown `3-2-1`, UI animations, haptics |

All timer helpers live in `game/core/` (`SimClock` / `RealClock`) so the choice is explicit.
`RealClock.now_ms()` reads `Time.get_ticks_msec()` in production, and switches to a deterministic
virtual clock stepped by `1000.0 / 60.0 ms` per frame under `--fixed-fps 60` headless tests so
fast-forwarded simulations advance real-time timers cleanly. Real-time UI animations use
`Tween.set_ignore_time_scale(true)` and `get_tree().create_timer(t, true, false, true)` (ignore time
scale).

## 4. Driving Physics & Destruction

### 4.1 Arcade Raycast Vehicle Physics (`RigidBody3D` + 4 suspension ray queries, Jolt)
- Bouncy chassis pitch/roll on acceleration, braking, and cornering, paired with responsive,
  high-grip arcade steering.
- **Auto-righting:** tilted past `75°` for `> 0.8 s` → torque smoothly rights the car onto its wheels.
- **Heavy ramming:** car-to-car hits deal `0–20 dmg`, scaled by closing speed above `8 m/s` and by
  mass ratio (the heavier car takes less). Each pair of cars has a `0.5 s` ram-damage cooldown.
  Closing speed uses velocities cached at the start of the tick (before contact resolution).
- **Engineering rules** (ADR 0002): suspension rays are queried in `_integrate_forces`, mask the
  `world` layer only; collision layers `world / vehicles / props / pickups / projectiles / debris /
  hazards / barriers`; physics interpolation on (teleports call `reset_physics_interpolation()`);
  chassis control modes `AUTHORITATIVE / PREDICTED / PUPPET` with all external state writes applied
  in `_integrate_forces` (ADR 0002 item 9).

### 4.2 Explosions & Progressive Vehicle Damage
- **Visual damage states:**
  - `60%–31% HP`: sparks on impacts + light grey hood smoke.
  - `≤ 30% HP`: thick black smoke + flickering engine flames + low-HP heartbeat pulse.
  - `0% HP` (**Total Wreck KO**): multi-stage explosion — `OmniLight3D` flash, shockwave ring,
    `GPUParticles3D` fireball + smoke column, **4 detached wheels + 3–5 generic scrap pieces**
    (primitive meshes tinted with the car's paint — the Kenney models have separate wheels but no
    separate hood/bumper) launched as temporary physics debris (despawn after `4 s`), and the
    blackened chassis tumbling. Debris lives on the cosmetic `debris` layer (collides with `world`
    only), is pooled, and is simulated locally on each phone.
- **First-use hitch guard:** explosion, smoke, fire, and slow-mo materials/particles are pre-warmed
  off-screen when an arena loads, so the first KO never stalls on shader compilation.
- **Specials are tide-turners:** one fully landed Special = `35%–70%` of an enemy's max HP, with
  oversized VFX, shockwaves, and screen shake.

### 4.3 Slow-Motion Destruction Camera (`SlowMoDirector`)
- **KO Takedown:** `time_scale = 0.22` for `1.6 s` real time; camera swings toward the wreck,
  vignette, bass boom, rumble, then eases back to `1.0x`. Always fires, ignores the cooldown, and
  overrides any active Heavy Impact slow-mo.
- **Heavy Impact:** `time_scale = 0.35` for `0.6 s` real time. Triggers (subject to an `8 s` real-time
  cooldown):
  - a single hit or burst dealing `≥ 40 dmg` (burst = damage to one car summed over
    `slowmo.burst_window_ms`, default `300 ms` sim),
  - any **Special** connecting with the opponent (once per Special activation),
  - the **Compactor crush** moment,
  - a **2+ barrel chain explosion** damaging a car.
- Player input stays live during slow-mo (it simply acts in slowed physics).
- Numbers live under `slowmo.*` (scope `sim`, ADR 0009): `ko_scale`, `ko_ms`, `impact_scale`,
  `impact_ms`, `cooldown_ms`, `min_damage`.
- `SlowMoDirector` is an autoload (`PROCESS_MODE_ALWAYS`) and restores `time_scale = 1.0` on scene
  change, pause, round **reset**, disconnect, and `_exit_tree`. A KO ends the round *logically* at
  once, but `round_over` presentation and the round reset wait until the KO Takedown has finished
  (the Takedown is never cut short by its own round end).
- **2P:** only the Host decides slow-mo. The snapshot field `time_scale_percent` is the single source
  of truth on Guest; the `slow_mo_trigger` event only drives camera/VFX/SFX/haptics
  (specs/networking.md §3.5).

## 5. Vehicle Roster (MVP: 4 Vehicles)

Built on custom/kit `.glb` models with P1/P2 paint trims and five surface-seated weapon mount
`Marker3D` points (`HoodMount`, `RoofMount`, `TrunkMount`, `LeftMount`, `RightMount`).
**Built-in Machine Gun rule (all vehicles):** every car design **must** integrate a permanent,
well-seated built-in Machine Gun (`RightMount`, always mounted on the chassis with flush baseplate,
clear forward line of fire, and no clipping with fenders, wheels, roll cages, or Special parts).
Extra moving parts (compactor scoop, subwoofers, missile rack) are built in the vehicle's `.tscn`.

| Vehicle | Archetype | Top speed | HP | Handling | Boost | Signature **Special** |
|---|---|---|---|---|---|---|
| **Crusher** (`veh:crusher`) | Armored garbage truck | `23 m/s` | `165` | 2/5 | 3/5 | **Hydraulic Compactor** (`spc:compactor`, 1 charge, `60 dmg`) — see 5.1 |
| **Interceptor** (`veh:interceptor`) | Muscle coupe | `34 m/s` | `95` | 4/5 | 5/5 | **Twin Plasma Overdrive** (`spc:twin_plasma`, 2 charges, `32 dmg` each) — fast twin-beam volley (`±15°` aim-assist) detonating in a blue-white blast with strong backward knockback (`12 m/s` impulse) |
| **Bruiser** (`veh:bruiser`) | Lifted off-road pickup | `28 m/s` | `135` | 3/5 | 3/5 | **Bass Quake** (`spc:bass_quake`, 2 charges, `30 dmg` each) — `14 m` radius ground shockwave (full damage within `6 m`, linear falloff to `50%` at edge) launching cars `8 m` up and **detonating** every barrel in the radius (barrels are static, §7.1) |
| **Viper** (`veh:viper`) | Agile combat buggy | `32 m/s` | `90` | 5/5 | 4/5 | **Swarm Storm** (`spc:swarm_storm`, 1 salvo, `6 × 10 dmg`) — 6 micro-missiles launch vertically, then home onto the opponent from above (each with `±45°` lock; unlocked missiles scatter) |

### 5.1 Hydraulic Compactor (Crusher) — Exact Behavior
1. **Capture check:** on activation, the opponent must be within a **front** cone of `9 m` / `±30°`
   with clear line-of-sight (in 2P, Host applies a small lag-compensated capture tolerance for Guest
   inputs; see specs/networking.md §3.5). If not, the scoop slams shut on air (short `0.4 s` jaw
   animation, `1.5 s` whiff cooldown; charge is **not** lost on a miss in 2P/Solo so latency never
   eats a Golden Crate).
2. **Grab (`0.35 s` sim):** victim switched to kinematic (`freeze_mode = FREEZE_MODE_KINEMATIC`,
   `freeze = true`), its chassis forces, auto-righting, and fall-off checks disabled, a collision
   exception added between victim and Crusher (`add_collision_exception_with`, both ways), and moved
   onto the live `CompactorBay` marker by a `tween_method` interpolating `t ∈ [0..1]` against the
   current `CompactorBay.global_transform` in `TWEEN_PROCESS_PHYSICS` (never a static
   `tween_property`). Victim inputs are ignored; Crusher keeps driving at
   `weapons.compactor_drive_scale` (`50%`) top speed.
3. **Crush (`1.3 s` sim):** jaws grind, sparks and scrap particles; `60 dmg` applied as 4 ticks of
   `15`. The first tick triggers Heavy Impact slow-mo. The victim is immune to other damage sources
   while grabbed.
4. **Eject:** the eject position (behind-above the truck) is checked with a `ShapeCast3D` of the
   victim's hull; if blocked, the nearest free of 4 fallback offsets is used (never unfreeze inside
   geometry). Zero `linear_velocity` and `angular_velocity`, unfreeze victim,
   `reset_physics_interpolation()`, launch backward-up with `18 m` effective throw
   (`weapons.compactor_eject_impulse`), `1.0 s` invulnerability; the collision exception is removed
   after `0.5 s`.
5. **Fail-safes:** grab is cancelled (victim ejected immediately) if Crusher is KO'd, flips past
   `75°`, the round ends, or the whole sequence exceeds `weapons.compactor_timeout_ms` (hard
   timeout). Every exit path re-enables the victim's chassis. Two special exits:
   - **Victim reaches `0 HP` during the crush** (possible at `≤ 60 HP`, or in Sudden Death): the
     victim is released at the `CompactorBay` position first (unfrozen, exception removed), then the
     normal Total Wreck KO plays from there — a wreck is never left frozen inside the truck.
   - **Crusher falls off the arena while holding a victim:** the victim is released and respawned at
     the nearest spawn with `1.0 s` invulnerability and **no** fall damage; the Crusher takes the
     normal fall-off penalty.
6. **2P:** see specs/networking.md §3.5 (on the Guest the victim is always rendered attached to the
   locally shown Crusher's `CompactorBay`, whichever car the Guest drives).

## 6. Weapons & Arena Pickups

### 6.1 Standard Weapons (from `?` Crates)

| Weapon | ID | Ammo | Cooldown | Behavior | Damage |
|---|---|---|---|---|---|
| **Sky Mortar** | `wpn:sky_mortar` | 3 shells | `1.10 s` | Upright tube on the trunk. Shell rises to a `28 m` apex with a whistle, then falls on the opponent's **predicted** position (lead from current velocity) plus uniform random scatter in a `0–3.5 m` disc. A pulsing ground ring appears `0.55 s` before impact so a Boost or hard turn can dodge. Design target: ~70% hit rate vs. a non-dodging target (verified by a headless statistical test, not a hard-coded probability) | `30` + upward blast |
| **Homing Missile** | `wpn:homing_missile` | 3 missiles | `0.80 s` | Seeker locks in a `±45°` forward cone, turns at `homing_turn_rate_deg`, thick smoke trail, triggers `INCOMING!` on target. A Boost plus sharp turn can outrun it | `24` + knockback |
| **Rocket Salvo** | `wpn:rocket_salvo` | 2 salvos × 3 rockets | `0.95 s` | Fast 3-rocket pack, slight spread, gentle micro-homing (`±18°`) | `12 × 3` (`36` max) |
| **Auto-Cannon** | `wpn:autocannon` | 40 rounds | `0.12 s` | Rotary gatling on the left fender (barrels spin while firing), **hitscan** (ray per shot, `±15°` aim-assist, `45 m` range) with cosmetic tracers, shreds barrels | `3` / hit |
| **Machine Gun** *(built-in default)* | `wpn:machine_gun` | `∞` (infinite) | `0.13 s` | Permanently mounted on every car (`RightMount`), **hitscan straight ahead** (no aim-assist) with fast flying bullet tracers & muzzle flash — never dropped by `?` crates | `2` / hit |
| **Proximity Mine** | `wpn:mine` | 3 mines | `0.60 s` | Drops behind the car; `0.6 s` arm delay, `3.8 m` trigger radius, `25 s` lifetime, max 3 active per player (oldest removed) | `30` + skyward launch |

**Balance target:** a light car (`90 HP`) should survive one fully landed Standard Weapon pickup
(max potential `≤ 120 dmg` incl. misses, realistic landed `40–90`). A typical round lasts
`45–90 s`. A headless balance test asserts each pickup's max potential damage stays in range.

**Implementation rules:** projectiles (mortar shells, missiles, rockets, plasma bolts, mines) are
pooled swept queries (ray/shape cast from previous to current position each tick), never
`RigidBody3D`s; each projectile type has a stable `u8` id assigned by `WeaponRegistry`
(networking §4.2). All damage goes through `Authority` (ADR 0015).

### 6.2 Pickups & Contested Objectives

| Pickup | Visual | Respawn (sim) | Effect |
|---|---|---|---|
| **`?` Weapon Crate** | Spinning wooden planked crate with white stencilled `?` and `WEAPONS` | `8 s` | Random Standard Weapon (uniform, seeded by the match seed on the Host) |
| **Golden Special Crate** | Army-green crate with gold star, `SPECIAL` stencil and gold corners + light beam at the arena hotspot | first spawn `20 s` into the round, then `18 s` after pickup | Sets Special charges to the vehicle's maximum |
| **Repair Kit** | Army-green crate with white cross and `REPAIR` stencil | `14 s` | `+40 HP` (capped at max HP) |
| **Boost Pad** | Glowing ground chevrons | always active, `3 s` per-car cooldown | full Boost meter + speed kick |

**Pickup rules:**
- `?` Crate gives the **same** weapon you hold → ammo refilled to max. A **different** weapon →
  replaces the current one (old pod removed, new pod attached).
- Golden Crate with charges left → refilled to max (never above).
- Repair Kit at full HP is **not** consumed (stays on the pad).
- Pickups are collected on overlap by the first car (Host decides ties in 2P). Pickup `Area3D`s
  live on the `pickups` layer and only the authority resolves them (ADR 0015).

## 7. Interactive 3D Arenas (MVP: 4 Maps)

### 7.1 Common Arena Contract (every arena)
- Playable area `110–140 m` across, bounded by walls or (Rooftop only) a fall-off edge.
- 2 opposing spawn points; 4–6 `?` crate pads; 1 Golden Crate hotspot; 2 Repair pads; 2–4 Boost Pads.
- **≤ 48 interactive props** (barrels + breakable guardrail segments) — fits the `u64` props bitmask.
- A **bot waypoint graph** (≥ 16 nodes, with jump/ramp links) in the arena's layout data.
- Built from small reusable prefab `.tscn` files (`barrel.tscn`, `ramp.tscn`, `crate_pad.tscn`,
  `pillar.tscn` in `game/arenas/prefabs/`) placed by a per-arena **layout file**
  (`game/arenas/<id>/layout.json` read by a shared `arena_builder.gd`); the arena's own `.tscn`
  holds only environment, lighting, and terrain primitives. Terrain features (mesas, pits, helipad)
  use kit meshes or script-generated meshes (ADR 0016: `tools/assets/`, scripted Blender allowed)
  over primitive collision shapes, with the shared `world_surface` shader — no hand-edited
  vertex data, no inline collision hulls.
- Explosive barrels: `25 dmg` AoE within `6.5 m` (linear falloff), chain-detonate neighbours within
  the radius after a `0.15 s` delay. Barrels and guardrails are **static** (`props` layer hit
  volumes) until destroyed — they are never pushed or launched, so Host and Guest always agree on
  their positions; destruction spawns cosmetic debris only. `prop_id`s are `0..47`, unique per arena.
  **A barrel detonates the moment any car touches it** (authority-side `Area3D`; cars do not
  physically collide with barrels, so driving into one never feels like hitting a wall).
  Guardrails are solid below `weapons.guardrail_break_speed_mps` and break just before contact
  above it (ADR 0002 item 4).

- **Optional terrain features (ADR 0017):** *shallow water* (`water_pool.tscn` / `WaterZone`):
  while wading, top speed `× driving.water_speed_mult` (`0.55`), grip `× driving.water_grip_mult`
  (`0.75`), plus horizontal drag `driving.water_drag` (`0.9 /s`); spray instead of dust.
  *Drive-through buildings* (`barn.tscn`): solid walls/roof, open 6 m doors at both ends. Used by
  Prairie Farm only (not Desert Canyon).

### 7.2 The Battle Arenas
1. **Desert Canyon (`arena:desert_canyon`)** — red-rock mesas, two opposing jump ramps over a
   central plateau (Golden Crate), 4 sandstone pillars, barrel clusters.
2. **Scrapyard Ring (`arena:scrapyard_ring`)** — shipping containers, sunken central pit with 4
   entry ramps (Golden Crate ringed by barrels), raised perimeter ring with 4 Boost Pads.
3. **Rooftop Helipad (`arena:rooftop_helipad`)** — dusk skyscraper roof, raised central `H` pad
   (Golden Crate), corner ramps, HVAC blocks, barrels, and **breakable perimeter guardrails**.
   Falling off: `-35 HP`, respawn at the nearest rooftop spawn with `1.0 s` invulnerability
   (falling off at `≤ 35 HP` is a KO).
4. **Prairie Farm (`arena:prairie_farm`, ADR 0017)** — 1970s Midwest farm at late afternoon: two
   red drive-through barns, three shallow ponds that slow cars, silos and a windmill as cover,
   round hay bales, ranch-fence perimeter, Golden Crate inside the central barn.

5. **Frost Pass (`arena:frost_pass`, T-057)** — sunny winter mountain pass: a railway crosses the
   arena from tunnel to tunnel over a **frozen lake** (Golden Crate on the track), two bridges span
   the track (crates on top), chalets, a station and snowy pines as cover, ploughed snow banks as
   the perimeter. Snow drives like normal ground; on the ice (`IceZone`) grip is
   `× driving.ice_grip_mult` (`0.16`) and engine / brake force `× driving.ice_traction_mult`
   (`0.5`). **The train (T-058):** every `train.interval_s` (`35 s`) a steam engine with eight wagons
   crosses at `train.speed_mps` (`22 m/s`), alternating direction, and closes any one spot for 4 s.
   Lamps, bells and a red line along the rails warn `train.warning_s` (`4 s`) ahead. In front of the
   plough: `-50 %` of max HP once per pass and a throw sideways; the wagons are a solid wall. Bridges
   stay open.

6. **Paradise Island (`arena:paradise_island`, T-060)** — uninhabited tropical island at noon: a 5 m
   lookout hill (Golden Crate, ramps east and west, a waterfall and pool on the other sides), palm
   groves, two stone arches, two mounds with crates, a wrecked sailing ship. All around lies a
   turquoise lagoon that slows cars like shallow water (`driving.water_*`); the reef at `85 m` from
   the centre closes the arena. Sea stacks and far islands beyond.

## 8. Match Rules

- **1v1 Best of 3 rounds**, `120 s` per round (sim time). One life per round (no respawn except
  Rooftop fall-off).
- **Timeout:** higher HP **percentage** wins. Exact tie → **Sudden Death**: `30 s`, all damage `×2`.
  Still tied → drawn round (no pip). A match is capped at 5 rounds; if still undecided, total damage
  dealt across the match decides.
- **Pause:** Solo pauses the simulation (`get_tree().paused`, slow-mo reset to `1.0`). In 2P the
  Pause menu is an overlay only (simulation keeps running; `TUNE` shows `sim` categories read-only);
  backgrounding the app is handled as a disconnect (specs/networking.md §6).

### 8.1 Together vs. Bots (2P co-op, T-059)

- Both players fight as **one team against two bots**. The Host picks `DUEL` or `TOGETHER VS BOTS`
  and the bots' difficulty on Arena Select. Bots drive two different roster cars, not the players' own.
- **Spawns:** partners side by side on the Host's arena spawn, bots on the Guest's.
- **No friendly fire:** weapons, Specials, blasts and rams never hurt a partner; bots do not hurt
  each other either. Barrels, falls and other hazards hurt everyone.
- **Round:** won by wrecking both bots, lost when both players are wrecked. A wrecked player is out
  until the next round (no repair) and after `2.5 s` watches the partner's car. Timeout compares the
  summed HP percentage of the teams; Best of 3, Sudden Death and the 5-round cap work as above.
- **Aim** goes to the enemy that is near and in front; each bot prefers its own opposite number, so
  they do not both hunt one player for free.
- **HUD:** partner's HP bar under the own one, all bots' HP in the red bar on the right, a name and
  HP tag over every other car, edge arrows to the nearest bot (red) and the partner (green).

## 9. Solo AI Bot

The bot drives through the same `PlayerInput` interface as a human (steer, throttle lever, fire
flags) — no cheating physics. It navigates the arena's waypoint graph and switches between
`SEEK_PICKUP`, `CHASE`, `ATTACK`, `EVADE` (incoming warning) and `RECOVER` (stuck > 2 s → reverse).

| Difficulty | Reaction delay | Aim noise | Uses Special | Uses Boost / dodges | Top speed |
|---|---|---|---|---|---|
| Easy | `0.6 s` | `±12°` | random, often wasted | rarely / never | `85%` |
| Normal | `0.35 s` | `±6°` | when in range | sometimes / 50% | `95%` |
| Hard | `0.15 s` | `±2°` | optimal range & LOS | smartly / 85% | `100%` |

## 10. Camera, HUD, Audio, Platform & Debug Overlay

- **Camera (`SpringArm3D` / custom raycast rig):** `~18°` downward pitch, Boost FOV pullback,
  trauma-based shake, slow-mo framing on big impacts & KOs. Camera rig disables physics
  interpolation (`PHYSICS_INTERPOLATION_MODE_OFF`) and updates its follow/collision raycast in
  `_process` using unscaled delta so KO slow-mo framing and camera moves keep real-time speed at
  60/120 Hz while the simulation itself is slowed.
- **Situational Awareness (No Minimap):** off-screen enemy edge arrow (with distance) + flashing
  `INCOMING!` / `RAKIETA!` warning when a Homing Missile, Swarm Storm, or Sky Mortar targets you.
- **Combat feedback (T-067):** marker where the own shot landed + metal tick; red arc toward whoever hit you;
  blasts shake the camera by distance (switch in Settings); shots and blasts fade with distance and pan.
- **HUD Layout:** top: HP bars mirrored left / right of the timer (fighting-game style, each drains
  toward its outer edge) + round pips + Pause; bottom-left **Golden Special Button** + Standard
  Weapon card; bottom-right throttle slider whose knob is the Boost meter; thin tilt gauge
  bottom-centre (ADR 0018). Laid out inside
  `DisplayServer.get_display_safe_area()` and composed of sub-scenes (sub-scenes target `.tscn` ≤ 250
  lines; root composition scenes may use the ADR 0008 allowlisted exception).
- **Haptics (`HapticsDirector`, `game/sim/haptics_director.gd`):** layered Android `VibrationEffect`
  waveforms via the plugin's `vibrateWaveform` (fallback `Input.vibrate_handheld`): knob grab tick, hard launch / hard brake rumble,
  2-stage Boost kick, staccato gunfire recoil, hard landing / ram thud, `INCOMING!` heartbeat,
  4-wave Compactor crunch, decaying slow-mo explosion rumble. Priority-guarded (a stronger effect
  interrupts a weaker one), scaled by `haptics.*` in `TuningConfig`, master toggle in Settings.
- **Platform behavior:** screen kept awake during matches; immersive mode on;
  `application/config/quit_on_go_back = false` — the Android back gesture opens Pause in a
  match/sandbox and goes one screen back in menus (it never kills a match); `appCategory = game`
  via the export preset (Android 16 large-screen orientation exemption); physics interpolation on
  for 90/120 Hz screens; quality
  preset `High` / `Low` with automatic downgrade to `Low` when FPS `< 50` for `5 s`
  (halves particle counts, disables shadows).
- **Debug Overlay & `COPY FOR AI` (`FlightRecorder`):** toggle in Settings, `F3`, or 3-finger tap
  (the gesture is enabled only while "Debug gestures" is on in Settings — default on for builds
  `< v1.0.0`). Shows Screen/Arena ID, FPS, net role & RTT, gyro/throttle state, coordinates, the
  event ring buffer, and a 1-tap `COPY FOR AI` button ([docs/debug-protocol.md](../docs/debug-protocol.md)).
