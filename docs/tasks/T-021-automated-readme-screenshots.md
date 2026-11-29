# T-021 — Automated `README.md` Screenshots (`scripts/capture-screenshots.sh`)

- **Status:** queued (after T-020) — **completes `v0.3.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [ADR 0007](../decisions/0007-ai-flight-recorder-and-screenshots.md), [ADR 0013](../decisions/0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md), `README.md`, `game/ui/AGENTS.md`
- **Touch ONLY:** `game/tests/capture/` (`capture_readme_screenshots.tscn` + `.gd`), `scripts/capture-screenshots.sh`, `docs/screenshots/`, `README.md`

## Goal
Generate deterministic `1280x720` screenshots of real scenes into `docs/screenshots/*.png`.
Rendering needs a real GPU context: the script runs Godot **windowed** (not `--headless`, which uses a
dummy renderer) on macOS; CI capture is optional (cut-line item #2).

## Requirements
1. Built on the T-001 capture scene (`scripts/capture-scene.sh` stays the per-task tool):
   `capture_readme_screenshots.tscn` + `.gd` + `scripts/capture-screenshots.sh` (`--rendering-method
   mobile`, `--fixed-fps 60`, fixed seed, fixed camera poses, waits N frames after VFX pre-warm)
   rendering: `01-title-menu.png`, `02-garage-crusher.png`, `03-desert-sky-mortar.png`,
   `04-rooftop-compactor-slowmo.png`, `05-scrapyard-bass-quake.png`, `06-tuning-and-debug.png`.
2. The script fails if a PNG is missing, `< 20 KB`, or a single color (ADR 0007).
3. README screenshot table uses `<img>` tags for these files.
4. Visually inspect every PNG before marking done.

## Done when
- The script generates all 6 valid PNGs; report **ready to tag `v0.3.0`** (owner tags).
