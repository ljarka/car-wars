# T-055 — Education Town: a big arena built for missions

- **Status:** done (Antigravity, 2026-12-13; waiting for owner: phone FPS check)
- **Read first (context budget):** `game/arenas/AGENTS.md`, `game/arenas/layout_schema.gd`,
  `tools/assets/warsaw_kit/make_layout.py`, `game/missions/AGENTS.md` (T-054), `docs/phone-perf` notes
- **Touch ONLY:** new `game/arenas/education_town/`, `tools/assets/education_town/`, `game/arenas/` (registry
  entry flagged `missions_only`, layout schema: bigger size for that flag), `game/assets/generated/`, docs

## Goal
Owner: "Areny edukacyjne powinny być większe i muszą mieć więcej pomysłowych rozwiązań."
~300 x 300 m (Warsaw ≈ 160 x 160), not in the battle Arena Select. Every zone is a mechanic that
teaches something, with big readable numbers/letters (Label3D / generated decals).

Zones (first version = owner's pick 2026-12-13: **3, 4, 6, 8, 10, 11**; the rest later):
1. **Number-line road** — 100 m straight, marks 0–100: "Zatrzymaj się na 20 + 15".
2. **Clock square** — 40 m clock face, hands move: "Wjedź na godzinę z zegara", "na pół do trzeciej".
3. **Number islands** — a lake with numbered islands and jump ramps: land on the right answer.
4. **Numbered rooftops** — towers of different heights, lift + Drone Crate: fly to the roof `4 × 2`;
   "which is the highest?" (comparing).
5. **Numbered car park** — 20 bays: "Zaparkuj na miejscu 3 × 4" (precise parking).
6. **Number skittles** — giant numbered skittles: "Przewróć dwa, które razem dają 10".
7. **Letter blocks** — knock letters in order to spell a word: K-O-T, D-O-M (reading/spelling).
8. **Answer drawbridge / gates** — a bridge or garage door opens only after the right answer at its sign
   (unlocks the next part of town = progression).
9. **Ski jump with a metre scale** — "Skocz dalej niż 30 m" (measuring, comparing).
10. **Coin street** — 1/2/5 zł coins on the road: "Zbierz dokładnie 8 zł" (money).
11. **Paint workshop** (owner: "warsztat, który przemaluje pojazd za opłatą, trzeba zapłacić
    określoną kwotę") — drive in through the garage door, the car parks, calm screen (no timer):
    price list per colour (red 5 zł, gold 12 zł…), pay the **exact** amount by tapping coins from the
    wallet (sum shown live; too much → "Płacisz 8 zł, a kosztuje 7 zł"); later level: pay with a
    bigger coin and pick the change from 3 answers. Wallet = coins from missions/stars + coin street,
    saved in `ProfileStore`; the paint is saved per car (roster cars: `PrototypeVisual.set_paint`).
    Own paint shows in battles too; in 2P, if both cars end up the same colour the Guest falls back to `PaintTrim`.

## Done when
- Layout validates; every chosen zone captured and inspected; phone FPS checked (owner phone is
  GPU-bound: batch scenery, cap draw calls); `./scripts/verify.sh` green.
