## Physical state of one car, used for corrections, snapshots and prediction (ADR 0002 item 9,
## ADR 0012): position, rotation, linear and angular velocity. Public fields + `copy()`,
## `transform()`, `from_transform(t, lin, ang)`, `lerp_to(other, weight)`, `distance_to(other)`.
class_name CarState
extends RefCounted

var position: Vector3 = Vector3.ZERO
var rotation: Quaternion = Quaternion.IDENTITY
var linear_velocity: Vector3 = Vector3.ZERO
var angular_velocity: Vector3 = Vector3.ZERO


static func from_transform(t: Transform3D, linear: Vector3, angular: Vector3) -> CarState:
	var out: CarState = CarState.new()
	out.position = t.origin
	out.rotation = t.basis.get_rotation_quaternion()
	out.linear_velocity = linear
	out.angular_velocity = angular
	return out


func transform() -> Transform3D:
	return Transform3D(Basis(rotation), position)


func copy() -> CarState:
	var out: CarState = CarState.new()
	out.position = position
	out.rotation = rotation
	out.linear_velocity = linear_velocity
	out.angular_velocity = angular_velocity
	return out


## Blend toward `other` (0 = self, 1 = other); rotation uses slerp.
func lerp_to(other: CarState, weight: float) -> CarState:
	var out: CarState = CarState.new()
	out.position = position.lerp(other.position, weight)
	out.rotation = rotation.slerp(other.rotation, weight)
	out.linear_velocity = linear_velocity.lerp(other.linear_velocity, weight)
	out.angular_velocity = angular_velocity.lerp(other.angular_velocity, weight)
	return out


func distance_to(other: CarState) -> float:
	return position.distance_to(other.position)
