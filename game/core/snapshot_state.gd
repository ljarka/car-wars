## Decoded `StateSnapshotPacket` (specs/networking.md §4.2, ADR 0015): header, 2-4 cars, masks,
## projectiles. Host writers fill it (`Authority.collect_snapshot`), Guest readers consume it
## (`Authority.apply_snapshot`). Shared append-only file (ADR 0008): features add fields here and
## in `net_codec_snapshot.gd`. Protocol sizes are wire-format constants, not tuning.
## Public: header fields, `cars: Array[SnapshotState.Car]`, `projectiles`, `add_projectile()`,
## `resize_cars(count)`, `has_flag/set_flag`, `grabber/set_grabber`, `copy()`, `reset()`.
class_name SnapshotState
extends RefCounted

const CAR_COUNT: int = 2
## Players + bots in co-op (T-059).
const MAX_CARS: int = 4
## `status_flags` bits 12-13: slot of the Crusher holding this car (with `GRABBED_IN_COMPACTOR`).
const GRABBER_SHIFT: int = 12
const GRABBER_MASK: int = 0x3
const MAX_PROJECTILES: int = 16
const INV_SLOTS: int = 3
const TIME_SCALE_NORMAL_PERCENT: int = 100

## `CarSnapshot.status_flags` bits.
enum Flag {
	BOOSTING = 0, DRIFTING = 1, BURNING = 2, MISSILE_LOCKED_WARNING = 3, INVULNERABLE = 4,
	GRABBED_IN_COMPACTOR = 5, FIRING_STANDARD = 6, BRAKING = 7, COMPACTOR_ACTIVE = 8,
	EXTERNAL_IMPULSE = 9, FROZEN = 10, DRONE = 11,
}


## One car (41 B on the wire).
class Car:
	extends RefCounted
	var position: Vector3 = Vector3.ZERO
	var rotation: Quaternion = Quaternion.IDENTITY
	var linear_velocity: Vector3 = Vector3.ZERO
	var angular_velocity: Vector3 = Vector3.ZERO
	var hp: int = 0
	var boost_meter: int = 0
	var standard_weapon_id: int = 0
	var standard_ammo: int = 0
	var special_ammo: int = 0
	var inv_weapon_ids: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var inv_ammos: PackedInt32Array = PackedInt32Array([0, 0, 0])
	var status_flags: int = 0
	var steer_visual: int = 0

	func copy() -> Car:
		var c: Car = Car.new()
		c.position = position
		c.rotation = rotation
		c.linear_velocity = linear_velocity
		c.angular_velocity = angular_velocity
		c.hp = hp
		c.boost_meter = boost_meter
		c.standard_weapon_id = standard_weapon_id
		c.standard_ammo = standard_ammo
		c.special_ammo = special_ammo
		c.inv_weapon_ids = inv_weapon_ids.duplicate()
		c.inv_ammos = inv_ammos.duplicate()
		c.status_flags = status_flags
		c.steer_visual = steer_visual
		return c


## One projectile or mine (19 B on the wire); `type` ids come from `WeaponRegistry`.
class Projectile:
	extends RefCounted
	var id: int = 0
	var type: int = 0
	var position: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	var pitch: float = 0.0

	func copy() -> Projectile:
		var p: Projectile = Projectile.new()
		p.id = id
		p.type = type
		p.position = position
		p.yaw = yaw
		p.pitch = pitch
		return p


var match_id_hash: int = 0
var snapshot_seq: int = 0
var sim_tick: int = 0
var last_input_seq: int = 0
var round_time_ms: int = 0
var match_phase: int = 0
var round_index: int = 0
var time_scale_percent: int = TIME_SCALE_NORMAL_PERCENT
var intact_props_mask: int = 0
var active_pickups_mask: int = 0
var cars: Array[Car] = []
var projectiles: Array[Projectile] = []


func _init() -> void:
	reset()


func reset() -> void:
	match_id_hash = 0
	snapshot_seq = 0
	sim_tick = 0
	last_input_seq = 0
	round_time_ms = 0
	match_phase = 0
	round_index = 0
	time_scale_percent = TIME_SCALE_NORMAL_PERCENT
	intact_props_mask = 0
	active_pickups_mask = 0
	cars.clear()
	for i: int in CAR_COUNT:
		cars.append(Car.new())
	projectiles.clear()


func resize_cars(count: int) -> void:
	while cars.size() > count:
		cars.pop_back()
	while cars.size() < count:
		cars.append(Car.new())


## Appends a projectile; false (and nothing added) once `MAX_PROJECTILES` is reached.
func add_projectile(p: Projectile) -> bool:
	if projectiles.size() >= MAX_PROJECTILES:
		return false
	projectiles.append(p)
	return true


func has_flag(slot: int, flag: Flag) -> bool:
	return (cars[slot].status_flags >> flag) & 1 == 1


func set_flag(slot: int, flag: Flag, on: bool) -> void:
	if on:
		cars[slot].status_flags |= 1 << flag
	else:
		cars[slot].status_flags &= ~(1 << flag)


func grabber(slot: int) -> int:
	return (cars[slot].status_flags >> GRABBER_SHIFT) & GRABBER_MASK


func set_grabber(slot: int, by_slot: int) -> void:
	cars[slot].status_flags &= ~(GRABBER_MASK << GRABBER_SHIFT)
	cars[slot].status_flags |= (by_slot & GRABBER_MASK) << GRABBER_SHIFT


func copy() -> SnapshotState:
	var s: SnapshotState = SnapshotState.new()
	s.match_id_hash = match_id_hash
	s.snapshot_seq = snapshot_seq
	s.sim_tick = sim_tick
	s.last_input_seq = last_input_seq
	s.round_time_ms = round_time_ms
	s.match_phase = match_phase
	s.round_index = round_index
	s.time_scale_percent = time_scale_percent
	s.intact_props_mask = intact_props_mask
	s.active_pickups_mask = active_pickups_mask
	s.cars.clear()
	for c: Car in cars:
		s.cars.append(c.copy())
	for p: Projectile in projectiles:
		s.projectiles.append(p.copy())
	return s
