# T-015 — Best-of-3 `MatchController`, Solo AI Bot & Threat Battle HUD

- **Status:** queued (after T-014)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (Section 7), `game/sim/weapon_loadout.gd`, `game/sim/damage_hull.gd`
- **Touch ONLY:** `game/sim/match_controller.gd`, `game/sim/ai_bot.gd`, `game/ui/battle_hud.gd`, `game/ui/battle_hud.tscn`, `game/tests/test_match_and_bot.gd`

## Goal
Connect the Best-of-3 round loop, Solo AI Bot (`Easy / Normal / Hard`), and complete Battle HUD
(including off-screen enemy edge arrow and `"INCOMING!"` missile/mortar alarm).

## Requirements
1. `MatchController`: `3-2-1` countdown (auto-zeroing gyro), `120 s` timer, `0 HP` KO → Takedown Slow-Mo → score pip → full reset, first to 2 wins, timeout HP% or `2x`-damage Sudden Death.
2. `AiBotController` (`Easy / Normal / Hard`): contests Golden Crate, collects `?` Crates, strafes/shoots, seeks Repair Kits `< 40% HP`, boosts out of missile locks & Sky Mortar ground rings, avoids rooftop drop edges.
3. `battle_hud.tscn` + `.gd`: HP bars & pips, timer, Pause (with **`TUNE`** & **`COPY FOR AI`** buttons!), `R/STOP/DRIVE/BOOST` + Boost bar, Standard Weapon card, **Golden Special Button**, **Edge Arrow**, and **`"INCOMING!"` / `"RAKIETA!"`** warning.
4. Headless `test_match_and_bot.gd` running accelerated Bot vs. Bot rounds to completion.

## Done when
- `./scripts/verify.sh --quick` green; full Solo Best-of-3 match playable across all cars & arenas.
