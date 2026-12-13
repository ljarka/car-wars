## First-KO hitch guard (specs/game-design.md §4.2, T-012): at arena load, renders every explosion,
## smoke, fire, spark, wreck and slow-mo vignette material for `FRAMES` frames — tiny, just in front
## of the active camera so the GPU really draws (and compiles) them — then frees itself.
## Public: `run()`, `FRAMES`, signal `done`, `warmed` (materials touched, for tests).
class_name VfxPrewarm
extends Node3D

signal done

const FRAMES: int = 4
const TINY: float = 0.02
const AHEAD_M: float = 3.0

var warmed: int = 0
var _frames_left: int = 0
var _canvas: CanvasLayer = null


func run() -> void:
	top_level = true
	scale = Vector3.ONE * TINY
	_place()
	var boom: Explosion = (load(Explosion.SCENE) as PackedScene).instantiate() as Explosion
	boom.pooled = true
	add_child(boom)
	boom.play(TINY)
	warmed += 1
	for p: GPUParticles3D in DamageVfx.build_emitters(self):
		p.emitting = true
		warmed += 1
	var char_mesh := MeshInstance3D.new()
	char_mesh.mesh = BoxMesh.new()
	var char_mat := StandardMaterial3D.new()
	char_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	char_mat.albedo_color = Wreck.CHAR_COLOR
	char_mesh.material_overlay = char_mat
	add_child(char_mesh)
	warmed += 1
	_canvas = CanvasLayer.new()
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(2.0, 2.0)
	var vmat := ShaderMaterial.new()
	vmat.shader = SlowMoVignette.shader()
	rect.material = vmat
	_canvas.add_child(rect)
	add_child(_canvas)
	warmed += 1
	_frames_left = FRAMES


func _process(_delta: float) -> void:
	if _frames_left <= 0:
		return
	_place()
	_frames_left -= 1
	if _frames_left == 0:
		done.emit()
		queue_free()


func _exit_tree() -> void:
	SlowMoVignette.SHADER = null


func _place() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		global_position = cam.global_position - cam.global_basis.z * AHEAD_M
	else:
		global_position = Vector3(0.0, -200.0, 0.0)
