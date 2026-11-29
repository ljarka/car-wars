# game/translations

## Scope
Godot CSV translations, `en` + `pl`. Shared file: append-only, every new key with
non-empty `en` **and** `pl` (ADR 0008 item 5). Generated `strings.*.translation` and
`strings.csv.import` are **committed** (a fresh clone loads them before its first import; CI caught it).

## Files
- `strings.csv` — header `keys,en,pl`; keys `UPPER_SNAKE`.

## Public API
- Keys via `tr("KEY")`; registered in `project.godot` `internationalization/locale/translations`.

## Tests
- `check-boundaries.sh` validates the CSV and every `tr()` key in `game/ui/`; `tests/unit/test_smoke.gd` checks en/pl lookup.
