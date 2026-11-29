# Task Queue

**If you are an agent without a specific request from the owner: take the task below whose status
is exactly `ready` (at most one), read ONLY the files listed in its `Read first (context budget)`
header, and implement it.** Keep every `.gd`/`.kt` ≤ 300 lines and `.tscn`/`.tres` ≤ 250 lines
([ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md)).

## Rules

- **Briefs are living documents.** Before implementing, re-check the brief against what earlier
  tasks actually built (file names, APIs) and fix it first if it drifted. New tasks use the
  template below (≤ 40 lines).
- **Subsystem count:** `game/config/` (data) and `game/tests/` do not count toward the 1–2 code
  subsystem limit.
- **Numbers:** gameplay numbers go into `game/config/default_tuning.json`, never hard-coded
  (from T-004 on).
- **Owner-dependent steps** (phone playtest, GitHub secrets, asset downloads): mark the step
  `waiting for owner: <what>` in the brief and in [STATUS.md](../STATUS.md), and continue with the
  next task when the rest is done.

| Task | Phase / Release | Touches (code subsystems) | Status |
|---|---|---|---|
| [T-001 Pinned Godot 4 CLI, Jolt, strict typing, `run_tests.gd` & `check-boundaries.sh`](T-001-godot-project-and-boundaries.md) | 0.1 | `game/`, `scripts/` | **ready** |
| [T-002 CC0 Kenney kits, Kotlin plugin stub, Gradle build & APK export](T-002-assets-plugin-stub-and-apk.md) | 0.2 | `game/assets/`, `android-plugin/` | queued (after T-001) |
| [T-003 GitHub Actions `ci.yml` + signed `release.yml` for Obtainium](T-003-github-actions-and-obtainium.md) | 0.3 | `.github/workflows/`, `scripts/` | queued (after T-002) |
| [T-004 `TuningConfig`, clocks, raycast chassis, throttle & chase cam](T-004-tuning-config-and-chassis-physics.md) | 1.1 | `game/core/`, `game/sim/` | queued (after T-003) |
| [T-005 Tilt steering, touch zones, gestures & haptics](T-005-camera-gyro-and-gestures.md) | 1.2 | `game/core/`, `game/input/` (+ `game/sim/haptics_director.gd`) | queued (after T-004) |
| [T-006 `FlightRecorder`, `DBG` overlay & `COPY FOR AI`](T-006-flight-recorder-and-debug-overlay.md) | 1.3 | `game/core/`, `game/ui/` | queued (after T-005) |
| [T-007 Live `TUNE` panel + sandbox arena](T-007-live-tuning-panel-and-json-patch.md) | 1.4 (`→ v0.1.0`) | `game/ui/`, `game/arenas/sandbox/` | queued (after T-006) |
| [T-008 2P driving spike: transports, codec & Guest prediction](T-008-2p-driving-spike-lan.md) | 1b.1 | `game/net/`, `game/core/` | queued (after T-007) |
| [T-009 Minimal Nearby plugin + RTT probe (go/no-go)](T-009-nearby-minimal-and-rtt-probe.md) | 1b.2 (`→ v0.1.1`) | `android-plugin/`, `game/net/` | queued (after T-008) |
| [T-010 Dual weapon slots, `WeaponRegistry`, crates, Auto-Cannon & Mine](T-010-weapon-registry-crates-and-base-weapons.md) | 2.1 | `game/sim/` | queued (after T-009) |
| [T-011 Sky Mortar, Homing Missile & Rocket Salvo](T-011-sky-mortar-and-guided-rockets.md) | 2.2 | `game/sim/weapons/` | queued (after T-010) |
| [T-012 Debris explosions, hull damage & `SlowMoDirector`](T-012-debris-explosions-and-burnout-slowmo.md) | 2.3 | `game/sim/` | queued (after T-011) |
| [T-013 `VehicleRegistry`, Golden Crate & Crusher Compactor](T-013-vehicle-registry-and-crusher-garbage-truck.md) | 2.4 (`→ v0.2.0`) | `game/vehicles/`, `game/sim/specials/` | queued (after T-012) |
| [T-014 Interceptor, Bruiser, Viper & Specials](T-014-interceptor-bruiser-and-viper.md) | 3.1 | `game/vehicles/`, `game/sim/specials/` | queued (after T-013) |
| [T-015 Arena builder, props, `ArenaRegistry` & Desert Canyon](T-015-arena-builder-props-and-desert-canyon.md) | 3.2 | `game/sim/props/`, `game/arenas/` | queued (after T-014) |
| [T-016 Scrapyard Ring & Rooftop Helipad](T-016-scrapyard-and-rooftop-arenas.md) | 3.3 | `game/arenas/` | queued (after T-015) |
| [T-017 Best-of-3 `MatchController`, AI bot & threat HUD](T-017-best-of-3-bot-and-battle-hud.md) | 3.4 | `game/sim/`, `game/ui/` | queued (after T-016) |
| [T-018 `ProfileStore`, EN+PL, Title, Settings & Results](T-018-profile-i18n-and-core-menus.md) | 4.1 | `game/core/`, `game/ui/` | queued (after T-017) |
| [T-019 3D Garage & Arena Select](T-019-3d-garage-and-arena-select.md) | 4.2 | `game/ui/` | queued (after T-018) |
| [T-020 Automated README screenshots](T-020-automated-readme-screenshots.md) | 4.3 (`→ v0.3.0`) | `game/tests/`, `scripts/` | queued (after T-019) |
| [T-021 Full 2P combat sync](T-021-full-2p-combat-sync.md) | 5.1 | `game/net/`, `game/sim/` | queued (after T-020) |
| [T-022 LAN discovery + 2P Lobby UI](T-022-lan-discovery-and-2p-lobby.md) | 5.2 | `game/net/`, `game/ui/` | queued (after T-021) |
| [T-023 Nearby production hardening](T-023-nearby-production-hardening.md) | 5.3 | `android-plugin/`, `game/net/` | queued (after T-022) |
| [T-024 Audio, haptics & `v1.0.0` release](T-024-audio-haptics-and-mvp-release.md) | 6.1 (`→ v1.0.0`) | `game/sim/`, `game/ui/` | queued (after T-023) |

Statuses: `ready` (start now; at most one) · `queued (after T-xxx)` · `in progress` ·
`blocked: reason` · `waiting for owner: what` · `done (<commit-hash>)`.

## Brief Template

```markdown
# T-XXX — Title

- **Status:** queued (after T-YYY)
- **Read first (context budget):** 3–6 files
- **Touch ONLY:** explicit file/folder list

## Goal
One paragraph.

## Requirements
1. Numbered, testable items.

## Done when
- `./scripts/verify.sh` (or `--quick`) green + concrete observable result.
```
