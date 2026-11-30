## Visual rig of `veh:prototype` (T-007a): places the Kenney model so its wheels touch the ground
## at the chassis' static ride height (from `driving.*` / `vehicles.prototype.*`, live), spins the
## wheels from the forward speed, and holds the P1/P2 paint slot (`set_paint`). Visual only — no
## physics. Model content constants (scale, wheel radius, node names) describe the Kenney `.glb`.
## Look (T-007c, ADR 0016): rim/fresnel term on the paint, car meshes on render layer 2 (so the
## `BlobShadow` decal, mask 1, never lands on the car itself), brake lights that glow while the car
## decelerates harder than `vfx.brake_light_decel_mps2` or reverses.
## Public: `paint_slot`, `set_paint(color)`, `ride_height() -> float`, `braking`.
extends Node3D

## Kenney `sedan.glb` wheel radius in model units (wheel nodes sit at y = 0.3, radius 0.3).
const MODEL_WHEEL_RADIUS: float = 0.3
const WHEELS: PackedStringArray = ["wheel-front-left", "wheel-front-right", "wheel-back-left",
	"wheel-back-right"]
const BODY_NODE: String = "body"
## P1 / P2 paint tints multiplied over the kit's colour atlas (content, like a texture).
const PAINTS: Array[Color] = [Color(1.0, 0.78, 0.7), Color(0.7, 0.85, 1.0)]
const CAR_RENDER_LAYER: int = 2
const RIM: float = 0.55
const RIM_TINT: float = 0.35
## Tail-light placement on the scaled, turned `sedan.glb` (Visual space, metres) and look.
const BRAKE_LIGHT_SIZE: Vector3 = Vector3(0.34, 0.1, 0.05)
const BRAKE_LIGHT_POS: Vector3 = Vector3(0.5, 0.66, 1.4)
const BRAKE_COLOR: Color = Color(1.0, 0.08, 0.05)
const BRAKE_ON_ENERGY: float = 4.0
const BRAKE_OFF_ENERGY: float = 0.15
const REVERSE_SPEED_MPS: float = 0.5

@export var paint_slot: int = 0

var _car: ChassisPhysics
var _model: Node3D
var _wheels: Array[Node3D] = []
var _wheel_angle: float = 0.0
var braking: bool = false
var _brake_material: StandardMaterial3D = StandardMaterial3D.new()
var _last_speed: float = 0.0


func _ready() -> void:
	_car = get_parent() as ChassisPhysics
	_model = get_child(0) as Node3D
	for wheel_name: String in WHEELS:
		var wheel: Node3D = _model.find_child(wheel_name, true, false) as Node3D
		if wheel != null:
			_wheels.append(wheel)
	set_paint(PAINTS[clampi(paint_slot, 0, PAINTS.size() - 1)])
	_set_layers(_model)
	_build_brake_lights()
	_place()
	Tuning.tuning_changed.connect(func(_k: String, _v: Variant) -> void: _place())


## Distance from the chassis origin down to the ground at rest (spring holds the weight:
## compression = g / stiffness, see `Suspension`).
func ride_height() -> float:
	var vid: String = "vehicles.%s." % (_car.vehicle_id if _car != null else "prototype")
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	return 0.5 * Tuning.get_float(vid + "body_height_m") + Tuning.get_float("driving.suspension_rest_m") \
		+ Tuning.get_float("driving.wheel_radius_m") - gravity / Tuning.get_float("driving.suspension_stiffness")


func set_paint(color: Color) -> void:
	var body: MeshInstance3D = _model.find_child(BODY_NODE, true, false) as MeshInstance3D
	if body == null or body.mesh == null:
		return
	for i: int in body.mesh.get_surface_count():
		var source: BaseMaterial3D = body.mesh.surface_get_material(i) as BaseMaterial3D
		if source == null:
			continue
		var tinted: BaseMaterial3D = source.duplicate() as BaseMaterial3D
		tinted.albedo_color = source.albedo_color * color
		tinted.rim_enabled = true
		tinted.rim = RIM
		tinted.rim_tint = RIM_TINT
		body.set_surface_override_material(i, tinted)


func _set_layers(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = CAR_RENDER_LAYER
	for child: Node in node.get_children():
		_set_layers(child)


func _build_brake_lights() -> void:
	_brake_material.albedo_color = BRAKE_COLOR
	_brake_material.emission_enabled = true
	_brake_material.emission = BRAKE_COLOR
	_brake_material.emission_energy_multiplier = BRAKE_OFF_ENERGY
	for side: float in [-1.0, 1.0]:
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = BRAKE_LIGHT_SIZE
		mesh.material = _brake_material
		var light: MeshInstance3D = MeshInstance3D.new()
		light.name = "BrakeLight%s" % ("L" if side < 0.0 else "R")
		light.mesh = mesh
		light.layers = CAR_RENDER_LAYER
		light.position = Vector3(side * BRAKE_LIGHT_POS.x, BRAKE_LIGHT_POS.y, BRAKE_LIGHT_POS.z)
		add_child(light)


func _physics_process(delta: float) -> void:
	if _car == null or delta <= 0.0:
		return
	var speed: float = _car.forward_speed()
	var decel: float = (_last_speed - speed) / delta
	braking = (speed > REVERSE_SPEED_MPS and decel > Tuning.get_float("vfx.brake_light_decel_mps2")) \
		or speed < -REVERSE_SPEED_MPS
	_last_speed = speed
	_brake_material.emission_energy_multiplier = BRAKE_ON_ENERGY if braking else BRAKE_OFF_ENERGY


func _place() -> void:
	position = Vector3(0.0, -ride_height(), 0.0)


func _process(delta: float) -> void:
	if _car == null or _wheels.is_empty():
		return
	var radius: float = MODEL_WHEEL_RADIUS * _model.scale.y
	_wheel_angle = wrapf(_wheel_angle + _car.forward_speed() * delta / radius, -PI, PI)
	for wheel: Node3D in _wheels:
		wheel.rotation.x = _wheel_angle
