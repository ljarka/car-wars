## Chassis driving behaviour (T-004b, ADR 0002): acceleration, braking, reverse, boost, ramp
## jump, auto-righting, ram detection. World built in code (ChassisFixture). Prints measurements.
extends TestCase

const DRIVE: int = 1
const STOP: int = 0
const REVERSE: int = -1

var _world: Node3D


func before_each() -> void:
	tick_budget = 1500
	_world = Node3D.new()
	add_child(_world)
	ChassisFixture.build_ground(_world)


func after_each() -> void:
	_world.queue_free()


func _settle(car: ChassisPhysics) -> void:
	ChassisFixture.drive(car, STOP)
	await await_physics_frames(60)


func test_accelerates_to_top_speed() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await _settle(car)
	assert_eq(car.grounded_corners(), 4, "resting on 4 wheels")
	ChassisFixture.drive(car, DRIVE)
	await await_physics_frames(120)
	var at_2s: float = car.forward_speed()
	await await_physics_frames(360)
	var top: float = Tuning.get_float("vehicles.prototype.max_speed")
	print("accel: v(2s)=%.2f v(8s)=%.2f max=%.1f" % [at_2s, car.forward_speed(), top])
	assert_true(at_2s > 8.0, "quick launch")
	assert_near(car.forward_speed(), top, top * 0.05, "settles at top speed")
	assert_true(absf(car.global_position.x) < 0.5, "drives straight")


func test_brakes_to_standstill_and_holds() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await _settle(car)
	ChassisFixture.drive(car, DRIVE)
	await await_physics_frames(240)
	var v0: float = car.forward_speed()
	ChassisFixture.drive(car, STOP)
	var frames: int = 0
	while car.forward_speed() > 0.3 and frames < 600:
		await get_tree().physics_frame
		frames += 1
	print("brake: from %.2f m/s to stop in %.2f s" % [v0, frames / 60.0])
	assert_true(frames < 300, "stops within 5 s")
	await await_physics_frames(60)
	assert_true(absf(car.forward_speed()) < 0.3, "holds still in STOP")


func test_reverse_is_capped() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await _settle(car)
	ChassisFixture.drive(car, REVERSE)
	await await_physics_frames(360)
	var cap: float = Tuning.get_float("vehicles.prototype.reverse_speed")
	print("reverse: v=%.2f cap=%.1f" % [car.forward_speed(), cap])
	assert_near(car.forward_speed(), -cap, cap * 0.06, "reverse at -reverse_speed")


func test_boost_raises_top_speed() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await _settle(car)
	ChassisFixture.drive(car, DRIVE)
	await await_physics_frames(420)
	var normal: float = car.forward_speed()
	car.boosting = true
	await await_physics_frames(240)
	var boosted: float = car.forward_speed()
	print("boost: %.2f -> %.2f m/s" % [normal, boosted])
	assert_true(boosted > normal * 1.3, "boost adds top speed")
	car.boosting = false


func test_steering_turns_right() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await _settle(car)
	ChassisFixture.drive(car, DRIVE)
	await await_physics_frames(90)
	ChassisFixture.drive(car, DRIVE, 1.0)
	await await_physics_frames(30)
	var heading: Vector3 = -car.global_transform.basis.z
	var yaw_rate_deg: float = rad_to_deg(car.angular_velocity.y)
	print("steer: heading=%s yaw=%.1f°/s drifting=%s" % [str(heading), yaw_rate_deg, str(car.drifting)])
	assert_true(heading.x > 0.3, "steer +1 turns toward +X (right)")
	assert_true(yaw_rate_deg < -60.0, "clockwise yaw from above")
	assert_true(car.global_transform.basis.y.y > 0.8, "stays upright while turning")


## Boost with the lever released (STOP): the car still lurches forward for the boost, then the
## hold brake stops it again (`driving.boost_idle_throttle`).
func test_boost_from_standstill_moves_forward() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await _settle(car)
	car.boosting = true
	await await_physics_frames(roundi(Tuning.get_float("driving.boost_duration_s") * 60.0))
	var peak: float = car.forward_speed()
	car.boosting = false
	await await_physics_frames(180)
	print("idle boost: %.2f m/s, rolled %.1f m, then %.2f m/s" % [
		peak, -car.global_position.z, car.forward_speed()])
	assert_true(peak > 4.0, "boost moves a held car forward")
	assert_true(-car.global_position.z > 5.0, "travels a few metres")
	assert_true(absf(car.forward_speed()) < 0.3, "stops again after the boost")


func test_ramp_jump() -> void:
	ChassisFixture.build_ramp(_world, Vector3(0, 0, -40), 10.0, 3.0)
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	await _settle(car)
	ChassisFixture.drive(car, DRIVE)
	var airborne_ticks: int = 0
	var peak: float = 0.0
	for i: int in 420:
		await get_tree().physics_frame
		if car.global_position.z < -50.5 and car.grounded_corners() == 0:
			airborne_ticks += 1
		peak = maxf(peak, car.global_position.y)
	print("ramp: airborne %d ticks, peak y=%.2f, landed upright=%.2f" % [
		airborne_ticks, peak, car.global_transform.basis.y.y])
	assert_true(airborne_ticks > 20, "flies off the ramp")
	assert_true(peak > 3.5, "clears the ramp top")
	assert_true(car.global_transform.basis.y.y > 0.7, "lands on its wheels")


## Full throttle up a long 15° slope: the car loses speed (gravity beats the engine near the
## lowered uphill target) instead of holding or gaining it (`driving.uphill_speed_loss`).
func test_uphill_slows_down() -> void:
	tick_budget = 2000
	ChassisFixture.build_ramp(_world, Vector3(0, 0, -60), 80.0, 21.0, 12.0)
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0), 0.0, "viper")
	await _settle(car)
	ChassisFixture.drive(car, DRIVE)
	while car.global_position.z > -64.0:
		await get_tree().physics_frame
	var at_foot: float = car.forward_speed()
	while car.global_position.z > -110.0:
		await get_tree().physics_frame
	var on_slope: float = car.forward_speed()
	print("uphill: %.2f m/s at the foot -> %.2f m/s up the slope" % [at_foot, on_slope])
	assert_eq(car.grounded_corners(), 4, "stays on the slope")
	assert_true(on_slope < at_foot - 3.0, "slows down on the climb")
	assert_true(on_slope > 10.0, "still climbs")


## Full throttle down a long 15° slope: gravity and the raised downhill target carry the car
## past its flat top speed (`driving.downhill_speed_gain`).
func test_downhill_exceeds_top_speed() -> void:
	tick_budget = 2000
	ChassisFixture.build_ramp(_world, Vector3(0, 0, -20), 120.0, 32.0, 12.0)
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 32.0, -137.0), 180.0, "viper")
	await _settle(car)
	ChassisFixture.drive(car, DRIVE)
	var peak: float = 0.0
	while car.global_position.z < -24.0:
		await get_tree().physics_frame
		peak = maxf(peak, car.forward_speed())
	var top: float = Tuning.get_float("vehicles.viper.max_speed")
	print("downhill: peak %.2f m/s on the slope (flat top %.1f)" % [peak, top])
	assert_true(peak > top + 2.0, "runs faster than the flat top speed downhill")
	assert_true(peak < top * DriveModel.MAX_SLOPE_MULT + 1.0, "stays under the capped target")


func test_auto_righting() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.0, 0))
	car.rotation_degrees = Vector3(0, 0, 180)
	await await_physics_frames(60)
	assert_true(car.tilt_deg() > 150.0, "starts on its roof (%.0f°)" % car.tilt_deg())
	var frames: int = 0
	while car.tilt_deg() > 20.0 and frames < 300:
		await get_tree().physics_frame
		frames += 1
	print("auto-right: upright after %.2f s" % (frames / 60.0))
	assert_true(frames < 300, "rights itself within 5 s")
	await await_physics_frames(60)
	assert_true(car.global_transform.basis.y.y > 0.9, "stays upright")


func test_ram_detection_with_cooldown() -> void:
	var a: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	var b: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, -60), 180.0)
	var hits: Array[Dictionary] = []
	a.ram_detected.connect(func(other: ChassisPhysics, closing: float, dmg: float) -> void:
		hits.append({"car": "a", "other": other, "closing": closing, "dmg": dmg}))
	b.ram_detected.connect(func(other: ChassisPhysics, closing: float, dmg: float) -> void:
		hits.append({"car": "b", "other": other, "closing": closing, "dmg": dmg}))
	await _settle(a)
	ChassisFixture.drive(a, DRIVE)
	ChassisFixture.drive(b, DRIVE)
	await await_physics_frames(240)
	print("ram: %s" % str(hits.map(func(h: Dictionary) -> String:
		return "%s closing=%.1f dmg=%.1f" % [h["car"], h["closing"], h["dmg"]])))
	var a_hits: Array = hits.filter(func(h: Dictionary) -> bool: return h["car"] == "a")
	var b_hits: Array = hits.filter(func(h: Dictionary) -> bool: return h["car"] == "b")
	assert_true(a_hits.size() >= 1 and b_hits.size() >= 1, "both cars detect the ram")
	if a_hits.is_empty() or b_hits.is_empty():
		return
	assert_true(a_hits[0]["other"] == b and b_hits[0]["other"] == a, "other car reported")
	assert_true(float(a_hits[0]["closing"]) > 30.0, "head-on closing speed from pre-contact velocities")
	assert_near(float(a_hits[0]["dmg"]), Tuning.get_float("driving.ram_damage_max"), 0.01, "capped damage")
	assert_eq(a_hits.size(), 1, "cooldown: one hit per pair per contact burst")


func test_car_cannot_climb_vertical_wall() -> void:
	var wall: Node3D = (load("res://arenas/prefabs/wall.tscn") as PackedScene).instantiate() as Node3D
	wall.position = Vector3(0, 0, -18)
	_world.add_child(wall)
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 1.2, 0))
	var audio := AudioDirector.new()
	_world.add_child(audio)
	audio.follow(car, 0)
	await _settle(car)
	car.boosting = true
	Authority.emit(&"boost_activated", {"player_slot": 0})
	assert_true(audio.is_boost_active(), "boost audio starts on boost_activated")
	ChassisFixture.drive(car, DRIVE)
	var max_y: float = 0.0
	for _i: int in 180:
		await get_tree().physics_frame
		max_y = maxf(max_y, car.global_position.y)
	print("wall hit: max_y=%.2f m end_z=%.2f m impacts=%d" % [max_y, car.global_position.z, audio.impacts_played])
	assert_true(max_y < 1.8, "car stays on the ground instead of climbing the wall (max_y=%.2f)" % max_y)
	assert_true(car.global_position.z > -18.0, "car stays on the arena side of the wall")
	assert_true(audio.impacts_played >= 1, "obstacle collision triggers impact audio")
	car.boosting = false
	await await_process_frames(20)
	assert_false(audio.is_boost_active(), "boost audio fades out and stops when boost ends")


func test_drop_landing_emits_landed_without_audio() -> void:
	var car: ChassisPhysics = ChassisFixture.spawn_car(_world, Vector3(0, 4.0, 0))
	var landed_speeds: Array[float] = []
	car.landed.connect(func(v: float) -> void: landed_speeds.append(v))
	await await_physics_frames(90)
	print("drop landing: speeds=%s" % str(landed_speeds))
	assert_true(landed_speeds.size() >= 1, "dropping from 4 m emits landed signal")
	assert_true(landed_speeds[0] > 6.0, "heavier air fall speed (%.1f m/s)" % landed_speeds[0])

