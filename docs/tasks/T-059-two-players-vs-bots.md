# T-059 — Two players together against bots

- **Status:** done (Claude Code, 2026-12-25; waiting for owner: 2-phone check)
- **Read first (context budget):** `game/sim/match/AGENTS.md`, `game/net/AGENTS.md`, `game/sim/bot/AGENTS.md`, `game/sim/weapons/AGENTS.md`, specs/networking.md §4, specs/game-design.md §8
- **Touch ONLY:** `game/sim/`, `game/net/`, `game/core/`, `game/ui/`, `game/tests/` (+ shared files)

## Goal
Owner request (2026-12-25): two players on two phones fight as one team against bots, in the same
lobby and on the same arenas as the 2P duel.

## Requirements
1. The Host picks `DUEL` / `TOGETHER VS BOTS` and the difficulty with the arena; the Guest sees it.
2. Four cars: players in slots 0 / 1, bots in 2 / 3 (simulated only on the Host, puppets on the Guest).
3. Team rules (`Teams`): no friendly fire, a round ends when a whole team is wrecked, summed HP on timeout.
4. A wrecked player watches the partner until the next round.
5. HUD: partner's HP, bots' summed HP, tags over cars, edge arrows for the nearest bot and the partner.
6. The duel plays as before.

## Done when
- `test_loopback_coop.gd` (80 ms RTT, 5 % loss), `test_net_battle.gd`, `test_coop_spawns.gd`,
  `test_coop_rules.gd` green; two desktop instances play a match over the network; captures inspected.
- Owner: a match on two phones (frame rate with 4 cars, difficulty of two bots).
