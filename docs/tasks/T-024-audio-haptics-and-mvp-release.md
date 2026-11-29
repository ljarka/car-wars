# T-024 — Audio Director, RPM Engine Hum, Final Haptics Polish & `v1.0.0` MVP Release

- **Status:** queued (after T-023) — **completes `v1.0.0` Obtainium MVP Release!**
- **Read first (context budget):** [specs/mission.md](../../specs/mission.md), [docs/release-and-obtainium.md](../release-and-obtainium.md), `game/sim/haptics_director.gd`
- **Touch ONLY:** `game/sim/audio_director.gd`, `game/sim/haptics_director.gd`, `docs/playbooks/verify-2p-wireless.md`, `docs/screenshots/`

## Goal
Dynamic engine audio, weapon/Compactor/slow-mo SFX, audio & haptics on Guest from `combat_event`s,
refreshed screenshots, and the 2-phone `v1.0.0` sign-off.

## Requirements
1. `audio_director.gd`: speed-modulated engine RPM loop + Boost layer; SFX for all weapons, Sky
   Mortar whistle, Compactor crunch, Bass Quake, explosions (pitch-shifted during slow-mo), crates,
   `INCOMING!` beep; music bus; volume toggles from profile.
2. Guest plays full haptics & 3D SFX from received `combat_event`s (crushed in Compactor, hits,
   `INCOMING!` heartbeat, KO rumble).
3. On-device performance check: quality auto-downgrade (game-design §10) works on the owner's phones.
4. Refresh screenshots; write `docs/playbooks/verify-2p-wireless.md` (2-phone checklist).

## Done when
- `./scripts/verify.sh` exits `0`; all MVP success criteria in [specs/mission.md](../../specs/mission.md)
  verified on two phones (owner step); tag **`v1.0.0`**.
