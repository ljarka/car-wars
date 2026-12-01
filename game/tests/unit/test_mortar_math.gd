## Sky Mortar pure maths (T-011, specs/game-design.md §6.1): lead, scatter distribution, shell path,
## and the statistical design target — ~70 % vs. a non-dodging target, dodgeable with Boost + turn.
extends TestCase

const SAMPLES: int = 2000
const STEP_S: float = 1.0 / 60.0

var _cfg: TuningConfig


func before_each() -> void:
	_cfg = TuningConfig.from_files("res://config/tuning_schema.json", "res://config/default_tuning.json")


func test_predict_and_shell_path() -> void:
	var p: Vector3 = MortarMath.predict(Vector3(1.0, 0.5, 2.0), Vector3(10.0, 5.0, 0.0), 2.0)
	assert_eq(p, Vector3(21.0, 0.5, 2.0), "lead uses horizontal velocity only")
	var o: Vector3 = Vector3(0.0, 1.0, 0.0)
	var land: Vector3 = Vector3(20.0, 1.0, 0.0)
	assert_eq(MortarMath.shell_position(o, land, 28.0, 0.0, 2.0), o, "starts at the launcher")
	assert_eq(MortarMath.shell_position(o, land, 28.0, 2.0, 2.0), land, "ends on the landing point")
	var mid: Vector3 = MortarMath.shell_position(o, land, 28.0, 1.0, 2.0)
	assert_near(mid.y, 29.0, 1e-4, "apex 28 m above the line at mid-flight")
	assert_near(mid.x, 10.0, 1e-4, "horizontal lerp")


func test_scatter_is_uniform_by_area_and_bounded() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var inner: int = 0
	for i: int in SAMPLES:
		var s: Vector3 = MortarMath.scatter(rng, 3.5)
		assert_true(s.length() <= 3.5 + 1e-4 and s.y == 0.0, "inside the horizontal disc")
		if s.length() <= 3.5 * sqrt(0.5):
			inner += 1
	var share: float = float(inner) / float(SAMPLES)
	assert_true(share > 0.45 and share < 0.55, "half the area holds half the shells (%.3f)" % share)
	assert_eq(MortarMath.scatter(rng, 0.0), Vector3.ZERO, "zero scatter")


func test_hit_rate_vs_straight_target_is_60_to_80_percent() -> void:
	var rate: float = _hit_rate(false)
	assert_true(rate >= 0.6 and rate <= 0.8, "non-dodging 20 m/s target hit rate %.3f" % rate)


func test_hit_rate_vs_target_boosting_sideways_at_warning_is_below_40_percent() -> void:
	var rate: float = _hit_rate(true)
	assert_true(rate < 0.4, "Boost + hard turn at the warning ring dodges (hit rate %.3f)" % rate)


## Fires `SAMPLES` seeded shells at a car driving straight at 20 m/s. With `dodge`, when the
## warning ring appears the car boosts (`driving.boost_speed_mult`) and turns at full rate
## (`vehicles.prototype.turn_speed`).
func _hit_rate(dodge: bool) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261201
	var flight: float = _cfg.get_float("weapons.sky_mortar_flight_s")
	var warning: float = _cfg.get_float("weapons.sky_mortar_warning_s")
	var scatter_m: float = _cfg.get_float("weapons.sky_mortar_scatter_m")
	var radius: float = _cfg.get_float("weapons.sky_mortar_blast_radius_m")
	var turn_rad: float = deg_to_rad(_cfg.get_float("vehicles.prototype.turn_speed"))
	var boost_mult: float = _cfg.get_float("driving.boost_speed_mult")
	var hits: int = 0
	for i: int in SAMPLES:
		var heading: float = rng.randf() * TAU
		var pos: Vector3 = Vector3(rng.randf_range(-40.0, 40.0), 0.0, rng.randf_range(-40.0, 40.0))
		var speed: float = 20.0
		var vel: Vector3 = Vector3(cos(heading), 0.0, sin(heading)) * speed
		var land: Vector3 = MortarMath.aim_point(pos, vel, flight, scatter_m, rng)
		var turn_sign: float = 1.0 if rng.randf() < 0.5 else -1.0
		var t: float = 0.0
		while t < flight - 1e-6:
			if dodge and t >= flight - warning:
				heading += turn_sign * turn_rad * STEP_S
				speed = 20.0 * boost_mult
			pos += Vector3(cos(heading), 0.0, sin(heading)) * speed * STEP_S
			t += STEP_S
		if MortarMath.is_hit(land, pos, radius):
			hits += 1
	return float(hits) / float(SAMPLES)
