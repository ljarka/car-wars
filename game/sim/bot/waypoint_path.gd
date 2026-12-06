## Bot waypoint graph (T-015, game-design §7.1): nodes with positions and directed links typed
## `drive` / `ramp` / `jump` (a `oneway` layout edge is only a -> b, e.g. a jump off a plateau).
## A* over straight-line distance. Pure `RefCounted`: no scene, no physics.
## Public: `nodes` (id -> Vector3), `from_layout(waypoints_dict)`, `add_node(id, pos)`,
## `add_edge(a, b, type, oneway)`, `edges() -> Array[Dictionary]` ({a, b, type}, directed),
## `neighbours(id)`, `edge_type(a, b)`, `find_path(from, to) -> PackedInt32Array` (empty = none),
## `nearest_node(pos)`, `is_strongly_connected()`.
class_name WaypointPath
extends RefCounted

## Asymmetric vertical band for same-level waypoints: car centers sit ~0.9–1.1 m above surface,
## so a same-level node is up to 1.35 m below `pos.y` and at most 0.6 m above `pos.y`.
const SAME_LEVEL_ABOVE_M: float = 0.6
const SAME_LEVEL_BELOW_M: float = 1.35
const SAME_LEVEL_Y_M: float = 1.35

var nodes: Dictionary = {}  # id -> Vector3
var _links: Dictionary = {}  # id -> {to_id: type}


static func from_layout(waypoints: Dictionary) -> WaypointPath:
	var wp := WaypointPath.new()
	for n: Variant in waypoints.get("nodes", []):
		var d: Dictionary = n
		wp.add_node(int(d["id"]), LayoutSchema.vec3(d.get("pos", [])))
	for e: Variant in waypoints.get("edges", []):
		var d: Dictionary = e
		wp.add_edge(int(d["a"]), int(d["b"]), str(d.get("type", "drive")), bool(d.get("oneway", false)))
	return wp


func add_node(id: int, pos: Vector3) -> void:
	nodes[id] = pos
	if not _links.has(id):
		_links[id] = {}


func add_edge(a: int, b: int, type: String = "drive", oneway: bool = false) -> void:
	if not nodes.has(a) or not nodes.has(b):
		return
	(_links[a] as Dictionary)[b] = type
	if not oneway:
		(_links[b] as Dictionary)[a] = type


func edges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: int in _links:
		for b: int in _links[a]:
			out.append({"a": a, "b": b, "type": _links[a][b]})
	return out


func neighbours(id: int) -> Array[int]:
	var out: Array[int] = []
	for b: int in _links.get(id, {}):
		out.append(b)
	return out


func edge_type(a: int, b: int) -> String:
	return str((_links.get(a, {}) as Dictionary).get(b, ""))


func nearest_node(pos: Vector3) -> int:
	var best_same: int = -1
	var best_same_d: float = INF
	var best_any: int = -1
	var best_any_d: float = INF
	for id: int in nodes:
		var p: Vector3 = nodes[id] as Vector3
		var d: float = p.distance_squared_to(pos)
		if d < best_any_d:
			best_any_d = d
			best_any = id
		var dy: float = p.y - pos.y
		if dy <= SAME_LEVEL_ABOVE_M and dy >= -SAME_LEVEL_BELOW_M and d < best_same_d:
			best_same_d = d
			best_same = id
	return best_same if best_same >= 0 else best_any


func find_path(from: int, to: int) -> PackedInt32Array:
	if not nodes.has(from) or not nodes.has(to):
		return PackedInt32Array()
	var open: Array[int] = [from]
	var came: Dictionary = {}
	var g: Dictionary = {from: 0.0}
	var goal: Vector3 = nodes[to]
	while not open.is_empty():
		var cur: int = open[0]
		var best_f: float = INF
		for id: int in open:
			var f: float = float(g[id]) + (nodes[id] as Vector3).distance_to(goal)
			if f < best_f:
				best_f = f
				cur = id
		if cur == to:
			var path: PackedInt32Array = PackedInt32Array([cur])
			while came.has(cur):
				cur = came[cur]
				path.insert(0, cur)
			return path
		open.erase(cur)
		for nb: int in _links[cur]:
			var cost: float = float(g[cur]) + (nodes[cur] as Vector3).distance_to(nodes[nb])
			if cost < float(g.get(nb, INF)):
				g[nb] = cost
				came[nb] = cur
				if not open.has(nb):
					open.append(nb)
	return PackedInt32Array()


## Every node reaches every other one (the bot never gets stuck after a one-way jump).
func is_strongly_connected() -> bool:
	if nodes.is_empty():
		return false
	var start: int = nodes.keys()[0]
	return _reach(start, false).size() == nodes.size() and _reach(start, true).size() == nodes.size()


func _reach(start: int, reverse: bool) -> Dictionary:
	var seen: Dictionary = {start: true}
	var stack: Array[int] = [start]
	while not stack.is_empty():
		var cur: int = stack.pop_back()
		var next: Array[int] = []
		if reverse:
			for a: int in _links:
				if (_links[a] as Dictionary).has(cur):
					next.append(a)
		else:
			next = neighbours(cur)
		for n: int in next:
			if not seen.has(n):
				seen[n] = true
				stack.append(n)
	return seen
