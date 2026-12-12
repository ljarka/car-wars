## Street lamp post a car can knock down (T-047, Warsaw Bemowo). Solid pole on `world` + `props`
## (slow cars bump into it, hitscan / projectiles hit it). Authority only: an `Area3D` a little
## larger than the pole knocks it over **just before contact** when a car inside moves at
## `>= weapons.lamp_break_speed_mps` and weapon / blast damage
## (`weapons.lamp_hp`) does too. The car that knocks it feels the pole (owner: "na samochodzie powinno
## być czuć jednak jakieś uderzenie"): it loses `weapons.lamp_hit_speed_loss` of its speed (at most
## `lamp_hit_max_loss_mps`) and gets a yaw jolt from the struck side (`lamp_hit_yaw`); every peer
## whose own car is next to a falling lamp shakes its camera (`vfx.lamp_hit_trauma`) and vibrates.
## Knocked: collider off, the post topples about its base away from
## the car (`prop_destroyed` kind `lamp_post`, `pos` = 1 m from the base toward the fall: the event
## schema has no direction field; on every peer) and lies on
## the ground until the round resets. Guest truth = snapshot `intact_props_mask` bit `prop_index`
## (a lamp lost to a missed event falls away from the arena centre). Same interface as
## `BreakableGuardrail` (group `destructible_props`).
## Public: `prop_kind`, `prop_index`, `hp`, `max_hp`, `destroyed`, `fall_yaw`,
## `setup(index, pos, yaw_deg, authority)`, `teardown()`, `reset_round()`,
## `apply_prop_damage(amount, source)`, `is_presented_destroyed()`, `fall_progress()`,
## static `fall_angle(t)`.
class_name KnockableLamp
extends StaticBody3D

const LAYER_WORLD: int = 1
const LAYER_PROPS: int = 4
const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2
const MASK_BITS: int = 64
const LAMP_SCENE: String = "res://assets/generated/warsaw_kit/lamp_post.glb"
const POLE_R: float = 0.16
const POLE_H: float = 6.0
const SENSOR_MARGIN_M: float = 1.1
const FALL_S: float = 0.9
const FEEL_RADIUS_M: float = 4.0
const FALL_DEG: float = 87.0   # rests a few degrees up: the head and arm keep it off the ground

var prop_kind: String = "lamp_post"
var prop_index: int = 0
var max_hp: int = 25
var hp: int = 25
var destroyed: bool = false
var fall_yaw: float = 0.0      # world yaw (radians) the lamp falls toward

var _auth: Node = null
var _col: CollisionShape3D = null
var _sensor: Area3D = null
var _pivot: Node3D = null
var _shown_destroyed: bool = false
var _fall_t: float = -1.0
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()
var _last_tick: int = -1
var _guard_tick: int = -1


func setup(index: int, pos: Vector3, yaw_deg: float, authority: Node = null) -> void:
	prop_index = index
	max_hp = Tuning.get_int("weapons.lamp_hp")
	hp = max_hp
	destroyed = false
	_auth = authority if authority != null else Authority
	position = pos
	rotation_degrees.y = yaw_deg
	collision_layer = LAYER_WORLD | LAYER_PROPS
	collision_mask = 0
	add_to_group(&"destructible_props")
	if _pivot == null:
		_build_nodes()
	present_intact()
	_auth.sim_event.connect(_on_sim_event)
	_writer_cb = Callable(self, "_write_snapshot")
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_auth.register_snapshot_reader(_reader_cb)


func teardown() -> void:
	if _auth == null or not is_instance_valid(_auth):
		_auth = null
		return
	if _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)
	_auth.unregister_snapshot_writer(_writer_cb)
	_auth.unregister_snapshot_reader(_reader_cb)
	_auth = null


func _exit_tree() -> void:
	teardown()


func reset_round() -> void:
	if _auth == null or not _auth.is_authority:
		return
	hp = max_hp
	destroyed = false
	present_intact()


func apply_prop_damage(amount: int, _source: String = "") -> void:
	if destroyed or amount <= 0 or _auth == null or not _auth.is_authority:
		return
	hp = maxi(0, hp - amount)
	if hp <= 0:
		_knock(_away_from_centre())


func is_presented_destroyed() -> bool:
	return _shown_destroyed


## 0 = standing, 1 = lying (presentation).
func fall_progress() -> float:
	return 0.0 if not _shown_destroyed else (1.0 if _fall_t < 0.0 else clampf(_fall_t / FALL_S, 0.0, 1.0))


## Tilt (radians) at `t` seconds into the fall: accelerates like a toppling pole, then a small
## bounce when the head hits the ground.
static func fall_angle(t: float) -> float:
	var u: float = clampf(t / FALL_S, 0.0, 1.0)
	var rest: float = deg_to_rad(FALL_DEG)
	if u < 0.8:
		var k: float = u / 0.8
		return rest * k * k
	var b: float = (u - 0.8) / 0.2
	return rest - deg_to_rad(4.0) * sin(b * PI)


func _physics_process(_delta: float) -> void:
	if destroyed or _auth == null or not _auth.is_authority:
		return
	var limit: float = Tuning.get_float("weapons.lamp_break_speed_mps")
	for body: Node3D in _sensor.get_overlapping_bodies():
		var car: ChassisPhysics = body as ChassisPhysics
		if car != null and car.linear_velocity.length() >= limit:
			var v: Vector3 = car.linear_velocity
			hit_car(car, global_position)
			_knock(atan2(v.x, v.z))
			return


## The pole's push on a car that knocks it: speed loss + a yaw jolt about the car's centre from
## a backward force at the pole (a hit on the right front corner swings the nose right).
static func hit_car(car: ChassisPhysics, pole: Vector3) -> void:
	var v: Vector3 = car.linear_velocity
	var speed: float = v.length()
	if speed < 0.01:
		return
	var loss: float = minf(speed * Tuning.get_float("weapons.lamp_hit_speed_loss"),
			Tuning.get_float("weapons.lamp_hit_max_loss_mps"))
	car.linear_velocity = v * ((speed - loss) / speed)
	var arm: Vector3 = pole - car.global_position
	arm.y = 0.0
	var push: Vector3 = -v.normalized() * car.mass * speed * Tuning.get_float("weapons.lamp_hit_yaw")
	car.apply_torque_impulse(Vector3.UP * arm.cross(push).y)


## Camera shake + vibration when this device's own car is the one at the falling lamp.
func _feel_hit() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var chase: ChaseCamera = cam.get_parent() as ChaseCamera if cam != null else null
	if chase == null or chase.target == null or not is_instance_valid(chase.target):
		return
	var flat: Vector3 = chase.target.global_position - global_position
	flat.y = 0.0
	if flat.length() > FEEL_RADIUS_M:
		return
	chase.add_trauma(Tuning.get_float("vfx.lamp_hit_trauma"))
	HapticsDirector.play(&"landing_thud")


func _process(delta: float) -> void:
	if _fall_t < 0.0:
		return
	_fall_t += delta
	_apply_tilt(fall_angle(_fall_t))
	if _fall_t >= FALL_S:
		_fall_t = -1.0


func _knock(yaw: float) -> void:
	if destroyed:
		return
	destroyed = true
	hp = 0
	fall_yaw = yaw
	_col.disabled = true  # now, not deferred: the car that hit it must pass this very tick
	var toward: Vector3 = global_position + Vector3(sin(yaw), 0.0, cos(yaw))
	if not _auth.emit(&"prop_destroyed", {"prop_id": prop_index, "kind": prop_kind, "pos": toward}):
		present_destroyed()


func present_destroyed(animate: bool = true) -> void:
	if _shown_destroyed:
		return
	_shown_destroyed = true
	_col.set_deferred(&"disabled", true)
	_fall_t = 0.0 if animate else -1.0
	_apply_tilt(0.0 if animate else fall_angle(FALL_S))
	if animate:
		_feel_hit()


func present_intact() -> void:
	_shown_destroyed = false
	_fall_t = -1.0
	_col.set_deferred(&"disabled", false)
	_pivot.transform = Transform3D.IDENTITY


## Tilts the post about its base toward `fall_yaw` (world): axis = horizontal, perpendicular to it.
func _apply_tilt(angle: float) -> void:
	var dir_world := Vector3(sin(fall_yaw), 0.0, cos(fall_yaw))
	var dir_local: Vector3 = global_transform.basis.inverse() * dir_world if is_inside_tree() \
		else Basis(Vector3.UP, rotation.y).inverse() * dir_world
	var axis: Vector3 = Vector3.UP.cross(Vector3(dir_local.x, 0.0, dir_local.z).normalized())
	if axis.length() < 0.01:
		axis = Vector3.RIGHT
	_pivot.transform = Transform3D(Basis(axis.normalized(), angle), Vector3.ZERO)


func _away_from_centre() -> float:
	var p: Vector3 = global_position if is_inside_tree() else position
	return atan2(p.x, p.z) if Vector2(p.x, p.z).length() > 0.5 else 0.0


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"prop_destroyed" and int(data.get("prop_id", -1)) == prop_index:
		_guard_tick = _last_tick
		var d: Vector3 = (data.get("pos", global_position) as Vector3) - global_position
		fall_yaw = atan2(d.x, d.z) if Vector2(d.x, d.z).length() > 0.1 else _away_from_centre()
		present_destroyed()


func _write_snapshot(state: SnapshotState) -> void:
	if prop_index >= MASK_BITS:
		return
	if destroyed:
		state.intact_props_mask &= ~(1 << prop_index)
	else:
		state.intact_props_mask |= 1 << prop_index


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if newest == null or _auth == null or _auth.is_authority or prop_index >= MASK_BITS:
		return
	_last_tick = newest.sim_tick
	var intact: bool = ((newest.intact_props_mask >> prop_index) & 1) == 1
	if intact and newest.sim_tick <= _guard_tick:
		return
	destroyed = not intact
	if intact and _shown_destroyed:
		present_intact()
	elif not intact and not _shown_destroyed:
		fall_yaw = _away_from_centre()
		present_destroyed()


func _build_nodes() -> void:
	_col = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = POLE_R
	cyl.height = POLE_H
	_col.shape = cyl
	_col.position = Vector3(0.0, POLE_H * 0.5, 0.0)
	add_child(_col)
	_sensor = Area3D.new()
	_sensor.collision_layer = LAYER_HAZARDS
	_sensor.collision_mask = MASK_VEHICLES
	_sensor.monitorable = false
	var s_col := CollisionShape3D.new()
	var s_cyl := CylinderShape3D.new()
	s_cyl.radius = POLE_R + SENSOR_MARGIN_M
	s_cyl.height = 2.4
	s_col.shape = s_cyl
	s_col.position = Vector3(0.0, 1.2, 0.0)
	_sensor.add_child(s_col)
	add_child(_sensor)
	_pivot = Node3D.new()
	_pivot.name = "Post"
	add_child(_pivot)
	var packed: PackedScene = load(LAMP_SCENE) as PackedScene
	if packed != null:
		_pivot.add_child(packed.instantiate())
