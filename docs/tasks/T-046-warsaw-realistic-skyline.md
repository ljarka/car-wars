# T-046 — Warsaw: more realistic city panorama

- **Status:** in progress (Claude Code, 2026-12-11)
- **Read first (context budget):** `tools/assets/skyline/generate.gd`, `tools/assets/skyline/_city.gd`, `game/assets/look/look_sky.gdshader`
- **Touch ONLY:** `tools/assets/skyline/`, `game/assets/generated/skyline/`, `game/assets/look/`, `game/tests/`, docs

## Goal
Owner: "Panorama miasta wygląda jakoś za mało realistycznie" (with a photo of the Warsaw centre
skyline). The T-038 painter draws flat single-colour silhouettes. Repaint the Warsaw panorama
with lit and shaded faces, glass that reflects the sky, window grids, a recognisable
Palace-of-Culture-like tower, a twisted white-striped tower, a tall glass tower with a mast,
layered atmospheric haze, and a leafier tree line. Higher horizontal resolution so it stays sharp
on the phone. Own work, procedural (no photo textures).

## Done when
- Before/after horizon captures; texture memory stays reasonable for the phone.
- `./scripts/verify.sh` green.
