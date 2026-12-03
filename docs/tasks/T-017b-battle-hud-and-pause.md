# T-017b — Threat Battle HUD & Pause Menu

- **Status:** done (Antigravity, 2026-12-03)
- **Read first (context budget):** [specs/game-design.md](../../specs/game-design.md) (§2.0, §10), [ADR 0011](../decisions/0011-touch-zones-and-gravity-tilt.md) (safe area), `game/ui/AGENTS.md`, `game/ui/hud/AGENTS.md`, `game/sim/match/AGENTS.md`, `game/core/AGENTS.md` (`SnapshotState`, `TouchZones`)
- **Touch ONLY:** `game/ui/hud/` (`battle_hud.tscn` + `.gd` and sub-scenes; removes `mini_hud`), `game/ui/pause_menu.*`, `game/ui/battle_scene.tscn` (swap HUD), `game/arenas/sandbox/sandbox.tscn` (swap HUD), `game/tests/unit/test_battle_hud.gd`, shared files (`strings.csv`)

## Goal
The full Battle HUD and Pause menu — the screen the player looks at for the whole game, so it has
to read instantly and look finished.

## Requirements
1. HUD sub-scenes (each ≤ 250 lines, inside `get_display_safe_area()`): HP bars & round pips,
   timer, Pause button, `R/STOP/DRIVE/BOOST` pill + Boost bar, weapon card (`EMPTY` flash, ammo),
   Golden Special button (charge pips; its rect feeds `TouchZones`), edge arrow with distance,
   `INCOMING!` / `RAKIETA!` warning from the `missile_locked_warning` flag and mortar
   `weapon_fired`. **All HUD state comes from `sim_event` / replicated snapshot state**, so a Guest
   HUD works unchanged.
2. Juice (real time, unaffected by slow-mo): HP bar damage flash + delayed drain, weapon-card pop
   on pickup, Special button pulse when charged, countdown `3-2-1-GO` scale punch, KO banner.
3. `pause_menu`: Resume, Re-center tilt, **`TUNE`** (sim read-only in 2P), **`COPY FOR AI`**, Quit;
   opened by the Pause button and the Android back gesture; in 2P it is an overlay only.
4. Tests: HUD reflects a scripted event/snapshot sequence (HP, ammo, pips, warnings); the Special
   rect reaches `TouchZones`; every `tr()` key exists in `en` + `pl`.
5. Capture HUD states with `./scripts/capture-scene.sh` (normal, low HP + `INCOMING!`, countdown,
   Pause) at `1280x720` and a tall `2400x1080` layout; inspect every PNG.

## Done when
- `./scripts/verify.sh` green; a Best-of-3 vs. the dummy target car is playable on the phone with
  the full HUD.
