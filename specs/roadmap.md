# Roadmap

> Part of the project constitution: [mission](mission.md) (why) · [tech stack](tech-stack.md) (how) ·
> **roadmap** (what and when). Every step maps 1:1 to a small, context-bounded task in
> [docs/tasks/README.md](../docs/tasks/README.md) ([ADR 0008](../docs/decisions/0008-context-hygiene-and-plugin-registries.md):
> 1 task = 1–2 code subsystems + shared files, `.gd` ≤ 300 lines, `.tscn` default ≤ 250 lines
> (allowlisted composition-scene exception in ADR 0008)).

Goal: **MVP** — distributed via **GitHub Actions + Obtainium** ([ADR 0010](../docs/decisions/0010-github-actions-releases-and-obtainium.md))
from Phase 0, tuned live on the owner's phone via the **`TUNE` panel** ([ADR 0009](../docs/decisions/0009-live-tuning-panel-and-json-patch.md)),
and debugged via **`COPY FOR AI`** ([ADR 0007](../docs/decisions/0007-ai-flight-recorder-and-screenshots.md)).

**Ordering principles:**
1. The riskiest part of the mission — *does 2P on two phones feel good?* — is de-risked right after
   basic driving (Phase 1b, [ADR 0012](../docs/decisions/0012-netcode-prediction-clocks-and-early-spike.md)),
   not at the end.
2. The **authority model** exists before the first gameplay mutation (T-006,
   [ADR 0015](../docs/decisions/0015-authority-and-sim-events-from-day-one.md)); every feature task
   adds its own events and a loopback assertion, so full 2P combat (T-022) is integration, not a rewrite.
3. Every release is playable on the phone: v0.1.0 already has a drivable sandbox with a target car.

## Playtest Releases (Obtainium Milestones) & Effort

Estimates include agent sessions **and** owner playtesting/feedback loops (the real bottleneck).

| Release Tag | Tasks | Est. effort | What you test on your phone |
|---|---|---|---|
| **`v0.1.0`** *(Driving + Tuning Lab)* | T-001 – T-007 | ~20–35 h | Obtainium pipeline, tilt + swipe driving in the sandbox with haptics, `TUNE` & `COPY DIFF JSON`, `COPY FOR AI` (incl. tilt sensor alignment check) |
| **`v0.1.1`** *(2P Driving Spike + Critical Nearby Hardening)* | T-008 – T-009 | ~12–24 h | Two cars driving on two phones (LAN + Nearby), measured RTT/backpressure, lifecycle/permission resilience, Guest prediction feel → **go/no-go gate** |
| **`v0.2.0`** *(Weapons, Crusher & Slow-Mo)* | T-010 – T-013 | ~25–45 h | Standard weapons, Crusher Compactor, slow-mo (vs. the sandbox target car) |
| **`v0.3.0`** *(Full Solo Game)* | T-014 – T-021 | ~45–85 h | 4 cars, 3 arenas, AI bot, menus, Garage, EN+PL, README screenshots |
| **`v1.0.0`** *(2P Combat + Audio MVP)* | T-022 – T-025 | ~30–60 h | Full 2P combat over Nearby, lobby, audio, haptics, 2-phone sign-off |
| **Total** | **T-001 – T-025** | **~130–245 h** | ≈ 2–4 months part-time |

## Decision Gates

- **After T-001:** the engine spike tests (time-scale/physics tick behavior, autoloads in the scene
  test runner) must match ADR 0002/0006; if not, update those ADRs before T-004.
- **After T-007 (v0.1.0):** the owner confirms tilt direction in both landscape orientations via the
  `DBG` raw-gravity readout; the confirmed `sensor_screen_aligned` value is committed.
- **After T-009 (v0.1.1):** if Guest-side driving with prediction over Nearby feels bad (or Nearby
  RTT p95 `> 150 ms`, or sustained backpressure drops `> 5%` on the owner's phones), write an ADR
  choosing a fallback before Phase 2 (e.g. LAN-over-hotspot as primary, lower snapshot rate, deeper
  prediction).
- **If T-009 is `waiting for owner` (probe not run yet):** continue implementation on a **LAN-first**
  track (T-010+), but do not mark Nearby as accepted and do not tag a release that claims Nearby sign-off.
- **After T-013 (v0.2.0):** if the full Compactor is unstable, ship its simplified variant (instant
  kinematic attach, no Crusher driving during the crush) and move on.

## Scope Cut-Line (if behind schedule)

Cut from the top first; never cut 2P, the Crusher, or the `TUNE` / `COPY FOR AI` tooling.

1. 3D turntable Garage → simple car list with a static preview (T-020).
2. Automated README screenshots (keep a manual capture) (T-021).
3. Third arena (*Rooftop Helipad*) (T-016).
4. Hard bot difficulty (T-018).
5. Fourth car (*Viper* + Swarm Storm) (T-014).

## Steps

### Phase 0 — Bootstrap, Assets & Obtainium CI/CD
- **T-001** — Pinned Godot 4 CLI, Jolt, strict typing, scene-based test runner (load-all-scripts, stderr scan, `--fixed-fps`), engine spike tests, `check-boundaries.sh`, `verify.sh --quick`.
- **T-002** — CC0 Kenney kits, `android-plugin/` v2 stub (haptics, external files dir, multicast lock) + `AndroidBridge`, Gradle build environment, two export presets & APK export with manifest checks.
- **T-003** — GitHub Actions `ci.yml` + signed `release.yml` (semver version codes) for **Obtainium** ([docs/release-and-obtainium.md](../docs/release-and-obtainium.md)).

### Phase 1 — Driving, Controls, `COPY FOR AI` & `TUNE` Lab (`→ v0.1.0`)
- **T-004a** — `TuningConfig` (JSON schema, scopes, canonical hashes), `SimClock`/`RealClock` (virtual test clock), `ThrottleStateMachine` & `BoostMeter`.
- **T-004b** — Split raycast chassis (`suspension`, `drive_model`, `ram_detector`, `auto_righting`) & slow-mo-safe `chase_camera`.
- **T-005** — Gravity-based tilt steering, touch zones & swipe/tap controls, tilt-off pads, orientation lock & `HapticsDirector` waveforms.
- **T-006** — `Authority` + sim event schema, `FlightRecorder` ring buffer, `DBG` overlay & `COPY FOR AI` + `pull-bug-report.sh`.
- **T-007** — Prototype car, sandbox arena (prefabs + target car) as main scene & schema-driven `TUNE` panel (`COPY DIFF JSON`, `PASTE JSON`, sandbox bar).

### Phase 1b — 2P Driving Spike (`→ v0.1.1`)
- **T-008** — `MatchTransport` + `LoopbackMatchTransport` + minimal `LanMatchTransport`, input/car snapshot codec, Host input queue, Guest prediction & interpolation (two cars driving over LAN).
- **T-009** — Minimal `CarWarsNearby` Nearby path + **critical hardening** (permissions matrix, connection FSM, lifecycle/disconnect handling, host-list-empty fallback, adaptive backpressure handling) + RTT/throughput probe → go/no-go gate.

### Phase 2 — Weapons, Slow-Mo & Crusher (`→ v0.2.0`)
- **T-010** — Dual weapon slots, `WeaponRegistry`, aim-assist, `?` Crates, Repair/Boost pads, hitscan Auto-Cannon & Mine.
- **T-011** — Sky Mortar (lead + scatter + warning ring), Homing Missile & Rocket Salvo.
- **T-012** — Debris explosions, progressive hull damage & `SlowMoDirector` (autoload, restore guarantees, pre-warm).
- **T-013** — `VehicleRegistry`, Golden Crate & **Crusher** with Hydraulic Compactor.

### Phase 3 — Roster, Arenas, Match & Solo Bot
- **T-014** — Interceptor, Bruiser, Viper & their Specials.
- **T-015** — `arena_builder.gd` + `layout.json`, static barrels, guardrails, `FallOffZone`, `ArenaRegistry` & *Desert Canyon*.
- **T-016** — *Scrapyard Ring* & *Rooftop Helipad*.
- **T-017** — Best-of-3 `MatchController`, Pause menu & Battle HUD (sub-scenes, safe area, threat warnings).
- **T-018** — Waypoint AI bot (Easy/Normal/Hard).

### Phase 4 — Menus, Garage, Localization & Screenshots (`→ v0.3.0`)
- **T-019** — `ProfileStore`, EN+PL `strings.csv`, Title, Settings & Results UI.
- **T-020** — 3D Garage, Arena Select & scene router.
- **T-021** — Automated README screenshots (`capture-screenshots.sh`, windowed renderer).

### Phase 5 — Full 2P Combat
- **T-022** — Full 2P combat integration: Guest presentation of all events, slow-mo/compactor/prop/projectile rules, session tuning handshake & a full match over loopback + LAN.
- **T-023** — LAN discovery (multicast lock, join by IP) + 1-tap shared 2P Lobby UI (Nearby + LAN in one list), version/defaults handshake, Nearby bandwidth gate.
- **T-024** — Nearby production polish: long-haul soak, OEM edge-case UX, diagnostics tightening, optional sensor-source upgrade if ADR-approved.

### Phase 6 — Audio, Haptics & MVP Release (`→ v1.0.0`)
- **T-025** — Audio director (SFX, RPM engine pitch, slow-mo pitch shift, music), haptics, quality auto-downgrade check, refreshed screenshots & 2-phone sign-off.
