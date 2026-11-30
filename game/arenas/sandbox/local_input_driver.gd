## Driver backed by the local `PlayerInputController` (T-007a): feeds the car's forward speed back
## (hard launch / hard brake haptics) and returns the controller's input. Same contract as
## `DummyDriver`: `next_input(car, sim_delta) -> PlayerInput`.
## Public: `controller`, `next_input(car, sim_delta)`.
class_name LocalInputDriver
extends RefCounted

var controller: PlayerInputController


func _init(input_controller: PlayerInputController) -> void:
	controller = input_controller


func next_input(car: ChassisPhysics, sim_delta: float) -> PlayerInput:
	controller.observe_motion(car.forward_speed(), sim_delta)
	return controller.current_input()
