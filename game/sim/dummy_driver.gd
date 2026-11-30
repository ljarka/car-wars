## Scripted target-car driver for the sandbox and tests (T-007a). `IDLE` = STOP (brakes and
## holds), `CIRCLE` = DRIVE with a constant steer (`bot.dummy_circle_steer`) at a capped speed
## (`bot.dummy_speed_scale` via the chassis `drive_scale`, so the circle stays small), live.
## Driver contract (shared with `LocalInputDriver`, later bot / net drivers):
## `next_input(car: ChassisPhysics, sim_delta: float) -> PlayerInput`, called every physics tick
## by the scene that owns the car.
## Public: `Mode`, `mode`, `next_input(car, sim_delta)`.
class_name DummyDriver
extends RefCounted

enum Mode { IDLE, CIRCLE }

var mode: Mode = Mode.CIRCLE


func _init(initial: Mode = Mode.CIRCLE) -> void:
	mode = initial


func next_input(car: ChassisPhysics, _sim_delta: float) -> PlayerInput:
	var input: PlayerInput = PlayerInput.new()
	car.drive_scale = Tuning.get_float("bot.dummy_speed_scale") if mode == Mode.CIRCLE else 1.0
	if mode == Mode.CIRCLE:
		input.throttle_state = ThrottleStateMachine.State.DRIVE
		input.steer = Tuning.get_float("bot.dummy_circle_steer")
	else:
		input.throttle_state = ThrottleStateMachine.State.STOP
	return input
