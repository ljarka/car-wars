# T-008b — Host/Guest Sessions, Guest Prediction, Authority-Follow & Interpolation (Loopback)

- **Status:** done (Antigravity, 2026-11-30)
- **Read first (context budget):** [specs/networking.md](../../specs/networking.md) (§3, §4.2 replication hooks), [ADR 0012](../decisions/0012-netcode-prediction-clocks-and-early-spike.md), [ADR 0002](../decisions/0002-arcade-raycast-rigidbody-physics.md) (items 3, 9), `game/net/AGENTS.md`, `game/sim/AGENTS.md` (`Authority`), `game/sim/chassis/AGENTS.md`, `game/arenas/AGENTS.md` (sandbox API)
- **Touch ONLY:** `game/net/host_session.gd`, `game/net/guest_session.gd`, `game/net/guest_prediction.gd`, `game/net/snapshot_interpolator.gd`, `game/net/position_history.gd`, `game/tests/support/loopback_harness.gd`, `game/tests/sim/test_loopback_driving.gd`, shared files (`net.*` keys)
- **Subsystems:** `net/` (+ test harness)

## Goal
Answer early, in a headless test: *does Guest driving hold together with host-authoritative
physics — including knockbacks, rams and slow-mo?*

## Requirements
1. `host_session.gd`: `Authority.is_authority = true`, spike `match_id` (`1`) until `match_start`
   exists, forwards every `Authority.sim_event` as a reliable `combat_event`, drives the second car
   (`AUTHORITATIVE`) from `host_input_queue`, builds snapshots with `Authority.collect_snapshot`
   (own writer: both cars) at `30 Hz` real time, sets `external_impulse` for
   `net.impulse_flag_ticks` whenever `apply_external_impulse(slot, …)` is used, installs
   `position_history.gd` as the `Authority.rewound_position` provider.
2. `guest_session.gd`: `is_authority = false`; re-emits received events (stale `event_seq`
   dropped; world events delayed to the interpolation playhead by `sim_tick`, own-car events
   immediate); own car `PREDICTED`, opponent `PUPPET`; calls `Authority.apply_snapshot`; RTT from
   the input echo.
3. `guest_prediction.gd`: history ring, blend via `chassis.queue_correction`, **authority-follow**
   (flag or velocity error → extrapolated Host state), raised blend around slow-mo, hard-snap rules
   (networking §3.2 items 2–5).
4. `snapshot_interpolator.gd`: `100 ms` playout keyed by `sim_tick`, extrapolate ≤ `150 ms`.
5. `loopback_harness.gd`: builds Host + Guest sandbox worlds in one process over lossy loopback;
   reused by every later `test_loopback_<feature>.gd`.
6. `test_loopback_driving.gd` (`--fixed-fps 60`; `80 ms` RTT, `20 ms` jitter, `5%` drop; send rates
   `60` and `30 Hz`): 10 s scripted driving → avg error `< 1.5 m`, no input gaps after warm-up,
   every boost counter applied once; Host-applied `12 m/s` knockback + launch → re-converged
   (`< 0.5 m`) within `300 ms`; head-on and side ram → same bound; a `0.35x` slow-mo window →
   error stays `< 2 m` and returns below `0.5 m`. Print measured values; keep margin (ADR 0006).

## Done when
- `./scripts/verify.sh` green. If the knockback/ram bounds cannot be met, stop and record the
  finding in an ADR (options: short input replay for own car, larger flag window) before T-008c.
