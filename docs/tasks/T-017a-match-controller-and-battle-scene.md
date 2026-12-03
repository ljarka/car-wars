# T-017a — Best-of-3 `MatchController`, Round Rules & Battle Scene

- **Status:** done (Antigravity, 2026-12-03)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1.1, §4.3, §8), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/sim/AGENTS.md`, `game/arenas/AGENTS.md`, `game/input/AGENTS.md`
- **Touch ONLY:** `game/sim/match/` (`match_controller.gd`, `round_rules.gd`, `AGENTS.md`), `game/ui/battle_scene.tscn` (+ `.gd`), `game/tests/unit/test_round_rules.gd`, `game/tests/sim/test_match_flow.gd`, `game/tests/sim/test_loopback_match.gd`, shared files

## Goal
The Best-of-3 round loop on the authority model and the scene that hosts a battle (still showing
`mini_hud`; the full HUD is T-017b).

## Requirements
1. `round_rules.gd` (`RefCounted`): winner by KO, timeout by HP **percentage**, Sudden Death
   (`match.sudden_death_s`, damage ×`sudden_death_dmg_mult`), draw, 5-round cap, total-damage
   tiebreak (§8) — pure and unit-tested.
2. `MatchController` (authority-guarded): round start state (§1.1), `3-2-1` on `RealClock` with
   orientation lock + tilt zero at `1` (cars `frozen`, flag bit 10), `match.round_s` on `SimClock`,
   KO → Takedown slow-mo **runs to its end** → `round_over` → reset (props, pickups, cars); emits
   `round_start` / `round_over`; snapshot writer/reader for `match_phase`, `round_index`, round
   time; Solo pause = `get_tree().paused` + slow-mo reset; hooks for a net session to start a
   match from `match_start` (used by T-022).
3. `battle_scene.tscn`: arena (via `ArenaRegistry`) + 2 cars (player + target/bot slot, same driver
   API as the sandbox) + `mini_hud` + Pause button; the sandbox stays for testing.
4. Tests: round rules table; sim — scripted KO and timeout rounds complete a Best-of-3 with correct
   pips, Takedown is not cut short; `test_loopback_match.gd` — Guest receives `round_start` /
   `round_over`, ends with the same score, and its props/pickups reset on the new `round_index`.

## Done when
- `./scripts/verify.sh` green; a Best-of-3 vs. the dummy target car runs on the phone.
