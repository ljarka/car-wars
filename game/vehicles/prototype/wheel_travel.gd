## Visual wheel suspension (no physics): each frame every wheel sweeps a tyre-shaped cylinder down
## the car's up axis from its hub and sits the tyre where it first touches the ground (the chassis' suspension rays sit at the
## body corners, not under the wheels, so slopes would bury or float tyres that copied them).
## Travel is clamped between full droop (the static sag, g / stiffness) and the arch clearance
## (`driving.bump_travel_m` + `vfx.wheel_arch_extra_m` for the stop's overshoot); drooping eases at `vfx.wheel_suspension_response`, tucking up is
## immediate so tyres never sink into a rising slope. Works for PUPPET cars too (Guest view).
## Public: `add(wheel)`, `set_bias(wheel, dy)` (extra model-space y from another rig),
## `update(visual, model, car, wheel_radius, delta)`.
class_name WheelTravel
extends RefCounted

const WORLD_MASK: int = 1
## Extra sweep length (m) above the arch and below the drooped tyre.
const RAY_MARGIN: float = 0.5
## Swept tyre width (m): narrower than the tread so walls beside the wheel are not hit.
const TYRE_WIDTH: float = 0.12

var _wheels: Array[Node3D] = []
var _rest_y: Array[float] = []
var _lift: Array[float] = []
var _bias: Dictionary = {}
var _tyre: CylinderShape3D = CylinderShape3D.new()
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func add(wheel: Node3D) -> void:
	_wheels.append(wheel)
	_rest_y.append(wheel.position.y)
	_lift.append(0.0)


func set_bias(wheel: Node3D, dy: float) -> void:
	_bias[wheel] = dy


func update(visual: Node3D, model: Node3D, car: PhysicsBody3D, wheel_radius: float,
		delta: float) -> void:
	var sag: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) \
		/ maxf(Tuning.get_float("driving.suspension_stiffness"), 0.01)
	var max_up: float = Tuning.get_float("driving.bump_travel_m") \
		+ Tuning.get_float("vfx.wheel_arch_extra_m")
	var follow: float = 1.0 - exp(-Tuning.get_float("vfx.wheel_suspension_response") * delta)
	var space: PhysicsDirectSpaceState3D = visual.get_world_3d().direct_space_state
	var model_xf: Transform3D = visual.global_transform * model.transform
	var up: Vector3 = car.global_transform.basis.y.normalized()
	var scale_y: float = maxf(model.scale.y, 0.0001)
	_tyre.radius = wheel_radius
	_tyre.height = TYRE_WIDTH
	_query.shape = _tyre
	_query.collision_mask = WORLD_MASK
	_query.exclude = [car.get_rid()]
	_query.motion = -up * (max_up + sag + 2.0 * RAY_MARGIN)
	# Cylinder axis along the car's axle (x).
	var axle: Basis = car.global_transform.basis.orthonormalized() * Basis(Vector3.BACK, PI * 0.5)
	for i: int in _wheels.size():
		var wheel: Node3D = _wheels[i]
		var hub: Vector3 = model_xf * Vector3(wheel.position.x, _rest_y[i], wheel.position.z)
		var top: Vector3 = hub + up * (max_up + RAY_MARGIN)
		_query.transform = Transform3D(axle, top)
		var fraction: float = space.cast_motion(_query)[0]
		var target: float = -sag
		if fraction < 1.0:
			target = clampf((top + _query.motion * fraction - hub).dot(up), -sag, max_up)
		_lift[i] = target if target > _lift[i] else lerpf(_lift[i], target, follow)
		wheel.position.y = _rest_y[i] + _lift[i] / scale_y + float(_bias.get(wheel, 0.0))
