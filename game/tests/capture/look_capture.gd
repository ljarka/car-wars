## Look-target capture fixture (T-007c, ADR 0016 item 5): the sandbox in one of several staged
## moments. `mode`: `wide` (as is), `boost` (player drives, Boost from frame 20, drifting turn),
## `explosion` (layered explosion ahead, fired at `EXPLODE_FRAME`), `low_sun` (low-sun palette),
## `ui` (DBG overlay + TUNE drawer open). Capture with e.g.
## `./scripts/capture-scene.sh res://tests/capture/look_boost.tscn boost.png --frames 100`.
extends Node

const SANDBOX: String = "res://arenas/sandbox/sandbox.tscn"
const LOW_SUN: String = "res://assets/look/sandbox_palette_low_sun.tres"
const BOOST_FRAME: int = 20
const EXPLODE_FRAME: int = 60
const TURN_STEER: float = 0.35


## Player stand-in for the staged captures.
class StageDriver:
	extends RefCounted
	var ticks: int = 0
	var steer: float = 0.0

	func next_input(_car: ChassisPhysics, _dt: float) -> PlayerInput:
		ticks += 1
		var input: PlayerInput = PlayerInput.new()
		input.throttle_state = ThrottleStateMachine.State.DRIVE
		input.steer = steer
		input.boost_counter = 1 if ticks >= BOOST_FRAME else 0
		return input


@export_enum("wide", "boost", "explosion", "low_sun", "ui") var mode: String = "wide"

var _sandbox: Sandbox
var _frames: int = 0


func _ready() -> void:
	_sandbox = (load(SANDBOX) as PackedScene).instantiate()
	add_child(_sandbox)
	match mode:
		"boost":
			var d: StageDriver = StageDriver.new()
			d.steer = TURN_STEER
			_sandbox.set_car_driver(Sandbox.PLAYER_SLOT, d)
		"low_sun":
			(_sandbox.get_node("Look") as ArenaLook).apply(load(LOW_SUN))
		"ui":
			DebugOverlay.toggle()
			TuningPanel.open()
			TuningPanel.show_tab("vfx")


func _physics_process(_delta: float) -> void:
	_frames += 1
	if mode == "explosion" and _frames == EXPLODE_FRAME:
		_sandbox.explode_ahead()


func _exit_tree() -> void:
	if DebugOverlay.visible:
		DebugOverlay.toggle()
	TuningPanel.close()
