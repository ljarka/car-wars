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
2. The **authority model** exists before the first gameplay mutation (T-006a,
   [ADR 0015](../docs/decisions/0015-authority-and-sim-events-from-day-one.md)); every feature task
   adds its own events, snapshot writer/reader (Guest view) and a loopback test; combat sync is
   playtested in T-013b and the full 2P match (T-022) is integration, not a rewrite.
3. Every release is playable on the phone: `v0.1.0-alpha.1` already has a drivable sandbox with a
   target car.
4. Agents never build visuals blind: `capture-scene.sh` exists from T-001 and every visual task
   inspects its own PNGs ([ADR 0007](../docs/decisions/0007-ai-flight-recorder-and-screenshots.md)).

## Playtest Releases (Obtainium Milestones) & Effort

Estimates include agent sessions **and** owner playtesting/feedback loops (the real bottleneck).

| Release Tag | Tasks | Est. effort | What you test on your phone |
|---|---|---|---|
| **`v0.1.0-alpha.1`** *(First drive)* | T-001 – T-007a | ~18–30 h | Obtainium pipeline, tilt + swipe driving in the sandbox with haptics and engine sound, `COPY FOR AI` |
| **`v0.1.0`** *(Tuning Lab + Look Target)* | T-007b – T-007c | ~10–20 h | `TUNE` & `COPY DIFF JSON`; the approved look: lighting, surfaces, dust, boost flames, explosion, UI theme → **look gate** |
| **`v0.1.1`** *(2P Driving Spike)* | T-008a – T-009 | ~14–26 h | Two cars driving on two phones (LAN + Nearby) incl. rams, a debug knockback and slow-mo, measured RTT/backpressure → **go/no-go gate 1** |
| **`v0.2.0`** *(Weapons, Crusher & Slow-Mo)* | T-010 – T-013 | ~25–45 h | Standard weapons, Crusher Compactor, slow-mo, mini HUD (vs. the sandbox target car) |
| **`v0.2.1`** *(2P Combat Slice)* | T-013b | ~6–12 h | Two players fighting in the sandbox: all weapons, Compactor both roles, slow-mo → **go/no-go gate 2** |
| **`v0.3.0`** *(Full Solo Game)* | T-014 – T-021 | ~45–85 h | 4 cars, 4 arenas, Best-of-3, HUD, AI bot, menus, Garage, EN+PL, README screenshots |
| **`v1.0.0`** *(2P Match + Audio MVP)* | T-022 – T-025 | ~25–50 h | Full 2P match over Nearby, lobby, audio mix, 2-phone sign-off |
| **Total** | **T-001 – T-025** (33 briefs) | **~140–270 h** | ≈ 2–4 months part-time |

**Why this order minimizes risk:** each release answers one open question as early as it can be
asked — *does the toolchain ship an APK?* (T-003) → *does driving feel good?* (alpha.1) → *does it
look like a game?* (v0.1.0) → *does
Guest driving survive latency, rams and knockbacks?* (v0.1.1) → *is combat fun?* (v0.2.0) → *does
combat sync?* (v0.2.1). Only then is the remaining ~60% of the content built on top.

## Decision Gates

- **After T-001:** the engine spike tests (time-scale/physics tick behavior, autoloads in the scene
  test runner) must match ADR 0002/0006; if not, update those ADRs before T-004.
- **After T-007a (`v0.1.0-alpha.1`):** the owner sanity-checks tilt direction in both landscape
  orientations (`sensor_screen_aligned` itself was settled from the engine source in T-005).
- **After T-007c (`v0.1.0`, look gate):** the owner approves the look-target captures (expect 2–3
  rounds). Until `docs/screenshots/look-target/` exists, no arena, roster car, VFX, HUD or menu
  task starts; netcode tasks continue meanwhile
  ([ADR 0016](../docs/decisions/0016-visual-identity-and-look-dev-gate.md)).
- **After T-008b:** if the loopback bounds for knockback / ram / slow-mo re-convergence cannot be
  met with authority-follow, write an ADR (short input replay for the own car, or a longer
  `external_impulse` window) before T-008c.
- **After T-009 (v0.1.1, gate 1):** if Guest-side driving with prediction over Nearby feels bad (or Nearby
  RTT p95 `> 150 ms`, or sustained backpressure drops `> 5%` on the owner's phones), write an ADR
  choosing a fallback before Phase 2 (e.g. LAN-over-hotspot as primary, lower snapshot rate, deeper
  prediction).
- **If T-009 is `waiting for owner` (probe not run yet):** continue implementation on a **LAN-first**
  track (T-010+), but do not mark Nearby as accepted and do not tag a release that claims Nearby sign-off.
- **After T-013 (v0.2.0):** if the full Compactor is unstable, ship its simplified variant (instant
  kinematic attach, no Crusher driving during the crush) and move on.
- **After T-013b (v0.2.1, gate 2):** if Guest-side combat feels wrong on two devices (hits that
  look unfair, visible snapping, event timing), write an ADR and fix it **before** T-014 — the
  rest of the content multiplies whatever sync model exists at this point.

## Scope Cut-Line (if behind schedule)

Cut from the top first; never cut 2P, the Crusher, or the `TUNE` / `COPY FOR AI` tooling.

1. 3D turntable Garage → simple car list with a static preview (T-020).
2. Automated README screenshots (keep a manual capture) (T-021).
3. Third arena (*Rooftop Helipad*) (T-016).
4. Hard bot difficulty (T-018).
5. Fourth car (*Viper* + Swarm Storm) (T-014).

## Steps

### Phase 0 — Bootstrap, Assets & Obtainium CI/CD
- **T-001** — Pinned Godot 4 CLI (`install-godot.sh`), Jolt, strict typing, scene-based test runner (load-all-scripts **and scenes**, stderr scan, `--fixed-fps`, real-socket tier), engine spike tests, `check-boundaries.sh`, `verify.sh --quick`, `capture-scene.sh`.
- **T-002** — CC0 Kenney kits, `android-plugin/` v2 stub (haptics, external files dir, multicast lock, display rotation, **full permission manifest**) + `AndroidBridge`, Gradle build environment, two export presets & APK export with manifest checks.
- **T-003** — GitHub Actions `ci.yml` + signed `release.yml` (semver version codes) for **Obtainium** ([docs/release-and-obtainium.md](../docs/release-and-obtainium.md)).

### Phase 1 — Driving, Controls, `COPY FOR AI` & `TUNE` Lab (`→ v0.1.0`)
- **T-004a** — `TuningConfig` (JSON schema, scopes, step quantization, canonical hashes), `SimClock`/`RealClock` (virtual test clock), `ThrottleStateMachine`, `BoostMeter`, `PlayerInput`, `CarState`.
- **T-004b** — Split raycast chassis (`suspension`, `drive_model`, `ram_detector`, `auto_righting`) with control modes `AUTHORITATIVE / PREDICTED / PUPPET` & slow-mo-safe `chase_camera`.
- **T-005** — Gravity-based tilt steering, touch zones & swipe/tap controls, tilt-off pads, orientation lock & `HapticsDirector` waveforms.
- **T-006a** — `Authority` + sim event schema (type normalization), snapshot replication hooks, `FlightRecorder` ring buffer.
- **T-006b** — `DBG` overlay & `COPY FOR AI` + `pull-bug-report.sh`.
- **T-007a** — Prototype car, prefabs, sandbox arena (target car) as main scene, engine sound (`→ v0.1.0-alpha.1`).
- **T-007b** — Schema-driven `TUNE` panel (`COPY DIFF JSON`, `PASTE JSON`, sandbox bar).
- **T-007c** — Look-dev slice: shared environment + palette, `world_surface` shader, juice on the prototype car, UI theme, owner-approved **look target**.

### Phase 1b — 2P Driving Spike (`→ v0.1.1`)
- **T-008a** — `MatchTransport` + `LoopbackMatchTransport`, connection FSM, pre-split codec, Host input queue (pure, unit-tested).
- **T-008b** — Host/Guest sessions, Guest prediction with **authority-follow**, interpolation, loopback harness (driving + knockback + ram + slow-mo assertions).
- **T-008c** — Minimal `LanMatchTransport` (ENet, join by IP) + spike screen with `IMPULSE` / `SLOW-MO` debug buttons.
- **T-009** — Minimal `CarWarsNearby` Nearby path, permission gate, RTT/throughput probe (`BYTES` vs `STREAM`), `two-phone-probe.sh` → go/no-go gate 1.

### Phase 2 — Weapons, Slow-Mo, Crusher & 2P Combat Slice (`→ v0.2.0`, `v0.2.1`)
- **T-010** — HP core, dual weapon slots, `WeaponRegistry`, aim-assist, `?` Crates, Repair/Boost pads, hitscan Auto-Cannon, Mine & mini HUD.
- **T-011** — Sky Mortar (lead + scatter + warning ring), Homing Missile & Rocket Salvo.
- **T-012** — Debris explosions, damage VFX, impact SFX & `SlowMoDirector` (autoload, restore guarantees, pre-warm).
- **T-013** — `VehicleRegistry`, Golden Crate & **Crusher** with Hydraulic Compactor.
- **T-013b** — 2P combat vertical slice over LAN in the sandbox → go/no-go gate 2.

### Phase 3 — Roster, Arenas, Match & Solo Bot
- **T-014** — Interceptor, Bruiser, Viper & their Specials.
- **T-015** — `arena_builder.gd` + `layout.json`, barrel triggers, guardrails, `FallOffZone`, drivable-waypoint test, `ArenaRegistry` & *Desert Canyon*.
- **T-016** — *Scrapyard Ring* & *Rooftop Helipad*.
- **T-017a** — Best-of-3 `MatchController`, round rules & battle scene.
- **T-017b** — Battle HUD (sub-scenes, safe area, threat warnings, juice) & Pause menu.
- **T-018** — Waypoint AI bot (Easy/Normal/Hard).

### Phase 4 — Menus, Garage, Localization & Screenshots (`→ v0.3.0`)
- **T-019** — `ProfileStore`, EN+PL `strings.csv`, Title, Settings & Results UI.
- **T-020** — 3D Garage, Arena Select & scene router.
- **T-021** — Automated README screenshots (`capture-screenshots.sh`, windowed renderer).

### Phase 5 — Full 2P Match
- **T-022** — Full 2P match integration: handshake codec, session tuning (`sim_config_hash`), `match_session` & a full match over loopback + LAN.
- **T-023** — LAN discovery (multicast lock, join by IP) + 1-tap shared 2P Lobby UI (Nearby + LAN deduplicated in one list), Nearby bandwidth gate.
- **T-024** — Nearby production polish: adaptive degradation from probe data, long-haul soak, OEM edge-case UX, diagnostics tightening, optional sensor-source upgrade if ADR-approved.

### Phase 6 — Audio, Haptics & MVP Release (`→ v1.0.0`)
- **T-025** — Audio director completion (all SFX, music, mix), haptics, quality auto-downgrade check, refreshed screenshots & 2-phone sign-off.

### Optional / Post-MVP — Party Polish (ADR 0020)
- **T-026a** — Circular Face-Cam PiP HUD (Stage 1): Kotlin CameraX front-camera face-centered crop at 15 FPS, retro-styled top-left circle, horizontal swipe (`SELF ↔ OFF`), lazy `CAMERA` permission (can be pulled earlier once HUD is in place).
- **T-026b** — Circular Face-Cam PiP HUD (Stage 2): low-priority 2P opponent stream (`0x03`, LAN + Nearby), asymmetric privacy toggle, `SELF → OPPONENT → OFF` swipe cycle, adaptive FPS step-down on degraded links.

### Optional / Post-MVP — Vehicle Packs & Chassis Types (ADR 0023)
- **T-027a** — Data-only vehicle pack format (`manifest.json` + `model.glb`), runtime `GLTFDocument` loader, physics overlay outside the `sim` schema hash, dynamic `VehicleRegistry` entries, visual fallbacks.
- **T-027b** — Garage import: pick a `.glb` on the phone, choose a base car, preview, name, save; custom cars in Garage, solo and lobby pickers.
- **T-027c** — Packs in 2P: physics + Special travel in the lobby, `pack_hash` in `match_start`, base-car visual when the peer lacks the model.
- **T-027d** — Curated online library: static catalog, zip download, `sha256` verify, atomic install (hosting: owner decision).
- **T-028a** — Chassis type registry & N-wheel suspension with no behaviour change (6-wheel packs).
- **T-028b** — First new built-in chassis type (hover / tank / motorbike, owner picks).
