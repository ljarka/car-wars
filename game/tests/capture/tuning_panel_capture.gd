## Capture fixture (T-007b): sandbox with the `TUNE` drawer open on the Driving tab and one
## modified key, for `./scripts/capture-scene.sh res://tests/capture/tuning_panel_capture.tscn
## tune.png --frames 30`. Restores the tuning on exit.
extends Node

const SAMPLE_KEY: String = "driving.lateral_grip"
const SAMPLE_VALUE: float = 9.0


func _ready() -> void:
	Tuning.set_value(SAMPLE_KEY, SAMPLE_VALUE)
	TuningPanel.open()
	TuningPanel.show_tab("driving")


func _exit_tree() -> void:
	TuningPanel.close()
	Tuning.reset_all()
	Tuning.save_now()
