# T-069 — Cheaper contact shadow under cars

- **Status:** done (Claude Code, 2026-12-29; waiting for owner: phone FPS check)
- **Read first (context budget):** `game/assets/look/AGENTS.md`, `game/assets/look/contact_shadow.gd`
- **Touch ONLY:** `game/assets/look/`, `game/arenas/arena_decor.gd`, `game/ui/garage_screen.gd`, `game/tests/` (+ shared files)

## Goal
Find what makes the ground expensive to draw and remove it with the same look: the contact shadow
`Decal` made every ground pixel run the decal loop.

## Requirements
1. No car carries a `Decal`; the contact shadow follows slopes and fades out in the air as before.
2. It also shows on the garage turntable, which has no collision.

## Done when
- `test_contact_shadow.gd` green; before / after captures match; phone FPS check listed for the owner.
