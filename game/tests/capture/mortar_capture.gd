## T-011 look check: the sandbox with the player firing a Sky Mortar at the target car, captured
## while the shell falls and the ground warning ring pulses (`capture-scene.sh ... --frames 118`).
extends Node

const SANDBOX: String = "res://arenas/sandbox/sandbox.tscn"
const FIRE_FRAME: int = 20

var _sandbox: Sandbox = null
var _frame: int = 0


func _ready() -> void:
	_sandbox = (load(SANDBOX) as PackedScene).instantiate() as Sandbox
	add_child(_sandbox)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame != FIRE_FRAME or _sandbox.combat == null:
		return
	_sandbox.combat.loadouts[Sandbox.PLAYER_SLOT].equip_standard(WeaponRegistry.SKY_MORTAR)
	var inp := PlayerInput.new()
	inp.fire_held = true
	_sandbox.combat.step_slot(Sandbox.PLAYER_SLOT, inp, null, 1.0 / 60.0)
