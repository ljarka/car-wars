# T-027c — Vehicle packs in 2P (physics in the lobby, auto-download of the peer's car)

- **Status:** done (Claude Code, 2026-12-25; waiting for owner: 2-phone check with the hosted library)
- **Read first (context budget):** [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md) item 6, [specs/networking.md](../../specs/networking.md) (handshake / lobby), `game/net/AGENTS.md`, `game/vehicles/pack/AGENTS.md` (`VehicleLibrary`), `game/core/AGENTS.md` (`TuningConfig`, reliable codec)
- **Touch ONLY:** `game/net/` (`match_session.gd` + new `lobby_pack_sync.gd`, `session_handshake.gd`), `game/vehicles/pack/` (transient register), `game/ui/` (`lobby_pick_flow.gd`, `lobby_car_picker.gd`, download indicator) (+ shared files: `net_codec_reliable.gd`, `strings.csv`, `game/tests/`)

## Goal
Either player can pick a downloaded car in the 2P lobby. The other phone downloads the same
pack from the library automatically; both simulate it identically even if the download fails.

## Requirements
0. **Offer packs in 2P:** drop `g.include_packs = false` in `lobby_pick_flow.gd` and let
   `lobby_car_picker.gd` show a pack's name / thumbnail (`GarageCarousel.thumbnail`).
1. **Lobby:** when `set_car` picks a pack, `lobby_state` carries a `pack_spec` (id, version,
   `sha256` of the zip, base, chassis, Special, charges, physics, name). Cap the encoded size;
   malformed specs give a clear lobby error.
2. **Auto-download:** a peer without that `id` + `sha256` calls `VehicleLibrary.install` in the
   background and shows progress next to the opponent's car; never blocks the transport.
3. **Fallback:** until (or unless) the install finishes, the spec is registered as a transient
   pack (`pack.<id>@peer`, not on disk) with the base car's visual at the pack's dimensions;
   physics come from the spec, so the match may start at any time. Removed on `teardown()`.
4. **Match start:** `match_start` adds `pack_hash` for both cars; the Guest verifies it like
   `sim_config_hash` and rejects with `incompatible_vehicle_pack` on mismatch.
5. **Unchanged:** snapshots, input batches and `sim_schema_hash`; a match with two roster cars
   sends exactly the same messages as before.
6. **Tests:** `tests/sim/test_loopback_vehicle_pack.gd` — Host picks a pack the Guest lacks,
   install stubbed to fail: the Guest's car node has the pack's `mass` and collider and the base
   visual; with the stub succeeding the Guest shows the pack model; drive 5 s and compare
   states; mismatched hash rejected. Codec round-trip unit test.

## Done when
- Size caps: `match_session.gd` is at 287 lines — pack handling lives in `lobby_pack_sync.gd`.
- `./scripts/verify.sh` green incl. the loopback test; desktop 2-instance LAN probe with one
  custom car (`waiting for owner`: 2-phone Nearby check with the hosted library).
