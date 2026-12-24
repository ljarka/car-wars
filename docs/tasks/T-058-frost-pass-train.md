# T-058 — *Frost Pass*: the train

- **Status:** done (Claude Code, 2026-12-24; waiting for owner: phone FPS and feel check)
- **Read first (context budget):** [T-057](T-057-frost-pass-winter-arena.md), `game/sim/props/AGENTS.md`, `game/sim/props/car_lift.gd`, `game/sim/bot/AGENTS.md`, `game/arenas/frost_pass/frost_pass.gd`, `game/tests/sim/test_loopback_car_lift.gd`
- **Touch ONLY:** `game/sim/props/`, `game/sim/bot/`, `game/arenas/frost_pass/`, `tools/assets/alpine_kit/`, `game/config/`, `game/tests/` (+ shared files)

## Goal
A steam engine with freight wagons crosses the arena from tunnel to tunnel along Z = 0 every
30-40 s, splits the arena in two for 4-5 s and hits hard whatever stands on the track.

## Requirements
1. Schedule: `train.interval_s`, `train.speed_mps`, `train.warning_s` (`sim`, in `TUNE`). Position is
   a pure function of the clock: Solo local, 2P `Authority.world_tick()` (like `CarLift`, T-037);
   nothing about the position is replicated. Direction alternates.
2. Warning before entry: crossing bells, blinking crossing lights, horn; readable without sound.
3. Hit (authority only, announced with `Authority.emit`): `train.damage_frac` = 0.5 of max HP and a
   launch sideways off the track, never along or under it; per-car cooldown so one pass is one hit.
4. Cars never get stuck in, under or on the train; projectiles are stopped by it.
5. Bot: does not enter the track while a train is due or passing; leaves it when warned.
6. Steam, wheel motion, snow spray; respects `vfx.low_quality`.

## Done when
- Sim tests: schedule, one hit per pass, thrown clear at several positions and headings, bot waits.
- `test_loopback_train.gd`: Host and Guest agree on position and damage at 80 ms RTT.
- Captures inspected; `./scripts/verify.sh` green; FPS check on a phone listed for the owner.
