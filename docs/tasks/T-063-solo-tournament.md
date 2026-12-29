# T-063 — Solo tournament: five fights and a boss

- **Status:** done (Claude Code, 2026-12-26; waiting for owner: difficulty check on a phone)
- **Read first (context budget):** `game/ui/AGENTS.md`, `game/core/AGENTS.md`, `game/ui/scene_router.gd`, `game/ui/battle_scene.gd`, `specs/game-design.md` §1.2
- **Touch ONLY:** `game/ui/`, `game/core/`, `game/sim/damage_hull.gd`, `game/sim/match/match_controller.gd`, `game/tests/` (+ shared files)

## Goal
Owner request: a tournament for one player, so that a duel leads somewhere: 4-5 fights on different
arenas, harder and harder bots and a boss in the final. Rules chosen by the agent.

## Requirements
1. Title -> TOURNAMENT -> ladder of five fights (game-design §1.2); nothing is locked.
2. Stars per fight, a record, and a run that survives closing the game.
3. A lost or abandoned fight is tried again; the player always returns to the ladder.
4. The boss has more HP (`bot.boss_hp_mult`) and stands out.
5. Solo and 2P matches play as before.

## Done when
- `test_tournament_progress.gd`, `test_tournament_flow.gd` and the full suites are green; captures
  (`tournament_capture.tscn`) inspected.
