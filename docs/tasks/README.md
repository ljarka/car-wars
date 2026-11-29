# Task Queue

**If you are an agent without a specific request from the owner: take the task below whose status
is exactly `ready` (at most one), read ONLY the files listed in its `Read first (context budget)`
header, and implement it.** Keep every `.gd`/`.kt` ≤ 300 lines and `.tscn`/`.tres` ≤ 250 lines
([ADR 0008](../decisions/0008-context-hygiene-and-plugin-registries.md)).

## Rules

- **Missing brief?** Tasks marked *(brief: to write)* have no file yet. Before implementing, write
  `T-XXX-<slug>.md` from [specs/roadmap.md](../../specs/roadmap.md) and the relevant spec sections,
  using the template below (≤ 40 lines), so it reflects what earlier tasks actually built.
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
| [T-004 `TuningConfig`, clocks, raycast `chassis_physics.gd` & throttle](T-004-tuning-config-and-chassis-physics.md) | 1.1 | `game/core/`, `game/sim/` | queued (after T-003) |
| [T-005 Chase cam, tilt steering, touch zones & gestures](T-005-camera-gyro-and-gestures.md) | 1.2 | `game/core/`, `game/input/` | queued (after T-004) |
| [T-006 `FlightRecorder`, `DBG` overlay & `COPY FOR AI`](T-006-flight-recorder-and-debug-overlay.md) | 1.3 | `game/core/`, `game/ui/` | queued (after T-005) |
| [T-007 Live `TUNE` panel + test arena](T-007-live-tuning-panel-and-json-patch.md) | 1.4 (`→ v0.1.0`) | `game/ui/` | queued (after T-006) |
| [T-008 2P driving spike: transports, codec & Guest prediction](T-008-2p-driving-spike-lan.md) | 1b.1 | `game/net/`, `game/core/` | queued (after T-007) |
| [T-009 Minimal Nearby plugin + RTT probe (go/no-go)](T-009-nearby-minimal-and-rtt-probe.md) | 1b.2 (`→ v0.1.1`) | `android-plugin/`, `game/net/` | queued (after T-008) |
| [T-010 Dual weapon slots, `WeaponRegistry`, crates, Auto-Cannon & Mine](T-010-weapon-registry-crates-and-base-weapons.md) | 2.1 | `game/sim/` | queued (after T-009) |
| T-011 Sky Mortar, Homing Missile & Rocket Salvo *(brief: to write)* | 2.2 | `game/sim/weapons/` | queued (after T-010) |
| T-012 Debris explosions, hull damage & `SlowMoDirector` *(brief: to write)* | 2.3 | `game/sim/` | queued (after T-011) |
| T-013 `VehicleRegistry`, Golden Crate & Crusher Compactor *(brief: to write)* | 2.4 (`→ v0.2.0`) | `game/vehicles/`, `game/sim/specials/` | queued (after T-012) |
| T-014 Interceptor, Bruiser, Viper & Specials *(brief: to write)* | 3.1 | `game/vehicles/`, `game/sim/specials/` | queued (after T-013) |
| T-015 Arena builder, props, `ArenaRegistry` & Desert Canyon *(brief: to write)* | 3.2 | `game/sim/props/`, `game/arenas/` | queued (after T-014) |
| T-016 Scrapyard Ring & Rooftop Helipad *(brief: to write)* | 3.3 | `game/arenas/` | queued (after T-015) |
| T-017 Best-of-3 `MatchController`, AI bot & threat HUD *(brief: to write)* | 3.4 | `game/sim/`, `game/ui/` | queued (after T-016) |
| T-018 `ProfileStore`, EN+PL, Title, Settings & Results *(brief: to write)* | 4.1 | `game/core/`, `game/ui/` | queued (after T-017) |
| T-019 3D Garage & Arena Select *(brief: to write)* | 4.2 | `game/ui/` | queued (after T-018) |
| T-020 Automated README screenshots *(brief: to write)* | 4.3 (`→ v0.3.0`) | `game/tests/`, `scripts/` | queued (after T-019) |
| T-021 Full 2P combat sync *(brief: to write)* | 5.1 | `game/net/`, `game/sim/` | queued (after T-020) |
| T-022 LAN discovery + 2P Lobby UI *(brief: to write)* | 5.2 | `game/net/`, `game/ui/` | queued (after T-021) |
| T-023 Nearby production hardening *(brief: to write)* | 5.3 | `android-plugin/`, `game/net/` | queued (after T-022) |
| T-024 Audio, haptics & `v1.0.0` release *(brief: to write)* | 6.1 (`→ v1.0.0`) | `game/sim/`, `game/ui/` | queued (after T-023) |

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
