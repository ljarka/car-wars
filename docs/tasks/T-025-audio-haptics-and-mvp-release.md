# T-025 — Audio Director, RPM Engine Hum, Final Haptics Polish & `v1.0.0` MVP Release

- **Status:** queued (after T-024) — **completes `v1.0.0` Obtainium MVP Release!**
- **Read first (context budget):** [specs/mission.md](../../specs/mission.md), [docs/release-and-obtainium.md](../release-and-obtainium.md), [specs/game-design.md](../../specs/game-design.md) §3 (audio & time scale), `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/audio_director.gd`, `game/sim/haptics_director.gd`, `docs/playbooks/verify-2p-wireless.md`, `docs/screenshots/`, `README.md` (screenshots only), shared files (`audio.*` keys)

## Goal
Dynamic engine audio, weapon/Compactor/slow-mo SFX, audio & haptics on Guest from received events,
refreshed screenshots, and the 2-phone `v1.0.0` sign-off.

## Requirements
1. `audio_director.gd` (reacts to `sim_event` + car state): speed-modulated engine RPM loop + Boost
   layer; SFX for all weapons, Sky Mortar whistle, Compactor crunch, Bass Quake, explosions, crates,
   `INCOMING!` beep; music bus; **pitch scaled manually by `Engine.time_scale` during slow-mo**
   (the engine does not scale audio); volumes from `audio.*` + profile toggles.
2. Guest plays full haptics & 3D SFX from received `combat_event`s (crushed in Compactor, hits,
   `INCOMING!` heartbeat, KO rumble) — no Guest-only code path.
3. On-device performance check: quality auto-downgrade (game-design §10) works on the owner's phones;
   first KO without a visible hitch (pre-warm).
4. Refresh screenshots; write `docs/playbooks/verify-2p-wireless.md` (2-phone checklist incl.
   permissions, bandwidth gate, disconnect, rematch, Obtainium upgrade keeping profile & tuning).

## Done when
- `./scripts/verify.sh` exits `0`; all MVP success criteria in [specs/mission.md](../../specs/mission.md)
  verified on two phones (owner step); tag **`v1.0.0`**.
