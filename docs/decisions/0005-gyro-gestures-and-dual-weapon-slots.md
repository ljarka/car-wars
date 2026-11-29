# 0005 — Landscape Tilt Steering, Swipe State Machine & Dual Weapon Slots

- Status: Accepted — **steering source and touch layout superseded by ADR 0011**
- Date: 2026-11-29

## Context

Controls must keep the 3D arena free of virtual twin-stick clutter while supporting both Standard
Weapons and each vehicle's signature **Special**, and make aiming enjoyable while tilting the phone.

## Decision

1. **Steering:** landscape tilt, auto-zeroed at every `3-2-1` countdown, `±4°` deadzone,
   `25° / 35° / 45°` full-lock presets, both landscape orientations. *Sensor source and touch zones:
   see ADR 0011 (gravity-based by default; `TYPE_GAME_ROTATION_VECTOR` only as an optional upgrade).*
2. **Throttle & Boost:** vertical swipes drive `REVERSE ↔ STOP ↔ DRIVE`; **Double Swipe Up**
   triggers Boost (meter `≥ 40`).
3. **Dual Weapon Slots:**
   - **Slot 1 (Standard Weapon from `?` crates):** tap/hold in the right touch zone.
   - **Slot 2 (Vehicle Special from Golden Crates):** dedicated Golden Special HUD button.
4. **Aim-Assist:** `±15°` cone for ballistic/plasma weapons (`≤ 45 m`, clear LOS), `±45°` lock-on
   cone for homing weapons.
5. **Situational awareness (no minimap):** `SpringArm3D` chase cam (`~18°` pitch), off-screen enemy
   edge arrow, `"INCOMING!"` warning.
6. **Desktop / emulator fallback:** keyboard (`A/D`, `W/S`, `Shift`, `Space`, `E`) and on-screen
   steer pads (Tilt OFF mode).

## Consequences

- Holding both a Standard Weapon and a Special creates tactical choices around the Golden Crate
  without gesture ambiguity.
- Every pure input rule (swipe thresholds, double-swipe window, deadzone, curve, aim-assist cone) is
  unit-tested headlessly.

## How to verify it still holds

- `game/tests/unit/` covers `GestureRecognizer`, `GyroProcessor`, `TouchZoneRouter`, and `AimAssist`.
