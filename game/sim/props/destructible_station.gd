## Destructible gas station (T-048, Desert Canyon): solid (`world` + `props`) office, canopy posts /
## deck, sign post. Authority takes weapon / blast damage (`apply_prop_damage`), rams (sensor, over
## `weapons.station_ram_min_mps`: `station_ram_dmg_per_mps` per m/s, per car per `RAM_COOLDOWN_S`)
## and nearby barrel / pump blasts (`PropFactory.neighbour_blast_damage`). HP walks the car's five
## stages (`DamageVfx.Stage`, `vfx.*_hp_ratio`); at 0 HP a big staggered multi-burst explosion
## damages and throws cars within `weapons.station_radius_m`, chains into nearby props (its pumps)
## and leaves the burnt ruin (lower office collider only) until the round resets.
## Network: damage goes out as `prop_hit` (kind `gas_station`, `dmg` batched to `HIT_BATCH` hp or a
## stage change) so a Guest sums it into the same stage; `prop_destroyed` + `intact_props_mask`
## bit `prop_index` stay the Guest's truth for the ruin. Joins `destructible_props`.
## Public: `prop_kind`, `prop_index`, `hp`, `max_hp`, `destroyed`, `stage`, `visual`,
## `setup(index, pos, yaw_deg, cars, hulls, explosions, authority)`, `teardown()`, `reset_round()`,
## `apply_prop_damage(amount, source)`, `is_presented_destroyed()`, static `stage_for(hp, max_hp)`.
class_name DestructibleStation
extends StaticBody3D

const LAYER_WORLD: int = 1
const LAYER_PROPS: int = 4
const LAYER_HAZARDS: int = 16
const MASK_VEHICLES: int = 2
const MASK_BITS: int = 64
const HIT_BATCH: int = 8
const RAM_COOLDOWN_S: float = 0.6
## Collider boxes in the station frame: [centre, size] (office, four posts, deck, sign post).
const OFFICE: Array = [Vector3(5.0, 1.95, -4.0), Vector3(10.0, 3.9, 6.0)]
const OFFICE_RUIN: Array = [Vector3(5.0, 1.2, -4.0), Vector3(10.0, 2.4, 6.0)]
const PARTS: Array = [
	[Vector3(-7.5, 2.4, 5.0), Vector3(0.42, 4.8, 0.42)], [Vector3(-0.5, 2.4, 5.0), Vector3(0.42, 4.8, 0.42)],
	[Vector3(-7.5, 2.4, 1.0), Vector3(0.42, 4.8, 0.42)], [Vector3(-0.5, 2.4, 1.0), Vector3(0.42, 4.8, 0.42)],
	[Vector3(-4.0, 5.0, 3.0), Vector3(10.0, 0.45, 6.5)], [Vector3(-10.0, 4.5, 7.0), Vector3(0.4, 9.0, 0.4)],
]
## Blast bursts at 0 HP: [station-frame point, size, delay s].
const BURSTS: Array = [[Vector3(-4.0, 1.5, 3.0), 3.4, 0.0], [Vector3(5.0, 2.0, -4.0), 3.0, 0.22],
	[Vector3(-1.0, 4.0, 0.0), 2.4, 0.45], [Vector3(-10.0, 3.0, 7.0), 1.8, 0.6]]

var prop_kind: String = "gas_station"
var prop_index: int = 0
var max_hp: int = 300
var hp: int = 300
var destroyed: bool = false
var stage: int = DamageVfx.Stage.CLEAN
var visual: StationVisual = null

var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _explosions: ExplosionPool = null
var _auth: Node = null
var _office: CollisionShape3D = null
var _parts: Array[CollisionShape3D] = []
var _sensor: Area3D = null
var _pending_dmg: int = 0
var _guest_dmg: int = 0
var _ram_ready_s: Dictionary = {}   # car instance id -> `_sim_t` when it can ram-damage again
var _sim_t: float = 0.0             # scaled physics time (slow-mo safe)
var _bursts_left: Array = []
var _burst_t: float = 0.0
var _shown_destroyed: bool = false
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()
var _last_tick: int = -1
var _guard_tick: int = -1


func setup(index: int, pos: Vector3, yaw_deg: float, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		explosions: ExplosionPool, authority: Node = null) -> void:
	prop_index = index
	max_hp = Tuning.get_int("weapons.station_hp")
	hp = max_hp
	destroyed = false
	_cars = cars
	_hulls = hulls
	_explosions = explosions
	_auth = authority if authority != null else Authority
	position = pos
	rotation_degrees.y = yaw_deg
	collision_layer = LAYER_WORLD | LAYER_PROPS
	collision_mask = 0
	add_to_group(&"destructible_props")
	if visual == null:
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
	_guest_dmg = 0
	_bursts_left.clear()
	if _auth == null or not _auth.is_authority:
		_set_stage(stage_for(max_hp - _guest_dmg, max_hp) if not _shown_destroyed else stage)
		return
	hp = max_hp
	destroyed = false
	_pending_dmg = 0
	_ram_ready_s.clear()
	present_intact()


## Same thresholds as a car (`DamageVfx`): CLEAN, LIGHT, SMOKING, BURNING, WRECKED.
static func stage_for(p_hp: int, p_max_hp: int) -> int:
	if p_hp <= 0:
		return DamageVfx.Stage.WRECKED
	var share: float = float(p_hp) / float(maxi(p_max_hp, 1))
	if share <= Tuning.get_float("vfx.fire_hp_ratio"):
		return DamageVfx.Stage.BURNING
	if share <= Tuning.get_float("vfx.smoke_hp_ratio"):
		return DamageVfx.Stage.SMOKING
	if share <= Tuning.get_float("vfx.light_hp_ratio"):
		return DamageVfx.Stage.LIGHT
	return DamageVfx.Stage.CLEAN


func apply_prop_damage(amount: int, _source: String = "") -> void:
	if destroyed or amount <= 0 or _auth == null or not _auth.is_authority:
		return
	var before: int = stage_for(hp, max_hp)
	hp = maxi(0, hp - amount)
	if hp <= 0:
		_detonate()
		return
	_pending_dmg += amount
	var now: int = stage_for(hp, max_hp)
	if _pending_dmg >= HIT_BATCH or now != before:
		var dmg: int = _pending_dmg
		_pending_dmg = 0
		if not _auth.emit(&"prop_hit", {"prop_id": prop_index, "kind": prop_kind, "dmg": dmg,
				"pos": global_position + Vector3.UP * 2.0}):
			_set_stage(now)


func is_presented_destroyed() -> bool:
	return _shown_destroyed


func _physics_process(delta: float) -> void:
	_sim_t += delta
	if _bursts_left.is_empty():
		return
	_burst_t += delta
	while not _bursts_left.is_empty() and _burst_t >= float(_bursts_left[0][2]):
		var b: Array = _bursts_left.pop_front()
		if _explosions != null and is_instance_valid(_explosions):
			_explosions.spawn(global_transform * (b[0] as Vector3), float(b[1]))


func _detonate() -> void:
	if destroyed:
		return
	destroyed = true
	hp = 0
	_pending_dmg = 0
	_set_ruin_colliders(true)
	var radius: float = Tuning.get_float("weapons.station_radius_m")
	PropFactory.blast_cars(global_position, _cars, _hulls, radius, Tuning.get_int("weapons.station_damage"),
		Tuning.get_float("weapons.station_impulse"), "prop:" + prop_kind)
	var delay_s: float = Tuning.get_int("weapons.prop_chain_delay_ms") / 1000.0
	for node: Node in get_tree().get_nodes_in_group(&"destructible_props"):
		var other: DestructibleProp = node as DestructibleProp
		if other != null and not other.destroyed and other.global_position.distance_to(global_position) <= radius:
			other.trigger_chain(delay_s * 2.0)
	if not _auth.emit(&"prop_destroyed", {"prop_id": prop_index, "kind": prop_kind, "pos": global_position}):
		present_destroyed()


## Presentation of the blast (idempotent): bursts, ruin, colliders down to the ruin.
func present_destroyed() -> void:
	if _shown_destroyed:
		return
	_shown_destroyed = true
	_set_ruin_colliders(true)
	_bursts_left = BURSTS.duplicate(true)
	_burst_t = 0.0
	_set_stage(DamageVfx.Stage.WRECKED)


func present_intact() -> void:
	_shown_destroyed = false
	_bursts_left.clear()
	_set_ruin_colliders(false)
	_set_stage(DamageVfx.Stage.CLEAN)


func _set_stage(next: int) -> void:
	stage = next
	visual.apply_stage(next)


func _set_ruin_colliders(ruin: bool) -> void:
	var src: Array = OFFICE_RUIN if ruin else OFFICE
	(_office.shape as BoxShape3D).size = src[1] as Vector3
	_office.position = src[0] as Vector3
	for c: CollisionShape3D in _parts:
		c.set_deferred(&"disabled", ruin)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	var id: int = int(data.get("prop_id", -1))
	if id == prop_index:
		if kind == &"prop_destroyed":
			_guard_tick = _last_tick
			present_destroyed()
		elif kind == &"prop_hit" and not _shown_destroyed:
			if _auth.is_authority:
				_set_stage(stage_for(hp, max_hp))
			else:
				_guest_dmg += int(data.get("dmg", 0))
				_set_stage(mini(stage_for(max_hp - _guest_dmg, max_hp), DamageVfx.Stage.BURNING))
		return
	# A barrel / pump going off nearby hurts the station (authority; measured to its edge, ~6 m).
	if kind != &"prop_destroyed" or destroyed or _auth == null or not _auth.is_authority:
		return
	apply_prop_damage(PropFactory.neighbour_blast_damage(data, global_position, 6.0), "chain")  # 0 = no-op


func _on_body_entered(body: Node) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if destroyed or car == null or _auth == null or not _auth.is_authority:
		return
	if _sim_t < float(_ram_ready_s.get(car.get_instance_id(), -1.0)):
		return
	var over: float = car.linear_velocity.length() - Tuning.get_float("weapons.station_ram_min_mps")
	if over > 0.0:
		_ram_ready_s[car.get_instance_id()] = _sim_t + RAM_COOLDOWN_S
		apply_prop_damage(int(round(over * Tuning.get_float("weapons.station_ram_dmg_per_mps"))), "ram")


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
		_guest_dmg = 0
		present_intact()
	elif not intact:
		present_destroyed()


func _build_nodes() -> void:
	_office = _box_shape(OFFICE[0], OFFICE[1])
	for p: Array in PARTS:
		_parts.append(_box_shape(p[0], p[1]))
	_sensor = Area3D.new()
	_sensor.collision_layer = LAYER_HAZARDS
	_sensor.collision_mask = MASK_VEHICLES
	_sensor.monitorable = false
	for box: Array in [OFFICE] + PARTS.slice(0, 4):
		var s := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = (box[1] as Vector3) + Vector3(1.6, 0.4, 1.6)
		s.shape = shape
		s.position = box[0]
		_sensor.add_child(s)
	_sensor.body_entered.connect(_on_body_entered)
	add_child(_sensor)
	visual = StationVisual.new()
	visual.name = "Visual"
	add_child(visual)
	visual.build()


func _box_shape(centre: Vector3, size: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = centre
	add_child(c)
	return c
