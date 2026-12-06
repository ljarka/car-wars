## Smashable round hay bale prop for Prairie Farm (Etap A): sits on `props` only so cars drive
## straight through without slowing down; any car overlap or weapon damage (`weapons.hay_bale_hp`)
## bursts it into golden straw chunks with a ground scatter disc. Replicated via `prop_destroyed`
## (`kind = "hay_bale"`) and `SnapshotState.intact_props_mask` (bit `prop_index`); resets per round.
## Public: `prop_kind`, `prop_index`, `hp`, `max_hp`, `destroyed`, `setup(index, pos, yaw_deg, authority)`,
## `teardown()`, `reset_round()`, `apply_prop_damage(amount, source)`, `is_presented_destroyed()`.
class_name SmashableHayBale
extends StaticBody3D

const LAYER_PROPS: int = 4
const MASK_VEHICLES: int = 2
const MASK_BITS: int = 64
const BALE_SCENE: String = "res://assets/generated/farm_kit/hay_bale.glb"
const CHUNK_COUNT: int = 8

var prop_kind: String = "hay_bale"
var prop_index: int = 0
var max_hp: int = 8
var hp: int = 8
var destroyed: bool = false

var _auth: Node = null
var _col: CollisionShape3D = null
var _sensor: Area3D = null
var _visual: Node3D = null
var _scatter: MeshInstance3D = null
var _chunks: Array[MeshInstance3D] = []
var _shown_destroyed: bool = false
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()
var _last_tick: int = -1
var _guard_tick: int = -1


func setup(index: int, pos: Vector3, yaw_deg: float, authority: Node = null) -> void:
	prop_index = index
	max_hp = Tuning.get_int("weapons.hay_bale_hp")
	hp = max_hp
	destroyed = false
	_auth = authority if authority != null else Authority
	position = pos
	rotation_degrees.y = yaw_deg
	collision_layer = LAYER_PROPS
	collision_mask = 0
	add_to_group(&"destructible_props")
	if _visual == null:
		_build_nodes()
	present_intact()
	_auth.sim_event.connect(_on_sim_event)
	_writer_cb = Callable(self, "_write_snapshot")
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_auth.register_snapshot_reader(_reader_cb)


func teardown() -> void:
	PropVisual.reset_hit_feedback(_visual)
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
		_smash()
		return
	if not _auth.emit(&"prop_hit", {"prop_id": prop_index, "kind": prop_kind,
			"dmg": amount, "pos": global_position + Vector3.UP * 0.7}):
		PropVisual.play_hit_feedback(_visual)


func is_presented_destroyed() -> bool:
	return _shown_destroyed


func _smash() -> void:
	if destroyed:
		return
	destroyed = true
	hp = 0
	_set_solid(false)
	if not _auth.emit(&"prop_destroyed", {"prop_id": prop_index, "kind": prop_kind, "pos": global_position}):
		present_destroyed()


func present_destroyed() -> void:
	if _shown_destroyed:
		return
	_shown_destroyed = true
	_set_solid(false)
	PropVisual.reset_hit_feedback(_visual)
	_visual.visible = false
	_scatter.visible = true
	_play_straw_burst()


func present_intact() -> void:
	_shown_destroyed = false
	_set_solid(true)
	PropVisual.reset_hit_feedback(_visual)
	_visual.visible = true
	_scatter.visible = false
	for ch: MeshInstance3D in _chunks:
		ch.visible = false


func _set_solid(on: bool) -> void:
	_col.set_deferred(&"disabled", not on)
	_sensor.set_deferred(&"monitoring", on)


func _on_body_entered(body: Node) -> void:
	if not destroyed and body is ChassisPhysics and _auth != null and _auth.is_authority:
		_smash()


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if int(data.get("prop_id", -1)) != prop_index:
		return
	if kind == &"prop_destroyed":
		_guard_tick = _last_tick
		present_destroyed()
	elif kind == &"prop_hit" and not _shown_destroyed:
		PropVisual.play_hit_feedback(_visual)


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


func _play_straw_burst() -> void:
	if not is_inside_tree():
		return
	var tw: Tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
	for i: int in _chunks.size():
		var ch: MeshInstance3D = _chunks[i]
		ch.visible = true
		ch.position = Vector3(0.0, 0.7, 0.0)
		ch.scale = Vector3.ONE
		var ang: float = TAU * float(i) / float(_chunks.size()) + randf_range(-0.25, 0.25)
		var dist: float = randf_range(1.6, 3.2)
		var target := Vector3(cos(ang) * dist, randf_range(0.9, 2.2), sin(ang) * dist)
		tw.tween_property(ch, "position", target, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(ch, "scale", Vector3.ONE * 0.05, 0.42).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		for ch: MeshInstance3D in _chunks:
			ch.visible = false)


func _build_nodes() -> void:
	_col = CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 1.5
	_col.shape = shape
	_col.position = Vector3(0.0, 0.75, 0.0)
	add_child(_col)
	_sensor = Area3D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = MASK_VEHICLES
	_sensor.monitoring = true
	_sensor.monitorable = false
	var s_col := CollisionShape3D.new()
	var s_cyl := CylinderShape3D.new()
	s_cyl.radius = 1.25
	s_cyl.height = 1.6
	s_col.shape = s_cyl
	s_col.position = _col.position
	_sensor.add_child(s_col)
	_sensor.body_entered.connect(_on_body_entered)
	add_child(_sensor)
	_visual = (load(BALE_SCENE) as PackedScene).instantiate() as Node3D
	_visual.scale = Vector3.ONE * 1.1
	add_child(_visual)
	var straw_mat := StandardMaterial3D.new()
	straw_mat.albedo_color = Color(0.78, 0.65, 0.27)
	straw_mat.roughness = 0.95
	_scatter = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.35
	disc.bottom_radius = 1.5
	disc.height = 0.04
	disc.material = straw_mat
	_scatter.mesh = disc
	_scatter.position = Vector3(0.0, 0.02, 0.0)
	_scatter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scatter.visible = false
	add_child(_scatter)
	var chunk_mesh := BoxMesh.new()
	chunk_mesh.size = Vector3(0.32, 0.16, 0.22)
	chunk_mesh.material = straw_mat
	for _i: int in CHUNK_COUNT:
		var ch := MeshInstance3D.new()
		ch.mesh = chunk_mesh
		ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ch.visible = false
		add_child(ch)
		_chunks.append(ch)
