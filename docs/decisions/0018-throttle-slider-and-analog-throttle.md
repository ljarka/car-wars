# 0018 — Throttle Slider, Analog Throttle & Tilt Gauge

- Status: Accepted (owner request, 2026-11-30); supersedes the swipe throttle of ADR 0005/0011
- Date: 2026-11-30

## Context

After the first playtests the owner found speed control the main problem: Swipe Up / Swipe Down
(`REVERSE ↔ STOP ↔ DRIVE`) gives no fine control and no feeling of what the car is doing. The
owner asked for a slider with a knob instead, haptics on grab / hard launch / hard brake, a
double tap at the top for Boost, a non-interactive tilt gauge, and a stick when tilt is off.

## Decision

1. **`PlayerInput.throttle` is an analog lever `-1..+1`** (was `throttle_state` `-1/0/1`).
   `> 0` drives toward that share of top speed (× boost), `0` brakes and holds, `< 0` brakes
   (scaled) while `forward_speed > driving.brake_to_reverse_speed_mps`, then reverses toward that
   share of `reverse_speed`. **The chassis** (`DriveModel`) decides brake vs reverse from its own
   speed, so Host, Guest prediction and bots agree. Wire: `i8 throttle_pct` (`-100..100`), same
   packet size (specs/networking.md §4.2).
2. **Tilt ON: vertical throttle slider** bottom-left (`ThrottleSlider`, `controls.throttle_*`). The
   knob stays where released (lever; `controls.throttle_spring_return` option). Grab = knob grows
   + `knob_grab` tick; bottom / centre / top = light `detent_tick`; double tap on the knob at the
   top = Boost request (counter). Thin translucent track (owner: subtle). `hard_launch` /
   `hard_brake` rumble follows the car's real acceleration (`AccelFeel`, `haptics.*`), gated by
   the lever direction so crashes don't rumble. The gear pill (`R / STOP / DRIVE / BOOST`) is gone.
6. **The knob is the Boost meter:** it fills with gold up to one boost and pulses when ready; the
   separate Boost bar is gone. The meter holds exactly one boost (`driving.boost_meter_max =
   boost_cost = 40`, start and pad `40`) so a boost visibly empties the knob (owner, 2026-11-30).
7. **Sides swapped (owner):** driving controls (slider / stick) bottom-right, fire on the left half
   with the Special button bottom-left (`TouchZones.Zone.DRIVE` / `FIRE`); supersedes the
   left = throttle / right = fire split of ADR 0011. **Generalized:** the driving controls sit
   opposite the front camera (`TouchZones.drive_side_for`: cutout side, else rotation), so the
   layout mirrors when the phone is held the other way round.
8. **Screen side is a player choice:** `controls.screen_orientation` (`0` auto, `1` camera left,
   `2` camera right; local, saved) via the Pause `Screen:` button or `TUNE`; `OrientationLock`
   applies it (fixed choices override the per-round auto lock).
3. **Tilt OFF: stick** bottom-left (`VirtualStick`, `controls.stick_*`): x steers, y = lever,
   springs back; grab-release-grab = Boost. Replaces the `◀ ▶` steer pads.
4. **Tilt gauge**: thin horizontal line with a needle at `steer`, drawn above the bottom-centre
   HUD; deliberately looks like a read-out (no knob, no touch area).
5. Swipe gestures (`GestureRecognizer`, `ThrottleStateMachine`, `controls.swipe_*`) are removed;
   the rest of the left half is inert.

## Consequences

- Bots (T-018) output a lever value; `DummyDriver` uses `1.0` / `0.0`.
- Saved TUNE overrides for removed keys are dropped on load (TuningConfig sanitizes).

## How to verify it still holds

- `tests/unit/test_throttle.gd` (slider grab/jump/lever/deadzone, hard launch/brake, double tap,
  stick), `tests/unit/test_input_controls.gd` (zones), `tests/sim/test_tilt_steering.gd` (touch
  slider + stick through the controller), `tests/sim/test_analog_throttle.gd` (half lever ≈ half
  top speed, brake then reverse, centre holds), `tests/unit/test_net_codec.gd`.
- Look: `./scripts/capture-scene.sh res://arenas/sandbox/sandbox.tscn sandbox.png`.
