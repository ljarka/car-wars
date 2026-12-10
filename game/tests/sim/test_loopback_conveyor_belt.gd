## Loopback 2P conveyor belt (T-035, ADR 0015 DoD): the same belt segments in the Host and Guest
## worlds; the Guest's car rides them at half throttle (80 ms RTT profile). Both worlds derive the
## moving ground from the car positions, so the Guest's prediction stays close to the Host.
extends TestCase

const BELT: String = "res://arenas/prefabs/conveyor_belt.tscn"

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1500


func after_each() -> void:
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_guest_rides_the_belt_and_prediction_holds() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(-18.0, 1.0, 0.0), 0.0, Vector3(18.0, 1.0, 40.0), 0.0, 40, 10, 0.05, 29)
	for world: Node3D in [_harness.host_world, _harness.guest_world]:
		for z: float in [30.0, 10.0, -10.0, -30.0]:
			var belt: ConveyorBelt = (load(BELT) as PackedScene).instantiate() as ConveyorBelt
			belt.position = Vector3(18.0, 0.0, z)
			world.add_child(belt)
	await await_physics_frames(30)
	var z0: float = _harness.guest_car_h.global_position.z
	var err_max: float = 0.0
	for tick: int in 240:
		_harness.set_guest_input(0.5, 0.0)
		_harness.set_host_input(0, 0.0)
		await await_physics_frames(1)
		if tick >= 60:
			err_max = maxf(err_max, _harness.guest_session.prediction.last_pos_error)
	var travelled: float = z0 - _harness.guest_car_h.global_position.z
	print("[T-035] loopback belt: travelled %.1f m in 4 s, max_pred_err=%.3fm" % [travelled, err_max])
	assert_true(travelled > 30.0, "the belt carried the Guest's car on the Host (%.1f m)" % travelled)
	assert_true(err_max < 1.5, "max Guest prediction error < 1.5 m (got %.3f)" % err_max)
