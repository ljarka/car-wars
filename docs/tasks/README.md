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
  `net_codec.gd`, touched `AGENTS.md`, this README, `STATUS.md`) do not count toward the 1–2 code
  subsystem limit; shared files are append-only.
- **Numbers:** gameplay numbers go into `game/config/default_tuning.json` + `tuning_schema.json`,
  never hard-coded (from T-004 on).
- **Authority:** from T-006 on, every gameplay mutation is guarded by `Authority.is_authority` and
  announced as a sim event; feature tasks extend `tests/sim/test_net_loopback.gd`
  ([ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md)).
- **Generated files:** commit the `.uid` / `.import` files Godot creates for new resources.
- **Owner-dependent steps** (phone playtest, GitHub secrets, asset downloads): mark the step
  `waiting for owner: <what>` in the brief and in [STATUS.md](../STATUS.md), and continue with the
  next task when the rest is done.
- **Nearby gate (T-009):** if the owner probe is pending, mark only the probe step
  `waiting for owner` and continue on the **LAN-first** track (T-010+). Do not treat Nearby as
  accepted and do not close the go/no-go gate until the owner report exists.

| Task | Phase / Release | Touches (code subsystems) | Status |
|---|---|---|---|
| [T-001 Pinned Godot, Jolt, strict typing, scene test runner & `check-boundaries.sh`](T-001-godot-project-and-boundaries.md) | 0.1 | `game/` skeleton, `scripts/` | **ready** |
| [T-002 Kenney kits, Kotlin v2 plugin stub, Gradle env & APK export](T-002-assets-plugin-stub-and-apk.md) | 0.2 | `game/assets/`, `android-plugin/` (+ `addons/`, `platform/`) | queued (after T-001) |
| [T-003 GitHub Actions `ci.yml` + signed `release.yml` for Obtainium](T-003-github-actions-and-obtainium.md) | 0.3 | `.github/workflows/`, `scripts/` | queued (after T-002) |
| [T-004a `TuningConfig`, clocks (`SimClock`/`RealClock`), throttle & boost meter](T-004a-tuning-config-clocks-and-throttle.md) | 1.1a | `game/config/`, `game/core/` | queued (after T-003) |
| [T-004b Split raycast chassis & slow-mo-safe chase cam](T-004b-raycast-chassis-and-chase-cam.md) | 1.1b | `game/sim/` | queued (after T-004a) |
| [T-005 Tilt steering, touch zones, gestures, orientation lock & haptics](T-005-camera-gyro-and-gestures.md) | 1.2 | `game/core/`, `game/input/` (+ `game/sim/haptics_director.gd`) | queued (after T-004b) |
| [T-006 `Authority` + sim events, `FlightRecorder`, `DBG` overlay & `COPY FOR AI`](T-006-flight-recorder-and-debug-overlay.md) | 1.3 | `game/core/`, `game/ui/` (+ `game/sim/authority.gd`) | queued (after T-005) |
| [T-007 Prototype car, sandbox arena & live `TUNE` panel](T-007-live-tuning-panel-and-json-patch.md) | 1.4 (`→ v0.1.0`) | scene assembly (`vehicles/prototype`, `arenas/`), `game/ui/` | queued (after T-006) |
| [T-008 2P driving spike: transports, codec, input queue & Guest prediction](T-008-2p-driving-spike-lan.md) | 1b.1 | `game/net/`, `game/core/` | queued (after T-007) |
| [T-009 Minimal Nearby path + critical hardening + RTT probe (go/no-go)](T-009-nearby-minimal-and-rtt-probe.md) | 1b.2 (`→ v0.1.1`) | `android-plugin/`, `game/net/` | queued (after T-008) |
| [T-010 Dual weapon slots, `WeaponRegistry`, crates, Auto-Cannon & Mine](T-010-weapon-registry-crates-and-base-weapons.md) | 2.1 | `game/sim/`, `game/core/aim_assist.gd` | queued (after T-009 implementation) |
| [T-011 Sky Mortar, Homing Missile & Rocket Salvo](T-011-sky-mortar-and-guided-rockets.md) | 2.2 | `game/sim/weapons/` | queued (after T-010) |
| [T-012 Debris explosions, hull damage & `SlowMoDirector`](T-012-debris-explosions-and-burnout-slowmo.md) | 2.3 | `game/sim/` | queued (after T-011) |
| [T-013 `VehicleRegistry`, Golden Crate & Crusher Compactor](T-013-vehicle-registry-and-crusher-garbage-truck.md) | 2.4 (`→ v0.2.0`) | `game/vehicles/`, `game/sim/specials/` | queued (after T-012) |
| [T-014 Interceptor, Bruiser, Viper & Specials](T-014-interceptor-bruiser-and-viper.md) | 3.1 | `game/vehicles/`, `game/sim/specials/` | queued (after T-013) |
| [T-015 Arena builder, static props, `ArenaRegistry` & Desert Canyon](T-015-arena-builder-props-and-desert-canyon.md) | 3.2 | `game/sim/props/`, `game/arenas/` | queued (after T-014) |
| [T-016 Scrapyard Ring & Rooftop Helipad](T-016-scrapyard-and-rooftop-arenas.md) | 3.3 | `game/arenas/` | queued (after T-015) |
| [T-017 Best-of-3 `MatchController`, Pause & Battle HUD](T-017-match-controller-pause-and-battle-hud.md) | 3.4 | `game/sim/`, `game/ui/` | queued (after T-016) |
| [T-018 Waypoint AI bot (Easy / Normal / Hard)](T-018-ai-bot.md) | 3.5 | `game/sim/bot/` | queued (after T-017) |
| [T-019 `ProfileStore`, EN+PL, Title, Settings & Results](T-019-profile-i18n-and-core-menus.md) | 4.1 | `game/core/`, `game/ui/` | queued (after T-018) |
| [T-020 3D Garage, Arena Select & scene router](T-020-3d-garage-and-arena-select.md) | 4.2 | `game/ui/` | queued (after T-019) |
| [T-021 Automated README screenshots](T-021-automated-readme-screenshots.md) | 4.3 (`→ v0.3.0`) | `game/tests/`, `scripts/` | queued (after T-020) |
| [T-022 Full 2P combat integration](T-022-full-2p-combat-sync.md) | 5.1 | `game/net/`, `game/core/net_codec.gd` | queued (after T-021) |
| [T-023 LAN discovery + 2P Lobby UI](T-023-lan-discovery-and-2p-lobby.md) | 5.2 | `game/net/`, `game/ui/` | queued (after T-022) |
| [T-024 Nearby production polish](T-024-nearby-production-hardening.md) | 5.3 | `android-plugin/`, `game/net/` | queued (after T-023) |
| [T-025 Audio, haptics & `v1.0.0` release](T-025-audio-haptics-and-mvp-release.md) | 6.1 (`→ v1.0.0`) | `game/sim/` | queued (after T-024) |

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
