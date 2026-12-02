## Agent-controlled driver for the AI MCP bridge (`tests/ai_bridge/`).
## Implements the same `next_input(car, sim_delta) -> PlayerInput` contract as `DummyDriver`.
extends RefCounted

var _state: PlayerInput = PlayerInput.new()


func apply_command(cmd: Dictionary) -> void:
	if cmd.has("steer"):
		_state.steer = clampf(float(cmd["steer"]), -1.0, 1.0)
	if cmd.has("throttle"):
		_state.throttle = clampf(float(cmd["throttle"]), -1.0, 1.0)
	if cmd.has("fire_held"):
		_state.fire_held = bool(cmd["fire_held"])
	if bool(cmd.get("boost", false)):
		_state.boost_counter = (_state.boost_counter + 1) & 0xFF
	if bool(cmd.get("special", false)):
		_state.special_counter = (_state.special_counter + 1) & 0xFF
	if bool(cmd.get("cycle_weapon", false)):
		_state.weapon_cycle_counter = (_state.weapon_cycle_counter + 1) & 0xFF


func reset() -> void:
	_state = PlayerInput.new()


func next_input(_car: ChassisPhysics, _sim_delta: float) -> PlayerInput:
	return _state.copy()
