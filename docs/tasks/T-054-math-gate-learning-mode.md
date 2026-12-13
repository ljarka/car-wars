# T-054 — Math Gate: pick the crate with the right answer (Learning Mode)

- **Status:** in progress (Claude Code, 2026-12-13)
- **Read first (context budget):** `game/sim/pickups/pickup_manager.gd`, `game/sim/pickups/pickup_pad.gd`,
  `game/sim/pickups/drone_crate.gd` (pattern for a pad-kind module), `game/ui/hud/AGENTS.md`,
  `tools/assets/crates/generate.py`, `tools/assets/warsaw_kit/make_layout.py` (`pads()`)
- **Touch ONLY:** `game/core/` (new pure `math_quiz.gd`, profile field), `game/sim/pickups/`, `game/ui/hud/`,
  `game/ui/` (Settings toggle), `game/arenas/`, `tools/assets/crates/`, `tools/assets/warsaw_kit/`,
  `game/assets/generated/crates/`, `game/config/`, `game/core/snapshot_state.gd` (append), `strings.csv`, `game/tests/`, docs

## Goal
Owner (son in 2nd grade): math built into play, not a quiz that stops it. "Skrzynki z odpowiedziami
powinny być obok siebie, np. 3 obok siebie, żeby to był po prostu wybór, a nie szukanie w biegu.
Gdy wybierze zły, też powinien pojawić się poprawny wynik, żeby mógł się nauczyć."

1. **Math Gate** = 3 answer crates side by side across a road (`learn.gate_spacing_m` apart), a big
   board above them with the question (`7 + 8 = ?`), each crate shows one number. Choosing = picking a lane.
2. HUD repeats the question in large digits while the car is within `learn.gate_show_radius_m`.
3. **Right answer:** green flash, `BRAWO!`, a **random weapon** — the same seeded roll and slot rules
   as the `?` Crate (reuse its code path, no second weapon table).
4. **Wrong answer:** no penalty, no reward. Board and HUD show the whole equation with the result
   (`7 + 8 = 15`); the right crate glows green, the chosen one red, for `learn.reveal_s` (RealClock).
5. After that the gate is locked `learn.gate_respawn_s`, then returns with a new question.
6. `MathQuiz` (pure, seeded RNG — same question on both peers): levels 1 add/sub ≤ 20, 2 add/sub ≤ 100
   in tens, 3 add/sub ≤ 100, 4 multiplication/division ≤ 30 (2nd-grade curriculum). 3 distinct
   answers ≥ 0; wrong ones are typical mistakes (±1, ±2, ±10); right one in a random lane.
7. Adaptive level: `learn.level_up_streak` (3) right in a row → up, `learn.level_down_streak` (2)
   wrong in a row → down; level kept in `ProfileStore`.
8. Owner: "Na planszy nie powinno być innych skrzynek." In Learning Mode the arena spawns **no other
   crates** (`?`, Repair, Golden, Drone) — gates are the only way to get weapons; Boost discs stay.
9. Settings toggle **Tryb nauki / Learning Mode** (off by default): gates exist only when on; in 2P the
   Host's setting decides; whoever drives through first answers. Gate state (seed, lock, reveal) in the snapshot.
10. Gates: Warsaw gets several (`learn_gates` in the layout, on straight streets near the old crate
    spots, the tower-roof drone spot excluded) and the sandbox two; other arenas later. All gates
    are open at the same time, each with its own question (no two open gates share one) and its own lock.
11. No Repair crates any more: every `learn.repair_every` (3) right answers, that answer also repairs.

## Done when
- Unit: `MathQuiz` ranges per level, 3 distinct non-negative answers, deterministic per seed.
- Sim: Learning Mode spawns no crate pads; right lane → random weapon in a slot; wrong lane → reveal with the right result, no reward; relock + new question;
  adaptive level. Loopback: the Guest's HUD and board show the same question and reveal.
- `./scripts/verify.sh` green; gate + HUD reveal captured and readable for an 8-year-old (big, high contrast).
