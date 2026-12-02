## Interceptor's Special (`spc:twin_plasma`): fires twin parallel high-energy cyan plasma beams
## from the hood fenders, piercing destructible props and dealing heavy damage + knockback.
class_name TwinPlasmaSpecial
extends Node3D

const REF_ID: String = "spc:twin_plasma"
const RANGE_M: float = 55.0
const DAMAGE_PER_BEAM: int = 22
const KNOCKBACK_MPS: float = 13.0
const BEAM_DURATION_S: float = 0.28
const HIT_MASK: int = 3  # world (1) + vehicles (2)

var _car: ChassisPhysics = null
var _slot: int = 0
var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _auth: Node = null
var _beams: Array[Dictionary] = []


func setup(car: ChassisPhysics, slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		authority: Node = null) -> void:
	_car = car
	_slot = slot
	_cars = cars
	_hulls = hulls
	_auth = authority if authority != null else Authority


func teardown() -> void:
	cancel("teardown")
	_car = null
	_cars.clear()
	_hulls.clear()
	_auth = null


func cancel(_why: String) -> void:
	for b: Dictionary in _beams:
		var node: Node3D = b.get("node") as Node3D
		if node != null and is_instance_valid(node):
			node.queue_free()
	_beams.clear()


func try_activate() -> bool:
	if _car == null or not is_instance_valid(_car) or _auth == null or not _auth.is_authority:
		return false
	var fwd: Vector3 = (-_car.global_basis.z).normalized()
	var right: Vector3 = _car.global_basis.x.normalized()
	var other_slot: int = 1 - _slot if _cars.size() >= 2 else -1
	var foe: ChassisPhysics = _cars[other_slot] if other_slot >= 0 else null
	var aim_dir: Vector3 = fwd
	if foe != null and is_instance_valid(foe):
		var to_foe: Vector3 = (foe.global_position + Vector3.UP * 0.4) - (_car.global_position + Vector3.UP * 0.4)
		if to_foe.length() <= RANGE_M and fwd.angle_to(to_foe.normalized()) <= deg_to_rad(16.0):
			aim_dir = to_foe.normalized()
	var space: PhysicsDirectSpaceState3D = _car.get_world_3d().direct_space_state
	for sx: float in [-0.52, 0.52]:
		var start: Vector3 = _car.global_position + fwd * 1.45 + right * sx + Vector3.UP * 0.45
		var q := PhysicsRayQueryParameters3D.create(start, start + aim_dir * RANGE_M, HIT_MASK, [_car.get_rid()])
		q.hit_from_inside = true
		var hit: Dictionary = space.intersect_ray(q)
		var end: Vector3 = (hit["position"] as Vector3) if not hit.is_empty() else (start + aim_dir * RANGE_M)
		if not hit.is_empty():
			var col: Object = hit.get("collider")
			if col == foe and other_slot >= 0 and other_slot < _hulls.size() and _hulls[other_slot].is_alive():
				_hulls[other_slot].apply_damage(DAMAGE_PER_BEAM, REF_ID, end)
				foe.apply_external_impulse((aim_dir * 0.85 + Vector3.UP * 0.25) * (KNOCKBACK_MPS * 0.5) * foe.mass)
			elif col != null and col.has_method(&"apply_prop_damage"):
				col.call(&"apply_prop_damage", DAMAGE_PER_BEAM * 2, REF_ID)
		_spawn_beam(start, end)
	HapticsDirector.play(&"weapon_recoil")
	return true


func _spawn_beam(start: Vector3, end: Vector3) -> void:
	var length: float = maxf(0.1, start.distance_to(end))
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.12
	cyl.height = length
	cyl.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.25, 0.88, 1.0, 0.95)
	cyl.material = mat
	mi.mesh = cyl
	add_child(mi)
	var mid: Vector3 = (start + end) * 0.5
	var dir: Vector3 = (end - start).normalized()
	var up: Vector3 = Vector3.RIGHT if absf(dir.y) > 0.98 else Vector3.UP
	var xform := Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI * 0.5), mid)
	mi.global_transform = xform
	_beams.append({"node": mi, "mat": mat, "age": 0.0})


func _process(delta: float) -> void:
	var i: int = _beams.size() - 1
	while i >= 0:
		var b: Dictionary = _beams[i]
		var age: float = float(b["age"]) + delta
		b["age"] = age
		var node: Node3D = b["node"] as Node3D
		var mat: StandardMaterial3D = b["mat"] as StandardMaterial3D
		if age >= BEAM_DURATION_S or node == null or not is_instance_valid(node):
			if node != null and is_instance_valid(node):
				node.queue_free()
			_beams.remove_at(i)
		else:
			var t: float = 1.0 - clampf(age / BEAM_DURATION_S, 0.0, 1.0)
			mat.albedo_color.a = 0.95 * t
			node.scale = Vector3(t, 1.0, t)
		i -= 1
