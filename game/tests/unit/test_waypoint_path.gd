## Unit tests for `WaypointPath` A* navigation (T-018, specs/game-design.md §9).
extends TestCase


func test_astar_finds_shortest_path_and_respects_oneway_edges() -> void:
	var wp := WaypointPath.new()
	wp.add_node(0, Vector3(0.0, 0.0, 0.0))
	wp.add_node(1, Vector3(10.0, 0.0, 0.0))
	wp.add_node(2, Vector3(20.0, 0.0, 0.0))
	wp.add_node(3, Vector3(10.0, 0.0, 20.0))
	wp.add_edge(0, 1, "jump", true)   # one-way 0 -> 1
	wp.add_edge(1, 2, "drive", false)
	wp.add_edge(2, 3, "drive", false)
	wp.add_edge(3, 0, "drive", false)
	assert_eq(wp.find_path(0, 2), PackedInt32Array([0, 1, 2]), "forward uses short one-way edge")
	assert_eq(wp.find_path(1, 0), PackedInt32Array([1, 2, 3, 0]), "reverse respects one-way edge")
	assert_true(wp.is_strongly_connected(), "graph is strongly connected")


func test_disconnected_and_unknown_nodes_return_empty() -> void:
	var wp := WaypointPath.new()
	wp.add_node(0, Vector3.ZERO)
	wp.add_node(1, Vector3(10.0, 0.0, 0.0))
	assert_eq(wp.find_path(0, 1).size(), 0, "no path when disconnected")
	assert_eq(wp.find_path(0, 99).size(), 0, "unknown node returns empty")
	assert_false(wp.is_strongly_connected(), "disconnected is not strongly connected")
	assert_eq(wp.nearest_node(Vector3(9.0, 0.0, 0.0)), 1, "nearest_node finds closest")


func test_all_registered_arenas_have_connected_waypoint_graphs() -> void:
	for arena_id: String in ArenaRegistry.ids():
		var wp: WaypointPath = ArenaBuilder.waypoints(ArenaRegistry.load_layout(arena_id))
		assert_true(wp.nodes.size() >= 16, "%s has >= 16 waypoints" % arena_id)
		assert_true(wp.is_strongly_connected(), "%s waypoint graph strongly connected" % arena_id)
		var ids: Array = wp.nodes.keys()
		var p: PackedInt32Array = wp.find_path(int(ids[0]), int(ids[ids.size() - 1]))
		assert_true(p.size() >= 2, "%s A* path found" % arena_id)


func test_nearest_node_prefers_same_elevation_over_closer_mesa_edge() -> void:
	var wp: WaypointPath = ArenaBuilder.waypoints(ArenaRegistry.load_layout(ArenaRegistry.DESERT_CANYON))
	var ground_corner := Vector3(6.1, 1.0, -17.0)  # Bruiser chassis height in ramp-mesa pocket
	var picked: int = wp.nearest_node(ground_corner)
	assert_true((wp.nodes[picked] as Vector3).y < 1.0,
			"ground car beside central mesa must pick a ground waypoint, not mesa top")
	var mesa_goal: int = wp.nearest_node(Vector3(0.0, 2.6, 0.0))
	var route: PackedInt32Array = wp.find_path(picked, mesa_goal)
	assert_true(route.size() >= 3, "route from ground corner to mesa top must go via ramp")
