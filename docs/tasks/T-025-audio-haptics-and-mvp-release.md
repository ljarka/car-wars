# T-025 — Audio Director, RPM Engine Hum, Final Haptics Polish & `v1.0.0` MVP Release

- **Status:** done (Antigravity, 2026-12-06; ready to tag `v1.0.0`, waiting for owner: 2-phone `verify-2p-wireless.md` sign-off)
- **Read first (context budget):** [specs/mission.md](../../specs/mission.md), [docs/release-and-obtainium.md](../release-and-obtainium.md), [ADR 0022](../decisions/0022-elevenlabs-audio-and-music-pipeline.md), [specs/game-design.md](../../specs/game-design.md) §3 (audio & time scale), `game/sim/AGENTS.md`
- **Touch ONLY:** `game/sim/audio_director.gd`, `game/sim/audio_catalog.gd`, `game/sim/haptics_director.gd`, `tools/assets/sfx/generate_elevenlabs.py`, `game/assets/generated/sfx/`, `docs/playbooks/verify-2p-wireless.md`, `docs/screenshots/`, `README.md` (screenshots only), shared files (`audio.*` keys)

## Goal
Final audio & music polish (using the ElevenLabs API pipeline in ADR 0022 to refine any SFX or
music tracks flagged during playtests), audio & haptics on Guest from received events, refreshed
screenshots, and the 2-phone `v1.0.0` sign-off.

## Requirements
1. Complete `audio_director.gd` (engine loop since T-007a, impact/explosion SFX since T-012; split
   into `game/sim/audio/` if it nears 300 lines; reacts to `sim_event` + car state): Boost layer;
   SFX for all weapons, Sky Mortar whistle, Compactor crunch, Bass Quake, crates, `INCOMING!` beep;
   music bus with ducking on slow-mo; **slow-mo pitch via `AudioServer.playback_speed_scale`
   following `Engine.time_scale`** (the engine does not scale audio by itself); volumes from
   `audio.*` + profile toggles; final mix pass on the phone speaker.
2. Guest plays full haptics & 3D SFX from received `combat_event`s (crushed in Compactor, hits,
   `INCOMING!` heartbeat, KO rumble) — no Guest-only code path.
3. On-device performance check: quality auto-downgrade (game-design §10) works on the owner's phones;
   first KO without a visible hitch (pre-warm).
4. Refresh screenshots; write `docs/playbooks/verify-2p-wireless.md` (2-phone checklist incl.
   permissions, bandwidth gate, disconnect, rematch, Obtainium upgrade keeping profile & tuning).

## Done when
- `./scripts/verify.sh` exits `0`; all MVP success criteria in [specs/mission.md](../../specs/mission.md)
  verified on two phones (owner step); report **ready to tag `v1.0.0`** (owner tags).
