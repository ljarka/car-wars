# T-047 — Warsaw: street lamps a car can knock down

- **Status:** in progress (Claude Code, 2026-12-11)
- **Read first (context budget):** `game/sim/props/breakable_guardrail.gd`, `game/sim/weapons/combat_rig.gd`, `tools/assets/warsaw_kit/make_layout.py`
- **Touch ONLY:** `game/sim/props/`, `game/sim/weapons/combat_rig.gd`, `game/sim/audio_catalog.gd`, `game/arenas/`, `game/config/`, `tools/assets/warsaw_kit/`, `game/tests/`, docs

## Goal
Owner: "Lampy powinny być możliwe do zniszczenia przez samochód". The 18 Warsaw lamp posts were
scenery without a collider (cars drove through them). Make them a prop kind `lamp_post`: solid
for slow cars, knocked over (topples away from the car, collider off) by a fast car or by
weapon damage; replicated like the guardrails (`prop_destroyed` + `intact_props_mask`), reset
per round.

## Done when
- Sim test: a fast car topples a lamp and keeps going; a slow car is stopped by it.
- `./scripts/verify.sh` green.
