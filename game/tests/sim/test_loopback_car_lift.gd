## Loopback 2P car lift (T-037, ADR 0015 DoD): the Guest's world loads its lift 45 ticks after the
## Host's (as when phones load the arena at different times). Both lifts run on the shared world
## clock (`Authority.world_tick()`), so their platforms stay at the same height and the Guest's car
## rides up with a small prediction error (80 ms RTT profile, jitter, 5 % loss).
extends TestCase

const LIFT: String = "res://arenas/prefabs/car_lift.tscn"
const LIFT_POS: Vector3 = Vector3(18.0, 0.0, 0.0)

var _harness: LoopbackHarness = null


func before_each() -> void:
	tick_budget = 1500


func after_each() -> void:
	if _harness != null:
		_harness.teardown()
		_harness.queue_free()
		_harness = null


func _add_lift(world: Node3D, auth: Node) -> CarLift:
	var lift: CarLift = (load(LIFT) as PackedScene).instantiate() as CarLift
	lift.dwell_bottom_s = 1.5
	lift.travel_s = 2.5
	lift.dwell_top_s = 1.5
	lift.travel_height_m = 8.0
	lift.clock_authority = auth
	lift.position = LIFT_POS
	world.add_child(lift)
	return lift


func test_host_and_guest_lifts_share_the_world_clock() -> void:
	_harness = LoopbackHarness.new()
	add_child(_harness)
	_harness.setup(Vector3(-18.0, 1.0, 0.0), 0.0, LIFT_POS + Vector3(0.0, 1.0, 0.0), 0.0, 40, 10, 0.05, 31)
	var host_lift: CarLift = _add_lift(_harness.host_world, _harness.host_authority)
	await await_physics_frames(45)
	var guest_lift: CarLift = _add_lift(_harness.guest_world, _harness.guest_authority)
	await await_physics_frames(30)
	var height_err_max: float = 0.0
	var pred_err_max: float = 0.0
	var top_seen: float = 0.0
	for tick: int in 420:
		_harness.set_guest_input(0.0, 0.0)
		_harness.set_host_input(0, 0.0)
		await await_physics_frames(1)
		height_err_max = maxf(height_err_max, absf(host_lift.current_height_m() - guest_lift.current_height_m()))
		pred_err_max = maxf(pred_err_max, _harness.guest_session.prediction.last_pos_error)
		top_seen = maxf(top_seen, _harness.guest_car_h.global_position.y)
	print("[T-037] loopback lift: max height diff %.3f m, max_pred_err %.3f m, guest car top y %.2f"
			% [height_err_max, pred_err_max, top_seen])
	assert_true(top_seen > 7.5, "the Guest's car rode the Host's lift up (top y %.2f)" % top_seen)
	assert_true(height_err_max < 0.6, "Host and Guest platforms at the same height (max diff %.3f m)"
			% height_err_max)
	assert_true(pred_err_max < 1.5, "max Guest prediction error < 1.5 m (got %.3f)" % pred_err_max)
