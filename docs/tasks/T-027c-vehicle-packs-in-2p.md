# T-027c — Vehicle packs in 2P (physics in the lobby, base-car visual fallback)

- **Status:** queued (after T-027b)
- **Read first (context budget):** [ADR 0023](../decisions/0023-vehicle-packs-and-chassis-types.md) item 6, [specs/networking.md](../../specs/networking.md) (handshake / lobby), `game/net/AGENTS.md`, `game/vehicles/AGENTS.md`, `game/core/AGENTS.md` (`TuningConfig`, reliable codec)
- **Touch ONLY:** `game/net/` (`match_session.gd`, `session_handshake.gd`), `game/vehicles/pack/` (transient register) (+ shared files: `net_codec_reliable.gd`, `game/tests/`)

## Goal
Either player can pick a custom car in the 2P lobby; both phones simulate it identically and
each shows its model if it has the same one, otherwise the base car's look at the pack's size.

## Requirements
1. **Lobby:** when `set_car` picks a pack, `lobby_state` carries a `pack_spec` (manifest minus
   `model`: base, chassis, Special, charges, physics, name, `model_sha256`). Cap the encoded
   size; reject malformed specs with a clear lobby error.
2. **Peer side:** registers the spec as a transient pack (`pack.<id>@peer`, never written to
   disk) via `register_pack_vehicle`; visual = own model if `model_sha256` matches an installed
   pack, otherwise the base car with the pack's dimensions; removed on `teardown()`.
3. **Match start:** `match_start` adds `pack_hash` for both cars; the Guest verifies it like
   `sim_config_hash` and rejects with `incompatible_vehicle_pack` on mismatch.
4. **Unchanged:** snapshots, input batches and `sim_schema_hash` (pack physics stay out of the
   schema); a match with two roster cars sends exactly the same messages as before.
5. **Tests:** `tests/sim/test_loopback_vehicle_pack.gd` — Host picks a pack the Guest lacks:
   the Guest's car node has the pack's `mass` and collider size and the base car visual; drive
   both for 5 s and compare states; mismatched hash is rejected. Codec round-trip unit test.

## Done when
- Size caps: `match_session.gd` is at 287 lines — put pack handling in a `lobby_pack_sync.gd` helper.
- `./scripts/verify.sh` green incl. the loopback test; desktop 2-instance LAN probe with one
  custom car (`waiting for owner`: 2-phone Nearby check).
