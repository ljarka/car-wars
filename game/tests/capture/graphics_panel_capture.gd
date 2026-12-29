## Capture fixture (T-068): Settings with the Graphics overlay open (`CARWARS_SHOT=settings`: closed).
extends Node


func _ready() -> void:
	var s: SettingsScreen = (load("res://ui/settings_screen.tscn") as PackedScene).instantiate() as SettingsScreen
	add_child(s)
	if OS.get_environment("CARWARS_SHOT") != "settings":
		s.open_graphics.call_deferred()
