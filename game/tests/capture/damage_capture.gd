## T-012 look fixture: the sandbox target car parked side-on 10 m ahead of the player in one damage
## state. `mode`: `smoke` (55 % HP, grey hood smoke), `fire` (25 % HP, black smoke + flames),
## `wreck` (KO at `KO_FRAME`: pooled explosion, flying wheels + scrap, KO slow-mo; capture a few
## frames later for the mid-explosion look). Capture with e.g.
## `./scripts/capture-scene.sh res://tests/capture/damage_wreck.tscn wreck.png --frames 70`.
extends Node

const SANDBOX: String = "res://arenas/sandbox/sandbox.tscn"
const PLACE_FRAME: int = 5
const DAMAGE_FRAME: int = 12
const KO_FRAME: int = 50
const AHEAD_M: float = 7.0

@export_enum("smoke", "fire", "wreck") var mode: String = "smoke"

var _sandbox: Sandbox
var _frames: int = 0


func _ready() -> void:
	_sandbox = (load(SANDBOX) as PackedScene).instantiate()
	add_child(_sandbox)
	_sandbox.set_car_driver(Sandbox.TARGET_SLOT, DummyDriver.new(DummyDriver.Mode.IDLE))


func _physics_process(_delta: float) -> void:
	_frames += 1
	var hull: DamageHull = _sandbox.combat.hulls[Sandbox.TARGET_SLOT]
	if _frames == PLACE_FRAME:
		var player: Transform3D = _sandbox.get_car(Sandbox.PLAYER_SLOT).global_transform
		var pos: Vector3 = player.origin - player.basis.z * AHEAD_M
		var xf := Transform3D(player.basis.rotated(Vector3.UP, deg_to_rad(70.0)), pos)
		_sandbox.get_car(Sandbox.TARGET_SLOT).queue_correction(
				CarState.from_transform(xf, Vector3.ZERO, Vector3.ZERO), 1.0)
	elif _frames == DAMAGE_FRAME and mode != "wreck":
		hull.set_hp(roundi(hull.max_hp * (0.55 if mode == "smoke" else 0.25)))
	elif _frames == DAMAGE_FRAME and mode == "wreck":
		hull.set_hp(roundi(hull.max_hp * 0.25))
	elif _frames == KO_FRAME and mode == "wreck":
		hull.apply_damage(9999, "capture")

