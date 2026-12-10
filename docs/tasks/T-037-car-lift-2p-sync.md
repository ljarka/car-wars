# T-037 — Warsaw car lift in sync on both phones (shared 2P world clock) + lift-to-roof drive test

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/sim/props/car_lift.gd`, `game/sim/authority.gd`, `game/net/guest_session.gd`, `game/tests/sim/test_loopback_conveyor_belt.gd`
- **Touch ONLY:** `game/sim/props/`, `game/sim/authority.gd`, `game/net/host_session.gd`, `game/net/guest_session.gd`, `game/arenas/`, `game/assets/generated/warsaw_kit/`, `tools/assets/warsaw_kit/`, `game/tests/`, docs

## Goal
Review of v1.7.0: each phone ran the lift cycle from its own arena load time, so in 2P the Host's
and Guest's platforms could be seconds apart and the Guest's car jerked on the lift. The lift test
also never drove onto the real roof (the owner found the frame and roof-house bugs by hand).

## Requirements
1. `Authority.world_tick()` / `world_tick_source`: Host = `sim_tick`, Guest = smoothed estimate of
   the Host's tick from snapshots + RTT; Solo keeps the local cycle.
2. `CarLift` takes its phase from that clock in 2P (`clock_authority` for loopback tests).
3. Loopback test with the Guest's lift loaded 45 ticks late: same platform height, small
   prediction error; sim test: a car rides the Warsaw lift and drives onto the roof.
4. Drop the unused generated `warsaw_kit/parked_*` cars (the arena uses the CC BY cars).

## Done when
- `./scripts/verify.sh` green; checked on the owner's phone; released as `v1.7.1`.
