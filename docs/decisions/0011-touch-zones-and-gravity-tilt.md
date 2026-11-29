# 0011 — Touch Zones (Left = Throttle Gestures, Right = Fire) & Gravity-First Tilt Steering

- Status: Accepted (amends 0005; revised 2026-11-29: orientation lock, sensor alignment, safe area)
- Date: 2026-11-29

## Context

ADR 0005 allowed throttle swipes "anywhere on the touch background" while a tap/hold on the right
half fires the Standard Weapon — every swipe that starts on the right half would also fire. It also
made the Kotlin plugin's `TYPE_GAME_ROTATION_VECTOR` the primary steering source, coupling the very
first playable build (T-005) to Android plugin work and making desktop/emulator steering a
different code path. Godot's `Input.get_gravity()` is already backed by Android's fused gravity
sensor and is sufficient for a roll angle.

Two platform details are easy to get wrong: (a) whether the engine already rotates sensor vectors
into the current screen orientation (flipping the sign again would invert steering), and (b) a
`sensor_landscape` flip mid-round invalidates the neutral calibration.

## Decision

1. **Touch zones with per-touch ownership:** top strip = buttons only; **left half = throttle
   gestures** (Swipe Up / Double Swipe Up / Swipe Down); **right half = fire** (tap/hold); golden
   Special button bottom-right. A touch belongs to the zone where it started until released.
   Split position tunable (`controls.touch_split_x`). Implemented by a pure `TouchZones` class in
   `game/core/`. Zones and HUD are laid out inside `DisplayServer.get_display_safe_area()`
   (edge-to-edge displays, camera cutouts).
2. **Tilt source:** `Input.get_gravity()` → landscape roll angle, low-pass filtered
   (`controls.gyro_smoothing_hz`), optionally blended with `Input.get_gyroscope()`
   (`controls.gyro_blend`). `TYPE_GAME_ROTATION_VECTOR` via the plugin is added only if a later ADR,
   based on phone playtests, shows the gravity path is insufficient.
   - T-001 enables the Android sensors explicitly in `project.godot` if the pinned Godot version
     exposes `input_devices/sensors/enable_*` settings.
   - Screen alignment: Godot's Android input code rotates sensor vectors by the display rotation
     (`GodotInputHandler.onSensorChanged`, checked in 4.5), so `sensor_screen_aligned = true`.
     T-005 re-checks this in the **pinned** engine source and commits the value; `GyroProcessor`
     still takes the flag (both cases unit-tested). The `DBG` overlay shows raw gravity + rotation
     as the owner's sanity check (not a gate); `controls.tilt_invert` (local) is the escape hatch.
3. **Orientation lock during rounds:** at countdown start the game locks the screen to the current
   landscape orientation (`DisplayServer.screen_set_orientation`) and restores `sensor_landscape`
   in menus, so neutral calibration cannot be invalidated by a mid-round flip.
   `DisplayServer.screen_get_orientation()` returns only the *requested* orientation
   (`sensor_landscape`), and screen-aligned gravity cannot reveal the physical side either, so the
   current side comes from the plugin: `AndroidBridge.get_display_rotation()`
   (`Display.getRotation()`, in the T-002 stub; desktop returns `0`).
4. **Tilt OFF mode** on every platform: two on-screen steer pads in the left zone (accessibility,
   emulator, players who dislike tilt).
5. `DRIVE` is automatic full throttle; the player only changes state.

## Consequences

- No gesture ambiguity; two thumbs can act simultaneously.
- Steering itself needs no plugin code (one steering path for all platforms); only the orientation
  lock uses the one-line `getDisplayRotation()` from the T-002 stub.
- Gesture timing windows use real time (ADR 0012) so slow-mo never changes their feel.

## How to verify it still holds

- `tests/unit/test_input_controls.gd` covers zone ownership with two simultaneous touches, safe-area
  offsets, swipe thresholds, the gyro curve, both orientations × both `sensor_screen_aligned`
  values, and `tilt_invert`.
