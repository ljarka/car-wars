# T-018 — Automated `README.md` Screenshots (`scripts/capture-screenshots.sh`)

- **Status:** queued (after T-017) — **completes `v0.3.0` Obtainium Playtest Milestone!**
- **Read first (context budget):** [ADR 0007](../decisions/0007-ai-flight-recorder-and-screenshots.md), `README.md`, `game/ui/garage_screen.gd`, `game/ui/tuning_panel.gd`
- **Touch ONLY:** `game/tests/capture_readme_screenshots.gd`, `scripts/capture-screenshots.sh`, `docs/screenshots/`, `README.md`

## Goal
Generate real, deterministic `1280x720` screenshots from the game's 3D scenes & UI into
`docs/screenshots/*.png` and embed them in `README.md` (modeled on *Picfort*).

## Requirements
1. `capture_readme_screenshots.gd` + `scripts/capture-screenshots.sh` rendering 6 PNGs:
   - `01-title-menu.png`, `02-garage-crusher.png` (*Crusher* garbage truck), `03-desert-sky-mortar.png`, `04-rooftop-compactor-slowmo.png`, `05-scrapyard-bass-quake.png`, `06-tuning-and-debug.png` (`TUNE` + `DBG` panel).
2. Update `README.md` screenshot `<table>` with `<img>` tags pointing to `docs/screenshots/*.png`.
3. Visually inspect every generated PNG before marking done.

## Done when
- `./scripts/capture-screenshots.sh` generates all 6 PNGs cleanly; ready to tag **`v0.3.0`** for **Obtainium**!
