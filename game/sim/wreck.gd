## Total Wreck presentation (specs/game-design.md §4.2, T-012): at `0 HP` the car is blackened, its
## 4 wheels detach and fly off with 3–5 paint-tinted scrap pieces (pooled `RigidBody3D`s on the
## cosmetic `debris` layer, colliding with `world` only, simulated locally on each phone, gone after
## `vfx.debris_lifetime_s` of sim time), and a pooled explosion of `vfx.ko_explosion_scale` goes off.
## Host / Solo also pop the chassis up and spin it (`driving.wreck_pop_mps`, `driving.wreck_spin`)
## through `apply_external_impulse`, so a Guest sees the tumble through snapshots.
## Driven by `DamageVfx` from replicated HP only (`hp_changed`), never by input.
## Public: `active`, `setup(car, slot, explosions, authority)`, `teardown()`, `trigger()`, `restore()`,
## `active_debris() -> int`, `DEBRIS_LAYER`, `WORLD_MASK`.
class_name Wreck
extends Node3D

const DEBRIS_LAYER: int = 1 << 5
const WORLD_MASK: int = 1
const WHEEL_NAMES: PackedStringArray = ["wheel-front-left", "wheel-front-right", "wheel-back-left",
	"wheel-back-right"]
const SCRAP_MAX: int = 5
const SCRAP_MIN: int = 3
const CHAR_COLOR: Color = Color(0.03, 0.025, 0.02, 0.82)
const SCRAP_SIZES: Array[Vector3] = [Vector3(0.9, 0.06, 0.6), Vector3(0.55, 0.05, 0.4),
	Vector3(0.7, 0.3, 0.08), Vector3(0.35, 0.18, 0.35), Vector3(1.1, 0.05, 0.25)]
const WHEEL_MASS_KG: float = 18.0
const SCRAP_MASS_KG: float = 8.0
const WHEEL_RADIUS_M: float = 0.33

var active: bool = false

var _car: ChassisPhysics = null
var _slot: int = 0
var _auth: Node = null
var _explosions: ExplosionPool = null
var _bodies: Array[RigidBody3D] = []
var _wheel_bodies: Array[RigidBody3D] = []
var _scrap_bodies: Array[RigidBody3D] = []
var _hidden_wheels: Array[Node3D] = []
var _char_mat: StandardMaterial3D = null
var _age_s: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(car: ChassisPhysics, slot: int, explosions: ExplosionPool, authority: Node = null) -> void:
	teardown()
	_car = car
	_slot = slot
	_explosions = explosions
	_auth = authority if authority != null else Authority
	_rng.seed = 9173 + slot
	top_level = true
	_char_mat = StandardMaterial3D.new()
	_char_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_char_mat.albedo_color = CHAR_COLOR
	_char_mat.roughness = 1.0
	_char_mat.metallic_specular = 0.1
	for i: int in WHEEL_NAMES.size():
		_wheel_bodies.append(_make_body("Wheel_%d" % i, _wheel_mesh(), WHEEL_MASS_KG,
				CylinderShape3D.new()))
	var paint: Color = PaintTrim.color(slot)
	for i: int in SCRAP_MAX:
		var m := StandardMaterial3D.new()
		m.albedo_color = paint.darkened(0.2 + 0.12 * float(i % 3))
		m.roughness = 0.65
		m.metallic = 0.45
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mesh: Mesh = _scrap_mesh(i, m)
		var shape := BoxShape3D.new()
		shape.size = SCRAP_SIZES[i]
		_scrap_bodies.append(_make_body("Scrap_%d" % i, mesh, SCRAP_MASS_KG, shape))


func teardown() -> void:
	restore()
	for b: RigidBody3D in _bodies:
		if is_instance_valid(b):
			b.queue_free()
	_bodies.clear()
	_wheel_bodies.clear()
	_scrap_bodies.clear()
	_car = null


func _exit_tree() -> void:
	restore()


## The car just reached 0 HP.
func trigger() -> void:
	if active or _car == null or not is_instance_valid(_car):
		return
	active = true
	_age_s = 0.0
	var car_xf: Transform3D = _car.get_global_transform_interpolated()
	_set_char(true)
	if _explosions != null:
		_explosions.spawn(car_xf.origin, Tuning.get_float("vfx.ko_explosion_scale"))
	var launch: float = Tuning.get_float("vfx.debris_launch_mps")
	var car_vel: Vector3 = _car.linear_velocity
	for i: int in WHEEL_NAMES.size():
		var wheel: Node3D = _car.find_child(WHEEL_NAMES[i], true, false) as Node3D
		var xf: Transform3D = wheel.global_transform if wheel != null \
				else car_xf * Transform3D(Basis(), _fallback_wheel_offset(i))
		if wheel != null and wheel.visible:
			wheel.visible = false
			_hidden_wheels.append(wheel)
		var out: Vector3 = (xf.origin - car_xf.origin)
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else Vector3.RIGHT
		if wheel != null:
			_adopt_wheel_look(_wheel_bodies[i], wheel)
		_launch(_wheel_bodies[i], Transform3D(xf.basis.orthonormalized(), xf.origin),
				car_vel + (out * 0.8 + Vector3.UP * 0.9) * launch * _rng.randf_range(0.7, 1.15))
	var scraps: int = _rng.randi_range(SCRAP_MIN, SCRAP_MAX)
	for i: int in _scrap_bodies.size():
		var b: RigidBody3D = _scrap_bodies[i]
		if i >= scraps:
			_park(b)
			continue
		var dir: Vector3 = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.9, 1.6),
				_rng.randf_range(-1.0, 1.0)).normalized()
		var pos: Vector3 = car_xf.origin + Vector3(0.0, 0.7, 0.0) + dir * 0.5
		var basis: Basis = Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0))
		_launch(b, Transform3D(basis, pos), car_vel + dir * launch * _rng.randf_range(0.9, 1.4))
	if _auth != null and _auth.is_authority:
		var pop: Vector3 = Vector3.UP * Tuning.get_float("driving.wreck_pop_mps") * _car.mass
		var spin_axis: Vector3 = car_xf.basis.z.normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
		var torque: Vector3 = spin_axis * Tuning.get_float("driving.wreck_spin") * _car.mass
		_car.apply_external_impulse(pop, torque)


## Back to a clean car (round reset / repair from 0 HP).
func restore() -> void:
	if not active and _hidden_wheels.is_empty():
		return
	active = false
	_set_char(false)
	for w: Node3D in _hidden_wheels:
		if is_instance_valid(w):
			w.visible = true
	_hidden_wheels.clear()
	for b: RigidBody3D in _bodies:
		if is_instance_valid(b):
			_park(b)


func active_debris() -> int:
	var n: int = 0
	for b: RigidBody3D in _bodies:
		if is_instance_valid(b) and b.visible:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if active_debris() == 0:
		return
	_age_s += delta
	if _age_s >= Tuning.get_float("vfx.debris_lifetime_s"):
		for b: RigidBody3D in _bodies:
			_park(b)


func _make_body(body_name: String, mesh: Mesh, mass_kg: float, shape: Shape3D) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.name = body_name
	b.collision_layer = DEBRIS_LAYER
	b.collision_mask = WORLD_MASK
	b.mass = mass_kg
	b.top_level = true
	if shape is CylinderShape3D:
		(shape as CylinderShape3D).radius = WHEEL_RADIUS_M
		(shape as CylinderShape3D).height = 0.26
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.name = "Look"
	mi.mesh = mesh
	mi.layers = 2  # car render layer: blob shadows / scorch decals skip it
	b.add_child(mi)
	if shape is CylinderShape3D:  # wheel axle along local X, like the model's wheels
		cs.rotation = Vector3(0.0, 0.0, PI * 0.5)
		mi.rotation = Vector3(0.0, 0.0, PI * 0.5)
	add_child(b)
	_park(b)
	_bodies.append(b)
	return b


## First KO: the debris wheel shows a copy of the model's real wheel instead of the cylinder.
func _adopt_wheel_look(b: RigidBody3D, wheel: Node3D) -> void:
	if b.has_node("ModelWheel"):
		return
	var copy: Node3D = wheel.duplicate() as Node3D
	copy.name = "ModelWheel"
	copy.visible = true
	copy.transform = Transform3D(Basis().scaled(wheel.global_basis.get_scale()), Vector3.ZERO)
	b.add_child(copy)
	var look: Node3D = b.get_node_or_null("Look") as Node3D
	if look != null:
		look.visible = false


func _scrap_mesh(i: int, mat: StandardMaterial3D) -> Mesh:
	if i == 3:  # broken exhaust pipe / axle bar
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.055
		pipe.bottom_radius = 0.07
		pipe.height = 0.65
		pipe.radial_segments = 8
		pipe.material = mat
		return pipe
	var s: Vector3 = SCRAP_SIZES[i]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = s.x * 0.5
	var hd: float = s.z * 0.5
	var bend: float = 0.12 if i % 2 == 0 else -0.1
	var p0 := Vector3(-hw, 0.0, -hd * 0.7)
	var p1 := Vector3(hw * 0.85, bend, -hd)
	var p2 := Vector3(hw, -bend * 0.5, hd * 0.65)
	var p3 := Vector3(-hw * 0.6, bend * 0.8, hd)
	var p4 := Vector3(-hw * 0.1, bend * 0.35, -hd * 0.15)
	for tri: Array in [[p0, p1, p4], [p1, p2, p4], [p2, p3, p4], [p3, p0, p4]]:
		st.add_vertex(tri[0])
		st.add_vertex(tri[1])
		st.add_vertex(tri[2])
	st.set_material(mat)
	st.generate_normals()
	return st.commit()


func _wheel_mesh() -> Mesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = WHEEL_RADIUS_M
	cyl.bottom_radius = WHEEL_RADIUS_M
	cyl.height = 0.26
	cyl.radial_segments = 14
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.065, 0.06)
	m.roughness = 0.95
	cyl.material = m
	return cyl


func _launch(b: RigidBody3D, xf: Transform3D, velocity: Vector3) -> void:
	b.global_transform = xf
	b.visible = true
	b.process_mode = Node.PROCESS_MODE_INHERIT
	b.freeze = false
	b.linear_velocity = velocity
	b.angular_velocity = Vector3(_rng.randf_range(-12.0, 12.0), _rng.randf_range(-12.0, 12.0),
			_rng.randf_range(-12.0, 12.0))
	b.reset_physics_interpolation()


func _park(b: RigidBody3D) -> void:
	b.freeze = true
	b.visible = false
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.process_mode = Node.PROCESS_MODE_DISABLED


func _fallback_wheel_offset(i: int) -> Vector3:
	var x: float = -0.8 if i % 2 == 0 else 0.8
	var z: float = -1.2 if i < 2 else 1.2
	return Vector3(x, -0.3, z)


func _set_char(on: bool) -> void:
	if _car == null or not is_instance_valid(_car):
		return
	for mi: MeshInstance3D in car_meshes(_car):
		mi.material_overlay = _char_mat if on else null


## Every mesh of the car's own visual (not the damage emitters).
static func car_meshes(car: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n: Node in car.find_children("*", "MeshInstance3D", true, false):
		if _under_damage_vfx(n):
			continue
		out.append(n as MeshInstance3D)
	return out


static func _under_damage_vfx(n: Node) -> bool:
	var p: Node = n.get_parent()
	while p != null:
		if p is DamageVfx:
			return true
		p = p.get_parent()
	return false
