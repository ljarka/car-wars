# Task Queue

**If you are an agent without a specific request from the owner: take the task below whose status
is exactly `ready` (at most one), read ONLY the files listed in its `Read first (context budget)`
header, and implement it.** Keep every `.gd`/`.kt` ≤ 300 lines and `.tscn`/`.tres` default ≤ 250 lines
(allowlisted root composition scenes may use ADR 0008's exception)
([ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md)).

## Rules

- **Briefs are living documents.** Before implementing, re-check the brief against what earlier
  tasks actually built (file names, APIs — via the subsystem `AGENTS.md` **Public API** sections)
  and fix the brief first if it drifted. New tasks use the template below (≤ 40 lines).
- **Subsystem count:** `game/config/` (data), `game/tests/`, `scripts/`, and the **shared files**
  of ADR 0008 (`project.godot` sections, `strings.csv`, tuning JSONs, `sim_event_schema.gd`,
  `snapshot_state.gd`, `net_codec*.gd`, touched `AGENTS.md`, this README, `STATUS.md`, `CHANGELOG.md`) do not count toward the 1–2 code
  subsystem limit; shared files are append-only.
- **Numbers:** gameplay numbers go into `game/config/default_tuning.json` + `tuning_schema.json`,
  never hard-coded (from T-004 on).
- **Authority & Guest view:** from T-006a on, every gameplay mutation is guarded by
  `Authority.is_authority` and announced as a sim event; a feature with persistent state registers
  its snapshot **writer and reader** (the reader is its Guest-side view) and adds its own
  `tests/sim/test_loopback_<feature>.gd` asserting the Guest's **scene nodes**
  ([ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md)).
- **Claim before you start:** set the task to `in progress (<agent>, <date>)` here and commit that
  one line first; never pick up a task another agent has claimed (ADR 0008 item 9).
- **Look at what you build:** every task that creates or changes a 3D scene or UI captures it with
  `./scripts/capture-scene.sh` and inspects the PNG before marking done (ADR 0007).
- **Match the look target:** from T-007c on, every visual task uses the shared environment,
  surface shader and UI theme, compares its captures with `docs/screenshots/look-target/*.png` and
  names the differences in its hand-off note. No arena, roster car, VFX, HUD or menu task starts
  before the owner-approved look target exists
  ([ADR 0016](../decisions/0016-visual-identity-and-look-dev-gate.md)).
- **Generated assets:** when a kit piece or primitive looks poor, generate the asset with a
  committed script (`tools/assets/<name>/` → `./scripts/build-assets.sh`, scripted Blender or any
  tool on the owner's Mac), commit the output to `game/assets/generated/`, and inspect it with
  `capture-scene.sh`. `tools/assets/` and `game/assets/generated/` are always allowed for visual
  tasks from T-007c on (ADR 0016 item 6).
- **Tags:** agents never push tags or start the Release workflow; "ready to tag vX" is a report to the owner (ADR 0010).
- **Numbering:** `T-006`, `T-007`, `T-008`, `T-017` were split into `a`/`b`(/`c`) parts and
  `T-007c` and `T-013b` were added; an older reference to the bare number means all of its parts.
- **Generated files:** commit the `.uid` / `.import` files Godot creates for new resources.
- **Owner-dependent steps** (phone playtest, GitHub secrets, asset downloads): mark the step
  `waiting for owner: <what>` in the brief and in [STATUS.md](../STATUS.md), and continue with the
  next task when the rest is done.
- **Nearby gate (T-009):** if the owner probe is pending, mark only the probe step
  `waiting for owner` and continue on the **LAN-first** track (T-010+). Do not treat Nearby as
  accepted and do not close the go/no-go gate until the owner report exists.

| Task | Phase / Release | Touches (code subsystems) | Status |
|---|---|---|---|
| [T-001 Pinned Godot, Jolt, strict typing, scene test runner, `capture-scene.sh` & `check-boundaries.sh`](T-001-godot-project-and-boundaries.md) | 0.1 | `game/` skeleton, `scripts/` | done |
| [T-002 Kenney kits, Kotlin v2 plugin stub (full manifest), Gradle env & APK export](T-002-assets-plugin-stub-and-apk.md) | 0.2 | `game/assets/`, `android-plugin/` (+ `addons/`, `platform/`) | done (owner confirmed 2026-12-02) |
| [T-003 GitHub Actions `ci.yml` + signed `release.yml` for Obtainium](T-003-github-actions-and-obtainium.md) | 0.3 | `.github/workflows/`, `scripts/` | done (keystore secrets: owner confirmed 2026-12-02) |
| [T-004a `TuningConfig`, clocks, throttle, boost meter, `PlayerInput` & `CarState`](T-004a-tuning-config-clocks-and-throttle.md) | 1.1a | `game/config/`, `game/core/` | done |
| [T-004b Split raycast chassis (control modes) & slow-mo-safe chase cam](T-004b-raycast-chassis-and-chase-cam.md) | 1.1b | `game/sim/chassis/` | done |
| [T-005 Tilt steering, touch zones, gestures, orientation lock & haptics](T-005-camera-gyro-and-gestures.md) | 1.2 | `game/core/`, `game/input/` (+ `game/sim/haptics_director.gd`) | done |
| [T-006a `Authority`, sim events, replication hooks & `FlightRecorder`](T-006a-authority-sim-events-and-flight-recorder.md) | 1.3a | `game/sim/authority.gd`, `game/core/` | done (Claude Code, 2026-11-30) |
| [T-006b `DBG` overlay, `COPY FOR AI` & `pull-bug-report.sh`](T-006b-debug-overlay-and-copy-for-ai.md) | 1.3b | `game/ui/`, `scripts/` | done (Claude Code, 2026-11-30) |
| [T-007a Prototype car, prefabs & drivable sandbox](T-007a-prototype-car-and-sandbox.md) | 1.4a (`→ v0.1.0-alpha.1`) | scene assembly (`vehicles/prototype`, `arenas/`) | done (Claude Code, 2026-11-30); owner: tilt check |
| [T-007b Live `TUNE` panel](T-007b-live-tuning-panel-and-json-patch.md) | 1.4b | `game/ui/` | done (Claude Code, 2026-11-30) |
| [T-007c Look-dev slice: shared environment, surface shader, juice & look target (owner gate)](T-007c-look-dev-slice.md) | 1.4c (`→ v0.1.0`) | `game/assets/look/`, `game/sim/vfx/`, `game/ui/theme/` | done (look approved by owner 2026-12-02) |
| [T-008a Transport interface, loopback, connection FSM, codec & Host input queue](T-008a-transport-codec-and-input-queue.md) | 1b.1 | `game/net/`, `game/core/` (pure) | done (Antigravity, 2026-11-30) |
| [T-008b Sessions, Guest prediction, authority-follow & interpolation](T-008b-sessions-prediction-and-interpolation.md) | 1b.2 | `game/net/` | done (Antigravity, 2026-11-30) |
| [T-008c `LanMatchTransport` & 2P spike screen](T-008c-lan-transport-and-spike-screen.md) | 1b.3 | `game/net/`, `game/ui/` | done (Antigravity, 2026-12-01); owner: 2P LAN check |
| [T-009 Minimal Nearby path, permission gate & RTT probe (go/no-go)](T-009-nearby-minimal-and-rtt-probe.md) | 1b.4 (`→ v0.1.1`) | `android-plugin/`, `game/net/` | done (2-phone Nearby check: owner confirmed 2026-12-02) |
| [T-010 HP core, weapon slots, `WeaponRegistry`, crates, Auto-Cannon, Mine & mini HUD](T-010-weapon-registry-crates-and-base-weapons.md) | 2.1 | `game/sim/`, `game/ui/hud/` | done (Antigravity + Claude Code, 2026-12-01); owner: phone combat check |
| [T-011 Sky Mortar, Homing Missile & Rocket Salvo](T-011-sky-mortar-and-guided-rockets.md) | 2.2 | `game/sim/weapons/` | done (Claude Code, 2026-12-01); owner: phone combat check |
| [T-012 Debris explosions, damage VFX & `SlowMoDirector`](T-012-debris-explosions-and-burnout-slowmo.md) | 2.3 | `game/sim/` | done (2026-12-02; waiting for owner: phone feel check) |
| [T-013 `VehicleRegistry`, Golden Crate & Crusher Compactor](T-013-vehicle-registry-and-crusher-garbage-truck.md) | 2.4 (`→ v0.2.0`) | `game/vehicles/`, `game/sim/specials/` | done (2026-12-02; ready to tag `v0.2.0`; waiting for owner: phone Crusher check) |
| [T-013b 2P combat vertical slice (second 2P gate)](T-013b-2p-combat-slice.md) | 2.5 (`→ v0.2.1`) | `game/net/`, `game/ui/` | done (2026-12-02; ready to tag `v0.2.1`; waiting for owner: two-phone checklist) |
| [T-014 Interceptor, Bruiser, Viper & Specials](T-014-interceptor-bruiser-and-viper.md) | 3.1 | `game/vehicles/`, `game/sim/specials/` | done (2026-12-02; waiting for owner: phone feel of the 3 Specials) |
| [T-015 Arena builder, props, waypoints, `ArenaRegistry` & Desert Canyon](T-015-arena-builder-props-and-desert-canyon.md) | 3.2 | `game/sim/props/`, `game/arenas/` | done (2026-12-02; waiting for owner: none blocking — arena reachable from T-017a) |
| [T-016 Scrapyard Ring & Rooftop Helipad](T-016-scrapyard-and-rooftop-arenas.md) | 3.3 | `game/arenas/` | done (Antigravity, 2026-12-02) |
| [T-016b Prairie Farm arena (barns, shallow water)](T-016b-prairie-farm-arena.md) | 3.3b | `game/arenas/` | done (Antigravity, 2026-12-02) |
| [T-017a Best-of-3 `MatchController`, round rules & battle scene](T-017a-match-controller-and-battle-scene.md) | 3.4a | `game/sim/match/` | done (Antigravity, 2026-12-03) |
| [T-017b Battle HUD & Pause menu](T-017b-battle-hud-and-pause.md) | 3.4b | `game/ui/` | done (Antigravity, 2026-12-03) |
| [T-018 Waypoint AI bot (Easy / Normal / Hard)](T-018-ai-bot.md) | 3.5 | `game/sim/bot/` | done (Antigravity, 2026-12-03) |
| [T-019 `ProfileStore`, EN+PL, Title, Settings & Results](T-019-profile-i18n-and-core-menus.md) | 4.1 | `game/core/`, `game/ui/` | done (Antigravity, 2026-12-03) |
| [T-020 3D Garage, Arena Select & scene router](T-020-3d-garage-and-arena-select.md) | 4.2 | `game/ui/` | done (Antigravity, 2026-12-03) |
| [T-021 Automated README screenshots](T-021-automated-readme-screenshots.md) | 4.3 (`→ v0.3.0`) | `game/tests/`, `scripts/` | done (Antigravity, 2026-12-03; `v0.3.0`) |
| [T-022 Full 2P match integration (handshake, session tuning, full match)](T-022-full-2p-combat-sync.md) | 5.1 | `game/net/`, `game/core/net_codec_reliable.gd` | done (opencode, 2026-12-05; 2P now on the Host-chosen arena) |
| [T-023 LAN discovery + 2P Lobby UI](T-023-lan-discovery-and-2p-lobby.md) | 5.2 | `game/net/`, `game/ui/` | done (opencode, 2026-12-05; 1-tap Shared Lobby replaces the spike) |
| [T-024 Nearby production polish + adaptive degradation](T-024-nearby-production-hardening.md) | 5.3 | `android-plugin/`, `game/net/` | done (Antigravity, 2026-12-06; waiting for owner: 10-cycle 2-phone soak) |
| [T-025 Audio, haptics & `v1.0.0` release](T-025-audio-haptics-and-mvp-release.md) | 6.1 (`→ v1.0.0`) | `game/sim/` | done (Antigravity, 2026-12-06; ready to tag `v1.0.0`; waiting for owner: 2-phone sign-off) |
| [T-026a Circular Face-Cam PiP HUD (Stage 1: local face-crop)](T-026a-face-cam-local-pip.md) | 6.2 (post-MVP / optional) | `android-plugin/`, `game/ui/hud/` | done (Antigravity, 2026-12-01); owner: phone cam check |
| [T-026b Circular Face-Cam PiP HUD (Stage 2: 2P opponent stream)](T-026b-face-cam-2p-stream.md) | 6.3 (post-MVP / optional) | `game/net/`, `game/ui/hud/` | done (Antigravity, 2026-12-01); owner: 2P cam check |
| [T-027a Vehicle pack format, runtime `.glb` loader & dynamic `VehicleRegistry`](T-027a-vehicle-pack-format-and-runtime-loader.md) | 7.1 (post-MVP / vehicle packs) | `game/vehicles/`, `game/core/` | done (Claude Code, 2026-12-09) |
| [T-027b Online vehicle library: catalog, download, verify & custom cars in the Garage](T-027b-online-vehicle-library.md) | 7.2 | `game/vehicles/pack/`, `game/ui/` | done (Claude Code, 2026-12-09; waiting for owner: catalog hosting) |
| [T-027d Vehicle Library server URL + API key set in the game](T-027d-library-server-settings-in-game.md) | 7.2b | `game/vehicles/pack/`, `game/ui/` | done (Claude Code, 2026-12-09) |
| [T-027e Vehicle Library card grid + thumbnails rendered from the real model](T-027e-library-grid-and-rendered-thumbnails.md) | 7.2c | `game/ui/`, `tools/vehicle_packs/` | done (Claude Code, 2026-12-09) |
| [T-027c Vehicle packs in 2P (physics in the lobby, auto-download of the peer's car)](T-027c-vehicle-packs-in-2p.md) | 7.3 | `game/net/`, `game/vehicles/pack/` | done (Claude Code, 2026-12-25; waiting for owner: 2-phone check) |
| [T-029 Garage: rotate the car by touch + landing sound in sync on the phone](T-029-garage-touch-rotate-and-drop-sound-sync.md) | owner request | `game/ui/` | done (Claude Code, 2026-12-09) |
| [T-030 Vehicle packs: reverse lights from the model's own lamp glass](T-030-pack-reverse-lights-from-model.md) | owner request | `game/vehicles/` | done (Claude Code, 2026-12-10) |
| [T-031 Vehicle packs: turn signals blink while steering](T-031-pack-turn-signals-blink.md) | owner request | `game/vehicles/` | done (Claude Code, 2026-12-10) |
| [T-032 Arena Select: pages switched with left / right arrows](T-032-arena-select-pages.md) | owner request | `game/ui/` | done (Claude Code, 2026-12-10) |
| [T-033 Warsaw Bemowo arena (housing estate)](T-033-warsaw-bemowo-arena.md) | owner request | `game/arenas/`, `tools/assets/` | done (Claude Code, 2026-12-10) |
| [T-034 Sandbox: pick any arena and any car](T-034-sandbox-any-arena-any-car.md) | owner request | `game/arenas/sandbox/`, `game/ui/` | done (Claude Code, 2026-12-10) |
| [T-035 Warsaw: moving conveyor belt that carries cars](T-035-warsaw-conveyor-belt.md) | owner request | `game/sim/props/`, `game/arenas/` | done (Claude Code, 2026-12-10) |
| [T-036 Denser arena scenery, Warsaw car lift & parked cars, in-game credits](T-036-arena-scenery-lift-and-credits.md) | owner request | `game/arenas/`, `game/assets/`, `game/ui/` | done (Claude Code, 2026-12-10) |
| [T-037 Warsaw car lift in sync on both phones + lift-to-roof test](T-037-car-lift-2p-sync.md) | review of v1.7.0 | `game/sim/props/`, `game/net/` | done (Claude Code, 2026-12-10) |
| [T-038 Arena look: baked AO + horizon panoramas, quality preset, v1.8.0](T-038-warsaw-baked-ao-and-horizon.md) | owner request | `tools/assets/`, `game/assets/look/` | done (Claude Code, 2026-12-11) |
| [T-039 Warsaw facades: lighter weathering](T-039-warsaw-cleaner-facades.md) | owner feedback | `tools/assets/`, `game/assets/generated/warsaw_kit/` | done (Claude Code, 2026-12-11) |
| [T-040 Arena skies: painted clouds + per-arena sky colours](T-040-arena-sky-clouds.md) | owner request | `tools/assets/clouds/`, `game/assets/look/` | in progress (Claude Code, 2026-12-11) |
| [T-041 Car detail budget + render-scale study](T-041-car-budget-and-render-scale.md) | owner request | `tools/assets/roster/`, `game/vehicles/pack/`, `game/config/` | done (Claude Code, 2026-12-11) |
| [T-042 Auto render scale 0.6, pack model limit 10 MB](T-042-render-scale-and-pack-size.md) | owner request | `game/project.godot`, `game/core/`, `game/config/` | done (Claude Code, 2026-12-11) |
| [T-043 Roster cars: more detail, realistic underside](T-043-roster-car-detail.md) | owner request | `tools/assets/roster/`, `game/vehicles/prototype/` | done (Claude Code, 2026-12-11) |
| [T-044 Ibiza ST pack v10: T-043 detail on the real-car pack](T-044-ibiza-pack-detail.md) | owner request | `game/config/`, `game/tests/capture/`, server tools | done, deploy after release (Claude Code, 2026-12-11) |
| [T-045 Warsaw: grassy sledding hill by the court](T-045-warsaw-sledding-hill.md) | owner request | `game/arenas/`, `tools/assets/warsaw_kit/` | done (Claude Code, 2026-12-11) |
| [T-046 Warsaw: more realistic city panorama](T-046-warsaw-realistic-skyline.md) | owner request | `tools/assets/skyline/`, `game/assets/generated/skyline/` | done (Claude Code, 2026-12-11) |
| [T-047 Warsaw: street lamps a car can knock down](T-047-warsaw-knockable-lamps.md) | owner request | `game/sim/props/`, `tools/assets/warsaw_kit/` | done (Claude Code, 2026-12-11) |
| [T-048 Desert Canyon: destructible gas stations inside the walls](T-048-desert-destructible-gas-station.md) | owner request | `tools/assets/arena_kit/`, `game/sim/props/`, `game/arenas/desert_canyon/` | done (Claude Code, 2026-12-11) |
| [T-049 Scrapyard Ring: oil slicks (short skid)](T-049-scrapyard-oil-slicks.md) | owner request | `game/sim/props/`, `game/sim/chassis/`, `game/arenas/scrapyard_ring/` | done (Claude Code, 2026-12-11) |
| [T-050 Vehicle packs: 200k-triangle caps, smoother Ibiza panels](T-050-pack-caps-200k.md) | owner request | `game/config/`, `tools/vehicle_packs/` | done (Claude Code, 2026-12-12) |
| [T-051 Vehicle library: admin panel in the browser](T-051-vehicle-library-admin-panel.md) | owner request | `tools/vehicle_packs/` | done (Claude Code, 2026-12-12) |
| [T-052 Vehicle library: each game sees only the cars it can load](T-052-catalog-filters-by-game-caps.md) | owner request | `game/vehicles/pack/`, `tools/vehicle_packs/` | done (Claude Code, 2026-12-12) |
| [T-053 Drone Crate: the car turns into a low-flying hover drone](T-053-drone-crate-hover-mode.md) | owner request | `game/sim/chassis/`, `game/sim/pickups/`, `game/vehicles/prototype/` | done (Claude Code, 2026-12-12; waiting for owner: phone feel check) |
| [T-054 Mission Mode engine: read the task, drive it, learn](T-054-math-gate-learning-mode.md) | owner request | `game/missions/`, `game/ui/` | done (Claude Code + Antigravity, 2026-12-13) |
| [T-055 Education Town: a big arena built for missions](T-055-education-town-arena.md) | owner request | `game/arenas/` | done (Antigravity, 2026-12-13; waiting for owner: phone FPS check) |
| [T-056a Arena pack format, runtime loader & dynamic `ArenaRegistry`](T-056a-arena-pack-format-and-runtime-loader.md) | owner request | `game/arenas/pack/`, `game/arenas/` | done (Antigravity, 2026-12-13) |
| [T-056b Online Arena Library: server catalog, admin tab & in-game browser](T-056b-online-arena-library-and-server.md) | owner request | `game/arenas/pack/`, `game/ui/`, `tools/vehicle_packs/` | ready |
| [T-057 Frost Pass: winter mountain arena with a frozen lake](T-057-frost-pass-winter-arena.md) | owner request | `game/arenas/`, `game/sim/`, `tools/assets/alpine_kit/` | done (Claude Code, 2026-12-24; waiting for owner: phone FPS and ice feel check) |
| [T-058 Frost Pass: the train](T-058-frost-pass-train.md) | owner request | `game/sim/props/`, `game/sim/bot/`, `game/arenas/frost_pass/` | done (Claude Code, 2026-12-24; waiting for owner: phone FPS and feel check) |
| [T-059 Two players together against bots (2P co-op)](T-059-two-players-vs-bots.md) | owner request | `game/sim/match/`, `game/net/`, `game/ui/` | done (Claude Code, 2026-12-25; waiting for owner: 2-phone check) |
| [T-060 Paradise Island: tropical arena with a realistic sea](T-060-paradise-island-arena.md) | owner request | `game/arenas/`, `game/assets/look/`, `tools/assets/island_kit/` | done (Claude Code, 2026-12-25; waiting for owner: phone FPS and look check) |
| [T-061 Fewer draw calls, same picture](T-061-fewer-draw-calls.md) | owner request | `game/sim/props/`, `game/sim/pickups/`, `game/sim/vfx/`, `game/vehicles/prototype/` | done (Claude Code, 2026-12-25; waiting for owner: phone FPS check) |
| [T-062 Paradise Island look fixes](T-062-paradise-island-look.md) | owner request | `game/assets/look/`, `game/sim/props/ocean.gd`, `game/arenas/prefabs/` | done (Claude Code, 2026-12-26; waiting for owner: phone look and FPS check) |
| [T-063 Solo tournament: five fights and a boss](T-063-solo-tournament.md) | owner request | `game/ui/`, `game/core/` | done (Claude Code, 2026-12-26; waiting for owner: difficulty check on a phone) |
| [T-064 Vivid colours, sharp ground](T-064-vivid-colours-sharp-ground.md) | owner request | `game/assets/look/`, `game/arenas/arena_decor.gd`, `tools/assets/textures/` | done (Claude Code, 2026-12-27; waiting for owner: phone look and FPS check) |
| [T-066 Compressed model textures](T-066-compressed-model-textures.md) | owner request | `game/assets/**/*.import`, `game/tests/unit/` | done (Claude Code, 2026-12-27; waiting for owner: phone FPS check) |
| [T-067 Combat feel: hits, blasts, sound](T-067-combat-feel.md) | owner request | `game/sim/`, `game/ui/hud/` | done (Claude Code, 2026-12-27; waiting for owner: phone listening and look check) |
| [T-068 Graphics settings](T-068-graphics-settings.md) | owner request | `game/core/graphics_options.gd`, `game/ui/graphics_panel.gd`, `game/ui/settings_screen.gd` | done (Claude Code, 2026-12-27; waiting for owner: phone check) |
| [T-069 Cheaper contact shadow under cars](T-069-cheaper-contact-shadow.md) | owner request | `game/assets/look/`, `game/ui/garage_screen.gd` | done (Claude Code, 2026-12-29; waiting for owner: phone FPS check) |
| [T-028a Chassis type registry & N-wheel suspension (no behaviour change)](T-028a-chassis-types-and-n-wheel-suspension.md) | 7.4 | `game/sim/chassis/` | queued (after T-027a) |
| [T-028b First new chassis type (hover / tank / motorbike)](T-028b-first-new-chassis-type.md) | 7.5 | `game/sim/chassis/` | queued (after T-028a); waiting for owner: which type |

Statuses: `ready` (start now; at most one) · `queued (after T-xxx)` · `in progress` ·
`blocked: reason` · `waiting for owner: what` · `done` (the commit is found with
`git log --grep "T-XXX"`; no hash is written, so marking done never needs a second commit).

## Brief Template

```markdown
# T-XXX — Title

- **Status:** queued (after T-YYY)
- **Read first (context budget):** 3–6 files (prefer subsystem `AGENTS.md` Public API sections)
- **Touch ONLY:** explicit file/folder list (+ shared files, ADR 0008)

## Goal
One paragraph.

## Requirements
1. Numbered, testable items.

## Done when
- `./scripts/verify.sh` (or `--quick`) green + concrete observable result.
```
