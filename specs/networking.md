# Local Wireless Multiplayer Specification

Specification for **2-player room-scale wireless multiplayer** in **Car Wars** (Godot 4 + Kotlin
Android Nearby Connections plugin + ENet/UDP LAN transport). ADR 0004, amended by ADR 0012.

> Numbers here are initial defaults; tunable ones live under `net.*` in `default_tuning.json`.
> All network timers use **real time**, never `Engine.time_scale`-scaled time (game-design §3).

## 1. Dual-Transport Architecture (`MatchTransport`)

All lobby and battle networking in `game/net/` talks exclusively to an abstract GDScript
`MatchTransport` interface (`send_reliable(bytes)`, `send_fast(bytes)`, `poll()`, signals
`peer_connected`, `peer_disconnected`, `packet_received`) with three implementations:

| Transport | Where it runs | How it works |
|---|---|---|
| **`NearbyMatchTransport`** | Physical Android phones (production) | `CarWarsNearby` Godot v2 Android plugin → Google Play Services **Nearby Connections (`Strategy.P2P_POINT_TO_POINT`)**: BLE discovery, Bluetooth connection, opportunistic upgrade to Wi-Fi Direct/hotspot. **No router needed.** Nearby `BYTES` payloads are always reliable + ordered, so `send_fast` = `send_reliable` here |
| **`LanMatchTransport`** | Desktop, Android emulators, phones on the same Wi-Fi/hotspot | UDP broadcast discovery (`port 47777`) + `ENetMultiplayerPeer` (`port 47778`, channel 0 reliable, channel 1 unreliable sequenced) |
| **`LoopbackMatchTransport`** | Headless tests (`run_tests.gd`) | In-memory paired queues with configurable latency (`0–150 ms`), jitter (`0–40 ms`), and drop (`0–10%`, fast path only) |

**Discovery on Android:** the Host advertises on Nearby **and** LAN at the same time; the Guest's
"Join" list shows both kinds of hosts in one list with a small `Nearby` / `Wi-Fi` badge. Desktop and
emulator builds only use LAN.

### 1.1 Realistic Expectations (measure in T-009)

| Link | Typical RTT | Notes |
|---|---|---|
| ENet over home Wi-Fi | `5–30 ms` | best case |
| Nearby, upgraded to Wi-Fi Direct | `15–40 ms` | upgrade may take `2–10 s` and can briefly drop the phone's normal Wi-Fi |
| Nearby, stays on Bluetooth | `40–120 ms`, jitter spikes | enough for this design **only** with Guest prediction (§3.2) |

Requires Google Play Services (no Huawei/AOSP-without-GMS support; those use LAN).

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
  │◄══════════ hello / version check ═════════►│  mismatch → "Update the app" message
  │◄══════════ Shared Lobby (Reliable JSON) ══►│
  │  • Host & Guest pick ANY vehicle independently (mirror matches allowed: P1 vs P2 trim)
  │  • Host selects the Arena
  │  • Both tap READY → match_start → 3-2-1
```

Both sides auto-accept the Nearby connection programmatically (no authentication-token dialog).

## 3. Host-Authoritative Sync Model

- **Host** runs the authoritative physics & combat at fixed `60 Hz` (Jolt), and decides damage,
  pickups, props, slow-mo, and round results.
- **Guest** sends `InputPacket` at `net.input_send_hz` (default `60`, min `30`) and receives
  `StateSnapshotPacket` at `30 Hz` (real time).

### 3.1 Remote Car (the opponent on Guest's screen)
Interpolated between buffered snapshots with a **`100 ms`** (`net.interp_buffer_ms`) playout delay
(~3 snapshots, survives one lost/late snapshot). If the buffer runs dry, extrapolate from the last
velocity for at most `150 ms`, then hold.

### 3.2 Own Car on Guest — Client-Side Prediction (ADR 0012)
Without prediction the Guest would feel `~100–200 ms` of steering lag. Therefore:
1. Guest simulates **its own car locally** with the same `chassis_physics.gd` and its own inputs,
   and keeps a ring buffer of `(input_seq → predicted transform/velocity)`.
2. Each snapshot carries `last_input_seq` (the newest Guest input the Host applied). Guest compares
   the Host's state of its car with its **own history entry for that seq**, and applies the error
   to the current state softly (`net.prediction_blend`, default `0.15` per snapshot). No replay /
   rollback.
3. Hard snap instead of blend when error `> 4 m`, or on respawn, compactor grab/eject, or round start.
4. The opponent is a kinematic body on Guest; Guest-side collisions are visual only — damage and
   ram impulses always come from the Host (a ram shows up as a correction within ~1 snapshot).
5. Weapons are **not** predicted (MVP): Guest shows its own muzzle flash/SFX immediately, but the
   projectile appears from Host data.

### 3.3 Latency Budget (Guest)
- Own steering: **~0 ms** perceived (predicted).
- Guest action reaching Host: `≤ 16 ms` send interval + one-way latency.
- Opponent shown in the past by: one-way latency + `≤ 33 ms` + `100 ms` buffer ≈ `120–200 ms`.

## 4. Wire Protocol

### 4.1 Reliable Control & Combat Events (UTF-8 JSON, frame prefix `0x10`)
Sent over Nearby `Payload.fromBytes` / ENet channel 0:
- `hello`: `{ "proto": 1, "app": "v0.3.0", "name": "Player" }` — `proto` mismatch → `reject` with
  `reason: "incompatible_version"`.
- `lobby_state`: `{ "host_car": "interceptor", "guest_car": "bruiser", "arena": "rooftop_helipad", "host_ready": true, "guest_ready": false }`
- `match_start`: `{ "arena": "rooftop_helipad", "host_car": "interceptor", "guest_car": "bruiser", "seed": 918273, "tuning_diff": { ... } }`
- `combat_event` (one-shot VFX/SFX/haptics/slow-mo that must never be missed):
  - `weapon_fired` (`shooter`, `slot`: `"standard"|"special"`, `weapon_id`, `pos`, `dir`, `target_pos`, `proj_id`)
  - `hit_confirmed` (`target`, `dmg`, `hp_after`, `pos`, `is_ram`)
  - `compactor_grab` (`crusher_slot`, `victim_slot`, `phase`: `"grab"|"crush"|"eject"|"cancel"`, `eject_vel`)
  - `slow_mo_trigger` (`time_scale`, `duration_real_ms`, `focus_pos`, `reason`: `"impact"|"special"|"compactor"|"barrels"|"ko"`)
  - `prop_destroyed` (`prop_id`, `kind`: `"barrel"|"guardrail"`)
  - `fall_off_respawn` (`player_slot`, `hp_after`, `respawn_pos`)
  - `pickup_collected` (`player_slot`, `pad_id`, `kind`, `weapon_id`)
  - `round_over` (`winner_slot` or `-1` draw, `host_wins`, `guest_wins`, `match_over`)
- `rematch_vote` / `leave_lobby` / `reject`
- `ping` / `pong` (`1 Hz` RTT & liveness)

### 4.2 Fast Gameplay Path (`StreamPeerBuffer`, little-endian)
Prefix byte = `packet_type`. ENet channel 1 (unreliable sequenced); on Nearby, same bytes via
`Payload.fromBytes`. Receivers drop packets older than the newest seen.

1. **`InputPacket` (Guest → Host, 12 bytes):**
   - `u8 packet_type` (`0x01`)
   - `u32 seq` (Host drops `seq <= last_seq`)
   - `i16 steer_permille` (`-1000..+1000`)
   - `i8 throttle_state` (`-1` Reverse, `0` Stop, `+1` Drive)
   - `u8 held_flags` (bit 0 = `fire_standard_held`)
   - `u8 boost_counter` — wrapping counter, `+1` per Boost request
   - `u8 special_counter` — wrapping counter, `+1` per Special tap
   - `u8 reserved` (`0`)

   One-shot actions are **counters, not bits**: if packets are lost the Host still sees the counter
   advance and triggers the action exactly once per increment.

2. **`StateSnapshotPacket` (Host → Guest at 30 Hz, 92 B + 17 B per projectile, max 16 → ≤ 364 B):**
   - `u8 packet_type` (`0x02`), `u32 tick`, `u32 last_input_seq`
   - `u16 round_time_ms_div10`, `u8 match_phase`, `u8 time_scale_percent` (`100` / `35` / `22`)
   - `u64 intact_props_bitmask` (≤ 48 props per arena, game-design §7.1)
   - `u16 active_pickups_bitmask` (≤ 16 pickup pads)
   - **2 × `CarSnapshot` (34 B each):**
     - `f32 x, y, z` (12 B) · `i16 qx, qy, qz, qw` (quaternion × 32767, 8 B) · `i16 vx, vy, vz` (cm/s, 6 B)
     - `i16 hp` (2 B) · `u8 boost_meter`, `u8 standard_weapon_id`, `u8 standard_ammo`,
       `u8 special_ammo`, `u8 status_flags` (boosting, drifting, burning, missile_locked_warning,
       invulnerable, grabbed_in_compactor) (5 B) · `i8 steer_visual` (1 B)
   - `u8 projectile_count` + `ProjectileSnapshot` × N (`u16 id`, `u8 type`, `f32 x, y, z`, `i16 yaw`
     = 17 B; mines included).

Codec round-trip tests (encode → decode → equal, size asserted) live in `game/tests/`.

## 5. Kotlin Android Plugin Contract (`android-plugin/`)

Single Android library module → `carwars-nearby-{debug,release}.aar` (Godot v2 plugin; requires the
Godot **Gradle build** export, ADR 0013).

- **Singleton name:** `CarWarsNearby`
- **`@UsedByGodot` methods:** `hasWirelessPermissions(): Boolean`, `requestWirelessPermissions()`,
  `startAdvertising(playerName: String)`, `stopAdvertising()`, `startDiscovery()`, `stopDiscovery()`,
  `connectToHost(endpointId: String, playerName: String)`, `sendPacket(bytes: ByteArray)`,
  `disconnect()`, `vibrateWaveform(timingsMs: LongArray, amplitudes: IntArray)` (haptics, game-design §10).
- **Signals:** `permissions_result(granted: bool)`, `host_found(endpoint_id, host_name)`,
  `host_lost(endpoint_id)`, `peer_connected(endpoint_id, peer_name)`, `peer_disconnected(endpoint_id)`,
  `packet_received(bytes: PackedByteArray)`, `bandwidth_changed(quality: int)` (Nearby
  `BandwidthInfo` LOW/MEDIUM/HIGH → logged as `[NET]`), `connection_error(reason: String)`.
- Callbacks from Play Services threads are marshalled to Godot via `emitSignal` only (no blocking).

## 6. Permissions, Resilience & Disconnect Handling

- **Lazy permissions:** requested **only** when entering "2P Wireless" (Solo needs none). Manifest
  set (verify against current Nearby docs in T-009):
  - API 26–30: `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE`, `BLUETOOTH`, `BLUETOOTH_ADMIN`, `ACCESS_FINE_LOCATION` (+ Location services on).
  - API 31–32: `BLUETOOTH_SCAN`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `ACCESS_FINE_LOCATION`.
  - API 33+: `BLUETOOTH_SCAN`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT`, `NEARBY_WIFI_DEVICES`.
  - Denied → friendly screen with "Open Settings" and "Use Wi-Fi (LAN) instead".
- **Disconnect recovery (real time):** no packets for `3.0 s` → Host freezes the simulation and both
  show `"Waiting for opponent..."`; packets resume → `3-2-1` resume. After `8.0 s` → session ends
  cleanly; the remaining player returns to the Lobby screen (match not counted in stats).
- **Backgrounding:** the app going to background stops sending → handled by the rule above.
