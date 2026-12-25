## Tactical destructible arena prop (Vigilante 8 style, T-015): `"fuel_barrel"` and `"gas_pump"`.
## Authority (Solo / Host): takes damage from hitscan weapons, projectiles, blasts, high-speed rams
## and chain explosions, then detonates: damages and launches cars in range (`weapons.<kind>_*`),
## starts a staggered chain (`weapons.prop_chain_delay_ms`, SimClock) on adjacent props of the
## same world and makes its hidden pickup pad available. Every peer presents the blast (explosion,
## scorch, no collider, hidden pad shown) from the `prop_destroyed` sim_event; the Guest also
## follows `SnapshotState.intact_props_mask` (bit `prop_index`), which revives props on round reset
## (never from a snapshot no newer than the one seen when the event blew it). T-015: a barrel sits
## on `props` only — cars drive into it, never against it — and any car touch detonates it; a gas
## pump is solid (`world` + `props`) and needs `weapons.prop_ram_speed_mps`. Chains of 2+ barrels
## hitting a car trip `SlowMoDirector`'s Heavy Impact burst. Joins `destructible_props`.
## Public: `prop_kind`, `prop_index`, `hp`, `max_hp`, `destroyed`, `hidden_pad`,
## `setup(kind, index, pos, cars, hulls, explosions, authority, reveal_pad)`, `teardown()`,
## `reset_round()`, `apply_prop_damage(amount, source)`, `trigger_chain(delay_s)`,
## `is_presented_destroyed()`, static `blast_falloff(dist, radius, min_falloff)`,
## static `blast_velocity(diff, magnitude)`.
class_name DestructibleProp
extends StaticBody3D

const LAYER_WORLD: int = 1
const LAYER_PROPS: int = 4
const LAYER_HAZARDS: int = 16
const MASK_VEHICLES: int = 2
const MASK_BITS: int = 64
## Explosion size per kind (presentation only).
const BLAST_SCALE: Dictionary = {"fuel_barrel": 1.15, "gas_pump": 1.65}

var prop_kind: String = "fuel_barrel"
var prop_index: int = 0
var max_hp: int = 20
var hp: int = 20
var destroyed: bool = false
var hidden_pad: PickupPad = null

var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _explosions: ExplosionPool = null
var _auth: Node = null
var _col: CollisionShape3D = null
var _sensor: Area3D = null
var _visual: Node3D = null
var _scorch: MeshInstance3D = null
var _chain_left_s: float = -1.0
var _shown_destroyed: bool = false
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()
var _last_tick: int = -1
var _guard_tick: int = -1


func setup(kind: String, index: int, pos: Vector3, cars: Array[ChassisPhysics],
		hulls: Array[DamageHull], explosions: ExplosionPool, authority: Node = null,
		reveal_pad: PickupPad = null) -> void:
	prop_kind = kind if BLAST_SCALE.has(kind) else "fuel_barrel"
	prop_index = index
	max_hp = Tuning.get_int(_key("hp"))
	hp = max_hp
	destroyed = false
	_chain_left_s = -1.0
	_cars = cars
	_hulls = hulls
	_explosions = explosions
	_auth = authority if authority != null else Authority
	hidden_pad = reveal_pad
	position = pos
	collision_layer = LAYER_WORLD | LAYER_PROPS if prop_kind == "gas_pump" else LAYER_PROPS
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
	_chain_left_s = -1.0
	present_intact()
	if hidden_pad != null and is_instance_valid(hidden_pad):
		hidden_pad.set_available(false)


func apply_prop_damage(amount: int, _source: String = "") -> void:
	if destroyed or amount <= 0 or _auth == null or not _auth.is_authority:
		return
	hp = maxi(0, hp - amount)
	if hp <= 0:
		_detonate()
		return
	if not _auth.emit(&"prop_hit", {"prop_id": prop_index, "kind": prop_kind,
			"dmg": amount, "pos": global_position + Vector3.UP * 0.7}):
		present_hit()


func trigger_chain(delay_s: float) -> void:
	if destroyed or _chain_left_s >= 0.0 or _auth == null or not _auth.is_authority:
		return
	_chain_left_s = maxf(0.02, delay_s)


func is_presented_destroyed() -> bool:
	return _shown_destroyed


## Damage share at `dist` from a blast: 1 at the centre down to `min_falloff` at `radius`.
static func blast_falloff(dist: float, radius: float, min_falloff: float) -> float:
	return clampf(1.0 - (dist / maxf(radius, 0.01)) * (1.0 - min_falloff), min_falloff, 1.0)


## Launch velocity (m/s) away from a blast `diff` = car - centre: mostly flat, a little up.
static func blast_velocity(diff: Vector3, magnitude: float) -> Vector3:
	var flat: Vector3 = Vector3(diff.x, 0.0, diff.z)
	var push: Vector3 = flat.normalized() if flat.length() > 0.1 else Vector3.FORWARD
	return (push * Tuning.get_float("weapons.blast_push_share")
		+ Vector3.UP * Tuning.get_float("weapons.blast_lift_share")) * magnitude


func _physics_process(delta: float) -> void:
	if _chain_left_s < 0.0 or destroyed:
		return
	_chain_left_s -= delta  # SimClock: scaled physics delta (slow-mo safe, ADR 0012)
	if _chain_left_s <= 0.0:
		_chain_left_s = -1.0
		hp = 0
		_detonate()


func _detonate() -> void:
	if destroyed:
		return
	destroyed = true
	_chain_left_s = -1.0
	_set_solid(false)
	var radius: float = Tuning.get_float(_key("radius_m"))
	var max_dmg: int = Tuning.get_int(_key("damage"))
	var max_imp: float = Tuning.get_float(_key("impulse"))
	var min_falloff: float = Tuning.get_float("weapons.prop_min_falloff")
	for i: int in _cars.size():
		var c: ChassisPhysics = _cars[i]
		if c == null or not is_instance_valid(c):
			continue
		var diff: Vector3 = c.global_position - global_position
		if diff.length() > radius:
			continue
		var falloff: float = blast_falloff(diff.length(), radius, min_falloff)
		if i < _hulls.size() and _hulls[i] != null and _hulls[i].is_alive():
			_hulls[i].apply_damage(int(round(float(max_dmg) * falloff)), "prop:" + prop_kind,
				global_position)
		c.apply_external_impulse(blast_velocity(diff, max_imp * falloff) * c.mass)
	var delay_s: float = Tuning.get_int("weapons.prop_chain_delay_ms") / 1000.0
	for node: Node in get_tree().get_nodes_in_group(&"destructible_props"):
		var other: DestructibleProp = node as DestructibleProp
		if other != null and other != self and other._auth == _auth and not other.destroyed \
				and other.global_position.distance_to(global_position) <= radius:
			other.trigger_chain(delay_s)
	if hidden_pad != null and is_instance_valid(hidden_pad):
		hidden_pad.set_available(true)
	if not _auth.emit(&"prop_destroyed", {"prop_id": prop_index, "kind": prop_kind,
			"pos": global_position}):
		present_destroyed()


## Presentation of the blast (idempotent): explosion, scorch, hidden pad shown, collider off.
func present_destroyed() -> void:
	if _shown_destroyed:
		return
	_shown_destroyed = true
	_set_solid(false)
	_visual.visible = false
	_scorch.visible = true
	if _explosions != null and is_instance_valid(_explosions):
		_explosions.spawn(global_position + Vector3.UP * 0.6, float(BLAST_SCALE[prop_kind]))
	if hidden_pad != null and is_instance_valid(hidden_pad):
		hidden_pad.visible = true


func present_intact() -> void:
	_shown_destroyed = false
	_set_solid(true)
	PropVisual.reset_hit_feedback(_visual)
	_visual.visible = true
	_scorch.visible = false
	if hidden_pad != null and is_instance_valid(hidden_pad):
		hidden_pad.visible = false
		if _auth != null and _auth.is_authority:
			hidden_pad.set_available(false)


func present_hit() -> void:
	if _shown_destroyed or _visual == null:
		return
	PropVisual.play_hit_feedback(_visual)


func _set_solid(on: bool) -> void:
	_col.set_deferred(&"disabled", not on)
	_sensor.set_deferred(&"monitoring", on)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if int(data.get("prop_id", -1)) != prop_index:
		return
	if kind == &"prop_destroyed":
		_guard_tick = _last_tick
		present_destroyed()
	elif kind == &"prop_hit":
		present_hit()


func _write_snapshot(state: SnapshotState) -> void:
	if prop_index >= MASK_BITS:
		return
	if destroyed:
		state.intact_props_mask &= ~(1 << prop_index)
	else:
		state.intact_props_mask |= 1 << prop_index


## Guest: the mask is the truth (a lost / late event still blows the prop; a new round revives it).
func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if newest == null or _auth == null or _auth.is_authority or prop_index >= MASK_BITS:
		return
	_last_tick = newest.sim_tick
	var intact: bool = ((newest.intact_props_mask >> prop_index) & 1) == 1
	if intact and newest.sim_tick <= _guard_tick:
		return  # older than the blast we already presented: never resurrect from it
	destroyed = not intact
	if intact and _shown_destroyed:
		present_intact()
	elif not intact:
		present_destroyed()


func _on_body_entered(body: Node) -> void:
	if destroyed or not (body is ChassisPhysics):
		return
	if prop_kind != "gas_pump" \
			or (body as ChassisPhysics).linear_velocity.length() >= Tuning.get_float("weapons.prop_ram_speed_mps"):
		apply_prop_damage(max_hp, "ram")


func _key(field: String) -> String:
	return "weapons.%s_%s" % ["pump" if prop_kind == "gas_pump" else "barrel", field]


func _build_nodes() -> void:
	var is_pump: bool = prop_kind == "gas_pump"
	_col = CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.68 if is_pump else 0.48
	shape.height = 1.9 if is_pump else 1.25
	_col.shape = shape
	_col.position = Vector3(0.0, shape.height * 0.5, 0.0)
	add_child(_col)
	_sensor = Area3D.new()
	_sensor.collision_layer = LAYER_HAZARDS
	_sensor.collision_mask = MASK_VEHICLES
	_sensor.monitoring = true
	_sensor.monitorable = false
	var s_col := CollisionShape3D.new()
	var s_cyl := CylinderShape3D.new()
	s_cyl.radius = shape.radius + 0.45
	s_cyl.height = shape.height + 0.2
	s_col.shape = s_cyl
	s_col.position = _col.position
	_sensor.add_child(s_col)
	_sensor.body_entered.connect(_on_body_entered)
	add_child(_sensor)
	_visual = PropVisual.build_body(prop_kind)
	add_child(_visual)
	if not is_pump:
		BarrelBatch.join(_visual)
	_scorch = PropVisual.build_scorch(prop_kind)
	add_child(_scorch)
