# 0011 — Touch Zones (Left = Throttle Gestures, Right = Fire) & Gravity-First Tilt Steering

- Status: Accepted (amends 0005)
- Date: 2026-11-29

## Context

ADR 0005 allowed throttle swipes "anywhere on the touch background" while a tap/hold on the right
half fires the Standard Weapon — every swipe that starts on the right half would also fire. It also
made the Kotlin plugin's `TYPE_GAME_ROTATION_VECTOR` the primary steering source, coupling the very
first playable build (T-005) to Android plugin work and making desktop/emulator steering a
different code path. Godot's `Input.get_gravity()` is already backed by Android's fused gravity
sensor and is sufficient for a roll angle.

## Decision

1. **Touch zones with per-touch ownership:** top strip = buttons only; **left half = throttle
   gestures** (Swipe Up / Double Swipe Up / Swipe Down); **right half = fire** (tap/hold); golden
   Special button bottom-right. A touch belongs to the zone where it started until released.
   Split position tunable (`controls.touch_split_x`).
2. **Tilt source:** `Input.get_gravity()` → landscape roll angle, low-pass filtered, optionally
   blended with `Input.get_gyroscope()`. `TYPE_GAME_ROTATION_VECTOR` via the plugin is added only
   if a later ADR, based on phone playtests, shows the gravity path is insufficient.
3. **Tilt OFF mode** on every platform: two on-screen steer pads in the left zone (accessibility,
   emulator, players who dislike tilt).
4. `DRIVE` is automatic full throttle; the player only changes state.

## Consequences

- No gesture ambiguity; two thumbs can act simultaneously.
- T-005 has no dependency on Android plugin code for steering; one steering path for all platforms.
- Gesture timing windows use real time (ADR 0012) so slow-mo never changes their feel.

## How to verify it still holds

- `test_input_controls.gd` covers zone ownership with two simultaneous touches, swipe thresholds,
  and the gyro curve / orientation sign.
