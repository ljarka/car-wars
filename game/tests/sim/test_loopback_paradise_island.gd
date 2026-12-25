## Loopback 2P on Paradise Island (T-060, ADR 0015 DoD): Host and Guest build the same height-map
## ground and sea; the Guest's predicted car drives from the beach into the lagoon and along it
## (80 ms RTT, 20 ms jitter, 5 % drop) and stays close to the Host's authoritative car.
extends TestCase

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1500


func after_each() -> void:
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_guest_prediction_through_the_lagoon() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(0.0, 1.0, 57.0), 0.0, Vector3(20.0, 1.0, 60.0), 180.0, 40, 10, 0.05, 23)
	var layout: Dictionary = ArenaRegistry.load_layout(ArenaRegistry.PARADISE_ISLAND)
	var seas: Array[Ocean] = []
	for world: Node3D in [_harness.host_world, _harness.guest_world]:
		for child: Node in world.get_children():
			if child is StaticBody3D:
				child.free()  # the harness' flat test ground
		seas.append(ArenaBuilder.build(world, layout).find_child("Ocean", true, false) as Ocean)
	await await_physics_frames(30)
	var err_sum: float = 0.0
	var err_max: float = 0.0
	var samples: int = 0
	var wet: PackedInt32Array = PackedInt32Array([0, 0])
	for tick: int in 420:
		_harness.set_guest_input(1, 0.5 if tick > 120 and tick < 190 else 0.0)
		_harness.set_host_input(0, 0.0)
		await await_physics_frames(1)
		for i: int in 2:
			wet[i] += seas[i].cars_inside()
		if tick >= 60:
			var e: float = _harness.guest_session.prediction.last_pos_error
			err_sum += e
			err_max = maxf(err_max, e)
			samples += 1
	var avg: float = err_sum / float(maxi(1, samples))
	print("[T-060] loopback lagoon: host %d wet ticks, guest %d, avg_pred_err=%.3fm max=%.3fm"
		% [wet[0], wet[1], avg, err_max])
	assert_true(wet[0] > 60 and wet[1] > 60, "both worlds saw the car in the sea")
	assert_true(absi(wet[0] - wet[1]) <= 8, "Host and Guest agree on the wading window")
	assert_true(avg < 0.5, "avg Guest prediction error < 0.5 m (got %.3f)" % avg)
	assert_true(err_max < 1.5, "max Guest prediction error < 1.5 m (got %.3f)" % err_max)
