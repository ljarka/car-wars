# 0009 — Data-Driven `TuningConfig`, `sim`/`local` Scopes & In-Game Live Tuning Panel

- Status: Accepted (revised 2026-11-29 after pre-T-001 audit: scopes, JSON schema, defaults hash, 2P lock)
- Date: 2026-11-29

## Context

Unit tests verify correctness, but phone playtesting decides the "last 20%" of **game feel** (tilt
curve, suspension bounce, drift grip, slow-mo timing, Sky Mortar scatter, Compactor eject). Rebuilding
an APK per tweak is too slow. In 2P, both phones must simulate with identical gameplay numbers, while
personal preferences (tilt sensitivity, camera distance, haptics strength) must stay personal.

## Decision

1. All tunable numbers live in `game/config/default_tuning.json` (values) and
   `game/config/tuning_schema.json` (per key: `type` `float|int|bool`, `min`, `max`, `step`, `unit`,
   `label_en`, `label_pl`). Both are data, not code, so they are not limited by the 300-line `.gd` cap.
   `TuningConfig` (`game/core/tuning_config.gd`, `RefCounted`) loads, validates, coerces types (JSON
   numbers are always floats → `int` keys are converted), and merges overrides; the `Tuning` autoload
   (`game/config/tuning.gd`) wraps it and emits `tuning_changed(key, value)`.
2. **Every category has a fixed scope:**
   - **`sim`** (affects outcomes, synced in 2P): `driving`, `vehicles`, `weapons`, `slowmo`, `match`.
   - **`local`** (per-device preference or Solo-only, never synced): `controls`, `camera`, `haptics`,
     `net`, `audio`, `bot`.
3. Device overrides: `user://tuning_overrides.json` (only changed keys). Overrides outlive app
   upgrades, so on load `TuningConfig` **sanitizes** them: unknown keys dropped, wrong types
   dropped, values clamped to `min..max`, entries equal to the default removed (each logged `[ERR]`
   once). Every numeric value is **quantized to the schema `step`** when set, imported or loaded,
   and tuning JSON is written with `full_precision = true`, so a value is bit-identical after any
   JSON round trip.
4. Schema-generated **`TUNE` drawer (`ui:tuning_panel`)** with **`COPY DIFF JSON`**, **`PASTE JSON`**,
   `RESET TAB`, `RESET ALL`, and a Solo sandbox bar whose buttons appear as their features land.
5. **2P rules:**
   - `hello` carries `protocol_version`, `sim_schema_hash` (canonical `sim`-scope schema) and
     `sim_defaults_hash` (canonical `sim`-scope defaults). Any mismatch →
     `reject` (`incompatible_protocol` / `incompatible_tuning_schema` /
     `incompatible_tuning_defaults`, "Update the app on both phones").
   - `match_start.tuning_diff` = Host's `sim`-scope overrides only. Guest builds its session config as
     **defaults + Host diff** (ignoring its own `sim` overrides) in memory; Guest's `local` overrides
     keep applying; nothing is written to Guest's `user://tuning_overrides.json`.
   - `match_start.sim_config_hash` = hash of the Host's effective `sim` config; the Guest verifies
     it after applying the diff (`reject`: `incompatible_session_tuning`) — the two phones can
     never silently simulate different numbers.
   - During a 2P session, `sim` categories in `TUNE` are read-only on both phones; `local` stays
     editable. Sandbox bar hidden.

## Consequences

- The owner tunes on the phone and sends a short JSON patch; agents merge it into `default_tuning.json`.
- Two phones on different app builds with different defaults cannot silently play with different physics.
- Adding a tunable key = one JSON value + one schema entry; the panel renders it automatically.

## How to verify it still holds

- Unit tests: defaults match schema (types, ranges, every key has a schema entry and vice versa),
  diff contains only changed keys, paste rejects unknown/out-of-range/wrong-type keys, reset restores
  exact defaults, `sim_schema_hash` and `sim_defaults_hash` are stable across key order, session
  config = defaults + diff.
