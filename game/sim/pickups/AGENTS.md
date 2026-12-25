# game/sim/pickups

## Scope
Arena pickup pads (`?` Crate, Repair Kit, Boost Pad, Golden Special Crate, Drone Crate) on layer 4 (`pickups`),
authoritative overlap resolution with seeded RNG, respawn timers on `SimClock`, and
Guest bitmask visibility replication (`SnapshotState.active_pickups_mask`).

## Files
- `pickup_pad.gd` (`PickupPad`) — `Area3D` trigger (layer 4, mask vehicles) + floating spinning
  crate (`assets/generated/crates/*.glb`: wooden `?` weapon crate, green `REPAIR` crate; the
  `special` kind maps to the gold-star `SPECIAL` crate for T-013) or glowing Boost disc.
- `boost_pad_visual.gd` (`BoostPadVisual`, T-061) — Boost Pad look: repeated parts are shared `MultiMesh`es (9 draws per pad, was 27).
- `pickup_manager.gd` (`PickupManager`) — authority pickup resolution + Guest bitmask reader.
- `golden_special_crate.gd` (`GoldenSpecialCrate`, T-013) — `special` pad rules: first spawn
  `match.special_first_spawn_s`, respawn `match.special_respawn_s`, Slot 2 to max (kept when full);
  sandbox `REFILL SPECIAL` (`register_refill_action(loadout)`).

- `drone_crate.gd` (`DroneCrate`, T-053) — `drone` pad: car hovers (`ChassisPhysics.hovering`) for
  `match.drone_duration_s`, ends only over ground, respawn `match.drone_respawn_s`; `Flag.DRONE`.

## Public API
- `PickupPad`: `pad_index`, `kind` (`"crate"` | `"repair"` | `"boost"` | `"special"`), `available`,
  `area`, `icon`, `configure(index, kind)`, `set_available(on)`.
- `PickupManager`: `pads`, `add_pad(kind, pos) -> PickupPad`,
  `setup(cars, hulls, loadouts, meters, match_seed := 1337, authority := null)`, `teardown()`,
  `consume_pickup(pad_index, slot) -> bool`, `reset_round()`, `drone` (`DroneCrate`).
- `DroneCrate`: `KIND`, `apply(car, slot)`, `tick(cars, delta)`, `time_left_s(slot)`, `reset_round(cars)`.
- `GoldenSpecialCrate`: `KIND`, `apply(loadout) -> bool`, `first_spawn_s()`, `respawn_s()`,
  `register_refill_action(loadout)`, `unregister_refill_action()`.

## Tests
- `tests/sim/test_base_weapons.gd`, `tests/sim/test_loopback_weapons.gd`, `test_drone_crate.gd`,
  `test_loopback_drone.gd`; look:
  `res://tests/capture/crates_capture.tscn` (`CW_CRATE_VIEW=close`).
