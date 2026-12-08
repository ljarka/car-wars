# Car Wars — Status

Updated: 2026-12-08 · Keep this file **short (< 120 lines)**: current state only. Finished-task
hand-off notes go to [CHANGELOG.md](CHANGELOG.md) (newest first).

## Current Phase

**Post-MVP polish (`v1.3.0` released 2026-12-06).** All planned tasks `T-001`–`T-026b`, Etap A+B
arena upgrades, weathered roads, animated boot splash, and `BotTactics` AI + 4-arena nav audit
are shipped. Latest release tag: **`v1.3.3`** (2026-12-08).

What the game has today: 4 combat cars + Nova (`prototype`), 4 arenas (Desert Canyon, Scrapyard
Ring, Rooftop Helipad, Prairie Farm) + sandbox, 5 weapons + 5 Specials, smashable hay bales &
barrels, slow-mo, Best-of-3 vs. tactical AI bot (Easy/Normal/Hard), Title / Settings / Garage 3D /
Arena Select / Results, EN+PL, 2P over LAN + Nearby with a 1-tap Shared Lobby (connect-first, then
pick car & arena), `DBG` / `COPY FOR AI`, `TUNE`, crash reports, ElevenLabs SFX + music (ADR 0022),
Face-Cam PiP (optional).

## Releases

| Tag | Date | Milestone |
|---|---|---|
| `v1.3.3` | 2026-12-08 | 2P face-cam starts on the opponent, tap flips views; bigger title menu |
| `v1.3.2` | 2026-12-08 | Fix release crash on Nearby disconnect (`disconnectNearby`), boot splash bar layout |
| `v1.3.1` | 2026-12-06 | Boot splash bar animation, Scrapyard pit ramp exit, barrel avoidance fixes |
| `v1.3.0` | 2026-12-06 | Etap A+B arena landmarks/roads/hay bales, animated splash, smart `BotTactics` AI + nav audit |
| `v1.2.0` | 2026-12-06 | 2P connect-first lobby with in-lobby car/arena pick |
| `v1.1.0` | 2026-12-06 | Bot barrel avoidance, punchier MG audio, `ArenaNavMap` |
| `v1.0.0` | 2026-12-06 | MVP release (`T-001`–`T-026b`) |
| `v0.4.0` | 2026-12-05 | T-022/T-023 2P match + lobby, crash-report handler |
| `v0.1.0`–`v0.3.3` | 2026-11-30 → 12-04 | Driving, TUNE, look target, weapons, Specials, full solo game |

Tags are cut on demand by the owner (ADR 0010).

## Waiting for Owner (open phone checks)

None of these blocks T-024; record the result here (and drop the line) when done.

- **2P on two phones (`v1.0.0` sign-off)** — run [verify-2p-wireless.md](playbooks/verify-2p-wireless.md)
  (covers T-013b combat checklist, T-023 same-Wi-Fi discovery + 1-tap match, T-024 10-cycle soak +
  deny-then-grant permissions, T-025 Guest audio/haptics/slow-mo, and Obtainium in-place upgrade).
- **2P Host → Back crash** — update to `v0.4.0`+ and re-run Wireless → Host → Back (fixed 2026-12-05).
- **Feel checks** — T-007a tilt in both landscape sides; T-010/T-011 weapons; T-012 KO slow-mo and
  smoke; T-013 Crusher grab; T-014 the three Specials; throttle slider (ADR 0018).
- **Face-Cam** — T-026a phone camera, T-026b two-phone stream (`v1.3.3`: opens on the opponent,
  one tap flips opponent/self).
- **2P after `v1.3.2`** — the release-only crash on every Nearby disconnect is fixed; re-run a
  two-phone match + leave/rejoin to confirm 2P wireless now works end to end.

Confirmed so far: T-002 phone + APK install, T-003 keystore secrets, T-007c look target,
T-009 Nearby go (ADR 0021) — all 2026-12-02.

## Known Tech Debt

- **Files near the 300-line cap.** `check-boundaries.sh` forbids `;` and warns from 270 lines:
  split a file before it reaches the cap, never compress it. (`damage_vfx.gd`, `audio_director.gd`,
  `match_session.gd` split 2026-12-06; `hud_sample.tscn` removed.)
- **2P screens** share `NetLink` (transports, discovery, close) and `NetPermissionGate` (2026-12-06);
  a new 2P screen uses them plus `SceneRouter.reset_runtime_state()` instead of its own copies.
- `net_spike.gd` (Sandbox-only 2P debug screen) **stays** until the big 2P playtests are done
  (owner, 2026-12-06); keep it working on `NetLink` and revisit after they are signed off.

## Key Workflows

- **Releases:** GitHub Actions + Obtainium (T-003, [ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md)).
- **Tuning:** live `TUNE` panel + `COPY DIFF JSON` ([ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md));
  phone-only visual bugs: compare the phone's TUNE overrides first ([debug-protocol §6](debug-protocol.md)).
- **Bug reports:** `COPY FOR AI`, `./scripts/pull-bug-report.sh`, `./scripts/pull-crash-report.sh`
  ([ADR 0007](decisions/0007-ai-flight-recorder-and-screenshots.md)).
- **Context hygiene:** subsystem `AGENTS.md` Public API sections + file caps ([ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)).
