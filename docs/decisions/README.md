# Architecture Decision Records

One decision per file: why the project is built the way it is. Read the ADRs touching an area
**before** changing it. Never silently contradict an accepted ADR — write a new ADR that supersedes it.

| ADR | Title | Status |
|---|---|---|
| [0001](0001-godot4-text-first-engine.md) | Godot 4 (statically typed GDScript + plain-text `.tscn`/`.tres`) + Kotlin Android plugin | Accepted (amended by 0013) |
| [0002](0002-arcade-raycast-rigidbody-physics.md) | Arcade `RigidBody3D` + 4-raycast suspension physics & headless simulation tests | Accepted |
| [0003](0003-cc0-glb-and-audio-kits.md) | CC0 `.glb` 3D kits & CC0 `.ogg` audio (Kenney) + visible weapon mounts | Accepted |
| [0004](0004-dual-transport-nearby-and-enet.md) | Dual-transport wireless 2P (`NearbyMatchTransport` + `LanMatchTransport`) & host-authoritative sync | Accepted (amended by 0012) |
| [0005](0005-gyro-gestures-and-dual-weapon-slots.md) | Landscape gyro steering (`TYPE_GAME_ROTATION_VECTOR`), swipe state machine & dual weapon slots | Accepted (amended by 0011) |
| [0006](0006-headless-verify-and-subsystem-boundaries.md) | Strict GDScript typing, subsystem boundaries, and headless `./scripts/verify.sh` | Accepted (amended by 0013) |
| [0007](0007-ai-flight-recorder-and-screenshots.md) | In-game AI Flight Recorder (`Copy for AI`) & automated `README.md` screenshots | Accepted (amended by 0013) |
| [0008](0008-context-hygiene-and-plugin-registries.md) | AI context hygiene, hard file-size limits (`.gd` ≤ 300, `.tscn` ≤ 250) & plug-in registries | Accepted |
| [0009](0009-live-tuning-panel-and-json-patch.md) | Data-driven `TuningConfig` & in-game Live Tuning Panel (`COPY DIFF JSON`) | Accepted |
| [0010](0010-github-actions-releases-and-obtainium.md) | GitHub Actions signed releases & Obtainium distribution (like *Picfort*) | Accepted |
| [0011](0011-touch-zones-and-gravity-tilt.md) | Touch zones (left = throttle gestures, right = fire) & gravity-first tilt steering | Accepted |
| [0012](0012-netcode-prediction-clocks-and-early-spike.md) | Guest prediction, counter-based input packets, explicit sim/real clocks & early 2P spike | Accepted |
| [0013](0013-pinned-toolchain-jolt-gradle-and-windowed-captures.md) | Pinned Godot version, Jolt physics, Android Gradle build & windowed screenshot capture | Accepted |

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
