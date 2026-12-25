# Local Wireless Multiplayer Specification

Specification for **2-player room-scale wireless multiplayer** in **Car Wars** (Godot 4 + Kotlin
Android Nearby Connections plugin + ENet/UDP LAN transport). ADR 0004, amended by ADR 0012 and
ADR 0015; plugin packaging in ADR 0014.

> Numbers here are initial defaults; tunable ones live under `net.*` (scope `local`) in
> `default_tuning.json`. All network timers use **real time** (`RealClock`), never
> `Engine.time_scale`-scaled time (game-design §3). During slow-mo Godot still runs `60` physics
> ticks per real second on both phones and only the per-tick step shrinks to `time_scale / 60`
> (ADR 0002), so input and tick counts never skew between Host and Guest. Snapshots carry a
> monotonic `u32 snapshot_seq` (ordering / stale-drop) alongside `sim_tick`.
> All net, session, transport-polling and clock nodes run with `PROCESS_MODE_ALWAYS`, so they keep
> working while the tree is paused (§6).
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
Both beacons carry the same random `host_instance_id` (`u32`, new per hosting session; Nearby:
inside the endpoint name `"<Nickname>|<id hex>"`, LAN: in the beacon JSON): the Join list shows one
row per `host_instance_id` (both badges) and prefers LAN when both are available. On the first
`peer_connected` the Host stops advertising on **both** transports and rejects later connections.

**LAN platform rules:**
- Android drops incoming broadcast/multicast packets unless the app holds a
  `WifiManager.MulticastLock`: the scanner acquires it through `AndroidBridge.acquire_multicast_lock()`
  while the Join list is open and releases it on leave. Manifest: `INTERNET`, `ACCESS_WIFI_STATE`,
  `CHANGE_WIFI_MULTICAST_STATE` (§6).
- iOS blocks broadcasts: the Guest also probes each address of its `/24` by unicast and the Host
  answers with its beacon (ADR 0026).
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

One explicit, transport-agnostic FSM (`game/net/connection_fsm.gd`, pure, built in T-008a and used
by LAN, Nearby and later `LobbySession`):

`IDLE → PERMISSION_GATE → SCANNING|ADVERTISING → CONNECTING → CONNECTED → STALLED → CONNECTED|ENDED`.

- `PERMISSION_GATE` (Nearby only; LAN passes through): runtime permissions, location ON
  (API ≤ 32), **Bluetooth ON and Wi-Fi ON** (`isBluetoothEnabled` / `isWifiEnabled`; a "Turn on
  Bluetooth" button fires the system enable dialog) complete before scan/host.
- `STALLED`: no packets for `3.0 s` on a still-open link; gameplay pauses, both sides reset
  `Engine.time_scale = 1.0`. Packets resuming within `8.0 s` total → `CONNECTED`; otherwise `ENDED`.
- **A transport-level disconnect (`peer_disconnected`) goes straight to `ENDED`** — a dropped
  Nearby/ENet link cannot be re-established inside the stall window, so MVP has no reconnect.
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
- **Bandwidth gate (Nearby only):** a Nearby link normally starts on Bluetooth Classic, which
  already reports `MEDIUM`, so the gate waits for **`HIGH`** (Wi-Fi). The upgrade timer
  `net.nearby_upgrade_wait_s` (default `10 s`, real time) starts at **`peer_connected`** and runs
  while the players pick cars, so it usually has expired or succeeded before both tap READY. After
  both READY, Host sends `match_start` as soon as `HIGH` was reported or the timer has expired —
  whichever comes first; only the remaining time shows "Optimizing connection…". A match that
  starts below `HIGH` is flagged `[NET] started_without_wifi_upgrade` (a mid-round upgrade hiccup
  is then covered by `STALLED`, §1.2). T-009 verifies the `BandwidthInfo` quality semantics on the
  owner's phones and corrects this rule if they differ.

## 3. Host-Authoritative Sync Model

- **Host** runs the authoritative physics & combat at `60` ticks/s (Jolt) and decides damage,
  pickups, props, Boost meter, Special charges, slow-mo, and round results (ADR 0015: all gameplay
  mutations are guarded by `Authority.is_authority`).
- **Guest** sends per-tick inputs in batches at `net.input_send_hz` (default `60` on LAN, `30` on
  Nearby) and receives `StateSnapshotPacket` at `30 Hz` (real time).

### 3.1 Remote Car (the opponent on Guest's screen)
The remote car is a chassis in `PUPPET` mode (ADR 0002 item 9), interpolated between buffered
snapshots keyed by `sim_tick` (monotonic `snapshot_seq` for ordering and stale-drop), with a **`100 ms`**
(`net.interp_buffer_ms`) playout delay (~3 snapshots, survives one lost/late snapshot). If the buffer
runs dry, extrapolate from the last velocity for at most `150 ms`, then hold.

### 3.2 Own Car on Guest — Client-Side Prediction (ADR 0012)
1. Guest simulates **its own car locally** with the same `chassis_physics.gd`, the same session
   tuning (§4.3), and one input per physics tick, keeping a ring buffer
   `(input_seq → predicted transform/velocity)` (`net.prediction_history`, default `120` ticks).
2. Each snapshot carries `last_input_seq`. Guest compares the Host's state of its car with its **own
   history entry for that seq**, and blends the error into the current state
   (`net.prediction_blend`, default `0.15` per snapshot) through
   `chassis.queue_correction(...)` (applied in `_integrate_forces`). No replay / rollback.
3. **Authority-follow (Host-applied impulses).** Knockbacks, launches, ejects, rams, barrel blasts
   and Boost Pad kicks are applied by the Host and do not exist in the Guest's prediction; a slow
   blend cannot absorb a velocity jump. When the snapshot shows `status_flags` bit 9
   (`external_impulse`, set by the Host for `net.impulse_flag_ticks`, default `12`, after any such
   impulse on that car) **or** the velocity error for `last_input_seq` exceeds
   `net.prediction_vel_snap_mps` (default `4`), the Guest replaces its car state with the Host
   state **extrapolated forward** by `(newest_local_seq − last_input_seq)` ticks (ballistic:
   position += velocity · dt, gravity applied when airborne), rewrites its history from that
   point, and keeps predicting with live input. Target: visually converged within `300 ms`
   (loopback-tested from T-008b with a debug impulse, long before weapons exist).
4. **Slow-mo transitions.** Guest receives `time_scale` one latency later than the Host applied
   it, so for the same `input_seq` the two sides integrate a different step. While the newest
   snapshot's `time_scale_percent != 100`, and for `net.slowmo_resync_ms` (default `250`, real)
   after it returns to `100`, the blend factor is raised to `net.prediction_blend_slowmo`
   (default `0.5`) — at `0.35x` the added latency is not perceptible.
5. **Hard snap** (+ `reset_physics_interpolation()`) instead of blend when position error
   `> net.prediction_snap_m` (`4 m`), on respawn/fall-off and round start. During a Compactor grab
   where the Guest car is the victim, the car is in `PUPPET` mode attached to the locally shown
   Crusher (§3.5) — driven strictly by snapshot `status_flags` bit 5 (`grabbed_in_compactor`) as
   the single source of truth (never by the `compactor_grab` reliable event, avoiding ENet channel
   race conditions).
6. The opponent is a `PUPPET` (kinematic) body shown `~100 ms + latency` in the past; the Guest's
   predicted car still collides with it locally, so rams are the worst case for prediction: the
   Host's ram sets `external_impulse` on the Guest car and item 3 resolves it. Damage and ram
   impulses always come from the Host. The T-008b loopback test and the T-008c owner checklist
   include a head-on and a side ram.
7. **Input ownership:** Guest owns its throttle lever (`-1..+1`; brake vs reverse is decided by the
   chassis from its speed) and sends it. Host owns the Boost meter and Special charges; a denied request is
   answered with `boost_denied` / `special_denied`. Guest predicts a Boost only when the newest
   snapshot shows meter `≥ cost`.
8. Weapons are **not** predicted (MVP): Guest shows its own muzzle flash/SFX immediately, but the
   projectile appears from Host data.
9. **Rule for every sim state that changes chassis forces** (boosting, drifting, compactor drive
   scale, frozen in countdown, …): it must be visible to the Guest in `status_flags`, so the
   prediction applies the same forces as the Host.

### 3.3 Host Input Queue
Host keeps a jitter queue of Guest inputs (target depth `net.host_input_queue_target`, default `2`)
and consumes **exactly one input per physics tick**. Empty queue → repeat the last input
(logged `[NET] input_starved`); after `net.input_starved_neutral_ticks` consecutive starved ticks
(default `12`), Host forces a neutral input (`steer = 0`, `throttle = 0` (brake & hold), `fire = false`) and
logs `[NET] input_starved_neutral`. Depth `> 4` → drop the oldest to catch up (slow-mo needs no
special case: both sides keep ticking at `60 Hz`, ADR 0002).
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
  Own-car prediction during the transition follows §3.2 item 4.
- **Presentation time of events.** Every `combat_event` carries the Host `sim_tick` (§4.1). Events
  about the world or the opponent (explosions, hits on the Host car, prop destruction, pickups) are
  presented when the Guest's interpolation playhead reaches that tick, so an explosion never appears
  before the delayed missile reaches its target. Events about the Guest's **own** car (hits taken,
  denied requests, own pickups) and `slow_mo_trigger` are presented immediately.
- **Compactor (symmetric rule):** while snapshot bit 5 (`grabbed_in_compactor`) is set on a car,
  the Guest puts that car in `PUPPET` mode and attaches it to the `CompactorBay` of the **locally
  shown** Crusher — the interpolated remote Crusher when the Guest is the victim, its own predicted
  Crusher when the Guest drives the truck. The victim therefore moves as smoothly as the truck it
  sits in (no per-snapshot snapping). `compactor_grab` events drive VFX/SFX/haptics only.
  - **Guest as victim:** when bit 5 clears, the car returns to `PREDICTED`; the eject launch is a
    Host impulse, handled by authority-follow (§3.2 item 3, `external_impulse`).
  - **Guest as Crusher:** Host applies a small lag-compensated capture tolerance (checking against
    the target's position up to `RTT/2 + interp_buffer`, capped at `200 ms`, via
    `Authority.rewound_position(slot, ms)`), and `whiff` triggers a short cooldown without
    consuming the Special charge (game-design §5.1). The Crusher's `status_flags` bit 8
    (`compactor_active`) makes the Guest's prediction apply `weapons.compactor_drive_scale`. On
    `eject`, Guest smoothly blends the victim from `CompactorBay` into the interpolated Host
    trajectory over `150 ms` (instead of snapping backward into the `100 ms`-old buffer).
- **Props:** reliable `prop_destroyed` is authoritative and immediate, **provided
  `event.round_index == current_round_index`** (stale events from a previous round are ignored). The
  snapshot bitmask may only *clear* bits within a round (late snapshots can never resurrect a prop);
  if the bitmask clears a prop before `prop_destroyed` arrives, Guest hides it immediately and still
  plays the explosion VFX exactly once when `prop_destroyed` arrives. A new `round_index` resets all
  props to intact. Barrels are static until destroyed (game-design §7.1), so no transforms are synced.
  Cars never collide with barrels (ADR 0002 item 4), so a Guest drives through a barrel and sees it
  explode about one RTT later; an intact guardrail the Host already broke may stop the Guest's
  predicted car for a moment, which resolves as a normal correction.
- **Projectiles:** at most `16` per snapshot. If more exist, priority = mines → homing/Swarm →
  Sky Mortar shells → rockets → plasma, then nearest to the Guest car. A projectile missing from a
  snapshot is extrapolated `≤ 150 ms`, then hidden. Auto-Cannon is hitscan: never a projectile.

## 4. Wire Protocol

### 4.1 Reliable Control & Combat Events (UTF-8 JSON, frame prefix `0x10`)
Sent over Nearby `Payload.fromBytes` / ENet channel 0. **Max frame size `30 000 B`** (Nearby's
`BYTES` limit is `32 768 B`); the codec asserts it.
- `hello`: `{ "protocol_version": 2, "app": "0.3.0", "name": "Player", "sim_schema_hash": "<sha256 hex>", "sim_defaults_hash": "<sha256 hex>" }`
  `protocol_version` mismatch → `reject` (`reason: "incompatible_protocol"`),
  `sim_schema_hash` mismatch → `reject` (`reason: "incompatible_tuning_schema"`),
  `sim_defaults_hash` mismatch → `reject` (`reason: "incompatible_tuning_defaults"`). All three
  show "Update the app on both phones".
- `lobby_state`: `{ "host_car": "interceptor", "guest_car": "bruiser", "arena": "rooftop_helipad", "host_ready": true, "guest_ready": false, "coop": false, "bot_level": 1 }`
  — `coop` / `bot_level` (`0` easy .. `2` hard) are the Host's match mode (T-059); the Guest only shows them;
  — when the **sender's own** car is a vehicle pack (`pack.<id>`, ADR 0023) it adds `pack_spec`:
  `{ "id", "version", "sha256" (of the zip, "" if unknown), "name", "base", "chassis", "special", "charges", "physics": { 13 fields } }`,
  max `2048 B`. The receiver registers it as the transient car `pack.<id>@peer` (base visual) and
  downloads the same pack from its own library in the background; malformed → `reject`
  (`reason: "incompatible_vehicle_pack"`).
- `match_start`: `{ "match_id": "8f9c2a1e", "arena": "rooftop_helipad", "host_car": "interceptor", "guest_car": "bruiser", "seed": 918273, "tuning_diff": { ... }, "sim_config_hash": "<sha256 hex>" }`
  — `match_id` is a Host-generated random non-zero `u32` hex string (new value on every rematch);
  `tuning_diff` contains **only `sim`-scope keys** (ADR 0009, §4.3); `sim_config_hash` is the hash
  of the Host's **effective** `sim` config — the Guest recomputes it after applying the diff and
  answers `reject` (`reason: "incompatible_session_tuning"`) on mismatch. When a car is a vehicle
  pack, `pack_hash`: `[host, guest]` carries the hash of each car's pack physics + Special ("" for a
  roster car); mismatch → `reject` (`"incompatible_vehicle_pack"`). Downloads pause during a match.
  Co-op (T-059) adds `bots`: `[car, car]`, two roster cars for slots `2` and `3`; its presence is what
  makes the match co-op. Anything but two known roster ids → the message is rejected.
- `combat_event` (one-shot gameplay events, defined in `game/core/sim_event_schema.gd`, ADR 0015):
  envelope fields always present: `match_id`, `event_seq` (`u32`, monotonic per match), `sim_tick`
  (Host tick of the event, for presentation timing §3.5), `kind`, `data`.
  **Type normalization:** JSON turns every number into a float and has no vectors. The schema
  declares each field's type (`int`, `float`, `bool`, `string`, `vec3` as `[x, y, z]`) and
  `SimEventSchema.normalize(kind, data)` coerces to exactly those types on **both** paths (local
  `Authority.emit` and network receive), so Solo/Host/Guest listeners always get identical types
  (unit test: emit → encode → decode → deep-equal including types). `kind` payloads:
  - `weapon_fired` (`shooter`, `slot`: `"standard"|"special"`, `weapon_id`, `pos`, `dir`, `target_pos`, `proj_id`)
  - `hit_confirmed` (`target`, `dmg`, `hp_after`, `pos`, `source`: `weapon_id|"ram"|"barrel"|"fall"`)
    — Auto-Cannon hits are aggregated per `100 ms` per target (summed `dmg`) to bound JSON volume.
  - `boost_denied` / `special_denied` (`player_slot`)
  - `compactor_grab` (`crusher_slot`, `victim_slot`, `phase`: `"grab"|"crush"|"eject"|"cancel"|"whiff"`, `eject_vel`)
  - `slow_mo_trigger` (`time_scale`, `duration_real_ms`, `focus_pos`, `reason`: `"impact"|"special"|"compactor"|"barrels"|"ko"`)
  - `prop_destroyed` (`prop_id`, `kind`: `"fuel_barrel"|"gas_pump"`, `pos`) — presentation; the
    snapshot `intact_props_mask` is the truth (a stale event is undone by the next snapshot)
  - `special_fired` (`player_slot`, `special`: Special `REF_ID`, `pos`) — one-shot Special presentation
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

1. **`InputPacket` (Guest → Host, `12 + 4·n` bytes, `n = 1..12`, max `60 B`):**
   - `u8 packet_type` (`0x01`)
   - `u32 match_id_hash` (low 32 bits of `match_id`)
   - `u32 newest_seq` (Guest physics tick of the newest entry)
   - `u8 count` (`n`) — entries cover seqs `newest_seq - n + 1 .. newest_seq`
   - `n ×` per-tick input: `i16 steer_permille` (`-1000..+1000`), `i8 throttle_pct`
     (`-100..+100`, lever × 100), `u8 held_flags` (bit 0 = `fire_standard_held`)
   - `u8 boost_counter` — wrapping counter, `+1` per Boost request
   - `u8 special_counter` — wrapping counter, `+1` per Special tap

   Every packet repeats the newest `n` ticks with **`n = clamp(2 · ceil(60 / send_hz), 4, 12)`**
   (`4` at `60`/`30 Hz`, `6` at `20 Hz`, `8` at `15 Hz`), so every send rate — including the
   degraded Nearby rates of §5.1 — still survives one lost or backpressure-dropped packet. One-shot
   actions are **counters, not bits**. The Guest records the send time of each `newest_seq`; the
   time until a snapshot acknowledges it in `last_input_seq` is the **RTT sample** (≈ 30 samples/s;
   `ping`/`pong` is liveness only).

2. **`StateSnapshotPacket` (Host → Guest at 30 Hz, `34 B + 47 B` per car `+ 19 B` per projectile, max 16 → ≤ `432 B` in a duel, ≤ `526 B` in co-op):**
   - `u8 packet_type` (`0x02`), `u32 match_id_hash`, `u32 snapshot_seq` (monotonic per match),
     `u32 sim_tick`, `u32 last_input_seq`
   - `u16 round_time_ms_div10`, `u8 match_phase`, `u8 round_index`, `u8 time_scale_percent`
     (`100` normal; slow-mo values from `slowmo.*`, e.g. `35` / `22`)
   - `u64 intact_props_bitmask` (≤ 48 props per arena, game-design §7.1)
   - `u16 active_pickups_bitmask` (≤ 16 pickup pads)
   - `u8 car_count` (`2` duel, `4` co-op: slots `0` Host, `1` Guest, `2`–`3` bots)
   - **`car_count` × `CarSnapshot` (47 B each):**
     - `f32 x, y, z` (12 B) · `i16 qx, qy, qz, qw` (quaternion × 32767, 8 B) · `i16 vx, vy, vz`
       (cm/s, 6 B) · `i16 wx, wy, wz` (angular velocity, mrad/s, 6 B — needed for tumbling cars)
     - `i16 hp` (2 B) · `u8 boost_meter`, `u8 standard_weapon_id`, `u8 standard_ammo`,
       `u8 special_ammo` (4 B) · 3 × (`u8 weapon_id`, `u8 ammo`) inventory (6 B) · `u16 status_flags` (2 B: bit 0 boosting, 1 drifting, 2 burning,
       3 missile_locked_warning, 4 invulnerable, 5 grabbed_in_compactor, 6 firing_standard,
       7 braking, 8 compactor_active, 9 external_impulse, 10 frozen (countdown/respawn),
       11 drone, 12–13 slot of the Crusher holding this car (valid with bit 5), 14–15 reserved = 0) · `i8 steer_visual` (1 B)
   - `u8 projectile_count` + `ProjectileSnapshot` × N (`u16 id`, `u8 type`, `f32 x, y, z`, `i16 yaw`,
     `i16 pitch` = 19 B; mines included; priority rules §3.5).

Codec round-trip tests (encode → decode → equal, sizes asserted) live in `game/tests/unit/`.
Projectile `type` ids and `standard_weapon_id`s are assigned by `WeaponRegistry` (never reused).
The codec is split from the start (300-line cap, ADR 0008): `game/core/net_codec.gd` (packet types,
framing constants), `net_codec_input.gd`, `net_codec_snapshot.gd`, `net_codec_reliable.gd`.

**Snapshot replication hooks (ADR 0015).** The decoded snapshot is a `SnapshotState` object
(`game/core/snapshot_state.gd`). `game/net/` never knows individual features: on the Host,
`host_session` calls `Authority.collect_snapshot(state)`, which runs every writer registered with
`Authority.register_snapshot_writer(callable)`; on the Guest, `guest_session` calls
`Authority.apply_snapshot(playout, newest)` (interpolated playout state + newest raw state), which
runs every reader registered with `Authority.register_snapshot_reader(callable)`. Each feature task
registers its own writer **and** reader (its Guest-side view), so features sync without editing
`game/net/`.

### 4.3 Session Tuning (ADR 0009)
- `sim_schema_hash` = SHA-256 of the canonical key-sorted representation of all `sim`-scope schema
  entries (`type/min/max/step` with explicit fixed-precision float formatting, e.g. `%.6f`, so hashes
  are identical across macOS/Android/x86_64). Computed at startup on both phones.
- `sim_defaults_hash` = SHA-256 of the canonical key-sorted representation of all `sim`-scope
  defaults (same explicit float formatting). Computed at startup on both phones.
- **Exact values on both phones:** `TuningConfig` quantizes every numeric value to its schema
  `step` whenever it is set, imported or loaded, and all tuning JSON (overrides file, `tuning_diff`,
  `COPY DIFF JSON`) is written with `JSON.stringify(..., full_precision = true)` (Godot's default
  keeps only 14 significant digits). `match_start.sim_config_hash` (same canonical formatting as
  the hashes above, over the Host's effective `sim` config) is verified by the Guest (§4.1).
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
  `isLocationEnabled(): Boolean`, `isBluetoothEnabled(): Boolean`, `isWifiEnabled(): Boolean`,
  `requestEnableBluetooth()` (system dialog), `getDisplayRotation(): Int` (`0..3` =
  `Surface.ROTATION_*`, used by the orientation lock from T-005; shipped in the T-002 stub),
  `startAdvertising(playerName: String)`, `stopAdvertising()`,
  `startDiscovery()`, `stopDiscovery()`, `connectToHost(endpointId: String, playerName: String)`,
  `sendPacket(bytes: ByteArray, reliableOnly: Boolean): Boolean` (returns `false` when dropped by
  backpressure), `getInFlightPayloads(): Int`, `disconnectNearby()` (never `disconnect`: it clashes with `Object.disconnect` and crashes release builds),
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
- **The in-flight counter is only a coarse guard:** `SUCCESS` means "handed to the transport", not
  "delivered", so latency can grow inside the Bluetooth stack while the counter stays low. The
  primary pressure signal is the **input-echo RTT** (§4.2, ~30 samples/s).
- **T-009 scope:** in-flight drop + measurement only. The probe also A/B-tests the fast path over
  one long-lived `Payload.fromStream` per direction against `BYTES` payloads and the result is
  recorded in the go/no-go ADR. The degradation ladder below is implemented in **T-024**, with
  thresholds set from the T-009 probe data (not guessed up front).
- **Adaptive Nearby degradation handling (T-024):** when sustained pressure is detected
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

  Manifest (permissions declared **exclusively** in `android-plugin/src/main/AndroidManifest.xml`,
  never in `game/export_presets.cfg`, which cannot express `maxSdkVersion` or `usesPermissionFlags`;
  the full set is added already in **T-002** together with the `play-services-nearby` dependency so
  manifest-merge conflicts surface in Phase 0; merged output checked by `verify.sh`, ADR 0014):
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
- **Stall recovery (real time):** no packets for `3.0 s` → Host pauses the simulation
  (`get_tree().paused`, never `time_scale = 0`), both reset `Engine.time_scale` to `1.0` and show
  `"Waiting for opponent..."`; packets resume → `3-2-1` resume. After `8.0 s`, or immediately on a
  transport-level disconnect → session ends cleanly; the remaining player returns to the Lobby
  screen (match not counted in stats). Transport polling, sessions, `RealClock` and
  `SlowMoDirector` are `PROCESS_MODE_ALWAYS` — otherwise the paused tree could never see packets
  resume.
- **Backgrounding:** the app going to background stops sending → handled by the rule above. On
  resume the first frame's real-time delta is clamped (`≤ 100 ms`) so timers do not jump.
- **Verification matrix:** the permission decision is a pure function
  `requiredPermissions(sdkInt)` covered by JUnit for API 26–36. Real-device permission/lifecycle
  runs (deny-then-grant, background/resume) are recorded in T-009/T-024 **for the owner's actual
  phones only**; other API levels are covered by the unit tests, not claimed as device-tested.
