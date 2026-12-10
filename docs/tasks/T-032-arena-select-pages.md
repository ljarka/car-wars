# T-032 — Arena Select: pages switched with left / right arrows

- **Status:** in progress (Claude Code, 2026-12-10)
- **Read first (context budget):** `game/ui/AGENTS.md` (Arena Select), `game/ui/arena_select_screen.gd`
- **Touch ONLY:** `game/ui/arena_select_screen.*`, `game/translations/strings.csv` (append), `game/tests/`, docs

## Goal
Owner request: a 5th arena is coming (T-033 Warsaw); the Arena Select grid shows 4 cards (2 x 2).
Arenas go on pages of 4; ◀ / ▶ arrows beside the grid switch pages, with a "1 / 2" indicator.

## Requirements
1. `PAGE_SIZE` 4, pages in `ArenaRegistry.ids()` order; arrows hidden when there is one page,
   disabled at the ends; the selected arena's page is shown when the screen opens (2P too).
2. Horizontal swipe over the grid also turns the page (touch).
3. Selection, difficulty, FIGHT / READY and the 2P Host flow unchanged.

## Done when
- `./scripts/verify.sh` green; unit test for paging (count, arrows, select keeps page); capture.
