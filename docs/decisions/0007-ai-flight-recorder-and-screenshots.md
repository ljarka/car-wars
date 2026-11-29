# 0007 — In-Game AI Flight Recorder (`Copy for AI`) & Automated `README.md` Screenshots

- Status: Accepted (amended by 0013)
- Date: 2026-11-29

## Context

Two practical workflows made *Picfort* and *compose-cast* especially productive with AI agents:
1. **Debug reference IDs & diagnostic dumps:** When testing on a real phone, describing a 3D physics,
   gyro, or multiplayer glitch in words is slow and imprecise. Giving the owner a 1-tap way to copy
   exact coordinates, velocities, input state, canonical IDs (`veh:*`, `wpn:*`, `arena:*`), and the
   last 20–150 events turns vague bug reports into deterministic fixes.
2. **Code-generated `README.md` screenshots:** Keeping real screenshots of the app in `README.md`
   (regenerated from code whenever visuals change and inspected by the agent) catches visual
   regressions immediately and shows the project's live state on GitHub.

## Decision

1. **Built-in `FlightRecorder` & `DBG` Overlay ([docs/debug-protocol.md](../debug-protocol.md)):**
   - Maintain a lightweight 150-event circular buffer (`game/core/flight_recorder.gd`) recording
     `[INP]`, `[PHY]`, `[WPN]`, `[VFX]`, `[NET]`, and `[ERR]` events alongside canonical IDs.
   - Provide a toggleable `DBG` overlay (`F3` / 3-finger tap / Settings) and a **`COPY FOR AI`**
     button (also on the Pause menu) that copies a structured Markdown diagnostic report to the
     clipboard and writes `report_<ts>.md` + `report_<ts>.png` to `user://bug_reports/`.
   - Provide `./scripts/pull-bug-report.sh` to pull the latest report + screenshot over `adb`.
2. **Automated `README.md` Screenshots (`./scripts/capture-screenshots.sh`):**
   - Maintain a deterministic Godot scene/script (`game/tests/capture_readme_screenshots.gd`) that
     renders key screens & 3D action shots (Title/Lobby, Vehicle Garage with *Crusher*, *Desert Canyon*
     Sky Mortar & Rocket Salvo, *Rooftop Helipad* Slow-Mo Garbage Truck Compactor & Explosion,
     Battle HUD) to `docs/screenshots/*.png` embedded in `README.md`.
   - Every visual task re-runs `./scripts/capture-screenshots.sh` and inspects the PNGs before committing.

## Consequences

- Reporting any bug from a physical phone to Antigravity or Claude Code takes one tap + paste.
- `README.md` always displays real, current screenshots of the 3D game just like *Picfort*.

## How to verify it still holds

- Headless test verifies `FlightRecorder` formats valid Markdown with canonical IDs and ring-buffer bounds.
- `./scripts/capture-screenshots.sh` generates non-empty PNGs referenced in `README.md`.
