## SimClock / RealClock (specs/game-design.md §3): virtual RealClock stepping under --fixed-fps.
extends TestCase


func test_real_clock_is_virtual_under_fixed_fps() -> void:
	assert_true(RealClock.is_virtual(), "runner enables virtual RealClock with --fixed-fps")
	var start: float = RealClock.now_ms()
	await await_process_frames(60)
	assert_near(RealClock.now_ms() - start, 1000.0, 1e-6, "60 frames = 1000 ms exactly")


func test_real_clock_ignores_time_scale() -> void:
	Engine.time_scale = 0.25
	var start: float = RealClock.now_ms()
	await await_process_frames(30)
	assert_near(RealClock.now_ms() - start, 500.0, 1e-6, "real time unaffected by slow-mo")


func test_sim_clock_accumulates_scaled_delta() -> void:
	var clock: SimClock = SimClock.new()
	for i: int in 60:
		clock.advance(0.25 / 60.0)
	assert_near(clock.now_s(), 0.25, 1e-9, "60 slow ticks = 0.25 s sim")
	assert_eq(clock.ticks(), 60, "ticks")
	var mark: float = clock.now_s()
	clock.advance(0.5)
	assert_near(clock.since(mark), 0.5, 1e-12, "since")
	clock.reset()
	assert_eq(clock.now_s(), 0.0, "reset")


func test_virtual_clock_manual_control() -> void:
	var was: float = RealClock.now_ms()
	RealClock.advance_virtual(250.0)
	assert_near(RealClock.now_ms() - was, 250.0, 1e-9, "advance_virtual")
