## Shared arena builder (T-015, ADR 0008 item 2): places an arena from its validated `layout.json`
## (`LayoutSchema`) — ground, terrain primitives (box / ramp wedge / cylinder / grassy hill (T-045), primitive collision on
## `world`, shared `world_surface` materials), prefab scenes, and visual-only scenery — and reads
## the gameplay data the arena hands to `CombatRig` / bots. Same layout on Host and Guest = same
## static world (nothing to replicate).
## Public (static): `LAYER_WORLD`, `build(parent, layout) -> Node3D`, `spawn_points(layout)`,
## `pad_specs(layout)`, `prop_specs(layout)`, `hill_height(size, crest, p)`, `waypoints(layout) -> WaypointPath`,
## `debug_draw(parent, path) -> Node3D` (graph lines + node ids, for captures).
class_name ArenaBuilder
extends RefCounted

const LAYER_WORLD: int = 1


static func build(parent: Node3D, layout: Dictionary, pack_dir: String = "") -> Node3D:
	var root := Node3D.new()
	root.name = "Arena"
	parent.add_child(root)
	var ground: Dictionary = layout.get("ground", {"size_m": 400.0, "material": "ground"})
	var gs: float = float(ground.get("size_m", 400.0))
	if ground.has("heightmap"):
		HeightmapGround.build(root, ground)
	else:
		_box(root, "Ground", Vector3(0.0, -0.5, 0.0), Vector3(gs, 1.0, gs), 0.0, str(ground.get("material", "ground")))
	var terrain := Node3D.new()
	terrain.name = "Terrain"
	root.add_child(terrain)
	var i: int = 0
	for t: Variant in layout.get("terrain", []):
		var d: Dictionary = t
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var size: Vector3 = LayoutSchema.vec3(d["size"])
		var yaw: float = float(d.get("yaw_deg", 0.0))
		var mat: String = str(d["material"])
		var hidden: bool = bool(d.get("hidden", false))
		match str(d["type"]):
			"box":
				_box(terrain, "Box%d" % i, pos, size, yaw, mat, hidden)
			"cylinder":
				_cylinder(terrain, "Cylinder%d" % i, pos, size, mat, hidden)
			"ramp":
				_ramp(terrain, "Ramp%d" % i, pos, size, yaw, mat, hidden)
			"hill":
				var crest: Vector3 = Vector3.ZERO
				var c: Array = d.get("crest", []) as Array
				if c.size() == 2:
					crest = Vector3(float(c[0]), 0.0, float(c[1]))
				_hill(terrain, "Hill%d" % i, pos, size, yaw, crest, mat, hidden)
		i += 1
	_place_prefabs(root, layout.get("prefabs", []))
	var anim := SceneryAnimator.new()
	anim.name = "SceneryAnimator"
	root.add_child(anim)
	var sz: Array = layout.get("size_m", [])
	var bound: float = ArenaDecor.PLAYABLE_COLLIDER_BOUND_M
	if sz.size() == 2:
		bound = maxf(bound, maxf(float(sz[0]), float(sz[1])) * 0.5 + 2.0)
	var scenery_items: Array = _resolve_pack_scenery(layout.get("scenery", []) as Array, pack_dir)
	ArenaDecor.place_scenery(root, scenery_items, anim, bound)
	ArenaDecor.build_roads(root, layout.get("roads", []))
	if str(layout.get("id", "")) == "arena:rooftop_helipad":
		ArenaDecor.add_rooftop_beacons(root, anim)
	return root


static func spawn_points(layout: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	for s: Variant in layout.get("spawns", []):
		var d: Dictionary = s
		var slot: int = int(d["slot"])
		if slot >= 0 and slot < out.size():
			out[slot] = Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.get("yaw_deg", 0.0)))),
					LayoutSchema.vec3(d["pos"]))
	return out


## `CombatRig` pad specs in `id` order (the pad index is the snapshot / event `pad_index`).
static func pad_specs(layout: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Variant in _by_id(layout.get("pads", [])):
		out.append({"kind": str(p["kind"]), "pos": LayoutSchema.vec3(p["pos"])})
	return out


## `CombatRig` prop specs in `id` order: `{id, kind, pos, yaw_deg, length_m, drop}`.
static func prop_specs(layout: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Variant in _by_id(layout.get("props", [])):
		out.append({"id": int(p["id"]), "kind": str(p["kind"]), "pos": LayoutSchema.vec3(p["pos"]),
			"yaw_deg": float(p.get("yaw_deg", 0.0)), "length_m": float(p.get("length_m", 4.0)),
			"drop": str(p.get("drop", ""))})
	return out


static func waypoints(layout: Dictionary) -> WaypointPath:
	return WaypointPath.from_layout(layout.get("waypoints", {}))


static func debug_draw(parent: Node3D, path: WaypointPath) -> Node3D:
	var root := Node3D.new()
	root.name = "WaypointDebug"
	parent.add_child(root)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var colors: Dictionary = {"drive": Color(0.3, 1.0, 0.4), "ramp": Color(1.0, 0.85, 0.2), "jump": Color(1.0, 0.3, 0.9)}
	for e: Dictionary in path.edges():
		im.surface_set_color(colors.get(str(e["type"]), Color.WHITE))
		im.surface_add_vertex((path.nodes[e["a"]] as Vector3) + Vector3.UP * 0.6)
		im.surface_set_color(Color.WHITE)
		im.surface_add_vertex((path.nodes[e["b"]] as Vector3) + Vector3.UP * 0.6)
	im.surface_end()
	var lines := MeshInstance3D.new()
	lines.mesh = im
	root.add_child(lines)
	for id: int in path.nodes:
		var label := Label3D.new()
		label.text = str(id)
		label.font_size = 96
		label.pixel_size = 0.03
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.modulate = Color(1.0, 1.0, 1.0)
		label.outline_size = 18
		label.position = (path.nodes[id] as Vector3) + Vector3.UP * 2.0
		root.add_child(label)
	return root


static func _resolve_pack_scenery(items: Array, pack_dir: String) -> Array:
	if pack_dir.is_empty():
		return items
	var out: Array = []
	for it: Variant in items:
		var d: Dictionary = (it as Dictionary).duplicate()
		var spath: String = str(d.get("scene", ""))
		if spath.begins_with("pack://"):
			d["scene"] = pack_dir.path_join(spath.trim_prefix("pack://"))
		out.append(d)
	return out


static func _by_id(items: Array) -> Array:
	var copy: Array = items.duplicate()
	copy.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
	return copy


static func _place_prefabs(root: Node3D, items: Array) -> void:
	var holder := Node3D.new()
	holder.name = "Prefabs"
	root.add_child(holder)
	for it: Variant in items:
		var d: Dictionary = it
		var path: String = LayoutSchema.PREFABS[str(d["scene"])]
		var node: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		node.position = LayoutSchema.vec3(d["pos"])
		node.rotation_degrees.y = float(d.get("yaw_deg", 0.0))
		var sc: Variant = d.get("scale", 1.0)
		node.scale = LayoutSchema.vec3(sc) if sc is Array else Vector3.ONE * float(sc)
		holder.add_child(node)


static func _body(parent: Node3D, node_name: String, shape: Shape3D, mesh: Mesh, mat: String, hidden: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	if not hidden:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = load(LayoutSchema.MATERIALS[mat]) as Material
		body.add_child(mi)
	parent.add_child(body)
	return body


static func _box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, yaw: float, mat: String, hidden: bool = false) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var mesh := BoxMesh.new()
	mesh.size = size
	var body: StaticBody3D = _body(parent, node_name, shape, mesh, mat, hidden)
	body.position = pos
	body.rotation_degrees.y = yaw


## `pos` = centre of the base, `size` = [diameter, height, diameter].
static func _cylinder(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: String, hidden: bool = false) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = size.x * 0.5
	shape.height = size.y
	var mesh := CylinderMesh.new()
	mesh.top_radius = size.x * 0.5
	mesh.bottom_radius = size.x * 0.5
	mesh.height = size.y
	var body: StaticBody3D = _body(parent, node_name, shape, mesh, mat, hidden)
	body.position = pos + Vector3.UP * size.y * 0.5


## Wedge: low edge centred at `pos`, rising `size.y` over `size.z` along local -Z, `size.x` wide.
static func _ramp(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, yaw: float, mat: String, hidden: bool = false) -> void:
	var w: float = size.x * 0.5
	var a := Vector3(-w, 0.0, 0.0)
	var b := Vector3(w, 0.0, 0.0)
	var c := Vector3(w, size.y, -size.z)
	var d := Vector3(-w, size.y, -size.z)
	var e := Vector3(-w, 0.0, -size.z)
	var f := Vector3(w, 0.0, -size.z)
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([a, b, c, d, e, f])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [a, d, c, a, c, b, f, c, d, f, d, e, b, c, f, e, d, a]:  # clockwise = front
		st.add_vertex(v)
	st.generate_normals()
	var body: StaticBody3D = _body(parent, node_name, shape, st.commit(), mat, hidden)
	body.position = pos
	body.rotation_degrees.y = yaw


## T-045 grassy hill: rounded mound on an elliptical footprint (`size.x` x `size.z`, centred at
## `pos`), peak `size.y` at `crest` (local x/z offset from the centre, inside the footprint). The
## height falls off as a cosine from the crest to the foot along each ray, so the top is round and
## the foot meets the ground smoothly. Trimesh collision = the visual mesh.
const HILL_RINGS: int = 24
const HILL_SEGMENTS: int = 64
const HILL_SINK: float = 0.15   # foot dips below the ground so the edge does not z-fight


## Height of a hill above its base at local `p` (x, z in the hill frame); 0 outside the footprint.
static func hill_height(size: Vector3, crest: Vector3, p: Vector2) -> float:
	var d := Vector2(p.x - crest.x, p.y - crest.z)
	var len: float = d.length()
	if len < 0.0001:
		return size.y
	var reach: float = _hill_reach(size, crest, d / len)
	var t: float = len / reach
	if t >= 1.0:
		return 0.0
	return maxf(0.0, (size.y + HILL_SINK) * (cos(PI * t) + 1.0) * 0.5 - HILL_SINK)


## Distance from the crest to the footprint ellipse along unit direction `dir`.
static func _hill_reach(size: Vector3, crest: Vector3, dir: Vector2) -> float:
	var ax: float = size.x * 0.5
	var az: float = size.z * 0.5
	var qa: float = (dir.x * dir.x) / (ax * ax) + (dir.y * dir.y) / (az * az)
	var qb: float = 2.0 * ((crest.x * dir.x) / (ax * ax) + (crest.z * dir.y) / (az * az))
	var qc: float = (crest.x * crest.x) / (ax * ax) + (crest.z * crest.z) / (az * az) - 1.0
	return (-qb + sqrt(maxf(0.0, qb * qb - 4.0 * qa * qc))) / (2.0 * qa)


static func _hill(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, yaw: float, crest: Vector3, mat: String, hidden: bool = false) -> void:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var cols := PackedColorArray()   # A = tint weight (RGB = baked AO, white): full on the slopes, fading out at the foot
	verts.append(Vector3(crest.x, size.y, crest.z))
	cols.append(Color.WHITE)
	for r: int in range(1, HILL_RINGS + 1):
		var t: float = float(r) / float(HILL_RINGS)
		var y: float = (size.y + HILL_SINK) * (cos(PI * t) + 1.0) * 0.5 - HILL_SINK
		for s: int in HILL_SEGMENTS:
			var a: float = TAU * float(s) / float(HILL_SEGMENTS)
			var dir := Vector2(cos(a), sin(a))
			var p: Vector2 = dir * _hill_reach(size, crest, dir) * t
			verts.append(Vector3(crest.x + p.x, y, crest.z + p.y))
			var w: float = 1.0 - smoothstep(0.62, 1.0, t)
			cols.append(Color(1.0, 1.0, 1.0, w))
	for s: int in HILL_SEGMENTS:   # crest fan
		idx.append_array([0, 1 + s, 1 + (s + 1) % HILL_SEGMENTS])
	for r: int in range(HILL_RINGS - 1):
		var i0: int = 1 + r * HILL_SEGMENTS
		var i1: int = i0 + HILL_SEGMENTS
		for s: int in HILL_SEGMENTS:
			var n: int = (s + 1) % HILL_SEGMENTS
			idx.append_array([i0 + s, i1 + n, i0 + n, i0 + s, i1 + s, i1 + n])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vi: int in verts.size():
		st.set_color(cols[vi])
		st.add_vertex(verts[vi])
	for k: int in idx:
		st.add_index(k)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var body: StaticBody3D = _body(parent, node_name, mesh.create_trimesh_shape(), mesh, mat, hidden)
	body.position = pos
	body.rotation_degrees.y = yaw
