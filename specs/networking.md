# Local Wireless Multiplayer Specification

Specification for **2-player room-scale wireless multiplayer** in **Car Wars** (Godot 4 + Kotlin
Android Nearby Connections plugin + ENet/UDP LAN transport). ADR 0004, amended by ADR 0012 and
ADR 0015; plugin packaging in ADR 0014.

> Numbers here are initial defaults; tunable ones live under `net.*` (scope `local`) in
> `default_tuning.json`. All network timers use **real time** (`RealClock`), never
> `Engine.time_scale`-scaled time (game-design §3). During slow-mo, Godot's physics tick rate drops
> to `60 * time_scale` while `state.step` stays `1/60 s` (ADR 0002), so snapshots carry a monotonic
> `u32 snapshot_seq` alongside `sim_tick` and Host suppresses duplicate-tick fast snapshots (or
> interpolator keys by `snapshot_seq` / `sim_tick` without dividing by zero).
> Every 2P match has a unique `match_id`; all fast/reliable gameplay packets are scoped to it and
> stale packets are dropped (see §4).

## 1. Dual-Transport Architecture (`MatchTransport`)

All lobby and battle networking in `game/net/` talks exclusively to an abstract GDScript
`MatchTransport` interface (`send_reliable(bytes)`, `send_fast(bytes)`, `poll()`, signals
`peer_connected`, `peer_disconnected`, `packet_received`) with three implementations:

| Transport | Where it runs | How it works |
|---|---|---|
| **`NearbyMatchTransport`** | Physical Android phones (production) | `CarWarsNearby` Godot v2 Android plugin → Google Play Services **Nearby Connections (`Strategy.P2P_POINT_TO_POINT`)**: BLE discovery, Bluetooth connection, opportunistic upgrade to Wi-Fi Direct/hotspot. **No router needed.** All `BYTES` payloads are reliable + ordered; `send_fast` adds **backpressure** (§5.1) |
| **`LanMatchTransport`** | Desktop, phones on the same Wi-Fi/hotspot, emulator ↔ desktop | UDP broadcast discovery (`port 47777`) + `ENetMultiplayerPeer` (`port 47778`, channel 0 reliable, channel 1 unreliable ordered) + **manual IP join** |
| **`LoopbackMatchTransport`** | Headless tests | In-memory paired queues with configurable latency (`0–150 ms`), jitter (`0–40 ms`), and drop (`0–10%`, fast path only) |

**Discovery on Android:** the Host advertises on Nearby **and** LAN at the same time; the Guest's
"Join" list shows both kinds of hosts in one list with a small `Nearby` / `Wi-Fi` badge, plus a
"Join by IP" field. Desktop and emulator builds only use LAN.

**LAN platform rules:**
- Android drops incoming broadcast/multicast packets unless the app holds a
  `WifiManager.MulticastLock`: the scanner acquires it through `AndroidBridge.acquire_multicast_lock()`
  while the Join list is open and releases it on leave. Manifest: `INTERNET`, `ACCESS_WIFI_STATE`,
  `CHANGE_WIFI_MULTICAST_STATE` (§6).
- Each Android emulator sits behind its own NAT (`10.0.2.x`): two emulators **cannot** discover or
  reach each other directly. Supported emulator setup = desktop Host + emulator Guest joining by IP
  `10.0.2.2`. Two desktop instances on one Mac work with discovery.
- Headless tests use unicast `127.0.0.1` for the beacon path (loopback broadcast is unreliable on macOS).

### 1.1 Realistic Expectations (measured in T-009)

| Link | Typical RTT | Notes |
|---|---|---|
| ENet over home Wi-Fi | `5–30 ms` | best case |
| Nearby, upgraded to Wi-Fi Direct | `15–40 ms` | upgrade may take `2–10 s` and can briefly drop the phone's normal Wi-Fi |
| Nearby, stays on Bluetooth | `40–120 ms`, jitter spikes | enough for this design **only** with Guest prediction (§3.2) and backpressure (§5.1) |

Requires Google Play Services (no Huawei/AOSP-without-GMS support; those use LAN).

### 1.2 Connection State Machine (Nearby + LAN)

`LobbySession` and transports share one explicit FSM:

`IDLE → PERMISSION_GATE → SCANNING|ADVERTISING → CONNECTING → CONNECTED → STALLED → RECONNECTING → CONNECTED|ENDED`.

- `PERMISSION_GATE`: runtime permissions + location checks (API ≤ 32) complete before scan/host.
- `STALLED`: no packets for `3.0 s`; gameplay pauses, both sides reset `Engine.time_scale = 1.0`.
- `RECONNECTING`: active retry window until `8.0 s` total stall; success returns to `CONNECTED`.
- `ENDED`: terminal cleanup (no leaked endpoints, advertising/discovery stopped, multicast lock released).

Transitions are one-way unless listed above; invalid transitions are logged as `[NET] fsm_invalid_transition`.

## 2. 1-Tap Pairing & Shared Lobby Flow

```
Host Device                                  Guest Device
───────────                                  ────────────
Tap "2P Wireless" → "Host"                   Tap "2P Wireless" → "Join"
  │                                            │
  ├─ Advertises "<Nickname>"                   ├─ Scans nearby hosts (live list)
  │  (Service ID: io.carwars.p2p.v1)           │
  │◄─────────── 1-Tap Connect ─────────────────┤  Guest taps "<Nickname>" (no PIN)
  ├─ Auto-accepts connection                   ├─ Connected (target < 3 s)
  │  (stops advertising)                       │  (stops scanning)
  │◄══════ hello / protocol+schema+defaults ═══►│  mismatch → localized "Update the app" message
  │◄══════════ Shared Lobby (Reliable JSON) ══►│
  │  • Host & Guest pick ANY vehicle independently (mirror matches allowed: P1 vs P2 trim)
  │  • Host selects the Arena
  │  • Both tap READY → (Nearby: bandwidth gate) → match_start → 3-2-1
```

- Both sides auto-accept the Nearby connection programmatically (no authentication-token dialog).
- **Bandwidth gate (Nearby only):** after both READY, Host sends `match_start` as soon as
  `bandwidth_changed` reports `MEDIUM`/`HIGH`, or after `net.nearby_upgrade_wait_s` (default `10 s`,
  real time) — whichever comes first. Lobby shows "Optimizing connection…" meanwhile. This keeps the
  `2–10 s` Wi-Fi Direct upgrade out of the first round.

## 3. Host-Authoritative Sync Model

- **Host** runs the authoritative physics & combat at `60` ticks/s (Jolt) and decides damage,
  pickups, props, Boost meter, Special charges, slow-mo, and round results (ADR 0015: all gameplay
  mutations are guarded by `Authority.is_authority`).
- **Guest** sends per-tick inputs in batches at `net.input_send_hz` (default `60` on LAN, `30` on
  Nearby) and receives `StateSnapshotPacket` at `30 Hz` (real time).

### 3.1 Remote Car (the opponent on Guest's screen)
Interpolated between buffered snapshots keyed by `sim_tick` (with monotonic `snapshot_seq` for
ordering and deduplication when slow-mo lowers physics tick rate below 30 Hz — equal `sim_tick`
snapshots update flags/time_scale without causing a `dt == 0` division), with a **`100 ms`**
(`net.interp_buffer_ms`) playout delay (~3 snapshots, survives one lost/late snapshot). If the buffer
runs dry, extrapolate from the last velocity for at most `150 ms`, then hold.

### 3.2 Own Car on Guest — Client-Side Prediction (ADR 0012)
1. Guest simulates **its own car locally** with the same `chassis_physics.gd`, the same session
   tuning (§4.3), and one input per physics tick, keeping a ring buffer
   `(input_seq → predicted transform/velocity)` (`net.prediction_history`, default `120` ticks).
2. Each snapshot carries `last_input_seq`. Guest compares the Host's state of its car with its **own
   history entry for that seq**, and blends the error into the current state
   (`net.prediction_blend`, default `0.15` per snapshot). No replay / rollback.
3. **Hard snap** (+ `reset_physics_interpolation()`) instead of blend when error
   `> net.prediction_snap_m` (`4 m`), on respawn/fall-off, round start, and **for the whole duration
   of a Compactor grab where the Guest car is the victim** — driven strictly by snapshot
   `status_flags` bit 5 (`grabbed_in_compactor`) as the single source of truth (never by the
   `compactor_grab` reliable event, avoiding ENet channel race conditions).
4. The opponent is a kinematic body on Guest; Guest-side collisions are visual only — damage and
   ram impulses always come from the Host (a ram shows up as a correction within ~1 snapshot).
5. **Input ownership:** Guest owns its throttle state (`REVERSE/STOP/DRIVE`, computed with its
   predicted speed) and sends it. Host owns the Boost meter and Special charges; a denied request is
   answered with `boost_denied` / `special_denied`. Guest predicts a Boost only when the newest
   snapshot shows meter `≥ cost`.
6. Weapons are **not** predicted (MVP): Guest shows its own muzzle flash/SFX immediately, but the
   projectile appears from Host data.

### 3.3 Host Input Queue
Host keeps a jitter queue of Guest inputs (target depth `net.host_input_queue_target`, default `2`)
and consumes **exactly one input per physics tick**. Empty queue → repeat the last input
(logged `[NET] input_starved`); after `net.input_starved_neutral_ticks` consecutive starved ticks
(default `12`), Host forces a neutral input (`steer = 0`, `throttle = STOP`, `fire = false`) and
logs `[NET] input_starved_neutral`. Depth `> 4` (widened to `> 8` for `0.25 s` real time after any
`time_scale` transition to absorb brief Host/Guest tick-rate skew) → drop the oldest to catch up.
Inputs with `seq <= last_applied_seq` (duplicates from batching) are ignored. One-shot counters are
compared with the last applied value, so each increment triggers exactly once.

### 3.4 Latency Budget (Guest)
- Own steering: **~0 ms** perceived (predicted).
- Guest action reaching Host: `≤ 33 ms` send interval + one-way latency + `~33 ms` queue.
- Opponent shown in the past by: one-way latency + `≤ 33 ms` + `100 ms` buffer ≈ `120–200 ms`.

### 3.5 Slow-Mo, Compactor & Props on Guest
- **Slow-mo source of truth = snapshot `time_scale_percent`.** Guest sets `Engine.time_scale` from
  the newest snapshot only. The reliable `slow_mo_trigger` event drives camera framing, vignette, SFX
  and haptics only — it never changes `time_scale` on Guest. On disconnect/stall Guest resets to `1.0`.
  When slow-mo drops physics below `30 Hz`, Host still sends `StateSnapshotPacket` on `time_scale` or
  `status_flags` changes, using monotonic `snapshot_seq` so Guest never drops them as stale.
- **Compactor:**
  - **Guest as victim:** local chassis freeze/unfreeze follows snapshot `status_flags` bit 5
    (`grabbed_in_compactor`) only (§3.2 item 3); `compactor_grab` events drive VFX/SFX/haptics only.
  - **Guest as Crusher:** Host applies a small lag-compensated capture tolerance (checking against
    the target's position up to `RTT/2 + interp_buffer`, capped at `200 ms`), and `whiff` triggers a
    short cooldown without consuming the Special charge (game-design §5.1). Between `grab` and
    `eject`, Guest renders the victim (Host car) attached to its local `CompactorBay`; on `eject`,
    Guest smoothly blends from `CompactorBay` into the interpolated Host trajectory over `150 ms`
    (instead of snapping backward into the `100 ms`-old buffer).
- **Props:** reliable `prop_destroyed` is authoritative and immediate, **provided
  `event.round_index == current_round_index`** (stale events from a previous round are ignored). The
  snapshot bitmask may only *clear* bits within a round (late snapshots can never resurrect a prop);
  if the bitmask clears a prop before `prop_destroyed` arrives, Guest hides it immediately and still
  plays the explosion VFX exactly once when `prop_destroyed` arrives. A new `round_index` resets all
  props to intact. Barrels are static until destroyed (game-design §7.1), so no transforms are synced.
- **Projectiles:** at most `16` per snapshot. If more exist, priority = mines → homing/Swarm →
  Sky Mortar shells → rockets → plasma, then nearest to the Guest car. A projectile missing from a
  snapshot is extrapolated `≤ 150 ms`, then hidden. Auto-Cannon is hitscan: never a projectile.

## 4. Wire Protocol

### 4.1 Reliable Control & Combat Events (UTF-8 JSON, frame prefix `0x10`)
Sent over Nearby `Payload.fromBytes` / ENet channel 0. **Max frame size `30 000 B`** (Nearby's
`BYTES` limit is `32 768 B`); the codec asserts it.
- `hello`: `{ "protocol_version": 1, "app": "0.3.0", "name": "Player", "sim_schema_hash": "<sha256 hex>", "sim_defaults_hash": "<sha256 hex>" }`
  `protocol_version` mismatch → `reject` (`reason: "incompatible_protocol"`),
  `sim_schema_hash` mismatch → `reject` (`reason: "incompatible_tuning_schema"`),
  `sim_defaults_hash` mismatch → `reject` (`reason: "incompatible_tuning_defaults"`). All three
  show "Update the app on both phones".
- `lobby_state`: `{ "host_car": "interceptor", "guest_car": "bruiser", "arena": "rooftop_helipad", "host_ready": true, "guest_ready": false }`
- `match_start`: `{ "match_id": "8f9c2a1e", "arena": "rooftop_helipad", "host_car": "interceptor", "guest_car": "bruiser", "seed": 918273, "tuning_diff": { ... } }`
  — `match_id` is a Host-generated random non-zero `u32` hex string (new value on every rematch);
  `tuning_diff` contains **only `sim`-scope keys** (ADR 0009, §4.3).
- `combat_event` (one-shot gameplay events, defined in `game/core/sim_event_schema.gd`, ADR 0015):
  envelope fields always present: `match_id`, `event_seq` (`u32`, monotonic per match), `kind`,
  `data`. `kind` payloads:
  - `weapon_fired` (`shooter`, `slot`: `"standard"|"special"`, `weapon_id`, `pos`, `dir`, `target_pos`, `proj_id`)
  - `hit_confirmed` (`target`, `dmg`, `hp_after`, `pos`, `source`: `weapon_id|"ram"|"barrel"|"fall"`)
    — Auto-Cannon hits are aggregated per `100 ms` per target (summed `dmg`) to bound JSON volume.
  - `boost_denied` / `special_denied` (`player_slot`)
  - `compactor_grab` (`crusher_slot`, `victim_slot`, `phase`: `"grab"|"crush"|"eject"|"cancel"|"whiff"`, `eject_vel`)
  - `slow_mo_trigger` (`time_scale`, `duration_real_ms`, `focus_pos`, `reason`: `"impact"|"special"|"compactor"|"barrels"|"ko"`)
  - `prop_destroyed` (`prop_id`, `kind`: `"barrel"|"guardrail"`, `round_index`)
  - `fall_off_respawn` (`player_slot`, `hp_after`, `respawn_pos`)
  - `pickup_collected` (`player_slot`, `pad_id`, `kind`, `weapon_id`)
  - `round_start` (`round_index`, `spawn_slots`) / `round_over` (`winner_slot` or `-1` draw, `host_wins`, `guest_wins`, `match_over`)
  Receivers keep `last_event_seq` per `match_id`; mismatched `match_id` or `event_seq <= last_event_seq`
  is dropped as stale (`[NET] stale_event_drop`).
- `rematch_vote` / `leave_lobby` / `reject`
- `ping` / `pong` (`1 Hz` RTT & liveness)

### 4.2 Fast Gameplay Path (`StreamPeerBuffer`, little-endian)
Prefix byte = `packet_type`. ENet channel 1 (unreliable ordered); on Nearby, same bytes via
`Payload.fromBytes` (subject to backpressure, §5.1). Receivers drop snapshots with mismatched
`match_id_hash` or `snapshot_seq <= newest_snapshot_seq`.

1. **`InputPacket` (Guest → Host, `12 + 4·n` bytes, `n = 1..4`, max `28 B`):**
   - `u8 packet_type` (`0x01`)
   - `u32 match_id_hash` (low 32 bits of `match_id`)
   - `u32 newest_seq` (Guest physics tick of the newest entry)
   - `u8 count` (`n`) — entries cover seqs `newest_seq - n + 1 .. newest_seq`
   - `n ×` per-tick input: `i16 steer_permille` (`-1000..+1000`), `i8 throttle_state`
     (`-1` Reverse, `0` Stop, `+1` Drive), `u8 held_flags` (bit 0 = `fire_standard_held`)
   - `u8 boost_counter` — wrapping counter, `+1` per Boost request
   - `u8 special_counter` — wrapping counter, `+1` per Special tap

   Every packet repeats the newest `n` ticks (`n = 4` by default), so any send rate covers every tick
   and a lost packet loses nothing. One-shot actions are **counters, not bits**.

2. **`StateSnapshotPacket` (Host → Guest at 30 Hz, `101 B + 19 B` per projectile, max 16 → ≤ `405 B`):**
   - `u8 packet_type` (`0x02`), `u32 match_id_hash`, `u32 snapshot_seq` (monotonic per match),
     `u32 sim_tick`, `u32 last_input_seq`
   - `u16 round_time_ms_div10`, `u8 match_phase`, `u8 round_index`, `u8 time_scale_percent`
     (`100` normal; slow-mo values from `slowmo.*`, e.g. `35` / `22`)
   - `u64 intact_props_bitmask` (≤ 48 props per arena, game-design §7.1)
   - `u16 active_pickups_bitmask` (≤ 16 pickup pads)
   - **2 × `CarSnapshot` (34 B each):**
     - `f32 x, y, z` (12 B) · `i16 qx, qy, qz, qw` (quaternion × 32767, 8 B) · `i16 vx, vy, vz` (cm/s, 6 B)
     - `i16 hp` (2 B) · `u8 boost_meter`, `u8 standard_weapon_id`, `u8 standard_ammo`,
       `u8 special_ammo`, `u8 status_flags` (bit 0 boosting, 1 drifting, 2 burning,
       3 missile_locked_warning, 4 invulnerable, 5 grabbed_in_compactor, 6 firing_standard,
       7 braking) (5 B) · `i8 steer_visual` (1 B)
   - `u8 projectile_count` + `ProjectileSnapshot` × N (`u16 id`, `u8 type`, `f32 x, y, z`, `i16 yaw`,
     `i16 pitch` = 19 B; mines included; priority rules §3.5).

Codec round-trip tests (encode → decode → equal, sizes asserted) live in `game/tests/unit/`.
Projectile `type` ids and `standard_weapon_id`s are assigned by `WeaponRegistry` (never reused).

### 4.3 Session Tuning (ADR 0009)
- `sim_schema_hash` = SHA-256 of the canonical key-sorted representation of all `sim`-scope schema
  entries (`type/min/max/step` with explicit fixed-precision float formatting, e.g. `%.6f`, so hashes
  are identical across macOS/Android/x86_64). Computed at startup on both phones.
- `sim_defaults_hash` = SHA-256 of the canonical key-sorted representation of all `sim`-scope
  defaults (same explicit float formatting). Computed at startup on both phones.
- Guest session config = **defaults + Host `tuning_diff`**, in memory only; Guest's own `sim`
  overrides are ignored for the session and its `user://tuning_overrides.json` is never written.
  Guest's `local` overrides (controls, camera, haptics, net, audio) keep applying.
- **Session teardown:** on `ENDED`, `leave_lobby`, or disconnect, Guest immediately restores its own
  `user://tuning_overrides.json` `sim` overrides in memory so subsequent Solo play is unaffected.
- During a 2P session, `sim` categories in `TUNE` are read-only on both phones; sandbox bar hidden.

## 5. Kotlin Android Plugin Contract (`android-plugin/`)

Single Android library module → `carwars-nearby-{debug,release}.aar`, packaged as a Godot v2 plugin
(`game/addons/carwars_nearby/plugin.cfg` + `EditorExportPlugin`, ADR 0014). GDScript accesses it
only through `game/platform/android_bridge.gd` (autoload `AndroidBridge`).

- **Singleton name:** `CarWarsNearby`
- **`@UsedByGodot` methods:** `hasWirelessPermissions(): Boolean`, `requestWirelessPermissions()`,
  `isLocationEnabled(): Boolean`, `startAdvertising(playerName: String)`, `stopAdvertising()`,
  `startDiscovery()`, `stopDiscovery()`, `connectToHost(endpointId: String, playerName: String)`,
  `sendPacket(bytes: ByteArray, reliableOnly: Boolean): Boolean` (returns `false` when dropped by
  backpressure), `getInFlightPayloads(): Int`, `disconnect()`,
  `vibrateWaveform(timingsMs: LongArray, amplitudes: IntArray)` (haptics, game-design §10),
  `getExternalFilesDir(): String` (bug reports, ADR 0007), `acquireMulticastLock()`,
  `releaseMulticastLock()` (LAN discovery, §1).
- **Signals:** `permissions_result(granted: bool)`, `host_found(endpoint_id, host_name)`,
  `host_lost(endpoint_id)`, `peer_connected(endpoint_id, peer_name)`, `peer_disconnected(endpoint_id)`,
  `packet_received(bytes: PackedByteArray)`, `bandwidth_changed(quality: int)` (Nearby
  `BandwidthInfo` LOW/MEDIUM/HIGH → logged as `[NET]`), `connection_error(reason: String)`.
- **Threading:** callbacks from Play Services threads are posted with
  `runOnRenderThread { emitSignal(...) }`; `AndroidBridge` connects with `CONNECT_DEFERRED`. No
  blocking calls on the Godot thread.

### 5.1 Nearby Backpressure
Nearby queues every `BYTES` payload reliably; if the link slows (Bluetooth, Wi-Fi Direct upgrade),
an unbounded queue turns into seconds of latency. The plugin counts payloads in flight per endpoint
(sent minus `SUCCESS`, `FAILURE`, **and `CANCELED`** in `onPayloadTransferUpdate`, and reset to `0`
on `peer_connected` / `peer_disconnected` so a link upgrade or disconnect can never leak the counter):
- `send_fast` (snapshots, inputs) is **dropped** when in-flight `> net.nearby_max_in_flight`
  (default `3`) — safe because snapshots supersede each other and inputs are batched (§4.2).
- `send_reliable` (JSON control/events) is always queued.
- Drops are counted and logged as `[NET] backpressure_drop`; the T-009 probe reports them.
- **Adaptive Nearby degradation handling:** when sustained pressure is detected
  (`drop_pct > net.nearby_degrade_drop_pct` or RTT p95 `> net.nearby_degrade_rtt_ms` for
  `net.nearby_degrade_hold_s`), the session steps down in order:
  1. `input_send_hz` / snapshot send rate `30 → 20`,
  2. projectile cap in snapshots `16 → 8`,
  3. `input_send_hz` / snapshot send rate `20 → 15` + projectile cap `8 → 4`.
  Recovery requires a stable window (`net.nearby_recover_hold_s`) before climbing back one step.
  Lobby/battle UI shows `"Connection degraded"` while any degraded step is active.

## 6. Permissions, Resilience & Disconnect Handling

- **Lazy runtime permissions:** requested **only** when entering "2P Wireless" (Solo needs none).
  Verified against the current Nearby Connections documentation in T-009 (sources recorded in
  `android-plugin/AGENTS.md`):

  | API level | Runtime permissions requested | Extra checks |
  |---|---|---|
  | 26–30 | `ACCESS_FINE_LOCATION` | Location services must be ON (`isLocationEnabled`) |
  | 31–32 | `BLUETOOTH_SCAN`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `ACCESS_FINE_LOCATION` | Location services must be ON |
  | 33+ | `BLUETOOTH_SCAN`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `NEARBY_WIFI_DEVICES` | — |

  Manifest (declared **exclusively** in `android-plugin/src/main/AndroidManifest.xml`, never in
  `game/export_presets.cfg`, which cannot express `maxSdkVersion` or `usesPermissionFlags`; merged
  output checked by `verify.sh`, ADR 0014):
  - `BLUETOOTH`, `BLUETOOTH_ADMIN` with `android:maxSdkVersion="30"`,
  - `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` with `android:maxSdkVersion="32"`,
  - `BLUETOOTH_SCAN` with `android:usesPermissionFlags="neverForLocation"`, `BLUETOOTH_ADVERTISE`,
    `BLUETOOTH_CONNECT`,
  - `NEARBY_WIFI_DEVICES` with `android:usesPermissionFlags="neverForLocation"`,
  - normal permissions on all levels: `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE`, `INTERNET`,
    `CHANGE_WIFI_MULTICAST_STATE`, `VIBRATE`.
  *(If T-009 device testing on a specific GMS/OEM build shows `neverForLocation` blocks discovery,
  remove `maxSdkVersion="32"` from `ACCESS_FINE_LOCATION` and request it on API 33+ — never strip
  `ACCESS_FINE_LOCATION` on API 33+ while omitting `neverForLocation`.)*
- Denied → friendly screen with "Open Settings" and "Use Wi-Fi (LAN) instead"; location off →
  "Turn on Location" button (API ≤ 32).
- **Host-list empty fallback:** when permissions/location checks pass but scanning returns no hosts
  for `net.host_list_empty_after_s` (default `6 s`), the lobby shows explicit guidance:
  "No Nearby hosts found yet" + actions `Retry`, `Join by IP (LAN)`, `Help`. This is not shown as a
  permission error.
- **Disconnect recovery (real time):** no packets for `3.0 s` → Host pauses the simulation
  (`get_tree().paused`, never `time_scale = 0`), both reset `Engine.time_scale` to `1.0` and show
  `"Waiting for opponent..."`; packets resume → `3-2-1` resume. After `8.0 s` → session ends
  cleanly; the remaining player returns to the Lobby screen (match not counted in stats).
- **Backgrounding:** the app going to background stops sending → handled by the rule above.
- **Verification matrix:** T-009/T-024 run and record a real-device permission/lifecycle matrix for
  API 30, 31/32, and 33+ (including deny-then-grant and background/resume).
