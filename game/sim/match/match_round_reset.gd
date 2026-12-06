## Static helpers of `MatchController` (T-017a, split out 2026-12-06 to keep the controller under
## the 300-line cap): put every car back on its spawn with a reset Boost meter, reset the combat
## rig (authority only), the local controls and the camera; freeze / unfreeze all cars.
## Public: `reset_entities(...)`, `set_frozen(cars, on)`.
class_name MatchRoundReset
extends RefCounted


static func reset_entities(cars: Array[ChassisPhysics], spawns: Array[Transform3D],
		meters: Array[BoostMeter], combat: CombatRig, is_authority: bool,
		controller: PlayerInputController, camera: ChaseCamera) -> void:
	for slot: int in cars.size():
		if slot < spawns.size():
			var st: CarState = CarState.from_transform(spawns[slot], Vector3.ZERO, Vector3.ZERO)
			cars[slot].queue_correction(st, 1.0)
			cars[slot].reset_physics_interpolation()
		cars[slot].boosting = false
		if slot < meters.size():
			meters[slot].reset_round()
	if combat != null and is_authority:
		combat.reset_round()
	if controller != null:
		controller.slider.reset()
		controller.stick.reset()
	if camera != null:
		camera.snap()


static func set_frozen(cars: Array[ChassisPhysics], on: bool) -> void:
	for car: ChassisPhysics in cars:
		if car != null and is_instance_valid(car):
			car.frozen_by_special = on
