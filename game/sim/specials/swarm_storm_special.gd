## Viper's Special (`spc:swarm_storm`): launches a staggered salvo of 6 homing micro-rockets from
## the perimeter launch ports around Viper's roof pod. Ports are dark empty holes by default and
## glow pulsing red while a Special charge is held. Each rocket is a pooled `PROJ_ROCKET` (snapshot +
## `ProjectileView` = Guest view) locked only when the opponent is inside `±swarm_storm_lock_deg`
## (unlocked ones fly on their fan line), `swarm_storm_damage` each, source `spc:swarm_storm`; the
## first hit of an activation requests Heavy Impact slow-mo. Public: `REF_ID`, `setup(...)`,
## `teardown()`, `cancel(why)`, `try_activate() -> bool`.
class_name SwarmStormSpecial
extends Node3D

const REF_ID: String = "spc:swarm_storm"
const ROCKET_COUNT: int = 6
const FIRE_INTERVAL_S: float = 0.07
const LAUNCH_SPEED_MPS: float = 34.0
## 6 perimeter port origins in `Visual/Model` space (front L/R, mid L/R, rear L/R).
const PORTS_MODEL: Array[Vector3] = [
	Vector3(0.17, 1.36, 0.16),
	Vector3(-0.17, 1.36, 0.16),
	Vector3(0.37, 1.36, 0.01),
	Vector3(-0.37, 1.36, 0.01),
	Vector3(0.37, 1.36, -0.21),
	Vector3(-0.37, 1.36, -0.21),
]
## Outward fan offsets (car-local X right, Y up) per port so rockets burst out around the pod.
const PORT_FAN: Array[Vector2] = [
	Vector2(-0.18, 0.24),
	Vector2(0.18, 0.24),
	Vector2(-0.42, 0.28),
	Vector2(0.42, 0.28),
	Vector2(-0.48, 0.34),
	Vector2(0.48, 0.34),
]

var _car: ChassisPhysics = null
var _slot: int = 0
var _cars: Array[ChassisPhysics] = []
var _pool: ProjectilePool = null
var _loadout: WeaponLoadout = null
var _auth: Node = null
var _port_mat: StandardMaterial3D = null
var _port_light: OmniLight3D = null
var _charged: bool = false
var _pulse: float = 0.0
var _queued: int = 0
var _timer_s: float = 0.0
var _slowmo_pending: bool = false


func setup(car: ChassisPhysics, slot: int, cars: Array[ChassisPhysics], pool: ProjectilePool,
		loadout: WeaponLoadout = null, authority: Node = null) -> void:
	_car = car
	_slot = slot
	_cars = cars
	_pool = pool
	_loadout = loadout
	_auth = authority if authority != null else Authority
	_bind_port_glow()
	if _loadout != null:
		_loadout.loadout_changed.connect(_on_loadout_changed)
	_set_charged(_loadout != null and _loadout.special_charges > 0)
	_auth.sim_event.connect(_on_sim_event)


func teardown() -> void:
	cancel("teardown")
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	if _loadout != null and is_instance_valid(_loadout) and _loadout.loadout_changed.is_connected(_on_loadout_changed):
		_loadout.loadout_changed.disconnect(_on_loadout_changed)
	_loadout = null
	if _port_light != null and is_instance_valid(_port_light):
		_port_light.queue_free()
	_port_light = null
	_port_mat = null
	_charged = false
	_car = null
	_cars.clear()
	_pool = null
	_auth = null


func _bind_port_glow() -> void:
	if _car == null:
		return
	var stack: Array[Node] = [_car]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi.mesh != null:
				for i: int in mi.mesh.get_surface_count():
					var src: Material = mi.mesh.surface_get_material(i)
					if src != null and src.resource_name == "swarm_port":
						if _port_mat == null:
							_port_mat = StandardMaterial3D.new()
							_port_mat.emission_enabled = true
						mi.set_surface_override_material(i, _port_mat)
		for ch: Node in n.get_children():
			stack.append(ch)
	var model: Node3D = _car.get_node_or_null("Visual/Model") as Node3D
	if model != null and _port_mat != null:
		_port_light = OmniLight3D.new()
		_port_light.position = Vector3(0.0, 1.38, -0.10)
		_port_light.light_color = Color(1.0, 0.14, 0.06)
		_port_light.omni_range = 2.6
		_port_light.light_energy = 2.5
		_port_light.visible = false
		model.add_child(_port_light)


func _on_loadout_changed(p_slot: int, _wid: int, _ammo: int, charges: int) -> void:
	if p_slot == _slot:
		_set_charged(charges > 0)


func _set_charged(on: bool) -> void:
	_charged = on
	if _port_light != null and is_instance_valid(_port_light):
		_port_light.visible = on
	if _port_mat == null:
		return
	if on:
		_port_mat.albedo_color = Color(1.0, 0.25, 0.15)
		_port_mat.roughness = 0.15
		_port_mat.emission = Color(1.0, 0.10, 0.04)
		_port_mat.emission_energy_multiplier = 7.5
	else:
		_port_mat.albedo_color = Color(0.02, 0.02, 0.025)
		_port_mat.roughness = 0.8
		_port_mat.emission = Color(0.0, 0.0, 0.0)
		_port_mat.emission_energy_multiplier = 0.0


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
	_slowmo_pending = true
	_fire_one()
	return true


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if _slowmo_pending and kind == &"hit_confirmed" and str(data.get("source", "")) == REF_ID \
			and _auth != null and _auth.is_authority:
		_slowmo_pending = false
		SlowMoDirector.request(SlowMoDirector.IMPACT, data.get("pos", Vector3.ZERO) as Vector3)


func _process(delta: float) -> void:
	if _charged and _port_mat != null:
		_pulse += delta
		var wave: float = 0.5 + 0.5 * sin(_pulse * 7.5)
		_port_mat.emission_energy_multiplier = lerpf(5.5, 10.5, wave)
		if _port_light != null and is_instance_valid(_port_light):
			_port_light.light_energy = lerpf(1.6, 3.4, wave)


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
	var model: Node3D = _car.get_node_or_null("Visual/Model") as Node3D
	var port_idx: int = idx % PORTS_MODEL.size()
	var origin: Vector3 = model.global_transform * PORTS_MODEL[port_idx] if model != null \
		else _car.global_position + Vector3.UP * 0.9
	var fwd: Vector3 = (-_car.global_basis.z).normalized()
	var right: Vector3 = _car.global_basis.x.normalized()
	var fan: Vector2 = PORT_FAN[port_idx]
	var launch_dir: Vector3 = (fwd + right * fan.x + Vector3.UP * fan.y).normalized()
	var lock_deg: float = Tuning.get_float("weapons.swarm_storm_lock_deg")
	var foe: ChassisPhysics = _cars[target_slot] if target_slot >= 0 else null
	var locked: bool = foe != null and is_instance_valid(foe) \
			and fwd.angle_to(foe.global_position - _car.global_position) <= deg_to_rad(lock_deg)
	_pool.spawn(WeaponRegistry.PROJ_ROCKET, _slot, origin, launch_dir * LAUNCH_SPEED_MPS, {
		"target": target_slot, "locked": locked, "seeker_deg": 180.0, "source": REF_ID,
		"damage": Tuning.get_int("weapons.swarm_storm_damage"),
		"turn_deg": Tuning.get_float("weapons.swarm_storm_turn_rate_deg"),
	})
