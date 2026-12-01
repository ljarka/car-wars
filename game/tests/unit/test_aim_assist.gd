## AimAssist unit tests (T-010): ballistic cone edges, range cutoff, LOS gating, and homing cone.
extends TestCase

var _cfg: TuningConfig


func before_each() -> void:
	_cfg = TuningConfig.from_files(Tuning.SCHEMA_PATH, Tuning.DEFAULTS_PATH)


func test_ballistic_cone_edges_range_and_los() -> void:
	var origin := Vector3.ZERO
	var fwd := Vector3(0.0, 0.0, -1.0)
	# Inside 15 deg cone (10 deg right, 20 m ahead) -> snaps to target.
	var target_in := Vector3(sin(deg_to_rad(10.0)) * 20.0, 0.0, -cos(deg_to_rad(10.0)) * 20.0)
	var dir_in: Vector3 = AimAssist.ballistic_direction(origin, fwd, target_in, _cfg, true)
	assert_near(dir_in.distance_to(target_in.normalized()), 0.0, 1e-4, "snaps inside 15 deg cone")

	# Blocked LOS -> stays straight forward.
	var dir_blocked: Vector3 = AimAssist.ballistic_direction(origin, fwd, target_in, _cfg, false)
	assert_near(dir_blocked.distance_to(fwd), 0.0, 1e-4, "no snap when LOS is blocked")

	# Outside 15 deg cone (20 deg right, 20 m ahead) -> stays straight forward.
	var target_out := Vector3(sin(deg_to_rad(20.0)) * 20.0, 0.0, -cos(deg_to_rad(20.0)) * 20.0)
	var dir_out: Vector3 = AimAssist.ballistic_direction(origin, fwd, target_out, _cfg, true)
	assert_near(dir_out.distance_to(fwd), 0.0, 1e-4, "no snap outside 15 deg cone")

	# Beyond 45 m range (50 m straight ahead, slight offset) -> stays straight forward.
	var target_far := Vector3(2.0, 0.0, -50.0)
	var dir_far: Vector3 = AimAssist.ballistic_direction(origin, fwd, target_far, _cfg, true)
	assert_near(dir_far.distance_to(fwd), 0.0, 1e-4, "no snap beyond 45 m range")


func test_homing_cone_45_deg_and_los() -> void:
	var origin := Vector3.ZERO
	var fwd := Vector3(0.0, 0.0, -1.0)
	var inside := Vector3(sin(deg_to_rad(40.0)) * 25.0, 0.0, -cos(deg_to_rad(40.0)) * 25.0)
	var outside := Vector3(sin(deg_to_rad(50.0)) * 25.0, 0.0, -cos(deg_to_rad(50.0)) * 25.0)
	assert_true(AimAssist.homing_locked(origin, fwd, inside, _cfg, true), "40 deg locks")
	assert_false(AimAssist.homing_locked(origin, fwd, inside, _cfg, false), "blocked LOS does not lock")
	assert_false(AimAssist.homing_locked(origin, fwd, outside, _cfg, true), "50 deg does not lock")
