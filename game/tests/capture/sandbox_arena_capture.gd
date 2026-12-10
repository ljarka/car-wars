## Look-dev capture (T-034): the Sandbox on a chosen arena (env `CW_SANDBOX_ARENA`, default Warsaw)
## with the player's chosen car (env `CW_SANDBOX_CAR`, default Viper), or `CW_SANDBOX_PICK=1` for the
## Arena Select screen in sandbox mode.
## `./scripts/capture-scene.sh res://tests/capture/sandbox_arena_capture.tscn sandbox_pick.png --frames 60`
extends Node


func _ready() -> void:
	if OS.get_environment("CW_SANDBOX_PICK") == "1":
		var sel: ArenaSelectScreen = (load("res://ui/arena_select_screen.tscn") as PackedScene).instantiate() as ArenaSelectScreen
		sel.for_sandbox = true
		sel.selected_arena = SandboxWorld.TEST_FIELD
		add_child(sel)
		return
	var arena: String = OS.get_environment("CW_SANDBOX_ARENA")
	var car: String = OS.get_environment("CW_SANDBOX_CAR")
	SandboxWorld.arena_id = arena if arena != "" else ArenaRegistry.WARSAW_BEMOWO
	SandboxVehicles.player_vehicle = car if VehicleRegistry.has(car) else VehicleRegistry.VIPER
	add_child((load("res://arenas/sandbox/sandbox.tscn") as PackedScene).instantiate())
