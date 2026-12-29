# T-066 — Compressed model textures

- **Status:** done (Claude Code, 2026-12-27; waiting for owner: phone FPS check)
- **Read first (context budget):** `game/assets/AGENTS.md`, `game/tests/unit/test_texture_compression.gd`
- **Touch ONLY:** `.import` files of model textures in `game/assets/`, `game/tests/unit/` (+ shared files)

## Goal
Found while trying tools that improve the game: many model textures reach the phone uncompressed.
Compress them for less GPU memory and bandwidth, with the same look.

## Requirements
1. Every texture extracted from a `.glb` with mipmaps uses `compress/mode=2`.
2. A unit test fails for a new model texture that is not compressed.

## Done when
- `./scripts/verify.sh --quick` green; before / after captures match; phone FPS check listed for the owner.
