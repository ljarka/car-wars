# 0012 — Guest Prediction, Robust Input Packets, Explicit Clocks & Early 2P Spike

- Status: Accepted (amends 0004)
- Date: 2026-11-29

## Context

ADR 0004 specified host-authoritative sync with 30 Hz inputs and a 40 ms interpolation buffer and
estimated Guest latency at 15–20 ms. Realistically the Guest's own car would react
`~100–200 ms` late (send interval + one-way latency + snapshot interval + buffer), Nearby links that
stay on Bluetooth reach `40–120 ms` RTT with spikes, and Nearby `BYTES` payloads are always reliable
and ordered. One-shot actions encoded as bits in unreliable input packets can be lost. Slow-mo via
`Engine.time_scale` also scales timers, which would distort network timeouts and gesture windows.
Finally, the roadmap put 2P — the mission's primary value — at the very end.

## Decision

1. **Guest predicts its own car** with the same `chassis_physics.gd`, keeps an input-seq history,
   and softly corrects against Host state using `last_input_seq` from each snapshot (no rollback);
   hard snap above `4 m` error or on respawn/compactor/round start. Opponent is interpolated with a
   `100 ms` playout buffer (extrapolate ≤ `150 ms`).
2. **Input packets** (12 B) carry one-shot actions as wrapping **counters** (`boost_counter`,
   `special_counter`) instead of bits; input rate `60 Hz` default (tunable, min `30`).
3. **Explicit clocks:** gameplay rules run on scaled `SimClock`; gesture windows, slow-mo
   durations/cooldown, network rates, buffers, and timeouts run on unscaled `RealClock`.
4. **Early spike:** T-008 (LAN driving sync with prediction) and T-009 (minimal Nearby + RTT probe)
   come right after `v0.1.0`, ending in a go/no-go ADR before combat is built.
5. Snapshot fields sized for real content: `u64` props bitmask (≤ 48 props), `u16` pickups bitmask.

## Consequences

- Guest steering feels local; collisions/damage remain Host-authoritative (small visible
  corrections after rams are accepted).
- The riskiest assumption is tested at ~25–50 h into the project instead of ~120+ h.

## How to verify it still holds

- `test_net_loopback.gd`: at `80 ms` RTT / `20 ms` jitter / `5%` drop the predicted Guest car stays
  within `1.5 m` of Host state on average and no boost/special counter increment is lost.
