## T-054 look check: Mission Mode on Warsaw. `CW_MISSION_VIEW`: `intro` (default card), `gate`
## (driving toward the answer gate of mission 1), `wrong` (the wrong-answer card with the equation).
extends Node3D


func _ready() -> void:
	var scene := (load("res://missions/mission_scene.tscn") as PackedScene).instantiate() as MissionScene
	scene.configure(ArenaRegistry.EDUCATION_TOWN, VehicleRegistry.PROTOTYPE, null)
	add_child(scene)
	var view: String = OS.get_environment("CW_MISSION_VIEW")
	if view == "gate" or view == "wrong":
		scene.director.go()
		var approach := Transform3D(Basis(Vector3.UP, PI), Vector3(-62.0, 5.6, 8.0))  # yaw 180 faces +Z (the gate)
		scene.director.reset_requested.emit(approach)
	if view == "wrong":
		await get_tree().create_timer(0.3).timeout
		var g: MissionGoal = scene.director.goal
		for z: Dictionary in g.zones:
			if int(z["value"]) != g.quiz.answer:
				for _i: int in MissionDirector.SETTLE_TICKS + 1:
					scene.director.tick(z["pos"] as Vector3, 0.1)
				break
