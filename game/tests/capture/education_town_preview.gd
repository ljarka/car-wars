## Look-dev capture of `arena:education_town` (T-055). Env `CW_ET_VIEW`:
## `wide` (default overview), `islands` (Zone 3), `rooftops` (Zone 4), `skittles` (Zone 6),
## `drawbridge` (Zone 8), `coins` (Zone 10), `workshop` (Zone 11).
## Also prints mobile render stats (draw calls & primitives) after 10 frames.
## `./scripts/capture-scene.sh res://tests/capture/education_town_preview.tscn et.png --frames 20`
extends Node3D

const VIEWS: Dictionary = {
	"wide": [Vector3(120.0, 125.0, 165.0), Vector3(0.0, 2.0, -10.0)],
	"islands": [Vector3(-78.0, 18.0, -14.0), Vector3(-78.0, 1.5, -78.0)],
	"rooftops": [Vector3(36.0, 28.0, -10.0), Vector3(82.0, 16.0, -78.0)],
	"skittles": [Vector3(-80.0, 15.0, 42.0), Vector3(-80.0, 1.8, 92.0)],
	"drawbridge": [Vector3(0.0, 10.5, -36.0), Vector3(0.0, 3.5, -68.0)],
	"coins": [Vector3(24.0, 14.0, 80.0), Vector3(84.0, 1.8, 80.0)],
	"workshop": [Vector3(0.0, 8.5, 58.0), Vector3(0.0, 3.5, 84.0)],
}

var _frames: int = 0
var _logged: bool = false


func _ready() -> void:
	var arena: EducationTown = (load(ArenaRegistry.scene_path(ArenaRegistry.EDUCATION_TOWN)) as PackedScene).instantiate() as EducationTown
	add_child(arena)
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.PROTOTYPE, 0)
	car.position = Vector3(0.0, 1.2, 68.0)
	car.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(car)
	var view: String = OS.get_environment("CW_ET_VIEW")
	var v: Array = VIEWS.get(view, VIEWS["wide"])
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 1000.0
	add_child(cam)
	cam.look_at_from_position(v[0] as Vector3, v[1] as Vector3)
	cam.current = true


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 10 and not _logged:
		_logged = true
		var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		var prims: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		print("ET_RENDER_STATS view=%s draw_calls=%d primitives=%d" % [OS.get_environment("CW_ET_VIEW"), dc, prims])
