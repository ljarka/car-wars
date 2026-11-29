# game/ui

## Scope
Menus, HUD (`ui/hud/`), `DBG` overlay, `TUNE` panel, Pause, Garage, 2P Lobby. Every
player-facing string goes through `tr("KEY")` with the key in `translations/strings.csv`
(checked by `check-boundaries.sh`). One look: shared UI theme from T-007c (ADR 0016).

## Files
- `boot_placeholder.tscn` + `.gd` — main scene until the Title menu (T-019): translated title
  + engine version. Look at it with `./scripts/capture-scene.sh res://ui/boot_placeholder.tscn boot.png`.

## Public API
- _(none — the placeholder has no API)_

## Tests
- Loaded/instantiated by the runner's load check; visuals via `capture-scene.sh`.
