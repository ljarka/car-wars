## Capture fixture (T-036): Settings with the Credits overlay open,
## for `./scripts/capture-scene.sh res://tests/capture/credits_capture.tscn out.png`.
extends Node


func _ready() -> void:
	var s: SettingsScreen = (load("res://ui/settings_screen.tscn") as PackedScene).instantiate() as SettingsScreen
	add_child(s)
	s.open_credits.call_deferred()
