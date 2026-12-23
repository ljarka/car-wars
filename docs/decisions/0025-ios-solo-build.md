# 0025 — iPhone solo build

- Status: Accepted (stage 1; device check open)
- Date: 2026-12-23

## Context

The owner wants to play solo on an iPhone. The game is a Godot project whose Android-only parts sit
behind `AndroidBridge`, which returns neutral values when the plugin is absent.

## Decision

1. Preset `iOS` (`io.carwars.game.debug`, iPhone only, arm64) exports an Xcode project;
   `scripts/export-ios.sh` builds, signs and installs it. The team id comes from
   `CARWARS_IOS_TEAM_ID` or Xcode and is never committed.
2. No iOS plugin yet: haptics use `Input.vibrate_handheld`, Face-Cam and Nearby are unavailable.
3. Tilt: Godot's iOS driver means to rotate gravity and gyro to the screen, but reads the
   orientation from `delegate.window`, which is nil in 4.8 (SwiftUI lifecycle), so they stay in the
   portrait device frame (logged on the phone). `IosRotation` derives the landscape side and
   `GyroProcessor` rotates them. If an engine upgrade fixes this, tilt would be rotated twice:
   recheck `gravity_raw` in `DBG` (upright landscape must read about `(±9.8, 0, 0)`).
4. Orientation: `SCREEN_LANDSCAPE` is camera-right on iPhone, so fixed choices and
   the side locked for a round are swapped.
5. Render scale starts at 0.8 (`scaling_3d/scale.ios`), to be tuned on the phone.

## Consequences

- A free Apple account allows 3 development apps per phone and builds expire after 7 days.
- The simulator cannot run the official 4.8 template: its Godot library is x86_64 only and its
  AccessKit library arm64 only. Test on a phone.
- 2P on iOS is out of scope here: LAN discovery uses UDP broadcast, which needs Apple's multicast
  entitlement (or Bonjour).
- `verify.sh` and CI do not build iOS.

## How to verify it still holds

`./scripts/export-ios.sh`; `test_orientation_lock_mapping` in `test_input_controls.gd`.
