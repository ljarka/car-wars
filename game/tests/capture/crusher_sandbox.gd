## Capture (T-013): the sandbox with the player in the Crusher (`SandboxVehicles`), golden pad in
## the arena. `./scripts/capture-scene.sh res://tests/capture/crusher_sandbox.tscn s.png --frames 90`
extends Node

const SANDBOX: String = "res://arenas/sandbox/sandbox.tscn"


func _ready() -> void:
	SandboxVehicles.player_vehicle = VehicleRegistry.CRUSHER
	add_child((load(SANDBOX) as PackedScene).instantiate())


func _exit_tree() -> void:
	SandboxVehicles.player_vehicle = VehicleRegistry.PROTOTYPE
