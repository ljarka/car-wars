# 0019 — Look-Around Camera While Stopped

- Status: Accepted (owner request, 2026-11-30)
- Date: 2026-11-30

## Context

The owner wants to look around the environment while the car is stopped: drag/swipe to swing the
camera around the car, and a reset to the default follow position once the car starts moving
(forward or backward) again. A stopped car is the one moment a free look is safe — while driving,
the camera must stay locked behind the car.

## Decision

1. **Stopped ⇒ orbitable.** `ChaseCamera.can_orbit()` is true while the target is (nearly) at
   rest (`camera.orbit_max_speed_mps`, default 1.0 m/s; a `ChassisPhysics` also counts its own
   `forward_speed()`). `orbit(relative)` then swings the camera around the car: yaw around `UP`
   (drag right = the car turns right under the finger) and elevation (`orbit_pitch_deg`, clamped
   to `camera.orbit_pitch_min_deg` / `camera.orbit_pitch_max_deg`). Drag is in viewport px;
   `camera.orbit_deg_per_screen` (default 300°) maps a full-screen drag to that many degrees.
2. **Moving ⇒ eased reset.** Once the car moves, `_update_orbit` eases the orbit back to zero
   (`camera.orbit_return_speed`, default 3.0/s exp decay) — a smooth return, not an instant snap
   (`snap()` — Reset cars — still zeroes the orbit and jumps to the follow pose).
3. **Gestures.** `PlayerInputController` emits `look_dragged(relative)` for a drag started in the
   drive/fire area (outside the slider/stick) or a right-mouse drag. A camera-side (FIRE) touch
   that turns into a drag is a look-around gesture and does **not** fire; a tap still fires. The
   camera decides whether the orbit is allowed (`can_orbit()`), so the same signal serves both
   stopped (orbit) and moving (ignored) states.
4. **Tuning (local):** `camera.orbit_max_speed_mps`, `camera.orbit_deg_per_screen`,
   `camera.orbit_return_speed`, `camera.orbit_pitch_min_deg`, `camera.orbit_pitch_max_deg`.

## Consequences

- The camera-side FIRE zone doubles as the look-around surface: while stopped, a drag there
  orbits (and does not fire); a tap still fires. Driving stays locked to the default follow pose.
- The orbit is local presentation state (not sim, not net): Host, Guest and bots never send it;
  the Guest's camera is driven by the same rig and eases back on its own.
- `look_dragged` is a separate signal (not `gesture_recognized`) so a look gesture never plays a
  haptic tick.

## How to verify it still holds

- `tests/sim/test_orbit_camera.gd` (orbit while stopped, ignored while moving, eases back once
  moving, `snap()` zeroes the orbit), `tests/unit/test_input_controls.gd` (zones).
- Look: `./scripts/capture-scene.sh res://arenas/sandbox/sandbox.tscn sandbox.png`.
