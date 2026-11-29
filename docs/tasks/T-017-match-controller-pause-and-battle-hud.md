# T-017 — Best-of-3 `MatchController`, Pause Menu & Threat Battle HUD

- **Status:** queued (after T-016)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§1.1, §8, §10), [ADR 0011](../decisions/0011-touch-zones-and-gravity-tilt.md) (safe area, orientation lock), [ADR 0015](../decisions/0015-authority-and-sim-events-from-day-one.md), `game/sim/AGENTS.md`, `game/arenas/AGENTS.md`, `game/input/AGENTS.md`, `game/ui/AGENTS.md`
- **Touch ONLY:** `game/sim/match_controller.gd`, `game/sim/round_rules.gd`, `game/ui/hud/` (`battle_hud.tscn` + `.gd` and sub-scenes), `game/ui/pause_menu.*`, `game/ui/battle_scene.tscn`, `game/tests/unit/test_round_rules.gd`, `game/tests/sim/test_match_flow.gd`, `game/tests/sim/test_net_loopback.gd` (append), shared files

## Goal
The Best-of-3 round loop on the authority model, the Pause menu, and the full Battle HUD.

## Requirements
1. `round_rules.gd` (`RefCounted`): winner by KO, timeout by HP **percentage**, Sudden Death
   (`match.sudden_death_s`, damage ×`sudden_death_dmg_mult`), draw, 5-round cap, total-damage
   tiebreak (§8) — pure and unit-tested.
2. `MatchController` (authority-guarded): round start state (§1.1), `3-2-1` on `RealClock` with
   orientation lock + tilt zero at `1`, `match.round_s` on `SimClock`, KO → Takedown slow-mo → pip →
   reset (props, pickups, cars); emits `round_start` / `round_over`; Solo pause = `get_tree().paused`
   + slow-mo reset.
3. `battle_scene.tscn`: arena + 2 cars (player + target/bot slot) + HUD + Pause; replaces the sandbox
   as the Solo battle scene (sandbox stays for testing).
4. HUD in `game/ui/hud/` (sub-scenes, each ≤ 250 lines, inside `get_display_safe_area()`): HP bars &
   pips, timer, Pause button, `R/STOP/DRIVE/BOOST` pill + Boost bar, weapon card (`EMPTY` flash),
   Golden Special button (charge pips; its rect feeds `TouchZones`), edge arrow with distance,
   `INCOMING!` / `RAKIETA!` warning from the `missile_locked_warning` flag and mortar `weapon_fired`.
   All HUD reactions come from `sim_event` / snapshot state, so a Guest HUD works unchanged.
5. `pause_menu`: Resume, Re-center tilt, **`TUNE`** (sim read-only in 2P), **`COPY FOR AI`**, Quit.
6. Tests: round rules table; sim — scripted KO and timeout rounds complete a Best-of-3 with correct
   pips; loopback — Guest receives `round_start` / `round_over` and ends with the same score.

## Done when
- `./scripts/verify.sh` green; a Best-of-3 vs. the dummy target car is playable on the phone.
