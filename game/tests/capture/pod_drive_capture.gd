## Capture scene (weapon look pass): the sandbox player car equips a Standard Weapon and drives
## forward + turns, to check the pod moves with the car (`CW_POD_WEAPON=<id>`, default Mine).
## `./scripts/capture-scene.sh res://tests/capture/pod_drive_capture.tscn drive.png --frames 150`
extends Node

const SANDBOX: String = "res://arenas/sandbox/sandbox.tscn"
const EQUIP_FRAME: int = 10

var _sandbox: Sandbox = null
var _frame: int = 0
var _equip_late: bool = false


class ThrottleDriver:
	extends RefCounted

	var ticks: int = 0
	var pickup: bool = false
	var hold_fire: bool = false

	func next_input(_car: ChassisPhysics, _sim_delta: float) -> PlayerInput:
		ticks += 1
		var inp := PlayerInput.new()
		inp.throttle = 1.0 if ticks < (90 if pickup else 70) else 0.0
		inp.steer = 0.0 if pickup else 0.4
		inp.fire_held = not hold_fire and ticks > (200 if pickup else 40)
		return inp


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the sandbox pauses when the window loses focus
	_sandbox = (load(SANDBOX) as PackedScene).instantiate() as Sandbox
	add_child(_sandbox)


func _process(_delta: float) -> void:
	if get_tree().paused:
		_sandbox.set_paused(false)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame % 30 == 0 and OS.get_environment("CW_POD_DEBUG") == "1":
		var car: ChassisPhysics = _sandbox.get_car(Sandbox.PLAYER_SLOT)
		var lo: WeaponLoadout = _sandbox.combat.loadouts[Sandbox.PLAYER_SLOT]
		var pod: Node3D = lo.pod_node()
		printerr("f%d car=%s sleep=%s v=%.2f pod=%s" % [_frame, car.global_position, car.sleeping,
				car.linear_velocity.length(), pod.global_position if pod != null else "none"])
	if _equip_late and _frame == EQUIP_FRAME + 60:
		_sandbox.combat.loadouts[Sandbox.PLAYER_SLOT].equip_standard(WeaponRegistry.MINE)
	if _frame != EQUIP_FRAME or _sandbox.combat == null:
		return
	var driver := ThrottleDriver.new()
	driver.pickup = OS.get_environment("CW_POD_PICKUP") == "1"  # drive through the crate instead
	if OS.get_environment("CW_POD_STOP") == "1":  # equip mid-drive, then come to rest
		driver.pickup = true
		driver.hold_fire = true
		_equip_late = true
	elif not driver.pickup:
		var wid: int = OS.get_environment("CW_POD_WEAPON").to_int()
		_sandbox.combat.loadouts[Sandbox.PLAYER_SLOT].equip_standard(
				wid if wid > 0 else WeaponRegistry.MINE)
	if OS.get_environment("CW_POD_IDLE") != "1":
		_sandbox.set_car_driver(Sandbox.PLAYER_SLOT, driver)
