## Loopback 2P shallow water (ADR 0017, ADR 0015 DoD): the same static `water_pool.tscn` in the
## Host and Guest worlds; the Guest's predicted car wades through it with the network profile of
## T-008b (80 ms RTT, 20 ms jitter, 5 % drop) and stays close to the Host's authoritative car.
extends TestCase

const POOL: String = "res://arenas/prefabs/water_pool.tscn"

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1500


func after_each() -> void:
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_guest_prediction_through_water() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(-18.0, 1.0, 0.0), 0.0, Vector3(18.0, 1.0, 40.0), 0.0, 40, 10, 0.05, 23)
	for world: Node3D in [_harness.host_world, _harness.guest_world]:
		var pool: Node3D = (load(POOL) as PackedScene).instantiate() as Node3D
		pool.position = Vector3(18.0, 0.0, -40.0)
		world.add_child(pool)
	await await_physics_frames(30)
	var err_sum: float = 0.0
	var err_max: float = 0.0
	var samples: int = 0
	var host_wet: int = 0
	var guest_wet: int = 0
	for tick: int in 480:
		_harness.set_guest_input(1, 0.0)
		_harness.set_host_input(0, 0.0)
		await await_physics_frames(1)
		if _harness.guest_car_h.in_water():
			host_wet += 1
		if _harness.guest_car_g.in_water():
			guest_wet += 1
		if tick >= 60:
			var e: float = _harness.guest_session.prediction.last_pos_error
			err_sum += e
			err_max = maxf(err_max, e)
			samples += 1
	var avg: float = err_sum / float(maxi(1, samples))
	print("[ADR 0017] loopback water: host wet %d ticks, guest wet %d ticks, avg_pred_err=%.3fm max=%.3fm"
		% [host_wet, guest_wet, avg, err_max])
	assert_true(host_wet > 10 and guest_wet > 10, "both worlds saw the car wade")
	assert_true(absi(host_wet - guest_wet) <= 6, "Host and Guest agree on the wet window")
	assert_true(avg < 0.5, "avg Guest prediction error < 0.5 m (got %.3f)" % avg)
	assert_true(err_max < 1.5, "max Guest prediction error < 1.5 m (got %.3f)" % err_max)
