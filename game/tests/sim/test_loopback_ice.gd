## Loopback 2P frozen lake (T-057, ADR 0015 DoD): the same static `ice_zone.tscn` in the Host and
## Guest worlds; the Guest's predicted car steers across it (80 ms RTT, 20 ms jitter, 5 % drop)
## and stays close to the Host's authoritative car.
extends TestCase

const ICE: String = "res://arenas/prefabs/ice_zone.tscn"

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1500


func after_each() -> void:
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_guest_prediction_over_ice() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(-40.0, 1.0, 0.0), 0.0, Vector3(18.0, 1.0, 40.0), 0.0, 40, 10, 0.05, 23)
	var zones: Array[IceZone] = []
	for world: Node3D in [_harness.host_world, _harness.guest_world]:
		var zone: IceZone = (load(ICE) as PackedScene).instantiate() as IceZone
		zone.position = Vector3(18.0, 0.0, -10.0)
		world.add_child(zone)
		zones.append(zone)
	await await_physics_frames(30)
	var err_sum: float = 0.0
	var err_max: float = 0.0
	var samples: int = 0
	var on_ice: PackedInt32Array = PackedInt32Array([0, 0])
	for tick: int in 420:
		_harness.set_guest_input(1, 0.35 if tick > 100 and tick < 170 else 0.0)
		_harness.set_host_input(0, 0.0)
		await await_physics_frames(1)
		for i: int in 2:
			on_ice[i] += zones[i].cars_inside()
		if tick >= 60:
			var e: float = _harness.guest_session.prediction.last_pos_error
			err_sum += e
			err_max = maxf(err_max, e)
			samples += 1
	var avg: float = err_sum / float(maxi(1, samples))
	print("[T-057] loopback ice: host %d ticks, guest %d ticks, avg_pred_err=%.3fm max=%.3fm"
		% [on_ice[0], on_ice[1], avg, err_max])
	assert_true(on_ice[0] > 20 and on_ice[1] > 20, "both worlds saw the car on the ice")
	assert_true(absi(on_ice[0] - on_ice[1]) <= 8, "Host and Guest agree on the ice window")
	assert_true(avg < 0.5, "avg Guest prediction error < 0.5 m (got %.3f)" % avg)
	assert_true(err_max < 1.5, "max Guest prediction error < 1.5 m (got %.3f)" % err_max)
