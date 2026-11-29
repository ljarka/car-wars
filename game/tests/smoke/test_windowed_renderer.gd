## Windowed smoke (run by `verify.sh --windowed-smoke`, never headless): the real `mobile`
## renderer draws a lit 3D scene and the boot UI, and slow-mo keeps the scaled physics step with
## rendering active (ADR 0006 item 6, ADR 0013 item 4).
extends TestCase

const LIT_CUBE: String = "res://tests/capture/smoke_lit_cube.tscn"
const BOOT: String = "res://ui/boot_placeholder.tscn"


class DeltaProbe:
	extends Node
	var deltas: PackedFloat64Array = PackedFloat64Array()

	func _physics_process(delta: float) -> void:
		deltas.append(delta)


func test_display_and_renderer() -> void:
	assert_true(DisplayServer.get_name() != "headless", "smoke tier must run windowed")
	assert_eq(RenderingServer.get_current_rendering_method(), "mobile", "rendering method")


func test_lit_scene_renders() -> void:
	assert_true(await _renders_non_blank(LIT_CUBE), "lit cube renders more than one color")


func test_boot_ui_renders() -> void:
	assert_true(await _renders_non_blank(BOOT), "boot placeholder renders more than one color")


func test_slow_mo_step_while_rendering() -> void:
	var probe: DeltaProbe = DeltaProbe.new()
	add_child(probe)
	Engine.time_scale = 0.25
	await await_process_frames(2)
	probe.deltas.clear()
	await await_process_frames(30)
	Engine.time_scale = 1.0
	assert_eq(probe.deltas.size(), 30, "physics ticks per 30 frames")
	for d: float in probe.deltas:
		assert_near(d, 0.25 / 60.0, 1e-9, "scaled physics delta")
	probe.queue_free()


func _renders_non_blank(path: String) -> bool:
	var node: Node = (load(path) as PackedScene).instantiate()
	add_child(node)
	await await_process_frames(10)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	node.queue_free()
	await await_process_frames(1)
	var first: Color = image.get_pixel(0, 0)
	for y: int in range(0, image.get_height(), 16):
		for x: int in range(0, image.get_width(), 16):
			if not image.get_pixel(x, y).is_equal_approx(first):
				return true
	return false
