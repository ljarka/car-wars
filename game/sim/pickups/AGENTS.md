# game/sim/pickups

## Scope
Arena pickup pads (`?` Crate, Repair Kit, Boost Pad) on collision layer 4 (`pickups`),
authoritative overlap resolution with seeded RNG, respawn timers on `SimClock`, and
Guest bitmask visibility replication (`SnapshotState.active_pickups_mask`).

## Files
- `pickup_pad.gd` (`PickupPad`) — `Area3D` trigger (layer 4, mask vehicles) + floating spinning
  crate (`assets/generated/crates/*.glb`: wooden `?` weapon crate, green `REPAIR` crate; the
  `special` kind maps to the gold-star `SPECIAL` crate for T-013) or glowing Boost disc.
- `pickup_manager.gd` (`PickupManager`) — authority pickup resolution + Guest bitmask reader.

## Public API
- `PickupPad`: `pad_index`, `kind` (`"crate"` | `"repair"` | `"boost"`), `available`,
  `area`, `icon`, `configure(index, kind)`, `set_available(on)`.
- `PickupManager`: `pads`, `add_pad(kind, pos) -> PickupPad`,
  `setup(cars, hulls, loadouts, meters, match_seed := 1337, authority := null)`, `teardown()`,
  `consume_pickup(pad_index, slot) -> bool`, `reset_round()`.

## Tests
- `tests/sim/test_base_weapons.gd`, `tests/sim/test_loopback_weapons.gd`; look:
  `res://tests/capture/crates_capture.tscn` (`CW_CRATE_VIEW=close`).
