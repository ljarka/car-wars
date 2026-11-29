# T-017 — Best-of-3 `MatchController`, Solo AI Bot & Threat Battle HUD

- **Status:** queued (after T-016)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1.1, §8, §9, §10), `game/sim/weapon_loadout.gd`, `game/sim/damage_hull.gd`, `game/arenas/arena_builder.gd`
- **Touch ONLY:** `game/sim/match_controller.gd`, `game/sim/bot/`, `game/ui/battle_hud.gd`, `game/ui/battle_hud.tscn`, `game/tests/test_match_and_bot.gd`

## Goal
Best-of-3 round loop, waypoint-based Solo AI Bot (`Easy / Normal / Hard`), and the full Battle HUD.

## Requirements
1. `MatchController`: round start state (§1.1), `3-2-1` (gyro zero at `1`), `120 s` sim timer, KO →
   Takedown slow-mo → pip → reset; timeout / Sudden Death / draw / 5-round cap rules from §8;
   Solo pause.
2. Bot (`game/sim/bot/`, split into brain + steering files): drives via the same `PlayerInput`
   interface; states `SEEK_PICKUP / CHASE / ATTACK / EVADE / RECOVER`; follows the arena waypoint
   graph; difficulty parameters from the §9 table (in `TuningConfig`).
3. `battle_hud.tscn` + `.gd`: HP bars & pips, timer, Pause (with `TUNE` & `COPY FOR AI`),
   `R/STOP/DRIVE/BOOST` + Boost bar, weapon card, Golden Special button, edge arrow,
   `INCOMING!` / `RAKIETA!` warning.
4. Headless `test_match_and_bot.gd`: Bot vs. Bot matches run faster than real time (`--fixed-fps`)
   to completion on all 3 arenas; Hard beats Easy in ≥ 70% of 10 seeded matches; no bot stuck `> 5 s`.

## Done when
- `./scripts/verify.sh --quick` green; full Solo Best-of-3 playable on all cars & arenas.
