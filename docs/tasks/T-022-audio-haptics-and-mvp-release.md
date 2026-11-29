# T-022 — Audio Director, RPM Engine Hum, Final Haptics Polish & `v1.0.0` MVP Release

- **Status:** queued (after T-021) — **completes `v1.0.0` Obtainium MVP Release!**
- **Read first (context budget):** [specs/mission.md](../../specs/mission.md), [docs/release-and-obtainium.md](../release-and-obtainium.md), `game/sim/haptics_director.gd`
- **Touch ONLY:** `game/sim/audio_director.gd`, `game/sim/haptics_director.gd`, `docs/playbooks/verify-2p-wireless.md`, `docs/screenshots/`

## Goal
Add dynamic RPM engine audio, weapon/Compactor/Slow-Mo SFX, synchronize audio & haptics across 2P
`combat_event`s, refresh `README.md` screenshots, and complete the 2-phone **Obtainium** `v1.0.0` sign-off.

## Requirements
1. `audio_director.gd`: speed-modulated engine RPM loop + Boost layer; SFX for Auto-Cannon, rockets, **Sky Mortar** whistle, **Hydraulic Compactor** crunch, **Bass Quake**, explosions (auto pitch-shifted during *Burnout* Slow-Mo!), crates, `"INCOMING!"` beep, and arcade music bus.
2. Ensure Guest phone in 2P Wireless plays full localized `HapticsDirector` waveforms & 3D SFX on received `combat_event`s (being crushed in Compactor, taking hits, `"INCOMING!"` radar heartbeat, KO Slow-Mo rumble).
3. Refresh `./scripts/capture-screenshots.sh` and write `docs/playbooks/verify-2p-wireless.md`.

## Done when
- `./scripts/verify.sh` exits `0`; all MVP success criteria in [specs/mission.md](../../specs/mission.md) verified; ready to push tag **`v1.0.0`** to GitHub Releases / Obtainium!
