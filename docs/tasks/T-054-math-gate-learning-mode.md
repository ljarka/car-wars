# T-054 — Mission Mode engine: read the task, drive it, learn (single player)

- **Status:** in progress (Claude Code, 2026-12-13)
- **Read first (context budget):** `game/ui/AGENTS.md`, `game/arenas/AGENTS.md`, `game/sim/pickups/AGENTS.md`,
  `game/ui/battle_scene.gd` (how an arena + cars + `CombatRig` are hosted), `game/core/profile_store.gd`
- **Touch ONLY:** new `game/missions/` (+ `AGENTS.md`), `game/core/` (pure `math_quiz.gd`, profile fields),
  `game/ui/` (Title button, mission HUD), `game/config/`, `strings.csv`, `game/tests/`, docs

Detailed hand-off plan (architecture, coordinates, tests, progress): [T-054-plan.md](T-054-plan.md).

## Goal
Owner (son in 2nd grade): learning must not happen during combat, under time pressure. "A może tryb
edukacyjny nie powinien być podczas walki, tylko wykonywania jakichś zadań. Np. zniszczenie czegoś,
przeskoczenie przeszkody, przelecenie z jednego budynku na drugi." Combat stays exactly as it is.

1. Title screen **MISJE / MISSIONS** → single player, no bot, no opponent, no 2P (no replication needed).
2. A mission = short text to read (reading practice) + a driving goal + a check. Goal kinds (data, not
   code per mission): `knock_count` (knock N props), `reach_zone` (drive / land in a zone), `stop_at`
   (stop on a number-line mark), `pick_lane` (3-lane answer gate), `collect` (N items).
3. Math lives inside the goal: "Przewróć tyle latarni, ile wynosi 2 + 3" — the count is the answer; a
   live counter shows progress. `MathQuiz` (pure, seeded): levels 1 add/sub ≤ 20, 2 tens ≤ 100,
   3 add/sub ≤ 100, 4 mult/div ≤ 30; distractors = typical mistakes (±1, ±2, ±10).
4. **No time pressure** by default. Wrong result: show the full equation and what he did
   (`2 + 3 = 5 — przewróciłeś 4`), then retry the same equation once (fix it right away), no penalty.
5. Stars: 1 done, +1 no mistakes, +1 under par time (par is a bonus, never a fail). Progress and the
   adaptive level (3 right → up, 2 wrong → down) saved in `ProfileStore`.
6. Missions are JSON (`missions/<arena>/missions.json`), so new ones need no code.
7. Runs on any arena; first content: Warsaw (lamps, sledding hill, tower lift + Drone Crate) until
   the Education Town (T-055) exists. Mission Mode spawns no weapon crates.

## Done when
- Unit: `MathQuiz` ranges/distinct answers/determinism; each goal kind passes and fails correctly.
- A scene test drives a scripted car through one mission of each kind; capture of the mission HUD
  (task text, counter, result card) readable for an 8-year-old; `./scripts/verify.sh` green.
