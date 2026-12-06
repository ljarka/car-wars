# Car Wars — Status

Updated: 2026-12-06 · Keep this file **short (< 120 lines)**: current state only. Finished-task
hand-off notes go to [CHANGELOG.md](CHANGELOG.md) (newest first).

## Current Phase

**Phase 6 — MVP complete (`v1.0.0` ready).** All planned tasks `T-001`–`T-026b` are done!
**Ready to tag `v1.0.0`** once the owner signs off the 2-phone checklist ([verify-2p-wireless.md](playbooks/verify-2p-wireless.md)).
Latest release tag: **`v0.4.0`** (2026-12-05).

What the game has today: 4 combat cars + prototype, 4 arenas + sandbox, 5 weapons + 4 Specials,
slow-mo, Best-of-3 vs. AI bot (Easy/Normal/Hard), Title / Settings / Garage 3D / Arena Select /
Results, EN+PL, 2P over LAN + Nearby with a 1-tap Shared Lobby, `DBG` / `COPY FOR AI`, `TUNE`,
crash reports, ElevenLabs SFX + music (ADR 0022), Face-Cam PiP (optional).

## Releases

| Tag | Date | Milestone |
|---|---|---|
| `v0.4.0` | 2026-12-05 | T-022/T-023 2P match + lobby, crash-report handler |
| `v0.3.0`–`v0.3.3` | 2026-12-03/04 | Full solo game (T-014–T-021) + fixes |
| `v0.2.0-alpha.*` | 2026-12-02/03 | Weapons, Crusher, slow-mo, 2P combat slice |
| `v0.1.0-alpha.*` | 2026-11-30 → | Driving, TUNE, look target, 2P driving spike |

The roadmap's planned tags (`v0.1.1`, `v0.2.1`) were never cut; the owner tags releases on demand
(ADR 0010). Next planned: `v1.0.0` after T-025.

## Waiting for Owner (open phone checks)

None of these blocks T-024; record the result here (and drop the line) when done.

- **2P on two phones (`v1.0.0` sign-off)** — run [verify-2p-wireless.md](playbooks/verify-2p-wireless.md)
  (covers T-013b combat checklist, T-023 same-Wi-Fi discovery + 1-tap match, T-024 10-cycle soak +
  deny-then-grant permissions, T-025 Guest audio/haptics/slow-mo, and Obtainium in-place upgrade).
- **2P Host → Back crash** — update to `v0.4.0`+ and re-run Wireless → Host → Back (fixed 2026-12-05).
- **Feel checks** — T-007a tilt in both landscape sides; T-010/T-011 weapons; T-012 KO slow-mo and
  smoke; T-013 Crusher grab; T-014 the three Specials; throttle slider (ADR 0018).
- **Face-Cam** — T-026a phone camera, T-026b two-phone stream.

Confirmed so far: T-002 phone + APK install, T-003 keystore secrets, T-007c look target,
T-009 Nearby go (ADR 0021) — all 2026-12-02.

## Known Tech Debt

- **Files at the 300-line cap.** `check-boundaries.sh` now forbids joining statements with `;`
  and warns from 270 lines: split a file before it reaches the cap, never compress it.
- **2P screens** share `NetLink` (transports, discovery, close) and `NetPermissionGate` (2026-12-06);
  a new 2P screen uses them plus `SceneRouter.reset_runtime_state()` instead of its own copies.
- `hud/hud_sample.tscn` is kept only for two loopback tests (`test_loopback_weapons`,
  `test_loopback_combat_slice`); move them to `BattleHud` and delete it.
- `net_spike.gd` (Sandbox-only 2P debug screen) **stays** until the big 2P playtests are done
  (owner, 2026-12-06); keep it working on `NetLink` and revisit after they are signed off.

## Key Workflows

- **Releases:** GitHub Actions + Obtainium (T-003, [ADR 0010](decisions/0010-github-actions-releases-and-obtainium.md)).
- **Tuning:** live `TUNE` panel + `COPY DIFF JSON` ([ADR 0009](decisions/0009-live-tuning-panel-and-json-patch.md));
  phone-only visual bugs: compare the phone's TUNE overrides first ([debug-protocol §6](debug-protocol.md)).
- **Bug reports:** `COPY FOR AI`, `./scripts/pull-bug-report.sh`, `./scripts/pull-crash-report.sh`
  ([ADR 0007](decisions/0007-ai-flight-recorder-and-screenshots.md)).
- **Context hygiene:** subsystem `AGENTS.md` Public API sections + file caps ([ADR 0008](decisions/0008-context-hygiene-and-plugin-registries.md)).
