## Viper's Special (`spc:swarm_storm`): launches a staggered salvo of 6 homing micro-rockets from
## the roof pod (`RoofMount`) through `ProjectilePool` so Host and Guest replicate them identically.
class_name SwarmStormSpecial
extends Node3D

const REF_ID: String = "spc:swarm_storm"
const ROCKET_COUNT: int = 6
const FIRE_INTERVAL_S: float = 0.07
const LAUNCH_SPEED_MPS: float = 34.0

var _car: ChassisPhysics = null
var _slot: int = 0
var _cars: Array[ChassisPhysics] = []
var _pool: ProjectilePool = null
var _auth: Node = null
var _queued: int = 0
var _timer_s: float = 0.0


func setup(car: ChassisPhysics, slot: int, cars: Array[ChassisPhysics], pool: ProjectilePool,
		authority: Node = null) -> void:
	_car = car
	_slot = slot
	_cars = cars
	_pool = pool
	_auth = authority if authority != null else Authority


func teardown() -> void:
	cancel("teardown")
	_car = null
	_cars.clear()
	_pool = null
	_auth = null


func cancel(_why: String) -> void:
	_queued = 0
	_timer_s = 0.0


func try_activate() -> bool:
	if _car == null or not is_instance_valid(_car) or _pool == null or _auth == null or not _auth.is_authority:
		return false
	if _queued > 0:
		return false
	_queued = ROCKET_COUNT
	_timer_s = 0.0
	_fire_one()
	return true


func _physics_process(delta: float) -> void:
	if _queued <= 0:
		return
	_timer_s -= delta
	if _timer_s <= 0.0:
		_fire_one()


func _fire_one() -> void:
	if _car == null or not is_instance_valid(_car) or _pool == null:
		_queued = 0
		return
	var idx: int = ROCKET_COUNT - _queued
	_queued -= 1
	_timer_s = FIRE_INTERVAL_S
	var target_slot: int = 1 - _slot if _cars.size() >= 2 else -1
	var mount: Node3D = _car.get_node_or_null("RoofMount") as Node3D
	var origin: Vector3 = mount.global_position + Vector3.UP * 0.25 if mount != null \
		else _car.global_position + Vector3.UP * 1.1
	var fwd: Vector3 = (-_car.global_basis.z).normalized()
	var right: Vector3 = _car.global_basis.x.normalized()
	var spread_x: float = (float(idx % 3) - 1.0) * 0.24
	var launch_dir: Vector3 = (fwd + right * spread_x + Vector3.UP * 0.22).normalized()
	_pool.spawn(WeaponRegistry.PROJ_ROCKET, _slot, origin, launch_dir * LAUNCH_SPEED_MPS, {
		"target": target_slot,
		"locked": target_slot >= 0,
	})
