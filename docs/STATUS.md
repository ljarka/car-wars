# Car Wars — Status

Updated: 2026-12-29 · Keep this file **short (< 120 lines)**: current state only. Finished-task
hand-off notes go to [CHANGELOG.md](CHANGELOG.md) (newest first).

## Current Phase

**Engine: Godot 4.8 (merged to `main`; phone and 2P checks open, ADR 0024).**

**Post-MVP polish (`v1.3.0` released 2026-12-06).** All planned tasks `T-001`–`T-026b`, Etap A+B
arena upgrades, weathered roads, animated boot splash, and `BotTactics` AI + 4-arena nav audit
are shipped. Latest release tag: **`v1.8.0`** (2026-12-11).

What the game has today: 4 combat cars + Nova (`prototype`), 6 arenas (Desert Canyon, Scrapyard
Ring, Rooftop Helipad, Prairie Farm, Frost Pass, Paradise Island (T-060)) + sandbox, 5 weapons + 5 Specials, smashable hay bales &
barrels, slow-mo, Best-of-3 vs. tactical AI bot (Easy/Normal/Hard), Title / Settings / Garage 3D /
Arena Select / Results, EN+PL, 2P over LAN + Nearby with a 1-tap Shared Lobby (connect-first, then
pick car & arena), Solo tournament of five fights with a boss (T-063), 2P duel or both players together against two bots (T-059), `DBG` / `COPY FOR AI`, `TUNE`, crash reports, ElevenLabs SFX + music (ADR 0022),
Face-Cam PiP (optional).

**Next: vehicle packs (ADR 0023, `T-027a`–`T-028b`).** Cars downloaded from the owner's curated
server: data only (manifest + `.glb`), own physics, an existing Special. Done: `T-027a` (format,
loader, physics overlay, registry), `T-027b` (Vehicle Library from the Garage, download + verify +
install, DELETE, boot scan), `T-027c` (packs in 2P: the opponent's pack downloads by itself, a stand-in with the same physics until then), `T-027d` (server URL + API key typed in the game:
Library → SERVER), `T-030` (a pack model's own `reverse_light` glass replaces the box reverse
lenses), `T-031` (pack turn signals blink with the steer), `T-032` (Arena Select pages ◀ / ▶), `T-033` (Warsaw Bemowo
arena with a drive-in car park), `T-034` (Sandbox: pick any car, then any arena or the test field),
`T-035` (Warsaw conveyor belt: moving ground that carries cars), `T-053` (Drone Crate: hover drone mode, on the Warsaw tower roof), `T-054` (Mission Mode engine: read-and-drive math/driving missions on Warsaw, emulator-verified), `T-055` (Education Town: 300x300 m `missions_only` learning arena), `T-056a` (Arena pack format, ZIP installer, runtime `.glb` batching & dynamic `ArenaRegistry`). Next `ready`: `T-056b` (Online Arena Library + server).
Open owner decisions: catalog hosting ([vehicle-library.md](vehicle-library.md)), first new
chassis type (T-028b).
Packs confirmed on the Android emulator (download, boot load, Garage, solo match).

## Releases

| Tag | Date | Milestone |
|---|---|---|
| `v1.8.0` | 2026-12-11 | Arena look: baked AO, painted horizon panoramas on every arena, working Graphics quality preset, lighter phone shadows, render stats in DBG (T-038) |
| `v1.7.1` | 2026-12-10 | Warsaw car lift in sync in 2P (shared world clock), lift frame ends at the roof, solid roof house (T-037) |
| `v1.7.0` | 2026-12-10 | Warsaw Bemowo arena (car park, conveyor belts, car lift), sandbox any arena / any car, denser arena scenery, in-game Credits (T-033..T-036) |
| `v1.4.0` | 2026-12-09 | Vehicle packs: Vehicle Library in the Garage, downloadable cars with own physics (T-027a/b) |
| `v1.4.1` | 2026-12-09 | Vehicle Library server address + API key set in the game (T-027d) |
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
- **Downloaded cars in 2P (T-027c)** — both phones on the new version: play with a pack both have,
  then with one only one phone has (it downloads in the lobby; `Library → SERVER` set on both).
- **Two players vs. bots (T-059)** — both phones on the new version (protocol 2): Arena Select →
  `TOGETHER VS BOTS`; FPS with 4 cars, difficulty of two bots, and the duel feel now that the Guest's
  gun and boost run at the tuned rate (they were 2x too fast / half as long).
- **iPhone + Android 2P on one Wi-Fi (ADR 0026)** — owner confirmed it works (2026-12-23); still to
  record: each side as Host, rematch and leave.
- **iPhone solo (ADR 0025)** — tilt on both landscape sides, camera left/right
  setting, FPS on Warsaw at scale 0.8: `./scripts/export-ios.sh --install`.
- **Frost Pass (T-057, T-058)** — FPS on a phone, best while the train passes; how slippery the lake
  feels (`TUNE`: `driving.ice_*`); train frequency, speed, damage, loudness (`TUNE`: `train.*`).
- **Tournament (T-063)** — is the difficulty right, above all the boss (`bot.boss_hp_mult`)?
- **Vivid colours, sharp ground (T-064)** — `DBG` GPU ms / FPS before and after; does the ground shimmer while driving.
- **Graphics settings (T-068)** — FPS / GPU ms in `DBG` with smooth edges off and on, shadows off and on.
- **Fewer draw calls (T-061)** — `DBG` GPU ms / FPS on the same arena before and after the update.
- **Compressed model textures (T-066)** — `DBG` GPU ms / FPS on Frost Pass before and after; car paint up close.
- **Cheaper contact shadow (T-069)** — `DBG` GPU ms / FPS on the same arena before and after; shadow on ramps and jumps.
- **Combat feel (T-067)** — phone speaker loudness (hits, blasts, KO crack), shake, and FPS.
- **Feel checks** — T-007a tilt in both landscape sides; T-010/T-011 weapons; T-012 KO slow-mo and
  smoke; T-013 Crusher grab; T-014 the three Specials; throttle slider (ADR 0018).

Confirmed so far: T-002 phone + APK install, T-003 keystore secrets, T-007c look target,
T-009 Nearby go (ADR 0021) — all 2026-12-02; 2P wireless match + leave/rejoin on two phones
(no crash), Host → Back, Face-Cam two-phone stream (opens on opponent, tap flips) — `v1.3.3`, 2026-12-08.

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
