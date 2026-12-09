# T-029 — Garage: rotate the car by touch + landing sound in sync on the phone

- **Status:** in progress (Claude Code, 2026-12-09)
- **Read first (context budget):** `game/ui/AGENTS.md` (Garage), `game/ui/garage_drop_anim.gd`, `game/config/AGENTS.md`
- **Touch ONLY:** `game/ui/garage_screen.*`, `game/ui/garage_drop_anim.gd`, a new `game/ui/garage_turntable_drag.gd` (+ shared files: tuning JSONs, `game/tests/`, docs)

## Goal
Owner requests: (1) the turntable spins on its own; dragging a finger (or mouse) over the 3D view
turns the car to look at it, and when the finger lifts it keeps spinning by itself again.
(2) On the phone the Garage landing ("drop") sound comes late.

## Requirements
1. Drag over the 3D viewport rotates the turntable (yaw follows the finger, with a short fling);
   no auto-spin while touched; auto-spin resumes smoothly after release. Taps on the carousel and
   buttons are unaffected. Tuning (local): `garage.drag_deg_per_px`, `garage.resume_delay_s`.
2. Landing sound: stream preloaded when the car is spawned (no disk load at touchdown) and, on
   mobile, started `audio.garage_drop_lead_ms` before the predicted touchdown (the Android audio
   output latency); desktop uses `AudioServer.get_output_latency()`.

## Done when
- `./scripts/verify.sh` green; unit tests for drag (rotate, pause, resume) and the early sound
  trigger; checked on the Android emulator.
