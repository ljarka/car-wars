## Fall-off zone (T-015, game-design §7.2 Rooftop): an `Area3D` box on `hazards` (mask `vehicles`)
## below an open arena edge. Authority only: a car entering it takes `weapons.rooftop_fall_damage`
## (falling at <= that HP is a KO), is put back at rest on the nearest free spawn (horizontal distance to
## where it fell, `SpawnPicker`) with `weapons.fall_invuln_s` invulnerability, and `fall_off_respawn` is emitted.
## Place the zone's top below `weapons.compactor_fall_y`: a Crusher falling with a victim has
## already released it (`CompactorGrab`: nearest spawn, no fall damage) before it enters.
## Public: `respawns`, `setup(cars, hulls, spawns, size, authority)`, `nearest_spawn(pos, slot)`.
class_name FallOffZone
extends Area3D

const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2

var respawns: int = 0

var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _spawns: Array[Transform3D] = []
var _auth: Node = null
var _taken: Array[Vector3] = []
var _taken_tick: int = -1


func setup(cars: Array[ChassisPhysics], hulls: Array[DamageHull], spawns: Array[Transform3D],
		size: Vector3, authority: Node = null) -> void:
	_cars = cars
	_hulls = hulls
	_spawns = spawns
	_auth = authority if authority != null else Authority
	collision_layer = LAYER_HAZARDS
	collision_mask = MASK_VEHICLES
	monitorable = false
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	add_child(col)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


## The nearest spawn free of other cars (`SpawnPicker`); cars falling in the same tick get different ones.
func nearest_spawn(pos: Vector3, slot: int = -1) -> Transform3D:
	var tick: int = Engine.get_physics_frames()
	if tick != _taken_tick:
		_taken_tick = tick
		_taken.clear()
	var xf: Transform3D = SpawnPicker.pick(_spawns, pos, slot, _cars, _taken)
	_taken.append(xf.origin)
	return xf


func _on_body_entered(body: Node) -> void:
	if _auth == null or not _auth.is_authority or not (body is ChassisPhysics):
		return
	var slot: int = _cars.find(body as ChassisPhysics)
	if slot < 0:
		return
	var car: ChassisPhysics = body as ChassisPhysics
	var xf: Transform3D = nearest_spawn(car.global_position, slot)
	if slot < _hulls.size() and _hulls[slot] != null and _hulls[slot].is_alive():
		var hull: DamageHull = _hulls[slot]
		hull.apply_damage(mini(hull.hp, Tuning.get_int("weapons.rooftop_fall_damage")), "fall")
		if hull.is_alive():
			hull.set_invulnerable(Tuning.get_float("weapons.fall_invuln_s"))
	car.queue_correction(CarState.from_transform(xf, Vector3.ZERO, Vector3.ZERO), 1.0)
	respawns += 1
	_auth.emit(&"fall_off_respawn", {"player_slot": slot, "pos": xf.origin})
