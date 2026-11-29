# Roadmap

> Part of the project constitution: [mission](mission.md) (why) · [tech stack](tech-stack.md) (how) ·
> **roadmap** (what and when). Every step maps 1:1 to a small, context-bounded task in
> [docs/tasks/README.md](../docs/tasks/README.md) ([ADR 0008](../docs/decisions/0008-context-hygiene-and-plugin-registries.md):
> 1 task = 1–2 code subsystems, `.gd` ≤ 300 lines, `.tscn` ≤ 250 lines).

Goal: **MVP** — distributed via **GitHub Actions + Obtainium** ([ADR 0010](../docs/decisions/0010-github-actions-releases-and-obtainium.md))
from Phase 0, tuned live on the owner's phone via the **`TUNE` panel** ([ADR 0009](../docs/decisions/0009-live-tuning-panel-and-json-patch.md)),
and debugged via **`COPY FOR AI`** ([ADR 0007](../docs/decisions/0007-ai-flight-recorder-and-screenshots.md)).

**Ordering principle:** the riskiest part of the mission — *does 2P on two phones feel good?* — is
de-risked right after basic driving (Phase 1b, [ADR 0012](../docs/decisions/0012-netcode-prediction-clocks-and-early-spike.md)),
not at the end.

## Playtest Releases (Obtainium Milestones) & Effort

Estimates include agent sessions **and** owner playtesting/feedback loops (the real bottleneck).

| Release Tag | Tasks | Est. effort | What you test on your phone |
|---|---|---|---|
| **`v0.1.0`** *(Driving + Tuning Lab)* | T-001 – T-007 | ~15–30 h | Obtainium pipeline, tilt + swipe driving with haptics, `TUNE` & `COPY DIFF JSON`, `COPY FOR AI` |
| **`v0.1.1`** *(2P Driving Spike)* | T-008 – T-009 | ~10–20 h | Two cars driving on two phones (LAN + Nearby), measured RTT, Guest prediction feel → **go/no-go gate** |
| **`v0.2.0`** *(Weapons, Crusher & Slow-Mo)* | T-010 – T-013 | ~25–45 h | Standard weapons, Crusher Compactor, slow-mo (vs. a dummy/target car) |
| **`v0.3.0`** *(Full Solo Game)* | T-014 – T-020 | ~40–80 h | 4 cars, 3 arenas, AI bot, menus, Garage, EN+PL, README screenshots |
| **`v1.0.0`** *(2P Combat + Audio MVP)* | T-021 – T-024 | ~30–60 h | Full 2P combat over Nearby, lobby, audio, haptics, 2-phone sign-off |
| **Total** | **T-001 – T-024** | **~120–235 h** | ≈ 2–4 months part-time |

## Decision Gates

- **After T-009 (v0.1.1):** if Guest-side driving with prediction over Nearby feels bad (or Nearby
  RTT p95 `> 150 ms` on the owner's phones), write an ADR choosing a fallback before Phase 2
  (e.g. LAN-over-hotspot as primary, higher send rates, or deeper prediction).
- **After T-013 (v0.2.0):** if the full Compactor is unstable, ship its simplified variant (instant
  kinematic attach, no partial driving) and move on.

## Scope Cut-Line (if behind schedule)

Cut from the top first; never cut 2P, the Crusher, or the `TUNE` / `COPY FOR AI` tooling.

1. 3D turntable Garage → simple car list with a static preview (T-019).
2. Automated README screenshots in CI (keep local script only) (T-020).
3. Third arena (*Rooftop Helipad*) (T-016).
4. Hard bot difficulty (T-017).
5. Fourth car (*Viper* + Swarm Storm) (T-014).

## Steps

### Phase 0 — Bootstrap, Assets & Obtainium CI/CD
- **T-001** — Pinned Godot 4 CLI, Jolt, strict typing, `run_tests.gd`, `check-boundaries.sh`, `verify.sh --quick`.
- **T-002** — CC0 Kenney kits, `android-plugin/` Gradle stub, Android Gradle build template & headless APK export.
- **T-003** — GitHub Actions `ci.yml` + signed `release.yml` for **Obtainium** ([docs/release-and-obtainium.md](../docs/release-and-obtainium.md)).

### Phase 1 — Driving, Controls, `COPY FOR AI` & `TUNE` Lab (`→ v0.1.0`)
- **T-004** — `TuningConfig` (`default_tuning.json`), `SimClock`/`RealClock`, raycast `chassis_physics.gd`, `ThrottleStateMachine` & `SpringArm3D` chase cam.
- **T-005** — Gravity-based tilt steering, touch zones & swipe/tap controls, tilt-off pads & `HapticsDirector` waveforms.
- **T-006** — `FlightRecorder` ring buffer, `DBG` overlay & `COPY FOR AI` + `pull-bug-report.sh`.
- **T-007** — Schema-driven `TUNE` panel (`COPY DIFF JSON`, `PASTE JSON`, sandbox bar) + sandbox arena.

### Phase 1b — 2P Driving Spike (`→ v0.1.1`)
- **T-008** — `MatchTransport` + `LoopbackMatchTransport` + minimal `LanMatchTransport`, Input/Car snapshot codec, Guest prediction & interpolation (two cars driving over LAN).
- **T-009** — Minimal `CarWarsNearby` plugin (advertise/discover/connect/send) + `NearbyMatchTransport` + RTT/jitter probe screen → go/no-go gate.

### Phase 2 — Weapons, Slow-Mo & Crusher (`→ v0.2.0`)
- **T-010** — Dual weapon slots, `WeaponRegistry`, aim-assist, `?` Crates, Repair/Boost pads, Auto-Cannon & Mine.
- **T-011** — Sky Mortar (lead + scatter + warning ring), Homing Missile & Rocket Salvo.
- **T-012** — Debris explosions, progressive hull damage & `SlowMoDirector`.
- **T-013** — `VehicleRegistry`, Golden Crate & **Crusher** with Hydraulic Compactor.

### Phase 3 — Roster, Arenas & Solo Bot
- **T-014** — Interceptor, Bruiser, Viper & their Specials.
- **T-015** — `arena_builder.gd` + `layout.json`, barrels, guardrails, `FallOffZone`, `ArenaRegistry` & *Desert Canyon*.
- **T-016** — *Scrapyard Ring* & *Rooftop Helipad*.
- **T-017** — Best-of-3 `MatchController`, waypoint AI bot (Easy/Normal/Hard) & threat HUD.

### Phase 4 — Menus, Garage, Localization & Screenshots (`→ v0.3.0`)
- **T-018** — `ProfileStore`, EN+PL `strings.csv`, Title, Settings & Results UI.
- **T-019** — 3D Garage & Arena Select UI.
- **T-020** — Automated README screenshots (`capture-screenshots.sh`, windowed renderer).

### Phase 5 — Full 2P Combat
- **T-021** — Full snapshot (props/pickups/projectiles), reliable combat events, synced slow-mo/compactor & `tuning_diff`.
- **T-022** — LAN discovery + 1-tap shared 2P Lobby UI (Nearby + LAN in one list), version handshake.
- **T-023** — Nearby production hardening: permissions UX, disconnect/background handling, bandwidth logging.

### Phase 6 — Audio, Haptics & MVP Release (`→ v1.0.0`)
- **T-024** — Audio director (SFX, RPM engine pitch, slow-mo pitch shift, music), haptics, quality auto-downgrade check, refreshed screenshots & 2-phone sign-off.
