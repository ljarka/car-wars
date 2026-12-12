## Drone look of a car (T-053 Drone Crate), visual only, on every peer (PUPPET cars too): follows
## `ChassisPhysics.hovering`. Over `vfx.drone_morph_s` every wheel rolls 90° about the car's long
## axis (tyre top swings out, rim face down) so it hangs flat under the sills on a strut like a
## hover-converted DeLorean (owner's photos, 2026-12-12), moved by `vfx.drone_wheel_out_m` /
## `vfx.drone_wheel_up_m`, and a spinning two-blade rotor with a glowing thrust disc opens under
## its rim (`vfx.drone_rotor_rps`); it folds back the same way when the flight ends. Runs after `prototype_visual.gd` (its child), so it
## overrides that frame's wheel spin / steer / travel. Content constants describe the roster wheels
## (radius 0.3 model units, `prototype_visual.gd`).
## Public: `bind(car, wheels, model)`, `blend` (0 = car, 1 = drone).
class_name DroneRig
extends Node3D

const WHEEL_RADIUS: float = 0.3
## Rotor plane below the flat wheel's hub (model units): just under its face (tyre half width 0.133).
const ROTOR_BELOW_HUB: float = 0.16
const BLADE_SIZE: Vector3 = Vector3(0.52, 0.012, 0.07)
const HUB_RADIUS: float = 0.05
## Blade pitch (rad) and the morph share after which the rotor starts to open.
const BLADE_PITCH: float = 0.18
## Strut from inside the wheel arch (inset toward the body, raised) down to the flat wheel's hub.
const STRUT_INSET: float = 0.22
const STRUT_RISE: float = 0.12
const STRUT_WIDTH: float = 0.07
const STRUT_COLOR: Color = Color(0.5, 0.52, 0.55)
const ROTOR_OPEN_AT: float = 0.35
const CAR_RENDER_LAYER: int = 2
const BLADE_COLOR: Color = Color(0.11, 0.115, 0.12)
const DISC_COLOR: Color = Color(0.45, 0.85, 1.0, 0.55)

var blend: float = 0.0

var _car: ChassisPhysics = null
var _model: Node3D = null
var _wheels: Array[Node3D] = []
var _rest: Array[Vector3] = []
var _rotors: Array[Node3D] = []
var _struts: Array[MeshInstance3D] = []
var _angle: float = 0.0
var _was_active: bool = false


func bind(car: ChassisPhysics, wheels: Array[Node3D], model: Node3D) -> void:
	_car = car
	_model = model
	for wheel: Node3D in wheels:
		_wheels.append(wheel)
		_rest.append(wheel.position)
		var rotor: Node3D = _build_rotor()
		rotor.visible = false
		wheel.get_parent().add_child(rotor)
		_rotors.append(rotor)
		var strut := MeshInstance3D.new()
		strut.name = "DroneStrut"
		var smesh := BoxMesh.new()
		smesh.size = Vector3(STRUT_WIDTH, STRUT_WIDTH, 1.0)
		smesh.material = _strut_material()
		strut.mesh = smesh
		strut.layers = CAR_RENDER_LAYER
		strut.visible = false
		wheel.get_parent().add_child(strut)
		_struts.append(strut)


func _process(delta: float) -> void:
	if _car == null or not is_instance_valid(_car) or delta <= 0.0:
		return
	var target: float = 1.0 if _car.hovering else 0.0
	blend = move_toward(blend, target, delta / maxf(Tuning.get_float("vfx.drone_morph_s"), 0.01))
	if blend <= 0.0:
		if _was_active:
			_restore()
		return
	_was_active = true
	var e: float = smoothstep(0.0, 1.0, blend)
	_angle = wrapf(_angle + TAU * Tuning.get_float("vfx.drone_rotor_rps") * e * delta, -PI, PI)
	var scale_m: float = maxf(_model.scale.x, 0.0001) if _model != null else 1.0
	var out: float = Tuning.get_float("vfx.drone_wheel_out_m") / scale_m
	var up: float = Tuning.get_float("vfx.drone_wheel_up_m") / scale_m
	for i: int in _wheels.size():
		var wheel: Node3D = _wheels[i]
		if not is_instance_valid(wheel):
			continue
		var rest: Vector3 = _rest[i]
		var side: float = signf(rest.x) if absf(rest.x) > 0.001 else 1.0
		var flat_pos: Vector3 = rest + Vector3(side * out, up, 0.0)
		var now_pos: Vector3 = Vector3(rest.x, wheel.position.y, rest.z)
		wheel.position = now_pos.lerp(flat_pos, e)
		var scale_v: Vector3 = wheel.basis.get_scale()
		var drive_q: Quaternion = wheel.basis.orthonormalized().get_rotation_quaternion()
		# Roll the outer (rim) face down: +x side about -z, -x side the other way.
		var roll: Basis = Basis(Vector3.BACK, -side * PI * 0.5)
		var flat_q: Quaternion = (roll * wheel.basis.orthonormalized()).get_rotation_quaternion()
		wheel.basis = Basis(drive_q.slerp(flat_q, e)) * Basis.from_scale(scale_v)
		var rotor: Node3D = _rotors[i]
		rotor.visible = e > ROTOR_OPEN_AT
		rotor.position = flat_pos - Vector3(0.0, ROTOR_BELOW_HUB, 0.0)
		var open: float = clampf((e - ROTOR_OPEN_AT) / (1.0 - ROTOR_OPEN_AT), 0.05, 1.0)
		rotor.basis = Basis(Vector3.UP, _angle * side).scaled(Vector3(open, 1.0, open))
		_place_strut(_struts[i], rest + Vector3(-side * STRUT_INSET, STRUT_RISE, 0.0), flat_pos, open)


func _restore() -> void:
	_was_active = false
	for i: int in _wheels.size():
		if is_instance_valid(_wheels[i]):
			_wheels[i].position = Vector3(_rest[i].x, _wheels[i].position.y, _rest[i].z)
		_rotors[i].visible = false
		_struts[i].visible = false


func _place_strut(strut: MeshInstance3D, from: Vector3, to: Vector3, open: float) -> void:
	strut.visible = open > 0.05
	var span: Vector3 = to - from
	if span.length_squared() < 0.0001:
		return
	var look: Basis = Basis.looking_at(span.normalized(), Vector3.UP if absf(span.normalized().y) < 0.99 else Vector3.BACK)
	strut.transform = Transform3D(look.scaled_local(Vector3(1.0, 1.0, span.length() * open)), from + span * 0.5 * open)


func _strut_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = STRUT_COLOR
	m.metallic = 0.7
	m.roughness = 0.35
	return m


func _build_rotor() -> Node3D:
	var root := Node3D.new()
	root.name = "DroneRotor"
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = BLADE_COLOR
	blade_mat.metallic = 0.4
	blade_mat.roughness = 0.45
	var blade := BoxMesh.new()
	blade.size = BLADE_SIZE
	blade.material = blade_mat
	for k: int in 2:
		var b := MeshInstance3D.new()
		b.mesh = blade
		b.rotation = Vector3(BLADE_PITCH * (1.0 if k == 0 else -1.0), k * PI * 0.5, 0.0)
		b.layers = CAR_RENDER_LAYER
		root.add_child(b)
	var hub := MeshInstance3D.new()
	var hmesh := CylinderMesh.new()
	hmesh.top_radius = HUB_RADIUS * 0.6
	hmesh.bottom_radius = HUB_RADIUS
	hmesh.height = 0.05
	hmesh.radial_segments = 10
	hmesh.material = blade_mat
	hub.mesh = hmesh
	hub.layers = CAR_RENDER_LAYER
	root.add_child(hub)
	var disc_mat := StandardMaterial3D.new()
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.albedo_color = DISC_COLOR
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var disc := MeshInstance3D.new()
	var dmesh := CylinderMesh.new()
	dmesh.top_radius = WHEEL_RADIUS * 0.92
	dmesh.bottom_radius = WHEEL_RADIUS * 0.92
	dmesh.height = 0.004
	dmesh.radial_segments = 20
	dmesh.material = disc_mat
	disc.mesh = dmesh
	disc.layers = CAR_RENDER_LAYER
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	return root
