## Binary codec for `StateSnapshotPacket` <-> `SnapshotState` (Host -> Guest, `34 + 47*C + 19*N`
## bytes for C = 2-4 cars, max 16 projectiles -> 432 B duel, 526 B co-op; specs/networking.md §4.2). Little-endian `StreamPeerBuffer`.
## Shared append-only file (ADR 0008). Pure `RefCounted`.
## Public: `BASE_BYTES`, `CAR_BYTES`, `PROJECTILE_BYTES`, `expected_size(proj_count, car_count)`,
## `encode(state) -> PackedByteArray`, `decode(bytes) -> SnapshotState`.
class_name NetCodecSnapshot
extends RefCounted

const HEADER_BYTES: int = 33
const CAR_BYTES: int = 47
const PROJECTILE_BYTES: int = 19
const BASE_BYTES: int = HEADER_BYTES + CAR_BYTES * SnapshotState.CAR_COUNT + 1  # duel, no projectiles
const QUAT_SCALE: float = 32767.0
const VEL_SCALE: float = 100.0      # m/s -> cm/s
const ANG_VEL_SCALE: float = 1000.0 # rad/s -> mrad/s
const ANGLE_SCALE: float = 10000.0  # rad -> 0.0001 rad (covers [-PI, PI])
const I16_MIN: int = -32768
const I16_MAX: int = 32767


static func expected_size(projectile_count: int, car_count: int = SnapshotState.CAR_COUNT) -> int:
	return HEADER_BYTES + CAR_BYTES * car_count + 1 + PROJECTILE_BYTES * projectile_count


static func encode(state: SnapshotState) -> PackedByteArray:
	var proj_n: int = mini(state.projectiles.size(), SnapshotState.MAX_PROJECTILES)
	var peer: StreamPeerBuffer = StreamPeerBuffer.new()
	peer.big_endian = false
	peer.put_u8(NetCodec.PacketType.SNAPSHOT)
	peer.put_u32(state.match_id_hash & 0xFFFFFFFF)
	peer.put_u32(state.snapshot_seq & 0xFFFFFFFF)
	peer.put_u32(state.sim_tick & 0xFFFFFFFF)
	peer.put_u32(state.last_input_seq & 0xFFFFFFFF)
	peer.put_u16(clampi(state.round_time_ms / 10, 0, 0xFFFF))
	peer.put_u8(state.match_phase & 0xFF)
	peer.put_u8(state.round_index & 0xFF)
	peer.put_u8(state.time_scale_percent & 0xFF)
	peer.put_u64(state.intact_props_mask)
	peer.put_u16(state.active_pickups_mask & 0xFFFF)
	var car_n: int = mini(state.cars.size(), SnapshotState.MAX_CARS)
	peer.put_u8(car_n)
	for i: int in car_n:
		_write_car(peer, state.cars[i])
	peer.put_u8(proj_n)
	for i: int in proj_n:
		_write_projectile(peer, state.projectiles[i])
	return peer.data_array


## Decodes bytes into a `SnapshotState`, or `null` if malformed.
static func decode(bytes: PackedByteArray) -> SnapshotState:
	if bytes.size() < BASE_BYTES or bytes[0] != NetCodec.PacketType.SNAPSHOT:
		return null
	var peer: StreamPeerBuffer = StreamPeerBuffer.new()
	peer.big_endian = false
	peer.data_array = bytes
	var _ptype: int = peer.get_u8()
	var s: SnapshotState = SnapshotState.new()
	s.match_id_hash = peer.get_u32()
	s.snapshot_seq = peer.get_u32()
	s.sim_tick = peer.get_u32()
	s.last_input_seq = peer.get_u32()
	s.round_time_ms = peer.get_u16() * 10
	s.match_phase = peer.get_u8()
	s.round_index = peer.get_u8()
	s.time_scale_percent = peer.get_u8()
	s.intact_props_mask = peer.get_u64()
	s.active_pickups_mask = peer.get_u16()
	var car_n: int = peer.get_u8()
	if car_n < SnapshotState.CAR_COUNT or car_n > SnapshotState.MAX_CARS \
			or bytes.size() < expected_size(0, car_n):
		return null
	s.resize_cars(car_n)
	for i: int in car_n:
		s.cars[i] = _read_car(peer)
	var proj_n: int = peer.get_u8()
	if proj_n > SnapshotState.MAX_PROJECTILES or bytes.size() != expected_size(proj_n, car_n):
		return null
	for i: int in proj_n:
		s.projectiles.append(_read_projectile(peer))
	return s


static func _write_car(peer: StreamPeerBuffer, c: SnapshotState.Car) -> void:
	peer.put_float(c.position.x)
	peer.put_float(c.position.y)
	peer.put_float(c.position.z)
	var q: Quaternion = c.rotation.normalized() if c.rotation.length_squared() > 0.0 else Quaternion.IDENTITY
	peer.put_16(clampi(roundi(q.x * QUAT_SCALE), I16_MIN, I16_MAX))
	peer.put_16(clampi(roundi(q.y * QUAT_SCALE), I16_MIN, I16_MAX))
	peer.put_16(clampi(roundi(q.z * QUAT_SCALE), I16_MIN, I16_MAX))
	peer.put_16(clampi(roundi(q.w * QUAT_SCALE), I16_MIN, I16_MAX))
	_put_vec3_i16(peer, c.linear_velocity, VEL_SCALE)
	_put_vec3_i16(peer, c.angular_velocity, ANG_VEL_SCALE)
	peer.put_16(clampi(c.hp, I16_MIN, I16_MAX))
	peer.put_u8(clampi(c.boost_meter, 0, 255))
	peer.put_u8(c.standard_weapon_id & 0xFF)
	peer.put_u8(c.standard_ammo & 0xFF)
	peer.put_u8(c.special_ammo & 0xFF)
	for i: int in SnapshotState.INV_SLOTS:
		peer.put_u8((c.inv_weapon_ids[i] if i < c.inv_weapon_ids.size() else 0) & 0xFF)
		peer.put_u8((c.inv_ammos[i] if i < c.inv_ammos.size() else 0) & 0xFF)
	peer.put_u16(c.status_flags & 0xFFFF)
	peer.put_8(clampi(c.steer_visual, -128, 127))


static func _read_car(peer: StreamPeerBuffer) -> SnapshotState.Car:
	var c: SnapshotState.Car = SnapshotState.Car.new()
	c.position = Vector3(peer.get_float(), peer.get_float(), peer.get_float())
	var q: Quaternion = Quaternion(
		float(peer.get_16()) / QUAT_SCALE, float(peer.get_16()) / QUAT_SCALE,
		float(peer.get_16()) / QUAT_SCALE, float(peer.get_16()) / QUAT_SCALE)
	c.rotation = q.normalized() if q.length_squared() > 0.0 else Quaternion.IDENTITY
	c.linear_velocity = _get_vec3_i16(peer, VEL_SCALE)
	c.angular_velocity = _get_vec3_i16(peer, ANG_VEL_SCALE)
	c.hp = peer.get_16()
	c.boost_meter = peer.get_u8()
	c.standard_weapon_id = peer.get_u8()
	c.standard_ammo = peer.get_u8()
	c.special_ammo = peer.get_u8()
	for i: int in SnapshotState.INV_SLOTS:
		c.inv_weapon_ids[i] = peer.get_u8()
		c.inv_ammos[i] = peer.get_u8()
	c.status_flags = peer.get_u16()
	c.steer_visual = peer.get_8()
	return c


static func _write_projectile(peer: StreamPeerBuffer, p: SnapshotState.Projectile) -> void:
	peer.put_u16(p.id & 0xFFFF)
	peer.put_u8(p.type & 0xFF)
	peer.put_float(p.position.x)
	peer.put_float(p.position.y)
	peer.put_float(p.position.z)
	peer.put_16(clampi(roundi(p.yaw * ANGLE_SCALE), I16_MIN, I16_MAX))
	peer.put_16(clampi(roundi(p.pitch * ANGLE_SCALE), I16_MIN, I16_MAX))


static func _read_projectile(peer: StreamPeerBuffer) -> SnapshotState.Projectile:
	var p: SnapshotState.Projectile = SnapshotState.Projectile.new()
	p.id = peer.get_u16()
	p.type = peer.get_u8()
	p.position = Vector3(peer.get_float(), peer.get_float(), peer.get_float())
	p.yaw = float(peer.get_16()) / ANGLE_SCALE
	p.pitch = float(peer.get_16()) / ANGLE_SCALE
	return p


static func _put_vec3_i16(peer: StreamPeerBuffer, v: Vector3, scale: float) -> void:
	peer.put_16(clampi(roundi(v.x * scale), I16_MIN, I16_MAX))
	peer.put_16(clampi(roundi(v.y * scale), I16_MIN, I16_MAX))
	peer.put_16(clampi(roundi(v.z * scale), I16_MIN, I16_MAX))


static func _get_vec3_i16(peer: StreamPeerBuffer, scale: float) -> Vector3:
	return Vector3(
		float(peer.get_16()) / scale,
		float(peer.get_16()) / scale,
		float(peer.get_16()) / scale)
