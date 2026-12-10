# T-035 — Warsaw: moving conveyor belt that carries cars

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/sim/props/AGENTS.md`, `game/sim/props/garage_door.gd`, `tools/assets/warsaw_kit/make_layout.py`
- **Touch ONLY:** `game/sim/props/`, `game/arenas/`, `tools/assets/warsaw_kit/`, tuning json, `game/tests/`, docs

## Goal
Owner request: a moving walkway like at airports, one road lane wide, laid in the Warsaw arena,
that pushes the car along it ("urozmaiciłoby to rozgrywkę").

## Requirements
1. A belt prefab: flat strip with animated surface (visible motion) and a sim area that adds the
   belt's velocity to cars standing on it; speed is a `sim` tuning key (same on both phones).
2. Deterministic in 2P (derived per peer from car positions; loopback test).
3. Placed on a Warsaw street, a lane wide; bots and waypoints still pass.

## Done when
- `./scripts/verify.sh` green; sim test: a car on the belt is carried; loopback test; capture.
