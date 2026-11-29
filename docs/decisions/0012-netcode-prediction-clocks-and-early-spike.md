# 0012 — Guest Prediction, Per-Tick Input Batches, Explicit Clocks & Early 2P Spike

- Status: Accepted (amends 0004; revised 2026-11-29: per-tick batched inputs, Host input queue, input
  ownership; pass 4: time-scale model corrected, authority-follow for Host impulses, slow-mo blend,
  input redundancy by send rate, RTT from input echo, combat slice moved early)
- Date: 2026-11-29

## Context

ADR 0004 specified host-authoritative sync with 30 Hz inputs and a 40 ms interpolation buffer and
estimated Guest latency at 15–20 ms. Realistically the Guest's own car would react
`~100–200 ms` late (send interval + one-way latency + snapshot interval + buffer), Nearby links that
stay on Bluetooth reach `40–120 ms` RTT with spikes, and Nearby `BYTES` payloads are always reliable
and ordered. One-shot actions encoded as bits in unreliable input packets can be lost. Sending one
input per packet at 30 Hz while simulating 60 ticks/s would silently drop every second input.
Slow-mo via `Engine.time_scale` also scales timers, which would distort network timeouts and gesture
windows. Finally, the roadmap put 2P — the mission's primary value — at the very end.

## Decision

1. **Guest predicts its own car** with the same `chassis_physics.gd` and the same session tuning
   (ADR 0009), one input per physics tick, keeping a history ring buffer `seq → state`
   (`net.prediction_history`). Each snapshot carries `u32 snapshot_seq`, `u32 sim_tick`, and
   `last_input_seq`; Guest compares Host's state of its car with its own history entry for that seq
   and blends the error into the current state (`net.prediction_blend`, no rollback), applied via
   `chassis.queue_correction` inside `_integrate_forces` (ADR 0002 item 9). **Hard snap**
   (+ `reset_physics_interpolation()`) above `net.prediction_snap_m` (`4 m`) or on respawn and round
   start. During a Compactor grab the victim is a `PUPPET` attached to the locally shown Crusher —
   driven strictly by snapshot `status_flags` bit 5 (`grabbed_in_compactor`) as the single source of
   truth. Opponent is interpolated with a `100 ms` playout buffer keyed by `sim_tick`
   (ordered by `snapshot_seq`; extrapolate ≤ `150 ms`).
   - **Authority-follow for Host-applied impulses** (knockback, launch, eject, ram, barrel blast,
     pad kick): this is a knockback-heavy game and blend-only prediction cannot absorb velocity
     jumps. On snapshot flag `external_impulse` or velocity error `> net.prediction_vel_snap_mps`,
     the Guest adopts the Host state extrapolated forward by the un-acknowledged ticks and
     continues predicting (specs/networking.md §3.2 item 3). Proven in the T-008b loopback test
     with a debug impulse — not discovered at combat integration.
   - **Slow-mo transitions** use a raised blend (`net.prediction_blend_slowmo`) because Guest
     learns `time_scale` one latency late (§3.2 item 4).
2. **Input packets carry per-tick inputs in batches:** every packet contains the newest
   `n = clamp(2 · ceil(60 / send_hz), 4, 12)` per-tick inputs (newest seq + count), so every send
   rate (`net.input_send_hz`, default `60` on LAN, `30` on Nearby, degraded `20`/`15`) still survives
   one lost or backpressure-dropped packet. One-shot actions are wrapping **counters**
   (`boost_counter`, `special_counter`). Max `60 B` (includes `match_id_hash`). RTT is sampled from
   the echo of `newest_seq` in `last_input_seq` (~30 samples/s), not from the `1 Hz` ping.
3. **Host input queue:** Host consumes exactly one Guest input per physics tick from a small jitter
   queue (target depth `net.host_input_queue_target`, default `2`); empty → repeat last input;
   after `net.input_starved_neutral_ticks` consecutive starved ticks, Host forces neutral input
   (steer `0`, throttle `STOP`, fire off) and logs `[NET] input_starved_neutral`; depth `> 4` →
   drop oldest to catch up. Duplicate seqs (from batching) are ignored.
4. **Input ownership:** Guest owns its **throttle state** (the Swipe Down rule needs the predicted
   speed it has) and sends it as input. Host owns the **Boost meter** and Special charges; requests
   that fail send `boost_denied` / `special_denied` events. Guest predicts a Boost only when the
   newest snapshot shows meter `≥ cost`.
5. **Explicit clocks:** gameplay rules run on scaled `SimClock`; gesture windows, slow-mo
   durations/cooldown, network rates, buffers, and timeouts run on unscaled `RealClock` (virtualized
   per-frame under `--fixed-fps 60` headless tests, ADR 0006). Slow-mo does **not** change the tick
   rate (`60` ticks per real second on both sides, step = `time_scale / 60`, ADR 0002), so the
   input queue needs no slow-mo special case; snapshots carry monotonic `snapshot_seq` for ordering.
6. **Early spikes:** T-008a–c (LAN driving sync with prediction, incl. impulse + ram scenarios) and
   T-009 (minimal Nearby + RTT probe) come right after `v0.1.0`, ending in a go/no-go ADR before
   combat is built. **T-013b** (2P combat slice: weapons, Compactor, slow-mo over LAN in the
   sandbox) comes right after the first combat content (`v0.2.0`) — before the roster, arenas, bot
   and menus — so combat sync is playtested on two devices ~10 tasks earlier than full integration.
7. Snapshot fields sized for real content: `u64` props bitmask (≤ 48 props), `u16` pickups bitmask,
   `u8 round_index`.
8. **Handshake hardening:** `hello` carries `protocol_version`, `sim_schema_hash`, and
   `sim_defaults_hash`; any mismatch is a hard reject with explicit reason.
9. **Stale-packet hardening:** every match has `match_id`; fast packets carry `match_id_hash`, and
   reliable events carry monotonic `event_seq` per `match_id`. Receivers drop mismatched/stale data.
10. **Nearby adaptive degradation:** sustained backpressure/RTT spikes reduce send rates and
    projectile payload budget in bounded steps, expose `"Connection degraded"` UI, and recover only
    after a stable window.

## Consequences

- Guest steering feels local; collisions/damage remain Host-authoritative (small visible
  corrections after rams are accepted).
- The riskiest assumption is tested at ~25–50 h into the project instead of ~120+ h.

## How to verify it still holds

- `tests/sim/test_loopback_driving.gd` (T-008b): at `80 ms` RTT / `20 ms` jitter / `5%` fast-path drop and at both
  `60` and `30 Hz` send rates, the predicted Guest car stays within `1.5 m` of Host state on average,
  Host applies an input for every Guest tick (no gaps after warm-up), and no boost/special counter
  increment is lost or applied twice; after a Host-applied `12 m/s` knockback + launch and after a
  head-on ram the Guest car re-converges (`< 0.5 m`) within `300 ms`; error stays bounded through a
  `0.35x` slow-mo window. Thresholds carry margin so macOS arm64 and CI x86_64 both pass.
- `tests/sim/test_net_protocol_guards.gd`: rejects protocol/schema/default mismatch, drops stale
  `event_seq`, and ignores snapshots with wrong `match_id_hash`.
