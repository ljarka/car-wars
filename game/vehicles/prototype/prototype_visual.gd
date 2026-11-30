## Visual rig of `veh:prototype` (T-007a): places the Kenney model so its wheels touch the ground
## at the chassis' static ride height (from `driving.*` / `vehicles.prototype.*`, live), spins the
## wheels from the forward speed, and holds the P1/P2 paint slot (`set_paint`). Visual only — no
## physics. Model content constants (scale, wheel radius, node names) describe the Kenney `.glb`.
## Public: `paint_slot`, `set_paint(color)`, `ride_height() -> float`.
extends Node3D

## Kenney `sedan.glb` wheel radius in model units (wheel nodes sit at y = 0.3, radius 0.3).
const MODEL_WHEEL_RADIUS: float = 0.3
const WHEELS: PackedStringArray = ["wheel-front-left", "wheel-front-right", "wheel-back-left",
	"wheel-back-right"]
const BODY_NODE: String = "body"
## P1 / P2 paint tints multiplied over the kit's colour atlas (content, like a texture).
const PAINTS: Array[Color] = [Color(1.0, 0.78, 0.7), Color(0.7, 0.85, 1.0)]

@export var paint_slot: int = 0

var _car: ChassisPhysics
var _model: Node3D
var _wheels: Array[Node3D] = []
var _wheel_angle: float = 0.0


func _ready() -> void:
	_car = get_parent() as ChassisPhysics
	_model = get_child(0) as Node3D
	for wheel_name: String in WHEELS:
		var wheel: Node3D = _model.find_child(wheel_name, true, false) as Node3D
		if wheel != null:
			_wheels.append(wheel)
	set_paint(PAINTS[clampi(paint_slot, 0, PAINTS.size() - 1)])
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
		body.set_surface_override_material(i, tinted)


func _place() -> void:
	position = Vector3(0.0, -ride_height(), 0.0)


func _process(delta: float) -> void:
	if _car == null or _wheels.is_empty():
		return
	var radius: float = MODEL_WHEEL_RADIUS * _model.scale.y
	_wheel_angle = wrapf(_wheel_angle + _car.forward_speed() * delta / radius, -PI, PI)
	for wheel: Node3D in _wheels:
		wheel.rotation.x = _wheel_angle
