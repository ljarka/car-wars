# Architecture Decision Records

One decision per file: why the project is built the way it is. Read the ADRs touching an area
**before** changing it. Never silently contradict an accepted ADR — write a new ADR that supersedes
it. (Pre-implementation corrections from the 2026-11-29 reviews are marked "revised" / "pass 4" in
the ADR's status line.)

| ADR | Title | Status |
|---|---|---|
| [0001](0001-godot4-text-first-engine.md) | Godot 4 (exact pin), typed GDScript, plain-text scenes, committed `.uid`/`.import` | Accepted (amended by 0013, 0014) |
| [0002](0002-arcade-raycast-rigidbody-physics.md) | Arcade `RigidBody3D` + 4-ray suspension; time-scale, raycast, collision-layer & ram rules | Accepted (revised; amended by 0023) |
| [0003](0003-cc0-glb-and-audio-kits.md) | CC0 `.glb` 3D kits & CC0 `.ogg` audio (Kenney) + visible weapon mounts | Accepted (amended by 0022) |
| [0004](0004-dual-transport-nearby-and-enet.md) | Dual-transport wireless 2P (`Nearby` + `LAN`) & host-authoritative sync | Accepted (amended by 0012, 0015) |
| [0005](0005-gyro-gestures-and-dual-weapon-slots.md) | Tilt steering, swipe state machine & dual weapon slots | Accepted (amended by 0011) |
| [0006](0006-headless-verify-and-subsystem-boundaries.md) | Strict typing, boundaries, reliable headless `verify.sh` (scene runner, `--fixed-fps`, tiers) | Accepted (amended by 0013) |
| [0007](0007-ai-flight-recorder-and-screenshots.md) | Flight Recorder (`COPY FOR AI`), pullable report storage & automated screenshots | Accepted (amended by 0013) |
| [0008](0008-context-hygiene-and-plugin-registries.md) | Context hygiene, size caps, blob rule, shared files, Public API sections, registries | Accepted (revised) |
| [0009](0009-live-tuning-panel-and-json-patch.md) | `TuningConfig` with `sim`/`local` scopes, JSON schema, defaults hash & `TUNE` panel | Accepted (revised) |
| [0010](0010-github-actions-releases-and-obtainium.md) | GitHub Actions signed releases, semver version codes, debug package & Obtainium | Accepted (revised) |
| [0011](0011-touch-zones-and-gravity-tilt.md) | Touch zones (left = throttle, right = fire) & gravity-first tilt steering | Accepted |
| [0012](0012-netcode-prediction-clocks-and-early-spike.md) | Guest prediction, per-tick input batches, explicit sim/real clocks & early 2P spike | Accepted |
| [0013](0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md) | Pinned Godot version, Jolt physics, Android Gradle build & windowed screenshot capture | Accepted |
| [0014](0014-godot-v2-android-plugin-and-gradle-build.md) | Godot v2 Android plugin packaging, version alignment & headless export prerequisites | Accepted |
| [0015](0015-authority-and-sim-events-from-day-one.md) | Authority model & sim event bus from day one | Accepted |
| [0016](0016-visual-identity-and-look-dev-gate.md) | Visual identity: shared look, juice budget, CC0 sources & owner-approved look target | Accepted |
| [0017](0017-prairie-farm-arena-water-and-drive-through-buildings.md) | Prairie Farm arena, shallow water & drive-through buildings | Accepted |
| [0018](0018-throttle-slider-and-analog-throttle.md) | Throttle slider, analog throttle lever, stick (tilt off) & tilt gauge | Accepted |
| [0019](0019-look-around-camera-while-stopped.md) | Look-around camera while stopped (drag to orbit, ease back once moving) | Accepted |
| [0020](0020-face-cam-pip-hud.md) | Circular Face-Cam PiP HUD (local face-crop & 2P opponent stream) | Accepted |
| [0021](0021-nearby-go-decision-gate-1.md) | Go/no-go gate 1: keep Nearby Connections as the 2P transport | Accepted |
| [0022](0022-elevenlabs-audio-and-music-pipeline.md) | ElevenLabs API for SFX (per-car engines, weapons, impacts, suspension, Specials) & arena music | Accepted |
| [0023](0023-vehicle-packs-and-chassis-types.md) | Vehicle packs (data-only: model + physics), 2P physics in the lobby & built-in chassis types | Accepted |
| [0024](0024-godot-4-8-upgrade.md) | Engine upgrade to Godot 4.8 | Proposed |
| [0025](0025-ios-solo-build.md) | iPhone solo build: preset, signing script, orientation | Accepted |
| [0026](0026-ios-lan-discovery-by-unicast-probe.md) | LAN discovery by unicast probe (iPhone 2P) | Accepted |

## Template

```markdown
# NNNN — Title

- Status: Proposed | Accepted | Superseded by NNNN
- Date: YYYY-MM-DD

## Context
What forces the decision; constraints and alternatives considered.

## Decision
What we do.

## Consequences
What gets easier/harder; rules agents must follow.

## How to verify it still holds
Command, test, or check that proves the decision is enforced.
```
