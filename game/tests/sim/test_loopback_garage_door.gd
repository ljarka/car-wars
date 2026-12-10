## Loopback 2P garage door (T-033, ADR 0015 DoD): the same `garage_door.tscn` in the Host and Guest
## worlds; the Guest's car drives at it (80 ms RTT profile), both worlds roll the door up from the
## cars they see, the car drives through, and the Guest's prediction stays close to the Host.
extends TestCase

const DOOR: String = "res://arenas/prefabs/garage_door.tscn"

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1500


func after_each() -> void:
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func test_guest_drives_through_the_door_both_worlds_open_it() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(-18.0, 1.0, 0.0), 0.0, Vector3(18.0, 1.0, 40.0), 0.0, 40, 10, 0.05, 29)
	var doors: Array[GarageDoor] = []
	for world: Node3D in [_harness.host_world, _harness.guest_world]:
		var door: GarageDoor = (load(DOOR) as PackedScene).instantiate() as GarageDoor
		door.position = Vector3(18.0, 0.0, 0.0)
		door.rotation_degrees.y = 90.0
		world.add_child(door)
		doors.append(door)
	await await_physics_frames(30)
	var host_open: int = 0
	var guest_open: int = 0
	var err_max: float = 0.0
	for tick: int in 360:
		_harness.set_guest_input(1, 0.0)
		_harness.set_host_input(0, 0.0)
		await await_physics_frames(1)
		host_open += 1 if doors[0].openness > 0.5 else 0
		guest_open += 1 if doors[1].openness > 0.5 else 0
		if tick >= 60:
			err_max = maxf(err_max, _harness.guest_session.prediction.last_pos_error)
	print("[T-033] loopback door: host open %d ticks, guest open %d ticks, max_pred_err=%.3fm"
		% [host_open, guest_open, err_max])
	assert_true(host_open > 30 and guest_open > 30, "both worlds rolled the door up")
	assert_true(absi(host_open - guest_open) <= 12, "Host and Guest agree on the open window")
	assert_true(_harness.guest_car_h.global_position.z < -6.0, "the car drove through on the Host")
	assert_true(err_max < 1.5, "max Guest prediction error < 1.5 m (got %.3f)" % err_max)
