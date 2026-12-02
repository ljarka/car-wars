## Capture scene (T-013): `veh:crusher` (P1) next to the prototype target on flat ground. `mode`:
## `still` (3/4 view: sits on its wheels, jaw open, strobes), `crush` (Compactor grabs the prototype
## at `GRAB_FRAME`; capture mid-crush, e.g. `--frames 120`), `reverse` (rear view while the
## Crusher backs up: reverse lights on), `damage` (bent parts at stage 3), `wreck` (damage stage 4).
## `./scripts/capture-scene.sh res://tests/capture/crusher_capture.tscn crusher.png --frames 90`
extends Node3D

const GRAB_FRAME: int = 60
const CAMERA_POS: Vector3 = Vector3(7.5, 3.2, -3.0)

@export_enum("still", "crush", "reverse", "damage", "wreck") var mode: String = "still"

var _rig: CombatRig = null
var _crusher: ChassisPhysics = null
var _frames: int = 0


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	var crusher: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.CRUSHER, 0)
	crusher.position = Vector3(0.0, 1.4, 0.0)
	add_child(crusher)
	_crusher = crusher
	var target: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.PROTOTYPE, 1)
	target.position = Vector3(0.0, 1.2, -6.0)
	target.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	add_child(target)
	_rig = CombatRig.new()
	add_child(_rig)
	_rig.setup([crusher, target], [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)])
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(CAMERA_POS, Vector3(0.0, 0.8, -2.5))
	if mode == "reverse":
		cam.look_at_from_position(Vector3(2.2, 2.2, 4.0), Vector3(0.0, 0.8, 0.0))
	elif mode == "damage" or mode == "wreck":
		cam.look_at_from_position(Vector3(2.2, 2.2, 4.0), Vector3(0.0, 0.8, 0.0))
	cam.current = true
	if mode == "damage":
		(_crusher.get_node("Visual") as Node).call("apply_damage_stage", 3)
	if mode == "wreck":
		(_crusher.get_node("Visual") as Node).call("apply_damage_stage", 4)


func _physics_process(_delta: float) -> void:
	_frames += 1
	if mode == "reverse" and _frames > 20:
		ChassisFixture.drive(_crusher, -1.0)
	if mode == "crush" and _frames == GRAB_FRAME:
		_rig.loadouts[0].add_charges(1)
		var inp := PlayerInput.new()
		inp.special_counter = 1
		_rig.step_slot(0, inp, PlayerInput.new(), 1.0 / 60.0)
