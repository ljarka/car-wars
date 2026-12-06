## 2D clearance-weighted navigation grid built automatically from the arena's physics world
## (T-018 follow-up): gives `BotBrain` a real obstacle map of every wall, rock, barn, pillar, and
## drop-off on any arena. Cells are probed once at match start (`~2 ms`), scored by distance to
## nearest obstacle (`clearance`), and searched with clearance-weighted A* so bots hug open lanes
## instead of driving into walls.
## Public: `build_for_path(car, path)`, `build(car, center := Vector3.ZERO, half_extent_m := 54.0, cell_m := 3.5)`, `is_ready()`,
## `next_steer_point(from_pos, goal_pos, lookahead_m := 12.0) -> Vector3`, `random_open_point(rng, from_pos)`.
class_name ArenaNavMap
extends RefCounted

const WORLD_MASK: int = 1
const MAX_STEP_H: float = 0.85
const PROBE_TOP_Y: float = 14.0
const PROBE_BOT_Y: float = -3.0

var _size: int = 0
var _cell_m: float = 3.5
var _origin_x: float = 0.0
var _origin_z: float = 0.0
var _walkable: PackedByteArray = PackedByteArray()
var _height: PackedFloat32Array = PackedFloat32Array()
var _clearance: PackedByteArray = PackedByteArray()
var _open_cells: PackedInt32Array = PackedInt32Array()
var _cached_goal_cell: int = -1
var _cached_from_cell: int = -1
var _cached_path: PackedInt32Array = PackedInt32Array()
var _ready: bool = false


func is_ready() -> bool:
	return _ready


func build(car: ChassisPhysics, center: Vector3 = Vector3.ZERO, half_extent_m: float = 54.0,
		cell_m: float = 3.5) -> void:
	_ready = false
	_cached_path = PackedInt32Array()
	_cached_goal_cell = -1
	_cached_from_cell = -1
	if car == null or not is_instance_valid(car):
		return
	var w: World3D = car.get_world_3d()
	if w == null or w.direct_space_state == null:
		return
	var space: PhysicsDirectSpaceState3D = w.direct_space_state
	_cell_m = cell_m
	_size = int(ceil((half_extent_m * 2.0) / cell_m))
	_origin_x = center.x - float(_size) * cell_m * 0.5
	_origin_z = center.z - float(_size) * cell_m * 0.5
	var n: int = _size * _size
	_walkable.resize(n)
	_walkable.fill(0)
	_height.resize(n)
	_clearance.resize(n)
	var ex: Array[RID] = [car.get_rid()]
	for gz: int in _size:
		for gx: int in _size:
			var idx: int = gz * _size + gx
			var wx: float = _origin_x + (float(gx) + 0.5) * cell_m
			var wz: float = _origin_z + (float(gz) + 0.5) * cell_m
			var q := PhysicsRayQueryParameters3D.create(
					Vector3(wx, PROBE_TOP_Y, wz), Vector3(wx, PROBE_BOT_Y, wz), WORLD_MASK, ex)
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				continue
			var pos: Vector3 = hit["position"] as Vector3
			var norm: Vector3 = hit.get("normal", Vector3.UP) as Vector3
			# Walkable only if flat/ramp surface (not a wall top or steep roof/cliff).
			if norm.y >= 0.55 and pos.y >= -1.0 and pos.y <= 5.5:
				_walkable[idx] = 1
				_height[idx] = pos.y
	_compute_clearance()
	_open_cells = PackedInt32Array()
	for i: int in n:
		if _clearance[i] >= 2:
			_open_cells.append(i)
	_ready = _open_cells.size() > 8


## Sizes the grid to the arena's waypoint bounds (+10 m margin) so every arena (80–164 m) is covered.
func build_for_path(car: ChassisPhysics, path: WaypointPath) -> void:
	if path == null or path.nodes.is_empty():
		build(car)
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v: Variant in path.nodes.values():
		var p: Vector3 = v as Vector3
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var mid: Vector2 = (lo + hi) * 0.5
	var half: float = clampf(maxf(hi.x - lo.x, hi.y - lo.y) * 0.5 + 10.0, 30.0, 90.0)
	build(car, Vector3(mid.x, 0.0, mid.y), half)


## Returns a smooth lookahead target along the clearance-weighted A* path from `from_pos` to `goal_pos`.
func next_steer_point(from_pos: Vector3, goal_pos: Vector3, lookahead_m: float = 11.0) -> Vector3:
	if not _ready or not _in_grid(from_pos) or not _in_grid(goal_pos):
		return goal_pos
	var start: int = _nearest_walkable(_world_to_cell(from_pos), from_pos.y)
	var goal: int = _nearest_walkable(_world_to_cell(goal_pos), goal_pos.y)
	if start < 0 or goal < 0 or start == goal or _line_clear(start, goal):
		return goal_pos
	if goal != _cached_goal_cell or _cached_path.is_empty() or _cached_from_cell != start:
		var idx_in_path: int = _cached_path.find(start)
		if goal != _cached_goal_cell or idx_in_path < 0:
			_cached_path = _astar(start, goal)
			_cached_goal_cell = goal
		else:
			_cached_path = _cached_path.slice(idx_in_path)
		_cached_from_cell = start
	if _cached_path.size() <= 1:
		return goal_pos
	# String-pull: aim at the farthest path cell (>= lookahead) still reachable in a straight line.
	var accum: float = 0.0
	var prev: Vector3 = _cell_to_world(_cached_path[0])
	var best: Vector3 = _cell_to_world(_cached_path[1])
	for i: int in range(1, _cached_path.size()):
		var cur: Vector3 = _cell_to_world(_cached_path[i])
		accum += Vector2(cur.x - prev.x, cur.z - prev.z).length()
		prev = cur
		if accum > lookahead_m and not _line_clear(start, _cached_path[i]):
			return best
		best = cur
		if accum > lookahead_m * 3.0:
			return best
	return goal_pos


## True when every cell on the straight grid line a→b is walkable, off the wall edge, and step-safe.
func _line_clear(a: int, b: int) -> bool:
	var ax: float = float(a % _size)
	var az: float = float(a / _size)
	var dx: float = float(b % _size) - ax
	var dz: float = float(b / _size) - az
	var steps: int = int(ceil(maxf(absf(dx), absf(dz)) * 2.0))
	var prev_h: float = _height[a]
	for k: int in range(1, steps + 1):
		var t: float = float(k) / float(steps)
		var c: int = int(round(az + dz * t)) * _size + int(round(ax + dx * t))
		if _walkable[c] == 0 or (_clearance[c] < 2 and c != b) or absf(_height[c] - prev_h) > MAX_STEP_H:
			return false
		prev_h = _height[c]
	return true


func random_open_point(rng: RandomNumberGenerator, from_pos: Vector3) -> Vector3:
	if _open_cells.is_empty():
		return from_pos
	for _try: int in 12:
		var cell: int = _open_cells[rng.randi_range(0, _open_cells.size() - 1)]
		var p: Vector3 = _cell_to_world(cell)
		var d: float = from_pos.distance_to(p)
		if d >= 16.0 and d <= 42.0:
			return p
	return _cell_to_world(_open_cells[rng.randi_range(0, _open_cells.size() - 1)])


func _compute_clearance() -> void:
	for gz: int in _size:
		for gx: int in _size:
			var idx: int = gz * _size + gx
			if _walkable[idx] == 0:
				_clearance[idx] = 0
			elif gx == 0 or gz == 0 or gx == _size - 1 or gz == _size - 1:
				_clearance[idx] = 1
			else:
				var top: int = _clearance[(gz - 1) * _size + gx]
				var left: int = _clearance[gz * _size + (gx - 1)]
				_clearance[idx] = mini(12, mini(top, left) + 1)
	for gz_i: int in _size:
		var gz: int = _size - 1 - gz_i
		for gx_i: int in _size:
			var gx: int = _size - 1 - gx_i
			var idx: int = gz * _size + gx
			if _walkable[idx] == 0 or gx == _size - 1 or gz == _size - 1:
				continue
			var bot: int = _clearance[(gz + 1) * _size + gx]
			var right: int = _clearance[gz * _size + (gx + 1)]
			_clearance[idx] = mini(_clearance[idx], mini(bot, right) + 1)


func _astar(start: int, goal: int) -> PackedInt32Array:
	var n: int = _size * _size
	var g_score: PackedFloat32Array = PackedFloat32Array()
	g_score.resize(n)
	g_score.fill(INF)
	var came_from: PackedInt32Array = PackedInt32Array()
	came_from.resize(n)
	came_from.fill(-1)
	var closed: PackedByteArray = PackedByteArray()
	closed.resize(n)
	closed.fill(0)
	var open: Array[int] = [start]
	var f_score: PackedFloat32Array = PackedFloat32Array()
	f_score.resize(n)
	f_score.fill(INF)
	g_score[start] = 0.0
	f_score[start] = _heur(start, goal)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
			Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
	var budget: int = maxi(450, n / 2)
	var best_cell: int = start
	var best_h: float = _heur(start, goal)
	while not open.is_empty() and budget > 0:
		budget -= 1
		var best_i: int = 0
		var best_f: float = f_score[open[0]]
		for i: int in range(1, open.size()):
			var f: float = f_score[open[i]]
			if f < best_f:
				best_f = f
				best_i = i
		var cur: int = open[best_i]
		open.remove_at(best_i)
		if cur == goal:
			return _reconstruct(came_from, cur)
		var h: float = _heur(cur, goal)
		if h < best_h:
			best_h = h
			best_cell = cur
		closed[cur] = 1
		var cx: int = cur % _size
		var cz: int = cur / _size
		var ch: float = _height[cur]
		for d: Vector2i in dirs:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			if nx < 0 or nz < 0 or nx >= _size or nz >= _size:
				continue
			var nb: int = nz * _size + nx
			if closed[nb] == 1 or _walkable[nb] == 0:
				continue
			if absf(_height[nb] - ch) > MAX_STEP_H:
				continue
			var step_cost: float = 1.414 if (d.x != 0 and d.y != 0) else 1.0
			# Strongly prefer high-clearance cells away from walls, rocks, and drop-offs.
			var clr: int = _clearance[nb]
			var wall_penalty: float = 2.8 if clr <= 1 else (0.6 if clr == 2 else 0.0)
			var ng: float = g_score[cur] + step_cost + wall_penalty
			if ng < g_score[nb]:
				came_from[nb] = cur
				g_score[nb] = ng
				f_score[nb] = ng + _heur(nb, goal)
				if not open.has(nb):
					open.append(nb)
	# Unreachable or out of budget: head for the closest cell reached so far.
	return _reconstruct(came_from, best_cell)


func _reconstruct(came_from: PackedInt32Array, cur: int) -> PackedInt32Array:
	var rev: PackedInt32Array = PackedInt32Array()
	var c: int = cur
	while c >= 0:
		rev.append(c)
		c = came_from[c]
	rev.reverse()
	return rev


func _heur(a: int, b: int) -> float:
	var dx: float = float((a % _size) - (b % _size))
	var dz: float = float((a / _size) - (b / _size))
	return sqrt(dx * dx + dz * dz)


func _in_grid(pos: Vector3) -> bool:
	var span: float = float(_size) * _cell_m
	return pos.x >= _origin_x and pos.z >= _origin_z and pos.x < _origin_x + span and pos.z < _origin_z + span

func _world_to_cell(pos: Vector3) -> int:
	return clampi(int(floor((pos.z - _origin_z) / _cell_m)), 0, _size - 1) * _size \
			+ clampi(int(floor((pos.x - _origin_x) / _cell_m)), 0, _size - 1)

func _cell_to_world(idx: int) -> Vector3:
	return Vector3(_origin_x + (float(idx % _size) + 0.5) * _cell_m, _height[idx],
			_origin_z + (float(idx / _size) + 0.5) * _cell_m)

func _nearest_walkable(idx: int, ref_y: float) -> int:
	if idx >= 0 and idx < _walkable.size() and _walkable[idx] == 1 \
			and _height[idx] - ref_y <= WaypointPath.SAME_LEVEL_ABOVE_M \
			and _height[idx] - ref_y >= -WaypointPath.SAME_LEVEL_BELOW_M:
		return idx
	var cx: int = idx % _size
	var cz: int = idx / _size
	var fb: int = idx if (idx >= 0 and idx < _walkable.size() and _walkable[idx] == 1) else -1
	for r: int in range(1, 5):
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var nx: int = cx + dx
				var nz: int = cz + dz
				if nx >= 0 and nz >= 0 and nx < _size and nz < _size:
					var nb: int = nz * _size + nx
					if _walkable[nb] == 1:
						fb = nb if fb < 0 else fb
						var dy: float = _height[nb] - ref_y
						if dy <= WaypointPath.SAME_LEVEL_ABOVE_M and dy >= -WaypointPath.SAME_LEVEL_BELOW_M:
							return nb
	return fb
