## Visual rig of `veh:prototype` (T-007a): places the car model so its wheels touch the ground
## at the chassis' static ride height (from `driving.*` / `vehicles.prototype.*`, live), spins the
## wheels from the forward speed, and holds the P1/P2 paint slot (`set_paint`). Visual only — no
## physics. Model content constants (wheel radius, node and material names) describe the roster
## `.glb` (`tools/assets/roster/`, Kenney car-kit space: `body` + `wheel-*`, wheel radius 0.3).
## Look (T-007c, ADR 0016): rim/fresnel term on the paint, car meshes on render layer 2 (so the
## `BlobShadow` decal, mask 1, never lands on the car itself), `taillight` glows while the car
## decelerates harder than `vfx.brake_light_decel_mps2`, and white reverse lights glow while
## reversing (`forward_speed < -0.5 m/s`). Front wheels turn with the
## steer input (`vfx.wheel_steer_max_deg`, smoothed by `vfx.wheel_steer_response`); PUPPET cars
## (remote / Guest view) estimate steer and speed from their placed transforms.
## Mount markers follow the model when tuning changes the ride height (`_capture_markers`).
## Wheels ride their corner's spring (`ChassisPhysics.corner_compression`): they drop in the air and
## tuck into the arches on landings (`vfx.wheel_suspension_response`); other rigs add `set_wheel_bias`.
## Public: `paint_slot`, `reverse_lens_offset` / `reverse_lens_size` (per car), `set_paint(color)`,
## `ride_height() -> float`, `default_ride_height()`, `set_wheel_bias(wheel, dy)`, `braking`, `reversing`.
extends Node3D

## Wheel radius in model units (wheel nodes sit at y = 0.3, radius 0.3).
const MODEL_WHEEL_RADIUS: float = 0.3
const WHEELS: PackedStringArray = ["wheel-front-left", "wheel-front-right", "wheel-back-left",
	"wheel-back-right"]
const BODY_NODE: String = "body"
## P1 / P2 body paint (`PaintTrim`) replaces the albedo of the model's `paint` material only, so
## chrome, glass, rubber and lights keep their own look. Shared by every roster car (T-013: Crusher).
const PAINT_MATERIAL: String = "paint"
const TAILLIGHT_MATERIAL: String = "taillight"
const CAR_RENDER_LAYER: int = 2
const RIM: float = 0.55
const RIM_TINT: float = 0.35
const BRAKE_COLOR: Color = Color(1.0, 0.08, 0.05)
const BRAKE_ON_ENERGY: float = 4.0
const BRAKE_OFF_ENERGY: float = 0.15
const REVERSE_LIGHT_COLOR: Color = Color(1.0, 0.96, 0.86)
const REVERSE_ON_ENERGY: float = 4.5
const REVERSE_OFF_ENERGY: float = 0.04
const REVERSE_LENS_SIZE: Vector3 = Vector3(0.076, 0.075, 0.02)
const REVERSE_LENS_OFFSET: Vector3 = Vector3(0.052, 0.60, -1.361)
const REVERSE_SPEED_MPS: float = 0.5
## Below this reachable yaw rate (rad/s) a PUPPET's steer is not re-estimated (too slow to tell).
const PUPPET_MIN_YAW: float = 0.2
const MODEL_MOUNTS: Dictionary = {
	"HoodMount": "mount_hood", "RoofMount": "mount_roof", "TrunkMount": "mount_trunk",
	"LeftMount": "mount_left", "RightMount": "mount_right",
}

@export var paint_slot: int = 0
@export var fixed_paint: Color = Color(0.0, 0.0, 0.0, 0.0)
## Reverse-light lenses (model space, mirrored in x): each roster car sets its own rear spot.
@export var reverse_lens_offset: Vector3 = REVERSE_LENS_OFFSET
@export var reverse_lens_size: Vector3 = REVERSE_LENS_SIZE

var _car: ChassisPhysics
var _model: Node3D
var _wheels: Array[Node3D] = []
var _wheel_rest: Array[Basis] = []
var _wheel_front: Array[bool] = []
var _wheel_rest_y: Array[float] = []
var _wheel_corner: Array[int] = []  # suspension corner 0..3 = FL, FR, BL, BR
var _wheel_lift: Array[float] = []  # smoothed spring travel (m, + = up)
var _wheel_bias: Dictionary = {}  # wheel -> extra model-space y from another rig (Crusher pitch)
var _wheel_angle: float = 0.0
## Smoothed visual steer (-1..1, +1 = right) of the front wheels.
var _steer: float = 0.0
var _last_xf: Transform3D = Transform3D.IDENTITY
var _has_last_xf: bool = false
var _yaw_rate: float = 0.0
var braking: bool = false
var reversing: bool = false
var _brake_material: BaseMaterial3D = StandardMaterial3D.new()
var _reverse_material: StandardMaterial3D = StandardMaterial3D.new()
var _paint_material: BaseMaterial3D = null
var _base_paint_color: Color = Color.WHITE
var _damage_rig: VehicleDamageRig = VehicleDamageRig.new()
var _last_speed: float = 0.0
var _puppet_speed: float = 0.0
## Marker3D -> its position relative to the model's ground (see `_capture_markers`).
var _marker_rest: Dictionary = {}


func _ready() -> void:
	_car = get_parent() as ChassisPhysics
	_model = get_child(0) as Node3D
	for wheel_name: String in WHEELS:
		var wheel: Node3D = _model.find_child(wheel_name, true, false) as Node3D
		if wheel != null:
			_wheels.append(wheel)
			_wheel_rest.append(wheel.basis)
			_wheel_front.append(wheel_name.begins_with("wheel-front"))
			_wheel_rest_y.append(wheel.position.y)
			_wheel_lift.append(0.0)
			var at: Vector3 = _model.transform * wheel.position  # wheels are direct model children
			_wheel_corner.append((1 if at.x > 0.0 else 0) + (2 if at.z > 0.0 else 0))
	_damage_rig.bind(_model)
	set_paint(fixed_paint if fixed_paint.a > 0.0 else PaintTrim.color(paint_slot))
	_set_layers(_model)
	_build_brake_lights()
	_build_reverse_lights()
	_capture_markers()
	_place()
	Tuning.tuning_changed.connect(func(_k: String, _v: Variant) -> void: _place())


## Distance from the chassis origin down to the ground at rest (spring holds the weight:
## compression = g / stiffness, see `Suspension`).
func ride_height() -> float:
	return _ride_height(func(key: String) -> float: return Tuning.get_float(key))


## Extra model-space height for `wheel` on top of its suspension travel (0 clears it).
func set_wheel_bias(wheel: Node3D, dy: float) -> void:
	_wheel_bias[wheel] = dy


## Per-vehicle 5-stage visual damage hook (0=CLEAN, 1=LIGHT, 2=SMOKING, 3=BURNING, 4=WRECKED).
func apply_damage_stage(stage: int) -> void:
	_damage_rig.apply(stage, _paint_material, _base_paint_color)
	for ch: Node in get_children():
		if ch.has_method(&"apply_damage_stage"):
			ch.call(&"apply_damage_stage", stage)


## The same formula on the default (untuned) values: the ride height the markers were authored for.
func default_ride_height() -> float:
	return _ride_height(func(key: String) -> float: return float(Tuning.config.default_value(key)))


func _ride_height(value: Callable) -> float:
	var vid: String = "vehicles.%s." % (_car.vehicle_id if _car != null else "prototype")
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	return 0.5 * float(value.call(vid + "body_height_m")) + float(value.call("driving.suspension_rest_m")) \
		+ float(value.call("driving.wheel_radius_m")) \
		- gravity / float(value.call("driving.suspension_stiffness"))


func set_paint(color: Color) -> void:
	_base_paint_color = color
	_override_material(PAINT_MATERIAL, func(m: BaseMaterial3D) -> void:
		m.albedo_color = color
		m.roughness = 0.28
		m.metallic = 0.25
		m.rim_enabled = true
		m.rim = RIM
		m.rim_tint = RIM_TINT
		_paint_material = m)


func _set_layers(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = CAR_RENDER_LAYER
	for child: Node in node.get_children():
		_set_layers(child)


## Brake lights glow through the model's own `taillight` material (one shared instance).
func _build_brake_lights() -> void:
	_override_material(TAILLIGHT_MATERIAL, func(m: BaseMaterial3D) -> void:
		m.emission_enabled = true
		m.emission = BRAKE_COLOR
		m.emission_energy_multiplier = BRAKE_OFF_ENERGY
		_brake_material = m)


## Twin white reverse-light lenses tucked inside the centre of the rear tail-light bar.
func _build_reverse_lights() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.82, 0.80)
	mat.roughness = 0.2
	mat.emission_enabled = true
	mat.emission = REVERSE_LIGHT_COLOR
	mat.emission_energy_multiplier = REVERSE_OFF_ENERGY
	_reverse_material = mat
	var box := BoxMesh.new()
	box.size = reverse_lens_size
	box.material = mat
	for sx: float in [-1.0, 1.0]:
		var lens := MeshInstance3D.new()
		lens.name = "ReverseLightL" if sx < 0.0 else "ReverseLightR"
		lens.mesh = box
		lens.position = Vector3(sx * reverse_lens_offset.x, reverse_lens_offset.y, reverse_lens_offset.z)
		lens.layers = CAR_RENDER_LAYER
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_model.add_child(lens)


## Duplicates every surface material named `material_name` on body + detachable parts, lets `edit`
## change it and installs it as a surface override (shared by all matching surfaces).
func _override_material(material_name: String, edit: Callable) -> void:
	var shared: BaseMaterial3D = null
	for mesh_node: MeshInstance3D in _damage_rig.mesh_nodes():
		if mesh_node.mesh == null:
			continue
		for i: int in mesh_node.mesh.get_surface_count():
			var source: BaseMaterial3D = mesh_node.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null or source.resource_name != material_name:
				continue
			if shared == null:
				shared = source.duplicate() as BaseMaterial3D
				edit.call(shared)
			mesh_node.set_surface_override_material(i, shared)


func _physics_process(delta: float) -> void:
	if _car == null or delta <= 0.0:
		return
	var puppet: bool = _car.control_mode == ChassisPhysics.ControlMode.PUPPET
	var speed: float = _puppet_speed if puppet else _car.forward_speed()
	var decel: float = (_last_speed - speed) / delta
	reversing = speed < -REVERSE_SPEED_MPS
	braking = speed > REVERSE_SPEED_MPS and decel > Tuning.get_float("vfx.brake_light_decel_mps2")
	_last_speed = speed
	_brake_material.emission_energy_multiplier = BRAKE_ON_ENERGY if braking else BRAKE_OFF_ENERGY
	_reverse_material.emission_energy_multiplier = REVERSE_ON_ENERGY if reversing else REVERSE_OFF_ENERGY


func _place() -> void:
	var ride: float = ride_height()
	position = Vector3(0.0, -ride, 0.0)
	for marker: Marker3D in _marker_rest:
		if is_instance_valid(marker):
			marker.position = (_marker_rest[marker] as Vector3) - Vector3(0.0, ride, 0.0)


## Car-root `Marker3D`s (weapon mounts, `CompactorBay`) are authored in the car scene for the
## default ride height, but the model hangs `ride_height()` below the body: keep them on the model
## surface when suspension tuning raises or lowers the car (else weapon pods float or sink).
func _capture_markers() -> void:
	if _car == null:
		return
	var authored_ride: float = default_ride_height()
	for child: Node in _car.get_children():
		if not (child is Marker3D):
			continue
		var glb_name: String = str(MODEL_MOUNTS.get(child.name, ""))
		var glb_node: Node3D = _model.find_child(glb_name, true, false) as Node3D \
			if not glb_name.is_empty() and _model != null else null
		if glb_node != null:
			var p: Vector3 = Vector3.ZERO
			var cur: Node3D = glb_node
			while cur != null and cur != self:
				p = cur.transform * p
				cur = cur.get_parent() as Node3D
			_marker_rest[child] = p
		else:
			_marker_rest[child] = (child as Marker3D).position + Vector3(0.0, authored_ride, 0.0)


func _process(delta: float) -> void:
	if _car == null or _wheels.is_empty() or delta <= 0.0:
		return
	var puppet: bool = _car.control_mode == ChassisPhysics.ControlMode.PUPPET
	var speed: float = _measure_puppet(delta) if puppet else _car.forward_speed()
	var radius: float = MODEL_WHEEL_RADIUS * _model.scale.y
	_wheel_angle = wrapf(_wheel_angle + speed * delta / radius, -PI, PI)
	var target: float = _puppet_steer(speed) if puppet else _car.steer_input()
	_steer = lerpf(_steer, target, 1.0 - exp(-Tuning.get_float("vfx.wheel_steer_response") * delta))
	# Steer +1 = right = negative yaw about the car's up axis (the model's 180° turn keeps Y).
	var steer_basis: Basis = Basis(Vector3.UP, -_steer * deg_to_rad(Tuning.get_float("vfx.wheel_steer_max_deg")))
	var spin_basis: Basis = Basis(Vector3.RIGHT, _wheel_angle)
	# Spring travel relative to the static sag (g / stiffness): - = drooping, + = compressed.
	var sag: float = ProjectSettings.get_setting("physics/3d/default_gravity") \
		/ Tuning.get_float("driving.suspension_stiffness")
	var max_up: float = maxf(Tuning.get_float("driving.suspension_rest_m") - sag, 0.0)
	var follow: float = 1.0 - exp(-Tuning.get_float("vfx.wheel_suspension_response") * delta)
	for i: int in _wheels.size():
		var outer: Basis = steer_basis if _wheel_front[i] else Basis.IDENTITY
		_wheels[i].basis = outer * _wheel_rest[i] * spin_basis
		var travel: float = 0.0 if puppet \
			else clampf(_car.corner_compression(_wheel_corner[i]) - sag, -sag, max_up)
		_wheel_lift[i] = lerpf(_wheel_lift[i], travel, follow)
		_wheels[i].position.y = _wheel_rest_y[i] + _wheel_lift[i] / _model.scale.y \
			+ float(_wheel_bias.get(_wheels[i], 0.0))


## PUPPET bodies run no drive model: forward speed and yaw rate come from the placed transforms.
func _measure_puppet(delta: float) -> float:
	var xf: Transform3D = _car.global_transform
	var forward: Vector3 = -xf.basis.z
	var speed: float = 0.0
	if _has_last_xf:
		speed = (xf.origin - _last_xf.origin).dot(forward) / delta
		var last_fwd: Vector3 = Vector3(-_last_xf.basis.z.x, 0.0, -_last_xf.basis.z.z)
		var flat_fwd: Vector3 = Vector3(forward.x, 0.0, forward.z)
		_yaw_rate = last_fwd.signed_angle_to(flat_fwd, Vector3.UP) / delta \
			if last_fwd.length_squared() > 0.0 and flat_fwd.length_squared() > 0.0 else 0.0
	_last_xf = xf
	_has_last_xf = true
	_puppet_speed = speed
	return speed


## Inverse of `DriveModel`'s yaw target: steer that would give the measured yaw rate.
func _puppet_steer(speed: float) -> float:
	var vid: String = "vehicles.%s." % _car.vehicle_id
	var speed_factor: float = clampf(absf(speed) / Tuning.get_float("driving.turn_full_speed_mps"), 0.0, 1.0)
	var max_yaw: float = deg_to_rad(Tuning.get_float(vid + "turn_speed")) * speed_factor
	if max_yaw < PUPPET_MIN_YAW:
		return _steer
	var direction: float = 1.0 if speed >= 0.0 else -1.0
	return clampf(-_yaw_rate / (max_yaw * direction), -1.0, 1.0)
