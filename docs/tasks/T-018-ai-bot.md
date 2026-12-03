# T-018 — Waypoint Solo AI Bot (`Easy / Normal / Hard`)

- **Status:** done (Antigravity, 2026-12-03)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§9), `game/core/AGENTS.md` (`PlayerInput`), `game/sim/AGENTS.md`, `game/arenas/AGENTS.md` (waypoint graph format)
- **Touch ONLY:** `game/sim/bot/` (`bot_brain.gd`, `bot_steering.gd`, `bot_perception.gd`; `waypoint_path.gd` exists since T-015), `game/arenas/*/layout.json` (waypoint fixes only), `game/ui/battle_scene.tscn` (bot slot wiring), `game/tests/unit/test_waypoint_path.gd`, `game/tests/sim/test_bot_matches.gd`, shared files (`bot.*` tuning keys)

## Goal
A bot that drives through the same `PlayerInput` interface as a human (no cheating physics) and is
fun at three difficulties. (Cut-line item #4: Hard may be dropped if behind schedule.)

## Requirements
1. Uses `waypoint_path.gd` (A*, T-015); `bot_steering.gd` replaces the minimal
   `waypoint_follower.gd` for bot driving.
2. `bot_perception.gd`: LOS to opponent, nearest pickups, threats (`missile_locked_warning`, mortar
   rings from `weapon_fired.target_pos`), drop edges (`FallOffZone`s).
3. `bot_brain.gd`: states `SEEK_PICKUP / CHASE / ATTACK / EVADE / RECOVER` (stuck `> 2 s` → reverse);
   contests the Golden Crate, seeks Repair Kits `< 40% HP`, boosts out of locks and mortar rings,
   avoids rooftop edges; difficulty parameters from `bot.<difficulty>.*` (§9 table), reaction delay
   on `SimClock`, aim noise from the match RNG.
4. `bot_steering.gd`: converts targets into steer/throttle/fire/boost/special `PlayerInput`.
5. Sandbox bar `TOGGLE BOT AI (IDLE / ACTIVE)` enabled; Solo battle uses the bot in the second slot.
6. Tests: unit A*; sim — Bot vs. Bot matches (`--fixed-fps`) complete on all 3 arenas, Hard beats Easy
   in ≥ 65% of 20 seeded matches (tune the bot until the measured rate is ≥ 80%, so the assertion
   has margin across platforms, ADR 0006), no bot stuck `> 5 s`, total sim run `< 90 s` wall time.

## Done when
- `./scripts/verify.sh` green; full Solo Best-of-3 vs. bot playable on all cars & arenas.
