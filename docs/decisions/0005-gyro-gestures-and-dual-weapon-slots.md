# 0005 — Landscape Gyro Steering, Swipe State Machine & Dual Weapon Slots

- Status: Accepted (amended by 0011)
- Date: 2026-11-29

## Context

Controls must keep the 3D arena free of virtual twin-stick clutter while supporting both Standard
Weapons and each vehicle's signature **Special** simultaneously, and making aiming enjoyable while
tilting the phone.

## Decision

1. **Steering:** Landscape tilt via `Sensor.TYPE_GAME_ROTATION_VECTOR` (from `CarWarsNearby` plugin,
   with GDScript `gravity + gyroscope` fallback), auto-zeroed at every `3-2-1` countdown, `±4°`
   deadzone, configurable `25° / 35° / 45°` full lock, supporting both landscape orientations.
2. **Throttle & Boost:** Vertical swipes drive `REVERSE ↔ STOP ↔ DRIVE`, and **Double Swipe Up**
   triggers Boost (`≥ 40%` meter).
3. **Dual Weapon Slots:**
   - **Slot 1 (Standard Weapon from `?` crates):** fired by **tapping/holding the right half of the screen**.
   - **Slot 2 (Vehicle Special from Golden Crates):** fired via a **dedicated Golden Special HUD button**
     in the bottom-right corner without overwriting Slot 1.
4. **Gyro-Friendly Aim-Assist:** `±15°` cone for ballistic/plasma weapons (`≤ 45 m`, clear LOS) and
   `±45°` lock-on cone for homing weapons.
5. **Situational Awareness (No Minimap):** `SpringArm3D` chase cam (`~18°` pitch) + off-screen enemy
   edge arrow + `"INCOMING!"` homing missile warning.
6. **Desktop / Emulator Fallback:** Keyboard (`WASD / Shift / Space / E`) and optional virtual steer
   pads in Settings.

## Consequences

- Holding both a Standard Weapon and a Special creates richer tactical choices around the Golden
  Special Crate without adding gesture ambiguity.
- Every pure input rule (swipe thresholds, double-swipe window, deadzone, aim-assist cone) is
  unit-tested headlessly in `game/tests/`.

## How to verify it still holds

- Headless unit tests verify `GestureStateMachine`, `GyroProcessor`, and `AimAssist` edge cases.
