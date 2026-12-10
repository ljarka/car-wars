## Arena Select pages (T-032): cards on pages of `PAGE_SIZE`, ◀ / ▶ and swipes turn the page,
## the selected arena's page opens first, arrows hidden with a single page.
extends TestCase

const SCREEN: String = "res://ui/arena_select_screen.tscn"


func _open(selected: String) -> ArenaSelectScreen:
	var s: ArenaSelectScreen = (load(SCREEN) as PackedScene).instantiate() as ArenaSelectScreen
	s.selected_arena = selected
	add_child(s)
	return s


func _visible_ids(s: ArenaSelectScreen) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var grid: GridContainer = s.get_node("Safe/VBox/Pager/ArenaGrid") as GridContainer
	var ids: PackedStringArray = ArenaRegistry.ids()
	for i: int in grid.get_child_count():
		if (grid.get_child(i) as Control).visible:
			out.append(ids[i])
	return out


func test_pages_hold_page_size_cards() -> void:
	var ids: PackedStringArray = ArenaRegistry.ids()
	var s: ArenaSelectScreen = _open(ids[0])
	await await_process_frames(1)
	var pages: int = ceili(float(ids.size()) / ArenaSelectScreen.PAGE_SIZE)
	assert_eq(s.page_count(), pages, "page count")
	assert_eq(s.page, 0, "first page")
	assert_eq(_visible_ids(s).size(), mini(ids.size(), ArenaSelectScreen.PAGE_SIZE), "cards on page 1")
	var prev: Button = s.get_node("Safe/VBox/Pager/PrevBtn") as Button
	var next: Button = s.get_node("Safe/VBox/Pager/NextBtn") as Button
	assert_eq(next.visible, pages > 1, "arrows only with more than one page")
	assert_true(prev.disabled, "no page before the first")
	s.show_page(99)
	assert_eq(s.page, pages - 1, "clamped to the last page")
	assert_true(_visible_ids(s).has(ids[-1]), "last arena on the last page")
	assert_true(next.disabled, "no page after the last")
	s.queue_free()


func test_selected_arena_page_opens_and_swipe_turns() -> void:
	var ids: PackedStringArray = ArenaRegistry.ids()
	var s: ArenaSelectScreen = _open(ids[-1])
	await await_process_frames(1)
	assert_eq(s.page, s.page_of(ids[-1]), "opens on the selected arena's page")
	assert_true(_visible_ids(s).has(ids[-1]), "selected card visible")
	s.show_page(s.page_count() - 1)
	var before: int = s.page
	var grid: GridContainer = s.get_node("Safe/VBox/Pager/ArenaGrid") as GridContainer
	for pressed: bool in [true, false]:
		var ev: InputEventScreenTouch = InputEventScreenTouch.new()
		ev.pressed = pressed
		ev.position = Vector2(400.0 if pressed else 200.0, 100.0)
		grid.gui_input.emit(ev)
	assert_eq(s.page, maxi(0, before - 1), "right swipe goes back a page")
	assert_eq(s.selected_arena, ids[-1], "turning pages keeps the selection")
	s.queue_free()
