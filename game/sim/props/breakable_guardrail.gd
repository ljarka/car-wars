## Breakable guardrail segment (T-015, game-design §7.1, ADR 0002 item 4): a solid steel rail on
## `barriers` (cars bounce off it) + `props` (hitscan / projectiles hit it). Authority only: an
## `Area3D` (mask `vehicles`) a little larger than the rail breaks it **just before contact** when a
## car inside is at `>= weapons.guardrail_break_speed_mps` (the car is never slowed by it), and
## weapon / blast damage (`apply_prop_damage`, `weapons.guardrail_hp`) breaks it too. Static —
## never pushed. Broken: collider off, rail hidden, posts bent; `prop_destroyed` (kind `guardrail`)
## on every peer; Guest truth = snapshot `intact_props_mask` bit `prop_index`. Resets per round.
## Same interface as `DestructibleProp` (group `destructible_props`).
## Public: `prop_kind`, `prop_index`, `hp`, `max_hp`, `destroyed`, `length_m`,
## `setup(index, pos, yaw_deg, length_m, cars, authority)`, `teardown()`, `reset_round()`,
## `apply_prop_damage(amount, source)`, `is_presented_destroyed()`.
class_name BreakableGuardrail
extends StaticBody3D

const LAYER_PROPS: int = 4
const LAYER_BARRIERS: int = 128
const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2
const MASK_BITS: int = 64
const RAIL_H: float = 0.95
const RAIL_T: float = 0.3

var prop_kind: String = "guardrail"
var prop_index: int = 0
var max_hp: int = 30
var hp: int = 30
var destroyed: bool = false
var length_m: float = 4.0

var _cars: Array[ChassisPhysics] = []
var _auth: Node = null
var _col: CollisionShape3D = null
var _sensor: Area3D = null
var _rail: Node3D = null
var _shown_destroyed: bool = false
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()
var _last_tick: int = -1
var _guard_tick: int = -1


func setup(index: int, pos: Vector3, yaw_deg: float, p_length_m: float, cars: Array[ChassisPhysics],
		authority: Node = null) -> void:
	prop_index = index
	length_m = maxf(1.0, p_length_m)
	max_hp = Tuning.get_int("weapons.guardrail_hp")
	hp = max_hp
	destroyed = false
	_cars = cars
	_auth = authority if authority != null else Authority
	position = pos
	rotation_degrees.y = yaw_deg
	collision_layer = LAYER_BARRIERS | LAYER_PROPS
	collision_mask = 0
	add_to_group(&"destructible_props")
	if _rail == null:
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
		_break()


func is_presented_destroyed() -> bool:
	return _shown_destroyed


func _physics_process(_delta: float) -> void:
	if destroyed or _auth == null or not _auth.is_authority:
		return
	var limit: float = Tuning.get_float("weapons.guardrail_break_speed_mps")
	for body: Node3D in _sensor.get_overlapping_bodies():
		if body is ChassisPhysics and (body as ChassisPhysics).linear_velocity.length() >= limit:
			_break()
			return


func _break() -> void:
	if destroyed:
		return
	destroyed = true
	hp = 0
	_col.disabled = true  # now, not deferred: the car that broke it must pass this very tick
	if not _auth.emit(&"prop_destroyed", {"prop_id": prop_index, "kind": prop_kind, "pos": global_position}):
		present_destroyed()


func present_destroyed() -> void:
	if _shown_destroyed:
		return
	_shown_destroyed = true
	_col.set_deferred(&"disabled", true)
	_rail.visible = false


func present_intact() -> void:
	_shown_destroyed = false
	_col.set_deferred(&"disabled", false)
	_rail.visible = true


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"prop_destroyed" and int(data.get("prop_id", -1)) == prop_index:
		_guard_tick = _last_tick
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
	elif not intact:
		present_destroyed()


func _build_nodes() -> void:
	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length_m, RAIL_H, RAIL_T)
	_col.shape = box
	_col.position = Vector3(0.0, RAIL_H * 0.5, 0.0)
	add_child(_col)
	_sensor = Area3D.new()
	_sensor.collision_layer = LAYER_HAZARDS
	_sensor.collision_mask = MASK_VEHICLES
	_sensor.monitorable = false
	var s_col := CollisionShape3D.new()
	var s_box := BoxShape3D.new()
	var margin: float = Tuning.get_float("weapons.guardrail_sensor_m")
	s_box.size = Vector3(length_m + margin, RAIL_H + 1.0, RAIL_T + margin * 2.0)
	s_col.shape = s_box
	s_col.position = _col.position
	_sensor.add_child(s_col)
	add_child(_sensor)
	var steel: Material = load(LayoutSchema.MATERIALS["metal"]) as Material
	_rail = Node3D.new()
	_rail.name = "Rail"
	add_child(_rail)
	for y: float in [0.55, 0.85]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(length_m, 0.18, 0.08)
		beam.mesh = bm
		beam.material_override = steel
		beam.position = Vector3(0.0, y, 0.0)
		_rail.add_child(beam)
	for x: float in [-length_m * 0.5 + 0.1, length_m * 0.5 - 0.1]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.12, RAIL_H, 0.12)
		post.mesh = pm
		post.material_override = steel
		post.position = Vector3(x, RAIL_H * 0.5, 0.1)
		add_child(post)
